#!/usr/bin/env python3
"""The small acts of the widget's film, made from the drawings there are (1 January 2027, docs/plans/2027-01-01-widget-film.md, sections 3.6
and 4; docs/handoffs/living-actions.md, "Small acts made from the drawings"): he looks up, looks down, nods and blinks as he walks, where he
stands and where he sits, and his head sinks a little in his sleep. Nothing is drawn anew and no model is asked: **his own profile head is
turned in its plane, behind the collar of his scarf; everything from the collar down is the picture that was there.**

How one picture is made (`Posture.picture`):

1. The ink line of the collar's upper edge is followed through the picture (`follow`), from a line given once for the first picture and carried
   along with the collar (`register`). What is above it is the head, what is below it the body. At no turn the two are the picture again.
2. The head goes on behind the collar (`behind_collar`): hair, the line of the nape and the skin of the neck are drawn on downwards in their own
   colours, and the throat's line with them, so that a neck is there when the chin goes up.
3. The head is turned about a point in the neck, and the body is laid over it: the collar covers the seam, and the chin that goes down goes
   behind it.
4. Lids (`lidded`): the eye grows over with the skin round it and one stroke of the drawing's ink is the lid, as child_lids.py does it; where
   the child and the older man rest, the lids are the ones of the clips that blink there.

The acts are the table `ACTS`: for every tenth of a second how far the head is turned (degrees, up is above nought) and how the lids are. The
first and the last picture are the neighbour's own, and so is every picture in which nothing is turned and no lid is down. In the walk each
picture's road is the walk's own at that step.

Some acts are of another kind (`OTHERS`). The child runs a few steps: the pictures are the walk's and those of his run, in the walk's
colours (run_colours.py), joined where the legs and the planted shoe go on; at both joins his arms bend and open over three tenths of a second
(run_arms.py). He and the grown-up stand bent with a hand on the knee and get their breath back: pictures of their sitting-down, the child's arm
turned to the knee (hands.py); the breath shows at the mouth, which opens and shuts (mouths.py). When the grown-up has straightened up from there, a
hand goes to his waist for a moment. And he runs a few steps too, with three pictures between his walk and his run on either side (jog.py). The older
man leans on his cane and gets his breath back, or takes a deep breath and leans on it as he lets it go (on_his_cane.py).

    python -I -B tools/widget-film/small_acts.py                      # every pack into tools/widget-bake/drawn-actions/, and acts.json
    python -I -B tools/widget-film/small_acts.py --only old-look-up-walk,child-nod-walk --out DIR      # some of them, somewhere else
    python -I -B tools/widget-film/small_acts.py --check              # the packs there are exactly these

Needs numpy and Pillow at the versions of tools/widget-bake/bake.sh; the same bytes every time.
"""
from __future__ import annotations

import argparse
import io
import json
import re
import sys
from functools import lru_cache
from pathlib import Path
from typing import NamedTuple

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
BAKE = HERE.parent / "widget-bake"
sys.path[:0] = [str(BAKE), str(HERE)]
import hands  # noqa: E402
import jog  # noqa: E402
import life  # noqa: E402
import mouths  # noqa: E402
import on_his_cane  # noqa: E402
import run_arms  # noqa: E402
import run_colours  # noqa: E402
from drawing import ROOM, at, curve, grown_over, inked, one_piece, over, premultiplied, read, straight, stroke, tidy, turned  # noqa: E402

PACKS = BAKE / life.ACTIONS
TABLE = HERE / "acts.json"
FPS = life.FPS
#: What a pack keeps clear round its ink, as the packs there are.
MARGIN = 6


# MARK: - Where things are

def on_ground(picture: np.ndarray) -> np.ndarray:
    """On a blue that no drawing has, with the alpha: what two pictures are compared as."""
    return np.concatenate([picture[..., :3] + (1 - picture[..., 3:]) * np.array([0.2, 0.4, 0.9], np.float32), picture[..., 3:]], axis=2)


def register(first: np.ndarray, other: np.ndarray, box, reach: int = 14) -> tuple[float, float]:
    """How far the part `box` (x0, y0, x1, y1) of the picture `first` has gone in `other`: x and y, to a tenth of a pixel."""
    x0, y0, x1, y1 = box
    wanted = on_ground(first[y0:y1, x0:x1])
    field = on_ground(other[y0 - reach:y1 + reach, x0 - reach:x1 + reach])
    size = 2 * reach + 1
    error = np.array([[np.mean((field[j:j + y1 - y0, i:i + x1 - x0] - wanted) ** 2) for i in range(size)] for j in range(size)])
    row, column = np.unravel_index(error.argmin(), error.shape)

    def finer(line, i):
        bend = line[i - 1] - 2 * line[i] + line[i + 1] if 0 < i < size - 1 else 0
        return 0.5 * (line[i - 1] - line[i + 1]) / bend if bend > 1e-9 else 0.0
    return round(float(column - reach + finer(error[row], column)), 2), round(float(row - reach + finer(error[:, column], row)), 2)


def follow(picture: np.ndarray, line, reach: int = 4) -> tuple[np.ndarray, np.ndarray]:
    """The darkest path through the picture near `line` [(x, y), ...]: a row (to a part of a pixel) for every whole x from its first to its last."""
    dark = picture[..., :3].mean(axis=2) + (1 - picture[..., 3]) * 0.8
    line = np.array(line, np.float64)
    xs = np.arange(int(np.ceil(line[0, 0])), int(line[-1, 0]) + 1)
    guess = np.interp(xs, line[:, 0], line[:, 1])
    base, steps = np.rint(guess).astype(int), np.arange(-reach, reach + 1)
    cost = np.stack([dark[base[i] + steps, x] + 0.02 * np.abs(base[i] + steps - guess[i]) for i, x in enumerate(xs)]).astype(np.float64)
    best, back = cost[0], []
    for i in range(1, len(xs)):
        apart = np.abs((base[i] + steps)[:, None] - (base[i - 1] + steps)[None])
        through = np.where(apart <= 2, best[None] + 0.03 * apart, np.inf)
        back.append(through.argmin(axis=1))
        best = through.min(axis=1) + cost[i]
    j, ys = int(best.argmin()), []
    for i in range(len(xs) - 1, -1, -1):
        y = base[i] + steps[j]
        a, b, c = (float(dark[y + d, xs[i]]) for d in (-1, 0, 1))
        bend = a - 2 * b + c
        ys.append(y + (0.5 * (a - c) / bend if bend > 1e-6 and abs(0.5 * (a - c) / bend) < 1 else 0.0))
        j = int(back[i - 1][j]) if i else j
    return xs, np.convolve(np.pad(np.array(ys[::-1]), 2, mode="edge"), np.ones(5) / 5, "valid")


# MARK: - The drawings and the places in them

WALKS = {"child": "drawn-frames/walk", "middle": "drawn-ages/middle-walk-v4", "old": "drawn-ages/old-walk-v4b"}

