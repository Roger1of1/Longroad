"""The coast behind him in the Home Screen widget in which he lives, drawn off the Mac (a module, not a script; 25 December 2026, in
Home's composition since 26 December; docs/handoffs/coast-widget.md). render_living_widget.py makes the whole picture with it.

It mirrors, value for value:
- `SceneCoastLayout` for a widget's picture at rest (`rows`): where the bay, the dunes, the path and the grass lie;
- `SceneCoastLighthouse` (`lighthouse`): where the lighthouse stands, clear of him (`Him`, `SceneFigureRoom`) and of the sky's paint
  (`sky_boxes`, `SkyPiece.paint`);
- `SceneDrawnLightCoast` (`draw`): the copies of each picture that are in sight, and the colours that run on under a strip;
- `SceneCoastLight` with the widget's one step between day and night (`lights`).

The layout they lie in is scene_picture.py's `Layout` with `composition="living"`. The pictures and their table are the ones the widget
carries (`Widget/Coast/`, tools/coast/bake.py). Change both sides together: `render_living_widget.py layout` holds `rows`, `lighthouse` and
the sky's piece against the Swift's own numbers.
"""
from __future__ import annotations

import json
import math
import re
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

import scene_picture as sp

ROOT = Path(__file__).resolve().parents[2]
COAST = ROOT / "Widget" / "Coast"
# `SceneCoastLayout.Row.overlap`: how far one copy reaches into the next, and the ground under a strip into it; `.overLantern`: the
# least sky over the lighthouse where the bay does not hang from the picture's top (points; the widget's does).
OVERLAP, OVER_LANTERN = 0.5, 8.0
LAYERS = ("bay", "dunes", "path", "bank")
# `SceneCoastLighthouse`: its paint from its own column and the sea's horizon (units: left, top, right, bottom), what it keeps from the
# sky's piece (points), its place where it has none, and by family and road its places, each a share of the width.
TOWER, AIR, OUT_OF_SIGHT = (-17.8, -97.1, 16.6, -34.9), 2.0, 1.1
PLACES = dict(systemSmall={}, systemMedium=dict(go=(0.6, 0.35), steady=(0.6, 0.35), care=(0.6,), recover=(0.3, 0.4)))
# `SceneGeometry.sunDrop`: how far the sun sinks at dusk, in weather sizes.
SUN_DROP = 0.35


@lru_cache(1)
def table() -> dict:
    return json.loads((COAST / "coast-widget.json").read_text())


def unit(layout: sp.Layout) -> float:
    """A unit of the coast in points."""
    return layout.figure_height * (table()["unit"] / table()["child"])


def outlines() -> dict[str, tuple[float, list[float]]]:
    """`SceneFigureRoom.Outline`: his outline walking and running, read from the Swift: where it starts, and how high each column is."""
    source = (ROOT / "Sources" / "SceneRendering" / "SceneFigureRoom.swift").read_text(encoding="utf-8")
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


def sky_boxes(weather: str | None, layout: sp.Layout, u: float, sunk: bool = False) -> list:
    """`SkyPiece.paint`: the box of each piece's paint; `sunk`: the sun's down to where it sinks at dusk."""
    boxes = []
    for name, (x, y, w, h), *turned in sp.sky_pieces(weather, layout, u) if weather else ():
        left, top, wide, high = sp.PAINT[name]
        if name in ("sun", "moon"):
            reach, drop = sp.LIGHT_REACH * wide * w, SUN_DROP * layout.weather_size if sunk and name == "sun" else 0
            boxes.append((x + w / 2 - reach, y + h / 2 - reach, x + w / 2 + reach, y + h / 2 + reach + drop))
        else:
            left = 1 - left - wide if any(turned) else left
            boxes.append((x + left * w, y + top * h, x + (left + wide) * w, y + (top + high) * h))
    return boxes


