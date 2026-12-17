#!/usr/bin/env python3
"""Subprocess lifecycle & SSE log streaming for test runs."""
from __future__ import annotations

import queue
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path
from typing import Any


class RunManager:
    """Manages one active test run subprocess and fans out log lines via SSE."""

    def __init__(self, project_root: Path) -> None:
        self.project_root = project_root
        self._lock = threading.Lock()
        self._proc: subprocess.Popen[str] | None = None
        self._status: str = "idle"
        self._command: list[str] = []
        self._started_at: float = 0.0
        self._exit_code: int | None = None
        self._logs: list[str] = []
        self._subscribers: list[queue.Queue[str]] = []

    def state(self) -> dict[str, Any]:
        with self._lock:
            return {
                "status": self._status,
                "command": " ".join(self._command),
                "started_at": self._started_at,
                "exit_code": self._exit_code,
                "log_count": len(self._logs),
            }

    def subscribe(self) -> tuple[list[str], queue.Queue[str]]:
        q: queue.Queue[str] = queue.Queue(maxsize=500)
        with self._lock:
            backlog = list(self._logs[-200:])
            self._subscribers.append(q)
        return backlog, q

    def unsubscribe(self, q: queue.Queue[str]) -> None:
        with self._lock:
            if q in self._subscribers:
                self._subscribers.remove(q)

    def _emit(self, line: str) -> None:
        with self._lock:
            self._logs.append(line)
            if len(self._logs) > 4000:
                self._logs = self._logs[-2500:]
            subs = list(self._subscribers)
        for q in subs:
            try:
                q.put_nowait(line)
            except queue.Full:
                pass

    def start(
        self,
        *,
        targets: list[str],
        engine: str,
        mode: str,
        device_type: str,
        retry_failed: bool,
    ) -> dict[str, Any]:
        with self._lock:
            if self._proc is not None and self._proc.poll() is None:
                return {"ok": False, "error": "Đang có 1 phiên chạy test khác!"}

        flow_args: list[str] = []
        if retry_failed:
            fc = self.project_root / "failed_cases.txt"
            if fc.is_file():
                for ln in fc.read_text(encoding="utf-8", errors="ignore").splitlines():
                    name = ln.strip()
                    if not name:
                        continue
                    matches = list((self.project_root / "flows").rglob(name))
                    if matches:
                        flow_args.append(str(matches[0].relative_to(self.project_root)))
        else:
            for t in targets:
                clean = t.strip().lstrip("/")
                if clean and (self.project_root / clean).exists():
                    flow_args.append(clean)

        if not flow_args:
            return {"ok": False, "error": "Không tìm thấy flow/suite nào hợp lệ để chạy."}

        cmd = self._build_command(
            flow_args=flow_args,
            engine=engine,
            mode=mode,
            device_type=device_type,
        )
        if not cmd:
            return {"ok": False, "error": "Không tìm thấy runner script trong project."}

        with self._lock:
            self._logs = []
            self._command = cmd
            self._status = "running"
            self._started_at = time.time()
            self._exit_code = None

        self._emit(f"$ {' '.join(cmd)}")
        try:
            proc = subprocess.Popen(
                cmd,
                cwd=str(self.project_root),
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                bufsize=1,
            )
        except OSError as exc:
            with self._lock:
                self._status = "failed"
                self._exit_code = -1
            self._emit(f"[ERROR] Không thể khởi chạy: {exc}")
            return {"ok": False, "error": str(exc)}

        with self._lock:
            self._proc = proc

        threading.Thread(target=self._pump, args=(proc,), daemon=True).start()
        return {"ok": True, "command": " ".join(cmd)}

    def _build_command(
        self,
        *,
        flow_args: list[str],
        engine: str,
        mode: str,
        device_type: str,
    ) -> list[str]:
        if engine == "droidsim":
            runner_bin = shutil.which("maestro-runner") or "maestro-runner"
            return [runner_bin, "--start-droidsim", "test", *flow_args]
        parallel = self.project_root / "scripts" / "parallel_runner.py"
        if engine == "maestro":
            if parallel.is_file():
                return [
                    sys.executable,
                    str(parallel),
                    *flow_args,
                    "--engine",
                    "maestro",
                    "--mode",
                    mode,
                    "--device-type",
                    device_type,
                ]
            return ["maestro", "test", *flow_args]
        if parallel.is_file():
            return [
                sys.executable,
                str(parallel),
                *flow_args,
                "--mode",
                mode,
                "--device-type",
                device_type,
            ]
        fast = self.project_root / "scripts" / "fast_yaml_runner.py"
        if fast.is_file():
            return [sys.executable, str(fast), *flow_args]
        return []

    def _pump(self, proc: subprocess.Popen[str]) -> None:
        assert proc.stdout is not None
        for line in proc.stdout:
            self._emit(line.rstrip("\n"))
        code = proc.wait()
        with self._lock:
            self._exit_code = code
            self._status = "passed" if code == 0 else "failed"
        self._emit(f"=== FINISHED (exit={code}) ===")

    def stop(self) -> dict[str, Any]:
        with self._lock:
            proc = self._proc
        if proc is None or proc.poll() is not None:
            return {"ok": True, "message": "Không có phiên chạy nào đang hoạt động."}
        proc.terminate()
        try:
            proc.wait(timeout=4)
        except subprocess.TimeoutExpired:
            proc.kill()
        self._emit("=== STOPPED BY USER ===")
        return {"ok": True, "message": "Đã dừng phiên chạy test."}
