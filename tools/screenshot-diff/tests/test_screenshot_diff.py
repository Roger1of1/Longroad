"""tools/screenshot-diff/screenshot_diff.py: its PNG reader, its verdict and the `keep` command (6 December 2026).

Standard library only, so it runs on the Mac's own python3 too. The pictures are made here, a few rows of a few pixels, with
each of PNG's five row filters written the textbook way (PNG specification, section 9), so the reader is checked against an
encoder it does not share code with. On the screenshots of the rounds on 7f1a7d9b and 0db3657b (not committed here: they are
what this tool keeps out of the repository) the reader matched Pillow on all 264, and the verdicts were the 181 status-bar-only
pictures the same (once that bar was made equal), the 24 with noise the same, the other 59 changed.
"""

import json
import os
import random
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1]
ROOT = TOOL.parents[1]
sys.path.insert(0, str(TOOL))
import screenshot_diff  # noqa: E402
from screenshot_diff import Unreadable, compare  # noqa: E402


def paeth(a, b, c):
    """The PNG specification's predictor, written as it reads there."""
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def filtered(kind, row, prior, bpp):
    out = bytearray()
    for i, value in enumerate(row):
        a = row[i - bpp] if i >= bpp else 0
        b = prior[i]
        c = prior[i - bpp] if i >= bpp else 0
        predictor = (0, a, b, (a + b) // 2, paeth(a, b, c))[kind]
        out.append((value - predictor) % 256)
    return bytes(out)


def chunk(kind, body):
    return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)


def png(width, height, pixels, channels=3, filters=(0, 1, 2, 3, 4), depth=8, color=None, interlace=0, split=2):
    """A PNG of `pixels` (rows of `width` * `channels` bytes), row y filtered with filters[y % len(filters)], its image data
    in `split` IDAT chunks."""
    stride = width * channels
    raw = bytearray()
    prior = bytes(stride)
    for y in range(height):
        row = bytes(pixels[y * stride:(y + 1) * stride])
        kind = filters[y % len(filters)]
        raw.append(kind)
        raw += filtered(kind, row, prior, channels)
        prior = row
    data = zlib.compress(bytes(raw), 9)
    step = max(1, len(data) // split + 1)
    parts = [data[i:i + step] for i in range(0, len(data), step)]
    color = (2 if channels == 3 else 6) if color is None else color
    header = struct.pack(">IIBBBBB", width, height, depth, color, 0, 0, interlace)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"gAMA", struct.pack(">I", 45455))
            + b"".join(chunk(b"IDAT", part) for part in parts) + chunk(b"IEND", b""))


def picture(width, height, channels=3, seed=1):
    rng = random.Random(seed)
    return bytearray(rng.randrange(256) for _ in range(width * height * channels))


def decoded(data):
    image = screenshot_diff.Png(data)
    prior = bytearray(image.stride)
    out = bytearray()
    for y in range(image.height):
        row = image.filtered(y)
        prior = screenshot_diff.unfilter(row[0], bytearray(row[1:]), prior, image.channels)
        out += prior
    return bytes(out)


class Reader(unittest.TestCase):

    def test_each_filter_decodes_to_the_pixels(self):
        for channels in (3, 4):
            pixels = picture(7, 6, channels, seed=channels)
            for kind in range(5):
                with self.subTest(channels=channels, filter=kind):
                    self.assertEqual(decoded(png(7, 6, pixels, channels, filters=(kind,))), bytes(pixels))
            with self.subTest(channels=channels, filters="mixed"):
                self.assertEqual(decoded(png(7, 6, pixels, channels, filters=(4, 2, 1, 3, 0, 4))), bytes(pixels))

    def test_smooth_pictures_decode_too(self):
        """Gradients, where the Paeth predictor picks each of its three neighbours."""
        width, height = 23, 9
        pixels = bytearray()
        for y in range(height):
            for x in range(width):
                pixels += bytes(((x * 11 + y * 3) % 256, (x * x + y * 7) % 256, (255 - x * y) % 256))
        for kind in range(5):
            with self.subTest(filter=kind):
                self.assertEqual(decoded(png(width, height, pixels, filters=(kind,))), bytes(pixels))

    def test_what_it_does_not_read(self):
        pixels = picture(4, 3)
        cases = {
            "not a PNG": b"GIF89a" + bytes(40),
            "16-bit": png(4, 3, pixels, depth=16),
            "a palette": png(4, 3, pixels, color=3),
            "grey": png(4, 3, pixels, color=0),
            "interlaced": png(4, 3, pixels, interlace=1),
            "cut short": png(4, 3, pixels)[:-30],
        }
        for name, data in cases.items():
            with self.subTest(name):
                with self.assertRaises(Unreadable):
                    decoded(data)

    def test_an_unknown_filter_is_unreadable(self):
        good = png(4, 3, picture(4, 3))
        image = screenshot_diff.Png(good)
        raw = bytearray(image.raw)
        raw[0] = 5
        body = struct.pack(">IIBBBBB", 4, 3, 8, 2, 0, 0, 0)
        bad = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", body) + chunk(b"IDAT", zlib.compress(bytes(raw))) + chunk(b"IEND", b"")
        with self.assertRaises(Unreadable):
            decoded(bad)


