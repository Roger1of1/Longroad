#!/usr/bin/env python3
"""The ink of the words that stand on the coast (25 December 2026, D-UI-27; docs/plans/2026-12-25-coast-and-pages.md, section 3.3): is it
4.5:1 or better behind every word, wherever the road is?

    python3 tools/coast/ink.py [--min 4.5]        # measures; fails when a word falls under it
    python3 tools/coast/ink.py --fit ZONE         # the veil a zone needs at each share of the night, for ZONES below and `SceneInkTable`

It holds the inks of `tools/watercolor-art/check_scene_ink.py` (`SceneInk` in the app; that check measures the same words over the painted
sky and hill) against the baked pictures (`App/Coast`), laid as `SceneCoastLayout` and `WatercolorCoast` lay them:

- on the scene Home, on six screens and the four roads: the date, the verdict and the line under it on the bay's sky, each with its
  neighbour's veil where that reaches it; the same words set large or low (`SceneInkTable.Zone.sentenceLow`), from the safe top down to
  the figure's head; the line that says the picture can be touched, on the grass, at every height the rule lets it stand at
  (`SceneNotebookHandle.place`), on a pale road too;
- at the top of the pages behind Home's picture (402 x 196 pt), the words check_scene_ink.py lists for them (`HEADERS`): the page's name, a
  sample day's stamp and the close button over the road, over the person near and seated and over the sky; and over the sky the words of
  the three stretches of the day.

In the three weathers and with the energy not known (a pale bay), at noon, at night and every 3 minutes of the evening's and the morning's
fall. The coast moves behind the words as he walks, so each is measured all along its layer, from one end of the art to the other, the
lighthouse behind it too, and the worst place counts: WCAG 2.x contrast at the 5th percentile of the pixels behind the word, under its
veil as the app draws it, which is blurred and so weaker at the words' edges (`sceneVeil`).

What is no word is held to 3:1, in the same lights: the grabber and the quick note's mark on the grass (on a pale road the grabber to
2.5:1: there the note's mark and the header's are the ones that have to be seen); the dashes along a road that is not known against the pale path beside
them (`SceneCoastLight.dashes`), and a focus session's line against half of what it lies on, the grass and the sand between its tufts
(`SceneCoastLight.track`).

The scale of the layers comes from Python's copy of the app's layout (`scene_picture.Layout`), so no Swift is needed. Python with numpy
and Pillow; about three minutes.
"""
from __future__ import annotations

import argparse
import math
import sys
from collections.abc import Iterator
from functools import lru_cache
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "tools" / "watercolor-art"))
sys.path.insert(0, str(HERE))
import check_scene_ink as home  # noqa: E402
import probe  # noqa: E402
import render_sky_times as sky_times  # noqa: E402
import scene_picture  # noqa: E402

