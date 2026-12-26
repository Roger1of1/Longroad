#!/usr/bin/env python3
"""Tests for the widget bake (tools/widget-bake): the glyph plans and the lane simulation on synthetic fonts, the catalog's
banks and probe jobs, and negative controls that show each check catches the fault it is for (a broken seam, a sliding or
sunken foot, a halo, a figure leaving its tile, a bank over budget, a font in the wrong lane). The negative controls draw one
real walk from the probe's poses (WIDGET_BAKE_POSES, which bake.sh sets); without it they are skipped. And what the bakes of the drawn
figure share: the dither's matrix is what its generator makes, and the plan of a sequence on relay lanes. The widget's own clips are
test_clip_bake.py's and test_life.py's.

    python -I tools/widget-bake/tests/test_widget_bake.py        # with Pillow, numpy and fontTools (bake.sh's environment)

tools/linux-check/run.sh runs them too, with whatever versions its python3 has.
"""
from __future__ import annotations

import copy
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


class BlueNoise(unittest.TestCase):
    """The dither's thresholds (23 November 2026): the committed matrix is what blue_noise.py's integer void-and-cluster makes
    (so the fonts' bytes do not hang on a machine's floating point), and it is blue: little energy at low frequencies, so a
    flat alpha dithers to an even grain with no clumps."""

    def test_the_committed_matrix_is_what_the_generator_makes_and_it_is_blue(self):
        import numpy as np
        import blue_noise
        ranks = blue_noise.read()
        self.assertTrue(np.array_equal(ranks, blue_noise.make()), "run tools/widget-bake/blue_noise.py")
        thresholds = blue_noise.thresholds()
        f = np.fft.fftfreq(blue_noise.SIZE)
        radius = np.sqrt(f[:, None] ** 2 + f[None, :] ** 2)
        for level in (0.1, 0.5):
            pattern = (thresholds < level).astype(float)
            power = np.abs(np.fft.fft2(pattern - pattern.mean())) ** 2
            self.assertLess(power[(radius > 0) & (radius < 0.15)].mean(), 0.1 * power[radius > 0.3].mean(), level)
            blocks = (thresholds < level).reshape(8, 8, 8, 8).mean(axis=(1, 3))
            self.assertLessEqual(np.abs(blocks - level).max(), 3 / 64 + 1e-9, level)


def sequence_fonts(fps: int, seconds: int, swap=None, one_picture=False):
    """A relay sequence's F L fonts (as read_font returns them) built by the plan's own rule, the frames' digests, and the
    pulse shutter's table. `one_picture`: every lane's font draws its own frame for both values (no change inside the window:
    one picture a lane, the way the loops are, without an overlap)."""
    digests = [f"frame{i:03d}" for i in range(fps * seconds)]
    fonts = []
    for lane in range(fps * seconds):
        frames = [lane, lane] if one_picture else lanes.sequence_frames_of_font(lane, fps, seconds)
        seconds_table = [None if (m := lanes.sequence_glyph_for_seconds(s, seconds)) is None else digests[frames[m]]
                         for s in range(60)]
        fonts.append({"seconds": seconds_table, "postScriptName": f"S{lane}-Regular"})
    if swap:
        a, b = swap
        fonts[a], fonts[b] = fonts[b], fonts[a]
    return fonts, digests, [lanes.pulse_seconds(s, seconds) for s in range(60)]


