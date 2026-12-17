#!/usr/bin/env python3
"""Unit tests for GuidedVerifyRunner (interactive Tester replay & verify)."""
from __future__ import annotations

import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

DASHBOARD_DIR = Path(__file__).resolve().parent
if str(DASHBOARD_DIR) not in sys.path:
    sys.path.insert(0, str(DASHBOARD_DIR))

from verify_runner import GuidedVerifyRunner, _extract_expected_hint


class GuidedVerifyRunnerTest(unittest.TestCase):
    def test_extracts_expected_hint_and_steps_through_verdicts(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            flows_dir = root / "flows" / "order"
            flows_dir.mkdir(parents=True)
            scripts_dir = root / "scripts"
            scripts_dir.mkdir(parents=True)

            tc1 = flows_dir / "TC_ORDER_01.yaml"
            tc1.write_text(
                "# Expected: Tổng tiền giảm 10% khớp 90.000đ\n"
                "appId: com.demo.app\n---\n"
                "- assertVisible: '90.000đ'\n",
                encoding="utf-8",
            )
            tc2 = flows_dir / "TC_ORDER_02.yaml"
            tc2.write_text(
                "appId: com.demo.app\n---\n"
                "- assertVisible: 'Thanh toán thành công'\n",
                encoding="utf-8",
            )
            # Dummy fast_yaml_runner that succeeds immediately.
            dummy_runner = scripts_dir / "fast_yaml_runner.py"
            dummy_runner.write_text(
                "import sys\nprint('Running', sys.argv[1])\nsys.exit(0)\n",
                encoding="utf-8",
            )

            self.assertIn("90.000đ", _extract_expected_hint(tc1))
            self.assertIn("Thanh toán thành công", _extract_expected_hint(tc2))

            runner = GuidedVerifyRunner(root)
            with mock.patch("verify_runner._capture_adb_screenshot", return_value=False):
                start_res = runner.start(
                    targets=["flows/order/TC_ORDER_01.yaml", "flows/order/TC_ORDER_02.yaml"],
                    engine="fast",
                    ask_mode="always",
                )
                self.assertTrue(start_res["ok"])

                # Wait for case 1 to reach waiting_tester.
                for _ in range(40):
                    if runner.state()["status"] == "waiting_tester":
                        break
                    time.sleep(0.05)
                st1 = runner.state()
                self.assertEqual(st1["status"], "waiting_tester")
                self.assertEqual(st1["current_case"], "flows/order/TC_ORDER_01.yaml")
                self.assertEqual(st1["current_auto_status"], "passed")

                # Tester marks Case 1 as FAIL (not right yet!) -> advances to Case 2.
                dec1 = runner.decide(verdict="fail", note="Vẫn lệch 500đ")
                self.assertTrue(dec1["ok"])

                for _ in range(40):
                    if runner.state()["status"] == "waiting_tester":
                        break
                    time.sleep(0.05)
                st2 = runner.state()
                self.assertEqual(st2["status"], "waiting_tester")
                self.assertEqual(st2["current_case"], "flows/order/TC_ORDER_02.yaml")

                # Tester marks Case 2 as PASS -> session completes & failed_cases.txt updated.
                dec2 = runner.decide(verdict="pass")
                self.assertTrue(dec2["ok"])
                final_st = runner.state()
                self.assertEqual(final_st["status"], "completed")
                self.assertEqual(final_st["summary"], {"passed": 1, "failed": 1, "skipped": 0})
                failed_txt = (root / "failed_cases.txt").read_text(encoding="utf-8").strip()
                self.assertEqual(failed_txt, "TC_ORDER_01.yaml")


if __name__ == "__main__":
    unittest.main()