# The coast's zones (`SceneInkTable`): the night's share at which the words turn to chalk, and how strong the veil behind them is at each
# share (`--fit` finds what each needs). On Home (`Picture.coast`) the words on a pale road's grass keep the painted hill's ("ground").
ZONES = {
    "sky top": (0.33, [(0.0, 0.08), (0.14, 0.08), (0.22, 0.26), (0.3, 0.47), (0.33, 0.52), (0.35, 0.42), (0.4, 0.34), (0.45, 0.25), (0.5, 0.1),
                       (0.55, 0.02), (1.0, 0.02)]),
    "sentence": (0.46, [(0.2, 0.0), (0.26, 0.13), (0.3, 0.3), (0.35, 0.44), (0.4, 0.55), (0.46, 0.67), (0.55, 0.52), (0.6, 0.39), (0.65, 0.2),
                        (0.7, 0.0)]),
    "sentence low": (0.46, [(0.13, 0.0), (0.21, 0.29), (0.26, 0.43), (0.35, 0.63), (0.4, 0.7), (0.46, 0.78), (0.56, 0.78), (0.6, 0.74),
                            (0.65, 0.67), (0.7, 0.58), (0.74, 0.47), (0.88, 0.0)]),
    "grass": (0.0, [(0.0, 0.57), (0.1, 0.42), (0.2, 0.34), (0.3, 0.25), (0.4, 0.14), (0.5, 0.0)]),
    "ground": home.ZONES["ground"],
    # At the top of a page (`Picture.coastCloseUp`).
    "close-up sky top": (0.4, [(0.05, 0.0), (0.1, 0.09), (0.18, 0.24), (0.26, 0.4), (0.3, 0.46), (0.4, 0.57), (0.45, 0.49), (0.55, 0.36),
                               (0.6, 0.26), (0.65, 0.15), (0.7, 0.09), (1.0, 0.09)]),
    "close-up sky foot": (0.63, [(0.28, 0.0), (0.35, 0.11), (0.45, 0.24), (0.6, 0.42), (0.63, 0.46), (0.65, 0.41), (0.7, 0.31), (0.74, 0.19),
                                 (0.78, 0.05), (0.8, 0.0)]),
}
# The words under the date are a zone of their own on the coast, and another where they are set large or low (`SceneInkTable.Zone`).
ZONE_OF = home.ZONE_OF | {"verdict": "sentence", "why": "sentence", "words set large or low": "sentence low"}
# Home's column at the usual text size (`SceneHomeOverlay.column`), points under the safe top: the row of the date and, 8 pt under it, the
# words down to where their own turn is held to (`SceneInkTable.sentenceReach`); and the place of each word in them.
REACH = 190
DATE_ROW, WORDS_ROW = (2, 46), (54, REACH)
COLUMN = {"date": (22, 8, 260, 34), "verdict": (22, 60, 374, 134), "why": (22, 134, 342, REACH)}
VEIL_GRASS = (0x16, 0x33, 0x2C)                          # SceneInk: behind the chalk on the grass
# SceneCoastLight.dashesTurn and .dashesStrength; a line's least contrast (WCAG 1.4.11).
DASHES_TURN, DASHES_STRENGTH, LINE, PALE_GRIP = 0.62, 0.6, 3.0, 2.5
# SceneCoastLight.trackTurn and .paleTrackTurn; SceneLayoutMetrics.trackMinLengthFraction and .trackOffsetFraction; the line is 4 pt thick.
TRACK_TURN, TRACK_LENGTH, TRACK_UNDER, TRACK_EDGE = {True: 0.3, False: 0.55}, 0.9, 0.16, 3.5
CHILD = 196                                              # his height on the 402 x 874 pt Home, which the art's unit is a share of
ROAD_DEPTH = 0.21                                        # SceneNotebookHandle.roadDepth
OVER_LANTERN = 8                                         # SceneCoastLayout.overLantern
CAPTION = (219.1, 19.8)                                  # the line alone, 16.5 pt; over the grabber it is smaller
# `SceneNotebookHandle` on an ordinary day: from the bottom inset (at least LEAST_INSET) up to the marks' middle, and from there up to the
# foot of the line; the grabber, and the quick note's mark as large as it is drawn (`NotebookMetrics.marginIcon`), with what lies between
# it and the screen's edge.
MARK_LIFT, LEAST_INSET, CAPTION_LIFT, GRIP, MARK, MARK_EDGE = 28, 14, 25, (36, 5), 24, 14 + 10
GRIP_STRENGTH = 0.8                                      # SceneNotebookHandleView.strength: the grabber's share of the ink
# The screens of `SceneNotebookHandleTests`: their top and bottom insets.
SCREENS = {
    (320, 568): (20, 0), (375, 667): (20, 0), (390, 844): (47, 34), (402, 874): (62, 34), (430, 932): (59, 34), (440, 956): (62, 34),
}
# The lowest a word of the column can stand on them, whoever is on the road and wherever (`SceneTextColumnTests`).
LOWEST = {(320, 568): 230, (375, 667): 302, (390, 844): 403, (402, 874): 425, (430, 932): 453, (440, 956): 465}
WEATHERS = ("clear", "cloudy", "rain", None)             # None: the energy not known, a pale bay
# The grown-ups' close-ups stand on another height of the bay than the child's, with the same words on it.
HEADERS = home.HEADERS | {composition: home.HEADERS["closeChild"] for composition in ("closeMiddle", "closeOld")}
STEP = 5                                                 # from one measured pixel to the next (points; half of it down)
ALONG = 60                                               # from one place of the art to the next (points)
ROW = 36                                                 # one line of the sentence (points)
VEIL_REACH, VEIL_BLUR = 10, 12                           # sceneVeil: how far its shape reaches over the words, and its blur (points)


