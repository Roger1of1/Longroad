#!/usr/bin/env python3
"""The clips of whole takes for the Home Screen film (docs/handoffs/widget-film-takes.md): each a whole body drawn in every picture, thirty a second, joined to the widget's
own drawings at both ends.

    P=<a Python with OpenCV, numpy and Pillow>
    $P tools/widget-film/takes/clips.py child.waveWalk ...        # makes the folders <age>.<word> anew out of the raw takes (stage.RAW), in stage.OUT

One picture of a take is one picture of a clip, in order. What is made between two of them is one picture moved by its own flow, never two mixed."""
from __future__ import annotations

import json
import sys
import time
from dataclasses import dataclass, field
from functools import lru_cache

import numpy as np

import colour
import cv2
import feet
import heads
import join
import runs
import stage as S


@dataclass
class Made:
    """A clip: its pictures, where each came from, and what it stands between."""
    age: str
    word: str
    begin: str
    end: str
    pictures: list
    source: list
    first: int | None = None
    then: int | None = None
    note: str = ""
    before: np.ndarray | None = None
    after: np.ndarray | None = None
    more: dict = field(default_factory=dict)


@lru_cache(None)
def loop_way(age: str) -> tuple:
    """The walk's own way, drawing by drawing, over a round (px of the take)."""
    kept = S.WORK / f"way-{age}.json"
    if not kept.is_file():
        kept.write_text(json.dumps(join.way(feet.road([S.walk(age, k) for k in range(S.ROUND[age] + 1)], age)[0]).tolist()))
    return tuple(json.loads(kept.read_text()))


def measured(take: str, age: str, last: int, lines: tuple[float, float]) -> tuple[np.ndarray, np.ndarray]:
    """A walking take's way up to each picture, and how far each has to go down for the planted shoe to stand on its line; kept beside the mattes."""
    kept = S.WORK / f"way-{take}-{last}-{lines[0]:g}-{lines[1]:g}.json"
    if not kept.is_file():
        raw = [S.picture(take, k) for k in range(last + 1)]
        kept.write_text(json.dumps([join.way(feet.road(raw, age)[0]).tolist(), join.level(raw, age, *lines).tolist()]))
    return tuple(np.array(q) for q in json.loads(kept.read_text()))


def out_of_walk(age: str, word: str, take: str, length: int, last: int, gained: float, over: int, run_in: int, lines: tuple[float, float], whole: tuple = (),
                note: str = "") -> Made:
    """A take that walks, from the walk's first drawing to where it is there again (its picture `last`), in `length` pictures: at the two ends, over `over` pictures, it gains
    `gained` pictures more than in between, where it goes evenly. `whole`: pictures of the clip that are the take's own, unmoved (where one leg passes the other and the flow
    tears them)."""
    way_take, down = measured(take, age, last, lines)
    n = S.ROUND[age]
    way_loop = np.array(loop_way(age))
    times = join.eased(length, gained, over)
    times = times * last / times[-1]
    for i in whole:
        times[i] = np.round(times[i])
    pictures, source = [], []
    for i in range(length):
        t = times[i]
        p = S.at(take, t)
        p = S.shifted(p, 0, float(np.interp(t, np.arange(len(down)), down)))
        name = f"{take} {t:.2f}"
        left = length - i
        if i < run_in:                                   # the loop's drawing in which the planted shoe stands where it does in the take
            q = float(np.interp(np.interp(t, np.arange(len(way_take)), way_take), way_loop, np.arange(len(way_loop))))
            w = float(join.smooth(i / run_in))
            p = join.meld(S.walk(age, q), p, w)
            name = f"walk {q:.2f} > {name} ({w:.2f})" if w > 0 else "walk 0"
        elif left < run_in:
            gone = way_take[last] - np.interp(t, np.arange(len(way_take)), way_take)
            q = float(np.interp(way_loop[-1] - gone, way_loop, np.arange(len(way_loop))))
            w = float(join.smooth(left / run_in))
            p = join.meld(S.walk(age, q), p, w)
            name = f"{name} ({w:.2f}) > walk {q:.2f}"
        pictures.append(p)
        source.append(name)
    return Made(age, word, "walk", "walk", pictures, source, 0, 0, note, S.walk(age, n - 1), S.walk(age, 0), {"times": [round(float(t), 2) for t in times]})


def stands(row: join.Row, word: str, begin: str = "stand", end: str = "stand", note: str = "", **more) -> Made:
    """A clip between two stills."""
    still = {"stand": S.stand, "seat": S.seat}
    return Made(row.age, word, begin, end, row.pictures, row.source, None, None, note, still[begin](row.age) if begin in still else None, still[end](row.age) if end in still else None, more)


def even(made: Made, legs: bool = False) -> Made:
    """The colours: no brown patch on the coat (colour.even_coat), and in a take that walks the child's far leg like the walk's."""
    if legs:
        made.pictures = [colour.legs(p) for p in made.pictures]
    row = [*[made.before] * 3, *made.pictures, *[made.after] * 3]
    made.more["uneven"] = made.pictures
    made.pictures = colour.even_coat(row, made.age)[3:-3]
    return made


# ---- the child

