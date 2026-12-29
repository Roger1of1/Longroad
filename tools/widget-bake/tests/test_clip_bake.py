#!/usr/bin/env python3
"""Tests for the bake of the widget in which he lives (tools/widget-bake/clip_bake.py): every window of every lane reads the two pictures it
is there for, whatever a clip's length; a baked act begins and ends on the very pictures of its postures; a blink keeps their outline; the same
drawings give the same fonts; and the table in the app is the one drawn-minutes/life.json says. Needs numpy, Pillow and fontTools (bake.sh's
environment).

    python -I tools/widget-bake/tests/test_clip_bake.py
"""
from __future__ import annotations

import json
import math
import re
import sys
import tempfile
import unittest
from dataclasses import replace
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import clip_bake as cb  # noqa: E402
import drawn_bake  # noqa: E402
import lanes  # noqa: E402
import life  # noqa: E402


class Plans(unittest.TestCase):
    """The pictures of the fonts' seconds, before anything is drawn."""

    def check(self, frames: int, every: int):
        plans, places = cb.chain(frames, every)
        self.assertEqual(len(places), min(frames, cb.LANES))
        self.assertTrue(all(len(plan) == every for plan in plans))
        for lane, (font, value) in enumerate(places):
            for window in range(cb.windows(frames, lane)):
                own = lane + 1 + cb.LANES * window
                reads = [plans[font][(value + 2 * window - 1) % every], plans[font][(value + 2 * window) % every]]
                self.assertEqual(reads, [own - 1, own], f"{frames} frames, lane {lane}, window {window}")
        shown = {lane + 1 + cb.LANES * k for lane in range(len(places)) for k in range(cb.windows(frames, lane))}
        self.assertEqual(shown, set(range(1, frames + 1)), "each change of picture has a window")
        return plans

    def test_every_window_of_every_act_reads_its_two_pictures(self):
        for every in (60, 30):
            for frames in range(1, every // 2 * cb.LANES - cb.LANES + 1):
                self.check(frames, every)

    def test_a_blink_is_one_font_that_goes_into_half_a_minute(self):
        self.assertEqual(len(self.check(4, cb.EVERY["blink"])), 1)
        for name, every in cb.EVERY.items():
            self.assertEqual(30 % every, 0, f"{name} may come twice a minute, half a minute apart")

    def test_an_act_too_long_for_its_fonts_is_refused(self):
        with self.assertRaises(ValueError):
            cb.chain(301, 30)

    def test_a_picture_is_stored_about_once(self):
        for frames in range(20, 61):
            plans = self.check(frames, 60)
            stored = sum(len({p for p in plan if p is not None}) for plan in plans)
            self.assertLessEqual(stored, 1.25 * (frames + 1), f"{frames} frames")
        self.assertEqual(len(cb.chain(30, 60)[0]), 1, "three seconds are one font")

    def test_every_window_of_a_loop_reads_its_two_pictures(self):
        for frames in (4, 5, 6, 10, 12, 15, 20, 30, 60):
            plans, places = cb.loop_fonts(frames)
            for lane, (font, value) in enumerate(places):
                for window in range(cb.WINDOWS):
                    due = lane + cb.LANES * window
                    reads = [plans[font][(value + 2 * window - 1) % 60], plans[font][(value + 2 * window) % 60]]
                    self.assertEqual(reads, [(due - 1) % frames, due % frames], f"a loop of {frames}, lane {lane}, window {window}")


class Baked(unittest.TestCase):
    """A few clips baked from the drawings there are."""

    CLIPS = ("child.walk", "child.stand", "child.stop", "child.stretch", "child.seat", "middle.stand", "middle.blink")

    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.table = life.read()
        cls.bake = cb.Bake(cls.table, cb.Drawings(), Path(cls.folder.name) / "run")
        cls.clips, cls.reports = {}, {}
        for name in cls.CLIPS:
            cls.clips[name], cls.reports[name] = cls.bake.clip(cls.table.clips[name])

    @classmethod
    def tearDownClass(cls):
        cls.folder.cleanup()

    def test_nothing_is_wrong_with_them(self):
        self.assertEqual({name: report["problems"] for name, report in self.reports.items() if report["problems"]}, {})

    def test_an_act_begins_and_ends_on_its_postures_very_pictures(self):
        own = {posture: self.reports[f"child.{posture}"]["ends"][0] for posture in ("walk", "stand")}
        self.assertEqual(self.reports["child.stop"]["ends"], [own["walk"], own["stand"]])
        self.assertEqual(self.reports["child.stretch"]["ends"], [own["stand"], own["stand"]])
        self.assertEqual(self.reports["middle.blink"]["ends"], [self.reports["middle.stand"]["ends"][0]] * 2)

    def test_an_end_that_is_another_picture_is_a_fault(self):
        clip = self.table.clips["child.stretch"]
        swapped = replace(clip, pictures=clip.pictures[8:9] + clip.pictures[1:])
        self.assertIn("picture 0 is not stand's", " ".join(cb.with_own_ends(swapped, self.table, self.bake.drawings)[2]))

    def test_a_blink_that_changes_his_outline_is_a_fault(self):
        clip, bow = self.table.clips["middle.blink"], self.table.clips["child.stretch"].pictures[3]
        wrong = replace(clip, pictures=(clip.pictures[0], bow, *clip.pictures[2:]))
        apart = cb.Bake(self.table, self.bake.drawings, Path(self.folder.name) / "wrong")
        self.assertIn("its outline is not its posture's", " ".join(apart.clip(wrong)[1]["problems"]))

    def test_the_ground_point_is_a_whole_pixel_and_he_stands_on_it(self):
        for name in ("child.stand", "middle.blink", "child.stretch"):
            self.assertEqual(self.reports[name]["solesPx"], [0, 0], name)

    def test_a_tile_is_never_wider_than_high(self):
        """A shutter's square is one em, the tile's height: a wider tile would lose its side."""
        for name, clip in self.clips.items():
            self.assertLessEqual(clip["widthPx"], clip["heightPx"], name)

    def test_how_high_he_reaches(self):
        still, arms = (self.clips[name]["tops"]["heights"] for name in ("child.stand", "child.stretch"))
        self.assertGreater(max(arms), 1.15 * max(still))
        self.assertAlmostEqual(max(still) / cb.PX_PER_UNIT, 1168, delta=90)

    def test_the_same_drawings_give_the_same_fonts(self):
        again = cb.Bake(self.table, cb.Drawings(), Path(self.folder.name) / "again")
        clip, _ = again.clip(self.table.clips["middle.blink"])
        for file in clip["files"]:
            self.assertEqual((again.fonts / file).read_bytes(), (self.bake.fonts / file).read_bytes(), file)

    def test_the_palette_leaves_out_the_acts_and_the_looks(self):
        """So that a new drawing changes no font that is already in the app."""
        looks = self.table.table["looks"].values()
        fewer = life.Life(self.table.table, {n: c for n, c in self.table.clips.items() if c.kind != "act" and c.action not in looks})
        again = cb.Bake(fewer, self.bake.drawings, Path(self.folder.name) / "palette")
        np.testing.assert_array_equal(again.palette("child"), self.bake.palette("child"))
        self.assertLess(max(report["colourError"] for report in self.reports.values()), 5.0, "levels of 255")

    def test_a_font_with_another_picture_is_found(self):
        path = self.bake.fonts / self.clips["middle.blink"]["files"][0]
        self.assertIn("draw another picture", " ".join(self.bake.read_back(path, [None] * 60, "LRDrawnLifeMiddleBlink0-Regular")))
        self.assertIn("named LRDrawnLifeMiddleBlink0-Regular", " ".join(self.bake.read_back(path, [None] * 60, "another")))


class Shutters(unittest.TestCase):
    def test_what_each_shows(self):
        with tempfile.TemporaryDirectory() as folder:
            masks = cb.shutters(Path(folder))
            def shows(mask):
                return [value for value, picture in enumerate(seconds(Path(folder) / mask["file"])) if picture]
            self.assertEqual(len(masks["trains"]), 30)
            for n in (1, 2, 17, 30):
                self.assertEqual(shows(masks["trains"][n - 1]), [2 * k for k in range(n)])
            for n in (1, 15):
                self.assertEqual(shows(masks["twice"][n - 1]), [2 * k + half for half in (0, 30) for k in range(n)])
            self.assertEqual(shows(masks["holds"][0]), list(range(30)))
            self.assertEqual(shows(masks["holds"][1]), [*range(15), *range(30, 45)])


def seconds(path: Path) -> list[bool]:
    """For each seconds value whether the shutter font at `path` draws its square."""
    from fontTools.ttLib import TTFont
    return [glyph == "ligaturefull" for _, glyph in sorted(lanes.seconds_ligatures(TTFont(path)).items())]


class Registered(unittest.TestCase):
    """The fonts' names in the two Info.plists every build uses (`drawn_bake.registered`; one set since 28 December 2026, D-UI-34)."""

    PLIST = ("<dict>\n\t<key>UIAppFonts</key>\n\t<array>\n\t\t<string>Nunito.ttf</string>\n\t\t<!-- his -->\n"
             "\t\t<string>LRDrawnOld-Regular.ttf</string>\n\t</array>\n\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>fetch</string>\n\t</array>\n</dict>\n")

    def test_the_drawn_fonts_are_replaced_and_the_rest_stays(self):
        names = ["LRDrawnA-Regular.ttf", "LRDrawnB-Regular.ttf"]
        text = drawn_bake.registered(self.PLIST, names)
        self.assertEqual(text, self.PLIST.replace(
            "\t\t<string>LRDrawnOld-Regular.ttf</string>\n", "".join(f"\t\t<string>{name}</string>\n" for name in names)))
        self.assertEqual(drawn_bake.registered(text, names), text, "written twice")
        with self.assertRaises(ValueError):
            drawn_bake.registered("<dict></dict>", names)

    def test_both_plists_name_the_tables_fonts(self):
        root = HERE.parents[2]
        table = (root / "Widget/DrawnFigure/drawn-clips.json").read_text(encoding="utf-8")
        fonts = sorted(set(re.findall(r'"(LRDrawn[A-Za-z0-9]+-Regular\.ttf)"', table)))
        for path in ("Widget/Info.plist", "App/Info.plist"):
            text = (root / path).read_text(encoding="utf-8")
            self.assertEqual(sorted(re.findall(r"<string>(LRDrawn[^<]+)</string>", text)), fonts, path)


class Installed(unittest.TestCase):
    """The table and the fonts in the app."""

    def setUp(self):
        path = cb.WIDGET / cb.TABLE
        if not path.is_file():
            self.skipTest("no clips installed")
        self.table = json.loads(path.read_text(encoding="utf-8"))

    def test_the_scenes_and_answers_are_the_tables(self):
        """A change of drawn-minutes/life.json reaches the widget by a new bake: this says when it was forgotten."""
        baked = {name: clip for name, clip in self.table["clips"].items()}
        now = life.read()
        self.assertEqual(set(baked), now.played(), "every clip that something plays, and no other")
        masks = {key: self.table[key] for key in ("trains", "twice", "holds")}
        self.assertEqual(json.loads(cb.dump(cb.write_table(baked, masks, now))), self.table)
        for name, clip in baked.items():
            drawn = now.clips[name]
            self.assertEqual((clip["kind"], clip["from"], clip["to"], clip["frames"], tuple(clip["road"])),
                             (drawn.kind, drawn.start, drawn.end, drawn.frames, drawn.road), name)

    def test_his_soles_stand_on_sand(self):
        """On Home the grass stands before his feet; on the widget it is behind him, with its painted top since 26 December 2026. So down to
        where the lowest of his soles comes there is sand and not the tip of a blade. (That the clips keep clear of the sky's piece is held
        in Swift, on this same table: SceneLivingLayoutTests.)"""
        sys.path.insert(0, str(HERE.parents[2] / "tools" / "watercolor-art"))
        import widget_coast as coast
        lowest = max((clip["heightPx"] - clip["originPx"][1]) for clip in self.table["clips"].values()) / self.table["pxPerUnit"] / 1168
        bank, blades = coast.table()["layers"]["bank"], np.asarray(coast.art("bank", "clear")[0])[..., 3] >= 128
        self.assertGreaterEqual(bank["edge"], 0)
        rows = math.ceil((lowest * coast.table()["child"] / coast.table()["unit"] - bank["edge"]) / bank["depth"] * len(blades))
        self.assertGreater(rows, 0)
        self.assertFalse(blades[:rows].any())

    def test_every_font_it_names_is_there_and_no_other(self):
        named = {file for clip in self.table["clips"].values() for file in clip["files"]}
        named |= {mask["file"] for key in ("trains", "twice", "holds") for mask in self.table[key]}
        self.assertEqual({path.name for path in cb.WIDGET.glob(f"{cb.PREFIX}*.ttf")}, named)


if __name__ == "__main__":
    unittest.main()