@lru_cache(maxsize=None)
def moments() -> list[dict]:
    """The lights the words are read in: noon, night, and every 3 minutes between."""
    seen, lights = set(), []
    for minute in home.LIGHTS.values():
        light = sky_times.daylight(minute)
        key = (round(light["night"], 4), round(light["glow"], 4), light["dawn"])
        if key not in seen:
            seen.add(key)
            lights.append(light)
    return lights


def ink_for(zone: str, night: float):
    """`SceneInk.words(in:)` on the coast: the inks, and the veil's tone and strength. While the night falls or lifts the quieter words are
    in the main ink too, and at every hour where they are set large or low (`SceneInkTable.usesMainInkOnly`)."""
    flip, table = ZONES[zone]
    chalk = night >= flip
    day, dark = zone_inks(zone)
    inks = dark if chalk else day
    tone = VEIL_GRASS if zone == "grass" else home.VEIL_NIGHT if chalk else home.VEIL_DAY
    quieter = night in (0, 1) and zone != "sentence low"
    return inks if quieter else inks[:1] * 2, tone, float(np.interp(night, [p[0] for p in table], [p[1] for p in table]))


def zone_inks(zone: str) -> tuple:
    return (home.GROUND_DAY, home.GROUND_NIGHT) if zone in ("grass", "ground") else (home.SKY_DAY, home.SKY_NIGHT)


def contrasts(pixels: np.ndarray, ink) -> np.ndarray:
    """The contrast of `ink`, one colour or one for each pixel, on `pixels` (places x pixels x 3)."""
    behind, front = home.luminance(pixels), home.luminance(np.array(ink, np.float32))
    return (np.maximum(behind, front) + 0.05) / (np.minimum(behind, front) + 0.05)


def ratio(pixels: np.ndarray, ink) -> np.ndarray:
    """The contrast of `ink` on `pixels` at the 5th percentile, for each place."""
    return np.percentile(contrasts(pixels, ink), 5, axis=-1)


def laid_over(colours: np.ndarray, tone, share: np.ndarray) -> np.ndarray:
    """A veil of `tone` over `colours`, as strong as `share` says at each pixel."""
    return colours * (1 - share[:, None]) + np.array(tone, np.float32) * share[:, None]


def veiled(x: np.ndarray, y: np.ndarray, box) -> np.ndarray:
    """How much of its veil's strength each pixel behind the words of `box` gets, rows then columns: a shape `VEIL_REACH` larger, blurred."""
    def along(v: np.ndarray, start: float, end: float) -> np.ndarray:
        soft = VEIL_BLUR * math.sqrt(2)
        return np.array([(math.erf((at - start + VEIL_REACH) / soft) + math.erf((end + VEIL_REACH - at) / soft)) / 2 for at in v], np.float32)
    return (along(y, box[1], box[3])[:, None] * along(x, box[0], box[2])[None, :]).ravel()


