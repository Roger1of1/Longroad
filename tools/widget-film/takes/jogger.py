"""The grown-up between his walk and his run. His coat hangs in the one and flies in the other, his arms hang and are bent: no flow goes from the one to the other. So some eighty
points were read by hand in six drawings of his walk and eight of his run; each picture between has its own place for every point, and a drawing (the run's for most of the way,
the walk's next to the walk) is bent there: the body with both legs is one layer, the near arm, the scarf's tails and the far arm are others."""
from __future__ import annotations

from functools import lru_cache

import cv2
import numpy as np

import bridge as B
import stage as S

#: The points of the coat's skirt and the legs, px of the canvas. "panel": the edge of the near half of the coat at the slit; "flap": the far half, seen through the slit;
#: "thigh front": where the thigh of the foremost leg ends and the far half's inside begins (behind the near half, where the coat is shut).
SKIRT = ["coat back 1", "coat back 2", "coat back 3", "coat back 4", "hem back", "hem low 1", "hem mid", "hem low 3", "hem front", "panel top", "panel mid",
         "flap top", "flap mid", "flap front", "thigh front",
         "calf top", "calf ankle", "shin ankle", "knee under", "near heel", "near toe", "near instep",
         "far front 1", "far front 2", "far ankle front", "far ankle back", "far back 2", "far back 1", "far heel", "far toe", "far instep"]
