#!/usr/bin/env python3
"""The score of the one film (docs/plans/2027-01-01-widget-film.md, sections 3.2 to 5): what the person does, tenth by tenth, and where the
ground lies under the feet.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/score.py child walk    # the film of a channel, one line a part, with its times

The source is a page of text for each channel, `score/<age>.<channel>.txt`: one line for each stretch of his life, the words in their order,
commas between them:

    12, lookFar, 10, start, walk 3, lookUpWalk, walk 5, stop

- a number: he rests where he is for so many tenths of a second (stands, sits, sleeps);
- `walk 3`: three rounds of his walk; `steps 5`: five pictures of it on, for the older man, whose wave may begin at each third of a round;
- any other word: a clip, a way (`start`, `stop`, `sit`, ...) or an act. An act out of the walk stands between two rounds, or where its `first` says.

`#` begins a remark. The last line goes over into the first. Everything else follows from that: `film()` gives the picture of each tenth by a name
that stays (`walk.09`, `lookFar.07`, `stand`), how far it lies beside his place, the ground's place under it, and the parts of section 5. An act
begins and ends in the very picture its neighbours show, so its first picture goes by their name and its last is the next one's first: no
picture is doubled at a seam and none is left out.

The clips are life.json's and acts.json's (the small acts, made by small_acts.py). The walk, the stop and the setting-off are footing.json's. What he may do,
when and how often is rules.py's matter.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from functools import cached_property, lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import footing  # noqa: E402  (it puts tools/widget-bake on the path)

import clip_bake  # noqa: E402
import life  # noqa: E402

ACTS = HERE / "acts.json"
SCORE = HERE / "score"
AGES = footing.AGES
FPS = 10
#: The film's length by channel, in minutes (section 4).
MINUTES = {"walk": 20, "walkTired": 10, "seat": 10, "seatTired": 10, "sleep": 10, "run": 1}
#: The words that take him from one posture to another: life.py's, and the slow ways into sleep and out of it.
WAYS = (*life.WAYS, "fallAsleep", "wakeUp")
#: The ground does not move while he sits down and gets up, so where the drawings slide on it, the picture goes the other way (px, for each picture of the
#: way, beside where he stands; the last one stays). The child's drawings say themselves how far (`road` in life.json). The grown-up's shoes go back 3 points
#: while he gets up and do not while he sits down, so he sits down that much further back, a pixel every other tenth. The older man's do so at the
#: end of getting up: he comes forward by as much less while he takes up his cane.
SITS = {"middle": {"sit": [0, 0, 0, 0, -1, -1, -1, -2, -2, -3, -3, -4, -4, -5, -5, -6, -6, -7, -7, -8, -8, -8, -9],
                   "rise": [-9, -9, -9, -9, -9, -9, -9, -9, -9, -9, -9, -8, -8, -8, -7, -7, -6, -6, -6, -5, -5, -4, -4, -4, -3, -3, -3, -2, -2, -2, -1, -1, -1, -1, 0]},
        "old": {"rise": [0, 0, 0, 0, 0, 0, -1, -1, -1, -1, -2, -2, -2, -3, -3, -3, -4, -4, -4, -4, -5, -5, -5, -6, -6, -6, -6, -7, -7, -7, -8, -8, -8, -8, -8, -8, -8, -8,
                         -8, -8, -8, -8, -8, -7, -6, -5, -3, -2, -1, 0]}}
#: Pictures of a clip that are left out. One is no drawing but two of them laid over each other, a leg twice (the grown-up's first after the seat). The others
#: stand still, or nearly: a second more in which he has done one thing and not begun the next looks like a film that hangs. The grown-up settles
#: after getting up in every other picture, and a yawn is over when the hand is down.
LEAVES_OUT = {"middle.rise": (1, 25, 27, 29, 31, 32, 34, 35, 36), "child.yawn": tuple(range(36, 42)), "middle.yawn": (26, 27, 28)}
#: Pictures of another clip a clip goes through first, after the one it begins in. Without its second picture (above) the grown-up's getting up began with a
#: leg that came 10 points nearer in one tenth: now he draws it in through the sitting-down's own pictures, and then puts his hands on his knee.
LEADS_IN = {"middle.rise": ("sit", (24, 23, 22, 21, 20))}
#: Asleep his head has sunk on his breast. At the size of a widget nobody sees that his eyes are shut (the lead, 1 January 2027): with his head up he
#: looked awake all night. So he sleeps in this picture of nodding off, held, and everything about it is made of that clip's pictures, by their
#: numbers, a tenth each: falling asleep, slowly; the head that comes up a little and sinks again, every minute or two; and waking up.
SUNK = {"child": 11, "middle": 10, "old": 13}


def dozing(sunk: int) -> dict[str, tuple[str, str, list[int]]]:
    """The clips of his sleep: from which posture to which, and the pictures of nodding off between the first and the last."""
    sinks = [1, 1, 1, *(k for k in range(2, sunk) for _ in range(2)), sunk - 1]
    top = sunk - 4
    stirs = [*(k for k in range(sunk - 1, top, -1) for _ in range(2)), *[top] * 7, *(k for k in range(top + 1, sunk) for _ in range(2)), sunk - 1]
    return {"fallAsleep": ("seat", "sleep", sinks), "wakeUp": ("sleep", "seat", sinks[::-1]), "stir": ("sleep", "sleep", stirs)}


#: Ways that go the pictures of another one back. In the child's own drawings of getting up the shoes slide 9 points over the ground and jump 6 at the end; while
#: he sits down they stand still. Backwards he draws his legs in, pushes himself up with his hands and stands where he stood.
BACKWARDS = {"child.rise": "sit"}


@dataclass(frozen=True)
class Shot:
    """One picture of the film: the name it always goes by, its drawing, and how far it lies beside his place along the road (px of the
    widget, to the right)."""
    name: str
    pack: str
    frame: int | str
    offset: int = 0

    @property
    def picture(self) -> life.Picture:
        return life.Picture(self.pack, self.frame)


@dataclass(frozen=True)
class Clip:
    """One clip: the picture of each of its tenths and how far the ground goes back after each. `last`: the picture it ends in, the next
    clip's first. `first`: which picture of the round an act of the walk begins and ends on. `paced`: it has a pace of its own."""
    name: str
    kind: str
    start: str
    end: str
    shots: tuple[Shot, ...]
    ground: tuple[int, ...]
    last: Shot
    first: int = 0
    paced: bool = False

    @property
    def walks(self) -> bool:
        return self.start == self.end == "walk"


