#!/usr/bin/env python3
"""Drafts the pages of the score: many minutes of ordinary life out of the few things a person can do, so that the rules of section 4 hold
(docs/plans/2027-01-01-widget-film.md) and no two stretches are alike.

    $P -I -B tools/widget-film/compose.py child walk           # prints a page
    $P -I -B tools/widget-film/compose.py --write child walk   # writes it: score/child.walk.txt

A page is the source: it may be changed by hand afterwards, and score.py judges it, not this. The draft is a throw of dice with a fixed seed: stretch
after stretch a few hundred are thrown, those that break a rule are left out, and of the rest the one is taken whose acts have been away the longest.
The last stretches are thrown again until the film has its length to the tenth and closes.
"""
from __future__ import annotations

import argparse
import random
import sys
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import score  # noqa: E402

#: What there is to do: out walking (the rounds of an act follow from its clip) and at a stop, the big ones and the small ones.
WALKING = {"walk": {"child": ("lookUpWalk", "lookDownWalk", "nodWalk", "glance"), "middle": ("lookUpWalk", "lookDownWalk", "nodWalk", "glance"),
                    "old": ("lookUpWalk", "lookDownWalk", "nodWalk")}}
WALKING["walkTired"] = WALKING["walk"]
BIG = {"walk": {"child": ("lookFar", "stretch", "scratchHead"), "middle": ("lookFar", "stretch", "scratchHead"),
                "old": ("lookFar", "backStretch", "strokeChin")},
       "walkTired": {"child": ("lookFar", "scratchHead", "yawn", "nodOff"), "middle": ("lookFar", "scratchHead", "yawn", "nodOff"),
                     "old": ("lookFar", "backStretch", "strokeChin", "yawn", "nodOff")}}
SMALL = {"child": ("lookUp", "lookDown", "nod"), "middle": ("lookUp", "lookDown", "nod"), "old": ("lookUp", "lookDown", "nod")}
#: Two words for the same thing, walking and standing: not one after the other.
ALIKE = {"lookUpWalk": "lookUp", "lookDownWalk": "lookDown", "nodWalk": "nod"}
#: The blinks: two of the walk (the lids fall in another step), one of the stand.
BLINKS = {"child": ("blinkWalk", "blinkWalkOther", "blink"), "middle": ("blinkWalk", "blinkWalkOther", "blinkStand"),
          "old": ("blinkWalk", "blinkWalkOther", "blink")}
#: Rests in tenths: beside an act, and the long ones in which the day may change.
SHORT, LONG = (8, 15), (30, 36)
THROWS = 500


@dataclass
class Draft:
    """A page as far as it is written."""
    lines: list[list[str]] = field(default_factory=list)
    long: int = 0
    acts: list[tuple[str, int]] = field(default_factory=list)            # what, and the tenth it begins at
    bare: int = 0                                                        # stops since the last long rest


