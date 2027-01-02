"""The turn of his head to us and back, over a body that stands: many takes begin with the face to us already. The heads are those of a take of the same age that has the whole
turn; each lies under the collar of the scarf of one body, which is moved and never warped.

At both ends of the turn the head is laid exactly where the body's own head is (found by registration: a turn and a shift); in between the placing runs evenly from one to the
other, beside the way the collar goes in the take the heads come from."""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import colour
import stage as S


def red(p: np.ndarray) -> np.ndarray:
    """Where the scarf is."""
    q, _ = colour.hsv(p)
    return (((q[..., 0] > 342) | (q[..., 0] < 7)) & (q[..., 1] > 0.5) & (q[..., 2] > 0.43) & (p[..., 3] > 0.6)).astype(np.uint8)       # (darker red is his hair at the nape)


def parts(p: np.ndarray) -> tuple[np.ndarray, np.ndarray, tuple[float, float], np.ndarray]:
    """His head (a soft mask: all that lies above the collar, without the collar's own line), the mask of what has to go when the head is taken away, the collar's middle, and the scarf."""
    scarf = cv2.morphologyEx(red(p), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    count, lab, stats, _ = cv2.connectedComponentsWithStats(scarf, connectivity=8)
    most = int(stats[1:, 4].max())                                              # (collar and tails may lie apart; a laughing mouth is red too)
    scarf = np.isin(lab, [j for j in range(1, count) if stats[j, 4] > max(900, 0.12 * most)]).astype(np.uint8)
    inked = (p[..., 3] > 0.3).astype(np.uint8)
    for more in (5, 11, 17, 25):                                                # where the scarf leaves a strip of coat open beside the chin, head and body hang together: cut wider
        rest = inked & (1 - cv2.dilate(scarf, np.ones((more, more), np.uint8)))
        count, lab, stats, mid = cv2.connectedComponentsWithStats(rest, connectivity=4)
        big = [j for j in range(1, count) if stats[j, 4] > 9000]
        head = min(big, key=lambda j: mid[j][1])
        if stats[head, 3] < 330:
            break
    mask = (lab == head).astype(np.uint8)
    # the collar: the red under the head, as broad as the neck
    x0, x1 = stats[head, 0], stats[head, 0] + stats[head, 2]
    bottom = stats[head, 1] + stats[head, 3]
    band = scarf[bottom - 25:bottom + 75].copy()
    ys, xs = np.nonzero(band[:, x0 - 20:x1 + 10])
    collar = (float(np.median(xs)) + x0 - 20, float(np.median(ys)) + bottom - 25)
    near = cv2.dilate(mask, np.ones((9, 9), np.uint8)) & (1 - cv2.dilate(scarf, np.ones((5, 5), np.uint8)))      # (the collar keeps its own line)
    other = np.zeros_like(mask)
    for j in big:
        if j != head:
            other |= (lab == j).astype(np.uint8)
    near &= 1 - cv2.dilate(other, np.ones((3, 3), np.uint8))
    return mask, near, collar, scarf


@lru_cache(64)
def taken(take: str, k: int) -> tuple[np.ndarray, np.ndarray, tuple[float, float]]:
    """The head of a take's picture alone, without any of the collar's line; how its neck runs on under the collar; and where the collar's middle is."""
    p = S.picture(take, k)
    mask, near, collar, scarf = parts(p)
    near = near & (1 - cv2.dilate(scarf, np.ones((11, 11), np.uint8)))
    soft = S.blurred(near.astype(np.float32), 0.7) * (near > 0)
    made = p * soft[..., None]
    # where the head stood on the collar: the colour a little above its lower edge, straight down
    under = np.zeros_like(p)
    for x in np.nonzero(mask.any(0))[0]:
        low = int(np.nonzero(mask[:, x])[0][-1])
        if scarf[low:low + 9, x].any():
            inner = p[low - 7:low - 3, x].mean(0)
            if inner[3] > 0.9:
                under[low - 3:low + 11, x] = inner / inner[3]
    fill = S.blurred(under, 1.6)
    fill = np.where(fill[..., 3:] > 0.5, fill / np.maximum(fill[..., 3:], 1e-3), 0)
    return made, fill.astype(np.float32), collar


def layer(take: str, k: int) -> tuple[np.ndarray, tuple[float, float]]:
    """The head with the neck that runs on a little way down under the collar, and where the collar's middle is."""
    made, fill, collar = taken(take, k)
    return S.tidy(made + fill * (1 - made[..., 3:])), collar


def headless(p: np.ndarray) -> tuple[np.ndarray, tuple[float, float]]:
    """A body without its head; the collar stays whole."""
    _, near, collar, _ = parts(p)
    gone = S.blurred(near.astype(np.float32), 0.5)
    return S.tidy(p * (1 - np.maximum(gone, near))[..., None]), collar


def placed(head: np.ndarray, at: tuple[float, float], to: tuple[float, float], angle: float, size: float = 1.0) -> np.ndarray:
    """The head turned by `angle` (degrees, clockwise) about its collar's middle `at`, which comes to lie on `to`."""
    m = cv2.getRotationMatrix2D(at, -angle, size)
    m[:, 2] += np.array(to) - np.array(at)
    return S.tidy(cv2.warpAffine(head, m.astype(np.float32), (S.W, S.H), flags=cv2.INTER_CUBIC, borderValue=0))


def fit(head: np.ndarray, at: tuple[float, float], like: np.ndarray, to: tuple[float, float]) -> tuple[float, tuple[float, float], float]:
    """How a head has to lie (angle, shift beside the collars' middles, size) to lie on the head of the picture `like`: by their lightness, hair and outline."""
    mask, _, _, _ = parts(like)
    ys, xs = np.nonzero(mask)
    y0, y1, x0, x1 = max(ys.min() - 24, 0), ys.max() - 6, max(xs.min() - 24, 0), xs.max() + 24
    half = lambda g: cv2.resize(g, None, fx=0.5, fy=0.5, interpolation=cv2.INTER_AREA).astype(np.float32)
    dark = lambda q: 255.0 - S.grey(q).astype(np.float32)                         # nought where there is nothing
    goal = S.blurred(half(dark(like * cv2.dilate(mask, np.ones((3, 3), np.uint8))[..., None])[y0:y1, x0:x1]), 1.2)
    mine = half(dark(head))
    weight = 1 + 2 * (S.blurred(half((mask[y0:y1, x0:x1] * 255).astype(np.float32)), 3) > 8)

    def cost(v):
        m = cv2.getRotationMatrix2D((at[0] / 2, at[1] / 2), -v[0], v[3])
        m[0, 2] += (to[0] + v[1] - at[0] - x0) / 2
        m[1, 2] += (to[1] + v[2] - at[1] - y0) / 2
        q = S.blurred(cv2.warpAffine(mine, m.astype(np.float32), (goal.shape[1], goal.shape[0]), flags=cv2.INTER_LINEAR, borderValue=0), 1.2)
        return float((np.minimum(np.abs(q - goal), 60) * weight).mean())

    best, v = None, np.array([0.0, 0.0, 0.0, 1.0])
    for a in (-16, -8, 0, 8):                                                    # from several starts
        w = np.array([a, 0.0, 0.0, 1.0])
        c = cost(w)
        for step in (12.0, 6.0, 3.0, 1.5, 0.7, 0.35):
            go = True
            while go:
                go = False
                for i, unit in ((1, 1.0), (2, 1.0), (0, 0.35), (3, 0.0025)):
                    for sign in (1, -1):
                        u = w.copy()
                        u[i] += sign * step * unit
                        u[3] = np.clip(u[3], 0.96, 1.04)
                        k = cost(u)
                        if k < c - 1e-4:
                            w, c, go = u, k, True
        if best is None or c < best:
            best, v = c, w
    return float(v[0]), (float(v[1]), float(v[2])), float(v[3]), best


def sealed(p: np.ndarray, collar: tuple[float, float], size: int = 15) -> np.ndarray:
    """Without the small gaps (up to `size` px) that stay open between a head and the collar it was laid under: the shade of what is round them."""
    near = (np.abs(S.GX - collar[0]) < 90) & (np.abs(S.GY - collar[1] + 20) < 55)
    there = (p[..., 3] > 0.97).astype(np.uint8)
    shut = cv2.morphologyEx(there, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (size, size)))
    gap = (shut & (1 - there) & near).astype(np.uint8)
    whole = cv2.morphologyEx((p[..., 3] > 0.5).astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    round_ = cv2.copyMakeBorder(1 - whole, 1, 1, 1, 1, cv2.BORDER_CONSTANT, value=1)
    _, lab = cv2.connectedComponents(round_, connectivity=4)
    hole = (round_ > 0) & (lab != lab[0, 0])                                      # shut in on every side
    gap = np.maximum(gap * cv2.dilate(hole[1:-1, 1:-1].astype(np.uint8), np.ones((5, 5), np.uint8)), gap * cv2.morphologyEx(gap, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)))
    if not gap.any():
        return p
    weight = S.blurred(there.astype(np.float32), 2.2)
    tone = np.dstack([S.blurred(p[..., c] * there, 2.2) for c in range(3)]) / np.maximum(weight, 1e-3)[..., None] * 0.9
    g = np.minimum(S.blurred(cv2.dilate(gap, np.ones((3, 3), np.uint8)).astype(np.float32), 0.8) * 1.2, 1)[..., None] * (1 - p[..., 3:])
    return S.tidy(np.dstack([p[..., :3] + tone * g, p[..., 3:] + g]))


