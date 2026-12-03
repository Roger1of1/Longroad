#!/usr/bin/env python3
"""Tests for the widget bake (tools/widget-bake): the glyph plans and the lane simulation on synthetic fonts, the catalog's
banks and probe jobs, and negative controls that show each check catches the fault it is for (a broken seam, a sliding or
sunken foot, a halo, a figure leaving its tile, a bank over budget, a font in the wrong lane). The negative controls draw one
real walk from the probe's poses (WIDGET_BAKE_POSES, which bake.sh sets); without it they are skipped. The drawn loops'
bake (drawn_bake.py, 18 November 2026; relay banks since 20 November) is tested on its STAND-IN walk, made from the
repository's walking still each run: the bank passes, and each check fails on an injected fault (a frame missing or without
alpha, frames on two canvases, paint cut off at the canvas edge or on the tile's border, a loop that does not close, feet off
the ground, a matte halo, a line with a gap, a bank or all the fonts over budget, an install with a breach, a run folder in
the repository). The values the bake shares with WidgetCore are read from the Swift sources (`SwiftAgrees`).

    python -I tools/widget-bake/tests/test_widget_bake.py        # with Pillow, numpy and fontTools (bake.sh's environment)

tools/linux-check/run.sh runs them too, with whatever versions its python3 has: the installed fonts' bytes are compared with a
fresh bake only by bake.sh, under the pinned versions (drawn_bake.py installed).
"""
from __future__ import annotations

import copy
import json
import os
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import drawn_bake as db  # noqa: E402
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


