"""The older man's knee as he gets up, without the blotch (mends.py, `drawn-ages/trans-old-rise-mended`).

From the moment he draws his foot in until he half stands, the clip had left the shade of his knee's hollow as a dark blotch on his trouser leg, with a row of strokes
in it. Here the trousers' own brown grows in from round it, with the grain of the cloth from beside it. The folds stay: the line under his thigh and the one of his calf
as long as they are there, later the one. His outline is not touched.
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import followed, inked, premultiplied, straight, stroke
from hands import grown_in


class Knee(NamedTuple):
    """The blotch in a picture: its middle, half its width and half its height; the folds that stay, each by points from below upward (px from his ground point); and how
    much of the blotch goes: at both ends a little stays, as the seated drawing has a soft shade there and the half-standing one has creases."""
    x: float
    y: float
    wide: float
    high: float
    folds: tuple
    gone: float = 1


KNEE = {
    78: Knee(45, -112, 25, 27, (((40, -91), (40, -113), (41, -135)), ((40, -91), (48, -106), (53, -127))), 0.6),
    81: Knee(37, -115, 27, 27, (((27, -81), (30, -92), (30, -110), (36, -137)), ((27, -81), (31, -93), (43, -108), (49, -128))), 0.85),
    84: Knee(31, -113, 29, 26, (((14, -75), (15, -85), (18, -100), (20, -115), (26, -134)), ((19, -72), (30, -95), (40, -108), (46, -126)))),
    87: Knee(30, -109, 30, 26, (((4, -72), (7, -84), (12, -100), (17, -118), (24, -130)), ((20, -75), (30, -91), (40, -103), (46, -121)))),
    90: Knee(32, -103, 30, 27, (((-2, -70), (4, -83), (11, -102), (18, -117), (26, -126)), ((22, -73), (32, -87), (42, -100), (47, -118)))),
    93: Knee(34, -99, 30, 28, (((0, -71), (4, -80), (13, -98), (21, -112), (31, -123)), ((27, -71), (36, -82), (45, -94), (50, -111)))),
    96: Knee(37, -97, 30, 28, (((2, -69), (8, -79), (18, -97), (26, -111), (36, -121)), ((30, -71), (39, -81), (48, -92), (53, -110)))),
    99: Knee(40, -97, 29, 28, (((4, -70), (10, -79), (22, -98), (31, -110), (41, -121)), ((29, -69), (39, -80), (50, -92), (56, -108)))),
    102: Knee(43, -101, 27, 26, (((8, -78), (14, -87), (25, -101), (34, -113), (44, -122)), ((27, -77), (38, -85), (50, -95), (55, -112)))),
    105: Knee(42, -105, 26, 25, (((9, -82), (16, -92), (25, -104), (34, -115), (44, -126)), ((22, -82), (37, -92), (46, -100), (51, -115)))),
    108: Knee(40, -109, 25, 23, (((11, -89), (20, -100), (26, -108), (33, -118), (42, -128)), ((15, -91), (24, -95), (34, -99), (42, -106), (48, -120)))),
    111: Knee(38, -111, 24, 21, (((14, -100), (20, -108), (27, -116), (41, -128)),)),
    114: Knee(35, -114, 23, 20, (((18, -108), (24, -114), (30, -120), (39, -128)),)),
    117: Knee(34, -116, 22, 20, (((19, -115), (24, -120), (30, -125), (37, -131)),)),
    120: Knee(31, -118, 22, 21, (((19, -120), (23, -124), (29, -129), (38, -135)),)),
    123: Knee(29, -123, 20, 19, (((16, -123), (20, -128), (26, -134), (36, -139)),), 0.85),
    126: Knee(21, -130, 20, 17, (((10, -127), (14, -132), (20, -138), (30, -143)),), 0.6),
}
#: The ink of the folds, and how much of it there is.
INK, THICK = (82, 47, 38), 0.7


def smooth(points: np.ndarray, steps: int = 16) -> np.ndarray:
    """A curve through all the points."""
    ends = np.concatenate([[2 * points[0] - points[1]], points, [2 * points[-1] - points[-2]]])
    t = np.linspace(0, 1, steps, endpoint=False)[:, None]
    parts = [((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3) / 2 for a, b, c, d in zip(ends, ends[1:], ends[2:], ends[3:])]
    return np.concatenate([*parts, points[-1:]])


def even(line: np.ndarray) -> np.ndarray:
    """The line without its wobble: the one bend that lies nearest to it, and below, where the fold is as it was drawn, nearly the line itself."""
    t = np.linspace(0, 1, len(line))
    weight = np.where(t < 0.25, 4.0, 1.0)
    return np.stack([np.polyval(np.polyfit(t, line[:, axis], 3, w=weight), t) for axis in (0, 1)], axis=1)


def blurred_over(hole: np.ndarray, px: int = 2) -> np.ndarray:
    """The hole and the `px` pixels round it."""
    return blurred(hole.astype(np.float64), px) > 1e-6


def blurred(values: np.ndarray, px: int) -> np.ndarray:
    """The mean of the 2 px + 1 pixels each way, twice."""
    for axis in (0, 1, 0, 1):
        sums = np.cumsum(np.pad(values, [(px + 1, px) if i == axis else (0, 0) for i in range(values.ndim)], mode="edge"), axis=axis, dtype=np.float64)
        high, low = (np.take(sums, np.arange(values.shape[axis]) + far, axis=axis) for far in (2 * px + 1, 0))
        values = (high - low) / (2 * px + 1)
    return values


def without_the_blotch(picture: np.ndarray, k: int, ground: tuple[float, float]) -> np.ndarray:
    """Picture k of his getting-up (bytes) without the blotch on his knee."""
    at = KNEE[k]
    height, width = picture.shape[:2]
    x0, y0 = int(ground[0] + at.x), int(ground[1] + at.y)
    gx, gy = np.meshgrid(np.arange(width) - x0, np.arange(height) - y0)
    rim = np.abs(gx / (at.wide + 5)) ** 3 + np.abs(gy / (at.high + 5)) ** 3
    colour = picture[..., :3].astype(np.float64)
    red, green, _ = np.moveaxis(colour, -1, 0)
    edge = blurred(((picture[..., 3] < 250) | (red < 66)).astype(np.float64), 2)               # the leg's outline, and the air beside it
    share = np.clip((1 - rim) / 0.4, 0, 1) * np.clip(1 - edge * 12, 0, 1) * at.gone
    grain = colour - blurred(colour, 4)
    cloth = (picture[..., 3] > 250) & (red > 95) & (red < 160) & (green > 0.6 * red) & (green < 0.78 * red) & (np.abs(grain).max(axis=2) < 8)
    hole, box = share > 0, np.s_[y0 - 60:y0 + 60, x0 - 60:x0 + 60]
    fresh = grown_in(colour[box], hole[box], (cloth & ~hole & (rim < 3.5))[box], 200)
    clean = cloth & ~blurred_over(hole)
    beside = min(((dx, dy) for dx in range(-72, 73, 6) for dy in range(-72, 73, 6)), key=lambda far: (
        int((hole & ~np.roll(clean, (-far[1], -far[0]), (0, 1)))[box].sum()), abs(far[0]) + abs(far[1])))
    there = np.roll(np.where(clean[..., None], grain, 0), (-beside[1], -beside[0]), (0, 1))
    fresh = fresh + np.clip(there[box], -6, 6)
    out = picture.copy()
    part = share[box][..., None]
    out[box][..., :3] = np.clip(np.rint(colour[box] * (1 - part) + fresh * part), 0, 255)
    light = premultiplied(picture)[..., 1] * 255
    lines = sum(stroke((height, width), even(followed(light, smooth(np.add(fold, ground) - 0.5), 1.6)), 1.8, 0.8) for fold in at.folds)
    lines = np.clip(lines, 0, 1) * THICK * (picture[..., 3] / 255)
    out = np.where((lines > 0)[..., None], straight(inked(premultiplied(out), lines, INK)), out)
    out[..., 3] = picture[..., 3]                                                                # his outline is the one that was drawn
    return out
