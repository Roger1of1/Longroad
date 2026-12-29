"""tools/linux-check/app-tests/judge.py: what it calls new, and what it does not (28 December 2026).

Standard library only (Python 3.9 and later). Each test writes the two files a test process leaves (its log, and Swift Testing's
results by test) and a list of gaps, and reads the judge's lines and exit status.
"""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from xml.sax.saxutils import quoteattr

JUDGE = Path(__file__).resolve().parents[1] / "judge.py"


class Judge(unittest.TestCase):

    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="app-tests-judge-")
        self.addCleanup(folder.cleanup)
        self.logs = Path(folder.name)

    def ran(self, target, cases):
        """A process that ended: {"Suite/test()": [messages of its failures]}."""
        lines = []
        for name, messages in cases.items():
            suite, _, function = name.partition("/")
            failures = "".join("<failure message=%s />" % quoteattr(message) for message in messages)
            lines.append('<testcase classname="%s.%s" name="%s" time="0.1">%s</testcase>' % (target, suite, function, failures))
        (self.logs / (target + "-swift-testing.xml")).write_text(
            '<?xml version="1.0" encoding="UTF-8"?>\n<testsuites><testsuite name="TestResults">%s</testsuite></testsuites>' % "".join(lines),
            encoding="utf-8")
        (self.logs / (target + ".log")).write_text("◇ Test run started.\n", encoding="utf-8")

    def crashed(self, target, log):
        (self.logs / (target + ".log")).write_text(log, encoding="utf-8")

    def judge(self, gaps, *asked):
        listed = self.logs / "gaps.txt"
        listed.write_text(gaps, encoding="utf-8")
        result = subprocess.run([sys.executable, "-I", str(JUDGE), str(self.logs), str(listed), *asked], stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=60)
        return result.returncode, result.stdout.decode("utf-8").strip().split("\n")

    def test_all_green_but_a_known_gap(self):
        self.ran("ATests", {"One/works()": [], "One/draws(_:)": ["no picture", "no picture"]})
        self.assertEqual(self.judge("# why\nATests.One/draws(_:)   no renderer\n", "ATests"),
                         (0, ["app-tests: 2 tests in 1 targets, 1 known gaps (known-gaps.txt), nothing new"]))

    def test_a_new_failure_with_its_message(self):
        self.ran("ATests", {"One/works()": ["Expectation failed: (a → 1)\n== 2"], "One/other()": []})
        status, lines = self.judge("", "ATests")
        self.assertEqual(status, 1)
        self.assertEqual(lines[:2], ["FAIL  ATests.One/works()", "      Expectation failed: (a → 1) == 2"])
        self.assertTrue(lines[-1].endswith("1 to look at"))

    def test_a_gap_that_passes_and_one_that_is_gone(self):
        self.ran("ATests", {"One/draws()": []})
        gaps = "ATests.One/draws()   no renderer\nATests.One/renamed()   no renderer\nBTests.Two/other()   not asked for\n"
        status, lines = self.judge(gaps, "ATests")
        self.assertEqual(status, 1)
        self.assertEqual([line.split("  ")[0] for line in lines[:-1]], ["GAP CLOSED", "GAP GONE"])
        # Asked for one suite only, a gap of another is no news.
        self.ran("ATests", {"Three/works()": []})
        self.assertEqual(self.judge(gaps, "ATests.Three")[0], 0)

    def test_a_name_no_test_answers_to(self):
        self.ran("ATests", {"One/works()": []})
        status, lines = self.judge("", "ATests.One", "ATests.Typo")
        self.assertEqual((status, lines[0]), (1, "NO TEST  ATests.Typo: no test of that name ran"))

    def test_a_crash_names_the_last_test_begun(self):
        self.crashed("ATests", '◇ Test run started.\n◇ Test "first" started.\n✔ Test "first" passed.\n◇ Test second() started.\n'
                               "Fatal error: file stubs/SwiftUI.swift, line 12\n\n")
        self.ran("BTests", {"Two/works()": []})
        status, lines = self.judge("", "ATests", "BTests")
        self.assertEqual(status, 1)
        self.assertEqual(lines[:2], ["CRASH ATests: no results. The last test it had begun: second()",
                                     "      Fatal error: file stubs/SwiftUI.swift, line 12"])

    def test_a_gap_without_a_reason_is_refused(self):
        self.ran("ATests", {"One/works()": []})
        status, lines = self.judge("ATests.One/works()\n", "ATests")
        self.assertEqual(status, 1)
        self.assertIn("gaps.txt:1", lines[0])


if __name__ == "__main__":
    unittest.main()
