#!/usr/bin/env python3
"""Drafts the pages of the score: many minutes of ordinary life out of a few scenes, so that the rules hold (rules.py) and no two stretches are alike.

    $P -I -B tools/widget-film/compose.py child walk           # prints a page
    $P -I -B tools/widget-film/compose.py --write child walk   # writes it: score/child.walk.txt

What he does and how often is `rules.ROTA`, and nothing else has to be changed for a new scene. A page is the source: it may be changed by hand
afterwards, and rules.py judges it, not this. The draft is a throw of dice with a fixed seed, line after line: what he does at a stop, and the walk from
there to the next one. Of some dozens of throws the one is taken whose scenes are the most due. The last line leads back to the first, and the seats
take up what is missing to the tenth.
"""
from __future__ import annotations

import argparse
import random
import sys
from collections import Counter
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import rules  # noqa: E402
import score  # noqa: E402

#: The blinks: two of the walk (the lids fall in another step), and the one of the seat.
BLINKS = {"child": ("blinkWalk", "blinkWalkOther", "seatBlink"), "middle": ("blinkWalk", "blinkWalkOther", "blinkSeat"), "old": ("blinkWalk", "blinkWalkOther", "seatBlink")}
#: So many tenths lie between two blinks: at least, at most, and mostly. Never a beat.
BLINKING = (15, 75, 30)
#: How often he does each thing on the pages on which he sits, against the others.
OFTEN = {"stretch": 1, "walk": 1, "nodOff": 6, "yawn": 1}
THROWS, TRIES = 80, 300
#: The older man has three scenes on his good day, a seat (S), a breath (B) and both (SB), and the strip of ground lets him walk 6 rounds or 15 between two of them. Thrown
#: freely, every page that held the rules was the same three scenes, walks and all, six times running: twelve minutes by the clock. So his row is set by hand, each scene with
#: the rounds he walks after it, and only the seats and the blinks are thrown. It was chosen by arithmetic out of all the rows there can be: no round of three scenes or more
#: comes more than three times running, and among such rows it has the most different ways from one breath to the next. (The first seat has to be a long one, for he walks the
#: short way from it to the next.)
ROWS = {("old", "walk"): "S6 SB15 S15 B6 S15 SB15 S6 B15 SB15 S6 B15 S15 SB6 S6 B15 SB15 S6 B15 SB15 S6 B15 S15 SB6 S15 B15 SB6 S15 B15 SB6 S15 B15"}
SIGNS = {"S": "sit", "B": "deepBreath", "SB": "sit deepBreath"}


@dataclass
class Draft:
    """A page as far as it is written: its lines, its scenes with their tenths and the plain walk before them, the acts at its stops with theirs, and for how long he has
    been stopped."""
    lines: list[list[str]] = field(default_factory=list)
    done: list[tuple[str, int, int]] = field(default_factory=list)
    acts: list[tuple[str, int]] = field(default_factory=list)
    long: int = 0
    stopped: int = 0


@dataclass
class Line:
    """A throw: the words of a stop and of the walk after it, the scenes that begin in it, the acts at the stop, how long it is and how long he is stopped."""
    words: list[str]
    found: list[tuple[str, int, int]]
    acts: list[tuple[str, int]]
    long: int
    stopped: int
    next: str
    worth: float = 0


