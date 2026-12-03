"""tools/mac-metal-toolchain.sh (3 December 2026): the Metal compiler, which the app's StandOnSlope.metal needs, is there before a
Mac script builds the app; Xcode 26 downloads it as a component of its own.

Standard library only, so it runs on the Mac's own python3 too. xcrun and xcodebuild are stand-ins that write down how they
were called, so the tests never download anything.
"""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / "tools" / "mac-metal-toolchain.sh"
BASH = shutil.which("bash") or "/bin/bash"


class MetalToolchain(unittest.TestCase):

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-metal-toolchain-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.calls = self.tmp / "calls.log"
        self.installed = self.tmp / "installed"

    def run_helper(self, installed: bool, download_works: bool):
        if installed:
            self.installed.write_text("")
        xcrun = self.tmp / "xcrun"
        xcrun.write_text('#!/bin/sh\necho "xcrun $*" >> "$FAKE_CALLS"\n'
                         'if [ -e "$FAKE_INSTALLED" ]; then echo "Apple metal version 32023.620 (metalfe-32023.620)"; exit 0; fi\n'
                         "echo \"error: cannot execute tool 'metal' due to missing Metal Toolchain\" >&2; exit 72\n")
        xcodebuild = self.tmp / "xcodebuild"
        xcodebuild.write_text('#!/bin/sh\necho "xcodebuild $*" >> "$FAKE_CALLS"\n'
                              + ('touch "$FAKE_INSTALLED"; exit 0\n' if download_works else "exit 70\n"))
        for stand_in in (xcrun, xcodebuild):
            stand_in.chmod(0o755)
        env = {"PATH": "/usr/bin:/bin", "FAKE_CALLS": str(self.calls), "FAKE_INSTALLED": str(self.installed),
               "LONGROAD_XCRUN": str(xcrun), "LONGROAD_XCODEBUILD": str(xcodebuild), "HOME": str(self.tmp)}
        return subprocess.run([BASH, str(HELPER), "mac-close-out"], env=env, capture_output=True, text=True, timeout=30)

    def calls_made(self):
        return self.calls.read_text().splitlines() if self.calls.exists() else []

    def test_an_installed_compiler_is_left_as_it_is(self):
        done = self.run_helper(installed=True, download_works=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("== mac-close-out: the Metal compiler is installed (Apple metal version 32023.620", done.stdout)
        self.assertFalse(any(c.startswith("xcodebuild") for c in self.calls_made()))

    def test_a_missing_compiler_is_downloaded_once(self):
        done = self.run_helper(installed=False, download_works=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual([c for c in self.calls_made() if c.startswith("xcodebuild")],
                         ["xcodebuild -downloadComponent MetalToolchain"])
        self.assertIn("downloading it once", done.stdout)
        self.assertIn("the Metal compiler is installed", done.stdout)

    def test_a_download_that_fails_stops_before_anything_is_built(self):
        done = self.run_helper(installed=False, download_works=False)
        self.assertEqual(done.returncode, 1)
        self.assertIn("nothing was built", done.stderr)
        self.assertIn("Settings → Components", done.stderr)
        self.assertIn("xcodebuild -downloadComponent MetalToolchain", done.stderr)


class Callers(unittest.TestCase):
    """Each script that builds the app calls the helper after its disk check and before it builds."""

    def test_each_build_script_checks_the_compiler_after_its_disk_check(self):
        for name in ("mac-close-out", "testflight-upload", "widget-sim-check"):
            with self.subTest(script=name):
                text = (ROOT / "tools" / f"{name}.sh").read_text(encoding="utf-8")
                metal = re.search(rf"bash tools/mac-metal-toolchain\.sh {name}", text)
                room = re.search(rf"bash tools/mac-disk-room\.sh {name}", text)
                build = re.search(r"\n[^#\n]*xcodebuild (build|archive|test|-project)", text)
                self.assertIsNotNone(metal, f"{name}.sh does not call tools/mac-metal-toolchain.sh")
                self.assertIsNotNone(room)
                self.assertLess(room.start(), metal.start(), f"{name}.sh: the disk check comes first")
                if build is not None:
                    self.assertLess(metal.start(), build.start(), f"{name}.sh: the compiler is checked before the build")


if __name__ == "__main__":
    unittest.main()