#: For each age and posture, in the pixels of its first picture:
#: collar   the ink line of the collar's upper edge, from its back corner to its front one
#: back, front   where the background is between the head and the collar: what is above the line is the head's, what is below it the body's
#: pivot    the point in the neck about which the head turns
#: hair     (x0, drift, x1, drift): the hair meets the collar from x0 to x1; behind it each side goes on, so many px to the right a px down,
#:          till they meet; None: it ends at the collar, and x0 is where the nape begins
#: neck     (x0, drift, x1): the skin of the neck goes on from the hair, or from x0, to x1, the throat; its own drift is the throat line's
#: from_    the columns whose colours hair and neck go on in, or the colour itself
#: edges    the ink and the width of the lines at the back and at the front of the hair, behind the collar
#: lines    strokes of ink that go with the head, from the jaw on: the throat's first
#: trim     (x, px): so much earlier the head's own pixels end, where the end of the jaw's line would stand beside the throat's
#: box      the part of the collar, and face the part of the head, by which the walk's other pictures are laid on the first
#: eye      (x0, y0, x1, y1): what the lids grow over (an ellipse); half, shut: the lid's stroke; lens: it stays inside the glasses
PLACES = {
    ("child", "walk"): dict(
        collar=[(159.5, 100.3), (165, 102.3), (170, 105), (175, 107.7), (180, 110), (185, 112), (190, 114), (194, 115.8), (200, 118), (205, 119.5),
                (210, 121), (215, 122), (220, 123), (225, 123.9), (230, 124.8), (235, 126.2), (239, 127.6)],
        back=[(150, 80), (165, 92), (175, 101), (185, 108.6), (190, 112), (193, 113.8)],
        front=[(229, 123.9), (232, 124.1), (236, 124.5), (240, 124.8), (262, 124.8)],
        pivot=(208, 121), hair=None, neck=(195.6, 0.55, 227.5), hair_from=None, neck_from=(211, 122, 112),
        lines=[dict(points=[(227.7, 122.7), (227.0, 126), (225.0, 136), (223.0, 146)], width=1.3, ink=(84, 36, 36)),
               dict(points=[(218, 119.3), (222, 120.7), (225, 121.7), (227.7, 122.7)], width=1.1, ink=(92, 44, 30)),
               dict(points=[(195.4, 114.6), (197.6, 118.6), (202.6, 127.6)], width=1.3, ink=(74, 36, 28))],
        box=(150, 95, 245, 160), face=(180, 60, 262, 118),
        eye=(237, 67, 259, 93), half=((238.5, 82.0), (249.5, 75.0), (259.0, 80.5)), shut=((238.5, 82.5), (249.0, 89.5), (258.5, 82.0)),
        lid=dict(ink=(38, 30, 24), width=3.4, ends=1.6)),
    ("middle", "walk"): dict(
        collar=[(140, 111.5), (144, 111), (147, 111.5), (150, 112.8), (155, 114.8), (160, 116.3), (165, 118), (170, 120), (175, 122), (180, 124),
                (185, 126), (190, 127.5), (195, 129.5), (200, 131.5), (203, 133.5)],
        back=[(125, 98), (135, 104), (141, 107.6), (145, 109.9), (147.5, 110.9)],
        front=[(191.5, 125.6), (194, 126), (200, 126.4), (210, 126), (222, 124)],
        pivot=(171, 119), hair=(148.6, 0.75, 156.0, -0.8), neck=(None, 0.5, 189.6), hair_from=(150.6, 154.0), neck_from=(160.0, 185.5),
        lines=[dict(points=[(190.6, 123.4), (189.8, 125.4), (189.2, 128), (187.4, 138), (185.4, 148)], width=1.5, ink=(84, 62, 62))],
        edges=((66, 30, 28), 1.5, (46, 20, 10), 1.5),
        box=(130, 105, 210, 165), face=(145, 52, 222, 118),
        eye=(193.6, 66.4, 213.2, 87), half=((195.4, 78.5), (203.0, 74.6), (211.0, 75.6)), shut=((195.4, 78.5), (203.0, 82.6), (210.8, 79.4)),
        lid=dict(ink=(46, 26, 16), width=2.7, ends=1.2)),
    ("old", "walk"): dict(
        collar=[(122, 113.5), (126, 112.5), (130, 113), (135, 114), (140, 115), (145, 116.2), (150, 117.2), (155, 118.2), (160, 119.5), (165, 120.5),
                (170, 121.5), (175, 122.5), (180, 123.5), (185, 125), (190, 126.5), (193, 128)],
        back=[(105, 96.5), (115, 104.2), (120, 108.2), (124, 110.3), (127, 111.2), (129.5, 111.9)],
        front=[(186.5, 124.0), (190, 123.9), (195, 123.5), (200, 122.6), (215, 118)],
        pivot=(159, 119), hair=(130.2, 1.35, 145.4, -0.6), neck=(None, 0.6, 184.4), hair_from=(133.0, 143.0), neck_from=(149.5, 176.5),
        lines=[dict(points=[(192, 121.9), (188, 122.3), (184.4, 123.2), (181.4, 125.4), (177.4, 130.4), (172.4, 138)], width=1.4, ink=(70, 58, 48))],
        edges=((74, 66, 72), 2.0, (88, 72, 58), 1.5), trim=[(175, 0), (177, 2.4), (183.5, 2.4), (185.5, 0)],
        box=(115, 108, 200, 180), face=(130, 50, 215, 116),
        eye=(191.6, 64.9, 205.0, 86.7), half=((191.0, 75.2), (196.5, 75.4), (201.6, 74.8)), shut=((191.0, 76.0), (196.5, 78.6), (201.8, 76.4)),
        lid=dict(ink=(20, 12, 4), width=2.3, ends=1.5), lens=(253, 242, 218)),
    ("child", "stand"): dict(
        collar=[(92, 118.4), (94.2, 117.8), (100.1, 120.1), (104.5, 121.5), (110.1, 122.8), (115.1, 123.8), (120.1, 124.8), (125.1, 125.1),
                (129.5, 125.6), (132.6, 125.8), (136.4, 126.2), (140.1, 126.8), (145.1, 127), (155.1, 127), (160.1, 127), (164.5, 126.9), (169, 126.7),
                (173, 126.7), (176.1, 127), (178.9, 128)],
        back=[(90, 100), (97, 107), (104.5, 112.5), (112, 117), (119.5, 120.2), (125.5, 122.4), (128.6, 123.8), (130, 124.4)],
        front=[(168.5, 125.5), (172, 125.4), (175, 125.3), (179, 125.2), (200, 125)],
        pivot=(144.5, 127), hair=None, neck=(131.4, 0.6, 165), hair_from=None, neck_from=(201, 124, 102),
        lines=[dict(points=[(165.3, 125.0), (164.8, 128.5), (163.6, 138), (162.4, 148)], width=1.3, ink=(84, 36, 30)),
               dict(points=[(150, 122.2), (154, 123.6), (158, 124.6), (162, 125.0), (165.3, 125.0)], width=1.1, ink=(92, 44, 30)),
               dict(points=[(130.6, 122.6), (131.2, 125.4), (136.5, 134.4)], width=1.3, ink=(74, 30, 28))]),
    ("middle", "stand"): dict(
        collar=[(78.5, 109.2), (80, 107.8), (85, 107.7), (89, 108.4), (95.2, 110.6), (100.2, 112.6), (105.2, 114.5), (110, 116.2), (115.2, 118.2), (120, 120),
                (125.2, 122), (128.7, 123.6), (132, 125.1), (135.2, 126.6), (139.6, 128.2), (142.7, 130.4), (144, 132)],
        back=[(65, 94.5), (75, 100.5), (81, 104), (84.8, 106.1), (87.2, 107)],
        front=[(131.3, 122.2), (134, 122.6), (140, 123), (150, 122.5), (162, 120.5)],
        pivot=(110.8, 115.4), hair=(88.4, 0.75, 95.8, -0.8), neck=(None, 0.5, 129.2), hair_from=(90.4, 93.8), neck_from=(99.8, 125.3),
        lines=[dict(points=[(130.4, 120.4), (129.6, 122.2), (129, 124.6), (127.2, 134.6), (125.2, 144.6)], width=1.5, ink=(84, 62, 62))],
        edges=((66, 30, 28), 1.5, (46, 20, 10), 1.5),
        eye=(134.9, 64.3, 154.5, 84.9), half=((136.7, 76.4), (144.3, 72.5), (152.3, 73.5)), shut=((136.7, 76.4), (144.3, 80.5), (152.1, 77.3)),
        lid=dict(ink=(46, 26, 16), width=2.7, ends=1.2)),
    ("old", "stand"): dict(
        collar=[(90.9, 113.2), (93.1, 112.8), (96.2, 112.8), (99.4, 112.8), (102.5, 113.6), (107.5, 114.8), (112.5, 116.1), (116.2, 116.9), (121.2, 118),
                (126.2, 119.2), (131.2, 120.1), (136.2, 121.1), (141.2, 122), (145.6, 122.9), (149.4, 123.8), (152.5, 124.4), (155.6, 125.1), (158.8, 125.8),
                (161.2, 126.7), (163.1, 127.9)],
        back=[(74.4, 96.5), (84.4, 104.2), (89.4, 108.2), (93, 110.2), (96.4, 111.2), (98.9, 111.8)],
        front=[(155.9, 124), (159.4, 123.9), (164.4, 123.5), (169.4, 122.6), (184.4, 118)],
        pivot=(128.4, 119), hair=(99.6, 1.35, 114.8, -0.6), neck=(None, 0.6, 153.8), hair_from=(102.4, 112.4), neck_from=(118.9, 145.9),
        lines=[dict(points=[(161.4, 121.9), (157.4, 122.3), (153.8, 123.2), (150.8, 125.4), (146.8, 130.4), (141.8, 138)], width=1.4, ink=(70, 58, 48))],
        edges=((74, 66, 72), 2.0, (88, 72, 58), 1.5), trim=[(144.4, 0), (146.4, 2.4), (152.9, 2.4), (154.9, 0)]),
    ("child", "seat"): dict(
        collar=[(180, 108.9), (182.8, 108.7), (184.6, 109.3), (189.6, 111.8), (194.6, 114.6), (200.2, 117.2), (205.2, 119.3), (210.2, 121.4), (215.2, 123.4),
                (219.9, 125.1), (224.6, 127), (229.6, 128.5), (234.6, 129.9), (240, 131.4), (245.2, 132.4), (250.2, 133.8), (254.6, 134.6), (257.1, 134.6),
                (259, 133.9), (261.5, 134), (263.4, 135.2), (264.5, 137.4)],
        back=[(172, 80), (180, 95), (185, 102), (190, 106.5), (195, 110.6), (200, 114.4), (205, 117.5), (210, 120.1), (214, 122), (217, 123.2)],
        front=[(258.5, 131.6), (261, 131.4), (265, 131.5), (272, 131), (290, 128)],
        pivot=(233.8, 129.7), hair=(216.8, 1.5, 221.8, -0.9), neck=(None, 0.6, 256), hair_from=(100, 46, 26), neck_from=(215, 160, 134),
        lines=[dict(points=[(259.4, 129.2), (257.9, 131.4), (256.4, 134.2), (252.4, 142), (248, 151)], width=1.8, ink=(50, 15, 12))],
        edges=((40, 14, 12), 1.8, (44, 18, 12), 1.8)),
    ("middle", "seat"): dict(
        collar=[(144, 113.6), (146.1, 112.5), (148.2, 111.7), (150.2, 111.8), (153.2, 112.4), (156.1, 113.3), (160.2, 115.2), (163.8, 116.7), (167.3, 117.8),
                (170, 119.2), (174.9, 121.2), (180, 123.3), (184.9, 125.7), (190, 128.1), (194.9, 130.5), (200, 133), (203.2, 134.9), (206.1, 136.2),
                (210, 138.1), (213.8, 140.8), (217.9, 144)],
        back=[(125, 96), (135, 102.5), (141, 106), (145, 108.8), (148, 110.3), (150.2, 110.9)],
        front=[(206.6, 132.9), (209, 133.4), (214, 133.6), (225, 132.5), (240, 128)],
        pivot=(180.5, 123.5), hair=(151.6, 1.2, 168.2, -1.0), neck=(None, 0.5, 204.2), hair_from=(154.0, 166.0), neck_from=(172.5, 200),
        lines=[dict(points=[(206.8, 130.2), (205.4, 131.8), (204.2, 134.2), (202, 143), (199.6, 152)], width=1.5, ink=(60, 42, 42))],
        edges=((60, 30, 24), 1.5, (46, 22, 12), 1.5),
        eye=(209.6, 69.0, 230.2, 90.6), half=((211.7, 81.5), (219.3, 77.4), (227.3, 78.2)), shut=((211.7, 81.5), (219.3, 85.6), (227.1, 82.4)),
        lid=dict(ink=(46, 26, 16), width=2.7, ends=1.2)),
    ("old", "seat"): dict(
        collar=[(85.6, 163.9), (87.5, 162.6), (90, 161.4), (92.5, 160.9), (95, 160.9), (98.1, 162), (102.5, 163.2), (107.5, 164.8), (112.5, 166.4),
                (117.5, 168.1), (122.5, 169.6), (127.5, 171.4), (132.5, 173.6), (137.5, 175), (142.5, 176.5), (146.9, 178.2), (151.9, 179.8), (155, 180.8),
                (158.1, 181.5), (160.6, 182.6), (163.1, 183.6), (165.6, 185.1), (167.5, 187.6)],
        back=[(66, 141), (76, 150), (82, 154.2), (86, 157), (90, 158.9), (93, 159.7), (94.6, 160)],
        front=[(157.4, 180.6), (160, 180.8), (165, 181), (171, 180), (186, 175)],
        pivot=(127.3, 171.2), hair=(95.4, 1.3, 113.8, -0.8), neck=(None, 0.6, 155.4), hair_from=(98.5, 111.5), neck_from=(119, 148),
        lines=[dict(points=[(163, 178.8), (159, 178.7), (155.6, 179.5), (152.6, 181.6), (148.4, 186.6), (143.4, 194)], width=1.4, ink=(70, 58, 48))],
        edges=((74, 66, 72), 2.0, (72, 58, 44), 1.6), trim=[(146, 0), (148, 2.4), (154.6, 2.4), (156.6, 0)]),
}
#: Asleep he sits as he does awake, his lids down (`Posture.own`).
PLACES |= {(age, "sleep"): PLACES[age, "seat"] for age in WALKS}

