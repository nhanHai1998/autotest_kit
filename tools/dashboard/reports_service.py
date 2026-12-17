#!/usr/bin/env python3
"""
Reports & Flaky Test Analytics Reader for `autotest_kit` Control Panel.

Reads existing `reports/` directories (supporting both `parallel_*/report.json`
and `full_*/summary.json`) without modifying any files.
"""
from __future__ import annotations

import json
from collections import defaultdict
from pathlib import Path
from typing import Any


def list_reports(project_root: Path, limit: int = 60) -> dict[str, Any]:
    reports_dir = project_root / "reports"
    if not reports_dir.is_dir():
        return {"runs": [], "flaky_cases": [], "total_runs_found": 0}

    run_dirs = sorted(
        (d for d in reports_dir.iterdir() if d.is_dir() and d.name != "discord"),
        key=lambda p: p.stat().st_mtime,
        reverse=True,
    )

    runs: list[dict[str, Any]] = []
    case_outcomes: dict[str, dict[str, int]] = defaultdict(
        lambda: {"pass": 0, "fail": 0}
    )

    for rd in run_dirs[:limit]:
        rj = rd / "report.json"
        sj = rd / "summary.json"
        if rj.is_file():
            try:
                data = json.loads(rj.read_text(encoding="utf-8"))
            except Exception:
                continue
            summary = data.get("summary") or {}
            total = int(summary.get("total", 0))
            passed = int(summary.get("passed", 0))
            failed = int(summary.get("failed", 0))
            pass_rate = float(
                summary.get("pass_rate", (passed * 100.0 / total) if total else 0.0)
            )
            runs.append(
                {
                    "run_id": data.get("run_id") or rd.name,
                    "kind": "parallel",
                    "generated_at": data.get("generated_at", ""),
                    "devices": data.get("devices") or [],
                    "total": total,
                    "passed": passed,
                    "failed": failed,
                    "pass_rate": round(pass_rate, 1),
                    "elapsed_sec": round(float(summary.get("wall_time_sec", 0.0)), 1),
                }
            )
            for c in data.get("cases") or []:
                cname = c.get("name", "")
                if not cname:
                    continue
                if str(c.get("status", "")).upper() == "PASS":
                    case_outcomes[cname]["pass"] += 1
                else:
                    case_outcomes[cname]["fail"] += 1
        elif sj.is_file():
            try:
                data = json.loads(sj.read_text(encoding="utf-8"))
            except Exception:
                continue
            total = int(data.get("total", 0))
            passed = int(data.get("passed", 0))
            failed = int(data.get("failed", 0))
            runs.append(
                {
                    "run_id": rd.name,
                    "kind": "batch",
                    "generated_at": str(data.get("run_ts", "")),
                    "devices": data.get("devices") or [],
                    "total": total,
                    "passed": passed,
                    "failed": failed,
                    "pass_rate": round((passed * 100.0 / total) if total else 0.0, 1),
                    "elapsed_sec": round(float(data.get("elapsed_s", 0.0)), 1),
                }
            )

    flaky: list[dict[str, Any]] = []
    for name, counts in case_outcomes.items():
        p_cnt, f_cnt = counts["pass"], counts["fail"]
        if p_cnt > 0 and f_cnt > 0:
            flaky.append(
                {
                    "name": name,
                    "pass": p_cnt,
                    "fail": f_cnt,
                    "total": p_cnt + f_cnt,
                    "fail_rate": round(f_cnt * 100.0 / (p_cnt + f_cnt), 1),
                }
            )
    flaky.sort(key=lambda x: (-x["fail"], -x["total"]))

    return {
        "total_runs_found": len(run_dirs),
        "runs": runs,
        "flaky_cases": flaky[:25],
    }


def get_run_detail(project_root: Path, run_id: str) -> dict[str, Any] | None:
    safe_id = Path(run_id).name
    rd = project_root / "reports" / safe_id
    if not rd.is_dir():
        return None

    rj = rd / "report.json"
    if rj.is_file():
        data = json.loads(rj.read_text(encoding="utf-8"))
        cases = []
        for c in data.get("cases") or []:
            log_path_str = c.get("log_file") or ""
            log_name = Path(log_path_str).name if log_path_str else ""
            api_errors: list[str] = []
            ui_errors: list[str] = []
            tail_error = ""
            log_file = rd / log_name if log_name else None
            if log_file and log_file.is_file():
                lines = log_file.read_text(
                    encoding="utf-8", errors="ignore"
                ).splitlines()
                for ln in lines:
                    if "[AUTOTEST_API_ERROR]" in ln:
                        api_errors.append(ln.strip())
                    elif "[AUTOTEST_UI_ERROR]" in ln:
                        ui_errors.append(ln.strip())
                for ln in reversed(lines):
                    s = ln.strip()
                    if s and (
                        "RuntimeError:" in s
                        or "AssertionError:" in s
                        or "ERROR" in s
                        or "timeout" in s.lower()
                    ):
                        tail_error = s
                        break
            cases.append(
                {
                    "name": c.get("name", ""),
                    "device": c.get("device", ""),
                    "status": c.get("status", ""),
                    "elapsed_sec": c.get("elapsed_sec", 0),
                    "log_name": log_name,
                    "api_errors": api_errors[:10],
                    "ui_errors": ui_errors[:10],
                    "tail_error": tail_error,
                }
            )
        screenshots = sorted(
            f.name for f in rd.iterdir() if f.suffix.lower() in (".png", ".jpg")
        )
        return {
            "run_id": safe_id,
            "kind": "parallel",
            "generated_at": data.get("generated_at", ""),
            "devices": data.get("devices") or [],
            "summary": data.get("summary") or {},
            "cases": cases,
            "screenshots": screenshots,
        }

    sj = rd / "summary.json"
    if sj.is_file():
        data = json.loads(sj.read_text(encoding="utf-8"))
        return {
            "run_id": safe_id,
            "kind": "batch",
            "summary": data,
            "batches": data.get("batches") or [],
            "cases": [],
            "screenshots": [],
        }

    return None


def read_run_log(project_root: Path, run_id: str, log_name: str) -> str | None:
    safe_run = Path(run_id).name
    safe_file = Path(log_name).name
    path = project_root / "reports" / safe_run / safe_file
    if not path.is_file():
        return None
    text = path.read_text(encoding="utf-8", errors="ignore")
    if len(text) > 120_000:
        return "... [truncated head] ...\n" + text[-120_000:]
    return text
