#!/usr/bin/env python3
"""Interactive Guided Replay & Tester Verification Runner.

Runs selected YAML test cases sequentially on a connected Android device /
emulator, captures a live screenshot after each case, and pauses to ask the
Tester: "Đúng rồi (PASS)" vs "Chưa đúng (FAIL)" vs "Chạy lại" vs "Bỏ qua".
"""
from __future__ import annotations

import json
import mimetypes
import os
import re
import shutil
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path
from typing import Any

from device_discovery import find_adb


def _extract_expected_hint(yaml_path: Path) -> str:
    """Extracts human-readable expected-result hints from YAML comments or asserts."""
    if not yaml_path.is_file():
        return ""
    hints: list[str] = []
    asserts: list[str] = []
    try:
        for raw in yaml_path.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw.strip()
            if line.startswith("#"):
                body = line.lstrip("#").strip()
                lower = body.lower()
                if any(
                    k in lower
                    for k in (
                        "expected",
                        "kết quả",
                        "mục tiêu",
                        "verify",
                        "kiểm tra",
                        "pass khi",
                    )
                ):
                    hints.append(body)
            elif line.startswith("- assertVisible:") or line.startswith("- assertNotVisible:"):
                asserts.append(line.lstrip("- ").strip())
            if len(hints) >= 3 and len(asserts) >= 3:
                break
    except OSError:
        return ""
    if hints:
        return " | ".join(hints[:3])
    if asserts:
        return "Assert trong flow: " + "; ".join(asserts[:3])
    return ""


def _capture_adb_screenshot(out_file: Path, device_serial: str = "") -> bool:
    """Captures a live PNG screenshot via `adb exec-out screencap -p`."""
    adb = find_adb()
    cmd = [adb]
    if device_serial:
        cmd.extend(["-s", device_serial])
    cmd.extend(["exec-out", "screencap", "-p"])
    try:
        res = subprocess.run(cmd, capture_output=True, timeout=10, check=False)
        data = res.stdout or b""
        if res.returncode == 0 and data.startswith(b"\x89PNG"):
            out_file.parent.mkdir(parents=True, exist_ok=True)
            out_file.write_bytes(data)
            return True
    except Exception:
        pass
    return False


