#!/usr/bin/env python3
"""
Convert an `autotest_kit` `session.json` (downloaded from Discord / Jira or
pulled from an Android device via ADB) into a clean Maestro / Easy POS YAML
flow following dynamic-selector & anti-hardcode rules.

Usage:
  python3 tools/import_recorded_session.py path/to/session.json -o out_flow.yaml
  python3 tools/import_recorded_session.py path/to/session.json --project ../my_autotest --csv
  python3 tools/import_recorded_session.py --pull --package com.example.app --project ../my_autotest --csv
"""
from __future__ import annotations

import argparse
import csv
import io
import json
import re
import subprocess
import sys
import unicodedata
from pathlib import Path
from typing import Any

HARDCODED_SP_RE = re.compile(r"(_sp)\d+$")
NUMERIC_MONEY_RE = re.compile(r"^\s*[\d.,]+\s*₫?\s*$")


def _escape_yaml(text: str) -> str:
    return (
        text.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
    )


def _dynamicize_id(raw_id: str) -> str:
    """Replaces hardcoded product item suffixes like `_sp747` with `_sp.*`."""
    if HARDCODED_SP_RE.search(raw_id):
        return HARDCODED_SP_RE.sub(r"\1.*", raw_id)
    return raw_id


def convert_session_to_yaml(session: dict[str, Any]) -> str:
    app_id = session.get("appId") or "com.example.app"
    case_code = (session.get("caseCode") or "").strip()
    suite_name = (session.get("suiteName") or "recorded").strip()
    expected = (session.get("expectedResult") or "").strip()
    name = session.get("sessionName") or "recorded_flow"
    tester = session.get("testerName") or "QA"
    env = session.get("environment") or "dev"
    steps = session.get("steps") or []
    bugs = session.get("bugs") or []
    apis = session.get("apiEntries") or session.get("apiSummary") or []

    lines: list[str] = [
        f"appId: {app_id}",
        "---",
        f"# Case: {case_code or 'TC_NEW'} | Module: {suite_name} | Title: {name}",
        f"# Tester: {tester} | Env: {env}",
    ]
    if expected:
        lines.append(f"# Expected: {expected}")
    lines.append("")

    capture_seq = 0
    prev_route = ""
    for step in steps:
        action = step.get("actionType", "")
        route = step.get("route", "")
        sem_id = _dynamicize_id(step.get("semanticsId", "") or "")
        label = step.get("fallbackLabel", "") or ""
        text_val = step.get("textValue", "") or ""
        masked = bool(step.get("masked", False))

        if action == "route_change":
            if route and route != prev_route:
                lines.append(f"# --- Screen: {route} ---")
                prev_route = route
            continue

        if action == "bug_mark":
            note = step.get("note", "")
            lines.append(f"# [BUG MARKED] {note}")
            continue

        if action == "swipe":
            lines.append("- scroll")
            continue

        if action == "dismiss_keyboard":
            lines.append("- hideKeyboard")
            continue

        if action == "dismiss_overlay":
            point = step.get("tapPointPercent", "") or ""
            lines.append("# Chạm vùng mờ đóng hộp thoại/popup (hoặc thay bằng - back)")
            if point:
                lines.append("- tapOn:")
                lines.append(f'    point: "{_escape_yaml(point)}"')
            else:
                lines.append("- back")
            continue

        if action == "tap":
            point = step.get("tapPointPercent", "") or ""
            if sem_id:
                lines.append("- tapOn:")
                lines.append(f'    id: "{_escape_yaml(sem_id)}"')
            elif label:
                lines.append(f"# TODO: missing Semantics ID on route {route}")
                lines.append(f'- tapOn: "{_escape_yaml(label)}"')
            elif point:
                lines.append(f"# Chạm vùng trống / đóng popup trên {route}")
                lines.append("- tapOn:")
                lines.append(f'    point: "{_escape_yaml(point)}"')
            continue

        if action == "input":
            val = "${TEST_PASSWORD}" if masked else _escape_yaml(text_val)
            lines.append(f'- inputText: "{val}"')
            continue

        if action == "assert_pin":
            rule = (step.get("assertRule") or "visible").strip()
            expected_val = (step.get("expectedValue") or text_val).strip()
            if rule == "not_visible":
                if sem_id:
                    lines.append("- assertNotVisible:")
                    lines.append(f'    id: "{_escape_yaml(sem_id)}"')
                elif expected_val or label:
                    lines.append(f'- assertNotVisible: "{_escape_yaml(expected_val or label)}"')
            elif rule == "equals" and sem_id and expected_val:
                lines.append(f'# Assert [Khớp chính xác]: "{expected_val}"')
                lines.append("- assertVisible:")
                lines.append(f'    id: "{_escape_yaml(sem_id)}"')
                lines.append(f'    text: "{_escape_yaml(expected_val)}"')
            elif rule == "contains" and sem_id and expected_val:
                lines.append(f'# Assert [Chứa chuỗi]: "{expected_val}"')
                lines.append("- assertVisible:")
                lines.append(f'    id: "{_escape_yaml(sem_id)}"')
                lines.append(f'    text: ".*{_escape_yaml(expected_val)}.*"')
            elif rule == "formula" or (sem_id and NUMERIC_MONEY_RE.match(text_val)):
                capture_seq += 1
                var_name = f"captured_val_{capture_seq}"
                lines.append(
                    f'# Assert [Công thức động]: {expected_val or "verify dynamically"} (recorded: "{text_val}")'
                )
                if sem_id:
                    lines.append("- captureVar:")
                    lines.append(f"    name: {var_name}")
                    lines.append(f'    id: "{_escape_yaml(sem_id)}"')
                elif label:
                    lines.append(f'- assertVisible: "{_escape_yaml(label)}"')
            elif sem_id:
                lines.append("- assertVisible:")
                lines.append(f'    id: "{_escape_yaml(sem_id)}"')
            elif expected_val or label:
                lines.append(f'- assertVisible: "{_escape_yaml(expected_val or label)}"')

    # Emit payload assertions from highlighted fields or automatic violations.
    highlighted: list[dict[str, Any]] = []
    for bug in bugs:
        highlighted.extend(bug.get("highlightedFields") or [])

    if highlighted:
        lines.append("")
        lines.append("# === Regression API Payload Guards (from QA Bug Report) ===")
        for h in highlighted:
            path = h.get("apiPath", "")
            field_path = h.get("fieldPath", "")
            expected = h.get("expectedNote", "")
            actual = h.get("actualValue", "")
            lines.append(
                f"# Guard {path} -> {field_path} (bug actual={actual!r}, expected={expected!r})"
            )
            lines.append("- assertApiPayload:")
            lines.append(f'    pathContains: "{_escape_yaml(path)}"')
            lines.append(f'    field: "{_escape_yaml(field_path)}"')
            if expected:
                lines.append(f'    # expectedNote: "{_escape_yaml(expected)}"')

    violating_apis = [a for a in apis if a.get("payloadViolations")]
    if violating_apis and not highlighted:
        lines.append("")
        lines.append("# === Auto-detected Payload Violations ===")
        for api in violating_apis:
            for v in api.get("payloadViolations") or []:
                lines.append(
                    f"# {api.get('method')} {api.get('path')} -> "
                    f"[{v.get('fieldPath')}] {v.get('message')}"
                )

    return "\n".join(lines) + "\n"


