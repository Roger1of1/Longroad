"""The older man's cane as a thing of its own. Where it goes past his shoe and his trouser leg, no flow can lead a picture to the next one or to the walk's: the thin shaft is
torn. So its shaft is found in the picture (the longest straight line of its colour), taken away, the leg closes over the place, the picture without it is led or put between two as any
other, and the shaft is laid on again where it belongs: a stiff stick from under his hand to the ground.

Everything is in a take's own pixels (raws.py); heights count in figure units over the ground.
"""
from __future__ import annotations

from dataclasses import dataclass
from functools import lru_cache

import cv2
import numpy as np

import raws

#: The part of the shaft that is taken and laid: from under the bend, where his hand holds it, to its tip; and how long the dark tip is.
TOP, TIP, TIP_LONG = -505.0, -28.0, 50.0


@dataclass(frozen=True)
class Shaft:
    """A straight shaft: where its middle is at the heights TOP and TIP (px), the row its brown ends in, over the dark tip, and half its width."""
    top: float
    tip: float
    end: float
    half: float

    def towards(self, other: "Shaft", much: float) -> "Shaft":
        return Shaft(*(a + much * (b - a) for a, b in ((self.top, other.top), (self.tip, other.tip), (self.end, other.end))), self.half)


def rows(take: raws.Take) -> tuple[float, float]:
    return take.origin[1] + TOP * take.px, take.origin[1] + TIP * take.px


def found(picture: np.ndarray, take: raws.Take) -> Shaft:
    """The shaft in a picture: runs of its light brown in the rows under his hand, and the straight line most of them lie on."""
    r, g, b, a = (raws.straight(picture)[..., c].astype(int) for c in range(4))
    brown = (a > 60) & (r - b > 62) & (r > 95) & (g - b > 22)
    y0, y1 = rows(take)
    at, mids, wide = [], [], []
    for y in range(int(y0), int(y1 - 40 * take.px)):
        xs = np.nonzero(brown[y])[0]
        for run in np.split(xs, np.nonzero(np.diff(xs) > 2)[0] + 1) if len(xs) else ():
            if 10 * take.px <= len(run) <= 34 * take.px:
                at.append(y), mids.append((run[0] + run[-1]) / 2), wide.append(len(run))
    at, mids, wide = np.array(at, float), np.array(mids), np.array(wide)
    best, chance = None, np.random.default_rng(1)
    for _ in range(400):
        i, j = chance.choice(len(at), 2, replace=False)
        if abs(at[i] - at[j]) < 80:
            continue
        lean = (mids[i] - mids[j]) / (at[i] - at[j])
        on = np.abs(mids - mids[i] - lean * (at - at[i])) < 1.5
        if abs(lean) < 0.35 and (best is None or on.sum() > best.sum()):
            best = on
    lean, mid = np.polyfit(at[best], mids[best], 1)
    half = float(np.median(wide[best])) / 2
    light = float(np.median([r[int(y), int(mid + lean * y)] for y in at[best]]))
    end = y1                                                                 # a dark line parts the brown from the tip
    for y in range(int(y0 + 0.6 * (y1 - y0)), len(brown)):
        x = mid + lean * y
        if r[y, int(x - half * 0.5):int(x + half * 0.5) + 2].mean() < 0.66 * light:
            end = y
            break
    return Shaft(float(mid + lean * y0), float(mid + lean * y1), float(end), half)


def _inside(row: np.ndarray) -> np.ndarray:
    """What lies beside the shaft there: the colour of those of a few pixels that are full, nothing if most are not."""
    full = row[:, 3] > 0.97
    return row[full].mean(0) if full.sum() > len(row) // 2 else np.zeros(4, np.float32)


