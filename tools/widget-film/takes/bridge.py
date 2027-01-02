"""From a round of the walk into a round of the run and back: pictures between two drawings that are near in pose but not the same, drawn twice. The body and the near arm are
two layers; in each a few dozen points named by hand in one drawing of either round are followed through its neighbours by the optical flow. Each picture between has its
own place for every point (the forearm turns about its elbow, all else goes straight), both drawings are bent there, and only then are they run into each other."""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import stage as S

ARM = ["top", "shoulder front", "upper front", "elbow front", "fore front", "cuff front", "hand front", "tip", "hand back", "cuff back", "fore back", "elbow back", "upper back",
       "shoulder back"]
FORE = ["fore front", "cuff front", "hand front", "tip", "hand back", "cuff back", "fore back"]

#: The points by age and round, and the drawing they are read in (px on the canvas of `stage`).
POINTS = {
    "child": {
        "walk": (12, {
            "arm": [(440, 560), (470, 578), (485, 615), (498, 655), (512, 695), (523, 725), (531, 757), (520, 813), (478, 800), (453, 758), (427, 710), (408, 660), (400, 615), (408, 580)],
            "body": {"coat back 1": (384, 550), "coat back 2": (360, 620), "coat back 3": (338, 700), "hem back": (334, 747), "hem mid": (430, 773), "hem front": (507, 752), "coat front 3": (504, 700),
                     "coat front 2": (508, 620), "coat front 1": (520, 550), "coat front 0": (529, 500),
                     "thigh back 1": (378, 800), "thigh back 2": (412, 850), "knee back": (423, 885), "thigh front 1": (511, 800), "thigh front 2": (512, 850), "knee front": (508, 905), "knee low": (480, 940),
                     "shin low 1": (455, 951), "shin low 2": (405, 957), "trouser low": (347, 962), "trouser up": (338, 927), "shin up": (380, 905),
                     "heel back": (280, 935), "heel front": (315, 933), "toe": (293, 1033), "shoe front": (310, 975), "shoe back": (277, 975),
                     "far front 1": (535, 800), "far front 2": (538, 850), "far front 3": (537, 900), "far front 4": (533, 940), "far trouser front": (520, 1022), "far trouser back": (490, 1022),
                     "far back 2": (480, 980), "far heel up": (488, 1037), "far heel low": (485, 1075), "far toe": (572, 1070), "far instep": (525, 1040), "far sole": (530, 1081)},
        }),
        "walk above": (13, {
            "body": {"hair top": (540, 232), "hair back": (427, 300), "hair front": (599, 275), "nose": (593, 350), "chin": (582, 398), "collar back": (418, 370), "collar front": (546, 411),
                     "collar front low": (534, 457), "collar back low": (412, 448), "tail up 1": (365, 480), "tail up 2": (315, 522), "tail up 3": (262, 531), "tail tip up": (212, 527),
                     "tail low 0": (400, 495), "tail low 1": (365, 548), "tail low 2": (320, 574), "tail low 3": (288, 581), "tail tip low": (258, 588)},
        }),
        "run": (18, {
            "arm": [(468, 466), (492, 480), (497, 520), (468, 598), (495, 607), (531, 620), (565, 610), (588, 637), (568, 670), (512, 681), (455, 670), (400, 640), (388, 585), (410, 505)],
            "body": {"coat back 1": (394, 550), "coat back 2": (378, 620), "coat back 3": (353, 700), "hem back": (340, 753), "hem mid": (435, 779), "hem front": (531, 753), "coat front 3": (531, 700),
                     "coat front 2": (530, 620), "coat front 1": (531, 550), "coat front 0": (528, 500),
                     "thigh back 1": (365, 800), "thigh back 2": (385, 850), "knee back": (385, 880), "thigh front 1": (482, 800), "thigh front 2": (475, 850), "knee front": (465, 905), "knee low": (440, 952),
                     "shin low 1": (405, 960), "shin low 2": (355, 946), "trouser low": (313, 907), "trouser up": (320, 870), "shin up": (355, 875),
                     "heel back": (247, 853), "heel front": (287, 862), "toe": (232, 947), "shoe front": (268, 910), "shoe back": (237, 900),
                     "far front 1": (515, 810), "far front 2": (530, 855), "far front 3": (538, 905), "far front 4": (533, 945), "far trouser front": (510, 1025), "far trouser back": (462, 1025),
                     "far back 2": (459, 980), "far heel up": (462, 1055), "far heel low": (457, 1092), "far toe": (562, 1075), "far instep": (515, 1060), "far sole": (500, 1099),
                     "hair top": (512, 240), "hair back": (393, 305), "hair front": (570, 285), "nose": (565, 355), "chin": (547, 403), "collar back": (425, 383), "collar front": (538, 430),
                     "collar front low": (530, 462), "collar back low": (412, 440), "tail up 1": (340, 434), "tail up 2": (280, 423), "tail up 3": (215, 430), "tail tip up": (172, 490),
                     "tail low 0": (410, 465), "tail low 1": (355, 480), "tail low 2": (290, 478), "tail low 3": (232, 462), "tail tip low": (180, 505)},
        }),
    },
}


