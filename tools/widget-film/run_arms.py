"""The child's first and last steps of a run (small_acts.py, `DASH`): four pictures between his walk and his run.

In the walk his arms hang, his coat hangs a little farther back and the tail of his scarf lower; in the run his arms are bent. Side by side that
is a cut. Here the run's pictures 1, 2, 15 and 16 get all three in between, so that the arms bend over three tenths of a second as he starts (1
and 2 stand after the walk's picture 6) and open over three as he stops (15 and 16 stand before the walk's first). Head and legs are the run's own.

The run is drawn with one coat that only goes up and down: laid on one another by the hem, the middle of all its pictures is the coat without an
arm (`bare_coat`). The arms are cut from the picture itself (`ARMS`) and turned at shoulder and elbow; the far one goes behind the coat, the near
one over it. Nothing fades into anything.
"""
from __future__ import annotations

from typing import NamedTuple

import numpy as np
from PIL import Image, ImageDraw

from drawing import at, inked, one_piece, over, premultiplied, straight, stroke, tidy

#: So far each picture of the run is moved for its hem to lie on picture 2's (px right, px down): where the two differ least there.
HEM = ((-1, -17), (0, 1), (0, 0), (-1, -18), (-1, -4), (-1, 5), (-1, -16), (-1, -10), (0, 6), (-1, -9), (-1, -16), (-1, 3), (-1, 0), (-1, -18),
       (-1, -3), (0, 5), (0, -16), (0, -12), (0, 6), (0, -10))
#: The coat's outline in picture 2: down his back (where the line is drawn anew), round the hem and up his front, and along the scarf.
BACK = ((229, 181), (225.5, 188), (220, 202), (211.7, 221.7), (203.6, 250), (196, 283), (189.3, 316), (181.6, 347), (174.4, 378), (171.8, 391.5))
HEM_AND_FRONT = ((171, 393), (185, 399.5), (205, 405.6), (230, 408.9), (255, 407.6), (280, 401.6), (299, 392.5), (300.8, 391), (300.8, 380),
                 (298.7, 366), (297.5, 340), (298, 308), (298.6, 281), (299, 241), (299, 228), (298.4, 215), (296.6, 206.7), (293.4, 198.3), (291.6, 193.5))
SCARF = ((280, 188.5), (262, 183.5), (245, 181.5), (233, 183.5))
#: How many points of the outline are the hem, and the ink of the line down his back.
HEM_POINTS, INK = 7, (58, 42, 44)
#: Where the scarf's tail begins, how long it is (px to the left), and how far above the shoulder there is nothing of it.
TAIL = (216, 155, 75)
#: Down to this row (of picture 2), under the scarf, the coat does not move; so far on both sides of the elbow the arm bends (px).
CHEST, BEND = 192, 20


class Arms(NamedTuple):
    """The arms of one picture: each outline, and the joints: shoulder, elbow, wrist of the near arm, the far one's elbow (behind the coat). From
    `root` on to the left the far forearm is drawn on behind the coat: x, and there its upper and its lower edge with what each falls by a px to
    the left."""
    near: tuple
    far: tuple
    shoulder: tuple[float, float]
    elbow: tuple[float, float]
    wrist: tuple[float, float]
    behind: tuple[float, float]
    root: tuple[float, tuple[float, float], tuple[float, float]]


