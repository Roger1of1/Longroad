"""The older man's cane does not stand by itself: in the takes in which his near hand leaves it (he stretches his back, he yawns) nobody held it. His far hand lies on the crook there, under
the near one, from before the near hand goes until it has come back; the arm it belongs to is behind his waistcoat. It is the drawing's own hand, a shade darker, and it keeps as still as the
cane does."""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import stage as S

#: Round the hand on the crook, with its cuff and the end of its sleeve (px of the canvas, read from HAND).
HAND = ("old-back-stretch-1", 2)
ROUND = [(500, 600), (512, 625), (514, 642), (520, 643), (531, 655), (546, 662.5), (557, 671.5), (562, 682), (564, 690), (563, 700), (560.5, 710), (556.5, 716.5), (548, 719.5),
         (530, 719.5), (521, 718), (518, 713), (520.5, 709), (524, 706), (522.5, 700.5), (512, 698), (506, 694), (499, 690), (494, 690), (484, 679.5), (470, 678), (455, 667), (440, 653), (425, 638), (425, 600)]
#: The far hand's shade.
FAR = np.array([0.955, 0.925, 0.91], np.float32)
#: Pictures of each take in which the cane stands free, and the time (of `stage.at`) from which each says what it looks like alone (its crook is drawn a little otherwise later on).
ALONE = {"old-back-stretch-1": [(0, 40)], "old-yawn-1": [(0, 24), (27, 64)]}


#: While he bends in the stretch the take shows his far fist at his back too. It cannot be there and on the cane: round it, by the take's picture (px of the canvas), and where the end of his
#: scarf, which it hid, meets the waistcoat and where its tip is.
BACK = {16: [(336, 504), (347, 503), (342, 520), (339, 540), (335, 560), (331, 578), (330, 563), (332, 545), (333.5, 520)],
        17: [(332, 496), (349, 490), (343, 519), (340, 540), (336.5, 560), (332, 580), (328, 597), (324, 610), (321, 628), (316, 626), (311, 610), (309.5, 598), (316, 590), (319.5, 577),
             (321.5, 560), (323, 537), (325, 508)],
        18: [(323, 490), (327, 486), (350, 482), (343, 519), (340, 538), (336, 560), (331, 580), (327, 600), (323, 617), (320, 632), (314, 632), (308, 624), (305, 612), (304, 600), (304, 590),
             (303, 586), (308, 584), (311.5, 570), (314, 560), (316.5, 546), (317.5, 515)],
        19: [(320, 489), (328, 481), (353, 476), (344, 519), (341, 538), (337, 560), (332, 580), (328, 598), (324, 612), (320, 631), (314, 630), (306, 623), (301, 611), (299, 600), (301, 592),
             (300, 585), (306, 566), (310, 556), (312, 545), (315, 520)],
        20: [(319.5, 481), (323, 475), (353, 470), (345, 519), (342, 540), (337, 562), (332, 583), (328, 598), (324, 612), (320, 628), (313, 626), (303, 619), (298, 607), (297, 598), (300, 590),
             (299, 584), (296, 580), (303, 563), (307, 552), (311, 540), (314, 520)],
        21: [(319.5, 480), (322, 475), (355, 470), (345, 519), (341, 540), (336, 562), (331, 583), (327, 600), (323, 613), (320, 628), (312, 625), (303, 616), (299, 604), (299, 592), (302, 586),
             (299, 581), (304, 563), (308, 550), (312, 540), (315, 520)],
        22: [(321, 486), (326, 476), (355, 471), (344, 519), (341, 540), (336, 560), (331, 582), (327, 598), (323, 612), (320, 626), (314, 623), (306, 615), (303, 602), (303, 590), (304, 583),
             (309, 580), (312, 566), (317, 559), (321, 550), (322.5, 533), (322, 510)],
        23: [(326, 489), (329, 476), (354, 471), (344, 519), (341, 540), (335, 565), (331, 582), (327, 600), (323, 612), (320, 616), (313, 609), (310, 601), (316, 592), (321, 586), (325.5, 575),
             (330.5, 560), (332.5, 545), (331.5, 515)],
        24: [(329, 487), (353, 478), (349, 495), (344, 512), (341.5, 524), (337, 508)]}
TAIL = ((340, 546), (322, 577), (299, 583))


def one_hand(p: np.ndarray, k: int) -> np.ndarray:
    """The stretch's picture k without the fist at his back: the scarf's end, and past it the ground."""
    if k not in BACK:
        return p
    fill = lambda q: S.blurred(cv2.fillPoly(np.zeros((S.H * 2, S.W * 2), np.uint8), [np.round(np.array(q) * 16).astype(np.int32)], 255, cv2.LINE_AA, 3).astype(np.float32) / 255, 1.0)
    half = lambda m: cv2.resize(m, (S.W, S.H), interpolation=cv2.INTER_AREA)[..., None]
    away = half(fill(BACK[k]))
    (ax, ay), (bx, by), (cx, cy) = TAIL
    red = half(fill([(ax + 12, ay - 20), (ax, ay), (bx, by), (cx, cy), (bx - 60, 400), (ax + 40, 400)]))
    line = half(S.blurred(cv2.polylines(np.zeros((S.H * 2, S.W * 2), np.uint8), [np.round(np.array([(ax + 3, ay - 5), (ax, ay), (bx, by), (cx, cy)]) * 16).astype(np.int32)], False, 255, 4, cv2.LINE_AA, 3).astype(np.float32) / 255, 0.8))
    u = np.clip((S.GY - 490) / 85, 0, 1)[..., None]
    shade = np.array([0.66, 0.235, 0.19]) * (1 - u) + np.array([0.53, 0.095, 0.08]) * u
    shade = shade * (1 - line) + np.array([0.24, 0.07, 0.05]) * line
    under = np.dstack([shade * np.maximum(red, line), np.maximum(red, line)]).astype(np.float32)
    return S.tidy(p * (1 - away) + under * away)


