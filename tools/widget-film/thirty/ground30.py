"""The ground under thirty pictures a second: how far it goes back from picture to picture, and how far beside his place each picture lies, so that the shoe
that stands on it stays where it is.

The ground of the widget is a strip that moves by whole pixels; he is drawn into his picture once and may lie anywhere. So for a stretch of pictures (`Chain`) two
things are sought at once, the way of the ground after each picture and the place of each picture:

- the planted shoe stands still on the ground, on all four roads (`found`, the shoes' moves as tools/drawn-home/road.py follows them from picture to picture and over
  two, three and four, so that no small error adds up over a step);
- the ground goes evenly: no jolt in its speed;
- he sways as he was drawn to and no more: his place bends little.

Least squares, and a move the others contradict (a shoe that swings, taken for the planted one) loses its weight. Lengths here are pixels of the widget, three a point,
unless they say otherwise; `DRAWN` of them make a pixel of the drawings as they are laid on the one canvas (0.48 to a figure unit).
"""
from __future__ import annotations

import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent), str(HERE.parent.parent / "drawn-home")]
import footing  # noqa: E402  (it puts tools/widget-bake and tools/watercolor-art on the path)
import road  # noqa: E402

DRAWN, CANVAS, AT, ROADS = footing.DRAWN, footing.CANVAS, footing.AT, footing.ROADS
#: How far over the ground's line a planted shoe may stand (px of the drawings): the far one is drawn higher on the path.
NEAR = {"child": 17, "middle": 14, "old": 17}
#: What weighs how much: a shoe that slips; a jolt in the ground's speed; a jolt in how his head goes; how far he strays from his middle, and how fast.
SLIP, JOLT, SWAY, STRAY, DRIFT = 1.0, 3.0, 0.6, 0.0008, 0.02


@dataclass
class Chain:
    """Pictures one after the other. `pictures`: on the canvas (bytes, straight). `pace`: how far the ground goes a picture, about (px of the drawings), for
    the search. `offsets`: the places that are known already, by picture. `speeds`: the ground's known ways, by picture. `total`: how far it goes in all,
    from the first picture to the last, where that is given; `closes`: the last picture leads to the first. `taken`: the pictures are one take under one camera, so
    what has to go evenly is the place they are laid at; otherwise it is his head (in a take a raised hand would be taken for it)."""
    age: str
    pictures: list[np.ndarray]
    pace: float
    offsets: dict[int, float] = field(default_factory=dict)
    speeds: dict[int, float] = field(default_factory=dict)
    total: float | None = None
    closes: bool = False
    flies: bool = False
    taken: bool = False
    worst: float = 30
    spans: tuple[int, ...] = (1, 2, 3, 4)
    found: list[road.Match] = field(default_factory=list)
    trust: np.ndarray | None = None
    known: dict[int, float] = field(default_factory=dict)                   # matches whose trust is known already, by their number in `found`

    def believe(self, matches: list[tuple[road.Match, float]], without) -> None:
        """Takes the matches of a loop that is solved already, with what it makes of each, for its pictures in this chain, and leaves out those found here `without` them."""
        self.found = [m for m in self.found if not without(m)]
        self.known = {len(self.found) + k: trust for k, (_, trust) in enumerate(matches)}
        self.found += [m for m, _ in matches]

    def measure(self) -> "Chain":
        gait = road.Gait(near=NEAR[self.age], pace=self.pace, spans=self.spans, worst=self.worst, loops=self.closes, flies=self.flies)
        frames = [p.astype(np.float32) for p in self.pictures]
        self.found = road.matches(frames, AT[1], gait)
        self.found = [m for m in self.found if not self._cane(m)]
        self.way = road.fit(self.found, len(frames), gait)
        return self

    def _cane(self, m: road.Match) -> bool:
        """The older man's cane is narrow: its tip says where it stands, and it stands still like a shoe, but it is lifted and set down at other times."""
        return self.age == "old" and m.width <= 17


def heads(chain: Chain) -> np.ndarray:
    """Where the middle of his head is in each picture (px from his ground point)."""
    if chain.taken:
        return np.zeros(len(chain.pictures))
    return np.array([footing.head_of(p.astype(np.float32)) for p in chain.pictures]) * DRAWN


