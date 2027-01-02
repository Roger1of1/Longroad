"""One blink in the laugh that looks at us, for the waves of the child and the grown-up (mends.py, `blinking`). For a second and a half their eyes stood wide open, as if
painted on. In two tenths in the middle they are shut, as they are drawn in the trick of each: the lines are taken from there, turned as the head is turned, and laid
where the eye's lower half was. Under them the eye is grown over with what is round it. Nothing else of the picture changes: the mouth laughs on."""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import at


class Shut(NamedTuple):
    """Shut eyes as they are drawn: the pack and the picture, the box of each line (x0, y0, x1, y1 from his ground point) with its middle, how far under the middle of the
    open eye that lies, how far each open eye reaches to its left and its right, how far under its middle the end of a lash may hang, and the red of the skin and of the
    line's ink."""

    pack: str
    picture: int
    boxes: tuple
    middles: tuple
    below: float
    reach: tuple
    hang: int
    skin: float
    ink: float


SHUT = {"child": Shut("drawn-actions/child-trick", 20, ((-26, -514, -4, -499), (17, -516, 35, -502)), ((-15.0, -506.5), (23.5, -509.0)), 2.3, ((12, 12), (12, 12)), 6, 222, 40),
        "middle": Shut("drawn-actions/middle-trick", 8, ((8, -635, 25, -625), (43, -633, 57, -624)), ((16.5, -630.4), (51.0, -628.6)), 3.6, ((12, 12), (12, 9)), 1, 228, 84)}
#: (The child's lashes hang by up to 5 px as he tilts his head in his standing wave. The grown-up's do not, and the edge of his face runs close under that of the far eye.)
#: The waves' tenths with shut eyes, and in each the middles of the open ones (px from his ground point), the near eye first.
OPEN = {
    "child-wave-walk": {14: ((31.5, -511.0), (71.5, -513.0)), 15: ((31.5, -514.0), (71.5, -516.0))},
    "child-wave-stand": {14: ((-36.5, -513.0), (1.0, -524.0)), 15: ((-36.0, -513.0), (1.0, -524.0))},
    "child-seat-wave": {14: ((-87.5, -317.0), (-47.5, -317.0)), 15: ((-87.5, -317.0), (-47.5, -317.0))},
    "middle-wave-walk": {13: ((13.4, -632.0), (48.5, -629.2)), 14: ((14.0, -629.7), (49.2, -627.8))},
    "middle-wave-stand": {13: ((17.3, -633.3), (52.6, -630.0)), 14: ((16.8, -634.2), (51.2, -630.9))},
    "middle-seat-wave": {13: ((-31.9, -409.6), (2.8, -402.3)), 14: ((-33.2, -410.5), (1.5, -403.4))},
}


def grown(mask: np.ndarray) -> np.ndarray:
    """The mask with one pixel more on every side."""
    wide = np.pad(mask, 1)
    return sum(np.roll(wide, (i, j), (0, 1)) for i in (-1, 0, 1) for j in (-1, 0, 1))[1:-1, 1:-1] > 0


def grown_over(colour: np.ndarray, middle: tuple[float, float], reach: tuple[int, int], hang: int) -> np.ndarray:
    """The picture's colours (0 ... 1) without the eye that is open round `middle` (x, y in the picture): iris, light and lashes, of which none hangs lower than `hang`.
    Other lines beside it, as the edge of his face, stay, and no colour is taken from them."""
    left, top = int(round(middle[0])) - 20, int(round(middle[1])) - 22
    part = colour[top:top + 44, left:left + 40].copy()
    y, x = np.indices(part.shape[:2])
    dark = part[..., 0] < 0.72
    near = dark & (x - 20 >= -reach[0]) & (x - 20 <= reach[1]) & (np.abs(y - 22) < 14) & ((np.abs(x - 20) <= 7) | (y - 22 <= hang))
    eye = near & (np.hypot(x - 20, y - 22) < 4)
    for _ in range(40):
        eye = grown(eye) & near
    other = (part[..., 0] < 0.86) & (part[..., 1] < 0.72) & (part[..., 0] - part[..., 1] < 0.3) & ~grown(grown(eye)) | dark & ~eye
    hole = grown(grown(eye)) & ~other
    counts = ~other[..., None]
    moves = ((1, 0), (-1, 0), (1, 1), (-1, 1))
    number = np.maximum(sum(np.roll(counts, *move).astype(float) for move in moves), 1)
    part[hole] = part[grown(grown(hole)) & ~hole & ~other].mean(axis=0)
    for _ in range(1200):
        part[hole] = (sum(np.roll(part * counts, *move) for move in moves) / number)[hole]
    out = colour.copy()
    out[top:top + 44, left:left + 40] = part
    return out


def shut(picture: np.ndarray, ground, eyes, drawn: np.ndarray, drawn_ground, how: Shut) -> np.ndarray:
    """The picture (bytes) with both eyes shut; `eyes` are the middles of the open ones, `drawn` is the picture the shut ones are taken from."""
    colour = picture[..., :3].astype(np.float64) / 255
    here = [np.add(ground, eye) for eye in eyes]
    for middle, reach in zip(here, how.reach):
        colour = grown_over(colour, middle, reach, how.hang)
    lines = np.clip((how.skin - drawn[..., 0].astype(np.float64)) / (how.skin - how.ink), 0, 1) * (drawn[..., 3] == 255)
    slope = lambda a, b: np.arctan2(b[1] - a[1], b[0] - a[0])
    turn = slope(*here) - slope(*how.middles)
    c, s = np.cos(turn), np.sin(turn)
    y, x = np.indices(colour.shape[:2])
    for middle, (x0, y0, x1, y1), there in zip(here, how.boxes, how.middles):
        only = np.zeros_like(lines)
        box = np.s_[int(drawn_ground[1]) + y0:int(drawn_ground[1]) + y1, int(drawn_ground[0]) + x0:int(drawn_ground[0]) + x1]
        only[box] = lines[box]
        dx, dy = x - (middle[0] - how.below * s), y - (middle[1] + how.below * c)
        line = at(only[..., None], drawn_ground[0] + there[0] + dx * c + dy * s, drawn_ground[1] + there[1] - dx * s + dy * c)[..., 0]
        line = np.clip(line, 0, 1)[..., None]
        ink = drawn[box][..., :3][lines[box] > 0.97].mean(axis=0) / 255
        colour = colour * (1 - line) + ink * line
    out = picture.copy()
    new = np.clip(colour * 255 + 0.5, 0, 255).astype(np.uint8)
    changed = (np.abs(colour * 255 - picture[..., :3]) > 0.5).any(axis=2) & (picture[..., 3] > 0)
    out[changed, :3] = new[changed]
    return out
