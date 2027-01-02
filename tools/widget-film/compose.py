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
#: He walks so many rounds at least after setting off and before a stop that has nothing to do with a run.
ROUNDS = 3
THROWS, TRIES = 80, 300


@dataclass
class Draft:
    """A page as far as it is written: its lines, its scenes with their tenths, and for how long he has been stopped."""
    lines: list[list[str]] = field(default_factory=list)
    done: list[tuple[str, int]] = field(default_factory=list)
    long: int = 0
    stopped: int = 0


@dataclass
class Line:
    """A throw: the words of a stop and of the walk after it, the scenes that begin in it, how long it is and how long he is stopped."""
    words: list[str]
    found: list[tuple[str, int]]
    long: int
    stopped: int
    next: str
    worth: float = 0


class Composer:
    def __init__(self, age: str, channel: str, seed: int):
        self.age, self.channel, self.dice = age, channel, random.Random(f"{age}.{channel}.{seed}")
        self.shelf, self.goal = score.library(age), score.MINUTES[channel] * 600
        self.rota, self.seat = rules.ROTA[channel][age], rules.SEATS[channel][age]
        foot = self.shelf.foot
        self.round = len(foot.takes["walk"])
        self.around, self.between = foot.strip // foot.round, foot.rounds    # rounds in the strip, and those a stop with its setting-off takes
        self.blinks = BLINKS[age]
        self.runs = [scene for scene in self.rota if scene in rules.RUNS]
        self.stops = {scene: times for scene, times in self.rota.items() if scene not in rules.RUNS}

    @lru_cache(None)
    def tenths(self, word: str) -> int:
        return len(self.shelf.clip(word).shots)

    @lru_cache(None)
    def road(self, word: str) -> int:
        """How many rounds of the walk's ground an act of the walk takes."""
        return round(sum(self.shelf.clip(word).ground) / self.shelf.foot.round)

    def played(self, words: list[str]) -> int:
        return sum(int(word) if word.isdigit() else self.tenths(word.split()[0]) * int((word.split() + ["1"])[1]) for word in words)

    # -------------------------------------------------------------------------------------------------------------------
    # One throw

    def quick(self) -> str:
        return str(self.dice.randint(rules.QUICK[0], rules.QUICK[1] - 1))

    def spot(self, scene: str) -> list[str]:
        """What he does at a stop, from the first rest to the last."""
        words = [self.quick()]
        for act in scene.split():
            if act in rules.RUNS:
                continue
            words += [*self.seated(), self.quick()] if act == "sit" else [act, self.quick()]
        return words

    @lru_cache(None)
    def usual(self, scene: str) -> float:
        """How long he is stopped for a scene, as a rule."""
        acts = [act for act in scene.split() if act not in rules.RUNS]
        sits = (self.tenths("rise") + sum(self.seat) / 2) * ("sit" in acts)
        return self.tenths("stop") + self.tenths("start") + sum(self.tenths(act) for act in acts) + sits + 5 * (len(acts) + 1)

    def seated(self) -> list[str]:
        """He sits down, sits a while, in which his lids fall now and then, and gets up."""
        left, words = self.dice.randint(*self.seat), ["sit"]
        blink = self.blinks[2]
        while True:
            still = round(self.dice.triangular(*BLINKING))
            if still + self.tenths(blink) + BLINKING[0] > left:
                return [*words, str(left), "rise"]
            words += [str(still), blink]
            left -= still + self.tenths(blink)

    def plain(self, rounds: int) -> list[str]:
        """So many rounds of plain walk, with a blink now and then."""
        words, left = [], rounds
        while True:
            before = max(1, round(self.dice.triangular(*BLINKING) / self.round))
            if before + 2 > left:
                return [*words, f"walk {left}" if left > 1 else "walk"]
            words += [f"walk {before}" if before > 1 else "walk", self.dice.choice(self.blinks[:2])]
            left -= before + 1

    def walk(self, then: str) -> tuple[list[str], list[tuple[str, int]]] | None:
        """From the setting-off to the stop at which the scene `then` comes, and the runs on the way with their tenths: as many rounds of ground as
        the strip wants, no plain walk too long, and no two runs too near each other."""
        dice, run = self.dice, next((act for act in then.split() if act in rules.RUNS), None)
        alone = dice.choice((0, 1, 1, 2)) if self.runs else 0
        runs = [*[dice.choice(self.runs) for _ in range(alone)], *[run] * bool(run)]
        most = rules.PLAIN // self.round
        between = -(-(rules.RUN_AGAIN + 5 - self.tenths(runs[0])) // self.round) if len(runs) > 1 else 0
        pieces = [dice.randint(ROUNDS, most)]
        for n in range(len(runs)):
            last = n == len(runs) - 1
            pieces.append(dice.randint(1, 2) if last and run else dice.randint(ROUNDS + 1, most) if last else dice.randint(between, most))
        ground = sum(pieces) + sum(self.road(one) for one in runs)
        if (ground + self.between) % self.around:
            return None
        words, found = ["start"], []
        for piece, one in zip(pieces, [*runs, None]):
            words += self.plain(piece)
            if one:
                found.append((one, self.played(words)))
                words.append(one)
        if self.played(words) > rules.STRETCH:
            return None
        return [*words, "stop"], found

    def line(self, draft: Draft, scene: str, then: str) -> Line | None:
        """A throw: the scene at this stop, and the walk to the one where `then` comes."""
        thrown = self.walk(then)
        if thrown is None:
            return None
        walk, runs = thrown
        spot = self.spot(scene)
        begun = draft.long + self.played(spot)
        found = [(run, begun + at) for run, at in runs]
        end = begun + self.played(walk)
        if then.split()[0] in rules.RUNS:
            found[-1] = (then, found[-1][1])
        else:
            found.append((then, end - self.tenths("stop")))
        return Line([*spot, *walk], found, end - draft.long, self.played(spot) + self.tenths("start") + self.tenths("stop"), then)

    # -------------------------------------------------------------------------------------------------------------------
    # Whether it may follow, and how due it is

    def fits(self, draft: Draft, line: Line, closing: bool) -> bool:
        """The rules from scene to scene, as far as the page goes, and round its end as far as it has begun."""
        done = draft.done + line.found
        if closing:
            done = done[:-1] + [(scene, at + self.goal) for scene, at in draft.done[:12]]
        fresh = len(draft.done)
        for n in range(max(fresh - 1, 0), len(done)):
            scene, at = done[n]
            for other, when in done[max(n - 12, 0):n]:
                if scene == other and scene not in rules.RUNS and at - when < rules.AGAIN + 20:
                    return False
                if scene.startswith(rules.RUNS) and other.startswith(rules.RUNS) and at - when < rules.RUN_AGAIN:
                    return False
            names = [one for one, _ in done[max(n - 3, 0):n + 1]]
            if len(names) == 4 and names[:2] == names[2:]:
                return False
            gaps = [b - a for (_, a), (_, b) in zip(done[max(n - 3, 0):n], done[max(n - 2, 0):n + 1])]
            if len(gaps) == 3 and max(gaps) - min(gaps) < rules.BEAT + 5:
                return False
        return True

    def due(self, draft: Draft, line: Line) -> float:
        """How long its scenes have been away, measured by how often they are wanted; less where he is stopped for too much of the page."""
        value, last = 0.0, {scene: at for scene, at in draft.done}
        for scene, at in line.found:
            value += min((at - last.get(scene, -3000)) * self.rota[scene] / 6000, 2)
            last[scene] = at
        share, then = rules.STOPPED[self.age] - 0.02, self.usual(line.next)
        over = draft.stopped + line.stopped + then - share * (draft.long + line.long + then)
        return value / len(line.found) + 0.15 * len(line.found) + 0.25 * self.dice.random() - max(0, over) / 150

    def page(self) -> list[list[str]]:
        """A whole page without a fault."""
        for _ in range(TRIES):
            first = self.dice.choices(list(self.stops), list(self.stops.values()))[0]
            draft, scene = Draft(done=[(first, 0)]), first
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
                draft.long += best.long
                draft.stopped += best.stopped
                scene = best.next
                if best.worth == 9:
                    lines = self.to_length(draft.lines, self.goal - draft.long)
                    if lines and not rules.faults(score.film(self.age, self.channel, lines)):
                        return lines
                    break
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
    parser.add_argument("channel", choices=[*sorted(rules.ROTA), "sleep"])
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
