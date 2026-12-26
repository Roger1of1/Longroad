#!/usr/bin/env python3
"""Tests for tools/widget-sim-check/analyze.py on synthetic screenshots: a "widget" that cycles through pictures counts as
moving, one that never changes as a still, a status bar that ticks is ignored, the regions that change are found without being
told, bottom-up and 24-bit BMPs read as the simulator's top-down 32-bit ones do, and the contact sheets are PNGs of the right
size; the figure's changes of action; and (20 November 2026, review B-9 and B-24) the blank screenshots, a frame without the
figure or with a scrap of it among a walk, stop, stretch and walk, the verdict and its exit status, and times.json.

    python3 -I tools/widget-sim-check/tests/test_analyze.py
"""
from __future__ import annotations

import json
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import analyze  # noqa: E402

# A 3x screen of 60 x 100 points: 180 x 300 px. The moving widget is the square at (6, 30) pt, 20 pt a side; the still one at
# (34, 30) pt; the status bar's top 10 pt changes in every shot.
SCALE = 3
WIDTH_PT, HEIGHT_PT = 60, 100
MOVING_PT = (6, 30, 20, 20)
STILL_PT = (34, 30, 20, 20)


def inside(x: int, y: int, rect) -> bool:
    rx, ry, rw, rh = (v * SCALE for v in rect)
    return rx <= x < rx + rw and ry <= y < ry + rh


