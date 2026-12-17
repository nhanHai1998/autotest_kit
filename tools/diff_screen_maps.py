#!/usr/bin/env python3
"""
Golden Screen Key Map Baseline & Diff Checker for `autotest_kit`.

Compares a newly captured `*_screen_maps.json` against a saved golden baseline
to catch:
  - Missing Semantics keys / deleted buttons / renamed IDs
  - Missing static UI text lines (even unkeyed ones)
  - Changed static text labels (broken translations, typos, empty text)
  - Newly added keys/texts (informational)

Dynamic placeholders (`<DYNAMIC_ITEM>`, `<NUMBER>`, `<DATETIME>`) are never
flagged for value changes—only for key disappearance.

Usage:
  # 1. Save / merge golden baseline:
  python3 tools/diff_screen_maps.py --baseline screen_maps/baseline.json --current TC_01_screen_maps.json --update-baseline

  # 2. Check new run against baseline (exits 1 if any regression is found):
  python3 tools/diff_screen_maps.py --baseline screen_maps/baseline.json --current new_screen_maps.json
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any

DYNAMIC_TOKENS = {"<DYNAMIC_ITEM>", "<NUMBER>", "<DATETIME>", "<EMPTY>", ""}


def _load_screens(path: Path) -> dict[str, dict[str, Any]]:
    data = json.loads(path.read_text(encoding="utf-8"))
    if isinstance(data, dict) and isinstance(data.get("screens"), dict):
        return data["screens"]
    if isinstance(data, dict):
        return data
    raise ValueError(f"Unsupported screen map JSON format in {path}")


def merge_baselines(
    baseline_screens: dict[str, dict[str, Any]],
    current_screens: dict[str, dict[str, Any]],
) -> dict[str, dict[str, Any]]:
    merged: dict[str, dict[str, Any]] = {
        k: {
            "screenKey": v.get("screenKey", k),
            "route": v.get("route", k),
            "capturedAtIso": v.get("capturedAtIso", ""),
            "trigger": v.get("trigger", "baseline"),
            "keys": dict(v.get("keys") or {}),
            "unkeyedTexts": sorted(set(v.get("unkeyedTexts") or [])),
        }
        for k, v in baseline_screens.items()
    }
    for route, snap in current_screens.items():
        if route not in merged:
            merged[route] = {
                "screenKey": snap.get("screenKey", route),
                "route": snap.get("route", route),
                "capturedAtIso": snap.get("capturedAtIso", ""),
                "trigger": snap.get("trigger", "baseline"),
                "keys": dict(sorted((snap.get("keys") or {}).items())),
                "unkeyedTexts": sorted(set(snap.get("unkeyedTexts") or [])),
            }
            continue
        dst = merged[route]
        dst_keys = dict(dst["keys"])
        for k, val in (snap.get("keys") or {}).items():
            dst_keys[k] = val
        dst["keys"] = dict(sorted(dst_keys.items()))
        dst["unkeyedTexts"] = sorted(
            set(dst["unkeyedTexts"]) | set(snap.get("unkeyedTexts") or [])
        )
        dst["capturedAtIso"] = snap.get("capturedAtIso", dst["capturedAtIso"])
    return dict(sorted(merged.items()))


def diff_screen_maps(
    baseline_screens: dict[str, dict[str, Any]],
    current_screens: dict[str, dict[str, Any]],
) -> dict[str, Any]:
    missing_keys: list[dict[str, str]] = []
    changed_texts: list[dict[str, str]] = []
    missing_unkeyed: list[dict[str, str]] = []
    added_keys: list[dict[str, str]] = []
    added_unkeyed: list[dict[str, str]] = []
    compared_screens: list[str] = []
    unbaselined_screens: list[str] = []

    for route, cur in sorted(current_screens.items()):
        if route not in baseline_screens:
            unbaselined_screens.append(route)
            continue
        compared_screens.append(route)
        base = baseline_screens[route]
        base_keys: dict[str, str] = dict(base.get("keys") or {})
        cur_keys: dict[str, str] = dict(cur.get("keys") or {})

        for k, base_val in sorted(base_keys.items()):
            if k not in cur_keys:
                missing_keys.append(
                    {"route": route, "key": k, "expectedText": base_val}
                )
            else:
                cur_val = cur_keys[k]
                if (
                    base_val not in DYNAMIC_TOKENS
                    and cur_val not in DYNAMIC_TOKENS
                    and base_val != cur_val
                ):
                    changed_texts.append(
                        {
                            "route": route,
                            "key": k,
                            "expectedText": base_val,
                            "actualText": cur_val,
                        }
                    )

        for k, cur_val in sorted(cur_keys.items()):
            if k not in base_keys:
                added_keys.append({"route": route, "key": k, "text": cur_val})

        base_texts = set(base.get("unkeyedTexts") or [])
        cur_texts = set(cur.get("unkeyedTexts") or [])
        for txt in sorted(base_texts - cur_texts):
            missing_unkeyed.append({"route": route, "text": txt})
        for txt in sorted(cur_texts - base_texts):
            added_unkeyed.append({"route": route, "text": txt})

    has_regression = bool(missing_keys or changed_texts or missing_unkeyed)
    needs_baseline = len(compared_screens) == 0 or bool(unbaselined_screens)
    return {
        "comparedScreenCount": len(compared_screens),
        "comparedScreens": compared_screens,
        "unbaselinedScreens": unbaselined_screens,
        "needsBaseline": needs_baseline,
        "hasRegression": has_regression,
        "missingKeys": missing_keys,
        "changedTexts": changed_texts,
        "missingUnkeyedTexts": missing_unkeyed,
        "addedKeys": added_keys,
        "addedUnkeyedTexts": added_unkeyed,
    }


def format_report(report: dict[str, Any]) -> str:
    unbaselined: list[str] = report.get("unbaselinedScreens") or []
    lines: list[str] = [
        f"# Screen Key Map Diff Report ({report['comparedScreenCount']} màn đã đối chiếu · {len(unbaselined)} màn chưa có bản chuẩn)",
        "",
    ]
    if report["comparedScreenCount"] == 0:
        lines.append(
            "⚠️ CHƯA THỂ KẾT LUẬN ĐÚNG/SAI: Các màn vừa quét CHƯA CÓ BẢN CHUẨN (Baseline)!"
        )
        lines.append(
            "👉 QA cần kiểm tra mắt thường trước, nếu đúng mới chạy `--update-baseline` để chốt bản chuẩn."
        )
    elif report["hasRegression"]:
        lines.append("❌ PHÁT HIỆN SAI LỆCH SO VỚI BẢN CHUẨN (BASELINE)!")
    elif unbaselined:
        lines.append(
            "⚠️ Các màn đã có bản chuẩn đều khớp, NHƯNG còn màn mới chưa có bản chuẩn — cần QA duyệt trước khi chốt!"
        )
    else:
        lines.append("✅ KHỚP 100% VỚI BẢN CHUẨN — KHÔNG MẤT KEY, MẤT CHỮ HAY SAI TEXT!")

    if unbaselined:
        lines.append("")
        lines.append(
            f"## ⚠️ Màn hình CHƯA có Bản chuẩn ({len(unbaselined)}) — KHÔNG tự coi là Đúng"
        )
        for route in unbaselined:
            lines.append(f"- `{route}` (cần QA kiểm tra rồi chạy `--update-baseline`)")

    if report["missingKeys"]:
        lines.append("")
        lines.append(f"## 🔴 Mất Key / Mất nút ({len(report['missingKeys'])})")
        for item in report["missingKeys"]:
            lines.append(
                f"- `{item['route']}` → mất key `{item['key']}` (chữ chuẩn: \"{item['expectedText']}\")"
            )

    if report["changedTexts"]:
        lines.append("")
        lines.append(f"## 🟡 Đổi nội dung Text ({len(report['changedTexts'])})")
        for item in report["changedTexts"]:
            lines.append(
                f"- `{item['route']}` → `{item['key']}`: chuẩn \"{item['expectedText']}\" ≠ mới \"{item['actualText']}\""
            )

    if report["missingUnkeyedTexts"]:
        lines.append("")
        lines.append(
            f"## 🔴 Mất dòng chữ chưa gắn ID ({len(report['missingUnkeyedTexts'])})"
        )
        for item in report["missingUnkeyedTexts"]:
            lines.append(f"- `{item['route']}` → mất dòng \"{item['text']}\"")

    if report["addedKeys"]:
        lines.append("")
        lines.append(f"## 🟢 Key mới thêm ({len(report['addedKeys'])})")
        for item in report["addedKeys"]:
            lines.append(f"- `{item['route']}` → `{item['key']}` = \"{item['text']}\"")

    if report["addedUnkeyedTexts"]:
        lines.append("")
        lines.append(
            f"## 🟢 Dòng chữ mới (chưa gắn ID) ({len(report['addedUnkeyedTexts'])})"
        )
        for item in report["addedUnkeyedTexts"]:
            lines.append(f"- `{item['route']}` → \"{item['text']}\"")

    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Compare or update golden Screen Key Maps from autotest_kit."
    )
    parser.add_argument("--baseline", required=True, help="Path to golden baseline JSON")
    parser.add_argument("--current", required=True, help="Path to newly captured *_screen_maps.json")
    parser.add_argument(
        "--update-baseline",
        action="store_true",
        help="Merge current screen maps into baseline file and exit 0",
    )
    parser.add_argument("--markdown-out", default="", help="Optional path to save Markdown report")
    parser.add_argument("--json-out", default="", help="Optional path to save JSON report")
    args = parser.parse_args()

    baseline_path = Path(args.baseline)
    current_path = Path(args.current)
    current_screens = _load_screens(current_path)
    baseline_screens = _load_screens(baseline_path) if baseline_path.exists() else {}

    if args.update_baseline:
        merged = merge_baselines(baseline_screens, current_screens)
        baseline_path.parent.mkdir(parents=True, exist_ok=True)
        baseline_path.write_text(
            json.dumps(
                {
                    "schemaVersion": 1,
                    "screenCount": len(merged),
                    "screens": merged,
                },
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )
        print(f"Updated golden baseline ({len(merged)} screens) -> {baseline_path}")
        return 0

    if not baseline_screens:
        print(
            f"ERROR: Baseline not found at {baseline_path}. Run with --update-baseline first.",
            file=sys.stderr,
        )
        return 2

    report = diff_screen_maps(baseline_screens, current_screens)
    md = format_report(report)
    print(md)

    if args.markdown_out:
        out_md = Path(args.markdown_out)
        out_md.parent.mkdir(parents=True, exist_ok=True)
        out_md.write_text(md, encoding="utf-8")
    if args.json_out:
        out_json = Path(args.json_out)
        out_json.parent.mkdir(parents=True, exist_ok=True)
        out_json.write_text(
            json.dumps(report, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )

    if report["hasRegression"]:
        return 1
    if report["comparedScreenCount"] == 0:
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