def bare(picture: np.ndarray, shaft: Shaft, take: raws.Take, room: float = 6.0, under: float | None = None) -> np.ndarray:
    """The picture without the shaft. In a row where there is leg on both sides, it closes; where there is air on both, it is air; where the leg's edge is hidden, the edge goes straight on
    from the rows above and below. `under`: only what is lower than this (figure units over the ground)."""
    y0, y1 = rows(take)
    begin = y0 if under is None else take.origin[1] - under * take.px
    lean, wide = (shaft.tip - shaft.top) / (y1 - y0), shaft.half + room
    made = picture.copy()
    edges: dict[int, tuple[bool, float]] = {}
    hidden: list[tuple[int, int, int, bool]] = []
    for y in range(int(np.ceil(begin)), min(int(shaft.end + (TIP_LONG + 8) * take.px), picture.shape[0])):
        mid = shaft.top + lean * (y - y0)
        l, r = int(np.floor(mid - wide)), int(np.ceil(mid + wide))
        left, right = _inside(picture[y, l - 7:l + 1]), _inside(picture[y, r:r + 8])
        if (left[3] > 0.5) == (right[3] > 0.5):
            t = (np.arange(l + 1, r) - l) / (r - l)
            made[y, l + 1:r] = left + (right - left) * t[:, None] if left[3] > 0.5 else 0
            row = picture[y, :, 3] > 0.5
            if left[3] > 0.5:                                               # the leg goes on beyond the shaft: there is its front edge
                beyond = np.nonzero(~row[r:r + 90])[0]
                if len(beyond):
                    edges[y] = (True, float(r + beyond[0]))
            else:                                                           # the leg ends before it
                before = np.nonzero(row[l - 90:l])[0]
                if len(before):
                    edges[y] = (True, float(l - 90 + before[-1] + 1))
        else:
            hidden.append((y, l, r, left[3] > 0.5))
    for y, l, r, leg_left in hidden:
        known = sorted((k for k, (front, _) in edges.items() if abs(k - y) < 160), key=lambda k: abs(k - y))
        above, below = next((k for k in known if k < y), None), next((k for k in known if k > y), None)
        if leg_left and above is not None and below is not None:
            at = edges[above][1] + (edges[below][1] - edges[above][1]) * (y - above) / (below - above)
        elif leg_left and (above or below) is not None:
            at = edges[above if above is not None else below][1]
        else:
            at = (l + r) / 2
        at = int(np.clip(round(at), l + 1, r - 1))
        inside = _inside(picture[y, l - 7:l + 1] if leg_left else picture[y, r:r + 8])
        made[y, l + 1:r] = 0
        if leg_left:
            made[y, l + 1:at] = inside
            made[y, max(at - 2, l + 1):at] *= (0.55, 0.55, 0.55, 1)          # his outline
        else:
            made[y, at:r] = inside
            made[y, at:min(at + 2, r)] *= (0.55, 0.55, 0.55, 1)
    return made


@dataclass(frozen=True)
class Look:
    """The shaft itself, upright, as it is in a picture where it stands free: its rows one px apart, down to the end of its tip, and the row its brown ends in."""
    picture: np.ndarray
    half: float
    end: float

    @classmethod
    def of(cls, picture: np.ndarray, shaft: Shaft, take: raws.Take, room: float = 3.0) -> "Look":
        y0, y1 = rows(take)
        lean = (shaft.tip - shaft.top) / (y1 - y0)
        long = int((shaft.end - y0 + TIP_LONG * take.px) * np.hypot(1, lean))
        wide = int(np.ceil(shaft.half + room))
        along, across = np.meshgrid(np.arange(long, dtype=np.float32), np.arange(-wide, wide + 1, dtype=np.float32), indexing="ij")
        unit = np.hypot(1, lean)
        x = shaft.top + (along * lean + across) / unit
        y = y0 + (along - across * lean) / unit
        return cls(np.clip(cv2.remap(picture, np.float32(x), np.float32(y), cv2.INTER_CUBIC, borderValue=0), 0, 1), float(wide), (shaft.end - y0) * float(unit))

    def towards(self, other: "Look", much: float) -> "Look":
        """Both lie on each other, so the one may fade into the other."""
        if much <= 0:
            return self
        high, wide = self.picture.shape[:2]
        down = other.end - self.end
        x, y = raws.grid(high, wide)
        theirs = cv2.remap(other.picture, x + other.half - self.half, np.maximum(y + np.float32(down), 0), cv2.INTER_LINEAR, borderValue=0)
        return Look(self.picture + much * (theirs - self.picture), self.half, self.end)


def laid(picture: np.ndarray, shaft: Shaft, look: Look, take: raws.Take) -> np.ndarray:
    """The picture with the shaft on it."""
    y0, y1 = rows(take)
    lean = (shaft.tip - shaft.top) / (y1 - y0)
    x, y = raws.grid(*picture.shape[:2])
    unit = np.hypot(1, lean)
    along = ((y - y0) + (x - shaft.top) * lean) / unit
    across = ((x - shaft.top) - (y - y0) * lean) / unit
    down = along + look.end - (shaft.end - y0) * unit
    under = along > -1.5                                                     # from under the bend on; where the shaft lies lower than in `look`, it is that much longer there
    over = cv2.remap(look.picture, np.float32(across + look.half), np.float32(np.where(under, np.maximum(down, 0), -9)), cv2.INTER_LINEAR, borderValue=0)
    return over + picture * (1 - over[..., 3:])


def bend(picture: np.ndarray, shaft: Shaft, take: raws.Take) -> float | None:
    """Where the bend of his cane ends in a picture without the shaft: there the shaft has to begin. None if it is not seen."""
    y = int(np.ceil(rows(take)[0])) - 2
    r, g, b, a = (raws.straight(picture[y - 2:y + 1])[..., c].astype(int) for c in range(4))
    brown = ((a > 60) & (r - b > 50) & (r > 95)).all(0)
    xs = np.nonzero(brown)[0]
    runs = [run for run in (np.split(xs, np.nonzero(np.diff(xs) > 2)[0] + 1) if len(xs) else ()) if 8 * take.px <= len(run) <= 34 * take.px]
    near = min(runs, key=lambda run: abs((run[0] + run[-1]) / 2 - shaft.top), default=None)
    return None if near is None or abs((near[0] + near[-1]) / 2 - shaft.top) > 14 else float((near[0] + near[-1]) / 2)


@lru_cache(64)
def of_take(name: str, k: int) -> Shaft:
    return found(raws.take(name).frame(k), raws.take(name))
