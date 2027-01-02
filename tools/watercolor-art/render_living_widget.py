#!/usr/bin/env python3
"""The picture of the Home Screen widget in which he lives, drawn off the Mac, and its checks (26 December 2026, D-UI-27 and D-UI-31;
docs/handoffs/coast-widget.md).

Usage (a Python with numpy and Pillow; run with -I):
    python3 -I tools/watercolor-art/render_living_widget.py sheet --out SHEET.png [--export WIDGETS.json] [--scale 2]
    python3 -I tools/watercolor-art/render_living_widget.py check
    python3 -I tools/watercolor-art/render_living_widget.py layout WIDGETS.json

`sheet` draws the four roads under the sun, the clouds and the rain and at night, on the medium and on the small widget; with `--unknown`
instead what a day without a reading looks like: a pale sky, or a pale road with dashes, by day and by night.
`check` measures the pictures on every size of widget, road and fortieth of it, he on his feet and in a run: the lighthouse, whole in sight
wherever it stands, on the medium widget at every step and on the small one never, and no second one; sea in sight between the dunes and
its horizon; sky between the highest tufts along the path and the sun, the moon and the clouds; and the dashes of a road not known, 3:1
against the path beside them.
`layout` holds what widget_coast.py copies of the Swift, the sky's piece, the coast's layers and its lighthouse, against the Swift's own
numbers (`tools/figure-rig/app-probe/run.sh export-widgets WIDGETS.json`; `run.sh check` runs it).

The picture is the light one of `SceneDrawnLightView` laid out as `SceneComposition.living`: the bay, the sky's piece in it, the dunes, the
path, the dashes of a road not known or his pool of shadow (with `--export`, the Swift's), the grass, and over them the first drawn frame
of his walk (tools/widget-bake), bent to the slope. The day's art until the middle of dusk, then the night's. Not drawn: the widget's rounded
corners. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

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
FAMILIES = ("systemMedium", "systemSmall")
# HomeScreenWidgets.sizes (Tests/SceneRenderingTests): the widgets on every iPhone Longroad runs on.
SIZES = dict(systemSmall=((170, 170), (169, 169), (159, 159), (158, 158), (155, 155), (148, 148), (141, 141)),
             systemMedium=((364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)))
SLOPES = ("go", "steady", "care", "recover")
WEATHERS = ("clear", "cloudy", "rain")
# The first frame of each age's walk and run (the widget's clips are baked from these; the older man never runs).
FRAMES = ROOT / "tools" / "widget-bake"
WALK = dict(child=FRAMES / "drawn-frames" / "walk", middle=FRAMES / "drawn-ages" / "middle-walk-v4", old=FRAMES / "drawn-ages" / "old-walk-v4b")
RUN = dict(child=FRAMES / "drawn-ages" / "child-run4-2s", middle=FRAMES / "drawn-ages" / "middle-run-v4")
# SceneTheme: the dashes of a road not known (its pattern, its width); SceneCoastLight.dashes: their ink by day and by night, how
# strong its stroke is, and the least contrast of that line with the path beside it.
DASHES, DASH_WIDTH = (6, 4), 1.5
DASH_INK, DASH_STRENGTH, LEAST_LINE = {False: (0x2B, 0x26, 0x20), True: (0xF2, 0xEA, 0xD8)}, 0.6, 3.0
# WatercolorArt.Shadow: the pool of shadow on the coast's path, its colour and how dark it is from its middle to its ends.
POOL, POOL_STOPS = (0x48, 0x2E, 0x1C), ((0, 0.42), (0.55, 0.26), (1, 0))
# What `check` asks for: how much of the lighthouse the ground may hide; how much of the width shows at least `WATER` points of sea; and the
# least sky over the grass (points; the layout keeps 3 from it, `LIVING_ROOMS`, and a tuft here and there is higher than the rest).
HIDDEN, SEA, WATER, LEAST_AIR = 0.01, 0.3, 4.0, 1.0
# `sheet`: who walks on each road, and where on it.
WHO = dict(go=("child", 0.42), steady=("middle", 0.42), care=("middle", 0.34), recover=("old", 0.32))
WALLPAPER = (0xD9, 0xE1, 0xE8)
# How high each age stands, in figure units (the standing clip's highest column, in the table of the clips the widget played until 1 January 2027).
CLIPS = json.loads((ROOT / "Widget" / "DrawnFigure" / "drawn-clips.json").read_text())
TALL = {age: max(CLIPS["clips"][f"{age}.stand"]["tops"]["heights"]) / CLIPS["pxPerUnit"] for age in ("child", "middle", "old")}


def bend(fall: float, tall: float | None, foot: tuple[float, float], scale: float = 1, origin: tuple[float, float] | None = None) -> tuple:
    """`SceneFigureBend`, as Pillow's PERSPECTIVE wants it: from the picture back to the drawing. He stands on `foot` in the picture, on `origin`
    in the drawing (None: there too), `tall` high in the picture (None: slanted from his soles to his hair), `scale` times the drawing's
    size; `fall`: the road's gradient, y down. All in pixels."""
    (x, y), (ox, oy) = foot, origin or foot
    k = fall / (sp.UPRIGHT * tall) if tall else 0
    whole = 1 - k * x
    return ((ox * k + 1 / scale) / whole, 0, (ox * whole - x / scale) / whole,
            (oy * k - fall / scale) / whole, 1 / scale / whole, (oy * whole + (fall * x - y) / scale) / whole, k / whole, 0)


