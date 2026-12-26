#!/usr/bin/env python3
"""Tests for tools/coast/ink.py: its zones, inks, veils and places are the app's (`SceneInkTable`, `SceneInk`, `SceneHomeOverlay`,
`SceneCoastLayout`, `SceneNotebookHandle`, read from their files), and it finds what it should: the line on the grass holds 4.5:1 at the
worst place there is and would not without its veil, nor words over the sea on the sentence's; the date's worst minute is where its
neighbour's veil lies over it; a focus session's line is seen in the ink it has and not in the other.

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
            "(.coast, .sentenceLow)": ink.ZONES["sentence low"],
            "(.coast(knowsRoad: true), .ground)": ink.ZONES["grass"],
            "(.coastCloseUp, .skyTop)": ink.ZONES["close-up sky top"],
            "(.coastCloseUp, .skyFoot)": ink.ZONES["close-up sky foot"],
            "(_, .skyTop)": home["sky top"],
            "(_, .sentence)": home["sky top"],
            "(_, .sentenceLow)": home["sky top"],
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
        marks = [float(re.search(rf"static let {name}: CGFloat = ([\d.]+)", handle).group(1))
                 for name in ("markLift", "leastInset", "captionLift", "noteMargin", "targetHeight")]
        icon = float(re.search(r"static let marginIcon: CGFloat = ([\d.]+)",
                               (ROOT / "Shared" / "Notebook" / "NotebookMetrics.swift").read_text()).group(1))
        self.assertEqual(marks[:3], [ink.MARK_LIFT, ink.LEAST_INSET, ink.CAPTION_LIFT])
        self.assertEqual((icon, marks[3] + (marks[4] - icon) / 2), (ink.MARK, ink.MARK_EDGE))
        view = (ROOT / "App" / "Home" / "Scene" / "SceneNotebookHandleView.swift").read_text()
        self.assertEqual(float(re.search(r"static let strength: Double = ([\d.]+)", view).group(1)), ink.GRIP_STRENGTH)
        self.assertEqual(tuple(map(int, re.search(r"gripSize = CGSize\(width: (\d+), height: (\d+)\)", handle).groups())), ink.GRIP)

    def test_homes_column_is_the_apps(self):
        overlay = (ROOT / "App" / "Home" / "Scene" / "SceneHomeOverlay.swift").read_text()
        table = (SOURCES / "AppPresentation" / "Scene" / "SceneInkTable.swift").read_text()
        above = int(re.search(r"let columnTop: CGFloat = (\d+)", overlay).group(1))
        column = re.search(r"private func column\(.*?\n    }\n", overlay, re.S).group(0)
        self.assertIn("let isLarge: Bool = dynamicTypeSize > .large", column)
        self.assertIn("SceneInkTable.sentence(on: ink.picture, reach: Double(reach), isLarge: isLarge)", column)
        self.assertIn("let dated: SceneInk.Words = isLarge ? said : inkWords(ink, .skyTop, plan)", column)
        self.assertIn(".sceneVeil(isOneBlock ? said : said.unveiled)", column)
        air = int(re.search(r"VStack\(alignment: \.leading, spacing: (\d+)\)", column).group(1))
        self.assertEqual(ink.DATE_ROW, (above, above + 44))
        self.assertEqual(ink.WORDS_ROW, (above + 44 + air, float(re.search(r"let sentenceReach: Double = (\d+)", table).group(1))))

    def test_the_lowest_words_are_the_apps(self):
        # `SceneTextColumnTests` finds them again from the figure's own reach, on the screens and with the insets there.
        text = (ROOT / "Tests" / "SceneRenderingTests" / "SceneTextColumnTests.swift").read_text()
        rows = re.search(r"static let lowest: .*?= \[(.*?)\n    \]", text, re.S).group(1)
        found = {(int(w), int(h)): (int(bottom), int(word))
                 for w, h, bottom, word in re.findall(r"\(CGSize\(width: (\d+), height: (\d+)\), (\d+), (\d+)\)", rows)}
        self.assertEqual(found, {size: (ink.SCREENS[size][1], ink.LOWEST[size]) for size in ink.SCREENS})

    def test_the_lines_are_the_apps(self):
        layout = (SOURCES / "SceneRendering" / "SceneCoastLayout.swift").read_text()
        found = [float(re.search(rf"let {name}: Double = ([\d.]+)", layout).group(1))
                 for name in ("dashesTurn", "dashesStrength", "trackTurn", "paleTrackTurn")]
        self.assertEqual(found, [ink.DASHES_TURN, ink.DASHES_STRENGTH, ink.TRACK_TURN[True], ink.TRACK_TURN[False]])
        metrics = (SOURCES / "SceneRendering" / "SceneLayoutMetrics.swift").read_text()
        found = [float(re.search(rf"let {name}: CGFloat = ([\d.]+)", metrics).group(1)) for name in ("trackMinLengthFraction", "trackOffsetFraction")]
        self.assertEqual(found, [ink.TRACK_LENGTH, ink.TRACK_UNDER])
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
        self.assertGreaterEqual(line.least(noon, pixels, inks[0], tone, strength), 4.5)
        self.assertLess(line.least(noon, pixels, inks[0], tone, 0), 3)

    def test_the_marks_at_the_foot_need_no_veil(self):
        # At noon, on the brightest grass: in the chalk as it is they hold 4:1, at the half of it the grabber had they would not hold 2.5.
        size, (_, bottom) = (402, 874), ink.SCREENS[(402, 874)]
        noon = ink.sky_times.daylight(720)
        for one in ink.marks(ink.home_layouts(size, bottom)["gentle"], "clear", True, "", bottom):
            chalk, pixels = np.array(ink.ink_for(one.zone, noon["night"])[0][0], np.float32), one.lit(noon)
            self.assertGreaterEqual(float(ink.ratio(pixels, chalk).min()), 4)
            self.assertLess(float(ink.ratio(pixels, pixels * 0.5 + chalk * 0.5).min()), 2.5)

    def test_words_over_the_sea_need_a_veil_of_their_own(self):
        # At 5:33 in the morning, on the line over the figure's head (12 pt further from the sea since he is drawn larger, 26 December 2026:
        # on the sentence's veil it stood at 2.4:1 until then).
        size, (top, bottom) = (402, 874), ink.SCREENS[(402, 874)]
        layout = ink.home_layouts(size, bottom)["gentle"]
        lowest = [one for one in ink.the_column(layout, "clear", top, ink.LOWEST[size]) if one.zone == "sentence low"][0]
        dawn = ink.sky_times.daylight(333)
        pixels = lowest.lit(dawn)
        with_its_own, with_the_sentences = (lowest.least(dawn, pixels, inks[0], tone, strength)
                                         for inks, tone, strength in (ink.ink_for(zone, dawn["night"]) for zone in ("sentence low", "sentence")))
        self.assertGreaterEqual(with_its_own, 4.5)
        self.assertLess(with_the_sentences, 3.2)

    def test_a_date_set_large_needs_the_low_words_ink(self):
        # Over a landing card it is no block with the words, and in the largest type it comes down three lines, 157 pt.
        size, (top, bottom) = (320, 568), ink.SCREENS[(320, 568)]
        row = (0, top + 2, size[0], top + 162)
        date = ink.on_the_sky(ink.home_layouts(size, bottom)["gentle"], None, (22, top + 126, 260, top + 162), "home: date", "", row)
        dusk = ink.sky_times.daylight(1115)
        inks, tone, strength = ink.ink_for("sentence low", dusk["night"])
        self.assertGreaterEqual(date.least(dusk, date.lit(dusk), inks[0], tone, strength), 4.5)
        inks, tone, strength = ink.ink_for("sky top", dusk["night"])
        self.assertLess(date.least(dusk, date.lit(dusk), inks[0], tone, strength), 3)

    def test_the_words_veil_lies_over_the_date(self):
        size, (top, bottom) = (402, 874), ink.SCREENS[(402, 874)]
        date = next(ink.the_column(ink.home_layouts(size, bottom)["gentle"], "rain", top, ink.LOWEST[size]))
        dawn = ink.sky_times.daylight(348)
        inks, tone, strength = ink.ink_for(date.zone, dawn["night"])
        together = date.least(dawn, date.lit(dawn), inks[1], tone, strength)
        self.assertGreaterEqual(together, 4.5)
        date.neighbour = None
        self.assertGreater(date.least(dawn, date.lit(dawn), inks[1], tone, strength), together + 0.5)

    def test_a_focus_sessions_line_is_seen_in_its_ink(self):
        noon, night = ink.sky_times.daylight(720), ink.sky_times.daylight(1320)
        line = ink.under_the_track(ink.home_layouts((402, 874), 34)["flat"], "clear", True, "")
        for light, other in ((noon, ink.home.GROUND_NIGHT), (night, ink.home.GROUND_DAY)):
            self.assertGreaterEqual(ink.of_the_track(line, light, True), 3)
            self.assertLess(float(np.median(ink.contrasts(line.lit(light), other[0]))), 2.2)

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
        self.assertLess(close.least(ink.sky_times.daylight(1320), night, inks[0], tone, 0), 4.6)


if __name__ == "__main__":
    unittest.main()
