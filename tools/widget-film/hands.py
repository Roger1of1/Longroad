"""A hand where it rests: on the knee, as somebody stands who gets his breath back after a run (small_acts.py, `kneesRest`), or at the waist (`waist`).

In the child's sitting-down he bends as somebody does who is out of breath, his head down and his shoes still, but his arms go back for the
stone. Here the near arm of those five pictures (`BENDS`) is cut out along its own outline and turned at the shoulder, so that his hand goes
straight down on his knee. Where the arm hung, the coat, its hem and the thigh go on in the colours round the place (`grown_in`). The tail of his
scarf, which swings out there, hangs on his back instead. Nothing fades into anything. Three more pictures are two of these, a few pixels higher
(`swayed`): with them he does not set off or stop dead.

So he bows his head with his eyes shut, which looks sad or unwell. In `LOOKING` he has the head he stands with instead, his eye open, turned only
a little: he looks ahead, where the way goes on. It is set behind the collar of the bent scarf (`head_up`), his arm turns farther forward, so that
the hand lies on the front of the thigh above the knee, and his hips go a little lower.

In the grown-up's sitting-down his hand lies on his knee as it is: of him there is one picture more before the last, and lids (`MIDDLE`).

At the waist the grown-up's hand lies as it swings in his run, elbow out. He stands as he always does, and only the near arm is another: the coat
without it comes from the pictures of his stretching, which are the same drawing with the arm away (`without_the_arm`); on it lies his own sleeve,
bent at shoulder and elbow as far as it goes without folds, and from there on the arm of the run's first picture, which has them (`WAIST`).
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np

from drawing import at, curve, inked, one_piece, over, premultiplied, straight, stroke, tidy, turned
from run_arms import filled, placed, turned_about, wider


# MARK: - Pictures made good

def grown_in(colour: np.ndarray, hole: np.ndarray, known: np.ndarray, rounds: int = 80) -> np.ndarray:
    """The colours of `colour` with the hole filled from what is known round it: each pixel the mean of its neighbours that are in the hole or
    known, first coarsely, then finely. Whatever else is beside the hole (a line, the background) gives it nothing."""
    height, width = hole.shape
    first = np.where(known[..., None], colour, 0)
    if min(height, width) > 8:
        high, wide = (height + 1) // 2, (width + 1) // 2

        def halved(values):
            padded = np.pad(values, ((0, 2 * high - height), (0, 2 * wide - width)) + ((0, 0),) * (values.ndim - 2), mode="edge")
            return padded.reshape(high, 2, wide, 2, *values.shape[2:]).sum(axis=(1, 3))
        count = halved(known.astype(np.float32))
        coarse = halved(first) / np.maximum(count, 1)[..., None]
        coarse = grown_in(coarse, (count == 0) & (halved(hole.astype(np.float32)) > 0), count > 0, rounds)
        first = np.where(known[..., None], colour, np.repeat(np.repeat(coarse, 2, 0), 2, 1)[:height, :width])
    whole = (hole | known).astype(np.float32)[..., None]
    padded = np.pad(whole, ((1, 1), (1, 1), (0, 0)))
    near = sum(padded[1 + j:height + 1 + j, 1 + i:width + 1 + i] for j, i in ((-1, 0), (1, 0), (0, -1), (0, 1)))
    out = first * whole
    for _ in range(rounds):
        padded = np.pad(out, ((1, 1), (1, 1), (0, 0)))
        mean = sum(padded[1 + j:height + 1 + j, 1 + i:width + 1 + i] for j, i in ((-1, 0), (1, 0), (0, -1), (0, 1))) / np.maximum(near, 1)
        out = np.where(hole[..., None], mean, out)
    return out


def filled_in(picture: np.ndarray, hole: np.ndarray, like) -> np.ndarray:
    """The picture's colours in the hole, grown from the pixels round it that are `like` (a function of red, green and blue), in full cover."""
    rows, columns = np.nonzero(hole)
    box = np.s_[max(rows.min() - 9, 0):rows.max() + 10, max(columns.min() - 9, 0):columns.max() + 10]
    part = picture[box]
    known = (part[..., 3] > 0.98) & like(*(part[..., i] for i in range(3))) & ~hole[box]
    out = np.zeros_like(picture)
    out[box][..., :3] = grown_in(part[..., :3], hole[box], known)
    out[box][..., 3] = hole[box]
    return out


def closed(picture: np.ndarray, box, px: int = 2) -> np.ndarray:
    """The picture (premultiplied) without the gaps narrower than 2 `px` + 1 in the box (x0, y0, x1, y1): there its edge goes straight across."""
    x0, y0, x1, y1 = box
    part = np.pad(picture[y0:y1, x0:x1], ((2 * px, 2 * px), (2 * px, 2 * px), (0, 0)), mode="edge")

    def near(values, how):
        return how(np.lib.stride_tricks.sliding_window_view(values, (2 * px + 1, 2 * px + 1), axis=(0, 1)), axis=(-1, -2))
    cover = near(near(part[..., 3], np.max), np.min)
    colour = near(part, np.sum)[px:-px, px:-px]
    more = np.maximum(cover - picture[y0:y1, x0:x1, 3], 0)[..., None]
    out = picture.copy()
    out[y0:y1, x0:x1] += more * np.append([0.8] * 3, 1) * colour / np.maximum(colour[..., 3:], 1e-6)
    return out


