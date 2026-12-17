#!/usr/bin/env python3
"""
Autotest Suite Health & Key Contract Linter for `autotest_kit` Control Panel.

Checks:
  1. Hardcoded money/numeric assertions in `assertVisible`
  2. Hardcoded pixel `point: "123, 456"`
  3. Hardcoded product ID suffixes `_sp123`
  4. Hardcoded large numbers inside `assertFormula.expr`
  5. `appId` environment consistency (dev vs prod mix)
  6. Risky `optional: true` on critical payment/submit/confirm steps
  7. Vietnamese text selectors without `id:` (advisory)
  8. Key Contract Check against `screen_maps/` & `auto_test_ids.dart` (when available)
"""
from __future__ import annotations

import re
from collections import Counter
from pathlib import Path
from typing import Any

HARDCODED_MONEY_RE = re.compile(
    r'^\s*text:\s*["\']?(?:[0-9]{2,}(?:[.,\[0-9\]])*\\?s*₫?|[0-9]+\\s*₫)["\']?\s*$'
)
PIXEL_POINT_RE = re.compile(r'^\s*point:\s*["\']?\d+\s*,\s*\d+["\']?\s*$')
HARDCODED_SP_ID_RE = re.compile(r'^\s*id:\s*["\'].*_sp\d+["\']?\s*$')
HARDCODED_EXPR_NUM_RE = re.compile(
    r'^\s*expr:\s*["\'][^"\']*\b\d{4,}\b[^"\']*["\']\s*$'
)
APP_ID_RE = re.compile(r"^\s*appId:\s*(\S+)")
ID_SELECTOR_RE = re.compile(r'^\s*id:\s*["\']([^"\']+)["\']')
VIETNAMESE_TAP_RE = re.compile(
    r'^\s*-\s+(?:tapOn|assertVisible):\s*["\']([^"\']*[àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđĐ][^"\']*)["\']\s*$'
)
SENSITIVE_OPTIONAL_RE = re.compile(
    r"(?:thanh_toan|payment|pay|complete|luu_don|save_bill|xac_nhan|confirm|hoan_thanh)",
    re.IGNORECASE,
)
DART_ID_CONST_RE = re.compile(r"=\s*'([a-z0-9_]+)'")
SCREEN_MAP_ID_RE = re.compile(r"`([a-z][a-z0-9_]{3,})`")


def load_known_keys(
    project_root: Path, app_repo: Path | None = None
) -> tuple[set[str], set[str]]:
    """Returns (known_exact_ids, known_prefixes) from screen_maps/ and AutoTestIds."""
    exact_ids: set[str] = set()
    prefixes: set[str] = set()

    screen_maps = project_root / "screen_maps"
    if screen_maps.is_dir():
        for md in screen_maps.rglob("*.md"):
            text = md.read_text(encoding="utf-8", errors="ignore")
            for m in SCREEN_MAP_ID_RE.finditer(text):
                token = m.group(1)
                if "_" in token:
                    exact_ids.add(token)
                    parts = token.split("_")
                    if len(parts) >= 2:
                        prefixes.add("_".join(parts[:2]))

    if app_repo and app_repo.is_dir():
        for dart_file in app_repo.rglob("auto_test_ids.dart"):
            text = dart_file.read_text(encoding="utf-8", errors="ignore")
            for m in DART_ID_CONST_RE.finditer(text):
                exact_ids.add(m.group(1))

    return exact_ids, prefixes


