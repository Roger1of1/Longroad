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

import cane
import colour
import cv2
import dress
import feet
import heads
import jogger
import join
import mend
import old_face                                                                  # noqa: F401  (mends the takes' pictures)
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
        ways = feet.road(raw, age)[0]
        usual = np.nanmedian(ways)
        ways[(ways < 0.55 * usual) | (ways > 1.5 * usual)] = np.nan                     # a shoe that rolls or is mistaken for the other says nothing
        for k, v in ROLLS.get(take, {}).items():
            ways[k] = v
        kept.write_text(json.dumps([join.way(ways).tolist(), join.level(raw, age, *lines).tolist()]))
    return tuple(np.array(q) for q in json.loads(kept.read_text()))


def fixed_at(times: np.ndarray, whole: dict, far: int = 11) -> np.ndarray:
    """The times of a clip with some of its pictures (`whole`: picture, time) fixed; those round them make up for it over `far` pictures."""
    if not whole:
        return times
    n = len(times)
    fixed = {0: times[0], n - 1: times[-1]} | {i: float(t) for i, t in whole.items()}
    for i in whole:
        for k in (i - far, i + far):                                              # so far from them everything is as it was
            if 0 < k < n - 1 and not any(abs(k - j) < far for j in whole):
                fixed[k] = times[k]
    ks = sorted(fixed)
    return times + np.interp(np.arange(n), ks, [fixed[k] - times[k] for k in ks])


#: How far up from the ground the legs are compared with the loop's (figure units), by age: what the grown-up's coat leaves of them.
LEGS = {"child": 430, "middle": 290, "old": 430}


def phases(take: str, age: str, last: int, rounds: int, first: int = 0) -> np.ndarray:
    """For each picture of a walking take, from `first` to `last`, the loop's drawing in which the legs stand as they do there, going up round after round (a little less than one a
    picture, or more: a take does not step as evenly as the loop). By the legs alone, over the cheapest way from the one end to the other."""
    kept = S.WORK / f"phase-{take}-{first}-{last}-{rounds}.json"
    if kept.is_file():
        return np.array(json.loads(kept.read_text()))
    n = S.ROUND[age]
    y0, y1 = int(S.ORIGIN[1] - LEGS[age] * S.PX[age]), int(S.ORIGIN[1]) + 8

    def legs(p):
        part = np.dstack([S.on(p[y0:y1], (0.25, 0.45, 0.95)), 0.8 * p[y0:y1, :, 3]])
        return cv2.resize(S.blurred(part, 4.0), None, fx=0.25, fy=0.25, interpolation=cv2.INTER_AREA)
    ring = [legs(S.walk(age, k)) for k in range(n)]
    cost = np.array([[float(np.sqrt(((a - b) ** 2).mean())) for b in ring] for a in (legs(S.picture(take, t)) for t in range(first, last + 1))])
    cost = (cost - cost.min()) / (np.median(cost) - cost.min())
    fine = 2                                                                     # half drawings
    q = np.arange(rounds * n * fine + 1) / fine
    at = lambda t: np.interp(q % n, np.arange(n + 1), np.append(cost[t], cost[t][0]))
    size, steps = len(cost), [1, 2, 3, 4]                                         # half a drawing to two a picture
    total, came = np.full((size, len(q)), np.inf), np.zeros((size, len(q)), int)
    total[0, 0] = 0
    even = rounds * n / (last - first)
    for t in range(1, size):
        here = at(t)
        for j in steps:
            way = np.full(len(q), np.inf)
            way[j:] = total[t - 1, :-j] + 0.02 * (j / fine - even) ** 2
            better = way < total[t]
            total[t][better], came[t][better] = way[better], j
        total[t] += here
    path = [len(q) - 1]
    for t in range(size - 1, 0, -1):
        path.append(path[-1] - came[t, path[-1]])
    found = np.array(path[::-1]) / fine
    bent = found - np.linspace(0, rounds * n, size)
    made = np.linspace(0, rounds * n, size) + join.gauss(bent, 1.6) * np.clip(np.minimum(np.arange(size), size - 1 - np.arange(size)) / 3, 0, 1)
    print(take, "legs as the loop's: cost at the middle", round(float(np.median([cost[t][int(round(made[t])) % n] for t in range(size)])), 2), "steps", np.round(np.diff(made)[::4], 2).tolist(), flush=True)
    kept.write_text(json.dumps(made.tolist()))
    return made


