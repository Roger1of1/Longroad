#!/usr/bin/env python3
"""The film for Roger at thirty pictures a second, made of whole takes (the coordinator's order of 2 January 2027; docs/handoffs/widget-film.md).

    P=/tmp/longroad-widget-bake-venv/bin/python
    $P -I -B tools/widget-film/thirty/film30.py three OUT                # the film of all three ages, with its captions
    $P -I -B tools/widget-film/thirty/film30.py half OUT                 # the child's half minute; half-middle and half-old: the other two's
    $P -I -B tools/widget-film/thirty/film30.py sheet OUT WORDS ...      # pictures of some words, one beside the other (--help)

A scene is some words of the score (score30.py) on one stage, from one mark to another, with the caption over it, or one caption after the other while he goes on. The card, its
letters and its paper are the last film's (../chapters.py).
"""
from __future__ import annotations

import argparse
import subprocess
import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import chapters  # noqa: E402
import film  # noqa: E402
import score30 as score  # noqa: E402
import stage30  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

FPS = 30
FINE = score.FINE
#: Pictures between two scenes: a widget goes or comes, and the card stands empty. The film itself begins and ends on him in full light: its first picture is the one a chat shows.
FADE, EMPTY = 7, 10


@lru_cache(None)
def stage(age: str, slope: str = "steady", weather: str = "clear", night: bool = False, family: str = "systemSmall") -> stage30.Stage:
    return stage30.Stage(age, slope, weather, night, family, 2 if family == "systemSmall" else 1)


def words_of(text: str) -> list[str]:
    return [word.strip() for word in text.split(",") if word.strip()]


@lru_cache(None)
def played(age: str, text: str, posture: str = "stand") -> score.Film:
    return score.play(age, text, words_of(text), posture)[0]


def tenth(made: score.Film, mark: tuple[str, int, int]) -> int:
    """The picture a mark stands for: the part's name, which of that name (from 0), and how many tenths after its first."""
    name, which, more = mark
    return ([part.at for part in made.parts if part.name == name][which] + more) * FINE


@lru_cache(None)
def goes_over(one: str, other: str, step: int) -> Image.Image:
    """The card on the way from one caption to the next: the first fades, then the other comes, so that they never stand one on the other."""
    shown = 1 - 2 * step / (FADE + 1)
    return Image.blend(chapters.card(""), chapters.card(one if shown > 0 else other), abs(shown))


@dataclass
class Scene:
    """A stretch of a film on a stage. `later`: the captions that follow the first one, and at which tenths of the scene; `fingers`: at which a finger comes."""
    caption: str
    stage: stage30.Stage
    made: score.Film
    first: int
    last: int
    fingers: tuple[int, ...] = ()
    seated: bool = False
    later: tuple[tuple[int, str], ...] = ()

    def __len__(self) -> int:
        return self.last - self.first

    def card(self, n: int) -> Image.Image:
        """The card under its picture `n`."""
        now = self.caption
        for at, words in self.later:
            step = n - at * FINE + 1
            if 0 < step <= FADE:
                return goes_over(now, words, step)
            now = words if step > FADE else now
        return chapters.card(now)

    def picture(self, n: int) -> Image.Image:
        made = self.stage.moment(self.made, self.first + n)
        for at in self.fingers:
            since = n / FINE - at
            strokes = float(np.interp(since, np.arange(len(chapters.STROKES) + 1) - 0.0, [*chapters.STROKES, 0])) if 0 <= since <= len(chapters.STROKES) else 0
            if strokes > 0.02:
                self.stage.lay_strokes(made, self.made.age, strokes, self.seated)
            if 0 <= since < len(chapters.FINGER):
                shown, wide = (float(np.interp(since, np.arange(len(chapters.FINGER)), [f[k] for f in chapters.FINGER])) for k in (0, 1))
                self.stage.lay_finger(made, self.made.age, shown, wide, self.seated)
        return made


def scene(caption: str, on: stage30.Stage, age: str, text: str, posture: str = "stand", first=None, last=None, **more) -> Scene:
    made = played(age, text, posture)
    return Scene(caption, on, made, tenth(made, first) if first else 0, tenth(made, last) if last else len(made), **more)


