#!/usr/bin/env python3
"""Tests for tools/widget-sim-check/timed_check.py (20 November 2026, review B-9 and B-26): the plan read from the bake's table
and frames instead of copied by hand (the period, the frame rate, the scale, the window with the arms overhead, found from the
drawn frames' tops by a standard-library PNG reader that agrees with Pillow), the widget's place and the screen's scale from the
UI test's lines with a 2x screen refused, and the judgement: a widget in phase is IN ORDER, one blank screenshot or a widget
two seconds late is OUT OF ORDER.

    python3 -I tools/widget-sim-check/tests/test_timed_check.py
"""
from __future__ import annotations

import json
import shutil
import struct
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent.parent
sys.path.insert(0, str(HERE.parent))
sys.path.insert(0, str(HERE))
import analyze  # noqa: E402
import timed_check as tc  # noqa: E402
from test_analyze import HEIGHT_PT, SCALE, WIDTH_PT, figure_shot  # noqa: E402

TABLE = ROOT / "Widget" / "DrawnFigure" / "drawn-loops.json"
FRAMES = ROOT / "tools" / "widget-bake" / "drawn-sequences"


def paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if pa <= pb and pa <= pc else (b if pb <= pc else c)


def write_rgba_png(path: Path, width: int, height: int, alpha_rows: list[list[int]], filters: list[int]) -> None:
    """An 8-bit RGBA PNG whose row r has the alphas alpha_rows[r] (colour from the position), filtered with filters[r]."""
    raw = bytearray()
    prior = bytes(4 * width)
    for r in range(height):
        line = bytes(v for x in range(width) for v in ((x * 7) % 256, (r * 5) % 256, 99, alpha_rows[r][x]))
        kind = filters[r]
        out = bytearray()
        for i, v in enumerate(line):
            left = line[i - 4] if i >= 4 else 0
            up = prior[i]
            upper_left = prior[i - 4] if i >= 4 else 0
            predictor = (0, left, up, (left + up) >> 1, paeth(left, up, upper_left))[kind]
            out.append((v - predictor) & 255)
        raw += bytes((kind,)) + out
        prior = line

    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)

    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(bytes(raw))) + chunk(b"IEND", b""))


