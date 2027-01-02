"""The older man's yawn was made on twos (stage.ON_TWOS): between two of its pictures his arm swings by 25 degrees, which no flow follows where the hand leaves the cane. There the
arm is taken out of both pictures, bent about the elbow into the pose between them, and laid on the body, which has hardly moved."""
from functools import lru_cache

import cv2
import numpy as np

import bridge as B
import colour
import stage as S

#: Read in the large pictures. The arm from the shoulder to the elbow goes straight from one picture to the next; the rest turns about the elbow.
UPPER = ("shoulder", "back", "back low", "front", "front low")
LOWER = ("fold", "fold low", "elbow", "elbow low", "under", "over", "cuff in up", "cuff in low", "cuff out up", "cuff out low", "thumb", "tip", "knuckle", "palm")
ARMS = {
    "old-yawn-1": {
        5: [(413, 367), (358, 456), (366, 520), (451, 440), (452, 520), (455, 545), (464, 561), (378, 576), (402, 622), (450, 663), (510, 614), (518, 638), (486, 673), (527, 651),
            (501, 681), (560, 666), (544, 722), (566, 692), (526, 699)],
        6: [(414, 367), (360, 454), (371, 520), (454, 450), (458, 520), (461, 533), (471, 545), (387, 576), (412, 611), (464, 636), (532, 581), (546, 605), (521, 643), (559, 613),
            (537, 648), (596, 622), (583, 682), (608, 657), (565, 668)],
        7: [(416, 367), (364, 454), (380, 520), (458, 450), (467, 516), (469, 521), (490, 529), (397, 572), (434, 602), (478, 613), (550, 543), (567, 559), (556, 606), (581, 561),
            (573, 601), (624, 557), (627, 621), (646, 592), (606, 609)],
        8: [(418, 368), (370, 445), (384, 500), (464, 445), (475, 490), (479, 507), (500, 505), (400, 547), (430, 582), (500, 589), (550, 498), (572, 505), (581, 551), (589, 505),
            (596, 548), (627, 484), (655, 541), (663, 512), (630, 543)],
        9: [(418, 370), (372, 445), (390, 495), (473, 445), (484, 480), (487, 487), (505, 476), (412, 540), (440, 570), (505, 572), (550, 452), (569, 455), (590, 496), (581, 449),
            (601, 485), (609, 411), (649, 461), (657, 431), (627, 473)],
        10: [(419, 371), (374, 445), (392, 490), (470, 425), (485, 452), (490, 462), (505, 446), (430, 540), (455, 562), (520, 550), (542, 411), (555, 409), (586, 439), (565, 398),
             (595, 426), (583, 354), (634, 390), (636, 360), (616, 406)],
        11: [(419, 372), (377, 445), (390, 485), (472, 412), (485, 427), (490, 435), (502, 407), (440, 522), (475, 547), (535, 530), (515, 385), (532, 376), (574, 393), (537, 362),
             (575, 375), (536, 312), (598, 317), (582, 294), (594, 345)],
        12: [(422, 372), (380, 445), (385, 480), (460, 390), (471, 401), (478, 408), (477, 385), (425, 507), (467, 521), (542, 516), (481, 361), (491, 349), (535, 349), (492, 331),
             (536, 334), (476, 287), (536, 267), (516, 250), (538, 295)],
        27: [(422, 372), (380, 445), (385, 480), (460, 390), (471, 401), (478, 408), (477, 385), (425, 507), (467, 521), (542, 516), (481, 361), (491, 349), (535, 349), (492, 331),
             (536, 334), (476, 287), (536, 267), (516, 250), (538, 295)],
        28: [(421, 371), (377, 445), (387, 480), (462, 405), (475, 418), (481, 426), (487, 400), (442, 517), (480, 542), (539, 520), (494, 376), (509, 365), (552, 374), (511, 349),
             (555, 355), (504, 302), (565, 292), (544, 273), (562, 317)],
        29: [(422, 370), (375, 445), (386, 480), (465, 412), (479, 437), (484, 446), (492, 427), (430, 525), (462, 555), (530, 532), (512, 399), (530, 388), (569, 408), (534, 375),
             (572, 392), (538, 326), (598, 335), (580, 307), (590, 362)],
        30: [(422, 369), (372, 445), (385, 480), (462, 410), (476, 450), (481, 466), (497, 452), (420, 532), (450, 566), (510, 559), (530, 423), (546, 420), (577, 452), (556, 411),
             (586, 437), (570, 367), (627, 396), (616, 361), (610, 416)],
        31: [(419, 368), (369, 445), (382, 490), (460, 420), (471, 475), (476, 489), (497, 478), (405, 540), (435, 576), (500, 572), (545, 459), (559, 461), (580, 502), (573, 453),
             (593, 490), (595, 421), (642, 460), (644, 433), (622, 475)],
        32: [(416, 367), (366, 449), (381, 504), (461, 449), (469, 501), (470, 507), (494, 506), (396, 553), (429, 585), (490, 591), (552, 506), (564, 515), (568, 565), (580, 516),
             (582, 562), (619, 503), (639, 563), (651, 536), (620, 561)],
        33: [(413, 367), (362, 449), (375, 519), (453, 449), (460, 514), (461, 524), (476, 528), (386, 560), (420, 598), (473, 618), (536, 555), (552, 577), (536, 621), (565, 583),
             (553, 624), (609, 586), (604, 652), (626, 624), (584, 637)],
        34: [(413, 366), (359, 449), (372, 524), (452, 449), (458, 521), (460, 533), (475, 552), (381, 567), (409, 610), (466, 653), (519, 596), (529, 626), (499, 662), (540, 638),
             (509, 668), (570, 651), (565, 713), (589, 680), (546, 698)],
        35: [(413, 366), (359, 449), (372, 526), (452, 449), (458, 521), (460, 547), (471, 566), (380, 567), (409, 617), (450, 666), (509, 613), (520, 647), (485, 678), (529, 658),
             (500, 689), (555, 668), (527, 718), (563, 697), (520, 702)],
    }
}
HAND = ("cuff out up", "thumb", "knuckle", "tip", "palm", "cuff out low")
#: Where the hand lies before the face, which is as light as it is: its contour.
FIST = [(492, 331), (485, 315), (480, 300), (476, 289), (482, 286), (491, 294), (495, 303), (497, 292), (500, 277), (502, 262), (506, 254), (516, 249), (529, 255), (535, 261), (538, 270),
        (539, 280), (538, 295), (536, 315), (536, 334)]