class Held:
    """A word's pixels all along the art, by day and by night, and how the light changes them."""

    def __init__(self, name: str, zone: str, inks: int, day: np.ndarray, night: np.ndarray, veil: np.ndarray, where: str,
                 weather: str | None, down: np.ndarray | None = None, twilight: dict | None = None, neighbour: tuple | None = None):
        """`inks`: how many of its zone's inks the word is set in. `day`, `night`: places x pixels x 3; `veil`: `veiled` of each pixel. On
        the sky, `down`: each pixel's height in the picture (a share of it), and how the light falls there (`laid`); on the ground None:
        it passes from one picture to the other as a whole. `neighbour`: the veil of the words over or under it where it reaches these: its
        zone, `veiled` of each pixel, and whether it is drawn after the word and so lies over it too."""
        self.name, self.zone, self.inks, self.day, self.night, self.veil = name, zone, inks, day, night, veil
        self.where, self.weather, self.down, self.twilight, self.neighbour = where, weather, down, twilight, neighbour

    def lit(self, light: dict) -> np.ndarray:
        """The pixels in `light` (`WatercolorCoast.bay`, `.strip`)."""
        glow = light["glow"] * (sky_times.GLOW_SHARE[self.weather] if self.weather else 1)
        if self.down is None:
            pixels = self.day * (1 - light["night"]) + self.night * light["night"]
            warmth = np.array(sky_times.HILL_GLOW, np.float32) / 255
            return pixels * (1 - glow * sky_times.HILL_GLOW_SHARE * (1 - warmth))
        pixels = self.day
        if light["night"] > 0:
            stops = sky_times.night_stops(light["night"], self.twilight["nightBand"])
            fallen = probe.fallen(self.down, self.twilight, stops)[:, None]
            pixels = self.day * (1 - fallen) + self.night * fallen
        evening = probe.evening(self.down, self.twilight, light["dawn"]) / 255
        return pixels * (1 - glow * (1 - evening))

    def least(self, light: dict, pixels: np.ndarray, ink, tone, strength: float) -> float:
        """The word's least contrast in `light` on `pixels` (`lit`), under a veil of its own and its neighbour's."""
        word, covers = np.array(ink, np.float32), False
        if self.neighbour:
            zone, reach, covers = self.neighbour
            _, other, much = ink_for(zone, light["night"])
        if self.neighbour and not covers:
            pixels = laid_over(pixels, other, much * reach)
        pixels = laid_over(pixels, tone, strength * self.veil)
        if covers:
            pixels, word = laid_over(pixels, other, much * reach), laid_over(word[None], other, much * reach)
        return float(ratio(pixels, word).min())


# -- where the words stand ---------------------------------------------------------------------------------------------------

def unit(layout) -> float:
    """One unit of the art, in points (None: where the child stands `CHILD` points tall)."""
    return (layout.figure_height if layout else CHILD) * probe.table()["unit"] / CHILD


def laid(layout) -> tuple[float, dict]:
    """The height of the bay's top (points), and how the light falls on it (shares of the picture's height): `SceneCoastLayout`'s, on
    Home and at the top of a page (`probe.py check` holds this copy to it)."""
    bay, one = probe.table()["layers"]["bay"], unit(layout)
    hangs = layout.composition == "fullScreen"
    top = 0.0 if hangs else min(max(layout.ground_point(0.5)[1] - bay["overGround"] * one, OVER_LANTERN - bay["lantern"] * one), 0.0)
    horizon = min(max((top + bay["horizon"] * one) / layout.size[1], 0.05), 1.0)
    if hangs:
        return top, {"horizon": horizon, "rose": horizon + 0.35 * (1 - horizon), "violet": 1, "nightTo": horizon,
                     "nightBand": sky_times.NIGHT_BAND}
    return top, {"horizon": horizon, "rose": min(horizon + 0.05, 1), "violet": min(horizon + 0.15, 1), "nightTo": 1, "nightBand": 1.5}


