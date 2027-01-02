"""The grown-up's few steps of a run (small_acts.py, `JOG`): ten pictures of his run, as large as his walk and in its colours, and six between the two.

His run (tools/widget-bake/drawn-ages/middle-run-v4) is drawn 1.06 times as large as his walk; his belt is yellow there, his shoes are brown and his
trousers turn olive or violet from picture to picture. Beside the walk each of these is a cut: `Jog.ran` gives them the walk's size and colours.

From the walk into the run his arms bend, his coat flies up behind him and the tails of his scarf rise. In one tenth of a second that is a cut too.
So three pictures lie between the two as he starts and three as he slows down (`BETWEEN`). Head, collar and legs are those of the run's pictures 22,
25 and 28: in the first of them the shoe that is planted in the walk's picture 6 goes on with the ground, and from the last he lands on his other foot,
as the walk's first picture shows him. The coat is that of picture 25 without the near arm (`bare`), bent so that its outline lies between the flying
one and the walk's hanging one (`coat`). The near arm is the one he stands with or the run's own (hands.py, `ARMS`), turned at shoulder and elbow; the
far forearm and the scarf's tails are turned likewise. Nothing fades into anything.

All places are px from his ground point, to the right and down, in pictures as large as the walk's.
"""
from __future__ import annotations

from functools import lru_cache
from typing import NamedTuple

import numpy as np
from PIL import Image

from drawing import at, inked, over, premultiplied, straight, stroke, tidy
from hands import ARMS, WARM, grown_in
from run_arms import filled, placed, turned_about, wider
from run_colours import pieces, soft

#: So large his run is beside its own drawings, for his head to be as large as in the walk; and so far to the right of the walk's place it lies (px).
LARGE, AHEAD = 0.943, -14
#: The pictures of his run that are played, every third of thirty, in order; and how far beside its own place each lies (px right, px down): the
#: planted shoe goes with the ground to a pixel of the widget and stands as low as in the walk, and his trunk glides.
STEPS = {1: (2.7, 0), 4: (0, -2), 7: (1.8, 0), 10: (1.4, 5), 13: (4.1, 4), 16: (4.8, 3), 19: (5.5, 2), 22: (0.5, 3), 25: (-0.9, 4), 28: (3.0, 2)}
#: Where the collar lies in each picture, beside picture 25 (px right, px down).
TRUNK_AT = {0: (-3.79, -11.24), 1: (-3.11, -8.77), 4: (-0.28, 5.31), 7: (2.76, 11.16), 10: (1.88, -0.34), 13: (1.14, -12.0), 16: (2.73, -8.74),
            19: (4.17, 7.32), 22: (4.02, 12.61), 25: (0.0, 0.0), 28: (-3.58, -10.82)}


# MARK: - The walk's colours

#: The walk's trousers by their light: for each luminance red, green and blue. And the run's light there, brought nearer to the walk's.
LIGHT = (0, 35, 41, 47, 53, 59, 65, 71, 77, 83, 89, 95, 101, 107, 113, 119, 125, 137, 150)
TROUSERS = ((0, 0, 0), (51, 32, 20), (52, 40, 28), (57, 45, 33), (64, 50, 36), (73, 55, 41), (82, 60, 48), (92, 64, 51), (100, 69, 55), (109, 74, 60),
            (116, 79, 64), (122, 86, 71), (130, 91, 75), (140, 96, 78), (149, 101, 80), (153, 107, 84), (159, 113, 86), (168, 126, 92), (182, 142, 108))