SKIRTS = {
    "walk": {
        12: [(381, 430), (377, 500), (388, 601), (343, 750), (293, 901), (332, 926), (378, 939), (425, 941), (472, 933), (505, 715), (495, 830),
             (530, 750), (560, 815), (598, 895), (556, 907),
             (313, 917), (275, 1022), (308, 1040), (364, 938), (257, 1068), (345, 1090), (310, 1045),
             (557, 910), (580, 975), (592, 1030), (550, 1043), (532, 980), (499, 912), (572, 1085), (654, 1040), (600, 1036)],
        14: [(382, 430), (380, 500), (391, 600), (342, 750), (298, 900), (335, 921), (390, 936), (440, 937), (475, 930), (505, 700), (494, 840),
             (530, 750), (555, 820), (583, 900), (543, 910),
             (318, 913), (265, 1005), (288, 1026), (372, 936), (234, 1035), (306, 1089), (291, 1035),
             (543, 915), (552, 980), (560, 1043), (522, 1050), (505, 990), (490, 918), (528, 1088), (620, 1068), (565, 1050)],
        16: [(385, 425), (380, 500), (396, 600), (353, 750), (315, 900), (355, 925), (405, 936), (455, 934), (500, 920), (514, 716), (506, 825),
             (518, 716), (531, 820), (548, 903), (513, 910),
             (343, 920), (288, 975), (309, 1007), (410, 936), (253, 997), (295, 1075), (306, 1012),
             (513, 935), (517, 990), (516, 1050), (478, 1052), (467, 990), (455, 937), (480, 1090), (570, 1080), (520, 1055)],
        18: [(381, 430), (381, 500), (388, 600), (359, 750), (337, 908), (380, 926), (430, 934), (478, 931), (521, 919), (517, 716), (520, 820),
             (518, 716), (521, 820), (522, 915), (482, 932),
             (380, 930), (340, 982), (364, 1008), (428, 940), (308, 1010), (370, 1075), (363, 1012),
             (476, 937), (477, 990), (473, 1052), (430, 1052), (425, 995), (425, 945), (433, 1090), (523, 1085), (478, 1057)],
        20: [(381, 430), (381, 500), (390, 600), (367, 750), (363, 912), (405, 929), (455, 934), (505, 926), (547, 910), (519, 716), (533, 815),
             (520, 716), (534, 815), (548, 908), (492, 932),
             (427, 935), (412, 1022), (450, 1035), (487, 936), (402, 1062), (477, 1090), (452, 1045),
             (430, 934), (429, 990), (428, 1045), (385, 1050), (384, 990), (385, 925), (384, 1085), (478, 1092), (432, 1060)],
        22: [(381, 430), (381, 500), (390, 600), (363, 750), (340, 905), (395, 926), (450, 934), (510, 926), (563, 908), (516, 716), (537, 815),
             (517, 716), (538, 815), (563, 906), (529, 928),
             (478, 935), (482, 1045), (519, 1045), (524, 932), (480, 1085), (572, 1085), (520, 1050),
             (410, 932), (400, 990), (388, 1048), (347, 1045), (348, 990), (355, 915), (343, 1090), (433, 1085), (392, 1055)],
    },
    "run": {
        17: [(402, 435), (397, 500), (392, 561), (300, 670), (218, 750), (262, 795), (322, 834), (378, 860), (432, 872), (500, 672), (468, 780),
             (530, 705), (545, 775), (552, 847), (541, 846),
             (310, 825), (212, 858), (221, 905), (392, 870), (172, 862), (180, 962), (215, 900),
             (549, 850), (562, 945), (575, 1018), (527, 1028), (508, 950), (482, 855), (553, 1073), (640, 1028), (580, 1025)],
        19: [(404, 440), (398, 505), (393, 578), (300, 680), (211, 750), (258, 800), (318, 840), (376, 871), (431, 886), (502, 682), (468, 795),
             (526, 700), (538, 790), (544, 872), (533, 872),
             (312, 838), (262, 846), (260, 895), (440, 897), (222, 840), (208, 935), (250, 890),
             (530, 880), (527, 970), (520, 1046), (472, 1048), (470, 970), (470, 890), (480, 1092), (573, 1072), (520, 1052)],
        20: [(405, 440), (398, 505), (391, 592), (302, 680), (211, 755), (262, 808), (322, 846), (378, 877), (433, 892), (502, 685), (469, 800),
             (525, 700), (533, 790), (539, 882), (522, 880),
             (318, 848), (290, 850), (288, 896), (470, 896), (253, 846), (240, 940), (285, 893),
             (517, 900), (503, 970), (488, 1047), (440, 1046), (446, 970), (450, 901), (441, 1090), (538, 1075), (492, 1055)],
        21: [(404, 440), (397, 505), (391, 592), (300, 681), (211, 757), (260, 808), (320, 848), (376, 878), (431, 894), (499, 690), (470, 797),
             (520, 705), (531, 790), (535, 893), (517, 885),
             (325, 855), (313, 858), (313, 900), (480, 898), (280, 855), (273, 946), (312, 898),
             (502, 900), (475, 970), (455, 1047), (405, 1046), (418, 975), (438, 902), (403, 1090), (504, 1077), (455, 1057)],
        22: [(403, 440), (397, 505), (390, 590), (300, 688), (213, 758), (262, 808), (322, 846), (380, 878), (435, 896), (501, 690), (470, 800),
             (516, 705), (527, 775), (541, 862), (540, 865),
             (335, 862), (342, 866), (350, 907), (490, 895), (305, 866), (307, 960), (348, 905),
             (473, 905), (445, 975), (417, 1050), (372, 1044), (390, 970), (412, 905), (368, 1090), (467, 1080), (420, 1060)],
        23: [(403, 440), (397, 505), (392, 585), (300, 684), (217, 758), (265, 808), (327, 845), (386, 877), (442, 891), (500, 695), (473, 800),
             (515, 700), (540, 775), (563, 837), (562, 838),
             (368, 880), (370, 888), (383, 915), (500, 888), (331, 890), (352, 975), (382, 913),
             (441, 905), (422, 965), (382, 1047), (340, 1040), (352, 985), (388, 908), (331, 1085), (426, 1082), (382, 1057)],
    },
}
#: The near arm, in the order of bridge.ARM.
ARMS = {
    "walk": {
        12: [(419, 411), (449, 431), (461, 472), (478, 558), (502, 616), (532, 676), (549, 716), (543, 747), (511, 722), (486, 702), (452, 643), (413, 561), (397, 502), (399, 434)],
        14: [(421, 406), (450, 426), (459, 466), (469, 549), (488, 608), (512, 675), (525, 719), (519, 753), (490, 731), (465, 703), (440, 643), (411, 566), (397, 502), (398, 437)],
        16: [(422, 404), (446, 419), (455, 471), (457, 550), (462, 600), (483, 682), (489, 721), (476, 759), (456, 732), (430, 702), (413, 640), (396, 575), (392, 494), (399, 430)],
        18: [(419, 401), (449, 425), (451, 466), (443, 549), (445, 608), (455, 678), (456, 719), (440, 762), (421, 728), (400, 699), (392, 637), (385, 566), (385, 499), (394, 428)],
        20: [(419, 401), (444, 431), (442, 484), (429, 549), (425, 608), (426, 684), (423, 719), (405, 762), (387, 731), (371, 696), (366, 637), (368, 566), (375, 499), (390, 431)],
        22: [(416, 402), (442, 431), (436, 478), (416, 549), (406, 608), (400, 693), (391, 725), (369, 762), (358, 731), (346, 691), (347, 637), (352, 566), (366, 490), (387, 431)],
    },
    "run": {
        16: [(455, 380), (479, 398), (490, 431), (482, 506), (528, 505), (573, 497), (598, 479), (623, 502), (617, 526), (580, 553), (508, 565), (440, 556), (420, 492), (428, 407)],
        17: [(454, 386), (476, 404), (489, 437), (474, 517), (517, 520), (560, 521), (586, 506), (611, 535), (602, 553), (569, 577), (500, 576), (432, 560), (413, 498), (422, 416)],
        18: [(451, 394), (475, 413), (486, 450), (462, 526), (505, 538), (548, 546), (576, 539), (596, 563), (588, 589), (545, 601), (472, 594), (402, 565), (402, 502), (423, 416)],
        19: [(446, 399), (469, 416), (478, 466), (446, 531), (485, 553), (524, 566), (552, 569), (573, 593), (561, 618), (516, 621), (448, 604), (386, 562), (392, 487), (416, 419)],
        20: [(443, 405), (464, 421), (469, 471), (434, 537), (455, 556), (495, 591), (528, 621), (514, 647), (480, 636), (467, 638), (420, 609), (366, 560), (386, 480), (412, 421)],
        21: [(440, 406), (463, 426), (462, 472), (418, 531), (440, 556), (483, 599), (519, 610), (503, 655), (468, 636), (452, 644), (411, 616), (353, 555), (366, 487), (402, 428)],
        22: [(431, 403), (459, 428), (452, 472), (401, 531), (416, 555), (457, 604), (490, 628), (471, 661), (440, 640), (421, 644), (372, 598), (336, 545), (357, 474), (399, 434)],
        23: [(430, 398), (452, 416), (448, 468), (387, 520), (404, 545), (436, 593), (466, 627), (443, 654), (409, 630), (395, 631), (351, 582), (322, 525), (340, 464), (388, 426)],
    },
}
#: The two tails of the scarf as one band: its upper (in the walk its back) edge from the collar to the tip, and the other.
TAILS = {
    "walk": {
        12: [(394, 371), (356, 414), (331, 460), (321, 492), (302, 519), (395, 381), (380, 432), (375, 490), (366, 540), (330, 568)],
        14: [(395, 369), (360, 411), (335, 458), (325, 487), (303, 519), (395, 381), (381, 425), (379, 486), (371, 540), (333, 568)],
        16: [(396, 366), (362, 403), (337, 444), (327, 487), (305, 516), (396, 384), (379, 434), (377, 498), (371, 546), (338, 566)],
        18: [(393, 366), (357, 410), (333, 460), (325, 489), (307, 515), (395, 375), (380, 435), (379, 490), (376, 545), (345, 563)],
        20: [(392, 366), (355, 410), (330, 460), (323, 491), (306, 516), (395, 376), (378, 435), (374, 490), (368, 540), (346, 565)],
        22: [(392, 364), (355, 405), (328, 457), (320, 486), (303, 516), (393, 376), (374, 435), (364, 486), (356, 530), (340, 567)],
    },
    "run": {
        16: [(430, 336), (385, 336), (330, 338), (290, 342), (250, 341), (431, 366), (390, 384), (345, 403), (315, 417), (286, 412)],
        18: [(420, 349), (378, 343), (332, 332), (294, 335), (249, 336), (438, 374), (387, 393), (347, 397), (315, 405), (282, 404)],
        20: [(438, 361), (390, 358), (336, 335), (301, 328), (252, 329), (428, 386), (392, 406), (336, 401), (307, 403), (280, 398)],
        22: [(434, 361), (385, 366), (329, 337), (300, 323), (260, 321), (425, 396), (380, 415), (330, 405), (305, 402), (280, 391)],
        23: [(432, 360), (385, 366), (333, 338), (304, 322), (267, 316), (421, 399), (380, 417), (330, 406), (303, 401), (280, 388)],
    },
}
#: Head, collar and the front of the coat, in one drawing of each round: followed through the others by the flow.
TRUNK = {
    "walk": (16, {"hair top": (442, 199), "hair back": (377, 266), "hair front": (519, 234), "nose": (517, 297), "chin": (496, 338), "nape": (424, 328), "collar back up": (403, 328),
                  "collar front up": (491, 355), "collar front low": (480, 394), "collar tip": (461, 423), "lapel": (470, 431), "coat front 0": (478, 398), "coat front 1": (500, 453),
                  "coat front 2": (509, 494), "belt front up": (508, 566), "belt front low": (509, 600)}),
    "run": (20, {"hair top": (489, 209), "hair back": (421, 271), "hair front": (564, 248), "nose": (563, 309), "chin": (542, 349), "nape": (473, 336), "collar back up": (449, 332),
                 "collar front up": (532, 370), "collar front low": (519, 405), "collar tip": (495, 431), "lapel": (504, 441), "coat front 0": (517, 407), "coat front 1": (533, 455),
                 "coat front 2": (536, 503), "belt front up": (524, 571), "belt front low": (518, 608)}),
}
#: So far behind its front end the belt's back end lies (px; the strap is narrower than the buckle by STRAP above and below), and the far fist before his chest in the run.
BELT = {"walk": ((-115, 0), (-114, 0)), "run": ((-126, -16), (-127, -16))}
STRAP = (5, -7)
FIST = {
    20: [(527, 560), (540, 565), (556, 570), (567, 580), (573, 592), (571, 607), (560, 617), (546, 620), (532, 616), (527, 607), (522, 601), (521, 580)],
    21: [(527, 562), (540, 561), (556, 561), (570, 565), (581, 577), (584, 590), (579, 605), (568, 613), (552, 615), (534, 613), (520, 607), (524, 590)],
    22: [(531, 545), (546, 546), (566, 548), (580, 545), (600, 549), (613, 566), (611, 591), (596, 602), (580, 600), (566, 602), (558, 610), (540, 609), (521, 605), (524, 580)],
    23: [(530, 527), (560, 533), (590, 530), (606, 518), (622, 518), (636, 540), (634, 560), (618, 573), (596, 576), (590, 590), (560, 592), (520, 586), (527, 560)],
}

