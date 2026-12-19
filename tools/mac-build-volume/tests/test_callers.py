"""tools/mac-close-out.sh and tools/testflight-upload.sh with tools/mac-build-volume.sh (28 November 2026).

Standard library only, so it runs on the Mac's own python3 too. Each script runs from a copy of the repository's tools in a
temporary git checkout, up to the first step after the build volume: the round to its Swift version check (a stand-in swift
that is too old), the archive to its disk-room check (a stand-in that refuses). The build lock and the disk room are stand-ins,
hdiutil is fake_hdiutil.py, uname says Darwin, and the volume and the image are folders under a temporary "Volumes". So these
tests show where each script stops, and that it stops before it pulls or builds anything when a variable it was given points
into a volume that cannot be had, and goes on, on the Mac's own disk, when none does.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_mac_build_volume import (  # noqa: E402
    IMAGE_NAME, ROOT, T7_NAME, VOLUME_NAME, clean_environment, stand_in_hdiutil)

STAND_INS = {
    "uname": '#!/bin/sh\necho Darwin\n',
    "swift": '#!/bin/sh\necho "swift $*" >> "$FAKE_CALLS"\necho "Swift version 5.10 (a stand-in)"\n',
    "xcodebuild": '#!/bin/sh\necho "xcodebuild $*" >> "$FAKE_CALLS"\nexit 1\n',
}


class Callers(unittest.TestCase):

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-build-volume-callers-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.repo = self.tmp / "repo"
        tools = self.repo / "tools"
        tools.mkdir(parents=True)
        for name in ("mac-close-out.sh", "testflight-upload.sh", "mac-build-volume.sh"):
            shutil.copy(ROOT / "tools" / name, tools / name)
        (tools / "mac-stay-awake.sh").write_text('#!/bin/sh\necho "awake $1" >> "$FAKE_CALLS"\n')
        (tools / "mac-build-lock.sh").write_text(
            '#!/bin/sh\necho "lock $1" >> "$FAKE_CALLS"\necho "== $1: holds the build lock (a stand-in)"\n')
        (tools / "mac-disk-room.sh").write_text(
            '#!/bin/sh\necho "room $1" >> "$FAKE_CALLS"\necho "$1: too little room (a stand-in)" >&2\nexit 1\n')
        git = ["git", "-c", "user.name=Longroad test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false",
               "-c", "init.defaultBranch=fixture"]
        self.env = self.environment()
        for args in (["init", "-q"], ["add", "-A"], ["commit", "-q", "-m", "fixture"]):
            subprocess.run([*git, *args], cwd=self.repo, env=self.env, check=True, capture_output=True, timeout=60)

        volumes = self.tmp / "Volumes"
        (volumes / T7_NAME).mkdir(parents=True)
        self.volume = volumes / VOLUME_NAME
        self.image = volumes / T7_NAME / IMAGE_NAME
        self.env.update(LONGROAD_BUILD_VOLUME=str(self.volume), LONGROAD_BUILD_IMAGE=str(self.image))

    def environment(self):
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir()
        for name, body in STAND_INS.items():
            (bin_dir / name).write_text(body)
            (bin_dir / name).chmod(0o755)
        stand_in_hdiutil(bin_dir)
        (self.tmp / "home").mkdir()
        self.calls_file = self.tmp / "calls.log"
        self.state_file = self.tmp / "hdiutil-state.json"
        env = clean_environment(PATH=f"{bin_dir}{os.pathsep}{os.environ['PATH']}", HOME=str(self.tmp / "home"),
                                FAKE_CALLS=str(self.calls_file), FAKE_HDIUTIL_STATE=str(self.state_file),
                                LONGROAD_BRANCH="claude/fixture")
        for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_PREFIX"):
            env.pop(key, None)
        return env

    # ---- the scene ----

    def t7_back_with_a_dead_mount(self):
        """28 November 2026: the image on the T7, still attached as /dev/disk9, its volume listed but unreadable."""
        self.image.mkdir()
        self.volume.symlink_to(self.tmp / "gone" / "disk9s2")
        self.hdiutil(attached=True)

    def t7_not_connected(self):
        self.hdiutil(attached=False)

    def hdiutil(self, attached):
        state = {"image": str(self.image), "volume": str(self.volume), "device": "/dev/disk9", "attached": attached,
                 "calls": []}
        self.state_file.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")

    # ---- running ----

    def run_tool(self, script, *args, **variables):
        env = dict(self.env, **variables)
        command = ["bash", str(self.repo / "tools" / script), *args]
        return subprocess.run(command, cwd=self.repo, env=env, capture_output=True, text=True, timeout=120)

    def calls(self):
        return self.calls_file.read_text().splitlines() if self.calls_file.exists() else []

    def hdiutil_calls(self):
        return json.loads(self.state_file.read_text(encoding="utf-8"))["calls"]

    # ---- the round ----

    def test_the_round_stops_before_the_pull_when_a_variable_points_into_a_volume_that_cannot_be_had(self):
        for name, value in (("LONGROAD_DERIVED_DATA", "DerivedData-LongroadCloseOut"), ("LONGROAD_LOG_ROOT", "close-out-logs"),
                            ("LONGROAD_SWIFT_SCRATCH", "SwiftPM-Longroad")):
            with self.subTest(variable=name):
                self.calls_file.unlink(missing_ok=True)
                self.t7_not_connected()
                done = self.run_tool("mac-close-out.sh", "--skip-replay", "--ui-tests", "--slow",
                                     **{name: str(self.volume / value)})
                self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
                self.assertIn("its image is not there (is the T7 connected?)", done.stderr)
                self.assertIn(f"这一轮没有开始：{name} 指向 T7 上的编译缓存", done.stderr)
                self.assertIn(f"nothing was pulled or built. Pointing into {self.volume}, which cannot be used", done.stderr)
                self.assertEqual(self.calls(), ["awake mac-close-out", "lock mac-close-out"], "awake, the lock; then nothing")
                self.assertEqual(self.hdiutil_calls(), [])

    def test_the_round_repairs_a_dead_mount_and_goes_on(self):
        # Roger's command of 28 November 2026, with both variables on the volume.
        self.t7_back_with_a_dead_mount()
        done = self.run_tool("mac-close-out.sh", "--skip-replay", "--ui-tests", "--slow",
                             LONGROAD_DERIVED_DATA=str(self.volume / "DerivedData-LongroadCloseOut"),
                             LONGROAD_LOG_ROOT=str(self.volume / "close-out-logs"))
        self.assertEqual(self.hdiutil_calls(), [["info"], ["detach", "/dev/disk9"], ["attach", str(self.image)]])
        self.assertIn("== mac-close-out: the volume could not be read (a dead attachment", done.stdout)
        self.assertTrue(self.volume.is_dir() and not self.volume.is_symlink())
        # On to the next step, the Swift version check (a stand-in too old: the round stops there, as it would on such a Mac).
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("要 Swift 6.2 以上", done.stderr)
        self.assertEqual(self.calls(), [
            "awake mac-close-out", "lock mac-close-out", "swift --version", "swift --version"])

    def test_the_round_without_the_variables_goes_on_without_the_volume(self):
        self.t7_not_connected()
        done = self.run_tool("mac-close-out.sh", "--skip-replay")
        self.assertIn("its image is not there (is the T7 connected?)", done.stderr)
        self.assertNotIn("这一轮没有开始", done.stderr)
        self.assertIn("要 Swift 6.2 以上", done.stderr)
        self.assertEqual(self.calls()[:3], ["awake mac-close-out", "lock mac-close-out", "swift --version"])

    # ---- the archive ----

    def test_the_archive_stops_before_building_when_a_variable_points_into_a_volume_that_cannot_be_had(self):
        for name, value in (("LONGROAD_DERIVED_DATA", "DerivedData-LongroadCloseOut"), ("LONGROAD_LOG_ROOT", "close-out-logs")):
            with self.subTest(variable=name):
                self.calls_file.unlink(missing_ok=True)
                self.t7_not_connected()
                done = self.run_tool("testflight-upload.sh", **{name: str(self.volume / value)})
                self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
                self.assertIn("its image is not there (is the T7 connected?)", done.stderr)
                self.assertIn(f"testflight-upload: nothing was built. Pointing into {self.volume}, which cannot be used now: "
                              f"{name}.", done.stderr)
                self.assertEqual(self.calls(), ["awake testflight-upload", "lock testflight-upload"],
                                 "awake, the lock; no room check, no build")
                self.assertFalse(self.volume.exists())

    def test_the_archive_repairs_a_dead_mount_and_puts_its_logs_on_the_volume(self):
        self.t7_back_with_a_dead_mount()
        done = self.run_tool("testflight-upload.sh")
        self.assertEqual(self.hdiutil_calls(), [["info"], ["detach", "/dev/disk9"], ["attach", str(self.image)]])
        self.assertIn("== testflight-upload: the volume could not be read (a dead attachment", done.stdout)
        # On to the room check (a stand-in that refuses), with its log folder on the volume.
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertEqual(self.calls(), ["awake testflight-upload", "lock testflight-upload", "room testflight-upload"])
        self.assertEqual(len(list((self.volume / "close-out-logs").glob("upload-*"))), 1)

    def test_the_archive_without_the_variables_goes_on_on_the_macs_own_disk(self):
        self.t7_not_connected()
        logs = self.tmp / "logs"
        done = self.run_tool("testflight-upload.sh", LONGROAD_LOG_ROOT=str(logs))
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("cannot be used; the archive builds in Xcode's default DerivedData on the Mac's own disk", done.stderr)
        self.assertEqual(self.calls(), ["awake testflight-upload", "lock testflight-upload", "room testflight-upload"])
        self.assertEqual(len(list(logs.glob("upload-*"))), 1)


if __name__ == "__main__":
    unittest.main(verbosity=1)