class Composer:
    def __init__(self, age: str, channel: str, seed: int):
        self.age, self.channel, self.dice = age, channel, random.Random(f"{age}.{channel}.{seed}")
        self.shelf = score.library(age)
        self.pace = len(self.shelf.foot.takes["walk"])
        self.ways = {word: len(self.shelf.clip(word).shots) for word in ("start", "stop")}
        around, between = self.shelf.foot.strip // self.shelf.foot.round, self.shelf.foot.rounds
        least, most = score.STRETCH[age]
        self.rounds = [n for n in range(around - between, 60, around) if least <= sum(self.ways.values()) + n * self.pace <= most]
        self.walking = [word for word in WALKING[channel][age] if self.shelf.has(word)]
        self.big = [word for word in BIG[channel][age] if self.shelf.has(word)]
        self.small = [word for word in SMALL[age] if self.shelf.has(word)]
        self.blinks = BLINKS[age]

    def tenths(self, word: str) -> int:
        return len(self.shelf.clip(word).shots)

    # -------------------------------------------------------------------------------------------------------------------
    # One throw: a stop and the walk after it

    def stop(self, long: bool) -> list[str]:
        """He stands: a rest, an act, a rest, sometimes another act and a rest."""
        dice = self.dice
        big, small = dice.choice(self.big), dice.choice(self.small)
        acts = [big] if long or dice.random() < 0.45 else dice.choice(([big, small], [small, big]))
        if long and dice.random() < 0.3:
            acts = [small]
        words = [str(dice.randint(*SHORT))]
        for act in acts:
            words += [act, str(dice.randint(*SHORT))]
        if long:                                                          # he stands a while, and his eyes close once
            at = dice.choice((0, len(words) - 1))
            words[at:at + 1] = [str(dice.randint(*LONG))]
            if dice.random() < 0.5:
                words[at:at + 1] = [words[at], self.blinks[2], str(dice.randint(*SHORT))] if at else [str(dice.randint(*SHORT)), self.blinks[2], words[at]]
        return words

    def walk(self) -> list[str]:
        """From the setting-off to the stand: plain rounds with the small acts of the walk between them, and blinks where nothing else is."""
        dice = self.dice
        rounds = dice.choice(self.rounds)
        seconds = rounds * self.pace / 10
        count = 1 if seconds < 12 else 2 if seconds < 19 else dice.choice((2, 3))
        acts = dice.sample(self.walking, min(count, len(self.walking)))
        plain = rounds - sum(self.tenths(act) // self.pace for act in acts)
        if plain < len(acts) + 1:
            return []
        cuts = sorted(dice.sample(range(1, plain), len(acts)))
        gaps = [b - a for a, b in zip([0, *cuts], [*cuts, plain])]
        words: list[str] = ["start"]
        for gap, act in zip(gaps, [*acts, None]):
            words += self.plain(gap)
            if act:
                words.append(act)
        return [*words, "stop"]

    def plain(self, rounds: int) -> list[str]:
        """So many rounds of plain walk, with a blink every three or four seconds."""
        words, left = [], rounds
        every = max(2, round(32 / self.pace))
        while left > every:
            before = self.dice.randint(1, every - 1)
            words += [f"walk {before}" if before > 1 else "walk", self.dice.choice(self.blinks[:2])]
            left -= before + 1
        return words + ([f"walk {left}" if left > 1 else "walk"] if left else [])

    # -------------------------------------------------------------------------------------------------------------------
    # Whether it may follow

    def played(self, line: list[str], at: int) -> tuple[int, list[tuple[str, int]]]:
        """How long a line is, and its acts with their times, when it begins at the tenth `at`."""
        acts, begun = [], at
        for word in line:
            head, _, count = word.partition(" ")
            if head.isdigit():
                at += int(head)
                continue
            if head not in ("walk", "start", "stop") and not score.small(head):
                acts.append((head, at))
            at += self.tenths(head) * int(count or 1)
        return at - begun, acts

    def fits(self, draft: Draft, acts: list[tuple[str, int]]) -> bool:
        """The rules between acts, as far as the draft goes."""
        known = draft.acts
        for what, at in acts:
            if known:
                if not score.OFTEN[0] <= at - known[-1][1] <= score.OFTEN[1]:
                    return False
                if ALIKE.get(what, what) == ALIKE.get(known[-1][0], known[-1][0]):
                    return False
            least = score.AGAIN_GLANCE if what == "glance" else score.AGAIN_WALKING if what in self.walking else score.AGAIN
            if any(other == what and at - when < least for other, when in known[-16:]):
                return False
            if len(known) > 1:
                trio = (known[-2][0], known[-1][0], what)
                if any((known[n][0], known[n + 1][0], known[n + 2][0]) == trio for n in range(len(known) - 2)):
                    return False
            known = [*known, (what, at)]
        return True

    def worth(self, draft: Draft, acts: list[tuple[str, int]]) -> float:
        """How long its acts have been away, and how seldom they were: what is thrown, by taste."""
        value = 0.0
        for what, at in acts:
            times = [when for other, when in draft.acts if ALIKE.get(other, other) == ALIKE.get(what, what)]
            value += min(at - times[-1], 1500) / 1500 if times else 1
            value -= 0.6 * len(times) / max(1, len(draft.acts) / (len(self.big) + len(self.small)))
        return value / max(1, len(acts)) + self.dice.random() * 0.15

    # -------------------------------------------------------------------------------------------------------------------

    def line(self, draft: Draft, goal: int | None = None) -> tuple[list[str], int, list[tuple[str, int]]] | None:
        """The best of many throws after the draft; `goal`: it must be so many tenths long."""
        best = None
        for _ in range(THROWS):
            long = draft.bare >= 2 or draft.bare == 1 and self.dice.random() < 0.5
            stands, walks = self.stop(long), self.walk()
            if not walks:
                continue
            spot, _ = self.played(stands, 0)
            if spot > score.ON_THE_SPOT:
                continue
            words = [*stands, *walks]
            whole, acts = self.played(words, draft.long)
            if goal is not None and not self.stretched(words, goal - whole):
                continue
            whole, acts = self.played(words, draft.long)
            if not self.fits(draft, acts):
                continue
            value = self.worth(draft, acts)
            if best is None or value > best[0]:
                best = (value, words, whole, acts)
            if goal is not None:
                break
        return best and best[1:]

    def stretched(self, words: list[str], more: int) -> bool:
        """Makes a line `more` tenths longer or shorter in its rests, where they have room."""
        for n in range(len(words)):
            if words[n].isdigit():
                least, most = SHORT if int(words[n]) < LONG[0] else (LONG[0], LONG[1] + 6)
                now = min(max(int(words[n]) + more, least), most)
                more -= now - int(words[n])
                words[n] = str(now)
        return more == 0 and self.played(words[:next(n for n, word in enumerate(words) if word == "start")], 0)[0] <= score.ON_THE_SPOT

    def page(self) -> list[list[str]]:
        """A whole page without a fault."""
        goal = score.MINUTES[self.channel] * 600
        shortest = self.ways["start"] + self.ways["stop"] + self.rounds[0] * self.pace
        draft = Draft()
        while draft.long < goal - 3 * shortest - 300:
            thrown = self.line(draft)
            if thrown is None:                                           # a dead end: two lines back
                draft = self.again(draft, max(0, len(draft.lines) - 2))
                continue
            self.add(draft, *thrown)
        whole = len(draft.lines)
        for _ in range(4000):
            last = self.again(draft, whole - self.dice.choice((0, 0, 1, 2)))
            for _ in range(8):
                left = goal - last.long
                thrown = self.line(last, left if left < 2 * shortest + 60 else None)
                if thrown is None:
                    break
                self.add(last, *thrown)
                if last.long == goal:
                    if not score.faults(score.film(self.age, self.channel, last.lines)):
                        return last.lines
                    break
        raise RuntimeError(f"{self.age}.{self.channel}: no end found; another --seed")

    def add(self, draft: Draft, words: list[str], whole: int, acts: list[tuple[str, int]]) -> None:
        draft.lines.append(words)
        draft.long += whole
        draft.acts += acts
        draft.bare = 0 if any(word.isdigit() and int(word) >= score.LONG_REST for word in words) else draft.bare + 1

    def again(self, draft: Draft, lines: int) -> Draft:
        """The draft as it was after so many lines."""
        made = Draft()
        for words in draft.lines[:lines]:
            whole, acts = self.played(words, made.long)
            self.add(made, list(words), whole, acts)
        return made


HEAD = """# {what}
# Written by compose.py (seed {seed}) and open to every change by hand; score.py says what breaks a rule.
# A number: he rests so many tenths of a second. "walk 3": three rounds of the walk. All else are clips (life.json, acts.json).
"""


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("age", choices=score.AGES)
    parser.add_argument("channel", choices=sorted(WALKING))
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args(argv)
    lines = Composer(args.age, args.channel, args.seed).page()
    who = {"child": "The child", "middle": "The grown-up", "old": "The older man"}[args.age]
    what = {"walk": "out walking on a fine day, 20 minutes", "walkTired": "out walking on a tired day, 10 minutes"}[args.channel]
    text = HEAD.format(what=f"{who}, {what}.", seed=args.seed) + "\n" + "\n".join(", ".join(line) for line in lines) + "\n"
    if args.write:
        score.page(args.age, args.channel).parent.mkdir(exist_ok=True)
        score.page(args.age, args.channel).write_text(text, encoding="utf-8")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