#: The near arm's points in every drawing that is bent: the flow loses them where the cuff passes the coat's edge.
ARMS = {
    "child": {
        "walk": {9: [(458, 571), (487, 585), (505, 607), (523, 630), (550, 665), (580, 701), (610, 743), (615, 770), (562, 775), (512, 755), (475, 710), (447, 670), (418, 618), (426, 593)],
                 10: [(452, 568), (482, 582), (499, 606), (516, 636), (536, 667), (563, 710), (587, 758), (588, 783), (530, 782), (498, 761), (458, 702), (435, 667), (413, 614), (421, 589)],
                 11: [(448, 564), (478, 578), (495, 610), (510, 645), (528, 682), (544, 720), (562, 770), (555, 805), (505, 785), (478, 757), (445, 710), (420, 655), (406, 610), (417, 578)],
                 12: [(440, 560), (470, 578), (485, 615), (498, 655), (512, 695), (522, 722), (532, 770), (520, 813), (475, 795), (453, 758), (427, 710), (408, 660), (400, 615), (408, 580)]},
        "run": {15: [(468, 430), (493, 441), (504, 479), (505, 544), (540, 533), (573, 523), (599, 493), (631, 515), (614, 550), (587, 585), (525, 612), (447, 600), (388, 548), (408, 477)],
                16: [(468, 440), (493, 451), (502, 490), (496, 561), (533, 556), (566, 553), (595, 526), (625, 550), (606, 585), (575, 613), (520, 630), (447, 625), (392, 560), (408, 485)],
                17: [(470, 454), (495, 466), (501, 500), (487, 580), (520, 584), (551, 587), (582, 567), (610, 600), (588, 628), (547, 655), (490, 655), (432, 637), (402, 570), (420, 490)],
                18: [(468, 466), (492, 480), (497, 520), (468, 598), (495, 607), (531, 620), (565, 610), (588, 637), (568, 670), (512, 681), (455, 670), (400, 640), (388, 585), (410, 505)],
                19: [(467, 472), (492, 487), (495, 520), (452, 603), (480, 622), (507, 642), (540, 636), (561, 660), (535, 698), (480, 697), (430, 675), (375, 635), (367, 590), (400, 510)]},
    },
}


#: Points of the body that the flow gives to the wrong leg, or that a hand hides, read by hand.
BODIES = {
    "child": {
        "walk": {9: {"thigh front 1": (454, 790), "thigh front 2": (452, 842), "knee front": (435, 900), "knee low": (405, 937), "thigh back 2": (340, 844), "thigh back 1": (345, 800), "knee back": (336, 902),
                     "far front 1": (541, 790)},
                 10: {"thigh front 1": (470, 790), "thigh front 2": (470, 850), "knee front": (458, 905), "knee low": (440, 942), "thigh back 2": (362, 849), "thigh back 1": (356, 800), "knee back": (366, 893),
                      "far front 1": (540, 790)},
                 11: {"thigh front 1": (480, 800), "thigh front 2": (490, 850), "knee front": (485, 905), "knee low": (460, 940), "shin low 1": (430, 950), "shin low 2": (375, 962), "knee back": (393, 895),
                      "thigh back 2": (377, 850), "thigh back 1": (362, 800), "far front 1": (541, 795)}},
        "run": {15: {"thigh back 1": (368, 790)}, 16: {"thigh back 1": (370, 790)}, 17: {"thigh back 1": (378, 790)}, 18: {"thigh back 1": (377, 793)}},
    },
}
#: Points that lie on his outline: each is moved to it, where it is near.
OUTLINE = ("coat back 1", "coat back 2", "coat back 3", "hem back", "coat front 0", "thigh back 1", "thigh back 2", "knee back", "shin up", "shin low 2", "heel back", "toe", "far front 1", "far front 2",
           "far front 3", "far front 4", "far toe", "far sole", "far heel low", "hair top", "hair back", "hair front", "nose", "chin", "tail up 1", "tail up 2", "tail up 3", "tail tip up", "tail low 1",
           "tail low 2", "tail low 3", "tail tip low")


