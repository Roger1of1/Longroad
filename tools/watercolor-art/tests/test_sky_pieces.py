#!/usr/bin/env python3
"""Tests for the sky's pieces (D-UI-32): the package's files are what tools/watercolor-art/build_sky_pieces.py paints, no piece more and
none less, within their weight; and they say what the picture means by them, measured on the paint itself: the sun is a pale disc in a
deeper edge, the fair cloud hides between a quarter and a half of the sun or the crescent wherever it sways, it is lighter than its
sky, and the rain's cloud a step darker than its own.

    python3 -I tools/watercolor-art/tests/test_sky_pieces.py
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path
from unittest import mock

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path[:0] = [str(HERE.parent), str(ROOT / "tools" / "coast")]
import build_sky_pieces as painter  # noqa: E402
import check_scene_picture  # noqa: E402
import ink  # noqa: E402
import render_sky_times as sky_times  # noqa: E402
import scene_picture as picture  # noqa: E402

FILES = painter.paint()
# Half as much again as the seven files these took the place of (209,664 bytes).
MOST_BYTES = 314_496
# The least weather size a sky that moves has (the top of the Energy page, Home on a 320-pt screen), Home's own and the classic Home's.
MOVING = (38.0, 48.42, 65.49)
SCALE = 100                                              # pixels to a weather size in the measures
NOON, NIGHT = 12 * 60, 22 * 60


def lightness(colour) -> np.ndarray:
    """CIE L* (0 black, 100 white) of colours from 0 to 255."""
    c = np.asarray(colour, float)[..., :3] / 255
    linear = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return 116 * np.cbrt(np.maximum(linear @ np.array([0.2126, 0.7152, 0.0722]), 1e-6)) - 16


def cover(name: str, rect, mirrored: bool, night: bool) -> np.ndarray:
    """How much of each pixel a piece covers, on a sheet of 4 x 4 weather sizes; `rect` in weather sizes."""
    x, y, w, h = (round(v * SCALE) for v in rect)
    sheet = Image.new("L", (4 * SCALE, 4 * SCALE), 0)
    sheet.paste(sky_times.painted(name, (w, h), mirrored, float(night)).getchannel("A"), (x, y))
    return np.asarray(sheet, float) / 255


def hidden(light: str, size: float, side: int, sway: float) -> float:
    """How much of the sun's disc, or of the crescent, the cloud of a cloudy sky hides while it stands `sway` of its way out."""
    pieces = {name: (rect, mirrored) for name, rect, mirrored in picture.pieces_at("cloudy", 1, (2, 2), side)}
    (x, y, w, h), mirrored = pieces["cloud"]
    cloud = cover("cloud", (x + sway * picture.CLOUD_SWAY / size, y, w, h), mirrored, light == "moon")
    solid = cover(light, *pieces[light], light == "moon") > 0.78
    return float((cloud[solid] > 0.5).mean())


def on_its_sky(weather: str, name: str, minute: int) -> tuple[float, float, float]:
    """The lightness of Home's bay behind a piece, and of the piece's upper and lower parts on it."""
    layout = picture.Layout((402, 874), "appScreen", 0.0, composition="fullScreen", bottom_inset=34)
    rect, mirrored = next((rect, mirrored) for piece, rect, mirrored in picture.sky_pieces(weather, layout, 0.3) if piece == name)
    box, _ = picture.sky_paint(name, rect, mirrored)
    light = sky_times.daylight(minute)
    sky = ink.on_the_sky(layout, weather, box, "home: verdict", "402 x 874").lit(light).reshape(-1, 3).mean(axis=0)
    art = np.asarray(sky_times.painted(name, (round(rect[2] * 2), round(rect[3] * 2)), mirrored, light["night"]), float)
    solid = art[..., 3] > 200
    share = art[..., 3:][solid] / 255
    seen = lightness(art[..., :3][solid] * share + sky * (1 - share))
    rows = np.nonzero(solid)[0]
    middle = np.median(rows)
    return float(lightness(sky)), float(seen[rows < middle].mean()), float(seen[rows >= middle].mean())