TAIL_NAMES = [*B.TAIL[0], *B.TAIL[1]]
HEM = ["hem back", "hem low 1", "hem mid", "hem low 3", "hem front"]
#: The far foot of the run's second step stands higher in the pack than the near one of the first: so far (px) each drawing is moved down for both to stand where the walk's do.
SINKS = {3: -2.5, 8: -2.5, 19: 3.5, 24: 3.5}


def sinks(k: float) -> float:
    ks = [*[i - 30 for i in SINKS], *SINKS, *[i + 30 for i in SINKS]]
    at = np.array([*SINKS.values()] * 3)
    i = int(np.searchsorted(ks, k % 30, side="right")) - 1
    u = (k % 30 - ks[i]) / (ks[i + 1] - ks[i])
    return float(at[i] + (at[i + 1] - at[i]) * u * u * (3 - 2 * u))


#: Two pictures of his wave out walking, read where the flow from the walk's drawings 13 and 14 goes wrong: the take's coat hangs fuller, and its slit is narrower.
TAKE = "middle-wave-walk-1"
TAKEN = {
    75: (13, {"hem back": (280, 887), "hem front": (513, 926), "panel top": (508, 707), "panel mid": (510, 844), "flap top": (544, 751), "flap mid": (576, 837), "flap front": (594, 892),
              "calf": (291, 961), "calf ankle": (265, 1008), "shin ankle": (290, 1032), "knee under": (374, 941), "far back 1": (492, 937), "arm tip": (541, 741)}),
    76: (14, {"hem back": (282, 889), "hem front": (516, 927), "panel top": (511, 712), "panel mid": (513, 846), "flap top": (544, 746), "flap mid": (567, 830), "flap front": (590, 896),
              "knee under": (379, 941), "far back 1": (489, 939), "arm tip": (543, 740)}),
}


def drawing(kind: str, k: float) -> np.ndarray:
    import runs
    if kind == "take":
        return S.at(TAKE, k)
    return S.walk("middle", k) if kind == "walk" else runs.own("middle", k)


