#!/usr/bin/env python3
"""
Zero-dependency Local Web Control Panel for `autotest_kit`.

Runs on macOS, Linux, and Windows using Python 3 stdlib only (no Node/Docker).
Connects to any Maestro / autotest repository via `--project <path>`.
"""
from __future__ import annotations

import argparse
import json
import mimetypes
import os
import queue
import re
import shutil
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

DASHBOARD_DIR = Path(__file__).resolve().parent
TOOLS_DIR = DASHBOARD_DIR.parent
STATIC_DIR = DASHBOARD_DIR / "static"

for p in (str(TOOLS_DIR), str(DASHBOARD_DIR)):
    if p not in sys.path:
        sys.path.insert(0, p)

from device_discovery import discover_devices
from import_recorded_session import convert_session_to_yaml, pull_latest_session
from linter_engine import audit_project_flows
from reports_service import get_run_detail, list_reports, read_run_log
from run_manager import RunManager
from verify_runner import GuidedVerifyRunner


def _load_env_file(env_path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not env_path.is_file():
        return values
    for raw in env_path.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        values[k.strip()] = v.strip().strip('"').strip("'")
    return values


def _save_env_file(env_path: Path, updates: dict[str, str]) -> None:
    existing = _load_env_file(env_path)
    existing.update(updates)
    lines = ["# Managed by autotest_kit Web Control Panel (gitignored)", ""]
    for k, v in existing.items():
        lines.append(f"{k}={v}")
    env_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def _append_failed_case(project_root: Path, case_filename: str) -> None:
    fc = project_root / "failed_cases.txt"
    existing: list[str] = []
    if fc.is_file():
        existing = [
            ln.strip()
            for ln in fc.read_text(encoding="utf-8", errors="ignore").splitlines()
            if ln.strip()
        ]
    if case_filename not in existing:
        existing.append(case_filename)
        fc.write_text("\n".join(existing) + "\n", encoding="utf-8")


class DashboardContext:
    def __init__(self, project_root: Path, app_repo: Path | None) -> None:
        self.project_root = project_root.resolve()
        self.app_repo = app_repo.resolve() if app_repo and app_repo.exists() else None
        self.recordings_dir = self.project_root / "autotest_recordings"
        self.recordings_dir.mkdir(parents=True, exist_ok=True)
        self.run_manager = RunManager(self.project_root)
        self.verify_runner = GuidedVerifyRunner(
            self.project_root,
            log_callback=self.run_manager._emit,
        )

    def list_flows_by_suite(self) -> dict[str, Any]:
        flows_dir = self.project_root / "flows"
        suites: list[dict[str, Any]] = []
        total = 0
        if flows_dir.is_dir():
            for child in sorted(flows_dir.iterdir()):
                if child.is_dir():
                    files = sorted(
                        str(f.relative_to(self.project_root))
                        for f in child.rglob("*.yaml")
                    )
                    total += len(files)
                    suites.append(
                        {
                            "name": child.name,
                            "path": f"flows/{child.name}",
                            "count": len(files),
                            "files": files,
                        }
                    )
        failed_file = self.project_root / "failed_cases.txt"
        failed_cases = (
            [
                ln.strip()
                for ln in failed_file.read_text(
                    encoding="utf-8", errors="ignore"
                ).splitlines()
                if ln.strip()
            ]
            if failed_file.is_file()
            else []
        )
        return {"total_flows": total, "suites": suites, "failed_cases": failed_cases}

    def list_recordings(self) -> list[dict[str, Any]]:
        out: list[dict[str, Any]] = []
        for sf in sorted(
            self.recordings_dir.rglob("session.json"),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        ):
            try:
                data = json.loads(sf.read_text(encoding="utf-8"))
            except Exception:
                continue
            rel = str(sf.relative_to(self.recordings_dir))
            summary = data.get("summary") or {}
            out.append(
                {
                    "id": rel,
                    "sessionName": data.get("sessionName", sf.parent.name),
                    "testerName": data.get("testerName", ""),
                    "environment": data.get("environment", ""),
                    "appId": data.get("appId", ""),
                    "endedAtIso": data.get("endedAtIso", ""),
                    "stepCount": summary.get("stepCount", len(data.get("steps") or [])),
                    "missingTestIdCount": summary.get("missingTestIdCount", 0),
                    "apiErrorCount": summary.get("apiErrorCount", 0),
                    "payloadViolationCount": summary.get("payloadViolationCount", 0),
                    "bugCount": summary.get("bugCount", len(data.get("bugs") or [])),
                    "hasScreenshot": (sf.parent / "bug_annotated.png").is_file(),
                }
            )
        return out


def make_handler(ctx: DashboardContext) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, format: str, *args: Any) -> None:
            return

        def _send_json(self, obj: Any, status: int = 200) -> None:
            raw = json.dumps(obj, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def _read_json(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length) if length > 0 else b"{}"
            return json.loads(raw.decode("utf-8") or "{}")

        def _serve_static(self, rel_path: str) -> None:
            clean = rel_path.lstrip("/") or "index.html"
            target = (STATIC_DIR / clean).resolve()
            if not str(target).startswith(str(STATIC_DIR.resolve())) or not target.is_file():
                self.send_error(HTTPStatus.NOT_FOUND)
                return
            ctype, _ = mimetypes.guess_type(str(target))
            data = target.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", ctype or "application/octet-stream")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path
            qs = urllib.parse.parse_qs(parsed.query)

            if path == "/api/overview":
                flows_info = ctx.list_flows_by_suite()
                rep_info = list_reports(ctx.project_root, limit=10)
                env = _load_env_file(ctx.project_root / ".env")
                self._send_json(
                    {
                        "project_root": str(ctx.project_root),
                        "app_repo": str(ctx.app_repo) if ctx.app_repo else "",
                        "total_flows": flows_info["total_flows"],
                        "suite_count": len(flows_info["suites"]),
                        "failed_cases_count": len(flows_info["failed_cases"]),
                        "total_reports": rep_info["total_runs_found"],
                        "recordings_count": len(ctx.list_recordings()),
                        "discord_configured": bool(env.get("DISCORD_WEBHOOK_URL")),
                        "droidsim_available": shutil.which("maestro-runner") is not None,
                        "run_state": ctx.run_manager.state(),
                        "verify_state": ctx.verify_runner.state(),
                    }
                )
                return

            if path == "/api/verify/state":
                self._send_json(ctx.verify_runner.state())
                return
            if path.startswith("/api/verify/screenshot/"):
                fname = urllib.parse.unquote(path[len("/api/verify/screenshot/") :])
                target = (ctx.verify_runner.verify_dir / fname).resolve()
                if (
                    not str(target).startswith(str(ctx.verify_runner.verify_dir.resolve()))
                    or not target.is_file()
                ):
                    self.send_error(HTTPStatus.NOT_FOUND)
                    return
                data = target.read_bytes()
                self.send_response(200)
                self.send_header("Content-Type", "image/png")
                self.send_header("Cache-Control", "no-store")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
                return

            if path == "/api/devices":
                self._send_json({"devices": discover_devices()})
                return
            if path == "/api/flows":
                self._send_json(ctx.list_flows_by_suite())
                return
            if path == "/api/run/state":
                self._send_json(ctx.run_manager.state())
                return
            if path == "/api/run/stream":
                self._handle_sse()
                return
            if path == "/api/recordings":
                self._send_json({"recordings": ctx.list_recordings()})
                return
            if path == "/api/recordings/detail":
                rec_id = (qs.get("id") or [""])[0]
                target = (ctx.recordings_dir / rec_id).resolve()
                if not str(target).startswith(str(ctx.recordings_dir.resolve())) or not target.is_file():
                    self._send_json({"error": "Not found"}, status=404)
                    return
                data = json.loads(target.read_text(encoding="utf-8"))
                self._send_json(
                    {"session": data, "preview_yaml": convert_session_to_yaml(data)}
                )
                return
            if path == "/api/reports":
                self._send_json(list_reports(ctx.project_root))
                return
            if path.startswith("/api/reports/"):
                parts = path[len("/api/reports/") :].split("/")
                run_id = urllib.parse.unquote(parts[0])
                if len(parts) == 1:
                    detail = get_run_detail(ctx.project_root, run_id)
                    self._send_json(detail or {"error": "Not found"}, status=200 if detail else 404)
                    return
                if len(parts) == 3 and parts[1] == "log":
                    log_name = urllib.parse.unquote(parts[2])
                    content = read_run_log(ctx.project_root, run_id, log_name)
                    self._send_json(
                        {"log_name": log_name, "content": content}
                        if content is not None
                        else {"error": "Log not found"},
                        status=200 if content is not None else 404,
                    )
                    return
            if path == "/api/settings":
                self._send_json({"env": _load_env_file(ctx.project_root / ".env")})
                return
            self._serve_static(path)

        def _handle_sse(self) -> None:
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Connection", "keep-alive")
            self.end_headers()
            backlog, q = ctx.run_manager.subscribe()
            try:
                for ln in backlog:
                    self.wfile.write(
                        f"data: {json.dumps({'line': ln}, ensure_ascii=False)}\n\n".encode()
                    )
                self.wfile.flush()
                while True:
                    try:
                        ln = q.get(timeout=15)
                        self.wfile.write(
                            f"data: {json.dumps({'line': ln}, ensure_ascii=False)}\n\n".encode()
                        )
                        self.wfile.flush()
                    except queue.Empty:
                        self.wfile.write(b": keepalive\n\n")
                        self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                pass
            finally:
                ctx.run_manager.unsubscribe(q)

        def do_POST(self) -> None:
            path = urllib.parse.urlparse(self.path).path

            if path == "/api/run":
                body = self._read_json()
                res = ctx.run_manager.start(
                    targets=body.get("targets") or [],
                    engine=str(body.get("engine") or "fast"),
                    mode=str(body.get("mode") or "queue"),
                    device_type=str(body.get("device_type") or "all"),
                    retry_failed=bool(body.get("retry_failed", False)),
                )
                self._send_json(res, status=200 if res.get("ok") else 400)
                return
            if path == "/api/stop":
                self._send_json(ctx.run_manager.stop())
                return
            if path == "/api/verify/start":
                body = self._read_json()
                res = ctx.verify_runner.start(
                    targets=body.get("targets") or [],
                    engine=str(body.get("engine") or "fast"),
                    device_serial=str(body.get("device_serial") or ""),
                    ask_mode=str(body.get("ask_mode") or "always"),
                )
                self._send_json(res, status=200 if res.get("ok") else 400)
                return
            if path == "/api/verify/decide":
                body = self._read_json()
                env = _load_env_file(ctx.project_root / ".env")
                webhook = str(body.get("webhook_url") or env.get("DISCORD_WEBHOOK_URL") or "").strip()
                tester = str(body.get("tester_name") or env.get("TESTER_NAME") or "QA").strip()
                res = ctx.verify_runner.decide(
                    verdict=str(body.get("verdict") or ""),
                    note=str(body.get("note") or ""),
                    notify_discord=bool(body.get("notify_discord", False)),
                    webhook_url=webhook,
                    tester_name=tester,
                )
                self._send_json(res, status=200 if res.get("ok") else 400)
                return
            if path == "/api/verify/rerun":
                res = ctx.verify_runner.rerun_current()
                self._send_json(res, status=200 if res.get("ok") else 400)
                return
            if path == "/api/verify/recapture":
                res = ctx.verify_runner.recapture_screenshot()
                self._send_json(res, status=200 if res.get("ok") else 400)
                return
            if path == "/api/verify/stop":
                self._send_json(ctx.verify_runner.stop())
                return
            if path == "/api/verify/send-summary":
                body = self._read_json()
                env = _load_env_file(ctx.project_root / ".env")
                webhook = str(body.get("webhook_url") or env.get("DISCORD_WEBHOOK_URL") or "").strip()
                tester = str(body.get("tester_name") or env.get("TESTER_NAME") or "QA").strip()
                res = ctx.verify_runner.send_summary_discord(
                    webhook_url=webhook,
                    tester_name=tester,
                )
                self._send_json(res, status=200 if res.get("ok") else 400)
                return
            if path == "/api/recordings/pull":
                body = self._read_json()
                pkg = str(body.get("package") or "").strip()
                if not pkg:
                    self._send_json({"ok": False, "error": "Cần nhập Android package ID"}, status=400)
                    return
                try:
                    prev_cwd = os.getcwd()
                    os.chdir(ctx.project_root)
                    try:
                        pulled = pull_latest_session(pkg, device=body.get("device") or None)
                    finally:
                        os.chdir(prev_cwd)
                    self._send_json({"ok": True, "path": str(pulled)})
                except Exception as exc:
                    self._send_json({"ok": False, "error": str(exc)}, status=400)
                return
            if path == "/api/recordings/upload":
                body = self._read_json()
                raw_session = body.get("session")
                if not isinstance(raw_session, dict):
                    self._send_json({"ok": False, "error": "Dữ liệu JSON không hợp lệ"}, status=400)
                    return
                ts = time.strftime("%Y%m%d_%H%M%S")
                name = re.sub(r"[^a-zA-Z0-9_]+", "_", str(raw_session.get("sessionName") or "uploaded"))[:40]
                out_dir = ctx.recordings_dir / f"{ts}_{name}"
                out_dir.mkdir(parents=True, exist_ok=True)
                sf = out_dir / "session.json"
                sf.write_text(json.dumps(raw_session, ensure_ascii=False, indent=2), encoding="utf-8")
                self._send_json({"ok": True, "id": str(sf.relative_to(ctx.recordings_dir))})
                return
            if path == "/api/recordings/convert":
                body = self._read_json()
                rec_id = str(body.get("id") or "")
                out_rel = str(body.get("output_rel") or "").strip().lstrip("/")
                if not rec_id or not out_rel.endswith(".yaml"):
                    self._send_json({"ok": False, "error": "Cần chọn session và tên file .yaml đích"}, status=400)
                    return
                src = (ctx.recordings_dir / rec_id).resolve()
                dst = (ctx.project_root / out_rel).resolve()
                if not str(src).startswith(str(ctx.recordings_dir.resolve())) or not src.is_file():
                    self._send_json({"ok": False, "error": "Session không tồn tại"}, status=404)
                    return
                if not str(dst).startswith(str(ctx.project_root.resolve())):
                    self._send_json({"ok": False, "error": "Đường dẫn đích không hợp lệ"}, status=400)
                    return
                data = json.loads(src.read_text(encoding="utf-8"))
                yaml_text = convert_session_to_yaml(data)
                dst.parent.mkdir(parents=True, exist_ok=True)
                dst.write_text(yaml_text, encoding="utf-8")
                if bool(body.get("mark_failed", False)):
                    _append_failed_case(ctx.project_root, dst.name)
                rel_out = str(dst.relative_to(ctx.project_root))
                verify_res = None
                if bool(body.get("run_verify", False)):
                    verify_res = ctx.verify_runner.start(
                        targets=[rel_out],
                        engine=str(body.get("engine") or "fast"),
                        device_serial=str(body.get("device_serial") or ""),
                        ask_mode="always",
                    )
                self._send_json(
                    {
                        "ok": True,
                        "output": rel_out,
                        "yaml": yaml_text,
                        "verify": verify_res,
                    }
                )
                return
            if path == "/api/flows/upload-yaml":
                body = self._read_json()
                filename = re.sub(
                    r"[^a-zA-Z0-9._-]+",
                    "_",
                    str(body.get("filename") or "bug_repro.yaml"),
                )
                if not filename.endswith((".yaml", ".yml")):
                    filename = f"{filename}.yaml"
                content = str(body.get("content") or "").strip()
                if not content:
                    self._send_json({"ok": False, "error": "Nội dung YAML đang trống"}, status=400)
                    return
                suite = re.sub(
                    r"[^a-zA-Z0-9_-]+",
                    "_",
                    str(body.get("suite") or "bug_repro"),
                ) or "bug_repro"
                dst = (ctx.project_root / "flows" / suite / filename).resolve()
                if not str(dst).startswith(str(ctx.project_root.resolve())):
                    self._send_json({"ok": False, "error": "Đường dẫn không hợp lệ"}, status=400)
                    return
                dst.parent.mkdir(parents=True, exist_ok=True)
                dst.write_text(content + "\n", encoding="utf-8")
                if bool(body.get("mark_failed", True)):
                    _append_failed_case(ctx.project_root, dst.name)
                rel_out = str(dst.relative_to(ctx.project_root))
                verify_res = None
                if bool(body.get("run_verify", False)):
                    verify_res = ctx.verify_runner.start(
                        targets=[rel_out],
                        engine=str(body.get("engine") or "fast"),
                        device_serial=str(body.get("device_serial") or ""),
                        ask_mode="always",
                    )
                self._send_json({"ok": True, "output": rel_out, "verify": verify_res})
                return
            if path == "/api/lint":
                body = self._read_json()
                self._send_json(
                    audit_project_flows(
                        ctx.project_root,
                        app_repo=ctx.app_repo,
                        suite_filter=str(body.get("suite") or "").strip(),
                    )
                )
                return
            if path == "/api/settings":
                body = self._read_json()
                updates = body.get("env")
                if not isinstance(updates, dict):
                    self._send_json({"ok": False, "error": "Invalid payload"}, status=400)
                    return
                _save_env_file(ctx.project_root / ".env", {str(k): str(v) for k, v in updates.items()})
                self._send_json({"ok": True})
                return
            if path == "/api/settings/ping-discord":
                body = self._read_json()
                url = str(body.get("webhook_url") or "").strip()
                tester = str(body.get("tester_name") or "QA").strip()
                if not url:
                    self._send_json({"ok": False, "error": "Chưa nhập DISCORD_WEBHOOK_URL"}, status=400)
                    return
                req = urllib.request.Request(
                    url,
                    data=json.dumps({"content": f"✅ **Ping thành công từ Autotest Control Panel!** Tester: `{tester}`"}).encode(),
                    headers={"Content-Type": "application/json"},
                    method="POST",
                )
                try:
                    with urllib.request.urlopen(req, timeout=15) as resp:
                        self._send_json({"ok": 200 <= resp.status < 300, "status": resp.status})
                except urllib.error.URLError as exc:
                    self._send_json({"ok": False, "error": str(exc)}, status=400)
                return
            self.send_error(HTTPStatus.NOT_FOUND)

    return Handler


def main() -> int:
    parser = argparse.ArgumentParser(description="autotest_kit Web Control Panel")
    parser.add_argument("--project", default=str(Path.cwd()), help="Path to autotest project directory")
    parser.add_argument("--app-repo", default="", help="Optional path to Flutter app repo for AutoTestIds checks")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--no-browser", action="store_true")
    args = parser.parse_args()

    ctx = DashboardContext(
        project_root=Path(args.project),
        app_repo=Path(args.app_repo) if args.app_repo else None,
    )
    server = ThreadingHTTPServer((args.host, args.port), make_handler(ctx))
    url = f"http://{args.host}:{args.port}"
    print(f"Autotest Control Panel running at {url}")
    print(f"  Project : {ctx.project_root}")
    if ctx.app_repo:
        print(f"  App Repo: {ctx.app_repo}")
    if not args.no_browser:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down Control Panel...")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
