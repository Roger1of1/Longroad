#!/usr/bin/env python3
"""Tests for the widget bake (tools/widget-bake): the glyph plans and the lane simulation on synthetic fonts, the catalog's
banks and probe jobs, and negative controls that show each check catches the fault it is for (a broken seam, a sliding or
sunken foot, a halo, a figure leaving its tile, a bank over budget, a font in the wrong lane). The negative controls draw one
real walk from the probe's poses (WIDGET_BAKE_POSES, which bake.sh sets); without it they are skipped.

    python -I tools/widget-bake/tests/test_widget_bake.py        # with Pillow, numpy and fontTools (bake.sh's environment)
"""
from __future__ import annotations

import copy
import json
import os
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import lanes  # noqa: E402
import widget_bake as wb  # noqa: E402

CATALOG = wb.load(HERE.parent / "catalog.json")


def loop_fonts(order=None):
    """30 one-picture fonts (as read_font returns them) and the frames' digests: font i draws frame order[i] for every pair."""
    order = order or list(range(30))
    digests = [f"frame{i:02d}" for i in range(30)]
    return [{"seconds": [digests[order[i]]] * 60, "postScriptName": f"T{i}-Regular"} for i in range(30)], digests


def burst_fonts(last: int, swap=None):
    digests = [f"frame{i:03d}" for i in range(last + 1)]
    fonts = []
    for lane in range(60):
        frames = lanes.burst_frames_of_font(lane, last)
        seconds = [digests[frames[lanes.burst_glyph_for_seconds(lane, last, s)]] for s in range(60)]
        fonts.append({"seconds": seconds, "postScriptName": f"B{lane}-Regular"})
    if swap:
        a, b = swap
        fonts[a], fonts[b] = fonts[b], fonts[a]
    return fonts, digests


class GlyphPlans(unittest.TestCase):
    def test_a_three_second_burst_spans_two_windows(self):
        self.assertEqual(lanes.burst_windows(90), 2)
        self.assertEqual(lanes.burst_frames_of_font(30, 90), [30, 90])
        self.assertEqual(lanes.burst_frames_of_font(31, 90), [31])
        self.assertEqual(lanes.burst_frames_of_font(0, 90), [0, 60])

    def test_a_lane_past_the_end_keeps_its_last_frame(self):
        for s in range(60):
            self.assertEqual(lanes.burst_glyph_for_seconds(45, 90, s), 0)

    def test_windows_must_divide_a_minute(self):
        with self.assertRaises(ValueError):
            lanes.burst_windows(60 * 4 - 1)        # 4 windows: 8 s does not divide 60 s


class LaneSimulation(unittest.TestCase):
    def test_the_exclusive_loop_shows_every_frame_once(self):
        fonts, digests = loop_fonts()
        result = lanes.simulate("exclusive-loop", fonts, digests, pause_frames=90, seconds=20)
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["msWithTwoOrMore"], 0)
        self.assertGreater(result["frameChangesPerSecond"], 29.9)
        self.assertTrue(result["burst"]["holdsTheRightPicture"])

    def test_a_font_in_the_wrong_lane_is_caught(self):
        order = list(range(30))
        order[4], order[5] = 5, 4
        fonts, digests = loop_fonts(order)
        result = lanes.simulate("exclusive-loop", fonts, digests, seconds=10)
        self.assertFalse(result["ok"])
        self.assertGreater(result["msWithWrongFrame"], 0)

    def test_the_stack_loop_plays_like_the_mvp(self):
        fonts, digests = loop_fonts()
        self.assertTrue(lanes.simulate("stack-loop", fonts, digests, seconds=10)["ok"])

    def test_a_one_shot_plays_once_and_holds_its_last_frame(self):
        fonts, digests = burst_fonts(90)
        result = lanes.simulate("exclusive-oneshot", fonts, digests, last_frame=90)
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["picturesSeen"], 91)

    def test_a_one_shot_with_two_lanes_swapped_is_caught(self):
        fonts, digests = burst_fonts(90, swap=(10, 11))
        self.assertFalse(lanes.simulate("exclusive-oneshot", fonts, digests, last_frame=90)["ok"])

    def test_a_one_shot_that_holds_the_wrong_frame_is_caught(self):
        fonts, digests = burst_fonts(90)
        fonts[30] = {"seconds": [digests[30]] * 60, "postScriptName": "B30-Regular"}   # lane 30 never shows frame 90
        result = lanes.simulate("exclusive-oneshot", fonts, digests, last_frame=90)
        self.assertFalse(result["holdsTheRightPicture"])
        self.assertFalse(result["ok"])


class Catalog(unittest.TestCase):
    def test_the_plan_a_catalog_is_the_plans(self):
        banks = wb.plan_banks(CATALOG)
        walks = [b for b in banks if b["plan"] == "A" and b["kind"] == "walk"]
        waves = [b for b in banks if b["kind"] == "burst"]
        self.assertEqual(len({(b["statusTier"], b["body"]["key"]) for b in walks}), 4 * 6)
        self.assertEqual(len({b["body"]["key"] for b in waves}), 6)
        self.assertEqual({b["scale"] for b in walks}, {2, 3})

    def test_one_probe_job_per_pose_set(self):
        jobs = wb.plan_jobs(CATALOG)
        self.assertEqual(len(jobs), 24 + 6)
        self.assertEqual(len({j["id"] for j in jobs}), len(jobs))

    def test_font_names_are_unique_across_the_catalog(self):
        prefixes = [wb.font_prefix(b) for b in wb.plan_banks(CATALOG)]
        self.assertEqual(len(prefixes), len(set(prefixes)))
        self.assertTrue(all(len(p) + len("59-Regular") <= 63 for p in prefixes))

    def test_the_installed_banks_are_in_the_catalog(self):
        ids = {b["id"] for b in wb.plan_banks(CATALOG)}
        self.assertLessEqual(set(CATALOG["install"]["banks"]) | set(CATALOG["install"]["previews"]), ids)


