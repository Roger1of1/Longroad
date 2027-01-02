#!/usr/bin/env python3
"""Where his shoes stand: how far the road goes back from each drawn picture of a walk, a stop and a setting-off to the next, and the whole
pixels by which each picture sits beside his place so that an even ground takes the planted shoe along (docs/handoffs/widget-film.md).

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/footing.py            # the faults against the drawings (exit 1), or the numbers
    $P -I -B tools/widget-film/footing.py --write    # takes the holds and the heads from the drawings again, and solves again

`footing.json` is the table. Its `road` was measured on 1 January 2027 from every drawing there is of a way, also those the film leaves
out (tools/drawn-home/road.py had taken a swinging shoe for the planted one in the grown-up's setting-off, 15 % too short): the back and the
front edge of each run of ink on the ground, followed from drawing to drawing where they stay on one spot of it, and a smooth way where no
shoe says anything. This file holds the same edges against the table (`slides`).

The ground of the film moves by whole pixels and evenly: 24, 21 and 10 a tenth of a second. A drawn body does not; it goes a little faster
over the planted foot than between two feet. So a picture lies some pixels before or behind his place (`offset`), the natural sway of a walk,
and the planted shoe stays where it is on the ground. What is left, because a round must be a whole number of pixels, lies where no shoe is
planted: between two feet.

Lengths in the table: `road` in pixels of the drawings (0.48 a figure unit); `offset`, `ground` and `head` in pixels of the widget, 170 points
high at three pixels a point (0.21 a unit).
"""
from __future__ import annotations

import argparse
import json
import sys
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
sys.path[:0] = [str(TOOLS / "widget-bake"), str(TOOLS / "drawn-home")]
import clip_bake  # noqa: E402
import life  # noqa: E402
import road  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

TABLE = HERE / "footing.json"
AGES = ("child", "middle", "old")
WAYS = ("stop", "start")
#: Pixels of the widget for one of the drawings.
DRAWN = clip_bake.PX_PER_UNIT / life.PACK_PX_PER_UNIT
#: The canvas all drawings are laid on, and his ground point there (px of the drawings).
CANVAS, AT = (760, 780), (380, 740)
#: How near the ground a shoe's ink counts (px of the drawings): the far foot stands 14 px higher on the path than the near one.
NEAR = {"child": 20, "middle": 16, "old": 16}
#: How much a planted shoe may slide from a picture to the next (px of the widget: half a point), and what the solver may ask of a step with none.
SLIDE, FREE_SLIDE = 1.5, 2.0
#: The solver's weights: a step between two feet, a bend of the ground's pace, a bend and a drift of his head on the screen, its distance from
#: the middle.
FREE, GROUND_BEND, HEAD_BEND, HEAD_DRIFT, HEAD_PLACE = 0.1, 1.0, 0.03, 0.1, 0.002


# ---------------------------------------------------------------------------------------------------------------------------
# The drawings

@lru_cache(1)
def drawings() -> clip_bake.Drawings:
    return clip_bake.Drawings()


@lru_cache(64)
def laid(pack: str, frame: int | str) -> np.ndarray:
    """A drawing on the one canvas, his ground point at `AT`."""
    picture = life.Picture(pack, frame)
    ground, drawn = drawings().ground(picture), drawings().frame(picture)
    x, y = AT[0] - ground.x, AT[1] - ground.y
    if float(x).is_integer() and float(y).is_integer():
        sheet = Image.new("RGBA", CANVAS)
        sheet.paste(drawn, (int(x), int(y)))
    else:
        sheet = drawn.convert("RGBa").transform(CANVAS, Image.AFFINE, (1, 0, -x, 0, 1, -y), Image.BICUBIC).convert("RGBA")
    return np.asarray(sheet, np.float32)


def head_of(picture: np.ndarray) -> float:
    """Where the middle of his head is, from his ground point."""
    cover = picture[..., 3] / 255
    top = int(np.flatnonzero(cover.max(axis=1) > 0.5)[0])
    band = cover[top:int(top + 0.13 * (AT[1] - top))]
    return float((band.sum(0) * np.arange(band.shape[1])).sum() / band.sum()) - AT[0]


