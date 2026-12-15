"""tools/mac-progress.sh (15 December 2026): a line every few minutes while a step of a Mac round writes only to its log.

Standard library only, so it runs on the Mac's own python3 too. The intervals here are a second long, and the caller is a
`sleep` started for the test.
"""

import os
import re
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / "tools" / "mac-progress.sh"
BASH = shutil.which("bash") or "/bin/bash"
LINE = re.compile(r"^   … 还在跑（still running）：已过 (\d+) 分钟，(\d+) 个测试已结束$")

ENDED_TWO = (
    "Test Suite 'OnboardingFlowTests' started at 2026-12-15 13:02:11.100.\n"
    "Test Case '-[LongroadUITests.OnboardingFlowTests testTour]' started.\n"
    "Test Case '-[LongroadUITests.OnboardingFlowTests testTour]' passed (41.210 seconds).\n"
    "Test Case '-[LongroadUITests.OnboardingFlowTests testSkip]' started.\n"
    "Test Case '-[LongroadUITests.OnboardingFlowTests testSkip]' skipped (0.004 seconds).\n"
    "Test Case '-[LongroadUITests.HomeTests testNotes]' started.\n"
)


class Progress(unittest.TestCase):

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-progress-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.log = self.tmp / "ui-tests.log"
        self.caller = subprocess.Popen(["sleep", "60"])
        self.addCleanup(self.end, self.caller)

    @staticmethod
    def end(process):
        if process.poll() is None:
            process.kill()
        process.wait()

    def start(self, *args):
        """The helper in a process group of its own, so a test can ask whether anything of it is left."""
        helper = subprocess.Popen([BASH, str(HELPER), *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                                  start_new_session=True)
        self.addCleanup(self.end, helper)
        return helper

    def stop(self, helper):
        helper.send_signal(signal.SIGTERM)
        out, err = helper.communicate(timeout=10)
        return out.splitlines(), err

    def test_a_line_after_every_interval_with_the_minutes_and_the_tests_ended(self):
        self.log.write_text(ENDED_TWO)
        helper = self.start(str(self.log), str(self.caller.pid), "1")
        time.sleep(2.6)
        lines, err = self.stop(helper)
        self.assertEqual(helper.returncode, 0, err)
        self.assertEqual(err, "")
        self.assertGreaterEqual(len(lines), 2, lines)
        for line in lines:
            found = LINE.match(line)
            self.assertIsNotNone(found, line)
            self.assertEqual(found.groups(), ("0", "2"))

    def test_the_count_follows_the_log(self):
        self.log.write_text(ENDED_TWO)
        helper = self.start(str(self.log), str(self.caller.pid), "1")
        time.sleep(1.5)
        with self.log.open("a") as log:
            log.write("Test Case '-[LongroadUITests.HomeTests testNotes]' failed (12.001 seconds).\n")
        time.sleep(1.2)
        lines, _ = self.stop(helper)
        counts = [int(LINE.match(line).group(2)) for line in lines]
        self.assertEqual(counts[0], 2, lines)
        self.assertEqual(counts[-1], 3, lines)

    def test_a_test_s_end_counts_in_either_form_xcodebuild_writes_it(self):
        """One test after another: "Test Case '…' passed (…)". In parallel: "Test case '…' passed on '<clone>' (…)". A suite's
        own "passed at" line and a test's "started" are not ends."""
        self.log.write_text(
            ENDED_TWO
            + "Test case 'HomeTests.testNotes()' passed on 'Clone 1 of iPhone 17 Pro - Runner (4242)' (9.120 seconds)\n"
            + "Test case 'HomeTests.testRows()' failed on 'Clone 2 of iPhone 17 Pro - Runner (4243)' (3.007 seconds)\n"
            + "Test Suite 'OnboardingFlowTests' passed at 2026-12-15 13:03:40.200.\n"
        )
        helper = self.start(str(self.log), str(self.caller.pid), "1")
        time.sleep(1.6)
        lines, err = self.stop(helper)
        self.assertEqual(err, "")
        self.assertTrue(lines)
        self.assertEqual(LINE.match(lines[0]).group(2), "4")

    def test_a_log_that_is_not_there_yet_counts_nothing(self):
        helper = self.start(str(self.tmp / "not-written-yet.log"), str(self.caller.pid), "1")
        time.sleep(1.6)
        lines, err = self.stop(helper)
        self.assertEqual(err, "")
        self.assertTrue(lines)
        self.assertEqual(LINE.match(lines[0]).group(2), "0")

    def test_told_to_stop_it_ends_at_once_and_leaves_no_sleep_behind(self):
        helper = self.start(str(self.log), str(self.caller.pid), "300")
        time.sleep(0.5)
        began = time.monotonic()
        lines, err = self.stop(helper)
        self.assertLess(time.monotonic() - began, 3)
        self.assertEqual((helper.returncode, lines, err), (0, [], ""))
        # Its process group is its own (start_new_session): once the sleep is gone too, nothing is left to signal.
        deadline = time.monotonic() + 3
        while True:
            try:
                os.killpg(helper.pid, 0)
            except ProcessLookupError:
                break
            self.assertLess(time.monotonic(), deadline, "a process of the helper's group is still there (its sleep)")
            time.sleep(0.05)

    def test_it_ends_by_itself_once_the_caller_is_gone(self):
        self.log.write_text(ENDED_TWO)
        self.end(self.caller)
        helper = self.start(str(self.log), str(self.caller.pid), "1")
        out, err = helper.communicate(timeout=10)
        self.assertEqual((helper.returncode, out, err), (0, "", ""))

    def test_arguments_that_are_not_numbers_are_refused(self):
        for args, words in (
            ((str(self.log), "12ab"), 'the PID is a whole number, not "12ab"'),
            ((str(self.log), str(self.caller.pid), "soon"), 'a whole number above 0, not "soon"'),
            ((str(self.log), str(self.caller.pid), "0"), 'a whole number above 0, not "0"'),
        ):
            with self.subTest(args=args[1:]):
                done = subprocess.run([BASH, str(HELPER), *args], capture_output=True, text=True, timeout=10)
                self.assertEqual(done.returncode, 2)
                self.assertIn(words, done.stderr)
                self.assertEqual(done.stdout, "")


class Caller(unittest.TestCase):
    """The round starts the helper beside each UI pass, on that pass's log, and stops it when the pass ends."""

    def test_the_round_shows_progress_beside_both_ui_passes(self):
        text = (ROOT / "tools" / "mac-close-out.sh").read_text(encoding="utf-8")
        self.assertIsNotNone(re.search(r'bash tools/mac-progress\.sh "\$1" "\$\$" &', text),
                             "mac-close-out.sh does not start tools/mac-progress.sh with its PID")
        for log in ("ui-tests.log", "ui-tests-wide.log"):
            with self.subTest(log=log):
                started = text.find('progress_start "${LOG_DIR}/%s"' % log)
                self.assertGreater(started, 0, f"no progress beside the pass that writes {log}")
                test = text.find("xcodebuild test", started)
                written = text.find('>"${LOG_DIR}/%s" 2>&1' % log, started)
                stopped = text.find("progress_stop", started)
                self.assertTrue(started < test < written < stopped, f"{log}: start, the pass, then stop")
                self.assertEqual(text.count("xcodebuild test", started, written), 1, f"{log}: one pass between start and stop")

    def test_the_rounds_own_start_and_stop_under_its_shell_options(self):
        """The round's two functions as written, around a stand-in pass, under `set -euo pipefail`: lines while the pass
        runs, nothing on stderr, and the round goes on as soon as the pass ends."""
        text = (ROOT / "tools" / "mac-close-out.sh").read_text(encoding="utf-8")
        functions = re.search(r"^  progress_start\(\) \{\n.*?^  progress_stop\(\) \{\n.*?^  \}\n", text, re.S | re.M)
        self.assertIsNotNone(functions)
        # A second between lines instead of the five minutes the round leaves to the helper's default.
        quick = functions.group(0).replace('"$$" &', '"$$" 1 &')
        self.assertNotEqual(quick, functions.group(0))
        tmp = Path(tempfile.mkdtemp(prefix="mac-progress-round-"))
        self.addCleanup(shutil.rmtree, tmp, True)
        script = tmp / "round.sh"
        script.write_text(
            "{\nset -euo pipefail\n" + f'LOG_DIR="{tmp}"\n' + quick
            + "set +e\n"
            + 'progress_start "${LOG_DIR}/ui-tests.log"\n'
            + "( for n in 1 2 3; do echo \"Test Case '-[UI test${n}]' passed (0.800 seconds).\"; sleep 0.8; done )"
            + ' >"${LOG_DIR}/ui-tests.log" 2>&1\n'
            + "progress_stop\n"
            + "set -e\n"
            + 'echo "the pass ended"\n'
            + "exit 0\n}\n",
            encoding="utf-8",
        )
        began = time.monotonic()
        done = subprocess.run([BASH, str(script)], cwd=ROOT, capture_output=True, text=True, timeout=60)
        self.assertLess(time.monotonic() - began, 10)
        self.assertEqual((done.returncode, done.stderr), (0, ""), done.stdout)
        lines = done.stdout.splitlines()
        self.assertEqual(lines[-1], "the pass ended")
        self.assertGreaterEqual(len(lines), 2, lines)
        for line in lines[:-1]:
            self.assertIsNotNone(LINE.match(line), line)


if __name__ == "__main__":
    unittest.main()