def pull_latest_session(package_id: str, device: str | None = None) -> Path:
    base_cmd = ["adb"] + (["-s", device] if device else [])
    remote_root = f"/sdcard/Android/data/{package_id}/files/autotest_recordings"
    ls_cmd = base_cmd + ["shell", f"ls -1t {remote_root} 2>/dev/null | head -n 1"]
    res = subprocess.run(ls_cmd, capture_output=True, text=True, check=False)
    latest = (res.stdout or "").strip()
    if not latest:
        raise RuntimeError(
            f"No recorded sessions found under {remote_root} on device."
        )
    local_dir = Path("autotest_recordings") / latest
    local_dir.mkdir(parents=True, exist_ok=True)
    pull_cmd = base_cmd + ["pull", f"{remote_root}/{latest}/session.json", str(local_dir / "session.json")]
    subprocess.run(pull_cmd, check=True)
    return local_dir / "session.json"


def convert_session_to_excel_csv(session: dict[str, Any]) -> str:
    """Exports recorded steps to UTF-8 BOM CSV ready for Microsoft Excel."""
    buf = io.StringIO()
    buf.write("\ufeff")
    writer = csv.writer(buf)
    writer.writerow(
        [
            "Ma_TC",
            "Module",
            "Ten_Kich_Ban",
            "STT",
            "Man_Hinh",
            "Hanh_Dong",
            "Semantics_ID",
            "Nhan_Hien_Thi",
            "Du_Lieu_Nhap",
            "Thieu_ID",
            "Ky_Vong",
            "Ghi_Chu",
        ]
    )
    code = (session.get("caseCode") or "TC_NEW").strip()
    suite = (session.get("suiteName") or "recorded").strip()
    title = (session.get("sessionName") or "").strip()
    expected = (session.get("expectedResult") or "").strip()
    steps = session.get("steps") or []
    for idx, step in enumerate(steps, 1):
        val = "${TEST_PASSWORD}" if step.get("masked") else (step.get("textValue") or "")
        writer.writerow(
            [
                code,
                suite,
                title,
                step.get("stepIndex") or idx,
                step.get("route") or "",
                step.get("actionType") or "",
                _dynamicize_id(step.get("semanticsId") or ""),
                step.get("fallbackLabel") or "",
                val,
                "CO" if step.get("missingTestId") else "KHONG",
                expected if idx == len(steps) else "",
                step.get("note") or "",
            ]
        )
    return buf.getvalue()


