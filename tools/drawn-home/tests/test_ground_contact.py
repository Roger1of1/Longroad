#!/usr/bin/env python3
"""Tests for the drawn figure on sloped ground (tools/widget-bake/ground_contact.py, 2 December 2026), on the real frames:

- the rules: which body each clip's name draws, and a name that names none refused;
- the Metal function's twin inverts the map it stands for, on every painted pixel, and is the identity on level ground;
- every contact with the ground stays on the slope: the frames warped with the twin (as the Metal function samples them) and
  the contacts' points mapped, at -6, 11 and 18 degrees, each contact at its own drawn clearance over the slope line within a
  fraction of a tile pixel, where placing the origin alone leaves the study's errors (2 December 2026);
- a slope that ends under the figure (the ground line's corner, where the road meets its plateau): the soles past the corner on
  the level plateau, the body still leaning;
- the parameters the rules give the study's twelve clips against the values the study measured on them.

So a later change to the rules, the twin or the parameters cannot silently break the figure's contact with the ground.

    python3 -I tools/drawn-home/tests/test_ground_contact.py
"""
from __future__ import annotations

import json
import math
import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
BAKE = ROOT / "tools" / "widget-bake"
sys.path.insert(0, str(BAKE))
import ground_contact as gc  # noqa: E402

PX_PER_UNIT = 0.48
# Tile px (the widget's 3x tiles) a canvas px of the frames: the study's unit for its errors.
TILE = 0.15719178082191781 / PX_PER_UNIT
SLOPES = (-6.0, 11.0, 18.0)

# The study's measured parameters (contact-work/out/params.json, 2 December 2026; units): w's zero height, the anchor, the lean, a
# seat's legs box (x1 from the anchor, its top and its bottom), and the widget's landing behind and ahead.
STUDY = {
    "middle.walk": {"ramp": 436.2, "anchor": 0.0, "lean": 0.3, "landing": (396.9, 299.0)},
    "middle.stand": {"ramp": 435.6, "anchor": 0.0, "lean": 0.0, "landing": (74.0, 186.5)},
    "middle.seat": {"ramp": 221.4, "anchor": -50.0, "lean": 0.0, "legs": (218.8, 633.3, 445.8), "landing": (428.1, 428.1)},
    "middle.run": {"ramp": 436.2, "anchor": 0.0, "lean": 0.3, "landing": (334.4, 428.1)},
    "old.walk": {"ramp": 548.4, "anchor": 0.0, "lean": 0.0, "landing": (286.5, 338.5)},
    "old.stand": {"ramp": 540.0, "anchor": 0.0, "lean": 0.0, "landing": (146.9, 144.8)},
    "old.seat": {"ramp": 196.9, "anchor": -55.0, "lean": 0.0, "legs": (173.8, 575.0, 408.3), "landing": (309.4, 644.8)},
    "child.walk": {"ramp": 363.1, "anchor": 0.0, "lean": 0.3, "landing": (319.8, 390.6)},
    "child.stand": {"ramp": 373.7, "anchor": 0.0, "lean": 0.0, "landing": (80.2, 140.6)},
    "child.seat": {"ramp": 205.7, "anchor": -55.0, "lean": 0.0, "legs": (132.4, 583.0, 395.5), "landing": (471.6, 388.8)},
    "child.knees": {"ramp": 321.6, "anchor": 0.0, "lean": 0.0, "landing": (2.7, 161.9)},
    "child.run": {"ramp": 363.1, "anchor": 0.0, "lean": 0.3, "landing": (228.1, 319.8)},
}
# The study's worst error today (the origin on the line, the drawing as it is) at 18 degrees, tile px (its report's table A).
TODAY_AT_18 = {"middle.walk": 12.9, "middle.seat": 18.8, "old.seat": 32.1, "child.walk": 13.5, "child.seat": 19.6}

CHILD_LOOPS = {"child.walk": "walk", "child.stand": "stand", "child.standYawn": "standYawn", "child.seat": "seated",
               "child.seatYawn": "seatedYawn", "child.knees": "knees"}