@dataclass(frozen=True)
class Edge:
    """The back (`heel`) or the front (`toe`) edge of a run of ink on the ground: across from his ground point, and how high its sole is."""
    kind: str
    x: float
    up: int


def edges(picture: np.ndarray, age: str) -> list[Edge]:
    """The edges of the shoes on the ground. The older man's cane, as narrow forty pixels up as at its tip, is no shoe, and of his
    clothes only the dark ink counts: his light coat reaches down between them."""
    near, whole = NEAR[age], picture[..., 3] / 255
    cover = whole
    if age == "old":
        r, g, b, alpha = (picture[..., i] for i in range(4))
        cover = np.where((np.maximum(np.maximum(r, g), b) < 125) & (r - b < 40), alpha, 0) / 255
    found = []
    for left, right in road.shoes(cover, AT[1], near):
        if right - left <= 17:
            rows = [np.flatnonzero(whole[AT[1] - up, max(left - 24, 0):right + 24] > 0.5) for up in (34, 44, 54)]
            if all(len(row) and row.max() - row.min() <= 20 for row in rows):
                continue
        for kind, (a, b) in (("heel", (left, min(left + 16, right))), ("toe", (max(left, right - 16), right))):
            rows = np.flatnonzero((cover[AT[1] - near - 6:AT[1] + 5, a:b] > 0.5).any(axis=1))
            if not len(rows):
                continue
            low = AT[1] - near - 6 + int(rows.max())
            sole = cover[low - 5:low - 1]
            column = sole.mean(axis=0)
            if kind == "heel":
                start = max(left - 12, 0)
                inked = np.flatnonzero((sole[:, start:right] > 0.5).any(axis=0))
                if not len(inked):
                    continue
                at = start + int(inked.min())
                x = at + 1 - float(np.clip(column[at - 1:at + 2], 0, 1).sum() - 1)
            else:
                inked = np.flatnonzero((sole[:, left:right + 12] > 0.5).any(axis=0))
                if not len(inked):
                    continue
                at = left + int(inked.max())
                x = at + float(np.clip(column[at - 1:at + 2], 0, 1).sum() - 1)
            found.append(Edge(kind, x - AT[0], AT[1] - low))
    return found


def held(one: list[Edge], other: list[Edge], way: float, within: float) -> list[tuple[Edge, Edge]]:
    """The edges that are on the same spot of the ground in both pictures, when it goes back `way` px between them."""
    return [(a, b) for a in one for b in other if a.kind == b.kind and abs(a.x - b.x - way) <= within]


# ---------------------------------------------------------------------------------------------------------------------------
# The table

@dataclass
class Step:
    """One picture of a take and what follows it until the next: `road` px of the drawings; `hold`, how much a shoe is planted over that step
    (1, 0.4 while it turns on its heel or its toe, 0.1 between two feet); `head`, where his head is; `offset`, where the picture sits;
    `ground`, how far the ground goes back."""
    name: str
    road: float
    hold: float = FREE
    head: float = 0
    offset: int = 0
    ground: int = 0


@dataclass
class Age:
    """One age's walk and ways. `packs`: the folder of each word a picture's name begins with; `pace`: the ground's px a tenth in the walk;
    `rounds`: of the walk's road, those that a stop and a setting-off take together; `strip`: the ground's length in px."""
    age: str
    packs: dict[str, str]
    pace: int
    rounds: int
    strip: int
    takes: dict[str, list[Step]] = field(default_factory=dict)

    @property
    def round(self) -> int:
        """The walk's road in px."""
        return self.pace * len(self.takes["walk"])

    def picture(self, name: str) -> life.Picture:
        """The drawing a name means: `walk.09` the walk's drawing 9, `stand` the standing rest."""
        word, _, frame = name.partition(".")
        pack = self.packs[word]
        if frame:
            return life.Picture(pack, int(frame))
        folder, drawing = pack.split("#")
        return life.Picture(folder, int(drawing) if drawing.isdigit() else drawing)

    def offsets(self) -> dict[str, int]:
        """Each picture's offset by its name. A picture is in a font once, so it has one wherever it comes."""
        found: dict[str, int] = {}
        for take in self.takes.values():
            for step in take:
                if found.setdefault(step.name, step.offset) != step.offset:
                    raise ValueError(f"{self.age}: {step.name} has two offsets")
        return found


