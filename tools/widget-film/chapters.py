#!/usr/bin/env python3
"""The film Roger judges (docs/plans/2027-01-01-widget-film.md, section 9): chapters of the widget as it will look, one mp4 each and one of all.

    P=<bake.sh's python: Pillow, numpy>
    $P -I -B tools/widget-film/chapters.py --pools <file> OUT                    # every chapter, then film.mp4
    $P -I -B tools/widget-film/chapters.py --pools <file> --only 1 OUT           # one chapter, and film.mp4 anew if the others lie in OUT
    $P -I -B tools/widget-film/chapters.py --pools <file> --clip morning OUT     # a clip by itself (CLIPS), which is no part of the film
    $P -I -B tools/widget-film/chapters.py --pools <file> --moving sharp OUT     # with a ground that stays sharp while it runs

`--pools`: what tools/coast/living-export.sh prints, `SceneLivingShadow` in Swift (his pool of shadow); without it he throws none. Needs ffmpeg and
the font WenQuanYi Zen Hei for the captions. Nothing of it belongs into the repository: OUT is a folder outside.

A chapter is a row of takes, and a take is a stretch of a score's film on one stage. Between two takes the widget goes, the card stands empty with the
next caption for half a second, and the next widget comes: nowhere in the film does one person turn into another.
"""
from __future__ import annotations

import argparse
import subprocess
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


#: What a finger brings at once, tenth by tenth after it: how much of the finger shows and how large it is, and how much of the three strokes. They come
#: up in a quarter of a second and stand until the system brings the new timeline, which is there before he answers (1.8 s after the finger at the earliest).
FINGER = ((0.55, 1.25), (1, 1), (1, 0.94), (0.7, 1), (0.3, 1.1))
STROKES = (0, 0.4, 0.85, *(1,) * 13, 0.6, 0.2)


def touched(take: Take, age: str, at: int, seated: bool = False) -> Take:
    """The same with a finger on him at its tenth `at`."""
    def picture(n: int) -> Image.Image:
        made, since = take.picture(n), n - at
        if 0 <= since < len(STROKES) and STROKES[since]:
            take.stage.lay_strokes(made, age, STROKES[since], seated)
        if 0 <= since < len(FINGER):
            take.stage.lay_finger(made, age, *FINGER[since], seated)
        return made

    return Take(take.stage, take.long, picture)


#: The takes that are no stretch of a page: whose they are, the posture they begin and end in, and their words, as on a page (score.py). What the words say beyond
#: what is shown is there for the film to close.
WORDS = {
    "child on the road": ("child", "stand", "5, start, walk 2, stop, 10"),
    "grown-up on the road": ("middle", "stand", "5, start, walk 5, stop, 10"),
    "grown-up in the morning": ("middle", "sleep", "10, wakeUp, 12, rise, 3, stretch, 4, start, walk 5, stop, 4, sit, 20, fallAsleep"),
    "child runs": ("child", "stand", "5, start, walk 6, dashLongWalk, stopShort, 3, kneesRestUp, 3, start, walk 2, stop"),
    "grown-up jogs": ("middle", "stand", "5, start, walk 7, jogWalk, stopShort, 3, kneesRest, waist, 3, start, walk 5, stop"),
    "grown-up after a workout": ("middle", "stand", "5, start, walk 3, jogLongWalk, stopShort, 3, kneesRest, 3, start, walk 5, stop"),
    "older man rests": ("old", "stand", "5, start, walk 6, stopShort, 3, sit, 20, rise, 3, start, walk 6, stop"),
    "child is tired": ("child", "stand", "5, start, walk 2, stop, 3, yawn, 3, sit, 30, rise"),
    "child before bed": ("child", "seat", "8, nodOff, 15, fallAsleep, 30, wakeUp"),
    "child touched": ("child", "stand", "10, start, walk 8, stopShort, trick, start, walk 3, stop"),
    "older man touched": ("old", "stand", "10, start, walk 5, waveWalk, walk 8, stop"),
    "older man draws a breath": ("old", "stand", "10, start, walk 6, stopShort, 3, deepBreath, 3, start, walk 6, stop"),
    "older man leans on his cane": ("old", "stand", "10, start, walk 6, stopShort, 3, caneRest, 3, start, walk 6, stop"),
    "older man touched where he sits": ("old", "seat", "26, seatWave, 11, seatBlink, 6"),
    "grown-up uphill": ("middle", "stand", "5, start, walk 3, jogWalk, walk 4, stop"),
    "child downhill": ("child", "stand", "5, start, walk 3, dashWalk, walk 6, stop"),
}


@lru_cache(None)
def short(name: str) -> score.Film:
    """The film of a take in `WORDS`."""
    age, posture, words = WORDS[name]
    return score.film(age, name, score.phrases(words), posture)


