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
- `stopShort`: the stop of somebody who stops to do something at once.

`#` begins a remark. The last line goes over into the first. The answers to a finger and the moments of the day (`APART`) are no film that goes round: there
each is a stretch for itself, from a lead-in to a calm rest in which the day takes over, and the remark before it says which:

    # answer: trick 3                                                       # moment: up
    walk 3, stopShort, trick, 7, start, walk *, stop, 4, sit, 45            20, wakeUp, 22, rise, 3, stretch, 15, start, ...

The number is the touch of a row it answers. An answer out of the walk comes once for each round of the strip, with the ground at another place, and `walk *`
is as many rounds as he then needs until he stops with the ground at 0, two at the least; `walk 8+`: eight at the least. `Film.stretches` has them all. The last
calm rest goes on to the end of a minute.

The next person comes up from behind (`# arrive`) in a stretch of that kind too: `nobody 90`, nobody is in the picture for nine seconds; `comes`, the last tenths before the
place, in which the ground gathers speed under the one who comes, whom one sees from the tenth on in which he is near it (passage.py); then the walk goes on in the
middle of a round, and `steps` ends it.

Everything else follows from that: `film()` gives the picture of each tenth by a name that stays (`walk.09`, `lookFar.07`, `stand`), how far it lies
beside his place, the ground's place under it, and the parts of section 5. An act begins and ends in the very picture its neighbours show, so its first
picture goes by their name and its last is the next one's first: no picture is doubled at a seam and none is left out.

The clips are life.json's and acts.json's (the small acts, made by small_acts.py). The walk, the stop and the setting-off are footing.json's. What he may do,
when and how often is rules.py's matter.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field, replace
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
#: The film's length by channel, in minutes (section 4); and the channels whose lines are stretches for themselves, as long as they need. A font's table
#: can have a film begin again after so many minutes, and after no others.
MINUTES = {"walk": 20, "walkTired": 10, "seat": 10, "seatTired": 10, "sleep": 10, "run": 1}
APART = ("walkAnswers", "seatAnswers", "sleepAnswers", "moments", "arrive")
ROUND = (1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30, 60)
#: The remark before a stretch.
MARK = re.compile(r"^# (?:answer: (?P<name>\w+) (?P<order>\d)|moment: (?P<moment>\w+)|(?P<arrive>arrive))$", re.MULTILINE)
#: As many rounds as it takes, and how many at the least.
ROUNDS = re.compile(r"\*|(\d+)\+")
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
#: after getting up in every other picture, and a yawn is over when the hand is down. Who bends down to get his breath back does so at once, and so does the older man
#: what he has stopped for: the first pictures, in which one sees no more than a lid, are left out; and with the last one of his breath he is on his way a moment sooner.
#: So are they in what answers a finger: the system takes its two
#: seconds, and after them four more tenths in which nothing stirs look like a widget that has not noticed (`check.late`).
LEAVES_OUT = {"middle.rise": (1, 25, 27, 29, 31, 32, 34, 35, 36), "child.yawn": tuple(range(36, 42)), "middle.yawn": (26, 27, 28),
              "child.kneesRestUp": (1,), "middle.kneesRest": (1,), **{f"old.{word}": (1, 2) for word in ("caneRest", "sit", "yawn", "waveStand", "enough")},
              "middle.waveStand": (1, 2, 3), "middle.trick": (1,), "middle.seatWave": (1, 2), "old.trick": (1, 2, 3, 4),
              "child.seatWave": (1, 2, 3, 4), "old.seatWave": (1, 2, 3, 4), "old.deepBreath": (1, 29)}
#: And the pictures of the stop that `stopShort` leaves out. Somebody who stops for something does it as soon as he stands. The last pictures of the whole stop look like
#: the one of the stand, and with them, and a rest behind, he stood for nearly a second: one reader of 1 January 2027 had forgotten the run by then, or thought
#: nothing would come of the finger; another saw him "standing straight as a post first and only then folding. Nobody out of breath does that".
#: So the child and the grown-up are on both feet with the last step, and the older man draws his cane in with it.
#: The child's has besides one whole round of plain walk in it before he brakes. Who has run, or whom a finger stops, brakes at once: from the picture on in which his
#: legs are again where they are in the first one.
SHORT = {"child": (*range(11), 20, 21, 22), "middle": (10, 11, 12, 13, 14), "old": (21, 22, 24, 25, 26, 27)}
#: Without those pictures the ground has to come to rest sooner, so these stops have places and a ground of their own: for each picture how far it lies beside his
#: place, and how far the ground goes, from the walk's pace down to nothing. The child's ground goes exactly one round less than in the whole stop, the grown-up's
#: as far as there. check.py measures the shoes, on all four roads.
BRAKES = {"child": ((-4, 23), (-7, 22), (-5, 20), (-4, 17), (-6, 14), (-6, 11), (-3, 7), (-1, 3), (-1, 1)),
          "middle": ((-2, 21), (-1, 20), (-5, 20), (-3, 19), (-4, 17), (-5, 14), (-4, 11), (-4, 8), (-5, 5), (-5, 3))}