def snapped(p: np.ndarray, at: dict[str, tuple], near: float = 14.0) -> dict[str, tuple]:
    lines_, _ = cv2.findContours((p[..., 3] > 0.5).astype(np.uint8), cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
    rim = np.concatenate([c[:, 0] for c in lines_ if len(c) > 60]).astype(float)
    made = dict(at)
    for n in OUTLINE:
        if n in at:
            d = np.hypot(rim[:, 0] - at[n][0], rim[:, 1] - at[n][1])
            j = int(np.argmin(d))
            if d[j] < near:
                made[n] = (float(rim[j, 0]), float(rim[j, 1]))
    return made


def followed(points: dict[str, tuple], a: np.ndarray, b: np.ndarray) -> dict[str, tuple]:
    """The points of drawing `a` in the next one, `b`: each by the middle of the flow round it, where he is."""
    v = S.flow(a, b, 2.0)
    inked = a[..., 3] > 0.5
    made = {}
    for name, (x, y) in points.items():
        x0, x1, y0, y1 = int(max(x - 7, 0)), int(min(x + 8, S.W)), int(max(y - 7, 0)), int(min(y + 8, S.H))
        here = inked[y0:y1, x0:x1]
        w = v[y0:y1, x0:x1][here] if here.sum() > 12 else v[y0:y1, x0:x1].reshape(-1, 2)
        dx, dy = np.median(w, 0)
        made[name] = (x + float(dx), y + float(dy))
    return made


def names(points: dict) -> dict[str, tuple]:
    """One flat list of names for the arm and the body."""
    made = {f"arm {n}": p for n, p in zip(ARM, points.get("arm", []))}
    made.update(points.get("body", {}))
    return made


# ---- bending a drawing to a pose

def spline(mine: np.ndarray, his: np.ndarray, step: int = 8, give: float = 0.02) -> tuple[np.ndarray, np.ndarray]:
    """Where each pixel of a picture in the pose `mine` lies in the drawing whose points are `his` (two maps for `cv2.remap`): a thin plate through all points, a little
    soft (`give`), so that two points read a few px wrong do not fold it."""
    q, p = mine / 100.0, his / 100.0
    far = lambda a, b: np.linalg.norm(a[:, None] - b[None], axis=2)
    bend = lambda r: np.where(r > 1e-6, r * r * np.log(np.maximum(r, 1e-6)), 0.0)
    n = len(q)
    k = np.zeros((n + 3, n + 3))
    k[:n, :n] = bend(far(q, q)) + give * np.eye(n)
    k[:n, n], k[:n, n + 1:] = 1, q
    k[n, :n], k[n + 1:, :n] = 1, q.T
    w = np.linalg.solve(k, np.vstack([p, np.zeros((3, 2))]))
    xs, ys = np.arange(0, S.W + step, step), np.arange(0, S.H + step, step)
    g = np.stack(np.meshgrid(xs, ys), -1).reshape(-1, 2) / 100.0
    f = (bend(far(g, q)) @ w[:n] + w[n] + g @ w[n + 1:]) * 100.0
    f = f.reshape(len(ys), len(xs), 2).astype(np.float32)
    at = np.float32([[1 / step, 0, 0], [0, 1 / step, 0]])
    full = cv2.warpAffine(f, at, (S.W, S.H), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)
    return full[..., 0], full[..., 1]


def bent(p: np.ndarray, maps) -> np.ndarray:
    made = cv2.remap(p, maps[0], maps[1], cv2.INTER_CUBIC, borderValue=0)
    return S.tidy(made) if p.ndim == 3 else np.clip(made, 0, 1)


def rounded(points: np.ndarray, each: int = 8) -> np.ndarray:
    """A closed line through the points, rounded."""
    n = len(points)
    made = []
    for i in range(n):
        a, b, c, d = (points[(i + j) % n] for j in (-1, 0, 1, 2))
        t = np.arange(each)[:, None] / each
        made.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.concatenate(made)


def filled(points: np.ndarray) -> np.ndarray:
    m = np.zeros((S.H, S.W), np.uint8)
    cv2.fillPoly(m, [np.round(points * 16).astype(np.int32)], 1, shift=4)
    return m


def disc(r: int) -> np.ndarray:
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))


