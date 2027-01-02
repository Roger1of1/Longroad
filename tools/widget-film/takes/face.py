"""The child's head: how it lies in every picture (a turn, a size and a shift of the head of his walk), and the walk's own smile on it where a take or a drawing has none."""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import stage as S

#: The head in the first drawing of the child's walk, px of the canvas: round his hair and his face, a little of the ground with it.
HEAD = [(446, 262), (470, 222), (530, 208), (590, 222), (612, 262), (606, 300), (606, 400), (572, 404), (526, 404), (492, 374), (470, 356), (452, 318)]
#: In it what comes and goes, so it does not count when heads are compared: the eye and the mouth.
COMES = [(534, 316, 574, 358), (544, 364, 584, 392)]
#: The box of his smile there, and its middle: what it turns and shrinks about.
SMILE, MIDDLE = (545, 364, 585, 390), (563.0, 378.0)
#: The chin and the cheek round it, where a mouth of a take's own is looked for (as far as this, in the walk's drawing).
CHEEK = [(545, 371), (560, 367), (587, 364), (589, 384), (580, 391), (556, 392), (545, 385)]


def light(p: np.ndarray) -> np.ndarray:
    """Lightness, he on a middle grey ground."""
    return p[..., :3] @ np.array([0.299, 0.587, 0.114], np.float32) + 0.70 * (1 - p[..., 3])


def filled(points: list, size=(S.H, S.W)) -> np.ndarray:
    m = np.zeros(size, np.uint8)
    cv2.fillPoly(m, [np.array(points, np.int32)], 1)
    return m


@lru_cache(None)
def walking() -> dict:
    """The head of the walk as `lies` needs it, and its smile: how much of each pixel is ink, and the ink's colour."""
    p = S.walk("child", 0)
    w = filled(HEAD).astype(np.float32)
    for x0, y0, x1, y1 in COMES:
        w[y0:y1, x0:x1] = 0
    face = S.GX > 535
    w = w * np.where(face, 1.6, 1.0)
    ys, xs = np.nonzero(w > 0)
    box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    x0, y0, x1, y1 = SMILE
    a = np.maximum(p[..., 3:], 1e-3)
    c = p[..., :3] / a
    g = c @ np.array([0.299, 0.587, 0.114], np.float32)
    skin = float(np.percentile(g[y0:y1, x0:x1], 80))
    ink = float(np.percentile(g[y0:y1, x0:x1], 1))
    m = np.zeros((S.H, S.W), np.float32)
    m[y0:y1, x0:x1] = np.clip((skin - 0.03 - g[y0:y1, x0:x1]) / (skin - 0.03 - ink - 0.02), 0, 1)
    cell = np.zeros_like(m, np.uint8)
    cell[y0:y1, x0:x1] = m[y0:y1, x0:x1] > 0.12
    n, lab, stat, _ = cv2.connectedComponentsWithStats(cell, connectivity=8)
    big = 1 + int(np.argmax(stat[1:, 4]))
    m *= cv2.dilate((lab == big).astype(np.uint8), np.ones((3, 3), np.uint8))
    dark = m > 0.95
    return {"p": p, "w": w, "box": box, "smile": m, "ink": np.median(c[dark], 0), "light": S.blurred(light(p), 1.0)}


def matrix(q: np.ndarray, about: tuple[float, float]) -> np.ndarray:
    """(size times cos, size times sin, shift x, shift y) about a point, as a 2 x 3 matrix."""
    a, b, tx, ty = q
    x, y = about
    return np.array([[a, -b, x - a * x + b * y + tx], [b, a, y - b * x - a * y + ty]], np.float64)