class DrawnLoops(unittest.TestCase):
    """The drawn loops' bake on its stand-in walk (made fresh from Widget/DrawnFigure/drawn-walking.png): since 20 November 2026
    a relay bank (its second twice at 10 fps, 20 lanes, the pulse of period 2) that passes every check and is labelled a
    stand-in; each check then fails on an injected fault."""

    @classmethod
    def setUpClass(cls):
        cls.scratch = Path(tempfile.mkdtemp(prefix="drawn-bake-test-"))
        db.make_standin(cls.scratch / "frames")
        cls.loops, _ = db.read_loops(cls.scratch / "frames")
        cls.entry = cls.loops["walk"]
        from PIL import Image
        cls.frames = [Image.open(p).convert("RGBA") for p in cls.entry["paths"]]
        cls.geometry = db.sequence_geometry(cls.frames, cls.entry["pxPerUnit"], db.SCALE)
        cls.tiles = [db.resample(f, cls.geometry, db.SEQUENCE_COPIES) for f in cls.frames]
        cls.bank = db.bake_loop("walk", cls.entry, db.SCALE, cls.scratch / "run", False)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.scratch, ignore_errors=True)

    def test_the_stand_in_bakes_as_a_relay_loop_and_says_it_is_one(self):
        bank = self.bank
        self.assertTrue(bank["ok"], {k: v for k, v in bank["checks"].items() if not v["ok"]})
        self.assertIn("STAND-IN", bank["standIn"])
        self.assertEqual(bank["loop"], "walk")
        # The drawn second twice at 10 fps: frames 0, 3, ..., 27, twice; 20 lanes, 60 timers (the exclusive lanes had 180).
        self.assertEqual((bank["fps"], bank["seconds"], bank["lanes"], bank["frames"], bank["sourceFps"]), (10, 2, 20, 20, 30))
        self.assertEqual(bank["sourceFrames"], [3 * k for k in range(20)])
        self.assertEqual(bank["fonts"], [f"LRDrawnWalk{i}-Regular" for i in range(20)])
        self.assertEqual(bank["files"], [f"LRDrawnWalk{i}-Regular.ttf" for i in range(20)])
        self.assertEqual((bank["pulseFont"], bank["pulseFile"]), ("LRDrawnPulse2-Regular", "LRDrawnPulse2-Regular.ttf"))
        # The still's scale in the widget at 3x of the 170 pt reference (a 3x screen's: one tile pixel a device pixel; Roger,
        # 18 November 2026, the 2x loops were blurry on his phone): 170 x 0.30 x 1.2 pt over 1168 units, three times.
        self.assertEqual(db.SCALE, 3)
        self.assertEqual(bank["scale"], 3)
        self.assertAlmostEqual(bank["pxPerUnit"], 3 * 170 * 0.30 * 1.2 / 1168, places=6)
        self.assertEqual((bank["widthPx"], bank["heightPx"]), (self.geometry["width"], self.geometry["height"]))
        entry = db.sequence_table_entry(bank)
        self.assertTrue(entry["standIn"])
        # The second played twice is the same pictures: the second half repeats the first, so at most ten are decoded.
        self.assertEqual(bank["pictureDigests"][:10], bank["pictureDigests"][10:])
        played = bank["checks"]["lanes"]
        self.assertEqual((played["late"]["msWithNoLane"], played["late"]["msWithWrongFrame"]), (0, 0))
        self.assertEqual((played["late"]["early"]["msWithNoLane"], played["late"]["early"]["msWithWrongFrame"]), (0, 0))

    def test_a_loop_of_the_wrong_length_is_refused(self):
        bank = db.bake_loop("walk", dict(self.entry, paths=self.entry["paths"][:29]), db.SCALE, self.scratch / "short", True)
        self.assertFalse(bank["ok"])
        self.assertIn("29 frames", bank["checks"]["frames"]["problems"][0])

    def test_the_tile_puts_the_origin_where_the_frame_has_it(self):
        g = self.geometry
        ox, oy = self.entry["originPx"]
        tile_origin = ((ox - g["left"]) * g["factor"], (oy - g["top"]) * g["factor"])     # as bake_sequence writes it
        # The painted box's left and bottom edges keep their distance from the origin, scaled (within the filter's reach).
        box = self.frames[0].getchannel("A").getbbox()
        tile_box = self.tiles[0].getchannel("A").getbbox()
        self.assertLess(abs((box[0] - ox) * g["factor"] - (tile_box[0] - tile_origin[0])), 1.5)
        self.assertLess(abs((box[3] - oy) * g["factor"] - (tile_box[3] - tile_origin[1])), 1.5)

    def test_a_wide_tile_is_made_as_high_as_it_is_wide(self):
        # The pulse shutter's square is one em, the tile's height: a wider tile would leave its sides unmasked (review B-12).
        from PIL import Image
        wide = [f.rotate(90, expand=True) for f in self.frames[:3]]
        g = db.sequence_geometry(wide, self.entry["pxPerUnit"], db.SCALE)
        self.assertEqual(g["height"], g["width"])
        self.assertLess(self.geometry["width"], self.geometry["height"], "the walk's own tile is tall, and stays as it was")
        self.assertIsInstance(wide[0], Image.Image)

    def test_a_frame_missing(self):
        self.assertTrue(db.check_frames("walk", self.entry, self.frames)["ok"])
        self.assertFalse(db.check_frames("walk", self.entry, self.frames[:29])["ok"])

    def test_a_frame_without_alpha_or_on_another_canvas(self):
        problems = db.check_frames("walk", self.entry, self.frames[:29] + [self.frames[0].crop((0, 0, 50, 50))])["problems"]
        self.assertTrue(any("canvases" in p for p in problems), problems)
        flat = self.scratch / "flat"
        flat.mkdir(exist_ok=True)
        paths = []
        for i, f in enumerate(self.frames):
            path = flat / f"frame-{i:02d}.png"
            f.convert("RGB").save(path)
            paths.append(path)
        bank = db.bake_loop("walk", dict(self.entry, paths=paths), db.SCALE, self.scratch / "flat-run", True)
        self.assertFalse(bank["ok"])
        self.assertTrue(any("alpha" in p for p in bank["checks"]["frames"]["problems"]), bank["checks"]["frames"])

    def test_paint_cut_off_at_the_canvas_edge(self):
        box = self.frames[0].getchannel("A").getbbox()
        cut = [f.crop((box[0] + 4, 0, f.width, f.height)) for f in self.frames]
        self.assertFalse(db.check_frames("walk", dict(self.entry, originPx=[1, self.entry["originPx"][1]]), cut)["ok"])

    def test_paint_on_the_tiles_border(self):
        import numpy as np
        from PIL import Image
        self.assertTrue(db.check_border(self.tiles)["ok"])
        a = np.asarray(self.tiles[0]).copy()
        a[0, a.shape[1] // 2] = (10, 10, 10, 200)
        self.assertFalse(db.check_border([Image.fromarray(a, "RGBA")] + self.tiles[1:])["ok"])

    def test_a_loop_that_does_not_close(self):
        self.assertTrue(db.check_seam(self.tiles)["ok"])
        broken = self.tiles[:29] + [self.tiles[7]]
        self.assertFalse(db.check_seam(broken)["ok"])

    def test_a_still_loop_closes_when_its_seam_is_one_of_its_own_small_moves(self):
        # 2 December 2026: the child's stand with its scarf held still barely moves, so its seam passes against its own largest
        # step (STILL_MEDIAN), never against a median near zero; a still loop whose seam is larger than every step still fails.
        import numpy as np
        from PIL import Image
        base = np.zeros((40, 40, 4), np.uint8)
        base[10:30, 10:30] = (120, 80, 40, 255)

        def frame(shimmer: int) -> Image.Image:
            a = base.copy()
            a[10, 10:10 + shimmer] = (200, 160, 120, 255)
            return Image.fromarray(a, "RGBA")
        # Steps of 0, 1, 2 and 4 pixels of shimmer, mirrored, so the seam (back to the first) equals the first step.
        widths = [4, 0, 0, 2, 0, 0, 0, 2, 0, 0]
        still = [frame(w) for w in widths]
        result = db.check_seam(still)
        self.assertLessEqual(result["medianStep"], db.STILL_MEDIAN)
        self.assertTrue(result["ok"], result)
        # A slow drift that jumps back at the seam: every step one pixel, the seam nine.
        drift = [frame(w) for w in range(1, 11)]
        self.assertFalse(db.check_seam(drift)["ok"])

    def test_feet_off_the_ground(self):
        self.assertTrue(db.check_ground(self.entry, self.frames)["ok"])
        x, y = self.entry["originPx"]
        for shift, what in ((24, "floating 2.6 pt"), (-16, "sunk 1.7 pt")):
            self.assertFalse(db.check_ground(dict(self.entry, originPx=[x, y + shift]), self.frames)["ok"], what)
        # One frame standing 14 px (1.5 pt) higher, as a far foot drawn up for depth would: reported, not refused.
        from PIL import Image
        raised = list(self.frames)
        lifted = Image.new("RGBA", raised[3].size, (0, 0, 0, 0))
        lifted.paste(raised[3], (0, -14))
        raised[3] = lifted
        result = db.check_ground(self.entry, raised)
        self.assertTrue(result["ok"], result)
        self.assertEqual(list(result["liftedFrames"]), [3])

    def test_a_matte_halo(self):
        import numpy as np
        from PIL import Image
        copies = db.SEQUENCE_COPIES
        self.assertTrue(db.check_halo(self.frames, self.tiles, self.geometry, copies)["ok"])
        haloed = []
        for t in self.tiles:
            a = np.asarray(t).astype(np.float32)
            a[..., :3] = a[..., :3] * (a[..., 3:] / 255) + 255 * (1 - a[..., 3:] / 255)   # matted on white, alpha kept
            haloed.append(Image.fromarray(a.round().astype(np.uint8), "RGBA"))
        self.assertFalse(db.check_halo(self.frames, haloed, self.geometry, copies)["ok"])

    def test_a_line_with_a_gap(self):
        folder = self.scratch / "gap"
        fonts = wb.pack([[wb.png(self.tiles[0])]], lambda f, s: 0, "LRDrawnGap", "image/png", folder)
        self.assertEqual(len(db.check_em_line(folder, fonts)), 1, "font_builder's line gap of 100 units")
        db.em_line(folder / fonts[0]["file"])
        self.assertEqual(db.check_em_line(folder, fonts), [])

    def test_a_bank_over_budget(self):
        entry = dict(self.bank)
        result = db.check_sequence_budget(entry)
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["backdropBytes"], 1092 * 510 * 4)                    # systemMedium at 3x
        self.assertEqual(result["fontBytesCap"], db.FONT_BYTES_CAP * result["picturesStored"] // db.FRAMES)
        self.assertFalse(db.check_sequence_budget(dict(entry, fontBytes=result["fontBytesCap"] + 1))["ok"])
        self.assertFalse(db.check_sequence_budget(dict(entry, framePixels=4_000_000))["ok"])   # 16 MB of frames decoded

    def test_all_the_fonts_together_over_their_cap(self):
        table = {"loops": {"walk": db.sequence_table_entry(self.bank)}}
        total = db.check_total(self.scratch / "run", table)
        self.assertTrue(total["ok"], total)
        self.assertEqual(total["fonts"], 21)                                          # 20 lanes and the pulse
        cap = db.TOTAL_FONT_BYTES_CAP
        try:
            db.TOTAL_FONT_BYTES_CAP = total["fontBytes"] - 1
            self.assertFalse(db.check_total(self.scratch / "run", table)["ok"])
        finally:
            db.TOTAL_FONT_BYTES_CAP = cap

    def test_the_prototype_info_plist_is_the_widgets_plus_the_fonts(self):
        import plistlib
        for base in (db.ROOT / "Widget" / "Info.plist", db.ROOT / "App" / "Info.plist"):
            files = ["LRDrawnWalk0-Regular.ttf", "LRDrawnPulse2-Regular.ttf"]
            made = plistlib.loads(db.prototype_plist(base, files))
            info = plistlib.loads(base.read_bytes())
            self.assertEqual(made["UIAppFonts"], info["UIAppFonts"] + files, base)
            self.assertEqual({k: v for k, v in made.items() if k != "UIAppFonts"},
                             {k: v for k, v in info.items() if k != "UIAppFonts"}, base)

    def test_every_drawing_has_a_loop_and_a_font_family(self):
        # WidgetCore's DrawnFigureLoopName, in its order, and its fontFamily.
        self.assertEqual(db.LOOPS, ("walk", "stand", "standYawn", "seated", "seatedYawn", "knees"))
        self.assertEqual([db.family(n) for n in db.LOOPS], ["LRDrawnWalk", "LRDrawnStand", "LRDrawnStandYawn", "LRDrawnSeated",
                                                             "LRDrawnSeatedYawn", "LRDrawnKnees"])
        bank = db.bake_loop("seatedYawn", self.entry, db.SCALE, self.scratch / "names-run", True)
        self.assertEqual(bank["fonts"], [f"LRDrawnSeatedYawn{i}-Regular" for i in range(20)])
        self.assertEqual(bank["files"], [f"LRDrawnSeatedYawn{i}-Regular.ttf" for i in range(20)])

    def test_the_six_loops_are_read_and_any_other_is_left_out(self):
        folder = self.scratch / "frames"
        table = json.loads((folder / "loops.json").read_text())
        walk = table["loops"]["walk"]
        named = self.scratch / "named"
        named.mkdir(exist_ok=True)
        loops = {name: dict(walk, frames=[str(folder / f) for f in walk["frames"]]) for name in db.LOOPS + ("wave",)}
        (named / "loops.json").write_text(json.dumps({"loops": loops}))
        read, notes = db.read_loops(named)
        self.assertEqual(set(read), set(db.LOOPS))
        self.assertEqual(len(notes), 1)
        self.assertIn("'wave' left out", notes[0])
        del loops["walk"]
        (named / "loops.json").write_text(json.dumps({"loops": loops}))
        with self.assertRaises(SystemExit):
            db.read_loops(named)

    def test_plists_writes_the_widget_and_the_app_info_plist_from_the_installed_table(self):
        import plistlib
        widget = self.scratch / "widget"
        widget.mkdir(exist_ok=True)
        files = [f"LRDrawnKnees{i}-Regular.ttf" for i in range(20)]
        table = {"loops": {"walk": {"files": files[:2], "pulseFile": "LRDrawnPulse2-Regular.ttf"},
                           "knees": {"files": files, "pulseFile": "LRDrawnPulse2-Regular.ttf"}},
                 "sequences": {"tiredYawn": {"files": ["LRDrawnTiredYawn0-Regular.ttf"], "pulseFile": "LRDrawnPulse6-Regular.ttf"}}}
        (widget / db.TABLE).write_text(json.dumps(table))
        app_out = self.scratch / "App-Info-Prototype.plist"
        written = db.write_plists(widget, db.ROOT / "Widget" / "Info.plist", db.ROOT / "App" / "Info.plist", app_out)
        # The loops' lanes, the sequences', then each pulse once, the loops' first.
        self.assertEqual(written, files[:2] + files + ["LRDrawnTiredYawn0-Regular.ttf", "LRDrawnPulse2-Regular.ttf",
                                                        "LRDrawnPulse6-Regular.ttf"])
        for made, base in ((widget / db.PLIST, db.ROOT / "Widget" / "Info.plist"), (app_out, db.ROOT / "App" / "Info.plist")):
            info = plistlib.loads(made.read_bytes())
            self.assertEqual(info["UIAppFonts"], plistlib.loads(base.read_bytes())["UIAppFonts"] + written)

    def test_the_installed_plists_match_the_installed_table(self):
        import plistlib
        files = db.table_files(db.load(db.WIDGET / db.TABLE))
        for made, base in ((db.WIDGET / db.PLIST, db.ROOT / "Widget" / "Info.plist"), (db.APP / db.PLIST, db.ROOT / "App" / "Info.plist")):
            self.assertEqual(made.read_bytes(), db.prototype_plist(base, files), f"{made}: rerun drawn_bake.py plists")

    def test_the_installed_loops_are_relay_loops(self):
        table = db.load(db.WIDGET / db.TABLE)
        self.assertEqual((table["format"], table["version"]), (db.FORMAT, db.VERSION))
        self.assertFalse({"blinkFont", "blinkFile", "fps", "lanes"} & set(table), "the exclusive lanes' fields are gone")
        self.assertEqual(set(table["loops"]), set(db.LOOPS))
        for name, loop in table["loops"].items():
            self.assertEqual((loop["fps"], loop["seconds"], loop["lanes"], loop["frames"], loop["sourceFps"]), (10, 2, 20, 20, 30), name)
            self.assertEqual(loop["pulseFile"], "LRDrawnPulse2-Regular.ttf", name)
            self.assertLessEqual(loop["widthPx"], loop["heightPx"], name)
            self.assertNotIn("standIn", loop, name)
            self.assertTrue(all((db.WIDGET / f).is_file() for f in loop["files"]), name)

    def test_install_stages_and_refuses_a_breach(self):
        widget = self.scratch / "install-widget"
        widget.mkdir(exist_ok=True)
        (widget / "LRDrawnOld0-Regular.ttf").write_bytes(b"old")
        run = self.scratch / "install-run"
        shutil.copytree(self.scratch / "run" / "Fonts", run / "Fonts", dirs_exist_ok=True)
        (run / db.TABLE).write_text(json.dumps({"loops": {"walk": db.sequence_table_entry(self.bank)}}))
        args = type("Args", (), {"run": str(run), "widget": str(widget), "plist": str(db.ROOT / "Widget" / "Info.plist"),
                                 "app_plist": str(db.ROOT / "App" / "Info.plist"),
                                 "app_out": str(self.scratch / "install-app.plist")})
        (run / "report.json").write_text(json.dumps({"loops": {"walk": {"ok": False}}, "total": {"ok": True}}))
        self.assertEqual(db.cmd_install(args), 1)
        self.assertTrue((widget / "LRDrawnOld0-Regular.ttf").exists(), "a breach installs nothing")
        (run / "report.json").write_text(json.dumps({"loops": {"walk": {"ok": True}}, "total": {"ok": True}}))
        self.assertEqual(db.cmd_install(args), 0)
        self.assertFalse((widget / "LRDrawnOld0-Regular.ttf").exists())
        self.assertFalse((widget / ".drawn-bake-install").exists())
        self.assertEqual(db.cmd_installed(args), 0)
        (widget / "LRDrawnWalk3-Regular.ttf").write_bytes(b"changed")
        self.assertEqual(db.cmd_installed(args), 1)

    def test_the_run_folder_is_never_inside_the_repository_nor_a_stranger(self):
        with self.assertRaises(SystemExit) as raised:
            db.prepare_out(db.ROOT / "Widget")
        self.assertEqual(raised.exception.code, 2)
        stranger = self.scratch / "stranger"
        stranger.mkdir(exist_ok=True)
        (stranger / "notes.txt").write_text("mine")
        with self.assertRaises(SystemExit):
            db.prepare_out(stranger)
        self.assertTrue((stranger / "notes.txt").exists(), "nothing removed")


class SwiftAgrees(unittest.TestCase):
    """The values the bake and WidgetCore must agree on, read from the Swift sources rather than copied (the review's B-21)."""

    @staticmethod
    def swift(name: str) -> str:
        return (db.ROOT / "Sources" / "WidgetCore" / name).read_text()

    def constant(self, source: str, name: str) -> str:
        import re
        match = re.search(r"static let " + name + r"(?:: \w+)? = (\S+)", source)
        self.assertIsNotNone(match, name)
        return match.group(1).strip('"')

    def test_the_rate_the_scale_the_lanes_and_the_format(self):
        loops = self.swift("DrawnFigureLoops.swift")
        self.assertEqual(int(self.constant(loops, "framesPerSecond")), db.SEQUENCE_FPS)
        self.assertEqual(int(self.constant(loops, "maxLanes")), lanes.SEQUENCE_MAX_LANES)
        self.assertEqual(int(self.constant(loops, "bakedScale")), db.SCALE)
        self.assertEqual(int(self.constant(loops, "loopSeconds")), db.LOOP_SECONDS)
        self.assertEqual(self.constant(loops, "format"), db.FORMAT)
        self.assertEqual(int(self.constant(loops, "version")), db.VERSION)

    def test_the_cycles(self):
        # A cycle's minute and a hold window's margin (2 December 2026): what lanes.py plans with is what WidgetCore checks.
        cycle = self.swift("DrawnFigureCycle.swift")
        self.assertEqual(int(self.constant(cycle, "minute")), lanes.CYCLE_SECONDS)
        self.assertEqual(int(self.constant(cycle, "holdMarginSeconds")), lanes.HOLD_MARGIN_SECONDS)
        # Every cycle the recipe names is an action WidgetCore knows by name, so a state's list can play it.
        ages = self.swift("DrawnFigureAges.swift")
        for key in db.load(db.CYCLE_FRAMES / db.CYCLE_INPUT)["cycles"]:
            action = key.split(".", 1)[1]
            self.assertIn(f'DrawnFigureAction(rawValue: "{action}")', ages, key)

    def test_the_names(self):
        import re
        loops = self.swift("DrawnFigureLoops.swift")

        def cases(enum: str) -> tuple:
            body = loops.split(f"public enum {enum}")[1].split("\n}")[0]
            return tuple(re.findall(r"^    case (\w+)$", body, re.M))
        self.assertEqual(cases("DrawnFigureLoopName"), db.LOOPS)
        self.assertEqual(cases("DrawnFigureSequenceName"), db.SEQUENCES)
        self.assertEqual(cases("DrawnFigureProbeName"), tuple(db.PROBES))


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


class DrawnSequences(unittest.TestCase):
    """The relay sequences' bake (19 November 2026) on a two-second sequence cut from the stand-in walk at 12 fps and played at
    10: a W x H tile, F L fonts of two pictures cropped to their ink and baked for two copies, a pulse shutter, every check
    passing; then faults caught."""

    @classmethod
    def setUpClass(cls):
        cls.scratch = Path(tempfile.mkdtemp(prefix="drawn-seq-test-"))
        db.make_standin(cls.scratch / "frames")
        walk = cls.walk = db.read_loops(cls.scratch / "frames")[0]["walk"]
        # Two seconds of the one-second stand-in walk at 12 fps (30 k / 12 to the nearer frame): it closes.
        cls.entry = dict(walk, fps=12, seconds=2, paths=[walk["paths"][((5 * k + 1) // 2) % 30] for k in range(24)])
        cls.bank = db.bake_sequence("walkStopStretch", cls.entry, db.SCALE, cls.scratch / "run", False)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.scratch, ignore_errors=True)

    def test_a_sequence_bakes_with_every_check(self):
        bank = self.bank
        self.assertTrue(bank["ok"], {k: v for k, v in bank["checks"].items() if not v["ok"]})
        self.assertEqual((bank["fps"], bank["seconds"], bank["lanes"], bank["frames"], bank["sourceFps"]), (10, 2, 20, 20, 12))
        # Without retimed frames, the nearest drawn frame (one skipped in six: retime.py's frames are what the drawn sequences
        # play, `test_retimed_frames_are_played_as_they_are`).
        self.assertEqual(bank["sourceFrames"], [0, 1, 2, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 16, 17, 18, 19, 20, 22, 23])
        self.assertTrue(bank["resampling"].startswith("nearest drawn frame"), bank["resampling"])
        self.assertEqual(bank["fonts"], [f"LRDrawnWalkStopStretch{i}-Regular" for i in range(20)])
        self.assertEqual((bank["pulseFont"], bank["pulseFile"]), ("LRDrawnPulse2-Regular", "LRDrawnPulse2-Regular.ttf"))
        self.assertLess(bank["widthPx"], bank["heightPx"], "a tall figure's tile is not a square")
        entry = db.sequence_table_entry(bank)
        self.assertEqual(entry["files"], [f"LRDrawnWalkStopStretch{i}-Regular.ttf" for i in range(20)])
        self.assertEqual((entry["pulseFile"], entry["alpha"]), ("LRDrawnPulse2-Regular.ttf", "dithered"))
        self.assertNotIn("copies", entry)
        self.assertTrue(entry["standIn"])
        played = bank["checks"]["lanes"]
        self.assertEqual((played["msWithWrongFrame"], played["msWithNoLane"], played["lanesDrawing"]), (0, 0, [2, 2]))
        self.assertEqual((played["late"]["msWithNoLane"], played["late"]["msWithWrongFrame"]), (0, 0))
        # The fonts: em = the tile's height, every glyph the tile's width; the minutes never in the slot.
        self.assertEqual(bank["checks"]["fonts"]["timerTail"]["unitsPerEm"], [bank["heightPx"]])
        self.assertEqual(bank["checks"]["fonts"]["timerTail"]["advanceUnits"], [bank["widthPx"]])
        # Every frame is stored twice (in its own lane and the next); cropped to its ink it decodes to less than a whole tile.
        budget = bank["checks"]["budget"]
        self.assertEqual(budget["picturesStored"], sum(bank["glyphsPerFont"]))
        self.assertTrue(bank["frames"] < budget["picturesStored"] <= 2 * bank["frames"])     # once where two frames are alike
        self.assertLess(budget["decodedBytes"], budget["wholeTilesWouldDecode"])
        self.assertLess(budget["decodedAtOnceBytes"], budget["storedPicturesDecodedBytes"])

    def test_the_pictures_are_dithered_so_any_number_of_copies_look_the_same(self):
        # 23 November 2026 (Roger, TestFlight 2062.2: "会有轻微闪烁"): the alpha binary, the colour the drawn one, so the one or
        # three lanes a late timer leaves for an instant draw what two do. The old bake (alpha for two copies) did not.
        import numpy as np
        from PIL import Image
        frame = Image.open(self.entry["paths"][0]).convert("RGBA")
        g = db.sequence_geometry([frame], self.entry["pxPerUnit"], db.SCALE)
        smooth = db.resample(frame, g)
        tile = db.resample(frame, g, dither=True)
        s, t = np.asarray(smooth, np.int16), np.asarray(tile, np.int16)
        self.assertTrue(set(np.unique(t[..., 3])) <= {0, 255})
        kept = t[..., 3] == 255
        self.assertTrue((t[kept][:, :3] == s[kept][:, :3]).all(), "every pixel kept is the drawn colour")
        self.assertTrue((t[~kept][:, :3] == 0).all())
        self.assertTrue(((t[..., 3] > 0) <= (s[..., 3] > 0)).all(), "nothing where the frame has nothing")
        self.assertTrue((t[..., 3][s[..., 3] == 255] == 255).all(), "every opaque pixel stays")
        self.assertGreater(int(((s[..., 3] > 0) & (s[..., 3] < 255)).sum()), 0, "the stand-in has soft edges to dither")
        result = db.check_dither([smooth], [tile])
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["oneOrThreeCopiesVsTwoMaxDelta"], 0)
        self.assertGreater(result["partialInkShareBefore"], 0)
        # Two copies of the old bake gave the drawn frame and one lighter at every soft pixel: caught.
        old = db.resample(frame, g, 2)
        self.assertTrue(db.check_halo([frame], [old], g, 2)["ok"])
        caught = db.check_dither([smooth], [old])
        self.assertFalse(caught["ok"])
        self.assertGreater(caught["pixelsNotBinary"], 0)
        self.assertGreater(caught["oneOrThreeCopiesVsTwoMaxDelta"], 20)
        # A dither turned inside out (kept where the alpha is below the threshold) misses the drawn coverage: caught.
        inside_out = t.copy()
        inside_out[..., 3] = np.where((s[..., 3] > 0) & ~kept, 255, 0)
        inside_out[..., :3] = np.where(inside_out[..., 3:] > 0, s[..., :3], 0)
        caught = db.check_dither([smooth], [Image.fromarray(inside_out.astype(np.uint8), "RGBA")])
        self.assertFalse(caught["ok"])
        self.assertGreater(caught["blockCoverageErrorMax"], db.DITHER_BLOCK_ERROR)
        # A kept pixel in another colour: caught.
        recoloured = t.copy()
        recoloured[kept, 0] = np.clip(recoloured[kept, 0] + 9, 0, 255)
        self.assertFalse(db.check_dither([smooth], [Image.fromarray(recoloured.astype(np.uint8), "RGBA")])["ok"])
        # The thresholds sit on the tile's own pixels: the same at the same pixel in every frame, 64 px apart the same again.
        thresholds = db.dither_thresholds(130, 70)
        self.assertEqual(thresholds.shape, (130, 70))
        self.assertTrue((thresholds[64:128, :] == thresholds[:64, :]).all())
        self.assertTrue(((thresholds > 0) & (thresholds < 1)).all())

    def test_the_lanes_lay_one_two_or_three_copies_alike_only_when_dithered(self):
        import numpy as np
        pictures = lanes.read_pictures(self.scratch / "run" / "Fonts" / "LRDrawnWalkStopStretch3-Regular.ttf")
        self.assertEqual(len(pictures), 2)                           # the lane's frame and the one before it
        self.assertTrue(lanes.copies_alike(pictures)["identical"])
        self.assertTrue(self.bank["checks"]["lanes"]["copies"]["identical"])
        soft = {key: np.where(p[..., 3:] == 255, np.concatenate([p[..., :3], np.full(p.shape[:2] + (1,), 128, np.uint8)], -1), p)
                for key, p in pictures.items()}
        self.assertGreater(lanes.copies_alike(soft)["oneOrThreeVsTwoMaxDelta"], 0)
        fonts, digests, pulse = sequence_fonts(10, 2)
        self.assertTrue(lanes.simulate_sequence(fonts, digests, 10, 2, pulse)["ok"])
        self.assertFalse(lanes.simulate_sequence(fonts, digests, 10, 2, pulse, pictures=soft)["ok"])
        self.assertTrue(lanes.simulate_sequence(fonts, digests, 10, 2, pulse, pictures=pictures)["ok"])

    def test_retimed_frames_are_played_as_they_are(self):
        # A sequence's "played" frames (generation/sequences/tools/retime.py: each the nearer drawn frame moved by optical flow to
        # its time) are baked as they are, one a played frame; a set of the wrong length or canvas is refused.
        played = [self.walk["paths"][k * 3 % 30] for k in range(20)]
        entry = dict(self.entry, playedPaths=played, playedFps=10)
        bank = db.bake_sequence("walkStopStretch", entry, db.SCALE, self.scratch / "retimed", True)
        self.assertEqual(bank["resampling"], db.RETIMED)
        self.assertEqual(bank["sourceFrames"][:3], [0.0, 1.2, 2.4])
        self.assertEqual(bank["frames"], 20)
        self.assertFalse(db.bake_sequence("walkStopStretch", dict(entry, playedPaths=played[:19]), db.SCALE,
                                          self.scratch / "retimed-short", True)["ok"])
        self.assertFalse(db.bake_sequence("walkStopStretch", dict(entry, playedFps=12), db.SCALE,
                                          self.scratch / "retimed-rate", True)["ok"])

    def test_the_blend_plan_kept_for_the_notes(self):
        # Tried against the hitch and not used (ghost legs): kept for the notes' sheet. 12 fps drawn at 10: each played frame
        # at 1.2 k drawn frames; 30 fps at 10 or 15: the drawn frames themselves.
        plan = db.sequence_blend_plan(12, 10, 10)
        self.assertEqual(len(plan), 100)
        self.assertEqual(plan[:6], [(0, 1, 0.0), (1, 2, 0.2), (2, 3, 0.4), (3, 4, 0.6), (4, 5, 0.8), (6, 7, 0.0)])
        self.assertEqual(plan[-1], (118, 119, 0.8))
        times = [i + w for i, _, w in plan]
        steps = {round(b - a, 6) for a, b in zip(times, times[1:])}
        self.assertEqual(steps, {1.2}, "every played frame 1.2 drawn frames after the one before: no hitch")
        nearest = db.sequence_source_frames(12, 10, 10)
        self.assertEqual(sorted({b - a for a, b in zip(nearest, nearest[1:])}), [1, 2], "the nearest frame skipped one in six")
        self.assertTrue(all(w == 0 for _, _, w in db.sequence_blend_plan(30, 10, 2)))
        self.assertEqual([i for i, _, _ in db.sequence_blend_plan(30, 15, 2)], [2 * k for k in range(30)])
        self.assertEqual(db.sequence_blend_plan(12, 10, 6)[-1], (70, 71, 0.8))
        # The blend: premultiplied, so a half-way pixel of an opaque and a clear frame is the opaque one's colour at half alpha.
        from PIL import Image
        a = Image.new("RGBA", (2, 1), (200, 100, 50, 255))
        b = Image.new("RGBA", (2, 1), (0, 0, 0, 0))
        self.assertEqual(db.blend(a, b, 0.5).getpixel((0, 0)), (200, 100, 50, 128))
        self.assertIs(db.blend(a, b, 0), a)

    def test_the_pulse_and_a_lane_font_are_what_the_plan_says(self):
        fonts = self.scratch / "run" / "Fonts"
        self.assertEqual(lanes.read_pulse(fonts / "LRDrawnPulse2-Regular.ttf"), [s % 2 == 0 for s in range(60)])
        pulse = {"file": "LRDrawnPulse2-Regular.ttf", "postScriptName": "LRDrawnPulse2-Regular"}
        self.assertTrue(db.check_shutter(fonts, pulse, 2)["ok"])
        self.assertFalse(db.check_shutter(fonts, pulse, 4)["ok"])
        # Lane 0 of two seconds at 10 fps: frame 19 for odd seconds values, frame 0 for even ones.
        table = lanes.read_font(fonts / "LRDrawnWalkStopStretch0-Regular.ttf")["seconds"]
        digests = self.bank["pictureDigests"]
        self.assertEqual([table[s] for s in (1, 0, 59, 58)], [digests[19], digests[0], digests[19], digests[0]])

    def test_a_font_with_a_wide_glyph_or_a_picture_off_its_glyph_is_caught(self):
        from fontTools.ttLib import TTFont
        path = self.scratch / "run" / "Fonts" / "LRDrawnWalkStopStretch0-Regular.ttf"
        self.assertTrue(lanes.check_timer_tail(path, hours=1, sampled_hours=2)["ok"])
        font = TTFont(path)
        font["hmtx"]["colon"] = (font["hmtx"]["colon"][0] * 2, 0)
        broken = self.scratch / "wide.ttf"
        font.save(broken)
        self.assertFalse(lanes.check_timer_tail(broken, hours=1, sampled_hours=2)["ok"])

    def test_a_seam_is_waived_only_for_a_sequence_assembled_from_loops(self):
        # The stand-in's first 24 frames at 30 fps: smooth steps, and a seam (frame 23 to 0) of seven of them.
        jumpy = dict(self.entry, paths=self.walk["paths"][:24])
        bank = db.bake_sequence("tiredYawn", dict(jumpy, standIn=None), db.SCALE, self.scratch / "jumpy", False)
        self.assertFalse(bank["checks"]["seam"]["ok"], bank["checks"]["seam"])
        bank = db.bake_sequence("tiredYawn", dict(jumpy, assembledFromLoops="test"), db.SCALE, self.scratch / "assembled", False)
        self.assertTrue(bank["checks"]["seam"]["ok"])
        self.assertIn("waived", bank["checks"]["seam"])

    def test_a_plan_a_frame_count_or_a_frame_rate_that_does_not_fit_is_refused(self):
        self.assertFalse(db.bake_sequence("walkStopStretch", dict(self.entry, seconds=7), db.SCALE, self.scratch / "odd", True)["ok"])
        self.assertFalse(db.bake_sequence("walkStopStretch", dict(self.entry, seconds=4), db.SCALE, self.scratch / "few", False)["ok"])
        self.assertFalse(db.bake_sequence("walkStopStretch", dict(self.entry, fps=8), db.SCALE, self.scratch / "slow", True)["ok"])

    def test_the_arms_overhead_are_the_frames_whose_ink_top_is_above_the_middle(self):
        from PIL import Image

        def frame(top: int) -> Image.Image:
            im = Image.new("RGBA", (20, 100), (0, 0, 0, 0))
            im.paste((200, 100, 50, 255), (5, top, 15, 95))
            return im
        tops = [40, 40, 38, 10, 8, 9, 39, 40]
        self.assertEqual(db.overhead_frames([frame(t) for t in tops]), [3, 5])
        self.assertIsNone(db.overhead_frames([frame(t) for t in (40, 10, 40, 10, 40)]), "two runs: no window")

    def test_sequence_names_and_aliases(self):
        self.assertEqual(db.SEQUENCES, ("walkStopStretch", "tiredYawn"))   # WidgetCore's DrawnFigureSequenceName, in order
        for given, name in (("walkStopStretch", "walkStopStretch"), ("walk-stop-stretch", "walkStopStretch"), ("A", "walkStopStretch"),
                            ("tired_yawn", "tiredYawn"), ("B", "tiredYawn"), ("wave", None)):
            self.assertEqual(db.sequence_name(given), name, given)

    def test_the_installed_sequences(self):
        table = db.load(db.WIDGET / db.TABLE)
        sequences = table.get("sequences", {})
        self.assertEqual(set(sequences), set(db.SEQUENCES))
        a, b = sequences["walkStopStretch"], sequences["tiredYawn"]
        self.assertEqual((a["fps"], a["seconds"], a["lanes"], a["frames"], a["sourceFps"]), (10, 10, 100, 100, 12))
        self.assertEqual((b["fps"], b["seconds"], b["lanes"], b["frames"], b["sourceFps"]), (10, 6, 60, 60, 12))
        self.assertEqual((a["pulseFile"], b["pulseFile"]), ("LRDrawnPulse10-Regular.ttf", "LRDrawnPulse6-Regular.ttf"))
        # Sequence A's arms overhead, frames 51 to 66 at 10 fps (5.1 s to 6.7 s; tools/widget-sim-check/timed_check.py reads it).
        self.assertEqual(a["overheadFrames"], [51, 66])
        self.assertNotIn("overheadFrames", b)
        for entry in (a, b):     # both drawn (tools/widget-bake/drawn-sequences), neither a stand-in nor cut from the loops
            self.assertNotIn("standIn", entry)
            self.assertNotIn("assembledFromLoops", entry)
        for entry in (a, b):
            self.assertEqual((entry["scale"], entry["alpha"]), (3, "dithered"))
            self.assertEqual(entry["resampling"], db.RETIMED)
            self.assertTrue(all((db.WIDGET / f).is_file() for f in entry["files"] + [entry["pulseFile"]]))
        files = db.table_files(table)
        # The shutters close the list, each once: the loops' period two, A's and B's, then any period only an age pack plays
        # (since 28 November 2026 the older man's walk's three; `table_files`), then each cycle's pulse and window shutter of
        # its period (2 December 2026; the period of 20, 30 or 60 s since 3 December). Three files while no pack or cycle
        # brings a new one.
        ages, cycles = table.get("ages", {}), table.get("cycles", {})
        packs = [ages[age][action] for age, action in db.age_clip_order((age, action) for age in ages for action in ages[age])]
        periods = [cycles[age][action] for age, action in db.age_clip_order((age, action) for age in cycles for action in cycles[age])]
        shutters = list(dict.fromkeys(["LRDrawnPulse2-Regular.ttf", a["pulseFile"], b["pulseFile"]]
                                      + [pack["pulseFile"] for pack in packs]
                                      + [f for cycle in periods for f in (cycle["pulseFile"], cycle["windowFile"])]))
        self.assertEqual(files[-len(shutters):], shutters)
        if "walk" in ages.get("old", {}):
            self.assertEqual(shutters[3], "LRDrawnPulse3-Regular.ttf")
        for cycle in periods:
            period = cycle["seconds"]
            self.assertEqual((cycle["pulseFile"], cycle["windowFile"]),
                             (f"{db.pulse_family(period)}-Regular.ttf",
                              f"{db.window_family(period // 2, period)}-Regular.ttf"))
        self.assertTrue(set(a["files"]) | set(b["files"]) <= set(files))
        self.assertEqual(len(files), len(set(files)))

    def test_the_installed_probe(self):
        # The motion test's 15 fps seated loop (23 November 2026), beside the 10 fps one: the same drawn second, twice, at 15
        # fps on 30 lanes, its own fonts, the loops' pulse of period two.
        table = db.load(db.WIDGET / db.TABLE)
        self.assertEqual(set(table.get("probes", {})), set(db.PROBES))
        probe, seated = table["probes"]["seated15"], table["loops"]["seated"]
        self.assertEqual((probe["fps"], probe["seconds"], probe["lanes"], probe["frames"], probe["sourceFps"]), (15, 2, 30, 30, 30))
        self.assertEqual((probe["probeOf"], probe["pulseFile"], probe["alpha"]), ("seated", seated["pulseFile"], "dithered"))
        self.assertEqual(probe["files"], [f"LRDrawnProbeSeated{i}-Regular.ttf" for i in range(30)])
        self.assertEqual((probe["widthPx"], probe["heightPx"], probe["originPx"]), (seated["widthPx"], seated["heightPx"], seated["originPx"]))
        self.assertEqual(probe["inputDigest"], seated["inputDigest"], "the same drawn frames")
        files = db.table_files(table)
        self.assertTrue(set(probe["files"]) <= set(files))
        for loop in table["loops"].values():
            self.assertEqual(loop["alpha"], "dithered")
            self.assertEqual(loop["resampling"], "drawn frames")


class DrawnAges(unittest.TestCase):
    """The drawn ages' clips (27 November 2026, `bake --ages`), on folders made from the stand-in walk: a one-second loop plays as
    the loops do (its second twice, 20 lanes, the pulse of period 2), a two-second clip as a sequence of 2 s and a three-second
    one of 3 s (30 lanes, LRDrawnPulse3), each in its own fonts LRDrawn<Age><Role><lane>; every check passes, a second bake is
    byte-identical, and the table's "ages" is ages[<age>][<role>] with exactly a clip's fields. Then the installed table."""

    @classmethod
    def setUpClass(cls):
        cls.scratch = Path(tempfile.mkdtemp(prefix="drawn-ages-test-"))
        db.make_standin(cls.scratch / "frames")
        walk = db.read_loops(cls.scratch / "frames")[0]["walk"]
        cls.folder = cls.scratch / "ages"
        # One, two and three seconds of the one-second stand-in walk at 30 fps, in the ages lane's layout.
        for loop, seconds in (("one", 1), ("two", 2), ("three", 3)):
            sub = cls.folder / loop
            sub.mkdir(parents=True)
            for i in range(30 * seconds):
                shutil.copyfile(walk["paths"][i % 30], sub / f"frame-{i:02d}.png")
            from PIL import Image
            with Image.open(walk["paths"][0]) as first:
                canvas = list(first.size)
            (sub / "build.json").write_text(json.dumps({"loop": loop, "frames": 30 * seconds, "fps": 30, "canvas": canvas,
                                                        "pxPerUnit": walk["pxPerUnit"], "originPx": walk["originPx"]}))
        cls.ages = {"middle.walk": {"loop": "one", "fps": 30, "seconds": 1},
                    "middle.run": {"loop": "two", "fps": 30, "seconds": 2},
                    "old.walk": {"loop": "three", "fps": 30, "seconds": 3}}
        (cls.folder / db.AGE_INPUT).write_text(json.dumps({"ages": cls.ages}))
        cls.found, cls.notes = db.read_ages(cls.folder)
        cls.out = cls.scratch / "run"
        cls.clips = {key: db.bake_age(*key.split("."), cls.found[key], db.SCALE, cls.out, False) for key in cls.found}
        cls.walk_bank = db.bake_loop("walk", walk, db.SCALE, cls.scratch / "walk-run", True)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.scratch, ignore_errors=True)

    def test_the_names_the_order_and_the_families(self):
        # The ages are FigureAgeLevel's raw values; the actions are open names (Roger, 28 November 2026: packs to combine).
        self.assertEqual(db.AGES, ("child", "middle", "old"))
        self.assertEqual([db.age_family(a, r) for a, r in (("child", "run"), ("middle", "walk"), ("old", "seat"))],
                         ["LRDrawnChildRun", "LRDrawnMiddleWalk", "LRDrawnOldSeat"])
        self.assertEqual(db.age_clip_order([("old", "walk"), ("middle", "walk"), ("child", "run"), ("middle", "run"),
                                            ("old", "tell")]),
                         [("child", "run"), ("middle", "run"), ("middle", "walk"), ("old", "tell"), ("old", "walk")])
        for good in ("walk", "tell", "sitDown2"):
            self.assertTrue(db.ACTION_FORM.fullmatch(good), good)
            self.assertTrue(db.age_family("old", good).isalnum())
        for bad in ("Walk", "2walk", "walk-fast", "walk.fast", ""):
            self.assertIsNone(db.ACTION_FORM.fullmatch(bad), bad)
        others = {db.family(n) for n in db.LOOPS + db.SEQUENCES} | {p["family"] for p in db.PROBES.values()} | {db.PULSE_PREFIX}
        self.assertFalse({db.age_family(*key.split(".")) for key in self.ages} & others)
        self.assertEqual(self.notes, [])

    def test_an_action_never_heard_of_bakes_with_no_code_change(self):
        # "old.tell" tomorrow: one entry in the manifest, nothing else.
        folder = self.scratch / "new-action"
        shutil.copytree(self.folder, folder)
        (folder / db.AGE_INPUT).write_text(json.dumps({"ages": {"old.tell": {"loop": "one", "fps": 30, "seconds": 1},
                                                                "child.skipRope": {"loop": "two", "fps": 30, "seconds": 2}}}))
        args = type("Args", (), {"frames": str(self.scratch / "frames"), "out": str(self.scratch / "new-action-run"),
                                 "scale": db.SCALE, "fonts_only": True, "sequences": [], "rename": [], "ages": str(folder)})
        self.assertEqual(db.cmd_bake(args), 0)
        table = json.loads((self.scratch / "new-action-run" / db.TABLE).read_text())
        self.assertEqual({a: sorted(r) for a, r in table["ages"].items()}, {"child": ["skipRope"], "old": ["tell"]})
        self.assertEqual(table["ages"]["old"]["tell"]["files"][0], "LRDrawnOldTell0-Regular.ttf")
        self.assertEqual(table["ages"]["child"]["skipRope"]["files"][-1], "LRDrawnChildSkipRope19-Regular.ttf")
        files = db.table_files(table)
        self.assertTrue(all((self.scratch / "new-action-run" / "Fonts" / f).is_file() for f in files))
        self.assertLess(files.index("LRDrawnChildSkipRope0-Regular.ttf"), files.index("LRDrawnOldTell0-Regular.ttf"))
        # An age FigureAgeLevel does not have is left out with a note; an action of another form is refused.
        (folder / db.AGE_INPUT).write_text(json.dumps({"ages": {"teen.walk": {"loop": "one", "fps": 30, "seconds": 1}}}))
        found, notes = db.read_ages(folder)
        self.assertEqual(found, {})
        self.assertIn("'teen.walk' left out", notes[0])
        (folder / db.AGE_INPUT).write_text(json.dumps({"ages": {"old.walk-fast": {"loop": "one", "fps": 30, "seconds": 1}}}))
        with self.assertRaises(SystemExit):
            db.read_ages(folder)

    def test_each_length_bakes_with_every_check(self):
        for key, (lanes_, seconds, pulse) in {"middle.walk": (20, 2, 2), "middle.run": (20, 2, 2), "old.walk": (30, 3, 3)}.items():
            clip = self.clips[key]
            self.assertTrue(clip["ok"], (key, {k: v for k, v in clip["checks"].items() if not v["ok"]}))
            self.assertEqual(set(clip["checks"]), {"frames", "ground", "seam", "border", "transparency", "dither", "fonts", "pulse",
                                                   "lanes", "budget"}, key)
            self.assertEqual((clip["fps"], clip["seconds"], clip["lanes"], clip["frames"], clip["sourceFps"]),
                             (10, seconds, lanes_, lanes_, 30), key)
            # Every third drawn frame (a one-second loop's list is its second twice, so 0, 3, ..., 57 of the 60).
            self.assertEqual(clip["sourceFrames"], [3 * k for k in range(lanes_)], key)
            family = db.age_family(*key.split("."))
            self.assertEqual(clip["files"], [f"{family}{i}-Regular.ttf" for i in range(lanes_)], key)
            self.assertEqual(clip["pulseFile"], f"LRDrawnPulse{pulse}-Regular.ttf", key)
            self.assertEqual((clip["alpha"], clip["scale"], clip["pxPerUnit"]), ("dithered", 3, self.walk_bank["pxPerUnit"]), key)
            late = clip["checks"]["lanes"]["late"]
            self.assertEqual((late["msWithNoLane"], late["msWithWrongFrame"]), (0, 0), key)
        # The one-second loop is the loops' bake of the same frames, in its own fonts.
        self.assertEqual(self.clips["middle.walk"]["framesDigest"], self.walk_bank["framesDigest"])
        self.assertEqual(self.clips["middle.walk"]["originPx"], self.walk_bank["originPx"])
        self.assertTrue(db.check_shutter(self.out / "Fonts", {"file": "LRDrawnPulse3-Regular.ttf",
                                                              "postScriptName": "LRDrawnPulse3-Regular"}, 3)["ok"])
        self.assertEqual(lanes.read_pulse(self.out / "Fonts" / "LRDrawnPulse3-Regular.ttf"), [s % 3 == 0 for s in range(60)])

    def test_the_first_frame_of_each_length(self):
        # A cold start's first frame (27 November 2026, `DrawnFigureStartFrame`; `InstalledFirstFrames` below for the installed
        # table) holds for a pack of every length, the 3 s one (30 lanes, "00" is 0 mod 3) included: "0:00" in lane k's font
        # draws frame k, the picture lane k + 1 draws for L - 1, with binary alpha.
        import numpy as np
        from fontTools.ttLib import TTFont
        for key, clip in self.clips.items():
            seconds, count = clip["seconds"], clip["lanes"]
            paths = [self.out / "Fonts" / f for f in clip["files"]]
            read = [lanes.read_font(path)["seconds"] for path in paths]
            for k, path in enumerate(paths):
                glyphs = InstalledFirstFrames.shaped(TTFont(path), "0:00")
                self.assertEqual(glyphs[:2], ["zero", "colon"], f"{key} lane {k}")
                self.assertEqual(glyphs[2], lanes.seconds_ligatures(TTFont(path))[0], f"{key} lane {k}")
                self.assertIsNotNone(read[k][0], f"{key} lane {k}: '00' draws nothing")
                self.assertEqual(read[k][0], read[(k + 1) % count][seconds - 1], f"{key} lane {k}")
                for picture in lanes.read_pictures(path).values():
                    self.assertTrue(np.isin(picture[..., 3], (0, 255)).all(), f"{path.name}: alpha not binary")

    def test_the_caps(self):
        # Each clip's cap grows with the pictures it stores, as the sequences' always has: 1.5 MB per 30 (two a lane).
        self.assertEqual(db.FONT_BYTES_CAP, 1_500_000)
        # Two pictures a lane (once where the lane's two frames are alike): at most 2.0 MB for 20 lanes, 3.0 MB for 30.
        for key, most in (("middle.walk", 2_000_000), ("old.walk", 3_000_000)):
            budget = self.clips[key]["checks"]["budget"]
            cap = db.FONT_BYTES_CAP * budget["picturesStored"] // db.FRAMES
            self.assertEqual(budget["fontBytesCap"], cap, key)
            self.assertLessEqual(cap, most, key)
            self.assertLessEqual(budget["picturesStored"], 2 * self.clips[key]["lanes"], key)
            self.assertFalse(db.check_sequence_budget(dict(self.clips[key], fontBytes=cap + 1))["ok"], key)
        # Raised on purpose to 25 MB on 27 November 2026 (the whole set of ages; drawn-ages/NOTES.md).
        self.assertEqual(db.TOTAL_FONT_BYTES_CAP, 25_000_000)
        table = {"ages": db.ages_table(list(self.clips.values()))}
        total = db.check_total(self.out, table)
        self.assertTrue(total["ok"])
        self.assertEqual(total["fonts"], 20 + 20 + 30 + 2)

    def test_the_table_shape_and_the_file_order(self):
        table = db.ages_table(list(self.clips.values()))
        self.assertEqual({a: sorted(r) for a, r in table.items()}, {"middle": ["run", "walk"], "old": ["walk"]})
        loop_entry = db.sequence_table_entry(self.walk_bank)
        for key, clip in self.clips.items():
            age, role = key.split(".")
            self.assertEqual(set(table[age][role]), set(loop_entry) - {"standIn"}, key)   # the stand-in walk says it is one
            self.assertEqual(table[age][role]["seconds"], 3 if key == "old.walk" else 2)
        files = db.table_files({"loops": {"walk": loop_entry}, "ages": table})
        # The loops' lanes, then the ages' (the ages in AGES order, each age's actions sorted: middle.run, middle.walk,
        # old.walk), then each pulse once.
        self.assertEqual(files[:20], loop_entry["files"])
        self.assertEqual(files[20:90], table["middle"]["run"]["files"] + table["middle"]["walk"]["files"] + table["old"]["walk"]["files"])
        self.assertEqual(files[90:], ["LRDrawnPulse2-Regular.ttf", "LRDrawnPulse3-Regular.ttf"])

    def test_a_second_bake_is_byte_identical(self):
        again = self.scratch / "again"
        for key in self.found:
            db.bake_age(*key.split("."), self.found[key], db.SCALE, again, True)
        for name in sorted(p.name for p in (self.out / "Fonts").glob("*.ttf")):
            self.assertEqual((self.out / "Fonts" / name).read_bytes(), (again / "Fonts" / name).read_bytes(), name)

    def test_the_bake_without_ages_writes_no_ages_and_the_same_note(self):
        args = type("Args", (), {"frames": str(self.scratch / "frames"), "out": str(self.scratch / "plain"), "scale": db.SCALE,
                                 "fonts_only": True, "sequences": [], "rename": [], "ages": None})
        self.assertEqual(db.cmd_bake(args), 0)
        plain = json.loads((self.scratch / "plain" / db.TABLE).read_text())
        self.assertNotIn("ages", plain)
        self.assertNotIn("ages[", plain["note"])
        args.ages, args.out = str(self.folder), str(self.scratch / "with-ages")
        self.assertEqual(db.cmd_bake(args), 0)
        with_ages = json.loads((self.scratch / "with-ages" / db.TABLE).read_text())
        self.assertEqual(json.dumps(with_ages["loops"]), json.dumps(plain["loops"]), "the loops untouched by --ages")
        self.assertEqual(json.dumps(with_ages.get("probes")), json.dumps(plain.get("probes")))
        self.assertEqual(set(with_ages["ages"]), {"middle", "old"})

    def test_bad_inputs_are_refused(self):
        bad = self.scratch / "bad"
        shutil.copytree(self.folder, bad)
        (bad / db.AGE_INPUT).write_text(json.dumps({"ages": {"middle.walk": {"loop": "../one", "fps": 30, "seconds": 1}}}))
        with self.assertRaises(SystemExit):
            db.read_ages(bad)
        (bad / db.AGE_INPUT).write_text(json.dumps({"ages": {"middle.walk": {"loop": "two", "fps": 30, "seconds": 1}}}))
        found, notes = db.read_ages(bad)
        self.assertEqual(notes, [])
        clip = db.bake_age("middle", "walk", found["middle.walk"], db.SCALE, self.scratch / "bad-run", True)
        self.assertFalse(clip["ok"], "60 frames are not a one-second loop")
        # A frame count that build.json does not give: refused.
        (bad / "one" / "frame-29.png").unlink()
        (bad / db.AGE_INPUT).write_text(json.dumps({"ages": {"middle.walk": {"loop": "one", "fps": 30, "seconds": 1}}}))
        found, _ = db.read_ages(bad)
        self.assertFalse(db.bake_age("middle", "walk", found["middle.walk"], db.SCALE, self.scratch / "bad-run2", True)["ok"])
        # An originPx in ages.json replaces build.json's.
        (bad / db.AGE_INPUT).write_text(json.dumps({"ages": {"middle.run": {"loop": "two", "fps": 30, "seconds": 2,
                                                                            "originPx": [1.0, 2.0]}}}))
        found, _ = db.read_ages(bad)
        self.assertEqual(found["middle.run"]["originPx"], [1.0, 2.0])

    def test_the_installed_ages(self):
        table = db.load(db.WIDGET / db.TABLE)
        ages = table.get("ages", {})
        if not ages:
            self.skipTest("no ages installed")
        # Whatever packs the manifest lists (tools/widget-bake/drawn-ages/ages.json), and only those.
        manifest = db.load(db.AGE_FRAMES / db.AGE_INPUT)["ages"]
        self.assertEqual({db.age_key(a, r) for a, roles in ages.items() for r in roles}, set(manifest))
        self.assertTrue(set(ages) <= set(db.AGES))
        self.assertTrue(all(db.ACTION_FORM.fullmatch(r) for roles in ages.values() for r in roles))
        keep = set(table["loops"]["walk"])
        scale = table["loops"]["walk"]["pxPerUnit"]
        for age, roles in ages.items():
            for role, clip in roles.items():
                self.assertEqual(set(clip), keep, (age, role))
                self.assertEqual((clip["fps"], clip["scale"], clip["alpha"], clip["pxPerUnit"]), (10, 3, "dithered", scale))
                drawn = manifest[db.age_key(age, role)]["seconds"]
                self.assertEqual(clip["seconds"], db.LOOP_SECONDS if drawn == 1 else drawn)
                self.assertEqual(clip["lanes"], 10 * clip["seconds"])
                self.assertEqual(clip["pulseFile"], f"LRDrawnPulse{clip['seconds']}-Regular.ttf")
                self.assertEqual(clip["files"], [f"{db.age_family(age, role)}{i}-Regular.ttf" for i in range(clip["lanes"])])
                self.assertTrue(all((db.WIDGET / f).is_file() for f in clip["files"] + [clip["pulseFile"]]))
                self.assertNotIn("standIn", clip)
        files = db.table_files(table)
        self.assertEqual(len(files), len(set(files)))
        self.assertEqual(sum((db.WIDGET / f).stat().st_size for f in files) <= db.TOTAL_FONT_BYTES_CAP, True)


def cycle_fonts(plan: dict):
    """A cycle's chain fonts as read_font returns them (each value's picture key), the pictures' keys by code, the plan with
    its score in codes (indices into those keys), and the pulse and the window shutter of its period."""
    digests = sorted({str(c) for c in plan["score"]})
    fonts = [{"seconds": [None if v is None else str(v) for v in values], "postScriptName": f"C{n}-Regular"}
             for n, values in enumerate(plan["fonts"])]
    period = plan.get("seconds", lanes.CYCLE_SECONDS)
    pulse = [lanes.window_seconds(s, 1, period) for s in range(60)]
    window = [lanes.window_seconds(s, lanes.window_square(period), period) for s in range(60)]
    return fonts, digests, dict(plan, score=[digests.index(str(c)) for c in plan["score"]]), pulse, window


def test_minute(yawn: int = 20, seconds: int = 60) -> list:
    """The test cycle's shape: `yawn` frames of a ten-picture action from second 0, then one picture held to the period's end
    (`seconds`, a minute by default)."""
    return [f"y{k % 10}" for k in range(yawn)] + ["P"] * (10 * seconds - yawn)


class CyclePlans(unittest.TestCase):
    """Cycles (2 December 2026, lanes.py): a period of 20, 30 or 60 s that rests and acts, its holds on hold lanes (one
    picture, a window of every period between two window shutters) and every other frame on relay lanes of the period whose
    pictures share chain fonts, lanes with the same two pictures on one place. The relay invariant over the whole period, the
    holds' edges included: two lanes on the picture due at every millisecond on time; with every timer change up to a frame
    late or 5 ms early, never a blank and never a picture but the one due or the one before; and each way the plan could be
    wrong is caught."""

    def test_the_test_cycles_lanes(self):
        plan = lanes.cycle_plan(test_minute(), 10)
        self.assertEqual(plan["holdRuns"], [(20, 600)])
        # The relay lanes: the frames of the action and the two round the hold (20 into it, 0 out of it across the wrap).
        self.assertEqual([r["frame"] for r in plan["relays"]], list(range(21)))
        self.assertEqual((len(plan["relays"]), len(plan["holds"]), plan["lanes"]), (21, 5, 26))
        # Two layers over the hold: A over [20, 599), B over [21, 600), each cut where a window would pass 29 s, B's cuts half a
        # piece from A's.
        windows = [(h["opens"], h["closes"]) for h in plan["holds"]]
        self.assertEqual(windows, [(20, 310), (310, 599), (21, 166), (166, 455), (455, 600)])
        cuts_a, cuts_b = {310}, {166, 455}
        self.assertGreaterEqual(min(abs(a - b) for a in cuts_a for b in cuts_b), 100)
        shortest, longest = lanes.hold_window_frames(10)
        self.assertEqual((shortest, longest), (10, 290))
        self.assertTrue(all(shortest <= c - o <= longest for o, c in windows))
        # One chain font: value 0 the frame before the first lane (the hold), lanes 0 to 10 on 2f + 1 (2f + 2 their own frame
        # again); lanes 11 to 19 play the ten pictures again, so they take lanes 1 to 9's places (the action played twice is
        # stored once); lane 20, out of the action into the hold, after a gap (its frame before, y9, at 23: 22 is y0's).
        values = plan["fonts"][0]
        self.assertEqual(len(plan["fonts"]), 1)
        self.assertEqual(values[:5], ["P", "y0", "y0", "y1", "y1"])
        self.assertEqual(values[19:26], ["y9", "y9", "y0", "y0", "y9", "P", "P"])
        self.assertTrue(all(v is None for v in values[26:]))
        self.assertEqual([r["value"] for r in plan["relays"]], [2 * f + 1 for f in range(11)] + [2 * f + 1 for f in range(1, 10)] + [24])
        for relay in plan["relays"]:
            self.assertEqual(values[relay["value"] - 1], plan["score"][relay["frame"] - 1])
            self.assertEqual(values[relay["value"]], plan["score"][relay["frame"]])
            self.assertEqual(values[relay["value"] + 1], plan["score"][relay["frame"]], "a second after its window: its own frame")
        # Every hold lane draws the hold's picture, the own frame of the relay lane at its first frame.
        self.assertTrue(all(values[h["value"]] == "P" for h in plan["holds"]))

    def test_the_minute_plays_on_time_late_and_early(self):
        fonts, digests, plan, pulse, window = cycle_fonts(lanes.cycle_plan(test_minute(), 10))
        result = lanes.simulate_cycle(plan, fonts, digests, pulse, window)
        self.assertTrue(result["ok"], {k: v for k, v in result.items() if k != "late"})
        self.assertEqual((result["msWithWrongFrame"], result["msWithNoLane"], result["lanesDrawing"]), (0, 0, [2, 2]))
        self.assertEqual(result["picturesSeen"], 11)
        self.assertEqual(result["timers"], 21 * 3 + 5 * 2)
        self.assertGreater(result["atHoldEdges"]["ms"], 0)
        self.assertEqual(result["atHoldEdges"]["wrongOrNotTwoLanes"], 0)
        late = result["late"]
        self.assertEqual((late["msWithNoLane"], late["msWithWrongFrame"]), (0, 0))
        self.assertEqual(late["msPerRun"], 62_000)
        self.assertLessEqual(late["lanesDrawing"][1], 3)
        self.assertEqual((late["early"]["msWithNoLane"], late["early"]["msWithWrongFrame"]), (0, 0))
        self.assertGreater(late["beyondBound"]["msWithNoLaneOrWrongFrame"], 0, "one and a half frames late fails: the bound is real")

    def test_each_way_the_plan_could_be_wrong_is_caught(self):
        fonts, digests, plan, pulse, window = cycle_fonts(lanes.cycle_plan(test_minute(), 10))

        def played(**change):
            return lanes.simulate_cycle(dict(copy.deepcopy(plan), **change), fonts, digests, pulse, window, seeds=1)
        # A hold lane missing: one lane over part of the hold on time, and a blank when the other is late.
        result = played(holds=plan["holds"][:1] + plan["holds"][2:])
        self.assertFalse(result["ok"])
        self.assertEqual(result["lanesDrawing"], [1, 2])
        # Both layers cut at the same frame: on time two lanes still, but an opening shutter late leaves none.
        same = [h for h in plan["holds"] if h["opens"] in (20, 310)] + [dict(plan["holds"][2], closes=310), dict(plan["holds"][2], opens=310, closes=600)]
        result = played(holds=same)
        self.assertEqual((result["msWithNoLane"], result["lanesDrawing"]), (0, [2, 2]))
        self.assertGreater(result["late"]["msWithNoLane"], 0)
        self.assertFalse(result["ok"])
        # The relay lane into the hold missing: its first frame on one lane.
        self.assertFalse(played(relays=[r for r in plan["relays"] if r["frame"] != 20])["ok"])
        # The hold lanes shuttered by the pulse instead of the window: shut nearly all minute.
        result = lanes.simulate_cycle(plan, fonts, digests, pulse, pulse, seeds=1)
        self.assertGreater(result["msWithNoLane"], 50_000)
        # A relay lane reading the wrong values: another picture.
        relays = copy.deepcopy(plan["relays"])
        relays[5]["value"] += 2
        self.assertGreater(played(relays=relays)["msWithWrongFrame"], 0)
        # A hold lane longer than the window shutter allows (31 s): its squares meet on less than its window.
        holds = copy.deepcopy(plan["holds"])
        holds[0]["closes"] = holds[0]["opens"] + 310
        holds[1]["opens"] = holds[0]["closes"]
        self.assertFalse(played(holds=holds)["ok"])

    def test_holds_their_layers_and_the_plans_refused(self):
        # A run across the minute's end is one hold; a run shorter than 1.1 s at 10 fps is relayed.
        codes = ["P"] * 5 + ["a", "b"] * 5 + ["P"] * 585
        self.assertEqual(lanes.cycle_holds(codes, 10), [(15, 605)])
        self.assertEqual(lanes.cycle_holds(["a", "b"] * 15 + ["c"] * 10 + ["P"] * 560, 10), [(40, 600)])
        self.assertEqual(lanes.hold_min_frames(10), 11)
        # One piece a layer up to 29 s; two (layer B three) to 58 s; three (B four) beyond.
        self.assertEqual(lanes.hold_windows(0, 200, 10), ([(0, 199)], [(1, 200)]))
        a, b = lanes.hold_windows(0, 400, 10)
        self.assertEqual((len(a), len(b)), (2, 3))
        a, b = lanes.hold_windows(10, 599 + 10, 10)
        self.assertEqual((len(a), len(b)), (3, 4))
        for layer in (a, b):
            self.assertTrue(all(layer[i][1] == layer[i + 1][0] for i in range(len(layer) - 1)), "a layer is unbroken")
        self.assertFalse({o for o, _ in a[1:]} & {o for o, _ in b[1:]})
        with self.assertRaises(ValueError):
            lanes.cycle_plan(["P"] * 600, 10)                                  # nothing changes
        with self.assertRaises(ValueError):
            lanes.cycle_plan(test_minute()[:599], 10)                          # not a minute
        with self.assertRaises(ValueError):
            lanes.cycle_plan([f"f{k % 7}" for k in range(120)] + ["P"] * 480, 10)   # 121 relay lanes
        # 29 places a font: a longer action of 40 pictures takes a second font, which starts with the frame before its first lane.
        plan = lanes.cycle_plan([f"f{k}" for k in range(40)] + ["P"] * 560, 10)
        self.assertEqual(len(plan["fonts"]), 2)
        self.assertEqual(lanes.chain_lanes(), lanes.CHAIN_LANES)
        self.assertEqual(len([r for r in plan["relays"] if r["font"] == 0]), lanes.CHAIN_LANES)
        second = [r for r in plan["relays"] if r["font"] == 1]
        self.assertEqual(second[0]["value"], 1)
        self.assertEqual(plan["fonts"][1][0], plan["score"][second[0]["frame"] - 1])
        # The same action of seven pictures six times over: 41 relay lanes, but 9 places in one font.
        plan = lanes.cycle_plan([f"f{k % 7}" for k in range(40)] + ["P"] * 560, 10)
        self.assertEqual((len(plan["relays"]), len({(r["font"], r["value"]) for r in plan["relays"]}), len(plan["fonts"])), (41, 9, 1))

    def test_the_shutters(self):
        self.assertEqual([lanes.window_seconds(s) for s in (0, 29, 30, 59)], [True, True, False, False])
        self.assertEqual([lanes.window_seconds(s, 1) for s in range(60)], [lanes.pulse_seconds(s, 60) for s in range(60)])
        # Of a period: the pulse a square for 0 mod P, the window shutter for s mod P below P/2.
        self.assertEqual([lanes.window_seconds(s, 1, 30) for s in range(60)], [lanes.pulse_seconds(s, 30) for s in range(60)])
        self.assertEqual([lanes.window_seconds(s, 15, 30) for s in (0, 14, 15, 29, 30, 44, 45, 59)],
                         [True, True, False, False, True, True, False, False])
        self.assertEqual([lanes.window_square(p) for p in lanes.CYCLE_PERIODS], [10, 15, 30])
        self.assertEqual([lanes.chain_lanes(p) for p in lanes.CYCLE_PERIODS], [9, 14, 29])
        self.assertEqual([lanes.hold_window_frames(10, p) for p in lanes.CYCLE_PERIODS], [(10, 90), (10, 140), (10, 290)])
        dates = lanes.cycle_dates(lanes.cycle_plan(test_minute(), 10))
        step = lanes.TICK // 10
        self.assertEqual(dates[0], {"kind": "relay", "font": 0, "picture": -lanes.TICK, "opens": -step, "closes": step - lanes.TICK,
                                    "square": 1})
        self.assertEqual(dates[-1], {"kind": "hold", "font": 0, "value": 24, "opens": 455 * step,
                                     "closes": 600 * step - lanes.WINDOW_SECONDS * lanes.TICK, "square": lanes.WINDOW_SECONDS})
        half = lanes.cycle_dates(lanes.cycle_plan(test_minute(seconds=30), 10, seconds=30))
        self.assertEqual(half[-1], {"kind": "hold", "font": 0, "value": 24, "opens": 230 * step, "closes": 300 * step - 15 * lanes.TICK,
                                    "square": 15})

    def test_half_a_minute(self):
        # The same action over half a minute: its lanes open twice a minute, so the chain font's 30 values repeat, and the hold's
        # windows are at most 14 s (the window shutter's square is 15 s).
        plan = lanes.cycle_plan(test_minute(seconds=30), 10, seconds=30)
        self.assertEqual((plan["seconds"], plan["frames"], plan["holdRuns"]), (30, 300, [(20, 300)]))
        self.assertEqual([(h["opens"], h["closes"]) for h in plan["holds"]], [(20, 160), (160, 299), (21, 91), (91, 230), (230, 300)])
        self.assertEqual(plan["fonts"][0][:30], plan["fonts"][0][30:])
        self.assertEqual([r["value"] for r in plan["relays"]], [r["value"] for r in lanes.cycle_plan(test_minute(), 10)["relays"]])
        fonts, digests, played, pulse, window = cycle_fonts(plan)
        self.assertEqual((pulse.count(True), window.count(True)), (2, 30))
        result = lanes.simulate_cycle(played, fonts, digests, pulse, window)
        self.assertTrue(result["ok"], {k: v for k, v in result.items() if k != "late"})
        self.assertEqual((result["msWithWrongFrame"], result["msWithNoLane"], result["lanesDrawing"]), (0, 0, [2, 2]))
        late = result["late"]
        self.assertEqual((late["msWithNoLane"], late["msWithWrongFrame"]), (0, 0))
        self.assertEqual((late["early"]["msWithNoLane"], late["early"]["msWithWrongFrame"]), (0, 0))
        self.assertGreater(late["beyondBound"]["msWithNoLaneOrWrongFrame"], 0)
        # A font that does not repeat every half minute: the lanes' second opening a minute shows another picture.
        drifting = copy.deepcopy(fonts)
        drifting[0]["seconds"][33] = drifting[0]["seconds"][5]
        self.assertGreater(lanes.simulate_cycle(played, drifting, digests, pulse, window, seeds=1)["msWithWrongFrame"], 0)
        # The minute's shutters on half a minute's lanes: every lane shut half the minute.
        minute_pulse = [lanes.window_seconds(s, 1) for s in range(60)]
        minute_window = [lanes.window_seconds(s) for s in range(60)]
        self.assertGreater(lanes.simulate_cycle(played, fonts, digests, minute_pulse, minute_window, seeds=1)["msWithNoLane"], 20_000)
        # Only the periods: a cycle of 45 s, or 30 s of frames called a minute, is refused.
        with self.assertRaises(ValueError):
            lanes.cycle_plan(test_minute(seconds=45), 10, seconds=45)
        with self.assertRaises(ValueError):
            lanes.cycle_plan(test_minute(seconds=30), 10)

    def test_a_move_played_twice_is_stored_once(self):
        # Ten pictures, a rest, the same ten pictures again, the rest to the minute's end: the second play takes the first's
        # places, so the fonts are the very fonts of one play.
        action = [f"a{k}" for k in range(10)]
        once = lanes.cycle_plan(action + ["P"] * 590, 10)
        twice = lanes.cycle_plan(action + ["P"] * 90 + action + ["P"] * 490, 10)
        self.assertEqual(twice["fonts"], once["fonts"])
        self.assertEqual(len(twice["relays"]), 2 * len(once["relays"]))
        first = {r["frame"]: (r["font"], r["value"]) for r in twice["relays"]}
        self.assertTrue(all(first[f + 100] == first[f] for f in range(11)))
        fonts, digests, played, pulse, window = cycle_fonts(twice)
        self.assertTrue(lanes.simulate_cycle(played, fonts, digests, pulse, window, seeds=1)["ok"])


class DrawnCycles(unittest.TestCase):
    """A cycle's bake (2 December 2026, `bake_cycle`) on the stand-in walk, over a period of 20 s: three seconds of its frames
    from second 0 (ten frames three times), then its first frame held to the period's end, so the hold runs across the period's
    wrap into frame 0, and 30 relay lanes take 10 places (the walk played three times is stored once) in two chain fonts of 9
    places at most. Every check passes, a second bake is byte-identical, the table's entry is the plan of its own score, a cold
    start's first frame is what the lanes draw at every frame, and bad recipes are refused."""

    @classmethod
    def setUpClass(cls):
        cls.scratch = Path(tempfile.mkdtemp(prefix="drawn-cycle-test-"))
        db.make_standin(cls.scratch / "frames")
        cls.folder = cls.scratch / "cycles"
        cls.folder.mkdir()
        cls.recipe = {"cycles": {"child.idleWalk": {"fps": 10, "seconds": 20, "steps": [
            {"loop": "walk", "frames": list(range(0, 30, 3)), "times": 3}, {"loop": "walk", "hold": 0, "seconds": 17}]}}}
        (cls.folder / db.CYCLE_INPUT).write_text(json.dumps(cls.recipe))
        cls.found, cls.notes = db.read_cycles(cls.folder, cls.scratch / "frames", cls.scratch / "no-ages")
        cls.out = cls.scratch / "run"
        cls.cycle = db.bake_cycle("child", "idleWalk", cls.found["child.idleWalk"], db.SCALE, cls.out, False)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.scratch, ignore_errors=True)

    def test_it_bakes_with_every_check(self):
        cycle = self.cycle
        self.assertTrue(cycle["ok"], {k: v for k, v in cycle.get("checks", {}).items() if not v["ok"]})
        self.assertEqual(set(cycle["checks"]), {"frames", "ground", "border", "transparency", "dither", "fonts", "pulse", "window",
                                                "lanes", "budget"})
        self.assertEqual((cycle["fps"], cycle["seconds"], cycle["frames"]), (10, 20, 200))
        self.assertEqual(cycle["holdRuns"], [(30, 201)])
        self.assertEqual((cycle["relayLanes"], cycle["holdLanes"], len(cycle["fonts"])), (30, 5, 2))
        self.assertEqual(len({(r["font"], r["value"]) for r in cycle["relays"]}), 10)
        self.assertEqual(cycle["files"], ["LRDrawnCycleChildIdleWalk0-Regular.ttf", "LRDrawnCycleChildIdleWalk1-Regular.ttf"])
        self.assertEqual((cycle["pulseFile"], cycle["windowFile"]), ("LRDrawnPulse20-Regular.ttf", "LRDrawnWindow10Of20-Regular.ttf"))
        self.assertEqual(cycle["pictures"], 5)        # the stand-in's frames i and 15 - i are one picture
        self.assertEqual(cycle["checks"]["lanes"]["lanesDrawing"], [2, 2])
        window = {"file": cycle["windowFile"], "postScriptName": cycle["windowFont"]}
        self.assertTrue(db.check_window(self.out / "Fonts", window, 10, 20)["ok"])
        self.assertFalse(db.check_window(self.out / "Fonts", window, 10)["ok"], "a window of 10 s every minute is another font")
        self.assertEqual(lanes.read_pulse(self.out / "Fonts" / cycle["windowFile"]), [s % 20 < 10 for s in range(60)])
        self.assertEqual(lanes.read_pulse(self.out / "Fonts" / cycle["pulseFile"]), [s % 20 == 0 for s in range(60)])
        self.assertEqual([db.window_family(30), db.window_family(15, 30), db.window_family(10, 20)],
                         ["LRDrawnWindow30", "LRDrawnWindow15Of30", "LRDrawnWindow10Of20"])
        # A chain font stores each of its pictures once (the first font all five, the second, one place, its frame before and
        # its own): the cap per picture stored is the loops'.
        budget = cycle["checks"]["budget"]
        self.assertEqual(cycle["glyphsPerFont"], [len({v for v in values if v is not None}) for values in cycle["values"]])
        self.assertEqual(cycle["glyphsPerFont"], [5, 2])
        self.assertEqual(budget["picturesStored"], sum(cycle["glyphsPerFont"]))

    def test_the_tables_entry_is_the_plan_of_its_score(self):
        entry = db.cycle_table_entry(self.cycle)
        score = [code for count, code in entry["score"] for _ in range(count)]
        self.assertEqual(len(score), 200)
        plan = lanes.cycle_plan(score, 10, seconds=20)
        self.assertEqual((entry["relays"], entry["holds"], entry["values"]), (plan["relays"], plan["holds"], plan["fonts"]))
        self.assertEqual(entry["lanes"], len(entry["relays"]) + len(entry["holds"]))
        self.assertEqual((entry["seconds"], entry["windowSeconds"]), (20, 10))
        self.assertNotIn("moves", entry)
        self.assertNotIn("pictureDigests", entry)
        table = {"cycles": db.cycles_table([self.cycle])}
        self.assertEqual(db.table_files(table), entry["files"] + [entry["pulseFile"], entry["windowFile"]])

    def test_a_second_bake_is_byte_identical(self):
        again = self.scratch / "again"
        db.bake_cycle("child", "idleWalk", self.found["child.idleWalk"], db.SCALE, again, True)
        for name in sorted(p.name for p in (self.out / "Fonts").glob("*.ttf")):
            self.assertEqual((self.out / "Fonts" / name).read_bytes(), (again / "Fonts" / name).read_bytes(), name)

    def test_the_first_frame_of_every_frame(self):
        check_first_frames(self, db.cycle_table_entry(self.cycle), self.out / "Fonts")

    def test_bad_recipes_are_refused(self):
        bad = self.scratch / "bad"
        bad.mkdir(exist_ok=True)
        for steps in ([{"loop": "nowhere", "frames": [0]}], [{"loop": "walk", "frames": [30]}]):
            (bad / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"child.idleWalk": {"steps": steps}}}))
            with self.assertRaises(SystemExit):
                db.read_cycles(bad, self.scratch / "frames", self.scratch / "no-ages")
        (bad / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"child.idle-walk": {"steps": []}}}))
        with self.assertRaises(SystemExit):
            db.read_cycles(bad, self.scratch / "frames", self.scratch / "no-ages")
        (bad / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"teen.idleWalk": {"steps": []}}}))
        found, notes = db.read_cycles(bad, self.scratch / "frames", self.scratch / "no-ages")
        self.assertEqual(found, {})
        self.assertIn("'teen.idleWalk' left out", notes[0])
        # Steps that do not fill the period, nothing that changes, or a period not of 20, 30 or 60 s: not baked.
        short = dict(self.found["child.idleWalk"], frames=self.found["child.idleWalk"]["frames"][:199])
        self.assertFalse(db.bake_cycle("child", "idleWalk", short, db.SCALE, self.scratch / "short", True)["ok"])
        still = dict(self.found["child.idleWalk"], frames=[("loop:walk", 0)] * 200)
        self.assertFalse(db.bake_cycle("child", "idleWalk", still, db.SCALE, self.scratch / "still", True)["ok"])
        odd = dict(self.found["child.idleWalk"], seconds=40, frames=self.found["child.idleWalk"]["frames"] * 2)
        self.assertFalse(db.bake_cycle("child", "idleWalk", odd, db.SCALE, self.scratch / "odd", True)["ok"])

    def test_the_installed_cycles(self):
        table = db.load(db.WIDGET / db.TABLE)
        cycles = table.get("cycles", {})
        if not cycles:
            self.skipTest("no cycles installed")
        # Whatever cycles the recipe lists (tools/widget-bake/drawn-cycles/cycles.json), and only those; never a pack's name.
        recipe = db.load(db.CYCLE_FRAMES / db.CYCLE_INPUT)["cycles"]
        self.assertEqual({db.age_key(a, r) for a, roles in cycles.items() for r in roles}, set(recipe))
        packs = {db.age_key(a, r) for a, roles in table.get("ages", {}).items() for r in roles}
        self.assertFalse(set(recipe) & packs, "a cycle's name is a pack's")
        scale = table["loops"]["walk"]["pxPerUnit"]
        # A composed cycle is the composition the moves table gives today (tools/drawn-moves/moves.json): a table changed and
        # not baked again fails here, as the app's table does in SceneMovesTests.
        composed, _ = db.read_cycles(db.CYCLE_FRAMES)
        for age, roles in cycles.items():
            for role, entry in roles.items():
                period = entry["seconds"]
                self.assertIn(period, lanes.CYCLE_PERIODS, (age, role))
                self.assertEqual((entry["fps"], entry["frames"], entry["scale"], entry["alpha"], entry["pxPerUnit"]),
                                 (10, 10 * period, 3, "dithered", scale), (age, role))
                score = [code for count, code in entry["score"] for _ in range(count)]
                plan = lanes.cycle_plan(score, 10, seconds=period)
                self.assertEqual((entry["relays"], entry["holds"], entry["values"]), (plan["relays"], plan["holds"], plan["fonts"]))
                self.assertLessEqual(entry["lanes"], lanes.SEQUENCE_MAX_LANES)
                self.assertEqual(entry["files"], [f"{db.cycle_family(age, role)}{i}-Regular.ttf" for i in range(len(entry["values"]))])
                square = lanes.window_square(period)
                self.assertEqual((entry["pulseFile"], entry["windowFile"], entry["windowSeconds"]),
                                 (f"{db.pulse_family(period)}-Regular.ttf", f"{db.window_family(square, period)}-Regular.ttf", square))
                if "moves" in entry:
                    recipe_entry = composed[db.age_key(age, role)]
                    self.assertEqual((entry["moves"], entry["plays"], period),
                                     (recipe_entry["moves"], recipe_entry["plays"], recipe_entry["seconds"]), (age, role))
                    self.assertEqual(entry["steps"], recipe_entry["steps"], (age, role))
                self.assertTrue(all((db.WIDGET / f).is_file() for f in entry["files"] + [entry["pulseFile"], entry["windowFile"]]))
                self.assertLessEqual(entry["widthPx"], entry["heightPx"], "the window's square would not cover the tile")
                fonts = [lanes.read_font(db.WIDGET / f) for f in entry["files"]]
                pictures = {}
                for font, values in zip(fonts, entry["values"]):
                    for value, digest in zip(values, font["seconds"]):
                        self.assertEqual(value is None, digest is None)
                        if value is not None:
                            self.assertEqual(pictures.setdefault(value, digest), digest, "one picture, one code")
                self.assertEqual(sorted(pictures), list(range(entry["pictures"])))
                result = lanes.simulate_cycle(dict(plan, score=score), fonts, [pictures[k] for k in range(entry["pictures"])],
                                              lanes.read_pulse(db.WIDGET / entry["pulseFile"]),
                                              lanes.read_pulse(db.WIDGET / entry["windowFile"]), seeds=1)
                self.assertTrue(result["ok"], (age, role))
                check_first_frames(self, entry, db.WIDGET)
        files = db.table_files(table)
        self.assertEqual(len(files), len(set(files)))
        self.assertLessEqual(sum((db.WIDGET / f).stat().st_size for f in files), db.TOTAL_FONT_BYTES_CAP)


