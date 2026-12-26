#!/usr/bin/env python3
"""The words over the Home Screen widgets' picture, drawn off the Mac (25 December 2026, D-UI-25,
docs/plans/2026-12-24-clear-first-minute.md, sections 3.8.1 and 3.13), and their contrast.

Usage (a Python with numpy and a Pillow that has raqm, for the lining figures; run with -I):
    python3 -I tools/watercolor-art/render_widget_words.py sheet --out docs/reviews/media/2026-12-25-clear-widget/words.jpg
        [--all] [--run] [--touch] [--scale 2]
    python3 -I tools/watercolor-art/render_widget_words.py show --out docs/reviews/media/2026-12-25-clear-widget
    python3 -I tools/watercolor-art/render_widget_words.py every --out <folder> [--export WIDGETS.json]
    python3 -I tools/watercolor-art/render_widget_words.py check [--min 4.5]
    python3 -I tools/watercolor-art/render_widget_words.py layout WIDGETS.json

`sheet` draws twelve moments, the four slopes at three places on the road, under the sun, the clouds, the rain and the moon in turn:
each on the small widget at rest, on the small widget after a touch and on the medium one after a touch. With `--all` every place is
drawn under every sky, after a touch; with `--run` he runs; with `--touch` the part of the picture a touch answers in is outlined.
`show` writes the two pictures to show a person, `day.jpg` and `evening.jpg`: two moments of a day each, on both sizes, at rest and
after a touch, with the corners a Home Screen gives them.
`every` writes a sheet for each state of the picture: both sizes, the four slopes under the three weathers by day and by night, and
with the sky or the road not known, at rest and after a touch; and both sizes at noon, on both sides of dusk and at night (`hours`).
`check` holds the ink of the words against everything the light picture draws under them, on every size of widget, slope and light, at
every fortieth of the road: the contrast ratio (WCAG 2.x relative luminance) at the 5th percentile of the pixels, as
check_scene_ink.py does for the scene Home. It fails when one is under `--min`; when the dashes of a road not known hold less than 3:1
against the path beside them; when less than 3 pt of sky are left between the grass along the path and the sky's piece, the line or the
word by the piece, at any text size; and when the ground hides more than half of the coast's lighthouse where it stands, or leaves a
second one in sight.
`layout` holds what is copied here of the Swift, the rooms of the words, the sky's piece, the coast's layers and its lighthouse, against the
Swift's own numbers (`tools/figure-rig/app-probe/run.sh export-widgets WIDGETS.json`; `run.sh check` runs it).

The picture is the drawn widget's light one (`SceneDrawnLightView`) from the widget's own files and the composition scene_picture.py
and widget_coast.py copy from the Swift: the coast's bay, the sky's piece in it, the dunes, the path and the grass, and before them the
first drawn frame of the clip (tools/widget-bake) at the picture's size, bent to the slope. The day's art until the middle of dusk,
then the night's; pale where the sky or the road is not known, the road's dashes with it. The words are in the widget's own fonts
(`Shared/Fonts`), as large as fits (`minimumScaleFactor`), in the places of `SceneLineBand` (`LINE_BAND` in scene_picture.py) and
`SceneLinePlaces` (`Places` here): change them with the Swift.

Not drawn: the widget's rounded corners, and, without the Swift's export (`--export`), the pool of shadow under him. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402
import render_picture as rp  # noqa: E402
import render_sky_times as times  # noqa: E402
import scene_picture as sp  # noqa: E402
import widget_coast as coast  # noqa: E402

K = still.K                                  # px a point the pictures are composed at
FAMILIES = ("systemSmall", "systemMedium")
# SceneLineBandTests.sizes: the widgets on every iPhone Longroad runs on.
SIZES = dict(systemSmall=((170, 170), (169, 169), (159, 159), (158, 158), (155, 155), (148, 148), (141, 141)),
             systemMedium=((364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)))
FONTS = ROOT / "Shared" / "Fonts"
FRAMES = ROOT / "tools" / "widget-bake"
# The first frame of each age's walk and run (Widget/DrawnFigure's clips are baked from these; the older man never runs).
WALK = dict(child=FRAMES / "drawn-frames" / "walk", grown=FRAMES / "drawn-ages" / "middle-walk-v4",
            old=FRAMES / "drawn-ages" / "old-walk-v4b")
RUN = dict(child=FRAMES / "drawn-ages" / "child-run4-2s", grown=FRAMES / "drawn-ages" / "middle-run-v4", old=WALK["old"])

# SceneLineInk: the day's ink on the light art, chalk on the night's and in the coast's grass.
INK = {False: (0x26, 0x2C, 0x38), True: (0xF0, 0xEA, 0xDF)}
# SceneTheme.light/.dark paper: a sky without a weather.
PAPER = {False: (0xF7, 0xF4, 0xEE), True: (0x17, 0x1B, 0x26)}
# SceneLineBand: the small second line (its size, its height, the room it keeps), the two words' size and what the hill's keeps from
# the side and the bottom by family, the longest texts as multiples of their size, the share a text may shrink to, the ink's height.
HINT_SIZE, HINT_HEIGHT, HINT_WIDTH = 12.0, 14 / 170, 90.0
WORD = dict(systemSmall=dict(size=12.5, side=12.0, bottom=6.0), systemMedium=dict(size=14.0, side=16.0, bottom=7.0))
LONGEST_ENERGY, LONGEST_RECOVERY, ANSWER_ROOM = 6.35, 10.2, 11.3
SMALLEST_SCALE, INK_HEIGHT = 0.55, 0.95
# SceneLinePlaces: the gaps beside the line and beside the sky's piece, how far down the line's band a word beside its end begins (a share
# of the band's height), how far under the ground line the room of the word in the hill begins (a share of his height), the touch's least
# width and its reach under his feet; WatercolorSky: the paint of the sky's pieces on their sheets; SceneGeometry.sunDrop: how far the sun
# sinks at dusk, in weather sizes.
HINT_GAP, BESIDE, ROW_OF_ITS_OWN, UNDER_THE_LINE = 8.0, 5.0, 0.75, 0.06
LEAST_TOUCH, UNDER_FEET = 64.0, 8.0
LIGHT_REACH, SUN_WIDTH, SUN_DROP = 0.47, 1.9, 0.35
SHEET = dict(cloud=(0.10, 0.10, 0.83, 0.84), rain=(0.10, 0.10, 0.74, 0.63))
HINT = "Tap for more"
# SceneTheme: the dashes of a road not known (its pattern, its width); SceneCoastLight.dashes: their ink by day and by night, how
# strong its stroke is, and the least contrast of that line with the path beside it.
DASHES, DASH_WIDTH = (6, 4), 1.5
DASH_INK, DASH_STRENGTH, LEAST_LINE = {False: (0x2B, 0x26, 0x20), True: (0xF2, 0xEA, 0xD8)}, 0.6, 3.0
# WatercolorArt.Shadow: the pool of shadow on the coast's path, its colour and how dark it is from its middle to its ends.
POOL, POOL_STOPS = (0x48, 0x2E, 0x1C), ((0, 0.42), (0.55, 0.26), (1, 0))

SKIES = ("sun", "clouds", "rain", "moon")
PLACES = (0.05, 0.5, 0.95)
SLOPES = ("go", "steady", "care", "recover")
WEATHER = dict(sun="clear", clouds="cloudy", rain="rain", moon="clear")
ENERGY = dict(sun="High energy", clouds="Medium energy", rain="Low energy", moon="High energy")
RECOVERY = dict(go="good", steady="normal", care="low", recover="very low")
CHILD, USUAL, OLD = "Slept 8h 20m, usually 7h 36m", "Slept 7h 30m, usually 7h 36m", "Slept 5h 50m, usually 7h 36m"
# The moments of the sheet, by slope and place: the sky, his age, whether the hint shows, the line at rest and what a touch turns it
# into. They are `WidgetFacts`' lines, and each says what its picture shows.
MOMENTS = {
    "go": (("sun", "child", True, "Slept 8h 20m, so you’re a kid", CHILD),
           ("clouds", "child", True, "Take a 25-min walk", "5,800 steps a day, goal 8,000"),
           ("moon", "child", False, "High energy today", CHILD)),
    "steady": (("clouds", "grown", True, "Slept 7h 30m, as usual", USUAL),
               ("sun", "grown", True, "In bed by 10:45 PM", USUAL),
               ("rain", "grown", False, "Low energy this evening", USUAL)),
    "care": (("rain", "old", True, "Slept 5h 50m, so you look old", OLD),
             ("clouds", "old", True, "Low recovery: take it easy", "Your body needs more rest"),
             ("sun", "old", False, "High energy until 8:45 PM", OLD)),
    "recover": (("clouds", "old", True, "Late to bed, so you look old", "Late to bed, so you look old"),
                ("rain", "old", True, "Very low recovery: easy day", "Your body needs a real rest"),
                ("moon", "old", False, "High energy today", OLD)),
}
# The moments of `show`: the slope, the place on the road, and a moment as above. The last one has the longest English line there is.
SHOWN = {
    "day": (("care", 0.08, ("clouds", "old", True, "Slept 5h 50m, so you look old", OLD)),
            ("go", 0.5, ("sun", "child", False, "Take a 25-min walk", "5,800 steps a day, goal 8,000"))),
    "evening": (("steady", 0.85, ("moon", "grown", False, "In bed by 10:45 PM", USUAL)),
                ("recover", 0.2, ("clouds", "grown", True, "Medium energy until 10:00 AM", USUAL))),
}
WALLPAPER, LABEL = (0xD9, 0xE1, 0xE8), (0x4A, 0x55, 0x66)
CORNER = 22                                  # pt, near a Home Screen widget's


def words_font(size: float, face: str = "Medium") -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / f"AlegreyaSans-{face}.ttf"), size, layout_engine=ImageFont.Layout.RAQM)


def width(text: str, size: float, face: str = "Medium") -> float:
    """The text's advance in points at `size` points, measured large so that rounding does not show."""
    return words_font(1000, face).getlength(text, features=["lnum"]) * size / 1000


