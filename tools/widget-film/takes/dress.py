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


def no_tie(p: np.ndarray, brown: bool = False) -> np.ndarray:
    """Without shirt and tie: the opening under the scarf, which holds all that is blue or grey there, becomes the shade between the coat's two halves. `brown`: the tie is brown and the shirt a
    warm white (and no hand comes there)."""
    c = straight(p)
    _, _, (x, y), scarf = heads.parts(p)
    zone = (np.abs(S.GX - x) < 105) & (S.GY > y) & (S.GY < y + 160) & (p[..., 3] > 0.9) & (scarf == 0)
    hand = (c[..., 0] > 0.88) & (c[..., 1] > 0.74) & (c[..., 2] > 0.55) & (c[..., 2] < 0.9 * c[..., 0]) & (not brown)
    cold = (zone & (c[..., 2] > (0.70 if brown else 0.84) * c[..., 0]) & ~hand).astype(np.uint8)
    if brown:
        q, _ = colour.hsv(p)
        tie = (zone & (S.GX > x - 45) & ((q[..., 0] > 335) | (q[..., 0] < 25)) & (q[..., 1] > 0.25) & (q[..., 2] < 0.58)).astype(np.uint8)
        cold |= cv2.dilate(cv2.morphologyEx(tie, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))), np.ones((3, 3), np.uint8)) & zone.astype(np.uint8)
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


def ungreen(p: np.ndarray, k: int = 0) -> np.ndarray:
    """A yellow sleeve that has taken on the green of the blue ground (at a fast arm's edge) is as warm a yellow as the coat; its line is brown, not green."""
    q, c = colour.hsv(p)
    much = np.clip((q[..., 0] - 51) / 5, 0, 1) * np.clip((175 - q[..., 0]) / 10, 0, 1) * np.clip((q[..., 1] - 0.32) / 0.12, 0, 1) * (p[..., 3] > 0.01)
    much = S.blurred(much.astype(np.float32), 0.7)[..., None]
    light = c @ np.array([0.299, 0.587, 0.114], np.float32)
    warm = np.dstack([light * 1.22, light * 0.98, light * np.clip(1.15 - q[..., 1], 0.28, 1.0)])      # the coat's hue, as light as it was
    return S.tidy(np.dstack([(c * (1 - much) + np.clip(warm, 0, 1) * much) * p[..., 3:], p[..., 3:]]))


S.MENDED["child-enough-1"] = ungreen

#: The grown-up's startle take has his far leg in shreds as it passes the near one (picture 7): the walk's drawing 6 has it whole. Its outline there (px of the canvas) from the calf down; where the
#: take's shreds are; and the spots of blue-brown above, which only need the leg's brown.
CALF = [(443, 962), (494, 962), (490, 970), (478, 1000), (467.5, 1020), (469, 1032), (482, 1046), (495, 1060), (499, 1070), (497, 1081), (483, 1084), (470, 1078), (452, 1068), (436, 1058), (433, 1050), (435, 1010), (440, 985)]
SHREDS = [(474, 972), (455, 981), (441, 987), (435, 1003), (429, 1025), (422.5, 1050), (421.5, 1057), (433, 1066.5), (446, 1074), (458, 1081.5), (484, 1086), (484, 972)]
SPOTS = {6: [(455, 929), (484, 926), (472, 946), (458, 959)], 7: [(433, 931), (450, 931), (449, 952), (437, 952)]}
BROWN = np.array([0.46, 0.28, 0.19], np.float32)


def outlined(points: list, soft: float) -> np.ndarray:
    made = np.zeros((S.H, S.W), np.uint8)
    cv2.fillPoly(made, [np.round(np.array(points, float) * 16).astype(np.int32)], 255, lineType=cv2.LINE_AA, shift=4)
    return S.blurred(made.astype(np.float32) / 255, soft)[..., None]


def passing(p: np.ndarray, k: int) -> np.ndarray:
    """The grown-up's startle take, its picture `k`, with a whole far leg."""
    if k not in SPOTS:
        return p
    m = outlined(SPOTS[k], 1.2)
    grey = p[..., :3].mean(2, keepdims=True) / np.maximum(p[..., 3:], 1e-3)
    p = np.dstack([p[..., :3] * (1 - m) + BROWN * np.clip(grey / 0.31, 0.75, 1.15) * p[..., 3:] * m, p[..., 3]])
    if k != 7:
        return S.tidy(p)
    leg = S.walk("middle", 6) * outlined(CALF, 0.7)
    lean = 0.20                                                                  # his shin hangs steeper than in the walk
    leg = cv2.warpAffine(leg, np.float32([[1, -lean, -19 + lean * 985], [0, 1, 0]]), (S.W, S.H), flags=cv2.INTER_CUBIC, borderValue=0)
    p = p * (1 - outlined(SHREDS, 0.7))
    return S.tidy(p + leg * (1 - p[..., 3:]))


S.MENDED["middle-startle-1"] = passing
