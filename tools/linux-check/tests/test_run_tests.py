"""tools/linux-check/run-tests.py: which targets it runs, in which order, and what it calls failed (29 December 2026).

Standard library only (Python 3.9 and later). A stand-in for the built bundle lists the tests it is given and says about each target
what Swift Testing would.
"""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1] / "run-tests.py"
BUNDLE = """#!%s -I
import json, os, signal, sys
from pathlib import Path
here = Path(__file__).resolve().parent
plan = json.loads((here / "plan.json").read_text())
arguments = sys.argv[1:]
if "--list-tests" in arguments:
    for target, how in plan.items():
        for number in range(how["tests"]):
            print("%%s.Suite/test%%d()" %% (target, number))
    sys.exit(0)
target = arguments[arguments.index("--filter") + 1].strip("^").replace("\\\\.", "") if arguments else "XCTest"
with open(here / "started", "a") as started:
    started.write(target + "\\n")
how = plan.get(target, {"tests": 0})
if target == "XCTest":
    sys.exit(0)
print("words of " + target)
if how.get("crashes"):
    sys.stdout.flush()
    os.kill(os.getpid(), signal.SIGKILL)
if how.get("fails"):
    print("\\u2718 Test one() failed after 0.1 seconds with 1 issue.")
print("%%s Test run with %%d tests in 1 suite %%s after 0.1 seconds." %% (
    "\\u2718" if how.get("fails") else "\\u2714", how.get("ran", how["tests"]), "failed" if how.get("fails") else "passed"))
sys.exit(1 if how.get("fails") else 0)
"""


class RunTests(unittest.TestCase):

    def run_plan(self, plan, *more):
        folder = tempfile.TemporaryDirectory(prefix="run-tests-")
        self.addCleanup(folder.cleanup)
        self.folder = Path(folder.name)
        (self.folder / "plan.json").write_text(json.dumps(plan))
        bundle = self.folder / "Package.xctest"
        bundle.write_text(BUNDLE % sys.executable, encoding="utf-8")
        bundle.chmod(0o755)
        result = subprocess.run([sys.executable, "-I", str(TOOL), str(bundle), str(self.folder / "logs"), *more], stdout=subprocess.PIPE,
                                stderr=subprocess.PIPE, timeout=60, env=dict(os.environ, PYTHONIOENCODING="utf-8", PYTHONUTF8="1"))
        return result.returncode, result.stdout.decode("utf-8").splitlines(), result.stderr.decode("utf-8")

    def test_every_target_runs_the_longest_first(self):
        status, lines, errors = self.run_plan(
            {"ATests": {"tests": 2}, "FigureRigTests": {"tests": 1}, "BTests": {"tests": 30}, "EngineReplayLabTests": {"tests": 3}}, "--jobs", "1")
        self.assertEqual((status, errors), (0, ""))
        self.assertEqual((self.folder / "started").read_text().split(),
                         ["EngineReplayLabTests", "FigureRigTests", "BTests", "ATests", "XCTest"])
        self.assertRegex(lines[-1], r"^✔ Test run with 36 tests in 4 suites passed after [0-9.]+ seconds, 1 targets at a time\.$")

    def test_a_failed_target_comes_last(self):
        status, lines, errors = self.run_plan({"ATests": {"tests": 9, "fails": True}, "BTests": {"tests": 2}})
        self.assertEqual((status, errors), (1, ""))
        self.assertEqual([line for line in lines if line.startswith("words of")], ["words of BTests", "words of ATests"])
        self.assertIn("✘ Test one() failed after 0.1 seconds with 1 issue.", lines)
        self.assertRegex(lines[-1], r"^✘ Test run with 11 tests in 2 suites failed after ")

    def test_a_crash_is_named(self):
        status, lines, errors = self.run_plan({"ATests": {"tests": 9, "crashes": True}, "BTests": {"tests": 2}})
        self.assertEqual(status, 1)
        self.assertRegex(errors, r"^run-tests: ATests: no word on how many of its 9 tests, status -9 \(a crash\?\): \S+/logs/ATests\.log\n$")
        self.assertRegex(lines[-1], r"^✘ Test run with 2 tests in 1 suites failed after ")

    def test_a_target_that_leaves_tests_out_fails(self):
        status, _, errors = self.run_plan({"ATests": {"tests": 9, "ran": 8}})
        self.assertEqual(status, 1)
        self.assertIn("ATests: 8 of its 9 tests, status 0", errors)


if __name__ == "__main__":
    unittest.main()