def luminance(rgb: np.ndarray) -> np.ndarray:
    c = np.asarray(rgb, np.float64) / 255
    linear = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return linear @ np.array([0.2126, 0.7152, 0.0722])


def least_contrast(ink, paper: np.ndarray) -> float:
    """The contrast of `ink` at the 5th percentile of the pixels of `paper`."""
    return float(np.percentile(contrast(ink, paper.reshape(-1, 3)), 5))


def contrast(ink, paper: np.ndarray) -> np.ndarray:
    a, b = luminance(np.array(ink)), luminance(paper)
    return (np.maximum(a, b) + 0.05) / (np.minimum(a, b) + 0.05)


def outlines() -> dict[str, tuple[float, list[float]]]:
    """`SceneFigureRoom.Outline`: his outline walking and running, read from the Swift: where it starts, and how high each column is."""
    source = (ROOT / "Sources" / "SceneRendering" / "SceneLinePlaces.swift").read_text(encoding="utf-8")
    found = re.findall(r"static let (walker|runner) = Outline\(start: (-?[\d.]+), tops: \[([^\]]*)\]\)", source)
    return {name: (float(start), [float(top) for top in tops.split(",") if top.strip()]) for name, start, tops in found}


class Him:
    """`SceneFigureRoom`: his outline on the picture, each column from its top down to the ground."""
    COLUMN, AIR = 0.04, 2.0
    OUTLINES = outlines()

    def __init__(self, layout: sp.Layout, u: float, runs: bool):
        x, _ = layout.ground_point(u)
        height = layout.figure_height
        start, tops = self.OUTLINES["runner" if runs else "walker"]
        self.columns = []
        for index, top in enumerate(tops):
            left = x + (start + index * self.COLUMN) * height
            right = left + self.COLUMN * height
            ground = min(layout.ground_y(left), layout.ground_y(right))
            self.columns.append((left, ground - top * height, right, ground))
        self.top = min(column[1] for column in self.columns)

    def head(self, y: float):
        """What he takes of a room that ends at the height `y`; None: he does not come up into it."""
        over = [column for column in self.columns if column[1] < y]
        return (min(c[0] for c in over) - self.AIR, max(c[2] for c in over) + self.AIR) if over else None

    def meets(self, room) -> bool:
        left, top, right, bottom = room[0] - self.AIR, room[1] - self.AIR, room[2] + self.AIR, room[3] + self.AIR
        return any(a < right and left < c and b < bottom and top < d for a, b, c, d in self.columns)


