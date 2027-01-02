#!/usr/bin/env python3
"""The score of the film at thirty pictures a second (the coordinator's order of 2 January 2027, 01:46 in Seattle; docs/handoffs/widget-film.md).

The clock stays the old one's (../score.py): parts, rests, answers and moments begin and end on whole tenths, and the table between the bake and the widget does not
change. But every tenth has three pictures of him and three places of the ground. A page of words is read as before:

    12, sit, 40, rise, 3, start, walk 3, dash, walk 2, stop

- a number: he rests where he is for so many tenths; `walk 3`: three rounds of his walk; `steps 2`: so many tenths of it on; any other word is a clip;
- `stop[:33]`, `jump[3:]`: a clip without some of the pictures it has beside a rest, where he stands still already or still: when a finger has come, his stop runs straight
  into what he answers.

What he can do lies in folders, one for a clip (cut.py says how they are made), and the pictures in them are the ones played: his neighbours' own are not among them.
Loops and rests are the drawings there were. Where each picture lies beside his place and how far the ground goes under it is in ground.json, which settle.py
solves from the drawings.
"""
from __future__ import annotations

import json
import os
import re
import sys
from dataclasses import dataclass, field, replace
from functools import cached_property, lru_cache
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import score  # noqa: E402

BAKE = HERE.parents[1] / "widget-bake"
#: The clips' folder while the work goes on; they are some hundred megabytes, so they are not in the repository yet.
CLIPS = Path(os.environ.get("LONGROAD_THIRTY_CLIPS", "/tmp/claude-0/s/738872949850/scratchpad/lanes/takes30"))
GROUND = HERE / "ground.json"
AGES = ("child", "middle", "old")
#: Pictures of the film in a tenth of a second.
FINE = 3
#: The drawings' px to a figure unit, and the widget's (three a point).
DRAWN, WIDGET = 0.48, 0.21
#: The walk of each: its folder, its pictures a round; the ground's px in a round, and the strip's length.
WALKS = {"child": ("drawn-frames/walk", 30, 240, 1440), "middle": ("drawn-ages/middle-walk-v4", 30, 214, 1498), "old": ("drawn-ages/old-walk-v4b", 45, 142, 1278)}
#: Clips that are another one backwards: their pictures are the same and are counted once. The child's own take of getting up is drawn on twos, its shoes slide all the
#: way and it ends in another scarf; in the take of his sitting down the shoes stand still and everything moves, and backwards it is how one gets up from the ground:
#: the feet come in, the hands push behind him, his weight goes over his feet, he rises and his arms come down.
BACKWARDS = {"child.rise": "sit"}
#: How many of the walk's own pictures go with a clip after it: with the setting-off, and with a run of a few steps. His last and his first step are shorter than those of the walk, so
#: the ground would lie elsewhere under his steps after a rest than before it; it has to lie as it did (the answers to a finger are made for one place under each step), so it goes a
#: little faster than his shoes say, and the more pictures share that, the less it is in each. They are the walk's pictures and cost none.
PADS = {"child.start": 30, "child.dash": 54, "middle.start": 90, "middle.jog": 60, "old.start": 90}
#: Pictures left out of the middle of a clip, from the first of them up to the one that is shown again: he holds still there for so long that one sees a picture and not him.
HELD = {"middle.stretch": (42, 54), "old.backStretch": (50, 53)}
#: The one picture of each rest.
RESTS = {"child.stand": ("drawn-frames/stand", "frame-00.png"), "child.seat": ("drawn-frames/seated", "frame-00.png"),
         "middle.stand": ("drawn-ages/rest-middle-stand", "rest.png"), "middle.seat": ("drawn-ages/rest-middle-seat", "rest.png"),
         "old.stand": ("drawn-ages/rest-old-stand", "rest.png"), "old.seat": ("drawn-ages/rest-old-seat", "rest.png")}


@dataclass(frozen=True)
class Drawing:
    """A file, his ground point in it, and its px to a figure unit."""
    file: str
    x: float
    y: float
    px: float


@dataclass(frozen=True)
class Shot:
    """One picture of the film: the name it always goes by, its drawing, and how far it lies beside his place (px of the widget, to the right; a part of one too,
    for a picture is brought to its size once)."""
    name: str
    drawing: Drawing
    offset: float = 0.0


@dataclass(frozen=True)
class Clip:
    """One clip: its pictures, and how far the ground goes back into each from the one before (`into`), and from the last into the neighbour's first (`after`)."""
    name: str
    kind: str
    start: str
    end: str
    shots: tuple[Shot, ...]
    into: tuple[int, ...]
    after: int
    first: int = 0
    then: int = 0

    @property
    def walks(self) -> bool:
        return self.start == self.end == "walk"


