#!/usr/bin/env python3
"""Tests for tools/widget-sim-check/first_frames.py (26 November 2026; Roger, TestFlight 2153.2: black, then a box, then the
picture a few seconds after adding the drawn widget), on synthetic first-seconds screenshots of one widget: an empty platter is
`nothing`, the sky and a ground line without the figure `figureless`, a flat grey block where the figure stands (an image
WidgetKit masked) `box`, the figure in many colours `picture`, one-colour text strokes no box; the verdict (settled after three
pictures in a row once the gallery's sheet and sample have gone, a box anywhere and anything but a picture after it not clean, a film
that never settles not clean); the UI test's lines; and the tool end to end with its exit status, its JSON and its contact sheet.

    python3 -I tools/widget-sim-check/tests/test_first_frames.py
"""
from __future__ import annotations

import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import analyze  # noqa: E402
import first_frames as ff  # noqa: E402

# A 1x screen of 200 x 200 points (one pixel a point, so the files stay small) with the widget at (10, 20), 170 pt a side, as
# the UI test's FIRSTRECT line gives it; the wallpaper around it.
SCALE = 1
SCREEN_PT = 200
RECT = (10, 20, 170, 170)
WALLPAPER = (40, 60, 120)
FIGURE_COLOURS = ((60, 40, 30), (150, 60, 50), (40, 90, 70), (200, 170, 60))