def swayed(picture: np.ndarray, rows) -> np.ndarray:
    """The picture with its rows moved: for some of them (row, px right, px down), between them smoothly. So a body bends that far more or less."""
    at_, right, down = (np.array(values, np.float64) for values in zip(*sorted(rows)))

    def smooth(q, values):
        i = np.clip(np.searchsorted(at_, q) - 1, 0, len(at_) - 2)
        long, slope = at_[i + 1] - at_[i], np.gradient(values, at_)
        t = np.clip((q - at_[i]) / long, 0, 1)
        return ((2 * t - 3) * t * t + 1) * values[i] + ((t - 2) * t + 1) * t * long * slope[i] + (3 - 2 * t) * t * t * values[i + 1] \
            + (t - 1) * t * t * long * slope[i + 1]
    height, width = picture.shape[:2]
    fine = np.arange(0, height, 0.25)
    row = np.interp(np.arange(height), fine + smooth(fine, down), fine)
    gx = np.arange(width, dtype=np.float32)[None] - smooth(row, right).astype(np.float32)[:, None]
    return straight(tidy(at(premultiplied(picture), gx, np.repeat(row.astype(np.float32)[:, None], width, 1))))


def eye_shut(picture: np.ndarray, eye, lid, width: float, ends: float, ink) -> np.ndarray:
    """The picture (premultiplied) with the skin grown over what is drawn inside the outline `eye`, and the lid as a stroke of ink through the
    points `lid`."""
    face = filled_in(picture, filled(picture.shape[:2], np.array(eye)) > 0.02, SKIN)
    return inked(np.where(face[..., 3:] > 0, face, picture), stroke(picture.shape[:2], curve(np.array(lid)), width, ends), ink)


#: The colours that are his face, without its lines.
SKIN = (lambda r, g, b: (r > 0.9) & (g > 0.6) & (b > 0.5))


# MARK: - The child's hands on his knees

#: The pack his bent pictures come from.
CHILD_BENDS = "drawn-actions/child-sit"


class Bend(NamedTuple):
    """A picture of the child's sitting-down (its own pixels, with the room of `read`). The near arm's outline: down its back line, round cuff and hand,
    up its front line; the scarf's lower edge; the hem of the coat, and under it the line of his seat as far as the hand hid it; the shoulder, and by
    how many degrees the arm turns forward about it; the tail of his scarf, its root and by how many degrees it turns down. `along`: so far the
    picture is moved for the shoes to stand where he stands (px). `eye`: what is drawn there of the open eye, and the lid that is shut instead. `corner`: where the
    tail's upper edge meets the knot (x0, y0, x1, y1)."""
    back: tuple
    hand: tuple
    front: tuple
    scarf: tuple
    hem: tuple
    seat: tuple
    shoulder: tuple[float, float]
    forward: float
    tail: tuple = ()
    joint: tuple = ()
    root: tuple[float, float] = (0, 0)
    down: float = 0
    along: int = 0
    shade: tuple = ()
    eye: tuple = ()
    corner: tuple = ()