class Plan(unittest.TestCase):

    def scratch(self) -> Path:
        folder = Path(tempfile.mkdtemp(prefix="timed-check-"))
        self.addCleanup(shutil.rmtree, folder, True)
        return folder

    def test_nearest_frame_is_the_bakes(self):
        self.assertEqual([tc.nearest_frame(k, 12, 10) for k in range(10)], [0, 1, 2, 4, 5, 6, 7, 8, 10, 11])
        try:
            sys.path.insert(0, str(ROOT / "tools" / "widget-bake"))
            import drawn_bake
        except (ImportError, SystemExit) as error:            # numpy, Pillow or fontTools missing (font_builder.py exits)
            self.skipTest(f"drawn_bake.py does not import here: {error}")
        finally:
            sys.path.remove(str(ROOT / "tools" / "widget-bake"))
        for drawn_fps, fps in ((12, 10), (10, 10), (24, 10), (30, 12)):
            self.assertEqual([tc.nearest_frame(k, drawn_fps, fps) for k in range(fps * 10)],
                             drawn_bake.sequence_source_frames(drawn_fps, fps, 10))

    def test_the_png_reader_finds_the_first_inked_row_through_every_filter(self):
        width, height = 9, 12
        for kind in range(5):
            alpha = [[0] * width for _ in range(height)]
            alpha[7][4] = 200
            alpha[9] = [255] * width
            path = self.scratch() / f"filter-{kind}.png"
            write_rgba_png(path, width, height, alpha, [kind] * height)
            self.assertEqual(tc.png_top(path), 7, f"filter {kind}")
        mixed = [[(x * 37 + r * 11) % 256 if r >= 3 else 0 for x in range(width)] for r in range(height)]
        path = self.scratch() / "mixed.png"
        write_rgba_png(path, width, height, mixed, [r % 5 for r in range(height)])
        self.assertEqual(tc.png_top(path), 3)
        empty = self.scratch() / "empty.png"
        write_rgba_png(empty, width, height, [[0] * width for _ in range(height)], [4] * height)
        self.assertIsNone(tc.png_top(empty))
        rgb = self.scratch() / "rgb.png"
        analyze.write_png(rgb, 2, 2, [b"\x00" * 6] * 2)
        with self.assertRaises(ValueError):
            tc.png_top(rgb)

    def test_the_png_reader_agrees_with_pillow_on_the_drawn_frames(self):
        try:
            from PIL import Image
        except ImportError:
            self.skipTest("no Pillow")
        files = sorted((FRAMES / tc.SEQUENCE).glob("frame-*.png"))[::7]
        self.assertTrue(files)
        for path in files:
            box = Image.open(path).getchannel("A").point(lambda v: 255 if v > tc.ALPHA_CUT else 0).getbbox()
            self.assertEqual(tc.png_top(path), box[1] if box else None, path.name)

    def test_the_plan_of_sequence_a_comes_from_the_table_and_its_frames(self):
        # The frames' way (a table without the bake's overheadFrames), which must agree with what the bake recorded (20 November
        # 2026: drawn_bake.py writes them, found the same way).
        loops = json.loads(TABLE.read_text())
        recorded = loops["sequences"][tc.SEQUENCE].pop("overheadFrames", None)
        table = self.scratch() / "drawn-loops.json"
        table.write_text(json.dumps(loops))
        plan = tc.sequence_plan(table, tc.SEQUENCE, FRAMES / tc.SEQUENCE)
        entry = loops["sequences"][tc.SEQUENCE]
        if recorded is not None:
            self.assertEqual(plan["overheadFrames"], recorded, "the bake's overheadFrames and the frames' tops disagree")
        self.assertEqual((plan["periodS"], plan["fps"], plan["scale"]), (entry["seconds"], entry["fps"], entry["scale"]))
        # The arms are overhead inside the drawn sequence's "stretch" segment (sequences.json), for a second or more.
        segments = json.loads((FRAMES / "sequences.json").read_text())["sequences"][tc.SEQUENCE]["segments"]
        stretch = next(s for s in segments if s["name"] == "stretch")["range"]
        drawn_fps = entry["sourceFps"]
        low, high = plan["windowS"]
        self.assertGreaterEqual(low, stretch[0] / drawn_fps)
        self.assertLessEqual(high, (stretch[1] + 1) / drawn_fps)
        self.assertGreaterEqual(high - low, 1.0)
        self.assertIn("drawn frames", plan["source"])

    def test_overhead_frames_recorded_in_the_table_win(self):
        loops = json.loads(TABLE.read_text())
        loops["sequences"][tc.SEQUENCE]["overheadFrames"] = [50, 69]
        table = self.scratch() / "drawn-loops.json"
        table.write_text(json.dumps(loops))
        plan = tc.sequence_plan(table, tc.SEQUENCE, self.scratch())       # the frames are not read
        self.assertEqual(plan["windowS"], [5.0, 7.0])
        self.assertIn("overheadFrames", plan["source"])

    def test_a_plan_that_does_not_fit_is_refused(self):
        loops = json.loads(TABLE.read_text())
        entry = loops["sequences"][tc.SEQUENCE]
        entry.pop("overheadFrames", None)          # the frames' way, where the frames are checked
        table = self.scratch() / "drawn-loops.json"
        table.write_text(json.dumps(loops))
        with self.assertRaises(ValueError):
            tc.sequence_plan(table, "noSuchSequence")
        few = self.scratch()
        for i in range(3):
            shutil.copy(FRAMES / tc.SEQUENCE / f"frame-{i:03d}.png", few)
        with self.assertRaisesRegex(ValueError, "not the frames it was baked from"):
            tc.sequence_plan(table, tc.SEQUENCE, few)
        entry["seconds"] = 7
        table.write_text(json.dumps(loops))
        with self.assertRaisesRegex(ValueError, "does not divide a minute"):
            tc.sequence_plan(table, tc.SEQUENCE)

    def test_two_separate_tall_runs_are_refused(self):
        loops = {"sequences": {"s": {"fps": 2, "seconds": 3, "sourceFps": 2, "scale": 3}}}
        table = self.scratch() / "drawn-loops.json"
        table.write_text(json.dumps(loops))
        frames = self.scratch()
        for i, top in enumerate((8, 2, 8, 2, 8, 8)):
            alpha = [[255 if r >= top else 0] * 3 for r in range(10)]
            write_rgba_png(frames / f"frame-{i:03d}.png", 3, 10, alpha, [0] * 10)
        with self.assertRaisesRegex(ValueError, "not one run"):
            tc.sequence_plan(table, "s", frames)