class Composer:
    def __init__(self, age: str, channel: str, seed: int, pace: rules.Pace | None = None):
        self.age, self.channel, self.dice, self.pace = age, channel, random.Random(f"{age}.{channel}.{seed}"), pace or rules.pace_of(age, channel)
        self.shelf, self.goal = score.library(age), score.MINUTES[channel] * 600
        self.rota, self.seat = rules.ROTA[channel][age], rules.SEATS[channel][age]
        foot = self.shelf.foot
        self.round = len(foot.takes["walk"])
        self.around = foot.strip // foot.round                               # the rounds in the strip, and those a stop with its setting-off takes
        self.between = {stop: self.road(stop, "start") for stop in rules.STOPS}
        self.blinks = BLINKS[age]
        self.runs = {scene: times for scene, times in self.rota.items() if not rules.acts(scene)[1]}
        self.stops = {scene: times for scene, times in self.rota.items() if rules.acts(scene)[1]}
        self.lengths = rules.lengths(channel, age)

    @lru_cache(None)
    def tenths(self, word: str) -> int:
        return len(self.shelf.clip(word).shots)

    @lru_cache(None)
    def road(self, *words: str) -> int:
        """How many rounds of the walk's ground an act of the walk takes, or a stop together with the setting-off after it."""
        return round(sum(sum(self.shelf.clip(word).ground) for word in words) / self.shelf.foot.round)

    def played(self, words: list[str]) -> int:
        return sum(int(word) if word.isdigit() else self.tenths(word.split()[0]) * int((word.split() + ["1"])[1]) for word in words)

    # -------------------------------------------------------------------------------------------------------------------
    # One throw

    def rest(self, least: int, most: int) -> list[str]:
        """He stands for a moment, or not at all."""
        long = self.dice.randint(least, most)
        return [str(long)] * bool(long)

    def spot(self, scene: str) -> list[str]:
        """What he does at a stop, from the first rest to the last (rules.comes, rules.rests)."""
        ran, acts = rules.acts(scene)
        words = self.rest(*rules.comes(self.age, bool(ran))[1:])
        for act, then in zip(acts, [*acts[1:], ""]):
            words += [*(self.seated() if act == "sit" else [act]), *([] if rules.JOINED.get(then) == act else self.rest(*rules.rests(self.age)))]
        return words

    def stop(self, scene: str) -> str:
        """The stop at which a scene comes."""
        return rules.comes(self.age, bool(rules.acts(scene)[0]))[0]

    @lru_cache(None)
    def usual(self, scene: str) -> float:
        """How long he is stopped for a scene, as a rule."""
        acts = rules.acts(scene)[1]
        sits = (self.tenths("rise") + sum(self.seat) / 2) * ("sit" in acts)
        return self.tenths(self.stop(scene)) + self.tenths("start") + sum(self.tenths(act) for act in acts) + sits + rules.QUICK[1] * (len(acts) + 1)

    @lru_cache(None)
    def latest(self, scene: str) -> list[tuple[str, int]]:
        """Each act of a scene, and how long after the stop's first tenth it can come at the most."""
        at, found = self.tenths(self.stop(scene)) + rules.comes(self.age, bool(rules.acts(scene)[0]))[2], []
        for act in rules.acts(scene)[1]:
            found.append((act, at))
            at += self.tenths(act) + (self.seat[1] + self.tenths("rise")) * (act == "sit") + rules.rests(self.age)[1]
        return found

    def seated(self) -> list[str]:
        """He sits down, sits a while, in which his lids fall now and then, and gets up."""
        return ["sit", *blinking(self.dice, self.age, self.dice.randint(*self.seat)), "rise"]

    def plain(self, rounds: int) -> list[str]:
        """So many rounds of plain walk, with a blink now and then."""
        words, left = [], rounds
        while True:
            before = max(1, round(self.dice.triangular(*BLINKING) / self.round))
            if before + 2 > left:
                return [*words, f"walk {left}" if left > 1 else "walk"]
            words += [f"walk {before}" if before > 1 else "walk", self.dice.choice(self.blinks[:2])]
            left -= before + 1

    def walk(self, then: str) -> tuple[list[str], list[tuple[str, int, int]]] | None:
        """From the setting-off to the stop at which the scene `then` comes, and the scenes that begin on the way: runs, in which he does not stop. The plain
        walks between them are thrown freely, from the shortest to the longest; one of them takes up what the strip of ground wants."""
        dice = self.dice
        least, most = -(-self.pace.plain[0] // self.round), self.pace.plain[1] // self.round
        alone = dice.choices(list(self.runs), list(self.runs.values()), k=dice.choice((0, 1, 1, 2))) if self.runs else []
        brings = rules.acts(then)[0]
        groups = [*(rules.acts(scene)[0] for scene in alone), *[brings] * bool(brings)]
        between = [[dice.randint(1, rules.ROUNDS) for _ in runs[1:]] for runs in groups]
        pieces = [dice.randint(least, most) for _ in range(len(alone) + 1)]
        ground = self.between[self.stop(then)] + sum(pieces) + sum(map(sum, between)) + sum(self.road(run) for runs in groups for run in runs)
        gives = dice.randrange(len(pieces))
        fits = [k for k in range(least, most + 1) if (ground - pieces[gives] + k) % self.around == 0]
        if not fits:
            return None
        pieces[gives] = dice.choice(fits)
        words, found = ["start"], []
        for n, piece in enumerate(pieces):
            words += self.plain(piece)
            if n < len(groups):
                found.append((alone[n] if n < len(alone) else then, self.played(words), piece * self.round))
                for run, rounds in zip(groups[n], [*between[n], 0]):
                    words += [run, *([f"walk {rounds}" if rounds > 1 else "walk"] if rounds else [])]
        if not brings:
            found.append((then, self.played(words), pieces[-1] * self.round))
        if self.played(words) > rules.STRETCH:
            return None
        return [*words, self.stop(then)], found

    def line(self, draft: Draft, scene: str, then: str) -> Line | None:
        """A throw: the scene at this stop, and the walk to the one where `then` comes."""
        thrown = self.walk(then)
        if thrown is None:
            return None
        walk, found = thrown
        spot = self.spot(scene)
        begun = draft.long + self.played(spot)
        acts = [(word, draft.long + self.played(spot[:n])) for n, word in enumerate(spot) if word in rules.acts(scene)[1]]
        return Line([*spot, *walk], [(one, begun + at, plain) for one, at, plain in found], acts, self.played(spot) + self.played(walk),
                    self.played(spot) + self.tenths("start") + self.tenths(walk[-1]), then)

    # -------------------------------------------------------------------------------------------------------------------
    # Whether it may follow, and how due it is

    def fits(self, draft: Draft, line: Line, closing: bool) -> bool:
        """The rules from scene to scene, as far as the page goes, and round its end as far as it has begun."""
        done = draft.done + line.found
        if closing:
            done += [(scene, at + self.goal, plain) for scene, at, plain in draft.done[1:12]]
        stops = draft.long + line.long - self.tenths(line.words[-1])
        acts = draft.acts + line.acts + ([(act, at + self.goal) for act, at in draft.acts[:6]] if closing else [(act, stops + after) for act, after in self.latest(line.next)])
        for n in range(len(draft.acts), len(acts)):
            if any(act == acts[n][0] and acts[n][1] - at < max(self.pace.again, rules.SELDOM.get(act, 0)) for act, at in acts[:n]):
                return False
        for n in range(len(draft.done), len(done)):
            scene, at, _ = done[n]
            for other, when, _ in done[max(n - 12, 0):n]:
                if rules.acts(scene)[0] and rules.acts(other)[0] and at - when < self.pace.run_again:
                    return False
            names = [one for one, _, _ in done[:n + 1]]
            if names[-2:-1] == names[-1:] or len(names) > 3 and names[-4:-2] == names[-2:]:
                return False
            if rules.acts(scene)[0] and rules.alike(names, self.lengths) or rules.to_and_fro(names):
                return False
            last = done[max(n - 3, 0):n + 1]
            if rules.beats([b - a for (_, a, _), (_, b, _) in zip(last, last[1:])], rules.BEAT + 5) or n > 2 and rules.beats([plain for _, _, plain in last], rules.SAME):
                return False
        return True

    def due(self, draft: Draft, line: Line) -> float:
        """How far its scenes are behind what is wanted of them by then, and a little for each; less where he is stopped for too much of the page."""
        value, had = 0.0, Counter(scene for scene, _, _ in draft.done)
        for scene, at, _ in line.found:
            value += max(-2, min((at + 3000) * self.rota[scene] / 6000 - had[scene], 2))
            had[scene] += 1
        share, then = self.pace.stopped - 0.02, self.usual(line.next)
        over = draft.stopped + line.stopped + then - share * (draft.long + line.long + then)
        return value / len(line.found) + 0.15 * len(line.found) + 0.25 * self.dice.random() - max(0, over) / 150

    def page(self) -> list[list[str]]:
        """A whole page without a fault."""
        if (self.age, self.channel) in ROWS:
            return self.by_row([(SIGNS[one.rstrip("0123456789")], int(one.lstrip("SB"))) for one in ROWS[self.age, self.channel].split()])
        for _ in range(TRIES):
            plainly = {scene: times for scene, times in self.stops.items() if not rules.acts(scene)[0]}
            first = self.dice.choices(list(plainly), list(plainly.values()))[0]
            draft, scene = Draft(done=[(first, -self.tenths(self.stop(first)), 0)]), first
            while True:
                left = self.goal - draft.long
                best = None
                for _ in range(THROWS):
                    closing = left < 900 and self.dice.random() < 0.5
                    then = first if closing else self.dice.choices(list(self.stops), list(self.stops.values()))[0]
                    line = self.line(draft, scene, then)
                    if line is None or line.long > left + 60 or closing and abs(line.long - left) > 60 or not self.fits(draft, line, closing):
                        continue
                    line.worth = 9 if closing else self.due(draft, line)
                    if best is None or line.worth > best.worth:
                        best = line
                if best is None:
                    break
                draft.lines.append(best.words)
                draft.done += best.found
                draft.acts += best.acts
                draft.long += best.long
                draft.stopped += best.stopped
                scene = best.next
                if best.worth == 9:
                    lines = self.to_length(draft.lines, self.goal - draft.long)
                    if lines and not rules.faults(score.film(self.age, self.channel, lines), self.pace):
                        return lines
                    break
        raise RuntimeError(f"{self.age}.{self.channel}: no page found; another --seed")

    def by_row(self, row: list[tuple[str, int]]) -> list[list[str]]:
        """A page whose scenes and walks are set, without a fault."""
        for _ in range(TRIES * 10):
            lines = [[*self.spot(scene), "start", *self.plain(rounds), self.stop(then)] for (scene, rounds), (then, _) in zip(row, [*row[1:], row[0]])]
            lines = self.to_length(lines, self.goal - sum(map(self.played, lines)))
            if lines and not rules.faults(score.film(self.age, self.channel, lines), self.pace):
                return lines
        raise RuntimeError(f"{self.age}.{self.channel}: no page found; another --seed")

    def to_length(self, lines: list[list[str]], more: int) -> list[list[str]] | None:
        """The page made `more` tenths longer or shorter where he sits, a few tenths each, from the end on."""
        lines = [list(line) for line in lines]
        for _ in range(12):
            for line in reversed(lines):
                if not more or "sit" not in line:
                    continue
                a, b = line.index("sit") + 1, line.index("rise")
                seat = self.played(line[a:b])
                n = self.dice.choice([k for k in range(a, b) if line[k].isdigit()])
                step = min(max(more, -6, self.seat[0] - seat, BLINKING[0] - int(line[n])), 6, self.seat[1] - seat)
                if step * more > 0:
                    line[n], more = str(int(line[n]) + step), more - step
        return lines if not more else None


def blinking(dice: random.Random, age: str, left: int) -> list[str]:
    """So many tenths on the seat, in which his lids fall now and then."""
    words, blink = [], BLINKS[age][2]
    long = len(score.library(age).clip(blink).shots)
    while True:
        still = round(dice.triangular(*BLINKING))
        if still + long + BLINKING[0] > left:
            return [*words, str(left)]
        words += [str(still), blink]
        left -= still + long


def sitting(age: str, channel: str, seed: int) -> list[list[str]]:
    """A page on which he sits by the road: one thing after the other (rules.SEATED), and the seats between, never as long as the ones before."""
    dice, goal, (least, most) = random.Random(f"{age}.{channel}.{seed}"), score.MINUTES[channel] * 600, rules.SITS[channel]
    foot, does = score.library(age).foot, rules.SEATED[channel][age]
    around = foot.strip // foot.round
    rounds = [k for k in range(2, 140 // len(foot.takes["walk"])) if (k + foot.rounds) % around == 0]
    stop, stands, rest = *rules.comes(age, False)[:2], str(rules.rests(age)[0])
    up = {"stretch": lambda: ["rise", rest, "stretch", "15", "sit"], "yawn": lambda: ["rise", rest, "yawn", "15", "sit"], "nodOff": lambda: ["nodOff"],
          "walk": lambda: ["rise", rest if "stretch" in does else "15", "start", f"walk {dice.choice(rounds)}", stop, *[str(stands)] * bool(stands), "sit"]}
    for _ in range(4000):
        things = [does[0]]
        lines, long = [], 0
        while long < goal - 2 * most:
            words = up[things[-1]]()
            line = [*blinking(dice, age, dice.randint(least, most)), *words]
            long += len(score.play(age, channel, [line], "seat")[0])
            lines.append(line)
            things.append(dice.choices(does, [OFTEN[one] for one in does])[0])
        words = up[things[-1]]()
        left = goal - long - len(score.play(age, channel, [words], "seat")[0])
        if not least <= left <= most:
            continue
        lines.append([*blinking(dice, age, left), *words])
        if len(does) == 2 and channel == "seat" and any(a == b == c for a, b, c in zip(things, things[1:], things[2:])):
            continue
        if not rules.faults(score.film(age, channel, lines)):
            return lines
    raise RuntimeError(f"{age}.{channel}: no page found; another --seed")


def asleep(age: str, seed: int) -> list[list[str]]:
    """The sleeping page: every minute or two his head comes up a little and sinks again, never in a rhythm."""
    dice, goal = random.Random(f"{age}.sleep.{seed}"), score.MINUTES["sleep"] * 600
    stir = len(score.library(age).clip("stir").shots)
    for _ in range(4000):
        gaps = [dice.randint(rules.STIRS[0], rules.STIRS[1]) for _ in range(7)]
        gaps[-1] += goal - sum(gaps)
        lines = [[str(gap - stir), "stir"] for gap in gaps]
        if gaps[-1] > stir and not rules.faults(score.film(age, "sleep", lines, "sleep")):
            return lines
    raise RuntimeError(f"{age}.sleep: no page found; another --seed")


HEAD = """# {what}
# Written by compose.py (seed {seed}) and open to every change by hand; rules.py says what breaks a rule.
# A number: he rests so many tenths of a second. "walk 3": three rounds of the walk. All else are clips (life.json, acts.json).
"""


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("age", choices=score.AGES)
    parser.add_argument("channel", choices=[*rules.ROTA, *rules.SEATED, "sleep"])
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args(argv)
    if args.channel in rules.SEATED:
        lines = sitting(args.age, args.channel, args.seed)
    else:
        lines = asleep(args.age, args.seed) if args.channel == "sleep" else Composer(args.age, args.channel, args.seed).page()
    who = {"child": "The child", "middle": "The grown-up", "old": "The older man"}[args.age]
    what = {"walk": "out walking on a fine day, 20 minutes", "walkTired": "out walking on a tired day, 10 minutes", "seat": "seated by the road, 10 minutes",
            "seatTired": "seated by the road and sleepy, 10 minutes", "sleep": "asleep where he sits, 10 minutes"}[args.channel]
    text = HEAD.format(what=f"{who}, {what}.", seed=args.seed) + "\n" + "\n".join(", ".join(line) for line in lines) + "\n"
    if args.write:
        score.page(args.age, args.channel).parent.mkdir(exist_ok=True)
        score.page(args.age, args.channel).write_text(text, encoding="utf-8")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
