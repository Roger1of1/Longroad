#!/usr/bin/env python3
"""The one line of words in the Home Screen widgets' sky, drawn over their picture off the Mac (25 December 2026, D-UI-25,
docs/plans/2026-12-24-clear-first-minute.md, section 3.8.1), and its contrast.

Usage (a Python with numpy and a Pillow that has raqm, for the lining figures; run with -I):
    python3 -I tools/watercolor-art/render_widget_words.py sheet --out docs/reviews/media/2026-12-25-clear-widget/words.jpg
        [--all] [--touch] [--scale 2]
    python3 -I tools/watercolor-art/render_widget_words.py check [--min 4.5]

`sheet` draws the small and the medium widget on the four slopes at three places on the road, under the sun, the clouds, the rain and
the moon in turn; with `--all` every sky at every place. With `--touch` the part of the picture a touch answers in is outlined.
`check` holds the words' ink against every sky the light picture draws: the contrast ratio (WCAG 2.x relative luminance) at the 5th
percentile of the band's pixels, as check_scene_ink.py does for the scene Home. It fails when one is under `--min`.

The picture is the drawn widget's light one (`SceneDrawnLightView`) from the app's own files and the composition scene_picture.py
copies from the Swift: the sky's wash for the weather, the hill's under the ground line, the pencil line, the sky's piece, and the
walk's first drawn frame (tools/widget-bake) at the picture's size, bent to the slope. The day's art until the middle of dusk, then
the night's. The words are in the widget's own fonts (`Shared/Fonts`), where `SceneLineBand` and `SceneLinePlaces` put them
(`LINE_BAND` below them in scene_picture.py), and as large as fits (`minimumScaleFactor`).

Not drawn: the pool of shadow under his feet and the widget's rounded corners. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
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
# The walk's first frame of each age (Widget/DrawnFigure's clips are baked from these).
WALK = dict(child=FRAMES / "drawn-frames" / "walk", grown=FRAMES / "drawn-ages" / "middle-walk-v4",
            old=FRAMES / "drawn-ages" / "old-walk-v4b")

# DrawnFigureWordsInk: the day's ink on the light art, chalk on the night's.
INK = {False: (0x26, 0x2C, 0x38), True: (0xF0, 0xEA, 0xDF)}
# SceneTheme.light/.dark paper: a sky without a weather.
PAPER = {False: (0xF7, 0xF4, 0xEE), True: (0x17, 0x1B, 0x26)}
# SceneLineBand and SceneLinePlaces: the small second line ("Tap for why"): its size, its height, the room it keeps, the gap beside
# the medium widget's line; the line may shrink to this share of its size; the touch's least width and its reach under his feet.
HINT_SIZE, HINT_HEIGHT, HINT_WIDTH, HINT_GAP = 12.0, 14.0, 90.0, 8.0
SMALLEST_SCALE = 0.6
LEAST_TOUCH, UNDER_FEET = 64.0, 8.0
HINT = "Tap for why"

# What is drawn where: (sky, line, age, the hint shows), by slope and place, for `sheet` without `--all`. The lines are
# `WidgetFacts`'; each says what its picture shows, and each of the longest ones is there once at least.
SKIES = ("sun", "clouds", "rain", "moon")
PLACES = (0.05, 0.5, 0.95)
SLOPES = ("go", "steady", "care", "recover")
CELLS = {
    "systemSmall": {
        "go": (("sun", "High energy: walk 25 min", "child", True), ("clouds", "Medium energy until 10:30 AM", "child", False),
               ("moon", "High energy: get outside", "child", False)),
        "steady": (("clouds", "Medium energy: walk 40 min", "grown", True), ("rain", "Low energy: bed by 10:45 PM", "grown", True),
                   ("rain", "Low energy this evening", "grown", False)),
        "care": (("rain", "Slept less, so old today", "old", False), ("sun", "Low recovery: take it easy", "old", True),
                 ("clouds", "Uphill: low recovery", "old", False)),
        "recover": (("clouds", "Very low recovery: easy day", "old", True), ("rain", "Steep: very low recovery", "old", False),
                    ("moon", "Clear sky: high energy", "old", False)),
    },
    "systemMedium": {
        "go": (("clouds", "Medium energy: walk 40 min", "child", True), ("sun", "High energy: carry on", "child", True),
               ("rain", "Low energy: bed by 10:45 PM", "child", False)),
        "steady": (("sun", "High energy: walk 25 min", "grown", True), ("clouds", "Medium energy until 10:30 AM", "grown", False),
                   ("moon", "High energy today", "grown", False)),
        "care": (("rain", "Low recovery: take it easy", "old", True), ("rain", "Late to bed, so old today", "old", False),
                 ("sun", "Low recovery: take it easy", "old", False)),
        "recover": (("sun", "Very low recovery: easy day", "old", True), ("clouds", "Clouds: medium energy", "old", False),
                    ("rain", "Steep: very low recovery", "old", False)),
    },
}
WEATHER = dict(sun="clear", clouds="cloudy", rain="rain", moon="clear")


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


class Widget:
    """One Home Screen widget at its reference size."""

    def __init__(self, family: str, slope: str, u: float, kind: str, age: str):
        self.family, self.u, self.age = family, u, age
        self.night, self.weather = kind == "moon", WEATHER[kind]
        self.points = sp.REFERENCE_SIZE[family]
        self.size = (self.points[0] * K, self.points[1] * K)
        self.layout = sp.Layout(self.points, family, sp.SLOPE_DEGREES[sp.TIER_SLOPE[slope]])
        self.band = sp.LINE_BAND[family]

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
        """The walk's first frame, its ground point on the line, bent to the slope (`PlaceholderLayout.figureShear`)."""
        folder = WALK[self.age]
        build = json.loads((folder / "build.json").read_text())
        frame = Image.open(folder / "frame-00.png").convert("RGBA")
        scale = self.layout.figure_height * K / figure_parts.TABLE["figureHeight"] / build["pxPerUnit"]
        gx, gy = (v * K for v in self.layout.ground_point(self.u))
        ox, oy = build["originPx"]
        shear = -math.tan(self.layout.slope_radians)          # y down: the road climbs to the right on an uphill
        # Output to input: undo the shear about the ground point, then the scale about the frame's origin.
        a, b, c = 1 / scale, 0.0, ox - gx / scale
        d, e, f = -shear / scale, 1 / scale, oy - gy / scale + shear * gx / scale
        picture.alpha_composite(frame.transform(self.size, Image.AFFINE, (a, b, c, d, e, f), resample=Image.BICUBIC))

    def words(self, picture: Image.Image, text: str, hint: bool) -> None:
        """The line in its band, as large as fits, and the small second line: under it on the small widget, beside it on the medium."""
        draw = ImageDraw.Draw(picture)
        ink = INK[self.night]
        band = self.band
        top, height = band["top"] * self.points[1], (band["bottom"] - band["top"]) * self.points[1]
        left, room = band["inset"], self.points[0] - 2 * band["inset"]
        beside = hint and self.family == "systemMedium"
        if beside:
            room -= width(HINT, HINT_SIZE, "Regular") + HINT_GAP
        size = band["textSize"]
        size *= max(min(1.0, room / width(text, size)), SMALLEST_SCALE)
        baseline = top + height / 2 + 0.3 * band["textSize"]            # the line's box is 0.9 em over the baseline and 0.3 under
        draw.text((left * K, baseline * K), text, font=words_font(size * K), fill=ink, anchor="ls", features=["lnum"])
        if not hint:
            return
        font = words_font(HINT_SIZE * K, "Regular")
        if beside:
            draw.text(((self.points[0] - band["inset"]) * K, baseline * K), HINT, font=font, fill=ink, anchor="rs")
        else:
            under = top + height + HINT_HEIGHT / 2 + 0.3 * HINT_SIZE
            draw.text((left * K, under * K), HINT, font=font, fill=ink, anchor="ls")

    def outline(self, picture: Image.Image, hint: bool) -> None:
        """`SceneLinePlaces`: where a touch answers, his column and the words' strip."""
        draw = ImageDraw.Draw(picture)
        x, y = self.layout.ground_point(self.u)
        bottom = self.band["bottom"] * self.points[1]
        reach = max(LEAST_TOUCH, self.layout.figure_size)
        column = min(max(x - reach / 2, 0), self.points[0] - reach)
        end = min(y + UNDER_FEET, self.points[1])
        strip = bottom + (HINT_HEIGHT if hint and self.family == "systemSmall" else 0)
        for box in ((column, bottom, column + reach, end), (0, 0, self.points[0], strip)):
            draw.rectangle([v * K for v in box], outline=(0xE8, 0x73, 0x5C, 255), width=2)


