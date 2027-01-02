"""The older man's cane has one length while he gets up (mends.py writes the pack drawn-ages/trans-old-rise-mended).

On the ground his cane is 270 px long, and 280 under his hand where he stands. In the clip it grows while he lifts it, to 365, 420 and 445 px: upright
it stands over his head, turns its crook to his face, and sinks back through his hand. In the pictures here it is `LONG` px from its foot, which stays
where it is: what is beyond that goes, and the cane's own end is set there. While he stands it up (54 to 69) a piece of it is above his hand, less and
less; from picture 72 on his hand is round the end of it, and his palm comes to lie on the crook, as it was drawn. Where the crook lay over his hair
and his nose (90, 93) the same hair and nose are taken from a picture beside it.
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import inked, over, premultiplied, stroke, straight, tidy, turned
from mouths import smooth
from run_arms import filled

#: How long the cane is, from its foot to the end beyond his hand (px of the pictures).
LONG = 286
#: The ink of his fist where the cane stood behind it, and how wide the line is. So far down into the fist the end goes that stands above it.
INK, WIDE, BEHIND = (96, 78, 68), 1.3, 12


class Held(NamedTuple):
    """One picture, in px from his ground point: the line of his fist above which the cane goes; the air it is taken from, from the line's right end
    round to its left; how far its own end is moved (right, down), to stand behind his hand. Or, `open`: the line runs along the cane, which goes from the
    line's first point on, and there its end is joined to it."""
    line: tuple
    air: tuple = ()
    end: tuple[int, int] = ()
    open: bool = False


def column(left: float, right: float) -> tuple:
    """The air between two columns, from above his hand to over everything."""
    return (right, -310), (right, -560), (left, -560), (left, -310)


HELD = {
    54: Held(((104, -249), (125, -294)), (), (-33, 72), True),
    57: Held(((83, -268.4), (88, -268), (92, -267.3), (96, -266), (98.5, -264.5)), ((150, -300), (150, -460), (76, -460), (76, -272)), (-29, 134)),
    60: Held(((68.5, -302.2), (72, -304), (76, -305), (80, -306), (84, -307), (88, -307), (90.5, -305.4), (93, -303.3)), column(66, 116), (-12, 157)),
    63: Held(((67, -327), (71, -328), (75, -328.5), (79, -329.2), (82, -329.2), (86, -327.2)), ((100, -333), (100, -560), (45, -560), (45, -333)), (3, 156)),
    66: Held(((66, -329), (70, -330), (74, -331), (78, -332), (82, -331.6), (86, -329)), ((100, -335), (100, -560), (45, -560), (45, -335)), (7, 157)),
    69: Held(((72, -321), (75, -322), (79, -323), (83, -324.1), (87, -324.4), (91, -322)), ((105, -328), (105, -560), (50, -560), (50, -328)), (3, 158)),
    72: Held(((79, -313), (83, -314), (87, -314.8), (91, -315.1), (95, -314.8), (98, -313)), ((110, -318), (110, -560), (58, -560), (58, -318))),
    75: Held(((81.5, -304), (85, -305), (88, -306), (93, -307), (98, -307.1), (101, -306.9), (105, -304)), column(62, 116)),
    78: Held(((87, -301.5), (90, -303), (95, -303.4), (100, -304), (104, -303.2), (107, -301.3)), column(62, 120)),
    81: Held(((87, -302.3), (91, -303.2), (95, -304), (100, -304.1), (104, -303.6), (107, -302)), column(62, 120)),
    84: Held(((88, -304), (92, -304.3), (97, -304.4), (101, -304), (105, -303), (108, -300)), column(62, 120)),
    87: Held(((85.5, -303.2), (89, -304), (94, -304.4), (99, -304.2), (103, -303), (106, -301), (108, -299)), column(44, 120)),
    90: Held(((85, -303.2), (90, -304), (95, -304), (99, -303), (103, -301.5), (106, -299.3), (108, -296.8)),
             ((120, -310), (120, -420), (44, -404), (39, -398), (39, -358), (62, -350), (80, -310))),
    93: Held(((83, -303), (89, -302.6), (93, -302), (97, -301), (100.5, -299.2), (104, -296.4), (107, -293.4), (109, -291)),
             ((118, -310), (110, -370), (58, -366), (54, -357), (52.5, -345), (55.5, -336), (53.5, -322), (47.5, -305), (56, -304), (64, -309))),
}