@dataclass
class Film:
    """A page played: for every picture what is shown, the ground's place under it and how far the ground came to it; and the parts, in tenths."""
    age: str
    name: str
    shots: list[Shot] = field(default_factory=list)
    places: list[int] = field(default_factory=list)
    speeds: list[int] = field(default_factory=list)
    parts: list[score.Part] = field(default_factory=list)

    def __len__(self) -> int:
        return len(self.shots)


@lru_cache(None)
def _build(folder: Path) -> dict:
    return json.loads((folder / "build.json").read_text(encoding="utf-8"))


def even(round_: int, long: int, k: int) -> int:
    """The ground's place at the walk's picture `k`, from the round's beginning: whole px, and at whole tenths the contract's own (section 5 of the plan)."""
    return (2 * round_ * k + long) // (2 * long)


class Library:
    """Everything one age can do at thirty pictures a second."""

    def __init__(self, age: str):
        self.age = age
        self.pack, self.long, self.round, self.strip = WALKS[age]
        self.table = json.loads(GROUND.read_text(encoding="utf-8")).get(age, {}) if GROUND.is_file() else {}

    def drawing(self, folder: Path, file: str) -> Drawing:
        build = _build(folder)
        return Drawing(str(folder / file), *build["originPx"], build.get("pxPerUnit", DRAWN))

    @cached_property
    def walk(self) -> tuple[Shot, ...]:
        beside, own = self.table.get("walk") or [0.0] * self.long, self.drawing(BAKE / self.pack, "frame-00.png")
        mended = CLIPS / f"{self.age}.walk"                                 # where the lane of the takes has mended the loop, its pictures, of the same size
        folder = mended if (mended / "frame-00.png").is_file() else BAKE / self.pack
        return tuple(Shot(f"walk.{k:02d}", Drawing(str(folder / f"frame-{k:02d}.png"), own.x, own.y, own.px), beside[k]) for k in range(self.long))

    @lru_cache(None)
    def rest(self, posture: str) -> Shot:
        pack, file = RESTS[f"{self.age}.{posture}"]
        mended = CLIPS / f"{self.age}.{posture}"                            # where the lane of the takes has given the rest a smile or other washes, that picture
        where = self.drawing(mended, "000.webp") if (mended / "000.webp").is_file() else self.drawing(BAKE / pack, file)
        return Shot(posture, where, self.table.get("rests", {}).get(posture, 0.0))

    def has(self, word: str) -> bool:
        return (CLIPS / f"{self.age}.{BACKWARDS.get(f'{self.age}.{word}', word)}" / "build.json").is_file()

    @lru_cache(None)
    def clip(self, word: str) -> Clip:
        if f"{self.age}.{word}" in BACKWARDS:
            there = self.clip(BACKWARDS[f"{self.age}.{word}"])
            return Clip(word, there.kind, there.end, there.start, there.shots[::-1], (0,) * len(there.shots), 0)
        if "[" in word:
            return self._shorter(*re.fullmatch(r"(\w+)\[(\d*):(\d*)\]", word).groups())
        folder = CLIPS / f"{self.age}.{word}"
        build, own = _build(folder), self.table.get("clips", {}).get(word, {})
        first, then = build.get("first") or 0, build.get("then") or 0
        # a clip may leave the walk, or come back to it, between two whole tenths: the walk's own pictures up to the tenth go with it
        ahead = [self.walk[k] for k in range(first - first % FINE, first)] if build["from"] == "walk" else []
        behind = [self.walk[k % self.long] for k in range(then, then + -then % FINE + PADS.get(f"{self.age}.{word}", 0))] if build["to"] == "walk" else []
        held = range(*HELD.get(f"{self.age}.{word}", (0, 0)))
        shown = [k for k in range(build["frames"]) if k not in held]
        n = len(ahead) + len(shown) + len(behind)
        beside, into = own.get("beside", [0.0] * n), own.get("into", [0] * n)
        if len(beside) != n or len(into) != n:
            raise ValueError(f"{self.age}.{word} has {n} pictures, and ground.json {len(beside)}: solve the ground again (settle.py)")
        if n % FINE:
            raise ValueError(f"{self.age}.{word}: {n} pictures are no whole tenths")
        shots = [Shot(f"{word}.{k:03d}", self.drawing(folder, f"{k:03d}.webp"), beside[len(ahead) + at]) for at, k in enumerate(shown)]
        kind = "way" if word in ("stop", "start", "sit", "rise", "stopShort", "fallAsleep", "wakeUp") else "act"
        return Clip(word, kind, build["from"], build["to"], (*ahead, *shots, *behind), tuple(into), own.get("after", 0), first - len(ahead), (then + len(behind)) % self.long)

    def _shorter(self, word: str, first: str, last: str) -> Clip:
        """The clip's pictures from `first` up to `last`: what is left out lies beside a rest, and the ground stands still under it."""
        whole, n = self.clip(word), len(self.clip(word).shots)
        a, b = int(first or 0), int(last or n)
        if a % FINE or (b - a) % FINE or not 0 <= a < b <= n:
            raise ValueError(f"{self.age}.{word}[{first}:{last}]: no whole tenths of its {n} pictures")
        if (a and whole.start == "walk") or (b < n and whole.end == "walk") or any(whole.into[:a]) or any(whole.into[b:]):
            raise ValueError(f"{self.age}.{word}[{first}:{last}]: what is left out does not stand still")
        return replace(whole, shots=whole.shots[a:b], into=whole.into[a:b], after=whole.after if b == n else 0)