def tenth(made: score.Film, mark: tuple[str, int, int]) -> int:
    """The tenth a mark stands for: the part's name, which of that name (from 0), and how many tenths after its first."""
    name, which, more = mark
    return [part.at for part in made.parts if part.name == name][which] + more


def cut(stage: film.Stage, name: str, first: tuple[str, int, int], last: tuple[str, int, int]) -> Take:
    """A take of `WORDS` from one mark to another."""
    made = short(name)
    return plain(stage, made, tenth(made, first), tenth(made, last))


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
        if isinstance(take, int):
            yield from [empty] * take
            continue
        for _ in range(EMPTY):
            yield empty
        for n in range(take.long):
            shown = min(n + 1, take.long - n, FADE + 1) / (FADE + 1)
            now = laid(caption, take, n)
            yield now if shown == 1 else Image.blend(empty, now, shown)


@dataclass
class Chapter:
    """Its takes with their captions; a number in a take's place: the caption stands alone for so many tenths."""
    name: str
    takes: list[tuple[str, Take | int]]


# ---------------------------------------------------------------------------------------------------------------------------
# What is in it

class Studio:
    """Stages by what they show, each made once."""

    def __init__(self, export: Path | None, moving: str):
        self.export, self.moving = export, moving

    @lru_cache(4)
    def stage(self, age: str, slope: str = "steady", weather: str = "clear", night: bool = False, family: str = "systemSmall") -> film.Stage:
        """The small widget stands on the card twice as large as on a phone, the medium one as large."""
        return film.Stage(family, slope, weather, night, age, 2 if family == "systemSmall" else 1, self.export, self.moving)


def first(studio: Studio) -> Chapter:
    """The road goes with the steps, and stops with them."""
    words = "小人走，路就往后退\n小人停，路也停"
    return Chapter("1-road", [
        (words, plain(studio.stage("child"), short("child on the road"))),
        (words, cut(studio.stage("middle"), "grown-up on the road", ("stop", 0, -20), ("stand", 1, 10))),
    ])


#: Chapter 2, the heart of the film: one day, in scenes in which one sees why he does what he does. The caption; whose stage, in what light; the take, from
#: which mark to which. What stands before an act and after it is no longer than it takes to see that he comes along, and that he goes on: some two seconds.
DAY = "小人过的，就是你的一天"
SCENES = (
    ("你睡醒了：\n小人才醒，伸个懒腰出发", ("middle", "steady", "clear", False), "grown-up in the morning", ("sleep", 0, 0), ("walk", 0, 1)),
    ("小孩精力好：\n跑几步，停下喘口气，再走", ("child", "steady", "clear", False), "child runs", ("dashLongWalk", 0, 8), ("start", 1, 15)),
    ("大人精力好：\n小跑一段，扶腰歇一下，再走", ("middle", "steady", "clear", False), "grown-up jogs", ("jogWalk", 0, -4), ("walk", 1, 1)),
    ("老人走累了：\n扶着拐杖坐下，歇好了再走", ("old", "steady", "cloudy", False), "older man rests", ("stopShort", 0, 6), ("start", 1, 19)),
    ("运动完：\n弯腰扶着膝盖喘口气", ("middle", "steady", "clear", False), "grown-up after a workout", ("jogLongWalk", 0, 12), ("walk", 1, 1)),
    ("精力低了：\n打个哈欠，坐下歇久一点", ("child", "steady", "rain", False), "child is tired", ("stop", 0, 0), ("seat", 0, 13)),
    ("快到睡觉时间：\n坐着打瞌睡", ("child", "steady", "clear", True), "child before bed", ("seat", 0, 0), ("sleep", 0, 24)),
)


def second(studio: Studio) -> Chapter:
    """What he does and why, one scene after the other."""
    return Chapter("2-life", [(DAY, 15), *((caption, cut(studio.stage(*stage), name, first, last)) for caption, stage, name, first, last in SCENES)])


def third(studio: Studio) -> Chapter:
    """Up and down: the ground goes with the feet on a hill too, also where one runs."""
    words = "上坡下坡都一样：\n脚踩到哪，路跟到哪"
    return Chapter("3-hills", [(words, cut(studio.stage("middle", "care"), "grown-up uphill", ("jogWalk", 0, -7), ("walk", 1, 10))),
                               (words, cut(studio.stage("child", "go"), "child downhill", ("dashWalk", 0, -7), ("walk", 1, 10)))])


def fourth(studio: Studio) -> Chapter:
    """A finger on the child, who stops and jumps for joy, and on the older man, who waves as he walks on."""
    child = plain(studio.stage("child"), short("child touched"), 92, 187)
    old = plain(studio.stage("old", weather="cloudy"), short("older man touched"), 79, 163)
    return Chapter("4-touch", [("手指一碰，头上冒出三笔\n两秒左右，小孩停下来，高兴得跳起来", touched(child, "child", 12)),
                               ("碰一碰老人\n老人一边走，一边回头挥挥手", touched(old, "old", 12))])


