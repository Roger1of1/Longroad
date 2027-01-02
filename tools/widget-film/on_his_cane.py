"""The older man leans on his cane and gets his breath back (small_acts.py, `caneRest`).

It is how his sitting-down begins: his hand stays on the crook, his head and his shoulders go forward and down, his knees give a little, and both feet stay where they
are. The pictures are those drawn for it, up to the last one before his far foot steps forward. The first ones are left out: two drawings lie over each other there,
and he throws his head back.

He breathes out once as he arrives: his shoulders sink by 6 px, the centimetre of a sigh, and his head with them; his chest and his belly grow no wider. His lids go
down, and for a second he rests. They open as he begins to come up, by the same pictures, so that his head and his look rise together. In the drawings his lids are
down all the while; his open eye is the one he has where he stands, laid in the lens (`EYES`). Below his hand nothing is touched: his cane keeps its length, and its
foot and his shoes their place.
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import at, grown_over, over, premultiplied, straight, stroke, tidy
from hands import swayed
from run_arms import filled

#: The pack he stands in, and the one in which he sits down.
STANDS, SITS = "drawn-ages/rest-old-stand", "drawn-ages/trans-old-sit"


class Lean(NamedTuple):
    """A picture: its number in his sitting-down (None: he stands), his lids, and how far his shoulders are farther forward and lower than in it (px)."""
    number: int | None
    lids: str = "open"
    forward: float = 0.0
    lower: float = 0.0


#: The pictures from the first movement to the last. Between two drawings that lie far apart, and where he comes to rest or sets off, one of them is moved a little,
#: so that he neither starts nor stops dead: his head goes forward by 5, 8, 8, 9, 11, 8, 5, 3, 1 px in a tenth of a second, and as softly back.
LEANING = (Lean(None, "open", 5, 0.5), Lean(10), Lean(12), Lean(14), Lean(16), Lean(18, "open", -2.5, -1.5), Lean(18, "open", 2.3, 2), Lean(18, "half", 4.6, 4.2),
           Lean(18, "shut", 5.8, 5.4), Lean(18, "shut", 6.4, 6), Lean(18, "half", 5.4, 5), Lean(18, "open", 2.8, 2.6), Lean(18), Lean(16, "open", 5, 3),
           Lean(16, "open", -3, -1.5))
#: Which of them each tenth of a second shows: eight tenths to lean, a second with his lids down, and nine tenths to come up, slowly at first.
SHOWN = (*range(9), *[9] * 9, *range(10, 15), 3, 2, 1, 0)

#: The eye in the picture he stands in: the middle of its lens, and a line round the pupil and the lash (px from his ground point).
LENS = (46.3, -603.3)
PUPIL = ((39.6, -609.5), (41.5, -612.6), (45, -613.8), (48.6, -612.4), (50, -605), (50, -597), (47, -595), (43.4, -596.6), (42.6, -606), (40.6, -607.4))
#: With his lids half down: the lid and what shows of the pupil under it.
UNDER_THE_LID = ((38.8, -606), (51, -606), (51, -603.4), (50, -597), (47, -595), (43.4, -596.6), (42.8, -603.4), (38.8, -603.4))


class Eye(NamedTuple):
    """The eye in a picture of his sitting-down: the middle of the lens, how far his head is bowed (degrees), and the line of the lid that is down."""
    x: float
    y: float
    bowed: float
    lid: tuple


EYES = {10: Eye(58.6, -600, -5, ((54.2, -597.4), (61, -599.2))), 12: Eye(66.9, -591.8, 2, ((62.4, -588.4), (70.6, -591))),
        14: Eye(75.3, -583.5, 5, ((71, -580.4), (78.8, -582))), 16: Eye(83.9, -574.6, 10, ((77.4, -571.6), (86.4, -571.6))),
        18: Eye(91.5, -565.2, 16, ((85.2, -562.6), (94, -562.6)))}
#: The rows that go with his shoulders (px from the ground), how much of it forward and how much down. From his hand on down nothing does.
ROWS = ((-700, 1.1, 1), (-540, 1, 1), (-480, 0.75, 0.82), (-400, 0.3, 0.36), (-336, 0, 0), (-335, 0, 0), (0, 0, 0))


def laid_at(points, ground: tuple[float, float]) -> list[tuple[float, float]]:
    """The points, given from his ground point, in the picture's own pixels."""
    return [(x + ground[0] - 0.5, y + ground[1] - 0.5) for x, y in points]


def pupil(stands: np.ndarray, line, ground: tuple[float, float]) -> np.ndarray:
    """What is ink inside the line in a picture he stands in (bytes): premultiplied, and nothing round it."""
    light = stands[..., :3].astype(np.float32).mean(axis=2)
    ink = filled(stands.shape[:2], laid_at(line, ground)) * np.clip((205 - light) / (205 - 12), 0, 1)
    return np.concatenate([ink[..., None] * np.array([14, 8, 5], np.float32) / 255, ink[..., None]], axis=2)


def opened(picture: np.ndarray, eye: Eye, ink: np.ndarray, ground: tuple[float, float]) -> np.ndarray:
    """A picture of his sitting-down (bytes) with the eye `ink` in its lens, and without the lid that is drawn there."""
    height, width = picture.shape[:2]
    out = picture.copy()
    out[..., :3] = np.clip(np.rint(grown_over(picture[..., :3].astype(np.float64), stroke((height, width), laid_at(eye.lid, ground), 4.6) > 0.02)), 0, 255)
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    (x, y), (x0, y0) = laid_at([eye[:2], LENS], ground)
    c, s = np.float32(np.cos(np.deg2rad(eye.bowed))), np.float32(np.sin(np.deg2rad(eye.bowed)))
    right, down = gx - np.float32(x), gy - np.float32(y)
    return straight(over(tidy(at(ink, c * right + s * down + np.float32(x0), c * down - s * right + np.float32(y0))), premultiplied(out)))


def leaning(k: int, sits, stands, ground: tuple[float, float]) -> np.ndarray:
    """Picture k of `LEANING` (bytes). `sits(i)` gives picture i of his sitting-down, `stands(lids)` him where he stands, both with his ground point at `ground`."""
    lean = LEANING[k]
    picture = stands(lean.lids) if lean.number is None else sits(lean.number)
    if lean.number is not None and lean.lids != "shut":
        picture = opened(picture, EYES[lean.number], pupil(stands(lean.lids), PUPIL if lean.lids == "open" else UNDER_THE_LID, ground), ground)
    if not (lean.forward or lean.lower):
        return picture
    out = swayed(picture, [(ground[1] + row, lean.forward * right, lean.lower * down) for row, right, down in ROWS])
    same = np.abs(out.astype(int) - picture).max(axis=2) <= 1
    out[same] = picture[same]
    return out
