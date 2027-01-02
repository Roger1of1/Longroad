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
    return (((q[..., 0] > 342) | (q[..., 0] < 7)) & (q[..., 1] > 0.5) & (q[..., 2] > 0.33) & (p[..., 3] > 0.6)).astype(np.uint8)


def parts(p: np.ndarray) -> tuple[np.ndarray, np.ndarray, tuple[float, float], np.ndarray]:
    """His head (a soft mask: all that lies above the collar, without the collar's own line), the mask of what has to go when the head is taken away, the collar's middle, and the scarf."""
    scarf = cv2.morphologyEx(red(p), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    count, lab, stats, _ = cv2.connectedComponentsWithStats(scarf, connectivity=8)
    scarf = (lab == 1 + int(np.argmax(stats[1:, 4]))).astype(np.uint8)                 # (a laughing mouth is red too)
    inked = (p[..., 3] > 0.3).astype(np.uint8)
    rest = inked & (1 - cv2.dilate(scarf, np.ones((5, 5), np.uint8)))
    count, lab, stats, mid = cv2.connectedComponentsWithStats(rest, connectivity=4)
    top = np.nonzero(inked.any(1))[0][0]
    big = [j for j in range(1, count) if stats[j, 4] > 9000]
    head = min(big, key=lambda j: mid[j][1])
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
def layer(take: str, k: int) -> tuple[np.ndarray, tuple[float, float]]:
    """The head of a take's picture alone, its neck run on a little way down under the collar, and where the collar's middle is."""
    p = S.picture(take, k)
    mask, near, collar, scarf = parts(p)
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


def turned(bodies: list[np.ndarray], take: str, ks: list[int], first: tuple, last: tuple, share: list[float] | None = None) -> list[np.ndarray]:
    """Each body with a head of `take` (pictures `ks`) on it. `first` and `last`: how the heads lie at the two ends of the turn (`fit`)."""
    made = []
    for i, (body, k) in enumerate(zip(bodies, ks)):
        u = i / max(len(ks) - 1, 1) if share is None else share[i]
        bare, to = headless(body)
        head, at = layer(take, k)
        lie = [a * (1 - u) + b * u for a, b in zip((first[0], *first[1], first[2]), (last[0], *last[1], last[2]))]
        head = placed(head, at, (to[0] + lie[1], to[1] + lie[2]), lie[0], lie[3])
        made.append(S.tidy(bare + head * (1 - bare[..., 3:])))
    return made
