#!/usr/bin/env python3
"""The ground that moves back under him in the widget (tools/widget-bake/ground_bake.py; 26 December 2026), under the grown-up's walk and
the child's: the arithmetic of its places, the painted strip and the still ground under it, the font's rules on a strip of four colours,
and that its checks see what they are there to see.

    python3 -I tools/widget-bake/tests/test_ground_bake.py        # with Pillow, numpy and fontTools

tools/linux-check/python-tests.sh runs it. The 1 ms runs of the lanes are the bake's own (`ground_bake.py bake`, `check`).
"""
from __future__ import annotations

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

# The iPhones' small and medium widgets, as the Swift tests' HomeScreenWidgets.sizes has them (points).
SMALL = [(side, side) for side in (170, 169, 159, 158, 155, 148, 141)]
MEDIUM = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]


GROUNDS = [ground.ground_of(clip) for clip in ground.GAITS]


def noise(of: ground.Ground, seed: int = 7) -> ground.Strip:
    """A strip of four colours in which no two columns are alike."""
    numbers = np.random.default_rng(seed).integers(0, 4, (ground.HEIGHT, of.length)).astype(np.uint8)
    colours = [(0, 0, 0), (200, 170, 120), (60, 110, 90), (120, 90, 60)]
    pixels = np.concatenate([np.array(colours, np.uint8)[numbers], ((numbers > 0) * 255).astype(np.uint8)[..., None]], axis=-1)
    return ground.Strip(pixels, numbers, [value for colour in colours for value in colour] + [0] * 756, [colours[2]] * 4)