class Places:
    """`SceneLinePlaces`: the rooms of the line, of the word by the sky's piece and of the word in the hill (left, top, right, bottom),
    and at which edge of its room each word stands. `weather` None: a sky not known, without its word."""

    def __init__(self, layout: sp.Layout, family: str, weather: str | None, u: float, runs: bool):
        width_pt, height_pt = layout.size
        band = sp.LINE_BAND[family]
        self.bottom, self.inset = band["bottom"] * height_pt, band["inset"]
        self.width = width_pt
        self.him = Him(layout, u, runs)
        rise = max(self.bottom - self.him.top, 0)
        clear = layout.ground_stays_under(self.bottom + coast.GAP + coast.GRASS * layout.figure_height)
        self.line = (self.inset, band["top"] * height_pt - rise, min(width_pt - self.inset, clear), self.bottom - rise)
        self.answer = self.line
        self.hint_height = HINT_HEIGHT * height_pt
        under = (self.inset, self.bottom, self.inset + HINT_WIDTH, self.bottom + self.hint_height)
        self.hint_under = family == "systemSmall" and not self.him.meets(under) and not any(
            a < under[2] and under[0] < c and b < under[3] and under[1] < d for a, b, c, d in sky_boxes(weather, layout, u))
        size = WORD[family]["size"]
        place, side = layout.weather_place(u)
        if weather is None:
            self.energy = None
        elif family == "systemMedium":
            self.energy = self.beside_the_sky(layout, weather, u, place, side > 0, size, band)
            if self.energy[0][1] < self.line[3]:
                self.answer = (self.line[0], self.line[1], self.energy[0][0] - HINT_GAP, self.line[3])
        else:
            self.energy = self.over_the_sky(layout, place, side > 0)
        self.recovery = self.in_the_hill(layout, WORD[family])

    @property
    def rooms(self) -> list:
        """`SceneLinePlaces.rooms`: every room a word stands in, at rest or after a touch."""
        left, _, _, bottom = self.line
        second = [(left, bottom, left + HINT_WIDTH, bottom + self.hint_height)] if self.hint_under else []
        return [self.line, self.recovery[0]] + second + ([self.energy[0]] if self.energy else [])

    def over_the_sky(self, layout, place, at_right: bool):
        under = max(place[1] - SUN_WIDTH * LIGHT_REACH * layout.weather_size - 1, self.bottom)
        left, right = self.inset, self.width - self.inset
        hair = self.him.head(under)
        if hair and at_right:
            left = min(max(left, hair[1]), right)
        elif hair:
            right = max(min(right, hair[0]), left)
        return (left, self.bottom, right, under), "right" if at_right else "left"

    def beside_the_sky(self, layout, weather: str, u: float, place, at_right: bool, size: float, band):
        paint, lowest = sky_paint(weather, layout, u)
        width_pt, high = LONGEST_ENERGY * size, 18.0
        left_of, right_of, level = paint[0] - BESIDE - width_pt, paint[2] + BESIDE, place[1] - high / 2
        middle, line_top, line_bottom = place[0] - width_pt / 2, band["top"] * layout.size[1], band["bottom"] * layout.size[1]
        inner = left_of if at_right else right_of
        choices = [((inner, level, inner + width_pt, level + high), "right" if at_right else "left"),
                   ((middle, lowest + 1, middle + width_pt, lowest + 1 + high), "middle")]
        if at_right:
            outer = place[0] + SUN_WIDTH * LIGHT_REACH * layout.weather_size + BESIDE
            end = min(level + high, layout.grass_top(outer, outer + width_pt) - coast.GAP)
            begin = max(end - high, line_top + ROW_OF_ITS_OWN * (line_bottom - line_top))
            choices.append(((outer, begin, outer + width_pt, max(end, begin)), "left"))
        for room, edge in choices:
            if self.is_free(layout, room, size):
                return room, edge
        if not at_right:
            begin = paint[3] + 1
            end = min(begin + high, max(layout.grass_top(middle, middle + width_pt) - coast.GAP, begin + size * INK_HEIGHT))
            return (middle, begin, middle + width_pt, end), "middle"
        x = min(max(middle, self.line[0] + ANSWER_ROOM * band["textSize"] + HINT_GAP), self.line[2] - width_pt)
        return (x, self.line[1], x + width_pt, self.line[3]), "left"

    def is_free(self, layout, room, size: float) -> bool:
        left, top, right, bottom = room
        if bottom - top < size * INK_HEIGHT or left < self.inset or right > self.width - self.inset:
            return False
        return bottom + coast.GAP <= layout.grass_top(left, right) and not self.him.meets(room)

    def in_the_hill(self, layout, word):
        width_pt, height_pt = layout.size
        at_right = layout.ground_y(0) > layout.ground_y(width_pt)
        across = max(min(LONGEST_RECOVERY * word["size"], width_pt - 2 * word["side"]), 0)
        left = width_pt - word["side"] - across if at_right else word["side"]
        bottom = height_pt - word["bottom"] * height_pt / 170
        top = min(max(layout.ground_y(left), layout.ground_y(left + across)) + UNDER_THE_LINE * layout.figure_height, bottom)
        return (left, top, left + across, bottom), "right" if at_right else "left"


