"""What the fonts have to show (docs/plans/2027-01-01-widget-film.md, 3.2, 3.5 and 5): the channels of an age, each a row of pictures of him with the ground's
place under each, and the hours at which a timer reads it. A module; fonts.py makes the fonts and the table of it, phone.py holds them against it.

The channels are pages of the score (score.py). One is made here, out of passage.py: `frames`, the single pictures of the change of the person. Each is opened once, so it
needs two seconds of a timer: in the second one the font shows it, in the one before, in which it opens a tenth too early, the picture before it, where that one stood.
"""
from __future__ import annotations

import sys
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import passage  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

#: The channels in the order of their hours, and how many hours each of its lanes has: six where an entry of the day may live as long, one where it is over in
#: minutes. A channel an age has no page for leaves its hours free, so the hours are the same for all.
HOURS = {"walk": 6, "walkTired": 6, "seat": 6, "seatTired": 6, "sleep": 6, "run": 6, "walkAnswers": 1, "seatAnswers": 1, "sleepAnswers": 1, "moments": 1, "arrive": 1,
         "frames": 1}
#: What an age never does: the oldest does not run, and there is nobody older past whom he could come.
NEVER = {"old": ("run", "arrive")}
LANES = 20
#: Every hour has three digits, 100 to 999, so that no minute is ever taken for one.
FIRST_HOUR = 100
#: So far behind the place, and before it, somebody is out of the widest widget (px, section 5).
BEHIND, BEFORE = 460, 940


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
    """A channel. `shows`: him at each tenth, in `frames` at each second; None: nobody. `stills`: the picture of him standing still in each posture he is in, the one he is in
    most of the time first. `lies`: the ground at each tenth, empty where it never moves."""
    name: str
    shows: list[Look | None]
    stills: dict[str, Look]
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

    def looks(self) -> list[Look]:
        """Every picture its font has to have, once."""
        return list(dict.fromkeys(look for look in (*self.shows, *self.stills.values()) if look))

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


def still(age: str, posture: str) -> Look:
    """Him standing still in a posture; in the walk as in the first picture of its round."""
    return Look.of(score.library(age).rest(posture))


def of_page(age: str, name: str) -> Channel:
    """A channel out of its page of the score."""
    made, time = score.read(age, name), {}
    lies = [lie(age, place, speed) for place, speed in zip(made.places, made.speeds)] if any(made.speeds) else []
    for part in made.parts:
        posture = "walk" if part.kind == "walk" or part.walks else part.name if part.kind == "rest" else None
        if posture:
            time[posture] = time.get(posture, 0) + part.long
    stills = {posture: still(age, posture) for posture in sorted(time, key=lambda one: (-time[one], one))}
    return Channel(name, [Look.of(shot) for shot in made.shots], stills, lies, made.parts, made.stretches)


def arrives(age: str) -> dict:
    """What the table says of the page on which the next person comes up from behind: when the ground begins to go, when the font shows the one who comes, when he is at the
    place, and when the day takes over."""
    page, stretch = score.read(age, "arrive"), score.read(age, "arrive").stretches[0]
    comes = next(part for part in page.parts if part.name == "comes")
    film = next(at for at in range(comes.at, len(page)) if page.shots[at] != score.NOBODY)
    return {"channel": "arrive", "from": stretch.at, "comes": comes.at, "film": film, "level": comes.at + comes.long, "calm": stretch.calm}


def frames(age: str) -> tuple[Channel, dict]:
    """The single pictures, and what the table says of them: an age's ways out and in, each whole, and the stand on a ground that goes. (The stand itself too: so who waits for the next one
    is drawn from this small font.)"""
    made, told, stand = Channel("frames", [], {"stand": still(age, "stand")}), {}, (score.library(age).rest("stand"), 0)
    younger, older = (score.AGES[:score.AGES.index(age)], score.AGES[score.AGES.index(age) + 1:])

    def add(way: list[tuple[score.Shot, int]], before: tuple[score.Shot, int] | None = None) -> dict:
        """A way, tenth by tenth: [(drawing, px along the road)], and who is there `before` it. What stands for several tenths is one picture."""
        at, first = [n for n, one in enumerate(way) if not n or one != way[n - 1]], len(made.shows)
        for shot, x in (way[n] for n in at):
            made.shows += [Look.of(before[0], before[1] - x) if before else None, Look.of(shot)]
            before = (shot, x)
        return {"first": first, "for": len(way)} | ({"at": at} if len(at) < len(way) else {}) | {"x": [way[n][1] for n in at]}

    if older:
        way = passage.going(age, 400)
        # (He stands until he has moved, and in the last picture he is gone.)
        begins, ends = (next(n for n, (_, x) in enumerate(way) if x > far) for far in (1, BEFORE))
        told["walkOut"] = add(way[begins:ends + 1], stand)
    if younger:
        way = passage.walking_in(age, 2 * BEHIND)
        told["walkIn"] = add(way[max(n for n, (_, x) in enumerate(way) if x < -BEHIND):])
    if older:
        come, film = passage.coming(age, BEHIND), arrives(age)
        begins = next(n for n, speed in enumerate(come.speeds) if speed)
        told["comeUp"] = add([*zip(come.shots, come.x)][:begins + film["film"] - film["comes"] + 1])
        told["arrive"] = film
    for other in younger:
        page, x = score.read(other, "arrive"), [0]
        while x[-1] > -BEHIND:
            x.append(x[-1] - page.speeds[arrives(other)["comes"] + len(x) - 1])
        told.setdefault("behind", {})[other] = add([(stand[0], one) for one in x[1:]], stand)
    return made, told


def channels(age: str) -> tuple[dict[str, Channel], dict]:
    """Every channel of an age that there is a page for, in the order of their hours, and what the table says of the change of the person."""
    found = {name: of_page(age, name) for name in score.channels(age) if name not in NEVER.get(age, ())}
    found["frames"], told = frames(age)
    return {name: found[name] for name in HOURS if name in found}, told


def missing(age: str) -> list[str]:
    """The channels an age has no page for yet."""
    return [name for name in HOURS if name not in (*score.channels(age), *NEVER.get(age, ()), "frames")]