BENDS = {
    1: Bend(((298.6, 216.4), (292.1, 235.5), (290.5, 260.5), (290, 284.3), (295.7, 310.5), (298.1, 339), (301, 372.4), (304.5, 403.3), (310, 421.2),
             (315.2, 428.3), (322.4, 430), (327.6, 429.3)),
            ((330, 436.7), (331.9, 449.8), (336.7, 460.5), (343.8, 466), (353.3, 466.9), (359.8, 466.7), (360, 448.6), (364, 451.4), (366.9, 448.6),
             (366.4, 440.2), (361.7, 430.7), (354.5, 422.9)),
            ((362.1, 419.5), (366.7, 411.7), (365.2, 401), (360, 377.1), (354.5, 353.3), (348.6, 322.4), (342.6, 298.6), (342.4, 274.8), (341.4, 248.6),
             (339, 217.6), (335, 208.6)),
            ((278.3, 221.2), (291.4, 217.1), (305.7, 212.4), (322.4, 208.6), (336.7, 206.7), (348.6, 208.1), (361.7, 209.3)),
            ((291.4, 438.1), (310.5, 440), (329.5, 438.1), (343.8, 433.1), (359.3, 425.5)), (), (318, 228), 2.3),
    2: Bend(((299.3, 221.7), (290.5, 244.3), (287.4, 268.1), (284.8, 294.3), (287.6, 320.5), (288.3, 349), (287.9, 370.5), (289, 394.3), (291.4, 415.7),
             (296.2, 430), (302.1, 436), (310, 437.4)),
            ((311.4, 441.9), (311.9, 459.8), (315.2, 471.7), (321.2, 477.1), (331.9, 479.8), (338.6, 479.8), (340, 463.3), (343.8, 465.7), (346.7, 459.8),
             (345, 449), (340.2, 439.5), (337.1, 436.7)),
            ((343.8, 434.3), (349, 427.6), (349.3, 420.5), (346.2, 394.3), (343.3, 363.3), (341, 334.8), (338.8, 311), (338.6, 282.4), (339.8, 258.6),
             (340.7, 234.8), (338.3, 220.5)),
            ((280, 223.8), (291.4, 221.7), (305.7, 218.6), (324.8, 217.6), (339, 220), (353.3, 223.3), (364.3, 225.2)),
            ((277.1, 441), (293.8, 442.1), (309.3, 441.7), (324.8, 438.3), (339, 433.6), (349.8, 429)), (), (320, 237), 9, along=1),
    3: Bend(((302.9, 233.3), (292.1, 250), (287.1, 269), (281.2, 295.2), (279.5, 314.3), (280.7, 333.3), (276.7, 364.3), (274.5, 390.5), (274.5, 411.9),
             (277.1, 433.3), (282.4, 442.9), (291.4, 446.2)),
            ((293.6, 450.5), (293.1, 466.7), (294.3, 475), (299.8, 484.5), (308.1, 489.3), (316.4, 491.9), (318.3, 472.6), (322.9, 480), (326, 475),
             (326, 464.3), (322.9, 454.8), (318.8, 448.3)),
            ((327.1, 446.7), (332.6, 443.3), (334.5, 439.3), (334.8, 423.8), (333.1, 400), (333.8, 371.4), (334.3, 340.5), (332.4, 320.2), (333.8, 307.1),
             (337.9, 283.3), (341.9, 257.1), (343.6, 247.6), (342.1, 236.2)),
            ((283.8, 227.9), (304.5, 228.1), (324.8, 229.5), (339, 232.9), (351, 237.6), (360.5, 242.4), (368.1, 244.3)),
            ((264, 446.2), (279.5, 447.1), (298.6, 446.7), (317.6, 443.8), (334.8, 439)), (), (320, 248), 13.5, along=1),
    4: Bend(((309.3, 242.1), (293.3, 261.2), (285.5, 281.4), (276, 307.6), (272.9, 326.7), (271.7, 348.1), (265.2, 374.3), (260.5, 395.7), (258.3, 417.1),
             (258.6, 436.2), (261.7, 448.1), (267.6, 452.9), (274.3, 455.5)),
            ((273.8, 460), (271.2, 476.7), (271.7, 488.6), (275.2, 499.3), (282.4, 505.2), (291.4, 505.5), (296, 502.9), (296.7, 487.4), (302.1, 493.8),
             (304.8, 489.8), (305.2, 479), (303.1, 467.1), (300.2, 459.3)),
            ((308.1, 458.6), (314.8, 455.2), (317.1, 449.3), (319, 424.3), (321, 398.1), (323.8, 369.5), (325.5, 341), (325.5, 337.4), (328.3, 324.3),
             (334.3, 302.9), (341.4, 276.7), (346.7, 257.6), (345.7, 250)),
            ((289, 235.7), (306.9, 239.3), (324.8, 241.7), (339, 247.1), (349.8, 251.7), (360.5, 258.1), (369.5, 261.4), (373.6, 258.8)),
            ((253.3, 452.9), (267.6, 453.1), (284.3, 453.3), (301, 451.7), (318.1, 448.1)),
            ((253.3, 453.3), (265.2, 469.5), (279.5, 487.4), (297.4, 504.5), (306, 511.8)), (322, 260), 18.5,
            ((288.5, 226), (270, 232.5), (250, 240.5), (230, 249), (212, 259), (196, 271), (184, 285), (176, 299), (171, 317), (170.5, 340), (175, 346),
             (190, 355), (206, 364), (217, 369), (226, 368), (224, 360), (220.5, 348), (219.5, 336), (223, 324), (232, 311), (244, 299), (258, 287),
             (272, 276), (278.5, 268)), ((290, 260), (300, 251), (307, 241.5), (301, 237.5), (288, 234.5)), (295, 240), 6, 2, (),
            (((392, 188), (404, 190), (415, 193.5), (413, 202), (407, 208), (398, 206), (392, 197)),
             ((395.6, 195.5), (400, 200.7), (404.5, 203.2), (409.5, 202))), (284, 218, 296, 230)),
    5: Bend(((311.7, 257.4), (294.3, 272.1), (281.9, 298.3), (270.7, 323.3), (266.9, 344.8), (260.5, 366.2), (251, 397.1), (243.8, 425.7), (241.9, 442.4),
             (245.2, 453.3), (251.9, 461.7), (256.4, 463.1)),
            ((255, 469), (250.5, 482.9), (250.2, 497.1), (253.1, 510.7), (260.5, 516.7), (269, 519), (274.8, 511.9), (277.6, 503.8), (284.3, 501.9),
             (285, 494.8), (284.5, 480.5), (281.4, 470.5)),
            ((289, 470), (295.7, 467.6), (298.8, 461.4), (302.4, 442.4), (307.1, 416.2), (313.1, 380.5), (318.6, 359), (319.8, 351.9), (325, 335.2),
             (334.5, 309), (344, 287.6), (349.3, 278.1), (348.3, 265.7)),
            ((292.6, 245), (311.7, 252.4), (324.8, 254.8), (339, 261), (349.8, 266.2), (360.5, 273.3), (367.1, 280), (377.1, 280.5)),
            ((243.8, 460.5), (258.1, 461.4), (274.8, 461.4), (289, 459), (302.1, 455.5), (318, 451), (330, 447.5)),
            ((243.8, 460.7), (253.3, 474.8), (267.6, 490), (284.8, 504.3), (294, 510.4)), (322, 276), 24,
            ((296.5, 231), (280, 235.5), (260, 240), (240, 246), (220, 252.5), (203, 260.5), (188, 271), (175, 284), (165, 300), (159.5, 318), (159, 331),
             (166, 340), (180, 353), (195, 366), (203, 371), (205.5, 367), (204.5, 350), (207, 336), (213, 322), (223, 309.5), (236, 299), (250, 290),
             (265, 281.5), (279, 274.5)), ((290, 266.5), (300, 262), (312, 253.5), (303, 249), (292, 245)), (300, 246), 15, 3,
            ((298, 454), (322, 447), (326, 460), (322, 466), (306, 471), (298, 471)),
            (((399.5, 206), (412, 207), (425, 208.5), (424, 218), (418, 228.5), (409, 229), (403, 222), (399.5, 214)),
             ((403.1, 216), (406.9, 221.6), (411.2, 224.5), (416.2, 223.9))), (290, 226, 304, 238)),
}
#: The ink of the coat's hem, of the line of the trousers and of the lid.
HEM_INK, SEAT_INK, LID_INK = (74, 50, 24), (48, 24, 24), (64, 42, 30)
#: The colours that are his coat and his near trouser leg, without their lines and without the far leg.
YELLOW = (lambda r, g, b: (r > 0.82) & (g > 0.62) & (b < 0.6))
BROWN = (lambda r, g, b: (r > 0.33) & (r < 0.66) & (g < 0.42) & (b > 0.14) & (g - b < 0.1) & (r - g > 0.1))