class SequencePlans(unittest.TestCase):
    """The relay sequences' lanes (19 November 2026, after TestFlight 1975.2 flickered): L seconds at F frames a second on F L
    lanes, each open two frames with its picture turning inside its window."""

    def test_ten_and_six_seconds_at_ten_play_every_frame_in_order_and_stand_up_to_a_frame_of_lag(self):
        for seconds in (10, 6):
            fonts, digests, pulse = sequence_fonts(10, seconds)
            result = lanes.simulate_sequence(fonts, digests, 10, seconds, pulse)
            self.assertTrue(result["ok"], {k: v for k, v in result.items() if k != "late"})
            self.assertEqual(result["framesSeen"], 10 * seconds)
            self.assertEqual(result["runMs"], [100, 100])            # 1/10 s, to the millisecond
            self.assertEqual(result["lanesDrawing"], [2, 2])         # two lanes at every moment, both on the frame due
            self.assertGreater(result["atSixtySecondWrap"]["ms"], 0)
            late = result["late"]
            self.assertEqual(late["boundMs"], 100.0)
            self.assertEqual((late["msWithNoLane"], late["msWithWrongFrame"]), (0, 0))
            self.assertEqual(len(late["runs"]), 2 * 3 + len(lanes.LAG_PATTERNS))
            # Past one frame of lag the lanes do fail: the bound is real.
            self.assertGreater(late["beyondBound"]["msWithNoLaneOrWrongFrame"], 0)

    def test_twelve_frames_a_second_stand_up_to_their_own_frame_only(self):
        fonts, digests, pulse = sequence_fonts(12, 6)
        result = lanes.simulate_sequence(fonts, digests, 12, 6, pulse)
        self.assertTrue(result["ok"])
        self.assertEqual(result["late"]["boundMs"], 83.333)
        self.assertFalse(lanes.simulate_sequence(fonts, digests, 12, 6, pulse, lag_ms=100)["ok"])

    def test_a_lane_in_the_wrong_place_a_lane_without_its_change_or_the_wrong_shutter_is_caught(self):
        fonts, digests, pulse = sequence_fonts(10, 6, swap=(3, 4))
        self.assertFalse(lanes.simulate_sequence(fonts, digests, 10, 6, pulse)["ok"])
        fonts, digests, pulse = sequence_fonts(10, 6, one_picture=True)
        result = lanes.simulate_sequence(fonts, digests, 10, 6, pulse)
        self.assertFalse(result["ok"])
        self.assertGreater(result["msWithWrongFrame"], 0)
        fonts, digests, _ = sequence_fonts(10, 6)
        shifted = [s % 6 == 1 for s in range(60)]                   # a pulse one second off: each lane a second late
        self.assertFalse(lanes.simulate_sequence(fonts, digests, 10, 6, shifted)["ok"])
        # A shutter of period two would play, since a lane's picture is empty but for the two seconds round its window; the
        # pulse keeps the lane shut at the other times too, in case a picture is not redrawn while hidden.
        blink = [s % 2 == 0 for s in range(60)]
        self.assertTrue(lanes.simulate_sequence(fonts, digests, 10, 6, blink)["ok"])

    def test_a_plan_the_seconds_field_cannot_play_is_refused(self):
        # At most 100 lanes since 20 November 2026 (sequence A's, the most a phone has drawn; the review's W-7): 12 s at 10 fps
        # or 10 s at 12 is refused.
        for fps, seconds in ((10, 7), (10, 1), (2, 10), (7, 10), (12, 12), (0, 10), (10, 0), (12, 10), (10, 12)):
            with self.assertRaises(ValueError, msg=f"{fps} fps, {seconds} s"):
                lanes.check_sequence_plan(fps, seconds)
        for fps, seconds in ((10, 10), (10, 6), (10, 2), (12, 6), (3, 4), (20, 5)):
            lanes.check_sequence_plan(fps, seconds)

    def test_timers_a_little_early_show_the_next_frame_a_moment_soon_and_never_a_blank(self):
        fonts, digests, pulse = sequence_fonts(10, 2)
        early = lanes.simulate_sequence(fonts, digests, 10, 2, pulse)["late"]["early"]
        self.assertEqual(early["earlyMs"], 5)
        self.assertEqual((early["msWithNoLane"], early["msWithWrongFrame"]), (0, 0))
        self.assertGreater(early["msWithNextFrameMax"], 0)
        self.assertEqual(len(early["runs"]), 2 * 3)

    def test_one_and_three_lanes_are_reported_and_what_is_not_modelled_is_said(self):
        fonts, digests, pulse = sequence_fonts(10, 2)
        late = lanes.simulate_sequence(fonts, digests, 10, 2, pulse)["late"]
        self.assertEqual(late["lanesDrawing"][0], 1)            # a lane opening a frame late: one lane for that frame
        self.assertLessEqual(late["lanesDrawing"][1], 3)
        self.assertGreater(late["oneLaneShareMax"], 0)
        self.assertIn("the change from one timeline entry to the next", late["notModelled"])

    def test_each_font_holds_its_frame_and_the_one_before(self):
        self.assertEqual(lanes.sequence_frames_of_font(0, 10, 10), [99, 0])
        self.assertEqual(lanes.sequence_frames_of_font(5, 10, 10), [4, 5])
        self.assertEqual([lanes.sequence_frames_of_font(lane, 10, 6)[1] for lane in range(60)], list(range(60)))
        # L - 1 (mod L): the frame before; 0: the lane's own; anything else: nothing.
        self.assertEqual([lanes.sequence_glyph_for_seconds(s, 10) for s in (59, 0, 1, 9, 10, 29, 30, 5)],
                         [0, 1, None, 0, 1, 0, 1, None])
        self.assertEqual([lanes.pulse_seconds(s, 6) for s in (0, 1, 5, 6, 54, 59)], [True, False, False, True, True, False])
        self.assertEqual(lanes.sequence_dates(3, 10), (1800, 1200, 2400 - lanes.TICK))

    def test_the_timer_lines(self):
        self.assertEqual([lanes.timer_text(e) for e in (57, 65, 3599, 3600, 90061)], ["0:57", "1:05", "59:59", "1:00:00", "25:01:01"])


if __name__ == "__main__":
    unittest.main(verbosity=1)