@dataclass
class Part:
    """A part of the film (section 5). `first`: the picture of the round it begins with."""
    at: int
    long: int
    kind: str
    name: str
    walks: bool = False
    place: int | None = None
    road: int | None = None
    first: int = 0


@dataclass
class Film:
    """A channel's film: for each tenth the picture, the ground's place under it and how far it goes back after it; and its parts."""
    age: str
    channel: str
    shots: list[Shot] = field(default_factory=list)
    places: list[int] = field(default_factory=list)
    speeds: list[int] = field(default_factory=list)
    parts: list[Part] = field(default_factory=list)

    def __len__(self) -> int:
        return len(self.shots)


class Library:
    """Everything one age can do."""

    def __init__(self, age: str):
        self.age = age
        self.foot = footing.read()[age]
        self.clips = dict(life.read().clips)
        #: acts.json's rows: an act with a pace of its own brings `ground` (px after each tenth) and `beside` (each picture's offset).
        self.rows = json.loads(ACTS.read_text(encoding="utf-8"))["clips"] if ACTS.is_file() else {}
        for name, row in self.rows.items():
            self.clips[name] = life.Clip(name, row["kind"], row["from"], row["to"], row["frames"], tuple(row["road"]),
                                         tuple(life.Picture(row["pack"], k) for k in row["take"]), row["what"])
        self.dozing = dozing(SUNK[age])

    @cached_property
    def offsets(self) -> dict[str, int]:
        return self.foot.offsets()

    def has(self, word: str) -> bool:
        return word in ("walk", "stop", "start") or word in self.dozing or f"{self.age}.{word}" in self.clips

    @lru_cache(None)
    def rest(self, posture: str) -> Shot:
        """The one picture of a rest; of the walk its first."""
        if posture in ("walk", "stand"):
            name = "walk.00" if posture == "walk" else "stand"
            picture = self.foot.picture(name)
            return Shot(name, picture.pack, picture.frame, self.offsets[name])
        picture = self.clips[f"{self.age}.nodOff"].pictures[SUNK[self.age]] if posture == "sleep" else self.clips[f"{self.age}.{posture}"].pictures[0]
        seated = posture in ("seat", "faceSeat", "sleep")
        return Shot(posture, picture.pack, picture.frame, self.offsets["stand"] + (self.slid("sit")[-1] if seated else 0))

    @lru_cache(None)
    def slid(self, word: str) -> list[int]:
        """How far each picture of the way `sit` or `rise`, and the one it ends in, lies beside where he stands."""
        row = self.clips[f"{self.age}.{word}"]
        by_hand = SITS.get(self.age, {}).get(word)
        if by_hand:
            return [*by_hand, *[by_hand[-1]] * (row.frames + 1 - len(by_hand))]
        gone = [round(sum(row.road[:k]) * clip_bake.PX_PER_UNIT) for k in range(row.frames + 1)]
        return [one - (gone[-1] if word == "rise" else 0) for one in gone]

    @lru_cache(None)
    def clip(self, word: str) -> Clip:
        """A clip by its word."""
        if word in self.foot.takes:
            take = self.foot.takes[word]
            shots = []
            for step in take:
                picture = self.foot.picture(step.name)
                shots.append(Shot(step.name, picture.pack, picture.frame, step.offset))
            if word == "walk":
                return Clip(word, "walk", "walk", "walk", tuple(shots), tuple(step.ground for step in take), shots[0])
            start, end = ("walk", "stand") if word == "stop" else ("stand", "walk")
            return Clip(word, "way", start, end, tuple(shots[:-1]), tuple(step.ground for step in take[:-1]), shots[-1])
        if word in self.dozing:
            start, end, pictures = self.dozing[word]
            nods = self.clip("nodOff").shots
            return Clip(word, "way" if word in WAYS else "act", start, end, (self.rest(start), *(nods[k] for k in pictures)), (0,) * (len(pictures) + 1), self.rest(end))
        if f"{self.age}.{word}" in BACKWARDS:
            other = self.clip(BACKWARDS[f"{self.age}.{word}"])
            return Clip(word, other.kind, other.end, other.start, (other.last, *reversed(other.shots[1:])), tuple(reversed(other.ground)), other.shots[0])
        row, own = self.clips[f"{self.age}.{word}"], self.rows.get(f"{self.age}.{word}", {})
        walk, walks = self.foot.takes["walk"], row.start == row.end == "walk"
        beside = own.get("beside") or [None] * row.frames
        if word in ("sit", "rise"):
            beside = [self.offsets["stand"] + one for one in self.slid(word)]
        first = own.get("first", 0)
        begins, ends = (self.clip("walk").shots[first],) * 2 if walks else (self.rest(row.start), self.rest(row.end))
        other, through = LEADS_IN.get(f"{self.age}.{word}", ("", ()))
        shots = [begins, *(self.clip(other).shots[k] for k in through)]
        pictures = [k for k in range(row.frames) if k not in LEAVES_OUT.get(f"{self.age}.{word}", ())]
        for k in pictures[1:]:
            offset = beside[k]
            if offset is None:
                offset = walk[(first + k) % len(walk)].offset if walks else begins.offset
            shots.append(Shot(f"{word}.{k:02d}", row.pictures[k].pack, row.pictures[k].frame, offset))
        ground = own.get("ground") or [walk[(first + k) % len(walk)].ground if walks else 0 for k in pictures]
        return Clip(word, "way" if word in WAYS else "act", row.start, row.end, tuple(shots), (*[0] * len(through), *ground), ends, first, "ground" in own)


