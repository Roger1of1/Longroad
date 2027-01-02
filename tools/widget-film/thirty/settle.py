#!/usr/bin/env python3
"""The ground under the thirty pictures a second, solved from the drawings (ground30.py) and kept in ground.json, which score30.py reads.

    P=/tmp/longroad-widget-bake-venv/bin/python
    $P -I -B tools/widget-film/thirty/settle.py child                   # everything of the child's that there is
    $P -I -B tools/widget-film/thirty/settle.py child stop start jump   # only these

What it finds, in px of the widget (three a point):

- the walk's pictures lie a little beside his place, each as much as he sways, and the ground goes evenly under them;
- a clip out of the walk or into it: how far the ground goes to each of its pictures, whole px, and how far beside his place each lies. It takes over the walk's
  speed and comes to nothing at a rest. Stop and setting-off together are so long that the ground under the walk after a rest lies as it lay before it, give or take whole
  rounds, and so is every act that begins and ends in the walk: the answers to a finger are made for one place of the ground under each step;
- a clip between two rests: the ground stands still, and he sits down where he stands.

The last column it prints is what counts: how far the planted shoe slips from a picture to the next, on average and at the most, on the road where that is largest.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import ground30 as ground  # noqa: E402
import score30 as score  # noqa: E402

#: How far the planted foot goes back a picture in the walk, as it is drawn (px of the drawings): what the search for the shoes begins with.
PACE = {"child": 17.4, "middle": 15.6, "old": 7.9}
#: Pictures of a neighbour that are solved along with a clip, so that its speed is theirs.
BESIDE = 3
#: How far ahead of the place where he stands the ground point of the picture of the seat lies (figure units): his feet go forward when he sits down. Measured on the take.
ASIDE = {"child": 95.9}
SPANS = (1, 2, 3, 4)
#: So many pictures at the end of a stop, or at the beginning of a setting-off, in which both his shoes stand and the ground with them.
STANDS = {"child.stop": 6, "child.start": 1}


def canvas(drawing: score.Drawing) -> np.ndarray:
    """A drawing on the one canvas all are measured on, at 0.48 px to a figure unit."""
    z = score.DRAWN / drawing.px
    picture = Image.open(drawing.file).convert("RGBA").convert("RGBa")
    x, y = drawing.x, drawing.y
    if z != 1:
        size = (max(round(picture.width * z), 1), max(round(picture.height * z), 1))
        x, y = x * size[0] / picture.width, y * size[1] / picture.height
        picture = picture.resize(size, Image.LANCZOS)
    x, y = ground.AT[0] - x, ground.AT[1] - y
    made = picture.transform(ground.CANVAS, Image.AFFINE, (1, 0, -x, 0, 1, -y), Image.BICUBIC)
    return np.asarray(made.convert("RGBA"))


def rounded(values) -> list[float]:
    return [round(float(v), 2) for v in values]


def told(chain: ground.Chain, offsets: np.ndarray, ways: np.ndarray, first: int = 0, last: int | None = None) -> dict:
    """The slips of the planted shoe from picture to picture, on the road where they are largest."""
    made = {"mean": 0.0, "most": 0.0}
    for fall in ground.ROADS.values():
        found = np.array([abs(off) for k, off in ground.slips(chain, offsets, ways, fall) if first <= k and (last is None or k < last)])
        if len(found):
            made = {"mean": max(made["mean"], round(float(found.mean()), 2)), "most": max(made["most"], round(float(found.max()), 2))}
    return made


class Settle:
    def __init__(self, age: str):
        self.age, self.shelf = age, score.Library(age)
        self.table = self.shelf.table or {"walk": None, "rests": {}, "clips": {}}
        self.pace = self.shelf.round / self.shelf.long                      # the ground's, px of the widget a picture

    def laid(self, shots) -> list[np.ndarray]:
        return [canvas(shot.drawing) for shot in shots]

    def walk(self) -> None:
        chain = ground.Chain(self.age, self.laid(self.shelf.walk), PACE[self.age], closes=True, spans=(*SPANS, 6), worst=20).measure()
        chain.speeds = {k: self.pace for k in range(self.shelf.long)}
        (offsets, _), = ground.solve([chain])
        self.table["walk"] = rounded(offsets)
        even = np.diff([score.even(self.shelf.round, self.shelf.long, k) for k in range(self.shelf.long + 1)])
        print(self.age, "walk", told(chain, np.round(offsets, 2), even), flush=True)

    def loop(self, k: int) -> score.Shot:
        return self.shelf.walk[k % self.shelf.long]

    def chain(self, clip: score.Clip, ground_way: float) -> tuple[ground.Chain, int]:
        """A clip with what comes before and after it, and how many pictures stand before its first."""
        before = [self.loop(clip.first - BESIDE + k) for k in range(BESIDE)] if clip.start == "walk" else [self.shelf.rest(clip.start)] * 2
        after = [self.loop(clip.then + k) for k in range(BESIDE)] if clip.end == "walk" else [self.shelf.rest(clip.end)] * 2
        shots = [*before, *clip.shots, *after]
        made = ground.Chain(self.age, self.laid(shots), ground_way, spans=SPANS, worst=26, taken=True).measure()
        walk = self.table["walk"]
        ends = len(shots) - len(after)
        for side, at, first in ((clip.start, 0, clip.first - BESIDE), (clip.end, ends, clip.then)):
            count = len(before) if at == 0 else len(after)
            if side == "walk":
                made.offsets |= {at + k: walk[(first + k) % self.shelf.long] for k in range(count)}
            made.speeds |= {at + k: self.pace if side == "walk" else 0.0 for k in range(count - 1)}
        still = STANDS.get(f"{self.age}.{clip.name}", 0)
        made.speeds |= {(ends - 1 - k if clip.end != "walk" else len(before) - 1 + k): 0.0 for k in range(still)}
        return made, len(before)

    def keep(self, clip: score.Clip, begin: int, offsets: np.ndarray, ways: np.ndarray, whole_sum: int, chain: ground.Chain) -> None:
        """Writes one clip down: whole ways that come to `whole_sum`, offsets, and how well the shoe stands."""
        n = len(clip.shots)
        real = np.concatenate([[0.0], np.cumsum(ways[begin - 1:begin + n])])  # from the neighbour's last picture to its next first
        real += (whole_sum - real[-1]) * np.linspace(0, 1, len(real))
        steps = np.diff(np.rint(real + 1e-9).astype(int))
        self.table["clips"][clip.name] = {"beside": rounded(offsets[begin:begin + n]), "into": [int(v) for v in steps[:n]], "after": int(steps[n])}
        seen = ways.copy()
        seen[begin - 1:begin + n] = steps
        slip = told(chain, np.round(offsets, 2), seen, begin - 1, begin + n)
        level = sorted(((round(off, 1), k - begin) for k, off in ground.slips(chain, np.round(offsets, 2), seen) if begin - 1 <= k < begin + n), key=lambda one: -abs(one[0]))
        print("   the largest slips on the level road, px and after which picture:", level[:6])
        self.table["clips"][clip.name]["slip"] = slip
        jolt = np.abs(np.diff(ways[max(begin - 2, 0):begin + n + 1])).max()
        print(self.age, clip.name, n, "pictures; the ground goes", int(steps.sum()), "px;", "slip", slip, "most change of speed", round(float(jolt), 2), flush=True)

    def ways(self) -> None:
        """The stop and the setting-off together: after a rest his steps fall where they would have fallen."""
        stop, start = self.shelf.clip("stop"), self.shelf.clip("start")
        (a, in_a), (b, in_b) = self.chain(stop, PACE[self.age]), self.chain(start, PACE[self.age])
        rest_a, rest_b = len(a.pictures) - 2, 0
        same = [((0, rest_a), (0, rest_a + 1)), ((0, rest_a), (1, 0)), ((0, rest_a), (1, 1))]
        solved = ground.solve([a, b], same)
        free = self.part(solved[0][1], in_a, stop) + self.part(solved[1][1], in_b, start)
        need = score.even(self.shelf.round, self.shelf.long, start.then) - score.even(self.shelf.round, self.shelf.long, stop.first - 1)
        need += round((free - need) / self.shelf.round) * self.shelf.round
        extra = 2 * (BESIDE - 1) * self.pace
        solved = ground.solve([a, b], same, [([0, 1], need + extra)])
        print(self.age, "stop and start: the shoes say", round(free, 1), "px, the ground goes", need, flush=True)
        first = int(round(self.part(solved[0][1], in_a, stop)))
        self.table["rests"]["stand"] = round(float(solved[0][0][rest_a]), 2)
        self.keep(stop, in_a, *solved[0], first, a)
        self.keep(start, in_b, *solved[1], need - first, b)
        for word in [word for word, own in self.table["clips"].items() if not own["after"] and not any(own["into"])]:
            self.still(word)                                                # what he does at a rest goes along with the place he stands at

    @staticmethod
    def part(ways: np.ndarray, begin: int, clip: score.Clip) -> float:
        return float(ways[begin - 1:begin + len(clip.shots)].sum())

    def act(self, word: str) -> None:
        """A clip that begins and ends in the walk."""
        clip = self.shelf.clip(word)
        chain, begin = self.chain(clip, PACE[self.age])
        (offsets, ways), = ground.solve([chain])
        free = self.part(ways, begin, clip)
        need = score.even(self.shelf.round, self.shelf.long, clip.then) - score.even(self.shelf.round, self.shelf.long, clip.first - 1)
        need += round((free - need) / self.shelf.round) * self.shelf.round
        chain.total = need + 2 * (BESIDE - 1) * self.pace
        (offsets, ways), = ground.solve([chain])
        print(self.age, word, "the shoes say", round(free, 1), "px, the ground goes", need, flush=True)
        self.keep(clip, begin, offsets, ways, need, chain)

    def still(self, word: str) -> None:
        """A clip between two rests, on a ground that stands still."""
        clip = self.shelf.clip(word)
        n, stand = len(clip.shots), self.table["rests"]["stand"]
        if "seat" in (clip.start, clip.end) and self.age in ASIDE:
            self.table["rests"]["seat"] = round(stand + ASIDE[self.age] * score.WIDGET, 2)
        here = stand if "stand" in (clip.start, clip.end) else self.table["rests"]["seat"]
        self.table["clips"][word] = {"beside": [here] * n, "into": [0] * n, "after": 0}
        print(self.age, word, n, "pictures on a ground that stands still", flush=True)

    def all(self, words: list[str]) -> None:
        every = [p.name.partition(".")[2] for p in sorted(score.CLIPS.glob(f"{self.age}.*")) if (p / "build.json").is_file()]
        words = words or ["walk", *every]
        for word in words:                                                  # a clip may have another number of pictures now than when its ground was solved
            self.table["clips"].pop(word, None)
        self.shelf.table = self.table
        if "walk" in words or not self.table["walk"]:
            self.walk()
            self.write()
        if {"stop", "start"} & set(words):
            for word in ("stop", "start"):
                self.table["clips"].pop(word, None)
            self.ways()
            self.write()
        for word in words:
            if word in ("walk", "stop", "start"):
                continue
            clip = self.shelf.clip(word)
            if clip.walks:
                self.act(word)
            elif "walk" not in (clip.start, clip.end):
                self.still(word)
            self.write()

    def write(self) -> None:
        """Into ground.json, and the shelf reads it again."""
        whole = json.loads(score.GROUND.read_text(encoding="utf-8")) if score.GROUND.is_file() else {}
        whole[self.age] = self.table
        lines = ["{"]
        for a, age in enumerate(whole):
            table = whole[age]
            lines += [f' "{age}": {{', f'  "walk": {json.dumps(table["walk"])},', f'  "rests": {json.dumps(table["rests"])},', '  "clips": {']
            words = list(table["clips"])
            for w, word in enumerate(words):
                lines.append(f'   "{word}": {json.dumps(table["clips"][word])}{"," if w < len(words) - 1 else ""}')
            lines += ["  }", " }" + ("," if a < len(whole) - 1 else "")]
        score.GROUND.write_text("\n".join([*lines, "}"]) + "\n", encoding="utf-8")
        self.shelf = score.Library(self.age)


if __name__ == "__main__":
    Settle(sys.argv[1]).all(sys.argv[2:])