ARMS = {
    1: Arms(((228.3, 190.8), (235, 193), (245, 195), (255, 199.2), (261.7, 206.7), (265.2, 215.8), (262.5, 225), (257.5, 233.3), (250, 239.2), (241.7, 242),
             (231.7, 245.8), (221.7, 250.3), (211.7, 257.5), (201.7, 263.3), (198.7, 265.8), (197.5, 271.7), (198.8, 281.7), (201.3, 295), (203.7, 306.7),
             (204.2, 312.5), (208.3, 316.3), (216.7, 320.8), (222.5, 325.8), (224.2, 331.7), (223, 335.8), (222, 341.7), (221.7, 349.2), (215, 351.7),
             (206.7, 355.8), (196.7, 358.5), (189.8, 355.5), (185.7, 346.7), (182.3, 337.5), (179, 330.8), (176, 326.8), (168.3, 328.7), (161, 324.5),
             (155, 311), (149.5, 295), (146, 278.3), (144.5, 261.7), (144.8, 246), (151.5, 234), (160.5, 223.5), (174, 212.7), (196, 198.8), (211.4, 193),
             (221, 191), (225.8, 187.3)),
            ((298.5, 251), (308.3, 259.5), (318.3, 255.8), (331, 248.8), (344, 244), (345.5, 240), (351.5, 231.5), (360, 229), (366.5, 231), (376, 234),
             (383, 242.5), (384.3, 253.3), (382.3, 264.5), (376, 272), (362.5, 275), (362.3, 279), (358.2, 286), (344, 295.5), (329, 303), (312, 309.7),
             (298.5, 311.4)),
            (243, 217), (172, 258), (191, 320), (285, 287), (310, (258.9, 0.4), (310.2, 0.3))),
    2: Arms(((230.8, 193), (241.7, 194.7), (251.7, 198.7), (259.2, 205.8), (263.5, 215), (262.5, 224.2), (257.5, 233.3), (250, 239.2), (240, 242.5),
             (225.8, 246.3), (213.3, 254.7), (201.7, 262), (199.2, 265), (196, 271), (195.3, 277), (197.5, 290), (200, 301.7), (202, 308.3), (201, 314.2),
             (208.3, 317.5), (216.7, 323.3), (220.3, 330), (220.3, 335), (218.8, 340), (217.8, 345.8), (210.8, 349.8), (205, 353), (196.7, 355.8),
             (190, 354.3), (184, 350), (180, 347), (177.3, 337), (174.7, 328.8), (172, 326.2), (166.5, 327), (158.8, 324.3), (153.2, 312.5), (147.2, 295.5),
             (143.7, 277), (142.6, 258.3), (143.3, 246), (150.8, 232), (163.6, 217.4), (179, 208), (196, 198.8), (211.2, 192.6), (221, 191), (225.8, 186.5)),
            ((297.5, 249.5), (308.3, 260), (323, 255.3), (343, 248), (343.4, 244.5), (348.5, 236), (357.5, 232.3), (364.7, 234.5), (372.5, 235.5), (379.5, 243),
             (383, 253), (383, 267.3), (378, 275.3), (368, 279), (361, 279.3), (361.5, 284), (353, 294.5), (336, 303), (314, 310.5), (297.5, 311.4)),
            (242, 217), (170, 257), (187, 319), (285, 286), (310, (259.5, 0.35), (311, 0.25))),
    15: Arms(((228.3, 189.2), (241.7, 190.3), (251.7, 194.2), (259.2, 201.7), (262.8, 210.8), (261.2, 220), (255.8, 228.3), (248.3, 233.3), (236.7, 236.7),
              (225, 238.3), (213.3, 245.3), (203.3, 252), (195, 258), (192.6, 265), (193.8, 273.3), (195.3, 288.3), (197.7, 301.7), (198, 306.7), (205, 311.7),
              (212, 317.5), (215, 322.5), (213, 329.2), (213, 336.7), (205.8, 342.2), (198.3, 346.5), (191.7, 348.8), (185, 348.3), (178.7, 348), (175.6, 337),
              (172.2, 325.5), (169.5, 317.2), (164, 319.6), (157, 316), (150.7, 304), (144.7, 287), (140.9, 268.5), (139.6, 248.3), (140.4, 237.5),
              (147.5, 224.5), (161.3, 209), (179, 198), (196, 190.5), (211.4, 185.5), (221.4, 185.2), (226.3, 181.7)),
             ((297.5, 232), (313, 250), (329, 241.5), (344.5, 234), (344.8, 229.5), (350.3, 220), (359.5, 215.8), (370.5, 216), (381.5, 221.6), (387.2, 234.6),
              (387, 247.5), (379.5, 256), (368.3, 261), (368.2, 267.3), (360, 279.3), (336, 293.8), (314, 302.2), (297.5, 301.9)),
             (241, 211), (168, 249), (184, 311), (286, 278), (315, (249, 0.5), (301.8, 0.3))),
    16: Arms(((230.8, 216.7), (241.7, 214.7), (253.3, 215), (262.5, 218.7), (268.3, 225), (271.7, 234.2), (270.8, 242.5), (266.7, 251.7), (259.2, 259.2),
              (250, 265), (243.3, 270), (235, 281.7), (224, 296.7), (224.5, 303), (233.8, 314.6), (243.8, 326.3), (250.8, 335.2), (261.7, 334), (271.7, 336.4),
              (277, 339.2), (280.3, 343.5), (283.5, 351.5), (282.7, 360.5), (274, 368.3), (267, 373.3), (258.3, 375.4), (249.4, 370), (241, 363.3), (231.7, 357.2),
              (228.5, 360), (224.3, 363.8), (206, 355), (188, 337.8), (184.8, 336.5), (177.2, 322.5), (168, 304), (165.3, 291.7), (167.9, 279.5), (173.2, 267),
              (185, 252.7), (196.7, 237.7), (208.8, 225.5), (218.5, 220.8), (222.5, 214), (227.5, 205)),
             ((298, 301), (303.6, 300.4), (312, 303), (322.5, 305.8), (326.8, 302.9), (337.5, 300), (348.2, 305), (355.4, 314), (358, 323.3), (354.5, 338),
              (342.2, 348), (332.5, 346.3), (324.8, 341.8), (319.5, 347), (310.3, 349.6), (298, 351.3)),
             (250, 238), (197, 295), (240, 346), (285, 326), (304, (300.4, -0.1), (350.4, 0.05))),
}


