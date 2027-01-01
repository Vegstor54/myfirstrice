import importlib.util
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.dont_write_bytecode = True
SCRIPT = Path(__file__).resolve().parents[1] / "quickshell/scripts/updates.py"
spec = importlib.util.spec_from_file_location("updates", SCRIPT)
updates = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updates)


class PackageInfoTests(unittest.TestCase):
    def report(self, code, stdout="", stderr="", helper="yay", official=""):
        tools = {"checkupdates": "/usr/bin/checkupdates", helper: f"/usr/bin/{helper}"}
        results = [
            subprocess.CompletedProcess(["checkupdates"], 0 if official else 2, official, ""),
            subprocess.CompletedProcess([helper, "-Qua"], code, stdout, stderr),
        ]
        with patch.object(updates.shutil, "which", side_effect=tools.get), \
                patch.object(updates, "run", side_effect=results) as run:
            report = updates.package_info()
        self.assertEqual(run.call_args_list[-1].args[0], [f"/usr/bin/{helper}", "-Qua"])
        return report

    def test_yay_silent_exit_one_means_no_updates(self):
        report = self.report(1)
        self.assertFalse(report["error"])
        self.assertEqual(report["aur"], 0)
        self.assertEqual(report["available"], 0)
        self.assertEqual(report["message"], "Пакеты актуальны")

    def test_official_updates_are_counted_when_yay_has_none(self):
        report = self.report(1, official="example 1.0-1 -> 1.1-1\n")
        self.assertFalse(report["error"])
        self.assertEqual(report["official"], 1)
        self.assertEqual(report["aur"], 0)
        self.assertEqual(report["available"], 1)
        self.assertIn("1", report["message"])
        self.assertNotEqual(report["message"], "Пакеты актуальны")

    def test_success_counts_aur_and_official_updates(self):
        report = self.report(0, "first 1 -> 2\n\nsecond 2 -> 3\n",
                             official="example 1 -> 2\n")
        self.assertFalse(report["error"])
        self.assertEqual(report["aur"], 2)
        self.assertEqual(report["available"], 3)

    def test_success_without_updates(self):
        for helper in ("yay", "paru"):
            with self.subTest(helper=helper):
                report = self.report(0, helper=helper)
                self.assertFalse(report["error"])
                self.assertEqual(report["aur"], 0)

    def test_exit_one_with_output_remains_an_error(self):
        for stdout, stderr in (("", "AUR connection failed"), ("request failed", "")):
            with self.subTest(stdout=stdout, stderr=stderr):
                report = self.report(1, stdout, stderr)
                self.assertTrue(report["error"])
                self.assertIsNone(report["aur"])
                self.assertIsNone(report["available"])
                self.assertIn(stdout or stderr, report["message"])

    def test_other_exit_codes_remain_errors(self):
        report = self.report(2)
        self.assertTrue(report["error"])
        self.assertIsNone(report["aur"])

    def test_paru_silent_exit_one_is_not_treated_as_yay(self):
        report = self.report(1, helper="paru")
        self.assertTrue(report["error"])
        self.assertIsNone(report["aur"])


if __name__ == "__main__":
    unittest.main()