def curve(age: str, fall: float) -> float:
    return fall / (footing.living.sp.UPRIGHT * footing.living.TALL[age] * footing.clip_bake.PX_PER_UNIT)


def solve(chains: list[Chain], same: list[tuple[tuple[int, int], tuple[int, int]]] = (), totals: list[tuple[list[int], float]] = (), rounds: int = 14,
          weights: tuple[float, float, float, float, float] = (SLIP, JOLT, SWAY, STRAY, DRIFT), sure: bool = False) -> list[tuple[np.ndarray, np.ndarray]]:
    """The offsets and the ground's ways of some chains at once. `same`: pictures (chain, number) that are one and have one place. `totals`: chains whose grounds
    come to a whole together. Gives for each chain its offsets and the ground's way after each picture, real numbers. `sure`: which shoe stands is known already, from a solution in
    which nothing was asked of the ground (`Chain.trust`): so what the shoes and the whole differ by is shared by all pictures, and does not hide where no shoe is believed. There a
    large slip weighs more than many small ones (`press`): eight pictures that slip by half a pixel are not seen, one that slips by four is."""
    slip, jolt, sway, stray, drift = weights
    begin, size = [], 0
    for chain in chains:
        n = len(chain.pictures)
        begin.append((size, size + n))
        size += n + n                                                       # the offsets, then the ways; of an open chain the last way is not used
    head = [heads(chain) for chain in chains]
    offs = [np.zeros(len(chain.pictures)) for chain in chains]
    trust = [chain.trust if sure else np.array([chain.known.get(k, 1.0) for k in range(len(chain.found))]) for chain in chains]
    press = [np.ones(len(chain.found)) for chain in chains]
    rounds = 10 if sure else rounds
    solution = np.zeros(size)

    # The equations are gathered in their normal form: each has a few places only, and a chain of a hundred pictures has some thousand of them.
    fixed, fixed_to = np.zeros((size, size)), np.zeros(size)

    def given(where, factors, value, weight):
        at, line = np.array(where), np.array(factors, float)
        fixed[at[:, None], at] += weight * line[:, None] * line
        fixed_to[at] += weight * value * line

    for c, chain in enumerate(chains):
        n, (o, g) = len(chain.pictures), begin[c]
        steps = n if chain.closes else n - 1
        for k in range(steps if chain.closes else steps - 1):
            given([g + k, g + (k + 1) % n], [-1, 1], 0, jolt * 0.02)
            if chain.closes or k + 2 < steps:
                given([g + k, g + (k + 1) % n, g + (k + 2) % n], [1, -2, 1], 0, jolt)
        for k in range(n if chain.closes else n - 1):
            j = (k + 1) % n
            given([o + k, o + j], [-1, 1], head[c][k] - head[c][j], drift)
            if chain.closes or k + 2 < n:
                i = (k + 2) % n
                given([o + k, o + j, o + i], [1, -2, 1], -(head[c][k] - 2 * head[c][j] + head[c][i]), sway)
        for k in range(n):
            given([o + k], [1], 0, stray)
        for k, value in chain.offsets.items():
            given([o + k], [1], value, 1e6)
        for k, value in chain.speeds.items():
            given([g + k], [1], value, 1e6)
        if not chain.closes:
            given([g + n - 1], [1], 0, 1e3)
        if chain.total is not None:
            given([g + k for k in range(steps)], [1] * steps, chain.total, 1e6)
    for (c, k), (d, j) in same:
        given([begin[c][0] + k, begin[d][0] + j], [1, -1], 0, 1e6)
    for which, total in totals:
        at = [begin[c][1] + k for c in which for k in range(len(chains[c].pictures) - (0 if chains[c].closes else 1))]
        given(at, [1] * len(at), total, 1e6)
    unused = np.diag(fixed) == 0
    fixed[unused, unused] = 1e-9

    # the shoes, a table a chain: where a shoe is in the first picture and in the later one, which two pictures they are, and how many steps of the ground lie between
    shoes = []
    for chain in chains:
        here = np.array([(m.left + m.width / 2 - AT[0]) * DRAWN for m in chain.found])
        shoes.append((here, here - np.array([m.moved * DRAWN for m in chain.found]), np.array([m.first for m in chain.found], int), np.array([m.span for m in chain.found], int),
                      np.array([slip * min(m.width, 60) / 60 / (1 + m.error / 10) ** 2 / m.span for m in chain.found])))

    for turn, least in enumerate(np.geomspace(6, 0.5, rounds)):
        normal, wanted = fixed.copy(), fixed_to.copy()
        for c, chain in enumerate(chains):
            n, (o, g) = len(chain.pictures), begin[c]
            here, there, first, span, sure_of = shoes[c]
            weight, last = sure_of * trust[c] * press[c], (first + span) % n
            for s in np.unique(span):
                these = np.nonzero((span == s) & (weight >= 1e-4))[0]
                places = np.column_stack([o + first[these], o + last[these], *[g + (first[these] + j) % n for j in range(s)]])
                for fall in ROADS.values():
                    k = curve(chain.age, fall)
                    x, y = here[these] + offs[c][first[these]], there[these] + offs[c][last[these]]
                    fx, fy, dx, dy = x / (1 - k * x), y / (1 - k * y), 1 / (1 - k * x) ** 2, 1 / (1 - k * y) ** 2
                    # fx + dx (oa - oa0) - fy - dy (ob - ob0) = the ground's way
                    line = np.column_stack([dx, -dy, *[np.full(len(these), -1.0)] * s])
                    value, w = -(fx - fy) + dx * offs[c][first[these]] - dy * offs[c][last[these]], weight[these] / len(ROADS)
                    np.add.at(normal, (places[:, :, None], places[:, None, :]), w[:, None, None] * line[:, :, None] * line[:, None, :])
                    np.add.at(wanted, places, (w * value)[:, None] * line)
        solution = np.linalg.solve(normal, wanted)
        for c, chain in enumerate(chains):
            n, (o, g) = len(chain.pictures), begin[c]
            offs[c] = solution[o:o + n].copy()
            here, there, first, span, _ = shoes[c]
            gone = np.concatenate([[0.0], np.cumsum(np.tile(solution[g:g + n], 2))])
            off = np.abs(here + offs[c][first] - there - offs[c][(first + span) % n] - (gone[first + span] - gone[first])) / span ** 0.5
            if sure:
                press[c] = np.sqrt(press[c] * np.clip(off ** 2, 0.3, 9))
                continue
            usual = max(float(np.median(off[trust[c] > 0.5])) * 1.5 if (trust[c] > 0.5).any() else 0, least)
            trust[c] = 1 / (1 + (off / (2 * usual)) ** 2) ** 2
            for k, known in chain.known.items():
                trust[c][k] = known
    made = []
    for c, chain in enumerate(chains):
        n, (o, g) = len(chain.pictures), begin[c]
        chain.trust = trust[c]
        made.append((solution[o:o + n].copy(), solution[g:g + n].copy()))
    return made