def read(path: Path = TABLE) -> dict[str, Age]:
    table = json.loads(path.read_text(encoding="utf-8"))
    return {age: Age(age, row["packs"], row["pace"], row["rounds"], row["strip"],
                     {name: [Step(*step) for step in take] for name, take in row["takes"].items()})
            for age, row in table["ages"].items()}


def write(ages: dict[str, Age], path: Path = TABLE) -> None:
    note = json.loads(path.read_text(encoding="utf-8"))["note"] if path.exists() else ""
    lines = ["{", ' "format": "longroad-footing", "version": 1,', f' "note": {json.dumps(note)},', ' "ages": {']
    for a, row in enumerate(ages.values()):
        lines.append(f'  "{row.age}": {{"pace": {row.pace}, "rounds": {row.rounds}, "strip": {row.strip},')
        lines.append(f'   "packs": {json.dumps(row.packs)},')
        lines.append('   "takes": {')
        for t, (name, take) in enumerate(row.takes.items()):
            steps = [json.dumps([s.name, round(s.road, 1), s.hold, round(s.head, 1), int(s.offset), int(s.ground)]) for s in take]
            lines.append(f'    "{name}": [')
            lines += ["     " + ", ".join(steps[i:i + 4]) + ("," if i + 4 < len(steps) else "") for i in range(0, len(steps), 4)]
            lines.append("    ]" + ("," if t + 1 < len(row.takes) else ""))
        lines.append("   }}" + ("," if a + 1 < len(ages) else ""))
    path.write_text("\n".join([*lines, " }", "}"]) + "\n", encoding="utf-8")


def measure(row: Age) -> None:
    """Takes each step's `hold` and each picture's `head` from the drawings."""
    for name, take in row.takes.items():
        pictures = [laid(*_of(row.picture(step.name))) for step in take]
        found = [edges(picture, row.age) for picture in pictures]
        for n, step in enumerate(take):
            step.head = head_of(pictures[n]) * DRAWN
            after = found[(n + 1) % len(take)] if name == "walk" or n + 1 < len(take) else []
            pairs = held(found[n], after, step.road, 1.2 / DRAWN)
            step.hold = 1.0 if any(abs(a.up - b.up) <= 3 for a, b in pairs) else 0.4 if pairs else FREE


def _of(picture: life.Picture) -> tuple[str, int | str]:
    return picture.pack, picture.frame


# ---------------------------------------------------------------------------------------------------------------------------
# Whole pixels

def cost_of(slide: float, hold: float) -> float:
    most = SLIDE if hold > FREE else FREE_SLIDE
    return hold * slide ** 2 + (30 * (abs(slide) - most) ** 2 if abs(slide) > most else 0)


def solve_walk(row: Age, reach: int = 4) -> None:
    """The walk's offsets over its even ground: the best whole pixels there are, going round."""
    take = row.takes["walk"]
    n, way = len(take), np.array([step.road * DRAWN for step in take])
    even = np.concatenate([[0], np.cumsum(way - way.sum() / n)])[:n]
    middles = np.round(even - even.mean()).astype(int)
    rooms = [range(m - reach, m + reach + 1) for m in middles]

    def slide(k: int, a: int, b: int) -> float:
        return cost_of(way[k] - row.pace - (b - a), take[k].hold)

    best: tuple[float, list[int]] = (np.inf, [])
    for first in rooms[0]:
        for second in rooms[1]:
            begun = slide(0, first, second)
            if begun > 40:
                continue
            paths = {(first, second): (begun, [first, second])}
            for k in range(1, n + 1):
                goal = rooms[k + 1] if k < n - 1 else [first] if k == n - 1 else [second]
                nxt: dict = {}
                for (a, b), (spent, path) in paths.items():
                    for c in goal:
                        bend = take[(k + 1) % n].head + c - 2 * (take[k % n].head + b) + take[k - 1].head + a
                        now = spent + HEAD_BEND * bend ** 2 + (slide(k, b, c) if k < n else 0)
                        if (b, c) not in nxt or now < nxt[b, c][0]:
                            nxt[b, c] = (now, [*path, c])
                paths = nxt
            spent, path = paths[first, second]
            spent += 1e-4 * sum(x * x for x in path[:n])
            if spent < best[0] - 1e-9:
                best = (spent, path[:n])
    for step, offset in zip(take, best[1]):
        step.offset, step.ground = int(offset), row.pace