def bent(bend: Bend, picture: np.ndarray) -> np.ndarray:
    """The picture of the sitting-down (bytes) whose outlines are `bend`, with the near hand on its way to the knee."""
    own, shape = premultiplied(picture), picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(shape[1], dtype=np.float32), np.arange(shape[0], dtype=np.float32))

    def line(points):
        return np.interp(gx[0], *zip(*points))
    sleeve, hand = filled(shape, bend.back + bend.front), filled(shape, (bend.back[-1],) + bend.hand + (bend.front[0],))
    edge = line(bend.scarf)[None]
    below = np.clip(gy - edge + 0.5, 0, 1)
    gone = sum(wider(np.maximum(sleeve, hand), px) for px in (3, 4, 5, 6)) / 4 * ((below > 0.5) & (own[..., 0] < own[..., 1] + 0.3) | (gy > edge + 30))
    gone = np.maximum(gone, filled(shape, bend.shade)) if bend.shade else gone
    hole = gone > 0.02
    if bend.eye:
        # In these two he looks down at the stone, and so held it is a frown. He gets his breath back with his eyes shut, as in the one before.
        own = eye_shut(own, *bend.eye, 2.5, 1.2, LID_INK)
    # The sleeve with the whole of its ink; close under the scarf it goes over into the coat.
    arm = np.maximum(wider(sleeve, 1) * np.clip((gy - edge - 1) / 8, 0, 1), hand)
    # Above its hem the coat goes on, below it the trousers, as far as the line of his seat.
    hem = line(bend.hem)[None]
    coat = filled_in(own, hole & (gy < hem + 2), YELLOW)
    legs = filled_in(own, hole & (gy > hem - 2), BROWN)
    seat = np.clip(np.interp(gx[0], *zip(*bend.seat), left=0, right=shape[0])[None] - gy + 0.5, 0, 1)[..., None] if bend.seat else 1
    share = np.clip(hem - gy + 0.5, 0, 1)[..., None]
    gone = np.where(own[..., 3] > 0.5, gone, gone > 0.1)[..., None]
    bare = own * (1 - gone) + (coat * share + legs * (1 - share) * seat) * gone
    bare = inked(bare, stroke(shape, bend.hem, 1.7) * hole, HEM_INK)
    if bend.seat:
        bare = inked(bare, stroke(shape, bend.seat, 1.7) * hole, SEAT_INK)
    if bend.tail:
        # It is cut out with all its ink; close to the knot it stays as well, so that no gap opens there.
        (x0, y0), (x1, y1) = bend.tail[0], bend.tail[-1]
        others = filled(shape, ((x1, y1),) + bend.joint + ((x0, y0), (x0, 0), (shape[1], 0), (shape[1], shape[0]), (x1 - 60, shape[0]),
                                                          (x1 - 60, y1 + 120), (x1 - 20, y1 + 23), (x1 - 7, y1 + 5)))
        tail = (wider(filled(shape, bend.tail + bend.joint), 4) * (1 - others))[..., None]
        angle = np.arctan2(bend.tail[2][1] - y0, bend.tail[2][0] - x0) - np.radians(bend.down)
        above = (gy - y0) * np.cos(angle) - (gx - x0) * np.sin(angle)
        away = tail * np.clip(np.maximum((np.hypot(gx - bend.root[0], gy - bend.root[1]) - 16) / 6, above + 0.5), 0, 1)[..., None]
        bare = closed(over(turned(own * tail, bend.down, bend.root), bare * (1 - away)), bend.corner)
    out = straight(over(turned(own * arm[..., None], bend.forward, bend.shoulder) * below[..., None], bare))
    return np.roll(out, bend.along, axis=1)


