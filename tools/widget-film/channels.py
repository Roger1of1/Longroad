"""What the fonts have to show (docs/plans/2027-01-01-widget-film.md, 3.2, 3.5 and 5): the channels of an age, each a row of pictures of him with the ground's
place under each, and the hours at which a timer reads it. A module; fonts.py makes the fonts and the table of it, phone.py holds them against it.

The channels are pages of the score (score.py). One is made here, out of passage.py's numbers: `frames`, the single pictures of who walks out, walks in or stays
behind on a ground that goes. Each is opened once, for two tenths round its second, so it needs two seconds: in the first the font shows the picture before it,
where that one stood.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import score  # noqa: E402
import strip  # noqa: E402

#: The channels in the order of their hours, and how many hours each of its lanes has: six where an entry of the day may live as long, one where it is over in
#: minutes. A channel an age has no page for leaves its hours free, so the hours are the same for all.
HOURS = {"walk": 6, "walkTired": 6, "seat": 6, "seatTired": 6, "sleep": 6, "run": 6, "walkAnswers": 1, "seatAnswers": 1, "sleepAnswers": 1, "moments": 1, "arrive": 1,
         "frames": 1}
#: What an age never does.
NEVER = {"old": ("run",)}
LANES = 20
#: Every hour has three digits, 100 to 999, so that no minute is ever taken for one.
FIRST_HOUR = 100
#: Who stays behind is out of the picture (px): the medium widget's left edge, and he whole beyond it.
GONE = 514


@dataclass(frozen=True)
class Look:
    """A picture of him: the drawing, and how far its ground point lies beside the place where he stands (px along the road, to the right)."""
    pack: str
    frame: int | str
    x: int

    @staticmethod
    def of(shot: score.Shot, x: int = 0) -> Look | None:
        """A picture of the score, `x` px farther along the road; None: nobody."""
        return None if shot == score.NOBODY else Look(shot.pack, shot.frame, shot.offset + x)


@dataclass(frozen=True)
class Lie:
    """How the ground lies at a tenth: over how many px it is blurred, and its place at the picture's left edge."""
    over: float
    place: int


@dataclass
class Channel:
    """A channel. `shows`: him at each tenth, in `frames` at each second; None: nobody. `lies`: the ground at each tenth, empty where it never moves."""
    name: str
    shows: list[Look | None]
    lies: list[Lie] = field(default_factory=list)
    parts: list[score.Part] = field(default_factory=list)
    stretches: list[score.Stretch] = field(default_factory=list)

    @property
    def hours(self) -> int:
        return HOURS[self.name]

    @property
    def hour(self) -> int:
        before = list(HOURS)[:list(HOURS).index(self.name)]
        return FIRST_HOUR + LANES * sum(HOURS[name] for name in before)

    @property
    def minutes(self) -> int:
        return len(self.shows) // 600 if self.parts else 60

    def lanes(self) -> range:
        return range(LANES if self.parts else 1)

    def hours_of(self, lane: int) -> range:
        return range(self.hour + self.hours * lane, self.hour + self.hours * (lane + 1))

    def read(self, row: list, lane: int) -> list:
        """What a lane shows of a row (`shows`, `lies`), second by second through each of its hours: its own picture, and in the seconds between, when it is shut,
        the one before its next (3.2)."""
        if not self.parts:
            return [*row, *[None] * (3600 - len(row))]
        tenth, turn = lane % 10, lane // 10
        return [row[(10 * v + tenth if v % 2 == turn else 10 * (v + 1) + tenth - 1) % len(row)] for v in range(3600)]


def lie(age: str, place: int, speed: int) -> Lie:
    """The ground as film.py draws it: the slower the sharper, and sharp at a rest."""
    return Lie(strip.reach(age, speed) if speed else 0, place)


def of_page(age: str, name: str) -> Channel:
    """A channel out of its page of the score."""
    made = score.read(age, name)
    lies = [lie(age, place, speed) for place, speed in zip(made.places, made.speeds)] if any(made.speeds) else []
    return Channel(name, [Look.of(shot) for shot in made.shots], lies, made.parts, made.stretches)


def arrives(age: str) -> dict:
    """What the table says of the page on which the next person comes: when, from how far off, and when the ground has taken them up."""
    film, walk, comes = score.read(age, "arrive"), score.library(age).clip("walk"), score.library(age).clip("comes")
    begins, one = next(part for part in film.parts if part.name == "comes"), film.stretches[0]
    return {"channel": "arrive", "from": one.at, "comes": begins.at, "x": comes.shots[0].offset - walk.shots[comes.first].offset, "level": begins.at + begins.long, "calm": one.calm}


def frames(age: str) -> tuple[Channel, dict]:
    """The single pictures, and what the table says of them: which seconds are whose, and how far along the road each of them stands."""
    shelf = score.library(age)
    stand, start, walk = shelf.rest("stand"), shelf.clip("start"), shelf.clip("walk")
    made = Channel("frames", [])

    def add(before: tuple[score.Shot, int], shots: list[score.Shot], x: list[int]) -> dict:
        first = len(made.shows)
        for shot, at in zip(shots, x):
            made.shows += [Look.of(before[0], before[1] - at), Look.of(shot)]
            before = (shot, at)
        return {"first": first, "for": len(shots)}

    def way(ground: tuple[int, ...]) -> list[int]:
        return [sum(ground[:k]) for k in range(len(ground))]

    told = {}
    for name, clip, before in (("walkOut", start, (stand, 0)), ("walkOn", walk, (walk.shots[-1], -walk.ground[-1]))):
        x = way(clip.ground)
        told[name] = add(before, list(clip.shots), x) | {"road": sum(clip.ground), "x": x}
    told["behind"] = {}
    for younger in score.AGES[:score.AGES.index(age)]:
        # He goes back with the ground of the one who comes, from the tenth after that one is there, until he is out of the picture.
        x = [0]
        for speed in score.read(younger, "arrive").speeds[arrives(younger)["comes"]:]:
            if x[-1] <= -GONE:
                break
            x.append(x[-1] - speed)
        told["behind"][younger] = add((stand, 0), [stand] * (len(x) - 1), x[1:]) | {"x": x[1:]}
    return made, told


def channels(age: str) -> tuple[dict[str, Channel], dict]:
    """Every channel of an age that there is a page for, in the order of their hours, and what the table says of the change of the person."""
    found = {name: of_page(age, name) for name in score.channels(age)}
    found["frames"], told = frames(age)
    return {name: found[name] for name in HOURS if name in found}, told | {"arrive": arrives(age)}


def missing(age: str) -> list[str]:
    """The channels an age has no page for yet."""
    return [name for name in HOURS if name not in (*score.channels(age), *NEVER.get(age, ()), "frames")]