def sky_boxes(weather: str | None, layout: sp.Layout, u: float, sunk: bool = False) -> list:
    """The box of each sky piece's paint; `sunk`: the sun's down to where it sinks at dusk."""
    boxes = []
    for name, (x, y, w, h) in sp.sky_pieces(weather, layout, u) if weather else ():
        if name in ("sun", "moon"):
            reach, drop = LIGHT_REACH * w, SUN_DROP * layout.weather_size if sunk and name == "sun" else 0
            boxes.append((x + w / 2 - reach, y + h / 2 - reach, x + w / 2 + reach, y + h / 2 + reach + drop))
        else:
            a, b, c, d = SHEET[name]
            boxes.append((x + a * w, y + b * h, x + (a + c) * w, y + (b + d) * h))
    return boxes


def sky_paint(weather: str, layout: sp.Layout, u: float):
    """The box of the sky's paint where it stands by day, and how low it comes with the sun sinking at dusk."""
    boxes = sky_boxes(weather, layout, u)
    lowest = max(box[3] for box in sky_boxes(weather, layout, u, sunk=True))
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)), lowest


def lighthouse(layout: sp.Layout, slope: str, weather: str | None, u: float, places: Places) -> float:
    """`SceneCoastLighthouse.place`: clear of him, of every word and of the sky's paint, wherever the sun sinks to."""
    return coast.lighthouse(layout, slope, u, places.him, places.rooms + sky_boxes(weather, layout, u, sunk=True))


@lru_cache(None)
def lowest_paint(name: str) -> tuple[np.ndarray, np.ndarray]:
    """The lowest paint of a sky piece in each column that has any, a quarter of its colour seen: shares of its sheet's width and height."""
    painted = np.asarray(rp.art(name, False))[..., 3] >= 64
    columns = np.flatnonzero(painted.any(0))
    return (columns + 0.5) / painted.shape[1], (painted.shape[0] - painted[::-1].argmax(0)[columns]) / painted.shape[0]


def piece_over_the_grass(layout: sp.Layout, weather: str, u: float) -> float:
    """The sky left between the paint of the sky's piece by day and the grass along the path (points)."""
    return min(coast.over_the_grass(layout, x + across * w, y + down * h)
               for name, (x, y, w, h) in sp.sky_pieces(weather, layout, u) for across, down in (lowest_paint(name),))


@lru_cache(None)
def sky_piece(name: str, night: bool, size: tuple[int, int]) -> Image.Image:
    return rp.art(name, night).resize(size, Image.LANCZOS)


