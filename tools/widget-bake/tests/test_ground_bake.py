#!/usr/bin/env python3
"""The ground that moves back under him in the widget (tools/widget-bake/ground_bake.py; 26 December 2026): the arithmetic of its
places, the font's rules on a strip of four colours, that its checks see what they are there to see, and what is installed.

    python3 -I tools/widget-bake/tests/test_ground_bake.py        # with Pillow, numpy and fontTools

tools/linux-check/python-tests.sh runs it. The 1 ms runs of the lanes are the bake's own (`ground_bake.py bake`, `check`).
"""
from __future__ import annotations

import json
import plistlib
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import numpy as np

BAKE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(BAKE))
import ground_bake as ground  # noqa: E402
import lanes  # noqa: E402

# The iPhones' small and medium widgets, as test_drawn_clear_of_sky.py has them (points).
SMALL = [(side, side) for side in (170, 169, 159, 158, 155, 148, 141)]
MEDIUM = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]


def noise(seed: int = 7) -> ground.Strip:
    """A strip of four colours in which no two columns are alike."""
    numbers = np.random.default_rng(seed).integers(0, 4, (ground.HEIGHT, ground.LENGTH)).astype(np.uint8)
    colours = [(0, 0, 0), (200, 170, 120), (60, 110, 90), (120, 90, 60)]
    pixels = np.concatenate([np.array(colours, np.uint8)[numbers], ((numbers > 0) * 255).astype(np.uint8)[..., None]], axis=-1)
    return ground.Strip(pixels, numbers, [value for colour in colours for value in colour] + [0] * 756, colours[2])


