"""tools/mac-build-lock.sh: one Longroad build at a time on the Mac (27 November 2026).

Standard library only, so it runs on the Mac's own python3 too. The lock's owners here are real processes, each running a
stand-in script named after one of the Longroad scripts (a long sleep), so the helper's own check of the process (alive, and
still running such a script) is what is tested.
"""

import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / "tools" / "mac-build-lock.sh"


class BuildLock(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-build-lock-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.lock = self.tmp / "longroad-mac-build.lock"
        self.env = dict(os.environ, LONGROAD_BUILD_LOCK=str(self.lock))
        self.processes = []

    def tearDown(self):
        for process in self.processes:
            if process.poll() is None:
                process.kill()
            process.wait()

    def build(self, name="mac-close-out"):
        """A running process whose command line names a Longroad script, as a round's does."""
        script = self.tmp / f"{name}.sh"
        # Short sleeps, so that killing the script leaves no long sleep behind it.
        script.write_text("#!/bin/bash\nwhile :; do sleep 0.2; done\n")
        process = subprocess.Popen(["bash", str(script)])
        self.processes.append(process)
        return process

    def other(self):
        """A running process that is not a Longroad script (a PID reused after a round ended)."""
        process = subprocess.Popen(["sleep", "60"])
        self.processes.append(process)
        return process

    def ended(self):
        """The PID of a Longroad script that has ended."""
        process = self.build()
        process.kill()
        process.wait()
        return process.pid

    def take(self, who, pid):
        return subprocess.run(["bash", str(HELPER), who, str(pid)], env=self.env, capture_output=True, text=True,
                              timeout=30)

    def start(self, who, pid):
        return subprocess.Popen(["bash", str(HELPER), who, str(pid)], env=self.env, stdout=subprocess.PIPE,
                                stderr=subprocess.PIPE, text=True)

    @staticmethod
    def finish(asked):
        out, err = asked.communicate(timeout=30)
        return asked.returncode, out, err

    def holder(self):
        return (self.lock / "pid").read_text().strip()

    def write_lock(self, pid, who="mac-close-out"):
        self.lock.mkdir()
        (self.lock / "pid").write_text(f"{pid}\n")
        (self.lock / "who").write_text(f"{who}\n")
        (self.lock / "since").write_text("2026-11-26 21:41:36 PST\n")

    def test_a_free_lock_is_taken_and_says_who_holds_it(self):
        round_ = self.build()
        done = self.take("mac-close-out", round_.pid)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("mac-close-out: holds the build lock", done.stdout)
        self.assertEqual(self.holder(), str(round_.pid))
        self.assertEqual((self.lock / "who").read_text().strip(), "mac-close-out")
        self.assertTrue((self.lock / "since").read_text().strip())

    def test_the_same_pid_again_keeps_it(self):
        # A round that pulled a new copy of itself runs it with exec: the same PID asks again.
        round_ = self.build()
        self.assertEqual(self.take("mac-close-out", round_.pid).returncode, 0)
        done = self.take("mac-close-out", round_.pid)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("already holds the build lock", done.stdout)
        self.assertEqual(self.holder(), str(round_.pid))

    def test_a_running_build_stops_the_next_one_and_is_named(self):
        first = self.build()
        self.assertEqual(self.take("mac-close-out", first.pid).returncode, 0)
        second = self.build("widget-sim-check")
        done = self.take("widget-sim-check", second.pid)
        self.assertEqual(done.returncode, 1)
        self.assertIn("another Longroad build is running on this Mac", done.stderr)
        self.assertIn(f"PID {first.pid}", done.stderr)
        self.assertIn("mac-close-out since", done.stderr)
        self.assertIn(f"kill {first.pid}", done.stderr)
        self.assertEqual(self.holder(), str(first.pid), "the running build keeps it")

    def test_a_lock_left_by_a_build_that_ended_is_taken(self):
        self.write_lock(self.ended())
        archive = self.build("testflight-upload")
        done = self.take("testflight-upload", archive.pid)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.holder(), str(archive.pid))
        self.assertEqual((self.lock / "who").read_text().strip(), "testflight-upload")
        self.assertEqual([p.name for p in self.tmp.iterdir() if ".stale." in p.name], [], "nothing left aside")

    def test_a_pid_reused_by_another_program_does_not_hold_it(self):
        self.write_lock(self.other().pid)
        round_ = self.build()
        done = self.take("mac-close-out", round_.pid)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.holder(), str(round_.pid))

    def test_two_builds_started_together_on_a_free_lock_run_one(self):
        # 26 November 2026: two Mac sessions started full rounds within one second of each other.
        rounds = [self.build(), self.build()]
        asked = [self.start("mac-close-out", r.pid) for r in rounds]
        results = [self.finish(a) for a in asked]
        codes = sorted(code for code, _, _ in results)
        self.assertEqual(codes, [0, 1], results)
        winner = rounds[[code for code, _, _ in results].index(0)]
        self.assertEqual(self.holder(), str(winner.pid))

    def test_two_builds_started_together_on_a_stale_lock_run_one(self):
        for _ in range(3):
            if self.lock.exists():
                shutil.rmtree(self.lock)
            self.write_lock(self.ended())
            rounds = [self.build(), self.build("widget-sim-check")]
            asked = [self.start(name, r.pid) for name, r in zip(("mac-close-out", "widget-sim-check"), rounds)]
            results = [self.finish(a) for a in asked]
            self.assertEqual(sorted(code for code, _, _ in results), [0, 1], results)
            winner = rounds[[code for code, _, _ in results].index(0)]
            self.assertEqual(self.holder(), str(winner.pid))

    def test_a_folder_without_its_pid_yet_is_waited_for(self):
        # Another script made the folder a moment ago and is writing its PID.
        first = self.build()
        self.lock.mkdir()
        second = self.build("widget-sim-check")
        asked = self.start("widget-sim-check", second.pid)
        time.sleep(0.3)
        (self.lock / "pid").write_text(f"{first.pid}\n")
        (self.lock / "who").write_text("mac-close-out\n")
        (self.lock / "since").write_text("now\n")
        code, _, err = self.finish(asked)
        self.assertEqual(code, 1, err)
        self.assertEqual(self.holder(), str(first.pid))

    def test_a_pid_that_is_not_a_number_is_a_usage_error(self):
        done = self.take("mac-close-out", "abc")
        self.assertEqual(done.returncode, 2)
        self.assertFalse(self.lock.exists())


if __name__ == "__main__":
    unittest.main(verbosity=1)