@lru_cache(None)
def taken(k: float) -> dict[str, tuple]:
    """His points in a picture of the take: read in two of them, followed from the first into those before it."""
    if k in TAKEN:
        q, read_ = TAKEN[k]
        return B.followed(pose("walk", q), drawing("walk", q), drawing("take", k)) | read_
    after = float(np.ceil(k + 1e-6))
    return B.followed(taken(after), drawing("take", after), drawing("take", k))


@lru_cache(None)
def trunk(kind: str) -> dict[int, dict]:
    """Head, collar and front of the coat in each drawing that is used."""
    ref, points = TRUNK[kind]
    low, high = (11, 23) if kind == "walk" else (15, 24)
    made = {ref: dict(points)}
    for step in (-1, 1):
        k, now = ref, dict(points)
        while low < k if step < 0 else k < high:
            now = B.followed(now, drawing(kind, k), drawing(kind, k + step))
            k += step
            made[k] = now
    if kind == "run":                                                            # fist and sleeve pass before his front: it goes with the collar
        firm = lambda at: np.mean([at[n] for n in ("collar back up", "collar front up", "collar front low", "collar tip", "lapel")], 0)
        for now in made.values():
            now.update({n: tuple(np.array(points[n]) + firm(now) - firm(points)) for n in ("coat front 1", "coat front 2", "belt front up", "belt front low")})
    return made


def read(table: dict, t: float) -> np.ndarray:
    """A table's row at a time between two drawings that were read."""
    ks = sorted(table)
    t = min(max(t, ks[0]), ks[-1])
    i = min(int(np.searchsorted(ks, t, side="right")) - 1, len(ks) - 2)
    u = (t - ks[i]) / (ks[i + 1] - ks[i])
    return np.array(table[ks[i]], float) * (1 - u) + np.array(table[ks[i + 1]], float) * u


def pose(kind: str, t: float) -> dict[str, tuple]:
    """All his points at the time `t` of the round (or of the take)."""
    if kind == "take":
        return dict(taken(t))
    made = dict(zip(SKIRT, read(SKIRTS[kind], t)))
    made |= {f"arm {n}": p for n, p in zip(B.ARM, read(ARMS[kind], t))}
    made |= dict(zip(TAIL_NAMES, read(TAILS[kind], t)))
    if kind == "run":                                                            # the trunk comes out of the drawings themselves, moved already
        down = sinks(t)
        made = {n: np.array(p) + (0, down) for n, p in made.items()}
    at, f = trunk(kind), int(np.floor(t))
    u = t - f
    made |= {n: np.array(p) * (1 - u) + np.array(at[min(f + 1, max(at))][n]) * u for n, p in at[f].items()}
    for end, (dx, dy) in zip(("up", "low"), BELT[kind]):
        made[f"belt back {end}"] = made[f"belt front {end}"] + np.array([dx, dy])
    made["shin"] = (made["shin ankle"] + made["knee under"]) / 2
    made["calf"] = (made["calf ankle"] + made["calf top"]) / 2
    return {n: tuple(map(float, p)) for n, p in made.items()}


def turned(a: dict, b: dict, w: float, names: list[str], root) -> dict[str, tuple]:
    """Points on their way from one pose to another as on hands of a clock about a root that goes straight."""
    ra, rb = root(a), root(b)
    r, made = ra * (1 - w) + rb * w, {}
    for n in names:
        va, vb = np.array(a[n]) - ra, np.array(b[n]) - rb
        la, lb, ta, tb = np.hypot(*va), np.hypot(*vb), np.arctan2(va[1], va[0]), np.arctan2(vb[1], vb[0])
        tb = ta + (tb - ta + np.pi) % (2 * np.pi) - np.pi
        le, an = la * (1 - w) + lb * w, ta * (1 - w) + tb * w
        made[n] = (float(r[0] + le * np.cos(an)), float(r[1] + le * np.sin(an)))
    return made


def between(a: dict, b: dict, w: float) -> dict[str, tuple]:
    made = B.between(a, b, w)
    middle = lambda *names: lambda p: np.mean([p[n] for n in names], 0)
    made |= turned(a, b, w, TAIL_NAMES, middle("collar back low", "tail low 0"))
    made |= turned(a, b, w, ["calf", "calf ankle", "shin", "shin ankle"], middle("calf top", "knee under"))
    shoe = turned(a, b, w, ["near heel", "near toe", "near instep"], middle("calf ankle", "shin ankle"))
    at = np.mean([made["calf ankle"], made["shin ankle"]], 0) - middle("calf ankle", "shin ankle")(a) * (1 - w) - middle("calf ankle", "shin ankle")(b) * w
    made |= {n: (x + float(at[0]), y + float(at[1])) for n, (x, y) in shoe.items()}
    return made


#: The outline of either leg below the hem, and its two upper ends (behind, before).
NEAR = ("calf top", "calf", "calf ankle", "near heel", "near toe", "near instep", "shin ankle", "shin", "knee under")
FAR = ("far back 1", "far back 2", "far ankle back", "far heel", "far toe", "far instep", "far ankle front", "far front 2", "far front 1")
TOPS = {NEAR: ("calf top", "knee under"), FAR: ("far back 1", "far front 1")}