#: Pictures of another clip a clip goes through first, after the one it begins in. Without its second picture (above) the grown-up's getting up began with a
#: leg that came 10 points nearer in one tenth: now he draws it in through the sitting-down's own pictures, and then puts his hands on his knee.
LEADS_IN = {"middle.rise": ("sit", (24, 23, 22, 21, 20))}
#: Asleep his head has sunk on his breast. At the size of a widget nobody sees that his eyes are shut (the lead, 1 January 2027): with his head up he
#: looked awake all night. So he sleeps in this picture of nodding off, held, and everything about it is made of that clip's pictures, by their
#: numbers, a tenth each: falling asleep, slowly; the head that comes up a little and sinks again, every minute or two; and waking up.
SUNK = {"child": 11, "middle": 10, "old": 13}
#: The pictures next to that one look the same. He falls asleep through them; but waking up, which answers a finger too, begins with the first picture in which one sees it:
#: the older man's head did not stir for 1.4 s.
WAKES = {"child": 9, "middle": 9, "old": 7}


def dozing(sunk: int, first: int) -> dict[str, tuple[str, str, list[int]]]:
    """The clips of his sleep: from which posture to which, and the pictures of nodding off between the first and the last."""
    sinks = [1, 1, 1, *(k for k in range(2, sunk) for _ in range(2)), sunk - 1]
    top = sunk - 4
    stirs = [*(k for k in range(sunk - 1, top, -1) for _ in range(2)), *[top] * 7, *(k for k in range(top + 1, sunk) for _ in range(2)), sunk - 1]
    return {"fallAsleep": ("seat", "sleep", sinks), "wakeUp": ("sleep", "seat", [first, *(k for k in sinks[::-1] if k < first)]), "stir": ("sleep", "sleep", stirs)}


#: Clips that are another one with two steps of it again and again: which, the first and the last picture of these steps, and how many times more. The child's dash (3.0 s)
#: and the grown-up's jog (3.0 s) have a longer one each (5.1 and 5.0 s), one for the end of a workout (`runWalk`, 7.2 and 6.0 s), and one that goes on for three
#: quarters of a minute while there is one (`runs`).
LONGER = {**{f"child.{word}": ("dashWalk", 14, 20, times) for word, times in (("dashLongWalk", 3), ("runWalk", 6), ("runs", 58))},
          **{f"middle.{word}": ("jogWalk", 10, 19, times) for word, times in (("jogLongWalk", 2), ("runWalk", 3), ("runs", 43))}}
#: The pictures of a run in which he is in the air, and no shoe minds it if the ground goes a pixel or two more or less. A run has to come to whole rounds of the walk, so that
#: the ground lies in it again as before, and the steps do not: what is missing, or too much, is shared out among these tenths.
GIVES = {"child.dashWalk": (14, 17, 18, 20), "middle.jogWalk": (8, 9, 10, 13, 14, 15, 18, 19, 20, 23, 24, 25, 28)}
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


#: The picture of a tenth in which nobody is there: it has no drawing.
NOBODY = Shot("nobody", "", "")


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
        return self.end == "walk" and self.start in ("walk", "nobody")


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
class Stretch:
    """An answer, or a moment of the day, in a film made of them: its first tenth, the one at which it begins after its lead-in, and the calm rest at its end.
    `order`: which touch of a row it answers, 0 for a moment; `posture`: what he does in the lead-in; `place`: where the ground lies in its first tenth."""
    name: str
    order: int
    posture: str
    at: int
    act: int
    calm: int
    place: int


