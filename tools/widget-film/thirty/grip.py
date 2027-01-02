"""The older man gets up with a cane that keeps its length. In the take it grows: as he takes it up from the ground, holds it by its lower third and sets it up in front of him, the part
under his fist comes to its full length, and the part over it stays what it was, so that for a second and a half he holds a stick half as long again, which then melts away before his
face. Here the cane slides down through his fist: what is over the fist grows shorter as what is under it grows longer, the bent end comes down with it, and is in his hand as the tip
touches the ground.

- `slid` (the pack's pictures SLIDES): the shaft over his fist is cut to what is left of the cane's length, its bend is set on there;
- `melted` (MELTS): the crook that melts before his face is taken away, and what it lay on is the face of a later picture, turned and moved to where his head is.

Everything is in the pack's pixels (raws.py), what is written down by hand in figure units, to the right of his ground point and up from the ground.
"""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import raws

#: The line round his hand.
INK = np.float32([0.36, 0.24, 0.17])
#: The cane from the end of its bend to its tip, as it is where he stands and where it lies beside him; and how much of it is the bend.
LONG, BEND = 600.0, 88.0
SLIDES, MELTS = range(52, 87), range(87, 96)
#: By picture: where the shaft comes out of his fist, and the end of its bend. From picture 55 on both are found in the picture.
HELD = {52: ((185.6, 400), (392, 678)), 53: ((186.7, 434), (377, 723)), 54: ((185.4, 461), (353.6, 770))}
#: By picture: the tip.
TIP = {52: (40, 169), 54: (24, 86), 56: (48, 57), 58: (108, 64), 60: (150, 90)}


def _places(picture: np.ndarray, take: raws.Take) -> tuple[np.ndarray, np.ndarray]:
    x, y = raws.grid(*picture.shape[:2])
    return (x - take.origin[0]) / take.px, (take.origin[1] - y) / take.px


def _skin(picture: np.ndarray) -> np.ndarray:
    colour = picture[..., :3] / np.maximum(picture[..., 3:], 1e-3)
    return (picture[..., 3] > 0.9) & (colour[..., 2] > 0.5) & (colour[..., 0] > 0.8)


def _held(k: int, picture: np.ndarray, take: raws.Take) -> tuple[np.ndarray, np.ndarray]:
    """Where the shaft comes out of his fist, and the end of its bend (figure units)."""
    if k in HELD:
        return tuple(np.array(v, float) for v in HELD[k])
    right, up = _places(picture, take)
    firm = (picture[..., 3] > 0.5) & (right > 120)
    ys, xs = np.nonzero(firm)
    end = np.array([right[0, xs[ys == ys.min()].max()], up[ys.min(), 0]])
    skin, at = _skin(picture), []
    for y in range(ys.min() + int(BEND * take.px), ys.max()):
        row = np.nonzero(firm[y])[0]
        run = np.split(row, np.nonzero(np.diff(row) > 1)[0] + 1)
        run = min(run, key=lambda r: abs(r.mean() - (at[-1][0] if at else r.mean())))
        if skin[y, run[0]:run[-1] + 1].sum() > 3 or len(run) > 46 * take.px:
            break
        at.append((run.mean(), y))
    at = np.array(at)[:-2]
    lean, mid = np.polyfit(at[:, 1], at[:, 0], 1)
    fist = at[-1, 1] + 3
    return np.array([(mid + lean * fist - take.origin[0]) / take.px, (take.origin[1] - fist) / take.px]), end


@lru_cache(None)
def left_over(k: int) -> float:
    """How much of the cane is still over his fist in a picture (figure units)."""
    take = raws.take("old.rise")
    at = []
    for j in range(k - 1, k + 2):
        fist, end = _held(min(max(j, SLIDES[0]), SLIDES[-1]), take.frame(min(max(j, SLIDES[0]), SLIDES[-1])), take)
        tip = [np.interp(j, list(TIP), [v[c] for v in TIP.values()]) for c in (0, 1)]
        at.append(min(LONG - float(np.hypot(*(fist - tip))), float(np.hypot(*(end - fist)))))
    return float(np.mean(at)) * float(np.clip((62 - k) / 6, 0, 1))