def _post_discord_multipart(
    *,
    webhook_url: str,
    content: str,
    image_path: Path | None = None,
) -> tuple[bool, str]:
    """Posts a message (with optional PNG attachment) to Discord using stdlib."""
    url = webhook_url.strip()
    if not url:
        return False, "Chưa có Discord Webhook URL"

    if image_path is None or not image_path.is_file():
        payload = json.dumps({"content": content}, ensure_ascii=False).encode("utf-8")
        req = urllib.request.Request(
            url,
            data=payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
    else:
        boundary = f"----AutoTestVerify{uuid.uuid4().hex}"
        parts: list[bytes] = []
        payload_json = json.dumps({"content": content}, ensure_ascii=False).encode("utf-8")
        parts.append(
            (
                f"--{boundary}\r\n"
                f'Content-Disposition: form-data; name="payload_json"\r\n'
                f"Content-Type: application/json\r\n\r\n"
            ).encode("utf-8")
            + payload_json
            + b"\r\n"
        )
        ctype = mimetypes.guess_type(str(image_path))[0] or "image/png"
        parts.append(
            (
                f"--{boundary}\r\n"
                f'Content-Disposition: form-data; name="files[0]"; filename="{image_path.name}"\r\n'
                f"Content-Type: {ctype}\r\n\r\n"
            ).encode("utf-8")
            + image_path.read_bytes()
            + b"\r\n"
        )
        parts.append(f"--{boundary}--\r\n".encode("utf-8"))
        body = b"".join(parts)
        req = urllib.request.Request(
            url,
            data=body,
            headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
            method="POST",
        )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            ok = 200 <= resp.status < 300
            return ok, f"Discord HTTP {resp.status}"
    except urllib.error.URLError as exc:
        return False, str(exc)


class GuidedVerifyRunner:
    """Runs selected test cases one by one and pauses for Tester verification."""

    def __init__(self, project_root: Path, log_callback: Any | None = None) -> None:
        self.project_root = project_root.resolve()
        self._log_cb = log_callback
        self.verify_dir = self.project_root / ".autotest_verify"
        self.verify_dir.mkdir(parents=True, exist_ok=True)

        self._lock = threading.Lock()
        self._proc: subprocess.Popen[str] | None = None
        self._session_id: str = ""
        self._status: str = "idle"  # idle | running_case | waiting_tester | completed | stopped
        self._engine: str = "fast"
        self._device_serial: str = ""
        self._ask_mode: str = "always"  # always | on_fail
        self._cases: list[str] = []
        self._current_index: int = -1
        self._current_auto_status: str = ""
        self._current_exit_code: int | None = None
        self._current_elapsed: float = 0.0
        self._current_expected: str = ""
        self._current_screenshot: str = ""
        self._current_logs: list[str] = []
        self._results: list[dict[str, Any]] = []
        self._stop_requested: bool = False

    def _emit(self, line: str) -> None:
        if self._log_cb is not None:
            try:
                self._log_cb(line)
            except Exception:
                pass

    def _expand_targets(self, targets: list[str]) -> list[str]:
        expanded: list[str] = []
        seen: set[str] = set()
        for raw in targets:
            clean = raw.strip().lstrip("/")
            if not clean:
                continue
            target_path = (self.project_root / clean).resolve()
            if not str(target_path).startswith(str(self.project_root.resolve())):
                continue
            if target_path.is_file() and target_path.suffix in (".yaml", ".yml"):
                rel = str(target_path.relative_to(self.project_root))
                if rel not in seen:
                    seen.add(rel)
                    expanded.append(rel)
            elif target_path.is_dir():
                for f in sorted(target_path.rglob("*.yaml")):
                    rel = str(f.relative_to(self.project_root))
                    if rel not in seen:
                        seen.add(rel)
                        expanded.append(rel)
        return expanded

    def state(self) -> dict[str, Any]:
        with self._lock:
            current_case = (
                self._cases[self._current_index]
                if 0 <= self._current_index < len(self._cases)
                else ""
            )
            passed = sum(1 for r in self._results if r["verdict"] == "pass")
            failed = sum(1 for r in self._results if r["verdict"] == "fail")
            skipped = sum(1 for r in self._results if r["verdict"] == "skip")
            return {
                "session_id": self._session_id,
                "status": self._status,
                "engine": self._engine,
                "device_serial": self._device_serial,
                "ask_mode": self._ask_mode,
                "total": len(self._cases),
                "current_index": self._current_index,
                "current_case": current_case,
                "cases": list(self._cases),
                "current_auto_status": self._current_auto_status,
                "current_exit_code": self._current_exit_code,
                "current_elapsed_sec": round(self._current_elapsed, 1),
                "current_expected": self._current_expected,
                "current_screenshot_url": (
                    f"/api/verify/screenshot/{self._current_screenshot}"
                    if self._current_screenshot
                    else ""
                ),
                "current_logs": list(self._current_logs[-60:]),
                "summary": {"passed": passed, "failed": failed, "skipped": skipped},
                "results": list(self._results),
            }

    def start(
        self,
        *,
        targets: list[str],
        engine: str = "fast",
        device_serial: str = "",
        ask_mode: str = "always",
    ) -> dict[str, Any]:
        cases = self._expand_targets(targets)
        if not cases:
            return {
                "ok": False,
                "error": "Hãy chọn ít nhất 1 test case (.yaml) hoặc suite để chạy kiểm tra.",
            }
        with self._lock:
            if self._status == "running_case":
                return {"ok": False, "error": "Đang chạy 1 case khác, hãy chờ hoặc bấm Dừng."}
            self._session_id = time.strftime("%Y%m%d_%H%M%S")
            self._engine = engine or "fast"
            self._device_serial = device_serial.strip()
            self._ask_mode = ask_mode if ask_mode in ("always", "on_fail") else "always"
            self._cases = cases
            self._current_index = 0
            self._results = []
            self._stop_requested = False
            self._status = "running_case"

        self._launch_current_case()
        return {"ok": True, "state": self.state()}

    def _build_single_case_cmd(self, case_rel: str) -> list[str]:
        if self._engine == "droidsim":
            runner_bin = shutil.which("maestro-runner") or "maestro-runner"
            cmd = [runner_bin, "--start-droidsim", "test", case_rel]
            return cmd
        if self._engine == "maestro":
            cmd = ["maestro"]
            if self._device_serial:
                cmd.extend(["--device", self._device_serial])
            cmd.extend(["test", case_rel])
            return cmd
        fast = self.project_root / "scripts" / "fast_yaml_runner.py"
        if fast.is_file():
            if self._device_serial:
                return [sys.executable, str(fast), self._device_serial, case_rel]
            return [sys.executable, str(fast), case_rel]
        cmd = ["maestro"]
        if self._device_serial:
            cmd.extend(["--device", self._device_serial])
        cmd.extend(["test", case_rel])
        return cmd

    def _launch_current_case(self) -> None:
        with self._lock:
            if self._stop_requested or self._current_index >= len(self._cases):
                self._finish_locked()
                return
            case_rel = self._cases[self._current_index]
            self._status = "running_case"
            self._current_auto_status = ""
            self._current_exit_code = None
            self._current_elapsed = 0.0
            self._current_expected = _extract_expected_hint(self.project_root / case_rel)
            self._current_screenshot = ""
            self._current_logs = []

        threading.Thread(
            target=self._run_case_worker,
            args=(case_rel,),
            daemon=True,
        ).start()

    def _run_case_worker(self, case_rel: str) -> None:
        cmd = self._build_single_case_cmd(case_rel)
        env = os.environ.copy()
        env["DISCORD_SUPPRESS"] = "1"
        if self._device_serial:
            env["ANDROID_SERIAL"] = self._device_serial

        t0 = time.time()
        self._emit(f"\n[VERIFY {self._current_index + 1}/{len(self._cases)}] $ {' '.join(cmd)}")
        lines: list[str] = [f"$ {' '.join(cmd)}"]
        code = -1
        try:
            proc = subprocess.Popen(
                cmd,
                cwd=str(self.project_root),
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
            )
            with self._lock:
                self._proc = proc
            assert proc.stdout is not None
            for raw in proc.stdout:
                ln = raw.rstrip("\n")
                lines.append(ln)
                if len(lines) > 400:
                    lines = lines[-300:]
                with self._lock:
                    self._current_logs = list(lines[-80:])
                self._emit(ln)
            code = proc.wait()
        except OSError as exc:
            err_line = f"[ERROR] Không thể chạy lệnh: {exc}"
            lines.append(err_line)
            self._emit(err_line)
            code = -1
        finally:
            with self._lock:
                self._proc = None

        elapsed = time.time() - t0
        auto_status = "passed" if code == 0 else "failed"

        # Capture live screenshot from the device right after the flow finishes.
        shot_name = f"{self._session_id}_c{self._current_index + 1}_{int(time.time())}.png"
        shot_path = self.verify_dir / shot_name
        has_shot = _capture_adb_screenshot(shot_path, device_serial=self._device_serial)

        advance_auto = False
        with self._lock:
            self._current_exit_code = code
            self._current_elapsed = elapsed
            self._current_auto_status = auto_status
            self._current_logs = list(lines[-80:])
            self._current_screenshot = shot_name if has_shot else ""

            if self._stop_requested:
                self._finish_locked()
                return

            if self._ask_mode == "on_fail" and auto_status == "passed":
                self._results.append(
                    {
                        "index": self._current_index + 1,
                        "case": case_rel,
                        "auto_status": auto_status,
                        "verdict": "pass",
                        "note": "Tự động PASS (chế độ chỉ dừng ở case FAIL)",
                        "elapsed_sec": round(elapsed, 1),
                        "screenshot": self._current_screenshot,
                    }
                )
                self._current_index += 1
                advance_auto = True
            else:
                self._status = "waiting_tester"

        if advance_auto:
            self._launch_current_case()
        else:
            self._emit(
                f"=== [WAITING TESTER] {case_rel} (auto={auto_status}, {elapsed:.1f}s) ==="
            )

    def decide(
        self,
        *,
        verdict: str,
        note: str = "",
        notify_discord: bool = False,
        webhook_url: str = "",
        tester_name: str = "QA",
    ) -> dict[str, Any]:
        if verdict not in ("pass", "fail", "skip"):
            return {"ok": False, "error": "Verdict phải là pass, fail hoặc skip."}

        discord_msg = ""
        with self._lock:
            if self._status != "waiting_tester":
                return {"ok": False, "error": "Hiện không có case nào đang chờ Tester xác nhận."}
            case_rel = self._cases[self._current_index]
            shot_name = self._current_screenshot
            auto_status = self._current_auto_status
            elapsed = self._current_elapsed
            tail_logs = list(self._current_logs[-12:])

            entry = {
                "index": self._current_index + 1,
                "case": case_rel,
                "auto_status": auto_status,
                "verdict": verdict,
                "note": note.strip(),
                "elapsed_sec": round(elapsed, 1),
                "screenshot": shot_name,
            }
            self._results.append(entry)
            self._current_index += 1
            done = self._current_index >= len(self._cases)
            if done:
                self._finish_locked()

        if verdict == "fail" and notify_discord and webhook_url.strip():
            shot_path = (self.verify_dir / shot_name) if shot_name else None
            log_snippet = "\n".join(tail_logs[-6:])
            content = (
                f"❌ **TESTER XÁC NHẬN CHƯA ĐẠT (FAIL)**\n"
                f"• **Case:** `{case_rel}`\n"
                f"• **Tester:** `{tester_name or 'QA'}` · **Máy chạy:** `{auto_status.upper()}` ({elapsed:.1f}s)\n"
                f"• **Ghi chú lỗi:** {note.strip() or '(Tester đánh dấu chưa đạt khi kiểm tra lại)'}\n"
                + (f"```text\n{log_snippet[:900]}\n```" if log_snippet else "")
            )
            ok, msg = _post_discord_multipart(
                webhook_url=webhook_url,
                content=content,
                image_path=shot_path,
            )
            discord_msg = f"Discord: {'OK' if ok else 'Lỗi'} ({msg})"

        if not done:
            self._launch_current_case()
        return {"ok": True, "discord": discord_msg, "state": self.state()}

    def rerun_current(self) -> dict[str, Any]:
        with self._lock:
            if self._status != "waiting_tester":
                return {"ok": False, "error": "Chỉ chạy lại được khi đang ở màn hình xác nhận case."}
        self._launch_current_case()
        return {"ok": True, "state": self.state()}

    def recapture_screenshot(self) -> dict[str, Any]:
        with self._lock:
            if self._status != "waiting_tester":
                return {"ok": False, "error": "Không ở trạng thái chờ xác nhận."}
            serial = self._device_serial
            idx = self._current_index
            sid = self._session_id
        shot_name = f"{sid}_c{idx + 1}_{int(time.time())}.png"
        ok = _capture_adb_screenshot(self.verify_dir / shot_name, device_serial=serial)
        if not ok:
            return {"ok": False, "error": "Không chụp được ảnh từ thiết bị ADB."}
        with self._lock:
            self._current_screenshot = shot_name
        return {"ok": True, "state": self.state()}

    def send_summary_discord(self, *, webhook_url: str, tester_name: str = "QA") -> dict[str, Any]:
        st = self.state()
        results = st["results"]
        if not results:
            return {"ok": False, "error": "Chưa có kết quả kiểm tra nào để gửi."}
        s = st["summary"]
        lines = [
            f"📋 **BÁO CÁO CHẠY LẠI & XÁC NHẬN TEST CASE**",
            f"• **Tester:** `{tester_name or 'QA'}` · **Tổng:** {len(results)} case — "
            f"✅ **{s['passed']} Đạt** · ❌ **{s['failed']} Chưa đạt** · ⏭ **{s['skipped']} Bỏ qua**",
            "",
        ]
        for r in results:
            icon = "✅" if r["verdict"] == "pass" else ("❌" if r["verdict"] == "fail" else "⏭")
            note = f" — *{r['note']}*" if r.get("note") else ""
            lines.append(f"{icon} `{r['case']}` ({r['elapsed_sec']}s){note}")
        ok, msg = _post_discord_multipart(
            webhook_url=webhook_url,
            content="\n".join(lines)[:1950],
        )
        return {"ok": ok, "message": msg}

    def stop(self) -> dict[str, Any]:
        with self._lock:
            self._stop_requested = True
            proc = self._proc
        if proc is not None and proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()
        with self._lock:
            self._status = "stopped"
            self._write_failed_cases_locked()
        self._emit("=== [VERIFY STOPPED BY TESTER] ===")
        return {"ok": True, "state": self.state()}

    def _finish_locked(self) -> None:
        self._status = "stopped" if self._stop_requested else "completed"
        self._write_failed_cases_locked()

    def _write_failed_cases_locked(self) -> None:
        failed_names = [
            Path(r["case"]).name for r in self._results if r.get("verdict") == "fail"
        ]
        if not self._results:
            return
        try:
            fc = self.project_root / "failed_cases.txt"
            fc.write_text("\n".join(failed_names) + ("\n" if failed_names else ""), encoding="utf-8")
        except OSError:
            pass