class Numbers(unittest.TestCase):
    """The strip's length, step and pieces follow from one number, his size."""

    def test_the_strip_closes_a_minute_in_whole_steps(self):
        self.assertEqual(ground.LENGTH, ground.STEP * ground.ROUND)
        self.assertEqual(ground.MINUTE % ground.ROUND, 0)
        self.assertEqual(ground.PIECE * ground.PIECES, ground.LENGTH)
        self.assertEqual(ground.PIECE % ground.STEP, 0)

    def test_nothing_is_in_sight_twice_and_every_lane_covers_the_widget(self):
        for wide, high in SMALL + MEDIUM:
            window = wide / high * 170 * ground.db.SCALE        # in the strip's pixels: it is drawn as much smaller as the widget is lower
            self.assertLess(window, ground.LENGTH, (wide, high))
            self.assertLessEqual(window, ground.widest(), (wide, high))
            self.assertLessEqual(window, ground.SHUTTERS["medium"], (wide, high))
        for wide, high in SMALL:
            self.assertLessEqual(wide / high * 170 * ground.db.SCALE, ground.SHUTTERS["small"], (wide, high))

    def test_his_second_is_the_grounds_ten_steps(self):
        drawn = sum(ground.walk_road()) / ground.walk_entry()["pxPerUnit"]                  # figure units
        self.assertLess(abs(ground.STEP * ground.FPS / drawn / ground.PX_PER_UNIT - 1), 0.03)

    def test_the_layers_stay_under_the_longest_sequences(self):
        layers = ground.layers()
        for size in ("small", "medium"):
            self.assertLessEqual(layers[size]["windows"], layers["sequenceA"]["windows"])

    def test_both_open_lanes_show_the_frame_due_all_minute(self):
        for frame in range(ground.MINUTE):
            now = frame * lanes.TICK // ground.FPS + lanes.TICK // 20                       # the middle of the frame, from R
            shown = []
            for lane in range(ground.LANES):
                picture, opens, closes = lanes.sequence_dates(lane, ground.FPS)
                if all((now - date) // lanes.TICK % 60 % ground.SECONDS == 0 for date in (opens, closes)):
                    shown.append((ground.place((now - picture) // lanes.TICK % 60) + lane) % ground.ROUND)
            self.assertEqual(shown, [frame % ground.ROUND] * 2, frame)


class Fonts(unittest.TestCase):
    """The fonts of a small strip, read back as a phone reads them."""

    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.folder.cleanup)
        folder = Path(cls.folder.name)
        cls.strip = noise()
        cls.font = ground.Reading(folder / ground.build_ground(cls.strip, folder)["file"])
        cls.shutters = {size: ground.Reading(folder / ground.build_shutter(size, folder)["file"]) for size in ground.SHUTTERS}

    def test_every_value_shows_the_strip_at_its_place_in_every_lane(self):
        result = ground.check_places(self.font, self.strip.pixels)
        self.assertEqual(result["problems"], [])
        self.assertEqual(result["linePx"], [(ground.SHOWN + 1) * ground.PIECE])

    def test_a_strip_a_pixel_off_is_seen(self):
        result = ground.check_places(self.font, np.roll(self.strip.pixels, 1, axis=1))
        self.assertFalse(result["ok"])

    def test_the_shutters_are_open_every_second_second(self):
        for size, shutter in self.shutters.items():
            self.assertEqual(ground.check_square(shutter, ground.SHUTTERS[size])["problems"], [])
        self.assertFalse(ground.check_square(self.shutters["small"], ground.SHUTTERS["medium"])["ok"])

    def test_a_timers_text_ends_in_its_place_whatever_stands_before(self):
        for font in (self.font, *self.shutters.values()):
            self.assertEqual(ground.check_shaping(font)["problems"], [])

    def test_the_minutes_last_frame_leads_to_its_first(self):
        self.assertTrue(ground.check_minute(self.strip.pixels, ground.widest())["ok"])
        with mock.patch.object(ground, "MINUTE", ground.MINUTE - 1):        # a minute that does not close
            self.assertFalse(ground.check_minute(self.strip.pixels, ground.widest())["ok"])


class HisShoe(unittest.TestCase):
    """The planted shoe on the ground: kept by the sway, and the check sees it where the sway is missing."""

    def test_the_planted_shoe_stays_within_the_limit_on_every_slope(self):
        result = ground.slip(ground.make_walk())
        self.assertTrue(result["ok"], result)
        self.assertEqual(set(result["byTheTilesPt"]), set(ground.SLOPES))

    def test_without_the_sway_it_slides(self):
        result = ground.slip(ground.make_walk(sways=False))
        self.assertFalse(result["ok"])
        self.assertGreater(min(result["byTheTilesPt"].values()), 1)


class Installed(unittest.TestCase):
    """What the Internal build carries (Widget/DrawnGround/) is what this tool makes at this size."""

    @classmethod
    def setUpClass(cls):
        if not (ground.FOLDER / ground.TABLE).is_file():
            raise unittest.SkipTest(f"{ground.FOLDER} is not there")
        cls.table = json.loads((ground.FOLDER / ground.TABLE).read_text(encoding="utf-8"))
        cls.clip = cls.table["ages"][ground.NAME[0]][ground.NAME[1]]

    def test_the_table_has_this_tools_numbers(self):
        of = self.clip["ground"]
        self.assertEqual((of["stepPx"], of["lengthPx"], of["piecePx"], of["pieces"], of["heightPx"], self.clip["pxPerUnit"]),
                         (ground.STEP, ground.LENGTH, ground.PIECE, ground.SHOWN, ground.HEIGHT, ground.PX_PER_UNIT))
        self.assertAlmostEqual(of["larger"], ground.LARGER, places=5)
        self.assertEqual([one["widthPx"] for one in of["shutters"]], list(ground.SHUTTERS.values()))

    def test_the_folder_holds_the_tables_fonts_and_no_other(self):
        files = ground.files_of(self.table)
        self.assertEqual(sorted(path.name for path in ground.FOLDER.glob("*.ttf")), sorted(files))
        for base, made in ((ground.db.WIDGET / ground.db.PLIST, ground.FOLDER / ground.PLIST), (ground.db.APP / ground.db.PLIST, ground.db.APP / ground.PLIST)):
            before, after = (plistlib.loads(path.read_bytes()) for path in (base, made))
            self.assertEqual(after.pop("UIAppFonts"), before.pop("UIAppFonts") + files)
            self.assertEqual(after, before)

    def test_the_fonts_show_the_strip_in_every_lane(self):
        font = ground.Reading(ground.FOLDER / self.clip["ground"]["file"])
        strip = np.concatenate([font.pictures[f"p{n}"][:, :ground.PIECE] for n in range(ground.PIECES)], axis=1)
        self.assertEqual(ground.check_places(font, strip)["problems"], [])
        self.assertTrue(ground.check_strip(strip)["ok"])
        for one in self.clip["ground"]["shutters"]:
            self.assertEqual(ground.check_square(ground.Reading(ground.FOLDER / one["file"]), one["widthPx"])["problems"], [])


if __name__ == "__main__":
    unittest.main()
