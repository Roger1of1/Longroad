"""The older man's face, mended in two of his takes: in the bow the far glass of his spectacles stands beyond his nose, whole, half or not at all from picture to picture, and it goes;
in the back stretch he opens his mouth wide, which looks like pain, and he keeps his small smile instead."""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import cane
import face
import stage as S

BOW = "old-bow-1"
#: Read in the bow's picture 24: his hair, ear, cheek, brow and near glass, by which his head is found in the others; what of the far glass lies before his face, and what beyond it.
HEAD = [(545, 330), (548, 290), (565, 255), (600, 234), (640, 236), (680, 262), (702, 300), (696, 335), (670, 352), (648, 356), (640, 362), (612, 366), (590, 350), (562, 345)]
BEFORE = [(642.8, 358.2), (647, 358.6), (653, 358.2), (660, 359.0), (664, 359.2), (656.9, 365.8), (649.7, 371.7), (642.6, 377.2), (641.4, 374), (641.0, 369), (640.8, 363.5)]
BEYOND = [(667, 362.6), (659.2, 368.6), (652, 374.5), (645, 380.2), (643.6, 385), (642.6, 389), (640, 395), (650, 404), (682, 398), (692, 374), (676, 366)]
#: The line of his forehead down to the nose, which the far glass had cut through.
BROW = [(672.0, 356.6), (665.2, 360.6), (658.1, 366.8), (650.9, 372.7), (643.9, 378.4), (641.6, 381.6)]
LINE = np.array([0.36, 0.31, 0.26], np.float32)
#: The pictures in which it is taken out.
GLASS = range(14, 39)


def reference(p: np.ndarray, points: list) -> dict:
    """A head to be looked for in other pictures (`face.fit`)."""
    w = face.filled([tuple(int(round(v)) for v in q) for q in points]).astype(np.float32)
    ys, xs = np.nonzero(w)
    return {"p": p, "w": w, "box": (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1), "light": S.blurred(face.light(p), 1.0)}


def about(ref: dict) -> tuple[float, float]:
    x0, y0, x1, y1 = ref["box"]
    return (x0 + x1) / 2, (y0 + y1) / 2


@lru_cache(None)
def bowing() -> dict[int, np.ndarray]:
    """How his head of picture 24 lies in the others: a matrix each, from one to the next."""
    ref, made = reference(S.plain(BOW, 24), HEAD), {}
    for ks in (range(24, GLASS[-1] + 1), range(23, GLASS[0] - 1, -1)):
        q = np.array([1.0, 0.0, 0.0, 0.0])
        for k in ks:
            g = face.light(S.plain(BOW, k))
            for soft in (6.0, 2.5, 1.0):
                q, left = face.fit(g, q, soft, ref=ref)
            made[k] = (face.matrix(q, about(ref)), left)
    print("the bow's head, left over:", {k: round(made[k][1], 3) for k in sorted(made)}, flush=True)
    return {k: m for k, (m, _) in made.items()}


def area(points: list, m: np.ndarray, soft: float) -> np.ndarray:
    """A polygon of picture 24 as it lies in another picture: a soft mask."""
    q = (np.array(points, float) @ m[:, :2].T + m[:, 2]) * 16
    made = np.zeros((S.H, S.W), np.uint8)
    cv2.fillPoly(made, [np.round(q).astype(np.int32)], 255, lineType=cv2.LINE_AA, shift=4)
    return S.blurred(made.astype(np.float32) / 255, soft)


def drawn(p: np.ndarray, points: list, m: np.ndarray, wide: float = 2.7, tone: np.ndarray = LINE) -> np.ndarray:
    """A line through points of picture 24, as they lie in another picture."""
    q = np.array(points, float) @ m[:, :2].T + m[:, 2]
    made = np.zeros((S.H * 2, S.W * 2), np.uint8)
    cv2.polylines(made, [np.round(q * 32).astype(np.int32)], False, 255, int(round(wide * 2)), lineType=cv2.LINE_AA, shift=4)
    ink = S.blurred(cv2.resize(made, (S.W, S.H), interpolation=cv2.INTER_AREA).astype(np.float32) / 255, 0.55)[..., None]
    return S.tidy(np.dstack([p[..., :3] * (1 - ink) + tone * ink, np.maximum(p[..., 3:], ink)]))