def on_the_sky(layout, weather: str | None, region, name: str, where: str, box=None, neighbour: tuple | None = None) -> Held:
    """The words in `region` (points) on the bay's sky, at every place of the bay. `box`: what their veil lies behind, when it is more.
    `neighbour`: the zone, the box and `Held`'s order of the veil beside theirs."""
    x0, y0, x1, y1 = region
    layer, one, height = probe.table()["layers"]["bay"], unit(layout), layout.size[1]
    top, twilight = laid(layout)
    pictures = [np.asarray(probe.art("bay", light)[0].convert("RGB"), np.float32) for light in names(weather, "bay")]
    across = pictures[0].shape[1] / (layer["length"] * one)
    down = pictures[0].shape[0] / (layer["depth"] * one)
    y = np.arange(y0 + 0.5, y1, STEP / 2)
    x = np.arange(0.5, x1 - x0, STEP)
    rows = np.clip(((y - top) * down).astype(int), 0, pictures[0].shape[0] - 1)
    starts = np.arange(0, layer["length"] * one, ALONG)
    # The copies are mirrored in turn, so running on past the art's end is running back into it.
    columns = ((starts[:, None] + x[None, :]) * across).astype(int)
    last = pictures[0].shape[1] - 1
    columns = np.where(columns > last, 2 * last - columns, columns)
    day, night = (picture[rows[None, :, None], columns[:, None, :]].reshape(len(starts), -1, 3) for picture in pictures)
    word = name.split(": ")[1]
    zone = ZONE_OF[word] if layout.composition == "fullScreen" else f"close-up {ZONE_OF[word]}"
    beside = neighbour and (neighbour[0], veiled(x + x0, y, neighbour[1]), neighbour[2])
    return Held(name, zone, 1 if word in home.FIRST_INK_ONLY or zone == "sentence low" else 2, day, night, veiled(x + x0, y, box or region),
                where, weather, np.repeat(y, len(x)) / height, twilight, beside)


def the_column(layout, weather: str | None, top: float, lowest: float) -> Iterator[Held]:
    """Home's words under the status bar, `top` its height: at the usual text size, and set large or low."""
    width, where = layout.size[0], f"{layout.size[0]} x {layout.size[1]}"
    row, words = ((0, top + start, width, top + end) for start, end in (DATE_ROW, WORDS_ROW))
    for name, (x0, y0, x1, y1) in COLUMN.items():
        region = (x0, top + y0, min(x1, width - 28), top + y1)
        # The words are drawn after the date, so their veil's edge lies over its last pixels; the date's lies under theirs.
        box, neighbour = (row, ("sentence", words, True)) if name == "date" else (words, ("sky top", row, False))
        yield on_the_sky(layout, weather, region, f"home: {name}", where, box, neighbour)
    # Set large or low they scroll: any line can stand anywhere from the safe top down to the figure's head, and be the first or the last
    # of them, at the edge of their veil.
    for foot in (*np.arange(lowest, top + ROW, -ROW), top + ROW):
        region = (22, foot - ROW, width - 28, foot)
        yield on_the_sky(layout, weather, region, "home: words set large or low", where, (0, foot - ROW, width, foot))


def on_the_grass(layout, weather: str, knows_road: bool, where: str, foot: float) -> Iterator[Held]:
    """The line on the grass at every height it can stand at, over every place of the grass."""
    width, height = CAPTION
    left = (layout.size[0] - width) / 2
    under = max(layout.ground_y(left), layout.ground_y(left + width)) + ROAD_DEPTH * layout.figure_height
    name = "home: the line on the grass" if knows_road else "home: the line on the pale grass"
    for top in np.arange(under, foot - height, 8):
        yield grass(layout, weather, knows_road, where, name, (left, top, left + width, top + height))


def grass(layout, weather: str, knows_road: bool, where: str, name: str, region) -> Held:
    """What stands in `region` (points) on the grass in front of the road, over every place of the grass."""
    x0, y0, x1, y1 = region
    layer, one = probe.table()["layers"]["bank"], unit(layout)
    pictures = [np.asarray(probe.art("bank", light)[0], np.float32) for light in names(weather, "bank", knows_road)]
    across = pictures[0].shape[1] / (layer["length"] * one)
    down = pictures[0].shape[0] / (layer["depth"] * one)
    x = np.arange(x0 + 0.5, x1, min(STEP, (x1 - x0) / 5))
    y = np.arange(y0 + 0.5, y1, min(STEP / 2, (y1 - y0) / 5))
    starts = np.arange(0, layer["length"] * one, ALONG)
    # A pixel's place in the leaning strip: straight down from its top edge.
    deep = y[:, None] - (np.array([layout.ground_y(at) for at in x]) + layer["edge"] * one)[None, :]
    rows = np.clip((deep * down).astype(int), 0, pictures[0].shape[0] - 1)
    columns = ((starts[:, None] + x[None, :]) * across).astype(int) % pictures[0].shape[1]
    day, night = (picture[rows[None], columns[:, None, :]].reshape(len(starts), -1, 4) for picture in pictures)
    if min(day[..., 3].min(), night[..., 3].min()) < 250:
        raise SystemExit(f"ink: the path shows through the grass behind what stands there, {where}")
    return Held(name, "grass" if knows_road else "ground", 1, day[..., :3], night[..., :3], veiled(x, y, region), where, weather)