class Pose(NamedTuple):
    """How a picture stands between walk and run: the near upper arm and the forearm turned by so many degrees (above nought towards the walk's
    hanging arm: down and back), both so many times as long; the far forearm turned down by `far` degrees and moved by `moved` px; the hem moved
    back by `hem` px at the front and at the back; the front of the trousers goes `lean` px to the right a px down; the scarf's tail
    hangs `tail` px lower at its end."""
    upper: float
    fore: float
    long: float
    far: float
    moved: tuple[float, float]
    hem: tuple[float, float]
    lean: float
    tail: float


#: The four pictures, by their number in the run: two as he starts, two as he stops.
POSES = {
    1: Pose(17, 22, 1.15, 62, (-21, 8), (-20, -6), 0.85, 58),
    2: Pose(7, 8, 1.06, 23, (-8, 3), (-9, -3), 0.4, 27),
    15: Pose(12, 15, 1.08, 42, (-23, 5), (-11, -4), 0.65, 14),
    16: Pose(8, 34, 1.15, 25, (-28, 19), (-18, -6), 0.5, 34),
}


def filled(shape: tuple[int, int], points, fine: int = 4) -> np.ndarray:
    """What the closed line holds, as coverage 0 ... 1."""
    image = Image.new("L", (shape[1] * fine, shape[0] * fine), 0)
    ImageDraw.Draw(image).polygon([((x + 0.5) * fine, (y + 0.5) * fine) for x, y in points], fill=255)
    return np.asarray(image.resize((shape[1], shape[0]), Image.BOX), np.float32) / 255


def moved(points, by) -> tuple:
    return tuple((x + by[0], y + by[1]) for x, y in points)


