#!/usr/bin/env python3
"""The words over the Home Screen widgets' picture, drawn off the Mac (25 December 2026, D-UI-25,
docs/plans/2026-12-24-clear-first-minute.md, sections 3.8.1 and 3.13), and their contrast.

Usage (a Python with numpy and a Pillow that has raqm, for the lining figures; run with -I):
    python3 -I tools/watercolor-art/render_widget_words.py sheet --out docs/reviews/media/2026-12-25-clear-widget/words.jpg
        [--all] [--run] [--touch] [--scale 2]
    python3 -I tools/watercolor-art/render_widget_words.py show --out docs/reviews/media/2026-12-25-clear-widget
    python3 -I tools/watercolor-art/render_widget_words.py check [--min 4.5]

`sheet` draws twelve moments, the four slopes at three places on the road, under the sun, the clouds, the rain and the moon in turn:
each on the small widget at rest, on the small widget after a touch and on the medium one after a touch. With `--all` every place is
drawn under every sky, after a touch; with `--run` he runs; with `--touch` the part of the picture a touch answers in is outlined.
`show` writes the two pictures to show a person, `day.jpg` and `evening.jpg`: two moments of a day each, on both sizes, at rest and
after a touch, with the corners a Home Screen gives them.
`check` holds the ink of the words against everything the light picture draws under them: the contrast ratio (WCAG 2.x relative
luminance) at the 5th percentile of the pixels, as check_scene_ink.py does for the scene Home. It fails when one is under `--min`.

The picture is the drawn widget's light one (`SceneDrawnLightView`) from the app's own files and the composition scene_picture.py
copies from the Swift: the sky's wash for the weather, the hill's under the ground line, the pencil line, the sky's piece, and the
first drawn frame of the clip (tools/widget-bake) at the picture's size, bent to the slope. The day's art until the middle of dusk,
then the night's. The words are in the widget's own fonts (`Shared/Fonts`), as large as fits (`minimumScaleFactor`), in the places
of `SceneLineBand` (`LINE_BAND` in scene_picture.py) and `SceneLinePlaces` (`Places` here): change them with the Swift.

Not drawn: the pool of shadow under his feet and the widget's rounded corners. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402
import render_picture as rp  # noqa: E402
import scene_picture as sp  # noqa: E402

K = still.K                                  # px a point the pictures are composed at
FAMILIES = ("systemSmall", "systemMedium")
FONTS = ROOT / "Shared" / "Fonts"
FRAMES = ROOT / "tools" / "widget-bake"
# The first frame of each age's walk and run (Widget/DrawnFigure's clips are baked from these; the older man never runs).
WALK = dict(child=FRAMES / "drawn-frames" / "walk", grown=FRAMES / "drawn-ages" / "middle-walk-v4",
            old=FRAMES / "drawn-ages" / "old-walk-v4b")
RUN = dict(child=FRAMES / "drawn-ages" / "child-run4-2s", grown=FRAMES / "drawn-ages" / "middle-run-v4", old=WALK["old"])

# SceneLineInk: the day's ink on the light art, chalk on the night's.
INK = {False: (0x26, 0x2C, 0x38), True: (0xF0, 0xEA, 0xDF)}
# SceneTheme.light/.dark paper: a sky without a weather.
PAPER = {False: (0xF7, 0xF4, 0xEE), True: (0x17, 0x1B, 0x26)}
# SceneLineBand: the small second line (its size, its height, the room it keeps), the two words' size and what the hill's keeps from
# the side and the bottom by family, the longest texts as multiples of their size, the share a text may shrink to, the ink's height.
HINT_SIZE, HINT_HEIGHT, HINT_WIDTH = 12.0, 14.0, 90.0
WORD = dict(systemSmall=dict(size=12.5, side=12.0, bottom=6.0), systemMedium=dict(size=14.0, side=16.0, bottom=7.0))
LONGEST_ENERGY, LONGEST_RECOVERY, LONGEST_ANSWER = 6.35, 10.2, 11.3
SMALLEST_SCALE, INK_HEIGHT = 0.55, 0.95
# SceneLinePlaces: the gaps beside the line, over the ground line and beside the sky's piece, the touch's least width and its reach
# under his feet; WatercolorSky: the paint of the sky's pieces on their sheets; SceneGeometry.sunDrop: how far the sun sinks at dusk,
# in weather sizes.
HINT_GAP, GAP, BESIDE = 8.0, 3.0, 5.0
LEAST_TOUCH, UNDER_FEET = 64.0, 8.0
LIGHT_REACH, SUN_WIDTH, SUN_DROP = 0.47, 1.9, 0.35
SHEET = dict(cloud=(0.10, 0.10, 0.83, 0.84), rain=(0.10, 0.10, 0.74, 0.63))
HINT = "Tap for more"

SKIES = ("sun", "clouds", "rain", "moon")
PLACES = (0.05, 0.5, 0.95)
SLOPES = ("go", "steady", "care", "recover")
WEATHER = dict(sun="clear", clouds="cloudy", rain="rain", moon="clear")
ENERGY = dict(sun="High energy", clouds="Medium energy", rain="Low energy", moon="High energy")
RECOVERY = dict(go="good", steady="normal", care="low", recover="very low")
CHILD, USUAL, OLD = "Slept 8 h 20, usually 7 h 36", "Slept 7 h 30, usually 7 h 36", "Slept 5 h 50, usually 7 h 36"
# The moments of the sheet, by slope and place: the sky, his age, whether the hint shows, the line at rest and what a touch turns it
# into. They are `WidgetFacts`' lines, and each says what its picture shows.
MOMENTS = {
    "go": (("sun", "child", True, "Slept 8 h 20, so you’re a kid", CHILD),
           ("clouds", "child", True, "Take a 25-min walk", "5,800 steps a day, goal 8,000"),
           ("moon", "child", False, "High energy today", CHILD)),
    "steady": (("clouds", "grown", True, "Slept 7 h 30, as usual", USUAL),
               ("sun", "grown", True, "In bed by 10:45 PM", USUAL),
               ("rain", "grown", False, "Low energy this evening", USUAL)),
    "care": (("rain", "old", True, "Slept 5 h 50, so you look old", OLD),
             ("clouds", "old", True, "Low recovery: take it easy", "Recovery 12% below usual"),
             ("sun", "old", False, "High energy until 8:45 PM", OLD)),
    "recover": (("clouds", "old", True, "Late to bed, so you look old", "Late to bed, so you look old"),
                ("rain", "old", True, "Very low recovery: easy day", "Recovery 23% below usual"),
                ("moon", "old", False, "High energy today", OLD)),
}
# The moments of `show`: the slope, the place on the road, and a moment as above. The last one has the longest English line there is.
SHOWN = {
    "day": (("care", 0.08, ("clouds", "old", True, "Slept 5 h 50, so you look old", OLD)),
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


def sky(weather: str, night: bool, size) -> Image.Image:
    return still.fill(rp.art(f"sky-{weather}", night), *size)


def luminance(rgb: np.ndarray) -> np.ndarray:
    c = np.asarray(rgb, np.float64) / 255
    linear = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return linear @ np.array([0.2126, 0.7152, 0.0722])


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
    and at which edge of its room each word stands."""

    def __init__(self, layout: sp.Layout, family: str, weather: str, u: float, runs: bool):
        width_pt, height_pt = layout.size
        band = sp.LINE_BAND[family]
        self.bottom, self.inset = band["bottom"] * height_pt, band["inset"]
        self.width = width_pt
        self.him = Him(layout, u, runs)
        rise = max(self.bottom - self.him.top, 0)
        self.line = (self.inset, band["top"] * height_pt - rise, width_pt - self.inset, self.bottom - rise)
        self.answer = self.line
        size = WORD[family]["size"]
        place, side = layout.weather_place(u)
        if family == "systemMedium":
            self.energy = self.beside_the_sky(layout, weather, u, place, side > 0, size, band["textSize"])
            if self.energy[0][1] == self.line[1]:
                self.answer = (self.line[0], self.line[1], self.energy[0][0] - HINT_GAP, self.line[3])
        else:
            self.energy = self.over_the_sky(layout, place, side > 0)
        self.recovery = self.in_the_hill(layout, WORD[family])

    def over_the_sky(self, layout, place, at_right: bool):
        under = max(place[1] - SUN_WIDTH * LIGHT_REACH * layout.weather_size - 1, self.bottom)
        left, right = self.inset, self.width - self.inset
        hair = self.him.head(under)
        if hair and at_right:
            left = min(max(left, hair[1]), right)
        elif hair:
            right = max(min(right, hair[0]), left)
        return (left, self.bottom, right, under), "right" if at_right else "left"

    def beside_the_sky(self, layout, weather: str, u: float, place, at_right: bool, size: float, line_size: float):
        paint, lowest = sky_paint(weather, layout, u)
        width_pt, high = LONGEST_ENERGY * size, 18.0
        left_of, right_of, level = paint[0] - BESIDE - width_pt, paint[2] + BESIDE, place[1] - high / 2
        middle = place[0] - width_pt / 2
        inner, outer = (left_of, right_of) if at_right else (right_of, left_of)
        ground = min(layout.ground_y(outer), layout.ground_y(outer + width_pt))
        end = min(level + high, ground - GAP - 1)
        begin = max(end - high, self.bottom - 1)
        choices = (((inner, level, inner + width_pt, level + high), "right" if at_right else "left"),
                   ((middle, lowest + 1, middle + width_pt, lowest + 1 + high), "middle"),
                   ((outer, begin, outer + width_pt, max(end, begin)), "left" if at_right else "right"))
        for room, edge in choices:
            if self.is_free(layout, room, size):
                return room, edge
        if not at_right:
            return (middle, paint[3] + 1, middle + width_pt, paint[3] + 1 + high), "middle"
        x = min(max(middle, self.line[0] + LONGEST_ANSWER * line_size + HINT_GAP), self.line[2] - width_pt)
        return (x, self.line[1], x + width_pt, self.line[3]), "left"

    def is_free(self, layout, room, size: float) -> bool:
        left, top, right, bottom = room
        if bottom - top < size * INK_HEIGHT or left < self.inset or right > self.width - self.inset or top < self.bottom - 1:
            return False
        return bottom + GAP <= min(layout.ground_y(left), layout.ground_y(right)) and not self.him.meets(room)

    def in_the_hill(self, layout, word):
        width_pt, height_pt = layout.size
        at_right = layout.ground_y(0) > layout.ground_y(width_pt)
        across = max(min(LONGEST_RECOVERY * word["size"], width_pt - 2 * word["side"]), 0)
        left = width_pt - word["side"] - across if at_right else word["side"]
        bottom = height_pt - word["bottom"] * height_pt / 170
        top = min(max(layout.ground_y(left), layout.ground_y(left + across)) + GAP, bottom)
        return (left, top, left + across, bottom), "right" if at_right else "left"