def solve_ways(row: Age) -> None:
    """The stop's and the setting-off's ground and offsets, both at once: together they take `rounds` of the walk's road, so that the ground
    is back in its place at the next stand. First in real numbers (least squares), then in whole pixels."""
    walk = {step.name: step.offset for step in row.takes["walk"]}
    takes = [row.takes[name] for name in WAYS]
    steps = [len(take) - 1 for take in takes]
    speeds = [0, steps[0]]
    places = [sum(steps), sum(steps) + steps[0] + 1]
    size, rows, wanted = sum(steps) + sum(steps) + 2, [], []

    def ask(pairs: list[tuple[int, float]], value: float, weight: float) -> None:
        line = np.zeros(size)
        for at, factor in pairs:
            line[at] += factor
        rows.append(line * weight ** 0.5)
        wanted.append(value * weight ** 0.5)

    for q, take in enumerate(takes):
        v, s, n = speeds[q], places[q], steps[q]
        ends = (row.pace, 0) if q == 0 else (0, row.pace)
        for k in range(n):
            way = take[k].road * DRAWN
            ask([(v + k, 1), (s + k + 1, 1), (s + k, -1)], way, take[k].hold * (4 if way < 1.1 else 1))
            ask([(s + k + 1, 1), (s + k, -1)], take[k].head - take[k + 1].head, HEAD_DRIFT)
        for k in range(-1, n + 1):
            trio = ((k - 1, 1), (k, -2), (k + 1, 1))
            known = sum(factor * (ends[0] if at < 0 else ends[1]) for at, factor in trio if not 0 <= at < n)
            ask([(v + at, factor) for at, factor in trio if 0 <= at < n], -known, GROUND_BEND)
        for k in range(1, n):
            ask([(s + k - 1, 1), (s + k, -2), (s + k + 1, 1)], -(take[k - 1].head - 2 * take[k].head + take[k + 1].head), HEAD_BEND)
        for k in range(n + 1):
            ask([(s + k, 1)], 8 - take[k].head, HEAD_PLACE)
            if take[k].name in walk:
                ask([(s + k, 1)], walk[take[k].name], 1e6)
    ask([(places[0] + steps[0], 1), (places[1], -1)], 0, 1e6)
    whole = row.rounds * row.round
    ask([(at, 1) for at in range(sum(steps))], whole, 1e6)
    real = np.linalg.lstsq(np.array(rows), np.array(wanted), rcond=None)[0]
    stand = round(real[places[0] + steps[0]])
    stop = round(real[:steps[0]].sum())
    for q, take in enumerate(takes):
        ground = whole_pace(real[speeds[q]:speeds[q] + steps[q]], stop if q == 0 else whole - stop)
        offsets = place(take, ground, real[places[q]:places[q] + steps[q] + 1], {**walk, "stand": stand})
        for step, offset, pace in zip(take, offsets, [*ground, 0]):
            step.offset, step.ground = int(offset), int(pace)


def whole_pace(real: np.ndarray, whole: int) -> np.ndarray:
    """Whole speeds near the real ones that come to `whole`."""
    real = np.maximum(real, 0)
    found = np.round(real).astype(int)
    while found.sum() != whole:
        one = 1 if found.sum() < whole else -1
        _, at = min((abs(found[k] + one - real[k]) - abs(found[k] - real[k]), k) for k in range(len(found)) if found[k] + one >= 0)
        found[at] += one
    return found


