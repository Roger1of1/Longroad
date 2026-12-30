"""tools/ui-again/ui_again.py: which UI tests never saw the app, and what their second run settled (30 December 2026).

Standard library only. The failing lines are those of the round of 29 December 2026 (docs/ui-screenshots/stopped-20261229-174815-8cfc43b20/),
the simulator's folder shortened.
"""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1] / "ui_again.py"

SLOW = ("/x/UITests/Support/AppLaunch.swift:14: error: -[LongroadUITests.{0} {1}] : Failed to launch <XCUIApplicationImpl: 0x600000d1b0f0 "
        "com.longroad.app at /Volumes/Longroad Build/Longroad.app> via Xcode: Timed out while launching application via Xcode.")
WIDE = ("/x/UITests/NotebookFitTests.swift:424: error: -[LongroadUITests.{0} {1}] : failed - en, native, default: Recovery, the numbers: button "
        "'detail.close' spans x 340.0–404.0, 2.0 pt past the layout's right edge")
PASSED = "Test Case '-[LongroadUITests.{0} {1}]' passed (12.3 seconds)."
FAILED = "Test Case '-[LongroadUITests.{0} {1}]' failed (60.109 seconds)."

TABS = ("NotebookFitTests", "testNotebookTabsFit")
WATCH = ("OnboardingFlowTests", "testAppleWatchPathReachesScene")
PAGES = ("NotebookFitTests", "testMetricPagesFit")
HOME = ("HomeTests", "testOpens")


def said(line, test):
    return line.format(*test)


def end(tests, failures, unexpected=0):
    return [f"\t Executed {tests} tests, with 20 tests skipped and {failures} failure{'s' * (failures != 1)} ({unexpected} unexpected) "
            "in 7740.120 (7740.301) seconds",
            "** TEST FAILED **" if failures else "** TEST SUCCEEDED **", ""]