#: The pictures of his bending down, one after the other till his hand lies on the knee: which of `BENDS`, and by how much some of their rows are
#: moved (row above the ground, px right, px down).
BENDING = (
    (1, ()),
    (2, ((-600, -12, -11), (-440, -9, -9), (-215, -2, -1), (-130, 0, 0), (-60, 0, 0), (0, 0, 0))),
    (2, ()),
    (3, ()),
    (4, ()),
    (5, ((-521, -5, -9), (-400, -3.5, -8), (-190, 3, -5), (-130, -1, -2.5), (-60, 0, 0), (0, 0, 0))),
    (5, ((-521, -1.6, -3), (-400, -1.2, -2.7), (-190, 1, -1.7), (-130, -0.3, -0.8), (-60, 0, 0), (0, 0, 0))),
    (5, ()),
)


def on_the_knees(k: int, drawn, ground: float) -> np.ndarray:
    """Picture k of `BENDING` (bytes). `drawn(i)` gives picture i of the sitting-down, `ground` is the row he stands on."""
    i, rows = BENDING[k]
    picture = bent(BENDS[i], drawn(i))
    return swayed(picture, [(ground + row, right, down) for row, right, down in rows]) if rows else picture


# MARK: - The child's, his head up

class Collar(NamedTuple):
    """Where a picture of `BENDS`, as it comes out of `bent`, is cut for another head: the ink line of the collar's upper edge, from well behind
    its back corner on, its front corner last; and where on it his nape begins, with the collar's slope there (degrees, down to the front). The head
    he stands with is turned forward by `turn` degrees and moved by `by` px more."""
    line: tuple
    nape: tuple[float, float]
    slope: float
    turn: float
    by: tuple[float, float] = (0, 0)


COLLARS = {
    1: Collar(((250, 130), (288, 166), (292, 169.5), (300, 171.5), (310, 173.5), (320, 175), (330, 176), (340, 176), (345, 175.5), (350, 175), (358, 175),
               (361, 176.5), (364, 181)), (310, 173.5), 8, 2),
    2: Collar(((250, 130), (286, 166), (292, 168), (300, 172), (310, 177), (320, 181), (330, 184.5), (340, 187), (350, 189), (360, 190.5), (367, 191.5),
               (370.5, 194)), (320, 181), 19, 5, (0, 0.5)),
    3: Collar(((250, 130), (296, 170), (302, 174), (310, 181), (320, 188), (330, 192), (340, 197), (350, 201), (360, 206), (370, 209), (376, 210),
               (378.5, 213)), (328.5, 191.5), 27, 8, (0.3, 1)),
    4: Collar(((250, 140), (305, 180), (311, 181), (316, 183), (320, 185.5), (330, 196), (340, 205), (350, 213), (360, 219.5), (370, 225), (380, 229),
               (385.5, 231)), (339, 204.5), 38, 10.5, (0.6, 1.5)),
    5: Collar(((250, 150), (316, 195), (322, 193), (326, 195), (330, 200), (338, 210), (345, 217.5), (350, 222), (360, 232), (370, 240), (380, 246),
               (390, 251), (392.5, 252)), (346, 218.5), 42, 13, (1, 2)),
}
#: So far before his nape the head's joint lies (px).
NECK = 13.2
#: The arm turns farther forward, so there is more to go on behind it.
BENDS_UP = {
    1: BENDS[1],
    2: BENDS[2]._replace(forward=9.5),
    3: BENDS[3]._replace(forward=15),
    4: BENDS[4]._replace(forward=22.5, hem=BENDS[4].hem + ((336, 444.3),),
                         shade=((306, 462), (314, 400), (322, 372), (340, 372), (345, 440), (342, 466), (318, 468), (306, 468))),
    5: BENDS[5]._replace(forward=31, hem=BENDS[5].hem + ((338, 445.3),),
                         shade=((302, 454), (312, 390), (322, 350), (345, 350), (352, 400), (352, 444), (345, 470), (322, 470), (306, 471), (298, 471))),
}


