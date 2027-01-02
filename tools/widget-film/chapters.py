#!/usr/bin/env python3
"""The film Roger judges (docs/plans/2027-01-01-widget-film.md, section 9): chapters of the widget as it will look, one mp4 each and one of all.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/chapters.py --pools <file> OUT                    # every chapter, then film.mp4
    $P -I -B tools/widget-film/chapters.py --pools <file> --only 1 OUT           # one chapter
    $P -I -B tools/widget-film/chapters.py --pools <file> --moving sharp OUT     # with a ground that stays sharp while it runs

`--pools`: what tools/coast/living-export.sh prints, `SceneLivingShadow` in Swift (his pool of shadow); without it he throws none. Needs ffmpeg and
the font WenQuanYi Zen Hei for the captions. Nothing of it belongs into the repository: OUT is a folder outside.

A chapter is a row of takes, and a take is a stretch of a score's film on one stage. Between two takes the widget goes, the card stands empty with the
next caption for half a second, and the next widget comes: nowhere in the film does one person turn into another.
"""
from __future__ import annotations

import argparse
import sys
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import film  # noqa: E402
import passage  # noqa: E402
import score  # noqa: E402
import sheets  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

CARD = (1080, 1350)
MARGIN, TOP = 30, 262                                # the widget's place on the card
PAPER = ((226, 232, 232), (240, 231, 217))           # the card behind it, from top to bottom
INK = (58, 50, 44)
LETTERS = 50
FADE, EMPTY = 2, 4                                   # tenths: a widget goes or comes, and the card between two stands empty


@dataclass
class Take:
    """A stretch of the film of one widget: `long` pictures, and the nth as the widget shows it."""
    stage: film.Stage
    long: int
    picture: Callable[[int], Image.Image]


def plain(stage: film.Stage, made: score.Film, first: int = 0, last: int | None = None) -> Take:
    """A score's film as it is, from the tenth `first` on."""
    last = len(made) if last is None else last

    def picture(n: int) -> Image.Image:
        at = (first + n) % len(made)
        return stage.picture(made.places[at], made.speeds[at], [(made.age, made.shots[at], 0)])

    return Take(stage, last - first, picture)


def played_out(stage: film.Stage, moments: list[passage.Moment]) -> Take:
    """A change of the person."""
    def picture(n: int) -> Image.Image:
        now = moments[n]
        return stage.picture(now.place, now.speed, list(now.people), now.strip_of)

    return Take(stage, len(moments), picture)


def short(age: str, words: str) -> score.Film:
    """A few words of a score, for a take of its own."""
    return score.film(age, "take", score.phrases(words))


# ---------------------------------------------------------------------------------------------------------------------------
# The card

@lru_cache(None)
def paper() -> Image.Image:
    share = np.linspace(0, 1, CARD[1])[:, None, None]
    rows = np.array(PAPER[0]) * (1 - share) + np.array(PAPER[1]) * share
    return Image.fromarray(np.rint(np.broadcast_to(rows, (CARD[1], CARD[0], 3))).astype(np.uint8), "RGB").convert("RGBA")


@lru_cache(8)
def card(caption: str) -> Image.Image:
    """The card with its caption, one line or two, in the middle above the widget."""
    made = paper().copy()
    pen, font = ImageDraw.Draw(made), ImageFont.truetype(sheets.FONT, LETTERS)
    lines = caption.split("\n")
    pitch = round(LETTERS * 1.45)
    y = TOP / 2 - pitch * (len(lines) - 1) / 2
    for line in lines:
        pen.text((CARD[0] / 2, y), line, font=font, fill=INK, anchor="mm")
        y += pitch
    return made


