#!/usr/bin/env python3
"""What the eye misses in single pictures of the one film (docs/plans/2027-01-01-widget-film.md, section 8), measured on the drawings and the score.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/check.py                       # everything (about three minutes); exit 1 if anything is wrong
    $P -I -B tools/widget-film/check.py --clip old lookFar    # one clip, step by step

- **The shoes.** A planted shoe goes back with the ground and with nothing else: in the walk, the stop and the setting-off on all four roads
  (footing.py), in a short stop that has a ground of its own, out of the walk and out of every run, and in every other clip, where most of them stand on the spot.
- **The ground's pace.** Even in the walk, to a pixel; a smooth curve in a stop and a setting-off.
- **The seams, by parts.** How much of him is new from one tenth to the next, his head, his arms, his hands with the cane and his legs each for itself:
  over the whole picture two walking legs hide a hand that jumps. New is ink with nothing like it near by in the picture before, so a part that moves
  on with ease counts little, however far all of him goes. What stands out against the steps beside it is a cut, or a movement that begins or ends
  too hard. Each such step is mended, or looked at and written down with what it is (`LOOKED`).
- **Stillness.** Where he stands for something, hardly a second passes in which nothing moves; and who has run stands straight for half a second at the most before he bends.
- **The pages** keep the rules (rules.py), and the moving strip covers the cut one under it.
"""
from __future__ import annotations

import argparse
import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import footing  # noqa: E402
import chapters  # noqa: E402
import rules  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

import numpy as np  # noqa: E402

import life  # noqa: E402  (footing.py puts tools/widget-bake on the path)

#: The ground's px a tenth may change by so much from one tenth to the next in the walk, and the change itself by so much in a stop or a setting-off.
EVEN, BEND = 1, 2
#: How far a shoe may slide from a tenth to the next in a clip on the spot, px of the widget; how much more than the walk itself in an act of the walk; and on a hill how
#: much more than the walk may there, in an act and in a run.
STILL, MORE, ON_A_HILL = 1.8, 0.3, (0.2, 0.4)
#: A picture whose lowest sole is higher than so many px of the drawing is one in the air.
LIFTED = 5

# ---------------------------------------------------------------------------------------------------------------------------
# The seams

#: The drawings in cells of so many of their pixels, how far off a like one may have been (cells), and how much colour makes it another one.
CELL, FAR, APART = 4, 3, 44
#: The parts of him, as shares of his standing height over the ground.
PARTS = {"head": (0.70, 1.10), "arms": (0.44, 0.70), "hands": (0.20, 0.44), "legs": (-0.05, 0.20)}
#: A step stands out if so many cells are new or gone in a part, and so many times as many as in the second largest of the steps beside it, this many on
#: either side.
LEAST, TIMES, BESIDE = {"head": 60, "arms": 120, "hands": 150, "legs": 500}, 2.2, 4
#: A fast clip hides a cut from that. So a step stands out, too, with so many cells, if it is so many times as large as the third largest of its clip: a
#: clip has two ends at which something may be joined on.
MUCH, OF_ALL = {"head": 300, "arms": 700, "hands": 700, "legs": 1500}, 1.2
#: So many cells come or go at the least in a tenth in which one sees him move; and for so many tenths, all in all, he may stand without that between two things. A reader
#: without words (1 January 2027) took a second of it for a picture that had stuck, and that is what Roger had seen on his phone.
SEEN, HUSH = 25, 8
#: With fewer cells than this beside the standing picture a picture looks the same as it. So he may stand like a post after a run, or after a finger, and the older man before
#: what he does, for so many tenths at the most, the three in which a finger finds him and all the others together (another reader, the same evening).
ALIKE, POST = 100, 5