#: The upper and the lower edge of the scarf's tail, from the collar to its tip.
TAIL = (("collar back low", "tail up 1", "tail up 2", "tail up 3", "tail tip up"), ("tail low 0", "tail low 1", "tail low 2", "tail low 3", "tail tip low"))


def ribbon(p: np.ndarray, mine: dict, his: dict, fine: int = 7, wide_: float = 1.5) -> np.ndarray:
    """The scarf's tail of a drawing (its points `his`), laid along the tail of the pose `mine`: strip by strip, so that it bends without a fold."""
    def rails(at):
        up, low = (np.array([at[n] for n in side], float) for side in TAIL)
        mid, half = (up + low) / 2, (up - low) / 2
        rows = np.concatenate([mid, half], 1)
        rows = np.concatenate([[2 * rows[0] - rows[1]], rows, [2 * rows[-1] - rows[-2]]])
        made = []
        for i in range(1, len(rows) - 2):
            a, b, c, d = rows[i - 1:i + 3]
            t = np.arange(fine)[:, None] / fine
            made.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
        made = np.concatenate(made + [rows[-2:-1]])
        on = lambda q, r, far: q + (q - r) * far / max(np.hypot(*(q - r)[:2]), 1e-6) * np.array([1, 1, 0, 0])
        return np.concatenate([[on(made[0], made[1], 14)], made, [on(made[-1], made[-2], 16)]])
    m, h = rails(mine), rails(his)
    mx, my = np.full((S.H, S.W), -9.0, np.float32), np.full((S.H, S.W), -9.0, np.float32)
    at = lambda r, i, t: r[i, :2] + t * r[i, 2:]
    for i in range(len(m) - 1):
        for t0, t1 in ((-wide_, 0.0), (0.0, wide_)):
            a, b = [at(m, i, t0), at(m, i + 1, t0), at(m, i + 1, t1), at(m, i, t1)], [at(h, i, t0), at(h, i + 1, t0), at(h, i + 1, t1), at(h, i, t1)]
            for tri in ((0, 1, 2), (0, 2, 3)):
                d, s_ = np.float32([a[j] for j in tri]), np.float32([b[j] for j in tri])
                u, v = d[1] - d[0], d[2] - d[0]
                if abs(u[0] * v[1] - u[1] * v[0]) < 0.5:
                    continue
                f = cv2.getAffineTransform(d, s_)
                x0, y0 = np.maximum(np.floor(d.min(0)).astype(int) - 1, 0)
                x1, y1 = np.minimum(np.ceil(d.max(0)).astype(int) + 2, [S.W, S.H])
                cell = np.zeros((y1 - y0, x1 - x0), np.uint8)
                cv2.fillConvexPoly(cell, np.round((d - [x0, y0]) * 16).astype(np.int32), 1, shift=4)
                gx, gy = S.GX[y0:y1, x0:x1], S.GY[y0:y1, x0:x1]
                on_ = cell > 0
                mx[y0:y1, x0:x1][on_] = (f[0, 0] * gx + f[0, 1] * gy + f[0, 2])[on_]
                my[y0:y1, x0:x1][on_] = (f[1, 0] * gx + f[1, 1] * gy + f[1, 2])[on_]
    return S.tidy(cv2.remap(p, mx, my, cv2.INTER_LINEAR, borderValue=0))


def run_into(a: np.ndarray, b: np.ndarray, w: float, low: float = 0.12, high: float = 0.32, most: float = 12.0) -> np.ndarray:
    """Two pictures already in one pose, run into each other: what they still lie apart is small, so the flow is kept small and smooth."""
    def near(p, q):
        v = S.flow(p, q, 0)
        v = np.dstack([S.blurred(v[..., c], 5.0) for c in range(2)])
        return v * np.minimum(1, most / np.maximum(np.hypot(v[..., 0], v[..., 1]), 1e-3))[..., None]
    p, q = S.warp(a, near(a, b), w), S.warp(b, near(b, a), 1 - w)
    apart = np.abs(p - q).max(2)
    apart = S.blurred(cv2.dilate(S.blurred(apart, 1.0), np.ones((5, 5), np.uint8)), 2.0)
    unlike = np.clip((apart - low) / (high - low), 0, 1)
    share = w * (1 - unlike) + (1.0 if w >= 0.5 else 0.0) * unlike
    return S.tidy(p * (1 - share[..., None]) + q * share[..., None])