def head_up(picture: np.ndarray, collar: Collar, head: np.ndarray, joint: tuple[float, float]) -> np.ndarray:
    """The bent picture (bytes) with another head (premultiplied, drawn on behind the collar): what is above the collar's line goes, and the head
    comes behind it, turned about its `joint` in the neck."""
    own, (height, width) = premultiplied(picture), picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    edge, (front, low) = np.interp(gx[0], *zip(*collar.line))[None], collar.line[-1]
    # Where the old head touched the collar not even half of its line's soft edge may stay, or the old skin is a pale rim on it.
    above = np.interp(gx[0], [collar.nape[0] - 4, collar.nape[0] + 2, front - 8, front - 1], [1.8, 0.5, 0.3, 1])[None]
    body = own * (np.clip(gy - edge + above + 0.5, 0, 1) * (1 - np.clip(gx - front - 0.2, 0, 1) * (gy < low + 14)))[..., None]
    slope = np.radians(collar.slope)
    there = (collar.nape[0] + NECK * np.cos(slope) + collar.by[0], collar.nape[1] + NECK * np.sin(slope) + collar.by[1])
    laid = np.zeros_like(own)
    high, wide = min(height, head.shape[0]), min(width, head.shape[1])
    laid[:high, :wide] = head[:high, :wide]
    return straight(over(body, one_piece(turned(laid, -collar.turn, joint, tuple(np.subtract(there, joint))))))


def parts_of(rows, share: float) -> tuple:
    """The rows of `swayed`, each moved only by this share."""
    return tuple((row, right * share, down * share) for row, right, down in rows)


#: So much the last picture is lower at the hips and the knees farther forward; less of it, and the other way, in the pictures before it.
LOWER = ((-521, 5, 9), (-400, 3.5, 8), (-190, -3, 5), (-130, 1, 2.5), (-60, 0, 0), (0, 0, 0))
#: The pictures of his bending down with the head up, as `BENDING`, and the last once more, for the blink while he stands so.
LOOKING = ((1, ()), (2, parts_of(BENDING[1][1], 0.6)), (2, ()), (3, ()), (4, ()), (5, parts_of(LOWER, -0.5)), (5, parts_of(LOWER, 0.4)),
           (5, parts_of(LOWER, 0.85)), (5, LOWER), (5, LOWER))


def looking_ahead(k: int, drawn, ground: float, head: np.ndarray, joint: tuple[float, float]) -> np.ndarray:
    """Picture k of `LOOKING` (bytes), as `on_the_knees`; the head as for `head_up`."""
    i, rows = LOOKING[k]
    picture = head_up(bent(BENDS_UP[i], drawn(i)), COLLARS[i], head, joint)
    return swayed(picture, [(ground + row, right, down) for row, right, down in rows]) if rows else picture


# MARK: - The grown-up's

#: The pack his bent pictures come from, and the pictures of his bending down (its own pixels, with the room of `read`): which one it is, the rows
#: that are moved as in `BENDING`, and where his eye is shut: what is drawn there, and the lid. Of picture 3 the pack has his open eye and his shut
#: one over each other. The last is the blink while he stands so.
MIDDLE_BENDS = "drawn-ages/trans-middle-sit"
MIDDLE = (
    (3, (), (((322, 121), (326, 116.5), (334, 114.5), (344, 116), (343.5, 128), (337, 133), (329, 131.5), (322, 128)),
             ((326.8, 126.6), (334.4, 128.4), (342.2, 126.4)))),
    (6, (), ()),
    (9, (), ()),
    (12, (), ()),
    (15, (), ()),
    (18, (), ()),
    (20, (), ()),
    (21, (), ()),
    (22, ((-651, -1.5, -3.8), (-466, -1.1, -3.5), (-341, -0.5, -2.9), (-196, -0.5, -2.6), (-106, 0.3, -1.9), (-56, 0, -0.9), (-16, 0, 0), (0, 0, 0)), ()),
    (22, (), ()),
    (22, (), (((404, 248), (415, 247), (425, 250), (424, 258), (418, 265), (410, 265), (405, 256)), ((408.2, 253.9), (414.2, 259.4), (421.6, 261.9)))),
)


def grown_up_bends(k: int, drawn, ground: float) -> np.ndarray:
    """Picture k of `MIDDLE` (bytes), as `on_the_knees`."""
    i, rows, eye = MIDDLE[k]
    picture = drawn(i)
    if eye:
        picture = straight(eye_shut(premultiplied(picture), *eye, 2.4, 1.2, (62, 48, 28)))
    return swayed(picture, [(ground + row, right, down) for row, right, down in rows]) if rows else picture


