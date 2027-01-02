#!/usr/bin/env python3
"""Looks for what the eye would trip over in a film of thirty pictures a second, picture by picture: a place that pops, a place that freezes in the middle of a move.

    V=<a python with OpenCV, numpy, Pillow>
    $V tools/widget-film/thirty/judge.py child "3, start, walk 1, stop, jump, 3"           # some words of the score
    $V tools/widget-film/thirty/judge.py child "..." --sheet OUT.png                        # and the worst places, each with what stands round it

For each step from one picture to the next two numbers are found on him alone, as he lies on the screen:

- `moves`: how much the two differ (levels of 255 over what either covers). In a move it changes slowly; a step that is much smaller than those round it is a held
  picture, one much larger a jump;
- `pops`: what is left of the difference once the first picture's shapes have gone to where they are in the second: a thing that appears, a colour that changes at once.

Each is measured against the steps round it. What is listed is not always wrong: a hand that comes out from behind him appears. It is where to look.
"""
from __future__ import annotations

import argparse
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
sys.path.append("/tmp/longroad-widget-bake-venv/lib/python3.13/site-packages")
import cv2  # noqa: E402
import score30 as score  # noqa: E402

from PIL import Image, ImageDraw  # noqa: E402

#: Pixels to a figure unit here, and the picture (his ground point in it).
PX, SIZE, AT = 0.4, (560, 620), (290, 590)
#: How many steps round one it is measured against, and from which share of theirs on a step is listed.
ROUND, HELD, JUMPS, POPS = 4, 0.42, 1.6, 2.2
#: Under so many levels nothing is seen.
STILL, FAINT = 2.0, 3.0


@lru_cache(64)
def laid(shot: score.Shot) -> np.ndarray:
    """A picture as it lies beside his place, premultiplied, 0 to 1."""
    art = np.asarray(Image.open(shot.drawing.file).convert("RGBA").convert("RGBa"), np.float32) / 255
    z = PX / shot.drawing.px
    m = np.float32([[z, 0, AT[0] + shot.offset * PX / score.WIDGET - z * shot.drawing.x + 0.5 * z - 0.5], [0, z, AT[1] - z * shot.drawing.y + 0.5 * z - 0.5]])
    art = cv2.GaussianBlur(art, (0, 0), 0.35 / z) if z < 1 else art
    return cv2.warpAffine(art, m, SIZE, flags=cv2.INTER_LINEAR)


def grey(p: np.ndarray) -> np.ndarray:
    return np.clip((p[..., :3].mean(2) + (1 - p[..., 3]) * 0.72) * 255, 0, 255).astype(np.uint8)


@lru_cache(4096)
def step(one: score.Shot, other: score.Shot) -> tuple[float, float]:
    """How much two pictures differ, and what is left of it when the shapes have moved."""
    if one == other:
        return 0.0, 0.0
    a, b = laid(one), laid(other)
    cover = (a[..., 3] > 0.05) | (b[..., 3] > 0.05)
    moves = float(np.abs(a - b)[cover].mean() * 255)
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    dis.setFinestScale(0)
    way = dis.calc(grey(b), grey(a), None)                                  # where each pixel of b was in a
    x, y = np.meshgrid(np.arange(SIZE[0], dtype=np.float32), np.arange(SIZE[1], dtype=np.float32))
    came = cv2.remap(a, x + way[..., 0], y + way[..., 1], cv2.INTER_LINEAR, borderValue=0)
    left = np.abs(cv2.GaussianBlur(came - b, (0, 0), 2.0)).max(2)           # a line that is a hair off is no pop; a patch is
    return moves, float(np.minimum(left, 0.35)[cover].mean() * 255)


def judged(made: score.Film) -> list[tuple[int, str, float, float]]:
    """Where to look: (the picture after the step, why, its number, what is usual round it)."""
    steps = np.array([step(a, b) for a, b in zip(made.shots, made.shots[1:])])
    found = []
    for n in range(len(steps)):
        near = [k for k in range(max(n - ROUND, 0), min(n + ROUND + 1, len(steps))) if k != n]
        moves, pops = steps[n]
        usual, usual_pops = np.median(steps[near, 0]), np.median(steps[near, 1])
        before, after = (steps[k, 0] if 0 <= k < len(steps) else 0 for k in (n - 1, n + 1))
        if moves < HELD * min(before, after) and min(before, after) > STILL * 2:
            found.append((n + 1, "held", moves, usual))
        if moves > JUMPS * max(usual, FAINT) and moves > 1.5 * max(before, after):
            found.append((n + 1, "jumps", moves, usual))
        if pops > POPS * max(usual_pops, 1.5):
            found.append((n + 1, "pops", pops, usual_pops))
    return found


def name_of(made: score.Film, n: int) -> str:
    return f"{made.shots[n - 1].name}>{made.shots[n].name}"


def sheet(made: score.Film, places: list[tuple[int, str, float, float]], out: Path, high: int = 420) -> None:
    """Each place with the two pictures before its step and the two after."""
    from stage30 import drawn  # noqa: F401  (the same files)
    wide = round(high * 0.72)
    page = Image.new("RGB", (4 * wide * 2 + 12, (high + 16) * -(-len(places) // 2)), (176, 196, 190))
    pen = ImageDraw.Draw(page)
    for i, (n, why, number, usual) in enumerate(places):
        x0, y0 = i % 2 * (4 * wide + 12), i // 2 * (high + 16)
        for j in range(4):
            k = n - 2 + j
            if 0 <= k < len(made):
                p = Image.fromarray((np.clip(laid(made.shots[k]), 0, 1) * 255).astype(np.uint8), "RGBa").convert("RGBA")
                z = high / SIZE[1]
                p = p.resize((round(SIZE[0] * z), high), Image.LANCZOS).crop((round((SIZE[0] * z - wide) / 2), 0, round((SIZE[0] * z + wide) / 2), high))
                page.paste(p, (x0 + j * wide, y0 + 14), p)
        pen.text((x0 + 3, y0 + 1), f"{n} {name_of(made, n)}: {why} {number:.1f}, round it {usual:.1f}", fill=(0, 0, 0))
    page.save(out)
    print(out, page.size)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("age")
    parser.add_argument("words")
    parser.add_argument("--posture", default="stand")
    parser.add_argument("--sheet", type=Path)
    parser.add_argument("--all", action="store_true", help="the two numbers of every step")
    args = parser.parse_args(argv)
    made = score.play(args.age, args.words, [w.strip() for w in args.words.split(",")], args.posture)[0]
    if args.all:
        for n in range(1, len(made)):
            moves, pops = step(made.shots[n - 1], made.shots[n])
            print(n, name_of(made, n), round(moves, 1), round(pops, 1))
    places = judged(made)
    for n, why, number, usual in places:
        print(f"{n:5d}  {name_of(made, n):28s} {why:6s} {number:6.1f}   round it {usual:5.1f}")
    print(len(made), "pictures,", len(places), "places to look at")
    if args.sheet and places:
        sheet(made, places[:24], args.sheet)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
