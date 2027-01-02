"""The older man leans on his cane and gets his breath back (small_acts.py, `caneRest`, for his low days); or he takes a deep breath and leans on it as he lets it go
(`deepBreath`, for his good ones).

`caneRest` is how his sitting-down begins: his hand stays on the crook, his head and his shoulders go forward and down, his knees give a little, and both feet stay where they
are. The pictures are those drawn for it, up to the last one before his far foot steps forward. But he does not mean to sit: his head and his shoulders go the whole
way of those pictures, his hips and his knees only half of it, and a little later. So most pictures have the trunk of one drawing and the legs of an earlier one,
joined across the vest, where only lines run that go up and down (`joined`). The first drawings are left out: two lie over each other there, and he throws his head back.

He bends with open eyes. When he has arrived his lids go down, and he rests for nine tenths of a second and breathes once: his shoulders rise by 2 px and sink by 3.4,
and his head with them; his chest and his belly grow no wider. Then his eyes open while he leans on for four tenths, and only after that he comes up, by the
pictures in which he went down: one sees that he is rested before he goes on. In the drawings his lids are down all the while; his open eye is the one he has where he
stands, laid in the lens (`EYES`). His cane keeps its length, and its foot and his shoes their place.

`deepBreath` uses none of those drawings: in them his neck goes forward and his hips go back while his shoulders hardly move, and small as he is in the widget that looks
like a tortoise. It is the picture he stands in, his trunk turned about the hips (`from_the_hips`): back, his shoulders and his chin up and his lids down, and then
forward over the cane, his eyes open. It is his posture that breathes: his vest grows no wider (`BREATHS`).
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
    """A picture. His trunk: its number in his sitting-down (None: where he stands), and how far his shoulders are farther forward and lower than there (px). His
    legs: theirs, and how far his seat is farther back than there. And his lids."""
    trunk: int | None
    forward: float
    lower: float
    legs: int | None = None
    back: float = 0.0
    lids: str = "open"


#: The pictures on the way down: his head goes forward by 1, 3, 5, 6, 7, 7, 7, 7, 6, 5, 3 px in a tenth of a second.
LEANING = (Lean(None, 1.2, 0.4), Lean(None, 4.4, 1.5), Lean(None, 9.2, 3.5), Lean(12, -5.7, -2.8, 8, -1.8), Lean(12, 1.2, 0.5, 8, 0.2), Lean(14, -0.5, 0, 10, -1.4),
           Lean(16, -4.2, -2, 10, 1.3), Lean(16, 2.7, 1.3, 12, -1.1), Lean(18, -2.2, -1.2, 12, 1.2), Lean(18, 2.6, 1.8, 14, -1.8), Lean(18, 4.8, 3.9, 14, -0.5, "half"),
           # and while he rests, from where his shoulders are highest to where they are lowest
           *(Lean(18, lower + 0.8, lower, 14, 0, "shut") for lower in (3.2, 4.2, 5.2, 6.2, 6.6)),
           # and then, still leaning, with his eyes open again
           Lean(18, 7.4, 6.6, 14, 0, "half"), Lean(18, 7.4, 6.6, 14), Lean(18, 7.0, 6.2, 14), Lean(18, 4.8, 3.9, 14, -0.5))
#: Which of them each tenth of a second shows: down in 1.2 s; nine tenths with his lids down, in which he breathes in and out; four in which he leans on with open eyes
#: and looks up the road; and up in 1.1 s.
SHOWN = (*range(11), 13, 12, 11, 11, 12, 13, 14, 15, 15, 16, 17, 17, 18, 19, *range(9, 0, -1))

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


EYES = {12: Eye(66.9, -591.8, 2, ((62.4, -588.4), (70.6, -591))), 14: Eye(75.3, -583.5, 5, ((71, -580.4), (78.8, -582))),
        16: Eye(83.9, -574.6, 10, ((77.4, -571.6), (86.4, -571.6))),
        18: Eye(91.5, -565.2, 16, ((85.2, -562.6), (94, -562.6)))}
#: The rows that go with his shoulders (px from the ground), how much of it forward and how much down. From his hand on down nothing does.
ROWS = ((-700, 1.1, 1), (-540, 1, 1), (-480, 0.75, 0.82), (-400, 0.3, 0.36), (-336, 0, 0), (-335, 0, 0), (0, 0, 0))
#: The rows in which a trunk goes over into the hips of another picture, and the one above them from which it is as it was.
ACROSS, AS_IT_WAS = (-456, -424), -560
#: How his seat and his legs go from one drawing to the next, for each px that his seat goes back: some rows, and px to the right. His hand and his cane stay.
GIVES = ((-440, 0), (-400, -0.3), (-345, -0.85), (-300, -1), (-260, -1), (-230, -0.6), (-190, 0.25), (-150, 0.8), (-110, 0.6), (-70, 0.3), (-40, 0.05), (-14, 0))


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


def crossings(picture: np.ndarray, row: int, x: float) -> list[int]:
    """Where the five lines cross a row of his trunk: the scarf's edge, the vest beside it, the sleeve's two sides, the vest's front (px)."""
    red, green, blue, cover = picture[row].astype(int).T
    along = np.arange(len(cover)) - x
    solid, body = cover > 128, (cover > 200) & (along < 85)
    vest = np.flatnonzero(body & (red > 190) & (green > 120) & (blue < 130))
    sleeve = np.flatnonzero(body & (red > 200) & (green > 190) & (blue > 150) & (np.abs(along) < 60))
    whole = np.flatnonzero(solid & (along < 85))
    return [whole[0], vest[0], sleeve[0], sleeve[-1], whole[-1]]


