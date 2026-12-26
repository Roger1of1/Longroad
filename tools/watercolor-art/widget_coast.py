"""The coast behind him in the moving Home Screen widget, drawn off the Mac (a module, not a script; 25 December 2026,
docs/handoffs/coast-widget.md): what render_widget_words.py lays its words on.

It mirrors, value for value:
- `SceneCoastLayout` for a widget's picture at rest (`rows`): where the bay, the dunes, the path and the grass lie;
- `SceneCoastLighthouse` (`lighthouse`): where the lighthouse stands;
- `PlaceholderLayout.weatherPlaceOverGrass(figureAt:)` (`Layout`): where the sky's piece stands on a hill, clear of the path's grass;
- `SceneDrawnLightCoast` (`draw`): the copies of each picture that are in sight, and the colours that run on under a strip;
- `SceneCoastLight` with the widget's one step between day and night (`lights`).

The pictures and their table are the ones the widget carries (`Widget/Coast/`, tools/coast/bake.py). Change both sides together:
`render_widget_words.py layout` holds `rows` and `lighthouse` against the Swift's own numbers.
"""
from __future__ import annotations

import json
import math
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
# sky's piece and a word (points), its place where it has none, and by family and road its places, each a share of the width and how far
# up the road he may be with it there.
TOWER, AIR, OUT_OF_SIGHT = (-17.8, -97.1, 16.6, -34.9), 2.0, 1.1
PLACES = dict(
    systemSmall=dict(go=((0.92, 1), (0.65, 1)), steady=((0.92, 1), (0.65, 1)), care=((0.92, 1), (0.65, 1)),
                     recover=((0.92, 0.85), (0.65, 1), (0.42, 1))),
    systemMedium=dict(go=((0.96, 1), (0.975, 1)), steady=((0.96, 1), (0.975, 1)), care=((0.58, 0.8), (0.35, 1)),
                      recover=((0.38, 0.9), (0.2, 1))))
# `SceneLinePlaces.grass`, `SceneFigureRoom.widestReach`: how high the grass along the path stands over the line he walks on, and how far
# ahead of his foot his widest clip reaches (shares of his height). `SceneLinePlaces.gap`: the sky left between either of them and a word or
# the sky's piece; and how much higher the piece stands where the grass moves it (points).
GRASS, REACH, GAP, LIFT = 0.21, 0.407, 3.0, 0.1


@lru_cache(1)
def table() -> dict:
    return json.loads((COAST / "coast-widget.json").read_text())


def unit(layout: sp.Layout) -> float:
    """A unit of the coast in points."""
    return layout.figure_height * (table()["unit"] / table()["child"])


class Layout(sp.Layout):
    """The moving widget's composition: the painted one's, but that the sky's piece keeps clear of the grass on a hill."""

    def weather_place(self, u: float):
        """`weatherPlaceOverGrass(figureAt:)`."""
        (x, y), side = super().weather_place(u)
        room = sp.SUN_WIDTH * sp.LIGHT_REACH * self.weather_size + GAP
        by_grass = self.ground_stays_under(y + room / math.cos(self.slope_radians) + GRASS * self.figure_height)
        by_him = self.ground_point(1)[0] + REACH * self.figure_height + room
        nearer = max(by_grass, by_him)
        return ((nearer, y - LIFT) if nearer < x else (x, y)), side

    def ground_stays_under(self, y: float) -> float:
        """`groundStaysUnder(_:)`: how far to the right the ground line stays at the height `y` or lower."""
        return self.ground_start[0] + (y - self.ground_start[1]) / self.figure_shear if self.figure_shear < 0 else math.inf

    def grass_top(self, left: float, right: float) -> float:
        """`grassTop(from:to:)`: the height up to which the grass along the path reaches between `left` and `right`."""
        return min(self.ground_y(left), self.ground_y(right)) - GRASS * self.figure_height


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


def tower_box(layout: sp.Layout, x: float) -> tuple[float, float, float, float]:
    """`SceneCoastLighthouse.box`: the lighthouse's paint with its column at `x` points: left, top, right, bottom."""
    points = unit(layout)
    sea = table()["layers"]["bay"]["horizon"] * points
    return x + TOWER[0] * points, sea + TOWER[1] * points, x + TOWER[2] * points, sea + TOWER[3] * points


def lighthouse(layout: sp.Layout, slope: str, u: float, him, taken) -> float:
    """`SceneCoastLighthouse.place`: the first of its places clear of him (`meets(box)`) and of the boxes in `taken`, the words' rooms
    and the sky's paint."""
    for share, until in PLACES[layout.canvas][slope]:
        box = tower_box(layout, layout.size[0] * share)
        near = (box[0] - AIR, box[1] - AIR, box[2] + AIR, box[3] + AIR)
        if u <= until and not him.meets(box) and not any(
                a < near[2] and near[0] < c and b < near[3] and near[1] < d for a, b, c, d in taken):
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
    left, top, right, bottom = tower_box(layout, x)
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