def widget_pixel(kind: str):
    """A pixel function for a screenshot of the widget showing `kind`: nothing, figureless, box, picture or text."""
    x0, y0, w, h = RECT

    def pixel(x: int, y: int):
        if not (x0 <= x < x0 + w and y0 <= y < y0 + h):
            return WALLPAPER
        wx, wy = x - x0, y - y0
        if kind == "nothing":
            return (22, 24, 32)
        if wy >= h * 0.86:
            return (245, 245, 245) if wx % 3 else (0, 0, 0)       # the diagnostic line
        if 60 <= wx < 120 and 130 <= wy < 132:
            return (90, 100, 80)                                     # a short ground line
        if kind == "box" and 66 <= wx < 102 and 67 <= wy < 130:
            return (120, 120, 120)                                   # a masked still: one grey
        if kind == "picture" and 72 <= wx < 100 and 68 <= wy < 130:
            return FIGURE_COLOURS[(wx // 3 + wy // 3) % len(FIGURE_COLOURS)]
        if kind == "text" and 40 <= wx < 130 and 60 <= wy < 90 and wy % 4 == 0 and wx % 5 != 0:
            return (20, 20, 20)                                      # lines of text: one colour, thin strokes
        return (180 - wy // 4, 200 - wy // 4, 240)                   # the sky: one colour a row
    return pixel


class Pictures:
    """Each kind's screenshot, written once."""

    folder: Path | None = None
    made: dict = {}

    @classmethod
    def path(cls, kind: str) -> Path:
        if kind not in cls.made:
            if cls.folder is None:
                cls.folder = Path(tempfile.mkdtemp(prefix="first-frames-kinds-"))
            path = cls.folder / f"{kind}.bmp"
            analyze.write_bmp(path, SCREEN_PT, SCREEN_PT, widget_pixel(kind))
            cls.made[kind] = path
        return cls.made[kind]


def classify(kind: str, reference: float = 62.0):
    shot = ff.crop(analyze.read_bmp(Pictures.path(kind)), list(RECT), SCALE)
    box, _ = analyze.ink(shot, (0, 0, shot.width, shot.height), SCALE)
    block = ff.flat_block(shot, SCALE)
    return ff.classify(ff.height(box), reference, block), ff.height(box), block


class Kinds(unittest.TestCase):

    def test_each_kind_of_screenshot(self):
        self.assertEqual(classify("nothing")[0], "nothing")
        self.assertEqual(classify("figureless")[0], "figureless")
        self.assertEqual(classify("box")[0], "box")
        kind, height, block = classify("picture")
        self.assertEqual(kind, "picture")
        self.assertIsNone(block, "a figure in many colours is no flat block")
        self.assertGreater(height, 55)

    def test_one_colour_text_is_no_box(self):
        self.assertIsNone(classify("text")[2])

    def test_a_box_names_its_place_and_colour(self):
        block = classify("box")[2]
        self.assertGreaterEqual(block["fill"], ff.BLOCK_FILL)
        x0, y0, x1, y1 = block["boxPt"]
        self.assertGreaterEqual(x1 - x0, ff.BLOCK_PT)
        self.assertGreaterEqual(y1 - y0, ff.BLOCK_PT)
        self.assertEqual(block["colour"], [112, 112, 112])

    @classmethod
    def tearDownClass(cls):
        if Pictures.folder:
            shutil.rmtree(Pictures.folder, True)
        Pictures.folder, Pictures.made = None, {}


class Judge(unittest.TestCase):

    def times(self, count: int, early: int = 0) -> list[int]:
        """A screenshot every 250 ms, the first `early` of them before the gallery's sheet and sample have gone."""
        return [ff.SHEET_MS + 250 * (i - early) for i in range(count)]

    def test_settles_after_three_pictures_and_reports_what_came_before(self):
        classes = ["nothing", "nothing", "nothing", "picture", "picture", "picture", "picture"]
        result = ff.judge(classes, self.times(len(classes), early=1))
        self.assertTrue(result["clean"], result["problems"])
        self.assertEqual(result["settledAt"], 3)
        self.assertEqual(result["firstPictureMs"], 2500)
        self.assertEqual(result["before"], {"nothing": 2, "figureless": 0, "box": 0, "picture": 0})

    def test_a_picture_or_two_is_not_settled(self):
        classes = ["picture", "nothing", "picture", "picture", "nothing", "picture", "picture", "picture"]
        result = ff.judge(classes, self.times(len(classes)))
        self.assertTrue(result["clean"], result["problems"])
        self.assertEqual(result["settledAt"], 5)

    def test_the_gallerys_sample_is_not_the_widgets_picture_nor_its_dissolve_a_missing_figure(self):
        # 28 December 2026, on a Mac: the sample for a second and a third, one screenshot of it going over into the widget at 1370 ms.
        times = [120, 370, 620, 870, 1120, 1370, 1620, 1870, 2120, 2370, 2620, 2870]
        classes = ["picture"] * 5 + ["figureless"] + ["picture"] * 6
        result = ff.judge(classes, times)
        self.assertTrue(result["clean"], result["problems"])
        self.assertEqual(result["firstPictureMs"], 2120)
        self.assertEqual(result["before"], {"nothing": 0, "figureless": 0, "box": 0, "picture": 0})
        # A sample is no sign that the widget came: a film that has nothing else has not settled.
        self.assertFalse(ff.judge(["picture"] * 7 + ["nothing"] * 5, times)["clean"])

    def test_the_backdrop_without_its_figure_once_the_sheet_has_gone_is_not_clean(self):
        # The masked still on a night sky: its grey too faint to count as ink, so the widget shows its sky and ground only.
        classes = ["nothing", "figureless", "figureless", "figureless", "figureless", "figureless", "picture", "picture", "picture"]
        result = ff.judge(classes, self.times(len(classes), early=4))
        self.assertFalse(result["clean"])
        self.assertIn("2 screenshot(s) without the figure before the picture, at [2000, 2250] ms", result["problems"])

    def test_a_box_anywhere_is_not_clean(self):
        classes = ["nothing", "box", "box", "picture", "picture", "picture"]
        result = ff.judge(classes, self.times(len(classes), early=2))
        self.assertFalse(result["clean"])
        self.assertIn("2 box screenshot(s), at [1750, 2000] ms", result["problems"])
        self.assertEqual(result["before"]["box"], 2)

    def test_going_back_after_the_picture_is_not_clean(self):
        classes = ["picture", "picture", "picture", "nothing", "picture", "figureless"]
        result = ff.judge(classes, self.times(len(classes)))
        self.assertFalse(result["clean"])
        self.assertEqual(result["afterNotPicture"], 2)
        self.assertIn("after the first picture: nothing at 2750 ms, figureless at 3250 ms", result["problems"])

    def test_a_film_that_never_settles_is_not_clean(self):
        classes = ["nothing", "picture", "picture", "figureless"]
        result = ff.judge(classes, self.times(len(classes)))
        self.assertFalse(result["clean"])
        self.assertIsNone(result["firstPictureMs"])
        self.assertIn("no settled picture within 2.75 s", result["problems"])


class Steps(unittest.TestCase):

    def test_the_ui_tests_lines(self):
        text = "\n".join([
            "[widget-sim] step 01: home", "[widget-sim] SCREEN 402 874 3.0 1206 2622",
            "[widget-sim] TAPPED prototype 1764200000123", "[widget-sim] FIRST prototype 0 140",
            "[widget-sim] FIRSTRECT prototype 28 78 170 170", "[widget-sim] FIRSTRECT touch-test unknown",
            "noise FIRSTRECT other 1 2 3 4",
        ])
        scale, rects = ff.steps(text)
        self.assertEqual(scale, 3.0)
        self.assertEqual(rects, {"prototype": [28.0, 78.0, 170.0, 170.0]})

    def test_the_screenshots_names(self):
        folder = Path(tempfile.mkdtemp(prefix="first-frames-names-"))
        self.addCleanup(shutil.rmtree, folder, True)
        for name in ("widget_sim_first_touch-test_01_390ms.png", "widget_sim_first_touch-test_00_120ms.png",
                     "widget_sim_first_touch-test_01_390ms.bmp", "widget_sim_first_prototype_00_95ms.png",
                     "widget_sim_05_gallery.png", "widget_sim_first_prototype_xx_1ms.png"):
            (folder / name).write_bytes(b"")
        films = ff.filmed(folder)
        self.assertEqual(sorted(films), ["prototype", "touch-test"])
        self.assertEqual([(n, ms, p.name) for n, ms, p in films["touch-test"]],
                         [(0, 120, "widget_sim_first_touch-test_00_120ms.png"),
                          (1, 390, "widget_sim_first_touch-test_01_390ms.bmp")])


class Tool(unittest.TestCase):
    """first_frames.py on a run folder: ui-test-steps.log and the ui-test/ screenshots."""

    def run_folder(self, kinds: list[str], lines: list[str] | None = None) -> Path:
        run = Path(tempfile.mkdtemp(prefix="first-frames-run-"))
        self.addCleanup(shutil.rmtree, run, True)
        (run / "ui-test").mkdir()
        for number, kind in enumerate(kinds):
            name = f"widget_sim_first_prototype_{number:02d}_{1600 + 250 * number}ms.bmp"
            shutil.copy(Pictures.path(kind), run / "ui-test" / name)
        x, y, w, h = RECT
        if lines is None:
            lines = [f"[widget-sim] SCREEN {SCREEN_PT} {SCREEN_PT} {SCALE} {SCREEN_PT} {SCREEN_PT}",
                     f"[widget-sim] FIRSTRECT prototype {x} {y} {w} {h}"]
        (run / "ui-test-steps.log").write_text("\n".join(lines) + "\n")
        return run

    def test_a_widget_that_settles_on_its_picture_is_clean(self):
        run = self.run_folder(["nothing", "nothing", "picture", "picture", "picture", "picture", "picture"])
        self.assertEqual(ff.main(["--run", str(run)]), 0)
        report = json.loads((run / "first-frames.json").read_text())
        self.assertTrue(report["clean"])
        result = report["widgets"]["prototype"]
        self.assertEqual(result["firstPictureMs"], 2100)
        self.assertEqual(result["classes"][:2], ["nothing", "nothing"])
        self.assertTrue((run / "first-prototype.png").read_bytes().startswith(b"\x89PNG"))

    def test_the_box_before_the_picture_is_not_clean(self):
        run = self.run_folder(["nothing", "box", "box", "figureless", "picture", "picture", "picture", "picture"])
        self.assertEqual(ff.main(["--run", str(run)]), 3)
        self.assertEqual(ff.main(["--run", str(run), "--report-only"]), 0)
        report = json.loads((run / "first-frames.json").read_text())
        self.assertFalse(report["clean"])
        self.assertEqual(report["widgets"]["prototype"]["classes"][1], "box")
        self.assertTrue(any("box screenshot" in p for p in report["problems"]))

    def test_nothing_filmed_says_so(self):
        run = self.run_folder([])
        self.assertEqual(ff.main(["--run", str(run)]), 1)
        self.assertEqual(ff.main(["--run", str(run), "--report-only"]), 0)

    def test_no_rectangle_for_a_filmed_widget_says_so(self):
        run = self.run_folder(["picture"] * 4, lines=[f"[widget-sim] SCREEN {SCREEN_PT} {SCREEN_PT} {SCALE} 1 1"])
        self.assertEqual(ff.main(["--run", str(run)]), 1)
        report = json.loads((run / "first-frames.json").read_text())
        self.assertIn("prototype: no FIRSTRECT line in ui-test-steps.log", report["missing"])

    @classmethod
    def tearDownClass(cls):
        if Pictures.folder:
            shutil.rmtree(Pictures.folder, True)
        Pictures.folder, Pictures.made = None, {}


if __name__ == "__main__":
    unittest.main(verbosity=1)
