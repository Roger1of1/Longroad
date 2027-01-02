#!/usr/bin/env python3
"""The ways of the child at thirty pictures a second, cut out of the raw takes (raws.py): the stop, the setting-off, sitting down, getting up.

    V=<a python with OpenCV, numpy, Pillow>
    $V tools/widget-film/thirty/raws.py child.stop child.start child.sit child.rise      # the takes off their blue ground, once (minutes)
    $V tools/widget-film/thirty/cut.py child.stop ...                                    # the clips, into CLIPS

Every picture of a clip is one of the take's. At an end that joins a loop or a rest, the pictures next to it are given the small way to what the neighbour shows, less
and less (`Joint`), so that no picture is a jump; the neighbour's own pictures are not in the clip. Lengths are multiples of three, because the film's clock goes in
tenths.

A clip is a folder `<age>.<word>` with `000.webp` and on, and `build.json`: `pxPerUnit`, `originPx` (his ground point, as it is, a fraction too), `canvas`, `from` and `to`
(walk, run, stand, seat, sleep), for a loop `first` (the loop's picture that would have stood where 000 stands) and `then` (the one that follows the last), `source` (the
take's picture of each) and what was done at the joints. The same as the clips of the lane that cuts the acts.
"""
from __future__ import annotations

import json
import os
import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import faces  # noqa: E402
import raws  # noqa: E402

CLIPS = Path("/tmp/claude-0/s/738872949850/scratchpad/lanes/takes30")
BAKE = raws.REPO / "tools/widget-bake"
#: The drawings a clip may join: the loops, and the one picture of each rest. 0.48 px to a figure unit.
LOOPS = {"child.walk": ("drawn-frames/walk", 30)}
RESTS = {"child.stand": ("drawn-frames/stand", "frame-00.png"), "child.seat": ("drawn-frames/seated", "frame-00.png")}
#: How far ahead of the place he stands at a rest's ground point lies (figure units): he sits down where he stands, his feet go forward, and the picture of the seat has its
#: ground point under another spot of him. Measured on the takes of sitting down, shoes, legs, head and hand alike.
ASIDE = {"child.seat": 95.9}
DRAWN = 0.48


def eased(x: float) -> float:
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


@lru_cache(None)
def _build(pack: str) -> dict:
    return json.loads((BAKE / pack / "build.json").read_text(encoding="utf-8"))


@lru_cache(64)
def loop_picture(name: str, take: str, k: int) -> np.ndarray:
    """A loop's picture laid on a take's pixels. Where the lane of the takes has mended a loop (the child's coat without its brown patch), it is that one."""
    pack, long = LOOPS[name]
    mended = CLIPS / name / f"frame-{k % long:02d}.png"
    return raws.take(take).laid(Image.open(mended if mended.is_file() else BAKE / pack / mended.name), _build(pack)["originPx"], DRAWN)


@lru_cache(None)
def rest_picture(name: str, take: str) -> np.ndarray:
    pack, file = RESTS[name]
    x, y = _build(pack)["originPx"]
    return raws.take(take).laid(Image.open(BAKE / pack / file), (x - ASIDE.get(name, 0) * DRAWN, y), DRAWN)


@dataclass
class Joint:
    """An end of a clip: what it joins, over how many pictures it is led there, and for a loop which of its pictures `at` stands beside the end one."""
    to: str
    over: int
    at: int | None = None


@dataclass
class Seam:
    """A round of steps left out of a take: from the moment `at` on it goes on `skip` pictures later, where his legs are again as they were. The pictures on both
    sides, `over` of them, are led to each other, half the way each at the seam itself."""
    at: float
    skip: int
    over: int


@dataclass
class Cut:
    """A clip: the take, which of its pictures (a fraction is moved by its flow), and its two joints."""
    take: str
    times: list[float]
    begins: Joint
    ends: Joint
    seam: Seam | None = None
    coat: bool = False                                                       # a brown patch on his coat comes and goes in this take, and is taken out