S.MENDED["old-back-stretch-1"] = one_hand


@lru_cache(4)
def alone(take: str, k: int) -> np.ndarray:
    """The cane by itself, as picture k has it."""
    p = S.picture(take, k)
    count, lab, stats, _ = cv2.connectedComponentsWithStats((p[..., 3] > 0.5).astype(np.uint8))
    j = min((j for j in range(1, count) if 5000 < stats[j, 4] < 20000), key=lambda j: abs(stats[j, 0] - 494))
    own = cv2.dilate((lab == j).astype(np.uint8), np.ones((5, 5), np.uint8)).astype(np.float32)
    other = cv2.dilate(((lab > 0) & (lab != j)).astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)
    return p * (own * (1 - other))[..., None]


def goes(a: np.ndarray, b: np.ndarray, far: int = 5) -> tuple[float, float]:
    """How far the cane of `b` stands from that of `a` (px right and down), by its foot, which nothing covers."""
    y0, y1, x0, x1 = 985, 1112, 548, 612
    look = lambda q: S.blurred(np.dstack([q[..., :3].mean(2) * 1.5 + 1 - q[..., 3], q[..., 3]]).astype(np.float32), 1.0)
    res = cv2.matchTemplate(look(b[y0 - far:y1 + far, x0 - far:x1 + far]), look(a[y0:y1, x0:x1]), cv2.TM_SQDIFF)
    _, _, (mx, my), _ = cv2.minMaxLoc(res)
    sub = lambda l, c, h: 0.5 * (l - h) / (l - 2 * c + h + 1e-9)
    fx = mx + (sub(res[my, mx - 1], res[my, mx], res[my, mx + 1]) if 0 < mx < 2 * far else 0)
    fy = my + (sub(res[my - 1, mx], res[my, mx], res[my + 1, mx]) if 0 < my < 2 * far else 0)
    return float(fx - far), float(fy - far)


@lru_cache(1)
def hand() -> np.ndarray:
    """The far hand with its cuff."""
    fine = np.zeros((S.H, S.W), np.uint8)
    cv2.fillPoly(fine, [np.round(np.array(ROUND) * 8).astype(np.int32)], 255, cv2.LINE_AA, 3)
    p = S.picture(*HAND) * (fine.astype(np.float32) / 255)[..., None]
    return np.dstack([p[..., :3] * FAR, p[..., 3]])


def held(p: np.ndarray, take: str, t: float) -> np.ndarray:
    """The picture (of the take's time t) with the far hand on the cane, behind everything of him that lies there."""
    free = alone(take, [k for since, k in ALONE[take] if t >= since][-1])
    cane, far = S.shifted(free, *goes(free, p)), S.shifted(hand(), *goes(S.picture(*HAND), p))
    y0, y1, x0, x1 = S.box(far, margin=4)
    w = (slice(y0, y1), slice(x0, x1))
    least, most = cv2.erode(cane[w], np.ones((3, 3), np.uint8)), cv2.dilate(cane[w], np.ones((3, 3), np.uint8))       # (a pixel to and fro is the same cane)
    unlike = S.blurred(np.maximum(p[w] - most, least - p[w]).max(2).clip(0), 0.7)
    front = np.clip((unlike - 0.11) / 0.08, 0, 1)
    shade = cv2.morphologyEx(((front > 0.5) & (p[w][..., 3] > 0.9) & (p[w][..., 0] < 0.6)).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))    # the near hand's shadow on the crook
    front = front * (1 - S.blurred(cv2.dilate(shade, np.ones((5, 5), np.uint8)).astype(np.float32), 0.7))
    solid = cv2.morphologyEx((front > 0.5).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))           # single specks are the paper's grain
    _, lab, stats, _ = cv2.connectedComponentsWithStats(solid, connectivity=8)
    for j, (x, y, wide, high, area) in enumerate(stats[1:], 1):                                                    # and what hangs on nothing is what a movement left behind
        if area < 400 and x > 0 and y > 0 and x + wide < solid.shape[1] and y + high < solid.shape[0]:
            solid[lab == j] = 0
    front = front * cv2.dilate(solid, np.ones((5, 5), np.uint8))
    seen = ((far[w][..., 3] > 0.5) & (front < 0.5)).astype(np.uint8)                                               # a hand that shows by a hair's breadth behind the other one only doubles its line
    if cv2.distanceTransform(np.pad(seen, 1), cv2.DIST_L2, 5).max() < 5:
        return p
    front = front[..., None]
    made = p.copy()
    under = far[w] + p[w] * (1 - far[w][..., 3:])
    made[w] = (p[w] + far[w] * (1 - p[w][..., 3:])) * front + under * (1 - front)
    return made