class Drawing:
    """One drawing with its points, the near arm and the far one taken out of it."""

    def __init__(self, p: np.ndarray, at: dict[str, tuple], far_arm: bool = False):
        self.p, self.at = p, at
        q = cv2.cvtColor(np.where(p[..., 3:] > 0.05, p[..., :3] / np.maximum(p[..., 3:], 0.05), 0).clip(0, 1).astype(np.float32), cv2.COLOR_RGB2HSV)
        a = p[..., 3]
        arm = np.array([at[f"arm {n}"] for n in ARM])
        hand = np.mean([at[f"arm {n}"] for n in ("hand front", "tip", "hand back")], 0)
        skin = ((q[..., 2] > 0.84) & (q[..., 1] < 0.36) & (a > 0.3) & (np.hypot(S.GX - hand[0], S.GY - hand[1]) < 52)).astype(np.uint8)
        skin = cv2.morphologyEx(cv2.morphologyEx(skin, cv2.MORPH_OPEN, disc(1)), cv2.MORPH_CLOSE, disc(4))
        sleeve = cv2.dilate(filled(rounded(np.array([at[f"arm {n}"] for n in ARM if not n.startswith(("hand", "tip"))]))), disc(2))
        # the hand with its line, but nothing of the trousers it hangs before
        near_ = cv2.dilate(skin, disc(3)) * ((cv2.dilate(skin, disc(1)) > 0) | ~((q[..., 2] < 0.62) & (q[..., 1] > 0.3) & (S.GY > at["hem back"][1] - 12)))
        whole = np.maximum(sleeve, near_.astype(np.uint8))
        if far_arm:                                                                              # the run's fist lies before the ground or the coat: all of it
            grip = cv2.convexHull(np.array([at[f"arm {n}"] for n in ("cuff front", "hand front", "tip", "hand back", "cuff back")], np.float32))[:, 0].astype(float)
            whole = np.maximum(whole, cv2.dilate(filled(grip), disc(7)))
        self.arm_mask = S.blurred(whole.astype(np.float32), 0.7)
        self.hidden = cv2.dilate(whole, disc(5))                                                 # of the body nothing is known here
        # the tail of the scarf, from the collar's back on
        up, low = (np.array([at[n] for n in side]) for side in TAIL)
        root = at["collar back low"][0] - 4
        red = (((q[..., 0] > 335) | (q[..., 0] < 27)) & (q[..., 1] > 0.42) & (q[..., 2] > 0.3) & (a > 0.3)).astype(np.uint8)
        red = cv2.morphologyEx(cv2.morphologyEx(red, cv2.MORPH_OPEN, disc(2)), cv2.MORPH_CLOSE, disc(4))
        strip = cv2.dilate(filled(np.concatenate([up, low[::-1]])), disc(24))
        cloth = cv2.dilate(red, disc(5)) * strip * (S.GX < root + 10)
        self.tail = S.tidy(p * S.blurred(cloth.astype(np.float32), 0.6)[..., None])
        yellow = ((q[..., 0] > 24) & (q[..., 0] < 64) & (q[..., 1] > 0.25) & (q[..., 2] > 0.55)).astype(np.uint8)
        off = cloth * (S.GX < root) * (1 - cv2.dilate(cv2.morphologyEx(yellow, cv2.MORPH_OPEN, disc(2)), disc(2)))
        body = S.tidy(p * (1 - S.blurred(off.astype(np.float32), 0.6))[..., None])
        self.far = None
        if far_arm:                                                                              # what of the far sleeve and hand is behind his back
            back = np.array([at[n] for n in ("tail low 0", "coat back 1", "coat back 2", "coat back 3", "hem back")])
            edge = np.interp(S.GY[:, 0], back[:, 1], back[:, 0])[:, None]
            behind = (S.GX < edge - 1.5) & (S.GY > at["tail low 0"][1] - 25) & (S.GY < at["hem back"][1] - 30)
            sleeve_ = (behind & (a > 0.01) & (cloth == 0)).astype(np.uint8)
            count, lab, stats, _ = cv2.connectedComponentsWithStats(sleeve_, connectivity=8)
            keep = np.isin(lab, [j for j in range(1, count) if stats[j, 4] > 250]).astype(np.uint8)
            self.far = S.tidy(p * (S.blurred(cv2.dilate(keep, disc(1)).astype(np.float32), 0.6) * (S.GX < edge + 0.5))[..., None])
            body = S.tidy(body * (1 - behind * (cv2.dilate(keep, disc(4)) > 0))[..., None])
            self.hidden = np.maximum(self.hidden, cv2.dilate(keep, disc(6)))                      # and the back's edge before it is not known
        # only what hangs together
        count, lab, stats, _ = cv2.connectedComponentsWithStats(((body[..., 3] > 0.05) | (self.hidden > 0)).astype(np.uint8), connectivity=8)
        main = 1 + int(np.argmax(stats[1:, 4]))
        body = S.tidy(body * ((lab == main) | (lab == 0))[..., None])
        self.body = self.closed(body)
        self.arm = S.tidy(p * self.arm_mask[..., None])

    def closed(self, p: np.ndarray) -> np.ndarray:
        """The body where the arm was before it: coat over the hem, trousers under it, out of what is seen round about."""
        at, hole = self.at, self.hidden.astype(np.float32)
        coat = [at[n] for n in ("collar back low", "coat back 1", "coat back 2", "coat back 3", "hem back")]
        hem = np.array([at["hem back"], at["hem mid"], at["hem front"]])
        bow = np.polyfit(hem[:, 0], hem[:, 1], 2)
        xs = np.linspace(hem[0, 0], hem[2, 0], 12)
        front = [at[n] for n in ("hem front", "coat front 3", "coat front 2", "coat front 1", "coat front 0", "collar front low")]
        cloth = filled(np.array(coat + [(x, np.polyval(bow, x)) for x in xs] + front)).astype(np.float32)
        legs = filled(np.array([at[n] for n in ("hem back", "hem mid", "hem front", "far front 1", "far front 2", "far front 3", "knee front", "thigh back 2", "thigh back 1")])).astype(np.float32)
        q = cv2.cvtColor(np.where(p[..., 3:] > 0.05, p[..., :3] / np.maximum(p[..., 3:], 0.05), 0).clip(0, 1).astype(np.float32), cv2.COLOR_RGB2HSV)
        yellow = ((q[..., 0] > 36) & (q[..., 0] < 64) & (q[..., 1] > 0.25) & (q[..., 2] > 0.7) & (p[..., 3] > 0.97)).astype(np.float32)
        brown = ((q[..., 2] < 0.62) & (q[..., 1] > 0.25) & (p[..., 3] > 0.97) & (S.GY > hem[0, 1])).astype(np.float32)
        made = p.copy()
        out = S.blurred(hole, 1.0)
        made *= (1 - out)[..., None]
        under = brown * (1 - cv2.dilate(hole.astype(np.uint8), disc(2)))
        y0, y1 = int(hem[0, 1]) - 20, int(hem[0, 1]) + 150
        wash = np.dstack([S.blurred(p[..., c] * under, 3.0) for c in range(3)]) / np.maximum(S.blurred(under, 3.0), 1e-3)[..., None]
        shade, sure = np.zeros_like(p), np.zeros_like(hole)
        now, have = np.zeros((S.W, 3), np.float32), np.zeros(S.W, np.float32)
        for y in range(y1, y0, -1):
            row = under[y] > 0.5
            now[row], have[row] = wash[y][row], 1
            shade[y, :, :3], sure[y] = now, have
        shade = np.dstack([cv2.GaussianBlur(shade[..., c] * sure, (0, 0), 3.0, sigmaY=2.0) for c in range(3)]) / np.maximum(cv2.GaussianBlur(sure, (0, 0), 3.0, sigmaY=2.0), 1e-3)[..., None]
        made += np.dstack([shade, np.ones_like(hole)]) * (S.blurred(legs * (1 - cloth), 0.8) * out * (sure > 0))[..., None]
        for inside, good in ((cloth, yellow),):
            know = good * (1 - cv2.dilate(hole.astype(np.uint8), disc(2)))
            total, weight = np.zeros_like(p), np.zeros_like(hole)
            for sigma, much in ((7.0, 1.0), (20.0, 1e-3), (48.0, 1e-6)):
                total += much * np.dstack([S.wide(p[..., c] * know, sigma) for c in range(4)])
                weight += much * S.wide(know, sigma)
            tone = np.dstack([total[..., :3] / np.maximum(weight, 1e-9)[..., None], np.ones_like(hole)])
            made += tone * (S.blurred(inside, 0.8) * out)[..., None]
        return S.tidy(made)