def clip_frames(name: str) -> tuple[list[Image.Image], tuple[float, float]]:
    """A clip's drawn frames (30 fps) and its origin pixel, from the sources the packer and the bake read."""
    if name in CHILD_LOOPS:
        loops = json.loads((BAKE / "drawn-frames" / "loops.json").read_text())["loops"]
        entry = loops[CHILD_LOOPS[name]]
        folder = BAKE / "drawn-frames" / CHILD_LOOPS[name]
        origin = entry["originPx"]
    else:
        entry = json.loads((BAKE / "drawn-ages" / "ages.json").read_text())["ages"][name]
        folder = BAKE / "drawn-ages" / entry["loop"]
        origin = entry.get("originPx") or json.loads((folder / "build.json").read_text())["originPx"]
    paths = sorted(folder.glob("frame-*.png"))
    return [Image.open(p).convert("RGBA") for p in paths], (float(origin[0]), float(origin[1]))


_CACHE: dict = {}


def clip_ground(name: str):
    if name not in _CACHE:
        frames, origin = clip_frames(name)
        age, action = name.split(".")
        _CACHE[name] = (frames, origin, gc.app_ground(age, action, frames, origin, PX_PER_UNIT),
                        gc.landing(frames, origin, PX_PER_UNIT))
    return _CACHE[name]


def touching(alpha: np.ndarray, line_y, band: float):
    """Each column's lowest ink (alpha 128 and up) whose lower edge comes within `band` px of the ground (`line_y(x)`, y down):
    the columns' x centres and their clearance over the ground (px, + floating)."""
    ink = alpha >= gc.INK_ALPHA
    cols = np.nonzero(ink.any(axis=0))[0]
    bottom = ink.shape[0] - np.argmax(ink[::-1, cols], axis=0)
    x = cols + 0.5
    clearance = line_y(x) - bottom
    keep = clearance <= band
    return x[keep], clearance[keep], bottom[keep]


def runs(x: np.ndarray, gap: float = 2.0) -> list[np.ndarray]:
    """Indices of `x` (sorted) split where neighbouring columns are more than `gap` px apart: one run a contact."""
    if x.size == 0:
        return []
    cuts = np.nonzero(np.diff(x) > gap)[0] + 1
    return np.split(np.arange(x.size), cuts)


def bilinear(alpha: np.ndarray, sx: np.ndarray, sy: np.ndarray) -> np.ndarray:
    """`alpha` sampled at pixel positions (sx, sy) (continuous, pixel centres at + 0.5) bilinearly, 0 outside: the way the
    distortion's layer is sampled."""
    a = np.pad(alpha.astype(float), 1)
    fx, fy = sx - 0.5 + 1, sy - 0.5 + 1
    x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - x0, fy - y0
    h, w = a.shape
    inside = (x0 >= 0) & (y0 >= 0) & (x0 + 1 < w) & (y0 + 1 < h)
    x0c, y0c = np.clip(x0, 0, w - 2), np.clip(y0, 0, h - 2)
    v = (a[y0c, x0c] * (1 - tx) * (1 - ty) + a[y0c, x0c + 1] * tx * (1 - ty) + a[y0c + 1, x0c] * (1 - tx) * ty
         + a[y0c + 1, x0c + 1] * tx * ty)
    return np.where(inside, v, 0.0)