class FileTests(unittest.TestCase):
    def test_the_resources_are_what_the_painter_paints(self):
        self.assertEqual(painter.problems(FILES), [])

    def test_a_piece_nobody_paints_is_found(self):
        """As the sun's own dark file was, which no picture draws any more."""
        painted = {name: image for name, image in FILES.items() if name != "watercolor-moon-dark.png"}
        self.assertEqual(painter.problems(painted), ["watercolor-moon-dark.png is painted no more"])

    def test_a_piece_missing_and_one_changed(self):
        changed = FILES | {"watercolor-sun.png": FILES["watercolor-moon.png"], "watercolor-hail.png": FILES["watercolor-rain.png"]}
        with mock.patch.object(painter, "PIECES", (*painter.PIECES, "hail")):
            self.assertEqual(painter.problems(changed), ["watercolor-sun.png differs", "watercolor-hail.png is not in the resources"])

    def test_a_step_at_the_border_of_two_is_the_same_painting_and_no_more_is(self):
        """The Mac's `exp` and this one's differ in the last bit, so a few values fall one step (2) to the other side."""
        there = np.asarray(FILES["watercolor-moon-dark.png"])
        few, many, dark = there.copy(), there.copy(), there.copy()
        few[100:110, 100:117] ^= 2                      # 680 of 652,864 values
        many[100:140, 100:120] ^= 2                     # 3,200
        dark[100, 100, 3] ^= 4                          # one value, two steps
        self.assertFalse(painter.repainted(there, few))
        self.assertTrue(painter.repainted(there, many))
        self.assertTrue(painter.repainted(there, dark))
        self.assertTrue(painter.repainted(there, there[:-1]))

    def test_they_weigh_no_more_than_half_as_much_again_as_the_ones_before(self):
        self.assertLessEqual(sum((painter.RESOURCES / name).stat().st_size for name in FILES), MOST_BYTES)

    def test_the_paint_lies_where_the_picture_counts_it(self):
        failures: list[str] = []
        self.assertEqual(check_scene_picture.check_art(failures), len(FILES))
        self.assertEqual(failures, [])

    def test_no_dark_fringe(self):
        """The colour kept under a file's empty pixels is its thin paint's, so a smaller picture made from it has no dark edge."""
        for name, image in FILES.items():
            pixels = np.asarray(image, float)
            alpha = pixels[..., 3]
            thin = pixels[(alpha > 0) & (alpha < 26)][:, :3].mean(axis=0)
            self.assertLess(np.abs(pixels[alpha == 0][:, :3] - thin).max(), 6, name)


class MeaningTests(unittest.TestCase):
    def test_the_sun_is_a_pale_disc_in_a_deeper_edge(self):
        """So it is seen as a disc without its colour, on a sky as light as it is."""
        sheet = np.asarray(FILES["watercolor-sun.png"], float)
        middle = (sheet.shape[0] - 1) / 2
        rows, columns = np.mgrid[0:sheet.shape[0], 0:sheet.shape[1]]
        out = np.hypot(rows - middle, columns - middle) / painter.PX
        inside = lightness(sheet[out < 0.7 * painter.DISC]).mean()
        edge = lightness(sheet[np.abs(out - painter.DISC) < 0.02]).mean()
        self.assertGreater(inside - edge, 8)

    def test_the_fair_cloud_hides_a_quarter_to_a_half_of_the_light(self):
        """Wherever it sways, on either side of the sky: more of the sun and it is a bare sky's, less and it is another cloud's."""
        for light in ("sun", "moon"):
            for size in MOVING:
                for side in (1, -1):
                    shares = [hidden(light, size, side, sway) for sway in np.linspace(-1, 1, 9)]
                    self.assertGreaterEqual(min(shares), 0.25, f"{light} {size} {side}: {shares}")
                    self.assertLessEqual(max(shares), 0.5, f"{light} {size} {side}: {shares}")

    def test_each_cloud_stands_on_its_sky_by_its_lightness(self):
        sky, crown, foot = on_its_sky("cloudy", "cloud", NOON)
        self.assertGreater(crown - sky, 4, "the fair cloud is white above")
        self.assertGreater(sky - foot, 4, "and grey below")
        sky, crown, foot = on_its_sky("rain", "raincloud", NOON)
        self.assertGreater(sky - crown, 6, "the rain's cloud is a step darker than its sky")
        self.assertGreater(crown - foot, 6, "and darker still where the rain falls from")
        for weather, cloud in (("cloudy", "cloud"), ("rain", "raincloud")):
            sky, crown, _ = on_its_sky(weather, cloud, NIGHT)
            self.assertGreater(crown - sky, 5, f"at night {cloud} catches a little light")


if __name__ == "__main__":
    unittest.main()