def skinned(p: np.ndarray, hole: np.ndarray, reach: float = 6.0) -> np.ndarray:
    """The picture with the skin round it laid over the hole (a soft mask)."""
    a = np.maximum(p[..., 3:], 1e-3)
    c = p[..., :3] / a
    g = c.max(2)
    near = cv2.dilate((hole > 0.02).astype(np.uint8), np.ones((25, 25), np.uint8)) > 0
    skin = np.percentile(g[near & (p[..., 3] > 0.97)], 70)
    known = ((hole < 0.02) & near & (p[..., 3] > 0.97) & (g > skin - 0.06) & (c[..., 2] > 0.62)).astype(np.float32)
    w = S.blurred(known, reach) + 1e-4
    fill = S.blurred(c * known[..., None], reach) / w[..., None]
    h = hole[..., None]
    return S.tidy(np.dstack([p[..., :3] * (1 - h) + fill * h * p[..., 3:], p[..., 3]]))


def one_glass(p: np.ndarray, k: int) -> np.ndarray:
    """The bow's picture `k` without the far glass."""
    if k not in GLASS:
        return p
    m = bowing()[k]
    p = skinned(p, area(BEFORE, m, 0.6))
    return drawn(S.tidy(p * (1 - area(BEYOND, m, 0.6))[..., None]), BROW if 15 <= k < 38 else BROW[1:], m)       # (at the ends he is turned a little further)


S.MENDED[BOW] = one_glass


# ---- the back stretch

BACK = "old-back-stretch-1"
#: Read in its picture 65, where his mouth is shut and his head lies far back: the head without its jaw, by which it is found in the others; and the lower face, from under the nose down to
#: the throat, which comes from this picture while the take opens his mouth.
SHUT = 65
NAPE = [(362, 212), (352, 180), (356, 150), (375, 118), (410, 100), (440, 98), (452, 130), (462, 170), (476, 186), (474, 204), (458, 222), (430, 238), (404, 232), (390, 246), (372, 240)]
JAW = [(466, 213.5), (458, 224), (450, 233), (446.5, 243), (445, 255), (441, 263), (441, 268), (447, 270.5), (452, 274.5), (455, 278), (475, 278), (500, 270),
       (500, 213.5)]
CHIN = range(29, 67)
#: His mouth: where the take's line goes away, and the one drawn in its place, as it is when he only smiles a little and when the stretch does him good (Bezier curves from the line of the cheek).
MOUTH = [(460.6, 231.5), (474.6, 230.5), (474.6, 244), (460.6, 246)]
SMILES = ([(458.6, 236.4), (463.0, 240.6), (469.4, 239.6), (475.6, 235.4)], [(458.3, 235.0), (462.6, 242.2), (470.6, 243.0), (476.4, 235.0)])


@lru_cache(None)
def leaning() -> dict[int, np.ndarray]:
    """How his head of picture 65 lies in the others."""
    ref, made = reference(S.plain(BACK, SHUT), NAPE), {}
    for ks in (range(SHUT, CHIN[0] - 1, -1), range(SHUT, CHIN[-1] + 1)):
        q = np.array([1.0, 0.0, 0.0, 0.0])
        for k in ks:
            g = face.light(S.plain(BACK, k))
            for soft in (6.0, 2.5, 1.0):
                q, left = face.fit(g, q, soft, ref=ref)
            made[k] = (face.matrix(q, about(ref)), left)
    print("the back stretch's head, left over:", {k: round(made[k][1], 3) for k in sorted(made)}, flush=True)
    return {k: m for k, (m, _) in made.items()}


@lru_cache(None)
def shut() -> np.ndarray:
    """Picture 65 without the line of its mouth."""
    p = S.plain(BACK, SHUT)
    c = p[..., :3] / np.maximum(p[..., 3:], 1e-3)
    hole = area(MOUTH, np.array([[1.0, 0, 0], [0, 1.0, 0]]), 0.6)
    lined = (c.max(2) < np.percentile(c.max(2)[hole > 0.5], 75) - 0.05) & (hole > 0.4)
    ink = S.blurred(cv2.dilate(lined.astype(np.uint8), np.ones((5, 5), np.uint8)).astype(np.float32), 0.8)
    p = skinned(p, np.clip(ink * 1.2, 0, 1))
    p[279:, 446:] = 0                                                            # (the collar's line)
    return p


