#!/usr/bin/env python3
"""ADB device discovery and form-factor detection (phone vs tablet)."""
from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any


def find_adb() -> str:
    env_adb = os.environ.get("ADB_PATH")
    if env_adb and Path(env_adb).exists():
        return env_adb
    which_adb = shutil.which("adb")
    if which_adb:
        return which_adb
    for candidate in (
        Path("/Volumes/c/dev_tools/Library_Android/sdk/platform-tools/adb"),
        Path.home() / "Library/Android/sdk/platform-tools/adb",
        Path(os.environ.get("LOCALAPPDATA", ""))
        / "Android/Sdk/platform-tools/adb.exe",
    ):
        if candidate.exists():
            return str(candidate)
    return "adb"


def discover_devices() -> list[dict[str, Any]]:
    adb = find_adb()
    devices: list[dict[str, Any]] = []
    try:
        res = subprocess.run(
            [adb, "devices", "-l"],
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        for line in (res.stdout or "").splitlines()[1:]:
            parts = line.strip().split()
            if len(parts) < 2 or parts[1] != "device":
                continue
            serial = parts[0]
            model = ""
            for p in parts[2:]:
                if p.startswith("model:"):
                    model = p.split(":", 1)[1]
            form = "phone"
            resolution = ""
            try:
                sz = subprocess.run(
                    [adb, "-s", serial, "shell", "wm", "size"],
                    capture_output=True,
                    text=True,
                    timeout=3,
                    check=False,
                )
                dn = subprocess.run(
                    [adb, "-s", serial, "shell", "wm", "density"],
                    capture_output=True,
                    text=True,
                    timeout=3,
                    check=False,
                )
                m_sz = re.findall(r"(\d+)x(\d+)", sz.stdout or "")
                m_dn = re.findall(r"(\d+)", dn.stdout or "")
                if m_sz:
                    w, h = int(m_sz[-1][0]), int(m_sz[-1][1])
                    resolution = f"{w}x{h}"
                    if m_dn:
                        dens = int(m_dn[-1])
                        if dens > 0 and min(w, h) * 160.0 / dens >= 600.0:
                            form = "tablet"
            except Exception:
                pass
            devices.append(
                {
                    "serial": serial,
                    "model": model or serial,
                    "kind": "emulator" if serial.startswith("emulator-") else "device",
                    "form_factor": form,
                    "resolution": resolution,
                }
            )
    except Exception:
        pass
    return devices