class ComposedCycles(unittest.TestCase):
    """A cycle composed from the moves table (the night of 2 to 3 December 2026; Roger: the figure should change every few seconds,
    composed from reusable packs, "把那些动作的组件包去把它组合起来"): `compose_cycle` draws the composition's drawn moves as the
    app's SceneIdleTimeline draws them (moves.py's `Random` and `seed`, the same numbers as SceneSeededRandom), keeps as many as
    the period holds round its end (`period_holds`), and `read_cycles` picks the period that plays them most often. On a moves
    table of its own (two stand-in clips, frames that need no pictures), then on the repository's."""

    CLIPS = {"child.seat": {"fps": 30, "frames": list(range(30))}, "child.seatYawn": {"fps": 30, "frames": list(range(30))},
             "child.stretchClip": {"fps": 12, "frames": list(range(40))}}
    SOURCES = {"loop:seated": {"paths": ["p"] * 30, "fps": 30}, "loop:seatedYawn": {"paths": ["p"] * 30, "fps": 30},
               "pack:child.stretchClip": {"paths": ["p"] * 40, "fps": 12}}

    @classmethod
    def table(cls, moves: dict, every=(6, 12), first=(2, 5), planned=()) -> dict:
        return {"format": "longroad-drawn-moves", "version": 1, "planned": list(planned),
                "moves": {"child.seatYawn": {"clip": "child.seatYawn", "times": 2, "cooldown": [10, 20]},
                          "child.stretch": {"clip": "child.stretchClip", "frames": [4, 21], "cooldown": [4, 8],
                                            "hold": {"frame": 20, "seconds": [1.2, 2.0]}}},
                "idles": {"child.seatedTired": {"rest": "child.seat", "first": list(first), "every": list(every), "moves": moves}}}

    def compose(self, moves: dict, seconds: int = 30, **table) -> dict:
        return db.compose_cycle("child.seatedTired", self.table(moves, **table), self.CLIPS, self.SOURCES, seconds, 10)

    def frames_of(self, result: dict) -> list:
        frames = []
        for step in result["steps"]:
            kind = next(k for k in ("loop", "sequence", "pack") if k in step)
            source = f"{kind}:{step[kind]}"
            frames += [(source, step["hold"])] * round(step["seconds"] * 10) if "hold" in step else [(source, i) for i in step["frames"]]
        return frames

    def test_the_seeded_draws_are_the_apps(self):
        # moves.py's seed and mulberry32 are SceneIdleTimeline's and SceneSeededRandom's (SceneMovesTests pins the same numbers).
        self.assertEqual(db.moves_table.seed("child.seatedTired"), 895_756_429)
        self.assertEqual(db.moves_table.seed("child.standing", 1.5), 1_392_455_901)
        random = db.moves_table.Random(895_756_429)
        self.assertEqual([round(random.next(), 9) for _ in range(3)], [0.425542801, 0.505427507, 0.393520957])
        random = db.moves_table.Random(1)
        self.assertEqual([round(random.next(), 9) for _ in range(3)], [0.627073941, 0.002735721, 0.52744704])
        # The first move starts `first` after second 0, as the app's first move after a glance's start: 2 + 3 x 0.4255 s.
        result = self.compose({"child.seatYawn": 1})
        self.assertEqual(result["plays"][0]["start"], 3.3)

    def test_one_move_plays_at_its_cooldowns_pace(self):
        result = self.compose({"child.seatYawn": 1})
        self.assertEqual((result["rest"], result["moves"]), ("loop:seated", "child.seatedTired"))
        plays = result["plays"]
        self.assertEqual([p["move"] for p in plays], ["child.seatYawn"] * 2)
        self.assertTrue(all(p["seconds"] == 2.0 for p in plays))       # the clip's second at 10 fps, twice
        ends = [p["start"] + p["seconds"] for p in plays]
        self.assertGreaterEqual(plays[1]["start"] - ends[0], 10)        # its cooldown's least
        self.assertGreaterEqual(30 - ends[-1] + plays[0]["start"], 10)  # and across the period's end
        frames = self.frames_of(result)
        self.assertEqual(len(frames), 300)
        self.assertEqual(frames[0], ("loop:seated", 0))
        start = round(plays[0]["start"] * 10)
        self.assertEqual(frames[start:start + 10], [("loop:seatedYawn", i) for i in range(0, 30, 3)])
        self.assertEqual(frames[start + 10:start + 20], frames[start:start + 10])

    def test_several_moves_never_twice_in_a_row_and_held_where_the_lanes_can(self):
        result = self.compose({"child.seatYawn": 1, "child.stretch": 1}, seconds=60, every=(2, 4))
        moves = [p["move"] for p in result["plays"]]
        self.assertGreater(len(moves), 2)
        self.assertTrue(all(a != b for a, b in zip(moves, moves[1:])), moves)
        self.assertNotEqual(moves[-1], moves[0], "the next period would open with the move it closed with")
        # The stretch: 18 frames of a 12 fps clip at 10 fps (15), its hold frame held 1.2 to 2 s more (12 to 20 frames).
        stretches = [p for p in result["plays"] if p["move"] == "child.stretch"]
        self.assertTrue(stretches)
        self.assertTrue(all(2.7 <= p["seconds"] <= 3.5 for p in stretches), stretches)
        frames = self.frames_of(result)
        self.assertEqual(len(frames), 600)
        plan = lanes.cycle_plan(frames, 10)
        self.assertLessEqual(plan["lanes"], lanes.SEQUENCE_MAX_LANES)
        # A hold too short for hold lanes is not played: each of its frames would cost a relay lane.
        short = self.table({"child.stretch": 1})
        short["moves"]["child.stretch"]["hold"]["seconds"] = [0.1, 0.5]
        result = db.compose_cycle("child.seatedTired", short, self.CLIPS, self.SOURCES, 30, 10)
        self.assertTrue(result["plays"] and all(p["seconds"] == 1.5 for p in result["plays"]), result["plays"])

    def test_what_is_not_drawn_is_left_out(self):
        self.assertEqual(self.compose({"child.seatDoze": 1}, planned=["child.seatDoze"])["plays"], [])
        self.assertEqual(self.compose({"child.seatYawn": 0})["plays"], [])
        sources = {k: v for k, v in self.SOURCES.items() if k != "loop:seatedYawn"}
        result = db.compose_cycle("child.seatedTired", self.table({"child.seatYawn": 1}), self.CLIPS, sources, 30, 10)
        self.assertEqual((result["plays"], result["steps"]), ([], []))
        self.assertEqual(db.move_source("child.seatYawn"), "loop:seatedYawn")
        self.assertEqual(db.move_source("child.walkStopStretch"), "sequence:walkStopStretch")
        self.assertEqual(db.move_source("middle.seat"), "pack:middle.seat")

    def test_the_period_holds(self):
        play = {"move": "a", "source": "loop:seatedYawn", "start": 30, "frames": list(range(0, 30, 3)) * 2, "cooldown": 100}
        later = dict(play, start=130)
        self.assertTrue(db.period_holds([play], 300, 60, False, "loop:seated", 10, 30))
        self.assertTrue(db.period_holds([play, dict(later, start=150)], 300, 60, False, "loop:seated", 10, 30))
        self.assertFalse(db.period_holds([dict(play, start=0)], 300, 60, False, "loop:seated", 10, 30), "from frame 0")
        self.assertFalse(db.period_holds([dict(play, start=290)], 300, 60, False, "loop:seated", 10, 30), "past the end")
        restless = [dict(play, cooldown=0), dict(later, start=260, cooldown=0)]
        self.assertFalse(db.period_holds(restless, 300, 60, False, "loop:seated", 10, 30), "rest at the end")
        self.assertTrue(db.period_holds(restless, 300, 50, False, "loop:seated", 10, 30))
        cooling = [dict(play, cooldown=200), dict(later, cooldown=200)]
        self.assertFalse(db.period_holds(cooling, 300, 60, False, "loop:seated", 10, 30), "its cooldown across the end")
        self.assertTrue(db.period_holds(cooling, 300, 60, False, "loop:seated", 10, 30) is False and
                        db.period_holds([dict(play, cooldown=180), dict(later, cooldown=180)], 300, 60, False, "loop:seated", 10, 30))
        self.assertFalse(db.period_holds([play, dict(later, start=200)], 300, 60, True, "loop:seated", 10, 30), "last is first")
        crowded = [dict(play, start=s, frames=list(range(0, 30, 1))[:30], move=str(s), cooldown=0) for s in (10, 50, 90, 130)]
        self.assertFalse(db.period_holds(crowded, 300, 5, False, "loop:seated", 10, 30), "more than 100 lanes")

    def test_the_period_that_plays_most_often(self):
        folder = Path(tempfile.mkdtemp(prefix="composed-"))
        try:
            (folder / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"child.idleTiredSeat": {"moves": "child.seatedTired"}}}))
            found, notes = db.read_cycles(folder)
            entry = found["child.idleTiredSeat"]
            self.assertEqual((entry["moves"], notes), ("child.seatedTired", []))
            moves, clips = db.moves_table.load(), db.load(db.APP_TABLE)["clips"]
            sources = db.cycle_sources(db.LOOP_FRAMES, db.AGE_FRAMES)
            pace = {p: len(db.compose_cycle("child.seatedTired", moves, clips, sources, p, 10)["plays"]) * 60 / p
                    for p in lanes.CYCLE_PERIODS}
            best = max(pace.values())
            self.assertEqual(entry["seconds"], max(p for p in lanes.CYCLE_PERIODS if pace[p] == best), pace)
            self.assertEqual(len(entry["frames"]), 10 * entry["seconds"])
            # "seconds" sets the period; a composition of another age, or of nothing drawn, is refused or left out.
            (folder / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"child.idleTiredSeat": {"moves": "child.seatedTired", "seconds": 60}}}))
            self.assertEqual(db.read_cycles(folder)[0]["child.idleTiredSeat"]["seconds"], 60)
            (folder / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"child.idleTiredSeat": {"moves": "middle.seatedTired"}}}))
            with self.assertRaises(SystemExit):
                db.read_cycles(folder)
            (folder / db.CYCLE_INPUT).write_text(json.dumps({"cycles": {"child.idleSeat": {"moves": "child.seated"}}}))
            found, notes = db.read_cycles(folder)
            self.assertEqual(found, {})
            self.assertIn("'child.idleSeat' left out", notes[0])
        finally:
            shutil.rmtree(folder, ignore_errors=True)