CONTOURS = {"old-yawn-1": {12: FIST, 27: FIST,
                           28: [(515, 348), (511, 335), (507, 322), (504, 312), (501, 304), (506, 301), (512, 306), (517, 316), (520, 321), (523, 312), (527, 297), (530, 284), (535, 275),
                                (543, 270), (552, 271), (560, 277), (564, 287), (565, 300), (562, 315), (557, 332), (553, 353)]}}
#: The middle of the cuff and of the hand in the pictures of the pairs (the others lie at the last one before them): the take tints both, and differently from picture to picture.
ENDS = {
    "old-yawn-1": {0: ((507, 663), (535, 685)), 5: ((508, 660), (535, 680)), 6: ((541, 627), (578, 645)), 7: ((569, 582), (605, 588)), 8: ((585, 523), (625, 519)), 9: ((581, 470), (618, 450)),
                   10: ((576, 417), (600, 387)), 11: ((554, 377), (563, 340)), 12: ((513, 340), (514, 305)), 28: ((532, 360), (537, 325)), 29: ((553, 387), (566, 356)), 30: ((569, 431), (596, 397)),
                   31: ((576, 476), (608, 456)), 32: ((573, 540), (610, 537)), 33: ((551, 601), (588, 608)), 34: ((519, 648), (553, 678)), 35: ((508, 668), (537, 690))}
}
#: The colour of the resting hand, of its cuff and of the sleeve.
SKIN, CUFF, SLEEVE = (np.array(c, np.float32) / 255 for c in ((250, 222, 184), (248, 229, 190), (250, 239, 201)))


def known(take: str, j: int) -> bool:
    """Whether the arm swings from the picture `j` of the pairs to the next by these points."""
    return take in ARMS and j in ARMS[take] and j + 1 in ARMS[take]


def points(take: str, j: int) -> dict[str, np.ndarray]:
    return {n: np.array(p, float) for n, p in zip(UPPER + LOWER, ARMS[take][j])}