class Numbers(unittest.TestCase):
    """The strip's length, step and pieces follow from one number, his size."""

    def test_the_strip_closes_a_minute_in_whole_rounds_of_the_lanes(self):
        for of in [ground.ground_of(clip) for clip in ground.CLIPS]:
            self.assertEqual(ground.MINUTE % of.round, 0, of)
            self.assertEqual(of.round % ground.LANES, 0, of)
            self.assertEqual((of.piece * ground.PIECES, of.piece % of.step), (of.length, 0), of)

    def test_nothing_is_in_sight_twice_and_every_lane_covers_the_widget(self):
        for of in GROUNDS:
            for wide, high in SMALL + MEDIUM:
                window = wide / high * 170 * ground.db.SCALE    # in the strip's pixels: it is drawn as much smaller as the widget is lower
                self.assertLess(window, of.length, (of, wide, high))
                self.assertLessEqual(window, of.widest, (of, wide, high))
                self.assertLessEqual(window, ground.SHUTTERS["medium" if (wide, high) in MEDIUM else "small"], (wide, high))

    def test_his_second_is_the_grounds_ten_steps(self):
        for of in GROUNDS:
            drawn = sum(ground.way_of(of.clip)) / ground.drawings_of(of.clip)["pxPerUnit"]  # figure units
            self.assertLess(abs(of.step * ground.FPS / drawn / ground.PX_PER_UNIT - 1), 0.01, of)

    def test_the_layers_stay_under_the_longest_sequences(self):
        layers = ground.layers(GROUNDS[0])
        for size in ("small", "medium"):
            self.assertLessEqual(layers[size]["windows"], layers["sequenceA"]["windows"])

    def test_both_open_lanes_show_the_frame_due_all_minute(self):
        for of in GROUNDS:
            for frame in range(ground.MINUTE):
                now = frame * lanes.TICK // ground.FPS + lanes.TICK // 20                   # the middle of the frame, from R
                shown = []
                for lane in range(ground.LANES):
                    picture, opens, closes = lanes.sequence_dates(lane, ground.FPS)
                    if all((now - date) // lanes.TICK % 60 % ground.SECONDS == 0 for date in (opens, closes)):
                        shown.append((ground.place(of, (now - picture) // lanes.TICK % 60) + lane) % of.round)
                self.assertEqual(shown, [frame % of.round] * 2, (of, frame))


class Painted(unittest.TestCase):
    """The strip cut from the coast's art, and the ground that stands still under it."""

    def test_it_covers_a_level_widget_and_ends_in_the_still_grounds_colours(self):
        # Under the walking line a level widget 170 pt high has 0.14 of that; there the strip still draws nearly every pixel.
        level = round(ground.LINE + 0.14 * 170 * ground.db.SCALE)
        self.assertGreater(ground.HEIGHT, level)
        for of in GROUNDS:
            for light in ("clear", "night"):
                art, below = ground.painted_strip(of, light)
                strip = ground.hard(art)
                self.assertTrue((strip[ground.EDGE + 30:ground.AWAY[0], :, 3] == 255).all(), (of, light))
                rows = np.arange(ground.AWAY[0] + 6, ground.HEIGHT)
                away = np.abs(art[rows, :, :3] - ground.under(below, rows)[:, None]).max() * 255
                self.assertLess(away, 2, (of, light))
                # Soft all the way down: no step a person could see, in the strip's last rows or under it.
                steps = np.abs(np.diff(np.array(below, int), axis=0)).max()
                self.assertLess(steps, 16, (of, light))


class Fonts(unittest.TestCase):
    """The fonts of a small strip, read back as a phone reads them."""

    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(cls.folder.cleanup)
        folder = Path(cls.folder.name)
        cls.strips = [noise(of) for of in GROUNDS]
        cls.fonts = [ground.Reading(folder / ground.build_ground(of, strip, folder)["file"]) for of, strip in zip(GROUNDS, cls.strips)]
        cls.shutters = {size: ground.Reading(folder / ground.build_shutter(size, folder)["file"]) for size in ground.SHUTTERS}

    def test_every_value_shows_the_strip_at_its_place_in_every_lane(self):
        for of, font, strip in zip(GROUNDS, self.fonts, self.strips):
            result = ground.check_places(of, font, strip.pixels)
            self.assertEqual(result["problems"], [])
            self.assertEqual(result["linePx"], [(of.shown + 1) * of.piece])

    def test_a_strip_a_pixel_off_is_seen(self):
        self.assertFalse(ground.check_places(GROUNDS[0], self.fonts[0], np.roll(self.strips[0].pixels, 1, axis=1))["ok"])

    def test_the_shutters_are_open_every_second_second(self):
        for size, shutter in self.shutters.items():
            self.assertEqual(ground.check_square(shutter, ground.SHUTTERS[size])["problems"], [])
        self.assertFalse(ground.check_square(self.shutters["small"], ground.SHUTTERS["medium"])["ok"])

    def test_a_timers_text_ends_in_its_place_whatever_stands_before(self):
        for font in (*self.fonts, *self.shutters.values()):
            self.assertEqual(ground.check_shaping(font)["problems"], [])

    def test_the_minutes_last_frame_leads_to_its_first(self):
        for of, strip in zip(GROUNDS, self.strips):
            self.assertTrue(ground.check_minute(of, strip.pixels)["ok"])
            with mock.patch.object(ground, "MINUTE", ground.MINUTE - 1):    # a minute that does not close
                self.assertFalse(ground.check_minute(of, strip.pixels)["ok"])


class HisShoe(unittest.TestCase):
    """The planted shoe on the ground: kept by the sway, and the check sees it where the sway is missing."""

    def test_the_planted_shoe_stays_within_the_limit_on_every_slope(self):
        for of in GROUNDS:
            result = ground.slip(of, ground.make_walk(of))
            self.assertTrue(result["ok"], (of, result))
            self.assertEqual(set(result["byTheTilesPt"]), set(ground.SLOPES))

    def test_without_the_sway_it_slides(self):
        for of in GROUNDS:
            result = ground.slip(of, ground.make_walk(of, sways=False))
            self.assertFalse(result["ok"], of)
            for slope, slides in result["byTheTilesPt"].items():
                self.assertFalse(slides <= 1, (of, slope))      # further, or his heel is nowhere near its place on the ground


if __name__ == "__main__":
    unittest.main()