class Widget:
    """One Home Screen widget, at its reference size or at `size`. `knows_sky`, `knows_road`: whether there is a reading of the energy
    and of the recovery. `figure_scale`: him and the coast as much larger (tools/widget-bake/ground_film.py)."""

    def __init__(self, family: str, slope: str, u: float, kind: str, age: str, runs: bool = False, knows_sky: bool = True,
                 knows_road: bool = True, size=None, figure_scale: float = 1.0):
        self.family, self.slope, self.u, self.age, self.runs, self.knows_road = family, slope, u, age, runs, knows_road
        self.night, self.weather = kind == "moon", WEATHER[kind] if knows_sky else None
        self.points = size or sp.REFERENCE_SIZE[family]
        self.size = (self.points[0] * K, self.points[1] * K)
        self.layout = coast.Layout(self.points, family, sp.SLOPE_DEGREES[sp.TIER_SLOPE[slope]], figure_scale=figure_scale)
        self.band = sp.LINE_BAND[family]
        self.places = Places(self.layout, family, self.weather, u, runs)
        self.tower = lighthouse(self.layout, slope, self.weather, u, self.places)
        self.shares: dict | None = None  # of the sun and of the moon at an hour of the day (`at`); None: one of them, whole

    def at(self, minute: float) -> None:
        """The light at `minute` of the day (`SceneDaylight`): the night's art from the middle of dusk, the sun sinking as it fades."""
        self.shares = times.daylight(minute)
        self.night = self.shares["night"] >= 0.5

    def ink(self, in_the_ground: bool = False):
        """`SceneLineInk`, on the coast."""
        return INK[self.night or (in_the_ground and self.knows_road)]

    def backdrop(self, box=None, pools: dict | None = None) -> Image.Image:
        """`SceneDrawnLightBackdrop` on the coast: the bay, the sky's piece, the dunes, the path, the dashes of a road not known, the
        pool of shadow (with `pools`, the Swift's) and the grass. `box`: only this part of it (points: left, top, right, bottom)."""
        left, top, right, bottom = box or (0, 0, *self.points)
        picture = Image.new("RGBA", (max(round((right - left) * K), 1), max(round((bottom - top) * K), 1)), (0, 0, 0, 255))
        lights = coast.lights(self.weather, self.knows_road, self.night)
        for name, row in coast.rows(self.layout, self.u, self.tower).items():
            if min(row.top_edge(left), row.top_edge(right)) < bottom:
                coast.draw(picture, row, name, lights[name], self.points[0], K, (left, top))
            if name == "bay":
                self.draw_piece(picture, (left, top))
            if name == "path" and not self.knows_road:
                self.draw_dashes(picture, (left, top))
            elif name == "path" and pools:
                self.draw_pool(picture, pools)
        return picture

    def draw_piece(self, picture: Image.Image, corner) -> None:
        for name, rect in sp.sky_pieces(self.weather, self.layout, self.u) if self.weather else ():
            share = (self.shares or dict(sun=not self.night, moon=self.night)).get(name, 1)
            if not share:
                continue
            drop = SUN_DROP * self.layout.weather_size * (1 - share) if name == "sun" else 0
            x, y, w, h = (v * K for v in (rect[0] - corner[0], rect[1] + drop - corner[1], rect[2], rect[3]))
            if x > picture.width or y > picture.height or x + w < 0 or y + h < 0:
                continue
            piece = sky_piece(name, self.night and name in ("cloud", "rain"), (max(1, round(w)), max(1, round(h))))
            sheet = Image.new("RGBA", picture.size, (0, 0, 0, 0))
            sheet.paste(times.fade(piece, share), (round(x), round(y)))
            picture.alpha_composite(sheet)

    def draw_dashes(self, picture: Image.Image, corner) -> None:
        """The dashes along the ground line, with round ends."""
        (ax, ay), (bx, by) = self.layout.ground_polyline
        length = math.hypot(bx - ax, by - ay)
        across, down = (bx - ax) / length, (by - ay) / length
        sheet = Image.new("RGBA", picture.size, (0, 0, 0, 0))
        pen, colour = ImageDraw.Draw(sheet), DASH_INK[self.night] + (round(255 * DASH_STRENGTH),)
        half = DASH_WIDTH / 2
        for start in np.arange(0, length, sum(DASHES)):
            ends = [((ax + across * along - corner[0]) * K, (ay + down * along - corner[1]) * K) for along in (start, start + DASHES[0])]
            pen.line(ends, fill=colour, width=round(DASH_WIDTH * K))
            for x, y in ends:
                pen.ellipse((x - half * K, y - half * K, x + half * K, y + half * K), fill=colour)
        picture.alpha_composite(sheet)

    def draw_pool(self, picture: Image.Image, pools: dict) -> None:
        """`WatercolorPathShadow`: the pool of shadow under him, flat on the path."""
        pool = pools[self.age, self.slope, self.runs, self.weather or "clear", self.night, self.layout.weather_place(self.u)[1]]
        x, y = self.layout.ground_point(self.u)
        high, shear = self.layout.figure_height, self.layout.figure_shear
        middle = x + pool["middle"] * high
        level = y + shear * pool["middle"] * high
        columns = (np.arange(picture.width) + 0.5) / K - middle
        lines = (np.arange(picture.height) + 0.5) / K - level
        far = np.hypot(columns[None] / (pool["length"] * high / 2),
                       (lines[:, None] - shear * columns[None]) / (pool["depth"] * high / 2))
        shade = np.interp(far, *zip(*POOL_STOPS), right=0) * pool["strength"]
        pixels = np.zeros((picture.height, picture.width, 4), np.uint8)
        pixels[..., :3], pixels[..., 3] = POOL, np.round(shade * 255)
        picture.alpha_composite(Image.fromarray(pixels, "RGBA"))

    def draw_figure(self, picture: Image.Image) -> None:
        """The clip's first frame, its ground point on the line, bent to the slope (`PlaceholderLayout.figureShear`)."""
        folder = (RUN if self.runs else WALK)[self.age]
        build = json.loads((folder / "build.json").read_text())
        frame = Image.open(sorted(folder.glob("frame-*.png"))[0]).convert("RGBA")
        scale = self.layout.figure_height * K / figure_parts.TABLE["figureHeight"] / build["pxPerUnit"]
        gx, gy = (v * K for v in self.layout.ground_point(self.u))
        ox, oy = build["originPx"]
        shear = -math.tan(self.layout.slope_radians)          # y down: the road climbs to the right on an uphill
        # Output to input: undo the shear about the ground point, then the scale about the frame's origin.
        a, b, c = 1 / scale, 0.0, ox - gx / scale
        d, e, f = -shear / scale, 1 / scale, oy - gy / scale + shear * gx / scale
        picture.alpha_composite(frame.transform(self.size, Image.AFFINE, (a, b, c, d, e, f), resample=Image.BICUBIC))

    def set_text(self, picture: Image.Image, text: str, size: float, room, edge: str, low: bool = False) -> None:
        """`text` in its room, as large as fits: at the room's `edge`, in the middle of its height or (`low`) along its bottom."""
        left, top, right, bottom = room
        size = min(size, (bottom - top) / INK_HEIGHT)
        size *= max(min(1.0, (right - left) / width(text, size)), SMALLEST_SCALE)
        x = dict(left=left, middle=(left + right) / 2, right=right)[edge]
        baseline = bottom - 0.3 * size if low else (top + bottom) / 2 + 0.3 * size      # a line's box is 0.9 em over it and 0.3 under
        ImageDraw.Draw(picture).text((x * K, baseline * K), text, font=words_font(size * K), fill=self.ink(low),
                                     anchor=dict(left="ls", middle="ms", right="rs")[edge], features=["lnum"])

    def rest(self, picture: Image.Image, text: str, hint: bool) -> None:
        """The line at rest, and the small second line: under it on the small widget, beside it on the medium one."""
        left, top, right, bottom = self.places.line
        beside = hint and self.family == "systemMedium"
        if beside:
            right -= width(HINT, HINT_SIZE, "Regular") + HINT_GAP
        self.set_text(picture, text, self.band["textSize"], (left, top, right, bottom), "left")
        if not hint or not (beside or self.places.hint_under):
            return
        draw, font = ImageDraw.Draw(picture), words_font(HINT_SIZE * K, "Regular")
        if beside:
            baseline = (top + bottom) / 2 + 0.3 * self.band["textSize"]
            draw.text((self.places.line[2] * K, baseline * K), HINT, font=font, fill=self.ink(), anchor="rs")
        else:
            draw.text((left * K, (bottom + self.places.hint_height / 2 + 0.3 * HINT_SIZE) * K), HINT, font=font, fill=self.ink(), anchor="ls")

    def answer(self, picture: Image.Image, text: str, energy: str, recovery: str) -> None:
        """What a touch writes: the line, the word by the sky's piece, the word in the hill."""
        word = WORD[self.family]["size"]
        self.set_text(picture, text, self.band["textSize"], self.places.answer, "left")
        if self.places.energy:
            self.set_text(picture, energy, word, *self.places.energy)
        self.set_text(picture, recovery, word, *self.places.recovery, low=True)

    def outline(self, picture: Image.Image, hint: bool) -> None:
        """`SceneLinePlaces`: where a touch answers, his column and the words' strip."""
        draw = ImageDraw.Draw(picture)
        x, y = self.layout.ground_point(self.u)
        bottom = self.places.line[3]
        reach = max(LEAST_TOUCH, self.layout.figure_size)
        column = min(max(x - reach / 2, 0), self.points[0] - reach)
        end = min(y + UNDER_FEET, self.points[1])
        strip = bottom + (self.places.hint_height if hint and self.family == "systemSmall" else 0)
        for box in ((column, bottom, column + reach, end), (0, 0, self.points[0], strip)):
            draw.rectangle([v * K for v in box], outline=(0xE8, 0x73, 0x5C, 255), width=2)