class Geometry(unittest.TestCase):

    def run_folder(self, lines: list[str]) -> Path:
        folder = Path(tempfile.mkdtemp(prefix="timed-check-run-"))
        self.addCleanup(shutil.rmtree, folder, True)
        (folder / "ui-test-steps.log").write_text("\n".join(lines) + "\n")
        return folder

    def test_the_rectangle_and_scale_come_from_the_ui_tests_lines(self):
        run = self.run_folder(["[widget-sim] step 01: home", "[widget-sim] SCREEN 402 874 3.0 1206 2622",
                               "[widget-sim] RECT motion-test 211 89 164 164", "[widget-sim] RECT prototype 26 89 164 164"])
        self.assertEqual(tc.run_geometry(run), {"rectPt": [211.0, 89.0, 164.0, 164.0], "screenWidthPt": 402.0, "scale": 3.0})

    def test_a_widget_not_found_is_an_error(self):
        run = self.run_folder(["[widget-sim] SCREEN 402 874 3.0 1206 2622", "[widget-sim] RECT motion-test unknown"])
        with self.assertRaisesRegex(ValueError, "did not find the widget"):
            tc.run_geometry(run)
        with self.assertRaises(ValueError):
            tc.run_geometry(run / "nowhere")

    def test_a_2x_screen_is_refused(self):
        plan = {"sequence": tc.SEQUENCE, "scale": 3}
        tc.refuse_scale(3.0, plan, "here")
        tc.refuse_scale(1206 / 402, plan, "here")
        with self.assertRaisesRegex(ValueError, "baked for 3x"):
            tc.refuse_scale(2.0, plan, "here")


# The judgement: a 40 x 60 pt widget (test_analyze's figure_shot) whose figure is 20 pt high with the arms overhead and 14 pt
# otherwise, filmed every 0.3 s over 12 s from a Unix time at a period's start.
PLAN = {"sequence": tc.SEQUENCE, "periodS": 10, "fps": 10, "scale": 3, "windowS": [5.1, 6.7], "source": "a test"}
START = 1_763_600_000.0
TIMES = [START + 0.3 * i for i in range(40)]
WIDGET = (10, 20, 40, 60)


class Judge(unittest.TestCase):
    pictures: dict = {}

    def shots(self, heights: list[int]) -> list:
        folder = Path(tempfile.mkdtemp(prefix="timed-check-judge-"))
        self.addCleanup(shutil.rmtree, folder, True)
        shots = []
        for i, height in enumerate(heights):
            if height not in self.pictures:
                path = folder / f"{height}.bmp"
                analyze.write_bmp(path, WIDTH_PT * SCALE, HEIGHT_PT * SCALE, figure_shot(6 if height else 0, height)[0])
                self.pictures[height] = analyze.read_bmp(path)
            shots.append(self.pictures[height])
        return shots

    def heights(self, late: float = 0.0) -> list[int]:
        return [20 if 5.1 <= (t - START - late) % 10 < 6.7 else 14 for t in TIMES]

    def judge(self, heights: list[int]) -> dict:
        return tc.judge(self.shots(heights), TIMES, analyze.to_pixels(list(WIDGET), SCALE), SCALE, PLAN)

    def test_a_widget_in_phase_is_in_order(self):
        report = self.judge(self.heights())
        self.assertEqual(report["verdict"], "IN ORDER", report["mismatches"])
        self.assertEqual(report["agree"], report["judged"])
        self.assertEqual(report["blank"], 0)
        self.assertIn("VERDICT IN ORDER", tc.summary(report)[-1])

    def test_one_blank_screenshot_is_out_of_order(self):
        heights = self.heights()
        heights[5] = 0
        report = self.judge(heights)
        self.assertEqual(report["blank"], 1)
        self.assertEqual(report["verdict"], "OUT OF ORDER")
        self.assertEqual([m["observed"] for m in report["mismatches"]], ["blank"])

    def test_a_widget_two_seconds_late_is_out_of_order(self):
        report = self.judge(self.heights(late=2.0))
        self.assertEqual(report["verdict"], "OUT OF ORDER")
        self.assertLess(report["agreeShare"], tc.AGREE_SHARE)


if __name__ == "__main__":
    unittest.main(verbosity=1)