def evened(pictures: list[np.ndarray], cut: Cut) -> list[np.ndarray]:
    """The pictures without the brown patch on his coat (the lane of the takes knows how: takes/colour.py), so that it is as the walk's. Towards a rest, whose own washes
    stay as they are, less and less."""
    folder = next(f for f in (HERE.parent / "takes", Path(os.environ.get("LONGROAD_TAKES", "/home/user/lanes/widget-film-acts/tools/widget-film/takes"))) if f.is_dir())
    sys.path.append(str(folder))
    import colour
    import stage
    age, origin = cut.take.partition(".")[0], raws.take(cut.take).origin
    right, down = round(stage.ORIGIN[0] - origin[0]), round(stage.ORIGIN[1] - origin[1])

    def theirs(picture: np.ndarray) -> np.ndarray:
        sheet = np.zeros((stage.H, stage.W, 4), np.float32)
        y0, y1 = max(down, 0), min(stage.H, raws.SIZE[1] + down)
        sheet[y0:y1, right:right + raws.SIZE[0]] = picture[y0 - down:y1 - down]
        return sheet

    def beside(joint: Joint, end: bool) -> list[np.ndarray]:
        if joint.at is None:
            return [rest_picture(f"{age}.{joint.to}", cut.take)] * 3
        return [loop_picture(f"{age}.{joint.to}", cut.take, joint.at + k) for k in ((1, 2, 3) if end else (-3, -2, -1))]

    row = [theirs(p) for p in (*beside(cut.begins, False), *pictures, *beside(cut.ends, True))]
    clean, n = colour.even_coat(row, age)[3:-3], len(pictures)
    given = []
    for k, (picture, other) in enumerate(zip(pictures, clean)):
        away = min([(k + 1) / 12] * (cut.begins.at is None) + [(n - k) / 12] * (cut.ends.at is None) + [1.0])
        y0, y1 = max(down, 0), min(stage.H, raws.SIZE[1] + down)
        made_ = picture.copy()
        part = other[y0:y1, right:right + raws.SIZE[0]]
        made_[y0 - down:y1 - down] += eased(away) * (part - row[k + 3][y0:y1, right:right + raws.SIZE[0]])
        given.append(np.clip(made_, 0, 1))
    return given


def made(cut: Cut) -> list[np.ndarray]:
    """The clip's pictures, premultiplied, in the take's pixels."""
    take = Mended(cut.take)
    pictures = [take.at(t) for t in cut.times]
    last = len(pictures) - 1
    if cut.seam:
        seam, after = cut.seam, next(k for k, t in enumerate(cut.times) if t > cut.seam.at)
        for j in range(seam.over):
            much = 0.5 * (1 - eased((j + 0.5) / seam.over))
            for k, aside in ((after - 1 - j, seam.skip), (after + j, -seam.skip)):
                other = take.at(cut.times[k] + aside)
                pictures[k] = raws.tint(raws.towards(pictures[k], other, much), other, much)
    if cut.coat:
        pictures = evened(pictures, cut)
    for joint, end in ((cut.begins, False), (cut.ends, True)):
        age = cut.take.partition(".")[0]
        name = f"{age}.{joint.to}"
        if joint.at is not None:                                            # a loop goes on beside the clip: each picture goes to the loop's of the same moment
            for j in range(joint.over):
                k = last - j if end else j
                much = 1 - eased((j + 1) / (joint.over + 1))
                other = loop_picture(name, cut.take, joint.at - j if end else joint.at + j)
                pictures[k] = raws.tint(raws.towards(pictures[k], other, much), other, much)
        else:                                                               # a rest stands still: the way from the take's end to it is given to all of them
            rest = rest_picture(name, cut.take)
            edge = take.at(cut.times[last if end else 0])
            way = raws.flow(edge, rest, 4.0, 31)
            like = raws.moved(edge, way)
            for j in range(joint.over):
                k = last - j if end else j
                much = 1 - eased((j + 1) / (joint.over + 1))
                pictures[k] = raws.moved(pictures[k], way, much)
                apart = raws.moved(like, np.zeros_like(way))                 # the same picture, sharp
                pictures[k] = wash(pictures[k], apart, rest, much)
    return pictures