def turned_about(x: np.ndarray, y: np.ndarray, here, there, degrees: float, to, long: float) -> tuple[np.ndarray, np.ndarray]:
    """The points of the picture that come to (x, y) as it is turned by `degrees` (clockwise on the page) about `here`, which comes to `there`;
    between `here` and `to` it is `long` times as long, beyond it only moved on."""
    angle = np.deg2rad(degrees)
    c, s = np.cos(angle), np.sin(angle)
    dx, dy = x - there[0], y - there[1]
    px, py = dx * c + dy * s, -dx * s + dy * c
    way = np.subtract(to, here)
    length = np.hypot(*way)
    ux, uy = way / length
    along = np.clip(px * ux + py * uy, 0, length * long)
    less = along * (1 - 1 / long)
    return here[0] + px - ux * less, here[1] + py - uy * less


def placed(here, point, there, degrees: float, long: float) -> tuple[float, float]:
    """Where `point` comes to as the picture is turned by `degrees` (clockwise on the page) about `here`, which comes to `there`."""
    angle = np.deg2rad(degrees)
    (x, y), c, s = np.subtract(point, here) * long, np.cos(angle), np.sin(angle)
    return float(there[0] + x * c - y * s), float(there[1] + x * s + y * c)


def wider(mask: np.ndarray, px: int) -> np.ndarray:
    """The coverage grown by `px` on every side."""
    for _ in range(px):
        mask = np.maximum.reduce([mask] + [np.roll(mask, by, axis) for by in (-1, 1) for axis in (0, 1)])
    return mask


def drawn_on(arm: np.ndarray, root, gx: np.ndarray, gy: np.ndarray) -> np.ndarray:
    """The far forearm, from `root` on to the left the picture of itself to the right, between its own two lines."""
    x, (upper, upper_falls), (lower, lower_falls) = root
    past = np.clip(x - gx, 0, 26)
    within = (gy - upper - upper_falls * past) / (lower - upper + (lower_falls - upper_falls) * past)
    row = upper - upper_falls * past + within * (lower - upper - (lower_falls - upper_falls) * past)
    return np.where((past > 0)[..., None], tidy(at(arm, x + past, row)), arm) * (gx > x - 26)[..., None]


def bare_coat(pictures) -> np.ndarray:
    """The coat without an arm, where picture 2 has it: the middle of all the run's pictures, and the line of his back drawn anew."""
    laid = np.stack([np.roll(premultiplied(picture), (down, right), (0, 1)) for picture, (right, down) in zip(pictures, HEM)])
    shape = laid.shape[1:3]
    return inked(np.median(laid, axis=0) * filled(shape, BACK + HEM_AND_FRONT + moved(SCARF, (0, -4)))[..., None], stroke(shape, BACK, 1.7), INK)