def turned(bodies: list[np.ndarray], take: str, ks: list[int], first: tuple, last: tuple, share: list[float] | None = None, seal: bool = True, dip: float = 0.0, line: bool = False) -> list[np.ndarray]:
    """Each body with a head of `take` (pictures `ks`) on it. `first` and `last`: how the heads lie at the two ends of the turn (`fit`).
    `dip`: so far (px) the head goes down in the middle of the turn, as one who turns it does. `line`: the collar's upper edge is drawn anew where the head stands behind it."""
    made = []
    for i, (body, k) in enumerate(zip(bodies, ks)):
        u = i / max(len(ks) - 1, 1) if share is None else share[i]
        bare, to = headless(body)
        head, neck, at = taken(take, k)
        lie = [a * (1 - u) + b * u for a, b in zip((first[0], *first[1], first[2]), (last[0], *last[1], last[2]))]
        head, neck = (placed(q, at, (to[0] + lie[1], to[1] + lie[2] + dip * np.sin(np.pi * u) ** 2), lie[0], lie[3]) for q in (head, neck))
        both = ((head[..., 3] > 0.5) | (bare[..., 3] > 0.5)).astype(np.uint8)        # the neck shows only between the head and the collar, and sticks out nowhere
        both = cv2.erode(cv2.morphologyEx(both, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (19, 19))), np.ones((3, 3), np.uint8))
        head = S.tidy(head + neck * S.blurred(both.astype(np.float32), 0.7)[..., None] * (1 - head[..., 3:]))
        whole = S.tidy(bare + head * (1 - bare[..., 3:]))
        whole = sealed(whole, to) if seal else whole
        made.append(edged(whole, head, parts(body)[3]) if line else whole)
    return made


#: The line between a neck and the collar.
EDGE = np.array([0.40, 0.13, 0.11], np.float32)


def edged(p: np.ndarray, head: np.ndarray, scarf: np.ndarray) -> np.ndarray:
    """The picture with the line along the collar's upper edge, where the head comes out of it: two pixels, whole from end to end."""
    solid = cv2.morphologyEx(scarf, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))
    solid = (S.blurred(solid.astype(np.float32), 1.6) > 0.5).astype(np.uint8)                                            # (an even edge)
    up = cv2.distanceTransform(1 - solid, cv2.DIST_L2, 5)
    below = np.zeros_like(solid)
    below[:-6] = solid[6:]                                                       # the collar lies under it, not beside it
    there = S.blurred((cv2.dilate((head[..., 3] > 0.5).astype(np.uint8), np.ones((3, 3), np.uint8)) & below).astype(np.float32), 0.7)
    m = (np.clip(up - 0.2, 0, 1) * np.clip(3.4 - up, 0, 1) * there)[..., None]
    return S.tidy(np.dstack([p[..., :3] * (1 - m) + EDGE * m, np.maximum(p[..., 3:], m)]))