def place(take: list[Step], ground: np.ndarray, real: np.ndarray, known: dict[str, int], reach: int = 3) -> list[int]:
    """The offsets of a way's pictures over its whole ground; `known`: those of the walk and of the stand."""
    rooms = [[known[step.name]] if step.name in known else range(round(at) - reach, round(at) + reach + 1) for step, at in zip(take, real)]

    def slide(k: int, a: int, b: int) -> float:
        way = take[k].road * DRAWN
        return (4 if way < 1.1 else 1) * cost_of(way - ground[k] - (b - a), take[k].hold)

    paths = {(a, b): (slide(0, a, b), [a, b]) for a in rooms[0] for b in rooms[1]}
    for k in range(1, len(take) - 1):
        nxt: dict = {}
        for (a, b), (spent, path) in paths.items():
            for c in rooms[k + 1]:
                bend = take[k + 1].head + c - 2 * (take[k].head + b) + take[k - 1].head + a
                now = spent + slide(k, b, c) + HEAD_BEND * bend ** 2
                if (b, c) not in nxt or now < nxt[b, c][0]:
                    nxt[b, c] = (now, [*path, c])
        paths = nxt
    return min(paths.values(), key=lambda one: one[0])[1]


# ---------------------------------------------------------------------------------------------------------------------------
# The check

def slides(row: Age, name: str) -> list[tuple[str, str, float | None, float]]:
    """What each step of a take does to the shoe that is on the ground over it, read from the drawings: [(from, to, slide, by the table)]
    in px of the widget on a level road. Of a foot that rolls only one edge stays, so the edge that moves least is the planted one; the slide
    is None where no edge is within three pixels of its place."""
    take = row.takes[name]
    closes = name == "walk"
    found = [edges(laid(*_of(row.picture(step.name))), row.age) for step in take]
    result = []
    for n in range(len(take) if closes else len(take) - 1):
        here, then = take[n], take[(n + 1) % len(take)]
        pairs = held(found[n], found[(n + 1) % len(take)], here.road, 3 / DRAWN)
        moved = then.offset - here.offset + here.ground
        seen = min(((a.x - b.x) * DRAWN - moved for a, b in pairs), key=abs, default=None)
        result.append((here.name, then.name, seen, here.road * DRAWN - moved))
    return result


def faults(ages: dict[str, Age]) -> list[str]:
    wrong = []
    for row in ages.values():
        if row.strip % row.round:
            wrong.append(f"{row.age}: the strip of {row.strip} px is no whole number of rounds of {row.round}")
        whole = sum(step.ground for name in WAYS for step in row.takes[name])
        if whole != row.rounds * row.round:
            wrong.append(f"{row.age}: a stop and a setting-off take {whole} px, not {row.rounds} rounds of {row.round}")
        try:
            row.offsets()
        except ValueError as error:
            wrong.append(str(error))
        for name in row.takes:
            for step, (here, then, seen, by_table) in zip(row.takes[name], slides(row, name)):
                if step.hold > FREE and (abs(by_table) > SLIDE or seen is None or abs(seen) > SLIDE + 0.5):
                    wrong.append(f"{row.age}.{name}: the planted shoe slides {by_table if seen is None else seen:+.1f} px from {here} to {then}")
                elif abs(by_table) > FREE_SLIDE + 0.1:
                    wrong.append(f"{row.age}.{name}: {by_table:+.1f} px between two feet, from {here} to {then}")
    return wrong


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args(argv)
    ages = read()
    if args.write:
        for row in ages.values():
            measure(row)
            solve_walk(row)
            solve_ways(row)
        write(ages)
        ages = read()
    for row in ages.values():
        print(f"{row.age}: {row.round} px a round, {row.rounds} rounds for a stop and a setting-off, a strip of {row.strip}")
        for name, take in row.takes.items():
            found = slides(row, name)
            seen = [abs(one[2]) for step, one in zip(take, found) if step.hold > FREE and one[2] is not None]
            on, off = ([abs(one[3]) for step, one in zip(take, found) if (step.hold > FREE) == want] for want in (True, False))
            print(f"  {name}: {len(found)} tenths, the ground {[step.ground for step in take[:len(found)]]}\n"
                  f"    offsets {[step.offset for step in take]}\n"
                  f"    the planted shoe slides {max(seen):.1f} px at the most ({np.mean(seen):.1f} on average, {len(seen)} steps read); "
                  f"by the table {max(on):.1f}, between two feet {max(off, default=0):.1f}")
    wrong = faults(ages)
    for one in wrong:
        print("FAIL:", one)
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