def arm(p: np.ndarray, at: dict, contour: list | None = None) -> np.ndarray:
    """Where the near arm is, its line with it: a soft mask."""
    q, c = colour.hsv(p)
    hull = lambda names: B.filled(cv2.convexHull(np.array([at[n] for n in names], np.float32))[:, 0].astype(float))
    near = cv2.dilate(np.maximum(hull(UPPER + ("fold", "elbow", "elbow low", "under", "over", "fold low")), hull([n for n in LOWER if contour is None or n not in HAND[1:-1]])), B.disc(13 if contour is None else 6))
    if contour is not None:
        above = (S.GY < min(at["cuff out up"][1], at["cuff out low"][1]) + 2).astype(np.uint8)
        within = near & (1 - above) | cv2.dilate(B.filled(np.array(contour, float)), B.disc(2))
        near = within
    lilac = (q[..., 0] > 200) & (q[..., 0] < 350) & (q[..., 1] > 0.10)                                         # what the blue left between the hand and the scarf
    light = ((q[..., 2] > 0.70) & (q[..., 1] < 0.46) & (p[..., 3] > 0.6) & (near > 0) & ~lilac).astype(np.uint8)
    light = cv2.morphologyEx(light, cv2.MORPH_CLOSE, B.disc(3)) & near
    light = cv2.morphologyEx(light, cv2.MORPH_OPEN, B.disc(2))
    _, lab, stats, _ = cv2.connectedComponentsWithStats(light, connectivity=4)
    core = (lab == 1 + int(np.argmax(stats[1:, 4]))).astype(np.uint8)
    holes, _ = cv2.findContours(core, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    core = cv2.drawContours(np.zeros_like(core), holes, -1, 1, -1)
    other = (q[..., 1] > 0.55) & (q[..., 2] > 0.5) & (p[..., 3] > 0.9)                                          # cloth, scarf and cane beside it
    edge = cv2.dilate(core, B.disc(4)) & (~(other | lilac & (q[..., 2] > 0.45))).astype(np.uint8)
    if contour is not None:
        edge = edge & (within | (1 - above))
    return S.blurred(cv2.morphologyEx(core | edge, cv2.MORPH_CLOSE, B.disc(1)).astype(np.float32), 0.6)


def coloured(p: np.ndarray, k: int) -> np.ndarray:
    """The yawn's picture `k` with the hand, the cuff and the sleeve in their colours: each of them is a patch of light shut in by lines."""
    ends = ENDS["old-yawn-1"]
    cuff, hand = ends[max(j for j in ends if j <= max((k - S.ON_TWOS["old-yawn-1"]) // 2, 0))]
    q, c = colour.hsv(p)
    light = ((q[..., 2] > 0.80) & (q[..., 1] < 0.52) & (p[..., 3] > 0.9)).astype(np.uint8)
    _, lab = cv2.connectedComponents(light, connectivity=4)
    gain, done = np.ones((S.H, S.W, 3), np.float32), np.zeros((S.H, S.W), np.uint8)
    for (x, y), goal, share in ((hand, SKIN, 0.85), (cuff, CUFF, 0.85), ((400, 470), SLEEVE, 1.0)):
        part = lab[y - 9:y + 10, x - 9:x + 10]
        which = np.bincount(part[part > 0]).argmax() if (part > 0).any() else 0
        if not which:
            continue
        m = (lab == which) & (done == 0)
        if goal is SLEEVE:                                                       # only where it has lost its blue: the wash's own shade stays
            weight = S.wide(m.astype(np.float32), 9)
            soft = np.dstack([S.wide(c[..., i] * m, 9) for i in range(3)]) / np.maximum(weight, 1e-3)[..., None]
            lost = np.clip(soft[..., 1:2] * 0.825 / np.maximum(soft[..., 2:], 1e-3), 1, 1.35)
            f = np.dstack([np.ones_like(lost), 1 - 0.06 * np.clip((lost - 1) / 0.2, 0, 1), lost])
        else:
            f = np.broadcast_to(1 + share * (goal / np.median(c[m], 0) - 1), gain.shape)
        m = cv2.dilate(m.astype(np.uint8), B.disc(2)) & (1 - done)
        gain = np.where(m[..., None] > 0, f, gain)
        done |= m
    soft = np.dstack([S.blurred(gain[..., i], 0.8) for i in range(3)])
    return S.tidy(np.dstack([p[..., :3] * soft, p[..., 3]]))


S.MENDED["old-yawn-1"] = coloured


#: From which picture comes what the arm covers, where the nearest one has it covered too (a hand before the face); there the body of that picture is used all the way.
OTHER = {"old-yawn-1": {12: 11, 27: 28, 28: 29}}
#: Where the picture shows the hand's pale rim beside the hand: this comes out of the other one as well.
RIM = {"old-yawn-1": {28: [(486, 292), (524, 292), (524, 352), (508, 378), (486, 378)]}}


def front(p: np.ndarray, taken: np.ndarray) -> np.ndarray:
    """The front edge of his waistcoat (px from the left) in each row, also where the arm lies over it (`taken`): there it runs on from above to below."""
    q = colour.hsv(p)[0]
    cloth = (q[..., 0] > 33) & (q[..., 0] < 52) & (q[..., 1] > 0.55) & (q[..., 2] > 0.7) & (p[..., 3] > 0.9) & (taken < 0.02)
    rows, edge = [], []
    for y in range(int(S.ORIGIN[1]) - 750, int(S.ORIGIN[1]) - 405):
        xs = np.nonzero(cloth[y])[0]
        if len(xs) and not (taken[y, xs[-1] - 2:xs[-1] + 14] > 0.02).any() and p[y, xs[-1] + 14, 3] < 0.1:
            rows.append(y)
            edge.append(xs[-1])
    return np.interp(np.arange(S.H), rows, edge)


@lru_cache(6)
def apart(take: str, j: int, other: int) -> tuple[np.ndarray, np.ndarray]:
    """Picture `j` of the pairs, taken apart: the arm, and the body without it. What the arm covers comes out of the picture `other`, and where that has the arm too, out of the cloth round it."""
    a, b = (S.picture(take, S.ON_TWOS[take] + 2 * k) for k in (j, other))
    ma, mb = (arm(p, points(take, k), CONTOURS.get(take, {}).get(k)) for p, k in ((a, j), (b, other)))
    fists = [cv2.dilate(B.filled(cv2.convexHull(np.array([points(take, k)[n] for n in HAND], np.float32))[:, 0].astype(float)), B.disc(5)) for k in (j, other)]
    wide_a, wide_b = (cv2.dilate((m > 0.02).astype(np.uint8), B.disc(4)) | f for m, f in zip((ma, mb), fists))
    if j in RIM.get(take, {}):
        wide_a = wide_a | B.filled(np.array(RIM[take][j], float))
    if OTHER.get(take, {}).get(other, j) != j:                                   # that one is itself put together
        b, wide_b = apart(take, other, OTHER[take][other])[1], np.zeros_like(wide_b)
    beside = (cv2.dilate(wide_a, B.disc(45)) > 0) & (wide_a + wide_b == 0) & (cv2.Laplacian(S.blurred(S.grey(a), 1.0), cv2.CV_32F) > 0.02)
    v = S.flow(a, b)[beside]
    gone = np.median(v[np.hypot(*v.T) < 8], 0)                                   # the body itself leans a pixel or two
    b, wide_b = S.shifted(b, *-gone), (S.shifted(np.dstack([wide_b.astype(np.float32)] * 4), *-gone)[..., 3] > 0.02).astype(np.uint8)
    cloth = ((wide_a + wide_b == 0) & (colour.hsv(a)[0][..., 2] > 0.7) & (colour.hsv(a)[0][..., 1] > 0.55) & (a[..., 3] > 0.9)).astype(np.float32)
    weight = S.wide(cloth, 14)
    tone = np.dstack([S.wide(a[..., c] * cloth, 14) for c in range(4)]) / np.maximum(weight, 1e-3)[..., None]
    tone = tone * (S.GX < front(a, wide_a)[:, None])[..., None]
    soft = lambda m: np.clip(S.blurred(m.astype(np.float32), 0.8), 0, 1)[..., None]
    under = b * (1 - soft(wide_b)) + tone * soft(wide_b)
    return a * ma[..., None], S.tidy(a * (1 - soft(wide_a)) + under * soft(wide_a))


def between(take: str, t: float) -> np.ndarray:
    """The take at the time `t` of its pairs."""
    j = int(np.floor(t))
    w = t - j
    of = OTHER.get(take, {})
    (arm_a, body_a), (arm_b, body_b) = apart(take, j, of.get(j, j + 1)), apart(take, j + 1, of.get(j + 1, j))
    a, b = points(take, j), points(take, j + 1)
    root = lambda p: (p["fold"] + p["elbow low"] + p["elbow"]) / 3
    goal = {n: a[n] * (1 - w) + b[n] * w for n in UPPER}
    ra, rb = root(a), root(b)
    for n in LOWER:
        va, vb = a[n] - ra, b[n] - rb
        ta, tb = np.arctan2(va[1], va[0]), np.arctan2(vb[1], vb[0])
        an, le = ta + ((tb - ta + np.pi) % (2 * np.pi) - np.pi) * w, np.hypot(*va) * (1 - w) + np.hypot(*vb) * w
        goal[n] = ra * (1 - w) + rb * w + (le * np.cos(an), le * np.sin(an))
    row = lambda p: np.array([p[n] for n in UPPER + LOWER], float)
    bent = [B.bent(layer, B.spline(row(goal), row(p), give=0.01)) for layer, p in ((arm_a, a), (arm_b, b))]
    limb = B.run_into(*bent, w, low=0.4, high=0.6)
    if of.get(j + 1) == j:                                                       # the hand comes before the face, which is seen whole in the first of the two
        body = S.warp(body_a, S.flow(body_a, body_b), w)
    elif of.get(j) == j + 1:
        body = S.warp(body_b, S.flow(body_b, body_a), 1 - w)
    else:
        body = S.between(body_a, body_b, w)
    return S.tidy(limb + body * (1 - limb[..., 3:]))