def lines(p: np.ndarray) -> np.ndarray:
    """Where the ink is, a little widened."""
    light = np.where(p[..., 3] > 0.3, p[..., :3].mean(2) / np.maximum(p[..., 3], 0.3), 1).astype(np.float32)
    ink = cv2.morphologyEx(light, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)) - light
    return S.blurred(cv2.dilate(np.clip((ink - 0.10) / 0.08, 0, 1), disc(2)), 1.0)


def between(a: dict, b: dict, w: float) -> dict[str, tuple]:
    """The pose at the share `w` of the way: straight, but the forearm and the hand turn about the elbow."""
    made = {n: tuple((1 - w) * np.array(a[n]) + w * np.array(b[n])) for n in a if n in b}
    joint = lambda p: np.mean([p["arm elbow front"], p["arm elbow back"]], 0)
    ea, eb, e = joint(a), joint(b), joint(made)
    for n in FORE:
        va, vb = np.array(a[f"arm {n}"]) - ea, np.array(b[f"arm {n}"]) - eb
        ra, rb, ta, tb = np.hypot(*va), np.hypot(*vb), np.arctan2(va[1], va[0]), np.arctan2(vb[1], vb[0])
        tb = ta + (tb - ta + np.pi) % (2 * np.pi) - np.pi
        r, t = (1 - w) * ra + w * rb, (1 - w) * ta + w * tb
        made[f"arm {n}"] = (e[0] + r * np.cos(t), e[1] + r * np.sin(t))
    return made


