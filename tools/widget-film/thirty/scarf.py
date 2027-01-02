"""The two ends of the grown-up's scarf, led apart from him where a take of his joins the walk (cut.py).

When he sets off they hang beside his back as at the rest, and half hidden by his arm; in the walk they fly behind him. No search from pixel to pixel finds the way from the one to the
other, because what the arm hides is not in the picture. So the ends are taken out of the walk's picture that follows the clip, where both are whole, and laid behind him. How they lie is
six numbers (`Pose`): where the tip of each is, seen from the knot, and how far each is bent. They are looked for in the take's pictures and in the walk's (`found`), and the clip goes from
the ones to the others, as cloth follows somebody who sets off.
"""
from __future__ import annotations

from dataclasses import dataclass
from functools import lru_cache

import cv2
import numpy as np

import raws

#: The knot, from his ground point (figure units, right and up), and how far the ends reach from it.
KNOT, LONG = (-45, 1185), 360
#: The tips in the walk's picture the ends are taken from, from the knot (figure units, right and down), first the outer end, then the inner one.
TIPS = ((-150, 226), (-135, 298))
#: The ink of his outlines.
LINE = (0.33, 0.2, 0.1)


@dataclass(frozen=True)
class Pose:
    """Where the tips are, from the knot (px of the take; complex: right and down), and the turn in the middle of each end (radians)."""
    outer: complex
    inner: complex
    bent: tuple[float, float] = (0.0, 0.0)

    def towards(self, other: "Pose", much: float) -> "Pose":
        a, b = 1 - much, much
        return Pose(a * self.outer + b * other.outer, a * self.inner + b * other.inner, tuple(a * p + b * q for p, q in zip(self.bent, other.bent)))

    def numbers(self, px: float) -> list[float]:
        return [round(v, 2) for v in (self.outer.real / px, self.outer.imag / px, self.inner.real / px, self.inner.imag / px, *self.bent)]


def _knot(take: raws.Take) -> tuple[float, float]:
    return take.origin[0] + KNOT[0] * take.px, take.origin[1] - KNOT[1] * take.px


def _back(picture: np.ndarray, take: raws.Take) -> tuple[range, np.ndarray]:
    """The rows the ends may lie in, and in each where his coat begins (its first yellow pixel)."""
    (kx, ky), px = _knot(take), take.px
    rows = range(int(ky + 6 * px), int(ky + LONG * px))
    colour = np.where(picture[..., 3:] > 0.5, picture[..., :3] / np.maximum(picture[..., 3:], 1e-3), 0)
    yellow = (colour[..., 0] > 0.6) & (colour[..., 1] > 0.42) & (colour[..., 1] > colour[..., 2] + 0.12)
    first = []
    for y in rows:
        run = np.convolve(yellow[y].astype(int), np.ones(5, int), "valid")
        at = np.nonzero(run == 5)[0]
        first.append(at[0] if len(at) else picture.shape[1])
    line = np.array(first, np.float32)
    wide = 9
    return rows, np.array([np.median(line[max(k - wide, 0):k + wide + 1]) for k in range(len(line))])


def _red(picture: np.ndarray) -> np.ndarray:
    return picture[..., 0] - 1.9 * np.maximum(picture[..., 1], picture[..., 2])


def bare(picture: np.ndarray, take: raws.Take) -> np.ndarray:
    """Him without the two ends: what lies behind his back's line is taken away. Where an end was beside it the line is drawn anew, for it is half the scarf's."""
    rows, back = _back(picture, take)
    made = picture.copy()
    x = np.arange(picture.shape[1], dtype=np.float32)
    red = _red(picture)
    (_, ky), px = _knot(take), take.px
    bell = np.exp(-(np.arange(-8, 9) / 4.0) ** 2)
    line = np.convolve(np.pad(back, 8, "edge"), bell / bell.sum(), "valid")
    beside = np.array([float(red[y, max(int(at) - 9, 0):int(at) - 2].max() > 0.08) for y, at in zip(rows, back)])
    beside = np.convolve(np.pad(beside, 8, "edge"), bell / bell.sum(), "valid")
    for y, at, even, scarf in zip(rows, back, line, beside):
        keep = np.clip(x - (at - 4.5), 0, 1)
        own = made[y] * keep[:, None]
        if scarf > 0.02:                                                    # the coat's own colour up to the line, and the line
            inside = np.clip(x - (even - 2.0), 0, 1)
            fill = own[min(int(even) + 3, len(x) - 1)]
            near = (x < even + 3)[:, None]
            drawn = np.where(near, fill, own) * inside[:, None]
            ink = np.clip(x - (even - 2.5), 0, 1) * np.clip(even - x + 0.3, 0, 1)
            drawn = drawn * (1 - ink[:, None]) + ink[:, None] * np.array([*LINE, 1.0], np.float32)
            own = own * (1 - scarf) + drawn * scarf
        high = np.clip(1 - (y - ky - 6 * px) / 6, 0, 1)
        made[y] = high * made[y] + (1 - high) * own
    return made