def fit(g: np.ndarray, q: np.ndarray, soft: float, steps: int = 30, ref: dict | None = None) -> tuple[np.ndarray, float]:
    """The similarity `q` mended so that the walk's head (or the one of `ref`) lies best on the picture `g` (lightness); and what is left over."""
    ref = ref or walking()
    x0, y0, x1, y1 = ref["box"]
    f = S.blurred(ref["light"], soft)[y0:y1:2, x0:x1:2]
    w0 = ref["w"][y0:y1:2, x0:x1:2]
    g = S.blurred(g, soft)
    gx, gy = cv2.Sobel(g, cv2.CV_32F, 1, 0, scale=1 / 8), cv2.Sobel(g, cv2.CV_32F, 0, 1, scale=1 / 8)
    X, Y = S.GX[y0:y1:2, x0:x1:2], S.GY[y0:y1:2, x0:x1:2]
    about = ((x0 + x1) / 2, (y0 + y1) / 2)
    X1, Y1 = X - about[0], Y - about[1]
    left = 9.0
    for _ in range(steps):
        m = matrix(q, about)
        xs, ys = (m[0, 0] * X + m[0, 1] * Y + m[0, 2]).astype(np.float32), (m[1, 0] * X + m[1, 1] * Y + m[1, 2]).astype(np.float32)
        v, vx, vy = (cv2.remap(u, xs, ys, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE) for u in (g, gx, gy))
        r = v - f
        r = r - np.average(r, weights=w0)
        s = 1.4826 * np.median(np.abs(r[w0 > 0])) + 0.01
        w = w0 / (1 + (r / (2.0 * s)) ** 2)
        j = np.stack([vx * X1 + vy * Y1, -vx * Y1 + vy * X1, vx, vy, np.ones_like(vx)], -1)
        a = np.einsum("yx,yxi,yxj->ij", w, j, j)
        b = -np.einsum("yx,yxi,yx->i", w, j, r)
        d = np.linalg.solve(a + np.diag([1e-3, 1e-3, 1e-6, 1e-6, 1e-6]) * np.trace(a) * 1e-3, b)
        q = q + d[:4]
        left = float(np.sqrt(np.average(r ** 2, weights=w0)))
        if np.abs(d[2:4]).max() < 0.005 and np.abs(d[:2]).max() < 2e-5:
            break
    return q, left