def wash(picture: np.ndarray, like: np.ndarray, rest: np.ndarray, much: float) -> np.ndarray:
    """The washes of the rest, `much` of them: what `like` (the take's end in the rest's shape) lacks of them, on a picture close to it."""
    lacks = raws.tint(like, rest, 1.0) - like
    made_ = picture.copy()
    both = (np.minimum(picture[..., 3], like[..., 3]) > 0.95)[..., None]
    made_[..., :3] = np.clip(picture[..., :3] + much * lacks[..., :3] * both, 0, picture[..., 3:])
    return made_


# ---------------------------------------------------------------------------------------------------------------------------
# What is mended in the takes' pictures themselves

class Mended(raws.Take):
    """A take whose pictures are mended before anything else is done with them."""

    @lru_cache(40)
    def frame(self, k: int) -> np.ndarray:
        picture = super().frame.__wrapped__(self, k)
        return MENDS[self.name](self, k, picture) if self.name in MENDS else picture

    def plain(self, k: int) -> np.ndarray:
        return raws.take(self.name).frame(k)


def stop_mends(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """His smile stays till he blinks and goes behind his lids; the lids have their lashes."""
    if 31 <= k <= 55:
        smile, about = _line(take.name, 30, (452, 398, 486, 420))
        much = {52: 0.85, 53: 0.55, 54: 0.25, 55: 0.0}.get(k, 1.0)
        picture = faces.laid_line(picture, smile, _lies(take.name, 30, k), much, about)
    if k in (53, 54):
        lashes, about = _line(take.name, 52, (414, 336, 446, 354))
        picture = faces.laid_line(picture, lashes, _lies(take.name, 52, k), 1.0, about)
    return picture


def start_mends(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """His smile grows as he sets off, and his far sleeve has the colour of his coat."""
    if 22 <= k <= 37:
        smile, about = _line(take.name, 44, START_MOUTH)
        picture = faces.laid_line(picture, smile, _lies(take.name, 44, k), eased((k - 21) / 15), about)
    return faces.far_sleeve(picture)


START_MOUTH = (440, 398, 473, 417)
MENDS = {"child.stop": stop_mends, "child.start": start_mends}


@lru_cache(None)
def _line(name: str, k: int, box: tuple[int, int, int, int]) -> tuple[np.ndarray, tuple[float, float]]:
    ink = faces.line_of(raws.take(name).frame(k), box)
    ys, xs = np.nonzero(ink > 0.5)
    return ink, ((xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2)


@lru_cache(None)
def _lies(name: str, k: int, other: int) -> np.ndarray:
    """How the head of picture `k` lies in another one, found from picture to picture."""
    if other == k:
        return np.eye(2, 3, dtype=np.float32)
    near = other - 1 if other > k else other + 1
    return faces.head_lies(raws.take(name).frame(k), raws.take(name).frame(other), first=_lies(name, k, near))


# ---------------------------------------------------------------------------------------------------------------------------
# The clips

def every(first: int, last: int) -> list[float]:
    return [float(k) for k in range(first, last + 1)]


def slowing(first: float, last: float, count: int, to: float, seam: Seam | None = None, steady: int = 0) -> list[float]:
    """`count` moments from `first` to `last`, a picture of the take each at first and `to` of one at the end: the walk loop goes that much slower than the take. The first
    `steady` steps are whole. With a seam the round that is left out does not count."""
    whole = last - first - (seam.skip if seam else 0)
    steps = count - 1
    bend = np.array([1 + (to - 1) * eased((k - steady) / max(steps - steady, 1)) for k in range(steps)])
    bend[steady:] += (whole - bend.sum()) / (steps - steady)
    at = first + np.concatenate([[0], np.cumsum(bend)])
    return [round(float(t + (seam.skip if seam and t > seam.at else 0)), 3) for t in at]


def settling(first: float, whole_to: float, last: float, count: int) -> list[float]:
    """A picture of the take each from `first` to `whole_to`, then slower and slower until it would stand in `last` with the picture after the clip: what still moves there, the end
    of his scarf, comes to rest and is not stopped."""
    begun = [float(t) for t in np.arange(first, whole_to + 0.5)]
    left = count - len(begun) + 1
    away = last - whole_to
    # over x from 0 to 1 the way x + (1 - x) x (a + b x), with the step of the take at 0 and none at 1
    slope = left / away
    at = [whole_to + away * _comes_to_rest(k / left, slope) for k in range(1, left)]
    return [round(t, 3) for t in begun + at]


def _comes_to_rest(x: float, slope: float) -> float:
    """From 0 to 1 over x from 0 to 1, beginning with `slope` and ending with none (Hermite)."""
    return (x ** 3 - 2 * x ** 2 + x) * slope + (-2 * x ** 3 + 3 * x ** 2)


ROUND = Seam(47.5, 29, 7)
CUTS = {
    # From the walk's picture 23 on he goes the take's own last two steps: the near heel is down, the far foot comes past, the near one closes up to it.
    "child.stop": Cut("child.stop", every(28, 63), Joint("walk", 10, 24), Joint("stand", 12), coat=True),
    # He lifts his near heel at once, goes three steps of the take's own, and is in the loop's. One round of the take is left out; its scarf needs the time to rise.
    "child.start": Cut("child.start", slowing(3, 86.5, 57, 0.9, ROUND, 20), Joint("stand", 6), Joint("walk", 8, 5), ROUND, coat=True),
    # He bends his knees, leans forward, reaches behind him and lets himself down; his legs go forward, his hand to his knee. In the take's picture 88 he is the picture of the seat.
    "child.sit": Cut("child.sit", settling(1, 76, 88, 93), Joint("stand", 6), Joint("seat", 8)),
}


def save(word: str, cut: Cut, pictures: list[np.ndarray], folder: Path = CLIPS) -> dict:
    to = folder / word
    to.mkdir(parents=True, exist_ok=True)
    if len(pictures) % 3:
        raise ValueError(f"{word}: {len(pictures)} pictures are no whole tenths")
    cover = np.max([p[..., 3] for p in pictures], axis=0) > 0.02
    ys, xs = np.nonzero(cover)
    x0, y0, x1, y1 = max(xs.min() - 4, 0), max(ys.min() - 4, 0), min(xs.max() + 5, raws.SIZE[0]), min(ys.max() + 5, raws.SIZE[1])
    for old in to.glob("*.webp"):
        if int(old.stem) >= len(pictures):
            old.unlink()
    for k, picture in enumerate(pictures):
        Image.fromarray(raws.straight(picture)[y0:y1, x0:x1], "RGBA").save(to / f"{k:03d}.webp", quality=95, alpha_quality=100, method=4)
    take = raws.take(cut.take)
    note = {"clip": word, "frames": len(pictures), "fps": 30, "pxPerUnit": take.px, "canvas": [int(x1 - x0), int(y1 - y0)],
            "originPx": [round(take.origin[0] - x0, 2), round(take.origin[1] - y0, 2)],
            "from": cut.begins.to, "to": cut.ends.to, "first": cut.begins.at, "then": None if cut.ends.at is None else cut.ends.at + 1,
            "source": {"take": raws.TAKES[cut.take][1], "pictures": [round(t, 2) for t in cut.times]},
            "joints": {"begins": cut.begins.over, "ends": cut.ends.over}}
    (to / "build.json").write_text(json.dumps(note, indent=1), encoding="utf-8")
    return note


def main(words: list[str]) -> int:
    for word in words or list(CUTS):
        pictures = made(CUTS[word])
        note = save(word, CUTS[word], pictures)
        print(word, note["frames"], "pictures", note["canvas"], "ground point", note["originPx"], flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
