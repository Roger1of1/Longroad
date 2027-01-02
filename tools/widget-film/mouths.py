"""A mouth that opens a little, for somebody who gets his breath back (small_acts.py, `kneesRest` and `kneesRestUp`).

Bent, a hand on his knee and his mouth shut, he only looks down the road: nothing says that he has run. The breath shows at the mouth alone, which opens,
opens wider and shuts again; his chest, his back and his shoulders stay still. It is drawn as his own yawns show it. The grown-up's mouth stands in his
cheek, and the line of the upper lip goes on towards the edge of his face (picture 2 of drawn-actions/middle-yawn); here it is turned as his head is. The
child has no mouth while it is shut; it opens at the edge of his face (picture 35 of drawn-sequences/tiredYawn).
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import inked, premultiplied, straight, stroke, tidy
from hands import SKIN, filled_in
from run_arms import filled


class Mouth(NamedTuple):
    """An open mouth, in px from his ground point: its outline; its own red, the ink round it and how wide that is; the line of the upper lip beside it;
    and the outline of what is drawn there while it is shut, over which the skin grows."""
    opening: tuple
    red: tuple[int, int, int]
    ink: tuple[int, int, int]
    wide: float
    lip: tuple = ()
    shut: tuple = ()


def turned(points, degrees: float, to: tuple[float, float]) -> tuple:
    """The points turned clockwise on the page about (0, 0), which comes to `to`."""
    angle = np.radians(degrees)
    c, s = np.cos(angle), np.sin(angle)
    return tuple((to[0] + x * c - y * s, to[1] + x * s + y * c) for x, y in points)


#: The grown-up's head hangs so far forward with his hand on his knee (degrees), and there is the corner of his mouth; what he has there while it is shut.
HANGS, CORNER = 32, (122.6, -478.2)
SHUT = ((119.5, -481.5), (124.5, -481.5), (132, -471.5), (129.5, -469), (124, -471.5))
LIP = turned(((5, -2.9), (8, -3), (10.5, -2.6), (12.6, -1)), HANGS, CORNER)
#: The two mouths of each: open a little, and open.
MOUTHS = {
    "middle": (Mouth(turned(((3, -2.6), (0.8, -1.6), (0, 0), (1, 1.5), (3.6, 1.9), (6.6, 1.2), (8.8, -0.2), (9.4, -1.6), (8, -2.6), (5.6, -2.9)), HANGS, CORNER),
                     (128, 40, 44), (86, 40, 30), 1.5, LIP, SHUT),
               Mouth(turned(((3, -3.4), (0.6, -2.2), (-0.8, 0.4), (-0.4, 3), (1.6, 4.5), (4.8, 4.7), (7.6, 4), (9.2, 2), (9.6, -0.6), (8.6, -2.6), (6, -3.2)),
                            HANGS, CORNER), (140, 42, 45), (86, 40, 30), 1.6, LIP, SHUT)),
    "child": (Mouth(((97.2, -434), (94.6, -432), (92.6, -428.5), (92, -425.4), (93.8, -424), (95, -426.5), (96.4, -431)), (132, 32, 44), (78, 20, 20), 1.5),
              Mouth(((97.8, -435.5), (93.5, -434), (89.8, -430.5), (88.3, -426.8), (89.6, -423.6), (93, -422.4), (95, -426.5), (96.4, -431)), (140, 30, 42),
                    (78, 20, 20), 1.6)),
}


def smooth(points, fine: int = 6, round_: bool = False) -> list[tuple[float, float]]:
    """A curve through the points (Catmull and Rom), `round_` closed."""
    p = [np.array(point, float) for point in points]
    q = [p[-1], *p, p[0], p[1]] if round_ else [2 * p[0] - p[1], *p, 2 * p[-1] - p[-2]]
    out = [tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
           for a, b, c, d in zip(q, q[1:], q[2:], q[3:]) for t in np.linspace(0, 1, fine, endpoint=False)]
    return out + [tuple(p[0] if round_ else p[-1])]


def opened(picture: np.ndarray, age: str, wide: int, ground: tuple[float, float]) -> np.ndarray:
    """The picture (bytes) with his mouth open a little (`wide` 0) or open (1); his ground point is at `ground`."""
    mouth, shape = MOUTHS[age][wide], picture.shape[:2]

    def on(points):
        return [(x + ground[0], y + ground[1]) for x, y in points]
    out = premultiplied(picture)
    if mouth.shut:
        skin = filled_in(out, filled(shape, on(mouth.shut)) > 0.02, SKIN)
        out = np.where(skin[..., 3:] > 0, skin, out)
    edge = on(smooth(mouth.opening, round_=True))
    inside = filled(shape, edge)[..., None]
    out = out * (1 - inside) + np.array([*(one / 255 for one in mouth.red), 1], np.float32) * inside
    out = inked(out, stroke(shape, edge, mouth.wide), mouth.ink)
    if mouth.lip:
        out = inked(out, stroke(shape, on(smooth(mouth.lip)), mouth.wide * 0.8, mouth.wide * 0.4), mouth.ink)
    out = straight(tidy(out))
    same = np.abs(out.astype(int) - picture).max(axis=2) <= 1
    out[same] = picture[same]
    return out
