"""Things the takes invent or leave dirty, mended in place: the shirt and the tie in the opening of the grown-up's coat (nobody drew them), and the lilac and grey a take leaves in a hand that
moves fast."""
from __future__ import annotations

import cv2
import numpy as np

import colour
import heads
import stage as S

#: The coat's shade inside its opening: under the scarf, and farther down.
SHADE = np.array([[0.60, 0.38, 0.13], [0.74, 0.49, 0.17]], np.float32)
#: The line of a hand and its skin.
LINE, SKIN = np.array([0.50, 0.28, 0.18], np.float32), np.array([0.99, 0.92, 0.80], np.float32)


def straight(p: np.ndarray) -> np.ndarray:
    return np.where(p[..., 3:] > 0.02, p[..., :3] / np.maximum(p[..., 3:], 0.02), 0).clip(0, 1)


def no_tie(p: np.ndarray) -> np.ndarray:
    """Without shirt and tie: the opening under the scarf, which holds all that is blue or grey there, becomes the shade between the coat's two halves."""
    c = straight(p)
    _, _, (x, y), scarf = heads.parts(p)
    zone = (np.abs(S.GX - x) < 105) & (S.GY > y) & (S.GY < y + 160) & (p[..., 3] > 0.9) & (scarf == 0)
    hand = (c[..., 0] > 0.88) & (c[..., 1] > 0.74) & (c[..., 2] > 0.55) & (c[..., 2] < 0.9 * c[..., 0])
    cold = (zone & (c[..., 2] > 0.84 * c[..., 0]) & ~hand).astype(np.uint8)
    cold = cv2.morphologyEx(cv2.morphologyEx(cold, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
    count, lab, stats, mid = cv2.connectedComponentsWithStats(cold, connectivity=8)
    good = [j for j in range(1, count) if stats[j, 4] > 40]
    if not good:
        return p
    first = max(good, key=lambda j: stats[j, 4])
    good = [j for j in good if np.hypot(mid[j][0] - mid[first][0], mid[j][1] - mid[first][1]) < 60]
    points = np.argwhere(np.isin(lab, good))[:, ::-1].astype(np.int32)
    whole = np.zeros_like(cold)
    cv2.fillConvexPoly(whole, cv2.convexHull(points), 1)
    light = (c.min(2) < 0.5) & (c[..., 0] > 0.8)                                  # the coat itself, and its line beside it, stay
    keep = cv2.dilate(((hand | light) & (cold == 0)).astype(np.uint8), np.ones((3, 3), np.uint8)) * (1 - cv2.erode(cold, np.ones((3, 3), np.uint8)))
    m = S.blurred((cv2.dilate(np.isin(lab, good).astype(np.uint8), np.ones((3, 3), np.uint8)) | (whole & (1 - keep))).astype(np.float32), 0.7)[..., None]
    top = int(points[:, 1].min())
    u = np.clip((S.GY - top) / 70, 0, 1)[..., None]
    return S.tidy(p * (1 - m) + np.dstack([SHADE[0] * (1 - u) + SHADE[1] * u, np.ones_like(u)]) * m)


def clean_hands(p: np.ndarray) -> np.ndarray:
    """A hand's skin and lines without lilac, pink or grey."""
    c = straight(p)
    head, _, (x, _), scarf = heads.parts(p)
    if not np.isfinite(x):                                                       # a hand before the mouth: head and arm are one piece, and the hand keeps still
        return p
    off = cv2.dilate(head, np.ones((7, 7), np.uint8)) == 0
    skin = ((c[..., 0] > 0.88) & (c[..., 1] > 0.78) & (c[..., 2] > 0.62) & (p[..., 3] > 0.5) & off).astype(np.uint8)
    count, lab, stats, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(skin, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)), connectivity=8)
    near = cv2.dilate(np.isin(lab, [j for j in range(1, count) if 60 < stats[j, 4] < 9000]).astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17)))
    red = np.maximum(c[..., 0], 0.05)
    cold = np.maximum(np.clip((c[..., 2] / red - 0.86) / 0.06, 0, 1), np.clip((0.86 - c[..., 1] / red) / 0.06, 0, 1) * (c[..., 2] > 0.45) * (c[..., 0] > 0.7))
    w = S.blurred((cold * near * off * (cv2.dilate(scarf, np.ones((5, 5), np.uint8)) == 0) * (p[..., 3] > 0.02)).astype(np.float32), 0.7)[..., None]
    light = np.clip((c.mean(2) - 0.3) / 0.5, 0, 1)[..., None]
    return S.tidy(np.dstack([(c * (1 - w) + (LINE * (1 - light) + SKIN * light) * w) * p[..., 3:], p[..., 3:]]))


def inside(p: np.ndarray) -> np.ndarray:
    """Where the dark inside of his coat is seen between the two halves (no patch to be washed out)."""
    q, _ = colour.hsv(p)
    m = ((q[..., 0] > 20) & (q[..., 0] < 46) & (q[..., 1] > 0.78) & (q[..., 2] > 0.35) & (q[..., 2] < 0.74) & (p[..., 3] > 0.9) & (S.GY > S.ORIGIN[1] - 480)).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    count, lab, stats, _ = cv2.connectedComponentsWithStats(m, connectivity=8)
    return cv2.dilate(np.isin(lab, [j for j in range(1, count) if stats[j, 4] > 400]).astype(np.uint8), np.ones((9, 9), np.uint8))
