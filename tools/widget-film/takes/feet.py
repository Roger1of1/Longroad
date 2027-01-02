"""Where his shoes stand: how far the planted shoe goes back from one picture to the next (px of the take; the ground has to go with it), and how high its sole is.

Each run of ink at the ground is a shoe, or two where one leg passes the other. A shoe's own picture is looked for in the next picture, a few px about where the flow
takes it; the one that stays on its height and goes back evenly is the planted one."""
from __future__ import annotations

import warnings
from dataclasses import dataclass

import cv2
import numpy as np

import stage as S

#: How many rows above the ground a shoe is looked at, and how far above the lowest sole a planted one may stand (the far foot's road lies farther back: px of the take).
BAND = 44
FARTHER = {"child": 16, "middle": 12, "old": 14}
#: What is narrower is no shoe (px): the older man's cane comes down to the ground too, and goes its own way.
NARROW = {"child": 14, "middle": 14, "old": 40}


@dataclass
class Shoe:
    """A shoe in a step: where it is, the height of its sole above his ground point (px), how far it goes and how well it was found again."""
    x0: int
    x1: int
    up: float
    dx: float
    dy: float
    err: float
    wide: int


def soles(p: np.ndarray, age: str) -> list[tuple[int, int, float]]:
    """The runs of ink near the ground: from, to, and how high the lowest ink of each lies above his ground point."""
    y1 = int(S.ORIGIN[1]) + 6
    y0 = y1 - 60
    inked = (p[y0:y1, :, 3] > 0.5).astype(np.uint8)
    count, lab, stats, _ = cv2.connectedComponentsWithStats(inked, connectivity=8)
    found = []
    for j in range(1, count):
        x, y, w, h, area = stats[j]
        if area < 220 or w < NARROW[age]:
            continue
        cols = np.nonzero((lab == j).any(0))[0]
        rows = np.nonzero((lab == j).any(1))[0]
        low = y0 + rows.max()
        under = p[min(low + 1, S.H - 1), cols[0]:cols[-1] + 1, 3].max()
        found.append((int(cols[0]), int(cols[-1]) + 1, float(S.ORIGIN[1] - (low + 0.5 + under * 0.5))))
    return found


def step(a: np.ndarray, b: np.ndarray, age: str, v: np.ndarray | None = None) -> list[Shoe]:
    """Every shoe of picture `a` and where it is in `b`."""
    v = S.flow(a, b) if v is None else v
    look = lambda p: cv2.GaussianBlur(np.dstack([p[..., :3].mean(2) * 1.6 + 0.9 * (1 - p[..., 3]), p[..., 3] * 0.7]).astype(np.float32), (0, 0), 0.8)
    one, two = look(a), look(b)
    made = []
    for x0, x1, up in soles(a, age):
        low = int(round(S.ORIGIN[1] - up))
        top = low - 30
        # a run may hold both shoes: cut it where the flow changes its mind
        part = a[top:low + 1, x0:x1, 3] > 0.8
        vx = np.where(part, v[top:low + 1, x0:x1, 0], np.nan)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            col = np.nanmedian(vx, axis=0)
        pieces, start = [], 0
        good = np.where(np.isnan(col), np.nanmedian(col) if np.isfinite(np.nanmedian(col)) else 0, col)
        for c in range(8, len(good) - 8):
            if abs(good[c - 6:c].mean() - good[c:c + 6].mean()) > 9 and c - start > 18 and len(good) - c > 18:
                pieces.append((start, c))
                start = c
        pieces.append((start, len(good)))
        for c0, c1 in pieces:
            xa, xb = x0 + c0, x0 + c1
            sel = a[low - 24:low + 1, xa:xb, 3] > 0.8
            if sel.sum() < 80:
                continue
            gx = float(np.median(v[low - 24:low + 1, xa:xb, 0][sel]))
            m = 3
            t = one[max(low - 30, 0):low + 4, xa - m:xb + m]
            best = None
            for sx in {int(round(gx))}:
                r = 14
                ya, yb = low - 30 - 6, low + 4 + 6
                field = two[ya:yb, xa - m + sx - r:xb + m + sx + r]
                if field.shape[1] < t.shape[1] or xa - m + sx - r < 0:
                    continue
                res = cv2.matchTemplate(field, t, cv2.TM_SQDIFF) / t.size
                val, _, (mx, my), _ = cv2.minMaxLoc(res)
                fx, fy = float(mx), float(my)
                if 0 < mx < res.shape[1] - 1:
                    l, c, h = res[my, mx - 1], res[my, mx], res[my, mx + 1]
                    fx += 0.5 * (l - h) / (l - 2 * c + h + 1e-9)
                if 0 < my < res.shape[0] - 1:
                    l, c, h = res[my - 1, mx], res[my, mx], res[my + 1, mx]
                    fy += 0.5 * (l - h) / (l - 2 * c + h + 1e-9)
                if best is None or val < best[0]:
                    best = (val, sx - r + fx, fy - 6)
            if best:
                made.append(Shoe(xa, xb, up, best[1], best[2], float(best[0]) * 1e3, xb - xa))
    return made


def planted(shoes: list[Shoe], age: str, guess: float | None) -> Shoe | None:
    """The shoe the ground goes with: on its height, going back, and as near to the last step's way as can be."""
    fit = []
    for s in shoes:
        if s.up > FARTHER[age] + 6 or abs(s.dy) > 2.5 or s.err > 12:
            continue
        cost = abs(s.dy) * 1.5 + s.err * 0.5 + 0.25 * max(s.up - FARTHER[age], 0) + (0 if guess is None else 0.25 * abs(s.dx - guess))
        fit.append((cost, s))
    return min(fit, key=lambda one: one[0])[1] if fit else None


def road(pictures, age: str, flows=None, backwards: bool = True) -> tuple[np.ndarray, list]:
    """For each step between two pictures how far the planted shoe goes back (px, above nought), nan where none says; and all the shoes."""
    found, ways, guess = [], [], None
    for i in range(len(pictures) - 1):
        shoes = step(pictures[i], pictures[i + 1], age, None if flows is None else flows[i])
        found.append(shoes)
        s = planted([q for q in shoes if not backwards or q.dx < 3], age, guess)
        if s is None:
            ways.append(np.nan)
            continue
        ways.append(-s.dx)
        guess = s.dx if guess is None else 0.6 * guess + 0.4 * s.dx
    return np.array(ways), found