#: How the heads of the child's waving take lie on the standing child (heads.fit): looking ahead, with the face to us (crouching a little; standing).
AHEAD_IN, AHEAD_OUT = (-8.5, (1.5, 2.0), 1.02), (-2.0, (0.8, 0.0), 1.01)
FACE_IN, FACE_OUT = (-11.5, (-9.1, 8.7), 1.0), (-1.3, (-15.0, 0.0), 1.0)


def child_to_us(row: join.Row, take: str, times: list[float]) -> join.Row:
    """Out of the standing drawing he shuts his eyes and turns his head to us, and opens them: the head of the waving take, over the body of `take`, which may begin to move."""
    ks = [10, 11, 12, 13, 14, 15, 16, 17, 18]
    heads_ = heads.turned([S.at(take, t) for t in times], "child-wave-walk-1", ks, AHEAD_IN, FACE_IN)
    return row.still(S.stand("child"), "stand").given(heads_, [f"{take} {t:g}, head child-wave-walk-1 {k}" for t, k in zip(times, ks)], meld=3)


def child_away(row: join.Row, take: str, times: list[float]) -> join.Row:
    """And back: his lids go down, he turns his head and looks ahead again."""
    ks = [65, 66, 67, 68, 69, 70, 71, 72, 73]
    heads_ = heads.turned([S.at(take, t) for t in times], "child-wave-walk-1", ks, FACE_OUT, AHEAD_OUT)
    return row.given(heads_, [f"{take} {t:g}, head child-wave-walk-1 {k}" for t, k in zip(times, ks)]).into(S.stand("child"), "stand", 3)


def leap(times: list[float], collar, off: float, on: float, pull: float) -> tuple[list[float], list[float]]:
    """The pictures between leaving the ground (clip picture `off`) and touching it again (`on`) on the way of something thrown: how far each is lifted beyond where the take has
    it (px). `collar`: the height of his collar by the take's pictures; `pull`: how much slower he rises from picture to picture."""
    at = lambda t: float(np.interp(t, np.arange(len(collar)), collar))
    i = np.arange(len(times))
    a, b = at(np.interp(off, i, times)), at(np.interp(on, i, times))
    span = on - off
    rise = (b - a) / span + pull * span / 2
    path = a + rise * (i - off) - pull * (i - off) ** 2 / 2
    return times, [float(path[k] - at(times[k])) if off < k < on else 0.0 for k in i]


#: The height of the child's collar above the ground (px) in the jumping take, by picture, and from 52 on (measured: the middle of the red collar).
COLLAR = {0: 696.5, 1: 684, 2: 670, 3: 657.5, 4: 645, 5: 636.5, 6: 634.5, 7: 643.3, 8: 657, 9: 669.7, 10: 683.5, 11: 697, 12: 709, 13: 718.5, 14: 725, 15: 728, 16: 720.5, 17: 705.3,
          52: 695.8, 53: 698.3, 54: 699.3, 55: 699.5, 56: 700, 57: 700.3, 58: 698.5, 59: 693.3, 60: 685.3, 61: 674.5, 62: 661.5, 63: 648, 64: 640.3, 65: 642, 66: 647.3, 67: 654.3,
          68: 661.3, 69: 668.3, 70: 675, 71: 681, 72: 686.5, 73: 691, 74: 692.8, 75: 693.5, 76: 694.3, 77: 695, 79: 696.3, 95: 696.3}


def child_jump() -> Made:
    """Two leaps out of the take's first rise and its last way down (it hangs in the air between them)."""
    collar = np.interp(np.arange(96), list(COLLAR), list(COLLAR.values()))
    t = "child-trick-1"
    row = child_to_us(join.Row("child"), t, [0, 0, 0, 0, 0, 0.5, 1, 2, 3])
    row.run(t, [4, 5, 6])
    up, down = [7, 8, 9, 11, 12, 13, 14, 15], [55, 56, 57, 58, 59, 60, 61, 62]
    for pull, first in ((4.4, True), (5.0, False)):
        _, lift = leap(up + down, collar, 1.35, 15.0, pull)
        row.run(t, up, lift=lift[:8], bridge=0 if first else 1)
        row.run(t, down, lift=lift[8:])
        row.run(t, [63, 64, 65, 66, 67])
    row.run(t, [68, 69, 70, 71, 72, 73, 74, 74.5])
    child_away(row, t, [75, 76, 77, 78, 79, 80, 81, 82, 83])
    return even(stands(row, "jump"))


CLIPS = {
    "child.waveWalk": lambda: even(out_of_walk("child", "waveWalk", "child-wave-walk-1", 78, 88, 1.5, 10, 5, (0.0, 9.5), whole=(10, 11, 66, 67)), legs=True),
    "child.jump": child_jump,
    "child.dash": lambda: runs.through("child", "dash"),
    "child.dashLong": lambda: runs.through("child", "dashLong", 1),
    "child.runIn": lambda: runs.through("child", "runIn", half="in"),
    "child.runOut": lambda: runs.through("child", "runOut", half="out"),
}

if __name__ == "__main__":
    import finish
    cv2.setNumThreads(2)
    for name in sys.argv[1:] or CLIPS:
        begun = time.time()
        finish.write(CLIPS[name]())
        print(name, round(time.time() - begun, 1), "s", flush=True)
