"""The grown-up's nape in his seated wave, round as it is where he sits (mends.py, `drawn-actions/middle-seat-wave-mended`).

His head in that wave is the one of the walking clip, which sits higher in its scarf. To reach the scarf he sits in, its hair was carried on downwards in a straight
column, with a corner at the back: most of all while he looks ahead, in tenths 1, 2 and 24 to 29. Here the edge of his hair goes on from where the column begins, in
the direction it has there, and comes round to the scarf. What lies outside goes, and the scarf and the air beside it are those of the still.

In the same pictures the colours of the clip's head had been matched to the drawn one down to a row in the middle of his collar: above it the scarf was duller than in
the still and in the tenths between, with a straight line across it. It is the still's again (`collar`).
"""
from __future__ import annotations

import numpy as np

from drawing import inked, straight, stroke
from knee import blurred
from run_arms import filled

#: The pictures, each with the row in which the column begins and the place where his hair meets the scarf (px from his ground point). In those between them he looks at
#: us, and what shows behind his ear is as narrow as a neck.
NAPE = {1: (-414, -70.0), 2: (-411, -69.0), 3: (-409, -68.5), 4: (-407, -68.2),
        22: (-407, -69.0), 23: (-405, -68.8), 24: (-404, -68.5), 25: (-404, -68.5), 26: (-406, -68.5), 27: (-407, -68.8), 28: (-408, -69.2), 29: (-412, -70.0)}
#: The row in which the scarf's upper edge lies there; how much of a pixel the scarf fills in the rows from 388 above his ground point on downwards where his hair lies
#: on it in the still; and the ink of the hair's edge and of the scarf's.
SCARF, FILLS, INK, SCARFS_INK = -386.4, (0.1, 0.5, 0.9), (58, 30, 24), (112, 46, 46)
#: What that matching made of a colour (red, green and blue from red, green, blue and one), the rows it went down to, and how far (of 255) a pixel may be from it.
MATCHED, TO_ROW, NEAR = np.array([[0.727, 0.548, -0.401, 13.8], [-0.079, 1.305, -0.318, 14.6], [-0.007, 0.530, 0.416, 1.7]]), -344, 16


def edge(alpha: np.ndarray, rows) -> np.ndarray:
    """Where his hair begins in these rows, from the left, to a part of a pixel."""
    out = []
    for row in rows:
        line = alpha[row].astype(np.float64) / 255
        x = int(np.argmax(line >= 0.5))
        out.append(x - (line[x] - 0.5) / max(line[x] - line[x - 1], 1e-6))
    return np.array(out)


def rounded(picture: np.ndarray, still: np.ndarray, k: int, ground: tuple[float, float]) -> np.ndarray:
    """Picture k of the seated wave (bytes) with the hair round at his nape; `still` is the picture he sits in, in the same place."""
    begins, meets = NAPE[k]
    left, down = (int(round(v)) for v in ground)
    rows = np.arange(begins - 13, begins - 1) + down
    bend = np.polyfit(rows - down, edge(picture[..., 3], rows) - left, 2)
    first = np.array([np.polyval(bend, begins - 2), begins - 2.0])
    last, chord = np.array([meets, SCARF]), np.hypot(meets - first[0], SCARF - first[1])
    at_first = np.array([np.polyval(np.polyder(bend), begins - 2), 1.0])
    at_last = np.array([last[0] - first[0], last[1] - first[1]]) * (1.25, 0.85)
    a, b = (v / np.hypot(*v) * chord for v in (at_first, at_last))
    t = np.linspace(0, 1, 60)[:, None]
    line = (2 * t ** 3 - 3 * t ** 2 + 1) * first + (t ** 3 - 2 * t ** 2 + t) * a + (3 * t ** 2 - 2 * t ** 3) * last + (t ** 3 - t ** 2) * b
    line = line + (left, down)
    outside = np.concatenate([line, [(meets + left, down - 370), (left - 110, down - 370), (left - 110, first[1] + down)]])
    hole = blurred(filled(picture.shape[:2], outside), 1)
    cover = picture[..., 3] / 255
    scarf = np.where(np.arange(picture.shape[0])[:, None] > down - 390, still[..., 3] / 255, 0)          # all there is below his hair, where he sits
    scarf[down - 390:down - 387, left - 77:left] = 0
    scarf[down - 388:down - 385, left - 73:left] = np.array(FILLS)[:, None]
    out = np.concatenate([picture[..., :3] / 255, (cover * (1 - hole) + np.minimum(cover, scarf) * hole)[..., None]], axis=2)
    pale = (hole > 0.3) & (picture[..., 1] > 105) & (scarf > 0)                                           # between hair and scarf there was a light speck
    out[pale, :3] = np.array(SCARFS_INK) / 255
    out[..., :3] *= out[..., 3:]
    ink = stroke(picture.shape[:2], line + (0.4, -0.6), 1.6) * 0.75 * (1 - hole) * (scarf < 0.05)
    out = straight(inked(out, ink * out[..., 3], INK))
    keep = (hole == 0) & (ink == 0)
    out[keep] = picture[keep]
    return collar(out, still, ground)


def collar(picture: np.ndarray, still: np.ndarray, ground: tuple[float, float]) -> np.ndarray:
    """The picture with the scarf's and the coat's own colours where they are the still's, only matched to the clip's head."""
    colour = still[..., :3].astype(np.float64)
    matched = colour @ MATCHED[:, :3].T + MATCHED[:, 3]
    cloth = (still[..., 3] == 255) & (picture[..., 3] == 255) & (colour[..., 0] > 125) & (colour[..., 0] - colour[..., 2] > 75)
    rows = np.arange(len(picture))[:, None] - int(round(ground[1]))
    same = cloth & (np.abs(matched - picture[..., :3]).max(axis=2) <= NEAR) & (rows > -392) & (rows < TO_ROW)
    beside = np.pad(same, 2).astype(int)
    beside = sum(np.roll(beside, (i, j), (0, 1)) for i in range(-2, 3) for j in range(-2, 3))[2:-2, 2:-2]
    return np.where((same & (beside >= 10))[..., None], still, picture)                                 # not a speck on his chin