def sky_paint(weather: str, layout: sp.Layout, u: float):
    """The box of the sky's paint where it stands by day, and how low it comes with the sun sinking at dusk."""
    boxes, lowest = [], 0.0
    for name, (x, y, w, h) in sp.sky_pieces(weather, layout, u):
        if name in ("sun", "moon"):
            reach = LIGHT_REACH * w
            box = (x + w / 2 - reach, y + h / 2 - reach, x + w / 2 + reach, y + h / 2 + reach)
        else:
            a, b, c, d = SHEET[name]
            box = (x + a * w, y + b * h, x + (a + c) * w, y + (b + d) * h)
        boxes.append(box)
        lowest = max(lowest, box[3] + (SUN_DROP * layout.weather_size if name == "sun" else 0))
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)), lowest


class Widget:
    """One Home Screen widget at its reference size."""

    def __init__(self, family: str, slope: str, u: float, kind: str, age: str, runs: bool = False):
        self.family, self.u, self.age, self.runs = family, u, age, runs
        self.night, self.weather = kind == "moon", WEATHER[kind]
        self.points = sp.REFERENCE_SIZE[family]
        self.size = (self.points[0] * K, self.points[1] * K)
        self.layout = sp.Layout(self.points, family, sp.SLOPE_DEGREES[sp.TIER_SLOPE[slope]])
        self.band = sp.LINE_BAND[family]
        self.places = Places(self.layout, family, self.weather, u, runs)

    def backdrop(self) -> Image.Image:
        """`SceneDrawnLightBackdrop`: the sky, the hill, the line, the piece."""
        width_px, height_px = self.size
        picture = sky(self.weather, self.night, self.size)
        hill = still.fill(rp.art("hill", self.night), width_px, height_px)
        if self.weather == "rain":
            shade = PAPER[True] if self.night else (0x6F, 0x7F, 0xA6)
            hill = Image.blend(hill, Image.new("RGBA", self.size, shade + (255,)), 0.2)
        line = [(x * K, y * K) for x, y in self.layout.ground_polyline]
        ground = Image.new("L", self.size, 0)
        ImageDraw.Draw(ground).polygon(line + [(width_px, height_px), (0, height_px)], fill=255)
        picture.paste(hill, (0, 0), ground)
        pencil = Image.new("RGBA", self.size, (0, 0, 0, 0))
        ImageDraw.Draw(pencil).line(line, fill=still.PENCIL[self.night] + (round(255 * still.PENCIL_OPACITY),),
                                    width=round(still.PENCIL_WIDTH * K), joint="curve")
        picture.alpha_composite(pencil)
        for name, rect in sp.sky_pieces(self.weather, self.layout, self.u):
            if name == ("sun" if self.night else "moon"):
                continue
            x, y, w, h = (v * K for v in rect)
            piece = rp.art(name, self.night and name in ("cloud", "rain")).resize((max(1, round(w)), max(1, round(h))), Image.LANCZOS)
            sheet = Image.new("RGBA", self.size, (0, 0, 0, 0))
            sheet.paste(piece, (round(x), round(y)))
            picture.alpha_composite(sheet)
        return picture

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
        ImageDraw.Draw(picture).text((x * K, baseline * K), text, font=words_font(size * K), fill=INK[self.night],
                                     anchor=dict(left="ls", middle="ms", right="rs")[edge], features=["lnum"])

    def rest(self, picture: Image.Image, text: str, hint: bool) -> None:
        """The line at rest, and the small second line: under it on the small widget, beside it on the medium one."""
        left, top, right, bottom = self.places.line
        beside = hint and self.family == "systemMedium"
        if beside:
            right -= width(HINT, HINT_SIZE, "Regular") + HINT_GAP
        self.set_text(picture, text, self.band["textSize"], (left, top, right, bottom), "left")
        if not hint:
            return
        draw, font = ImageDraw.Draw(picture), words_font(HINT_SIZE * K, "Regular")
        if beside:
            baseline = (top + bottom) / 2 + 0.3 * self.band["textSize"]
            draw.text(((self.points[0] - self.band["inset"]) * K, baseline * K), HINT, font=font, fill=INK[self.night], anchor="rs")
        else:
            draw.text((left * K, (bottom + HINT_HEIGHT / 2 + 0.3 * HINT_SIZE) * K), HINT, font=font, fill=INK[self.night], anchor="ls")

    def answer(self, picture: Image.Image, text: str, energy: str, recovery: str) -> None:
        """What a touch writes: the line, the word by the sky's piece, the word in the hill."""
        word = WORD[self.family]["size"]
        self.set_text(picture, text, self.band["textSize"], self.places.answer, "left")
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
        strip = bottom + (HINT_HEIGHT if hint and self.family == "systemSmall" else 0)
        for box in ((column, bottom, column + reach, end), (0, 0, self.points[0], strip)):
            draw.rectangle([v * K for v in box], outline=(0xE8, 0x73, 0x5C, 255), width=2)