def picture(frame: int):
    def pixel(x: int, y: int):
        if y < 10 * SCALE:
            return (frame * 40 % 256, 0, 0)            # the status bar's clock
        if inside(x, y, MOVING_PT):
            # a bar sliding across the moving widget, one position a frame, five positions in all
            bar = (x // SCALE - MOVING_PT[0]) // 4
            return (0, 200, 0) if bar == frame % 5 else (230, 230, 230)
        if inside(x, y, STILL_PT):
            return (20, 20, 200)
        return (240, 240, 250)
    return pixel


class Analyze(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        cls.scratch = Path(tempfile.mkdtemp(prefix="widget-sim-test-"))
        cls.shots = cls.scratch / "shots"
        cls.shots.mkdir()
        for frame in range(12):
            analyze.write_bmp(cls.shots / f"shot-{frame:02d}.bmp", WIDTH_PT * SCALE, HEIGHT_PT * SCALE, picture(frame))

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.scratch, ignore_errors=True)

    def run_analysis(self, rects, out_name: str):
        return analyze.analyze(self.shots, WIDTH_PT, rects, 12, self.scratch / out_name)

    def test_a_loop_moves_and_a_still_is_still(self):
        report = self.run_analysis([("touch-test", list(MOVING_PT)), ("prototype", list(STILL_PT))], "out")
        moving, still = report["widgets"]["touch-test"], report["widgets"]["prototype"]
        self.assertEqual(report["scale"], SCALE)
        self.assertEqual(moving["distinct"], 5)
        self.assertEqual(moving["changes"], 11)
        self.assertEqual(moving["sequence"], [0, 1, 2, 3, 4] * 2 + [0, 1])
        self.assertEqual(moving["verdict"], "moves")
        self.assertEqual(still["distinct"], 1)
        self.assertEqual(still["changes"], 0)
        self.assertEqual(still["verdict"], "still")
        text = (self.scratch / "out" / "report.txt").read_text()
        self.assertIn("widget touch-test at (6, 30) 20 x 20 pt: 5 distinct picture(s), 11 change(s): MOVES", text)
        self.assertIn("widget prototype at (34, 30) 20 x 20 pt: 1 distinct picture(s), 0 change(s): STILL", text)
        self.assertEqual(json.loads((self.scratch / "out" / "report.json").read_text())["widgets"]["prototype"]["distinct"], 1)

    def test_the_regions_that_change_are_found_without_rectangles_and_the_status_bar_is_not_one(self):
        report = self.run_analysis([], "regions")
        self.assertEqual(len(report["regions"]), 1, report["regions"])
        region = report["regions"][0]
        x, y, w, h = region["rectPt"]
        # The moving square, to the change map's 8-point cells (it starts at 6 pt: its cells start at 0).
        self.assertLessEqual(x, MOVING_PT[0])
        self.assertLessEqual(y, MOVING_PT[1])
        self.assertGreaterEqual(x + w, MOVING_PT[0] + MOVING_PT[2] - 2)
        self.assertGreaterEqual(y + h, MOVING_PT[1] + MOVING_PT[3])
        self.assertLess(x + w, STILL_PT[0] + 1, "the still widget is no part of it")
        self.assertEqual(region["distinct"], 5)
        self.assertIn("no widget rectangle reported", analyze.summary(report))

    def test_nothing_moving_is_said(self):
        still = self.scratch / "still-shots"
        still.mkdir()
        for frame in range(3):
            analyze.write_bmp(still / f"s{frame}.bmp", WIDTH_PT * SCALE, HEIGHT_PT * SCALE, picture(0))
        report = analyze.analyze(still, WIDTH_PT, [], 12, self.scratch / "still-out")
        self.assertEqual(report["regions"], [])
        self.assertIn("nothing on the Home Screen moved", analyze.summary(report))

    def test_bottom_up_and_24_bit_bitmaps_read_like_top_down_32_bit_ones(self):
        width, height = 5, 4
        pixel = lambda x, y: (x * 50, y * 60, 7)  # noqa: E731
        top_down = self.scratch / "td.bmp"
        analyze.write_bmp(top_down, width, height, pixel)
        stride = ((24 * width + 31) // 32) * 4
        rows = b""
        for y in reversed(range(height)):
            row = b"".join(bytes((pixel(x, y)[2], pixel(x, y)[1], pixel(x, y)[0])) for x in range(width))
            rows += row + b"\x00" * (stride - len(row))
        header = struct.pack("<IiiHHIIiiII", 40, width, height, 1, 24, 0, len(rows), 0, 0, 0, 0)
        bottom_up = self.scratch / "bu.bmp"
        bottom_up.write_bytes(b"BM" + struct.pack("<IHHI", 14 + 40 + len(rows), 0, 0, 54) + header + rows)
        a, b = analyze.read_bmp(top_down), analyze.read_bmp(bottom_up)
        self.assertEqual((a.width, a.height), (b.width, b.height))
        self.assertEqual(a.rows, b.rows)
        self.assertEqual(a.rows[1][4 * 2:4 * 2 + 3], bytes((7, 60, 100)))   # B, G, R of pixel (2, 1)
        with self.assertRaises(ValueError):
            (self.scratch / "not.bmp").write_bytes(b"PNG")
            analyze.read_bmp(self.scratch / "not.bmp")

    def test_the_sheet_is_a_png_of_every_picture_at_a_pixel_a_point(self):
        self.run_analysis([("touch-test", list(MOVING_PT))], "sheet")
        data = (self.scratch / "sheet" / "sheet-touch-test.png").read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        width, height = struct.unpack(">II", data[16:24])
        # 12 pictures of 20 x 20 points, ten to a row, 4 px apart: 10 x 20 + 11 x 4 wide, 2 x 20 + 3 x 4 high.
        self.assertEqual((width, height), (244, 52))
        start = data.index(b"IDAT") + 4
        length = struct.unpack(">I", data[start - 8:start - 4])[0]
        raw = zlib.decompress(data[start:start + length])
        self.assertEqual(len(raw), height * (1 + 3 * width))

    def test_too_few_screenshots_is_an_error(self):
        lone = self.scratch / "lone"
        lone.mkdir()
        analyze.write_bmp(lone / "a.bmp", 3, 3, lambda x, y: (0, 0, 0))
        with self.assertRaises(ValueError):
            analyze.analyze(lone, 1, [], 0, self.scratch / "lone-out")


def figure_shot(width_pt: float, height_pt: float, shift_pt: int = 0):
    """A 40 x 60 pt "widget" (at 10, 20 pt) on a vertical sky gradient with a ground band, the diagnostic band at its bottom, and a
    dark "figure" of the given size standing on the ground line at x = 20 + shift pt."""
    widget = (10, 20, 40, 60)

    def pixel(x: int, y: int):
        px, py = x / SCALE, y / SCALE
        if inside(x, y, widget):
            wy = py - widget[1]
            if wy >= 60 * (1 - analyze.DIAGNOSTIC_SHARE):
                return (250, 250, 250) if int(px) % 3 else (0, 0, 0)       # the diagnostic line's text
            ground = 46
            if 20 + shift_pt <= px - widget[0] < 20 + shift_pt + width_pt and ground - height_pt <= wy < ground:
                return (60, 40, 30)
            if wy >= ground:
                return (110, 140, 90)
            return (180 - int(wy), 200 - int(wy), 240)
        return (240, 240, 250)
    return pixel, widget


class Actions(unittest.TestCase):
    """The figure's changes of action (19 November 2026): a walk whose legs open and close is one action; stopping (narrower)
    and raising the arms (taller) are changes."""

    def film(self, sizes, name):
        folder = Path(tempfile.mkdtemp(prefix=f"widget-sim-{name}-"))
        self.addCleanup(shutil.rmtree, folder, True)
        for i, (w, h, shift) in enumerate(sizes):
            pixel, widget = figure_shot(w, h, shift)
            analyze.write_bmp(folder / f"shot-{i:03d}.bmp", WIDTH_PT * SCALE, HEIGHT_PT * SCALE, pixel)
        shots = [analyze.read_bmp(f) for f in sorted(folder.glob("*.bmp"))]
        box = analyze.to_pixels(list(widget), SCALE)
        return analyze.actions(shots, box, SCALE, 0.25)

    def test_the_ink_box_is_the_figure_above_the_diagnostic_line(self):
        pixel, widget = figure_shot(8, 20)
        folder = Path(tempfile.mkdtemp(prefix="widget-sim-box-"))
        self.addCleanup(shutil.rmtree, folder, True)
        analyze.write_bmp(folder / "one.bmp", WIDTH_PT * SCALE, HEIGHT_PT * SCALE, pixel)
        found = analyze.ink_box(analyze.read_bmp(folder / "one.bmp"), analyze.to_pixels(list(widget), SCALE), SCALE)
        self.assertEqual(found, (20, 26, 28, 46))

    def test_a_walk_alone_is_one_action(self):
        walk = [(12 if i % 2 else 7, 20, 0) for i in range(24)]          # legs open and closed, every quarter second
        result = self.film(walk, "walk")
        self.assertEqual(result["actionChanges"], 0, result)
        self.assertEqual(result["verdict"], "one action")

    def test_walk_stop_arms_up_and_walk_again_changes_action(self):
        film = ([(12 if i % 2 else 7, 20, 0) for i in range(12)] + [(6, 20, 0)] * 8 + [(6, 28, 0)] * 8
                + [(12 if i % 2 else 7, 20, 0) for i in range(12)])
        result = self.film(film, "sequence")
        self.assertGreaterEqual(result["actionChanges"], 2, result)
        self.assertEqual(result["verdict"], "changes action")

    def test_no_figure_is_said(self):
        result = self.film([(0, 0, 0)] * 4, "empty")
        self.assertEqual(result["verdict"], "no figure found")
        self.assertEqual(result["blank"]["count"], 4)


# Walk, stop, arms up, walk again (as test_walk_stop_arms_up_and_walk_again_changes_action): every screenshot draws the figure.
SEQUENCE = ([(12 if i % 2 else 7, 20, 0) for i in range(12)] + [(6, 20, 0)] * 8 + [(6, 28, 0)] * 8
            + [(12 if i % 2 else 7, 20, 0) for i in range(12)])
WIDGET_PT = (10, 20, 40, 60)


class Blanks(unittest.TestCase):
    """Review B-9 (20 November 2026): a dropped frame shows more distinct pictures, so the count alone called a flickering widget
    moving. A screenshot without the figure, or with far less ink than the others, is blank and fails the check."""

    drawn: dict = {}

    def write(self, sizes, name, times=None):
        folder = Path(tempfile.mkdtemp(prefix=f"widget-sim-{name}-"))
        self.addCleanup(shutil.rmtree, folder, True)
        shots = folder / "shots"
        shots.mkdir()
        for i, size in enumerate(sizes):
            path = shots / f"shot-{i:03d}.bmp"
            if size not in self.drawn:                       # each picture drawn once, pixel by pixel; then copied
                analyze.write_bmp(path, WIDTH_PT * SCALE, HEIGHT_PT * SCALE, figure_shot(*size)[0])
                self.drawn[size] = path.read_bytes()
            path.write_bytes(self.drawn[size])
        if times is not None:
            entries = [{"file": f"shot-{i:03d}.bmp", "before": 1000 + t, "after": 1000 + t + 0.1, "ok": True}
                       for i, t in enumerate(times)]
            (shots / "times.json").write_text(json.dumps({"shots": entries}))
        return folder

    def analyse(self, folder, expected=("touch-test",)):
        return analyze.analyze(folder / "shots", WIDTH_PT, [("touch-test", list(WIDGET_PT))], 12, folder / "out", 0.25,
                               list(expected))

    def test_the_sequence_without_a_gap_passes(self):
        report = self.analyse(self.write(SEQUENCE, "whole"))
        widget = report["widgets"]["touch-test"]
        self.assertEqual(widget["verdict"], "moves")
        self.assertEqual(widget["actions"]["verdict"], "changes action")
        self.assertEqual(widget["actions"]["blank"]["count"], 0, widget["actions"]["blank"])
        self.assertTrue(report["check"]["passed"], report["check"])
        text = analyze.summary(report)
        self.assertIn("CHECK PASSED", text)
        self.assertIn("0 blank screenshot(s)", text)

    def test_a_frame_without_the_figure_is_blank_and_fails(self):
        film = list(SEQUENCE)
        film[15] = (0, 0, 0)                                  # standing, then nothing for one screenshot, then standing
        report = self.analyse(self.write(film, "gap"))
        widget = report["widgets"]["touch-test"]
        self.assertEqual(widget["verdict"], "moves", "the count of pictures alone still says it moves")
        self.assertEqual(widget["actions"]["blank"]["shots"], [15])
        self.assertFalse(report["check"]["passed"])
        self.assertIn("touch-test: 1 blank screenshot(s), at [15]", report["check"]["problems"])
        self.assertIn("CHECK FAILED", analyze.summary(report).splitlines()[-1])

    def test_a_frame_with_far_less_ink_than_the_median_is_blank(self):
        film = list(SEQUENCE)
        film[30] = (2, 3, 0)                                  # a scrap of the figure: a frame half drawn
        report = self.analyse(self.write(film, "scrap"))
        blank = report["widgets"]["touch-test"]["actions"]["blank"]
        self.assertEqual(blank["shots"], [30], blank)
        self.assertLess(blank["inkAreaPt2"][30], blank["thresholdPt2"])
        self.assertFalse(report["check"]["passed"])

    def test_a_widget_the_ui_test_did_not_find_fails(self):
        report = self.analyse(self.write(SEQUENCE, "missing"), expected=("touch-test", "prototype"))
        self.assertEqual(report["check"]["problems"], ["prototype: not found by the UI test"])

    def test_no_rectangle_at_all_fails(self):
        folder = self.write(SEQUENCE[:4], "none")
        report = analyze.analyze(folder / "shots", WIDTH_PT, [], 12, folder / "out", 0.25)
        self.assertFalse(report["check"]["passed"])

    def test_a_walk_alone_passes_and_its_one_action_is_said(self):
        # Until 26 December 2026 it failed: the motion test had a bare ground behind him, the widget that is filmed now has a coast.
        walk = [((7, 12, 9)[i % 3], 20, 0) for i in range(24)]
        report = self.analyse(self.write(walk, "walk"))
        self.assertTrue(report["check"]["passed"], report["check"])
        self.assertIn("0 change(s) of action: ONE ACTION", analyze.summary(report))

    def test_a_widget_that_waits_need_not_move_and_must_be_there(self):
        still = self.write([(7, 20, 0)] * 12, "still")
        self.assertEqual(self.analyse(still)["check"]["problems"], ["touch-test: still (1 distinct picture(s))"])
        rects = [("touch-test", list(WIDGET_PT))]
        for present, problems in ((["touch-test"], []), (["prototype"], ["prototype: not found by the UI test"])):
            report = analyze.analyze(still / "shots", WIDTH_PT, rects, 12, still / "out", 0.25, [], present)
            self.assertEqual(report["check"]["problems"][1:], problems)
        film = [(7, 20, 0)] * 12
        film[4] = (0, 0, 0)
        gap = self.write(film, "still-gap")
        report = analyze.analyze(gap / "shots", WIDTH_PT, rects, 12, gap / "out", 0.25, [], ["touch-test"])
        self.assertIn("touch-test: 1 blank screenshot(s), at [4]", report["check"]["problems"])

    def test_times_json_gives_the_screenshots_own_times(self):
        times = [round(0.3 * i + (0.05 if i % 3 == 0 else 0), 3) for i in range(len(SEQUENCE))]
        report = self.analyse(self.write(SEQUENCE, "times", times))
        self.assertEqual(report["timesS"][1], round(times[1] - times[0], 4))
        self.assertEqual(report["intervalS"], 0.3)
        self.assertEqual(report["spanS"], round(times[-1] - times[0], 2))
        for at in report["widgets"]["touch-test"]["actions"]["changesAtS"]:
            self.assertIn(round(at, 2), [round(t - times[0], 2) for t in times])

    def test_a_screenshot_without_a_time_is_an_error(self):
        folder = self.write(SEQUENCE[:6], "untimed", [0.3 * i for i in range(5)])
        with self.assertRaises(ValueError):
            self.analyse(folder)

    def test_the_command_fails_with_3_unless_report_only(self):
        film = list(SEQUENCE)
        film[15] = (0, 0, 0)
        folder = self.write(film, "exit")
        command = [sys.executable, "-I", "-B", str(HERE.parent / "analyze.py"), str(folder / "shots"),
                   "--screen-width-pt", str(WIDTH_PT), "--rect", "touch-test", *map(str, WIDGET_PT),
                   "--expect", "touch-test", "--interval", "0.25", "--status-bar-pt", "12", "--out", str(folder / "out")]
        failed = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(failed.returncode, 3, failed.stderr)
        self.assertTrue(failed.stdout.strip().splitlines()[-1].startswith("CHECK FAILED"), failed.stdout)
        reported = subprocess.run(command + ["--report-only"], capture_output=True, text=True)
        self.assertEqual(reported.returncode, 0, reported.stderr)
        whole = self.write(SEQUENCE, "exit-pass")
        command[4] = str(whole / "shots")
        command[-1] = str(whole / "out")
        passed = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(passed.returncode, 0, passed.stdout + passed.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=1)