class Verdicts(unittest.TestCase):

    def setUp(self):
        self.width, self.height = 40, 30
        self.pixels = picture(self.width, self.height)
        self.old = png(self.width, self.height, self.pixels, filters=(4, 2))

    def changed(self, edits, filters=(4, 2)):
        pixels = bytearray(self.pixels)
        for (x, y, channel), delta in edits.items():
            index = (y * self.width + x) * 3 + channel
            pixels[index] = max(0, min(255, pixels[index] + delta))
        return png(self.width, self.height, pixels, filters=filters)

    def test_the_same_bytes(self):
        self.assertTrue(compare(self.old, self.old).same)

    def test_the_same_pixels_written_another_way(self):
        verdict = compare(self.old, png(self.width, self.height, self.pixels, filters=(1, 3, 0)))
        self.assertTrue(verdict.same, verdict.reason)
        self.assertEqual(verdict.reason, "the same pixels")

    def test_noise_of_three_levels_is_the_same_picture(self):
        edits = {(3, 2, 0): 3, (10, 15, 1): -2, (39, 29, 2): 1, (0, 29, 0): -3}
        verdict = compare(self.old, self.changed(edits))
        self.assertTrue(verdict.same, verdict.reason)
        self.assertIn("4 pixels at most 3 levels apart", verdict.reason)

    def test_four_levels_is_a_change(self):
        new = self.changed({(5, 7, 2): 4})
        # The pixel is not at a channel's limit, so the edit is a real 4.
        self.assertNotIn(self.pixels[(7 * self.width + 5) * 3 + 2], (0, 1, 2, 3, 252, 253, 254, 255))
        verdict = compare(self.old, new)
        self.assertFalse(verdict.same)
        self.assertEqual(verdict.row, 7)

    def test_noise_on_more_than_a_hundredth_of_the_pixels_is_a_change(self):
        # 1% of 1200 pixels is 12: 12 pixels one level apart are the same picture, 13 are not.
        twelve = {(x, 4, 0): (1 if self.pixels[(4 * self.width + x) * 3] < 255 else -1) for x in range(12)}
        self.assertTrue(compare(self.old, self.changed(twelve)).same)
        thirteen = {(x, 4, 0): (1 if self.pixels[(4 * self.width + x) * 3] < 255 else -1) for x in range(13)}
        verdict = compare(self.old, self.changed(thirteen))
        self.assertFalse(verdict.same)
        self.assertIn("13 pixels different", verdict.reason)

    def test_a_change_anywhere_is_found(self):
        """The first row, the last row, and a clock-sized patch at the top (the status bar the round now pins)."""
        for y in (0, self.height - 1):
            with self.subTest(row=y):
                verdict = compare(self.old, self.changed({(20, y, 1): 120}))
                self.assertFalse(verdict.same)
                self.assertEqual(verdict.row, y)
        clock = {(x, y, c): 90 for x in range(6, 12) for y in range(1, 3) for c in range(3)}
        self.assertFalse(compare(self.old, self.changed(clock)).same)

    def test_a_change_after_identical_rows_is_found(self):
        """Rows stored the same in both files are skipped only while the rows above them decoded the same."""
        pixels = bytearray(self.pixels)
        pixels[(20 * self.width + 3) * 3] ^= 0x80
        new = png(self.width, self.height, pixels, filters=(4, 2))
        verdict = compare(self.old, new)
        self.assertFalse(verdict.same)
        self.assertEqual(verdict.row, 20)

    def test_another_size_or_kind(self):
        smaller = png(self.width, self.height - 1, self.pixels[:self.width * (self.height - 1) * 3])
        self.assertFalse(compare(self.old, smaller).same)
        with_alpha = bytearray()
        for i in range(0, len(self.pixels), 3):
            with_alpha += self.pixels[i:i + 3] + b"\xff"
        verdict = compare(self.old, png(self.width, self.height, with_alpha, channels=4))
        self.assertFalse(verdict.same)
        self.assertIn("channels", verdict.reason)

    def test_unreadable_is_raised_not_judged(self):
        with self.assertRaises(Unreadable):
            compare(self.old, b"not a picture")