EVEN = ((0, 60, 85, 105, 125, 150), (0, 60, 88, 105, 117, 135))
#: The colour of the shoes for a luminance of 1; what the colours of the scarf's tails, the hair, the belt and its buckle are multiplied by.
SHOE, TAIL, HAIR, LEATHER, BUCKLE = (1.154, 0.962, 0.824), (0.976, 0.96, 1.11), (0.985, 0.905, 0.92), (0.655, 0.455, 0.70), (0.80, 0.62, 0.95)
#: The shoes in each picture.
SHOES = {
    1: (((-222, -183), (-184.2, -178.8), (-184.8, -150.2), (-194, -122), (-202, -96), (-213, -96), (-224, -135)),
        ((89.2, -60.8), (119.2, -76.2), (124.5, -67.5), (164.5, -79.5), (173.5, -72.2), (164.5, -54.5), (114.5, -21), (102, -21), (93, -40.8))),
    4: (((-180, -209.5), (-145.5, -206.2), (-147.5, -171.5), (-160.8, -156), (-179.5, -125), (-194, -125), (-192, -148.8)),
        ((34, -38.8), (69.8, -40.8), (72.5, -32), (119, -26), (119, -13.5), (91.2, 1), (33.5, 2))),
    7: (((-112, -184.5), (-80.8, -184.8), (-76.8, -151.5), (-87, -138.8), (-98, -104.5), (-113, -102.5), (-117, -142.2)),
        ((-55, -44.2), (-16.8, -39.5), (-11.5, -26), (24.5, -13), (24.5, 1), (-61, 1), (-62, -22.2))),
    10: (((-127.5, -69), (-95.5, -51.5), (-91.5, -41.5), (-64, -15.5), (-67.5, -3), (-86, -5.5), (-116, -26), (-143.5, -34.5), (-140, -53)),
         ((-38.2, -112.2), (-18.2, -143.5), (-0.2, -122.2), (8, -78.8), (-0.5, -65.5), (-20, -78))),
    13: (((-176.8, -118.2), (-160.8, -100.8), (-162.5, -88.8), (-152.5, -40.8), (-160.5, -34), (-173.5, -44.5), (-190, -81.5), (-205, -94.5), (-202, -106.5)),
         ((49, -100.2), (87.2, -96.8), (91.8, -86.5), (125, -63.5), (122.5, -52.5), (43, -57), (41.5, -78.8))),
    16: (((-218, -175), (-182.8, -174.2), (-179.5, -145.5), (-193, -91.5), (-206.5, -89.5), (-217.5, -128.8)),
         ((91.2, -64.8), (117.8, -76.8), (123.2, -69.8), (169, -76), (171.5, -63.5), (107.8, -30), (98, -31.5))),
    19: (((-171, -206.5), (-140.2, -203), (-140.2, -163.5), (-155, -148), (-171, -126), (-187, -126), (-185, -148.8)),
         ((25, -42.2), (63.2, -42.2), (66.5, -33), (107.5, -24.5), (107.5, -15.5), (64.5, -4.5), (24.5, -0.5))),
    22: (((-107.5, -186), (-71.5, -184.5), (-68.8, -150.8), (-80, -136), (-94.5, -106), (-110, -107.5), (-109, -142.2)),
         ((-56.5, -44.2), (-16.8, -39.5), (-11.5, -29.5), (26, -17.5), (24.5, -5.5), (-60.5, -3), (-61, -22.2))),
    25: (((-122.8, -63), (-92.8, -48.8), (-86.5, -37.5), (-63, -12.2), (-67.5, -3), (-86, -5.5), (-119.5, -24), (-141, -33), (-137, -53)),
         ((-60.8, -135.5), (-35.5, -152.2), (-23.5, -155.5), (5.8, -128.8), (0, -115.5), (7.5, -88.8), (19.5, -72.2), (13, -63), (-3.5, -70.5), (-37, -104))),
    28: (((-206, -123), (-178.2, -132.8), (-163.5, -110.2), (-165, -85.5), (-163, -55), (-175, -51.5), (-190.5, -81.5), (-207, -105)),
         ((63.5, -84.8), (101.8, -90.2), (103.8, -83.5), (148.5, -75.5), (150, -65), (111.2, -50.5), (71.5, -46), (64.5, -65.5))),
}
#: What is seen of the belt and of its buckle, where the collar lies as in picture 25. (In picture 19 the arm hides them.)
BELTS = {
    1: (((-27.1, -432.6), (10.7, -424.8), (49.5, -418.5), (46.5, -397.8), (10.7, -404.6), (-29.5, -410.9), (-30.5, -418)),
        ((50.9, -422.2), (68.7, -421.7), (62.6, -389.5), (46, -391.9))),
    4: (((-9.8, -428.5), (26.8, -422.2), (47.3, -418.7), (42.9, -397.8), (26.8, -399.7), (18, -402), (3.6, -405.1), (6.3, -410.7), (5.3, -414.4), (-4.9, -419.7)),
        ((48.2, -422.9), (63.4, -422.2), (59.2, -389.5), (41.4, -391.9))),
    7: ((), ((45.8, -424.3), (61.9, -424.1), (61.2, -416.8), (49, -417))),
    10: (((-34.5, -432.5), (-22.8, -430), (-20, -419), (-14, -410), (-25, -412), (-36, -414.5)), ((42, -401.5), (56.5, -401.5), (54, -390), (43, -391))),
    13: (((-31.3, -430.5), (0.4, -423.1), (2.1, -421.2), (9.5, -413.9), (18, -410.2), (35, -409.5), (46, -410.9), (43.4, -395.6), (3.4, -402.4), (-35.7, -411.4)),
         ((46, -411.4), (64.3, -415.8), (57.5, -388.7), (42.4, -390.7))),
    16: (((-31.8, -431.7), (-15.2, -428.5), (-12.7, -423.6), (-8.6, -415.8), (-2.5, -410.2), (9.7, -406.5), (26.8, -404.8), (45.8, -406.1), (43, -396.1),
          (2.4, -404.6), (-37.1, -413.9)), ((45.8, -406.5), (62.1, -405.3), (57.3, -388.7), (41.9, -391.2))),
    22: (((-15.5, -429), (-9.4, -427.9), (12.5, -422.9), (30, -419.1), (43.5, -417.7), (39, -397), (20, -399.8), (11.5, -403.3), (7.5, -403), (-2.5, -412.3),
          (-9.4, -419.8)), ((45, -422.3), (60, -420.4), (54.4, -389.5), (38.1, -391))),
    25: (((-32, -433.5), (-20, -430.3), (0, -425), (20, -420.5), (40, -417.5), (48, -416.5), (43.5, -396), (20, -400), (0, -404.5), (-24, -409.5), (-37, -412),
          (-33.5, -424)), ((50, -422), (64.5, -420.7), (59, -388.3), (42, -390.5))),
    28: (((-25.9, -431), (-4.4, -427.3), (33.1, -421), (51, -418.8), (48, -397.9), (20.6, -402.3), (-4.4, -406), (-29.4, -409.5), (-28.1, -419.8)),
         ((52.5, -422.9), (68.1, -422), (63.4, -390.4), (47.5, -391))),
}
#: The near knee of picture 22, whose corner is broken there (loose specks, a pale rim): its outline, drawn anew, and its ink.
KNEE, KNEE_INK = ((77.6, -212), (78.8, -203), (79.4, -194), (78.9, -184), (75.6, -174.5), (69, -168), (59.5, -165), (46, -164)), (66, 42, 34)


