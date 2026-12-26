#!/usr/bin/env python3
"""Bakes the coast he walks along on the scene Home and on the moving Home Screen widget (25 December 2026;
docs/plans/2026-12-25-coast-and-pages.md, sections 3 and 5).

Four strips of art stand behind and before him, back to front: the bay with its own sky (level whatever the road does), the
dunes, the path under his feet, the grass in front of them. Their sources lie unchanged in `source/` (PROVENANCE.md says where they
come from). From them this tool writes `App/Coast/`:

- by day, each layer in three lights: `clear` as painted, `cloudy` cooler and grayer, `rain` grayer still. The arithmetic is the
  sample's the owner chose from (docs/specs/ui-mocks/coast/scene.js, `LIGHT` and `layer()`): saturation, hue and tint laid over the
  art as a canvas's blend modes do, on the straight colours, so a strip's soft edge keeps its colour.
- by night, a bay for each weather and one set of strips. Night is painted, not filtered: each row of the bay takes the colour
  today's night sky has at that height on Home (`watercolor-sky-*-dark.png`), the water a deep blue of its own, and the painting's
  relief lies over it; the lighthouse stays pale. The strips darken as today's hill does (`watercolor-hill-dark.png` against
  `watercolor-hill.png`).
- `pale`, for what the app does not know (no energy reading: the bay; no recovery reading: the path, the dunes and the grass): a
  thin wash of the same art on the page's paper, by day and by night.
- one small still picture for the Recovery page (`scale`), by day and by night: the road from a good recovery to a very low one,
  steeper and steeper to the right, and where today's person stands on it, with the bay's far shore and its water pale behind it.

`coast.json` carries what the app draws by: each layer's length and depth, where its top edge lies over the walking line, its speed
against the road's and its share of the road's lean, all in units (`unit` points to one where the child stands `child` points
tall); each strip's lowest colours (`deep`), which run on down where the ground falls away under it; and every file's name and size.
Every name starts with `coast`: project.yml leaves `coast*` out of Release, and tools/check-release-harness.sh refuses it there.

A second, small set goes to `Widget/Coast/` (`widget()`): the same four layers in the same lights, only as much of each as a widget
shows of it, three pixels to a point there, with a table of the same shape and no `scale`. A widget is a small process, so the set is
held to two limits: its files, and what one light's pictures and the sky's pieces take in memory once decoded.

    python3 tools/coast/bake.py bake       # writes App/Coast/ and Widget/Coast/
    python3 tools/coast/bake.py check      # reads both back against the sources

Pillow with WebP support and numpy, at the versions tools/widget-bake/bake.sh pins. The encoder is deterministic for one libwebp,
so `check` compares pictures, not bytes: every file decodes at its size, its alpha is the freshly made picture's, its colour
within `MAX_MEAN_ERROR` of it on average; the table's numbers are the ones this tool would write.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
import sys
from collections.abc import Callable
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image, ImageDraw, features

ROOT = Path(__file__).resolve().parents[2]
SOURCES = Path(__file__).resolve().parent / "source"
WASHES = ROOT / "Sources" / "SceneRendering" / "Resources"
OUT = ROOT / "App" / "Coast"

TABLE = "coast.json"
FORMAT = "longroad-coast"
VERSION = 1
# The folder's limit (the plan, 3.5).
MOST_BYTES = 5 * 1024 * 1024
# Lossy WebP with lossless alpha, as the figure's frames are (tools/drawn-home/pack.py). A bay by night, a pale one and the
# scale's air are one long soft gradient: at 90 its steps stood in blocks, so those are encoded finer.
QUALITY = 93
SOFT_QUALITY = 98
METHOD = 4
MAX_MEAN_ERROR = 3.0

# One unit in points where the child stands `CHILD` points tall, as on a 402 x 874 point Home; elsewhere both scale together.
UNIT = 0.874
CHILD = 196
# Lengths in units. `edge`: a strip's top edge from the walking line, down positive. `speed`: against the road's. `lean`: the share
# of the road's slope the strip takes. `deep`: how far its lowest colour runs on under it.
LAYERS = {
    "bay": {"source": "bay.jpg", "length": 2571, "depth": 857, "speed": 0.061},
    "dunes": {"source": "dunes.png", "length": 967, "depth": 148, "edge": -168, "speed": 0.29, "lean": 0.4, "deep": 260},
    "path": {"source": "path.png", "length": 1380, "depth": 132, "edge": -61, "speed": 1, "lean": 1},
    "bank": {"source": "bank.png", "length": 1547, "depth": 300, "edge": -18, "speed": 1.18, "lean": 1, "deep": 420},
}
# Where the picture does not begin at the screen's top (a page's header), the bay's top lies this far over the walking line.
BAY_OVER_GROUND = 737
# The lighthouse in the bay, from its left end, and where it stands across Home before he has walked: a share of the width.
TOWER = round(1522 / 724 * 857, 1)
TOWER_AT = 0.84
# The horizon of the bay, a row of its source: sky and hills over it, water under it; and how far under the bay's top that is.
HORIZON = 465
HORIZON_UNDER_TOP = round(HORIZON / 724 * 857, 1)
DEEP_PATCHES = 12

# The day's lights, as the sample's `LIGHT`: the share of the colour left, the tint multiplied over it, and how far the hue turns
# to a second colour (the strips turn `STRIP_TURN` of that).
LIGHTS = {"clear": None, "cloudy": (0.8, "#eef1f7", "#a9bcd6", 0.42), "rain": (0.55, "#ced7e6", "#9db0ca", 0.45)}
STRIP_TURN = 0.35
# The W3C compositing formulas' weights for a colour's luminosity.
LUMINOSITY = np.array([0.3, 0.59, 0.11])

# Night. The water from the horizon to its near end, by weather; how strongly the painting's relief shows; what the lighthouse and
# the strips keep of their day colours (the strips: the ratio of today's night hill to its day).
SEA = {"clear": ("#3a3c42", "#1e2836"), "cloudy": ("#3a3d44", "#202936"), "rain": ("#2e3544", "#1e2634")}
RELIEF = 1.25
TOWER_NIGHT = np.array([0.46, 0.45, 0.46])
STRIP_NIGHT = np.array([0.44, 0.42, 0.40])
# The lighthouse's outline in the source: its cap, and its gallery and tower; and how far under the bay's top it begins.
TOWER_OUTLINE = (
    ((1514, 396.5), (1514.5, 391), (1517, 388), (1521, 386.5), (1521.5, 383), (1522.8, 383), (1523, 386.5), (1527, 388),
     (1530, 391), (1531.5, 396.5)),
    ((1511, 396), (1534, 396), (1534, 398.5), (1532.5, 400), (1535.5, 431), (1507, 435.5), (1513.5, 400), (1511, 398.5)),
)
LANTERN_UNDER_TOP = round(min(y for outline in TOWER_OUTLINE for _, y in outline) / 724 * 857, 1)
# Pale: the page's paper by day and by night (`WatercolorArt.paper`), and how much of the art's pigment lies on it.
PAPER = np.array([247, 244, 238]) / 255
PAPER_NIGHT = np.array([23, 27, 38]) / 255
PALE = 0.3
PALE_NIGHT = 0.5

# The Recovery page's scale: one road from a good recovery on the left to a very low one on the right, steeper and steeper. In
# points: its size, the ground line's height at five places, straight between them and then smoothed over `SCALE_SMOOTH`, and
# where each tier's person stands on it (the tiers' names in the app, `SceneTheme`'s ground). Its strips are as large as where the
# child stands `SCALE_CHILD` tall, `SCALE_TRIP` units along the road; three pixels to a point. Behind it `SCALE_SHORE` of the bay lies on
# the air: the window `SCALE_BAY` on it (its left end, its top and its depth in units), whose right end is short of the lighthouse.
SCALE_SIZE = (298, 104)
SCALE_FINE = 3
SCALE_CHILD = 22
SCALE_TRIP = 60
SCALE_ROAD = ((0, 62), (74, 76), (149, 76), (223, 58), (298, 18))
SCALE_SMOOTH = 21
SCALE_STANDS = {"go": 37.25, "steady": 111.75, "care": 186.25, "recover": 260.75}
SCALE_AIR = {"day": ("#e6edf3", "#f6f2e6"), "night": ("#2b3042", "#3b3a3e")}
SCALE_BAY = (330, 353, 420)
SCALE_SHORE = 0.8

# The moving Home Screen widget's own set (docs/handoffs/coast-widget.md). On the largest widget, 170 points high, the child stands
# `WIDGET_CHILD` points tall; its pictures have three pixels to a point there, and a smaller widget draws them smaller.
WIDGET_OUT = ROOT / "Widget" / "Coast"
WIDGET_TABLE = "coast-widget.json"
WIDGET_CHILD = 0.36 * 170
WIDGET_FINE = 3
WIDGET_PIXELS = WIDGET_FINE * WIDGET_CHILD / CHILD * UNIT  # to a unit
# Its layers in units: what a widget shows of each. `edge` is its top edge from the walking line, as above, and `cut` how much of the
# source's top is left out for it.
# - The bay hangs from the picture's top. Home's whole sky is drawn together over the lighthouse's cap (`BAY_LEVEL`), so that the blue
#   of its top and the warm air over the hills both show; from there down it is as painted, to where the dunes cover it at every place
#   on every road. It is as wide as leaves one lighthouse in sight.
# - The dunes and the grass run on down in their own colour (`deep`); over the last `fade` units their picture goes over to it.
WIDGET_LAYERS = {
    "bay": {"length": 1224, "depth": 498, "speed": 0.061, "overGround": 0, "horizon": 381, "lantern": 284, "tower": 843,
            "towerAt": 0.92},
    "dunes": {"length": 967, "depth": 106, "edge": -96, "speed": 0.29, "lean": 0.4, "deep": 120, "cut": 72, "fade": 30},
    "path": {"length": 1380, "depth": 88, "edge": -61, "speed": 1, "lean": 1, "cut": 0},
    "bank": {"length": 1547, "depth": 190, "edge": 4, "speed": 1.18, "lean": 1, "deep": 320, "cut": 22, "fade": 60},
}
# A row of the bay's source a little over the lighthouse's cap: over it the sky is drawn together, under it nothing is.
BAY_LEVEL = 372
# The grass stands behind him there, and a word right under its edge (`widget_grass`).
GRASS = {"blades": 5, "flat": 0.85, "rim": (1, 4), "sooner": 75}
# Where the two near dunes still stand apart at the lower edge of the source (units along the strip), and how they fall toward each other
# there: a widget shows what lies under that edge, so the tool goes on with them until they meet.
DUNES_APART, DUNES_FALL = (828.5, 937), (0.21, 0.15)
# On the medium widget's hills the dunes rise behind the word by the sky's piece. A cloudy day's are lighter there by this than Home's:
# its tint leaves them just too dark for the ink (4.5:1, tools/watercolor-art/render_widget_words.py check).
DUNES_LIFT = {"cloudy": 1.07}
# Its limits: the folder's bytes, and what one light's pictures take decoded (four bytes a pixel) with the pieces of that light's sky.
WIDGET_MOST_BYTES = 1_200_000
WIDGET_MOST_DECODED = 4_000_000
SKY_PIECES = {"clear": ("sun",), "cloudy": ("sun", "cloud"), "rain": ("rain", "cloud")}


# ---------------------------------------------------------------------------------------------------------------------------
# Light

def colour(text: str) -> np.ndarray:
    return np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)], dtype=float) / 255


def hexed(rgb: np.ndarray) -> str:
    return "#%02x%02x%02x" % tuple(int(v) for v in np.clip(np.round(rgb * 255), 0, 255))


def luminosity(rgb: np.ndarray) -> np.ndarray:
    return (rgb * LUMINOSITY).sum(-1, keepdims=True)


def with_luminosity(rgb: np.ndarray, light: np.ndarray) -> np.ndarray:
    """`rgb` moved to the luminosity `light` and clipped back into range without changing it (W3C's SetLum and ClipColor)."""
    moved = rgb + (light - luminosity(rgb))
    own = luminosity(moved)
    low, high = moved.min(-1, keepdims=True), moved.max(-1, keepdims=True)
    moved = np.where(low < 0, own + (moved - own) * own / np.maximum(own - low, 1e-9), moved)
    return np.where(high > 1, own + (moved - own) * (1 - own) / np.maximum(high - own, 1e-9), moved)


def day(rgb: np.ndarray, light: str, strip: bool) -> np.ndarray:
    """The art in one of the day's lights."""
    if LIGHTS[light] is None:
        return rgb
    left, tint, hue, turn = LIGHTS[light]
    turn = turn * STRIP_TURN if strip else turn
    grayed = rgb + (luminosity(rgb) - rgb) * (1 - left)
    turned = with_luminosity(np.broadcast_to(colour(hue), grayed.shape), luminosity(grayed))
    return (grayed + (turned - grayed) * turn) * colour(tint)


def smooth_rows(rows: np.ndarray, reach: int) -> np.ndarray:
    """A column of colours, each the soft mean of the `reach` rows on either side."""
    window = np.hanning(2 * reach + 1)
    window /= window.sum()
    padded = np.pad(rows, ((reach, reach), (0, 0)), mode="edge")
    return np.stack([np.convolve(padded[:, c], window, "valid") for c in range(3)], -1)


def night_sky(weather: str, rows: int) -> np.ndarray:
    """Today's night sky at each of the bay's rows as both lie on Home: the wash fills the 874-point screen, the bay hangs from its
    top at `UNIT` points a unit."""
    wash = np.asarray(Image.open(WASHES / f"watercolor-sky-{weather}-dark.png").convert("RGB"), dtype=float) / 255
    middle = np.median(wash, axis=1)
    points = (np.arange(rows) + 0.5) / rows * LAYERS["bay"]["depth"] * UNIT
    at = points / 874 * len(middle) - 0.5
    return smooth_rows(np.stack([np.interp(at, np.arange(len(middle)), middle[:, c]) for c in range(3)], -1), 24)


def tower_mask(height: int, width: int) -> np.ndarray:
    """How much of each pixel the lighthouse covers."""
    left, top, right, bottom, fine = 1500, 376, 1544, 440, 8
    sheet = Image.new("L", ((right - left) * fine, (bottom - top) * fine))
    pen = ImageDraw.Draw(sheet)
    for outline in TOWER_OUTLINE:
        pen.polygon([((x - left) * fine, (y - top) * fine) for x, y in outline], fill=255)
    mask = np.zeros((height, width))
    mask[top:bottom, left:right] = np.asarray(sheet.resize((right - left, bottom - top), Image.BOX), dtype=float) / 255
    return mask


def night_bay(rgb: np.ndarray, weather: str) -> np.ndarray:
    """The bay by night: each row in the night's colour there, times the painting's relief, which is each pixel against the row's
    own typical day colour (over the horizon the open sky's, from the left end; on the water the row's middle)."""
    rows = np.arange(rgb.shape[0])
    over = (rows < HORIZON)[:, None]
    open_sky, whole = np.median(rgb[:, :330], axis=1), np.median(rgb, axis=1)
    typical = np.concatenate([smooth_rows(open_sky[:HORIZON], 10), smooth_rows(whole[HORIZON:], 10)])
    far, near = (colour(c) for c in SEA[weather])
    down = np.clip((rows - HORIZON) / (rgb.shape[0] - HORIZON), 0, 1)[:, None] ** 0.8
    dark = np.where(over, night_sky(weather, rgb.shape[0]), far + (near - far) * down)
    night = dark[:, None] * (rgb / typical[:, None]) ** RELIEF
    tower = tower_mask(*rgb.shape[:2])[..., None]
    return night * (1 - tower) + rgb * TOWER_NIGHT * tower


def pale(rgb: np.ndarray, paper: np.ndarray, share: float) -> np.ndarray:
    return paper + (rgb - paper) * share


def painted(layer: str) -> np.ndarray:
    """One layer as painted: height x width x 4 in 0...1."""
    return np.asarray(Image.open(SOURCES / LAYERS[layer]["source"]).convert("RGBA"), dtype=float) / 255


def lights_of(layer: str, art: np.ndarray | None = None) -> dict[str, np.ndarray]:
    """Every light of one layer, of `art` (None: as painted): name -> height x width x 3 (the bay) or 4 (a strip) in 0...1."""
    art = painted(layer) if art is None else art
    rgb, alpha = art[..., :3], art[..., 3:]
    strip = layer != "bay"
    made = {light: day(rgb, light, strip) for light in LIGHTS}
    if strip:
        made["night"] = rgb * STRIP_NIGHT
        dark = made["night"]
    else:
        made.update({f"{weather}-night": night_bay(rgb, weather) for weather in LIGHTS})
        dark = made["clear-night"]
    made["pale"] = pale(rgb, PAPER, PALE)
    made["pale-night"] = pale(dark, PAPER_NIGHT, PALE_NIGHT)
    return {light: np.concatenate([picture, alpha], -1) if strip else picture for light, picture in made.items()}


def deep_colours(strip: np.ndarray) -> list[str]:
    """The strip's lowest rows as `DEEP_PATCHES` colours from its left end to its right (the app runs from the last back to the
    first, so the ground under a strip has no seam either)."""
    low = strip[-8:-3, :, :3]
    ends = np.linspace(0, low.shape[1], DEEP_PATCHES + 1).round().astype(int)
    return [hexed(low[:, a:b].mean(axis=(0, 1))) for a, b in zip(ends, ends[1:])]


# ---------------------------------------------------------------------------------------------------------------------------
# Pictures

def picture(pixels: np.ndarray) -> Image.Image:
    levels = np.clip(np.round(pixels * 255), 0, 255).astype(np.uint8)
    return Image.fromarray(levels, "RGBA" if levels.shape[-1] == 4 else "RGB")


def encode(name: str, image: Image.Image) -> bytes:
    soft = "-scale" in name or ("-bay-" in name and ("night" in name or "pale" in name))
    out = io.BytesIO()
    image.save(out, "WEBP", quality=SOFT_QUALITY if soft else QUALITY, method=METHOD, alpha_quality=100)
    return out.getvalue()


def scale_ground(x: float) -> float:
    """The scale's ground line at `x`, in points from its top: `SCALE_ROAD` smoothed by a mean over `SCALE_SMOOTH` points."""
    places, heights = zip(*SCALE_ROAD)
    reach = SCALE_SMOOTH // 2
    return float(np.interp([x + step for step in range(-reach, reach + 1)], places, heights).mean())


def bent(strip: Image.Image, layer: dict, deep: list[str]) -> np.ndarray:
    """A strip along the scale's road, premultiplied, at `SCALE_FINE` pixels to a point: laid flat, then every column moved down to
    the ground line there. Where the strip ends its lowest colours run on (`deep`, along the strip)."""
    (wide, tall), fine = (n * SCALE_FINE for n in SCALE_SIZE), 4
    unit = SCALE_CHILD / CHILD * UNIT * SCALE_FINE  # pixels to a unit
    along = strip.width / layer["length"]  # the strip's pixels to a unit
    begin, end = SCALE_TRIP * along, (SCALE_TRIP + wide / unit) * along
    row = Image.new("RGBA", (strip.width * math.ceil(end / strip.width), strip.height))
    for left in range(0, row.width, strip.width):
        row.paste(strip, (left, 0))
    height = round(layer["depth"] * unit * fine)
    flat = np.asarray(row.resize((wide, height), Image.LANCZOS, box=(begin, 0, end, strip.height)), dtype=float) / 255
    flat = np.concatenate([flat[..., :3] * flat[..., 3:], flat[..., 3:]], axis=-1)
    rows = np.arange(tall * fine)
    out = np.empty((tall, wide, 4))
    for x in range(wide):
        top = (scale_ground((x + 0.5) / SCALE_FINE) * SCALE_FINE + layer["edge"] * unit) * fine
        column = np.stack([np.interp(rows - top, np.arange(height), flat[:, x, k], left=0, right=0) for k in range(4)], axis=-1)
        if deep:
            place = (begin + (end - begin) * (x + 0.5) / wide) / strip.width % 1 * len(deep) - 0.5
            low = colour(deep[math.floor(place) % len(deep)]), colour(deep[(math.floor(place) + 1) % len(deep)])
            under = np.append(low[0] + (low[1] - low[0]) * (place - math.floor(place)), 1)
            column = np.where((rows - top > height - 2 * fine)[:, None], under, column)
        out[:, x] = column.reshape(tall, fine, 4).mean(axis=1)
    return out


def scale_box(size: tuple[int, int]) -> tuple[float, float, float, float]:
    """The scale's window on a bay of `size` pixels."""
    left, top, deep = SCALE_BAY
    fine, down = size[0] / LAYERS["bay"]["length"], size[1] / LAYERS["bay"]["depth"]
    return left * fine, top * down, (left + deep * SCALE_SIZE[0] / SCALE_SIZE[1]) * fine, (top + deep) * down


def scale(light: str, strips: dict[str, tuple[Image.Image, list[str]]]) -> Image.Image:
    """The Recovery page's scale: air with the bay's far shore pale on it, the path and the grass in front."""
    wide, tall = (n * SCALE_FINE for n in SCALE_SIZE)
    top, low = (colour(c) for c in SCALE_AIR[light])
    air = top + (low - top) * ((np.arange(tall) + 0.5) / tall)[:, None, None]
    bay = strips["bay"][0]
    shore = np.asarray(bay.resize((wide, tall), Image.LANCZOS, box=scale_box(bay.size)), dtype=float) / 255
    picked = pale(shore, air, SCALE_SHORE)
    for name in ("path", "bank"):
        over = bent(strips[name][0], LAYERS[name], strips[name][1])
        picked = over[..., :3] + picked * (1 - over[..., 3:])
    return picture(picked)


# ---------------------------------------------------------------------------------------------------------------------------
# The widget's set

def ring_mean(values: np.ndarray, reach: int) -> np.ndarray:
    """Each value along a closed ring as the soft mean of the `reach` neighbours on either side."""
    window = np.hanning(2 * reach + 1)
    window /= window.sum()
    return np.convolve(np.concatenate([values[-reach:], values, values[:reach]]), window, "valid")


def rows_between(art: np.ndarray, edges: np.ndarray) -> np.ndarray:
    """New rows of `art`: the n-th is the mean of what lies between `edges[n]` and `edges[n + 1]` (its rows, any fraction of one; a line
    of numbers for all columns, or one a column), so a part drawn together stays smooth."""
    height, width = art.shape[:2]
    edges = np.clip(np.broadcast_to(edges if edges.ndim == 2 else edges[:, None], (len(edges), width)), 0, height)
    total = np.concatenate([np.zeros((1, *art.shape[1:])), np.cumsum(art, axis=0)])
    whole, columns = np.minimum(edges.astype(int), height - 1), np.arange(width)[None]
    upto = total[whole, columns] + art[whole, columns] * (edges - whole)[..., None]
    return np.diff(upto, axis=0) / np.maximum(np.diff(edges, axis=0), 1e-9)[..., None]


def resized(art: np.ndarray, box: tuple[float, float, float, float], size: tuple[int, int]) -> np.ndarray:
    """The part `box` (left, top, right, bottom) of `art` at `size` (width, height), every channel for itself."""
    channels = [Image.fromarray(art[..., k].astype(np.float32), "F").resize(size, Image.LANCZOS, box=box) for k in range(art.shape[-1])]
    return np.stack([np.asarray(channel, dtype=float) for channel in channels], -1)


def straight(premultiplied: np.ndarray) -> np.ndarray:
    alpha = np.clip(premultiplied[..., 3:], 0, 1)
    return np.concatenate([np.clip(premultiplied[..., :3] / np.maximum(alpha, 1e-4), 0, 1) * (alpha > 1e-4), alpha], -1)


def premultiplied(art: np.ndarray) -> np.ndarray:
    return np.concatenate([art[..., :3] * art[..., 3:], art[..., 3:]], -1)


def widget_bay(art: np.ndarray) -> np.ndarray:
    """One light of the bay as the widget has it: its columns round the lighthouse, and its sky drawn together, most at the top and not
    at all from `BAY_LEVEL` down."""
    layer = WIDGET_LAYERS["bay"]
    row, column = (LAYERS["bay"][side] / art.shape[axis] for axis, side in enumerate(("depth", "length")))  # units
    lighthouse = TOWER / column
    width, height = (round(layer[side] * WIDGET_PIXELS) for side in ("length", "depth"))
    left = lighthouse - layer["tower"] / column
    across = resized(art, (left, 0, left + layer["length"] / column, art.shape[0]), (width, art.shape[0]))
    edges = np.linspace(0, layer["depth"], height + 1)
    taken = HORIZON * row - layer["horizon"]
    level = layer["horizon"] - (HORIZON - BAY_LEVEL) * row
    return rows_between(across, (edges + taken * (1 - (1 - np.minimum(edges / level, 1)) ** 2)) / row)


def widget_grass(art: np.ndarray) -> np.ndarray:
    """The grass as painted, made ready for the widget, where it stands behind his shoes and a word stands right under its edge:

    - its edge (its soft mean, so that no blade breaks) lies `blades` units under the strip's top where it is highest, and elsewhere
      deeper by only what `flat` leaves of the painting's own rise and fall;
    - no blade begins over the strip's top, which lies under his soles: the blades are drawn together into the room over the edge;
    - under a rim as light as painted (`rim`, units under the edge: where it ends, where the dark is reached) comes the green the
      painting has only `sooner` units further down, so that the word has a dark ground."""
    fine = art.shape[0] / LAYERS["bank"]["depth"]
    line, top = -LAYERS["bank"]["edge"] * fine, WIDGET_LAYERS["bank"]["cut"] * fine
    whole = np.argmax(art[..., 3] >= 0.999, axis=0)
    edge = ring_mean(whole.astype(float), round(30 * fine))
    moved = top + GRASS["blades"] * fine + (edge - edge.min()) * (1 - GRASS["flat"])
    rows = np.arange(art.shape[0] + 1, dtype=float)[:, None]
    over = line + (rows - top) * (edge - line) / (moved - top)
    made = rows_between(premultiplied(art), np.where(rows < moved, np.maximum(over, 0), rows + edge - moved))
    made[: round(top)] = 0
    made = straight(made)

    # The painting's mean colour at each row under the edge, and from which row each now takes its own.
    under = np.minimum(whole + np.arange(art.shape[0] - whole.max())[:, None], art.shape[0] - 1)
    greens = smooth_rows(art[under, np.arange(art.shape[1])[None], :3].mean(axis=1), 3)
    depths = np.arange(len(greens), dtype=float)
    ends, dark = (depth * fine for depth in GRASS["rim"])
    deeper = np.interp(depths, [0, ends, dark, 2 * GRASS["sooner"] * fine], [0, ends, GRASS["sooner"] * fine, 2 * GRASS["sooner"] * fine])
    share = np.stack([np.interp(np.maximum(deeper, depths), depths, greens[:, c]) for c in range(3)], -1) / greens
    new_edge = ring_mean(np.argmax(made[..., 3] >= 0.999, axis=0).astype(float), round(3 * fine))
    depth = np.clip(np.arange(art.shape[0])[:, None] - new_edge[None], 0, len(greens) - 1).astype(int)
    made[..., :3] *= share[depth]
    return made


def widget_strip(name: str, art: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """One light of a strip as the widget has it, and the colours that run on under it, `DEEP_PATCHES` from its left end to its right
    (none under the path)."""
    layer = WIDGET_LAYERS[name]
    fine = art.shape[0] / LAYERS[name]["depth"]
    fade = round(layer.get("fade", 0) * WIDGET_PIXELS)
    size = tuple(round(layer[side] * WIDGET_PIXELS) for side in ("length", "depth"))
    beside = np.concatenate([premultiplied(art)] * 3, axis=1)
    end = min(layer["cut"] + layer["depth"], LAYERS[name]["depth"])
    rows = round((end - layer["cut"]) * WIDGET_PIXELS)
    box = (art.shape[1], layer["cut"] * fine, 2 * art.shape[1], end * fine)
    made = straight(resized(beside, box, (size[0], rows)))
    if not fade:
        return made, np.zeros((0, 3))
    low = art[-round(60 * fine):-round(30 * fine)] if name == "bank" else art[-8:-3]
    parts = np.linspace(0, art.shape[1], DEEP_PATCHES + 1).round().astype(int)
    deep = np.stack([low[:, a:b, :3].mean(axis=(0, 1)) for a, b in zip(parts, parts[1:])])
    if name == "dunes":
        deep = np.broadcast_to(deep[1:9].mean(axis=0), deep.shape)  # one green, the near dunes'
        made = np.concatenate([made, under_the_dunes(made, deep[0], size[1] - rows)])
    down = np.clip((np.arange(size[1]) + 0.5 - (size[1] - fade)) / fade, 0, 1)
    share = (down * down * (3 - 2 * down))[:, None, None]
    made[..., :3] = made[..., :3] * (1 - share) + along(deep, size[0])[None] * share
    return made, deep


def under_the_dunes(made: np.ndarray, green: np.ndarray, rows: int) -> np.ndarray:
    """What the source leaves out under the dunes: the near ones' last rows to and fro, and between them, where the far one is still in
    sight, their green closing over it from both sides."""
    down = (np.arange(rows)[:, None] + 0.5) / WIDGET_PIXELS
    across = (np.arange(made.shape[1])[None] + 0.5) / WIDGET_PIXELS
    (left, right), (left_fall, right_fall) = DUNES_APART, DUNES_FALL

    def between(start: np.ndarray, end: np.ndarray) -> np.ndarray:
        """How much of each pixel lies between two edges, which may pass the strip's right end."""
        sides = [np.minimum(place - start, end - place) for place in (across, across + WIDGET_LAYERS["dunes"]["length"])]
        return np.clip(np.maximum(*sides) * WIDGET_PIXELS + 0.5, 0, 1)[..., None]

    again = np.arange(rows) % 28
    near, plain = made[made.shape[0] - 1 - np.minimum(again, 27 - again)], np.append(green, 1)
    mirrored = between(left - down / left_fall - 3, right + down / right_fall + 3)  # there the rows to and fro would open them again
    apart = between(left + down / left_fall, right - down / right_fall)
    near = near + (plain - near) * mirrored
    return near + (made[-1:] - near) * apart


def along(deep: np.ndarray, width: int) -> np.ndarray:
    """The colours under a strip at each of `width` places from its left end to its right, as the app's gradient has them
    (`WatercolorCoast.Row`): each in the middle of its part, and the last joined to the first."""
    join = (deep[0] + deep[-1]) / 2
    places = np.concatenate([[0], (np.arange(len(deep)) + 0.5) / len(deep), [1]])
    colours = np.concatenate([[join], deep, [join]])
    return np.stack([np.interp((np.arange(width) + 0.5) / width, places, colours[:, c]) for c in range(3)], -1)


def widget() -> tuple[dict, dict[str, Image.Image]]:
    """The widget's table and pictures, as `everything()` gives Home's."""
    table: dict = {"format": FORMAT, "version": VERSION, "unit": UNIT, "child": CHILD, "layers": {}}
    pictures: dict[str, Image.Image] = {}
    for name, layer in WIDGET_LAYERS.items():
        entry = {key: value for key, value in layer.items() if key not in ("cut", "fade")} | {"lights": {}}
        art = widget_grass(painted(name)) if name == "bank" else None
        for light, pixels in lights_of(name, art).items():
            if name == "dunes":
                pixels[..., :3] *= DUNES_LIFT.get(light, 1)
            made, deep = (widget_bay(pixels), []) if name == "bay" else widget_strip(name, pixels)
            file = f"coast-widget-{name}-{light}.webp"
            pictures[file] = picture(made)
            entry["lights"][light] = {"file": file, "size": list(pictures[file].size)}
            if "deep" in layer:
                entry["lights"][light]["deep"] = [hexed(colour) for colour in deep]
        table["layers"][name] = entry
    return table, pictures


def decoded(table: dict) -> dict[str, int]:
    """What each light of the day and of the night takes in memory: its pictures and its sky's pieces, four bytes a pixel."""
    taken = {}
    for weather, pieces in SKY_PIECES.items():
        for night in (False, True):
            lights = {"bay": f"{weather}-night" if night else weather}
            sizes = [entry["lights"][lights.get(name, "night" if night else weather)]["size"] for name, entry in table["layers"].items()]
            for piece in pieces:
                file = "moon" if night and piece == "sun" else piece + ("-dark" if night else "")
                with Image.open(WASHES / f"watercolor-{file}.png") as sheet:
                    sizes.append(sheet.size)
            taken[lights["bay"]] = sum(width * height * 4 for width, height in sizes)
    return taken


# ---------------------------------------------------------------------------------------------------------------------------
# The folders

def everything() -> tuple[dict, dict[str, Image.Image]]:
    """The table without its encoder's line, and every picture by its file's name."""
    table: dict = {"format": FORMAT, "version": VERSION, "unit": UNIT, "child": CHILD, "layers": {}}
    pictures: dict[str, Image.Image] = {}
    shown: dict[str, dict[str, tuple[Image.Image, list[str]]]] = {"day": {}, "night": {}}
    for name, layer in LAYERS.items():
        entry = {key: value for key, value in layer.items() if key != "source"}
        entry["lights"] = {}
        if name == "bay":
            entry.update({"overGround": BAY_OVER_GROUND, "horizon": HORIZON_UNDER_TOP, "lantern": LANTERN_UNDER_TOP, "tower": TOWER,
                          "towerAt": TOWER_AT})
        for light, pixels in lights_of(name).items():
            file = f"coast-{name}-{light}.webp"
            pictures[file] = picture(pixels)
            entry["lights"][light] = {"file": file, "size": list(pictures[file].size)}
            if "deep" in layer:
                entry["lights"][light]["deep"] = deep_colours(pixels)
            if name in ("bay", "path", "bank") and light in ("clear", "night", "clear-night"):
                shown["day" if light == "clear" else "night"][name] = pictures[file], entry["lights"][light].get("deep", [])
        table["layers"][name] = entry
    table["scale"] = {"size": list(SCALE_SIZE), "lights": {}, "stand": {
        tier: [x, round(scale_ground(x), 2)] for tier, x in SCALE_STANDS.items()
    }}
    for light, strips in shown.items():
        file = f"coast-scale{'' if light == 'day' else '-night'}.webp"
        pictures[file] = scale(light, strips)
        air = hexed(np.asarray(pictures[file], dtype=float)[0].mean(axis=0) / 255)
        table["scale"]["lights"][light] = {"file": file, "size": list(pictures[file].size), "air": air}
    return table, pictures


class Folder(NamedTuple):
    """One of the two folders this tool writes, and how it makes it: the table without its encoder's line, and the pictures by name."""
    place: Path
    table: str
    most: int
    make: Callable[[], tuple[dict, dict[str, Image.Image]]]


FOLDERS = (Folder(OUT, TABLE, MOST_BYTES, everything), Folder(WIDGET_OUT, WIDGET_TABLE, WIDGET_MOST_BYTES, widget))


def encoder() -> dict:
    return {"pillow": Image.__version__, "webp": features.version("webp"), "quality": QUALITY, "softQuality": SOFT_QUALITY,
            "alphaQuality": 100, "method": METHOD}


def cmd_bake(args) -> int:
    for folder in FOLDERS:
        out = args.root / folder.place.relative_to(ROOT)
        out.mkdir(parents=True, exist_ok=True)
        table, pictures = folder.make()
        table["encoder"] = encoder()
        for old in out.glob("coast*"):
            if old.name not in pictures:
                old.unlink()
        for name, image in sorted(pictures.items()):
            (out / name).write_bytes(encode(name, image))
        (out / folder.table).write_text(json.dumps(table, indent=1, sort_keys=True) + "\n")
        print(f"coast: {said(out)}, in {out}")
    return 0


def said(out: Path) -> str:
    files = list(out.iterdir())
    return f"{len(files) - 1} pictures, {sum(file.stat().st_size for file in files) / 1024 / 1024:.2f} MB"


def check_folder(out: Path, folder: Folder, table: dict, pictures: dict[str, Image.Image]) -> list[str]:
    """Every problem with `out`, a copy of `folder`, against the table and the pictures this tool makes from the sources."""
    path = out / folder.table
    if not path.exists():
        return [f"{folder.table} is missing"]
    problems = []
    packed = json.loads(path.read_text())
    packed.pop("encoder", None)
    if packed != json.loads(json.dumps(table)):
        problems += [f"{folder.table}: {key} is not what the tool writes" for key in sorted(set(packed) | set(table))
                     if packed.get(key) != json.loads(json.dumps(table)).get(key)]
    names = {p.name for p in out.iterdir()}
    problems += [f"{name} is missing" for name in sorted(set(pictures) - names)]
    problems += [f"{name} is not one of the coast's files" for name in sorted(names - set(pictures) - {folder.table})]
    for name in sorted(set(pictures) & names):
        with Image.open(out / name) as packed_picture:
            problems += compare(name, pictures[name], packed_picture)
    total = sum(p.stat().st_size for p in out.iterdir())
    if total > folder.most:
        problems.append(f"{total} bytes, at most {folder.most}")
    return problems


def decoded_problems(table: dict) -> list[str]:
    """Every light of the widget's `table` that takes more memory than a widget may give it."""
    return [f"the widget's {light} takes {taken:,} bytes decoded, at most {WIDGET_MOST_DECODED:,}"
            for light, taken in decoded(table).items() if taken > WIDGET_MOST_DECODED]


def compare(name: str, made: Image.Image, packed: Image.Image) -> list[str]:
    """A freshly made picture against its packed copy: size and alpha exactly, colour on average where it is opaque."""
    if packed.size != made.size or packed.mode != made.mode:
        return [f"{name}: {packed.mode} {packed.size}, not {made.mode} {made.size}"]
    a, b = np.asarray(made, dtype=np.int16), np.asarray(packed, dtype=np.int16)
    opaque = np.ones(a.shape[:2], bool)
    if made.mode == "RGBA":
        if not np.array_equal(a[..., 3], b[..., 3]):
            return [f"{name}: the alpha differs"]
        opaque = a[..., 3] == 255
    mean = float(np.abs(a[..., :3] - b[..., :3])[opaque].mean())
    return [f"{name}: colour off by {mean:.2f} levels on average (at most {MAX_MEAN_ERROR})"] if mean > MAX_MEAN_ERROR else []


def source_problems(folder: Path = SOURCES) -> list[str]:
    """Every source whose bytes are not the ones PROVENANCE.md records."""
    recorded = (folder / "PROVENANCE.md").read_text()
    problems = []
    for layer in LAYERS.values():
        name = layer["source"]
        digest = hashlib.sha256((folder / name).read_bytes()).hexdigest()
        if digest not in recorded:
            problems.append(f"source/{name}: {digest} is not in PROVENANCE.md")
    return problems


def cmd_check(args) -> int:
    problems, clean = source_problems(), []
    for folder in FOLDERS:
        out = args.root / folder.place.relative_to(ROOT)
        table, pictures = folder.make()
        problems += [f"{out.name}: {problem}" for problem in check_folder(out, folder, table, pictures)]
        if folder.table == WIDGET_TABLE:
            problems += decoded_problems(table)
            clean.append(f"the widget's {said(out)}, at most {max(decoded(table).values()) / 1e6:.2f} MB decoded for one light")
        else:
            clean.append(f"Home's {said(out)}")
    for problem in problems:
        print(f"coast: {problem}", file=sys.stderr)
    if not problems:
        print(f"coast: clean, as their sources: {'; '.join(clean)}")
    return 1 if problems else 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    for name, run, about in (("bake", cmd_bake, "write the coast's pictures and their tables"),
                             ("check", cmd_check, "read them back against the sources")):
        command = commands.add_parser(name, help=about)
        command.add_argument("--root", type=Path, default=ROOT, help="the checkout whose App/Coast and Widget/Coast are meant")
        command.set_defaults(run=run)
    args = parser.parse_args(argv)
    if not features.check("webp"):
        print("coast: this Pillow cannot write WebP", file=sys.stderr)
        return 2
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