def whole(ways: np.ndarray, start: float = 0.0) -> np.ndarray:
    """The ground's ways in whole pixels: its place after each picture is the nearest whole one."""
    at = np.round(np.concatenate([[start], start + np.cumsum(ways)]) + 1e-9).astype(int)
    return np.diff(at)


def slips(chain: Chain, offsets: np.ndarray, ways: np.ndarray, fall: float = 0.0, span: int = 1) -> list[tuple[int, float]]:
    """How far the planted shoe slips from a picture to the next (or over `span`), read from the drawings: of the shoes on the ground the one that slips least."""
    n, k = len(chain.pictures), curve(chain.age, fall)
    best: dict[int, tuple[float, float]] = {}
    for m, firm in zip(chain.found, chain.trust if chain.trust is not None else np.ones(len(chain.found))):
        if m.span != span or firm < 0.25:
            continue
        b = (m.first + span) % n
        x = (m.left + m.width / 2 - AT[0]) * DRAWN + offsets[m.first]
        y = (m.left + m.width / 2 - AT[0] - m.moved) * DRAWN + offsets[b]
        off = x / (1 - k * x) - y / (1 - k * y) - sum(ways[(m.first + s) % n] for s in range(span))
        weight = firm * m.width
        if m.first not in best or weight > best[m.first][0]:
            best[m.first] = (weight, off)
    return [(first, off) for first, (_, off) in sorted(best.items())]