def check_first_frames(test: unittest.TestCase, entry: dict, folder: Path) -> None:
    """A cycle's cold start (WidgetCore's `DrawnFigureCycle.startFrame(at:)`): at every frame of the minute the plain text "0:VV"
    in the font of the lane that draws that frame as its own (a relay lane at that frame, else the hold lane over it) shapes to
    the two empty glyphs and the font's ligature for VV, which draws the very picture the score says is due."""
    from fontTools.ttLib import TTFont
    fonts = [TTFont(folder / f) for f in entry["files"]]
    read = [lanes.read_font(folder / f)["seconds"] for f in entry["files"]]
    score = [code for count, code in entry["score"] for _ in range(count)]
    due = {}
    for font, values in zip(read, entry["values"]):
        for value, digest in zip(values, font):
            if value is not None:
                due[value] = digest
    relays = {r["frame"]: r for r in entry["relays"]}
    count = entry["frames"]
    for frame in range(count):
        lane = relays.get(frame) or next(h for h in entry["holds"] if h["opens"] <= frame < h["closes"]
                                         or h["opens"] <= frame + count < h["closes"])
        text = f"0:{lane['value']:02d}"
        glyphs = InstalledFirstFrames.shaped(fonts[lane["font"]], text)
        test.assertEqual(glyphs[:2], ["zero", "colon"], f"frame {frame}")
        test.assertEqual(glyphs[2], lanes.seconds_ligatures(fonts[lane["font"]])[lane["value"]], f"frame {frame}")
        test.assertEqual(read[lane["font"]][lane["value"]], due[score[frame]], f"frame {frame}: not the picture due")