class RuleTests(unittest.TestCase):
    def test_every_clip_name_the_tables_use_names_a_body(self):
        expected = {"walk": "walk", "stand": "stand", "standYawn": "stand", "seated": "seat", "seatedYawn": "seat",
                    "knees": "crouch", "seat": "seat", "seatYawn": "seat", "run": "run", "walkStopStretch": "walk",
                    "tiredYawn": "stand", "idleTiredSeat": "seat", "tiredSeat": "seat", "tiredWalk": "walk",
                    "tiredRun": "run", "tell": "stand", "seated15": "seat"}
        for action, kind in expected.items():
            self.assertEqual(gc.kind_of(action), kind, action)

    def test_a_name_that_names_no_body_is_refused(self):
        with self.assertRaises(ValueError):
            gc.kind_of("recover")

    def test_the_rules(self):
        self.assertEqual(gc.rule_for("middle", "walk"), {"rule": "walk", "top": 0.30, "linear": False, "lean": 0.3})
        self.assertEqual(gc.rule_for("child", "run"), {"rule": "run", "top": 0.30, "linear": False, "lean": 0.3})
        self.assertEqual(gc.rule_for("child", "stand")["lean"], 0.0)
        self.assertEqual(gc.rule_for("old", "walk"), {"rule": "cane", "top": 0.45, "linear": True, "lean": 0.0})
        self.assertEqual(gc.rule_for("old", "stand")["rule"], "cane")
        self.assertEqual(gc.rule_for("old", "seat")["rule"], "seat")
        self.assertEqual(gc.rule_for("child", "knees"), {"rule": "crouch", "top": 0.45, "linear": False, "lean": 0.0})
        self.assertEqual(gc.rule_for("middle", "seat")["top"], 0.25)


class TwinTests(unittest.TestCase):
    def test_the_twin_inverts_the_map_on_every_painted_pixel(self):
        for name, index in (("middle.walk", 3), ("old.seat", 0), ("child.seatYawn", 7), ("old.walk", 10)):
            frames, origin, ground, _ = clip_ground(name)
            a = gc.alpha_of(frames[index])
            ys, xs = np.nonzero(a > 0)
            px, py = xs + 0.5, ys + 0.5
            for degrees in SLOPES:
                for ends in (None, (origin[0] - 60.0, origin[0] + 90.0)):
                    args = gc.shader_arguments(ground, degrees, PX_PER_UNIT, origin, ends)
                    fx, fy = gc.forward(px, py, args)
                    bx, by = gc.stand_on_slope(fx, fy, args)
                    error = float(np.hypot(bx - px, by - py).max())
                    self.assertLess(error, 1e-3, f"{name} at {degrees:+g} degrees, ends {ends}: {error:.5f} px")

    def test_level_ground_is_the_identity(self):
        for name in ("middle.walk", "child.seat", "old.walk"):
            frames, origin, ground, _ = clip_ground(name)
            args = gc.shader_arguments(ground, 0.0, PX_PER_UNIT, origin)
            self.assertEqual(args["slope"][:2], (0.0, 0.0))
            self.assertEqual(args["move"], 0.0)
            ys, xs = np.nonzero(gc.alpha_of(frames[0]) > 0)
            fx, fy = gc.forward(xs + 0.5, ys + 0.5, args)
            self.assertTrue(np.array_equal(fx, xs + 0.5) and np.array_equal(fy, ys + 0.5), name)

    def test_the_padding_holds_every_painted_pixel_at_every_slope(self):
        for name in ("middle.run", "child.seat", "old.seat"):
            frames, origin, ground, _ = clip_ground(name)
            paint = np.zeros_like(gc.alpha_of(frames[0]), dtype=bool)
            for f in frames:
                paint |= gc.alpha_of(f) > 0
            ys, xs = np.nonzero(paint)
            box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
            pad = {k: v * PX_PER_UNIT for k, v in ground["padding"].items()}
            for degrees in SLOPES:
                args = gc.shader_arguments(ground, degrees, PX_PER_UNIT, origin)
                fx, fy = gc.forward(xs + 0.5, ys + 0.5, args)
                self.assertGreaterEqual(fx.min(), box[0] - pad["behind"], name)
                self.assertLessEqual(fx.max(), box[2] + pad["ahead"], name)
                self.assertGreaterEqual(fy.min(), box[1] - pad["top"], name)
                self.assertLessEqual(fy.max(), box[3] + pad["bottom"], name)
                moved = float(np.hypot(fx - xs - 0.5, fy - ys - 0.5).max())
                self.assertLessEqual(moved, ground["maxSampleOffset"] * PX_PER_UNIT, name)