@lru_cache(None)
def sky_piece(name: str, night: bool, size: tuple[int, int], turned: bool) -> Image.Image:
    """One of the sky's pieces at its size: the night's where there is one (the moon has only that), turned over left for right."""
    piece = rp.art(name, name == "moon" or night and name != "sun").resize(size, Image.LANCZOS)
    return piece.transpose(Image.FLIP_LEFT_RIGHT) if turned else piece


class Widget:
    """One widget, at its reference size or at `size`. `weather` None: no reading of the energy; `knows_road`: a reading of the recovery."""

    def __init__(self, family: str, slope: str, u: float, weather: str | None, night: bool = False, age: str = "middle", runs: bool = False,
                 knows_road: bool = True, size=None):
        self.family, self.slope, self.u, self.weather, self.night = family, slope, u, weather, night
        self.age, self.runs, self.knows_road = age, runs, knows_road
        self.points = size or sp.REFERENCE_SIZE[family]
        self.size = (round(self.points[0] * K), round(self.points[1] * K))
        self.layout = sp.Layout(self.points, family, sp.SLOPE_DEGREES[sp.TIER_SLOPE[slope]], composition="living")
        self.tower = coast.lighthouse(self.layout, slope, weather, u, runs)
        self.rows = coast.rows(self.layout, u, self.tower)
        self.shares: dict | None = None  # of the sun and of the moon at an hour of the day (`at`); None: one of them, whole

    def at(self, minute: float) -> Widget:
        """The light at `minute` of the day (`SceneDaylight`): the night's art from the middle of dusk, the sun sinking as it fades."""
        self.shares = times.daylight(minute)
        self.night = self.shares["night"] >= 0.5
        return self

    def layer(self, picture: Image.Image, name: str) -> None:
        coast.draw(picture, self.rows[name], name, coast.lights(self.weather, self.knows_road, self.night)[name], self.points[0], K)

    def backdrop(self, pools: dict | None = None) -> Image.Image:
        """`SceneDrawnLightBackdrop` on the coast. `pools`: the Swift's pools of shadow (`swift_pools`); None: none is drawn."""
        picture = Image.new("RGBA", self.size, (0, 0, 0, 255))
        self.layer(picture, "bay")
        self.draw_piece(picture)
        self.layer(picture, "dunes")
        self.layer(picture, "path")
        if not self.knows_road:
            self.draw_dashes(picture)
        elif pools:
            self.draw_pool(picture, pools)
        self.layer(picture, "bank")
        return picture

    def draw_piece(self, picture: Image.Image) -> None:
        for name, rect, *turned in sp.sky_pieces(self.weather, self.layout, self.u) if self.weather else ():
            share = (self.shares or dict(sun=not self.night, moon=self.night)).get(name, 1)
            if not share:
                continue
            drop = coast.SUN_DROP * self.layout.weather_size * (1 - share) if name == "sun" else 0
            x, y, w, h = (v * K for v in (rect[0], rect[1] + drop, rect[2], rect[3]))
            sheet = Image.new("RGBA", picture.size, (0, 0, 0, 0))
            sheet.paste(times.fade(sky_piece(name, self.night, (max(1, round(w)), max(1, round(h))), any(turned)), share), (round(x), round(y)))
            picture.alpha_composite(sheet)

    def draw_dashes(self, picture: Image.Image) -> None:
        """The dashes along the ground line, with round ends."""
        (ax, ay), (bx, by) = self.layout.ground_polyline
        length = math.hypot(bx - ax, by - ay)
        across, down = (bx - ax) / length, (by - ay) / length
        sheet = Image.new("RGBA", picture.size, (0, 0, 0, 0))
        pen, colour = ImageDraw.Draw(sheet), DASH_INK[self.night] + (round(255 * DASH_STRENGTH),)
        half = DASH_WIDTH / 2
        for start in np.arange(0, length, sum(DASHES)):
            ends = [((ax + across * along) * K, (ay + down * along) * K) for along in (start, start + DASHES[0])]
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
        """The clip's first frame, its ground point on the line, bent to the slope (`SceneFigureBend`)."""
        folder = (RUN if self.runs else WALK)[self.age]
        build = json.loads((folder / "build.json").read_text())
        with Image.open(sorted(folder.glob("frame-*.png"))[0]) as first:
            frame = first.convert("RGBA")
        unit = self.layout.figure_height * K / figure_parts.TABLE["figureHeight"]
        foot = tuple(v * K for v in self.layout.ground_point(self.u))
        back = bend(self.layout.figure_shear, TALL[self.age] * unit, foot, unit / build["pxPerUnit"], build["originPx"])
        picture.alpha_composite(frame.transform(self.size, Image.PERSPECTIVE, back, resample=Image.BICUBIC))


