"""The two changes of the person (docs/plans/2027-01-01-widget-film.md, section 3.5), tenth by tenth: who is in the picture, in which drawing, how far
along the road from the place, and where the ground lies. A module; chapters.py shows them, and `table` has the numbers for the table of section 5.

- **Somebody younger comes up from behind** (`passes`): the one who is there stands. The next one walks in from the left over the ground that rests,
  passes, and the ground goes along: the one who stands on it stays behind.
- **The younger one goes ahead** (`follows`): walks out on the right over the ground that rests. Before the last of that one is gone the older one comes in from the
  left, over the same resting ground, stops at the place and sits down for a while. Until 1 January 2027 nobody was there for a second and a half between the two, and
  the reader asked whether it was broken.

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
#: For so many tenths one sees both: the last of the one who goes ahead, on the right, and the first of the one who follows, on the left.
TOGETHER = 8
#: So long somebody stands before the other one comes or before he goes ahead, tenths, and the still pictures at the end of his stop are some of them
#: (`before` ends with them). On the phone the day's entry changes there.
STANDS = 15
#: Every way of the table begins or ends so far behind the place, or so far before it, px: farther than the widest widget shows, which takes of it what it needs.
AWAY = (460, 940)
#: Somebody who comes up from behind is in the film of his own from the first tenth on in which he is so near the place, px (why not sooner: section 3.5 of the plan).
NEAR = 30
#: The older man needs so many tenths for his way in that not every one of them has a picture of its own: every second one will do farther than so many px before the
#: place, where only his front is in the picture, and where he stands already and settles.
SPARES, FAR = ("old",), 300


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


@dataclass(frozen=True)
class Way:
    """A way of the table, whose pictures are each opened once: the drawings, where each stands, px from the place along the road, and when each is due, tenths from the
    first one's. It lasts `long` tenths, and the last picture stands until then."""
    shots: tuple[score.Shot, ...]
    x: tuple[int, ...]
    at: tuple[int, ...]
    long: int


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


def going(age: str, long: int) -> list[tuple[score.Shot, int]]:
    """The first tenths of somebody who sets off from the stand at the place and walks on: [(drawing, px along the road)]."""
    shelf, found, x = score.library(age), [], 0
    start, walk = shelf.clip("start"), shelf.clip("walk")
    for k in range(long):
        clip, at = (start, k) if k < len(start.shots) else (walk, (k - len(start.shots)) % len(walk.shots))
        found.append((clip.shots[at], x))
        x += clip.ground[at]
    return found


@lru_cache(None)
def reach(shot: score.Shot) -> tuple[float, float]:
    """How far a drawing reaches to the left and to the right of where he walks, px."""
    ink = np.flatnonzero((footing.laid(shot.pack, shot.frame)[..., 3] > 40).any(axis=0))
    return tuple((column - footing.AT[0]) * footing.DRAWN + shot.offset for column in (ink[0], ink[-1]))


def room(stands: float, wide: float) -> tuple[int, int]:
    """How far from the place somebody is out of a widget `wide` points wide on the left and on the right; `stands`: the place's share of the width."""
    return round(stands * wide * 3 + BEFORE), round((1 - stands) * wide * 3 + BEHIND)


def waits(age: str) -> int:
    """How long he rests after his stop, so that he stands for `STANDS` tenths in all."""
    return STANDS - sum(not speed for speed in score.library(age).clip("stop").ground)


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


def walking_in(age: str, back: int) -> list[tuple[score.Shot, int]]:
    """Somebody walks in from `back` px behind the place over the ground that rests, and stops there: [(drawing, px along the road)], to the last of the stop."""
    shelf, found, x = score.library(age), [], 0
    stop, walk = shelf.clip("stop"), shelf.clip("walk")
    steps = [*zip(walk.shots, walk.ground)] * 9 + [*zip(stop.shots, stop.ground)]
    for shot, road in reversed(steps):
        x -= road
        if x < -back:
            return found[::-1]
        found.append((shot, x))
    raise ValueError("nobody comes from so far")