def first_guess(g: np.ndarray, angles=(-16, -8, 0, 8, 16, 24, 32)) -> np.ndarray:
    """Where the head is, roughly: looked for in the whole picture at a quarter of its size."""
    ref = walking()
    x0, y0, x1, y1 = ref["box"]
    about = ((x0 + x1) / 2, (y0 + y1) / 2)
    small = cv2.resize(S.blurred(g, 2), (S.W // 4, S.H // 4), interpolation=cv2.INTER_AREA)
    best = (-2, None)
    for angle in angles:
        t = np.deg2rad(angle)
        m = matrix(np.array([np.cos(t), np.sin(t), 0, 0]), about)
        f, w = (cv2.warpAffine(u.astype(np.float32), m, (S.W, S.H), flags=cv2.INTER_LINEAR, borderValue=v) for u, v in ((ref["light"], 0.7), (ref["w"], 0)))
        ys, xs = np.nonzero(w > 0.3)
        bx = (xs.min() // 4, ys.min() // 4, xs.max() // 4 + 1, ys.max() // 4 + 1)
        f, w = (cv2.resize(u, (S.W // 4, S.H // 4), interpolation=cv2.INTER_AREA)[bx[1]:bx[3], bx[0]:bx[2]] for u in (S.blurred(f, 2), w))
        score = cv2.matchTemplate(small, f, cv2.TM_CCOEFF_NORMED, mask=w)
        score[~np.isfinite(score)] = -1
        _, top, _, at = cv2.minMaxLoc(score)
        if top > best[0]:
            best = (top, np.array([np.cos(t), np.sin(t), (at[0] - bx[0]) * 4.0, (at[1] - bx[1]) * 4.0]))
    return best[1]


def lies(pictures: list, sigma: float = 1.2, guess: np.ndarray | None = None) -> tuple[list[np.ndarray], list[float]]:
    """For each picture the matrix that lays the walk's head on his, smoothed over time; and how well each fits (rms of lightness)."""
    ref = walking()
    x0, y0, x1, y1 = ref["box"]
    about = ((x0 + x1) / 2, (y0 + y1) / 2)
    rows, left = [], []
    for p in pictures:
        g = light(p)
        found = []
        if rows:                                                                 # from where it was, and where it went to
            tries = [rows[-1], 2 * rows[-1] - rows[-2]] if len(rows) > 1 else [rows[-1]]
        else:
            tries = [first_guess(g) if guess is None else guess]
        while tries:
            q = tries.pop(0)
            for soft in (6.0, 2.5, 1.0):
                q, r = fit(g, q, soft)
            found.append((r, q))
            if rows and r < 1.25 * left[-1]:
                break
            if rows and not tries and len(found) < 3:
                tries = [first_guess(g)]
        r, q = min(found, key=lambda v: v[0])
        rows.append(q)
        left.append(r)
    rows = np.array(rows)
    if sigma > 0 and len(rows) > 2:
        from join import gauss
        rows = gauss(rows, sigma)
    return [matrix(q, about) for q in rows], left


def wiped(p: np.ndarray, m: np.ndarray, much: float = 1.0) -> np.ndarray:
    """The picture without the mouth it has: the skin round it goes over it."""
    cheek = cv2.warpAffine(filled(CHEEK).astype(np.float32), m, (S.W, S.H), flags=cv2.INTER_LINEAR)
    a = np.maximum(p[..., 3:], 1e-3)
    c = p[..., :3] / a
    g = c.max(2)                                                                 # (the red of his cheeks is as light as the skin, by this)
    within = (cheek > 0.5) & (p[..., 3] > 0.97)
    if within.sum() < 50:
        return p
    skin = np.median(g[within])
    ink = (g < skin - 0.06) & within
    # the face's outline is no mouth: what hangs together with the picture's edge stays
    edge = cv2.erode((p[..., 3] > 0.97).astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
    n, lab, stat, _ = cv2.connectedComponentsWithStats((ink & edge).astype(np.uint8), connectivity=8)
    cell = np.zeros(g.shape, np.uint8)
    for k in range(1, n):
        if stat[k, 4] >= 3:
            cell |= (lab == k).astype(np.uint8)
    if not cell.any():
        return p
    cell = cv2.dilate(cell, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
    hole = S.blurred(cell.astype(np.float32), 0.9) * (cv2.erode((p[..., 3] > 0.97).astype(np.uint8), np.ones((3, 3), np.uint8)))
    hole = np.minimum(hole * 1.15, 1) * much
    known = ((cell == 0) & (p[..., 3] > 0.97) & (g > skin - 0.10)).astype(np.float32)
    w = S.blurred(known, 5) + 1e-4
    fill = S.blurred(c * known[..., None], 5) / w[..., None]
    made = p.copy()
    made[..., :3] = (c * (1 - hole[..., None]) + fill * hole[..., None]) * p[..., 3:]
    return made


def smiling(p: np.ndarray, m: np.ndarray, much: float = 1.0, size: float = 1.0, flat: float = 1.0, beside: tuple[float, float] = (0, 0)) -> np.ndarray:
    """The walk's smile on a picture, its head lying as `m`: `much` of its ink, `size` of its length and `flat` of its height, `beside` its place (px of the walk's drawing)."""
    ref = walking()
    x, y = MIDDLE
    own = np.array([[size, 0, x - size * x + beside[0]], [0, flat, y - flat * y + beside[1]], [0, 0, 1]])
    ink = cv2.warpAffine(ref["smile"], (np.vstack([m, [0, 0, 1]]) @ own)[:2], (S.W, S.H), flags=cv2.INTER_CUBIC, borderValue=0)
    ink = (np.clip(ink * 1.22, 0, 1) * much * p[..., 3])[..., None]                  # (what the line loses by being laid anew)
    made = p.copy()
    made[..., :3] = p[..., :3] * (1 - ink) + ref["ink"] * ink * p[..., 3:]
    return made