@unittest.skipUnless(os.environ.get("WIDGET_BAKE_POSES"), "needs the probe's poses (WIDGET_BAKE_POSES)")
class ChecksCatchFaults(unittest.TestCase):
    """One real walk (5°, the young body, 3x), each check passing on it, then failing on an injected fault."""

    @classmethod
    def setUpClass(cls):
        poses_dir = Path(os.environ["WIDGET_BAKE_POSES"])
        cls.bank = next(b for b in wb.plan_banks(CATALOG) if b["id"] == "tile-walk-s05-b0-3x")
        cls.poses = wb.load(poses_dir / f"{cls.bank['job']}.poses.json")
        cls.rendered = wb.render_job(None, cls.poses, [3], CATALOG)
        cls.frames = cls.rendered["frames"][3]
        cls.tile, cls.swept = wb.tile_of(cls.frames, CATALOG["checks"]["tileMarginPx"])
        left, top, edge = cls.tile
        cls.tiles = [f.crop((left, top, left + edge, top + edge)) for f in cls.frames]

    def test_the_seam(self):
        self.assertTrue(wb.check_seam(self.bank, self.poses, self.tiles, CATALOG)["ok"])
        broken = copy.deepcopy(self.poses)
        broken["frames"][30] = broken["frames"][15]
        broken["joints"][30] = broken["joints"][15]
        tiles = self.tiles[:30] + [self.tiles[15]]
        self.assertFalse(wb.check_seam(self.bank, broken, tiles, CATALOG)["ok"])

    def test_a_sliding_foot(self):
        self.assertTrue(wb.check_feet(self.bank, self.poses, self.rendered["shoes"], CATALOG)["ok"])
        sliding = copy.deepcopy(self.poses)
        gait = sliding["gait"]
        for j in sliding["joints"]:
            if gait["beta"] * gait["rollIn"] <= j["phase"] % 1 <= gait["beta"] * gait["heelRise"]:
                j["ankles"][0][0] += 12 * (j["phase"] % 1) / 0.3      # up to 12 PSD px (1.9 px at 3x) through the stance
        result = wb.check_feet(self.bank, sliding, self.rendered["shoes"], CATALOG)
        self.assertGreater(result["plantedSlipPx3x"], CATALOG["checks"]["slipPx3x"])
        self.assertFalse(result["ok"])

    def test_a_sunken_or_floating_foot(self):
        from PIL import Image
        for shift, what in ((7, "sunk 2.3 pt"), (-5, "floating 1.7 pt")):
            shoes = {s: [Image.new("RGBA", f.size, (0, 0, 0, 0)) for f in frames] for s, frames in self.rendered["shoes"].items()}
            for s, frames in self.rendered["shoes"].items():
                for n, f in enumerate(frames):
                    shoes[s][n].paste(f, (0, shift))
            self.assertFalse(wb.check_feet(self.bank, self.poses, shoes, CATALOG)["ok"], what)

    def test_a_halo(self):
        tile = self.tile
        self.assertTrue(wb.check_halo(self.bank, self.poses, self.tiles, tile, 3, CATALOG)["ok"])
        import numpy as np
        from PIL import Image
        haloed = []
        for t in self.tiles:
            a = np.asarray(t).astype(np.float32)
            a[..., :3] = a[..., :3] * (a[..., 3:] / 255) + 255 * (1 - a[..., 3:] / 255)   # matted on white, alpha kept
            haloed.append(Image.fromarray(a.round().astype(np.uint8), "RGBA"))
        result = wb.check_halo(self.bank, self.poses, haloed, tile, 3, CATALOG)
        self.assertFalse(result["ok"], result)

    def test_a_figure_leaving_its_tile(self):
        self.assertTrue(wb.check_bounds(self.bank, self.poses, self.frames, self.tile, self.swept, 3, CATALOG)["ok"])
        left, top, edge = self.tile
        tight = (left + 4, top + 4, edge - 8)
        self.assertFalse(wb.check_bounds(self.bank, self.poses, self.frames, tight, self.swept, 3, CATALOG)["ok"])

    def test_a_bank_over_budget(self):
        entry = {"fontBytes": 760_000, "decoded": {"allFramesSquareBytes": 30 * 205 * 205 * 4}}
        self.assertTrue(wb.check_budget(entry, self.bank, CATALOG)["ok"])
        self.assertFalse(wb.check_budget({**entry, "fontBytes": 1_200_000}, self.bank, CATALOG)["ok"])
        self.assertFalse(wb.check_budget({**entry, "decoded": {"allFramesSquareBytes": 91 * 216 * 216 * 4}}, self.bank, CATALOG)["ok"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
