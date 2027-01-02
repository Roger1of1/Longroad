#!/usr/bin/env python3
"""The small acts of the widget's film, made from the drawings there are (1 January 2027, docs/plans/2027-01-01-widget-film.md, sections 3.6
and 4; docs/handoffs/living-actions.md, "Small acts made from the drawings"): he looks up, looks down, nods and blinks as he walks, where he
stands and where he sits, and his head sinks a little in his sleep. Nothing is drawn anew and no model is asked: **his own profile head is
turned in its plane, behind the collar of his scarf; everything from the collar down is the picture that was there.**

How one picture is made (`Posture.picture`):

1. The ink line of the collar's upper edge is followed through the picture (`follow`), from a line given once for the first picture and carried
   along with the collar (`register`). What is above it is the head, what is below it the body. At no turn the two are the picture again.
2. The head goes on behind the collar (`behind_collar`): hair, the line of the nape and the skin of the neck are drawn on downwards in their own
   colours, and the throat's line with them, so that a neck is there when the chin goes up.
3. The head is turned about a point in the neck, and the body is laid over it: the collar covers the seam, and the chin that goes down goes
   behind it.
4. Lids (`lidded`): the eye grows over with the skin round it and one stroke of the drawing's ink is the lid, as child_lids.py does it; at rest
   the lids are the ones the rests have already.

The acts are the table `ACTS`: for every tenth of a second how far the head is turned (degrees, up is above nought) and how the lids are. The
first and the last picture are the neighbour's own, and so is every picture in which nothing is turned and no lid is down. In the walk each
picture's road is the walk's own at that step.

    python -I -B tools/widget-film/small_acts.py                      # every pack into tools/widget-bake/drawn-actions/, and acts.json
    python -I -B tools/widget-film/small_acts.py --only old-look-up-walk,child-nod-walk --out DIR      # some of them, somewhere else
    python -I -B tools/widget-film/small_acts.py --check              # the packs there are exactly these

Needs numpy and Pillow at the versions of tools/widget-bake/bake.sh; the same bytes every time.
"""
from __future__ import annotations

import argparse
import io
import json
import re
import sys
from functools import lru_cache
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
BAKE = HERE.parent / "widget-bake"
sys.path.insert(0, str(BAKE))
import life  # noqa: E402

PACKS = BAKE / life.ACTIONS
TABLE = HERE / "acts.json"
FPS = life.FPS
#: Room round a drawn picture, for a head that is turned (px of the drawn pictures, 0.48 a figure unit).
ROOM = 48
#: What a pack keeps clear round its ink, as the packs there are.
MARGIN = 6


# MARK: - Pictures (float, premultiplied, height x width x 4)

def read(path: Path) -> np.ndarray:
    """A picture's bytes with room round it; nothing under clear pixels."""
    picture = np.asarray(Image.open(path).convert("RGBA")).copy()
    picture[picture[..., 3] == 0] = 0
    return np.pad(picture, ((ROOM, ROOM), (ROOM, ROOM), (0, 0)))


def premultiplied(picture: np.ndarray) -> np.ndarray:
    out = picture.astype(np.float32) / 255
    out[..., :3] *= out[..., 3:]
    return out


def straight(picture: np.ndarray) -> np.ndarray:
    alpha = np.clip(picture[..., 3:], 0, 1)
    colour = np.where(alpha > 1e-4, picture[..., :3] / np.maximum(alpha, 1e-4), 0)
    out = np.clip(np.concatenate([colour, alpha], axis=2) * 255 + 0.5, 0, 255).astype(np.uint8)
    out[out[..., 3] == 0] = 0
    return out


def tidy(picture: np.ndarray) -> np.ndarray:
    picture = np.clip(picture, 0, 1)
    picture[..., :3] = np.minimum(picture[..., :3], picture[..., 3:])
    return picture


def over(top: np.ndarray, under: np.ndarray) -> np.ndarray:
    return top + under * (1 - top[..., 3:])