@lru_cache(None)
def library(age: str) -> Library:
    return Library(age)


# ---------------------------------------------------------------------------------------------------------------------------
# From the page to the film

def phrases(text: str) -> list[list[str]]:
    """The words of each line of a page."""
    lines = (line.partition("#")[0].strip() for line in text.splitlines())
    return [[word.strip() for word in line.split(",") if word.strip()] for line in lines if line]


def film(age: str, channel: str, lines: list[list[str]], posture: str = "stand") -> Film:
    """Plays the words one after the other. Faults of the words themselves are raised; the rules are `faults`' matter."""
    shelf, made = library(age), Film(age, channel)
    place = phase = 0                                                  # where the ground lies, and in which picture of the round he is

    def part(kind: str, name: str, long: int, **more) -> None:
        last = made.parts[-1] if made.parts else None
        if last and kind == last.kind == "walk" and last.name == name:
            last.long += long                                          # one stretch of walk, however many words it took
            last.road = (last.road or 0) + more["road"]
            return
        made.parts.append(Part(len(made.shots), long, kind, name, **more))

    for line in lines:
        for word in line:
            head, _, count = word.partition(" ")
            if head.isdigit():
                shot = shelf.rest(posture)
                if posture == "walk":
                    raise ValueError(f"{age}.{channel}: he cannot rest in the walk ({', '.join(line)})")
                part("rest", posture, int(head), place=place)
                made.shots += [shot] * int(head)
                made.places += [place] * int(head)
                made.speeds += [0] * int(head)
                continue
            if head != "steps" and not shelf.has(head):
                raise ValueError(f"{age}.{channel}: there is no {head}")
            clip = shelf.clip("walk" if head == "steps" else head)
            if clip.start != posture or (posture == "walk" and clip.kind != "walk" and clip.first != phase):
                raise ValueError(f"{age}.{channel}: {head} begins in {clip.start}, picture {clip.first}, and he is in {posture}, picture {phase} ({', '.join(line)})")
            n = len(clip.shots)
            if clip.kind == "walk":
                pictures = [(phase + k) % n for k in range(int(count) if head == "steps" else n * int(count or 1))]
                phase = (phase + len(pictures)) % n
            else:
                pictures = list(range(n)) * int(count or 1)
            speeds = [clip.ground[k] for k in pictures]
            moves = clip.walks or clip.kind == "walk"
            part(clip.kind, clip.name, len(pictures), walks=clip.walks and clip.kind == "act", first=pictures[0] if clip.kind == "walk" else clip.first,
                 **({"place": place, "road": sum(speeds)} if moves else {}))
            made.shots += [clip.shots[k] for k in pictures]
            for speed in speeds:
                made.places.append(place)
                made.speeds.append(speed)
                place = (place + speed) % shelf.foot.strip
            posture = clip.end
    if made.shots and (posture, place, phase) != (_posture_of(made), 0, 0):
        raise ValueError(f"{age}.{channel}: the film does not close: it ends in {posture}, picture {phase}, the ground at {place}")
    return made