@lru_cache(128)
def cells(pack: str, frame: int | str, shift: int) -> np.ndarray:
    """A drawing in cells, premultiplied, moved `shift` of its pixels to the right."""
    art = footing.laid(pack, frame)
    art = np.concatenate([art[..., :3] * (art[..., 3:] / 255), art[..., 3:]], axis=-1)
    art = np.roll(art, shift, axis=1)
    high, wide = (side // CELL * CELL for side in art.shape[:2])
    return art[:high, :wide].reshape(high // CELL, CELL, wide // CELL, CELL, 4).mean(axis=(1, 3))


def fresh(now: np.ndarray, before: np.ndarray) -> np.ndarray:
    """The cells of `now` without one like them near by in `before`."""
    inked = np.argwhere((now[..., 3] > 0) | (before[..., 3] > 0))
    found = np.zeros(now.shape[:2], bool)
    if not len(inked):
        return found
    (top, left), (bottom, right) = np.maximum(inked.min(axis=0) - FAR, FAR), inked.max(axis=0) + FAR + 1
    part = now[top:bottom, left:right]
    best = np.full(part.shape[:2], 1e9)
    for down in range(-FAR, FAR + 1):
        for across in range(-FAR, FAR + 1):
            if down * down + across * across <= FAR * FAR + 1:
                other = before[top + down:bottom + down, left + across:right + across]
                fits = np.full(part.shape, 1e9)
                fits[:other.shape[0], :other.shape[1]] = other
                best = np.minimum(best, np.abs(part - fits).max(axis=-1))
    found[top:bottom, left:right] = best > APART
    return found


@lru_cache(None)
def rows_of(age: str) -> dict[str, np.ndarray]:
    """Which rows of cells belong to which part of him."""
    tall = footing.living.TALL[age] * life.PACK_PX_PER_UNIT
    rows = (footing.AT[1] - (np.arange(footing.CANVAS[1] // CELL) + 0.5) * CELL) / tall
    return {name: (rows >= low) & (rows < high) for name, (low, high) in PARTS.items()}


@lru_cache(None)
def changed(age: str, one: score.Shot, other: score.Shot) -> tuple[int, ...]:
    """How many cells come or go between two pictures, for each part of him."""
    if (one.pack, one.frame, one.offset) == (other.pack, other.frame, other.offset):
        return (0,) * len(PARTS)
    a, b = (cells(shot.pack, shot.frame, round(shot.offset / footing.DRAWN)) for shot in (one, other))
    new, gone = fresh(b, a), fresh(a, b)
    return tuple(int(new[rows].sum() + gone[rows].sum()) for rows in rows_of(age).values())


@dataclass(frozen=True)
class Jump:
    """A step that stands out: the part of him, the picture it goes from and to, how many cells, and how many in the steps beside it."""
    part: str
    one: str
    other: str
    cells: int
    beside: int

    def __str__(self) -> str:
        return f"{self.one} > {self.other}: {self.part} {self.cells} (beside it {self.beside})"


def jumps(age: str, shots: list[score.Shot], closes: bool = False, around: tuple[list, list] = ((), ())) -> list[Jump]:
    """The steps of a row of pictures that stand out against those beside them. `closes`: the last goes over into the first; otherwise `around` has the
    pictures shown before the first and after the last (nothing: he rests there)."""
    steps = [*shots, shots[0]] if closes else shots
    pairs = list(zip(steps, steps[1:]))
    rows = np.array([changed(age, *pair) for pair in pairs], float)
    if closes:
        ends = rows[-BESIDE:], rows[:BESIDE]
    else:
        rests = np.zeros((BESIDE, len(PARTS)))
        ends = [np.array([changed(age, *pair) for pair in zip(beside, beside[1:])], float) if len(beside) > 1 else rests for beside in around]
    whole, first = np.concatenate([ends[0], rows, ends[1]]), len(ends[0])
    third = np.sort(rows, axis=0)[-min(3, len(rows))]
    found = []
    for n, (one, other) in enumerate(pairs):
        at = first + n
        for p, part in enumerate(PARTS):
            near = np.sort(np.concatenate([whole[max(at - BESIDE, 0):at, p], whole[at + 1:at + 1 + BESIDE, p]]))
            beside, now = near[-2] if len(near) > 1 else 0, whole[at, p]
            if now > LEAST[part] and now > TIMES * max(beside, 1) or now > MUCH[part] and now > OF_ALL * third[p]:
                found.append(Jump(part, one.name, other.name, int(now), int(beside)))
    return found


def round_him(age: str, posture: str, phase: int, before: bool) -> list[score.Shot]:
    """The pictures before or after a clip that begins or ends in `posture`, nearest to it included: steps of the walk or the run, or none."""
    shelf = score.library(age)
    if posture not in ("walk", "run", "faceWalk"):
        return []
    loop = shelf.clip(posture).shots
    places = range(phase - BESIDE, phase + 1) if before else range(phase, phase + BESIDE + 1)
    return [loop[k % len(loop)] for k in places]


def of_clip(age: str, word: str) -> list[Jump]:
    clip, walk = score.library(age).clip(word), score.library(age).clip("walk")
    if clip.start == clip.end == word:
        return jumps(age, list(clip.shots), closes=True)
    shots = [*clip.shots, clip.last]
    found = jumps(age, shots, around=(round_him(age, clip.start, clip.first, True), round_him(age, clip.end, clip.first, False)))
    steps = {walk.shots[k - 1].name: k - 1 for k in range(1, len(walk.shots) + 1)}

    def own(jump: Jump) -> int:
        """What the walk itself does in this step, where the clip goes its steps."""
        at = next(k for k, (one, other) in enumerate(zip(shots, shots[1:])) if (one.name, other.name) == (jump.one, jump.other))
        if clip.walks and not clip.paced:
            first = clip.first + at
        elif jump.one in steps and jump.other == walk.shots[(steps[jump.one] + 1) % len(walk.shots)].name:
            first = steps[jump.one]
        else:
            return 0
        return changed(age, *(walk.shots[(first + k) % len(walk.shots)] for k in (0, 1)))[list(PARTS).index(jump.part)]

    return [jump for jump in found if jump.cells > 1.1 * own(jump)]


# ---------------------------------------------------------------------------------------------------------------------------
# The shoes and the ground

def shoes(age: str, shots: list[score.Shot], ground: list[int], fall: float = 0) -> list[float | None]:
    """For each step of a row of pictures how far the shoe that stands slides over the ground, px of the widget; None where no edge of a shoe is
    within three pixels of where the ground takes it."""
    found = [footing.edges(footing.laid(shot.pack, shot.frame), age) for shot in shots]
    result = []
    for n, (one, other) in enumerate(zip(shots, shots[1:])):
        way = (ground[n] + other.offset - one.offset) / footing.DRAWN
        pairs = footing.held(found[n], found[n + 1], way, 3 / footing.DRAWN)
        slid = [footing.bent(age, fall, round(a.x * footing.DRAWN + one.offset, 3)) - footing.bent(age, fall, round(b.x * footing.DRAWN + other.offset, 3)) - ground[n]
                for a, b in pairs]
        result.append(min(slid, key=abs, default=None))
    return result


def uneven(made: score.Film) -> list[str]:
    """Where the ground of a film does not run evenly in the walk or smoothly into it and out of it."""
    shelf, wrong, whole = score.library(made.age), [], len(made)
    who = f"{made.age}.{made.channel}"
    own = np.zeros(whole, bool)                                    # an act with a pace of its own (the dash): its shoes say whether that is right
    way = np.zeros(whole, bool)
    for part in made.parts:
        where = slice(part.at, part.at + part.long)
        own[where] = part.walks and shelf.clip(part.name).paced
        way[where] = part.kind != "walk" and not part.walks
    speeds = np.array(made.speeds)
    change = np.roll(speeds, -1) - speeds
    for n in range(whole):
        then = (n + 1) % whole
        if own[n] or own[then] or n in made.ends:
            continue
        if not way[n] and not way[then] and abs(change[n]) > EVEN:
            wrong.append(f"{who}: the ground goes from {speeds[n]} to {speeds[then]} px a tenth in the walk ({score.at(n)})")
        before = (n - 1) % whole
        if (way[n] or way[then]) and not own[before] and before not in made.ends and abs(change[n] - change[before]) > BEND + 1:
            wrong.append(f"{who}: the ground's pace breaks at {score.at(n)}: {speeds[before]}, {speeds[n]}, {speeds[then]} px")
    return wrong


def covered() -> list[str]:
    """The moving strip has to cover the still one under it, in every light, at every speed: that one is cut off above the first row that is solid
    in all of them (strip.cut)."""
    wrong = []
    for age in footing.AGES:
        row = strip.cut(age)
        paces = sorted({strip.reach(age, speed) for speed in range(0, 46)})
        for light in strip.LIGHTS:
            for over in paces:
                alpha = strip.soft(age, light, over)[..., 3]
                rows = np.arange(len(alpha)) * 3 / strip.SOFT_SCALE
                thin = alpha[(rows >= row) & (rows < strip.ground_bake.AWAY[0] - 2)].min()
                if thin < 0.99:
                    wrong.append(f"{age}, {light}: the strip softened over {over:g} px lets the cut one shine through ({1 - thin:.2f})")
    return wrong


# ---------------------------------------------------------------------------------------------------------------------------
# All of it

#: What nearly every answer to a finger does.
TURNS, ARM = "the head turns to us and back, through shut eyes", "the arm goes up to wave and comes down again, in four tenths"
#: The steps that stand out and are right, looked at in large pictures, one after the other: by clip, the pictures the step goes to, with what it is.
LOOKED: dict[str, list[tuple[str, tuple[str, ...]]]] = {
    "child.walk": [("the hand comes past the hip, where it swings fastest", ("walk.12",))],
    "child.stretch": [("both arms go up before him in five tenths; the eyes shut as they pass", ("stretch.01", "stretch.02", "stretch.03", "stretch.05"))],
    "child.trick": [("two jumps for joy: the arms fly up and come down", ("trick.05", "trick.06", "trick.12", "trick.21")),
                    ("the head turns back through shut eyes", ("trick.32",))],
    "child.dashWalk": [("he runs: the head goes up and down with the steps, and a fist comes past the coat", ("dashWalk.09", "dashWalk.14", "dashWalk.29"))],
    **{f"child.{word}": [("as in the dash", ("dashWalk.09", "dashWalk.14", "dashWalk.29"))] for word in ("dashLongWalk", "runWalk", "runs")},
    "child.stopShort": [("the lids open again as he stands, and the arm comes to rest with the last step", ("stop.39", "stand"))],
    "child.nodOff": [("he wakes with a start, and the scarf goes with his head", ("nodOff.19", "nodOff.20"))],
    "child.sit": [("the head goes forward and down as the knees bend, through shut eyes", ("sit.03", "sit.04"))],
    "child.rise": [("the same back: he lifts his head, through shut eyes", ("sit.03", "sit.02"))],
    "child.yawn": [("the hand goes from the mouth and the mouth shuts", ("yawn.29",)), ("the hand comes down to his side", ("yawn.33", "yawn.34"))],
    "child.kneesRestUp": [("he bends as soon as he stands", ("kneesRestUp.02",)), ("he bends down and comes up again, the head first, fastest in the middle", ("kneesRestUp.04", "kneesRestUp.05", "kneesRestUp.28", "kneesRestUp.29"))],
    "child.turnToUs": [(TURNS, ("turnToUs.02", "faceStand"))],
    "child.standLaugh": [("he laughs, and the eyes shut; the head turns back through shut eyes", ("standLaugh.01", "standLaugh.15"))],
    "child.enough": [(TURNS, ("enough.02", "enough.03"))],
    "child.waveWalk": [(ARM, ("waveWalk.04", "waveWalk.26"))],
    "child.waveStand": [(ARM, ("waveStand.04", "waveStand.26")), (TURNS, ("waveStand.06",))],
    "child.seatWave": [(ARM, ("seatWave.05", "seatWave.06", "seatWave.24", "seatWave.25"))],
    "middle.walk": [("the hand comes past the hip, where it swings fastest", ("walk.18",))],
    **{f"middle.{word}": [("the last two quick steps", ("stop.02", "stop.04"))] for word in ("stop", "stopShort")},
    "middle.start": [("the first two quick steps", ("start.05", "start.14"))],
    "middle.stretch": [("both arms go up and come down, fastest in the middle", ("stretch.03", "stretch.25"))],
    "middle.yawn": [("the hand comes to the mouth and goes from it", ("yawn.06", "yawn.20"))],
    **{f"middle.{word}": [("the arms come up bent as he begins to run", ("jogWalk.07",)), ("the head goes down as he slows, and up and down with the steps", ("jogWalk.27",))]
       for word in ("jogWalk", "jogLongWalk", "runWalk", "runs")},
    "middle.sit": [("he bends forward, the head first, through shut eyes", ("sit.06", "sit.07")), ("the leg goes out before him", ("sit.21",)),
                   ("the hands come down on the knee", ("sit.24",))],
    "middle.rise": [("the leg comes nearer", ("sit.20",)), ("the hands let go of the shin and lie down on the knee, 6 points in a tenth", ("rise.02",))],
    "middle.kneesRest": [("he bends down and comes up again, the hand on his knee, fastest in the middle", ("kneesRest.05", "kneesRest.06", "kneesRest.31", "kneesRest.32"))],
    "middle.enough": [(ARM + "; the head turns with it", ("enough.05", "enough.24"))],
    "middle.trick": [("he dances: he turns to us, the fists come up, and he turns back", ("trick.07", "trick.08", "trick.09", "trick.10", "trick.22"))],
    "middle.waveWalk": [(ARM, ("waveWalk.05", "waveWalk.06")), (TURNS, ("waveWalk.07", "waveWalk.21"))],
    "middle.waveStand": [(TURNS, ("waveStand.07", "waveStand.21")), ("the hand waves past his cheek", ("waveStand.13",))],
    "middle.seatWave": [(ARM, ("seatWave.06", "seatWave.07", "seatWave.21", "seatWave.22")), ("the hand waves", ("seatWave.13",))],
    "middle.lookSeatLaugh": [(TURNS, ("lookSeatLaugh.17",))],
    **{f"old.{word}": [("he sets the cane forward", ("stop.123",))] for word in ("stop", "stopShort")},
    "old.start": [("the hand goes back 8 px, beside steps with 4", ("walk.21",))],
    "old.nodOff": [("he wakes with a start; that is what it shows", ("nodOff.16",))],
    "old.rise": [("the glasses, as he lifts his head", ("rise.46",))],
    "old.sit": [("the hand lies down on the knee", ("sit.45",))],
    "old.waveWalk": [(TURNS, ("waveWalk.07", "waveWalk.24", "waveWalk.25"))],
    "old.waveStand": [("the arm goes up past his face and comes down again, and the head turns with it", ("waveStand.07", "waveStand.24", "waveStand.25"))],
    "old.seatWave": [(ARM, ("seatWave.06", "seatWave.07", "seatWave.08", "seatWave.24", "seatWave.25"))],
    "old.enough": [(TURNS, ("enough.06", "enough.25", "enough.26"))],
    "old.yawn": [("the hand comes to the mouth and goes from it", ("yawn.09", "yawn.10", "yawn.21"))],
}


#: A clip on the spot in which his feet do step.
DANCES = ("middle.trick",)


def films(age: str) -> list[score.Film]:
    """Every film of this age: its pages, and the takes of the preview that are none."""
    return [*(score.read(age, channel) for channel in score.channels(age)),
            *(chapters.short(name) for name, (who, _, _) in chapters.WORDS.items() if who == age)]


def words_of(age: str) -> list[str]:
    """Every clip a film of this age uses."""
    used = {part.name for made in films(age) for part in made.parts if part.kind not in ("rest", "nobody")}
    return ["walk", "stop", "start", *sorted(used - {"walk", "stop", "start"})]


def seams(age: str, words: list[str]) -> list[str]:
    """The steps of these clips that stand out. Not of `comes`: those are the walk's own pictures, and he moves through the picture besides."""
    wrong = []
    for word in words:
        if word == "comes":
            continue
        known = {name for _, names in LOOKED.get(f"{age}.{word}", []) for name in names}
        wrong += [f"{age}.{word}, {jump}" for jump in of_clip(age, word) if jump.other not in known]
    return wrong


def standing(age: str, words: list[str]) -> list[str]:
    """The shoes in the clips footing.py has no table of. In the air they stand nowhere, and an act of the walk may do what the walk does."""
    wrong, walk = [], score.library(age).clip("walk")
    for word in words:
        clip = score.library(age).clip(word)
        if word in score.library(age).foot.takes or clip.kind == "way" or f"{age}.{word}" in DANCES:
            continue
        there = [k for k, shot in enumerate(clip.shots) if shot != score.NOBODY]
        ground, shots = list(clip.ground)[there[0]:], [*clip.shots[there[0]:], clip.last]
        down = [min((edge.up for edge in footing.edges(footing.laid(shot.pack, shot.frame), age)), default=99) <= LIFTED for shot in shots]
        for slope, fall in footing.ROADS.items() if any(ground) else [("steady", 0)]:
            limit = STILL if slope == "steady" else footing.LIMIT_HILL + ON_A_HILL[clip.paced]
            own = [abs(slid or 0) for slid in shoes(age, [*walk.shots, walk.last], list(walk.ground), fall)]
            for n, slid in enumerate(shoes(age, shots, ground, fall)):
                most = max(limit, own[(clip.first + n) % len(own)] + MORE) if clip.walks and not clip.paced else limit
                gone = slid is None and not any(ground) or slid is not None and abs(slid) > most
                if gone and (any(ground) or down[n] and down[n + 1]):
                    wrong.append(f"{age}.{word}, {slope}: the shoe slides {'away' if slid is None else f'{slid:+.1f} px'} after {shots[n].name}")
    return wrong


def braking(age: str, stop: score.Clip | None = None) -> list[str]:
    """The shoes in a short stop with places and a ground of its own (score.BRAKES), which footing.py knows nothing of: on all four roads, and from the last picture of
    everything it follows in a film, because the join is where a shoe would slip. Between two feet no shoe stands on one spot in both pictures; that may be only where the
    whole stop has such a step."""
    if age not in score.BRAKES:
        return []
    shelf, wrong = score.library(age), []
    stop, whole = stop or shelf.clip("stopShort"), shelf.clip("stop")
    between = {shot.name for shot, slid in zip(whole.shots, shoes(age, [*whole.shots, whole.last], list(whole.ground))) if slid is None}
    for word in sorted({before.name for made in films(age) for before, part in zip(made.parts, made.parts[1:]) if part.name == "stopShort"}):
        before = shelf.clip(word)
        if shoes(age, [before.shots[-1], before.last], [before.ground[-1]])[0] is None:         # the run's last picture is in the air
            between.add(before.shots[-1].name)
        shots, ground = [before.shots[-1], *stop.shots, stop.last], [before.ground[-1], *stop.ground]
        for slope, fall in footing.ROADS.items():
            for shot, slid in zip(shots, shoes(age, shots, ground, fall)):
                if abs(slid) > footing.LIMIT.get(slope, footing.LIMIT_HILL) if slid is not None else shot.name not in between:
                    wrong.append(f"{age}.stopShort after {word}, {slope}: the shoe slides {'away' if slid is None else f'{slid:+.1f} px'} after {shot.name}")
    return wrong


def hushed(made: score.Film) -> list[str]:
    """Where he stands between two things, or before he sets off, and for too long nothing moves, neither he nor the ground: the rest itself with the still pictures before it and
    after it. (Not where the day may change: that rest has to be longer.) One can move so slowly that no tenth shows it, and half a second does: the older man draws a breath,
    and his head goes back by four points in a second. So what counts is for how long he looks as he did."""
    wrong, whole = [], len(made)

    def quiet(n: int) -> bool:
        """Whether the step from the tenth `n` to the next is one in which nobody sees anything move."""
        one, other = made.shots[n % whole], made.shots[(n + 1) % whole]
        return n % whole not in made.ends and not made.speeds[n % whole] and sum(changed(made.age, one, other)) < SEEN

    for part in made.parts:
        if part.kind != "rest" or part.name != "stand" or part.long >= rules.DOOR:
            continue
        first, last = part.at, part.at + part.long - 1
        while quiet(first - 1):
            first -= 1
        while quiet(last):
            last += 1
        for begins in range(first, last - HUSH):
            looked, ends = made.shots[begins % whole], begins
            while ends < last and sum(changed(made.age, looked, made.shots[(ends + 1) % whole])) < ALIKE:
                ends += 1
            if ends - begins > HUSH:
                wrong.append(f"{made.age}.{made.channel}: nothing moves for {(ends - begins) / 10:.1f} s at {score.at(begins % whole)}")
                break
    return wrong


def posted(made: score.Film) -> list[str]:
    """Where he stands straight for too long after a short stop, before he does what he has stopped for: the last pictures of the stop, the rest and the first pictures
    of the act in which he looks as he does when he stands."""
    wrong, whole, stand = [], len(made), score.library(made.age).rest("stand")

    def alike(n: int) -> bool:
        shot = made.shots[n % whole]
        return shot == stand or sum(changed(made.age, stand, shot)) < ALIKE

    for n, part in enumerate(made.parts):
        then = next(one for one in (*made.parts[n + 1:], *made.parts) if one.kind != "rest")
        if part.name != "stopShort" or then.name == "start":
            continue
        first = last = part.at + part.long
        while alike(first - 1):
            first -= 1
        while alike(last):
            last += 1
        if last - first > POST:
            wrong.append(f"{made.age}.{made.channel}: he stands like a post for {(last - first) / 10:.1f} s at {score.at(first % whole)}, before {then.name}")
    return wrong


def late(made: score.Film) -> list[str]:
    """Answers to a finger out of a rest in which for too long one sees nothing: he looks as he did when it found him. (On his way he brakes, or the arm comes up, at once.)"""
    wrong = []
    for one in made.stretches:
        if one.order and one.posture != "walk":
            still = made.shots[one.act - 1]
            first = next(n for n, shot in enumerate(made.shots[one.act:one.calm]) if shot != still and sum(changed(made.age, still, shot)) >= ALIKE)
            if first > POST:
                wrong.append(f"{made.age}.{made.channel}, {one.name} {one.order} out of {one.posture}: the finger finds him, and nothing stirs for {first / 10:.1f} s")
    return wrong


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--clip", nargs=2, metavar=("AGE", "WORD"))
    args = parser.parse_args(argv)
    if args.clip:
        age, word = args.clip
        clip = score.library(age).clip(word)
        unseen = clip.shots.count(score.NOBODY)
        shots, ground = [*clip.shots[unseen:], clip.last], list(clip.ground[unseen:])
        slid = shoes(age, shots, ground)
        for n, (one, other) in enumerate(zip(shots, shots[1:])):
            print(f"{n + unseen:3d}  {one.name:15s} > {other.name:15s} ground {ground[n]:2d}  shoe {'  -  ' if slid[n] is None else f'{slid[n]:+5.1f}'}  "
                  + ("" if word == "comes" else "  ".join(f"{part} {count:4d}" for part, count in zip(PARTS, changed(age, one, other)))))
        for jump in of_clip(age, word) if word != "comes" else ():
            print("stands out:", jump)
        return 0
    wrong = footing.faults(footing.read())
    print(f"the walk, the stop and the setting-off on four roads: {len(wrong)} faults")
    for age in score.AGES:
        words, pages = words_of(age), score.channels(age)
        found = [*seams(age, words), *standing(age, words), *braking(age)]
        for made in films(age):
            found += [*([*rules.faults(made), *hushed(made), *posted(made), *late(made)] if made.channel in pages else []), *uneven(made)]
        print(f"{age}: {len(words)} clips, {len(films(age))} films, {len(pages)} of them pages: {len(found)} faults", flush=True)
        wrong += found
    found = covered()
    print(f"the moving strip over the cut one: {len(found)} faults")
    wrong += found
    for one in wrong:
        print("FAIL:", one)
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