@lru_cache(None)
def library(age: str) -> Library:
    return Library(age)


def play(age: str, name: str, words: list[str], posture: str, phase: int = 0, place: int = 0) -> tuple[Film, str, int, int]:
    """Plays the words one after the other. `phase`: the walk's picture that is next, where he walks; `place`: where the ground lies under the next picture of a rest, or under that one.
    Gives the film, and the posture, the phase and the place at its end."""
    shelf, made = library(age), Film(age, name)

    def part(kind: str, called: str, tenths: int, **more) -> None:
        last = made.parts[-1] if made.parts else None
        if last and kind == last.kind == "walk" and (more["first"] or not last.first):
            last.long += tenths
            last.road = (last.road or 0) + more["road"]
            return
        made.parts.append(score.Part(len(made) // FINE, tenths, kind, called, **more))

    def add(shot: Shot, at: int, into: int) -> None:
        made.shots.append(shot)
        made.places.append(at % shelf.strip)
        made.speeds.append(into)

    lead = 0                                                                # how far the ground comes to the next picture

    def go(long: int) -> None:
        """Walks on for so many pictures."""
        nonlocal phase, place, lead
        begin, base = phase, place - even(shelf.round, shelf.long, phase)
        at = [base + even(shelf.round, shelf.long, k) for k in range(begin, begin + long + 1)]
        part("walk", "walk", long // FINE, first=begin // FINE, place=at[0] % shelf.strip, road=at[-1] - at[0])
        for k in range(long):
            add(shelf.walk[(begin + k) % shelf.long], at[k], at[k] - at[k - 1] if k else lead)
        phase, place, lead = (begin + long) % shelf.long, at[-1], at[-1] - at[-2]

    for word in words:
        head, _, count = word.partition(" ")
        if head.isdigit():
            if posture == "walk":
                raise ValueError(f"{name}: he cannot rest in the walk")
            part("rest", posture, int(head), place=place % shelf.strip)
            for _ in range(int(head) * FINE):
                add(shelf.rest(posture), place, lead)
                lead = 0
            continue
        if head in ("walk", "steps"):
            if posture != "walk":
                raise ValueError(f"{name}: {word} begins in the walk, and he is in {posture}")
            go(int(count or 1) * (shelf.long if head == "walk" else FINE))
            continue
        clip = shelf.clip(head)
        if clip.start != posture:
            raise ValueError(f"{name}: {head} begins in {clip.start}, and he is in {posture}")
        if posture == "walk" and clip.first != phase:                       # he goes on to the step the clip begins with
            go((clip.first - phase) % shelf.long)
        # `place` is where the ground would lie under the neighbour's next picture; the clip's first stands there, give or take what its own step says
        at = place + (clip.into[0] - lead if posture == "walk" else clip.into[0])
        under = [at + gone for gone in np.concatenate([[0], np.cumsum(clip.into[1:])]).astype(int).tolist()]
        part(clip.kind, clip.name, len(clip.shots) // FINE, walks=clip.walks and clip.kind == "act", first=clip.first // FINE,
             **({"place": under[0] % shelf.strip, "road": under[-1] + clip.after - place} if any(clip.into) or clip.after else {}))
        for shot, there, into in zip(clip.shots, under, clip.into):
            add(shot, there, into)
        place, lead = under[-1] + clip.after, clip.after
        posture, phase = clip.end, clip.then
    return made, posture, phase, place % shelf.strip