class ContactTests(unittest.TestCase):
    """The study's measure: every column whose lowest ink comes within the sole band of the ground, judged against its own drawn
    clearance (a far foot drawn a few pixels up for depth stays a few pixels up)."""

    def errors(self, name: str, degrees: float, index: int, mapped: bool, ends=None) -> np.ndarray:
        """The contacts' errors (tile px) of frame `index` at `degrees`: each touching column's clearance over the ground less
        its clearance on level ground as drawn; `mapped`: through the map, else as placed today (the origin on the line)."""
        frames, origin, ground, _ = clip_ground(name)
        ox, oy = origin
        t = math.tan(math.radians(degrees))

        def ground_y(x):
            x = np.asarray(x, dtype=float)
            if ends is not None:
                x = np.clip(x, ends[0], ends[1])
            return oy - t * (x - ox)

        x, clearance, bottom = touching(gc.alpha_of(frames[index]), lambda v: np.full_like(v, oy), gc.SOLE_BAND * PX_PER_UNIT)
        if not mapped:
            return (ground_y(x) - bottom - clearance) * TILE
        args = gc.shader_arguments(ground, degrees, PX_PER_UNIT, origin, ends)
        fx, fy = gc.forward(x, bottom, args)
        fy = fy + args["move"]
        return (ground_y(fx) - fy - clearance) * TILE

    def test_every_contact_stays_on_the_slope(self):
        for name in STUDY:
            frames = clip_ground(name)[0]
            for index in range(0, len(frames), max(1, len(frames) // 6)):
                for degrees in SLOPES:
                    worst = float(np.abs(self.errors(name, degrees, index, True)).max(initial=0.0))
                    self.assertLessEqual(worst, 0.25, f"{name} frame {index} at {degrees:+g} degrees: {worst:.2f} tile px")

    def test_today_leaves_the_studys_errors(self):
        for name, study in TODAY_AT_18.items():
            frames = clip_ground(name)[0]
            worst = max(float(np.abs(self.errors(name, 18.0, i, False)).max(initial=0.0)) for i in range(len(frames)))
            self.assertGreater(worst, 0.6 * study, f"{name}: today {worst:.1f} tile px at 18 degrees, the study {study}")

    def test_a_slope_that_ends_under_the_figure(self):
        """The road meets its level plateau 60 px behind the origin and 40 px ahead: the soles past each corner on the plateau,
        the body leaning as on the slope."""
        for name in ("middle.walk", "child.walk", "middle.seat", "old.walk"):
            frames, origin, _, _ = clip_ground(name)
            ends = (origin[0] - 60.0, origin[0] + 40.0)
            for index in range(0, len(frames), max(1, len(frames) // 4)):
                for degrees in SLOPES:
                    worst = float(np.abs(self.errors(name, degrees, index, True, ends)).max(initial=0.0))
                    self.assertLessEqual(worst, 0.25, f"{name} frame {index} at {degrees:+g}: {worst:.2f} tile px")

    def test_warped_frames_stand_on_the_slope(self):
        """Frames sampled through the twin, as the Metal function draws them: each contact's lowest point at its drawn clearance
        over the slope line, within the sampling's pixel."""
        for name, index in (("middle.walk", 3), ("old.seat", 0), ("child.seat", 5), ("old.walk", 12), ("child.run", 9)):
            frames, origin, ground, _ = clip_ground(name)
            ox, oy = origin
            alpha = gc.alpha_of(frames[index])
            flat_x, flat_c, _ = touching(alpha, lambda v: np.full_like(v, oy), gc.SOLE_BAND * PX_PER_UNIT)
            flat = [(flat_x[r].min(), flat_x[r].max(), flat_c[r].min()) for r in runs(flat_x)]
            h, w = alpha.shape
            pad = 120
            gx, gy = np.meshgrid(np.arange(-pad, w + pad) + 0.5, np.arange(oy - 260, oy + pad) + 0.5)
            for degrees in SLOPES:
                args = gc.shader_arguments(ground, degrees, PX_PER_UNIT, origin)
                sx, sy = gc.stand_on_slope(gx, gy, args)
                warped = bilinear(alpha, sx, sy)
                t = math.tan(math.radians(degrees))
                # The warped band: its column c is the frame's x c - pad, its row r the frame's y top + r; the view then moves
                # down by args["move"], so the slope line in the band's rows is the frame's line less the move.
                top = gy[0, 0] - 0.5

                def line(v, top=top, t=t, move=args["move"]):
                    return oy - t * (v - pad - ox) - top - move
                x, c, _ = touching(warped.astype(np.uint8), line, gc.SOLE_BAND * PX_PER_UNIT + 4)
                x = x - pad
                for x0, x1, drawn in flat:
                    inside = (x >= x0 - 3) & (x <= x1 + 3)
                    if not inside.any():
                        continue
                    seen = float(c[inside].min())
                    self.assertLess(abs(seen - drawn), 1.6, f"{name} frame {index} at {degrees:+g}: the contact at "
                                    f"{x0 - ox:+.0f}..{x1 - ox:+.0f} px stands {seen:.1f} px over the slope, drawn {drawn:.1f}")


class ParameterTests(unittest.TestCase):
    """The rules' parameters on the study's twelve clips against the values the study measured (by eye for a seat's legs box
    and its anchor; the rules measure the knee and take every seat's line-up)."""

    def test_against_the_studys_values(self):
        for name, study in STUDY.items():
            _, _, ground, landing = clip_ground(name)
            self.assertLess(abs(ground["ramp"][0] - study["ramp"]), 0.05 * study["ramp"], name)
            self.assertEqual(ground["ramp"][1], gc.SOLE_BAND)
            self.assertLessEqual(abs(ground["anchorX"] - study["anchor"]), 6.0, name)
            self.assertEqual(ground["leanPerDegree"], study["lean"], name)
            self.assertEqual(ground["rampLinear"], name.startswith("old.") and not name.endswith("seat"), name)
            if "legs" in study:
                x1, top, bottom = study["legs"]
                self.assertEqual(ground["legs"][0], 0.0, name)
                self.assertLess(abs(ground["legs"][1] - x1), 80.0, name)
                self.assertLess(abs(ground["legs"][2] - top), 30.0, name)
                self.assertLess(abs(ground["legs"][3] - bottom), 30.0, name)
            else:
                self.assertIsNone(ground["legs"], name)
            # The landing covers the ink that touches the ground, so it is never wider than the study's, which also counted
            # the parts of a touching foot or seat that are lifted (a heel off the ground, a seat's rounded back).
            behind, ahead = study["landing"]
            self.assertLessEqual(landing["behind"], behind + 2.0, name)
            self.assertLessEqual(landing["ahead"], ahead + 2.0, name)
            self.assertGreater(landing["behind"] + landing["ahead"], 0.0, name)
            self.assertAlmostEqual(landing["blend"], 208.33, places=2)

    def test_the_landing_covers_every_touching_column(self):
        for name in ("middle.walk", "old.seat", "child.knees"):
            frames, origin, _, landing = clip_ground(name)
            for frame in frames:
                x, _, _ = touching(gc.alpha_of(frame), lambda v: np.full_like(v, origin[1]), gc.SOLE_BAND * PX_PER_UNIT)
                if x.size:
                    self.assertGreaterEqual((x.min() - 0.5 - origin[0]) / PX_PER_UNIT, -landing["behind"], name)
                    self.assertLessEqual((x.max() + 0.5 - origin[0]) / PX_PER_UNIT, landing["ahead"], name)

    def test_merged_landings_cover_each(self):
        merged = gc.merged_landing([{"behind": 10.0, "ahead": 50.0, "blend": 208.33},
                                    {"behind": 30.0, "ahead": 20.0, "blend": 208.33}])
        self.assertEqual(merged, {"behind": 30.0, "ahead": 50.0, "blend": 208.33})


if __name__ == "__main__":
    unittest.main()