@lru_cache(None)
def swift_pools(export: Path | None) -> dict | None:
    """The pools of shadow in the Swift's export, by age, slope, whether he runs, sky, night and the side of the sky's piece."""
    if export is None:
        return None
    tiers = {tier: slope for slope, tier in sp.TIER_SLOPE.items()}
    return {(pool["age"], tiers[pool["slope"]], pool["runs"], pool["sky"], pool["night"], int(pool["side"])): pool
            for pool in json.loads(export.read_text())["pools"]}


# ---------------------------------------------------------------------------------------------------------------------------
# To look at
# ---------------------------------------------------------------------------------------------------------------------------

def page(rows: list[list[Image.Image]], gap: int) -> Image.Image:
    """The pictures in rows on a plain Home Screen colour."""
    sheet = Image.new("RGB", (max(sum(one.width + gap for one in row) for row in rows) + gap, sum(row[0].height + gap for row in rows) + gap),
                      WALLPAPER)
    y = gap
    for row in rows:
        x = gap
        for one in row:
            sheet.paste(one.convert("RGB"), (x, y))
            x += one.width + gap
        y += row[0].height + gap
    return sheet


def sheet(args: argparse.Namespace) -> int:
    pools = swift_pools(args.export)

    def picture(family: str, slope: str, weather: str | None, night: bool, knows_road: bool = True) -> Image.Image:
        age, u = WHO[slope]
        widget = Widget(family, slope, u, weather, night, age, knows_road=knows_road)
        drawn = widget.backdrop(pools)
        widget.draw_figure(drawn)
        return drawn if args.scale == K else drawn.resize([round(side * args.scale / K) for side in drawn.size], Image.LANCZOS)

    if args.unknown:
        lights = [(weather, night, road) for weather, road in ((None, True), ("clear", False)) for night in (False, True)]
        slopes = ("steady",)
    else:
        lights = [(weather, False, True) for weather in WEATHERS] + [("clear", True, True)]
        slopes = SLOPES
    made = page([[picture(family, slope, *light) for family in FAMILIES for light in lights] for slope in slopes], 8 * args.scale)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    made.save(args.out)
    print(f"{args.out}: {made.width} x {made.height}")
    return 0


