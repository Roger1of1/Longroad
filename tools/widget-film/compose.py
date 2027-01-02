#!/usr/bin/env python3
"""Drafts the pages of the score: many minutes of ordinary life out of the few things a person does, so that the rules hold (score.py) and no two
stretches are alike.

    $P -I -B tools/widget-film/compose.py child walk           # prints a page
    $P -I -B tools/widget-film/compose.py --write child walk   # writes it: score/child.walk.txt

What he does and how often is `ROTA`, and nothing else has to be changed for a new act. A page is the source: it may be changed by hand afterwards, and
score.py judges it, not this. The draft is a throw of dice with a fixed seed: line after line (a stop, and the walk after it) some dozens are thrown, out
of what may come at that moment, and the one is taken whose acts are the most due. The last lines are thrown again until the film has its length to the
tenth and closes.
"""
from __future__ import annotations

import argparse
import random
import sys
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import score  # noqa: E402

#: A stop, by its kind: `r` a short rest, `L` a long one, `S` a while on the ground; `blink` the blink of the standing.
STOPS = {
    "far": "r lookFar r", "up": "r lookUp r", "yawn": "r yawn r", "breathe": "r blink L", "breatheOn": "L blink r",
    "stretch": "L stretch r", "back": "L backStretch r",
    "sit": "r sit S rise r", "sitAndBack": "r sit S rise r backStretch r",
}
RESTS = {"r": (8, 15), "L": (30, 36), "S": (30, 42)}
#: How often in ten minutes each thing is wanted, by channel and age: the stops, and what he does while he walks. What belongs to the age comes first: the
#: child is lively, the grown-up rests a moment and stretches, the older man needs to sit down and holds his back (Roger, 14 November 2026).
ROTA = {
    "walk": {
        "child": ({"far": 8, "stretch": 6, "up": 3, "breathe": 4, "breatheOn": 4}, {"dashWalk": 7, "lookUpWalk": 7, "lookDownWalk": 2}),
        "middle": ({"far": 7, "stretch": 7, "up": 3, "breathe": 5, "breatheOn": 4}, {"lookUpWalk": 7, "lookDownWalk": 2}),
        "old": ({"sit": 1.5, "sitAndBack": 1.5, "back": 5, "far": 6, "breathe": 4, "breatheOn": 4, "up": 1}, {"lookUpWalk": 7}),
    },
    "walkTired": {
        "child": ({"yawn": 6, "far": 4, "breathe": 7, "breatheOn": 7}, {"lookUpWalk": 5, "lookDownWalk": 3}),
        "middle": ({"yawn": 6, "far": 4, "breathe": 8, "breatheOn": 7}, {"lookUpWalk": 5, "lookDownWalk": 3}),
        "old": ({"sit": 2, "sitAndBack": 3, "yawn": 4, "back": 3, "far": 2, "breathe": 4, "breatheOn": 3}, {"lookUpWalk": 5}),
    },
}
#: How a page begins, by hand: the minute the film for Roger shows (chapters.py). Each line with its kind of stop.
OPENINGS = {
    ("child", "walk"): (("far", "12, lookFar, 11, start, walk 2, dashWalk, walk 3, lookUpWalk, walk 2, stop"),
                        ("stretch", "32, stretch, 12, start, walk 4, blinkWalk, walk 3, stop")),
    ("old", "walk"): (("far", "12, lookFar, 9, start, walk 2, lookUpWalk, walk 2, stop"),
                      ("back", "34, backStretch, 10, start, walk 3, blinkWalk, walk 2, stop"),
                      ("sit", "12, sit, 40, seatBlink, 14, rise, 12, start, walk 2, blinkWalkOther, walk 3, stop")),
}
#: The blinks: two of the walk (the lids fall in another step), the one of the stand, the one of the seat.
BLINKS = {"child": ("blinkWalk", "blinkWalkOther", "blink", "seatBlink"), "middle": ("blinkWalk", "blinkWalkOther", "blinkStand", "blinkSeat"),
          "old": ("blinkWalk", "blinkWalkOther", "blink", "seatBlink")}
#: So many tenths of plain walk lie between two blinks: at least, at most, and mostly. Never a beat.
BLINKING = (15, 75, 30)
THROWS = 60
#: A little room in the rule of a minute, for the rests that are made longer or shorter at the end.
ROOM = 30