def _slugify_ascii(text: str) -> str:
    folded = text.replace("đ", "d").replace("Đ", "D")
    folded = unicodedata.normalize("NFKD", folded).encode("ascii", "ignore").decode("ascii")
    return re.sub(r"[^A-Za-z0-9_-]+", "_", folded).strip("_")


def resolve_standard_yaml_path(project_root: Path, session: dict[str, Any]) -> Path:
    rec = (session.get("recommendedYamlPath") or "").strip().lstrip("/")
    if rec.endswith(".yaml"):
        return project_root / rec
    suite = _slugify_ascii(session.get("suiteName") or "recorded").lower() or "recorded"
    code = _slugify_ascii(session.get("caseCode") or "").upper()
    name = _slugify_ascii(session.get("sessionName") or "flow").lower()
    stem = f"{code}_{name}" if code and name else (code or name or "TC_RECORDED")
    return project_root / "flows" / suite / "cases" / f"{stem[:60]}.yaml"


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Convert autotest_kit session.json into a clean YAML flow (+ Excel CSV)."
    )
    parser.add_argument("session_json", nargs="?", help="Path to session.json")
    parser.add_argument("--pull", action="store_true", help="Pull latest session via ADB")
    parser.add_argument("--package", default="", help="Android package ID for --pull")
    parser.add_argument("--device", default=None, help="ADB serial for --pull")
    parser.add_argument("--project", default="", help="Target autotest project root (auto-places into flows/<module>/cases/)")
    parser.add_argument("--csv", action="store_true", help="Also export UTF-8 BOM Excel .csv next to output or under excel_specs/")
    parser.add_argument("-o", "--output", default="", help="Explicit output .yaml file path")
    args = parser.parse_args()

    if args.pull:
        if not args.package:
            print("ERROR: --package is required with --pull", file=sys.stderr)
            return 2
        session_path = pull_latest_session(args.package, device=args.device)
    elif args.session_json:
        session_path = Path(args.session_json)
    else:
        print("ERROR: provide session.json or use --pull", file=sys.stderr)
        return 2

    data = json.loads(session_path.read_text(encoding="utf-8"))
    yaml_text = convert_session_to_yaml(data)

    if args.output:
        out_path = Path(args.output)
    elif args.project:
        out_path = resolve_standard_yaml_path(Path(args.project), data)
    else:
        print("ERROR: specify either -o <out.yaml> or --project <autotest_dir>", file=sys.stderr)
        return 2

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(yaml_text, encoding="utf-8")
    print(f"Exported standard YAML flow -> {out_path}")

    if args.csv:
        csv_text = convert_session_to_excel_csv(data)
        csv_path = (
            Path(args.project) / "excel_specs" / f"{out_path.stem}_steps.csv"
            if args.project and not args.output
            else out_path.with_name(f"{out_path.stem}_steps.csv")
        )
        csv_path.parent.mkdir(parents=True, exist_ok=True)
        csv_path.write_text(csv_text, encoding="utf-8")
        print(f"Exported Excel CSV          -> {csv_path}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