@lru_cache(4)
def _ends(key: tuple, take: raws.Take) -> np.ndarray:
    import cut
    return ends_of(cut.loop_picture(*key), take)


def ends_of(picture: np.ndarray, take: raws.Take) -> np.ndarray:
    """The ends out of a picture, and a piece further under his coat than one sees."""
    rows, back = _back(picture, take)
    made = np.zeros_like(picture)
    under = int(34 * take.px)
    for y, at in zip(rows, back):
        edge = int(at) - 4
        row = picture[y].copy()
        row[edge:] = 0
        firm = row[max(edge - 5, 0):edge]
        if firm[-3:, 3].min() > 0.95 and _red(firm[None])[0, :3].max() > 0.05:
            row[edge - 2:edge + under] = np.median(firm[:4], axis=0)
        made[y] = row
    return made


def _laid(ends: np.ndarray, pose: Pose, own: Pose, knot: tuple[float, float], x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """The ends in another pose, at the places x, y. About the knot each is turned and drawn out as a whole; between the two it goes over from the one's way to the other's."""
    w = (x - knot[0]) + 1j * (y - knot[1])
    far, turn = np.abs(w), np.angle(w)
    first, second = np.angle(pose.outer), np.angle(pose.inner)
    over = np.clip((turn - second) / (first - second), 0, 1)
    way = 0
    for share, tip, home, bent in ((over, pose.outer, own.outer, pose.bent[0]), (1 - over, pose.inner, own.inner, pose.bent[1])):
        r = np.clip(far / abs(tip), 0, 1)
        way = way + share * (home / tip) * np.exp(-1j * bent * 4 * r * (1 - r))
    s = w * way
    made = cv2.remap(ends, np.float32(knot[0] + s.real), np.float32(knot[1] + s.imag), cv2.INTER_CUBIC, borderValue=0)
    made = np.clip(made, 0, 1)
    made[..., :3] = np.minimum(made[..., :3], made[..., 3:])
    return made


def own(take: raws.Take) -> Pose:
    return Pose(complex(*TIPS[0]) * take.px, complex(*TIPS[1]) * take.px)


def laid(bared: np.ndarray, pose: Pose, key: tuple, take: raws.Take) -> np.ndarray:
    """The ends behind him."""
    ends, knot = _ends(key, take), _knot(take)
    x, y = raws.grid(*bared.shape[:2])
    behind = _laid(ends, pose, own(take), knot, x, y)
    return behind * (1 - bared[..., 3:]) + bared


def found(picture: np.ndarray, key: tuple, take: raws.Take, first: Pose | None = None) -> tuple[Pose, float]:
    """How the ends lie in a picture: laid behind him they are to look as they do there. And how far off that is (levels of 255 where either is)."""
    ends, knot, px = _ends(key, take), _knot(take), take.px
    bared = bare(picture, take)
    high, wide = picture.shape[:2]
    ys = np.arange(max(int(knot[1] - 10), 0), min(int(knot[1] + LONG * px), high), 2)
    xs = np.arange(max(int(knot[0] - 260 * px), 0), min(int(knot[0] + 60 * px), wide), 2)
    x, y = (v.astype(np.float32) for v in np.meshgrid(xs, ys))
    want, over, home = picture[np.ix_(ys, xs)], bared[np.ix_(ys, xs)], own(take)
    want = cv2.GaussianBlur(want, (0, 0), 1.0)
    covers = 1 - over[..., 3:]

    def off(v: np.ndarray) -> float:
        now = _laid(ends, Pose(complex(v[0], v[1]), complex(v[2], v[3]), (v[4], v[5])), home, knot, x, y) * covers + over
        return float(np.abs(cv2.GaussianBlur(now, (0, 0), 1.0) - want).sum())

    def sought(at: np.ndarray, step: np.ndarray) -> tuple[np.ndarray, float]:
        least = off(at)
        while step[0] > 0.2:
            better = False
            for k in range(6):
                for side in (-1, 1):
                    other = at.copy()
                    other[k] += side * step[k]
                    if (now := off(other)) < least:
                        at, least, better = other, now, True
            if not better:
                step = step / 2
        return at, least

    start = first or home
    at = np.array([start.outer.real, start.outer.imag, start.inner.real, start.inner.imag, *start.bent])
    at, least = sought(at, np.array([8, 8, 8, 8, 0.1, 0.1]) if first is None else np.array([3, 3, 3, 3, 0.04, 0.04]))
    seen = (want[..., 3] > 0.3) & (over[..., 3] < 0.5)
    return Pose(complex(at[0], at[1]), complex(at[2], at[3]), (float(at[4]), float(at[5]))), least / 4 / max(int(seen.sum()), 1) * 255