def laid(card: Image.Image, now: Image.Image, on: stage30.Stage) -> Image.Image:
    made = card.copy()
    widget = film.rounded(now, on.k)
    wide = chapters.CARD[0] - 2 * chapters.MARGIN
    if widget.width != wide:
        widget = widget.convert("RGBa").resize((wide, round(widget.height * wide / widget.width)), Image.LANCZOS).convert("RGBA")
    made.alpha_composite(widget, (chapters.MARGIN, chapters.TOP + (wide - widget.height) // 2))
    return made


def pictures(scenes: list[Scene]):
    for which, one in enumerate(scenes):
        if which:
            yield from [one.card(0)] * EMPTY
        for n in range(len(one)):
            empty = one.card(n)
            comes, goes = n + 1 if which else FADE + 1, len(one) - n if which < len(scenes) - 1 else FADE + 1
            shown = min(comes, goes, FADE + 1) / (FADE + 1)
            now = laid(empty, one.picture(n), one.stage)
            yield now if shown == 1 else Image.blend(empty, now, shown)


class Writer:
    """An mp4 of pictures at thirty a second."""

    def __init__(self, path: Path, size: tuple[int, int] = chapters.CARD):
        self.path, self.count = path, 0
        self.pipe = subprocess.Popen(
            ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{size[0]}x{size[1]}", "-r", str(FPS), "-i", "-",
             "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p", "-color_primaries", "bt709", "-color_trc", "bt709",
             "-colorspace", "bt709", "-vf", "scale=out_color_matrix=bt709", "-threads", "2", "-movflags", "+faststart", str(path)],
            stdin=subprocess.PIPE)

    def add(self, picture: Image.Image) -> None:
        self.pipe.stdin.write(picture.convert("RGB").tobytes())
        self.count += 1

    def close(self) -> None:
        self.pipe.stdin.close()
        if self.pipe.wait():
            raise RuntimeError(f"ffmpeg failed on {self.path}")
        print(f"{self.path}: {self.count / FPS:.1f} s, {self.path.stat().st_size / 1e6:.1f} MB", flush=True)


# ---------------------------------------------------------------------------------------------------------------------------
# What is shown

#: How long after a finger his answer begins, tenths: the system brings the new timeline in 1.8 s at the earliest, and he ends the step he is in. So long is the usual wait: his hand is
#: seen, or his head turned, two and a half seconds after the finger. Where he stops first, it is the time to the stop.
ANSWERS = {"waveWalk": 23, "jump": 18, "dance": 18, "bow": 18}


def fingers_before(made: score.Film, *names: str) -> tuple[int, ...]:
    """The tenths at which a finger comes, so that the clips `names` are its answers; where he stops for one, his stop belongs to the answer."""
    at = []
    for n, part in enumerate(made.parts):
        if part.name in names:
            first = made.parts[n - 1] if n and made.parts[n - 1].name in ("stop", "stopShort") else part
            at.append(first.at - ANSWERS[part.name])
    return tuple(at)


#: Each one's half minute: all he can do, one thing after the other (with a setting-off and a run go some rounds of his walk, score30.PADS). `FINGERS`: what he answers a finger with.
HALVES = {
    "child": "3, start, walk 1, dash, stop, 1, sit, 20, rise, 1, start, walk 2, stop[:33], jump, start, walk 2, waveWalk, walk 1, stop, 6",
    "middle": "3, start, jog, walk 1, stop, 1, sit, 20, rise, stretch, 1, start, stop, dance, start, waveWalk, walk 1, stop, 6",
    "old": "3, start, stop, 1, sit, 20, rise, backStretch, 1, start, stop, bow, start, waveWalk, walk 1, stop, 6",
}
FINGERS = ("jump", "waveWalk", "dance", "bow")


def there_is(age: str, text: str) -> str:
    """The words whose clips are there. Where the answer he would stop for is not, he does not stop and set off again either."""
    have, words, made = score.library(age), words_of(text), []
    ready = [w.partition(" ")[0] in ("walk", "steps") or w[0].isdigit() or have.has(w.partition("[")[0]) for w in words]
    for n, word in enumerate(words):
        lost = word.startswith("stop") and n + 1 < len(words) and words[n + 1] in FINGERS and not ready[n + 1] or word == "start" and words[n - 1] in FINGERS and not ready[n - 1]
        if ready[n] and not lost:
            made.append(word)
    return ", ".join(made)


def half(age: str) -> list[Scene]:
    words = there_is(age, HALVES[age])
    made = played(age, words)
    return [Scene("", stage(age), made, 0, len(made), fingers_before(made, *FINGERS))]


#: The film of all three: what each does by itself, and then twice for a finger, each time under its own caption. The child stands at first, the others come walking.
THREE = (("child", "stand", "5, start, dash, stop, 1, sit, 12, rise, 1, start, walk 1, stop[:33], jump, start, walk 1, waveWalk, walk 1",
          ("小孩走着走着，跑几步\n停下来坐一会儿，再接着走", "手指一碰，两秒左右\n小孩停下来，高兴得跳起来", "走着的时候再碰一下\n小孩一边走，一边挥手")),
         ("middle", "walk", "walk 1, jog, stop, 1, sit, 12, rise, stretch, 1, start, stop, dance, start, waveWalk, walk 1",
          ("大人小跑一段，坐下歇歇\n站起来伸个懒腰，再走", "手指一碰\n大人停下来，跳几下舞", "再碰一下\n大人一边走，一边挥手")),
         ("old", "walk", "walk 2, stop, 1, sit, 12, rise, backStretch, 1, start, stop, bow, start, waveWalk, stop, 8",
          ("老人拄着拐杖慢慢走\n坐下歇歇，起来直直腰，再走", "手指一碰\n老人停下来，弯腰打个招呼", "再碰一下\n老人一边走，一边挥手")))
#: How long before a finger its caption comes, tenths: one reads it, and then the finger is there.
READ = 7


def three() -> list[Scene]:
    scenes = []
    for age, posture, words, captions in THREE:
        made = played(age, words, posture)
        fingers = fingers_before(made, *FINGERS)
        scenes.append(Scene(captions[0], stage(age), made, 0, len(made), fingers, later=tuple((at - READ, text) for at, text in zip(fingers, captions[1:]))))
    return scenes


FILMS = {"three": three, "half": lambda: half("child"), "half-middle": lambda: half("middle"), "half-old": lambda: half("old")}


def sheet(out: Path, age: str, text: str, posture: str, first: int, last: int, step: int, across: int, box: tuple[int, int, int, int], scale: float) -> None:
    """Pictures `first` to `last` of some words, cut to `box` (points from his place: left, up, right, down), with marks of the ground under them."""
    on, made = stage(age), played(age, text, posture)
    k, foot, cells = on.k, on.foot, []
    left, top, right, low = (round(v) for v in (foot[0] - box[0] * k, foot[1] - box[1] * k, foot[0] + box[2] * k, foot[1] + box[3] * k))
    for n in range(first, min(last, len(made)), step):
        whole = on.moment(made, n).convert("RGB")
        cell = Image.new("RGB", (right - left, low - top + 30), (255, 255, 255))
        cell.paste(whole.crop((left, top, right, low)), (0, 0))
        pen, place = ImageDraw.Draw(cell), made.places[n]
        for m in range(int(place + left * 3 / k) // 30, int(place + right * 3 / k) // 30 + 2):
            x = (m * 30 - place) * k / 3 - left
            pen.line((x, low - top, x, low - top + (12 if m % 4 == 0 else 6)), fill=(200, 40, 40), width=3)
        pen.text((4, low - top + 14), f"{n} {made.shots[n].name} {made.speeds[n]}", fill=(0, 0, 0))
        cells.append(cell.resize((round(cell.width * scale), round(cell.height * scale)), Image.LANCZOS))
    wide, high = cells[0].size
    page = Image.new("RGB", (across * (wide + 3), -(-len(cells) // across) * (high + 3)), (255, 255, 255))
    for n, cell in enumerate(cells):
        page.paste(cell, (n % across * (wide + 3), n // across * (high + 3)))
    page.save(out)
    print(out, page.size, len(made), "pictures in all;", " ".join(f"{p.name}@{p.at * FINE}" for p in made.parts))


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("what", choices=[*FILMS, "sheet"])
    parser.add_argument("out", type=Path)
    parser.add_argument("words", nargs="?")
    parser.add_argument("--age", default="child")
    parser.add_argument("--posture", default="stand")
    parser.add_argument("--first", type=int, default=0)
    parser.add_argument("--last", type=int, default=10 ** 6)
    parser.add_argument("--step", type=int, default=1)
    parser.add_argument("--across", type=int, default=12)
    parser.add_argument("--box", default="44,92,46,12")
    parser.add_argument("--scale", type=float, default=0.5)
    args = parser.parse_args(argv)
    if args.what == "sheet":
        sheet(args.out, args.age, args.words, args.posture, args.first, args.last, args.step, args.across, tuple(map(int, args.box.split(","))), args.scale)
        return 0
    writer = Writer(args.out)
    for picture in pictures(FILMS[args.what]()):
        writer.add(picture)
    writer.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