def one_out_of_two(a: Drawing, b: Drawing, pose: dict, w: float, far: tuple | None = None) -> np.ndarray:
    """The picture in the pose `pose`: `w` of drawing `b`. `far`: a far arm to go under the body, and how far it is moved."""
    body_names = [n for n in pose if not n.startswith(("arm ", "tail ")) and n in a.at and n in b.at] + ["tail low 0"]
    arm_names = [f"arm {n}" for n in ARM]
    corners = np.array([(0, 0), (S.W, 0), (0, S.H), (S.W, S.H)], float)
    row = lambda p, which: np.concatenate([np.array([p[n] for n in which], float), corners])
    parts, seen = [], []
    for d in (a, b):
        maps = spline(row(pose, body_names), row(d.at, body_names))
        parts.append(bent(d.body, maps))
        seen.append(1 - bent(d.hidden.astype(np.float32), maps))
    # what one of them does not show (an arm was before it) is the other's, in its own tone; then both are run into each other
    know = [S.blurred(k, 1.5) for k in seen]
    full = []
    for i in (0, 1):
        mine, his = parts[i], parts[1 - i]
        both = ((mine[..., 3] > 0.97) & (his[..., 3] > 0.97)).astype(np.float32)
        apart = np.dstack([S.wide((mine[..., c] - his[..., c]) * both, 9.0) for c in range(3)]) / np.maximum(S.wide(both, 9.0), 1e-2)[..., None]
        his = S.tidy(np.dstack([his[..., :3] + apart * his[..., 3:], his[..., 3]]))
        share = np.minimum(1 - know[i], know[1 - i])[..., None]
        full.append(S.tidy(mine * (1 - share) + his * share))
    body = run_into(full[0], full[1], w)
    nearer = b if w >= 0.5 else a
    laid = dict(pose)
    for i, (u, l) in enumerate(zip(*TAIL)):                                                      # its middle line goes between; towards its end it is as wide as its own drawing
        if i == 0:
            continue
        before = (TAIL[0][i - 1], TAIL[1][i - 1])
        mid = lambda at, pair: (np.array(at[pair[0]]) + np.array(at[pair[1]])) / 2
        turn = [np.arctan2(*(mid(at, (u, l)) - mid(at, before))[::-1]) for at in (pose, nearer.at)]
        half = (np.array(nearer.at[u]) - np.array(nearer.at[l])) / 2
        c, s_ = np.cos(turn[0] - turn[1]), np.sin(turn[0] - turn[1])
        own, far_from = np.array([c * half[0] - s_ * half[1], s_ * half[0] + c * half[1]]), i / 4
        half = own * far_from + (np.array(pose[u]) - np.array(pose[l])) / 2 * (1 - far_from)
        laid[u], laid[l] = tuple(mid(pose, (u, l)) + half), tuple(mid(pose, (u, l)) - half)
    tail = ribbon(nearer.tail, laid, nearer.at)
    pa = np.array([pose[n] for n in arm_names])
    arms = []
    for d in (a, b):
        his = np.array([d.at[n] for n in arm_names])
        mid = lambda p: np.array([np.mean([p[i], p[j]], 0) for i, j in ((1, 13), (2, 12), (3, 11), (4, 10), (5, 9), (6, 8))])
        arms.append(bent(d.arm, spline(np.concatenate([pa, mid(pa)]), np.concatenate([his, mid(his)]), give=0.01)))
    arm = run_into(arms[0], arms[1], w, 0.16, 0.40)
    hand = filled(cv2.convexHull(np.array([pose[f"arm {n}"] for n in ("cuff front", "hand front", "tip", "hand back", "cuff back")], np.float32))[:, 0].astype(float))
    hand = S.blurred(cv2.dilate(hand, disc(12)).astype(np.float32), 1.5)[..., None]                # a hand is open or a fist, never half of each
    arm = S.tidy(arm * (1 - hand) + arms[int(w >= 0.5)] * hand)
    made = body + tail * (1 - body[..., 3:])
    if far is not None:
        under = S.shifted(far[0], *far[1])
        made = made + under * (1 - made[..., 3:])
    made = S.tidy(arm + made * (1 - arm[..., 3:]))
    count, lab, stats, _ = cv2.connectedComponentsWithStats((made[..., 3] > 0.04).astype(np.uint8), connectivity=8)      # no crumbs
    return made * np.isin(lab, [0] + [j for j in range(1, count) if stats[j, 4] > 400]).astype(np.float32)[..., None]


