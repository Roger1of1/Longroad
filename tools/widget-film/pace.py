#!/usr/bin/env python3
"""How often something happens, to be judged by eye: two small widgets one above the other, at the real pace and uncut. Above a stretch of a quieter page that the
composer drafts only for this (`rules.QUIET`), below one of the child's own (score/child.walk.txt).

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/pace.py --pools <file> OUT        # OUT/pace.mp4, and the numbers of every page on which he walks
    $P -I -B tools/widget-film/pace.py --numbers                 # the numbers alone

Of each page that stretch is shown which is most like the whole: it begins and ends as he walks, so that no scene is cut in two, and has as many scenes, no two alike, of
those he plays most often, and as much to see at a glance; and the two never sit at the same time, for then there is nothing to compare. It belongs to the preview and not to the repository's films: see chapters.py for `--pools` and the font.
"""
from __future__ import annotations

import argparse
import sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import chapters  # noqa: E402
import compose  # noqa: E402
import film  # noqa: E402
import rules  # noqa: E402
import score  # noqa: E402
import sheets  # noqa: E402

from PIL import Image, ImageDraw, ImageFont  # noqa: E402

CARD, WIDE = (1080, 1920), 800                       # px: the card, and a widget on it
ROWS = ((95, 150), (1040, 1095))                     # where a caption's middle and its widget's upper edge lie
LONG = 660                                           # tenths
SEED = 2                                             # the quieter page's
CAPTIONS = ("A：安静一点，一分钟不到两段", "B：活泼一点，一分钟两三段")
EVERY = 50                                           # tenths: a step of the histogram


def quieter() -> score.Film:
    """The page drafted only to be shown here."""
    return score.film("child", "walk", compose.Composer("child", "walk", SEED, rules.QUIET).page())


def within(made: score.Film, first: int) -> list[rules.Scene]:
    """The scenes one sees in the stretch from the tenth `first` on: those of which at least three seconds are in it."""
    whole = len(made)
    return [one for one in rules.scenes(made) if (one.at - first) % whole < LONG - 30 or (one.at + one.long - 30 - first) % whole < LONG - 30]


def seated(made: score.Film, first: int) -> set[int]:
    """The tenths of the stretch in which he sits."""
    return {(at + n - first) % len(made) for at, long in rules.seats(made) for n in range(long)} & set(range(LONG))


def typical(made: score.Film, other: set[int] = frozenset()) -> int:
    """The first tenth of the stretch that is most like the page, and in which he does not sit while the `other` one does."""
    many, seen = len(rules.scenes(made)) / len(made) * LONG, rules.glances(made)
    busy, often = rules.looks(made), Counter(one.does for one in rules.scenes(made))

    def unlike(first: int) -> tuple[int, int, int, float, float]:
        found, here = [one.does for one in within(made, first)], [busy[(first + n) % len(made)] for n in range(LONG - 100)]
        same = len(found) - len(set(found)) + 2 - len({" ".join(rules.acts(does)[1]) for does in found})
        return len(seated(made, first) & other), round(abs(len(found) - many)), max(same, 0), -sum(often[does] for does in found) / max(len(found), 1), abs(sum(here) / len(here) - seen)

    walks = [tenth for part in made.parts if part.kind == "walk" for tenth in range(part.at, part.at + part.long)]
    there = set(walks)
    return min((first for first in walks if first % 10 == 0 and (first + LONG) % len(made) in there), key=unlike)


def told(name: str, made: score.Film) -> str:
    """How much one sees on a page, and whether it has a pulse: how long it is from scene to scene, and in how many scenes he runs as far as in the others."""
    found, per = rules.scenes(made), 6000 / len(made)
    plain = [one.before for one in found]
    gaps = Counter((then.at - one.at) // EVERY for one, then in zip(found, [*found[1:], rules.Scene(found[0].at + len(made), 0, "", 0)]))
    runs = Counter(" + ".join(rules.acts(one.does)[0]) or "no run" for one in found)
    return (f"{name}: {len(found) * per:g} scenes in ten minutes; {rules.glances(made):.0%} of all looks of ten seconds see something else than plain walking; stopped for "
            f"{rules.stopped(made):.0%}; nothing but his lids moves for {rules.still(made) / 10:.1f} s at the most; plain walk {min(plain) / 10:.0f} to {max(plain) / 10:.0f} s, {sum(plain) / len(plain) / 10:.0f} on average\n"
            f"  from scene to scene (s): " + ", ".join(f"{n * EVERY // 10}-{(n + 1) * EVERY // 10}: {gaps[n]}" for n in range(min(gaps), max(gaps) + 1))
            + "\n  of all scenes: " + ", ".join(f"{run} {many / len(found):.0%}" for run, many in runs.most_common()))


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("out", type=Path, nargs="?")
    parser.add_argument("--pools", type=Path)
    parser.add_argument("--numbers", action="store_true")
    args = parser.parse_args(argv)
    pages = [quieter(), score.read("child", "walk")]
    for age in score.AGES:
        for channel in rules.ROTA:
            if score.page(age, channel).is_file():
                print(told(f"{age}.{channel}", score.read(age, channel)))
    print(told("the quieter page", pages[0]), "\n  its faults:", rules.faults(pages[0], rules.QUIET) or "none")
    firsts = [typical(pages[0])]
    firsts.append(typical(pages[1], seated(pages[0], firsts[0])))
    shown = [within(made, first) for made, first in zip(pages, firsts)]
    for name, first, scenes in zip("AB", firsts, shown):
        print(f"{name}: from {score.at(first)} on for {LONG / 10:.0f} s: " + ", ".join(f"{one.does} after {(one.at - first) / 10:.0f} s" for one in scenes))
    if args.numbers or not args.out:
        return 0
    args.out.mkdir(parents=True, exist_ok=True)
    share = chapters.paper().resize(CARD).convert("RGBA")
    pen, font = ImageDraw.Draw(share), ImageFont.truetype(sheets.FONT, chapters.LETTERS)
    for caption, (middle, _) in zip(CAPTIONS, ROWS):
        pen.text((CARD[0] / 2, middle), caption, font=font, fill=chapters.INK, anchor="mm")
    stage = film.Stage("systemSmall", "steady", "clear", False, "child", 2, args.pools)
    takes = [chapters.plain(stage, made, first, first + LONG) for made, first in zip(pages, firsts)]
    writer = film.Writer(args.out / "pace.mp4", CARD)
    for n in range(LONG):
        card = share.copy()
        for take, (_, top) in zip(takes, ROWS):
            widget = film.rounded(take.picture(n), stage.k).convert("RGBa").resize((WIDE, WIDE), Image.LANCZOS).convert("RGBA")
            card.alpha_composite(widget, ((CARD[0] - WIDE) // 2, top))
        writer.add(card)
    writer.close()
    print(f"{writer.path}: {writer.count / film.FPS:.1f} s, {writer.path.stat().st_size / 1e6:.1f} MB; " + ", ".join(CAPTIONS))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
