"""tools/mac-build-volume.sh: the T7's build cache volume, mounted and readable (28 November 2026).

Standard library only, so it runs on the Mac's own python3 too. hdiutil is a stand-in on PATH (fake_hdiutil.py: it logs its
calls and plays `hdiutil info` in Apple's text layout), and the volume and the image are folders under a temporary
"Volumes" whose names have the real ones' spaces and Chinese characters. A dead mount is a volume path that is listed but
cannot be read: a symbolic link to nothing.

The real volume and image are never touched: every test sets LONGROAD_BUILD_VOLUME and LONGROAD_BUILD_IMAGE, and the
stand-in comes first on PATH (the round runs these tests on the Mac while its own build uses the volume).
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
HELPER = ROOT / "tools" / "mac-build-volume.sh"
VOLUME_NAME = "Longroad Build"
T7_NAME = "T7 Shield"
IMAGE_NAME = "Longroad 编译缓存 (Longroad build cache).sparsebundle"


def stand_in_hdiutil(bin_dir: Path) -> None:
    """bin/hdiutil: runs fake_hdiutil.py with this python3."""
    script = bin_dir / "hdiutil"
    script.write_text(f'#!/bin/sh\nexec "{sys.executable}" -I -B "{HERE / "fake_hdiutil.py"}" "$@"\n', encoding="utf-8")
    script.chmod(0o755)


def clean_environment(**extra) -> dict:
    """This process's environment without the Longroad variables a round sets (LONGROAD_DERIVED_DATA, ...), plus extra."""
    env = {key: value for key, value in os.environ.items() if not key.startswith("LONGROAD_")}
    env.update(extra)
    return env