# MARK: - The parts of picture 25, and what is taken from others

#: The outline of the coat without an arm: along the scarf, down the chest, the front edge, the hem and up the back.
SCARF = ((-10, -566), (-4, -579), (5, -578.5), (15, -575.5), (25, -570), (35, -563), (45, -555), (53, -548.5), (57, -547))
CHEST = ((57, -547), (61, -540), (65, -528), (69, -512), (72, -497), (74, -482), (74.2, -470), (73.5, -455), (71, -442), (68, -431), (64.5, -421), (62, -405),
         (59, -389))
FRONT = ((58.2, -387), (56.3, -370), (52.5, -343.5), (49.5, -321.9), (44.9, -301.8), (39.2, -275.2), (33.5, -246.7), (29.7, -229.6), (25.9, -206.8),
         (20.2, -187.9), (14.5, -170.4))
HEM = ((14.5, -170.4), (-0.6, -173.4), (-23.4, -178.3), (-46.2, -184), (-61.4, -190.9), (-76.6, -199), (-91.7, -208.7), (-110.7, -220), (-129.7, -233.4),
       (-146.8, -246.7), (-158, -260), (-163.5, -270.6))
BACK = ((-163.5, -270.6), (-160, -277), (-148.7, -285.4), (-129.7, -298), (-110.7, -311.2), (-99.4, -322.6), (-89.9, -336), (-75.4, -358.7), (-63.3, -379.6),
        (-53, -394), (-44, -404), (-37, -412), (-33.5, -424), (-32, -434), (-32.5, -440), (-34, -455), (-36, -470), (-37, -482), (-35.5, -492), (-33, -505),
        (-29.5, -520), (-23.5, -535), (-17, -548), (-12, -557), (-10, -566))
#: The ink of that outline, and how wide its lines are.
INK, LINES = (112, 76, 52), (1.5, 1.4)
#: Where the near arm lies over the coat, with its hand; and where the one of picture 13 does, whose coat is seen in its stead.
ARM = ((-11, -561), (0, -559), (7, -555), (11, -546), (11, -530), (10, -512), (6, -494), (-6, -487), (-36, -476), (-50, -464), (-48, -450), (-36, -432), (-28, -420),
       (-20, -407), (-6, -404), (2, -394), (3, -378), (-10, -365), (-24, -356), (-37, -363), (-50, -375), (-60, -375), (-69, -384), (-83, -405), (-101, -440),
       (-115, -470), (-115, -490), (-100, -509), (-60, -536), (-25, -558))
OTHER_ARM = ((-22, -556), (10, -556), (40, -531), (80, -540), (90, -400), (40, -406), (18, -406), (6, -413), (-4, -424), (-14, -445), (-19, -470), (-22, -500),
             (-23, -525))
#: So much farther right its back lies there, and its belt lower: row, px.
FARTHER = ((-560, -535, -505, -482, -455, -434, -412, -380, -350), (0, 0.5, 1.5, 3, 1.2, 1, 1, 0, 0))
LOWER = ((-430, -418, -400, -388), (0, 0.9, 0.9, 0))
#: The far forearm, its fist with it, and the elbow behind the coat.
FAR, FAR_ELBOW = ((60, -459), (74, -462), (85, -461.7), (95, -463.2), (105, -466.2), (118, -470.2), (130, -473.7), (134, -475.5), (138, -482.3), (143, -487.3),
                  (149, -490.7), (156, -490.2), (163, -486.5), (167.7, -479.5), (170.8, -470), (170.8, -462), (168, -454), (161.5, -447.7), (153, -444.7),
                  (145.5, -443.2), (144.6, -437), (144.3, -431.5), (139.3, -428.2), (128, -425.2), (112, -419.2), (95, -414.2), (80, -411.2), (65, -409.5),
                  (52, -409)), (46, -438)