def between(k: int, picture: np.ndarray, bare: np.ndarray) -> np.ndarray:
    """The run's picture k (bytes) with his arms and his coat between walk and run; `bare` is the coat without an arm."""
    pose, arms, own, shape = POSES[k], ARMS[k], premultiplied(picture), picture.shape[:2]
    gx, gy = np.meshgrid(np.arange(shape[1], dtype=np.float32), np.arange(shape[0], dtype=np.float32))
    right, down = (-v for v in HEM[k])
    outline = moved(BACK + HEM_AND_FRONT + SCARF, (right, down))
    near, far = (filled(shape, line) for line in (arms.near, arms.far))
    # Where the arm's outline runs up to the scarf the coat's own line is drawn: the arm is turned without that corner.
    sleeve = near * (1 - filled(shape, arms.near[-2:] + arms.near[:1]))
    # What stays: head and scarf above, the legs below; the trousers go on a little way up behind the hem.
    scarf = np.array(sorted(moved(SCARF + (BACK[1], HEM_AND_FRONT[-1]), (right, down))))
    below = np.clip(gy - np.interp(gx, scarf[:, 0], scarf[:, 1]) - 0.5, 0, 1)
    free = (gx < arms.shoulder[0] - 32) | (gy > arms.shoulder[1] - 20)
    gone = np.maximum.reduce([near, wider(near, 2) * free, wider(far, 2), wider(filled(shape, outline), 2) * below])
    rest = own * (1 - gone)[..., None]
    hem = np.array(outline[len(BACK):len(BACK) + HEM_POINTS])
    waist = np.interp(gx[0], hem[:, 0], hem[:, 1])
    top, legs = (one_piece(rest * part[..., None]) for part in (gy <= waist[None] - 1, gy > waist[None] - 1))
    corner = hem[-1, 0] + pose.hem[0]
    first = np.rint(waist).astype(int) + 4
    rising = np.clip(first[None] - gy, 0, None)
    lean = pose.lean * np.clip((gx - corner + 55) / 40, 0, 1)
    source = np.clip(gx + rising * lean, 0, shape[1] - 1)
    risen = np.where((rising > 0)[..., None], legs[first[np.rint(source).astype(int)], np.rint(source).astype(int)], legs)
    risen = risen * ((gy > waist[None] - 14) & ((rising == 0) | (gx < corner) | (gy > hem[-1, 1])))[..., None]

    # The coat: its hem goes back a little, less and less towards the scarf.
    share = np.clip((gy - down - CHEST) / (waist.max() - down - CHEST), 0, 1) ** 0.8
    back, front = (np.interp(gy, *np.array(sorted((y, x) for x, y in line)).T) for line in (outline[:len(BACK)], outline[len(BACK) + HEM_POINTS:-len(SCARF)]))
    across = np.clip((gx - back) / np.maximum(front - back, 1), 0, 1)
    shift = (pose.hem[1] + (pose.hem[0] - pose.hem[1]) * across) * share
    coat = tidy(at(bare, gx - shift - right, gy - down))

    # The far arm turns at its elbow behind the coat, the near one at the shoulder and at the elbow; there the one turn goes over into the other.
    hidden = drawn_on(own * far[..., None], arms.root, gx, gy)
    behind = tidy(at(hidden, *turned_about(gx, gy, arms.behind, np.add(arms.behind, pose.moved), pose.far, (arms.behind[0] + 1, arms.behind[1]), 1)))
    shoulder = (arms.shoulder[0] + float(shift[round(arms.shoulder[1]), round(arms.shoulder[0])]), arms.shoulder[1])
    upper = turned_about(gx, gy, arms.shoulder, shoulder, -pose.upper, arms.elbow, pose.long)
    elbow = placed(arms.shoulder, arms.elbow, shoulder, -pose.upper, pose.long)
    wrist = placed(arms.elbow, arms.wrist, elbow, pose.fore, pose.long)
    fore = turned_about(gx, gy, arms.elbow, elbow, pose.fore, arms.wrist, pose.long)
    way = np.subtract(elbow, shoulder) / np.hypot(*np.subtract(elbow, shoulder)) + np.subtract(wrist, elbow) / np.hypot(*np.subtract(wrist, elbow))
    past = ((gx - elbow[0]) * way[0] + (gy - elbow[1]) * way[1]) / np.hypot(*way)
    share = np.clip(past / BEND / 2 + 0.5, 0, 1)
    share = share * share * (3 - 2 * share)
    arm = tidy(at(own * sleeve[..., None], *(u * (1 - share) + f * share for u, f in zip(upper, fore))))
    # The scarf's tail, lower than the back of his head, bends down from its root on.
    bent = tidy(at(top, gx, gy - pose.tail * (np.clip(TAIL[0] - gx, 0, None) / TAIL[1]) ** 1.3))
    top = np.where((gy > arms.shoulder[1] - TAIL[2])[..., None], bent, top)
    out = behind
    for layer in (risen, coat, arm, top):
        out = over(layer, out)
    out = straight(out)
    same = np.abs(out.astype(int) - picture).max(axis=2) <= 1
    out[same] = picture[same]
    return out
