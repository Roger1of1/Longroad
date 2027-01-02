"""Joining: two drawings of one pose run into each other, a few pictures between two near poses, a way through a take that eases in and out, and the shoes on their place."""
from __future__ import annotations

import cv2
import numpy as np

import feet
import stage as S


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def meld(a: np.ndarray, b: np.ndarray, w: float, low: float = 0.10, high: float = 0.28) -> np.ndarray:
    """One pose, drawn twice: both moved towards each other along their flow, then mixed, `w` of `b`. Where they still differ after that (an edge the other has not, a
    lid) they are not mixed: there the nearer one stands alone."""
    if w <= 0.01:
        return a
    if w >= 0.99:
        return b
    p, q = S.warp(a, S.flow(a, b), w), S.warp(b, S.flow(b, a), 1 - w)
    apart = np.abs(p - q).max(2)
    apart = cv2.GaussianBlur(cv2.dilate(cv2.GaussianBlur(apart, (0, 0), 1.0), np.ones((5, 5), np.uint8)), (0, 0), 2.0)
    unlike = smooth((apart - low) / (high - low))
    share = w * (1 - unlike) + (1.0 if w >= 0.5 else 0.0) * unlike
    return S.tidy(p * (1 - share[..., None]) + q * share[..., None])


def eased(length: int, gained: float, over: int) -> np.ndarray:
    """A take's times for a clip of `length` pictures and the one after it: one take picture each, but over the first and over the last `over` pictures `gained` more, most at
    the very ends: there the walk goes at the loop's pace, whose steps are longer."""
    n = np.arange(length + 1, dtype=float)
    ease = lambda m: 1 - (1 - np.clip(m / over, 0, 1)) ** 2
    t = n + gained * ease(n) + gained - gained * ease(length - n)
    return np.where(np.abs(t - np.round(t)) < 0.02, np.round(t), t)


def way(ways: np.ndarray) -> np.ndarray:
    """The ground's whole way up to each picture, out of the steps in which a shoe says it (`feet.road`); the others lie between their neighbours."""
    i, ok = np.arange(len(ways)), ~np.isnan(ways)
    return np.concatenate([[0], np.cumsum(np.interp(i, i[ok], ways[ok]))])


def level(pictures: list, age: str, near: float, far: float, sigma: float = 3.5, most: float = 7) -> np.ndarray:
    """How far each picture has to go down (px) for the planted shoe to stand on its line: the near shoe `near` px above his ground point, the far one `far`."""
    n = len(pictures)
    sums, weights = np.zeros(n), np.zeros(n)
    for i in range(n):
        for x0, x1, up in feet.soles(pictures[i], age):
            if x1 - x0 < 50 or up > far + 7:
                continue
            off = min((up - near, up - far), key=abs)
            if abs(off) < most:
                sums[i] += off
                weights[i] += 1
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    top, under = np.convolve(sums, k, "same") if n > len(k) else np.convolve(sums, k)[n:2 * n], np.convolve(weights, k)[n:2 * n]
    return top / np.maximum(under, 1e-6)


def anchor(p: np.ndarray, ref: np.ndarray, rows: int = 64, r: int = 14) -> tuple[float, float, float]:
    """How far the shoes of `p` stand from those of `ref` (px right, px down), and how unlike they are (0: the same picture)."""
    y1 = int(S.ORIGIN[1]) + 8
    y0 = y1 - rows
    look = lambda q: cv2.GaussianBlur(np.dstack([q[..., :3].mean(2) * 1.6 + 0.9 * (1 - q[..., 3]), q[..., 3] * 0.7]).astype(np.float32), (0, 0), 1.0)
    cols = np.nonzero((ref[y0:y1, :, 3] > 0.5).any(0))[0]
    x0, x1 = max(int(cols[0]) - 4, r), min(int(cols[-1]) + 5, S.W - r)
    res = cv2.matchTemplate(look(p[y0 - r:y1 + r, x0 - r:x1 + r]), look(ref[y0:y1, x0:x1]), cv2.TM_SQDIFF) / ((y1 - y0) * (x1 - x0))
    val, _, (mx, my), _ = cv2.minMaxLoc(res)
    sub = lambda l, c, h: 0.5 * (l - h) / (l - 2 * c + h + 1e-9)
    fx = mx + (sub(res[my, mx - 1], res[my, mx], res[my, mx + 1]) if 0 < mx < res.shape[1] - 1 else 0)
    fy = my + (sub(res[my - 1, mx], res[my, mx], res[my + 1, mx]) if 0 < my < res.shape[0] - 1 else 0)
    return float(fx - r), float(fy - r), float(val) * 1e3