def at(picture: np.ndarray, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """The picture at the points (x, y), by the cubic of Catmull and Rom; nothing outside it."""
    def weights(t):
        return ((-0.5 * t + 1) * t - 0.5) * t, (1.5 * t - 2.5) * t * t + 1, ((-1.5 * t + 2) * t + 0.5) * t, (0.5 * t - 0.5) * t * t

    height, width, planes = picture.shape
    column, row = np.floor(x).astype(int), np.floor(y).astype(int)
    across, down = weights((x - column).astype(np.float32)), weights((y - row).astype(np.float32))
    framed = np.pad(picture, ((3, 3), (3, 3), (0, 0)))
    out = np.zeros(x.shape + (planes,), np.float32)
    for j in range(4):
        rows = np.clip(row + j + 2, 0, height + 5)
        for i in range(4):
            out += framed[rows, np.clip(column + i + 2, 0, width + 5)] * (across[i] * down[j])[..., None]
    return out


def turned(picture: np.ndarray, up: float, pivot: tuple[float, float], shift: tuple[float, float] = (0.0, 0.0)) -> np.ndarray:
    """The picture turned by `up` degrees about `pivot` (he looks to the right: above nought his chin goes up), then moved by `shift`."""
    height, width = picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    angle = np.deg2rad(up)
    c, s = np.float32(np.cos(angle)), np.float32(np.sin(angle))
    dx, dy = gx - np.float32(pivot[0] + shift[0]), gy - np.float32(pivot[1] + shift[1])
    return tidy(at(picture, np.float32(pivot[0]) + dx * c - dy * s, np.float32(pivot[1]) + dx * s + dy * c))


SUPER = 8


def stroke(shape: tuple[int, int], points, width: float, ends: float | None = None) -> np.ndarray:
    """A line of ink through the points as coverage 0 ... 1; with `ends` it is that wide at its ends and `width` in the middle."""
    image = Image.new("L", (shape[1] * SUPER, shape[0] * SUPER), 0)
    draw = ImageDraw.Draw(image)
    line = np.array(points, np.float64)
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    steps = np.linspace(0, along[-1], max(2, int(along[-1] * 4)))
    for t, x, y in zip(steps / along[-1], np.interp(steps, along, line[:, 0]), np.interp(steps, along, line[:, 1])):
        wide = width if ends is None else ends + (width - ends) * float(np.sin(np.pi * t)) ** 0.6
        r, cx, cy = wide / 2 * SUPER, (x + 0.5) * SUPER, (y + 0.5) * SUPER
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return np.asarray(image.resize((shape[1], shape[0]), Image.BOX), np.float32) / 255


def curve(points, steps: int = 48) -> np.ndarray:
    """The quadratic curve through three points; any other number of points is the line itself."""
    if len(points) != 3:
        return np.array(points, np.float64)
    a, m, b = (np.array(p, np.float64) for p in points)
    control, t = 2 * m - (a + b) / 2, np.linspace(0, 1, steps)[:, None]
    return (1 - t) ** 2 * a + 2 * t * (1 - t) * control + t ** 2 * b


def inked(picture: np.ndarray, coverage: np.ndarray, ink) -> np.ndarray:
    """The picture with a line of ink (0 to 255) over it."""
    line = coverage[..., None] * np.concatenate([np.array(ink, np.float32) / 255, [1.0]]).astype(np.float32)
    return over(line, picture)


# MARK: - Where things are

def on_ground(picture: np.ndarray) -> np.ndarray:
    """On a blue that no drawing has, with the alpha: what two pictures are compared as."""
    return np.concatenate([picture[..., :3] + (1 - picture[..., 3:]) * np.array([0.2, 0.4, 0.9], np.float32), picture[..., 3:]], axis=2)


def register(first: np.ndarray, other: np.ndarray, box, reach: int = 14) -> tuple[float, float]:
    """How far the part `box` (x0, y0, x1, y1) of the picture `first` has gone in `other`: x and y, to a tenth of a pixel."""
    x0, y0, x1, y1 = box
    wanted = on_ground(first[y0:y1, x0:x1])
    field = on_ground(other[y0 - reach:y1 + reach, x0 - reach:x1 + reach])
    size = 2 * reach + 1
    error = np.array([[np.mean((field[j:j + y1 - y0, i:i + x1 - x0] - wanted) ** 2) for i in range(size)] for j in range(size)])
    row, column = np.unravel_index(error.argmin(), error.shape)

    def finer(line, i):
        bend = line[i - 1] - 2 * line[i] + line[i + 1] if 0 < i < size - 1 else 0
        return 0.5 * (line[i - 1] - line[i + 1]) / bend if bend > 1e-9 else 0.0
    return round(float(column - reach + finer(error[row], column)), 2), round(float(row - reach + finer(error[:, column], row)), 2)


def follow(picture: np.ndarray, line, reach: int = 4) -> tuple[np.ndarray, np.ndarray]:
    """The darkest path through the picture near `line` [(x, y), ...]: a row (to a part of a pixel) for every whole x from its first to its last."""
    dark = picture[..., :3].mean(axis=2) + (1 - picture[..., 3]) * 0.8
    line = np.array(line, np.float64)
    xs = np.arange(int(np.ceil(line[0, 0])), int(line[-1, 0]) + 1)
    guess = np.interp(xs, line[:, 0], line[:, 1])
    base, steps = np.rint(guess).astype(int), np.arange(-reach, reach + 1)
    cost = np.stack([dark[base[i] + steps, x] + 0.02 * np.abs(base[i] + steps - guess[i]) for i, x in enumerate(xs)]).astype(np.float64)
    best, back = cost[0], []
    for i in range(1, len(xs)):
        apart = np.abs((base[i] + steps)[:, None] - (base[i - 1] + steps)[None])
        through = np.where(apart <= 2, best[None] + 0.03 * apart, np.inf)
        back.append(through.argmin(axis=1))
        best = through.min(axis=1) + cost[i]
    j, ys = int(best.argmin()), []
    for i in range(len(xs) - 1, -1, -1):
        y = base[i] + steps[j]
        a, b, c = (float(dark[y + d, xs[i]]) for d in (-1, 0, 1))
        bend = a - 2 * b + c
        ys.append(y + (0.5 * (a - c) / bend if bend > 1e-6 and abs(0.5 * (a - c) / bend) < 1 else 0.0))
        j = int(back[i - 1][j]) if i else j
    return xs, np.convolve(np.pad(np.array(ys[::-1]), 2, mode="edge"), np.ones(5) / 5, "valid")


# MARK: - The drawings and the places in them

WALKS = {"child": "drawn-frames/walk", "middle": "drawn-ages/middle-walk-v4", "old": "drawn-ages/old-walk-v4b"}

#: For each age and posture, in the pixels of its first picture:
#: collar   the ink line of the collar's upper edge, from its back corner to its front one
#: back, front   where the background is between the head and the collar: what is above the line is the head's, what is below it the body's
#: pivot    the point in the neck about which the head turns
#: hair     (x0, drift, x1, drift): the hair meets the collar from x0 to x1; behind it each side goes on, so many px to the right a px down,
#:          till they meet; None: it ends at the collar, and x0 is where the nape begins
#: neck     (x0, drift, x1): the skin of the neck goes on from the hair, or from x0, to x1, the throat; its own drift is the throat line's
#: from_    the columns whose colours hair and neck go on in, or the colour itself
#: edges    the ink and the width of the lines at the back and at the front of the hair, behind the collar
#: lines    strokes of ink that go with the head, from the jaw on: the throat's first
#: trim     (x, px): so much earlier the head's own pixels end, where the end of the jaw's line would stand beside the throat's
#: box      the part of the collar, and face the part of the head, by which the walk's other pictures are laid on the first
#: eye      (x0, y0, x1, y1): what the lids grow over (an ellipse); half, shut: the lid's stroke; lens: it stays inside the glasses
PLACES = {
    ("child", "walk"): dict(
        collar=[(159.5, 100.3), (165, 102.3), (170, 105), (175, 107.7), (180, 110), (185, 112), (190, 114), (194, 115.8), (200, 118), (205, 119.5),
                (210, 121), (215, 122), (220, 123), (225, 123.9), (230, 124.8), (235, 126.2), (239, 127.6)],
        back=[(150, 80), (165, 92), (175, 101), (185, 108.6), (190, 112), (193, 113.8)],
        front=[(229, 123.9), (232, 124.1), (236, 124.5), (240, 124.8), (262, 124.8)],
        pivot=(208, 121), hair=None, neck=(195.6, 0.55, 227.5), hair_from=None, neck_from=(211, 122, 112),
        lines=[dict(points=[(227.7, 122.7), (227.0, 126), (225.0, 136), (223.0, 146)], width=1.3, ink=(84, 36, 36)),
               dict(points=[(218, 119.3), (222, 120.7), (225, 121.7), (227.7, 122.7)], width=1.1, ink=(92, 44, 30)),
               dict(points=[(195.4, 114.6), (197.6, 118.6), (202.6, 127.6)], width=1.3, ink=(74, 36, 28))],
        box=(150, 95, 245, 160), face=(180, 60, 262, 118),
        eye=(237, 67, 259, 93), half=((238.5, 82.0), (249.5, 75.0), (259.0, 80.5)), shut=((238.5, 82.5), (249.0, 89.5), (258.5, 82.0)),
        lid=dict(ink=(38, 30, 24), width=3.4, ends=1.6)),
    ("middle", "walk"): dict(
        collar=[(140, 111.5), (144, 111), (147, 111.5), (150, 112.8), (155, 114.8), (160, 116.3), (165, 118), (170, 120), (175, 122), (180, 124),
                (185, 126), (190, 127.5), (195, 129.5), (200, 131.5), (203, 133.5)],
        back=[(125, 98), (135, 104), (141, 107.6), (145, 109.9), (147.5, 110.9)],
        front=[(191.5, 125.6), (194, 126), (200, 126.4), (210, 126), (222, 124)],
        pivot=(171, 119), hair=(148.6, 0.75, 156.0, -0.8), neck=(None, 0.5, 189.6), hair_from=(150.6, 154.0), neck_from=(160.0, 185.5),
        lines=[dict(points=[(190.6, 123.4), (189.8, 125.4), (189.2, 128), (187.4, 138), (185.4, 148)], width=1.5, ink=(84, 62, 62))],
        edges=((66, 30, 28), 1.5, (46, 20, 10), 1.5),
        box=(130, 105, 210, 165), face=(145, 52, 222, 118),
        eye=(193.6, 66.4, 213.2, 87), half=((195.4, 78.5), (203.0, 74.6), (211.0, 75.6)), shut=((195.4, 78.5), (203.0, 82.6), (210.8, 79.4)),
        lid=dict(ink=(46, 26, 16), width=2.7, ends=1.2)),
    ("old", "walk"): dict(
        collar=[(122, 113.5), (126, 112.5), (130, 113), (135, 114), (140, 115), (145, 116.2), (150, 117.2), (155, 118.2), (160, 119.5), (165, 120.5),
                (170, 121.5), (175, 122.5), (180, 123.5), (185, 125), (190, 126.5), (193, 128)],
        back=[(105, 96.5), (115, 104.2), (120, 108.2), (124, 110.3), (127, 111.2), (129.5, 111.9)],
        front=[(186.5, 124.0), (190, 123.9), (195, 123.5), (200, 122.6), (215, 118)],
        pivot=(159, 119), hair=(130.2, 1.35, 145.4, -0.6), neck=(None, 0.6, 184.4), hair_from=(133.0, 143.0), neck_from=(149.5, 176.5),
        lines=[dict(points=[(192, 121.9), (188, 122.3), (184.4, 123.2), (181.4, 125.4), (177.4, 130.4), (172.4, 138)], width=1.4, ink=(70, 58, 48))],
        edges=((74, 66, 72), 2.0, (88, 72, 58), 1.5), trim=[(175, 0), (177, 2.4), (183.5, 2.4), (185.5, 0)],
        box=(115, 108, 200, 180), face=(130, 50, 215, 116),
        eye=(191.6, 64.9, 205.0, 86.7), half=((191.0, 75.2), (196.5, 75.4), (201.6, 74.8)), shut=((191.0, 76.0), (196.5, 78.6), (201.8, 76.4)),
        lid=dict(ink=(20, 12, 4), width=2.3, ends=1.5), lens=(253, 242, 218)),
}

#: So far above the middle of the collar's ink line the body begins (px).
ABOVE = 1.3


class Posture:
    """An age in a posture: its pictures, and the same with the head turned and the lids down."""

    def __init__(self, age: str, name: str):
        self.age, self.name, self.at = age, name, PLACES[age, name]
        clip = table().clips[f"{age}.{name}"]
        self.files = [life.frame_file(BAKE / p.pack, p.frame) for p in clip.pictures]
        build = ground(clip.pictures[0].pack)
        self.origin = tuple(float(v) + ROOM for v in build["originPx"])
        self.px_per_unit, self.source = build["pxPerUnit"], clip.pictures[0].pack
        #: The road that runs back in each picture, in px of the drawn pictures.
        self.road = [round(units * self.px_per_unit, 2) for units in clip.road]

    def __len__(self) -> int:
        return len(self.files)

    @lru_cache(maxsize=None)
    def own(self, k: int) -> np.ndarray:
        """The drawn picture k (bytes)."""
        return read(self.files[k % len(self)])

    @lru_cache(maxsize=None)
    def moved(self, k: int, part: str) -> np.ndarray:
        """How far the collar (`box`) or the face has gone from the first picture to picture k."""
        if k == 0:
            return np.zeros(2)
        box = [int(v) + ROOM for v in self.at[part]]
        return np.array(register(premultiplied(self.own(0)), premultiplied(self.own(k)), box))

    @lru_cache(maxsize=None)
    def parts(self, k: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        """Picture k in two: the body, the head with what the collar hides of it, and for every column the row where the body begins."""
        picture, at_ = premultiplied(self.own(k)), self.at
        collar, face = self.moved(k, "box") + ROOM, self.moved(k, "face") + ROOM
        given = np.array(at_["collar"]) + collar
        xs, ys = follow(picture, given)
        given = np.interp(xs, given[:, 0], given[:, 1])
        if at_["hair"]:
            # Under dark hair the line cannot be told from the hair: there it is the one given for the first picture.
            sure = np.clip((xs - at_["hair"][2] - collar[0]) / 4, 0, 1)
            ys = sure * ys + (1 - sure) * given
        between = (collar + face) / 2
        back, front = np.array(at_["back"]) + between, np.array(at_["front"]) + between
        columns = np.arange(picture.shape[1])
        seam = (xs > back[-1, 0] + 0.5) & (xs < front[0, 0] - 0.5)
        line = np.concatenate([back, np.stack([xs[seam], ys[seam] - ABOVE], axis=1), front])
        edge = np.interp(columns, line[:, 0], line[:, 1])
        rows = np.arange(picture.shape[0])[:, None]
        # Where the background is between them nothing of the head's own soft edge may stay behind: the body begins close above its line.
        begins = np.maximum(edge, np.interp(columns, xs, np.minimum(ys, given)) - 2.2)
        body = picture * np.clip(rows - begins[None] + 0.5, 0, 1).astype(np.float32)[..., None]
        return body, self.behind_collar(picture, k, edge), edge

    def behind_collar(self, picture: np.ndarray, k: int, edge: np.ndarray) -> np.ndarray:
        """The head of the picture, its hair, its nape and its neck drawn on behind the collar."""
        at_, move = self.at, self.moved(k, "face") + ROOM
        columns = np.arange(picture.shape[1], dtype=np.float32)
        gx, gy = np.meshgrid(columns, np.arange(picture.shape[0], dtype=np.float32))
        nape, drift, throat = at_["neck"]
        left = at_["hair"][0] if at_["hair"] else nape
        # The head's own pixels end a pixel higher where it goes on: the last row there has the collar's ink in it.
        last = edge - ((columns >= left + move[0]) & (columns <= throat + move[0]))
        if "trim" in at_:
            trim = np.array(at_["trim"]) + [move[0], 0]
            last = last - np.interp(columns, trim[:, 0], trim[:, 1])
        head = picture * np.clip(last[None] - gy + 0.5, 0, 1).astype(np.float32)[..., None]

        def level(x):
            return float(np.interp(x, columns, edge))

        def filled(x0, x1, colours, mask_left, mask_right):
            """The skin or the hair between two lines (functions of the row), in the colours `colours` has above the seam."""
            lower, upper = mask_left(gy), mask_right(gy)
            inside = np.clip(gx - lower + 0.5, 0, 1) * np.clip(upper - gx + 0.5, 0, 1) * np.clip(gy - edge[None] + 7, 0, 1) * np.clip(edge[None] + 30 - gy, 0, 1)
            if len(colours) == 3:
                colour = np.broadcast_to(np.concatenate([np.array(colours, np.float32) / 255, [1]]).astype(np.float32), picture.shape)
            else:
                share = np.clip((gx - lower) / np.maximum(upper - lower, 1), 0, 1)
                source = (colours[0] + move[0] + share * (colours[1] - colours[0])).astype(np.float32)
                top = np.interp(source, columns, edge).astype(np.float32)
                colour = tidy(sum(at(picture, source, top - up) for up in (1.6, 2.4, 3.2)) / 3)
            return colour * inside[..., None].astype(np.float32)

        strokes = [(np.array(line["points"]) + move, line["width"], line["ink"]) for line in at_["lines"]]
        path = strokes[0][0]
        down = path[int(np.argmin(np.abs(path[:, 0] - throat - move[0]))):] if len(path) > 2 else path

        def front(row):
            return np.interp(row, down[:, 1], down[:, 0])
        hidden = np.zeros_like(picture)
        if at_["hair"]:
            x0, d0, x1, d1 = at_["hair"]
            x0, x1 = x0 + move[0], x1 + move[0]
            y0, y1 = level(x0), level(x1)
            hidden = filled(x1, throat, at_["neck_from"], lambda row: np.maximum(x1 + d1 * (row - y1), x0 + drift * (row - y0)), front)
            hair = filled(x0, x1, at_["hair_from"], lambda row: x0 + d0 * (row - y0), lambda row: x1 + d1 * (row - y1))
            hidden = over(hair, hidden)
            tip = np.linalg.solve([[1, -d0], [1, -d1]], [x0 - d0 * y0, x1 - d1 * y1])
            ink0, width0, ink1, width1 = at_["edges"]
            strokes += [(np.array([(x1 + 1.5 * -d1, y1 - 1.5), (x1, y1), (tip[0], tip[1])]), width1, ink1),
                        (np.array([(x0 - 1.0 * d0, y0 - 1.0), (x0, y0), (tip[0], tip[1]), (tip[0] + 12 * drift, tip[1] + 12)]), width0, ink0)]
        else:
            x0 = nape + move[0]
            hidden = filled(x0, throat, at_["neck_from"], lambda row: x0 + drift * (row - level(x0)), front)
        for points, width, ink in strokes[len(at_["lines"]):]:
            hidden = inked(hidden, stroke(gx.shape, points, width), ink)
        whole = over(head, hidden * np.clip(gy - last[None] + 2, 0, 1).astype(np.float32)[..., None])
        for points, width, ink in strokes[:len(at_["lines"])]:
            whole = inked(whole, stroke(gx.shape, points, width), ink)
        return whole

    @lru_cache(maxsize=None)
    def picture(self, k: int, up: float = 0.0, lid: str = "open", shift: tuple[float, float] = (0.0, 0.0)) -> np.ndarray:
        """Picture k (bytes) with the head turned by `up` degrees and moved by `shift`, the lids "open", "half" or "shut"."""
        k %= len(self)
        own = self.own(k)
        if not up and not any(shift) and lid == "open":
            return own
        if not up and not any(shift):
            return self.lidded(k, lid, own)
        body, head, _ = self.parts(k)
        if lid != "open":
            head = premultiplied(self.lidded(k, lid, straight(head)))
        pivot = np.array(self.at["pivot"]) + self.moved(k, "box") + ROOM
        out = straight(over(body, one_piece(turned(head, up, tuple(pivot), shift))))
        same = np.abs(out.astype(int) - own).max(axis=2) <= 1
        out[same] = own[same]
        return out

    def lidded(self, k: int, lid: str, picture: np.ndarray) -> np.ndarray:
        """The picture (bytes) with the eye half shut or shut: the skin round it grows over it, and a stroke of ink is the lid."""
        at_, move = self.at, self.moved(k, "face") + ROOM
        line = curve(np.array(at_[lid]) + move)
        eye = np.array(at_["eye"]) + np.tile(move, 2)
        colour, alpha = picture[..., :3].astype(np.float64), picture[..., 3:]
        height, width = alpha.shape[:2]
        gx, gy = np.meshgrid(np.arange(width), np.arange(height))
        cx, cy, rx, ry = (eye[0] + eye[2]) / 2, (eye[1] + eye[3]) / 2, (eye[2] - eye[0]) / 2, (eye[3] - eye[1]) / 2
        far = np.sqrt(((gx - cx) / rx) ** 2 + ((gy - cy) / ry) ** 2)
        if "lens" in at_:
            grown = np.broadcast_to(np.array(at_["lens"], np.float64), colour.shape)
            inside = np.clip((1 - far) * min(rx, ry) + 0.5, 0, 1)
        else:
            grown, inside = grown_over(colour, far <= 1), (far <= 1).astype(np.float64)
        if lid == "half":
            lower = np.interp(gx[0], line[:, 0], line[:, 1])
            inside = inside * np.clip(lower[None] - gy + 0.5, 0, 1)
        colour = colour * (1 - inside[..., None]) + grown * inside[..., None]
        ink = stroke((height, width), line, at_["lid"]["width"], at_["lid"]["ends"])[..., None]
        colour = colour * (1 - ink) + np.array(at_["lid"]["ink"]) * ink
        return np.concatenate([np.clip(np.rint(colour), 0, 255).astype(np.uint8), alpha], axis=2)


def grown_over(colour: np.ndarray, hole: np.ndarray) -> np.ndarray:
    """The picture with the hole grown over by what is round it: each colour inside is the mean of its neighbours."""
    rows, columns = np.where(hole)
    box = np.s_[rows.min() - 1:rows.max() + 2, columns.min() - 1:columns.max() + 2]
    out = colour.copy()
    part, inside = out[box], hole[box]
    part[inside] = part[~inside].mean(axis=0)
    for _ in range(3000):
        part[inside] = ((np.roll(part, 1, 0) + np.roll(part, -1, 0) + np.roll(part, 1, 1) + np.roll(part, -1, 1)) / 4)[inside]
    return out


def one_piece(picture: np.ndarray) -> np.ndarray:
    """The picture without what hangs loose: specks that nothing joins to its largest part."""
    whole = connected(picture[..., 3] >= 40 / 255)
    for _ in range(3):
        whole = whole | np.roll(whole, 1, 0) | np.roll(whole, -1, 0) | np.roll(whole, 1, 1) | np.roll(whole, -1, 1)
    return picture * whole[..., None]


def connected(solid: np.ndarray) -> np.ndarray:
    """The largest connected part (also across corners) of `solid`, by runs of pixels."""
    parent: list[int] = []

    def root(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    runs, before = [], []
    for y in range(solid.shape[0]):
        row = np.flatnonzero(np.diff(np.concatenate([[False], solid[y], [False]]).astype(np.int8)))
        now = []
        for x0, x1 in zip(row[::2].tolist(), row[1::2].tolist()):
            parent.append(len(parent))
            me = len(parent) - 1
            runs.append((y, x0, x1))
            for other, a0, a1 in before:
                if a0 <= x1 and x0 <= a1:
                    parent[root(me)] = root(other)
            now.append((me, x0, x1))
        before = now
    size: dict[int, int] = {}
    for i, (_, x0, x1) in enumerate(runs):
        size[root(i)] = size.get(root(i), 0) + x1 - x0
    largest = max(size, key=lambda i: (size[i], -i))
    out = np.zeros_like(solid)
    for i, (y, x0, x1) in enumerate(runs):
        if root(i) == largest:
            out[y, x0:x1] = True
    return out


@lru_cache(maxsize=None)
def table() -> life.Life:
    return life.read()


def ground(pack: str) -> dict:
    """The pack's build.json, its parent's or, for the child's first loops, its entry in drawn-frames/loops.json."""
    folder = BAKE / pack
    for place in (folder, folder.parent):
        if (place / "build.json").is_file():
            return json.loads((place / "build.json").read_text(encoding="utf-8"))
    return json.loads((folder.parent / "loops.json").read_text(encoding="utf-8"))["loops"][folder.name]


@lru_cache(maxsize=None)
def posture(age: str, name: str) -> Posture:
    return Posture(age, name)


# MARK: - The acts

class Act(NamedTuple):
    """One act: where he is (`on`), and for its pictures 0 to N how far the head is turned (degrees, up above nought) and how the lids are
    ("." open, "-" half shut, "=" shut; "" open all the time)."""

    age: str
    name: str
    on: str
    up: tuple[float, ...]
    lids: str
    what: str

    @property
    def pack(self) -> str:
        return f"{self.age}-" + re.sub(r"[A-Z]", lambda letter: "-" + letter.group().lower(), self.name)

    @property
    def frames(self) -> int:
        return len(self.up) - 1

    def lid(self, k: int) -> str:
        return {".": "open", "-": "half", "=": "shut"}[self.lids[k] if self.lids else "."]


def held(rise, until: int, fall, frames: int, start: int = 1) -> tuple[float, ...]:
    """Still till picture `start` - 1, then the turns of `rise`, the last of them held till picture `until`, then those of `fall`, then still."""
    up = [0.0] * start + [float(v) for v in rise]
    up += [up[-1]] * (until + 1 - len(up)) + [float(v) for v in fall]
    return tuple(up + [0.0] * (frames + 1 - len(up)))


def blinks(frames: int, *at_: int, shut: int = 1) -> str:
    """The lids of an act whose eyes are shut at the pictures `at_` (for `shut` pictures), half shut before and after."""
    lids = ["."] * (frames + 1)
    for k in at_:
        lids[k - 1:k + shut + 1] = ["-"] + ["="] * shut + ["-"]
    return "".join(lids)


def in_the_walk() -> list[Act]:
    """In the walk, whole rounds of it. He looks up as after a bird, looks down at the road, nods as to a tune, blinks."""
    up, down = "walks on and looks up, as after a bird", "walks on and looks down at the road"
    # One soft nod a round: down with a step, where his foot meets the ground and the scarf is lowest, and slowly up again.
    child, middle = (0, -2, -4.6, -6, -6, -5.2, -4, -2.7, -1.5, 0), (0, -1.6, -3.8, -5.6, -6, -5.5, -4.4, -3, -1.5, 0)
    old = (0, -1.6, -3.4, -4.6, -5, -5, -4.2, -2.8, -1.5, 0, 0, 0, 0, 0, 0)
    return [
        Act("child", "lookUpWalk", "walk", held((2.5, 7, 10.8, 12.8, 13.6, 14), 12, (12.4, 8.8, 4.8, 1.8), 20), "", up),
        Act("middle", "lookUpWalk", "walk", held((2, 5.8, 9, 11, 11.8, 12), 12, (10.8, 7.8, 4.4, 1.7), 20), "", up),
        Act("old", "lookUpWalk", "walk", held((1.6, 4.4, 7.4, 9.8, 11.4, 12), 20, (11, 8.8, 6, 3.4, 1.5), 30), blinks(30, 14), up),
        Act("child", "lookDownWalk", "walk", held((-2.2, -6, -9.4, -11.4, -12), 12, (-10.6, -7.2, -3.8, -1.5), 20), "", down),
        Act("middle", "lookDownWalk", "walk", held((-1.8, -5, -7.8, -9.4, -10), 12, (-8.8, -6, -3.3, -1.5), 20), "", down),
        Act("old", "lookDownWalk", "walk", held((-1.6, -3.8, -5.8, -7.2, -8), 20, (-7.2, -5.4, -3.4, -1.6), 30), blinks(30, 13), down),
        Act("child", "nodWalk", "walk", child * 2 + (0,), "", "walks on and nods softly, as to a tune"),
        Act("middle", "nodWalk", "walk", middle * 2 + (0,), "", "walks on and nods softly, as to a tune"),
        Act("old", "nodWalk", "walk", old * 2 + (0,), "", "walks on and nods slowly to himself"),
    ] + [
        # A blink is half shut, shut, half shut: at one step, and for a change at the one opposite.
        Act(age, name, "walk", (0.0,) * (frames + 1), blinks(frames, k), "walks on and blinks")
        for age, frames, first, other in (("child", 10, 3, 8), ("middle", 10, 3, 8), ("old", 15, 4, 11))
        for name, k in (("blinkWalk", first), ("blinkWalkOther", other))
    ]


ACTS = in_the_walk()


# MARK: - The packs

#: The letters of the postures in a build.json.
LETTERS = {posture: letter for letter, posture in life.LETTERS.items()}
#: So far a turned head may go beyond the ink of its posture's own pictures: left, above, right, below (px).
SWING = (16, 12, 18, 0)


@lru_cache(maxsize=None)
def canvas(age: str, name: str) -> tuple[int, int, int, int]:
    """The part of the pictures a pack of this posture holds: the same for all its acts, so that a picture two of them show is the same file."""
    where = posture(age, name)
    boxes = np.array([Image.fromarray(where.own(k)[..., 3]).getbbox() for k in range(len(where))])
    (x0, y0), (x1, y1) = boxes[:, :2].min(axis=0), boxes[:, 2:].max(axis=0)
    return (int(x0) - SWING[0] - MARGIN, int(y0) - SWING[1] - MARGIN, int(x1) + SWING[2] + MARGIN, int(y1) + SWING[3] + MARGIN)


def encoded(picture: np.ndarray, own: bool) -> bytes:
    """A picture as the packs there are keep it: the neighbours' own pictures without loss, the others nearly so."""
    out = io.BytesIO()
    how = dict(lossless=True, quality=75) if own else dict(quality=95, alpha_quality=100)
    Image.fromarray(picture, "RGBA").save(out, "WEBP", method=4, exact=True, **how)
    return out.getvalue()


def pack_of(act: Act) -> dict[str, bytes]:
    """The files of the act's pack by name."""
    where = posture(act.age, act.on)
    x0, y0, x1, y1 = canvas(act.age, act.on)
    files, same = {}, {}
    for k, up in enumerate(act.up):
        key = (k % len(where), up, act.lid(k))
        if key not in same:
            picture = where.picture(*key)
            left, top, right, bottom = Image.fromarray(picture[..., 3]).getbbox()
            if left <= x0 or top <= y0 or right >= x1 or bottom >= y1:
                raise SystemExit(f"{act.pack}: picture {k} does not fit into the canvas of its posture")
            same[key] = encoded(picture[y0:y1, x0:x1], own=not up and act.lid(k) == "open")
        files[f"frame-{k:03d}.webp"] = same[key]
    letter = LETTERS.get(act.on, act.on)
    road = [where.road[k % len(where)] for k in range(act.frames)] if act.on == "walk" else [0.0] * act.frames
    build = {"action": act.pack, "age": act.age, "from": letter, "to": letter, "what": act.what,
             "source": f"{where.source}: his own pictures there, the head turned in its plane behind the collar", "made": "tools/widget-film/small_acts.py",
             "headUpDeg": list(act.up), "lids": act.lids, "footTravelPxPerFrame": road, "frames": act.frames + 1, "fps": FPS,
             "seconds": act.frames / FPS, "pxPerUnit": where.px_per_unit, "canvas": [x1 - x0, y1 - y0],
             "originPx": [round(where.origin[0] - x0, 2), round(where.origin[1] - y0, 2)],
             "play": "frame 0 is the picture the neighbour shows next, the last frame is the neighbour's first: play frames 0 to N-2, then go on"}
    lines = ",\n".join(f" {json.dumps(key)}: {json.dumps(value)}" for key, value in build.items())
    files["build.json"] = ("{\n" + lines + "\n}\n").encode()
    return files


def row_of(act: Act) -> dict:
    """The act as a row of clips, in the form of life.json's."""
    cycle = table().clips[f"{act.age}.{act.on}"]
    road = [cycle.road[k % len(cycle.road)] for k in range(act.frames)] if act.on == "walk" else [0.0] * act.frames
    return {"kind": "act", "age": act.age, "name": act.name, "from": act.on, "to": act.on, "frames": act.frames, "road": road,
            "pack": f"{life.ACTIONS}/{act.pack}", "take": list(range(act.frames + 1)), "what": act.what}


def acts_table() -> str:
    """acts.json."""
    rows = ",\n".join(f"  {json.dumps(f'{act.age}.{act.name}')}: {json.dumps(row_of(act))}" for act in ACTS)
    note = ("The small acts made from the drawings there are (tools/widget-film/small_acts.py): the rows are clips as in "
            "tools/widget-bake/drawn-minutes/life.json, the pictures 0 to N of a pack under tools/widget-bake, picture 0 and picture N the "
            "neighbour's own. Written by the script; change it there.")
    return ("{\n" + f' "format": "longroad-small-acts", "version": 1, "fps": {FPS},\n "note": {json.dumps(note)},\n "clips": {{\n{rows}\n }}\n' + "}\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="the packs to make, by name, with commas")
    parser.add_argument("--out", type=Path, default=PACKS, help="where the packs go")
    parser.add_argument("--check", action="store_true", help="write nothing: say which files differ from what this script makes")
    options = parser.parse_args()
    wanted = options.only.split(",") if options.only else [act.pack for act in ACTS]
    unknown = set(wanted) - {act.pack for act in ACTS}
    if unknown:
        raise SystemExit(f"no such act: {', '.join(sorted(unknown))}")
    other = []
    for act in ACTS:
        if act.pack not in wanted:
            continue
        folder, files = options.out / act.pack, pack_of(act)
        there = {path.name for path in folder.iterdir()} if folder.is_dir() else set()
        if options.check:
            other += [f"{act.pack}/{name}" for name, data in files.items() if name not in there or (folder / name).read_bytes() != data]
            other += [f"{act.pack}/{name}" for name in sorted(there - set(files))]
            continue
        folder.mkdir(parents=True, exist_ok=True)
        for name in there - set(files):
            (folder / name).unlink()
        for name, data in files.items():
            (folder / name).write_bytes(data)
        print(f"{act.pack}: {act.frames} pictures and the last, {len(set(files.values())) - 1} different, {sum(map(len, files.values())) // 1024} KB")
    if options.check:
        if not options.only and TABLE.read_text(encoding="utf-8") != acts_table():
            other.append(TABLE.name)
        print("\n".join(other) if other else "every file is what this script makes")
        return 1 if other else 0
    if options.out == PACKS:
        TABLE.write_text(acts_table(), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
