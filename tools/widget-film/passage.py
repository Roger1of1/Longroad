"""The two changes of the person (docs/plans/2027-01-01-widget-film.md, section 3.5), tenth by tenth: who is in the picture, in which drawing, how far
along the road from the place, and where the ground lies. A module; chapters.py shows them, and the numbers go into the table of section 5.

- **Somebody younger comes up from behind** (`passes`): the one who is there stands. The next one walks in from the left over the ground that rests,
  passes, and the ground goes along: the one who stands on it stays behind.
- **The younger one goes ahead** (`follows`): walks out on the right over the ground that rests, for a second and a half nobody is there, and the older one walks in
  from the left and is followed in the same way.

Nobody breaks step: a walker's place on the ground is the sum of the steps, and that is the walk's own ground (footing.json), so the shoes stand.

**How the picture takes up the next one.** Were the ground to run at once as he comes to the place, he would stand still on the screen from one tenth to
the next. So it gathers speed under him over `GATHER` tenths while he still comes forward, more and more slowly, as a camera takes somebody along. His
pace and the ground's always come to his step together. By then the ground lies where a round of his walk has it in every film, so the day goes on from
there without a pixel to make up.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import footing  # noqa: E402
import score  # noqa: E402

import numpy as np  # noqa: E402

#: Over about how many tenths the ground gathers speed under the one who comes.
GATHER = {"child": 9, "middle": 9, "old": 8}
#: How far his drawings reach before the place and behind it, px: beyond that he is out of the picture (a little more than measured).
BEFORE, BEHIND = 75, 90
#: Between the one who leaves and the one who comes, tenths: with the 4 or 5 in which they are still out of the picture, or already, nobody is seen for
#: a second and a half. On the phone the day's entry changes there.
EMPTY = 11


@dataclass(frozen=True)
class Moment:
    """One tenth: the ground's place and how far it goes back after it, the people (age, drawing, px along the road), the last in front, and whose strip
    of ground it is."""
    place: int
    speed: int
    people: tuple[tuple[str, score.Shot, int], ...]
    strip_of: str


@dataclass(frozen=True)
class Coming:
    """Somebody comes: each tenth from the edge on, until the place is reached and the steady walk of the film takes over."""
    age: str
    shots: tuple[score.Shot, ...]
    x: tuple[int, ...]                     # how far from the place, along the road
    places: tuple[int, ...]                # the ground's
    speeds: tuple[int, ...]
    step: int                              # the walk's picture he is in when he has come,
    place: int                             # and where the ground lies then


@lru_cache(None)
def coming(age: str, back: int, gather: int | None = None) -> Coming:
    """The one who walks in from `back` px behind the place. `gather`: over how many tenths the ground takes him up; 0: at once, when he is there."""
    shelf = score.library(age)
    walk = shelf.clip("walk")
    steps, n = walk.ground, len(walk.shots)
    gather = GATHER[age] if gather is None else gather
    begins = sum(shelf.clip("start").ground) % sum(steps)               # where a round of his walk begins, in every film
    wanted = shelf.foot.pace * gather / 2
    # In which picture of the round he comes to the place: the one whose ground lies nearest to what the gathering would give.
    around = [(begins - sum(steps[k:]) + sum(steps) * turn, k) for k in range(n) for turn in (0, 1)]
    place, step = min(((p, k) for p, k in around if p >= 0), key=lambda one: abs(one[0] - wanted))
    speeds: list[int] = []
    if gather:
        ramp = (np.arange(gather) + 0.5) / gather
        speeds = [int(v) for v in footing.whole_pace(ramp * place / ramp.sum(), place)]
    else:
        place = 0                                                        # the ground is where it rests, and he makes up the rest under way
    shots, x, places, paces = [], [], [], []
    at, k, ground = 0, step, place
    while at > -back:
        k = (k - 1) % n
        speed = speeds.pop() if speeds else 0
        ground -= speed
        at -= steps[k] - speed
        shots.append(walk.shots[k])
        x.append(at)
        places.append(ground)
        paces.append(speed)
    return Coming(age, tuple(reversed(shots)), tuple(reversed(x)), tuple(reversed(places)), tuple(reversed(paces)), step, place)


def walking_on(come: Coming, rounds: int) -> list[tuple[score.Shot, int, int]]:
    """His steady walk from then on: [(drawing, the ground's place, its speed)], to the end of so many rounds."""
    shelf = score.library(come.age)
    walk, strip = shelf.clip("walk"), shelf.foot.strip
    found, place = [], come.place
    for k in range(come.step, len(walk.shots) * (rounds + 1)):
        picture = k % len(walk.shots)
        found.append((walk.shots[picture], place % strip, walk.ground[picture]))
        place += walk.ground[picture]
    return found


def going(age: str, ahead: int) -> list[tuple[score.Shot, int]]:
    """Somebody sets off from the stand at the place and walks out, until `ahead` px before it: [(drawing, px along the road)]."""
    shelf, found, x = score.library(age), [], 0
    start, walk = shelf.clip("start"), shelf.clip("walk")
    for k in range(400):
        clip, at = (start, k) if k < len(start.shots) else (walk, (k - len(start.shots)) % len(walk.shots))
        if x > ahead:
            return found
        found.append((clip.shots[at], x))
        x += clip.ground[at]
    raise ValueError("nobody gets there")


def room(stands: float, wide: float) -> tuple[int, int]:
    """How far from the place somebody is out of a widget `wide` points wide on the left and on the right; `stands`: the place's share of the width."""
    return round(stands * wide * 3 + BEFORE), round((1 - stands) * wide * 3 + BEHIND)


def passes(stays: str, comes: str, edges: tuple[int, int], rest: int = 12, rounds: int = 3, gather: int | None = None) -> list[Moment]:
    """The one who `stays` stands for `rest` tenths; the other comes up from behind, passes and is followed for so many rounds."""
    stand, come = score.library(stays).rest("stand"), coming(comes, edges[0], gather)
    made = [Moment(0, 0, ((stays, stand, 0),), comes)] * rest
    made += [Moment(place, speed, ((stays, stand, -place), (comes, shot, x)), comes)
             for shot, x, place, speed in zip(come.shots, come.x, come.places, come.speeds)]
    gone = 0
    for shot, place, speed in walking_on(come, rounds):
        behind = come.place + gone
        people = ((stays, stand, -behind),) if behind < edges[0] + BEHIND else ()
        made.append(Moment(place, speed, (*people, (comes, shot, 0)), comes))
        gone += speed
    return made


def follows(goes: str, comes: str, edges: tuple[int, int], rest: int = 12, empty: int = EMPTY, rounds: int = 3, gather: int | None = None) -> list[Moment]:
    """The one who `goes` stands for `rest` tenths, sets off and walks out; nobody is there for `empty` tenths; the other walks in and is followed."""
    stand, come = score.library(goes).rest("stand"), coming(comes, edges[0], gather)
    made = [Moment(0, 0, ((goes, stand, 0),), comes)] * rest
    made += [Moment(0, 0, ((goes, shot, x),), comes) for shot, x in going(goes, edges[1])]
    made += [Moment(0, 0, (), comes)] * empty
    made += [Moment(place, speed, ((comes, shot, x),), comes) for shot, x, place, speed in zip(come.shots, come.x, come.places, come.speeds)]
    made += [Moment(place, speed, ((comes, shot, 0),), comes) for shot, place, speed in walking_on(come, rounds)]
    return made


def before(age: str, rounds: int) -> list[Moment]:
    """Somebody walks for some rounds and stops: what comes before a change."""
    shelf = score.library(age)
    strip = shelf.foot.strip
    words = [shelf.clip("walk")] * rounds + [shelf.clip("stop")]
    shots = [shot for clip in words for shot in clip.shots]
    speeds = [speed for clip in words for speed in clip.ground]
    place, made = -sum(speeds), []
    for shot, speed in zip(shots, speeds):
        made.append(Moment(place % strip, speed, ((age, shot, 0),), age))
        place += speed
    return made