def slid(k: int, picture: np.ndarray, take: raws.Take) -> np.ndarray:
    fist, end = _held(k, picture, take)
    right, up = _places(picture, take)
    # the line of the shaft: from his fist to where its bend begins
    way = (end - fist) / np.hypot(*(end - fist))
    whole = float((end - fist) @ way)
    for _ in range(3):                                                      # the end of the bend lies beside the shaft's line
        at = []
        for s in np.arange(30.0, whole - BEND, 6.0):
            q = np.arange(-26, 26.5, 1.0)
            x = np.float32(take.origin[0] + (fist[0] + way[0] * s + way[1] * q) * take.px)[None]
            y = np.float32(take.origin[1] - (fist[1] + way[1] * s - way[0] * q) * take.px)[None]
            cover = cv2.remap(picture[..., 3], x, y, cv2.INTER_LINEAR)[0]
            if cover.sum() > 6:
                at.append((s, float((cover * q).sum() / cover.sum())))
        if len(at) < 4:
            break
        lean, mid = np.polyfit(*np.array(at).T, 1)
        turn = np.arctan(lean)
        way = np.array([way[0] * np.cos(turn) + way[1] * np.sin(turn), way[1] * np.cos(turn) - way[0] * np.sin(turn)])
        fist = fist + mid * np.array([way[1], -way[0]])
        whole = float((end - fist) @ way)
    along = (right - fist[0]) * way[0] + (up - fist[1]) * way[1]
    across = (right - fist[0]) * way[1] - (up - fist[1]) * way[0]
    over = left_over(k)
    bend = np.clip(along - (over - BEND) + 0.5, 0, 1)
    there = along + bend * (whole - over)
    x = take.origin[0] + (fist[0] + way[0] * there + way[1] * across) * take.px
    y = take.origin[1] - (fist[1] + way[1] * there - way[0] * across) * take.px
    new = np.clip(cv2.remap(picture, np.float32(x), np.float32(y), cv2.INTER_CUBIC, borderValue=0), 0, 1)
    new[..., :3] = np.minimum(new[..., :3], new[..., 3:])
    if over < 1:
        new[:] = 0
    # his hand stays as it is, with the line round it: the first of its skin from above, and the line's width over that
    edge = []
    for q in np.arange(-16.0, 16.5, 1.0):
        s = np.arange(40.0, -40.0, -0.5)
        row = cv2.remap(picture, np.float32(take.origin[0] + (fist[0] + way[0] * s + way[1] * q) * take.px)[None],
                        np.float32(take.origin[1] - (fist[1] + way[1] * s - way[0] * q) * take.px)[None], cv2.INTER_LINEAR)
        first = np.nonzero(_skin(row)[0])[0]
        if len(first):
            edge.append((q, s[first[0]]))
    edge = np.array(edge)
    curve = np.polyfit(edge[:, 0], edge[:, 1], 2)
    skin = np.polyval(curve, np.clip(across, -17, 17))
    hand = skin + 5.5 - 5.5 * np.clip((across - 12) / 6, 0, 1)
    change = np.clip((along - hand) * take.px + 0.5, 0, 1) * (np.abs(across) < 75)
    made = picture * (1 - change[..., None]) + new * change[..., None]
    line = np.clip((along - skin) * take.px, 0, 1) * np.clip((skin + 6.5 - along) * take.px, 0, 1) * (np.abs(across) < 17)
    made[..., :3] += line[..., None] * (np.minimum(made[..., :3], INK * made[..., 3:]) - made[..., :3])
    return made


#: By picture: what is cleared of the crook that melts: a polygon down to his hand (figure units).
CROOK = {
    87: ((99, 1010), (300, 1010), (300, 560), (236, 595), (231, 616), (221, 635), (206, 640), (184, 636), (160, 622), (136, 599), (99, 640)),
    88: ((95, 1010), (300, 1010), (300, 560), (236, 595), (231, 616), (221, 635), (206, 640), (184, 636), (160, 622), (136, 599), (117, 640), (95, 830)),
    89: ((90, 1010), (300, 1010), (300, 560), (236, 595), (231, 616), (221, 635), (206, 640), (184, 636), (160, 622), (136, 599), (117, 640), (117, 778), (90, 778)),
    90: ((84, 1010), (300, 1010), (300, 560), (236, 595), (231, 616), (221, 633), (206, 638), (184, 635), (160, 621), (136, 599), (112, 640), (112, 744), (84, 744)),
    91: ((90, 810), (300, 810), (300, 560), (236, 590), (231, 611), (221, 629), (206, 637), (184, 636), (160, 623), (136, 601), (118, 640), (118, 720), (90, 720)),
    92: ((97, 812), (300, 812), (300, 560), (238, 576), (231, 597), (214, 626), (194, 636), (170, 632), (151, 618), (136, 605), (132, 640), (132, 704), (97, 704)),
    93: ((109, 744), (300, 744), (300, 560), (239, 582), (227, 607), (208, 628), (184, 636), (160, 631), (139, 620), (120, 622), (112, 618), (100, 620), (100, 648), (109, 655)),
    94: ((143, 699), (300, 699), (300, 560), (239, 581), (227, 598), (208, 622), (189, 636), (170, 639), (146, 631), (127, 617), (112, 610), (104, 606), (98, 618), (98, 656), (96, 673), (127, 673)),
    95: ((157, 688), (300, 688), (300, 560), (239, 583), (217, 612), (198, 628), (174, 633), (150, 627), (132, 614), (115, 606), (106, 602), (104, 616), (104, 652), (134, 667)),
}
#: What the crook lay on is the head of this picture, which is clean there or is made so first; picture 90, whose cap is drawn askew, has the head that lies between its neighbours'.
FACE = {87: 86, 88: 86, 89: 88, 91: 92, 92: 96, 93: 96, 94: 96, 95: 96}
#: What counts as the head: so far to the right, down to his chin. While he bows it reaches further: the tuft of hair over his brow would be left out otherwise.
HEAD = ((-140, 985), (150, 985), (150, 650), (100, 606), (60, 596), (-20, 606), (-140, 660))
BOWED = ((-140, 985), (178, 985), (178, 660), (100, 606), (60, 596), (-20, 606), (-140, 660))
#: Where that head is laid by: all of it, or, while he nods, only what is next to the place.
BESIDE = {89: ((0, 930), (100, 930), (100, 700), (0, 700)), 91: ((10, 900), (110, 900), (110, 680), (10, 680))}


