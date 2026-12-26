#!/usr/bin/env python3
"""Tests for tools/coast/ink.py: its zones, inks, veils and places are the app's (`SceneInkTable`, `SceneInk`, `SceneCoastLayout`,
`SceneNotebookHandle`, read from their files), and it finds what it should: the line on the grass holds 4.5:1 at the worst place there is,
and would not without its veil.

    python3 -I tools/coast/tests/test_ink.py
"""
from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent))
import ink  # noqa: E402

SOURCES = ROOT / "Sources"


def turns() -> dict[str, tuple[float, list[tuple[float, float]]]]:
    """`SceneInkTable.turn`: the case's pattern -> the flip and the veil's points."""
    text = (SOURCES / "AppPresentation" / "Scene" / "SceneInkTable.swift").read_text()
    found = {}
    for patterns, flip, veil in re.findall(r"case (\([^:]*?(?::[^:)]*\)[^:]*)*):\s*Turn\(flip: ([\d.]+), veil: \[(.*?)\]\)", text, re.S):
        points = [(float(a), float(b)) for a, b in re.findall(r"\(([\d.]+), ([\d.]+)\)", veil)]
        for pattern in re.split(r",\s*(?=\()", patterns):
            found[pattern] = (float(flip), points)
    return found


class CopyTests(unittest.TestCase):
    def test_the_zones_are_the_apps(self):
        swift = turns()
        home = ink.home.ZONES
        self.assertEqual(swift, {
            "(.coast, .skyTop)": ink.ZONES["sky top"],
            "(.coast, .sentence)": ink.ZONES["sentence"],
            "(.coast(knowsRoad: true), .ground)": ink.ZONES["grass"],
            "(.coastCloseUp, .skyTop)": ink.ZONES["close-up sky top"],
            "(.coastCloseUp, .skyFoot)": ink.ZONES["close-up sky foot"],
            "(_, .skyTop)": home["sky top"],
            "(_, .sentence)": home["sky top"],
            "(_, .skyFoot)": home["sky foot"],
            "(_, .ground)": home["ground"],
        })
        self.assertEqual(ink.ZONES["ground"], home["ground"])

    def test_the_inks_and_the_veils_are_the_apps(self):
        text = (ROOT / "App" / "Home" / "Scene" / "SceneInk.swift").read_text()

        def hexes(pattern: str) -> list[tuple[int, int, int]]:
            return [tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) for value in re.search(pattern, text).groups()]
        self.assertEqual(hexes(r"isGrass\(zone, on: picture\) \? 0x(\w{6}) : chalk \? 0x(\w{6}) : 0x(\w{6})"),
                         [tuple(tone) for tone in (ink.VEIL_GRASS, ink.home.VEIL_NIGHT, ink.home.VEIL_DAY)])
        for case, inks in (("false, false, false", ink.home.SKY_DAY), ("false, true, false", ink.home.SKY_NIGHT),
                           ("true, false, false", ink.home.GROUND_DAY), ("true, true, false", ink.home.GROUND_NIGHT)):
            self.assertEqual(hexes(rf"case \({case}\): \(0x(\w{{6}}), 0x(\w{{6}})\)"), [tuple(one) for one in inks], case)
        reach, blur = re.search(r"\.padding\(-(\d+)\)\s*\.blur\(radius: (\d+)\)", text).groups()
        self.assertEqual((ink.VEIL_REACH, ink.VEIL_BLUR), (int(reach), int(blur)))

    def test_the_places_are_the_apps(self):
        handle = (SOURCES / "SceneRendering" / "SceneNotebookHandle.swift").read_text()
        layout = (SOURCES / "SceneRendering" / "SceneCoastLayout.swift").read_text()
        self.assertEqual(float(re.search(r"let roadDepth: \w+ = ([\d.]+)", handle).group(1)), ink.ROAD_DEPTH)
        self.assertEqual(float(re.search(r"let overLantern: \w+ = ([\d.]+)", layout).group(1)), ink.OVER_LANTERN)

    def test_the_dashes_are_the_apps(self):
        layout = (SOURCES / "SceneRendering" / "SceneCoastLayout.swift").read_text()
        found = [float(re.search(rf"let {name}: Double = ([\d.]+)", layout).group(1)) for name in ("dashesTurn", "dashesStrength")]
        self.assertEqual(found, [ink.DASHES_TURN, ink.DASHES_STRENGTH])
        inks = [re.search(rf"let {name}: UInt32 = 0x(\w{{6}})", layout).group(1) for name in ("ink", "chalk")]
        self.assertEqual([tuple(bytes.fromhex(one)) for one in inks], [tuple(ink.home.GROUND_DAY[0]), tuple(ink.home.GROUND_NIGHT[0])])


class MeasureTests(unittest.TestCase):
    def test_the_line_on_the_grass_needs_its_veil(self):
        # By day, on the level road of the largest phone: the highest place under the grabber lies nearest the path.
        size, (top, bottom) = (440, 956), ink.SCREENS[(440, 956)]
        layout = ink.scene_picture.Layout(size, "appScreen", 0, composition="fullScreen", bottom_inset=bottom)
        line = next(ink.on_the_grass(layout, "clear", True, "440 x 956", ink.scene_picture.foot_top(size[1], bottom)))
        noon = ink.sky_times.daylight(720)
        inks, tone, strength = ink.ink_for(line.zone, noon["night"])
        pixels = line.lit(noon)
        self.assertGreaterEqual(line.least(pixels, inks[0], tone, strength), 4.5)
        self.assertLess(line.least(pixels, inks[0], tone, 0), 3)

    def test_the_dashes_are_seen_at_every_hour(self):
        self.assertGreaterEqual(min(ink.least_of_the_dashes(one, light) for one in ink.beside_the_dashes() for light in ink.moments()), 3)
        # A pencil on its way from the day's ink to the night's chalk goes through the gray of the path itself.
        path = next(ink.beside_the_dashes()).lit(ink.sky_times.daylight(1125))
        mixed = sum(np.array(one[0], np.float32) for one in (ink.home.GROUND_DAY, ink.home.GROUND_NIGHT)) / 2
        self.assertLess(float(ink.ratio(path, mixed).min()), 1.5)

    def test_the_lighthouse_counts(self):
        # By night the pale tower is the lightest thing behind a page's name: the place it stands at is among those measured.
        layout = ink.scene_picture.Layout(ink.home.HEADER, "appScreen", 0, (0, 0, 0, 0), composition="closeChild")
        close = ink.on_the_sky(layout, "clear", ink.HEADERS["closeChild"][1]["page close"], "closeChild: page close", "")
        night = close.lit(ink.sky_times.daylight(1320))
        inks, tone, _ = ink.ink_for(close.zone, 1)
        each = ink.ratio(night, inks[0])
        self.assertGreater(each.max() - each.min(), 5, "no place differs from another")
        self.assertLess(close.least(night, inks[0], tone, 0), 4.6)


if __name__ == "__main__":
    unittest.main()