#: The scarf's tails in picture 13, where the collar lies as in 25, and the point they hang from.
TAILS, ROOT = ((-7, -584.5), (-30, -582), (-45, -579.5), (-60, -575.5), (-75, -572), (-90, -569.5), (-103, -568.5), (-118, -569), (-130, -571.5), (-140, -577.5),
               (-142.5, -576), (-142, -558), (-143.5, -545.5), (-132, -542), (-120, -540), (-112, -539), (-118, -535.5), (-126.5, -527.5), (-119.5, -519),
               (-113.5, -511), (-107, -502), (-99, -504.5), (-91, -510.5), (-77, -516.5), (-61, -524.5), (-49, -532), (-37, -540.5), (-25, -547.5), (-15, -555),
               (-9.5, -561), (0, -566), (3, -580)), (-8, -574)
#: His head with the scarf round his neck, where the collar lies as in 25; in picture 28 there is a bit of the far sleeve under the scarf's front end.
HEAD = ((-10, -566), (-5, -579), (5, -577), (15, -574), (25, -568.5), (35, -561.5), (45, -553.5), (53, -547), (58, -545.5), (75, -545), (140, -545), (140, -760),
        (-42, -760), (-42, -604), (-30, -604), (-8, -592), (-9.5, -583), (-11.5, -572))
NOT_HEAD = {28: ((51.5, -561), (57, -565.5), (60.5, -566.5), (66, -566), (66, -553), (51.5, -553))}
#: The near shoulder, where the collar lies as in 25; and where hands.py's arms have theirs in their own picture.
SHOULDER, ARMS_SHOULDER = (-16, -536.5), (142, 236)
#: Where hands.py's arm of the run has its shoulder in picture 0, as large as the walk's.
RUNS_SHOULDER = (-19.7, -548)


# MARK: - The coat between flying and hanging

#: Points that go with the trunk, whose shape does not change: along the scarf, the chest, the back, and some within.
TRUNK = ((-10, -566), (-4, -579), (15, -575.5), (35, -563), (57, -547), (65, -528), (72, -497), (74.2, -470), (71, -442), (64.5, -421), (59, -389), (-33, -505),
         (-37, -482), (-34, -455), (-32, -434), (-37, -412), (0, -404.5), (42, -396.5), (10, -500), (0, -425))
#: So far the trunk leans forward in these pictures beside picture 25 (degrees), about a point in the collar.
LEAN, LEANS_ABOUT = {22: -1.4, 25: 0.0, 28: 1.4}, (20, -575)
#: The same ten points of the skirt's outline in the run's pictures and where it hangs in the walk, in picture 6 (`in`) and in its first (`out`): two
#: down the back, the tip, three along the hem, the front corner, and three up the front.
SKIRT = {
    22: ((-78.8, -348.6), (-122.7, -307.8), (-175.6, -265.7), (-141.1, -229.4), (-90.7, -192.9), (-39.2, -169.4), (-2.4, -159.4), (17.1, -218.3), (39.8, -289.2),
         (54.9, -357.5)),
    25: ((-75.4, -358.7), (-110.7, -311.2), (-163.5, -270.6), (-129.7, -233.4), (-76.6, -199), (-23.4, -178.3), (14.5, -170.4), (29.7, -229.6), (44.9, -301.8),
         (56.3, -370)),
    28: ((-72.1, -368.6), (-104.2, -319), (-150, -270.6), (-121.7, -232.3), (-71.5, -201.3), (-19.4, -188.6), (16.3, -183.3), (41.5, -239.1), (54.1, -311.7),
         (60, -381)),
    "in": ((-42, -320), (-53, -240), (-63.3, -148.2), (-29.5, -134), (12.5, -129.5), (51.5, -133), (78, -140.7), (78, -209), (75.5, -292), (67, -372)),
    "out": ((-40, -322), (-55, -240), (-81.1, -153.6), (-37, -134.5), (22, -125), (75, -130), (106.9, -143.8), (91, -222), (75.5, -305), (67.5, -372)),
}
#: The outline of the picture's own coat below the belt, which the legs lose, and the row at which its buckle ends.
OWN = {
    22: ((-37, -399.5), (-51.4, -383), (-65, -365), (-79.9, -347.3), (-102.6, -322.7), (-136.9, -297.2), (-161.5, -278), (-175.6, -265.7), (-161.5, -246.7),
         (-136.9, -225.8), (-102.6, -199.2), (-72.4, -183.3), (-38.1, -168.9), (-2.4, -159.4), (13.1, -206.8), (30.2, -256), (48.4, -318.9), (57.7, -374.5)),
    25: None,
    28: ((-36.6, -422.8), (-56.6, -387.2), (-75.6, -364.4), (-88.9, -339.7), (-102.2, -320.8), (-124.9, -299.9), (-142, -282.8), (-150, -270.6), (-140.1, -254.3),
         (-121.1, -231.5), (-98.3, -217.5), (-75.6, -203), (-60.4, -196.6), (-33.8, -191.7), (-7.2, -186), (16.3, -183.3), (40.2, -233.4), (47.8, -267.6),
         (53.5, -305.6), (58, -351), (60, -381.5)),
}
BUCKLE_ENDS = {22: -378, 25: -388, 28: -399}
#: What of his legs is seen beside a coat that hangs otherwise: its outline, and the line of ink along its edge, if it has one.
BEHIND = {
    22: (((-70, -182), (-68, -157), (-30, -155), (12, -155), (34, -165), (34, -215), (0, -215)), None),
    25: (((34, -252), (34, -203), (50, -208), (66, -220), (66, -236), (56, -252)), None),
    28: (((-110, -205.5), (-100, -215.5), (-76, -239.5), (-50, -265), (-45, -195), (-75, -190)), ((-113, -202.5), (-100, -215.5), (-76, -239.5), (-60, -255))),
}
LEG_INK = (70, 44, 34)