def profile(p: np.ndarray, y: float) -> float:
    """How far to the right his face goes at the height `y`."""
    row = cv2.getRectSubPix(p.astype(np.float32)[..., 3], (60, 3), (485.0, y)).mean(0)          # (from x 455.5 to 514.5)
    gone = np.nonzero(row < 0.5)[0]
    return 455.5 + float(gone[0]) - float((0.5 - row[gone[0]]) / max(row[gone[0] - 1] - row[gone[0]], 1e-3)) if len(gone) and gone[0] else 476.0


def throat(p: np.ndarray, x: float) -> float:
    """How low his chin's line lies at `x` (seen in the frame of picture 65): the middle of its dark line."""
    column = cv2.getRectSubPix(p.astype(np.float32)[..., 3], (5, 40), (x, 272.0)).mean(1)       # (what is there, from y 252.5 to 291.5)
    gone = np.nonzero(column < 0.5)[0]
    return 252.5 + float(gone[0]) if len(gone) else 277.0


def smiled(p: np.ndarray, k: int) -> np.ndarray:
    """The back stretch's picture `k` with his mouth shut, and smiling."""
    if k not in CHIN:
        return p
    m = leaning()[k]
    here = cv2.warpAffine(p, m, (S.W, S.H), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP, borderValue=0).clip(0, 1)      # this picture in the frame of the other
    part = shut()
    # his chin's line runs into the throat's of this picture, and his lip's into the nose's
    lip = float(np.clip(profile(here, 214.5) - profile(part, 214.5), -5, 5))
    gap = float(np.clip(throat(here, 450.5) - throat(part, 450.5), -5, 5))
    ys, xs = np.mgrid[0:S.H, 0:S.W].astype(np.float32)
    near = np.clip(1 - (xs - 449.0) / 22.0, 0, 1) * np.clip((ys - 255.0) / 14.0, 0, 1)
    near = near * near * (3 - 2 * near)
    high = np.clip((234.0 - ys) / 18.0, 0, 1)
    high = high * high * (3 - 2 * high)
    part = cv2.remap(part, xs - lip * high, ys - gap * near, cv2.INTER_CUBIC, borderValue=0).clip(0, 1)
    # the skin has this picture's colour
    still = np.array([[1.0, 0, 0], [0, 1.0, 0]])
    r = area(JAW, still, 1.6)
    ring = (r > 0.15) & (r < 0.85) & (np.minimum(here[..., 3], part[..., 3]) > 0.98) & (xs < 470) & (ys > 218) & (ys < 268)
    tone = np.median(here[ring], 0)[:3] / np.maximum(np.median(part[ring], 0)[:3], 1e-3)
    part = np.dstack([part[..., :3] * np.clip(tone, 0.9, 1.1), part[..., 3]])
    good = float(np.clip(min((k - 28) / 6, (67 - k) / 6), 0, 1))
    good = good * good * (3 - 2 * good)
    a, b, c, d = (np.array(u) * (1 - good) + np.array(v) * good for u, v in zip(*SMILES))
    u = np.linspace(0, 1, 15)[:, None]
    part = drawn(S.tidy(part), a * (1 - u) ** 3 + 3 * b * u * (1 - u) ** 2 + 3 * c * u ** 2 * (1 - u) + d * u ** 3, still, 1.5 + 0.3 * good, np.array([0.27, 0.20, 0.17], np.float32))
    r = cv2.warpAffine(r, m, (S.W, S.H), flags=cv2.INTER_LINEAR, borderValue=0)[..., None]
    part = cv2.warpAffine(part.astype(np.float32), m, (S.W, S.H), flags=cv2.INTER_CUBIC, borderValue=0).clip(0, 1)
    return S.tidy(p * (1 - r) + part * r)


S.MENDED[BACK] = lambda p, k: smiled(cane.one_hand(p, k), k)