def laid(caption: str, take: Take, n: int) -> Image.Image:
    """The card with the nth picture of a take on it."""
    made = card(caption).copy()
    widget = film.rounded(take.picture(n), take.stage.k)
    wide = CARD[0] - 2 * MARGIN
    if widget.width != wide:
        widget = widget.convert("RGBa").resize((wide, round(widget.height * wide / widget.width)), Image.LANCZOS).convert("RGBA")
    made.alpha_composite(widget, (MARGIN, TOP + (wide - widget.height) // 2))
    return made


def played(chapter: "Chapter") -> Iterator[Image.Image]:
    """The pictures of a chapter, one a tenth, with an empty card before each take."""
    for caption, take in chapter.takes:
        empty = card(caption)
        for _ in range(EMPTY):
            yield empty
        for n in range(take.long):
            shown = min(n + 1, take.long - n, FADE + 1) / (FADE + 1)
            now = laid(caption, take, n)
            yield now if shown == 1 else Image.blend(empty, now, shown)


@dataclass
class Chapter:
    name: str
    takes: list[tuple[str, Take]]


# ---------------------------------------------------------------------------------------------------------------------------
# What is in it

class Studio:
    """Stages by what they show, each made once."""

    def __init__(self, export: Path | None, moving: str):
        self.export, self.moving = export, moving

    @lru_cache(4)
    def stage(self, age: str, slope: str = "steady", weather: str = "clear", night: bool = False, family: str = "systemSmall") -> film.Stage:
        return film.Stage(family, slope, weather, night, age, 2, self.export, self.moving)


def first(studio: Studio) -> Chapter:
    """The road goes with the steps, and stops with them."""
    words = "小人走，路就往后退\n小人停，路也停"
    return Chapter("1-road", [
        (words, plain(studio.stage("child"), short("child", "10, start, walk 2, stop, 15"))),
        (words, plain(studio.stage("middle"), short("middle", "10, start, walk 5, stop, 15"))),
    ])


def second(studio: Studio) -> Chapter:
    """Ordinary life, uncut: the first half minute of the child's page."""
    return Chapter("2-life", [("平常的三十秒，一刀没剪\n隔几秒就有一件小事", plain(studio.stage("child"), score.read("child", "walk"), 0, 300))])


def third(studio: Studio) -> Chapter:
    """The older man uphill, from his page: he sets off, looks up, stands a while, holds his back."""
    return Chapter("3-uphill", [("老人上坡，走得慢\n抬头看看天，站住歇歇，扶一扶腰", plain(studio.stage("old", "care"), score.read("old", "walk"), 39, 263))])


def changes(stage: film.Stage, gather: int | None = None) -> tuple[list[passage.Moment], list[passage.Moment]]:
    """The two changes of the person: the child comes up from behind, and the child goes ahead."""
    edges = passage.room(film.STANDS[stage.family], stage.size[0] / stage.k)
    return (passage.before("old", 1) + passage.passes("old", "child", edges, 10, 3, gather),
            passage.before("child", 1) + passage.follows("child", "old", edges, 10, 4, 2, gather))


def fifth(studio: Studio) -> Chapter:
    """The two changes of the person."""
    stage = studio.stage("child")
    up, down = changes(stage)
    return Chapter("5-change", [("昨晚睡得好：小孩从后面走上来\n老人留在后面", played_out(stage, up)), ("昨晚没睡好：小孩先走一步\n老人慢慢跟上来", played_out(stage, down))])


CHAPTERS = {1: first, 2: second, 3: third, 5: fifth}


# ---------------------------------------------------------------------------------------------------------------------------

def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("out", type=Path)
    parser.add_argument("--pools", type=Path)
    parser.add_argument("--only", type=int, choices=sorted(CHAPTERS))
    parser.add_argument("--moving", choices=("soft", "even", "sharp"), default="soft")
    args = parser.parse_args(argv)
    args.out.mkdir(parents=True, exist_ok=True)
    studio = Studio(args.pools, args.moving)
    whole = None if args.only else film.Writer(args.out / "film.mp4", CARD)
    for number in [args.only] if args.only else sorted(CHAPTERS):
        chapter = CHAPTERS[number](studio)
        name = chapter.name + ("" if args.moving == "soft" else f"-{args.moving}")
        writer = film.Writer(args.out / f"{name}.mp4", CARD)
        for picture in played(chapter):
            writer.add(picture)
            if whole:
                whole.add(picture)
        writer.close()
        print(f"{writer.path}: {writer.count / film.FPS:.1f} s, {writer.path.stat().st_size / 1e6:.1f} MB")
    if whole:
        whole.close()
        print(f"{whole.path}: {whole.count / film.FPS:.1f} s, {whole.path.stat().st_size / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