def gauss(row: np.ndarray, sigma: float) -> np.ndarray:
    """A row of numbers, smoothed; its ends held."""
    row = np.asarray(row, float)
    n = int(np.ceil(3 * sigma))
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / sigma) ** 2)
    pad = np.pad(row, [(n, n)] + [(0, 0)] * (row.ndim - 1), mode="edge")
    return np.apply_along_axis(lambda q: np.convolve(q, k / k.sum(), "valid"), 0, pad)


class Row:
    """A clip being put together out of runs of takes: every picture a whole body."""

    def __init__(self, age: str):
        self.age, self.pictures, self.source, self.last = age, [], [], None
        self.take, self.time, self.pace, self.shift = None, 0.0, 1.0, (0.0, 0.0)

    def still(self, p: np.ndarray, name: str) -> "Row":
        """He stands (or sits) as this drawing shows him, before the clip's first picture."""
        self.last, self.take, self.named = p, None, name
        return self

    def one(self, take: str, t: float, shift) -> np.ndarray:
        return S.shifted(S.at(take, t), *shift)

    def run(self, take: str, times, meld: int = 0, bridge: int = 0, shift=(0.0, 0.0), lift=None) -> "Row":
        """Pictures of a take at `times`. `bridge`: so many pictures between the last one and the first new one, out of both by their flow (two near poses). `meld`: the
        first so many run out of the last drawing into the take's line (one pose, drawn twice). `shift`: px right and down for the whole take; `lift`: px up, a picture."""
        times = [float(t) for t in times]
        new = [self.one(take, t, (shift[0], shift[1] - (0 if lift is None else lift[i]))) for i, t in enumerate(times)]
        name = lambda t: f"{take} {t:g}"
        if bridge:
            a, was = self.last, self.named
            for i in range(1, bridge + 1):
                w = i / (bridge + 1)
                self.pictures.append(meld_(a, new[0], w))
                self.source.append(f"{was} > {name(times[0])} ({w:.2f})")
        for i, p in enumerate(new):
            label = name(times[i])
            if i < meld:
                w = float(smooth((i + 1) / (meld + 1)))
                old, was = self.last, self.named
                if self.take is not None:                                      # the take before runs on, so far as it has pictures
                    t = min(self.time + self.pace * (i + 1), S.count(self.take) - 1) if self.pace >= 0 else max(self.time + self.pace * (i + 1), 0)
                    old, was = self.one(self.take, t, self.shift), f"{self.take} {t:g}"
                p = meld_(old, p, w)
                label = f"{was} > {label} ({w:.2f})"
            self.pictures.append(p)
            self.source.append(label)
        self.last, self.named = new[-1], name(times[-1])
        self.take, self.time, self.pace, self.shift = take, times[-1], (times[-1] - times[-2] if len(times) > 1 else 1.0), shift
        return self

    def given(self, pictures: list, names: list[str], meld: int = 0) -> "Row":
        """Pictures made elsewhere (a turn of the head); the first `meld` of them run out of the still drawing before them."""
        for i, (p, label) in enumerate(zip(pictures, names)):
            if i < meld:
                w = float(smooth((i + 1) / (meld + 1)))
                p, label = meld_(self.last, p, w), f"{self.named} > {label} ({w:.2f})"
            self.pictures.append(p)
            self.source.append(label)
        self.last, self.named, self.take = pictures[-1], names[-1], None
        return self

    def into(self, p: np.ndarray, name: str, over: int) -> "Row":
        """The last `over` pictures run into this drawing, which follows them."""
        n = len(self.pictures)
        for i in range(over):
            w = float(smooth((i + 1) / (over + 1)))
            self.pictures[n - over + i] = meld_(self.pictures[n - over + i], p, w)
            self.source[n - over + i] += f" > {name} ({w:.2f})"
        return self


meld_ = meld


def span(a: float, b: float, n: int | None = None) -> np.ndarray:
    """The times from picture a to picture b: each one, or n of them, evenly."""
    n = int(round(abs(b - a))) + 1 if n is None else n
    t = np.linspace(a, b, n)
    return np.where(np.abs(t - np.round(t)) < 0.02, np.round(t), t)
