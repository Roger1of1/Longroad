#!/usr/bin/env python3
"""The drawn widget's own ink against the sky's piece (25 December 2026, D-UI-26): every frame of every clip the Home Screen widgets
of the Internal and Beta builds play, laid where the widget lays it, stays `CLEAR` pt off the sun, the moon, the cloud and the rain,
on every slope and size and at every place on the road.

And the outline of him the words after a touch and the coast's lighthouse keep clear of (`SceneFigureRoom.Outline`, 3.13) against the same
frames, and his soles against the coast's grass, which stands behind him on the widget.

The app probe holds the rig's stills to the same 3 pt (tools/figure-rig/app-probe/picture.swift, `checkPicture`); it does not play
the drawn frames, and the child's stretch and the grown-up's run reach further than any still. Nothing here is a copied number: the
ink is the frames' own (tools/widget-bake/drawn-*, what drawn_bake.py bakes the widget's fonts from) and the picture's composition
is render_widget_words.py's (scene_picture.py's with the sky's piece clear of the grass along a path), which `run.sh check` holds to the
Swift.

    python3 -I tools/widget-bake/tests/test_drawn_clear_of_sky.py        # with Pillow and numpy

tools/linux-check/python-tests.sh runs it.
"""
from __future__ import annotations

import json
import math
import sys
import unittest
from pathlib import Path
from unittest import mock

import numpy as np
from PIL import Image

BAKE = Path(__file__).resolve().parents[1]
ROOT = BAKE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
import render_widget_words as words  # noqa: E402
import scene_picture as picture  # noqa: E402
import widget_coast as coast  # noqa: E402

CLEAR = 3.0
FIGURE_UNITS = 1168.0          # FigurePartArt.figureHeight: the figure's height in the units the frames are drawn in
INK = 26                       # of 255: a tenth of the paint
SUN_DROP = 0.35                # WatercolorArt.Daylight.sunDrop: how far the sun sinks as it fades at dusk, in weather sizes
# The Home Screen widgets' sizes, as SceneLineBandTests.sizes.
SIZES = ([("systemSmall", (side, side)) for side in (170, 169, 159, 158, 155, 148, 141)]
         + [("systemMedium", size) for size in ((364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141))])


def clips() -> dict[str, tuple[list[Path], float, list[float]]]:
    """Every clip the widget's fonts are baked from: its frames, their pixels per figure unit and the ground point's pixel. The
    cycles are composed from these (tools/widget-bake/drawn-cycles/cycles.json); the app's own transitions are not among them."""
    def read(path: Path) -> dict:
        return json.loads(path.read_text(encoding="utf-8"))

    found = {}
    for folder, table, key in (("drawn-frames", "loops.json", "loops"), ("drawn-sequences", "sequences.json", "sequences")):
        for name, clip in read(BAKE / folder / table)[key].items():
            found[f"{key}.{name}"] = (sorted((BAKE / folder / name).glob("frame-*.png")), clip["pxPerUnit"], clip["originPx"])
    ages = read(BAKE / "drawn-ages" / "ages.json")
    for name, clip in ages["ages"].items():
        folder = BAKE / "drawn-ages" / clip["loop"]
        built = read(folder / "build.json")
        found[f"ages.{name}"] = (sorted(folder.glob("frame-*.png")), built["pxPerUnit"], clip.get("originPx", built["originPx"]))
    for name, clip in ages["rests"].items():
        folder = BAKE / "drawn-ages" / clip["folder"]
        built = read(folder / "build.json")
        frames = [folder / "rest.png"] + sorted((folder / "blink").glob("*.png"))
        found[f"rests.{name}"] = (frames, built["pxPerUnit"], clip.get("originPx", built["originPx"]))
    return found


def outline(frames: list[Path], px_per_unit: float, origin: list[float]) -> np.ndarray:
    """The clip's ink over all its frames, column by column, about the ground point in figure units: left, top, right, bottom."""
    columns: dict[int, list[int]] = {}
    for path in frames:
        with Image.open(path) as image:
            ink = np.asarray(image.convert("RGBA").getchannel("A")) >= INK
        inked = np.flatnonzero(ink.any(axis=0))
        tops = ink.argmax(axis=0)[inked]
        bottoms = ink.shape[0] - ink[::-1].argmax(axis=0)[inked]
        for x, top, bottom in zip(inked.tolist(), tops.tolist(), bottoms.tolist()):
            known = columns.setdefault(x, [top, bottom])
            known[0], known[1] = min(known[0], top), max(known[1], bottom)
    boxes = np.array([(x, top, x + 1, bottom) for x, (top, bottom) in sorted(columns.items())], dtype=float)
    return (boxes - np.array([origin[0], origin[1]] * 2)) / px_per_unit


def places(layout: picture.Layout) -> list[float]:
    """Every fiftieth of the road, and both sides of the place where the sky's piece changes sides: he stands nearest to it there."""
    steps = [k / 50 for k in range(51)]
    before, after = 0.0, 1.0
    if layout.weather_place(before)[1] == layout.weather_place(after)[1]:
        return steps
    while after - before > 1e-6:
        middle = (before + after) / 2
        if layout.weather_place(middle)[1] == 1:
            before = middle
        else:
            after = middle
    return steps + [before, after]