# ---------------------------------------------------------------------------------------------------------------------------
# Checks
# ---------------------------------------------------------------------------------------------------------------------------

def luminance(rgb: np.ndarray) -> np.ndarray:
    c = np.asarray(rgb, np.float64) / 255
    linear = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return linear @ np.array([0.2126, 0.7152, 0.0722])


def beside_the_dashes(night: bool) -> float:
    """The contrast (WCAG 2.x) of a road's dashes with the pale path under them, at the 5th percentile of its pixels."""
    path, strip = coast.art("path", "pale-night" if night else "pale")[0], coast.table()["layers"]["path"]
    first, last = (round((-strip["edge"] + units) / strip["depth"] * path.height) for units in (-3, 3))
    beside = np.asarray(path.convert("RGBA").convert("RGB"), float)[first:last]
    dashes = beside + (np.array(DASH_INK[night]) - beside) * DASH_STRENGTH
    one, other = luminance(dashes), luminance(beside)
    return float(np.percentile((np.maximum(one, other) + 0.05) / (np.minimum(one, other) + 0.05), 5))


@lru_cache(None)
def lowest_paint(name: str) -> tuple[np.ndarray, np.ndarray]:
    """The lowest paint of a sky piece in each column that has any, a quarter of its colour seen: shares of its sheet's width and height."""
    painted = np.asarray(rp.art(name, False))[..., 3] >= 64
    columns = np.flatnonzero(painted.any(0))
    return (columns + 0.5) / painted.shape[1], (painted.shape[0] - painted[::-1].argmax(0)[columns]) / painted.shape[0]


def piece_over_the_grass(widget: Widget) -> float:
    """The sky left between the paint of the sky's piece by day and the grass along the path (points); not the rain's, which falls into it."""
    pieces = [piece for piece in sp.sky_pieces(widget.weather, widget.layout, widget.u) if piece[0] != "rain"]
    found = []
    for name, (x, y, w, h), *turned in pieces:
        across, down = lowest_paint(name)
        found.append(coast.over_the_grass(widget.layout, x + (1 - across if any(turned) else across) * w, y + down * h))
    return min(found)


def sea_in_sight(widget: Widget) -> float:
    """The share of the width in which `WATER` points of sea or more lie between its horizon and the dunes or the path."""
    x = np.linspace(0, widget.points[0], 200)
    bay = widget.rows["bay"]
    horizon = bay.top + coast.table()["layers"]["bay"]["horizon"] * coast.unit(widget.layout)
    foot = np.minimum(coast.covered_from(widget.layout, widget.u, x), widget.points[1])
    return float((foot - horizon >= WATER).mean())


