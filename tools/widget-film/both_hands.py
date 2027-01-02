"""The older man's second hand on his cane, and a breath out (small_acts.py, `caneRest`).

He stands as he always does, one hand on the cane. The other is not drawn there; but in the clip he straightens his back in, it holds the crook while the near one
is busy. Here that arm is taken from a picture of it (`far_arm`): where the vest hid the sleeve it goes on behind it, and the lines of the crook that lay over the hand
there are gone. It comes from behind his vest, over the near hand, and lies down on it; the near hand, the cane and his shoes stay as they are, to the pixel.

He leans on it a little, and breathes out once: his shoulders sink by 7 px (the centimetre or two of a sigh), his head with them, and his lids close. His chest and his
belly stay as wide as they are. Then he lifts his eyes again, looks ahead along the road, and the hand goes back behind him (`RESTING`).
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import at, inked, over, premultiplied, straight, stroke, tidy
from hands import SKIN, filled_in, swayed
from mouths import smooth
from run_arms import filled, turned_about

#: The pack he stands in; the one the arm is taken from, and the picture of it: he leans back there, and the vest hides least of the sleeve.
STANDS, STRAIGHTENS, PICTURE = "drawn-ages/rest-old-stand", "drawn-actions/old-back-stretch", 16
#: The arm in that picture, in px from his ground point: its outline, from the sleeve's upper end down its outer line, round the hand, and up behind his vest.
OUTLINE = ((38, -452), (45, -447), (51, -441.8), (58, -435.2), (63, -430.2), (67.5, -425.6), (72, -420), (78, -412.8), (84, -406.5), (89.5, -398.5), (94, -390),
           (98, -380), (101.5, -368), (104, -355), (106, -341), (107.2, -329), (107, -317), (105, -309.5), (101, -304), (100.6, -297), (101.5, -292.5), (104.5, -286.5),
           (107.5, -280), (109, -275), (108.6, -268), (106.5, -263), (100, -260), (90, -258.5), (78, -258), (72, -270), (69.5, -284), (67, -296), (62, -306), (58, -330),
           (56, -380), (48, -420))
#: Where the vest and its line lay over the sleeve, a fold that belonged to that place, and the lines over the hand: there the colours round about go on.
UNDER_THE_VEST = ((40, -450), (62, -434), (66.5, -422), (70, -405), (73.5, -385), (75.5, -360), (75, -340), (72, -325), (68.5, -312), (66, -296), (50, -296), (40, -380))
FOLD = ((68, -392), (76, -393), (83, -388), (82, -381), (76, -378), (68, -379))
OVER_THE_HAND = (((66, -290), (72, -289.5), (78, -290.5), (85, -290.3), (91, -289), (97, -286.8), (101, -284.6), (104, -282.5), (105.2, -280), (104.5, -277.5), (99, -280),
                  (92, -283), (85, -284.5), (78, -284.5), (72, -283), (66, -281.5)),
                 ((78, -271), (83, -270.5), (88, -268), (93, -266), (98.5, -263.5), (98, -260), (92, -263), (87, -265.3), (82, -267.7), (78, -267.5)))
#: Lines of ink that are wanting then: points, width, width at the ends, ink. The sleeve's outer line behind the vest; the hand's edge, and its fingers.
LINES = ((((72, -417.8), (66, -425), (61.5, -429.7), (56, -435), (49, -441.5), (41, -448.5)), 1.9, 1.9, (92, 84, 74)),
         (((104, -284.5), (106, -280), (107.4, -276), (107.9, -272), (107.2, -268), (105.4, -264), (103, -261.5)), 1.7, 1.5, (84, 62, 56)),
         (((80.5, -273.5), (82.5, -269), (83.7, -263), (84, -258)), 1.3, 0.9, (134, 86, 66)),
         (((90.5, -274), (91.8, -269), (92, -260)), 1.3, 0.9, (134, 86, 66)))
#: The colours that are his sleeve, without its lines.
SLEEVE = (lambda r, g, b: (r > 0.88) & (g > 0.82) & (b > 0.66))
#: The far shoulder, behind his vest: about it the arm turns.
SHOULDER = (8, -505)


class Rest(NamedTuple):
    """A picture: how far the far arm is from where it lay in that picture (px right, px down, degrees clockwise on the page); how far his shoulders are farther
    forward and lower (px); how far his chin is up (degrees); his lids."""
    arm: tuple[float, float, float]
    forward: float
    lower: float
    up: float = 0.0
    lids: str = "open"


#: The pictures from the first movement to the end of the breath. The hand comes in six tenths of a second and comes to rest with ease (0 to 5); he breathes out
#: (6 to 12); in the last two his lids are half shut, and shut. He does the same the other way, the lids open.
LIES = (3, -14, 0)
RESTING = (
    Rest((-28, -29, 3), 0.3, 0), Rest((-17, -26, 2), 0.9, 0), Rest((-7, -21, 1), 1.7, 0), Rest((-0.5, -16.8, 0.4), 2.4, 0), Rest((2.4, -14.5, 0), 2.8, 0), Rest(LIES, 3, 0),
    Rest(LIES, 3, 0.7, -0.1), Rest(LIES, 3, 1.9, -0.5), Rest(LIES, 3.1, 3.3, -1.3), Rest(LIES, 3.2, 4.7, -2.4), Rest(LIES, 3.3, 5.9, -3.5), Rest(LIES, 3.3, 6.7, -4.4),
    Rest(LIES, 3.4, 7, -5), Rest(LIES, 3.4, 7, -5, "half"), Rest(LIES, 3.4, 7, -5, "shut"))
#: Which of them each tenth of a second shows. The breath takes 1.2 s (its pictures are so near each other that two tenths for one are smooth); he looks up again in
#: 0.8 s, and for a second he looks ahead.
SHOWN = (*range(6), 5, 5, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 13, 14, 14, 14, 13, *range(12, 5, -1), *[5] * 11, *range(4, -1, -1))
#: The rows that move with his shoulders (px from the ground), and how much: forward, and down. From the near hand on down nothing does, which the two rows close
#: together see to.
ROWS = ((-700, 1.35, 1), (-545, 1, 1), (-480, 0.7, 0.82), (-400, 0.3, 0.36), (-326, 0, 0), (-325, 0, 0), (0, 0, 0))


def far_arm(picture: np.ndarray, ground: tuple[float, float]) -> np.ndarray:
    """The far arm (premultiplied) from that picture of his (bytes), whose ground point is at `ground`."""
    def on(points):
        return [(x + ground[0] - 0.5, y + ground[1] - 0.5) for x, y in points]
    out, shape = premultiplied(picture), picture.shape[:2]
    for points, like in ((UNDER_THE_VEST, SLEEVE), (FOLD, SLEEVE), *((points, SKIN) for points in OVER_THE_HAND)):
        grown = filled_in(out, filled(shape, on(points)) > 0.02, like)
        out = np.where(grown[..., 3:] > 0, grown, out)
    out = out * filled(shape, on(OUTLINE))[..., None]
    for points, width, ends, ink in LINES:
        out = inked(out, stroke(shape, smooth(on(points)), width, ends), ink)
    return tidy(out)


def leaning(k: int, picture: np.ndarray, arm: np.ndarray, ground: tuple[float, float], of: tuple[float, float]) -> np.ndarray:
    """Picture k of `RESTING` (bytes): he as he stands, his head turned and his lids as they are in it (`picture`, bytes, his ground point at `ground`), and behind
    him the far arm (its ground point at `of`)."""
    rest, (height, width) = RESTING[k], picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    shoulder = np.add(of, SHOULDER)
    there = np.add(ground, SHOULDER) + rest.arm[:2]
    x, y = turned_about(gx, gy, shoulder, there, rest.arm[2], shoulder + (0, 1), 1)
    whole = straight(over(premultiplied(picture), tidy(at(arm, x.astype(np.float32), y.astype(np.float32)))))
    out = swayed(whole, [(ground[1] + row, rest.forward * right, rest.lower * down) for row, right, down in ROWS])
    same = np.abs(out.astype(int) - picture).max(axis=2) <= 1
    out[same] = picture[same]
    return out