@dataclass(frozen=True)
class Row:
    """`SceneCoastLayout.Row` at rest: `x`, where a copy begins (others stand a `length` further on either way); the top edge's height at
    the picture's left side and how far it falls for each point across."""
    x: float
    length: float
    depth: float
    deep: float
    top: float
    fall: float
    mirrors: bool

    def top_edge(self, x: float) -> float:
        return self.top + self.fall * x

    def copies(self, width: float) -> list[tuple[float, bool]]:
        """`SceneDrawnLightCoast.copies(of:in:)`: where each copy in sight begins, and whether it is mirrored."""
        found = []
        index = math.floor(-self.x / self.length)
        while (start := self.x + index * self.length) < width and (not found or found[-1][0] + self.length + OVERLAP < width):
            found.append((start, self.mirrors and index % 2 == 1))
            index += 1
        return found


def rows(layout: sp.Layout, u: float, tower: float) -> dict[str, Row]:
    """Where the four layers lie for a figure at `u`, the lighthouse at `tower` of the picture's width."""
    points, layers = unit(layout), table()["layers"]
    foot = layout.ground_point(u)
    bay = layers["bay"]
    hung = max(foot[1] - bay["overGround"] * points, OVER_LANTERN - bay["lantern"] * points)
    laid = {"bay": Row(x=layout.size[0] * tower - bay["tower"] * points, length=bay["length"] * points, depth=bay["depth"] * points,
                       deep=0, top=min(hung, 0), fall=0, mirrors=True)}
    for name in LAYERS[1:]:
        strip = layers[name]
        fall = layout.figure_shear * strip["lean"]
        laid[name] = Row(x=0, length=strip["length"] * points, depth=strip["depth"] * points, deep=strip.get("deep", 0) * points,
                         top=foot[1] + strip["edge"] * points - fall * foot[0], fall=fall, mirrors=False)
    return laid


def tower_box(layout: sp.Layout, u: float, x: float) -> tuple[float, float, float, float]:
    """`SceneCoastLighthouse.box`: the lighthouse's paint with its column at `x` points: left, top, right, bottom."""
    points = unit(layout)
    sea = rows(layout, u, 0)["bay"].top + table()["layers"]["bay"]["horizon"] * points
    return x + TOWER[0] * points, sea + TOWER[1] * points, x + TOWER[2] * points, sea + TOWER[3] * points


def lighthouse(layout: sp.Layout, slope: str, weather: str | None, u: float, runs: bool = False) -> float:
    """`SceneCoastLighthouse.place`: the first of its places clear of him and of the sky's paint, wherever the sun sinks to; the first
    place no more once he is past it."""
    him, taken = Him(layout, u, runs), sky_boxes(weather, layout, u, sunk=True)
    places = PLACES[layout.canvas].get(slope, ())
    if len(places) > 1 and layout.ground_point(u)[0] > layout.size[0] * places[0]:
        places = places[1:]
    for share in places:
        box = tower_box(layout, u, layout.size[0] * share)
        near = (box[0] - AIR, box[1] - AIR, box[2] + AIR, box[3] + AIR)
        if not him.meets(box) and not any(a < near[2] and near[0] < c and b < near[3] and near[1] < d for a, b, c, d in taken):
            return share
    return OUT_OF_SIGHT


def lights(weather: str | None, knows_road: bool, night: bool) -> dict[str, str]:
    """`SceneCoastLight`: each layer's light. `weather` None: a sky not known."""
    strips = "pale" if not knows_road else "night" if night else weather or "clear"
    if night and not knows_road:
        strips = "pale-night"
    bay = (weather or "pale") + ("-night" if night else "")
    return {"bay": bay, "dunes": strips, "path": strips, "bank": strips}


@lru_cache(None)
def art(layer: str, light: str) -> tuple[Image.Image, np.ndarray]:
    """A layer's picture, premultiplied, and the colours that run on under it, from its left end to its right."""
    entry = table()["layers"][layer]["lights"][light]
    deep = [[int(text[i:i + 2], 16) for i in (1, 3, 5)] for text in entry.get("deep", [])]
    return Image.open(COAST / entry["file"]).convert("RGBA").convert("RGBa"), np.array(deep, float).reshape(-1, 3)