class UIAgain(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)

    def tool(self, *arguments, status=0):
        done = subprocess.run([sys.executable, "-I", str(TOOL), *map(str, arguments)], capture_output=True, text=True, encoding="utf-8")
        self.assertEqual(done.returncode, status, done.stderr)
        self.said = done.stderr
        return done.stdout.splitlines()

    def log(self, name, lines):
        path = self.folder / name
        path.write_text("\n".join(lines), encoding="utf-8")
        return path

    def names(self, *lines):
        return self.tool("names", self.log("a.log", lines))

    def settle(self, first, second):
        return self.tool("settle", self.log("a.log", first), self.log("b.log", second))

    def summary(self, settled):
        """As tools/mac-close-out.sh takes it: the last two lines that speak of the whole."""
        return " ".join([line for line in settled if "TEST SUCCEEDED" in line or "TEST FAILED" in line or "Executed" in line][-2:])

    # ---- which ones ----

    def test_the_two_of_the_29th_and_no_other(self):
        self.assertEqual(self.names(said(PASSED, HOME), said(SLOW, TABS), said(FAILED, TABS), said(WIDE, PAGES), said(FAILED, PAGES),
                                    said(SLOW, WATCH), said(FAILED, WATCH), *end(137, 3)),
                         ["NotebookFitTests/testNotebookTabsFit", "OnboardingFlowTests/testAppleWatchPathReachesScene"])

    def test_one_that_has_found_something_stays_red(self):
        self.assertEqual(self.names(said(WIDE, TABS), said(SLOW, TABS), said(FAILED, TABS)), [])
        self.assertEqual(self.names(said(FAILED, TABS)), [], "nothing is known of why")
        self.assertEqual(self.names(said(SLOW, TABS)), [], "the run was stopped before it had ended")

    def test_a_green_run_and_an_empty_log(self):
        self.assertEqual(self.names(said(PASSED, HOME), *end(1, 0)), [])
        self.assertEqual(self.names(), [])

    def test_a_simulator_out_of_order(self):
        def many(count):
            return [line for n in range(count) for line in (said(SLOW, ("HomeTests", f"test{n:02}")), said(FAILED, ("HomeTests", f"test{n:02}")))]
        self.assertEqual(len(self.names(*many(12))), 12)
        self.assertEqual(self.names(*many(13)), [])
        self.assertIn("did not start the app for 13 tests", self.said)

    # ---- what the second run settled ----

    FIRST = [said(PASSED, HOME), said(SLOW, TABS), said(FAILED, TABS), said(SLOW, WATCH), said(FAILED, WATCH), *end(137, 2)]

    def test_all_that_was_red_was_the_simulators(self):
        settled = self.settle(self.FIRST, [said(PASSED, TABS), said(PASSED, WATCH), *end(2, 0)])
        self.assertEqual(settled[0], said(PASSED, HOME))
        self.assertFalse([line for line in settled if "error:" in line or "failed (" in line])
        summary = self.summary(settled)
        self.assertRegex(summary, r"^\t Executed 137 tests, .* 2 failures .* seconds \*\* TEST SUCCEEDED \*\* \(for 2 of them the simulator had not "
                                  r"started the app in time; run again alone, passed: NotebookFitTests/testNotebookTabsFit "
                                  r"OnboardingFlowTests/testAppleWatchPathReachesScene\)$")
        self.assertNotIn("TEST FAILED", summary)

    def test_another_red_one_keeps_the_round_red(self):
        first = [said(SLOW, TABS), said(FAILED, TABS), said(WIDE, PAGES), said(FAILED, PAGES), *end(137, 2)]
        settled = self.settle(first, [said(PASSED, TABS), *end(1, 0)])
        self.assertEqual([line for line in settled if "error:" in line or "failed (" in line], [said(WIDE, PAGES), said(FAILED, PAGES)])
        self.assertIn("** TEST FAILED ** (for 1 of them the simulator had not started the app in time; run again alone, passed: "
                      "NotebookFitTests/testNotebookTabsFit)", self.summary(settled))
        self.assertNotIn("TEST SUCCEEDED", self.summary(settled))

    def test_red_again_says_what_it_found_then(self):
        settled = self.settle(self.FIRST, [said(PASSED, WATCH), said(WIDE, TABS), said(FAILED, TABS), *end(2, 1)])
        self.assertEqual([line for line in settled if "error:" in line or "failed (" in line],
                         [said(SLOW, TABS), said(FAILED, TABS), said(WIDE, TABS), said(FAILED, TABS)])
        self.assertIn("** TEST FAILED ** (for 2 of them the simulator had not started the app in time; run again alone, passed: "
                      "OnboardingFlowTests/testAppleWatchPathReachesScene; red again: NotebookFitTests/testNotebookTabsFit)", self.summary(settled))

    def test_a_simulator_that_is_as_slow_the_second_time(self):
        settled = self.settle(self.FIRST, [line for line in self.FIRST if line != said(PASSED, HOME)])
        self.assertIn("red again: NotebookFitTests/testNotebookTabsFit OnboardingFlowTests/testAppleWatchPathReachesScene)", self.summary(settled))
        self.assertIn("** TEST FAILED **", self.summary(settled))

    def test_a_second_run_that_came_to_nothing(self):
        settled = self.settle(self.FIRST, ["xcodebuild: error: Unable to find a device"])
        self.assertEqual(len([line for line in settled if "error:" in line]), 2)
        self.assertIn("** TEST FAILED ** (for 2 of them the simulator had not started the app in time; run again alone, without a result: "
                      "NotebookFitTests/testNotebookTabsFit OnboardingFlowTests/testAppleWatchPathReachesScene)", self.summary(settled))

    def test_a_failure_nobody_names_keeps_the_round_red(self):
        passed = [said(PASSED, TABS), said(PASSED, WATCH), *end(2, 0)]
        one_more = self.FIRST[:-3] + end(137, 3)
        self.assertIn("** TEST FAILED **", self.summary(self.settle(one_more, passed)))
        no_end = self.FIRST[:-3]
        self.assertIn("** TEST FAILED **", self.summary(self.settle(no_end, passed)))
        runner = ["Restarting after unexpected exit, crash, or test timeout in HomeTests.testB(); summary will include totals from previous launches."]
        self.assertIn("** TEST FAILED **", self.summary(self.settle(runner + self.FIRST, passed)))

    def test_a_line_cut_in_the_middle_of_a_character(self):
        path = self.log("a.log", self.FIRST)
        path.write_bytes(b"\xe4\xbd\n" + path.read_bytes())
        self.assertEqual(len(self.tool("names", path)), 2)

    def test_what_it_does_not_know(self):
        self.tool(status=2)
        self.tool("names", status=2)
        self.assertIn("ui_again.py settle LOG AGAIN", self.said)


if __name__ == "__main__":
    unittest.main()