def joined(trunk: np.ndarray, legs: np.ndarray, ground: tuple[float, float]) -> np.ndarray:
    """The head and the shoulders of one picture on the hips and the legs of another (bytes). In the rows `ACROSS` the lines of the first are laid on those of the
    second, and the one goes over into the other; above them the first is less and less moved."""
    first, last, above = (int(ground[1]) + row for row in (*ACROSS, AS_IT_WAS))
    rows = np.arange(first, last)
    own, others = (np.polyfit(rows, [crossings(picture, row, ground[0]) for row in rows], 1) for picture in (trunk, legs))
    height, width = trunk.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    for row in range(above, last):
        here, far = (line[0] * max(row, first) + line[1] for line in (others, others - own))
        share = min((row - above) / (first - above), 1)
        gx[row] -= np.interp(gx[row], here, far) * share * share * (3 - 2 * share)
    t = np.clip((np.arange(height, dtype=np.float32) - first + 0.5) / (last - first), 0, 1)[:, None, None]
    share = t * t * (3 - 2 * t)
    return straight(tidy(at(premultiplied(trunk), gx, gy)) * (1 - share) + premultiplied(legs) * share)


def given(legs: np.ndarray, back: float, ground: tuple[float, float]) -> np.ndarray:
    """The picture (bytes) with his seat so many px farther back, and his knees as much farther forward as in the next drawing (`GIVES`)."""
    height, width = legs.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    row, right = (np.array(values, np.float32) for values in zip(*GIVES))
    x, y = gx - ground[0], gy - ground[1]
    vest = np.clip((-268 - y) / 12, 0, 1)
    there = np.clip((45 - x) / 75, 0, 1) * vest + np.clip((56 - x) / 16, 0, 1) * (1 - vest)
    return straight(tidy(at(premultiplied(legs), gx - back * np.interp(y, row, right).astype(np.float32) * there, gy)))


def leaning(k: int, sits, stands, ground: tuple[float, float]) -> np.ndarray:
    """Picture k of `LEANING` (bytes). `sits(i)` gives picture i of his sitting-down, `stands(lids)` him where he stands, both with his ground point at `ground`."""
    lean = LEANING[k]
    picture = own = stands(lean.lids) if lean.trunk is None else sits(lean.trunk)
    if lean.trunk is not None:
        own = sits(lean.legs)
        if lean.lids != "shut":
            picture = opened(picture, EYES[lean.trunk], pupil(stands(lean.lids), PUPIL if lean.lids == "open" else UNDER_THE_LID, ground), ground)
        picture = joined(picture, given(own, lean.back, ground) if lean.back else own, ground)
    out = swayed(picture, [(ground[1] + row, lean.forward * right, lean.lower * down) for row, right, down in ROWS])
    for kept in (picture, own):                                                                 # what does not move has the bytes it had
        same = np.abs(out.astype(int) - kept).max(axis=2) <= 1
        out[same] = kept[same]
    return out


# MARK: - He takes a deep breath

#: The row about which his trunk turns, and the one from which on up all goes with his neck (px from the ground).
HIP, NECK = -300, -545


def eased(t: np.ndarray) -> np.ndarray:
    """From 0 to 1, softly at either end."""
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def from_the_hips(picture: np.ndarray, own: np.ndarray, forward: float, lower: float, ground: tuple[float, float]) -> np.ndarray:
    """The picture (bytes) with his trunk turned about the hips, until his neck is so many px farther forward (below nought: back) and lower. His head goes along as it
    is. His hand, the cane and his shoes stay: what does not move has the bytes of `own`."""
    height, width = own.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    x, y = gx - np.float32(ground[0] - 0.5), gy[:, :1] - np.float32(ground[1] - 0.5)
    high = np.clip((HIP - y) / (HIP - NECK), 0, 1)
    share = high * high / (high + 0.15) * 1.15                                                    # from the hips on up, without a kink
    turns = eased((-320 - y) / 100) * eased((y + 566) / 50) * forward / (HIP - NECK)              # his chest sinks in front and rises behind; his head does not
    out = straight(tidy(at(premultiplied(picture), gx - forward * share, gy - lower * share - np.clip(x - 5, -55, 75) * turns)))
    same = np.abs(out.astype(int) - own).max(axis=2) <= 1
    out[same] = own[same]
    return out