#: So far above the middle of the collar's ink line the body begins (px).
ABOVE = 1.3
#: So far before his place the pictures of the child's run lie (px): there his head goes on from the walk's and back into it, and the shoe that
#: is planted as the run ends stays where it is.
RUN_AHEAD = 20


class Posture:
    """An age in a posture: its pictures, and the same with the head turned and the lids down."""

    def __init__(self, age: str, name: str):
        self.age, self.name, self.at = age, name, PLACES.get((age, name), {})
        clip = table().clips[f"{age}.{name}"]
        self.files = [drawn(p) for p in clip.pictures]
        build = ground(clip.pictures[0].pack)
        self.origin = tuple(float(v) + ROOM for v in build["originPx"]) if name != "run" else posture(age, "walk").origin
        self.px_per_unit, self.source = build["pxPerUnit"], clip.pictures[0].pack
        #: Where he rests he has lids of his own, in the clip that blinks there (not the grown-up: his have a doubled line and specks).
        blink = {"stand": "blink", "seat": "seatBlink"}.get(name) if "eye" not in self.at else None
        taken = table().clips[f"{age}.{blink}"].pictures[1:3] if blink else ()
        self.lids = dict(zip(("half", "shut"), (life.frame_file(BAKE / p.pack, p.frame) for p in taken)))
        #: The road that runs back in each picture, in px of the drawn pictures.
        self.road = [round(units * self.px_per_unit, 2) for units in clip.road]

    def __len__(self) -> int:
        return len(self.files)

    @lru_cache(maxsize=None)
    def own(self, k: int) -> np.ndarray:
        """The drawn picture k (bytes). Asleep it is the seated one with the lids down: for the child and the older man that is the very picture of
        life.json's sleep; the grown-up's there has a speck of the lash and half a lid, and the film lets him sleep with the lid of his blink."""
        if self.name == "sleep":
            return posture(self.age, "seat").picture(0, 0.0, "shut")
        if self.name == "run":
            # At the joins with the walk his arms, his coat and his scarf's tail are between the two.
            k %= len(self)
            return run_arms.between(k, self.running(k), self.bare_coat()) if k in run_arms.POSES else self.running(k)
        return read(self.files[k % len(self)])

    @lru_cache(maxsize=None)
    def running(self, k: int) -> np.ndarray:
        """Picture k of his run in the walk's colours, laid where the walk's pictures lie."""
        drawn, (x, y) = read(self.files[k]), (float(v) + ROOM for v in ground(self.source)["originPx"])
        drawn = run_colours.in_the_walks_colours(drawn, k, (x, y))
        out = np.zeros_like(posture(self.age, "walk").own(0))
        rows, columns = np.where(drawn[..., 3] > 0)
        box = np.s_[rows.min():rows.max() + 1, columns.min():columns.max() + 1]
        down, along = round(self.origin[1] - y), round(self.origin[0] - x) + RUN_AHEAD
        out[box[0].start + down:box[0].stop + down, box[1].start + along:box[1].stop + along] = drawn[box]
        return out

    @lru_cache(maxsize=None)
    def bare_coat(self) -> np.ndarray:
        """The coat of his run without an arm."""
        return run_arms.bare_coat([self.running(k) for k in range(len(self))])

    @lru_cache(maxsize=None)
    def moved(self, k: int, part: str) -> np.ndarray:
        """How far the collar (`box`) or the face has gone from the first picture to picture k."""
        if k == 0:
            return np.zeros(2)
        box = [int(v) + ROOM for v in self.at[part]]
        return np.array(register(premultiplied(self.own(0)), premultiplied(self.own(k)), box))

    @lru_cache(maxsize=None)
    def parts(self, k: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        """Picture k in two: the body, the head with what the collar hides of it, and for every column the row where the body begins."""
        picture, at_ = premultiplied(self.own(k)), self.at
        collar, face = self.moved(k, "box") + ROOM, self.moved(k, "face") + ROOM
        given = np.array(at_["collar"]) + collar
        xs, ys = follow(picture, given)
        given = np.interp(xs, given[:, 0], given[:, 1])
        if at_["hair"]:
            # Under dark hair the line cannot be told from the hair: there it is the one given for the first picture.
            sure = np.clip((xs - at_["hair"][2] - collar[0]) / 4, 0, 1)
            ys = sure * ys + (1 - sure) * given
        between = (collar + face) / 2
        back, front = np.array(at_["back"]) + between, np.array(at_["front"]) + between
        columns = np.arange(picture.shape[1])
        seam = (xs > back[-1, 0] + 0.5) & (xs < front[0, 0] - 0.5)
        line = np.concatenate([back, np.stack([xs[seam], ys[seam] - ABOVE], axis=1), front])
        edge = np.interp(columns, line[:, 0], line[:, 1])
        rows = np.arange(picture.shape[0])[:, None]
        # Where the background is between them nothing of the head's own soft edge may stay behind: the body begins close above its line.
        begins = np.maximum(edge, np.interp(columns, xs, np.minimum(ys, given)) - 2.2)
        body = picture * np.clip(rows - begins[None] + 0.5, 0, 1).astype(np.float32)[..., None]
        return body, self.behind_collar(picture, k, edge), edge

    def behind_collar(self, picture: np.ndarray, k: int, edge: np.ndarray) -> np.ndarray:
        """The head of the picture, its hair, its nape and its neck drawn on behind the collar."""
        at_, move = self.at, self.moved(k, "face") + ROOM
        columns = np.arange(picture.shape[1], dtype=np.float32)
        gx, gy = np.meshgrid(columns, np.arange(picture.shape[0], dtype=np.float32))
        nape, drift, throat = at_["neck"]
        left = at_["hair"][0] if at_["hair"] else nape
        # The head's own pixels end a pixel higher where it goes on: the last row there has the collar's ink in it.
        last = edge - ((columns >= left + move[0]) & (columns <= throat + move[0]))
        if "trim" in at_:
            trim = np.array(at_["trim"]) + [move[0], 0]
            last = last - np.interp(columns, trim[:, 0], trim[:, 1])
        head = picture * np.clip(last[None] - gy + 0.5, 0, 1).astype(np.float32)[..., None]

        def level(x):
            return float(np.interp(x, columns, edge))

        def filled(x0, x1, colours, mask_left, mask_right):
            """The skin or the hair between two lines (functions of the row), in the colours `colours` has above the seam."""
            lower, upper = mask_left(gy), mask_right(gy)
            inside = np.clip(gx - lower + 0.5, 0, 1) * np.clip(upper - gx + 0.5, 0, 1) * np.clip(gy - edge[None] + 7, 0, 1) * np.clip(edge[None] + 30 - gy, 0, 1)
            if len(colours) == 3:
                colour = np.broadcast_to(np.concatenate([np.array(colours, np.float32) / 255, [1]]).astype(np.float32), picture.shape)
            else:
                share = np.clip((gx - lower) / np.maximum(upper - lower, 1), 0, 1)
                source = (colours[0] + move[0] + share * (colours[1] - colours[0])).astype(np.float32)
                top = np.interp(source, columns, edge).astype(np.float32)
                colour = tidy(sum(at(picture, source, top - up) for up in (1.6, 2.4, 3.2)) / 3)
            return colour * inside[..., None].astype(np.float32)

        strokes = [(np.array(line["points"]) + move, line["width"], line["ink"]) for line in at_["lines"]]
        path = strokes[0][0]
        down = path[int(np.argmin(np.abs(path[:, 0] - throat - move[0]))):] if len(path) > 2 else path

        def front(row):
            return np.interp(row, down[:, 1], down[:, 0])
        hidden = np.zeros_like(picture)
        if at_["hair"]:
            x0, d0, x1, d1 = at_["hair"]
            x0, x1 = x0 + move[0], x1 + move[0]
            y0, y1 = level(x0), level(x1)
            tip = np.linalg.solve([[1, -d0], [1, -d1]], [x0 - d0 * y0, x1 - d1 * y1])
            hidden = filled(x1, throat, at_["neck_from"], lambda row: np.maximum(x1 + d1 * (row - y1), tip[0] + drift * (row - tip[1])), front)
            hair = filled(x0, x1, at_["hair_from"], lambda row: x0 + d0 * (row - y0), lambda row: x1 + d1 * (row - y1))
            hidden = over(hair, hidden)
            ink0, width0, ink1, width1 = at_["edges"]
            strokes += [(np.array([(x1 + 1.5 * -d1, y1 - 1.5), (x1, y1), (tip[0], tip[1])]), width1, ink1),
                        (np.array([(x0 - 1.0 * d0, y0 - 1.0), (x0, y0), (tip[0], tip[1]), (tip[0] + 12 * drift, tip[1] + 12)]), width0, ink0)]
        else:
            x0 = nape + move[0]
            hidden = filled(x0, throat, at_["neck_from"], lambda row: x0 + drift * (row - level(x0)), front)
        for points, width, ink in strokes[len(at_["lines"]):]:
            hidden = inked(hidden, stroke(gx.shape, points, width), ink)
        # Only from the nape on: farther back the seam runs up between the head and the collar, and nothing belongs there.
        behind = np.clip(gy - last[None] + 2, 0, 1) * np.clip(gx - left - move[0] + 3.5, 0, 1)
        whole = over(head, hidden * behind.astype(np.float32)[..., None])
        for points, width, ink in strokes[:len(at_["lines"])]:
            whole = inked(whole, stroke(gx.shape, points, width), ink)
        return whole

    @lru_cache(maxsize=None)
    def picture(self, k: int, up: float = 0.0, lid: str = "open", shift: tuple[float, float] = (0.0, 0.0)) -> np.ndarray:
        """Picture k (bytes) with the head turned by `up` degrees and moved by `shift`, the lids "open", "half" or "shut"."""
        k %= len(self)
        own = self.own(k)
        if not up and not any(shift) and lid == "open":
            return own
        if not up and not any(shift):
            return self.lidded(k, lid, own)
        body, head = self.parts(k)[0], self.head(k, lid)
        pivot = np.array(self.at["pivot"]) + self.moved(k, "box") + ROOM
        out = straight(over(body, one_piece(turned(head, up, tuple(pivot), shift))))
        same = np.abs(out.astype(int) - own).max(axis=2) <= 1
        out[same] = own[same]
        return out

    def head(self, k: int, lid: str = "open") -> np.ndarray:
        """The head of picture k (premultiplied), with what the collar hides of it, and its lids."""
        head = self.parts(k)[1]
        return head if lid == "open" else premultiplied(self.lidded(k, lid, straight(head)))

    def lidded(self, k: int, lid: str, picture: np.ndarray) -> np.ndarray:
        """The picture (bytes) with the eye half shut or shut: the skin round it grows over it, and a stroke of ink is the lid."""
        if self.lids:
            own, shown, out = self.own(k), read(self.lids[lid]), picture.copy()
            other = (shown != own).any(axis=2)
            out[other] = shown[other]
            return out
        at_, move = self.at, self.moved(k, "face") + ROOM
        line = curve(np.array(at_[lid]) + move)
        eye = np.array(at_["eye"]) + np.tile(move, 2)
        colour, alpha = picture[..., :3].astype(np.float64), picture[..., 3:]
        height, width = alpha.shape[:2]
        gx, gy = np.meshgrid(np.arange(width), np.arange(height))
        cx, cy, rx, ry = (eye[0] + eye[2]) / 2, (eye[1] + eye[3]) / 2, (eye[2] - eye[0]) / 2, (eye[3] - eye[1]) / 2
        far = np.sqrt(((gx - cx) / rx) ** 2 + ((gy - cy) / ry) ** 2)
        if "lens" in at_:
            grown = np.broadcast_to(np.array(at_["lens"], np.float64), colour.shape)
            inside = np.clip((1 - far) * min(rx, ry) + 0.5, 0, 1)
        else:
            grown, inside = grown_over(colour, far <= 1), (far <= 1).astype(np.float64)
        if lid == "half":
            lower = np.interp(gx[0], line[:, 0], line[:, 1])
            inside = inside * np.clip(lower[None] - gy + 0.5, 0, 1)
        colour = colour * (1 - inside[..., None]) + grown * inside[..., None]
        ink = stroke((height, width), line, at_["lid"]["width"], at_["lid"]["ends"])[..., None]
        colour = colour * (1 - ink) + np.array(at_["lid"]["ink"]) * ink
        return np.concatenate([np.clip(np.rint(colour), 0, 255).astype(np.uint8), alpha], axis=2)


@lru_cache(maxsize=None)
def table() -> life.Life:
    return life.read()


def drawn(picture: life.Picture) -> Path:
    """The picture's file; where mends.py has mended it, the one in the folder <pack>-mended."""
    return life.frame_file(BAKE / f"{picture.pack}-mended", picture.frame) or life.frame_file(BAKE / picture.pack, picture.frame)


def ground(pack: str) -> dict:
    """The pack's build.json, its parent's or, for the child's first loops, its entry in drawn-frames/loops.json."""
    folder = BAKE / pack
    for place in (folder, folder.parent):
        if (place / "build.json").is_file():
            return json.loads((place / "build.json").read_text(encoding="utf-8"))
    return json.loads((folder.parent / "loops.json").read_text(encoding="utf-8"))["loops"][folder.name]


class Made:
    """Pictures that are made for an act out of drawings of his (hands.py, jog.py), and shown as they are."""

    def __init__(self, age: str, name: str):
        self.age, self.name = age, name
        self.packs, self.count, self.make, room = MADE[age, name]
        self.source = self.packs[0]
        build = ground(self.source)
        self.origin, self.px_per_unit = tuple(float(v) + ROOM + more for v, more in zip(build["originPx"], room)), build["pxPerUnit"]

    def __len__(self) -> int:
        return self.count

    @lru_cache(maxsize=None)
    def own(self, k: int) -> np.ndarray:
        """Picture k (bytes)."""
        return self.make(k, lambda i: read(life.frame_file(BAKE / self.source, i)), self.origin[1])

    def picture(self, k: int, up: float = 0.0, lid: str = "open") -> np.ndarray:
        """Picture k (bytes); nothing in it is turned."""
        assert not up and lid == "open"
        return self.own(k)


def looking_ahead(k: int, drawn, ground: float) -> np.ndarray:
    """Picture k of the child bent with a hand on his knee and the head he stands with; in the last one it has its lids shut."""
    stand = posture("child", "stand")
    joint = tuple(np.add(stand.at["pivot"], ROOM).tolist())
    return hands.looking_ahead(k, drawn, ground, stand.head(0, "shut" if k == len(hands.LOOKING) - 1 else "open"), joint)


@lru_cache(maxsize=None)
def without_the_arm() -> np.ndarray:
    """The grown-up where he stands, his coat without the near arm (premultiplied)."""
    stand = posture("middle", "stand")
    (x, y), shape = np.subtract(ground(hands.STRETCHES)["originPx"], np.subtract(stand.origin, ROOM)).astype(int).tolist(), stand.own(0).shape
    return hands.without_the_arm(stand.own(0), *(cut(read(life.frame_file(BAKE / hands.STRETCHES, i)), (x, y, x + shape[1], y + shape[0])) for i in (3, 4)))


def at_the_waist(k: int, drawn, ground: float) -> np.ndarray:
    """Picture k of the grown-up's hand on its way to his waist; in the last one his lids are shut."""
    stand = posture("middle", "stand")
    (x, y), (height, width) = hands.RUN_ON_HIM, stand.own(0).shape[:2]
    run = cut(read(life.frame_file(BAKE / hands.RUNS, 0)), (-x, -y, width - x, height - y))
    picture = hands.at_the_waist(k, stand.own(0), without_the_arm(), run)
    return stand.lidded(0, "shut", picture) if k == len(hands.WAIST) - 1 else picture


def leaning_on_his_cane(k: int, _drawn, _ground) -> np.ndarray:
    """Picture k of the older man leaning on his cane, laid where he stands."""
    stand = posture("old", "stand")
    (x, y), (height, width) = np.subtract(ground(on_his_cane.SITS)["originPx"], np.subtract(stand.origin, ROOM)).astype(int).tolist(), stand.own(0).shape[:2]
    return on_his_cane.leaning(k, lambda i: cut(read(drawn(life.Picture(on_his_cane.SITS, i))), (x, y, x + width, y + height)),
                               lambda lids: stand.picture(0, 0.0, lids), stand.origin)


def breathing_deep(k: int, _drawn, _ground) -> np.ndarray:
    """Picture k of the older man as he takes a deep breath."""
    stand = posture("old", "stand")
    neck = tuple((np.array(stand.at["pivot"]) + ROOM - stand.origin).tolist())
    return on_his_cane.breathing(k, lambda chin, lids: stand.picture(0, chin, lids), neck, stand.origin)


def with_a_breath(make, count: int, age: str, name: str):
    """What `make` makes, and behind its `count` pictures, the last of which is the blink, two more: he as he holds still, his mouth open a little, and open."""
    def picture(k, drawn, ground):
        return make(k, drawn, ground) if k < count else mouths.opened(make(count - 2, drawn, ground), age, k - count, posture(age, name).origin)
    return picture


#: So much room the pictures of the grown-up's run have beyond that of the walk's: on either side, above, below (px).
RUNS_ROOM = (110, 60, 20)


@lru_cache(maxsize=None)
def jogging() -> jog.Jog:
    """What makes the grown-up's pictures of a run, laid where the walk's lie."""
    walk, (side, above, below) = posture("middle", "walk"), RUNS_ROOM
    height, width = walk.own(0).shape[:2]
    return jog.Jog(lambda i: read(life.frame_file(BAKE / hands.RUNS, i)), np.add(ground(hands.RUNS)["originPx"], ROOM).tolist(),
                   posture("middle", "stand").own(0), (height + above + below, width + 2 * side), (walk.origin[0] + side, walk.origin[1] + above))


#: What is made: the packs the drawings are in, the first one that by whose ground the pictures lie; how many pictures; what makes picture k; and the
#: room on its left and above beyond that of `read`.
MADE = {("child", "kneesRest"): ((hands.CHILD_BENDS,), len(hands.BENDING), hands.on_the_knees, (0, 0)),
        ("child", "kneesRestUp"): ((hands.CHILD_BENDS,), len(hands.LOOKING) + 2,
                                   with_a_breath(looking_ahead, len(hands.LOOKING), "child", "kneesRestUp"), (0, 0)),
        ("middle", "kneesRest"): ((hands.MIDDLE_BENDS,), len(hands.MIDDLE) + 2,
                                  with_a_breath(hands.grown_up_bends, len(hands.MIDDLE), "middle", "kneesRest"), (0, 0)),
        ("middle", "waist"): ((hands.MIDDLE_STANDS, hands.STRETCHES, hands.RUNS), len(hands.WAIST), at_the_waist, (0, 0)),
        ("old", "caneRest"): ((on_his_cane.STANDS, on_his_cane.SITS), len(on_his_cane.LEANING), leaning_on_his_cane, (0, 0)),
        ("old", "deepBreath"): ((on_his_cane.STANDS,), len(on_his_cane.BREATHS), breathing_deep, (0, 0)),
        ("middle", "jog"): ((WALKS["middle"], hands.RUNS, hands.MIDDLE_STANDS), jog.COUNT, lambda k, drawn, ground: jogging().picture(k), RUNS_ROOM[:2])}


@lru_cache(maxsize=None)
def posture(age: str, name: str) -> Posture | Made:
    return Made(age, name) if (age, name) in MADE else Posture(age, name)


# MARK: - The acts

class Act(NamedTuple):
    """One act: where he is (`on`), and for its pictures 0 to N how far the head is turned (degrees, up above nought) and how the lids are
    ("." open, "-" half shut, "=" shut; "" open all the time). `start`, `end`: the postures it leads from and to, where they are not `on`.
    An act of one picture is a rest. `steps`: for each picture the posture and its picture, where they are not those of `on` one after the other;
    then `ground` is how far the ground goes back after each (whole px of the widget)."""

    age: str
    name: str
    on: str
    up: tuple[float, ...]
    lids: str
    what: str
    start: str = ""
    end: str = ""
    steps: tuple[tuple[str, int], ...] = ()
    ground: tuple[int, ...] = ()

    @property
    def begins(self) -> str:
        return self.start or self.on

    @property
    def ends(self) -> str:
        return self.end or self.on

    @property
    def pack(self) -> str:
        return f"{self.age}-" + re.sub(r"[A-Z]", lambda letter: "-" + letter.group().lower(), self.name)

    @property
    def frames(self) -> int:
        return len(self.up) - 1

    def shows(self, k: int) -> tuple[str, int]:
        """The posture and the picture of it that the act's picture k is."""
        name, i = self.steps[k] if self.steps else (self.on, k)
        return name, i % len(posture(self.age, name))

    def lid(self, k: int) -> str:
        return {".": "open", "-": "half", "=": "shut"}[self.lids[k] if self.lids else "."]


def held(rise, until: int, fall, frames: int, start: int = 1) -> tuple[float, ...]:
    """Still till picture `start` - 1, then the turns of `rise`, the last of them held till picture `until`, then those of `fall`, then still."""
    up = [0.0] * start + [float(v) for v in rise]
    up += [up[-1]] * (until + 1 - len(up)) + [float(v) for v in fall]
    return tuple(up + [0.0] * (frames + 1 - len(up)))


def there_and_back(turns, hold: int, frames: int) -> tuple[float, ...]:
    """Through the `turns` from picture 1 on, the last of them shown `hold` times, back through the same turns, then still."""
    return held(turns, len(turns) + hold - 1, turns[-2::-1], frames)


def blinks(frames: int, *at_: int, shut: int = 1) -> str:
    """The lids of an act whose eyes are shut at the pictures `at_` (for `shut` pictures), half shut before and after."""
    lids = ["."] * (frames + 1)
    for k in at_:
        lids[k - 1:k + shut + 1] = ["-"] + ["="] * shut + ["-"]
    return "".join(lids)


def in_the_walk() -> list[Act]:
    """In the walk, whole rounds of it. He looks up as after a bird, looks down at the road, nods as to a tune, blinks."""
    up, down = "walks on and looks up, as after a bird", "walks on and looks down at the road"
    # One soft nod a round: down with a step, where his foot meets the ground and the scarf is lowest, and slowly up again.
    child, middle = (0, -2, -4.6, -6, -6, -5.2, -4, -2.7, -1.5, 0), (0, -1.6, -3.8, -5.6, -6, -5.5, -4.4, -3, -1.5, 0)
    old = (0, -1.6, -3.4, -4.6, -5, -5, -4.2, -2.8, -1.5, 0, 0, 0, 0, 0, 0)
    return [
        Act("child", "lookUpWalk", "walk", held((2.5, 7, 10.8, 12.8, 13.6, 14), 12, (12.4, 8.8, 4.8, 1.8), 20), "", up),
        Act("middle", "lookUpWalk", "walk", held((2, 5.8, 9, 11, 11.8, 12), 12, (10.8, 7.8, 4.4, 1.7), 20), "", up),
        Act("old", "lookUpWalk", "walk", held((1.6, 4.4, 7.4, 9.8, 11.4, 12), 20, (11, 8.8, 6, 3.4, 1.5), 30), blinks(30, 14), up),
        Act("child", "lookDownWalk", "walk", held((-2.2, -6, -9.4, -11.4, -12), 12, (-10.6, -7.2, -3.8, -1.5), 20), "", down),
        Act("middle", "lookDownWalk", "walk", held((-1.8, -5, -7.8, -9.4, -10), 12, (-8.8, -6, -3.3, -1.5), 20), "", down),
        Act("old", "lookDownWalk", "walk", held((-1.6, -3.8, -5.8, -7.2, -8), 20, (-7.2, -5.4, -3.4, -1.6), 30), blinks(30, 13), down),
        Act("child", "nodWalk", "walk", child * 2 + (0,), "", "walks on and nods softly, as to a tune"),
        Act("middle", "nodWalk", "walk", middle * 2 + (0,), "", "walks on and nods softly, as to a tune"),
        Act("old", "nodWalk", "walk", old * 2 + (0,), "", "walks on and nods slowly to himself"),
    ] + [
        # A blink is half shut, shut, half shut: at one step, and for a change at the one opposite.
        Act(age, name, "walk", (0.0,) * (frames + 1), blinks(frames, k), "walks on and blinks")
        for age, frames, first, other in (("child", 10, 3, 8), ("middle", 10, 3, 8), ("old", 15, 4, 11))
        for name, k in (("blinkWalk", first), ("blinkWalkOther", other))
    ]


#: The turns of the rests, up and down, the same in all their acts: what two acts show is one picture. He stands or sits quite still meanwhile.
UP = {"child": (2.5, 7, 10.8, 13, 14), "middle": (2, 5.8, 9, 11.2, 12), "old": (1.6, 4.4, 7.4, 9.8, 11.4, 12)}
DOWN = {"child": (-2.2, -6, -9.4, -11.4, -12), "middle": (-1.8, -5, -7.8, -9.4, -10), "old": (-1.6, -3.8, -5.8, -7.2, -8)}


def at_rest() -> list[Act]:
    """Where he stands and where he sits: he looks up for a while, looks down for a while, nods. And his head sinks a little in his sleep."""
    acts = []
    for age in WALKS:
        # A nod: down in three pictures, his eyes shut where he is lowest, up again; then a smaller one. The older man takes longer over it.
        a, b, c = DOWN[age][:3]
        nod, lids = (0, a, b, c, c, b, a, 0, 0, a, b, b, a, 0, 0, 0, 0, 0, 0), "..-==-............."
        if age == "old":
            nod, lids = (0, a, b, c, c, c, b, a, 0, 0, 0, a, b, b, b, a, 0, 0, 0, 0, 0), "..-===-.............."
        for on, seated, longer in (("stand", "", 0), ("seat", "seat", 6)):
            def name(act):
                return seated + act[0].upper() + act[1:] if seated else act
            frames = (24 if age == "old" else 22) + longer
            where = " where he sits" if seated else ""
            acts += [
                Act(age, name("lookUp"), on, there_and_back(UP[age], 10 + longer, frames), blinks(frames, 9 + longer // 2), f"looks up for a while{where}"),
                Act(age, name("lookDown"), on, there_and_back(DOWN[age], 10 + longer, frames), blinks(frames, 9 + longer // 2), f"looks down for a while{where}"),
                Act(age, name("nod"), on, nod, lids, f"nods twice, the second time less{where}")]
    # The grown-up's own blinks at rest (life.json's blink and seatBlink) have a doubled line and specks: these are for their place.
    acts += [Act("middle", "blinkStand", "stand", (0.0,) * 5, blinks(4, 2), "blinks"),
             Act("middle", "blinkSeat", "seat", (0.0,) * 5, blinks(4, 2), "blinks where he sits")]
    # Breathing out his head sinks, 3 degrees in a second and a half; breathing in it comes up again. Each picture is so near the next that two
    # tenths of a second for each of them are smooth.
    breath = (0, 0, 0, 0, -0.6, -0.6, -1.2, -1.2, -1.2, -1.8, -1.8, -2.4, -2.4, -3, -3, -3, -3, -3, -3, -3, -3, -2.4, -2.4, -1.8, -1.8, -1.2, -1.2,
              -0.6, -0.6, -0.6, 0, 0, 0, 0, 0, 0, 0)
    acts += [Act(age, "sleepBreath", "sleep", breath, "", "sleeps: his head sinks a little and comes up again") for age in WALKS]
    # Into his sleep and out of it with the three pictures of his blink: his lids grow heavy, he lifts them once more, they fall shut; he opens
    # his eyes slowly and blinks once. life.json's doze and wake do it in two tenths of a second, the grown-up's with his flawed lids.
    acts += [Act(age, "fallAsleep", "seat", (0.0,) * 16, ".----....------=", "his lids grow heavy and fall shut", end="sleep") for age in WALKS]
    acts += [Act(age, "wakeUp", "seat", (0.0,) * 13, "=---...-=-...", "opens his eyes slowly and blinks", start="sleep") for age in WALKS]
    return acts + [Act("middle", "sleepStill", "sleep", (0.0,), "", "sits asleep, his eyes closed")]


#: The child runs seven steps: from the walk's picture 6, where his near leg swings forward, he leaps into the run's picture 1, and from the
#: run's picture 16 he goes on with the walk's first, the same shoe planted in both. (The run's pictures 17 to 0 are left out: there he takes the
#: same step twice.) The ground goes 24 px a tenth in the walk, 45 in the run, 33 between: three rounds of time, five rounds of the walk's road.
DASH = Act("child", "dashWalk", "walk", (0.0,) * 31, "", "runs a few steps, and walks on",
           steps=tuple([("walk", k) for k in range(7)] + [("run", k) for k in (*range(1, 15), *range(8, 17))] + [("walk", 0)]),
           ground=(24,) * 6 + (33,) + (45,) * 22 + (33,))
#: How far beside his place each picture of the run is laid in the film (px of the widget), so that the planted shoe goes with the ground to
#: about a pixel and his head stays where it is on the screen.
RUN_BESIDE = {1: -2, 2: -2, 3: -5, 4: -2, 5: -1, 6: -4, 7: -4, 8: -2, 9: -5, 10: -5, 11: -1, 12: -2, 13: -4, 14: -2, 15: -1, 16: -4}
#: The grown-up's: seven steps too, out of the walk's picture 6 and back into its first, three rounds of time and five of his walk's road. In the middle
#: is one whole round of his run at an even 40 px a tenth, which may be shown as often as one likes. Its pictures lie where they belong as they are.
JOG = Act("middle", "jogWalk", "walk", (0.0,) * 31, "", "runs a few steps, and walks on",
          steps=tuple([("walk", k) for k in range(7)] + [("jog", k) for k in (10, 11, 12, *range(10), *range(7), 13, 14, 15)] + [("walk", 0)]),
          ground=(21, 22, 21, 22, 21, 21, 30) + (40,) * 22 + (32,))


#: A breath at the mouth: a little open, open, a little open; five tenths of a second, and then as long shut.
BREATH = (2, 3, 3, 3, 2)


def rested(age: str, name: str, last: int, hold: int, what: str, blink: int = 0, breaths: tuple[int, ...] = ()) -> Act:
    """From where he stands through the pictures made under `name` to picture `last`, which is shown for `hold` tenths of a second, and back through
    them. `blink`: so many tenths into the hold his eyes are shut for two tenths, as in the picture after `last`; `breaths`: so many tenths into it his
    mouth opens, as in the two after that."""
    there, held_ = [(name, k) for k in range(last)], [(name, last)] * hold
    if blink:
        held_[blink:blink + 2] = [(name, last + 1)] * 2
    for breath in breaths:
        held_[breath:breath + len(BREATH)] = [(name, last + more) for more in BREATH]
    steps = [("stand", 0), *there, *held_, *there[::-1], ("stand", 0)]
    return Act(age, name, "stand", (0.0,) * len(steps), "", what, steps=tuple(steps))


#: The grown-up's hand at his waist, by the pictures of `hands.WAIST`: up in seven tenths of a second, there for nine, and down in six. When it has come to rest his
#: eyes are shut for three. It is a moment and no more: nothing else of him moves, and two seconds of that look like a picture that is stuck.
AT_THE_WAIST = (*range(6), 6, 6, 7, 7, 7, 6, 6, 6, 6, 5, 4, 3, 2, 1)
#: The last pictures before the hold are close to it: he settles, and sets off as softly. The grown-up's hand lies on his knee in picture 22 of his
#: sitting-down; lower it would read as squatting. One breath and a blink, a second and three quarters in all: with two breaths one reader saw "over two seconds in
#: which only the face changes".
OTHERS = [DASH, JOG, rested("child", "kneesRest", 7, 22, "stands bent, a hand on his knee, and gets his breath back"),
          rested("child", "kneesRestUp", 8, 15, "stands bent, a hand on his knee, gets his breath back and looks ahead", blink=9, breaths=(1,)),
          rested("middle", "kneesRest", 9, 17, "stands bent, a hand on his knee, and gets his breath back", blink=10, breaths=(1,)),
          Act("middle", "waist", "stand", (0.0,) * (len(AT_THE_WAIST) + 2), "", "puts a hand to his waist for a moment, phew, and lets it fall",
              steps=(("stand", 0), *(("waist", k) for k in AT_THE_WAIST), ("stand", 0))),
          Act("old", "caneRest", "stand", (0.0,) * (len(on_his_cane.SHOWN) + 2), "", "leans on his cane and gets his breath back",
              steps=(("stand", 0), *(("caneRest", k) for k in on_his_cane.SHOWN), ("stand", 0))),
          Act("old", "deepBreath", "stand", (0.0,) * (len(on_his_cane.BREATHED) + 2), "", "stops, takes a deep breath, and leans on his cane as he lets it go",
              steps=(("stand", 0), *(("deepBreath", k) for k in on_his_cane.BREATHED), ("stand", 0)))]
ACTS = in_the_walk() + OTHERS + at_rest()


class Ready(NamedTuple):
    """A clip whose pack another tool makes; here its row in acts.json is written. It stands in for life.json's clip of the same name."""
    age: str
    name: str
    pack: str
    what: str


#: The older man's answers to a finger (old_answers.py: it needs OpenCV, and the clip). The wave in the walk is there from three of its pictures on.
ANSWERS = [*(Ready("old", name, f"old-wave-walk-{first}", "walks on, turns his head to us, waves and laughs for joy")
             for name, first in (("waveWalk", 0), ("waveWalkFrom5", 5), ("waveWalkFrom10", 10))),
           Ready("old", "waveStand", "old-wave-stand-living", "stands, turns his head to us, waves and laughs for joy"),
           Ready("old", "seatWave", "old-seat-wave-living", "sits, turns his head to us, waves and laughs for joy")]
#: Mended by hand (mends.py).
MENDED = [Ready("old", "backStretch", "old-back-stretch-mended", "a hand on his back, straightens up"),
          Ready("child", "nodOff", "child-nod-off-mended", "nods off, and starts awake"),
          Ready("old", "nodOff", "old-nod-off-mended", "nods off, and starts awake")]


class Taken(NamedTuple):
    """A clip of pictures there are, in an order of its own: `take` is which one each tenth of a second shows. It stands in for life.json's clip of the same name, if
    there is one. A number that `pack` does not have is a picture in the folder <pack>-mended (mends.py)."""
    age: str
    name: str
    pack: str
    take: tuple[int, ...]
    what: str
    begins: str = "stand"
    ends: str = "stand"


def smiling_on(last: int, tenths: int) -> tuple[int, ...]:
    """The pictures of an act but its `last`, the rest; then him smiling on for so many tenths of a second, the two of a blink in which the smile goes, and the rest."""
    return (*range(last), *[last + 1] * tenths, last + 2, last + 3, last)


#: The child's answers that are a joy: his smile stays on his face a while. Before, it was gone within a tenth of a second.
TAKEN = [Taken("child", "trick", "child-trick", smiling_on(33, 5), "jumps for joy, both arms up, twice, and smiles on"),
         Taken("child", "waveStand", "child-wave-stand", smiling_on(30, 5), "waves, standing, and smiles on"),
         Taken("child", "standLaugh", "child-stand-laugh", smiling_on(19, 5), "laughs, looks on along the road and smiles", "faceStand"),
         Taken("child", "seatWave", "child-seat-wave", smiling_on(30, 10), "waves, seated, and smiles on", "seat", "seat"),
         Taken("child", "lookSeatLaugh", "child-look-seat-laugh", smiling_on(21, 10), "laughs, looks on along the road and smiles", "faceSeat", "seat")]


# MARK: - The packs

#: The letters of the postures in a build.json.
LETTERS = {posture: letter for letter, posture in life.LETTERS.items()}
#: So far a turned head may go beyond the ink of its posture's own pictures: left, above, right, below (px).
SWING = (16, 12, 18, 0)


def apart(age: str, name: str, on: str) -> tuple[int, int]:
    """How far the pictures of one posture lie from those of the other, place on place (whole px: x, y)."""
    far = np.subtract(posture(age, name).origin, posture(age, on).origin)
    assert np.allclose(far, np.rint(far), atol=0.01), "between two pixels"
    return int(round(far[0])), int(round(far[1]))


@lru_cache(maxsize=None)
def canvas(age: str, on: str, *others: str) -> tuple[int, int, int, int]:
    """The part of the pictures a pack of this posture (or of these, as they lie on the first one's) holds: the same for all its acts, so that a
    picture two of them show is the same file."""
    boxes = np.array([np.subtract(Image.fromarray(posture(age, name).own(k)[..., 3]).getbbox(), apart(age, name, on) * 2)
                      for name in (on, *others) for k in range(len(posture(age, name)))])
    (x0, y0), (x1, y1) = boxes[:, :2].min(axis=0), boxes[:, 2:].max(axis=0)
    return (int(x0) - SWING[0] - MARGIN, int(y0) - SWING[1] - MARGIN, int(x1) + SWING[2] + MARGIN, int(y1) + SWING[3] + MARGIN)


def cut(picture: np.ndarray, box) -> np.ndarray:
    """The part `box` (x0, y0, x1, y1) of the picture, clear where it goes beyond it."""
    x0, y0, x1, y1 = box
    height, width = picture.shape[:2]
    left, top, right, bottom = (max(v, 0) for v in (-x0, -y0, x1 - width, y1 - height))
    return np.pad(picture, ((top, bottom), (left, right), (0, 0)))[y0 + top:y1 + top, x0 + left:x1 + left]


def encoded(picture: np.ndarray, exactly: bool) -> bytes:
    """A picture as WebP: without loss, or nearly so, as most of the packs there are."""
    out = io.BytesIO()
    how = dict(lossless=True, quality=75) if exactly else dict(quality=95, alpha_quality=100)
    Image.fromarray(picture, "RGBA").save(out, "WEBP", method=4, exact=True, **how)
    return out.getvalue()


def pictures_of(act: Act) -> tuple[list[tuple], list[int]]:
    """The pictures the act shows, each once: (posture, its picture, turn, lids); and which of them each tenth of a second shows."""
    shown = [(*act.shows(k), up, act.lid(k)) for k, up in enumerate(act.up)]
    each = list(dict.fromkeys(shown))
    return each, [each.index(key) for key in shown]


def pack_of(act: Act) -> dict[str, bytes]:
    """The files of the act's pack by name."""
    where = posture(act.age, act.on)
    x0, y0, x1, y1 = box = canvas(act.age, act.on, *dict.fromkeys(name for name, _ in act.steps if name != act.on))
    files = {}
    each, take = pictures_of(act)
    for i, (name, *key) in enumerate(each):
        picture = cut(posture(act.age, name).picture(*key), np.add(box, apart(act.age, name, act.on) * 2).tolist())
        left, top, right, bottom = Image.fromarray(picture[..., 3]).getbbox()
        if left <= 0 or top <= 0 or right >= x1 - x0 or bottom >= y1 - y0:
            raise SystemExit(f"{act.pack}: picture {i} does not fit into the canvas of its posture")
        # Where he stands or sits only his head moves. With loss his body would change a little in every picture and seem to simmer.
        files[f"frame-{i:03d}.webp"] = encoded(picture, exactly=name not in ("walk", "run", "jog") or name == "walk" and key[1:] == [0, "open"])
    begins, ends = (LETTERS.get(on, on) for on in (act.begins, act.ends))
    road = [round(units * where.px_per_unit, 2) for units in road_of(act)]
    source = f"{where.source}: his own pictures there, the head turned in its plane behind the collar"
    if act.on == "stand" and act.steps:
        *packs, last = dict.fromkeys((where.source, *posture(act.age, act.steps[1][0]).packs))
        source = f"{last}: the picture he stands in, his trunk turned about the hips and his head behind the collar (on_his_cane.py)" if not packs else \
            f"{', '.join(packs)} and {last}: his own pictures, " + ("those in which he sits down, as far as he leans (on_his_cane.py)" if act.age == "old" else
                                                                      "the arm turned to where the hand lies (hands.py)")
    elif act is JOG:
        source = f"{', '.join(posture(act.age, 'jog').packs)}: his own pictures, those of the run as large as the walk's and in its colours, and three on " \
                 "either side between the two (jog.py)"
    elif act.steps:
        source = f"{where.source} and {posture(act.age, 'run').source}: his own pictures, those of the run in the walk's colours (run_colours.py), at the joins " \
                 "the arms, the coat and the scarf's tail between the two (run_arms.py)"
    build = {"action": act.pack, "age": act.age, "from": begins, "to": ends, "what": act.what,
             "source": source, "made": "tools/widget-film/small_acts.py",
             "frames": act.frames + 1, "fps": FPS, "seconds": act.frames / FPS, "take": take, "headUpDeg": list(act.up), "lids": act.lids,
             "footTravelPxPerFrame": road, "pxPerUnit": where.px_per_unit, "canvas": [x1 - x0, y1 - y0],
             "originPx": [round(where.origin[0] - x0, 2), round(where.origin[1] - y0, 2)],
             "play": "each picture is there once: show them in the order of take; the first is the picture the neighbour shows next, the last the "
                     "neighbour's first: play all but the last, then go on"}
    lines = ",\n".join(f" {json.dumps(key)}: {json.dumps(value)}" for key, value in build.items())
    files["build.json"] = ("{\n" + lines + "\n}\n").encode()
    return files


def road_of(act: Act) -> list[float]:
    """How far the road goes back after each picture, in figure units."""
    if act.ground:
        import clip_bake  # it needs fontTools, which old_answers.py, whose Python has OpenCV, does without
        return [round(px / clip_bake.PX_PER_UNIT, 1) for px in act.ground]
    cycle = table().clips[f"{act.age}.{act.on}"]
    return [cycle.road[k % len(cycle.road)] for k in range(act.frames)] if act.on == "walk" else [0.0] * act.frames


def row_of(act: Act) -> dict:
    """The act as a row of clips, in the form of life.json's. A few steps of a run say besides how far the ground goes after each picture and how far
    beside his place it lies, in whole px of the widget (null: where the walk's own picture lies)."""
    lies = {"run": RUN_BESIDE, "jog": dict.fromkeys(range(jog.COUNT), 0)}
    whole = {"ground": list(act.ground), "beside": [lies[name][i] if name in lies else None for name, i in act.steps]} if act.ground else {}
    return {"kind": "act" if act.frames else "rest", "age": act.age, "name": act.name, "from": act.begins, "to": act.ends, "frames": act.frames,
            "road": road_of(act), "pack": f"{life.ACTIONS}/{act.pack}", "take": pictures_of(act)[1], "what": act.what, **whole}


def row_of_ready(clip: Ready) -> dict:
    """The clip's row, from its pack's build.json. `first`: the walk's picture it begins and ends on, where that is not its first."""
    build = json.loads((PACKS / clip.pack / "build.json").read_text(encoding="utf-8"))
    return {"kind": "act", "age": clip.age, "name": clip.name, "from": life.LETTERS.get(build["from"], build["from"]),
            "to": life.LETTERS.get(build["to"], build["to"]), "frames": build["frames"] - 1,
            "road": [round(px / build["pxPerUnit"], 1) for px in build["footTravelPxPerFrame"]], "pack": f"{life.ACTIONS}/{clip.pack}",
            "take": build["take"], "what": clip.what, **({"first": build["first"]} if "first" in build else {})}


def row_of_taken(clip: Taken) -> dict:
    """The clip's row."""
    frames = len(clip.take) - 1
    return {"kind": "act", "age": clip.age, "name": clip.name, "from": clip.begins, "to": clip.ends, "frames": frames, "road": [0.0] * frames,
            "pack": f"{life.ACTIONS}/{clip.pack}", "take": list(clip.take), "what": clip.what}


def acts_table() -> str:
    """acts.json."""
    clips = [(act, row_of(act)) for act in ACTS] + [(clip, row_of_ready(clip)) for clip in ANSWERS + MENDED] + [(clip, row_of_taken(clip)) for clip in TAKEN]
    rows = ",\n".join(f"  {json.dumps(f'{clip.age}.{clip.name}')}: {json.dumps(row)}" for clip, row in clips)
    note = ("The small acts made from the drawings there are (tools/widget-film/small_acts.py), the older man's answers with a face that lives "
            "(old_answers.py) and what is mended (mends.py): the rows are clips as in tools/widget-bake/drawn-minutes/life.json, and a clip stands "
            "in for the one of its name there. A pack under tools/widget-bake holds each picture once and take says which one each tenth of a second shows, the "
            "first and the last the neighbour's own; a picture that has been mended, or comes on top of a pack's own, is in the folder <pack>-mended under its "
            "number. Written by the script; change it there.")
    return ("{\n" + f' "format": "longroad-small-acts", "version": 1, "fps": {FPS},\n "note": {json.dumps(note)},\n "clips": {{\n{rows}\n }}\n' + "}\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--only", help="the packs to make, by name, with commas")
    parser.add_argument("--out", type=Path, default=PACKS, help="where the packs go")
    parser.add_argument("--check", action="store_true", help="write nothing: say which files differ from what this script makes")
    options = parser.parse_args()
    wanted = options.only.split(",") if options.only else [act.pack for act in ACTS]
    unknown = set(wanted) - {act.pack for act in ACTS}
    if unknown:
        raise SystemExit(f"no such act: {', '.join(sorted(unknown))}")
    other = []
    for act in ACTS:
        if act.pack not in wanted:
            continue
        folder, files = options.out / act.pack, pack_of(act)
        there = {path.name for path in folder.iterdir()} if folder.is_dir() else set()
        if options.check:
            other += [f"{act.pack}/{name}" for name, data in files.items() if name not in there or (folder / name).read_bytes() != data]
            other += [f"{act.pack}/{name}" for name in sorted(there - set(files))]
            continue
        folder.mkdir(parents=True, exist_ok=True)
        for name in there - set(files):
            (folder / name).unlink()
        for name, data in files.items():
            (folder / name).write_bytes(data)
        print(f"{act.pack}: {act.frames / FPS} s, {len(files) - 1} pictures, {sum(map(len, files.values())) // 1024} KB")
    if options.check:
        if not options.only and TABLE.read_text(encoding="utf-8") != acts_table():
            other.append(TABLE.name)
        print("\n".join(other) if other else "every file is what this script makes")
        return 1 if other else 0
    if options.out == PACKS:
        TABLE.write_text(acts_table(), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