# MARK: - The grown-up's hand at his waist

#: The pack he stands in, his stretching, whose pictures 3 and 4 show the coat without the arm, and his run, whose picture 0 has the bent arm.
MIDDLE_STANDS, STRETCHES, RUNS = "drawn-ages/rest-middle-stand", "drawn-actions/middle-stretch", "drawn-ages/middle-run-v4"
#: So far the run's picture is moved (px right, px down) for its shoulder to lie on his where he stands.
RUN_ON_HIM = (-128, 2)
#: In the stretching's picture 4 his arm is there above this line, and below row 318 picture 3 is the coat; down to row 345 the line of his back
#: lies up to 2.2 px farther forward than where he stands.
ARM_AWAY = ((96, 290), (104, 282), (120, 275.5), (130, 271.5), (140, 267.5), (148, 264.5), (155, 260), (161, 251), (164.5, 240), (163, 230), (156, 221.5),
            (147, 216.5), (138, 214.5), (128, 214.5), (112, 220), (96, 226))
BELOW, FARTHER = 318, ((285, 295, 345), (2.2, 2.2, 0))
#: The line of his back that the sleeve hid, where the coat goes over into his own.
HID = ((100, 300), (112, 300), (112, 425), (92, 425))


class Arm(NamedTuple):
    """A near arm where he stands (px of that picture, with the room of `read`): its outline; shoulder, elbow and wrist; so many px more there are
    for its ink; lines that are drawn anew, where another's ink was its edge: points, width, width at the ends, ink."""
    outline: tuple
    joints: tuple
    more: int = 0
    lines: tuple = ()


ARMS = {
    "own": Arm(((119, 236), (122.5, 230), (127, 224.5), (132, 220), (137, 217.5), (141, 216.5), (146, 217.5), (151, 220.5), (155, 225), (158.5, 231), (161, 237),
                (162.8, 244.5), (163.5, 254), (163, 260), (161, 275), (159.5, 290), (157.8, 305), (156.5, 320), (155.3, 335), (154.8, 350), (155.2, 365),
                (155.8, 380), (157, 395), (158.3, 408), (159.5, 420), (160.3, 430), (161.2, 440.5), (155, 445), (152.8, 446), (155.5, 452), (158, 460),
                (159.3, 470), (159, 477), (156, 479), (155.5, 487), (153, 494.5), (150, 496.5), (147, 498.5), (144, 497), (142, 496), (138.5, 491),
                (137, 489.5), (134, 486.5), (132, 478), (130.5, 467), (130, 457), (130.2, 449.5), (124, 448.5), (118.5, 447), (117, 440), (114.8, 425),
                (113, 410), (111.3, 395), (109.5, 380), (109, 370), (108.3, 355), (108, 340), (108.6, 325), (109.3, 310), (110.5, 295), (112, 280),
                (113.5, 265), (115, 250)), ((142, 236), (131, 340), (139, 446)), 1),
    "run": Arm(((70, 247.8), (80, 243.3), (90, 238.5), (100, 233.7), (110, 228.5), (120, 223.4), (130, 218.6), (136, 215.8), (140, 214.8), (148, 214.2),
                (153.5, 215.2), (158, 219), (161.4, 224.6), (163.8, 231), (164.6, 238), (164, 246.5), (162.5, 252.5), (159, 260), (154.5, 265.5),
                (149, 270.6), (140, 275.3), (130, 279.9), (125, 282.3), (119, 285.5), (110, 290.6), (100, 296.3), (90, 301.5), (87, 303), (94, 317),
                (102, 333), (107, 338), (112, 346.5), (116.5, 354), (120.6, 361), (121, 365.5), (120.4, 368.8), (122, 371.4), (126, 374.3), (132, 377.3),
                (137, 381.5), (140.5, 387), (142.4, 393), (142, 398), (139.8, 402), (135, 405.4), (129, 409), (122.5, 412.9), (119.5, 414.2), (115, 412),
                (109.5, 407.5), (104.3, 402), (100.3, 396.6), (97, 392.3), (94, 388.2), (92.8, 386.8), (86.5, 389.3), (79.5, 390.2), (75.6, 388), (72, 381),
                (61, 360), (48, 334), (37, 312), (30.5, 286), (35, 270), (56, 252)), ((142, 236), (59, 289), (113, 388)), 0,
               ((((66, 250), (80, 243.6), (90, 238.9), (100, 234.1), (110, 228.9), (120, 223.8), (128, 220)), 1.9, 1.0, (92, 56, 36)),
                (((120.6, 370.2), (125.5, 374.6), (131, 377.6), (136, 381.8), (139.5, 387.3), (141.2, 393.5)), 1.4, 1.0, (112, 72, 52)))),
}
#: So far on both sides of the elbow the arm bends (px).
ROUND_THE_ELBOW = 30
#: The pictures of his hand on its way to the waist: whose arm it is, how far the upper arm stands back from the vertical and how far the elbow is
#: bent (degrees; where he stands it is 6 and 10). It sets off and comes to rest with ease. The last once more, for the blink while he stands so.
WAIST = (("own", 8.8, 14.6), ("own", 16.2, 25.4), ("own", 26.3, 40.2), ("run", 37.2, 56.2), ("run", 47.2, 71), ("run", 54.6, 81.9), ("run", 57.4, 86),
         ("run", 57.4, 86))