def draw(family: str, slope: str, u: float, moment, answered: bool, args: argparse.Namespace, kind: str | None = None) -> Image.Image:
    own_kind, age, hint, line, number = moment
    kind = kind or own_kind
    widget = Widget(family, slope, u, kind, age, args.run)
    picture = widget.backdrop(pools=swift_pools(args.export))
    widget.draw_figure(picture)
    if answered:
        widget.answer(picture, number, ENERGY[kind], f"7-night recovery: {RECOVERY[slope]}")
    else:
        widget.rest(picture, line, hint)
    if args.touch and not answered:
        widget.outline(picture, hint)
    return picture.convert("RGB")


def sheet(args: argparse.Namespace) -> None:
    gap = 12 * args.scale
    small, medium = FAMILIES
    rows: list[list[Image.Image]] = []
    for slope in SLOPES:
        for u, moment in zip(PLACES, MOMENTS[slope]):
            if args.all:
                rows += [[draw(family, slope, u, moment, True, args, kind) for kind in SKIES] for family in FAMILIES]
            else:
                rows.append([draw(small, slope, u, moment, False, args), draw(small, slope, u, moment, True, args),
                             draw(medium, slope, u, moment, True, args)])
    if args.scale != K:
        rows = [[p.resize((round(p.width * args.scale / K), round(p.height * args.scale / K)), Image.LANCZOS) for p in row] for row in rows]
    total = (max(sum(p.width for p in row) + gap * (len(row) + 1) for row in rows), sum(row[0].height for row in rows) + gap * (len(rows) + 1))
    page = Image.new("RGB", total, (0xFF, 0xFF, 0xFF))
    y = gap
    for row in rows:
        x = gap
        for picture in row:
            page.paste(picture, (x, y))
            x += picture.width + gap
        y += row[0].height + gap
    args.out.parent.mkdir(parents=True, exist_ok=True)
    page.save(args.out, quality=86, optimize=True)
    print(f"{args.out}: {page.width} x {page.height}, {args.out.stat().st_size:,} bytes")


def show(args: argparse.Namespace) -> None:
    """Each moment is a column as wide as the medium widget: the two small ones side by side, then the medium ones."""
    small, medium = FAMILIES
    (narrow, high), (wide, _) = sp.REFERENCE_SIZE[small], sp.REFERENCE_SIZE[medium]
    gap, label = wide - 2 * narrow, 20
    size = (2 * wide + 3 * gap, 3 * (high + label) + 4 * gap)
    for name, moments in SHOWN.items():
        page = Image.new("RGB", (size[0] * K, size[1] * K), WALLPAPER)
        for column, (slope, u, moment) in enumerate(moments):
            left = gap + column * (wide + gap)
            places = ((small, False, left, 0), (small, True, left + narrow + gap, 0), (medium, False, left, 1), (medium, True, left, 2))
            for family, answered, x, row in places:
                picture = draw(family, slope, u, moment, answered, args)
                mask = Image.new("L", picture.size, 0)
                ImageDraw.Draw(mask).rounded_rectangle((0, 0, picture.width - 1, picture.height - 1), CORNER * K, fill=255)
                top = gap + row * (high + label + gap)
                ImageDraw.Draw(page).text((x * K, (top + label - 6) * K), "After a touch" if answered else "At rest",
                                          font=words_font(13 * K), fill=LABEL, anchor="ls")
                page.paste(picture, (x * K, (top + label) * K), mask)
        out = args.out / f"{name}.jpg"
        args.out.mkdir(parents=True, exist_ok=True)
        page.resize((round(page.width * args.scale / K), round(page.height * args.scale / K)), Image.LANCZOS).save(out, quality=88, optimize=True)
        print(f"{out}: {out.stat().st_size:,} bytes")


@lru_cache(None)
def swift_pools(export: Path | None) -> dict | None:
    """The pools of shadow in the Swift's export, by age, slope, whether he runs, sky, night and the side of the sky's piece."""
    if export is None:
        return None
    ages = dict(child="child", middle="grown", old="old")
    tiers = {tier: slope for slope, tier in sp.TIER_SLOPE.items()}
    return {(ages[pool["age"]], tiers[pool["slope"]], pool["runs"], pool["sky"], pool["night"], int(pool["side"])): pool
            for pool in json.loads(export.read_text())["pools"]}


# `every`: whose clip plays on each road, and where on it he is under each sky.
AGE = dict(go="child", steady="grown", care="old", recover="old")
WHERE = dict(sun=0.35, clouds=0.7, rain=0.05, moon=0.35)


