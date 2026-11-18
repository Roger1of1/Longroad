#!/usr/bin/env python3
"""Tests for the widget bake (tools/widget-bake): the glyph plans and the lane simulation on synthetic fonts, the catalog's
banks and probe jobs, and negative controls that show each check catches the fault it is for (a broken seam, a sliding or
sunken foot, a halo, a figure leaving its tile, a bank over budget, a font in the wrong lane). The negative controls draw one
real walk from the probe's poses (WIDGET_BAKE_POSES, which bake.sh sets); without it they are skipped. The drawn loops'
bake (drawn_bake.py, 18 November 2026) is tested on its STAND-IN walk, made from the repository's walking still each run: the
bank passes, and each check fails on an injected fault (a frame missing, paint cut off at the canvas edge, a loop that does not
close, feet off the ground, a matte halo, a line with a gap, a bank over budget).

    python -I tools/widget-bake/tests/test_widget_bake.py        # with Pillow, numpy and fontTools (bake.sh's environment)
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
    """The drawn loops' bake on its stand-in walk (made fresh from Widget/DrawnFigure/drawn-walking.png): the bank passes every
    check and is labelled a stand-in; each check then fails on an injected fault."""

    @classmethod
    def setUpClass(cls):
        cls.scratch = Path(tempfile.mkdtemp(prefix="drawn-bake-test-"))
        db.make_standin(cls.scratch / "frames")
        cls.loops, _ = db.read_loops(cls.scratch / "frames")
        cls.entry = cls.loops["walk"]
        from PIL import Image
        cls.frames = [Image.open(p).convert("RGBA") for p in cls.entry["paths"]]
        cls.geometry = db.tile_geometry(cls.frames, cls.entry["pxPerUnit"], db.SCALE)
        cls.tiles = [db.resample(f, cls.geometry) for f in cls.frames]

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.scratch, ignore_errors=True)

    def test_the_stand_in_bakes_and_says_it_is_one(self):
        bank = db.bake_loop("walk", self.entry, db.SCALE, self.scratch / "run", False)
        self.assertTrue(bank["ok"], {k: v for k, v in bank["checks"].items() if not v["ok"]})
        self.assertIn("STAND-IN", bank["standIn"])
        self.assertEqual(bank["fonts"], [f"LRDrawnWalk{i}-Regular" for i in range(30)])
        self.assertEqual(bank["files"], [f"LRDrawnWalk{i}-Regular.ttf" for i in range(30)])
        # The still's scale in the widget at 3x of the 170 pt reference (a 3x screen's: one tile pixel a device pixel; Roger,
        # 18 November 2026, the 2x loops were blurry on his phone): 170 x 0.30 x 1.2 pt over 1168 units, three times.
        self.assertEqual(db.SCALE, 3)
        self.assertEqual(bank["scale"], 3)
        self.assertAlmostEqual(bank["pxPerUnit"], 3 * 170 * 0.30 * 1.2 / 1168, places=6)
        # The tile's side is whole tile pixels at 3 a point: drawn edgePx / 3 points, it is one tile pixel a device pixel.
        self.assertEqual(bank["edgePx"], self.geometry["edge"])
        self.assertTrue(db.table_entry(bank)["standIn"])
        blink = db.pack_blink(self.scratch / "run" / "Fonts")
        self.assertTrue(db.check_blink(self.scratch / "run" / "Fonts", blink)["ok"])

    def test_the_tile_puts_the_origin_where_the_frame_has_it(self):
        g = self.geometry
        ox, oy = self.entry["originPx"]
        tile_origin = ((ox - g["left"]) * g["factor"], (oy - g["top"]) * g["factor"])     # as bake_loop writes it
        # The painted box's left and bottom edges keep their distance from the origin, scaled (within the filter's reach).
        box = self.frames[0].getchannel("A").getbbox()
        tile_box = self.tiles[0].getchannel("A").getbbox()
        self.assertLess(abs((box[0] - ox) * g["factor"] - (tile_box[0] - tile_origin[0])), 1.5)
        self.assertLess(abs((box[3] - oy) * g["factor"] - (tile_box[3] - tile_origin[1])), 1.5)

    def test_a_frame_missing(self):
        self.assertTrue(db.check_frames("walk", self.entry, self.frames)["ok"])
        self.assertFalse(db.check_frames("walk", self.entry, self.frames[:29])["ok"])

    def test_paint_cut_off_at_the_canvas_edge(self):
        box = self.frames[0].getchannel("A").getbbox()
        cut = [f.crop((box[0] + 4, 0, f.width, f.height)) for f in self.frames]
        self.assertFalse(db.check_frames("walk", dict(self.entry, originPx=[1, self.entry["originPx"][1]]), cut)["ok"])

    def test_a_loop_that_does_not_close(self):
        self.assertTrue(db.check_seam(self.tiles)["ok"])
        broken = self.tiles[:29] + [self.tiles[7]]
        self.assertFalse(db.check_seam(broken)["ok"])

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
        self.assertTrue(db.check_halo(self.frames, self.tiles, self.geometry)["ok"])
        haloed = []
        for t in self.tiles:
            a = np.asarray(t).astype(np.float32)
            a[..., :3] = a[..., :3] * (a[..., 3:] / 255) + 255 * (1 - a[..., 3:] / 255)   # matted on white, alpha kept
            haloed.append(Image.fromarray(a.round().astype(np.uint8), "RGBA"))
        self.assertFalse(db.check_halo(self.frames, haloed, self.geometry)["ok"])

    def test_a_line_with_a_gap(self):
        folder = self.scratch / "gap"
        fonts = wb.pack([[wb.png(self.tiles[0])]], lambda f, s: 0, "LRDrawnGap", "image/png", folder)
        self.assertEqual(len(db.check_em_line(folder, fonts)), 1, "font_builder's line gap of 100 units")
        db.em_line(folder / fonts[0]["file"])
        self.assertEqual(db.check_em_line(folder, fonts), [])

    def test_a_bank_over_budget(self):
        entry = {"scale": 3, "edgePx": 205, "frames": 30, "fontBytes": 1_090_000}     # the largest 3x loop (18 November 2026)
        result = db.check_budget(entry)
        self.assertTrue(result["ok"], result)
        self.assertEqual(result["backdropBytes"], 1092 * 510 * 4)                    # systemMedium at 3x
        self.assertFalse(db.check_budget(dict(entry, fontBytes=1_600_000))["ok"])
        self.assertFalse(db.check_budget(dict(entry, edgePx=340))["ok"])     # 30 x 340 px squares: 13.9 MB, 16.1 MB with the backdrop

    def test_the_prototype_info_plist_is_the_widgets_plus_the_fonts(self):
        import plistlib
        for base in (db.ROOT / "Widget" / "Info.plist", db.ROOT / "App" / "Info.plist"):
            files = ["LRDrawnWalk0-Regular.ttf", "LRDrawnBlink-Regular.ttf"]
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
        self.assertEqual(bank["fonts"], [f"LRDrawnSeatedYawn{i}-Regular" for i in range(30)])
        self.assertEqual(bank["files"], [f"LRDrawnSeatedYawn{i}-Regular.ttf" for i in range(30)])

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
        files = [f"LRDrawnKnees{i}-Regular.ttf" for i in range(30)]
        table = {"blinkFile": "LRDrawnBlink-Regular.ttf", "loops": {"walk": {"files": files[:2]}, "knees": {"files": files}}}
        (widget / db.TABLE).write_text(json.dumps(table))
        app_out = self.scratch / "App-Info-Prototype.plist"
        written = db.write_plists(widget, db.ROOT / "Widget" / "Info.plist", db.ROOT / "App" / "Info.plist", app_out)
        self.assertEqual(written, files[:2] + files + ["LRDrawnBlink-Regular.ttf"])
        for made, base in ((widget / db.PLIST, db.ROOT / "Widget" / "Info.plist"), (app_out, db.ROOT / "App" / "Info.plist")):
            info = plistlib.loads(made.read_bytes())
            self.assertEqual(info["UIAppFonts"], plistlib.loads(base.read_bytes())["UIAppFonts"] + written)

    def test_the_installed_plists_match_the_installed_table(self):
        import plistlib
        files = db.table_files(db.load(db.WIDGET / db.TABLE))
        for made, base in ((db.WIDGET / db.PLIST, db.ROOT / "Widget" / "Info.plist"), (db.APP / db.PLIST, db.ROOT / "App" / "Info.plist")):
            self.assertEqual(made.read_bytes(), db.prototype_plist(base, files), f"{made}: rerun drawn_bake.py plists")


if __name__ == "__main__":
    unittest.main(verbosity=1)
