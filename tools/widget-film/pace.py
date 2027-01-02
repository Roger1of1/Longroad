#!/usr/bin/env python3
"""How often something happens, to be judged by eye: two small widgets one above the other, at the real pace and uncut. Above a stretch of the child's own page
(score/child.walk.txt), below one of a livelier page that the composer drafts only for this (`rules.LIVELIER`).

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/pace.py --pools <file> OUT        # OUT/pace.mp4, and the numbers of every page on which he walks
    $P -I -B tools/widget-film/pace.py --numbers                 # the numbers alone

Of each page that stretch is shown which is most like the whole: as many scenes, as much to see at a glance, neither the liveliest nor the quietest. It belongs to
the preview and not to the repository's films: see chapters.py for `--pools` and the font.
"""
from __future__ import annotations

import argparse
import sys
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
SEED = 2                                             # the livelier page's
COUNTED = "零一两三四五"


def livelier() -> score.Film:
    """The page drafted only to be shown here."""
    return score.film("child", "walk", compose.Composer("child", "walk", SEED, rules.LIVELIER).page())


def within(made: score.Film, first: int) -> list[rules.Scene]:
    """The scenes one sees in the stretch from the tenth `first` on: those of which at least three seconds are in it."""
    whole = len(made)
    return [one for one in rules.scenes(made) if (one.at - first) % whole < LONG - 30 or (one.at + one.long - 30 - first) % whole < LONG - 30]


def typical(made: score.Film) -> int:
    """The first tenth of the stretch that is most like the page."""
    many, seen = len(rules.scenes(made)) / len(made) * LONG, rules.glances(made)
    busy = rules.looks(made)

    def unlike(first: int) -> tuple[float, float]:
        here = [busy[(first + n) % len(made)] for n in range(LONG - 100)]
        return abs(len(within(made, first)) - many), abs(sum(here) / len(here) - seen)

    return min(range(0, len(made), 10), key=lambda first: (round(unlike(first)[0]), unlike(first)[1]))


def told(name: str, made: score.Film) -> str:
    found, per = rules.scenes(made), 6000 / len(made)
    return f"{name}: {len(found) * per:g} scenes in ten minutes; {rules.glances(made):.0%} of all looks of ten seconds see something else than plain walking; stopped for {rules.stopped(made):.0%}"


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("out", type=Path, nargs="?")
    parser.add_argument("--pools", type=Path)
    parser.add_argument("--numbers", action="store_true")
    args = parser.parse_args(argv)
    pages = [score.read("child", "walk"), livelier()]
    for age in score.AGES:
        for channel in rules.ROTA:
            if score.page(age, channel).is_file():
                print(told(f"{age}.{channel}", score.read(age, channel)))
    print(told("the livelier page", pages[1]), "; its faults:", rules.faults(pages[1], rules.LIVELIER) or "none")
    firsts = [typical(made) for made in pages]
    shown = [within(made, first) for made, first in zip(pages, firsts)]
    for name, first, scenes in zip("AB", firsts, shown):
        print(f"{name}: from {score.at(first)} on for {LONG / 10:.0f} s: " + ", ".join(f"{one.does} after {(one.at - first) / 10:.0f} s" for one in scenes))
    if args.numbers or not args.out:
        return 0
    args.out.mkdir(parents=True, exist_ok=True)
    captions = [f"{name}：一分钟{COUNTED[round(len(rules.scenes(made)) * 600 / len(made))]}段" for name, made in zip("AB", pages)]
    share = chapters.paper().resize(CARD).convert("RGBA")
    pen, font = ImageDraw.Draw(share), ImageFont.truetype(sheets.FONT, chapters.LETTERS)
    for caption, (middle, _) in zip(captions, ROWS):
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
    print(f"{writer.path}: {writer.count / film.FPS:.1f} s, {writer.path.stat().st_size / 1e6:.1f} MB; " + ", ".join(captions))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