def draw(picture: Image.Image, row: Row, layer: str, light: str, width: float, k: float, corner=(0.0, 0.0)) -> None:
    """Lays a layer over `picture`, `k` pixels to a point, whose top left corner is the point `corner` of a widget `width` wide."""
    drawing, deep = art(layer, light)
    for left, mirrored in row.copies(width):
        if row.deep > 0:
            picture.alpha_composite(_under(picture.size, row, left, deep, k, corner))
        wide = row.length + OVERLAP
        across, down = drawing.width / wide, drawing.height / row.depth
        # From a pixel of the picture to one of the drawing.
        a, c = (-across, (left + wide - corner[0]) * across) if mirrored else (across, (corner[0] - left) * across)
        f = (corner[1] - row.top_edge(corner[0])) * down
        picture.alpha_composite(drawing.transform(
            picture.size, Image.AFFINE, (a / k, 0, c, -row.fall * down / k, down / k, f), resample=Image.BICUBIC).convert("RGBA"))


def _under(size: tuple[int, int], row: Row, left: float, deep: np.ndarray, k: float, corner) -> Image.Image:
    """The colours that run on under a copy that begins at `left`."""
    x = corner[0] + (np.arange(size[0]) + 0.5) / k
    y = corner[1] + (np.arange(size[1]) + 0.5) / k
    along = (x - left) / (row.length + OVERLAP)
    join = (deep[0] + deep[-1]) / 2
    places = np.concatenate([[0], (np.arange(len(deep)) + 0.5) / len(deep), [1]])
    colours = np.concatenate([[join], deep, [join]])
    line = np.stack([np.interp(along, places, colours[:, c]) for c in range(3)], -1)
    begin = row.top_edge(x) + row.depth - 2 * OVERLAP
    inside = (y[:, None] >= begin) & (y[:, None] <= begin + row.deep + 2 * OVERLAP) & (along >= 0) & (along <= 1)
    pixels = np.zeros((size[1], size[0], 4), np.uint8)
    pixels[..., :3] = np.round(line)[None]
    pixels[..., 3] = inside * 255
    return Image.fromarray(pixels, "RGBA")


@lru_cache(None)
def _begins(layer: str, least: int) -> np.ndarray:
    """How far under a strip's top each of its columns is `least` of 255 opaque, a share of the strip's depth."""
    alpha = np.asarray(art(layer, "clear")[0])[..., 3]
    return np.argmax(alpha >= least, axis=0) / alpha.shape[0]


def _top(row: Row, layer: str, least: int, x: np.ndarray) -> np.ndarray:
    """The height at which a strip at rest is `least` of 255 opaque at each `x` (points)."""
    begins = _begins(layer, least)
    column = np.floor((x - row.x) % row.length / row.length * len(begins)).astype(int) % len(begins)
    return row.top_edge(x) + begins[column] * row.depth


def towers(layout: sp.Layout, row: Row) -> list[tuple[float, bool]]:
    """Every lighthouse the copies of the bay in sight hold: its column (points), and whether it is a mirrored copy's."""
    along = table()["layers"]["bay"]["tower"] * unit(layout)
    return [(left + row.length - along, True) if mirrored else (left + along, False) for left, mirrored in row.copies(layout.size[0])]


def in_sight(layout: sp.Layout, u: float, x: float) -> float:
    """How much of a lighthouse at `x` the picture's edges and the ground before it leave in sight, a share of its box."""
    left, top, right, bottom = tower_box(layout, u, x)
    columns = np.linspace(left, right, 24)
    over = np.clip((covered_from(layout, u, columns) - top) / (bottom - top), 0, 1)
    return float(np.where((columns >= 0) & (columns <= layout.size[0]), over, 0).mean())


def covered_from(layout: sp.Layout, u: float, x: np.ndarray) -> np.ndarray:
    """The height from which the dunes or the path hide the bay at each `x` (points)."""
    laid = rows(layout, u, 0.5)
    return np.minimum(*(_top(laid[name], name, 128, x) for name in ("dunes", "path")))


def over_the_grass(layout: sp.Layout, x: np.ndarray, y: np.ndarray) -> float:
    """How much sky is left between the points `x`, `y` and the grass along the path, a quarter of whose colour is seen; 0 where one
    lies on it."""
    across = np.arange(max(x.min() - 20, 0), min(x.max() + 20, layout.size[0]), 0.25)
    grass = _top(rows(layout, 0, 0.5)["path"], "path", 64, across)
    if (np.interp(x, across, grass) <= y).any():
        return 0.0
    return float(np.hypot(x[:, None] - across, np.maximum(grass - y[:, None], 0)).min())
