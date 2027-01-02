#!/usr/bin/env python3
"""The score of the one film (docs/plans/2027-01-01-widget-film.md, sections 3.2 to 5): what the person does, tenth by tenth, and where the
ground lies under the feet.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/score.py                      # the faults of every channel (exit 1), or its numbers
    $P -I -B tools/widget-film/score.py --print child walk    # the film of a channel, one line a part, with its times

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

The clips are life.json's and acts.json's (the small acts, made by small_acts.py). The walk, the stop and the setting-off are footing.json's.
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
#: A rest an entry of the day may change in (section 5): this long at least. Through such rests the day comes into a film and leaves it, so there is one each
#: time he is in the posture a channel has its door in, between coming into it and leaving it.
DOOR, DOORS = 15, {"seat": "stand", "seatTired": "stand", "sleep": "seat", "run": "stand"}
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
#: Pictures of a clip that are no drawings but two of them laid over each other (a leg twice). They are left out.
LEAVES_OUT = {"middle.rise": (1,)}
#: Pictures of another clip a clip goes through first, after the one it begins in. Without its second picture (above) the grown-up's getting up began with a
#: leg that came 10 points nearer in one tenth: now he draws it in through the sitting-down's own pictures, and then puts his hands on his knee.
LEADS_IN = {"middle.rise": ("sit", (24, 23, 22, 21, 20))}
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

    @cached_property
    def offsets(self) -> dict[str, int]:
        return self.foot.offsets()

    def has(self, word: str) -> bool:
        return word in ("walk", "stop", "start") or f"{self.age}.{word}" in self.clips

    @lru_cache(None)
    def rest(self, posture: str) -> Shot:
        """The one picture of a rest; of the walk its first."""
        if posture in ("walk", "stand"):
            name = "walk.00" if posture == "walk" else "stand"
            picture = self.foot.picture(name)
            return Shot(name, picture.pack, picture.frame, self.offsets[name])
        name = f"{self.age}.{posture}"
        if posture == "sleep" and f"{name}Still" in self.clips:         # a cleaner drawing of the same
            name += "Still"
        picture = self.clips[name].pictures[0]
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
# The rules (section 4, and Roger's words of 1 January 2027: every act has a reason one can see)

#: What a person does without being touched, and why. Whatever is not here is an answer to a finger: a nod, a laugh, a wave, and every look at us (Roger,
#: 14 November 2026: the look-around that turns to us is unnecessary).
REASONS = {
    "lookFar": "the water: he stops to look out", "lookUp": "the sky", "lookUpWalk": "the sky", "seatLookUp": "the sky",
    "lookDownWalk": "where he puts his feet; the child and the grown-up, seldom", "seatLookDown": "the ground beside him",
    "stretch": "after standing or sitting a while", "backStretch": "after standing or sitting a while",
    "scratchHead": "after getting up from a rest, before he walks on", "dashWalk": "the child is lively", "run": "a workout",
    "yawn": "he is tired", "nodOff": "he is tired", "sleepBreath": "asleep",
}
#: Never by himself: the older man looks ahead (Roger, 27 November 2026).
NOT_OLD = {"lookDownWalk", "lookDown", "seatLookDown"}
NOT_FINE, NOT_TIRED = {"yawn", "nodOff"}, {"stretch", "run", "trick", "dashWalk"}
#: The same thing in two postures: nothing comes twice within a minute, and a look up is a look up.
SAME = {"lookUpWalk": "lookUp", "seatLookUp": "lookUp", "lookDownWalk": "lookDown", "seatLookDown": "lookDown", "backStretch": "stretch"}
AGAIN = 600
#: Something every so often, in tenths: from one thing that happens to the next, where a stop, a setting-off, a sitting down and a getting up are
#: things too. Between the beginnings of two acts there are five seconds at the least. Asleep, his head sinks now and then and never in a rhythm.
LEAST, MOST = 50, {"child": 150, "middle": 150, "old": 180}
TURNS = ("stop", "start", "sit", "rise")
ASLEEP = (250, 400)
#: So many acts in the same order (a sitting down is one of them) come again no sooner than after so many tenths. The older man has the fewest.
ORDER, ORDER_AGAIN = {"child": 4, "middle": 4, "old": 5}, 1800
#: From the moment he sets off to the stand: 14 to 26 s, the older man 18 to 30; the whole rounds there are come to a little less
#: at the lower end (the lead's yes of 1 January 2027 to 13.6 and 15.3 s).
STRETCH = {"child": (135, 260), "middle": (135, 260), "old": (146, 300)}
#: The longest time on the spot between two stretches of walk, where he does not sit down; the rests beside an act; the long rest, in which the
#: day may change: every third stop at the latest has one.
ON_THE_SPOT, REST, LONG_REST, LATEST_LONG = 90, (8, 15), 30, 3


def small(word: str) -> bool:
    """A blink: a sign of life, and nothing that happens."""
    return "blink" in word.lower()


def acts(made: Film) -> list[Part]:
    return [part for part in made.parts if part.kind == "act" and not small(part.name)]


def at(tenth: int) -> str:
    return f"{tenth // 600}:{tenth % 600 / 10:04.1f}"


def faults(made: Film) -> list[str]:
    """What in a film is against the rules, one sentence each."""
    wrong, whole = [], len(made)
    who = f"{made.age}.{made.channel}"

    def after(one: Part, other: Part) -> int:
        return (other.at - one.at) % whole or whole

    minutes = MINUTES.get(made.channel)
    if minutes and whole != minutes * 600:
        wrong.append(f"{who}: {whole} tenths, not {minutes} minutes")
    wrong += [f"{who}: he rests at {at(part.at)} with the ground at {part.place}" for part in made.parts if part.kind == "rest" and part.place]
    for tenth in range(whole):                                           # the ground never jumps
        if (made.places[tenth] + made.speeds[tenth]) % library(made.age).foot.strip != made.places[(tenth + 1) % whole]:
            wrong.append(f"{who}: the ground jumps at {at(tenth)}")
    happens = acts(made)
    barred = (NOT_TIRED if "Tired" in made.channel or made.channel == "sleep" else NOT_FINE) | (NOT_OLD if made.age == "old" else set())
    wrong += [f"{who}: {part.name} at {at(part.at)} has no reason" for part in happens if part.name not in REASONS or part.name in barred]
    awake = [part for part in happens if part.name != "sleepBreath"]
    for one, other in zip(awake, [*awake[1:], *awake[:1]]):
        if after(one, other) < LEAST:
            wrong.append(f"{who}: {after(one, other) / 10:.1f} s from {one.name} ({at(one.at)}) to {other.name}")
    things = [part for part in made.parts if part in happens or part.name in TURNS]
    if made.channel != "sleep":
        for one, other in zip(things, [*things[1:], *things[:1]]):
            if after(one, other) > MOST[made.age]:
                wrong.append(f"{who}: {after(one, other) / 10:.1f} s from {one.name} ({at(one.at)}) to {other.name}, and nothing happens")
    for n, one in enumerate(awake):
        again = next((other for other in [*awake[n + 1:], *awake[:n]] if SAME.get(other.name, other.name) == SAME.get(one.name, one.name)), one)
        if after(one, again) < AGAIN:
            wrong.append(f"{who}: {one.name} at {at(one.at)} and {again.name} {after(one, again) / 10:.1f} s later")
    order, row_of = ORDER[made.age], [part for part in made.parts if part in awake or part.name == "sit"]
    rows = [(tuple(row_of[(n + k) % len(row_of)].name for k in range(order)), row_of[n]) for n in range(len(row_of))] if len(row_of) > order else []
    for n, (row, one) in enumerate(rows):
        if any(other == row and after(one, two) < ORDER_AGAIN for other, two in rows[n + 1:]):
            wrong.append(f"{who}: {' - '.join(row)} at {at(one.at)} and again within {ORDER_AGAIN // 600} minutes")
    wrong += _reasons(made, who)
    if made.channel.startswith("walk") and made.channel in MINUTES:
        wrong += _stops(made, who)
    if made.channel in DOORS:
        wrong += _doors(made, who)
    return wrong


def _doors(made: Film, who: str) -> list[str]:
    """Each time he is in the posture of the door, one rest there is long enough for a change of entry."""
    wrong, posture = [], DOORS[made.channel]
    inside = [part.kind == "rest" and part.name == posture or part.kind == "act" and library(made.age).clip(part.name).start == posture for part in made.parts]
    if all(inside) or not any(inside):
        return [f"{who}: he never comes into his {posture} or never leaves it"]
    first = inside.index(False)
    parts, inside = made.parts[first:] + made.parts[:first], inside[first:] + inside[:first]
    stay: list[Part] = []
    for part, here in zip([*parts, parts[0]], [*inside, False]):
        if here:
            stay.append(part)
        elif stay:
            if not any(one.kind == "rest" and one.long >= DOOR for one in stay):
                wrong.append(f"{who}: no rest of {DOOR / 10} s in the {posture} at {at(stay[0].at)}")
            stay = []
    return wrong


def _reasons(made: Film, who: str) -> list[str]:
    """The acts whose reason lies in what was before."""
    wrong, parts = [], made.parts
    for n, part in enumerate(parts):
        before = [parts[n - k] for k in (1, 2, 3)]
        still = [one for one in before if not (one.kind == "act" and small(one.name))]
        if part.name in ("stretch", "backStretch") and not (still[0].kind == "rest" and still[0].long >= LONG_REST or "rise" in [one.name for one in before[:2]]):
            wrong.append(f"{who}: {part.name} at {at(part.at)}, and he has not stood for a while")
        if part.name == "scratchHead" and "rise" not in [one.name for one in before[:2]]:
            wrong.append(f"{who}: scratchHead at {at(part.at)}, and he did not just get up")
        if part.kind == "act" and before[0].kind == "act" and not small(part.name) and not small(before[0].name):
            wrong.append(f"{who}: {part.name} follows {before[0].name} at once ({at(part.at)})")
    breaths = [part.at for part in parts if part.name == "sleepBreath"]
    gaps = [(b - a) % len(made) for a, b in zip(breaths, [*breaths[1:], *breaths[:1]])] if len(breaths) > 1 else []
    wrong += [f"{who}: his head sinks again after {gap / 10:.1f} s" for gap in gaps if gap < ASLEEP[0]]
    woke = [part.at for part in parts if part.name == "wakeUp"]
    wrong += [f"{who}: his head does not sink for {gap / 10:.1f} s from {at(begun)}" for begun, gap in zip(breaths, gaps)
              if gap > ASLEEP[1] and not any((one - begun) % len(made) < gap for one in woke)]
    wrong += [f"{who}: his head sinks in a rhythm ({one / 10:.1f} s twice)" for one, other in zip(gaps, [*gaps[1:], *gaps[:1]]) if len(gaps) > 1 and abs(one - other) < 10]
    return wrong


def _stops(made: Film, who: str) -> list[str]:
    """Out walking: the stretches, the stops and their rests."""
    wrong, parts = [], made.parts
    sets_off = [n for n, part in enumerate(parts) if part.name == "start"]
    since = 0
    for one, other in zip(sets_off, [*sets_off[1:], sets_off[0] + len(parts)]):
        run = [parts[n % len(parts)] for n in range(one, other)]
        stop = next(n for n, part in enumerate(run) if part.name == "stop")
        walked, stands, begun = sum(part.long for part in run[:stop + 1]), run[stop + 1:], at(parts[one].at)
        least, most = STRETCH[made.age]
        if not least <= walked <= most:
            wrong.append(f"{who}: {walked / 10:.1f} s of walk from {begun}")
        if sum(part.long for part in stands) > ON_THE_SPOT and not any(part.name == "sit" for part in stands):
            wrong.append(f"{who}: {sum(part.long for part in stands) / 10:.1f} s on the spot after the walk from {begun}")
        if sum(part.kind == "act" and not small(part.name) for part in stands) > 1:
            wrong.append(f"{who}: more than one act at the stop after the walk from {begun}")
        for n, part in enumerate(stands):
            if part.kind == "rest" and part.name == "stand" and not REST[0] <= part.long <= REST[1] and part.long < LONG_REST:
                wrong.append(f"{who}: a rest of {part.long / 10:.1f} s at {at(part.at)}")
            if part.kind != "rest" and not all(0 <= k < len(stands) and stands[k].kind == "rest" for k in (n - 1, n + 1)):
                wrong.append(f"{who}: no rest beside {part.name} at {at(part.at)}")
        since = 0 if any(part.kind == "rest" and part.long >= LONG_REST for part in stands) else since + 1
        if since >= LATEST_LONG:
            wrong.append(f"{who}: {since} stops without a long rest by {begun}")
    return wrong


# ---------------------------------------------------------------------------------------------------------------------------
# To read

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
    parser.add_argument("--print", nargs=2, metavar=("AGE", "CHANNEL"))
    args = parser.parse_args(argv)
    if args.print:
        print("\n".join(told(read(*args.print))))
        return 0
    wrong = []
    for age in AGES:
        for channel in channels(age):
            made = read(age, channel)
            found = faults(made)
            wrong += found
            happens = acts(made)
            shots = {shot.name for shot in made.shots}
            counted = {name: sum(part.name == name for part in happens) for name in sorted({part.name for part in happens})}
            print(f"{age}.{channel}: {len(made) / 600:g} min, {len(shots)} pictures, {len(happens)} acts ({', '.join(f'{name} {n}' for name, n in counted.items())}), "
                  f"{len(found)} faults")
    for one in wrong[:60]:
        print("FAIL:", one)
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