class Keep(unittest.TestCase):
    """The `keep` command in a git checkout: committed pictures, then a round's new set over them."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="screenshot-diff-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.repo = self.tmp / "repo"
        self.shots = self.repo / "docs" / "ui-screenshots"
        self.shots.mkdir(parents=True)
        self.env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        self.env.update(HOME=str(self.tmp), GIT_CONFIG_NOSYSTEM="1")
        self.git("init", "-q")
        self.base = {name: picture(12, 10, seed=seed) for seed, name in enumerate(
            ("noise.png", "real.png", "same.png", "broken.png", "gone.png"), start=1)}
        for name, pixels in self.base.items():
            (self.shots / name).write_bytes(png(12, 10, pixels, filters=(4,)))
        (self.shots / "audit_lab.txt").write_text("[audit-lab] text evidence\n")
        (self.shots / "evidence").mkdir()
        (self.shots / "evidence" / "kept.png").write_bytes(png(12, 10, self.base["same.png"]))
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "the last round")
        self.committed = {name: (self.shots / name).read_bytes() for name in self.base}

    def git(self, *args):
        command = ["git", "-c", "user.name=Longroad test", "-c", "user.email=test@example.invalid",
                   "-c", "commit.gpgsign=false", *args]
        return subprocess.run(command, cwd=self.repo, env=self.env, check=True, capture_output=True, timeout=60)

    def new_round(self):
        """What the round leaves: the previous set removed, the new one written by sips (here: by png())."""
        for name in self.base:
            (self.shots / name).unlink()
        noisy = bytearray(self.base["noise.png"])
        noisy[5] = (noisy[5] + 2) % 256 if noisy[5] < 250 else noisy[5] - 2
        real = bytearray(self.base["real.png"])
        real[40] = (real[40] + 128) % 256
        (self.shots / "noise.png").write_bytes(png(12, 10, noisy, filters=(2,)))
        (self.shots / "real.png").write_bytes(png(12, 10, real, filters=(4,)))
        (self.shots / "same.png").write_bytes(self.committed["same.png"])
        (self.shots / "broken.png").write_bytes(b"\x89PNG\r\n\x1a\n not really")
        (self.shots / "fresh.png").write_bytes(png(12, 10, picture(12, 10, seed=9)))

    def run_keep(self):
        result = subprocess.run([sys.executable, "-I", "-B", str(TOOL / "screenshot_diff.py"), "keep", str(self.shots)],
                                env=self.env, capture_output=True, text=True, timeout=120)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_a_round_keeps_what_did_not_change(self):
        self.new_round()
        output = self.run_keep()
        self.assertEqual((self.shots / "noise.png").read_bytes(), self.committed["noise.png"])
        self.assertEqual((self.shots / "same.png").read_bytes(), self.committed["same.png"])
        self.assertNotEqual((self.shots / "real.png").read_bytes(), self.committed["real.png"])
        self.assertFalse((self.shots / "gone.png").exists())
        status = self.git("status", "--porcelain", "--", "docs/ui-screenshots").stdout.decode().split("\n")
        changed = sorted(line[3:] for line in status if line)
        self.assertEqual(changed, ["docs/ui-screenshots/broken.png", "docs/ui-screenshots/fresh.png",
                                   "docs/ui-screenshots/gone.png", "docs/ui-screenshots/real.png"])
        lines = output.strip().split("\n")
        self.assertIn("changed real.png: row 1: a channel 128 levels apart", lines)
        self.assertTrue(any(line.startswith("unreadable broken.png: ") for line in lines), output)
        self.assertEqual(lines[-1], "screenshot-diff: of 5 pictures, 1 changed, 1 new, 1 kept as committed (the same within"
                                    " rendering noise), 1 already the same bytes, 1 unreadable (left as new)")

    def test_against_another_commit(self):
        (self.shots / "real.png").write_bytes(png(12, 10, self.base["noise.png"], filters=(4,)))
        self.git("commit", "-q", "-am", "real.png replaced")
        (self.shots / "real.png").write_bytes(png(12, 10, self.base["real.png"], filters=(1,)))
        output = self.run_keep()
        self.assertIn("changed real.png", output)
        result = subprocess.run([sys.executable, "-I", "-B", str(TOOL / "screenshot_diff.py"), "keep", str(self.shots),
                                 "--against", "HEAD~1"], env=self.env, capture_output=True, text=True, timeout=120)
        self.assertIn("1 kept as committed", result.stdout)
        self.assertEqual((self.shots / "real.png").read_bytes(), self.committed["real.png"])

    def test_outside_git_it_keeps_nothing_and_does_not_fail(self):
        outside = self.tmp / "outside"
        outside.mkdir()
        (outside / "a.png").write_bytes(png(2, 2, picture(2, 2)))
        result = subprocess.run([sys.executable, "-I", "-B", str(TOOL / "screenshot_diff.py"), "keep", str(outside)],
                                env={**self.env, "GIT_CEILING_DIRECTORIES": str(self.tmp)}, capture_output=True, text=True,
                                timeout=60)
        self.assertEqual(result.returncode, 0)
        self.assertIn("not in a git checkout", result.stdout)


class TheRound(unittest.TestCase):
    """Where tools/mac-close-out.sh pins the status bar and calls `keep` (the order matters; nothing here runs the round)."""

    def setUp(self):
        self.script = (ROOT / "tools" / "mac-close-out.sh").read_text(encoding="utf-8")

    def position(self, text):
        index = self.script.find(text)
        self.assertGreaterEqual(index, 0, "tools/mac-close-out.sh no longer has: %s" % text)
        return index

    def test_the_bar_is_pinned_for_both_passes_and_cleared_after(self):
        pin = self.position('pin_status_bar "${SIM_ID}"')
        main_pass = self.position("xcodebuild test -project Longroad.xcodeproj -scheme Longroad -destination \"${SIM_DESTINATION}\"")
        wide_pin = self.position('pin_status_bar "${WIDE_ID}"')
        wide_pass = self.position('-destination "${WIDE_DESTINATION}"')
        clear = self.position('status_bar "${pinned}" clear')
        self.assertLess(pin, main_pass)
        self.assertLess(main_pass, wide_pin)
        self.assertLess(wide_pin, wide_pass)
        self.assertLess(wide_pass, clear)

    def test_keep_runs_after_the_new_set_and_before_the_commit(self):
        sips = self.position("sips -Z 1000")
        keep = self.position("tools/screenshot-diff/screenshot_diff.py keep docs/ui-screenshots")
        add = self.position("git add -A docs/ui-screenshots")
        self.assertLess(sips, keep)
        self.assertLess(keep, add)

    def test_the_simulator_is_the_newest_runtimes_device_of_that_name(self):
        """sim_udid's Python, run on a listing like `xcrun simctl list -j devices available` prints."""
        start = self.position("sim_udid() {")
        code_start = self.script.index("python3 -I -c '", start) + len("python3 -I -c '")
        code = self.script[code_start:self.script.index("' \"$1\" 2>/dev/null || true", code_start)]
        listing = {"devices": {
            "com.apple.CoreSimulator.SimRuntime.iOS-18-6": [{"name": "iPhone 17 Pro", "udid": "OLD-RUNTIME"}],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-1": [{"name": "iPhone 17 Pro Max", "udid": "PRO-MAX"},
                                                             {"name": "iPhone 17 Pro", "udid": "NEWEST"}],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-0": [{"name": "iPhone 17 Pro", "udid": "OLDER"}],
            "com.apple.CoreSimulator.SimRuntime.watchOS-26-1": [{"name": "iPhone 17 Pro", "udid": "NOT-IOS"}],
        }}
        cases = {"iPhone 17 Pro": "NEWEST", "iPhone 17 Pro Max": "PRO-MAX", "iPhone SE": ""}
        for name, expected in cases.items():
            with self.subTest(name):
                result = subprocess.run([sys.executable, "-I", "-c", code, name], input=json.dumps(listing), text=True,
                                        capture_output=True, timeout=60)
                self.assertEqual((result.returncode, result.stdout.strip()), (0, expected), result.stderr)
        empty = subprocess.run([sys.executable, "-I", "-c", code, "iPhone 17 Pro"], input="", text=True,
                               capture_output=True, timeout=60)
        self.assertEqual((empty.returncode, empty.stdout.strip()), (0, ""), empty.stderr)

    def test_its_tests_run_with_the_other_tools(self):
        runner = (ROOT / "tools" / "linux-check" / "python-tests.sh").read_text(encoding="utf-8")
        self.assertTrue("tools/screenshot-diff/tests" in runner, "tools/linux-check/python-tests.sh does not run them")


if __name__ == "__main__":
    unittest.main()