def _within(take: raws.Take, corners, soft: float) -> np.ndarray:
    at = np.array([[take.origin[0] + r * take.px, take.origin[1] - u * take.px] for r, u in corners])
    sheet = np.zeros((take.size[1], take.size[0]), np.uint8)
    cv2.fillPoly(sheet, [np.round(at * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
    return cv2.GaussianBlur(sheet.astype(np.float32) / 255, (0, 0), soft) if soft else sheet.astype(np.float32) / 255


def melted(k: int, picture: np.ndarray, take: raws.Take) -> np.ndarray:
    if k == 90:
        between, head = raws.towards(one_long(89, take.frame(89), take), one_long(91, take.frame(91), take), 0.5), _within(take, HEAD, 1.5)[..., None]
        picture = picture * (1 - head) + between * head
        gone = _within(take, CROOK[k], 0.6) * np.maximum(1 - head[..., 0], np.clip(_places(picture, take)[0] - 128, 0, 1))
        return _lined(k, picture * (1 - gone[..., None]), take)
    like = FACE[k]
    face, gone = one_long(like, take.frame(like), take), _within(take, CROOK[k], 0.6)
    warp = np.float32([[1, 0, -2.5 * (like - k)], [0, 1, -1.0 * (like - k)]])
    look = np.uint8((_within(take, BESIDE.get(k, HEAD), 0) > 0.5) & (gone < 0.02)) * 255
    stop = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6)
    fit, warp = cv2.findTransformECC(raws.grey(face), raws.grey(picture), warp, cv2.MOTION_EUCLIDEAN, stop, look, 5)
    head = _within(take, HEAD if k < 91 else BOWED, 0.8)[..., None]
    laid = np.clip(cv2.warpAffine(face * head, warp, take.size, flags=cv2.INTER_CUBIC, borderValue=0), 0, 1)
    laid[..., :3] = np.minimum(laid[..., :3], laid[..., 3:])
    print(f"   {k}: the head of {like}, turned {np.degrees(np.arctan2(warp[1, 0], warp[0, 0])):.1f} degrees, fits {fit:.3f}", flush=True)
    return _lined(k, picture * (1 - gone[..., None]) + laid * gone[..., None], take)


def _lined(k: int, picture: np.ndarray, take: raws.Take) -> np.ndarray:
    """The line round his hand, which was lost in the brown where the crook lay over it."""
    arc = np.array([c for c in CROOK[k] if 132 <= c[0] <= 240 and c[1] <= 640 and c != (132, 640)])
    arc = arc[np.argsort(arc[:, 0])]
    right, up = _places(picture, take)
    off = up - np.interp(right, arc[:, 0], arc[:, 1])
    line = np.clip((3 - np.abs(off + 2.5)) * take.px + 0.5, 0, 1) * ((right > arc[0, 0]) & (right < arc[-1, 0])) * ~_skin(picture)
    made = picture.copy()
    made[..., :3] += line[..., None] * (np.minimum(made[..., :3], INK * made[..., 3:]) - made[..., :3])
    return made


@lru_cache(16)
def _made(k: int) -> np.ndarray:
    take = raws.take("old.rise")
    return (slid if k in SLIDES else melted)(k, take.frame(k), take)


def one_long(k: int, picture: np.ndarray, take: raws.Take) -> np.ndarray:
    """The pack's picture `k` of his getting up with a cane of one length."""
    return _made(k) if k in SLIDES or k in MELTS else picture