class Breath(NamedTuple):
    """He where he stands: how far his neck has gone forward (below nought: back) and his shoulders have risen (below nought: sunk; px), his hips have gone along (px),
    how far his chin is up (degrees), and his lids."""
    over: float
    risen: float
    hips: float = 0.0
    chin: float = 0.0
    lids: str = "open"


#: So far his neck goes back from the hips as he breathes in and over the cane as he breathes out (px: five degrees and a half, and ten), so far his shoulders rise and
#: sink (px), his hips go along with them over the cane (px) and his chin goes up (degrees).
BACK, FORWARD, RISE, SINK, HIPS, CHIN = 23, 42, 9, 13, 5, 9
#: In, a second long: quickly at first and more and more slowly, as lungs fill. His shoulders go first, then the trunk, the chin last, and then his lids go down.
IN = tuple(Breath(-BACK * back, RISE * rise, 0, CHIN * chin, lids) for back, rise, chin, lids in (
    (0.16, 0.22, 0.03, "open"), (0.35, 0.44, 0.12, "open"), (0.53, 0.62, 0.26, "open"), (0.68, 0.76, 0.43, "open"), (0.80, 0.86, 0.60, "open"),
    (0.885, 0.93, 0.75, "open"), (0.94, 0.97, 0.87, "half"), (0.975, 0.99, 0.95, "shut"), (0.993, 1, 0.99, "shut"), (1, 1, 1, "shut")))
#: Out, as long: his eyes open and look ahead, his shoulders sink, his chin comes down, and the trunk goes over the cane.
OUT = tuple(Breath(-BACK + (BACK + FORWARD) * over_, RISE - (RISE + SINK) * sink, HIPS * hips, CHIN * (1 - chin), lids) for over_, sink, hips, chin, lids in (
    (0.05, 0.10, 0, 0.08, "half"), (0.15, 0.25, 0, 0.22, "open"), (0.29, 0.42, 0.05, 0.40, "open"), (0.45, 0.58, 0.16, 0.58, "open"),
    (0.61, 0.72, 0.32, 0.74, "open"), (0.75, 0.83, 0.50, 0.86, "open"), (0.86, 0.91, 0.68, 0.94, "open"), (0.94, 0.96, 0.84, 0.98, "open"),
    (0.985, 0.99, 0.95, 1, "open"), (1, 1, 1, 1, "open")))
#: And up in six tenths.
UPRIGHT = tuple(Breath(FORWARD * left, -SINK * left, HIPS * left) for left in (0.92, 0.72, 0.45, 0.21, 0.06))
BREATHS = IN + OUT + UPRIGHT
#: Which of them each tenth of a second shows: at either end he is there for three tenths, and nowhere longer.
BREATHED = (*range(10), 9, 9, *range(10, 20), 19, 19, *range(20, 25))
#: The corner of his mouth (px from his ground point), how far round it his face goes along, and how far up it goes at the most (px). With the chin up his mouth tips and
#: loses its smile; so it gets it back, and a hint more. From 2 px on its line would be straight.
CORNER, ROUND_IT, SMILES = (42.5, -576.5), (13, 9), 1.5


def smiling(picture: np.ndarray, much: float, chin: float, neck: tuple[float, float], ground: tuple[float, float]) -> np.ndarray:
    """The picture (bytes) with the corner of his mouth `much` px higher, and the cheek and the line less and less. His chin is `chin` degrees up, turned about `neck`
    (px from his ground point)."""
    height, width = picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    c, s, right, down = np.cos(np.deg2rad(chin)), np.sin(np.deg2rad(chin)), CORNER[0] - neck[0], CORNER[1] - neck[1]
    (x, y), = laid_at([(neck[0] + c * right + s * down, neck[1] + c * down - s * right)], ground)
    near = np.clip(1 - ((gx - np.float32(x)) / ROUND_IT[0]) ** 2 - ((gy - np.float32(y)) / ROUND_IT[1]) ** 2, 0, 1) ** 1.5 * np.float32(much)
    out = straight(tidy(at(premultiplied(picture), gx + near / 4, gy + near)))
    out[near == 0] = picture[near == 0]
    return out


def breathing(k: int, stands, neck: tuple[float, float], ground: tuple[float, float]) -> np.ndarray:
    """Picture k of `BREATHS` (bytes). `stands(chin, lids)`: him where he stands, his chin so many degrees up, turned about `neck` (px from his ground point)."""
    breath = BREATHS[k]
    own, picture = stands(0.0, "open"), stands(breath.chin, breath.lids)
    if breath.chin:
        picture = smiling(picture, SMILES * breath.chin / CHIN, breath.chin, neck, ground)
    if breath.hips:
        picture = given(picture, -breath.hips, ground)
    return from_the_hips(picture, own, breath.over, -breath.risen, ground)