@dataclass
class Draft:
    """A page as far as it is written."""
    lines: list[list[str]] = field(default_factory=list)
    long: int = 0
    done: list[tuple[str, int]] = field(default_factory=list)            # every act and stop, by its tenth
    last: dict[str, int] = field(default_factory=dict)                   # when each thing was there last, and the first time
    first: dict[str, int] = field(default_factory=dict)
    bare: int = 0                                                        # stops since the last long rest


class Composer:
    def __init__(self, age: str, channel: str, seed: int):
        self.age, self.channel, self.dice = age, channel, random.Random(f"{age}.{channel}.{seed}")
        self.shelf = score.library(age)
        self.goal = score.MINUTES[channel] * 600
        foot = self.shelf.foot
        self.round = len(foot.takes["walk"])
        self.around, self.between = foot.strip // foot.round, foot.rounds    # rounds in the strip, and those a stop with its setting-off takes
        self.ways = self.tenths("start") + self.tenths("stop")
        self.stops, self.walking = ROTA[channel][age]
        self.blinks = BLINKS[age]

    @lru_cache(None)
    def tenths(self, word: str) -> int:
        return len(self.shelf.clip(word).shots)

    @lru_cache(None)
    def road(self, word: str) -> int:
        """How many rounds of the walk's ground an act of the walk takes."""
        return round(sum(self.shelf.clip(word).ground) / self.shelf.foot.round)

    # -------------------------------------------------------------------------------------------------------------------
    # One throw: a stop and the walk after it

    def free(self, draft: Draft, what: str, when: int) -> bool:
        """Whether an act may come again at the tenth `when`, here and where the film begins anew."""
        kind = score.SAME.get(what, what)
        if when - draft.last.get(kind, -10 ** 6) < score.AGAIN + ROOM:
            return False
        return kind not in draft.first or self.goal + draft.first[kind] - when >= score.AGAIN + ROOM

    def stop(self, draft: Draft) -> tuple[str, list[str]] | None:
        """A kind of stop that may come now, and its words."""
        dice, open_ = self.dice, []
        for kind in self.stops:
            words = STOPS[kind].split()
            if draft.bare >= score.LATEST_LONG - 1 and not {"L", "S"} & set(words):
                continue
            if all(self.free(draft, word, draft.long + 10) for word in words if len(word) > 1 and word not in ("blink", "rise")):
                open_.append(kind)
        if not open_:
            return None
        kind = dice.choices(open_, [self.stops[one] for one in open_])[0]
        words = [str(dice.randint(*RESTS[word])) if word in RESTS else self.blinks[2] if word == "blink" else word for word in STOPS[kind].split()]
        if "sit" in words:                                                # his lids fall once while he sits
            at = words.index("sit") + 1
            words[at:at + 1] = [words[at], self.blinks[3], str(dice.randint(12, 15))]
        return kind, words

    def walk(self, draft: Draft, at: int) -> list[str] | None:
        """From the setting-off at the tenth `at` to the stand: plain rounds, one act or two with plain walk around them, blinks where nothing is."""
        dice = self.dice
        acts: list[str] = []
        for _ in range(dice.choice((0, 1, 1, 1, 2, 2))):
            open_ = [act for act in self.walking if act not in acts and self.free(draft, act, at + self.tenths("start") + self.round)]
            if open_:
                acts.append(dice.choices(open_, [self.walking[act] for act in open_])[0])
        more = sum(self.road(act) - self.tenths(act) // self.round for act in acts)      # rounds of ground beyond those of time
        least, most = score.STRETCH[self.age]
        rounds = [n for n in range(self.around - self.between, 60, self.around) if least <= self.ways + (n - more) * self.round <= most]
        if not rounds:
            return None
        plain = dice.choice(rounds) - sum(self.road(act) for act in acts)
        if plain < 2 * (len(acts) + 1):
            return None
        cuts = sorted(dice.sample(range(2, plain - 1), len(acts)))
        gaps = [b - a for a, b in zip([0, *cuts], [*cuts, plain])]
        if min(gaps) < 2:
            return None
        words = ["start"]
        for gap, act in zip(gaps, [*acts, None]):
            words += self.plain(gap) + ([act] if act else [])
        return [*words, "stop"]

    def plain(self, rounds: int) -> list[str]:
        """So many rounds of plain walk, with a blink now and then."""
        words, left = [], rounds
        while True:
            before = max(1, round(self.dice.triangular(*BLINKING) / self.round))
            if before + 2 > left:
                return [*words, f"walk {left}" if left > 1 else "walk"]
            words += [f"walk {before}" if before > 1 else "walk", self.dice.choice(self.blinks[:2])]
            left -= before + 1

    # -------------------------------------------------------------------------------------------------------------------
    # Whether it may follow

    def played(self, line: list[str], at: int) -> tuple[int, list[tuple[str, int]]]:
        """How long a line is, and what happens in it with its tenth, when it begins at the tenth `at`."""
        found, begun = [], at
        for word in line:
            head, _, count = word.partition(" ")
            if head.isdigit():
                at += int(head)
                continue
            if head != "walk" and not score.small(head):
                found.append((head, at))
            at += self.tenths(head) * int(count or 1)
        return at - begun, found

    def fits(self, draft: Draft, found: list[tuple[str, int]]) -> bool:
        """The rules between what happens, as far as the draft goes."""
        last, things = dict(draft.last), draft.done[-12:] + found
        for what, at in found:
            kind = score.SAME.get(what, what)
            if what not in score.TURNS:
                if at - last.get(kind, -10 ** 6) < score.AGAIN + ROOM or kind in draft.first and self.goal + draft.first[kind] - at < score.AGAIN + ROOM:
                    return False
            last[kind] = at
        for (one, a), (other, b) in zip(things, things[1:]):
            if b - a > score.MOST[self.age] - 5:
                return False
        order, acts = score.ORDER[self.age], [thing for thing in draft.done[-60:] + found if thing[0] not in score.TURNS or thing[0] == "sit"]
        rows = [(tuple(name for name, _ in acts[n:n + order]), acts[n][1]) for n in range(len(acts) - order + 1)]
        if any(row == other and at - when < score.ORDER_AGAIN + 60 for k, (row, at) in enumerate(rows[-3:]) for other, when in rows[:len(rows) - 3 + k]):
            return False
        return all(b - a >= score.LEAST + 5 for (one, a), (other, b) in zip(acts, acts[1:]) if "sit" not in (one, other))

    def worth(self, draft: Draft, kind: str, found: list[tuple[str, int]]) -> float:
        """How due its things are: how long they have been away, measured by how often they are wanted."""
        value, count = self.due(draft, f"({kind})", draft.long, self.stops[kind]), 1
        for what, at in found:
            if what in self.walking:
                value, count = value + self.due(draft, what, at, self.walking[what]), count + 1
        return value / count + 0.1 * count + 0.25 * self.dice.random()

    @staticmethod
    def due(draft: Draft, what: str, at: int, wanted: float) -> float:
        return min((at - draft.last.get(what, -3000)) * wanted / 6000, 2)

    # -------------------------------------------------------------------------------------------------------------------

    def line(self, draft: Draft, throws: int = THROWS) -> tuple[str, list[str], int, list[tuple[str, int]]] | None:
        """The best of some throws after the draft."""
        best = None
        for _ in range(throws):
            stands = self.stop(draft)
            if stands is None:
                continue
            spot, _ = self.played(stands[1], 0)
            if spot > score.ON_THE_SPOT and "sit" not in stands[1]:
                continue
            walks = self.walk(draft, draft.long + spot)
            if walks is None:
                continue
            words = [*stands[1], *walks]
            whole, found = self.played(words, draft.long)
            if not self.fits(draft, found):
                continue
            value = self.worth(draft, stands[0], found)
            if best is None or value > best[0]:
                best = (value, stands[0], words, whole, found)
        return best and best[1:]

    def add(self, draft: Draft, kind: str, words: list[str], whole: int, found: list[tuple[str, int]]) -> None:
        for what, at in [(f"({kind})", draft.long), *found]:
            name = score.SAME.get(what, what)
            draft.last[name] = draft.last[what] = at
            draft.first.setdefault(name, at)
        draft.lines.append(words)
        draft.done += found
        draft.long += whole
        draft.bare = 0 if any(word.isdigit() and int(word) >= score.LONG_REST for word in words) else draft.bare + 1

    def page(self) -> list[list[str]]:
        """A whole page without a fault."""
        for _ in range(400):
            draft = Draft()
            for kind, line in OPENINGS.get((self.age, self.channel), ()):
                words = line.split(", ")
                self.add(draft, kind, words, *self.played(words, draft.long))
            while draft.long < self.goal - 60:
                thrown = self.line(draft)
                if thrown is None:
                    break
                self.add(draft, *thrown)
            lines = self.to_length(draft.lines, self.goal - draft.long)
            if lines and not score.faults(score.film(self.age, self.channel, lines)):
                return lines
        raise RuntimeError(f"{self.age}.{self.channel}: no page found; another --seed")

    def to_length(self, lines: list[list[str]], more: int) -> list[list[str]] | None:
        """The page made `more` tenths longer or shorter in its rests, a tenth or two each, from the end on."""
        lines = [list(line) for line in lines]
        for _ in range(6):
            for line in reversed(lines):
                for n in range(len(line) - 1, -1, -1):
                    if more and line[n].isdigit():
                        old = int(line[n])
                        least, most = (8, 15) if old < 16 else (30, 42)
                        new = min(max(old + (1 if more > 0 else -1), least), most)
                        if self.played(line[:line.index("start")], 0)[0] + new - old > score.ON_THE_SPOT and "sit" not in line:
                            continue
                        line[n], more = str(new), more - (new - old)
            if not more:
                return lines
        return None


#: Asleep: what he does while his eyes are open for a while (`r` and `blink` as above; the first rest is long enough for the day to change in it), one a
#: waking, in this order; so long he sleeps before his head first sinks, and from the last time to the next waking.
WAKINGS = ("D blink r", "D nodOff r", "r blink D", "D")
DOOR, DROPS_OFF, WAKES = (20, 30), (120, 220), (90, 200)


def asleep(age: str, seed: int) -> list[list[str]]:
    """The sleeping page: every two or three minutes he opens his eyes, and between that his head sinks now and then, never in a rhythm."""
    dice, goal = random.Random(f"{age}.sleep.{seed}"), score.MINUTES["sleep"] * 600
    shelf, blink = score.library(age), BLINKS[age][3]
    breath = len(shelf.clip("sleepBreath").shots)
    for _ in range(4000):
        lines = []
        for waking in WAKINGS:
            words = [str(dice.randint(*(DOOR if word == "D" else (12, 18)))) if word in "Dr" else blink if word == "blink" else word for word in waking.split()]
            words = ["wakeUp", *words, "fallAsleep", str(dice.randint(*DROPS_OFF)), "sleepBreath"]
            for _ in range(dice.choice((3, 3, 4))):
                words += [str(dice.randint(score.ASLEEP[0], score.ASLEEP[1] - 40) - breath), "sleepBreath"]
            lines.append([*words, str(dice.randint(*WAKES))])
        whole = sum(int(word) if word.isdigit() else len(shelf.clip(word).shots) for line in lines for word in line)
        more = (goal - whole) / len(lines)
        for line in lines:                                                # the sleep before each waking takes up what is missing
            line[-1] = str(int(line[-1]) + int(more))
        lines[0][-1] = str(int(lines[0][-1]) + goal - whole - int(more) * len(lines))
        if all(WAKES[0] <= int(line[-1]) <= WAKES[1] for line in lines) and not score.faults(score.film(age, "sleep", lines, "sleep")):
            return lines
    raise RuntimeError(f"{age}.sleep: no page found; another --seed")


HEAD = """# {what}
# Written by compose.py (seed {seed}) and open to every change by hand; score.py says what breaks a rule.
# A number: he rests so many tenths of a second. "walk 3": three rounds of the walk. All else are clips (life.json, acts.json).
"""


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("age", choices=score.AGES)
    parser.add_argument("channel", choices=[*sorted(ROTA), "sleep"])
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args(argv)
    lines = asleep(args.age, args.seed) if args.channel == "sleep" else Composer(args.age, args.channel, args.seed).page()
    who = {"child": "The child", "middle": "The grown-up", "old": "The older man"}[args.age]
    what = {"walk": "out walking on a fine day, 20 minutes", "walkTired": "out walking on a tired day, 10 minutes", "sleep": "asleep where he sits, 10 minutes"}[args.channel]
    text = HEAD.format(what=f"{who}, {what}.", seed=args.seed) + "\n" + "\n".join(", ".join(line) for line in lines) + "\n"
    if args.write:
        score.page(args.age, args.channel).parent.mkdir(exist_ok=True)
        score.page(args.age, args.channel).write_text(text, encoding="utf-8")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
