"""Pictures as the widget's small acts are drawn with them (small_acts.py, run_arms.py): float, premultiplied, height x width x 4; laid over one
another, sampled, turned, and lines of ink on them. numpy and Pillow only; the same bytes every time."""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

#: Room round a drawn picture, for a head that is turned (px of the drawn pictures, 0.48 a figure unit).
ROOM = 48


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


def dense(points, step: float = 0.5) -> np.ndarray:
    """The polyline with a point every `step` px."""
    line = np.array(points, np.float64)
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    steps = np.linspace(0, along[-1], max(2, int(along[-1] / step) + 1))
    return np.stack([np.interp(steps, along, line[:, axis]) for axis in (0, 1)], axis=1)


def followed(green: np.ndarray, points, reach: float = 2.4) -> np.ndarray:
    """The line as it is drawn: every point of the polyline goes across it to where the picture is darkest, and the whole is made smooth."""
    line = dense(points)
    along = np.gradient(line, axis=0)
    across = np.stack([-along[:, 1], along[:, 0]], axis=1) / np.hypot(*along.T)[:, None]
    far = np.arange(-reach, reach + 0.01, 0.2)
    there = line[:, None] + across[:, None] * far[None, :, None]
    light = at(green[..., None], there[..., 0], there[..., 1])[..., 0]
    ink = np.clip(light.max(axis=1, keepdims=True) - 25 - light, 0, None) ** 2 + 1e-3
    move = (ink * far).sum(axis=1) / ink.sum(axis=1)
    smooth = np.convolve(np.pad(move, 6, mode="edge"), np.hanning(15)[1:-1] / np.hanning(15)[1:-1].sum(), mode="valid")
    return line + across * smooth[:, None]


def inked(picture: np.ndarray, coverage: np.ndarray, ink) -> np.ndarray:
    """The picture with a line of ink (0 to 255) over it."""
    line = coverage[..., None] * np.concatenate([np.array(ink, np.float32) / 255, [1.0]]).astype(np.float32)
    return over(line, picture)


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
