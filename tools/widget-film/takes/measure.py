"""The numbers of a clip: how much he changes from picture to picture, by parts, at a seam and beside it; and what of it no movement explains."""
from __future__ import annotations

import cv2
import numpy as np

import stage as S

#: Above which height he is all head, and below which all legs (figure units above the ground); between them trunk and arms.
PARTS = {"child": (905, 470), "middle": (1120, 560), "old": (1060, 540)}
#: Twice the widget's own size: what the eye gets.
SIZE = S.WIDGET * 2


def seen(p: np.ndarray, age: str) -> np.ndarray:
    z = SIZE / S.PX[age]
    return S.on(cv2.resize(p, None, fx=z, fy=z, interpolation=cv2.INTER_AREA)).astype(np.float32)


def neighbours(made, n: int = 6) -> tuple[list, list]:
    """The widget's own pictures before the clip and after it."""
    def row(posture, k, back):
        if posture == "walk":
            size = S.ROUND[made.age]
            return [S.walk(made.age, (k + j) % size) for j in (range(-n, 0) if back else range(n))]
        if posture == "run":
            import runs
            whole = runs.rounds(made.age)[0]
            return [whole[(k + j) % len(whole)] for j in (range(-n, 0) if back else range(n))]
        if posture in ("stand", "seat"):
            return [getattr(S, posture)(made.age)] * n
        return [made.before if back else made.after] * n
    lead = made.more.get("lead") or row(made.begin, made.first or 0, True)
    tail = made.more.get("tail") or row(made.end, made.then or 0, False)
    return lead, tail


def change(a: np.ndarray, b: np.ndarray, age: str) -> dict[str, tuple[float, float]]:
    """From one picture to the next, by part: how much differs (levels of 255, over his ink), and how much is left when each is moved onto the other."""
    x, y = seen(a, age), seen(b, age)
    g = [np.clip(q.mean(2) * 255, 0, 255).astype(np.uint8) for q in (x, y)]
    v = cv2.calcOpticalFlowFarneback(g[0], g[1], None, 0.5, 4, 13, 4, 5, 1.1, 0)
    h, w = g[0].shape
    gx, gy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    back = cv2.remap(y, gx + v[..., 0], gy + v[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    plain, left = np.abs(x - y).mean(2) * 255, np.abs(x - back).mean(2) * 255
    inked = (np.abs(x - S.on(np.zeros((1, 1, 4), np.float32))).max(2) > 0.05) | (np.abs(y - S.on(np.zeros((1, 1, 4), np.float32))).max(2) > 0.05)
    up = (S.ORIGIN[1] * SIZE / S.PX[age] - gy) / SIZE
    head, legs = PARTS[age]
    zones = {"head": up > head, "arms": (up <= head) & (up > legs), "legs": up <= legs}
    return {name: (round(float(plain[z & inked].mean()), 2) if (z & inked).any() else 0.0, round(float(left[z & inked].mean()), 2) if (z & inked).any() else 0.0) for name, z in zones.items()}


def seams(made) -> dict:
    """At both seams the step over the seam and the largest of the three steps on either side, by part: [whole difference, what no movement explains]; and the widget's own steps beside it."""
    lead, tail = neighbours(made)
    out = {}
    for name, row, at in (("begin", [*lead[-4:], *made.pictures[:7]], 3), ("end", [*made.pictures[-7:], *tail[:4]], 6)):
        steps = [change(row[i], row[i + 1], made.age) for i in range(len(row) - 1)]
        own = steps[:3] if name == "begin" else steps[7:]
        near = steps[3:9] if name == "begin" else steps[1:7]
        out[name] = {part: {"seam": list(steps[at][part]), "clip": [max(s[part][k] for s in near) for k in (0, 1)], "loop": [max(s[part][k] for s in own) for k in (0, 1)]}
                     for part in ("head", "arms", "legs")}
    return out