def draw(family: str, slope: str, u: float, moment, answered: bool, args: argparse.Namespace, kind: str | None = None) -> Image.Image:
    own_kind, age, hint, line, number = moment
    kind = kind or own_kind
    widget = Widget(family, slope, u, kind, age, args.run)
    picture = widget.backdrop()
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


def check(args: argparse.Namespace) -> int:
    """The least contrast of the ink in each word's rooms, over every slope and place: the line's and the hint's on the sky, the
    word's by the piece on the sky beside it, the word's in the hill on the hill's wash."""
    worst = math.inf

    def held(name: str, family: str, night: bool, weather: str | None, ratio: float) -> None:
        nonlocal worst
        worst = min(worst, ratio)
        print(f"{family:13} {name:8} {'night' if night else 'day':6} {weather or 'no forecast':12} {ratio:5.2f}:1")

    for family in FAMILIES:
        for night in (False, True):
            kinds = ("moon", "clouds", "rain") if night else ("sun", "clouds", "rain")
            held("line", family, night, None, float(contrast(INK[night], np.array(PAPER[night]))))
            for kind in kinds:
                least = dict(line=math.inf, energy=math.inf, recovery=math.inf)
                for slope in SLOPES:
                    for u in np.linspace(0, 1, 11):
                        widget = Widget(family, slope, float(u), kind, "grown")
                        widget.night = night
                        pixels = np.asarray(widget.backdrop().convert("RGB"))
                        left, top, right, bottom = widget.places.line
                        if family == "systemSmall":
                            bottom += HINT_HEIGHT
                        rooms = dict(line=(left, top, right, bottom), energy=widget.places.energy[0], recovery=widget.places.recovery[0])
                        for name, (x0, y0, x1, y1) in rooms.items():
                            region = pixels[round(y0 * K):round(y1 * K), round(x0 * K):round(x1 * K)].reshape(-1, 3)
                            least[name] = min(least[name], float(np.percentile(contrast(INK[night], region), 5)))
                for name, ratio in least.items():
                    held(name, family, night, WEATHER[kind], ratio)
    print(f"least {worst:.2f}:1, {'ok' if worst >= args.min else 'under'} {args.min}:1")
    return 0 if worst >= args.min else 1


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
    held = commands.add_parser("check")
    held.add_argument("--min", type=float, default=4.5)
    args = parser.parse_args()
    if args.command == "check":
        return check(args)
    (show if args.command == "show" else sheet)(args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