def without_the_arm(picture: np.ndarray, third: np.ndarray, fourth: np.ndarray) -> np.ndarray:
    """The picture (bytes) in which he stands, without his near arm (premultiplied). `third`, `fourth`: those pictures of his stretching, laid on
    it by the ground. Their coat is toned as his is round the arm; where the fourth shows the arm the coat's colours grow in."""
    own, (height, width) = premultiplied(picture), picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    farther = (np.interp(gy[:, 0], *FARTHER)[:, None] * np.clip((140 - gx) / 25, 0, 1)).astype(np.float32)
    lower = np.clip((gy - BELOW) / 14 + 0.5, 0, 1)[..., None]
    coat = sum(tidy(at(premultiplied(other), gx + farther, gy)) * share for other, share in ((fourth, 1 - lower), (third, lower)))
    gone = sum(wider(filled((height, width), ARMS["own"].outline), px) for px in range(4, 9)) / 5
    gone = np.maximum(gone, filled((height, width), HID) * np.clip((gy - 300) / 8, 0, 1) * np.clip((425 - gy) / 40, 0, 1))
    hole, away = gone > 0.02, wider(filled((height, width), ARM_AWAY), 3) > 0.02
    rows, columns = np.nonzero(hole)
    box = np.s_[rows.min() - 12:rows.max() + 13, max(columns.min() - 12, 0):columns.max() + 13]

    def coloured(of):
        return WARM(*(of[..., i] for i in range(3))) & (of[..., 3] > 0.99)
    less = (own - coat)[..., :3]
    known = coloured(own) & coloured(coat) & ~hole & ~away & (np.abs(less).max(axis=2) < 0.25)
    coat[box][..., :3] += grown_in(less[box], hole[box], known[box], 160) * coat[box][..., 3:]
    gone = gone[..., None]
    out = own * (1 - gone) + tidy(coat) * gone
    inner = hole & away
    grown = out.copy()
    grown[box][..., :3] = grown_in(out[box][..., :3], inner[box], (coloured(out) & ~inner)[box], 160)
    grown[..., 3] = 1
    return np.where(inner[..., None], own * (1 - gone) + grown * gone, out)


#: The colours that are his coat, without its lines and the belt.
WARM = (lambda r, g, b: (r > 0.78) & (g > 0.55) & (b < 0.62))


def at_the_waist(k: int, picture: np.ndarray, coat: np.ndarray, run: np.ndarray) -> np.ndarray:
    """Picture k of `WAIST` (bytes): on the `coat` without an arm (premultiplied) lies the arm of the `picture` he stands in (bytes) or of the run's
    (bytes, laid on it by the shoulder), turned at the shoulder and at the elbow; there the one turn goes over into the other."""
    whose, back, bend = WAIST[k]
    arm, shape = ARMS[whose], picture.shape[:2]
    shoulder, elbow, wrist = arm.joints
    cut_out = premultiplied({"own": picture, "run": run}[whose]) * wider(filled(shape, arm.outline), arm.more)[..., None]
    for points, width, ends, ink in arm.lines:
        cut_out = inked(cut_out, stroke(shape, points, width, ends), ink)

    def leans(upper, lower):
        return float(np.degrees(np.arctan2(upper[0] - lower[0], lower[1] - upper[1])))
    upper, fore = back - leans(shoulder, elbow), back - bend - leans(elbow, wrist)
    there = placed(shoulder, elbow, shoulder, upper, 1)
    end = placed(elbow, wrist, there, fore, 1)
    gx, gy = np.meshgrid(np.arange(shape[1], dtype=np.float32), np.arange(shape[0], dtype=np.float32))
    way = sum(np.subtract(b, a) / np.hypot(*np.subtract(b, a)) for a, b in ((shoulder, there), (there, end)))
    past = ((gx - there[0]) * way[0] + (gy - there[1]) * way[1]) / np.hypot(*way)
    share = np.clip(past / ROUND_THE_ELBOW / 2 + 0.5, 0, 1)
    share = share * share * (3 - 2 * share)
    above, below = turned_about(gx, gy, shoulder, shoulder, upper, elbow, 1), turned_about(gx, gy, elbow, there, fore, wrist, 1)
    out = straight(over(tidy(at(cut_out, *(u * (1 - share) + f * share for u, f in zip(above, below)))), coat))
    same = np.abs(out.astype(int) - picture).max(axis=2) <= 1
    out[same] = picture[same]
    return out