def audit_project_flows(
    project_root: Path,
    app_repo: Path | None = None,
    suite_filter: str = "",
    max_issues: int = 300,
) -> dict[str, Any]:
    flows_dir = project_root / "flows"
    if not flows_dir.is_dir():
        return {
            "total_flows": 0,
            "error_count": 0,
            "warning_count": 0,
            "app_id_counts": {},
            "known_keys_count": 0,
            "issues": [],
        }

    search_root = flows_dir / suite_filter if suite_filter else flows_dir
    if not search_root.exists():
        search_root = flows_dir

    yaml_files = sorted(search_root.rglob("*.yaml"))
    known_ids, known_prefixes = load_known_keys(project_root, app_repo)

    app_id_counts: Counter[str] = Counter()
    issues: list[dict[str, Any]] = []
    error_count = 0
    warning_count = 0

    def add_issue(
        severity: str, rule: str, rel_file: str, line: int, message: str
    ) -> None:
        nonlocal error_count, warning_count
        if severity == "error":
            error_count += 1
        else:
            warning_count += 1
        if len(issues) < max_issues:
            issues.append(
                {
                    "severity": severity,
                    "rule": rule,
                    "file": rel_file,
                    "line": line,
                    "message": message,
                }
            )

    for yf in yaml_files:
        rel = str(yf.relative_to(project_root))
        lines = yf.read_text(encoding="utf-8", errors="ignore").splitlines()
        in_assert_visible = False
        prev_block_target = ""

        for lineno, line in enumerate(lines, 1):
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue

            m_app = APP_ID_RE.match(line)
            if m_app:
                app_id_counts[m_app.group(1)] += 1
                continue

            if stripped.startswith("- "):
                in_assert_visible = stripped.startswith("- assertVisible")
                prev_block_target = stripped

            if in_assert_visible and HARDCODED_MONEY_RE.match(line):
                add_issue(
                    "error",
                    "hardcoded-money",
                    rel,
                    lineno,
                    f"Hardcoded số tiền/tổng ({stripped}) — dùng captureVar + assertFormula",
                )
            if PIXEL_POINT_RE.match(line):
                add_issue(
                    "error",
                    "pixel-point",
                    rel,
                    lineno,
                    f"Hardcoded tọa độ pixel ({stripped}) — dùng id: hoặc % tương đối",
                )
            if HARDCODED_SP_ID_RE.match(line):
                add_issue(
                    "error",
                    "hardcoded-product-id",
                    rel,
                    lineno,
                    f"Hardcoded mã SP cố định ({stripped}) — dùng regex động .*_sp.*",
                )
            if HARDCODED_EXPR_NUM_RE.match(line):
                add_issue(
                    "error",
                    "hardcoded-formula-num",
                    rel,
                    lineno,
                    f"Hardcoded số lớn trong assertFormula ({stripped})",
                )

            if stripped == "optional: true" and SENSITIVE_OPTIONAL_RE.search(
                prev_block_target
            ):
                add_issue(
                    "warning",
                    "risky-optional",
                    rel,
                    lineno,
                    f"Dùng optional: true trên bước nhạy cảm ({prev_block_target})",
                )

            m_id = ID_SELECTOR_RE.match(line)
            if m_id:
                sel = m_id.group(1)
                prev_block_target = sel
                # Contract check only for concrete (non-regex) app IDs
                if (
                    known_ids
                    and not sel.startswith("com.android.")
                    and not any(ch in sel for ch in ".*+?()[]|")
                    and sel not in known_ids
                ):
                    parts = sel.split("_")
                    pref = "_".join(parts[:2]) if len(parts) >= 2 else sel
                    if known_prefixes and pref not in known_prefixes:
                        add_issue(
                            "warning",
                            "unknown-key-id",
                            rel,
                            lineno,
                            f'ID "{sel}" không thấy trong screen_maps/ hoặc AutoTestIds',
                        )

            m_vi = VIETNAMESE_TAP_RE.match(line)
            if m_vi:
                add_issue(
                    "warning",
                    "vietnamese-text-selector",
                    rel,
                    lineno,
                    f'Dùng text tiếng Việt cứng ("{m_vi.group(1)}") — ưu tiên dùng id:',
                )

    return {
        "total_flows": len(yaml_files),
        "error_count": error_count,
        "warning_count": warning_count,
        "truncated": (error_count + warning_count) > max_issues,
        "app_id_counts": dict(app_id_counts.most_common()),
        "known_keys_count": len(known_ids),
        "issues": issues,
    }