def marks(layout, weather: str, knows_road: bool, where: str, bottom: float) -> Iterator[Held]:
    """The grabber and the quick note's mark, on their one line at the foot."""
    width, height = layout.size
    middle = height - max(bottom, LEAST_INSET) - MARK_LIFT
    on = "the grass" if knows_road else "the pale grass"
    grip, mark = ((x, middle - tall / 2, x + wide, middle + tall / 2)
                  for x, wide, tall in ((width / 2 - GRIP[0] / 2, *GRIP), (width - MARK_EDGE - MARK, MARK, MARK)))
    yield grass(layout, weather, knows_road, where, f"home: the grabber on {on}", grip)
    yield grass(layout, weather, knows_road, where, f"home: the quick note's mark on {on}", mark)


def the_marks() -> dict[str, tuple[float, str]]:
    """The marks' least contrast on known and on pale grass, and where. No veil lies behind them."""
    least: dict[str, tuple[float, str]] = {}
    for (width, height), (_, bottom) in SCREENS.items():
        for slope, layout in home_layouts((width, height), bottom).items():
            where = f"{width} x {height}, {slope}"
            for one in (each for weather in WEATHERS[:3] for each in marks(layout, weather, True, where, bottom)):
                keep_the_least(least, one)
            if slope == "gentle":                        # a road not known is level, and pale in every weather
                for one in marks(layout, "clear", False, where, bottom):
                    keep_the_least(least, one)
    return least


def keep_the_least(least: dict[str, tuple[float, str]], one: Held) -> None:
    strength = GRIP_STRENGTH if "grabber" in one.name else 1
    for light in moments():
        pixels, ink = one.lit(light), np.array(ink_for(one.zone, light["night"])[0][0], np.float32)
        found = (float(ratio(pixels, pixels * (1 - strength) + ink * strength).min()), said(one, light))
        name = one.name.removeprefix("home: ")
        least[name] = min(least.get(name, found), found)


def dashes(night: float) -> tuple[tuple[int, int, int], float]:
    """`SceneCoastLight.dashes`: their ink, and how strong their stroke is."""
    away = (DASHES_TURN - night) / DASHES_TURN if night < DASHES_TURN else (night - DASHES_TURN) / (1 - DASHES_TURN)
    return (home.GROUND_DAY if night < DASHES_TURN else home.GROUND_NIGHT)[0], 1 - (1 - DASHES_STRENGTH) * away


def beside_the_dashes() -> Iterator[Held]:
    """The pale path from a point over the line he walks on to a point under it, all along its art."""
    layer = probe.table()["layers"]["path"]
    pictures = [np.asarray(probe.art("path", light)[0].convert("RGB"), np.float32) for light in names(None, "path", False)]
    down = pictures[0].shape[0] / layer["depth"]
    rows = slice(*(round((at / unit(None) - layer["edge"]) * down) for at in (-1, 1)))
    day, night = (picture[rows, ::3].reshape(1, -1, 3) for picture in pictures)
    for weather in WEATHERS:
        yield Held("home: the dashes", "", 1, day, night, np.zeros(day.shape[1], np.float32), "a road not known", weather)


def least_of_the_dashes(one: Held, light: dict) -> float:
    """The dashes' least contrast with the path beside them in `light`."""
    pixels = one.lit(light)
    ink, strength = dashes(light["night"])
    return float(ratio(pixels, pixels * (1 - strength) + np.array(ink, np.float32) * strength).min())