def check(_: argparse.Namespace) -> int:
    problems: list[str] = []
    whole, sea, over = (math.inf, ""), (math.inf, ""), (math.inf, "")
    lost, crowded, second = [], [], []
    for family, sizes in SIZES.items():
        for size in sizes:
            for slope in SLOPES:
                known: dict[int, float] = {}
                for step in range(41):
                    for runs in (False, True):
                        for weather in (*WEATHERS, None):
                            widget = Widget(family, slope, step / 40, weather, runs=runs, size=size)
                            where = f"{size[0]} x {size[1]}, {slope}, u = {step / 40:g}, {weather or 'no sky'}{', running' if runs else ''}"
                            stands = widget.tower != coast.OUT_OF_SIGHT
                            if stands != (family == "systemMedium"):
                                (crowded if stands else lost).append(where)
                            for column, _ in coast.towers(widget.layout, widget.rows["bay"]):
                                share = coast.in_sight(widget.layout, widget.u, column)
                                if stands and abs(column - widget.tower * size[0]) < 1e-6:
                                    whole = min(whole, (share, where))
                                elif share > 0:
                                    second.append(where)
                            if weather and not runs:
                                side = WEATHERS.index(weather) * widget.layout.weather_place(widget.u)[1] + 10
                                if side not in known:
                                    known[side] = piece_over_the_grass(widget)
                                    over = min(over, (known[side], where))
                    sea = min(sea, (sea_in_sight(widget), where))
    problems += [f"no lighthouse: {where}" for where in lost] + [f"a lighthouse on the small widget: {where}" for where in crowded]
    problems += [f"a second lighthouse: {where}" for where in second]
    if whole[0] < 1 - HIDDEN:
        problems.append(f"only {whole[0]:.1%} of the lighthouse is in sight: {whole[1]}")
    if sea[0] < SEA:
        problems.append(f"sea along {sea[0]:.0%} of the picture only: {sea[1]}")
    if over[0] < LEAST_AIR:
        problems.append(f"{over[0]:.1f} pt of sky between the grass and the sky's piece: {over[1]}")
    line = min(beside_the_dashes(night) for night in (False, True))
    if line < LEAST_LINE:
        problems.append(f"the dashes of a road not known are {line:.2f}:1 against their path")
    for problem in problems[:20]:
        print("FAIL:", problem)
    print(f"render_living_widget check: {f'{len(problems)} problems' if problems else 'ok'}; the lighthouse {whole[0]:.1%} in sight at the least, "
          f"sea along {sea[0]:.0%} of the width ({sea[1]}), {over[0]:.1f} pt of sky over the grass ({over[1]}), the dashes {line:.2f}:1")
    return 1 if problems else 0


def layout(args: argparse.Namespace) -> int:
    """What is copied here against the Swift's numbers."""
    tiers = {tier: slope for slope, tier in sp.TIER_SLOPE.items()}
    pictures, values, wrong = json.loads(args.widgets.read_text())["pictures"], 0, []
    expected = sum(len(sizes) for sizes in SIZES.values()) * len(SLOPES) * 21 * len(WEATHERS) * 2
    for picture in pictures:
        size, slope, u = tuple(picture["size"]), tiers[picture["slope"]], picture["u"]
        widget = Widget(picture["canvas"], slope, u, picture["sky"], runs=picture["runs"], size=size)
        rows = {name: [row.x, row.length, row.depth, row.deep, row.top, row.fall] for name, row in widget.rows.items()}
        place, side = widget.layout.weather_place(u)
        for name, swift, here in (("lighthouse", [picture["lighthouse"]], [widget.tower]), ("piece", picture["piece"], [*place, side]),
                                  *((name, picture["rows"][name], rows[name]) for name in coast.LAYERS)):
            values += len(swift)
            if len(swift) != len(here) or any(abs(a - b) > 1e-9 for a, b in zip(swift, here)):
                wrong.append(f"{picture['canvas']} {size} {slope} u = {u} {picture['sky']}: {name} is {swift} in Swift, {list(here)} here")
    if len(pictures) != expected:
        wrong.append(f"{len(pictures)} pictures in the Swift's export, not {expected}")
    for line in wrong[:20]:
        print("FAIL:", line)
    print(f"render_living_widget layout: {f'{len(wrong)} differ from the Swift' if wrong else 'matches the Swift'} "
          f"({len(pictures):,} pictures, {values:,} values)")
    return 1 if wrong else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    drawn = commands.add_parser("sheet")
    drawn.add_argument("--out", type=Path, required=True)
    drawn.add_argument("--export", type=Path, help="run.sh export-widgets' JSON: with the pool of shadow under him")
    drawn.add_argument("--scale", type=int, default=2, help="px a point")
    drawn.add_argument("--unknown", action="store_true", help="days without a reading")
    commands.add_parser("check")
    copied = commands.add_parser("layout")
    copied.add_argument("widgets", type=Path, help="run.sh export-widgets' JSON")
    args = parser.parse_args()
    return dict(sheet=sheet, check=check, layout=layout)[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