def in_step(age: str, word: str, take: str, last: int, rounds: int, lines: tuple[float, float], length: int, run_in: int = 5, run_out: int = 5, note: str = "", whole: dict | None = None,
            close=None) -> Made:
    """A take that walks, its times chosen so that its legs stand in every picture as the loop's do in the drawing of the same number: then it runs out of the loop and into it
    between equal poses, and steps as evenly as the loop. `length`: so many pictures, up to where the take and the loop still agree (a take hurries to its last picture).
    `whole`: as in `out_of_walk`. `close`: makes the pictures that run into the loop in a better way (the take's time, the loop's drawing, its share)."""
    n = S.ROUND[age]
    legs = phases(take, age, last, rounds)
    _, down = measured(take, age, last, lines)
    times = np.interp(np.arange(length), legs, np.arange(last + 1))
    times = fixed_at(times, whole or {})
    times = np.where(np.abs(times - np.round(times)) < 0.06, np.round(times), times)
    pictures, source = [], []
    for i, t in enumerate(times):
        p = S.shifted(S.at(take, t), 0, float(np.interp(t, np.arange(len(down)), down)))
        name, left = f"{take} {t:.2f}", len(times) - i
        if i < run_in or left < run_out:
            w = float(join.smooth(i / run_in if i < run_in else left / run_out))
            if i >= run_in and close is not None:
                w = left / (run_out + 1)
                p = S.shifted(close(float(t), i % n, 1 - w), 0, w * float(np.interp(t, np.arange(len(down)), down)))
            else:
                p = join.meld(S.walk(age, i % n), p, w)
            name = f"walk {i % n} > {name} ({w:.2f})" if i < run_in else f"{name} > walk {i % n} ({1 - w:.2f})"
        pictures.append(p)
        source.append(name)
    return Made(age, word, "walk", "walk", pictures, source, 0, length % n, note, S.walk(age, n - 1), S.walk(age, length % n), {"times": [round(float(t), 2) for t in times]})


def out_of_walk(age: str, word: str, take: str, length: int, last: int, gained: float, over: int, run_in: int, lines: tuple[float, float], whole: dict | None = None,
                note: str = "") -> Made:
    """A take that walks, from the walk's first drawing to where it is there again (its picture `last`), in `length` pictures: at the two ends, over `over` pictures, it gains
    `gained` pictures more than in between, where it goes evenly. `whole`: pictures of the clip that are pictures of the take, unmoved (where one leg passes the other and
    the flow tears them); those round them make up for it, slowly."""
    way_take, down = measured(take, age, last, lines)
    n = S.ROUND[age]
    way_loop = np.array(loop_way(age))
    times = join.eased(length, gained, over)
    times = times * last / times[-1]
    times = fixed_at(times, whole or {})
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