@dataclass
class Film:
    """A channel's film: for each tenth the picture, the ground's place under it and how far it goes back after it; its parts; and its stretches, where
    it is made of them."""
    age: str
    channel: str
    shots: list[Shot] = field(default_factory=list)
    places: list[int] = field(default_factory=list)
    speeds: list[int] = field(default_factory=list)
    parts: list[Part] = field(default_factory=list)
    stretches: list[Stretch] = field(default_factory=list)

    def __len__(self) -> int:
        return len(self.shots)

    @cached_property
    def ends(self) -> frozenset[int]:
        """The tenths after which the next one of this film is never shown: the last of every stretch. None in a film that goes round."""
        return frozenset((one.at or len(self)) - 1 for one in self.stretches)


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
        self.dozing = dozing(SUNK[age], WAKES[age])

    @cached_property
    def offsets(self) -> dict[str, int]:
        return self.foot.offsets()

    def has(self, word: str) -> bool:
        return (word in ("walk", "stop", "stopShort", "start", "comes") or word in self.dozing or f"{self.age}.{word}" in LONGER
                or f"{self.age}.{word}" in self.clips)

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
        if word == "stopShort":
            stop = self.clip("stop")
            shots, ground = zip(*(one for k, one in enumerate(zip(stop.shots, stop.ground)) if k not in SHORT[self.age]))
            if self.age in BRAKES:
                shots, ground = tuple(replace(shot, offset=beside) for shot, (beside, _) in zip(shots, BRAKES[self.age])), tuple(road for _, road in BRAKES[self.age])
            return replace(stop, name=word, shots=shots, ground=ground)
        if word == "comes":
            return self.comes()
        if word in self.dozing:
            start, end, pictures = self.dozing[word]
            nods = self.clip("nodOff").shots
            return Clip(word, "way" if word in WAYS else "act", start, end, (self.rest(start), *(nods[k] for k in pictures)), (0,) * (len(pictures) + 1), self.rest(end))
        if f"{self.age}.{word}" in LONGER:
            other, first, last, times = LONGER[f"{self.age}.{word}"]
            short = self.clip(other)
            pictures = [*range(last + 1), *list(range(first, last + 1)) * times, *range(last + 1, len(short.shots))]
            ground = [short.ground[k] for k in pictures]
            gives = [n for n, k in enumerate(pictures) if k in GIVES[f"{self.age}.{other}"]]
            more = round(sum(ground) / self.foot.round) * self.foot.round - sum(ground)
            for n, at in enumerate(gives):
                ground[at] += (n + 1) * more // len(gives) - n * more // len(gives)
            return replace(short, name=word, shots=tuple(short.shots[k] for k in pictures), ground=tuple(ground))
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

    def comes(self) -> Clip:
        """The tenths in which the ground gathers speed under somebody who walks in, and the picture of his walk in which he is at his place. Until he is near it the
        pictures that are opened once show him (`comeUp`), and here is nobody."""
        import passage                                                     # it stands on this module

        walk, come = self.clip("walk").shots, passage.coming(self.age, passage.AWAY[0])
        long = passage.GATHER[self.age]
        unseen = passage.near(self.age) - (len(come.shots) - long)
        shots = tuple(NOBODY if k < unseen else Shot(f"comes.{k:02d}", shot.pack, shot.frame, shot.offset + x)
                      for k, (shot, x) in enumerate(zip(come.shots[-long:], come.x[-long:])))
        if any(come.speeds[:-long]):
            raise ValueError(f"{self.age}: the ground moves before he comes")
        return Clip("comes", "act", "nobody", "walk", shots, come.speeds[-long:], walk[come.step], (come.step - long) % len(walk), True)


@lru_cache(None)
def library(age: str) -> Library:
    return Library(age)


# ---------------------------------------------------------------------------------------------------------------------------
# From the page to the film

def phrases(text: str) -> list[list[str]]:
    """The words of each line of a page."""
    lines = (line.partition("#")[0].strip() for line in text.splitlines())
    return [[word.strip() for word in line.split(",") if word.strip()] for line in lines if line]


def begins(age: str, words: list[str]) -> str:
    """The posture a page or a line begins in: the one its first clip begins in."""
    clip = next(word.partition(" ")[0] for word in words if not word.isdigit())
    return {"steps": "walk", "nobody": "nobody"}.get(clip) or library(age).clip(clip).start