class BuildVolume(unittest.TestCase):
    """The helper on its own."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="mac-build-volume-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        volumes = self.tmp / "Volumes"
        (volumes / T7_NAME).mkdir(parents=True)
        self.volume = volumes / VOLUME_NAME
        self.image = volumes / T7_NAME / IMAGE_NAME
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir()
        stand_in_hdiutil(bin_dir)
        self.state_file = self.tmp / "hdiutil-state.json"
        self.env = clean_environment(PATH=f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
                                     LONGROAD_BUILD_VOLUME=str(self.volume), LONGROAD_BUILD_IMAGE=str(self.image),
                                     FAKE_HDIUTIL_STATE=str(self.state_file))

    # ---- the scene ----

    def image_on_the_t7(self):
        self.image.mkdir()
        (self.image / "Info.plist").write_text("<plist/>\n")
        (self.image / "bands").mkdir()

    def healthy_volume(self):
        self.volume.mkdir()
        (self.volume / "DerivedData-LongroadCloseOut").mkdir()

    def dead_volume(self):
        """Listed, but every read fails: what the T7 left behind on 28 November 2026."""
        self.volume.symlink_to(self.tmp / "gone" / "disk9s2")

    def hdiutil(self, attached: bool, others=(), **options):
        state = {"image": str(self.image), "volume": str(self.volume), "device": "/dev/disk9", "attached": attached,
                 "others": list(others), "calls": []}
        state.update(options)
        self.state_file.write_text(json.dumps(state, ensure_ascii=False), encoding="utf-8")

    def other_images(self):
        """Other disk images attached on other devices, listed around the build image's block: an image elsewhere, one whose
        path starts with the build image's, one of the same name on another drive, and one mounted at a look-alike name."""
        volumes = self.tmp / "Volumes"
        return [
            {"image": "/Users/someone/Downloads/Xcode_26.dmg", "device": "/dev/disk4", "mount": "/Volumes/Xcode"},
            {"image": f"{self.image}.old", "device": "/dev/disk5", "mount": str(volumes / "Longroad Build old")},
            {"image": str(volumes / f"{T7_NAME} 1" / IMAGE_NAME), "device": "/dev/disk6", "mount": ""},
            {"image": str(volumes / "Backup" / "cache.sparsebundle"), "device": "/dev/disk7",
             "mount": str(volumes / f"{VOLUME_NAME} 1")},
        ]

    # ---- running it ----

    def run_helper(self, *args):
        command = ["bash", str(HELPER), *(args or ("mac-close-out",))]
        return subprocess.run(command, env=self.env, capture_output=True, text=True, timeout=60)

    def state(self):
        return json.loads(self.state_file.read_text(encoding="utf-8")) if self.state_file.exists() else {"calls": []}

    def calls(self):
        return self.state()["calls"]

    def assert_readable(self):
        self.assertTrue(self.volume.is_dir() and not self.volume.is_symlink(), "the volume is a readable folder again")
        os.listdir(self.volume)

    def assert_only_the_build_image_detached(self):
        for call in self.calls():
            if call[0] == "detach":
                self.assertEqual(call[-1], "/dev/disk9", f"only the build image's device is ever detached: {call}")

    def assert_says_why_in_chinese_first(self, done, *english):
        lines = done.stderr.splitlines()
        self.assertTrue(lines, "a message")
        self.assertIn("mac-close-out：T7 上的编译缓存", lines[0])
        self.assertTrue(any("一" <= ch <= "鿿" for ch in lines[0]), lines[0])
        for words in english:
            self.assertIn(words, done.stderr)

    # ---- the cases ----

    def test_a_readable_volume_calls_no_hdiutil(self):
        self.image_on_the_t7()
        self.healthy_volume()
        self.hdiutil(attached=True)
        done = self.run_helper()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout.splitlines(), [f"== mac-close-out: the build cache volume is mounted and readable "
                                                     f"({self.volume})"])
        self.assertEqual(self.calls(), [])
        self.assertTrue((self.volume / "DerivedData-LongroadCloseOut").is_dir(), "nothing in it touched")

    def test_a_dead_attachment_is_detached_and_the_image_attached_again(self):
        # 28 November 2026: the T7 dropped off and came back; the old attachment was still listed, its volume unreadable.
        for layout in ("padded", "tabs"):
            with self.subTest(layout=layout):
                self.setUp()
                self.image_on_the_t7()
                self.dead_volume()
                self.hdiutil(attached=True, others=self.other_images(), layout=layout, position=2)
                done = self.run_helper()
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertEqual(self.calls(), [["info"], ["detach", "/dev/disk9"], ["attach", str(self.image)]])
                self.assert_readable()
                self.assertEqual(len(done.stdout.splitlines()), 1, done.stdout)
                self.assertIn("a dead attachment", done.stdout)
                self.assertIn("detached /dev/disk9 and attached the image again", done.stdout)
                self.assertEqual([o["device"] for o in self.state()["others"]], ["/dev/disk4", "/dev/disk5", "/dev/disk6",
                                                                                  "/dev/disk7"], "the others stay")

    def test_a_detach_that_needs_force(self):
        self.image_on_the_t7()
        self.dead_volume()
        self.hdiutil(attached=True, others=self.other_images()[:1], detach=[16])
        done = self.run_helper()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.calls(), [["info"], ["detach", "/dev/disk9"], ["detach", "-force", "/dev/disk9"],
                                        ["attach", str(self.image)]])
        self.assert_readable()

    def test_a_detach_that_fails_even_forced_stops_without_attaching(self):
        self.image_on_the_t7()
        self.dead_volume()
        self.hdiutil(attached=True, detach=[16, 16])
        done = self.run_helper()
        self.assertEqual(done.returncode, 1)
        self.assertEqual(self.calls(), [["info"], ["detach", "/dev/disk9"], ["detach", "-force", "/dev/disk9"]])
        self.assert_says_why_in_chinese_first(done, "attached as /dev/disk9 but cannot be read",
                                              "hdiutil detach -force /dev/disk9` failed: hdiutil: detach failed - Resource busy",
                                              "Restart the Mac (with the T7 plugged in)", "the Mac's own disk")
        self.assertNotIn("Eject", done.stderr)
        self.assertNotIn("plug it back in", done.stderr)
        self.assertIn("要重启 Mac", done.stderr)
        self.assertEqual(done.stdout, "")

    def test_an_image_not_attached_is_attached(self):
        self.image_on_the_t7()
        self.hdiutil(attached=False, others=self.other_images()[:1])
        done = self.run_helper()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.calls(), [["info"], ["attach", str(self.image)]])
        self.assert_readable()
        self.assertIn("mounted the T7's image; the build cache volume is readable", done.stdout)

    def test_a_missing_image_exits_1_and_calls_no_hdiutil(self):
        # The T7 not connected (or not back yet): nothing to attach, and a dead attachment, if any, is left for the next run.
        for dead in (False, True):
            with self.subTest(dead_mount_left=dead):
                self.setUp()
                if dead:
                    self.dead_volume()
                self.hdiutil(attached=dead)
                done = self.run_helper()
                self.assertEqual(done.returncode, 1)
                self.assertEqual(self.calls(), [])
                self.assert_says_why_in_chinese_first(done, "its image is not there (is the T7 connected?)", str(self.image),
                                                      "Plug the T7 back in")
                self.assertIn("T7 没插上", done.stderr.splitlines()[0])

    def test_other_images_are_never_detached(self):
        # The build image is not attached; four others are, one at a look-alike volume name: none of them is touched.
        self.image_on_the_t7()
        self.hdiutil(attached=False, others=self.other_images())
        done = self.run_helper()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.calls(), [["info"], ["attach", str(self.image)]])
        self.assertEqual(len(self.state()["others"]), 4)
        self.assert_readable()

    def test_a_live_volume_macos_will_not_let_it_read_is_left_alone(self):
        # Not a dead mount: a permission (macOS's privacy settings). A stand-in ls refuses the volume, as macOS would.
        self.image_on_the_t7()
        self.healthy_volume()
        self.hdiutil(attached=True)
        bin_dir = self.tmp / "bin"
        real_ls = shutil.which("ls")
        (bin_dir / "ls").write_text(
            '#!/bin/sh\nfor a in "$@"; do\n  if [ "$a" = "$FAKE_LS_DENIED/" ]; then\n'
            '    echo "ls: $a: Operation not permitted" >&2; exit 1\n  fi\ndone\n'
            f'exec "{real_ls}" "$@"\n')
        (bin_dir / "ls").chmod(0o755)
        self.env["FAKE_LS_DENIED"] = str(self.volume)
        done = self.run_helper()
        self.assertEqual(done.returncode, 1)
        self.assertEqual(self.calls(), [], "no hdiutil: nothing detached")
        self.assert_says_why_in_chinese_first(done, "Operation not permitted", "so nothing was detached", "Full Disk Access")
        self.assertTrue((self.volume / "DerivedData-LongroadCloseOut").is_dir())

    def test_the_old_way_fails_as_on_28_november(self):
        # The stand-in's own check: attaching an image whose dead attachment is still listed fails, as the round's attach did.
        self.image_on_the_t7()
        self.dead_volume()
        self.hdiutil(attached=True)
        done = subprocess.run(["hdiutil", "attach", str(self.image)], env=self.env, capture_output=True, text=True,
                              timeout=30)
        self.assertEqual(done.returncode, 1)
        self.assertIn("Bad file descriptor", done.stderr)

    def test_an_attach_that_fails_exits_1(self):
        self.image_on_the_t7()
        self.hdiutil(attached=False, attach_error="no mountable file systems")
        done = self.run_helper()
        self.assertEqual(done.returncode, 1)
        self.assertEqual(self.calls(), [["info"], ["attach", str(self.image)]])
        self.assert_says_why_in_chinese_first(done, "`hdiutil attach` failed: hdiutil: attach failed - no mountable file systems")

    def test_a_volume_still_unreadable_after_attaching_exits_1(self):
        # The dead mount point is still there although the image is no longer listed: macOS mounts the image beside it, as
        # "Longroad Build 1", and the volume's own path still cannot be read.
        self.image_on_the_t7()
        self.dead_volume()
        self.hdiutil(attached=False)
        done = self.run_helper()
        self.assertEqual(done.returncode, 1)
        self.assertEqual(self.calls(), [["info"], ["attach", str(self.image)]])
        self.assert_says_why_in_chinese_first(done, "still cannot be read or written", "hdiutil info")
        self.assertTrue(Path(f"{self.volume} 1").is_dir())

    def test_the_paths_with_spaces_and_chinese_characters_reach_hdiutil_whole(self):
        self.image_on_the_t7()
        self.dead_volume()
        self.hdiutil(attached=True)
        done = self.run_helper("widget-sim-check")
        self.assertEqual(done.returncode, 0, done.stderr)
        attach = self.calls()[-1]
        self.assertEqual(attach, ["attach", str(self.image)])
        self.assertIn("Longroad 编译缓存 (Longroad build cache).sparsebundle", attach[1])
        self.assertIn("== widget-sim-check: ", done.stdout)
        self.assertIn(f"({self.volume})", done.stdout)

    def test_every_case_detaches_only_the_build_images_device(self):
        # The dead attachment among the others again, with each layout and position: the one device detached is /dev/disk9.
        for position in (0, 4):
            with self.subTest(position=position):
                self.setUp()
                self.image_on_the_t7()
                self.dead_volume()
                self.hdiutil(attached=True, others=self.other_images(), position=position, detach=[1])
                done = self.run_helper()
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assert_only_the_build_image_detached()
                self.assertEqual(len(self.state()["others"]), 4)

    def test_without_a_callers_name_it_is_a_usage_error(self):
        done = subprocess.run(["bash", str(HELPER)], env=self.env, capture_output=True, text=True, timeout=30)
        self.assertEqual(done.returncode, 2)
        self.assertIn("usage:", done.stderr)
        self.assertEqual(self.calls(), [])


if __name__ == "__main__":
    unittest.main(verbosity=1)
