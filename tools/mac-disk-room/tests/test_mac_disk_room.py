"""tools/mac-disk-room.sh (25 November 2026): room on the Mac's own disk before a script builds.

Standard library only, so it runs on the Mac's own python3 too. `df` is a stand-in that reports the free space a test sets,
one value a call, and HOME is a scratch folder, so the tests never look at or clear a real disk. Since 6 December 2026 the
failure names what rebuilds itself (the simulators' caches, the iPhone's debug symbols, the simulators whose iOS is gone)
and the command that clears them, and still clears none of it.
"""

import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / "tools" / "mac-disk-room.sh"
BASH = shutil.which("bash") or "/bin/bash"
COMMAND = ('xcrun simctl delete unavailable; rm -rf ~/Library/Developer/CoreSimulator/Caches '
           '~/Library/Developer/Xcode/"iOS DeviceSupport"')
# df -Pk: the fourth column of the second line is the free space in KB; each call reports the next value of FAKE_FREE_MB.
FAKE_DF = """#!/bin/sh
count=$(cat "$FAKE_COUNT" 2>/dev/null || echo 0)
count=$((count + 1))
echo "$count" > "$FAKE_COUNT"
value=$(echo "$FAKE_FREE_MB" | tr ' ' '\\n' | sed -n "${count}p")
[ -n "$value" ] || value=$(echo "$FAKE_FREE_MB" | tr ' ' '\\n' | tail -1)
echo "Filesystem 1024-blocks Used Available Capacity Mounted on"
echo "/dev/disk3s1 100000000 90000000 $((value * 1024)) 90% /"
"""


class DiskRoom(unittest.TestCase):

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-disk-room-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.home = self.tmp / "home"
        developer = self.home / "Library" / "Developer"
        self.derived = developer / "Xcode" / "DerivedData" / "Longroad-abc"
        self.other_derived = developer / "Xcode" / "DerivedData" / "Other-abc"
        self.uitest = (developer / "CoreSimulator" / "Devices" / "UDID" / "data" / "Containers" / "Data" / "Application" /
                       "APP" / "tmp" / "uitest-run")
        self.caches = developer / "CoreSimulator" / "Caches" / "dyld"
        self.symbols = developer / "Xcode" / "iOS DeviceSupport" / "iPhone17,1 26.1 (23B85)"
        for folder in (self.derived, self.other_derived, self.uitest, self.caches, self.symbols):
            folder.mkdir(parents=True)
            (folder / "file.bin").write_bytes(b"\0" * 4096)

    def run_helper(self, free_mb, need="6144"):
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir(exist_ok=True)
        stand_in = bin_dir / "df"
        stand_in.write_text(FAKE_DF)
        stand_in.chmod(0o755)
        env = {"PATH": "%s%s/usr/bin%s/bin" % (bin_dir, os.pathsep, os.pathsep), "HOME": str(self.home),
               "FAKE_FREE_MB": free_mb, "FAKE_COUNT": str(self.tmp / "count")}
        return subprocess.run([BASH, str(HELPER), "test-caller", need], env=env, capture_output=True, text=True, timeout=60)

    def test_enough_room_clears_nothing(self):
        result = self.run_helper("7000")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("== test-caller: 7000 MB free on the Mac's own disk (needs 6144 MB)", result.stdout)
        for folder in (self.derived, self.uitest, self.caches, self.symbols):
            self.assertTrue(folder.exists(), folder)

    def test_room_after_the_regenerable_caches(self):
        result = self.run_helper("5000 7000")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("now 7000 MB free", result.stdout)
        self.assertFalse(self.derived.exists())
        self.assertFalse(self.uitest.exists())
        # Only Longroad's DerivedData and the UI tests' stores; the rest is Roger's call.
        for folder in (self.other_derived, self.caches, self.symbols):
            self.assertTrue(folder.exists(), folder)

    def test_still_short_names_what_rebuilds_itself_and_the_command(self):
        result = self.run_helper("5000 5622")
        self.assertEqual(result.returncode, 1)
        self.assertIn("only 5622 MB free on the Mac's own disk after clearing the regenerable caches; 6144 MB are needed.",
                      result.stderr)
        self.assertIn("The largest folders in ~/Library/Developer:", result.stderr)
        self.assertRegex(result.stderr, r"\n    \S+  ~/Library/Developer/CoreSimulator/Caches: the simulators' caches, rebuilt")
        self.assertRegex(result.stderr, r"\n    \S+  ~/Library/Developer/Xcode/iOS DeviceSupport: the iPhone's debug symbols")
        self.assertIn("xcrun simctl delete unavailable\n", result.stderr)
        self.assertTrue(result.stderr.rstrip().endswith(COMMAND), result.stderr[-400:])
        # Named, never cleared by the script.
        self.assertTrue(self.caches.exists())
        self.assertTrue(self.symbols.exists())

    def test_still_short_without_those_folders(self):
        shutil.rmtree(self.home / "Library" / "Developer" / "CoreSimulator" / "Caches")
        shutil.rmtree(self.home / "Library" / "Developer" / "Xcode" / "iOS DeviceSupport")
        result = self.run_helper("5000")
        self.assertEqual(result.returncode, 1)
        self.assertNotIn("CoreSimulator/Caches:", result.stderr)
        self.assertNotIn("iOS DeviceSupport:", result.stderr)
        self.assertTrue(result.stderr.rstrip().endswith(COMMAND))

    def test_the_room_must_be_whole_megabytes(self):
        result = self.run_helper("7000", need="6GB")
        self.assertEqual(result.returncode, 2)
        self.assertIn('not "6GB"', result.stderr)


if __name__ == "__main__":
    unittest.main()