def under_the_track(layout, weather: str, knows_road: bool, where: str) -> Held:
    """What a focus session's line lies on, wherever the road is (`PlaceholderLayout.trackSegment`): the grass, and between its tufts the
    path and the dunes, over it, under it and on either side of it."""
    one, lean, size = unit(layout), layout.slope_radians, layout.figure_size
    x0, y0 = layout.ground_point(0.5)
    along = np.arange(1, TRACK_LENGTH * size, STEP)[None, :]
    down = (TRACK_UNDER * size + np.arange(-TRACK_EDGE, TRACK_EDGE + 1))[:, None]
    x = (x0 + along * math.cos(lean) + down * math.sin(lean)).ravel()
    y = (y0 - along * math.sin(lean) + down * math.cos(lean)).ravel()
    layers = probe.table()["layers"]
    gone = np.arange(0, layers["bank"]["length"] * one, ALONG / 4)[:, None]
    lit = []
    for light in (0, 1):
        colours = np.zeros((len(gone), len(x), 3), np.float32)
        for name in ("dunes", "path", "bank"):
            layer = layers[name]
            art = np.asarray(probe.art(name, names(weather, name, knows_road)[light])[0], np.float32)
            deep = (y - y0 - layer["edge"] * one + math.tan(lean) * layer["lean"] * (x - x0)) / (layer["depth"] * one)
            far = (x + gone * layer["speed"] / layers["bank"]["speed"]) / (layer["length"] * one) % 1
            rows = np.clip((deep * art.shape[0]).astype(int), 0, art.shape[0] - 1)
            taken = art[rows, (far * art.shape[1]).astype(int)]
            cover = taken[..., 3:] / 255 * ((deep >= 0) & (deep < 1))[:, None]
            colours = colours * (1 - cover) + taken[..., :3] * cover
        lit.append(colours)
    return Held("home: a focus session's line", "", 1, *lit, np.zeros(len(x), np.float32), where, weather)


def of_the_track(one: Held, light: dict, knows_road: bool) -> float:
    """The contrast a focus session's line has with half of what it lies on, or more."""
    ink = (home.GROUND_DAY if light["night"] < TRACK_TURN[knows_road] else home.GROUND_NIGHT)[0]
    return float(np.median(contrasts(one.lit(light), ink)))


def names(weather: str | None, layer: str, knows_road: bool = True) -> tuple[str, str]:
    """`SceneCoastLight`: the pictures by day and by night."""
    if layer == "bay":
        return (weather, f"{weather}-night") if weather else ("pale", "pale-night")
    return (weather or "clear", "night") if knows_road else ("pale", "pale-night")


def home_layouts(size: tuple[int, int], bottom: float) -> dict[str, scene_picture.Layout]:
    return {slope: scene_picture.Layout(size, "appScreen", degrees, composition="fullScreen", bottom_inset=bottom)
            for slope, degrees in scene_picture.SLOPE_DEGREES.items()}


def tracks() -> Iterator[tuple[Held, bool]]:
    """A focus session's line on every road, and whether the road is known. One that is not is level, and pale in every weather."""
    for (width, height), (_, bottom) in SCREENS.items():
        for slope, layout in home_layouts((width, height), bottom).items():
            for weather in WEATHERS[:3]:
                yield under_the_track(layout, weather, True, f"{width} x {height}, {slope}"), True
                if slope == "gentle":
                    yield under_the_track(layout, weather, False, f"{width} x {height}, a road not known"), False


def everything() -> Iterator[Held]:
    """Every word at every place it can stand at."""
    for (width, height), (top, bottom) in SCREENS.items():
        # The line stands lowest on an ordinary day, over the grabber; a card's top is higher.
        foot = height - max(bottom, LEAST_INSET) - MARK_LIFT - CAPTION_LIFT
        layouts = home_layouts((width, height), bottom)
        for weather in WEATHERS:
            yield from the_column(layouts["gentle"], weather, top, LOWEST[(width, height)])     # the bay is level whatever the road does
            if weather:
                for slope, layout in layouts.items():
                    yield from on_the_grass(layout, weather, True, f"{width} x {height}, {slope}", foot)
        # A road not known is level, and pale in every weather.
        yield from on_the_grass(layouts["gentle"], "clear", False, f"{width} x {height}", foot)
    for composition, (slopes, regions) in HEADERS.items():
        for slope in slopes:
            layout = scene_picture.Layout(home.HEADER, "appScreen", scene_picture.SLOPE_DEGREES[slope], (0, 0, 0, 0), composition=composition)
            for weather in WEATHERS:
                for name, region in regions.items():
                    yield on_the_sky(layout, weather, region, f"{composition}: {name}", f"402 x 196, {slope}")