def follows(goes: str, comes: str, edges: tuple[int, int], rest: int = 12, together: int = TOGETHER) -> list[Moment]:
    """The one who `goes` stands for `rest` tenths, sets off and walks out. In the last `together` tenths of that one sees the other come in, who stops at the
    place and stands there. No ground moves."""
    stand, ahead, come = score.library(goes).rest("stand"), going(goes, 300), walking_in(comes, edges[0])
    left, right = BEFORE - edges[0], edges[1] - BEHIND                  # the widget's own edges
    last = max(n for n, (shot, x) in enumerate(ahead) if x + reach(shot)[0] < right)
    first = next(n for n, (shot, x) in enumerate(come) if x + reach(shot)[1] > left)
    alone = last + 1 - together - first
    made = [((goes, stand, 0),)] * rest + [((goes, *one),) for one in ahead[:alone]]
    for other, one in zip(ahead[alone:], come):
        made.append((*[(goes, *other)] * (other[1] <= edges[1]), (comes, *one)))
    made += [((comes, score.library(comes).rest("stand"), 0),)] * waits(comes)
    return [Moment(0, 0, people, comes) for people in made]


def goes_on(age: str, words: str) -> list[Moment]:
    """What somebody does next who stands at the place: words as on a page."""
    made, _, _, _ = score.play(age, "passage", score.phrases(words), "stand")
    return [Moment(place, speed, ((age, shot, 0),), age) for shot, place, speed in zip(made.shots, made.places, made.speeds)]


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


# ---------------------------------------------------------------------------------------------------------------------------
# For the table of section 5

def _way(steps: list[tuple[score.Shot, int]], spares: bool = False) -> Way:
    """A way out of its tenths; `spares`: see SPARES."""
    stands = next((n for n, (_, x) in enumerate(steps) if x == 0), len(steps))
    near = next((n for n, (_, x) in enumerate(steps) if x >= -FAR), len(steps))
    at = [n for n in range(len(steps)) if not spares or near <= n <= stands or (n if n < near else n - stands) % 2 == 0]
    return Way(tuple(steps[n][0] for n in at), tuple(steps[n][1] for n in at), tuple(at), len(steps))


def _walks_out(age: str) -> Way:
    """Sets off from the stand at the place and walks out. In the first two tenths nobody has moved yet, and the stand does as well."""
    steps = going(age, 300)
    return _way(steps[2:next(n for n, (_, x) in enumerate(steps) if x >= AWAY[1]) + 1])


def _walks_in(age: str) -> Way:
    """Walks in over the ground that rests, and stops; the last picture is the last of the stop, at the place."""
    steps = walking_in(age, AWAY[0] + 100)
    return _way(steps[max(n for n, (_, x) in enumerate(steps) if x <= -AWAY[0]):], age in SPARES)


def _comes_up(age: str) -> Way:
    """Walks in and is taken up by the ground, to the picture with which the film of his own begins."""
    come = coming(age, AWAY[0])
    return _way([*zip(come.shots, come.x)][:near(age) + 1])


def near(age: str) -> int:
    """The tenth of `coming(age, AWAY[0])` from which on the film of his own shows who comes."""
    return next(n for n, x in enumerate(coming(age, AWAY[0]).x) if x >= -NEAR)


def _stays_behind(age: str, younger: str) -> Way:
    """The stand, carried back by the ground that gathers speed under the next one, from the first tenth on after the ground has set off."""
    come, x, steps = coming(younger, AWAY[0]), 0, []
    stand = score.library(age).rest("stand")
    for speed in [*(one for one in come.speeds if one), *(one for _, _, one in walking_on(come, 9))]:
        x -= speed
        steps.append((stand, x))
        if x <= -AWAY[0]:
            return _way(steps)
    raise ValueError("the ground does not go back so far")


def table(age: str) -> dict[str, Way | dict[str, Way]]:
    """Everything an age does in a change of the person, by the names of section 5: the youngest never comes after somebody younger, the oldest never goes ahead, and of two
    the younger one is taken up by the ground."""
    younger, older = score.AGES[:score.AGES.index(age)], score.AGES[score.AGES.index(age) + 1:]
    found: dict[str, Way | dict[str, Way]] = {}
    if older:
        found |= {"walkOut": _walks_out(age), "comeUp": _comes_up(age)}
    if younger:
        found |= {"walkIn": _walks_in(age), "behind": {other: _stays_behind(age, other) for other in younger}}
    return found


def arrives(age: str) -> dict[str, int | str]:
    """What the table says of the page `arrive`, tenths: from when on nobody is in the picture, when the ground sets off, when the film shows who comes (the last picture of
    `comeUp` is that one, at the same place), when they are at the place and the ground has the walk's pace, and when the day takes over."""
    made = score.read(age, "arrive")
    one, comes = made.stretches[0], next(part for part in made.parts if part.name == "comes")
    film = next(n for n, shot in enumerate(made.shots) if shot != score.NOBODY)
    return {"channel": "arrive", "from": one.at, "comes": comes.at, "film": film, "level": comes.at + comes.long, "calm": one.calm}