def even(made: Made, legs: bool = False, within=None) -> Made:
    """The colours: no brown patch on the coat (colour.even_coat), each thing in the walk's own colour (colour.like_walk), and in a take that walks the child's far leg like the
    walk's. `within`: where the coat of a picture may have patches at all."""
    if legs:
        made.pictures = [colour.even_shoes(colour.legs(p)) for p in made.pictures]
    n = len(made.pictures)
    row = [*[made.before] * 3, *made.pictures, *[made.after] * 3]
    made.more["uneven"] = {k: made.pictures[k] for k in {int(round(v)) for v in np.linspace(0, n - 1, 8)}}           # for the sheet
    made.pictures = []
    half = lambda m: cv2.resize(np.asarray(m, np.float32), (S.W // 2, S.H // 2), interpolation=cv2.INTER_AREA) > 0.5
    row = colour.even_coat(row, made.age, within=None if within is None else [half(within(p)) for p in row])[3:-3]
    made.pictures = colour.like_walk(row, made.age, begin=colour.AS_IT_IS, end=colour.AS_IT_IS, give=True)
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


# ---- the grown-up

#: How far the standing takes of the grown-up lie beside his still (px right, down), measured at head, trunk and shoes alike.
STILL = {"middle": (-1.52, 0.2), "old": (-0.8, 0.1), "old-bow-1": (-0.3, 0.0), "old-enough-1": (0.65, 0.25), "child-nod-off-1": (-68.72, 0.3), "middle-nod-off-1": (0.15, 0.12)}


def paced(first: float, last: float, paces: list[tuple[float, float]], length: int) -> np.ndarray:
    """`length` times of a take from `first` to `last`; `paces`: (time, how many of its pictures go by in one of the clip), smooth in between, and all of it made to fit."""
    at, much = np.array(paces, float).T
    fine = np.linspace(first, last, 4000)
    i = np.clip(np.searchsorted(at, fine, side="right") - 1, 0, len(at) - 2)
    u = np.clip((fine - at[i]) / (at[i + 1] - at[i]), 0, 1)
    pace = much[i] + (much[i + 1] - much[i]) * join.smooth(u)
    spent = np.concatenate([[0], np.cumsum(np.diff(fine) * 2 / (pace[1:] + pace[:-1]))])
    t = np.interp(np.linspace(0, spent[-1], length), spent, fine)
    print(f"{length} pictures for {spent[-1] + 1:.1f}", flush=True)
    return np.where(np.abs(t - np.round(t)) < 0.02, np.round(t), t)


def middle_stretch() -> Made:
    """The arms go up and behind his head, his coat opens; they rise and come down slower than in the take, as one stretches. Where a hand leaves the coat or comes back before it
    the take's own pictures stand: the flow tears the coat's edge there."""
    row = join.Row("middle").still(S.stand("middle"), "stand")
    slow = paced(6.8, 66.2, [(6, 0.75), (9, 0.62), (18, 0.62), (27, 1.0), (47, 1.0), (56, 0.68), (63, 0.68), (67, 0.85)], 77)
    row.run("middle-stretch-1", [1, 2, 3, 4, 5, 6, *slow, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76], meld=2, shift=STILL["middle"])
    row.into(S.stand("middle"), "stand", 4)
    return even(stands(row, "stretch"))


#: How the heads of the grown-up's waving take lie on the body of his dance (heads.fit): looking ahead, and with the face to us, at the beginning and at the end.
DANCE = {"ahead in": (-1.7, (0.0, -0.7), 0.993), "face in": (1.0, (3.2, 0.2), 0.998), "face out": (1.6, (0.0, -1.4), 1.004), "ahead out": (1.7, (-0.7, 0.0), 0.999)}


def middle_dance() -> Made:
    """He laughs, turns to us, swings his arms up and steps from side to side, and turns back: one take from end to end. Only the turn of the head, which the take begins and ends without,
    is the waving take's."""
    take, turn, lie = "middle-trick-1", "middle-wave-walk-1", DANCE
    body = lambda times: [S.shifted(S.at(take, t), *STILL["middle"]) for t in times]
    label = lambda times, ks: [f"{take} {t:g}, head {turn} {k}" for t, k in zip(times, ks)]
    times, ks = [0, 0, 0, 0, 0, 0.4, 0.8, 1.2, 1.7, 2.3, 3.1, 4], list(range(14, 26))
    row = join.Row("middle").still(S.stand("middle"), "stand")
    row.given(heads.turned(body(times), turn, ks, lie["ahead in"], lie["face in"], dip=5), label(times, ks), meld=3)
    row.run(take, range(5, 58), shift=STILL["middle"])
    row.pictures = [dress.clean_hands(dress.no_tie(p)) for p in row.pictures]
    times, ks = list(range(58, 71)), [*range(61, 73), 72]
    row.given(heads.turned(body(times), turn, ks, lie["face out"], lie["ahead out"], dip=7), label(times, ks)).into(S.stand("middle"), "stand", 3)
    return even(stands(row, "dance"), within=lambda p: 1.0 - dress.inside(p))


# ---- the older man

#: Ways of the planted shoe the measure cannot tell, by take: where one shoe lands while the other still rolls over its toe (step of the take, px; read from the soles' ends).
ROLLS = {"old-wave-walk-2": {5: 18.8, 6: 22.2, 7: 12, 8: 8.2, 9: 8.1, 28: 10.5, 29: 10.0, 30: 7.9, 31: 7.3, 32: 7.2, 33: 7.4, 34: 7.9, 35: 8.3, 36: 8.7, 57: 12.6, 58: 12.0, 59: 10.5, 60: 10.0, 61: 11.0}}


def old_wave() -> Made:
    """Out walking he turns his face to us and waves. The take's own pictures one by one; only the first ten, in which he strides out faster than the walk, take thirteen, so that the
    road goes on evenly, and he lingers a picture less where his foot comes down. At either end the walk's drawing and the take's run into each other, where the legs stand alike."""
    take, last = "old-wave-walk-2", 88
    legs, (way, down) = phases(take, "old", last, 2), measured(take, "old", last, (3.5, 10.0))
    pace = np.interp(np.arange(13), [0, 4, 12], [11.3, 11.3, 10.2])
    begin = np.interp(np.concatenate([[0], np.cumsum(pace)])[:-1] * way[10] / pace.sum(), way, np.arange(len(way)))
    times = np.concatenate([begin, np.arange(10, 27), np.interp(np.arange(8), [0, 8], [27, 36]), np.arange(36, last)])
    n, run = S.ROUND["old"], 5
    pictures, source = [], []
    for i, t in enumerate(times):
        t = float(round(t)) if abs(t - round(t)) < 0.04 else float(t)
        p = S.shifted(S.at(take, t), 0, float(np.interp(t, np.arange(len(down)), down)))
        q, left, name = float(np.interp(t, np.arange(last + 1), legs)) % n, len(times) - i, f"{take} {t:.2f}"
        if i < run or left < run:
            w = float(join.smooth(min(i, left) / run))
            p = join.meld(S.walk("old", q), p, w)
            name = f"walk {q:.2f} > {name} ({w:.2f})" if i < run else f"{name} ({w:.2f}) > walk {q:.2f}"
        pictures.append(p)
        source.append(name)
    made = Made("old", "waveWalk", "walk", "walk", pictures, source, 0, 0, "", S.walk("old", n - 1), S.walk("old", 0), {"times": [round(float(t), 2) for t in times]})
    steps = np.diff(np.interp(np.append(times, last), np.arange(len(way)), way)) / S.PX["old"]
    made.more["road"] = ([round(11.3 / S.PX["old"], 2), *np.round(steps[:-1], 2).tolist()], round(float(steps[-1]), 2))
    return even(made)


def with_cane(row: join.Row, take: str) -> join.Row:
    """Hands without lilac, and the far one on the cane while the near one is away (cane.held)."""
    for i, name in enumerate(row.source):
        times = [float(b) for a, b in zip(name.split(), name.split()[1:]) if a == take]
        if times:
            row.pictures[i] = cane.held(dress.clean_hands(row.pictures[i]), take, times[0])
    return row


#: How the heads of the older man's waving take lie in his bow (heads.fit): at the turn to us, looking ahead and with the face to us; and by the bow's picture as he comes up again,
#: from the lie of the take's own head (another drawing, with a longer nose) to that of the still one.
BOW_TURN = (-0.65, (2.3, 0.7), 1.003), (-4.73, (-8.2, -3.0), 0.98)
BOW_UP = {44: (68, 19.0, (-13.0, -11.0), 0.962), 45: (68, 20.5, (-16.0, -12.5), 0.962), 46: (68, 20.0, (-16.5, -13.5), 0.964), 47: (69, 16.5, (-11.7, -11.9), 0.97), 48: (70, 12.4, (-5.2, -9.5), 0.975),
          49: (71, 9.0, (-1.0, -8.2), 0.98), 50: (72, 6.2, (0.3, -6.3), 0.985), 51: (72, 3.9, (1.2, -4.8), 0.99), 52: (73, 2.2, (0.6, -3.0), 0.995), 53: (73, 0.8, (0.2, -1.2), 1.0),
          54: (74, 0.0, (0.0, 0.0), 1.0), 55: (74, 0.0, (0.0, 0.0), 1.0)}


def old_bow() -> Made:
    """He turns to us, bows and holds his hand out, and looks up again along the road. The take begins with his face to us: he turns it with the head of the waving take, and that head he has
    again as he comes up, for the bow's own profile is another man's. The bow goes at the speed it was filmed at, which is slower than picture for picture."""
    take, wave, shift = "old-bow-1", "old-wave-walk-2", STILL["old-bow-1"]
    ks = [3, 4, 5, 6, 7, 8]                                                      # (after that the waving one laughs)
    turn = heads.turned([S.shifted(S.picture(take, 75), *shift)] * len(ks), wave, ks, *BOW_TURN, dip=3, line=True)
    row = join.Row("old").still(S.stand("old"), "stand").given(turn, [f"{take} 75, head {wave} {k}" for k in ks], meld=3)
    row.run(take, [80, 80.5, 81, 81.5, 82, 82.6, 83.2], meld=3, shift=shift)
    slow = paced(3.85, 51.2, [(3, 0.85), (6, 0.8), (18, 0.8), (22, 1.0), (32, 1.0), (36, 0.8), (48, 0.75), (52, 0.9)], 59)
    times = [2, 3, *slow, 52, 53, 54, 55]
    before = len(row.pictures)
    row.run(take, times, meld=2, shift=shift)
    for i, t in enumerate(times):
        if t > 44.4:
            at = sorted(BOW_UP)
            lie = [float(np.interp(t, at, [(BOW_UP[a][1], *BOW_UP[a][2], BOW_UP[a][3])[j] for a in at])) for j in range(4)]
            k = BOW_UP[int(round(min(t, 55)))][0]
            whole = heads.turned([row.pictures[before + i]], wave, [k], (lie[0], (lie[1], lie[2]), lie[3]), (lie[0], (lie[1], lie[2]), lie[3]), line=True)[0]
            w = float(join.smooth((t - 44.4) / 5.4))
            one = join.meld(row.pictures[before + i], whole, w, 0.25, 0.45)                                 # (the washes of the hair pass into each other; only lines do not)
            row.pictures[before + i] = heads.sealed(one, heads.headless(one)[1], 27) if 0.1 < w < 0.9 else one
            row.source[before + i] += f", head {wave} {k} ({w:.2f})"
    row.into(S.stand("old"), "stand", 4)
    return even(stands(row, "bow"))


def old_stretch() -> Made:
    """His hand goes from the cane to his back, he bends and straightens up with a sigh, and takes the cane again, which his other hand held meanwhile."""
    take = "old-back-stretch-1"
    row = join.Row("old").still(S.stand("old"), "stand")
    down = paced(4.9, 39.0, [(4, 0.9), (8, 0.8), (24, 0.75), (34, 0.95), (39, 1.0)], 43)
    down = fixed_at(down, {int(np.argmin(np.abs(down - k))): k for k in (16, 17, 18, 23, 24)}, 8)           # the arm goes past his back, and lies down on it: whole pictures
    slow = [*down, 40, 42, 43, 45, 46, 48, 49, 51, 52, 53, *paced(53.95, 71.1, [(53, 1.0), (58, 0.8), (72, 0.85)], 20)]       # (he holds still for a third of a second, not more)
    row.run(take, [1, 2, 3, 4, *slow, 72, 73, 74, 75], meld=2, shift=STILL["old"])
    return even(stands(with_cane(row, take).into(S.stand("old"), "stand", 3), "backStretch"))


def old_yawn() -> Made:
    """He yawns behind his hand; the other holds the cane. The take stands still every second picture (stage.ON_TWOS): only the others count, and what lies between two of them is made by
    their flow."""
    take = "old-yawn-1"
    row = join.Row("old").still(S.stand("old"), "stand")
    times = paced(0.0, 37.0, [(0, 0.45), (6, 0.40), (12, 0.40), (14, 1.0), (26, 1.0), (28, 0.40), (35, 0.40), (37, 0.6)], 72)
    row.run(take, times, meld=3, shift=STILL["old"])
    return even(stands(with_cane(row, take).into(S.stand("old"), "stand", 3), "yawn"))


# ---- a fright out walking, and a laugh; enough; a yawn; nodding off

def off_walk(row: join.Row, take: str, times, way, run: int = 5, shift=(0.0, 0.0)) -> join.Row:
    """Out of the walk: the first `run` pictures of a take that goes on walking run out of the loop's drawings in which the planted shoe stands where it does there. `way`: how far
    the ground goes back from each picture of the take to the next (px)."""
    gone, loop = np.concatenate([[0], np.cumsum(way)]), np.array(loop_way(row.age))
    for i, t in enumerate(times):
        p, name = S.shifted(S.at(take, float(t)), *shift), f"{take} {t:g}"
        if i < run:
            q = float(np.interp(np.interp(t, np.arange(len(gone)), gone), loop - loop[0], np.arange(len(loop))))
            w = float(join.smooth(i / run))
            p = join.meld(S.walk(row.age, q), p, w)
            name = f"walk {q:.2f} > {name} ({w:.2f})" if w > 0 else "walk 0"
        row.pictures.append(p)
        row.source.append(name)
    row.last, row.named, row.take = row.pictures[-1], row.source[-1], None
    return row


def halting(age: str, times, way) -> tuple[list[float], float]:
    """The road of a clip that comes out of the walk's drawing 0 and stands at its end (figure units into each picture, and after the last). `times`: of the take, whose ground goes back by
    `way` (px, from each picture to the next)."""
    gone, loop = np.concatenate([[0], np.cumsum(way)]), loop_way(age)
    at = np.interp(np.asarray(times, float), np.arange(len(gone)), gone)
    return [round(float(v), 2) for v in np.concatenate([[loop[-1] - loop[-2]], np.diff(at)]) / S.PX[age]], 0.0


def laughing(row: join.Row, road: tuple, word: str = "laugh") -> Made:
    """A clip out of the walk's drawing 0 into the stand."""
    return Made(row.age, word, "walk", "stand", row.pictures, row.source, 0, None, "", S.walk(row.age, S.ROUND[row.age] - 1), S.stand(row.age), {"road": road})


def child_laugh() -> Made:
    """In the middle of a step he hops with fright, lands crouching, sees what it was and laughs behind his hand; then, his eyes still shut with it, he looks ahead again."""
    take = "child-startle-1"
    row = join.Row("child").still(S.walk("child", 0), "walk 0")
    times = [*range(0, 41), 43, 45, 47, 49, 51, 53, 55, 57, *range(58, 73), 74, 76, 78, *range(80, 85)]
    row.run(take, times, meld=1)
    body, ks = [85, 86, 87, 88, 88, 88, 88, 88, 88], [67, 68, 69, 70, 71, 72, 73, 73, 73]
    lie = (-4.0, (-19.0, 1.8), 1.003), (-2.0, (0.0, 2.0), 1.018)
    row.given(heads.turned([S.at(take, t) for t in body], "child-wave-walk-1", ks, *lie, line=True), [f"{take} {t:g}, head child-wave-walk-1 {k}" for t, k in zip(body, ks)])
    row.into(S.stand("child"), "stand", 3)
    # he flies on a little way while he is in the air, and stands as soon as he is down
    step = loop_way("child")[1] - loop_way("child")[0]
    way = [*(step * np.linspace(0.95, 0.45, 13)), 0.15 * step, *[0.0] * 80]
    return even(laughing(row, halting("child", [*times, *body], way)))


def middle_laugh() -> Made:
    """Out walking he starts, his hand on his heart; then he laughs at himself, turns and looks ahead again."""
    take, turn = "middle-startle-1", "middle-enough-1"
    way = [20, 20, 19.8, 19.6, 19.9, 19.5, 20, 19.6, 19.4, 18.4, 17.4, 17, 17, 17.2, 17.4, 17.5, 17, 17, 15.4, 10.5, 2.8, *[0.0] * 80]
    times = [*range(0, 32), 33, 35, 37, 39, 41, 43, 45, *range(46, 51), 52, 54, 56, *range(57, 65), 66, *range(68, 82)]
    row = off_walk(join.Row("middle"), take, times, way, shift=STILL["middle"])
    row.pictures = [dress.clean_hands(dress.no_tie(p)) if t > 21 else p for t, p in zip(times, row.pictures)]
    ks = [60, 61, 62, 63, 64, 65, 66, 67, 68, 68, 68]
    lie = (-1.7, (18.0, 0.0), 0.999), (-1.3, (1.3, 2.1), 0.998)
    body = [S.shifted(S.picture(take, 80), *STILL["middle"])] * len(ks)
    row.given(heads.turned(body, turn, ks, *lie), [f"{take} 80, head {turn} {k}" for k in ks]).into(S.stand("middle"), "stand", 3)
    return even(laughing(row, halting("middle", [*times, *[80] * len(ks)], way)), within=lambda p: 1.0 - dress.inside(p))


def old_laugh() -> Made:
    """Out walking he starts, and his cane holds him; then he sees what it was, laughs with his hand up, takes the cane again and looks ahead, smiling still."""
    take, turn = "old-startle-1", "old-wave-walk-2"
    way = [12.3, 11.8, 11.4, 11.8, 12.6, 13.2, 12.3, 12.8, 11.8, 10.6, 9.5, 8.7, 8.1, 7.6, 7.5, 7.2, 5.6, 4.9, 4.6, 4.7, 4.5, 2.4, 1.0, 0.6, *[0.0] * 80]
    times = [*(0.9 * np.arange(0, 10)), *range(9, 49), 50, 52, 53, 54, 61, 62, 63, 64, 65, 66, *range(67, 79)]                    # (his mouth opens and shuts: ha, ha, ha)
    row = off_walk(join.Row("old"), take, times, way, shift=STILL["old"])
    ks = [62, 63, 64, 65, 66, 67, 68, 69, 70, 72, 73, 74]
    lie = (0.0, (-6.0, -2.6), 1.004), (0.6, (0.8, -2.7), 0.999)
    body = [S.shifted(S.picture(take, 80), *STILL["old"])] * len(ks)
    row.given(heads.turned(body, turn, ks, *lie, line=True), [f"{take} 80, head {turn} {k}" for k in ks]).into(S.stand("old"), "stand", 3)
    return even(laughing(row, halting("old", [*times, *[80] * len(ks)], way)))


def child_enough() -> Made:
    """He has had enough: he folds his arms and grumbles, his eyes shut tight, pouts, and, his arms down again, looks ahead and smiles."""
    take = "child-enough-1"
    row = child_to_us(join.Row("child"), take, [0, 0, 0, 0, 0, 0.5, 1, 2, 3])
    row.run(take, [*range(4, 33), 34, 36, 38, 40, *range(41, 62)])
    row.pictures = mend.smiles("child.enough", row.pictures)                       # (the take's own profile has a flat mouth)
    return even(stands(row.into(S.stand("child"), "stand", 3), "enough"))


def middle_enough() -> Made:
    """He turns to us, waves it off with his hand, laughing, and looks ahead again. The turn to us is the take's own turn away, backwards."""
    take, shift = "middle-enough-1", STILL["middle"]
    ks, body = [68, 67, 66, 65, 64, 63, 62, 61, 60], [0, 0, 0, 0, 0, 0, 1, 2, 3]
    row = join.Row("middle").still(S.stand("middle"), "stand")
    row.given(heads.turned([S.shifted(S.picture(take, k), *shift) for k in body], take, ks, (-2.95, (2.3, 2.5), 1.0), (1.08, (14.9, 0.0), 0.995)), [f"{take} {b}, head {k}" for b, k in zip(body, ks)], meld=3)
    row.run(take, [*range(4, 49), 50, 52, 53, 54, *range(55, 72)], meld=1, shift=shift)
    row.pictures = [dress.clean_hands(dress.no_tie(p, brown=True)) for p in row.pictures]
    return even(stands(row.into(S.stand("middle"), "stand", 3), "enough"), within=lambda p: 1.0 - dress.inside(p))


def old_enough() -> Made:
    """He turns to us, wags his finger and smiles, lets the hand sink and looks ahead. His head turns with the waving take's (this take's own loses its far glass), and his body runs past the pictures in
    which a second hand comes out behind his back."""
    take, wave, shift = "old-enough-1", "old-wave-walk-2", STILL["old-enough-1"]
    at = lambda t: S.shifted(S.at(take, t), *shift)
    ks = [3, 4, 5, 6, 7, 8]
    row = join.Row("old").still(S.stand("old"), "stand")
    row.given(heads.turned([at(0)] * len(ks), wave, ks, (-0.52, (5.2, -0.3), 1.003), (0.41, (-8.3, -6.7), 0.981), dip=3, line=True), [f"{take} 0, head {wave} {k}" for k in ks], meld=3)
    wags = paced(14.8, 52, [(14, 0.95), (17, 0.85), (50, 0.85), (53, 0.95)], 44)
    row.run(take, [*range(1, 15), *wags], meld=3, shift=shift)
    ks, last = list(range(61, 75)), S.picture(take, 76)
    bodies = [*[at(t) for t in range(53, 63)], *[S.shifted(S.between(S.picture(take, 62), last, w), *shift) for w in (0.33, 0.67)], S.shifted(last, *shift), S.shifted(last, *shift)]
    row.given(heads.turned(bodies, wave, ks, (0.52, (-2.3, -2.2), 1.001), (0.12, (0.8, 0.0), 0.999), line=True), [f"{take} {min(53 + i, 62) if i < 12 else 76}, head {wave} {k}" for i, k in enumerate(ks)])
    return even(stands(row.into(S.stand("old"), "stand", 3), "enough"))


def middle_yawn() -> Made:
    """He yawns behind his hand, lets it sink and stands a moment with his eyes shut."""
    take = "middle-yawn-1"
    row = join.Row("middle").still(S.stand("middle"), "stand")
    up, down = paced(3.8, 18, [(3, 0.9), (6, 0.72), (15, 0.72), (18, 0.9)], 20), paced(37.75, 55, [(37, 0.9), (41, 0.75), (52, 0.75), (55, 0.95)], 23)
    row.run(take, [1, 2, 3, *up, *np.linspace(19.5, 37, 12).round(), *down, 57, 60, 63, 66, 69, 72, 73, 74, 75, 76, 77], meld=2, shift=STILL["middle"])
    row.pictures = [dress.clean_hands(p) for p in row.pictures]
    return even(stands(row.into(S.stand("middle"), "stand", 3), "yawn"))


def nodding(age: str, times, lowest: int) -> Made:
    """He falls asleep where he sits, and wakes. The take is painted paler than the walk, so it takes the walk's colours before it is joined to the still. `lowest`: the clip's picture in which his head has
    sunk as far as it goes; it may be held for as long as he sleeps."""
    take = f"{age}-nod-off-1"
    pictures = colour.like_walk([S.shifted(S.at(take, float(t)), *STILL[take]) for t in times], age, give=True)
    row = join.Row(age).still(S.seat(age), "seat").given(pictures, [f"{take} {t:g}" for t in times], meld=3)
    return stands(row.into(S.seat(age), "seat", 4), "nodOff", "seat", "seat", lowest=lowest)


def child_nods() -> Made:
    times = [1, 2, 3, 4, *paced(4.75, 31.3, [(4, 0.8), (8, 0.68), (26, 0.68), (31, 0.6)], 39), 32, 33, 34, 35, 36, 37, 38, *paced(38.8, 62.2, [(38, 0.7), (43, 0.85), (58, 0.85), (62, 0.8)], 28), 63, 64, 65]
    return nodding("child", times, 46)


def middle_nods() -> Made:
    times = [1, 2, 3, 4, *paced(4.75, 27.3, [(4, 0.8), (8, 0.68), (22, 0.68), (27, 0.6)], 33), 28, 31, 34, 37, 40, 43, 46, 49, *paced(50, 62.2, [(50, 0.7), (53, 0.72), (59, 0.72), (62, 0.8)], 17), 63, 64, 65, 66]
    return nodding("middle", times, 41)


CLIPS = {
    "child.waveWalk": lambda: even(out_of_walk("child", "waveWalk", "child-wave-walk-1", 78, 88, 1.5, 10, 5, (0.0, 9.5), whole={9: 11, 10: 12, 11: 13, 12: 14, 65: 72, 66: 73, 67: 74}), legs=True),
    "child.jump": child_jump,
    "child.dash": lambda: runs.through("child", "dash"),
    "child.dashLong": lambda: runs.through("child", "dashLong", 1),
    "child.runIn": lambda: runs.through("child", "runIn", half="in"),
    "child.runOut": lambda: runs.through("child", "runOut", half="out"),
    "middle.stretch": middle_stretch,
    "middle.dance": middle_dance,
    "middle.jog": lambda: runs.through("middle", "jog", 1),
    "middle.jogLong": lambda: runs.through("middle", "jogLong", 3),
    "middle.runIn": lambda: runs.through("middle", "runIn", half="in"),
    "middle.runOut": lambda: runs.through("middle", "runOut", half="out"),
    "middle.waveWalk": lambda: even(in_step("middle", "waveWalk", "middle-wave-walk-1", 88, 3, (1.6, 3.2), 75, run_out=4, close=jogger.out_of_take,
                                            whole={19: 26, 20: 27, 21: 28, 22: 29, 50: 57, 51: 58, 52: 59, 65: 68, 66: 69, 67: 70, 68: 71})),
    "old.waveWalk": old_wave,
    "old.bow": old_bow,
    "old.backStretch": old_stretch,
    "old.yawn": old_yawn,
    "child.laugh": child_laugh,
    "middle.laugh": middle_laugh,
    "old.laugh": old_laugh,
    "child.enough": child_enough,
    "middle.enough": middle_enough,
    "old.enough": old_enough,
    "middle.yawn": middle_yawn,
    "child.nodOff": child_nods,
    "middle.nodOff": middle_nods,
}

if __name__ == "__main__":
    import finish
    cv2.setNumThreads(2)
    for name in sys.argv[1:] or CLIPS:
        begun = time.time()
        finish.write(CLIPS[name]())
        print(name, round(time.time() - begun, 1), "s", flush=True)