# -- commands --------------------------------------------------------------------------------------------------------------

def said(one: Held, light: dict) -> str:
    return f"{one.weather or 'pale'}, {one.where}, night {light['night']:.2f}, {'dawn' if light['dawn'] else 'glow'} {light['glow']:.2f}"


def measure(least: float) -> int:
    worst: dict[tuple[str, str], tuple[float, str]] = {}
    failures = 0
    for one in everything():
        for light in moments():
            inks, tone, strength = ink_for(one.zone, light["night"])
            pixels = one.lit(light)
            for index in range(one.inks):
                found = one.least(light, pixels, inks[index], tone, strength)
                key = (one.name, "first ink" if index == 0 else "second ink")
                if key not in worst or found < worst[key][0]:
                    worst[key] = (found, said(one, light))
                failures += found < least
    for (name, ink), (found, place) in sorted(worst.items()):
        print(f"{found:5.2f}:1  {name} ({ink}){'' if found >= least else f'  UNDER {least}'}  (least: {place})")
    lines = {"the dashes": min((least_of_the_dashes(one, light), said(one, light)) for one in beside_the_dashes() for light in moments()),
             **the_marks(),
             "a focus session's line, on half of what is under it": min((of_the_track(one, light, knows_road), said(one, light))
                                                                       for one, knows_road in tracks() for light in moments())}
    asked = {name: PALE_GRIP if name == "the grabber on the pale grass" else LINE for name in lines}
    for name, (line, where) in lines.items():
        print(f"{line:5.2f}:1  home: {name}{'' if line >= asked[name] else f'  UNDER {asked[name]}'}  (least: {where})")
    print(f"ink: {'every word holds' if not failures else 'not every word holds'} {least}:1 on the coast ({failures} moments under it)")
    return 1 if failures or any(line < asked[name] for name, (line, _) in lines.items()) else 0


def fit(zone: str, least: float = 4.6) -> int:
    """The least veil a zone's words need at each share of the night, in either ink, to hold a little more than is asked."""
    if zone not in ZONES:
        print(f"ink: no zone {zone}; there are {', '.join(ZONES)}")
        return 2
    day, dark = zone_inks(zone)
    kinds = ((dark, VEIL_GRASS),) if zone == "grass" else ((day, home.VEIL_DAY), (dark, home.VEIL_NIGHT))
    need: dict[float, list[tuple[float, str]]] = {}
    for one in everything():
        if one.zone != zone:
            continue
        for light in moments():
            pixels = one.lit(light)
            asked = need.setdefault(round(light["night"], 2), [(0.0, "")] * len(kinds))
            for at, (inks, tone) in enumerate(kinds):
                for ink in inks[:one.inks if light["night"] in (0, 1) else 1]:
                    strength = asked[at][0]
                    while strength < 0.99 and one.least(light, pixels, ink, tone, strength) < least:
                        strength = round(strength + 0.01, 2)
                    if strength > asked[at][0]:
                        asked[at] = (strength, f"{one.name}, {said(one, light)}")
    print(f"{zone}: the veil needed for {least}:1" + (" in chalk" if zone == "grass" else " in ink, in chalk"))
    for share in sorted(need):
        print(f"  night {share:.2f}: " + "   ".join(f"{strength:.2f} ({place or 'none'})" for strength, place in need[share]))
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--min", type=float, default=4.5, help="the least contrast (4.5, the ratio for body text)")
    parser.add_argument("--fit", metavar="ZONE", help="the veil a zone needs at each share of the night")
    args = parser.parse_args(argv)
    return fit(args.fit) if args.fit else measure(args.min)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