def gap(boxes: np.ndarray, layout: picture.Layout, u: float) -> float:
    """How far the boxes (pt) stay from the sky's paint in any weather, at the narrowest; 0 where they touch."""
    least = math.inf
    for weather in ("clear", "cloudy", "rain"):
        for art, (x, y, width, height) in picture.sky_pieces(weather, layout, u):
            if art in ("sun", "moon"):
                cx, cy = x + width / 2, y + height / 2
                for middle in (cy, cy + SUN_DROP * layout.weather_size) if art == "sun" else (cy,):
                    dx = np.maximum(np.maximum(boxes[:, 0] - cx, cx - boxes[:, 2]), 0)
                    dy = np.maximum(np.maximum(boxes[:, 1] - middle, middle - boxes[:, 3]), 0)
                    least = min(least, float(np.hypot(dx, dy).min()) - width * picture.LIGHT_REACH)
            else:
                px, py, pw, ph = picture.PAINT[art]
                left, top, right, bottom = x + px * width, y + py * height, x + (px + pw) * width, y + (py + ph) * height
                dx = np.maximum(np.maximum(boxes[:, 0] - right, left - boxes[:, 2]), 0)
                dy = np.maximum(np.maximum(boxes[:, 1] - bottom, top - boxes[:, 3]), 0)
                least = min(least, float(np.hypot(dx, dy).min()))
    return max(least, 0.0)


class DrawnClearOfSky(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.clips = clips()
        cls.outlines = {name: outline(*clip) for name, clip in cls.clips.items()}

    def nearest(self, canvas: str, size: tuple[int, int]) -> tuple[float, str]:
        """The narrowest gap between any clip's ink and the sky's piece in one widget, and where it is."""
        least, where = math.inf, ""
        for slope, degrees in picture.SLOPE_DEGREES.items():
            layout = words.Layout(size, canvas, degrees, over_grass=True)
            scale = layout.figure_height / FIGURE_UNITS
            for u in places(layout):
                ground = np.array(layout.ground_point(u) * 2)
                for name, boxes in self.outlines.items():
                    # As the widget lays a clip (`SceneDrawnLightView.box`, `bend`): its ground point on his, sheared as a whole about it.
                    lean = (boxes[:, 0] + boxes[:, 2]) / 2 * layout.figure_shear
                    laid = (boxes + np.stack([0 * lean, lean, 0 * lean, lean], axis=1)) * scale + ground
                    found = gap(laid, layout, u)
                    if found < least:
                        least, where = found, f"{name} on {slope} at u = {u:.3f}"
        return least, where

    def test_every_clip_the_widget_bundles_is_measured(self):
        table = json.loads((ROOT / "Widget" / "DrawnFigure" / "drawn-loops.json").read_text(encoding="utf-8"))
        bundled = {f"loops.{name}" for name in table["loops"]} | {f"sequences.{name}" for name in table["sequences"]}
        bundled |= {f"ages.{age}.{action}" for age, actions in table["ages"].items() for action in actions}
        self.assertLessEqual(bundled, set(self.clips))
        for name, (frames, _, _) in self.clips.items():
            self.assertTrue(frames, f"{name} has no frame")

    def test_every_frame_stays_clear_of_the_sky(self):
        for canvas, size in SIZES:
            with self.subTest(canvas=canvas, size=size):
                least, where = self.nearest(canvas, size)
                self.assertGreaterEqual(least, CLEAR, where)

    def test_the_first_place_under_the_words_was_too_near(self):
        # The small widget's sky as it stood for a few hours of 25 December 2026: the child's stretch reached into the sun.
        with mock.patch.dict(picture.METRICS["systemSmall"], weatherCenterX=0.79, weatherCenterY=0.37, weatherSize=0.165):
            least, where = self.nearest("systemSmall", (170, 170))
        self.assertEqual(least, 0, where)
        self.assertIn("walkStopStretch", where)

    def test_his_soles_stand_on_sand(self):
        # On Home the grass stands before his feet; on the widget it is behind him, with its painted top since 26 December 2026. So down to
        # where the lowest of his soles comes there is sand and not the tip of a blade.
        lowest = max(boxes[:, 3].max() for boxes in self.outlines.values()) / FIGURE_UNITS
        table, blades = coast.table(), np.asarray(coast.art("bank", "clear")[0])[..., 3] >= 128
        bank = table["layers"]["bank"]
        self.assertGreaterEqual(bank["edge"], 0)
        rows = math.ceil((lowest * table["child"] / table["unit"] - bank["edge"]) / bank["depth"] * len(blades))
        self.assertGreater(rows, 0)
        self.assertFalse(blades[:rows].any())

    def test_the_words_know_his_outline(self):
        # Rounded up to a hundredth of his height; the stretch is left out, because the widget's child never plays it (the Swift says why).
        runs = {name for name in self.outlines if name.startswith("ages.") and name.endswith(".run")}
        walks = set(self.outlines) - runs - {"sequences.walkStopStretch"}
        self.assertEqual(runs, {"ages.child.run", "ages.middle.run"})
        table = coast.outlines()
        self.assertEqual(set(table), {"walker", "runner"})
        for kind, names in (("walker", walks), ("runner", runs)):
            tops: dict[int, float] = {}
            for name in names:
                for left, top, right, _ in self.outlines[name] / FIGURE_UNITS:
                    for column in range(math.floor(left / 0.04 + 1e-9), math.floor((right - 1e-9) / 0.04) + 1):
                        tops[column] = max(tops.get(column, 0), -top)
            start, known = table[kind]
            first = round(start / 0.04)
            self.assertEqual((first, len(known)), (min(tops), max(tops) - min(tops) + 1), kind)
            for index, height in enumerate(known):
                measured = tops.get(first + index, 0)
                self.assertTrue(measured <= height <= measured + 0.011, f"{kind}, column {index}: {height}, measured {measured:.3f}")


if __name__ == "__main__":
    unittest.main()