def play(age: str, channel: str, lines: list[list[str]], posture: str, place: int = 0) -> tuple[Film, str, int, int]:
    """Plays the words one after the other, from a posture and a place of the ground on: the film, and the posture, the picture of the round and the place of
    the ground at its end. Faults of the words themselves are raised; the rules are rules.py's matter."""
    shelf, made, phase = library(age), Film(age, channel), 0

    def part(kind: str, name: str, long: int, **more) -> None:
        last = made.parts[-1] if made.parts else None
        if last and kind == last.kind == "walk" and last.name == name and (more["first"] or not last.first):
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
            if head == "nobody" == posture:
                part("nobody", "nobody", int(count))
                made.shots += [NOBODY] * int(count)
                made.places += [0] * int(count)
                made.speeds += [0] * int(count)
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
            if clip.start == "nobody":
                phase = (clip.first + n) % len(shelf.clip("walk").shots)
            posture = clip.end
    return made, posture, phase, place


def film(age: str, channel: str, lines: list[list[str]], posture: str | None = None) -> Film:
    """A film that goes round."""
    posture = posture or begins(age, [word for line in lines for word in line])
    made, ends, phase, place = play(age, channel, lines, posture)
    if (ends, phase, place) != (posture, 0, 0):
        raise ValueError(f"{age}.{channel}: the film does not close: it ends in {ends}, picture {phase}, the ground at {place}")
    return made


def apart(age: str, channel: str, text: str) -> Film:
    """A film made of stretches, one behind the other, from a page."""
    foot, whole = library(age).foot, Film(age, channel)
    around = foot.strip // foot.round
    marks = list(MARK.finditer(text))
    for mark, then in zip(marks, [*marks[1:], None]):
        name, order = mark["name"] or mark["moment"] or mark["arrive"], int(mark["order"] or 0)
        words = [word for line in phrases(text[mark.end():then.start() if then else None]) for word in line]
        posture, places = begins(age, words), [0]
        least = max([2, *(int(found[1]) for word in words if (found := ROUNDS.search(word)) and found[1])])
        if posture == "walk":
            places = [(sum(library(age).clip("start").ground) + k * foot.round) % foot.strip for k in range(around)]
        for place in places:
            for rounds in range(least, least + around):
                made, _, _, ends = play(age, channel, [[ROUNDS.sub(str(rounds), word) for word in words]], posture, place)
                if ends == 0:
                    break
            else:
                raise ValueError(f"{age}.{channel}: {name} does not end with the ground at 0")
            at = len(whole)
            whole.stretches.append(Stretch(name, order, posture, at, at + made.parts[1].at, at + made.parts[-1].at, place))
            for part in made.parts:
                part.at += at
            whole.parts += made.parts
            whole.shots += made.shots
            whole.places += made.places
            whole.speeds += made.speeds
    left = next(minutes for minutes in ROUND if minutes * 600 >= len(whole)) * 600 - len(whole)
    whole.parts[-1].long += left
    for row in (whole.shots, whole.places, whole.speeds):
        row += row[-1:] * left
    return whole


def page(age: str, channel: str) -> Path:
    return SCORE / f"{age}.{channel}.txt"


@lru_cache(None)
def read(age: str, channel: str) -> Film:
    """The film of a channel, from its page."""
    text = page(age, channel).read_text(encoding="utf-8")
    if channel in APART:
        return apart(age, channel, text)
    return film(age, channel, phrases(text))


# ---------------------------------------------------------------------------------------------------------------------------
# To read

def at(tenth: int) -> str:
    return f"{tenth // 600}:{tenth % 600 / 10:04.1f}"


def small(word: str) -> bool:
    """A blink: a sign of life, and nothing that happens."""
    return "blink" in word.lower()


def told(made: Film) -> list[str]:
    """The film in lines, one a part."""
    found, begun = [], {one.at: one for one in made.stretches}
    for part in made.parts:
        if part.at in begun:
            one = begun[part.at]
            touch = f", touch {one.order}" if one.order else ""
            found.append(f"{one.name}{touch}: out of the {one.posture}, the ground from {one.place}, its lead-in {(one.act - one.at) / 10} s, calm after {(one.calm - one.at) / 10} s")
        moves = f", the ground from {part.place}, {part.road} px" if part.road else ""
        found.append(f"{part.at // 600:2d}:{part.at % 600 / 10:04.1f}  {part.long / 10:5.1f} s  {part.kind:4s} {part.name}{moves}")
    return found


def channels(age: str) -> list[str]:
    """The channels `age` has a page for."""
    return [name for name in (*MINUTES, *APART) if page(age, name).is_file()]


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("age", choices=AGES)
    parser.add_argument("channel")
    args = parser.parse_args(argv)
    print("\n".join(told(read(args.age, args.channel))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