def every(args: argparse.Namespace) -> None:
    """A sheet for each family, time of day and moment: the roads down, the weathers across; and one for what is not known."""
    args.out.mkdir(parents=True, exist_ok=True)
    pools = swift_pools(args.export)

    def picture(family: str, slope: str, kind: str, night: bool, answered: bool, sky: bool = True, road: bool = True,
                minute: float | None = None) -> Image.Image:
        widget = Widget(family, slope, WHERE[kind], kind, AGE[slope], knows_sky=sky, knows_road=road)
        widget.night = night
        if minute is not None:
            widget.at(minute)
        drawn = widget.backdrop(pools=pools)
        widget.draw_figure(drawn)
        if answered:
            recovery = f"7-night recovery: {RECOVERY[slope]}" if road else "7-night recovery: waiting"
            widget.answer(drawn, OLD if AGE[slope] == "old" else USUAL, ENERGY[kind], recovery)
        else:
            widget.rest(drawn, "In bed by 10:45 PM" if widget.night else "Take a 25-min walk", True)
        return drawn.resize([side * args.scale // K for side in drawn.size], Image.LANCZOS).convert("RGB")

    def save(name: str, rows: list[list[Image.Image]]) -> None:
        gap = 8 * args.scale
        wide = max(sum(drawn.width + gap for drawn in row) for row in rows) + gap
        page = Image.new("RGB", (wide, sum(row[0].height + gap for row in rows) + gap), WALLPAPER)
        for down, row in enumerate(rows):
            for across, drawn in enumerate(row):
                page.paste(drawn, (gap + across * (drawn.width + gap), gap + down * (drawn.height + gap)))
        out = args.out / f"{name}.png"
        page.save(out, optimize=True)
        print(f"{out}: {page.width} x {page.height}")

    small, medium = FAMILIES
    weathers = ("sun", "clouds", "rain")
    for night in (False, True):
        time = "night" if night else "day"
        save(f"small-{time}", [[picture(small, slope, kind, night, answered) for kind in weathers for answered in (False, True)]
                               for slope in SLOPES])
        for answered, moment in ((False, "at-rest"), (True, "after-a-touch")):
            save(f"medium-{time}-{moment}", [[picture(medium, slope, kind, night, answered) for kind in weathers] for slope in SLOPES])
    for family, name in ((small, "small"), (medium, "medium")):
        save(f"{name}-not-known", [[picture(family, slope, "sun", night, answered, sky, road) for night in (False, True)
                                    for answered in ((False, True) if family == small else (True,))]
                                   for sky, road, slope in ((False, True, "steady"), (False, True, "care"), (True, False, "steady"))])
    # Noon, half past six (the last step of the day's art), seven (the first of the night's), eleven.
    hours = (720, 1110, 1140, 1380)
    save("hours", [[picture(medium, "steady", "sun", False, answered, minute=minute) for minute in hours] for answered in (False, True)]
         + [[picture(small, "steady", "sun", False, answered, minute=minute) for minute in hours for answered in (False, True)]])


def beside_the_dashes(night: bool) -> float:
    """The contrast of a road's dashes with the pale path under them, at the 5th percentile of its pixels."""
    path, strip = coast.art("path", "pale-night" if night else "pale")[0], coast.table()["layers"]["path"]
    first, last = (round((-strip["edge"] + units) / strip["depth"] * path.height) for units in (-3, 3))
    beside = np.asarray(path.convert("RGBA").convert("RGB"), float)[first:last]
    dashes = beside + (np.array(DASH_INK[night]) - beside) * DASH_STRENGTH
    return float(np.percentile(contrast(dashes, beside), 5))


def check(args: argparse.Namespace) -> int:
    """The least contrast of the ink in each word's room over every size, slope, light and fortieth of the road, he on his feet and in a
    run: the line's and the hint's on the bay's sky, the word's by the sky's piece on what is there beside it, the word's in the ground
    on the grass. How much sky is left between the grass along the path and the line or the word by the sky's piece at any text size (the
    whole room, which it fills at the largest), and between the grass and the piece. And the lighthouse: how much of it is in sight where
    it stands, and that no second one is."""
    known: dict[tuple, float] = {}
    least: dict[tuple, tuple[float, str]] = {}
    lights = [(kind, night, sky, road) for sky, road in ((True, True), (False, True), (True, False))
              for kind in (("sun", "clouds", "rain") if sky else ("sun",)) for night in (False, True)]
    seen, second = (math.inf, ""), (0.0, "")
    sky_left: dict[tuple, tuple[float, str]] = {}
    over: dict[tuple, float] = {}

    def held_over_the_grass(widget: Widget, where: str) -> None:
        def under(room):
            return room, lambda: coast.over_the_grass(widget.layout, np.linspace(room[0], room[2], 45), np.full(45, room[3]))

        for name, (key, measured) in (
                ("the line", under(widget.places.line)), ("the word", under(widget.places.energy[0])),
                ("the sky's piece", ((widget.weather, widget.layout.weather_place(widget.u)[1]),
                                     lambda: piece_over_the_grass(widget.layout, widget.weather, widget.u)))):
            key = (widget.points, widget.slope, *key)
            if key not in over:
                over[key] = measured()
            place = (widget.family, widget.slope, name)
            sky_left[place] = min(sky_left.get(place, (math.inf, "")), (over[key], where))

    def held(widget: Widget, name: str, room, where: str) -> None:
        # What is drawn there, so that a room is drawn once: the grass alone round the word in the ground; elsewhere the bay, the sky's
        # paint where it reaches into the room, and the strips where they do.
        light, shown = coast.lights(widget.weather, widget.knows_road, widget.night), ()
        if name != "ground":
            laid = coast.rows(widget.layout, widget.u, widget.tower)
            reach = any(min(laid[strip].top_edge(room[0]), laid[strip].top_edge(room[2])) < room[3] for strip in ("dunes", "path"))
            paint = tuple(box for box in sky_boxes(widget.weather, widget.layout, widget.u, sunk=True)
                          if box[0] < room[2] and room[0] < box[2] and box[1] < room[3] and room[1] < box[3])
            shown = (light["bay"], widget.tower, paint, (widget.slope, widget.u) if reach else ())
        key = (widget.points, tuple(round(side, 2) for side in room), shown, light["bank"] if name == "ground" or shown[-1] else "",
               widget.slope if name == "ground" else "")
        if key not in known:
            known[key] = least_contrast(widget.ink(name == "ground"), np.asarray(widget.backdrop(room).convert("RGB")))
        place = (widget.family, name, widget.weather, widget.night, widget.knows_road)
        if known[key] < least.get(place, (math.inf, ""))[0]:
            least[place] = known[key], where

    for family, sizes in SIZES.items():
        for size in sizes:
            for slope in SLOPES:
                for step in range(41):
                    for runs in (False, True):
                        for kind, night, sky, road in lights:
                            widget = Widget(family, slope, step / 40, kind, "grown", runs, sky, road, size)
                            widget.night = night
                            where = f"{size[0]} x {size[1]}, {slope}, u = {step / 40:g}{', running' if runs else ''}"
                            left, top, right, bottom = widget.places.line
                            held(widget, "line", (left, top, right, bottom + (widget.places.hint_height if widget.places.hint_under else 0)), where)
                            if widget.places.energy:
                                held(widget, "energy", widget.places.energy[0], where)
                            held(widget, "ground", widget.places.recovery[0], where)
                            if night or not road:
                                continue
                            if sky:
                                held_over_the_grass(widget, where)
                            for column, mirrored in coast.towers(widget.layout, coast.rows(widget.layout, widget.u, widget.tower)["bay"]):
                                share = coast.in_sight(widget.layout, widget.u, column)
                                if not mirrored and widget.tower != coast.OUT_OF_SIGHT and abs(column - widget.tower * size[0]) < 1e-6:
                                    seen = min(seen, (share, where))
                                else:
                                    second = max(second, (share, where))
    for (family, name, weather, night, road), (ratio, where) in sorted(least.items(), key=str):
        light = f"{weather or 'sky not known'}, {'night' if night else 'day'}{'' if road else ', road not known'}"
        print(f"{family:13} {name:7} {light:32} {ratio:5.2f}:1   {where}")
    for (family, slope, name), (points, where) in sky_left.items():
        print(f"{family:13} {slope:8} {name:15} {points:5.1f} pt over the grass   {where}")
    worst, lowest = min(ratio for ratio, _ in least.values()), min(points for points, _ in sky_left.values())
    # A full sketch: pencil and words on the page, nothing painted.
    worst = min([worst] + [float(contrast(INK[dark], np.array(PAPER[dark]))) for dark in (False, True)])
    line = min(beside_the_dashes(night) for night in (False, True))
    failed = worst < args.min or line < LEAST_LINE or lowest < coast.GAP or seen[0] < 0.4 or second[0] > 0.01
    print(f"least {worst:.2f}:1, {'ok' if worst >= args.min else 'under'} {args.min}:1; the dashes {line:.2f}:1 on their path; {lowest:.1f} pt of "
          f"sky over the grass; the lighthouse {seen[0]:.0%} in sight at the least ({seen[1]}), a second one {second[0]:.0%}")
    return 1 if failed else 0


def layout(args: argparse.Namespace) -> int:
    """This tool's copies against the Swift's numbers."""
    tiers = {tier: slope for slope, tier in sp.TIER_SLOPE.items()}
    pictures, values, wrong = json.loads(args.widgets.read_text())["pictures"], 0, []
    expected = sum(len(sizes) for sizes in SIZES.values()) * len(SLOPES) * 21 * 3 * 2
    for picture in pictures:
        size, slope, u = tuple(picture["size"]), tiers[picture["slope"]], picture["u"]
        laid = coast.Layout(size, picture["canvas"], sp.SLOPE_DEGREES[picture["slope"]])
        places = Places(laid, picture["canvas"], picture["sky"], u, picture["runs"])
        tower = lighthouse(laid, slope, picture["sky"], u, places)
        rows = {name: [row.x, row.length, row.depth, row.deep, row.top, row.fall] for name, row in coast.rows(laid, u, tower).items()}
        place, side = laid.weather_place(u)
        for name, swift, here in (
                ("line", picture["line"], places.line), ("answer", picture["answer"], places.answer),
                ("hint", [picture["hintUnder"]], [places.hint_under]), ("lighthouse", [picture["lighthouse"]], [tower]),
                ("piece", picture["piece"], [*place, side]),
                ("energy", picture["energy"][0], places.energy[0]), ("recovery", picture["recovery"][0], places.recovery[0]),
                *((name, picture["rows"][name], rows[name]) for name in coast.LAYERS)):
            values += len(swift)
            if len(swift) != len(here) or any(abs(a - b) > 1e-9 for a, b in zip(swift, here)):
                wrong.append(f"{picture['canvas']} {size} {slope} u = {u} {picture['sky']}: {name} is {swift} in Swift, {list(here)} here")
        if (picture["energy"][1], picture["recovery"][1]) != (places.energy[1], places.recovery[1]):
            wrong.append(f"{picture['canvas']} {size} {slope} u = {u} {picture['sky']}: a word stands at another edge")
    if len(pictures) != expected:
        wrong.append(f"{len(pictures)} pictures in the Swift's export, not {expected}")
    for line in wrong[:20]:
        print("FAIL:", line)
    print(f"render_widget_words layout: {f'{len(wrong)} differ from the Swift' if wrong else 'matches the Swift'} "
          f"({len(pictures):,} pictures, {values:,} values)")
    return 1 if wrong else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    drawn = commands.add_parser("sheet")
    drawn.add_argument("--out", type=Path, required=True)
    drawn.add_argument("--all", action="store_true", help="every place under every sky, after a touch")
    drawn.add_argument("--run", action="store_true", help="he runs")
    drawn.add_argument("--touch", action="store_true", help="outline where a touch answers")
    drawn.add_argument("--scale", type=int, default=2, help="px a point on the sheet")
    shown = commands.add_parser("show")
    shown.add_argument("--out", type=Path, required=True, help="the folder")
    shown.add_argument("--scale", type=int, default=2, help="px a point")
    shown.set_defaults(run=False, touch=False)
    states = commands.add_parser("every")
    states.add_argument("--out", type=Path, required=True, help="the folder")
    states.add_argument("--scale", type=int, default=2, help="px a point")
    for command in (drawn, shown, states):
        command.add_argument("--export", type=Path, help="run.sh export-widgets' JSON: with the pool of shadow under him")
    held = commands.add_parser("check")
    held.add_argument("--min", type=float, default=4.5)
    copied = commands.add_parser("layout")
    copied.add_argument("widgets", type=Path, help="run.sh export-widgets' JSON")
    args = parser.parse_args()
    return dict(sheet=sheet, show=show, every=every, check=check, layout=layout)[args.command](args) or 0


if __name__ == "__main__":
    sys.exit(main())