class InstalledFirstFrames(unittest.TestCase):
    """A cold start's first frame (27 November 2026; WidgetCore's `DrawnFigureStartFrame`): the still a drawn widget shows for
    its first second is the plain text "0:00" set in lane k's font, k the frame due when the moving entry starts. At that moment
    the open lanes are k (its timer's seconds value 0 mod L: frame k, its own) and k + 1 (L - 1 mod L: frame k, the one before
    its own). On every installed clip and every frame: the text shapes to the two empty glyphs and lane k's ligature for "00",
    which draws the very picture lane k + 1 draws for L - 1, one PNG with binary alpha, so one copy is the two copies' pixels and
    the switch from the still to the clip is invisible."""

    @staticmethod
    def shaped(font, text: str) -> list:
        """The glyphs `text` sets in `font` under its ligatures (digit pairs, left to right, as the liga rules apply)."""
        cmap = font.getBestCmap()
        glyphs = [cmap[ord(c)] for c in text]
        rules = lanes.ligatures(font)
        out, i = [], 0
        while i < len(glyphs):
            if i + 1 < len(glyphs) and (glyphs[i], glyphs[i + 1]) in rules:
                out.append(rules[(glyphs[i], glyphs[i + 1])])
                i += 2
            else:
                out.append(glyphs[i])
                i += 1
        return out

    def test_the_swift_text_is_the_one_checked_here(self):
        import re
        source = (db.ROOT / "Sources" / "WidgetCore" / "DrawnFigureStartFrame.swift").read_text()
        match = re.search(r'public static let text = "([^"]*)"', source)
        self.assertIsNotNone(match)
        self.assertEqual(match.group(1), "0:00")

    def test_plain_00_in_lane_ks_font_draws_frame_k_as_both_open_lanes_do(self):
        import numpy as np
        from fontTools.ttLib import TTFont
        table = db.load(db.WIDGET / db.TABLE)
        clips = [(group, name, clip) for group in ("loops", "sequences", "probes") for name, clip in table.get(group, {}).items()]
        # The drawn packs (28 November 2026, `ages[<age>][<action>]`): a pack's cold start is its own first frame too.
        clips += [("ages", f"{age}.{action}", clip) for age, actions in table.get("ages", {}).items()
                  for action, clip in actions.items()]
        self.assertTrue(clips)
        for group, name, clip in clips:
            fps, seconds, count = clip["fps"], clip["seconds"], clip["lanes"]
            paths = [db.WIDGET / f for f in clip["files"]]
            read = [lanes.read_font(path)["seconds"] for path in paths]
            for k, path in enumerate(paths):
                font = TTFont(path)
                glyphs = self.shaped(font, "0:00")
                self.assertEqual(glyphs[:2], ["zero", "colon"], f"{group}.{name} lane {k}")
                self.assertEqual(glyphs[2], lanes.seconds_ligatures(font)[0], f"{group}.{name} lane {k}")
                self.assertEqual(lanes.sequence_frames_of_font(k, fps, seconds)[1], k)
                own = read[k][0]
                before = read[(k + 1) % count][seconds - 1]
                self.assertIsNotNone(own, f"{group}.{name} lane {k}: '00' draws nothing")
                self.assertEqual(own, before, f"{group}.{name} lane {k}: not the picture lane {k + 1} draws then")
            for path in paths:
                for picture in lanes.read_pictures(path).values():
                    self.assertTrue(np.isin(picture[..., 3], (0, 255)).all(), f"{path.name}: alpha not binary")


if __name__ == "__main__":
    unittest.main(verbosity=1)