class Beside(NamedTuple):
    """A piece of his head from another picture: which one; how it comes to lie on this one (degrees his chin goes up, about which point, and then so
    far right and down); and the piece's outline here."""
    picture: int
    up: float
    about: tuple[float, float]
    shift: tuple[float, float]
    outline: tuple


HEADS = {90: Beside(88, -0.53, (32, -380), (4.5, 6.0),
                    ((40, -405), (46.5, -401.5), (50, -396), (51.8, -388), (52, -355), (36.5, -355), (37.5, -368), (39, -388))),
         93: Beside(96, 2.44, (15, -360), (-14.6, -3.0), ((54.5, -364), (70, -364), (78, -345), (78, -315), (56, -314), (52, -306), (44, -303),
                                                          (50, -322), (52, -336), (49, -345), (50.5, -357)))}

#: Ink that is wanting once the crook is away: the edge of his hair, where it comes to the lock over his forehead.
MISSING = {90: (((38, -405.6), (41, -402.8), (43.6, -400)),)}


def soft(mask: np.ndarray) -> np.ndarray:
    """The coverage with an edge three pixels wide."""
    framed = np.pad(mask, 1, mode="edge")
    return sum(framed[1 + j:framed.shape[0] - 1 + j, 1 + i:framed.shape[1] - 1 + i] for j in (-1, 0, 1) for i in (-1, 0, 1)) / 9


def beyond(shape: tuple[int, int], here, there, fade: float = 8.0, wide: float = 30.0) -> np.ndarray:
    """What lies beyond the point `here` on the way to `there`, and no more than `wide` px beside it, as coverage that grows over `fade` px."""
    way = np.subtract(there, here) / np.hypot(*np.subtract(there, here))
    gx, gy = np.meshgrid(np.arange(shape[1]) - here[0], np.arange(shape[0]) - here[1])
    return np.clip((gx * way[0] + gy * way[1]) / fade + 0.5, 0, 1).astype(np.float32) * (np.abs(gx * way[1] - gy * way[0]) < wide)


def of_one_length(k: int, drawn, ground: tuple[float, float]) -> np.ndarray:
    """Picture k of his getting-up (bytes). `drawn(i)` gives picture i of it, with the room of `read`; his ground point is at `ground`."""
    def on(points, right=0.0, down=0.0):
        return [(x + ground[0] + right, y + ground[1] + down) for x, y in points]
    held, before = HELD[k], drawn(k)
    picture = premultiplied(before)
    shape = picture.shape[:2]
    if held.open:
        gone = beyond(shape, *on(held.line))
        end = picture * beyond(shape, *on(held.line, -held.end[0], -held.end[1]))[..., None]
        out = picture * (1 - gone)[..., None] + np.roll(end, held.end[::-1], axis=(0, 1))
    else:
        line = smooth(held.line, 4)
        out = picture * (1 - filled(shape, on(line) + on(held.air)))[..., None]
        if held.end:
            end = picture * filled(shape, on(line, -held.end[0], BEHIND - held.end[1]) + on(held.air))[..., None]
            out = over(out, np.roll(end, held.end[::-1], axis=(0, 1)))
    if k in HEADS:
        piece = HEADS[k]
        other = turned(premultiplied(drawn(piece.picture)), piece.up, on([piece.about])[0], piece.shift)
        share = soft(filled(shape, on(piece.outline)))[..., None]
        out = out * (1 - share) + other * share
    for stroke_ in ([line] if not held.open else []) + [smooth(points, 4) for points in MISSING.get(k, ())]:
        out = inked(out, stroke(shape, on(stroke_), WIDE), INK)
    out = straight(tidy(out))
    same = np.abs(out.astype(int) - before).max(axis=2) <= 1
    out[same] = before[same]
    return out