def changes(stage: film.Stage, gather: int | None = None) -> tuple[list[passage.Moment], list[passage.Moment]]:
    """The two changes of the person: the child comes up from behind, and the child goes ahead and the older man follows, sits down for a while, and goes on."""
    edges = passage.room(film.STANDS[stage.family], stage.size[0] / stage.k)
    return (passage.before("old", 1) + passage.passes("old", "child", edges, passage.waits("old"), 3, gather),
            passage.before("child", 1) + passage.follows("child", "old", edges, passage.waits("child")) + passage.goes_on("old", "sit, 30, rise, 3, start, walk"))


def fifth(studio: Studio) -> Chapter:
    """The two changes of the person."""
    stage = studio.stage("child")
    up, down = changes(stage)
    return Chapter("5-change", [("昨晚睡得好：小孩从后面走上来\n老人留在后面", played_out(stage, up)), ("昨晚没睡好：小孩先走一步\n老人慢慢跟上来，坐下歇歇", played_out(stage, down))])


def sixth(studio: Studio) -> Chapter:
    """The medium widget: the child runs, gets his breath back, and goes on."""
    return Chapter("6-wide", [("宽的小组件\n看得见更远的海岸", cut(studio.stage("child", family="systemMedium"), "child runs", ("dashLongWalk", 0, 18), ("start", 1, 16)))])


def morning(studio: Studio) -> Chapter:
    """What came after the film, for the morning of 2 January 2027: the child's smile that stays after the jump; the older man, who draws a breath of sea air on a good day and
    gets his breath back over his cane on a low one; the grown-up, who straightens up with a hand at his waist; and the older man's wave from the seat. Each take is as short
    as it can be: a second of what comes before, the thing itself, and the first step after it."""
    child = plain(studio.stage("child"), short("child touched"), 98, 186)
    sunny, grey = studio.stage("old"), studio.stage("old", weather="cloudy")
    breath, low = (cut(stage, f"older man {does}", ("stopShort", 0, -4), ("start", 1, 17)) for stage, does in ((sunny, "draws a breath"), (grey, "leans on his cane")))
    grown = cut(studio.stage("middle"), "grown-up jogs", ("jogWalk", 0, 18), ("start", 1, 13))
    return Chapter("morning", [("跳完还笑着，再接着走", touched(child, "child", 6)), ("老人走着走着，\n停下来深吸一口气，再走", breath), ("没精神的日子，\n老人多歇一会儿，再走", low),
                               ("大人喘完气，\n直起身扶一下腰，再走", grown),
                               ("碰一碰坐着的老人\n老人回头挥挥手", touched(plain(sunny, short("older man touched where he sits")), "old", 6, seated=True))])


CHAPTERS = {1: first, 2: second, 3: third, 4: fourth, 5: fifth, 6: sixth}
#: Clips by themselves, to show one thing: they are not joined to the film.
CLIPS = {"morning": morning}


def join(files: list[Path], path: Path) -> None:
    """The whole film: the chapters' files one behind the other, copied and not drawn again, so that one chapter can be renewed alone."""
    names = "".join(f"file 'file:{file.resolve()}'\n" for file in files)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-protocol_whitelist", "file,pipe", "-i", "pipe:0", "-c", "copy",
                    "-movflags", "+faststart", str(path)], input=names.encode(), check=True)


# ---------------------------------------------------------------------------------------------------------------------------

def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("out", type=Path)
    parser.add_argument("--pools", type=Path)
    parser.add_argument("--only", type=int, choices=sorted(CHAPTERS))
    parser.add_argument("--clip", choices=sorted(CLIPS))
    parser.add_argument("--moving", choices=("soft", "even", "sharp"), default="soft")
    args = parser.parse_args(argv)
    args.out.mkdir(parents=True, exist_ok=True)
    studio = Studio(args.pools, args.moving)
    for made in [CLIPS[args.clip]] if args.clip else [CHAPTERS[number] for number in ([args.only] if args.only else sorted(CHAPTERS))]:
        chapter = made(studio)
        name = chapter.name + ("" if args.moving == "soft" else f"-{args.moving}")
        writer = film.Writer(args.out / f"{name}.mp4", CARD)
        for picture in played(chapter):
            writer.add(picture)
        writer.close()
        print(f"{writer.path}: {writer.count / film.FPS:.1f} s, {writer.path.stat().st_size / 1e6:.1f} MB")
    files = [args.out / f"{CHAPTERS[number](studio).name}.mp4" for number in sorted(CHAPTERS)]
    if args.moving == "soft" and not args.clip and all(file.exists() for file in files):
        join(files, args.out / "film.mp4")
        print(f"{args.out / 'film.mp4'}: {(args.out / 'film.mp4').stat().st_size / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