class Man:
    """One drawing of his, taken apart into layers, each of them whole also where another one covers it: the near arm; head, trunk and the near half of the coat (`coat`); what is seen in the
    coat's slit, the thigh and the far half (`slit`); the near leg and the far one below the hem; the scarf's tails; the far arm."""

    def __init__(self, kind: str, k: int):
        import colour
        p, at = drawing(kind, k), pose(kind, k)
        self.kind, self.k, self.at = kind, k, at
        self.fist = self.far = None
        row = lambda *names: np.array([at[n] for n in names], float)
        if kind == "run" and k in FIST:
            out = S.blurred(cv2.dilate(B.filled(np.array(FIST[k], float) + (0, sinks(k))), B.disc(1)).astype(np.float32), 0.6)[..., None]
            self.fist, p = S.tidy(p * out), S.tidy(p * (1 - out))
        q, _ = colour.hsv(p)
        a = p[..., 3]
        # the near arm: the sleeve as it was read, the hand by its skin
        hand = row("arm hand front", "arm tip", "arm hand back").mean(0)
        skin = ((q[..., 2] > 0.84) & (q[..., 1] < 0.36) & (a > 0.3) & (np.hypot(S.GX - hand[0], S.GY - hand[1]) < 50)).astype(np.uint8)
        skin = cv2.morphologyEx(cv2.morphologyEx(skin, cv2.MORPH_OPEN, B.disc(1)), cv2.MORPH_CLOSE, B.disc(4))
        sleeve = cv2.dilate(B.filled(B.rounded(np.array([at[f"arm {n}"] for n in B.ARM if not n.startswith(("hand", "tip"))]))), B.disc(2))
        grip = B.filled(cv2.convexHull(row("arm cuff front", "arm hand front", "arm tip", "arm hand back", "arm cuff back").astype(np.float32))[:, 0].astype(float))
        whole = np.maximum(sleeve, cv2.dilate(skin, B.disc(3)) * cv2.dilate(grip, B.disc(9)))
        self.arm = S.tidy(p * S.blurred(whole.astype(np.float32), 0.7)[..., None])
        self.hidden = np.maximum(cv2.dilate(whole, B.disc(4)), cv2.dilate(grip, B.disc(8)))
        # the scarf's tails
        up, low = (row(*side) for side in B.TAIL)
        root = max(at["collar back low"][0], at["tail low 0"][0])
        red = (((q[..., 0] > 335) | (q[..., 0] < 27)) & (q[..., 1] > 0.42) & (q[..., 2] > 0.3) & (a > 0.3)).astype(np.uint8)
        red = cv2.morphologyEx(cv2.morphologyEx(red, cv2.MORPH_OPEN, B.disc(2)), cv2.MORPH_CLOSE, B.disc(3))
        yellow = ((q[..., 0] > 24) & (q[..., 0] < 64) & (q[..., 1] > 0.25) & (q[..., 2] > 0.55)).astype(np.uint8)
        cloth = cv2.dilate(red, B.disc(3)) * cv2.dilate(B.filled(np.concatenate([up, low[::-1]])), B.disc(20)) * (1 - cv2.morphologyEx(yellow, cv2.MORPH_OPEN, B.disc(2))) * (S.GX < root + 6)
        self.tail = S.tidy(p * S.blurred(cloth.astype(np.float32), 0.6)[..., None])
        # the shape of trunk and coat, as it was read
        skirt = B.filled(row("belt back low", "coat back 3", "coat back 4", *HEM, "panel mid", "panel top", "belt front low"))
        trunk_ = B.filled(row("collar back low", "coat back 1", "coat back 2", "coat back 3", "belt front low", "belt front up", "coat front 2", "coat front 1", "coat front 0", "collar front low"))
        shape = np.maximum(skirt, trunk_)
        collar = (at["collar back low"][1] + 14 + (S.GX - at["collar back low"][0]) * (at["collar front low"][1] + 6 - at["collar back low"][1] - 14) / (at["collar front low"][0] - at["collar back low"][0]))
        head = (S.GY < collar).astype(np.uint8)
        # the far elbow behind his back (the run), the far sleeve that hangs behind it (the walk)
        edge = row("tail low 0", "coat back 1", "coat back 2", "coat back 3", "coat back 4")
        line = np.interp(S.GY[:, 0], edge[:, 1], edge[:, 0])[:, None]
        behind = ((S.GX < line - 1.5) & (whole == 0) & (S.GY > at["tail low 0"][1] - 15) & (a > 0.01) & (cloth == 0) & (head == 0)).astype(np.uint8) * (1 - skirt)
        behind *= ((S.GX > 300) & (S.GY < at["coat back 3"][1] + 30) if kind == "run" else (S.GX > line - 40) & (S.GY < at["coat back 4"][1] - 60)).astype(np.uint8)
        count, lab, stats, _ = cv2.connectedComponentsWithStats(behind, connectivity=8)
        behind = np.isin(lab, [j for j in range(1, count) if stats[j, 4] > 400]).astype(np.uint8)
        if behind.any():
            self.far = S.tidy(p * (S.blurred(cv2.dilate(behind, B.disc(1)).astype(np.float32), 0.6) * (S.GX < line + 0.5))[..., None])
        # head, trunk and the near half of the coat
        keep = np.maximum(head, cv2.dilate(shape, B.disc(3))) * (1 - cv2.dilate(cloth, B.disc(1)) * (S.GX < root - 3).astype(np.uint8))
        self.coat = self.closed(S.tidy(p * S.blurred(keep.astype(np.float32), 0.6)[..., None]), shape)
        self.slit = self.opened(p, q, skirt)
        self.near, self.leg = self.legs(p, q, yellow)

    def tone(self, p: np.ndarray, known: np.ndarray) -> np.ndarray:
        """The colour of what is known, carried over the rest."""
        known = known.astype(np.float32)
        total, weight = np.zeros_like(p), np.zeros_like(known)
        for sigma, much in ((7.0, 1.0), (20.0, 1e-3), (48.0, 1e-6)):
            total += much * np.dstack([S.wide(p[..., c] * known, sigma) for c in range(4)])
            weight += much * S.wide(known, sigma)
        return np.dstack([total[..., :3] / np.maximum(weight, 1e-9)[..., None], np.ones_like(weight)]).astype(np.float32)

    def closed(self, p: np.ndarray, shape: np.ndarray) -> np.ndarray:
        """Trunk and coat where the near arm was before them: the coat's tone, the belt with its buckle, and the lines of back and front."""
        import colour
        at, out = self.at, S.blurred(self.hidden.astype(np.float32), 1.0)
        q, _ = colour.hsv(p)
        yellow = (q[..., 0] > 32) & (q[..., 0] < 64) & (q[..., 1] > 0.25) & (q[..., 2] > 0.7) & (p[..., 3] > 0.97)
        tone = self.tone(p, yellow * (1 - cv2.dilate(self.hidden, B.disc(2))))
        strap_ = {n: np.array(at[f"belt {n}"]) + (0, STRAP[n.endswith("low")]) for n in ("back up", "front up", "front low", "back low")}
        belt = B.filled(np.array([strap_[n] for n in ("back up", "front up", "front low", "back low")]))
        strap = (cv2.erode(belt, B.disc(3)) > 0) & ((q[..., 0] < 30) | (q[..., 0] > 340)) & (q[..., 2] > 0.4) & (q[..., 2] < 0.85) & (self.hidden == 0) & (p[..., 3] > 0.97) & (S.GX < at["belt front up"][0] - 24)
        leather = np.median(p[strap][:, :3], 0) if strap.sum() > 80 else LEATHER
        ink = np.zeros((S.H, S.W), np.uint8)
        for side in ("up", "low"):
            cv2.polylines(ink, [np.round(np.array([strap_[f"back {side}"], strap_[f"front {side}"]]) * 16).astype(np.int32)], False, 255, 2, cv2.LINE_AA, 4)
        for names in (("coat back 1", "coat back 2", "coat back 3", "coat back 4"),
                      ("coat front 1", "coat front 2", "belt front up", "belt front low", "panel top", "panel mid", "hem front")):
            cv2.polylines(ink, [np.round(np.array([at[n] for n in names]) * 16).astype(np.int32)], False, 255, 2, cv2.LINE_AA, 4)
        m = S.blurred(belt.astype(np.float32), 0.7)[..., None]
        tone[..., :3] = tone[..., :3] * (1 - m) + leather * m
        i = (ink.astype(np.float32) / 255 * 0.8)[..., None]
        tone[..., :3] = tone[..., :3] * (1 - i) + np.array([0.40, 0.23, 0.11]) * i
        piece, there = buckle("run" if self.kind == "run" else "walk")
        piece = S.shifted(piece, *(np.array(at["belt front up"]) - there))
        tone = np.dstack([tone[..., :3] * (1 - piece[..., 3:]) + piece[..., :3], tone[..., 3]])
        return S.tidy(p * (1 - out)[..., None] + tone * (S.blurred(shape.astype(np.float32), 0.8) * out)[..., None])

    def opened(self, p: np.ndarray, q: np.ndarray, skirt: np.ndarray) -> np.ndarray:
        """The thigh and the far half of the coat, seen in the slit; both go on under the near half."""
        at = self.at
        top, low = np.array(at["panel top"]), np.array(at["thigh front"])
        knee = [at["knee under"]] if at["knee under"][0] > at["hem front"][0] + 4 else []
        slit = B.filled(np.array([at["belt front low"], at["flap top"], at["flap mid"], at["flap front"], at["thigh front"], *knee, at["hem front"], at["panel mid"], at["panel top"]]))
        seen = cv2.dilate(slit, B.disc(3)) * (1 - cv2.dilate(skirt, B.disc(3))) * (1 - self.hidden)
        leg = S.GX < top[0] + (S.GY - top[1]) * (low[0] - top[0]) / (low[1] - top[1])                     # before this line the thigh, after it the cloth
        brown = (q[..., 2] < 0.66) & (q[..., 1] > 0.3) & (p[..., 3] > 0.97) & (seen > 0)
        cloth = (q[..., 0] > 24) & (q[..., 0] < 64) & (q[..., 1] > 0.3) & (q[..., 2] > 0.6) & (p[..., 3] > 0.97) & (seen > 0)
        make = lambda known, other: self.tone(p, known) if known.sum() > 60 else np.dstack([np.full_like(p[..., :3], other), np.ones_like(p[..., 3])])
        thigh, flap = make(brown, TROUSERS), make(cloth, CLOTH)
        under = np.where((leg & (S.GY > max(top[1] - 4, at["arm tip"][1] + 4 if self.kind != "run" else 0)))[..., None], thigh, flap)
        reach = skirt * ((S.GX > top[0] - 150 + (S.GY - top[1]) * (at["hem front"][0] - top[0]) / (at["hem front"][1] - top[1])) & (S.GY < at["hem low 3"][1] - 22)).astype(np.uint8)
        full = np.maximum(cv2.morphologyEx(np.maximum(reach, slit), cv2.MORPH_CLOSE, B.disc(6)), slit)
        k = S.blurred(seen.astype(np.float32), 0.6)[..., None]
        made = p * k
        return S.tidy(made + under * S.blurred(full.astype(np.float32), 0.7)[..., None] * (1 - k))

    def legs(self, p: np.ndarray, q: np.ndarray, yellow: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        """The near leg below the hem and the far one, each a little longer than it is seen (under the coat, and the far one under the near)."""
        at = self.at
        near, far = (np.array([at[n] for n in names], float) for names in (NEAR, FAR))
        a, b = B.filled(near), B.filled(far)
        cloth = cv2.dilate(cv2.morphologyEx(yellow * (p[..., 3] > 0.5) * (S.GY < at["hem mid"][1] + 8), cv2.MORPH_OPEN, B.disc(1)), B.disc(3))
        seen = [cv2.dilate(a, B.disc(6)) * (1 - cv2.dilate(b, B.disc(3)) * (1 - cv2.dilate(a, B.disc(1)))) * (1 - cloth), cv2.dilate(b, B.disc(6)) * (1 - cv2.dilate(a, B.disc(3))) * (1 - cloth)]
        made = []
        for points, names, known in ((near, NEAR, seen[0]), (far, FAR, seen[1])):
            shape = B.filled(cv2.convexHull(np.concatenate([self.more(names), [at[n] for n in TOPS[names]]]).astype(np.float32))[:, 0].astype(float))
            shape = np.maximum(shape, B.filled(points)) * (1 - known)
            tone = self.tone(p, (q[..., 2] < 0.66) & (q[..., 1] > 0.3) & (p[..., 3] > 0.97) & (known > 0) & (S.GY < np.min([at[n][1] for n in names if "ankle" in n])))
            top = p * S.blurred(known.astype(np.float32), 0.6)[..., None]
            made.append(S.tidy(top + tone * (S.blurred(cv2.dilate(shape, B.disc(1)).astype(np.float32), 0.7))[..., None] * (1 - top[..., 3:])))
        return tuple(made)

    def more(self, names: tuple, at: dict | None = None) -> np.ndarray:
        """Two points farther up the leg, under the coat."""
        at = at or self.at
        u, v = (np.array(at[n], float) for n in TOPS[names])                     # his calf's side and his shin's
        up = (u + v) / 2 - np.mean([at[n] for n in names if "ankle" in n], 0)
        up /= np.hypot(*up)
        return np.array([u + up * 46, v + up * (14 if names is NEAR else 46)])


#: The colours of what is nowhere seen in a drawing.
TROUSERS, CLOTH, LEATHER = np.array([0.47, 0.30, 0.25]), np.array([0.90, 0.68, 0.24]), np.array([0.58, 0.33, 0.20])


@lru_cache(None)
def buckle(kind: str) -> tuple[np.ndarray, np.ndarray]:
    """The front end of his belt out of a drawing where no hand is before it, and where it lies there."""
    k = {"walk": 18, "run": 23}[kind]
    p, at = drawing(kind, k), pose(kind, k)
    up, low = np.array(at["belt front up"]), np.array(at["belt front low"])
    along = np.array(BELT[kind][0], float) / np.hypot(*BELT[kind][0]) * 44
    m = cv2.dilate(B.filled(np.array([up + along, up, low, low + along])), B.disc(2)) * (S.GX > up[0] - 26)
    return S.tidy(p * S.blurred(m.astype(np.float32), 0.6)[..., None]), up


@lru_cache(16)
def man(kind: str, k: int) -> Man:
    return Man(kind, k)


CORNERS = np.array([(0, 0), (S.W, 0), (0, S.H), (S.W, S.H)], float)
COAT = [*TRUNK["walk"][1], "collar back low", "belt back up", "belt back low", "coat back 1", "coat back 2", "coat back 3", "coat back 4", *HEM, "panel top", "panel mid"]


def bent_coat(d: Man, goal: dict) -> np.ndarray:
    """Head, trunk and the near half of the coat in the pose `goal`."""
    row = lambda at: np.concatenate([[at[n] for n in COAT], CORNERS])
    return B.bent(d.coat, B.spline(row(goal), row(d.at), give=0.004))


def bent_slit(d: Man, goal: dict) -> np.ndarray:
    """What is seen in the slit, bent as a band along the coat's front edge."""
    names, twins = ["belt front up", "belt front low", "panel top", "flap top", "flap mid", "flap front", "thigh front"], ["belt front low", "panel top", "flap mid", "thigh front"]
    row = lambda at: np.concatenate([np.array([at[n] for n in names], float), np.array([at[n] for n in twins], float) - (130, 0), CORNERS])
    sides = [np.interp(S.GY[:, 0], *np.array([goal[n] for n in side])[:, ::-1].T)[:, None] for side in (("coat back 3", "coat back 4", "hem back"), ("belt front low", "panel top", "panel mid", "hem front"))]
    return S.tidy(B.bent(d.slit, B.spline(row(goal), row(d.at), give=0.004)) * (S.GX > sides[0] * 0.4 + sides[1] * 0.6)[..., None])


def bent_leg(d: Man, names: tuple, goal: dict) -> np.ndarray:
    mine, his = (np.concatenate([np.array([at[n] for n in names], float), d.more(names, at)]) for at in (goal, d.at))
    top = B.filled(cv2.convexHull(np.concatenate([mine[len(names):], [goal[n] for n in TOPS[names]]]).astype(np.float32))[:, 0].astype(float))
    shoe = B.filled(np.array([goal[n] for n in names if n.endswith(("heel", "toe", "instep"))], float))
    whole = np.maximum(cv2.dilate(np.maximum(B.filled(mine[:len(names)]), top), B.disc(6)), cv2.dilate(shoe, B.disc(16)))       # no crumbs beside the leg
    return S.tidy(B.bent(d.near if names is NEAR else d.leg, B.spline(mine, his, give=0.004)) * S.blurred(whole.astype(np.float32), 0.8)[..., None])


def bent_arm(d: Man, goal: dict) -> np.ndarray:
    row = lambda p: np.array([p[f"arm {n}"] for n in B.ARM], float)
    mid = lambda p: np.array([np.mean([p[i], p[j]], 0) for i, j in ((1, 13), (2, 12), (3, 11), (4, 10), (5, 9), (6, 8))])
    mine, his = row(goal), row(d.at)
    return B.bent(d.arm, B.spline(np.concatenate([mine, mid(mine)]), np.concatenate([his, mid(his)]), give=0.004))


def over(above: np.ndarray, below: np.ndarray) -> np.ndarray:
    return above + below * (1 - above[..., 3:])


def both(layer, which: tuple, goal: dict) -> np.ndarray:
    """A layer out of one drawing, or out of two (round, number, round, number, the second's share), run into each other: they are in one pose."""
    if len(which) == 2:
        return layer(man(*which), goal)
    return B.run_into(layer(man(*which[:2]), goal), layer(man(*which[2:4]), goal), which[4])


def picture(goal: dict, body: tuple, slit: tuple, arm: tuple, near: tuple, leg: tuple, tail: tuple, far: tuple | None = None, fist: tuple | None = None) -> np.ndarray:
    """One picture in the pose `goal`, out of the drawings (round, number) given for trunk and coat, the coat's slit, the near arm, the near leg, the far leg and the scarf's
    tails; `far`, `fist`: the far arm of a drawing of the run behind his back or before his chest, and how far it is moved (px)."""
    made = over(both(bent_coat, body, goal), both(bent_slit, slit, goal))
    made = over(made, both(lambda d, at: bent_leg(d, NEAR, at), near, goal))
    made = over(made, both(lambda d, at: bent_leg(d, FAR, at), leg, goal))
    made = over(made, both(lambda d, at: B.ribbon(d.tail, at, d.at), tail, goal))
    for one, name in ((far, "far"), (fist, "fist")):
        if one is not None:
            *which, dx, dy = one
            d, joint = man(*which), "coat back 2" if name == "far" else "belt front up"
            more = np.array(goal[joint]) - np.array(d.at[joint])
            made = over(made, S.shifted(getattr(d, name), dx + more[0], dy + more[1]))
    return S.tidy(over(both(bent_arm, arm, goal), made))


#: The pictures between the walk's drawing 14 and the run's 24, and between the run's 16 and the walk's 21. For each: how much of the run its pose is, the walk's time and the run's
#: (chosen so that the far shoe, which stands, is at one place in both), the drawings of body, near arm, near leg, far leg and tails, and the far arm (drawing, px moved).
W_, R_ = (lambda k: ("walk", k)), (lambda k: ("run", k))
WAYS = {
    "into": [(0.14, 15.12, 18.43, (*W_(15), *R_(19), 0.2), W_(15), W_(15), W_(15), W_(15), W_(15), (*W_(15), 0, 0), None),
             (0.29, 16.35, 19.14, (*W_(16), *R_(19), 0.45), (*W_(16), *R_(19), 0.5), W_(16), W_(15), W_(16), W_(16), None, None),
             (0.43, 17.69, 19.95, (*W_(17), *R_(20), 0.72), R_(20), W_(18), R_(17), R_(20), W_(18), None, (*R_(20), -30, 20)),
             (0.57, 19.13, 20.89, R_(21), R_(21), R_(21), R_(17), R_(21), R_(21), None, (*R_(21), -16, 12)),
             (0.71, 20.67, 21.90, R_(22), R_(22), R_(22), R_(17), R_(22), R_(22), None, (*R_(22), -6, 5)),
             (0.86, 22.00, 22.97, R_(23), R_(23), R_(23), R_(23), R_(23), R_(23), None, (*R_(23), 0, 0))],
    "out": [(0.875, 12.60, 17.00, R_(17), R_(17), R_(17), R_(17), R_(17), R_(17), (*R_(17), 0, 0), None),
            (0.75, 13.96, 17.70, R_(17), R_(17), R_(18), R_(17), R_(17), R_(18), (*R_(17), 4, 3), None),
            (0.625, 15.38, 18.58, R_(20), R_(19), R_(19), R_(17), R_(19), R_(18), (*R_(19), 15, 6), None),
            (0.50, 16.69, 19.35, R_(20), R_(19), R_(19), R_(17), R_(19), R_(20), None, None),
            (0.375, 17.92, 20.10, (*R_(20), *W_(18), 0.25), (*R_(20), *W_(16), 0.4), W_(18), W_(15), R_(20), W_(18), None, None),
            (0.25, 19.04, 20.83, (*R_(21), *W_(19), 0.55), W_(16), W_(19), W_(18), R_(21), W_(19), None, None),
            (0.125, 20.08, 21.50, (*R_(21), *W_(20), 0.8), W_(16), W_(20), W_(20), R_(21), W_(20), None, None)],
}


def bridged(which: str) -> tuple[list, list, list]:
    """The pictures between the two rounds, their names, and where the heel of the far shoe is in each (px)."""
    made, names, heel = [], [], []
    for w, t, r, *parts in WAYS[which]:
        goal = between(pose("walk", t), pose("run", r), w)
        made.append(picture(goal, *parts))
        names.append(f"walk {t:g} > run {r:g} ({w:.2f})")
        heel.append(goal["far heel"][0])
    return made, names, heel


def out_of_take(t: float, q: int, w: float) -> np.ndarray:
    """A picture on the way out of his wave into the walk: `w` of the walk's drawing `q`, the rest the take's picture at `t`; the coat is bent from both and they run into each other."""
    goal = between(pose("take", t), pose("walk", q), w)
    share = float(np.clip((w - 0.15) / 0.7, 0, 1))
    which = ("take", t, "walk", q, share)
    one = ("take", t) if w < 0.7 else ("walk", q)                                # fingers, shoes and fringe out of one drawing: they would not lie on each other to the line
    return picture(goal, which, which, one, one, one, one, (*one, 0, 0))