def draw(family: str, slope: str, u: float, kind: str, text: str, age: str, hint: bool, touch: bool) -> Image.Image:
    widget = Widget(family, slope, u, kind, age)
    picture = widget.backdrop()
    widget.draw_figure(picture)
    widget.words(picture, text, hint)
    if touch:
        widget.outline(picture, hint)
    return picture.convert("RGB")


def sheet(args: argparse.Namespace) -> None:
    gap = 12 * args.scale
    rows: list[list[Image.Image]] = []
    for slope in SLOPES:
        if args.all:
            for family in FAMILIES:
                cells = CELLS[family][slope]
                rows.append([draw(family, slope, u, kind, text, age, hint, args.touch)
                             for u, (_, text, age, hint) in zip(PLACES, cells) for kind in SKIES])
        else:
            rows.append([draw(family, slope, u, kind, text, age, hint, args.touch)
                         for family in FAMILIES for u, (kind, text, age, hint) in zip(PLACES, CELLS[family][slope])])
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


def check(args: argparse.Namespace) -> int:
    worst = math.inf
    for family in FAMILIES:
        size = tuple(v * K for v in sp.REFERENCE_SIZE[family])
        band = sp.LINE_BAND[family]
        # The words' region: the band, and on the small widget the second line under it.
        bottom = band["bottom"] * size[1] + (HINT_HEIGHT * K if family == "systemSmall" else 0)
        region = (slice(round(band["top"] * size[1]), round(bottom)), slice(round(band["inset"] * K), round(size[0] - band["inset"] * K)))
        for night in (False, True):
            for weather in ("clear", "cloudy", "rain", None):
                if weather is None:
                    ratio = float(contrast(INK[night], np.array(PAPER[night])))
                else:
                    pixels = np.asarray(sky(weather, night, size).convert("RGB"))[region].reshape(-1, 3)
                    ratio = float(np.percentile(contrast(INK[night], pixels), 5))
                worst = min(worst, ratio)
                print(f"{family:13} {'night' if night else 'day':6} {weather or 'no forecast':12} {ratio:5.2f}:1")
    print(f"least {worst:.2f}:1, {'ok' if worst >= args.min else 'under'} {args.min}:1")
    return 0 if worst >= args.min else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    drawn = commands.add_parser("sheet")
    drawn.add_argument("--out", type=Path, required=True)
    drawn.add_argument("--all", action="store_true", help="every sky at every place")
    drawn.add_argument("--touch", action="store_true", help="outline where a touch answers")
    drawn.add_argument("--scale", type=int, default=2, help="px a point on the sheet")
    held = commands.add_parser("check")
    held.add_argument("--min", type=float, default=4.5)
    args = parser.parse_args()
    if args.command == "check":
        return check(args)
    sheet(args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