@lru_cache(None)
def followed_through(age: str, which: str, first: int, last: int) -> dict[int, dict[str, tuple]]:
    """The points of a round's drawings `first` to `last` (numbers may run past the round)."""
    n, source = (S.ROUND[age], lambda k: S.walk(age, k % S.ROUND[age])) if which == "walk" else (60, lambda k: S.drawing(age, RUN[age], k % 60))
    refs = [ref for name, (ref, _) in POINTS[age].items() if name.split()[0] == which]
    low, high = min([first, *refs]), max([last, *refs])
    made: dict[int, dict] = {k: {} for k in range(low, high + 1)}
    for name, (ref, points) in POINTS[age].items():
        if name.split()[0] != which:
            continue
        for step in (-1, 1):
            k, now = ref, names(points)
            made[ref].update(now)
            while low < k if step < 0 else k < high:
                now = followed(now, source(k), source(k + step))
                k += step
                made[k].update(now)
    for k, at in made.items():                                                                   # what the arm hides follows what is seen
        put = lambda n, a, b, w, more=(0, 0): at.__setitem__(n, tuple((1 - w) * np.array(at[a]) + w * np.array(at[b]) + np.array(more)))
        if which == "run":
            put("coat front 2", "coat front 1", "coat front 3", 0.47)
        else:
            x, y = at["hem back"]
            for n, (dx, dy) in HIDDEN[age].items():
                at[n] = (x + dx, y + dy)
        for n, xy in zip(ARM, ARMS[age][which].get(k, [])):
            at[f"arm {n}"] = xy
        at.update(BODIES[age][which].get(k, {}))
        at.update(snapped(source(k), at))
        a = source(k)[..., 3]
        for n, down in (("far front 1", 66), ("far front 2", 106), ("far front 3", 150)):        # the far leg's front edge, at the same way under the hem in both
            y = at["hem front"][1] + down
            x = np.nonzero(a[int(round(y))] > 0.5)[0]
            if len(x):
                at[n] = (float(x[-1]), y)
    return {k: at for k, at in made.items() if first <= k <= last}


#: The drawings of the run, by age; and where in the walk, seen from the back corner of the hem, the coat's front corner lies behind the near hand.
RUN = {"child": "drawn-ages/child-run4-2s", "middle": "drawn-ages/middle-run-v4"}
HIDDEN = {"child": {"hem front": (173, 4), "coat front 3": (168, -46)}}


def moment(at: dict[int, dict], k: float) -> dict[str, tuple]:
    """The points between two drawings."""
    f = int(np.floor(k))
    u = k - f
    return at[f] if u < 0.01 else {n: tuple((1 - u) * np.array(at[f][n]) + u * np.array(at[f + 1][n])) for n in at[f]}


def lifted(at: dict[str, tuple], up: float) -> dict[str, tuple]:
    return {n: (x, y - up) for n, (x, y) in at.items()}
