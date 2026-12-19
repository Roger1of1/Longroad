"""tools/mac-stay-awake.sh (30 November 2026): the Mac woken fully and kept awake while a Longroad build runs.

Standard library only, so it runs on the Mac's own python3 too. caffeinate is a stand-in that writes down how it was called,
so the tests never hold a real Mac awake.
"""

import os
import re
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / "tools" / "mac-stay-awake.sh"
BASH = shutil.which("bash") or "/bin/bash"


class StayAwake(unittest.TestCase):

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-stay-awake-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.calls = self.tmp / "calls.log"

    def run_helper(self, *args, with_caffeinate=True):
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir(exist_ok=True)
        if with_caffeinate:
            stand_in = bin_dir / "caffeinate"
            stand_in.write_text('#!/bin/sh\necho "$*" >> "$FAKE_CALLS"\n')
            stand_in.chmod(0o755)
            path = f"{bin_dir}{os.pathsep}/usr/bin{os.pathsep}/bin"
        else:
            path = str(bin_dir)
        env = {"PATH": path, "FAKE_CALLS": str(self.calls), "HOME": str(self.tmp)}
        return subprocess.run([BASH, str(HELPER), *args], env=env, capture_output=True, text=True, timeout=30)

    def recorded(self, count):
        """The stand-in's calls, once `count` are written (both run in the background)."""
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            lines = self.calls.read_text().splitlines() if self.calls.exists() else []
            if len(lines) >= count:
                return sorted(lines)
            time.sleep(0.05)
        self.fail(f"caffeinate was called {len(lines)} times, not {count}")

    def test_wakes_the_mac_fully_then_holds_it_awake_until_the_caller_ends(self):
        done = self.run_helper("mac-close-out", "4242")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(self.recorded(2), ["-ims -w 4242", "-u -t 5"])
        self.assertIn("== mac-close-out: the Mac is woken fully and kept awake until it ends", done.stdout)

    def test_goes_on_without_caffeinate(self):
        done = self.run_helper("widget-sim-check", "4242", with_caffeinate=False)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("== widget-sim-check: no caffeinate here", done.stdout)
        self.assertFalse(self.calls.exists())

    def test_a_pid_that_is_not_a_number_is_refused(self):
        done = self.run_helper("testflight-upload", "12ab")
        self.assertEqual(done.returncode, 2)
        self.assertIn('the PID is a whole number, not "12ab"', done.stderr)
        self.assertFalse(self.calls.exists())


class Callers(unittest.TestCase):
    """Each script that builds calls the helper with its own PID, after its macOS check and before the build lock."""

    def test_each_build_script_stays_awake_before_it_takes_the_lock(self):
        for name in ("mac-close-out", "testflight-upload", "widget-sim-check"):
            with self.subTest(script=name):
                text = (ROOT / "tools" / f"{name}.sh").read_text(encoding="utf-8")
                awake = re.search(rf'bash tools/mac-stay-awake\.sh {name} "\$\$"', text)
                lock = re.search(rf'bash tools/mac-build-lock\.sh {name} "\$\$"', text)
                darwin = re.search(r'uname -s\)" != "?Darwin', text)
                self.assertIsNotNone(awake, f"{name}.sh does not call tools/mac-stay-awake.sh with its PID")
                self.assertIsNotNone(lock)
                self.assertIsNotNone(darwin)
                self.assertLess(darwin.start(), awake.start(), f"{name}.sh: the macOS check comes first")
                self.assertLess(awake.start(), lock.start(), f"{name}.sh: awake before the build lock")


if __name__ == "__main__":
    unittest.main()