class Between(NamedTuple):
    """A picture between walk and run: the run's picture it has head and legs of; the walk's side it is on; how far the coat hangs (0 as in the run, 1
    as in the walk); whose near arm it has, how far the upper arm stands back and how far the elbow is bent (degrees); how far the far forearm is
    turned down and where its elbow lies; how far the scarf's tails are turned down; and where the picture lies beside the run's place (px)."""
    of: int
    side: str
    hangs: float
    arm: tuple[str, float, float]
    far: tuple[float, tuple[float, float]]
    tails: float
    place: tuple[int, int]


#: The three pictures as he starts, and the three as he slows down. His last leap is lower and shorter than the others.
BETWEEN = (Between(22, "in", 0.60, ("own", 27, 42), (55, (18, -425)), 30, (0, 3)), Between(25, "in", 0.30, ("run", 43, 66), (25, (30, -432)), 13, (-1, 4)),
           Between(28, "in", 0.08, ("run", 53, 80), (3, (46, -441)), -2, (3, 2)),
           Between(22, "out", 0.12, ("run", 45, 72), (14, (8, -421)), 1, (0, 3)), Between(25, "out", 0.40, ("run", 36, 52), (38, (20, -428)), 18, (-1, 4)),
           Between(28, "out", 0.72, ("own", 25, 28), (57, (18, -425)), 36, (-6, 8)))
#: How many pictures there are: first the run's, in the order of `STEPS`, then those between.
COUNT = len(STEPS) + len(BETWEEN)