def _posture_of(made: Film) -> str:
    first = made.parts[0]
    return first.name if first.kind == "rest" else library(made.age).clip(first.name).start


def page(age: str, channel: str) -> Path:
    return SCORE / f"{age}.{channel}.txt"


@lru_cache(None)
def read(age: str, channel: str) -> Film:
    """The film of a channel, from its page."""
    lines = phrases(page(age, channel).read_text(encoding="utf-8"))
    first = lines[0][0].partition(" ")[0]
    posture = {"seat": "seat", "seatTired": "seat", "sleep": "sleep"}.get(channel, "stand")
    return film(age, channel, lines, posture if first.isdigit() else library(age).clip(first).start)


# ---------------------------------------------------------------------------------------------------------------------------
# To read

def at(tenth: int) -> str:
    return f"{tenth // 600}:{tenth % 600 / 10:04.1f}"


def small(word: str) -> bool:
    """A blink: a sign of life, and nothing that happens."""
    return "blink" in word.lower()


def told(made: Film) -> list[str]:
    """The film in lines, one a part."""
    found = []
    for part in made.parts:
        moves = f", the ground from {part.place}, {part.road} px" if part.road else ""
        found.append(f"{part.at // 600:2d}:{part.at % 600 / 10:04.1f}  {part.long / 10:5.1f} s  {part.kind:4s} {part.name}{moves}")
    return found


def channels(age: str) -> list[str]:
    """The channels `age` has a page for."""
    return [name for name in MINUTES if page(age, name).is_file()]


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("age", choices=AGES)
    parser.add_argument("channel")
    args = parser.parse_args(argv)
    print("\n".join(told(read(args.age, args.channel))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