def smooth(points, fine: int = 8) -> list[tuple[float, float]]:
    """A curve through the points (Catmull and Rom)."""
    p = np.array(points, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        for t in np.linspace(0, 1, fine, endpoint=False):
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return [*out, tuple(p[-1])]


def spline(there, here, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """A thin plate bent through the points: the places from which the picture comes at (x, y), if what lies at `here` shall lie at `there`."""
    there, here = np.array(there, float), np.array(here, float)

    def bends(square):
        return np.where(square > 0, square * np.log(np.maximum(square, 1e-9)), 0)
    plane = np.hstack([np.ones((len(there), 1)), there])
    whole = np.block([[bends(((there[:, None] - there[None]) ** 2).sum(axis=2)), plane], [plane.T, np.zeros((3, 3))]])
    share = np.linalg.solve(whole, np.vstack([here, np.zeros((3, 2))]))
    out = share[-3] + x[..., None] * share[-2] + y[..., None] * share[-1]
    for point, weight in zip(there, share):
        out = out + bends((x - point[0]) ** 2 + (y - point[1]) ** 2)[..., None] * weight
    return np.round(out * 4096) / 4096                                    # the last places of a sum like this are not the same on every machine


class Jog:
    """Makes the pictures. `run`: picture i of his run (bytes), his ground point at `run_ground`; `stand`: he as he stands (bytes). What is made is
    `shape` large (rows, columns), his ground point at `ground`."""

    def __init__(self, run, run_ground, stand: np.ndarray, shape: tuple[int, int], ground: tuple[float, float]):
        self.run, self.run_ground, self.stand, self.shape, self.ground = run, run_ground, stand, shape, ground
        self.gx, self.gy = np.meshgrid(np.arange(shape[1], dtype=np.float32), np.arange(shape[0], dtype=np.float32))
        self.x, self.y = self.gx - ground[0], self.gy - ground[1]

    def on(self, points, by=(0.0, 0.0)) -> list[tuple[float, float]]:
        """The points where they lie in the array."""
        return [(x + by[0] + self.ground[0], y + by[1] + self.ground[1]) for x, y in points]

    def held(self, points, by=(0.0, 0.0), more: int = 0) -> np.ndarray:
        """What the outline holds, as coverage 0 ... 1; `more` px on every side."""
        inside = filled(self.shape, self.on(points, by))
        return wider(inside, more) if more else inside

    def line(self, points, width: float, ends: float | None = None, by=(0.0, 0.0)) -> np.ndarray:
        return stroke(self.shape, self.on(points, by), width, ends)

    def about(self, hole: np.ndarray, room: int):
        """The box round the hole, with room."""
        rows, columns = np.nonzero(hole)
        return np.s_[rows.min() - room:rows.max() + room + 1, columns.min() - room:columns.max() + room + 1]

    # MARK: The run in the walk's size and colours

    def sized(self, i: int, right: float = 0.0, down: float = 0.0) -> np.ndarray:
        """Picture i of the run (premultiplied), as large as the walk, so far beside its place."""
        picture, pad = premultiplied(self.run(i)), 300
        picture = np.pad(picture, ((pad, pad), (pad, pad), (0, 0)))
        left = self.run_ground[0] - (self.ground[0] + AHEAD + right) / LARGE + pad
        top = self.run_ground[1] - (self.ground[1] + down) / LARGE + pad
        box = (left, top, left + self.shape[1] / LARGE, top + self.shape[0] / LARGE)
        planes = [np.asarray(Image.fromarray(picture[..., c], "F").resize(self.shape[::-1], Image.LANCZOS, box=box)) for c in range(4)]
        return tidy(np.stack(planes, axis=2))

    @lru_cache(maxsize=None)
    def ran(self, i: int, right: float = 0.0, down: float = 0.0) -> np.ndarray:
        """Picture i of the run (premultiplied) as large as the walk and in its colours, so far beside its place."""
        out = self.coloured(self.sized(i, right, down), i, (right, down))
        return self.knee(out, (right, down)) if i == 22 else out

    def coloured(self, picture: np.ndarray, i: int, by) -> np.ndarray:
        """The picture in the walk's colours; what it shows is where it is in picture i, moved `by` px."""
        alpha = np.maximum(picture[..., 3:], 1e-4)
        colour = picture[..., :3] / alpha * 255
        r, g, b = (colour[..., c] for c in range(3))
        light = colour @ np.array([0.3, 0.59, 0.11])
        # Below the coat's belt all that is dark is trousers or shoe.
        cloth = (self.y > -345) * np.clip((186 - colour.max(axis=2)) / 16, 0, 1) * (r - b < 118)
        aim = np.stack([np.interp(np.interp(light, *EVEN), LIGHT, plane) for plane in zip(*TROUSERS)], axis=2)
        shoe = np.maximum.reduce([self.held(outline, by) for outline in SHOES.get(i, ())] or [np.zeros(self.shape)])[..., None]
        aim = aim * (1 - shoe) + light[..., None] * np.array(SHOE) * shoe
        colour = colour + (aim - colour) * cloth[..., None]
        red = (r > 95) & (g < r * 0.64) & (b < r * 0.62) & (self.y < -425) & (self.y > -640) & (self.x < -20)
        brown = (r > 50) & (r < 185) & (g < r * 0.74) & (b < g * 1.03) & (self.y < -588)
        for where, by_ in ((red, TAIL), (brown, HAIR)):
            colour = colour * (1 + (np.array(by_) - 1) * soft(where, 0.8)[..., None])
        for outline, by_ in zip(BELTS.get(i, ()), (LEATHER, BUCKLE)):
            if outline:
                colour = colour * (1 + (np.array(by_) - 1) * self.held(outline, np.add(TRUNK_AT[i], by))[..., None])
        return tidy(np.concatenate([np.clip(colour, 0, 255) / 255 * picture[..., 3:], picture[..., 3:]], axis=2).astype(np.float32))

    def knee(self, picture: np.ndarray, by) -> np.ndarray:
        """Picture 22 with its near knee whole."""
        inside = self.held((*KNEE, (46, -184), (60, -190), (70, -212)), by)
        picture = picture * (1 - self.held((*KNEE, (46, -156), (96, -156), (96, -212)), by))[..., None]
        box = self.about(inside > 0.02, 16)
        part, hole = picture[box], (inside > 0.02)[box]
        grown = np.concatenate([grown_in(part[..., :3], hole, trousers(part) & (part[..., 0] > 0.42) & (part[..., 2] < part[..., 0] * 0.66) & ~hole, 200),
                                np.ones(hole.shape + (1,), np.float32)], axis=2)
        share = inside[box][..., None]
        picture[box] = grown * share + part * (1 - share)
        return inked(picture, self.line(KNEE, 1.4, 0.7, by), KNEE_INK)

    # MARK: The parts of a picture between

    def with_the_trunk(self, i: int, points) -> np.ndarray:
        """Where points of picture 25's trunk lie in picture i."""
        angle = np.radians(-LEAN[i])
        c, s = np.cos(angle), np.sin(angle)
        x, y = (np.array(points, float) - LEANS_ABOUT).T
        return np.stack([x * c - y * s, x * s + y * c], axis=1) + LEANS_ABOUT + TRUNK_AT[i]

    @lru_cache(maxsize=None)
    def bare(self) -> np.ndarray:
        """The coat of picture 25 without its near arm, in the walk's colours: under the arm it is picture 13's, toned as 25's is round it; where there is
        an arm in both, its colours grow in."""
        own = self.sized(25)
        right = np.interp(self.y[:, 0], *FARTHER)[:, None] * np.clip((20 - self.x) / 30, 0, 1)
        down = np.interp(self.y[:, 0], *LOWER)[:, None]
        other = self.sized(13, *np.negative(TRUNK_AT[13]).tolist())
        coat = tidy(at(other, (self.gx + right).astype(np.float32), (self.gy + down).astype(np.float32)))
        gone = sum(self.held(ARM, more=px) for px in range(4)) / 4
        hole, away = gone > 0.02, self.held(OTHER_ARM, more=2) > 0.02
        box, whole = self.about(hole, 12), self.held([*SCARF, *smooth(CHEST)[1:], *FRONT, *smooth(HEM)[1:], *smooth(BACK)[1:]])

        def yellow(of):
            return WARM(*(of[..., c] for c in range(3))) & (of[..., 3] > 0.99)
        less = (own - coat)[..., :3]
        known = yellow(own) & yellow(coat) & ~hole & ~away & (np.abs(less).max(axis=2) < 0.25)
        coat[box][..., :3] += grown_in(less[box], hole[box], known[box], 160) * coat[box][..., 3:]
        share = gone[..., None]
        out = own * (1 - share) + tidy(coat) * share
        inner = hole & away & (whole > 0.5)
        grown = out.copy()
        grown[box][..., :3] = grown_in(out[box][..., :3], inner[box], (yellow(out) & ~inner & (whole > 0.98))[box], 200)
        grown[..., 3] = 1
        out = np.where(inner[..., None], own * (1 - share) + grown * share, out)
        # Within its outline the coat is whole, and the outline's ink is drawn anew.
        open_ = (whole > 0.02) & (out[..., 3] < 0.99)
        grown = grown_in(out[box][..., :3], open_[box], (yellow(out) & (whole > 0.98))[box], 60)
        out[box][..., :3] = np.where(open_[box][..., None], grown, out[box][..., :3])
        out[..., 3] = np.where(open_, 1, out[..., 3])
        out = tidy(out * whole[..., None])
        for points, width in ((smooth(BACK[:-2]), LINES[0]), (smooth(HEM), LINES[0]), (FRONT, LINES[1]), (smooth(CHEST), LINES[1])):
            out = inked(out, self.line(points, width), INK)
        return self.coloured(out, 25, (0.0, 0.0))

    def coat(self, one: Between) -> np.ndarray:
        """The coat on the trunk of the picture, its skirt between flying and hanging."""
        skirt = np.array(SKIRT[one.of]) * (1 - one.hangs) + np.array(SKIRT[one.side]) * one.hangs
        places = spline(np.vstack([self.with_the_trunk(one.of, TRUNK), skirt]), np.vstack([TRUNK, SKIRT[25]]), self.x, self.y)
        return tidy(at(self.bare(), (places[..., 0] + self.ground[0]).astype(np.float32), (places[..., 1] + self.ground[1]).astype(np.float32)))

    def head(self, one: Between) -> np.ndarray:
        """His head and the scarf round his neck."""
        keep = self.held(self.with_the_trunk(one.of, HEAD))
        if one.of in NOT_HEAD:
            keep = keep * (1 - self.held(NOT_HEAD[one.of]))
        return self.ran(one.of) * keep[..., None]

    def legs(self, one: Between) -> np.ndarray:
        """His legs without the coat of the picture, and what of them comes out beside the other."""
        i = one.of
        own = [(-37, -412), *smooth(BACK[:12])[::-1], *smooth(HEM)[::-1][1:], *FRONT[::-1][1:]] if OWN[i] is None else OWN[i]
        out = self.ran(i) * ((1 - self.held(own, more=2)) * np.clip(self.y - BUCKLE_ENDS[i] - 1, 0, 1))[..., None]
        whole = np.zeros(self.shape, bool)
        for piece in pieces(out[..., 3] >= 40 / 255):
            if piece.sum() >= 150:                                        # smaller ones are specks of the coat's ink
                whole |= piece
        for _ in range(3):
            whole = whole | np.roll(whole, 1, 0) | np.roll(whole, -1, 0) | np.roll(whole, 1, 1) | np.roll(whole, -1, 1)
        out = (out * whole[..., None]).astype(np.float32)
        outline, edge = BEHIND[i]
        inside, cloth = self.held(outline), trousers(out) & (self.held(own, more=6) < 0.02)
        hole = (inside > 0.5) & ~cloth
        box = self.about(hole, 14)
        grown = np.concatenate([grown_in(out[box][..., :3], hole[box], cloth[box], 200), np.ones(hole[box].shape + (1,), np.float32)], axis=2)
        share = (inside * hole)[box][..., None]
        out[box] = grown * share + out[box] * (1 - share)
        return tidy(inked(out, self.line(edge, 1.3), LEG_INK) if edge else out)

    def tails(self, one: Between) -> np.ndarray:
        """The tails of the scarf, turned down about where they hang from: the more, the farther out."""
        lies = TRUNK_AT[one.of]
        own = self.ran(13, *np.subtract(lies, TRUNK_AT[13]).tolist()) * self.held(TAILS, lies)[..., None]
        dx, dy = self.x - ROOT[0] - lies[0], self.y - ROOT[1] - lies[1]
        share = np.clip(np.hypot(dx, dy) / 70, 0, 1)
        angle = np.radians(one.tails) * share * share * (3 - 2 * share)
        c, s = np.cos(angle), np.sin(angle)
        root = self.on([ROOT], lies)[0]
        return tidy(at(own, (root[0] + dx * c - dy * s).astype(np.float32), (root[1] + dx * s + dy * c).astype(np.float32)))

    def far_arm(self, one: Between) -> np.ndarray:
        """The far forearm, drawn on behind the coat as it is at its edge, turned about its elbow."""
        own = self.ran(25) * self.held(FAR)[..., None]
        past = np.clip(84 - self.x, 0, 60)
        on = tidy(at(own, np.where(past > 0, 84 + np.minimum(past, 20) * 0.35 + self.ground[0], self.gx).astype(np.float32), (self.gy - past * 0.10).astype(np.float32)))
        arm = np.where((past > 0)[..., None], on, own) * (self.x > 24)[..., None]
        turn, elbow = one.far
        here, there = self.on([FAR_ELBOW])[0], self.on(self.with_the_trunk(one.of, [elbow]))[0]
        return tidy(at(arm, *(v.astype(np.float32) for v in turned_about(self.gx, self.gy, here, there, turn, (here[0] + 1, here[1]), 1))))

    def near_arm(self, one: Between) -> np.ndarray:
        """The near arm, turned at the shoulder and at the elbow; there the one turn goes over into the other."""
        whose, back, bend = one.arm
        arm, lies = ARMS[whose], self.on(self.with_the_trunk(one.of, [SHOULDER]))[0]
        if whose == "own":
            # His own sleeve, moved by whole px, so that it stays as sharp as it is.
            right, down = (round(a - b) for a, b in zip(lies, ARMS_SHOULDER))
            own = premultiplied(self.stand) * wider(filled(self.stand.shape[:2], arm.outline), arm.more)[..., None]
            cut = np.zeros((*self.shape, 4), np.float32)
            cut[down:down + own.shape[0], right:right + own.shape[1]] = own[:self.shape[0] - down, :self.shape[1] - right]
            joints = [(x + right, y + down) for x, y in arm.joints]
        else:
            def place(points):
                return [((x - ARMS_SHOULDER[0]) * LARGE + RUNS_SHOULDER[0], (y - ARMS_SHOULDER[1]) * LARGE + RUNS_SHOULDER[1]) for x, y in points]
            cut = self.sized(0) * self.held(place(arm.outline))[..., None]
            for points, width, ends, ink in arm.lines:
                cut = inked(cut, self.line(place(points), width * LARGE, ends * LARGE), ink)
            joints = self.on(place(arm.joints))
        shoulder, elbow, wrist = joints

        def leans(upper, lower):
            return float(np.degrees(np.arctan2(upper[0] - lower[0], lower[1] - upper[1])))
        upper, fore = back - leans(shoulder, elbow), back - bend - leans(elbow, wrist)
        there = placed(shoulder, elbow, lies, upper, 1)
        end = placed(elbow, wrist, there, fore, 1)
        way = sum(np.subtract(b, a) / np.hypot(*np.subtract(b, a)) for a, b in ((lies, there), (there, end)))
        past = ((self.gx - there[0]) * way[0] + (self.gy - there[1]) * way[1]) / np.hypot(*way)
        share = np.clip(past / 60 + 0.5, 0, 1)
        share = share * share * (3 - 2 * share)
        above, below = turned_about(self.gx, self.gy, shoulder, lies, upper, elbow, 1), turned_about(self.gx, self.gy, elbow, there, fore, wrist, 1)
        return tidy(at(cut, *((u * (1 - share) + f * share).astype(np.float32) for u, f in zip(above, below))))

    def between(self, one: Between) -> np.ndarray:
        """The picture between walk and run, from the back to the front."""
        out = self.far_arm(one)
        for layer in (self.tails(one), self.legs(one), self.coat(one), self.near_arm(one), self.head(one)):
            out = over(layer, out)
        right, down = one.place
        return np.roll(out, (down, right), axis=(0, 1))

    def picture(self, k: int) -> np.ndarray:
        """Picture k (bytes): the run's own in the order of `STEPS`, then those between."""
        steps = list(STEPS)
        return straight(self.ran(steps[k], *map(float, STEPS[steps[k]])) if k < len(steps) else self.between(BETWEEN[k - len(steps)]))


def trousers(picture: np.ndarray) -> np.ndarray:
    """Where the picture is the cloth of his trousers."""
    r, g, b, alpha = (picture[..., c] for c in range(4))
    return (alpha > 0.99) & (r < 0.66) & (r > 0.34) & (g < r * 0.8) & (b > r * 0.45)
