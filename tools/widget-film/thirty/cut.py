#!/usr/bin/env python3
"""The ways of all three at thirty pictures a second, cut out of the raw takes (raws.py): the stop, the setting-off, sitting down, getting up.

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
from dataclasses import dataclass, replace
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cane  # noqa: E402
import faces  # noqa: E402
import grip  # noqa: E402
import raws  # noqa: E402
import scarf  # noqa: E402

CLIPS = Path("/tmp/claude-0/s/738872949850/scratchpad/lanes/takes30")
#: The drawings a clip may join: the loops, and the one picture of each rest. 0.48 px to a figure unit.
BAKE, LOOPS, DRAWN = raws.BAKE, raws.LOOPS, raws.DRAWN
RESTS = {"child.stand": ("drawn-frames/stand", "frame-00.png"), "child.seat": ("drawn-frames/seated", "frame-00.png"),
         "middle.stand": ("drawn-ages/rest-middle-stand", "rest.png"), "middle.seat": ("drawn-ages/rest-middle-seat", "rest.png"),
         "old.stand": ("drawn-ages/rest-old-stand", "rest.png"), "old.seat": ("drawn-ages/rest-old-seat", "rest.png")}
#: How far ahead of the place he stands at a rest's ground point lies (figure units): he sits down where he stands, his feet go forward, and the picture of the seat has its
#: ground point under another spot of him. Measured on the takes of sitting down, shoes, legs, head and hand alike.
ASIDE = {"child.seat": 95.9}
#: A picture of the older man's walk in which his cane stands free of his leg and his shoe.
FREE = {"old.walk": 17}


def eased(x: float) -> float:
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def eased_all(x: np.ndarray) -> np.ndarray:
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


@lru_cache(None)
def _build(pack: str) -> dict:
    return json.loads((BAKE / pack / "build.json").read_text(encoding="utf-8"))


@lru_cache(64)
def loop_picture(name: str, take: str, k: int) -> np.ndarray:
    """A loop's picture laid on a take's pixels. Where a picture of a loop has been mended (the child's coat without its brown patch, by the lane of the takes; the older
    man's cane, in the folder beside his walk), it is that one."""
    pack, long = LOOPS[name]
    file = f"frame-{k % long:02d}.png"
    at = next(f for f in (CLIPS / name / file, BAKE / f"{pack}-mended" / file, BAKE / pack / file) if f.is_file())
    return raws.take(take).laid(Image.open(at), _build(pack)["originPx"], DRAWN)


@lru_cache(None)
def rest_picture(name: str, take: str) -> np.ndarray:
    mended = CLIPS / name
    if (mended / "000.webp").is_file():                                     # the lane of the takes has given it the walk's colours, and the child a smile
        note = json.loads((mended / "build.json").read_text(encoding="utf-8"))
        px = note["pxPerUnit"]
        return raws.take(take).laid(Image.open(mended / "000.webp"), (note["originPx"][0] - ASIDE.get(name, 0) * px, note["originPx"][1]), px)
    pack, file = RESTS[name]
    x, y = _build(pack)["originPx"]
    return raws.take(take).laid(Image.open(BAKE / pack / file), (x - ASIDE.get(name, 0) * DRAWN, y), DRAWN)


@dataclass
class Joint:
    """An end of a clip: what it joins, over how many pictures it is led there, and for a loop which of its pictures `at` stands beside the end one. At a rest the way from the take's
    end to it is given to all of them, less and less; `each`: the take's end is a good way off the rest, so for each picture the way is found anew. `stands`: he is on the spot already
    where the loop goes on, and only what is over his legs, and his cane, is led to it. `soft`: the way is the same for all of a part this large (px of the take): right where the two
    agree but for a small lean, and safe where a plain trouser leg gives the eye nothing to hold on to."""
    to: str
    over: int
    at: int | None = None
    each: bool = False
    stands: bool = False
    soft: float = 0.0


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
    cane: int | None = None                                                  # the shaft of his cane is led apart from him (cane.py), as it is in this picture of the take
    far: tuple["Far", ...] = ()                                              # the far leg of the first pictures, where the take's own is somewhere else than the loop's
    scarf: int | None = None                                                 # from this picture on the two ends of his scarf are led apart from him, to where the loop has them (scarf.py)


@dataclass
class Far:
    """The older man's far leg in a picture in which his near one stands: `front`, how much of the way its front edge is from the take's own to that of the loop's picture `like`; and
    what is seen of it behind the near leg, which is that picture's, moved by `off` (figure units, right and down)."""
    like: int
    front: float
    off: tuple[float, float]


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
    take = Mended(cut.take) if cut.cane is None else Caned(cut.take)
    bared = (lambda picture: picture) if cut.cane is None and cut.scarf is None else (lambda picture: scarf.bare(picture, take)) if cut.cane is None else take.bared
    pictures = [take.at(t) for t in cut.times]
    last = len(pictures) - 1
    if cut.seam:
        seam, after = cut.seam, next(k for k, t in enumerate(cut.times) if t > cut.seam.at)
        for j in range(seam.over):
            much = 0.5 * (1 - eased((j + 0.5) / seam.over))
            for k, aside in ((after - 1 - j, seam.skip), (after + j, -seam.skip)):
                other = take.at(cut.times[k] + aside)
                pictures[k] = raws.tint(raws.towards(pictures[k], other, much), other, much)
    for k, far in enumerate(cut.far):
        pictures[k] = with_far(pictures[k], far, loop_picture(f"{take.age}.{cut.begins.to}", cut.take, far.like), take)
    if cut.coat:
        pictures = evened(pictures, cut)
    if cut.scarf is not None:
        hung = Hung(cut, take, pictures)
        pictures[cut.scarf:] = [scarf.bare(picture, take) for picture in pictures[cut.scarf:]]
    for joint, end in ((cut.begins, False), (cut.ends, True)):
        age = cut.take.partition(".")[0]
        name = f"{age}.{joint.to}"
        if joint.at is not None or joint.each:                              # a loop goes on beside the clip: each picture goes to the loop's of the same moment
            for j in range(joint.over):
                k = last - j if end else j
                much = 1 - eased((j + 1) / (joint.over + 1))
                other = bared(rest_picture(name, cut.take) if joint.at is None else loop_picture(name, cut.take, joint.at - j if end else joint.at + j))
                way = raws.came(other, pictures[k])
                if joint.stands:
                    way = way * not_the_legs(take)[..., None]
                if joint.soft:
                    way = raws.even(way, other, joint.soft)
                pictures[k] = raws.tint(raws.towards(pictures[k], other, much, way), other, much)
        else:                                                               # a rest stands still: the way from the take's end to it is given to all of them
            rest = bared(rest_picture(name, cut.take))
            edge = take.at(cut.times[last if end else 0])
            way = raws.spread(raws.flow(edge, rest, 4.0, 31), edge)
            like = raws.moved(edge, way)
            for j in range(joint.over):
                k = last - j if end else j
                much = 1 - eased((j + 1) / (joint.over + 1))
                pictures[k] = raws.moved(pictures[k], way, much)
                apart = raws.moved(like, np.zeros_like(way))                 # the same picture, sharp
                pictures[k] = wash(pictures[k], apart, rest, much)
    if cut.scarf is not None:
        pictures[cut.scarf:] = [hung.laid(picture, k) for k, picture in enumerate(pictures[cut.scarf:], cut.scarf)]
    return pictures if cut.cane is None else with_cane(cut, take, pictures)


class Hung:
    """The ends of the grown-up's scarf from a clip's picture `cut.scarf` to its last: first as the take has them, then more and more as the loop does where it goes on."""

    def __init__(self, cut: Cut, take: raws.Take, pictures: list[np.ndarray]):
        self.cut, self.take, self.own = cut, take, pictures
        name = f"{take.age}.{cut.ends.to}"
        self.key = (name, cut.take, 9)                                      # where the tips are in that picture is what scarf.TIPS says
        there, _ = scarf.found(loop_picture(name, cut.take, cut.ends.at), self.key, take)
        last, at, seen = len(pictures) - 1, None, {}
        for k in range(last, cut.scarf - 1, -1):                             # from the end on, because there they lie nearest to the loop's
            at, _ = scarf.found(pictures[k], self.key, take, at)
            seen[k] = at
        self.poses = {}
        for k in seen:
            near = [(seen[j], 3 - abs(j - k)) for j in range(k - 2, k + 3) if j in seen]
            even, weight = near[0]
            for other, more in near[1:]:
                weight += more
                even = even.towards(other, more / weight)
            self.poses[k] = even.towards(there, eased((k - cut.scarf + 1) / (last - cut.scarf + 1)))

    def laid(self, picture: np.ndarray, k: int) -> np.ndarray:
        made_ = scarf.laid(picture, self.poses[k], self.key, self.take)
        return raws.tint(made_, self.own[k], 1 - eased((k - self.cut.scarf + 1) / 6), most=0.25)


#: The near leg of the older man where it stands upright with the far one beside it: the line of its front and its back (figure units), by height over the ground.
NEAR = ((560, 101, -91), (470, 78, -91), (430, 69, -88), (390, 62, -88), (350, 54, -88), (310, 47, -88), (270, 38, -88), (230, 29, -88), (190, 25, -85), (150, 17, -86), (130, 14, -85), (110, 10, -83), (98, 6, -80))


def with_far(picture: np.ndarray, far: Far, loop: np.ndarray, take: raws.Take) -> np.ndarray:
    """The picture with its far leg led to the loop's. In front of the near leg there is a strip of it only, as wide as its front edge is ahead; it is drawn out or pushed in, row by
    row. Behind the near leg lies what the loop shows there, and it goes on under the near leg."""
    (ox, oy), px, high = take.origin, take.px, picture.shape[0]
    up = np.array([row[0] for row in NEAR], float)[::-1]
    front, back = (np.array([row[c] for row in NEAR], float)[::-1] for c in (1, 2))
    made_ = picture.copy()
    first, last = int(oy - 555 * px), int(oy - 100 * px)

    def edge(one: np.ndarray, y: int, near: float) -> float:
        gone = np.nonzero(one[y, int(near):, 3] < 0.5)[0]
        return int(near) + (float(gone[0]) if len(gone) else 0.0)

    rows = range(first, last)
    line = np.array([ox + np.interp((oy - y) / px, up, front) * px for y in rows])
    own = np.array([max(edge(picture, y, n), n + 2) for y, n in zip(rows, line)])
    theirs = np.array([max(edge(loop, y, n), n + 2) for y, n in zip(rows, line)])
    want = own + far.front * (theirs - own) * np.clip([(555 - (oy - y) / px) / 60 for y in rows], 0, 1)
    bell = np.exp(-(np.arange(-12, 13) / 5.0) ** 2)
    want, own = (np.convolve(np.pad(v, 12, "edge"), bell / bell.sum(), "valid") for v in (want, own))
    x = np.arange(picture.shape[1], dtype=np.float32)
    for y, n, mine, there in zip(rows, line, own, want):
        # from the line of the near leg to the edge the strip is stretched, its dark outline goes with the edge, and the air behind it is the air there was
        rim = 4.0
        at = np.interp(x, [0, n, max(there - rim, n + 0.5), there + 6, there + 30, len(x)], [0, n, max(mine - rim, n + 0.25), mine + 6, max(mine + 6.5, there + 30), len(x)])
        made_[y] = raws.cv2.remap(picture[y:y + 1], np.float32(at)[None], np.zeros((1, len(x)), np.float32), raws.cv2.INTER_LINEAR)[0]
    behind = np.zeros_like(picture)
    for y in range(int(oy - 260 * px), int(oy - 30 * px)):
        back_ = int(ox + LOOP_BACK((oy - y) / px) * px) - 3
        row = loop[y].copy()
        row[back_ + 1:] = 0
        firm = np.nonzero(row[back_ - 6:back_ + 1, 3] > 0.95)[0]
        if len(firm):
            at = back_ - 6 + int(firm[-1])
            row[at:at + 24] = row[max(at - 2, 0)]
        behind[y] = row
    n, parts, stats, _ = raws.cv2.connectedComponentsWithStats((behind[..., 3] > 0.3).astype(np.uint8), connectivity=8)
    if n > 1:
        largest = 1 + int(np.argmax(stats[1:, raws.cv2.CC_STAT_AREA]))
        behind *= raws.cv2.dilate((parts == largest).astype(np.float32), np.ones((3, 3), np.uint8))[..., None]
    behind = raws.shifted(behind, far.off[0] * px, far.off[1] * px)
    return np.clip(made_ + behind * (1 - made_[..., 3:]), 0, 1)


def LOOP_BACK(over: float) -> float:
    """The back edge of the near leg in the loop's pictures 43 to 45 (figure units), by height."""
    return float(np.interp(over, (0, 60, 64, 96, 100, 250), (-93, -93, -76, -76, -93, -95)))


@lru_cache(4)
def not_the_legs(take: raws.Take) -> np.ndarray:
    """1 over the older man's legs and where his cane is, 0 on his legs."""
    x, y = raws.grid(take.size[1], take.size[0])
    up, right = (take.origin[1] - y) / take.px, (x - take.origin[0]) / take.px
    return np.maximum(np.clip((up - 540) / 60, 0, 1), np.clip((right - 140) / 30, 0, 1))


def with_cane(cut: Cut, take: "Caned", pictures: list[np.ndarray]) -> list[np.ndarray]:
    """The shaft laid on each picture again: where it is in the take, and at the joints led to where the neighbour has it, and to how it looks there."""
    own = cane.Look.of(take.plain(cut.cane), cane.of_take(take.name, cut.cane), take)
    given, last = [], len(pictures) - 1
    for k, picture in enumerate(pictures):
        shaft, look, met = take.shaft(cut.times[k]), own, None
        for joint, j, way in ((cut.begins, k, 1), (cut.ends, last - k, -1)):
            if j < joint.over:
                name, much = f"{take.age}.{joint.to}", 1 - eased((j + 1) / (joint.over + 1))
                beside = rest_picture(name, take.name) if joint.at is None else loop_picture(name, take.name, joint.at + way * j)
                free = beside if joint.at is None else loop_picture(name, take.name, FREE[name])
                shaft = shaft.towards(cane.found(beside, take), much)
                look = look.towards(cane.Look.of(free, cane.found(free, take), take), much)
                met = cane.bend(picture, shaft, take)
        given.append(cane.laid(picture, shaft if met is None else replace(shaft, top=met), look, take))
    return given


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


class Caned(Mended):
    """The older man without the shaft of his cane."""

    @lru_cache(40)
    def frame(self, k: int) -> np.ndarray:
        return cane.bare(super().frame.__wrapped__(self, k), cane.of_take(self.name, k), self)

    def bared(self, picture: np.ndarray) -> np.ndarray:
        return cane.bare(picture, cane.found(picture, self), self)

    def shaft(self, t: float) -> cane.Shaft:
        k = int(np.floor(t))
        return cane.of_take(self.name, k).towards(cane.of_take(self.name, k + 1), t - k) if t > k else cane.of_take(self.name, k)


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


def no_blue(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """What the blue ground threw on the legs and shoes of the grown figures is taken out: nothing there is bluer than it is green."""
    made_, low = picture.copy(), int(take.origin[1] - LEGS.get(take.name, LEGS.get(take.age)) * take.px)
    made_[low:, :, 2] = np.minimum(made_[low:, :, 2], made_[low:, :, 1])
    return made_


def within(take: raws.Take, corners, soft: float = 1.0) -> np.ndarray:
    """1 inside a polygon on the take's pixels (figure units: right, up), 0 outside it."""
    at = np.array([[take.origin[0] + r * take.px, take.origin[1] - u * take.px] for r, u in corners])
    sheet = np.zeros((take.size[1], take.size[0]), np.uint8)
    raws.cv2.fillPoly(sheet, [np.round(at * 16).astype(np.int32)], 255, raws.cv2.LINE_AA, 4)
    return raws.cv2.GaussianBlur(sheet.astype(np.float32) / 255, (0, 0), soft)[..., None]


#: The grown-up stops: in two of the take's pictures his far foot comes past the near one and is a blur; by picture: the front of his near leg (figure units: right, up), and how far and
#: how much his far leg of picture 43, where it is whole, lies aside there: shin and shoe each (units right, units up, degrees, seen from the ankle).
NEAR_FRONT = {41: ((47, 262), (36, 150), (18, 82), (30, 70), (64, 50), (98, 34)), 42: ((41, 262), (20, 167), (7, 84), (16, 70), (52, 48), (80, 32))}
FAR_LEG = {41: ((-94, 20, 22.0), (-94, 20, 24.0)), 42: ((-46, 4, 11.5), (-46, 4, 9.0))}
ANKLE = (84, 96)


def far_leg(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """The grown-up stops: the far leg of two blurred pictures is that of the picture after them, whole, turned and moved to where it is there, behind the near one."""
    picture = no_blue(take, k, picture)
    if k not in FAR_LEG:
        return picture
    clean, made_ = no_blue(take, 43, raws.take(take.name).frame(43)), np.zeros_like(picture)
    shin, shoe = ((34, 300), (150, 300), (150, 100), (120, 92), (40, 92), (20, 110)), ((20, 99), (150, 99), (212, 75), (212, 28), (92, 28), (66, 37), (42, 47), (20, 60))
    at = take.origin[0] + ANKLE[0] * take.px, take.origin[1] - ANKLE[1] * take.px
    for corners, (right, up, turn) in zip((shoe, shin), reversed(FAR_LEG[k])):
        m = raws.cv2.getRotationMatrix2D(at, -turn, 1.0)
        m[:, 2] += right * take.px, -up * take.px
        part = np.clip(raws.cv2.warpAffine(clean * within(take, corners, 0.6), np.float32(m), take.size, flags=raws.cv2.INTER_CUBIC, borderValue=0), 0, 1)
        part[..., :3] = np.minimum(part[..., :3], part[..., 3:])
        made_ = part + made_ * (1 - part[..., 3:])
    front = NEAR_FRONT[k]
    near = picture * within(take, ((-200, 262), *front, (150, 20), (150, -30), (-200, -30)), 0.6)
    legs = near + made_ * (1 - near[..., 3:])
    return np.where(raws.grid(*picture.shape[:2])[1][..., None] < take.origin[1] - 262 * take.px, picture, legs).astype(np.float32)


def no_flap(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """The grown-up sets off: as the back of his coat falls to, one picture keeps a pale shred of it beside the hem. The coat's back line goes straight on to its corner."""
    picture = no_blue(take, k, picture)
    if k != 19:
        return picture
    (ox, oy), px = take.origin, take.px
    made_, x = picture.copy(), np.arange(picture.shape[1], dtype=np.float32)
    above = range(int(oy - 560 * px), int(oy - 430 * px))
    lean, mid = np.polyfit(list(above), [int(np.nonzero(picture[y, :, 3] > 0.5)[0][0]) for y in above], 1)
    for y in range(int(oy - 430 * px), int(oy - 304 * px)):
        line = mid + lean * y
        made_[y] *= np.clip(x - line + 0.5, 0, 1)[:, None]
        dark = np.minimum(made_[y, :, :3], np.array([0.33, 0.24, 0.16]) * made_[y, :, 3:])
        made_[y, :, :3] += np.clip(line + 2.5 - x, 0, 1)[:, None] * (dark - made_[y, :, :3])
    return made_


def no_splinter(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """The older man sets off: in one picture a light line parts a strip of his far trouser leg from the near one's front. It becomes the near one's outline, the strip as dark as the
    far leg is."""
    picture = no_blue(take, k, picture)
    if k != 20:
        return picture
    (ox, oy), px = take.origin, take.px
    made_, light = picture.copy(), cv2_blur(picture[..., :3].sum(2))
    rows, at = range(int(oy - 200 * px), int(oy - 90 * px)), []
    for y in rows:
        edge = int(ox) + int(np.nonzero(picture[y, int(ox):, 3] < 0.5)[0][0])
        zone = light[y, edge - 16:edge - 3]
        at.append(edge - 16 + int(np.argmax(zone - np.minimum(light[y, edge - 22:edge - 9], light[y, edge - 13:edge]))))
    lean, mid = np.polyfit(list(rows), at, 1)
    x = np.arange(picture.shape[1])
    for y in rows:
        on = np.clip((x - (mid + lean * y) + 3.0) / 1.5, 0, 1) * min((y - rows[0]) / 10, 1.0)
        dark = np.minimum(picture[y, :, :3], np.array([0.25, 0.155, 0.12]) * picture[y, :, 3:])
        made_[y, :, :3] += on[:, None] * (dark - picture[y, :, :3])
    return made_


def cv2_blur(one: np.ndarray) -> np.ndarray:
    return raws.cv2.GaussianBlur(one, (0, 0), 0.8)


def one_size(take: Mended, k: int, picture: np.ndarray) -> np.ndarray:
    """The take of the grown-up's getting up begins with the picture of his seat, which is drawn a tenth larger than that of his stand, and most of the tenth is taken back when he is
    up already: he would shrink where he stands. Here he comes to his size while he gets up, and his sole stays on the ground's line."""
    picture = no_blue(take, k, picture)
    size = (1 + 0.1056 * (1 - eased(k / 50))) / float(np.interp(k, *zip(*SIZES)))
    x, low = take.origin[0], float(np.interp(k, *zip(*SOLES)))
    m = np.float32([[size, 0, x - size * x], [0, size, take.origin[1] - 1.2 - size * low]])
    made_ = np.clip(raws.cv2.warpAffine(picture, m, take.size, flags=raws.cv2.INTER_CUBIC, borderValue=0), 0, 1)
    made_[..., :3] = np.minimum(made_[..., :3], made_[..., 3:])
    return made_


#: The grown-up's getting up: how large his head is against the last picture's, and where his sole is (px of the take), by picture; measured.
SIZES = ((0, 1.1056), (4, 1.1), (8, 1.0935), (12, 1.083), (16, 1.077), (20, 1.0735), (24, 1.067), (28, 1.0655), (36, 1.0635), (50, 1.063), (52, 1.0605), (56, 1.0535), (60, 1.044),
         (64, 1.036), (68, 1.0274), (72, 1.0207), (76, 1.0138), (80, 1.0078), (84, 1.0029), (88, 1.0))
SOLES = ((0, 1099), (5, 1097.5), (15, 1097), (20, 1098.5), (26, 1097), (30, 1098), (36, 1102), (41, 1105), (46, 1108), (50, 1109), (58, 1109), (66, 1106), (75, 1103), (82, 1101), (88, 1099.5))
#: How high the legs are seen from the ground: under the grown-up's coat (where he gets up, in front of it), under the older man's vest (figure units).
LEGS = {"middle": 330, "old": 480, "middle.stand": 750}
START_MOUTH = (440, 398, 473, 417)
MENDS = {"child.stop": stop_mends, "child.start": start_mends, "middle.stop": far_leg, "old.stop": no_blue, "middle.start": no_flap, "old.start": no_splinter,
         "middle.stand": one_size, "old.rise": lambda take, k, picture: grip.one_long(k, picture, raws.take("old.rise"))}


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


def evenly(first: float, last: float, count: int) -> list[float]:
    return [round(float(t), 3) for t in np.linspace(first, last, count)]


def slowing(first: float, last: float, count: int, to: float, seam: Seam | None = None, steady: int = 0) -> list[float]:
    """`count` moments from `first` to `last`, a picture of the take each at first and `to` of one at the end: the walk loop goes that much slower than the take. The first
    `steady` steps are whole. With a seam the round that is left out does not count."""
    whole = last - first - (seam.skip if seam else 0)
    steps = count - 1
    bend = np.array([1 + (to - 1) * eased((k - steady) / max(steps - steady, 1)) for k in range(steps)])
    bend[steady:] += (whole - bend.sum()) / (steps - steady)
    at = first + np.concatenate([[0], np.cumsum(bend)])
    return [round(float(t + (seam.skip if seam and t > seam.at else 0)), 3) for t in at]


def through(*knots: tuple[int, float]) -> list[float]:
    """The moments of the pictures 0 to the last, led through (picture, moment) so that the pace changes evenly and never turns back (Fritsch and Carlson). Where a take slows
    down or hurries in another place than the loop it joins, its moments follow the loop's steps first, and its own pace comes in by and by."""
    at, to = np.array([k for k, _ in knots], float), np.array([t for _, t in knots], float)
    pace = np.diff(to) / np.diff(at)
    lean = np.concatenate([[pace[0]], [0 if a * b <= 0 else 3 * (g + h) / ((2 * h + g) / a + (h + 2 * g) / b) for a, b, g, h in
                                       zip(pace, pace[1:], np.diff(at), np.diff(at)[1:])], [pace[-1]]])
    made_ = []
    for k in range(int(at[-1]) + 1):
        i = min(max(int(np.searchsorted(at, k, "right")) - 1, 0), len(at) - 2)
        long = at[i + 1] - at[i]
        x = (k - at[i]) / long
        made_.append((2 * x ** 3 - 3 * x ** 2 + 1) * to[i] + (x ** 3 - 2 * x ** 2 + x) * long * lean[i] + (3 * x ** 2 - 2 * x ** 3) * to[i + 1] + (x ** 3 - x ** 2) * long * lean[i + 1])
    return [round(float(t), 3) for t in made_]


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


def settling_at(first: float, pace: float, whole_to: float, last: float, count: int) -> list[float]:
    """The same with `pace` pictures of the take to one of the clip."""
    begun = [float(t) for t in np.arange(first, whole_to + pace / 2, pace)]
    left = count - len(begun) + 1
    away = last - begun[-1]
    at = [begun[-1] + away * _comes_to_rest(k / left, pace * left / away) for k in range(1, left)]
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
    # His far heel is down; the near foot comes past in a shorter step, the far one closes up to it. At first two pictures of the take go by in one, for it slows down before the
    # loop does.
    "middle.stop": Cut("middle.stop", [32.0, 34.0, *every(36, 63)], Joint("walk", 5, 0), Joint("stand", 12)),
    # He blinks and steps out with his near foot; as it is down he is in the loop. The take goes fast while his far foot rolls over its toe and nearly stands as the near heel lands;
    # here the moments are chosen so that the road passes evenly under his shoes. His scarf, which hangs at the rest, follows him.
    "middle.start": Cut("middle.start", [4, 4.3, 4.7, 5.1, 5.5, 5.9, 6.4, 7, 8, 9, 10, 11, 12, 13, 13.85, 14.6, 15.35, 16.25, 17.7, 19, 20],
                        Joint("stand", 5), Joint("walk", 5, 2, soft=10), scarf=8),
    # His last step is the loop's own: in its picture 43 his near foot stands where it stands at the rest, and the take, two steps on, lies on it. His far foot closes up behind, and he
    # sets his cane beside him.
    "old.stop": Cut("old.stop", [75.0, 75.0, *settling_at(75, 0.7, 86, 91, 26)], Joint("walk", 7, 44, stands=True), Joint("stand", 8),
                    far=(Far(44, 0.85, (4, 0)), Far(45, 0.45, (12, 45)))),
    # He leans forward, a hand on his knee, lets himself down on one knee and then on the ground, and his foot goes forward. The take ends in a jerk; here it comes to rest.
    "middle.sit": Cut("middle.sit", settling(3, 63, 76, 78), Joint("stand", 6), Joint("seat", 10)),
    # He draws his foot in, leans over it, and gets up with a hand on his knee; his coat falls straight, and he stands.
    "middle.rise": Cut("middle.stand", settling(1, 58, 73, 75), Joint("seat", 5), Joint("stand", 10)),
    # He feels for the ground with his far foot, sinks on his cane, sits, lays the cane beside him and his hand on his knee.
    "old.sit": Cut("old.sit", settling_at(8, 1.2, 136, 149, 120), Joint("stand", 8), Joint("seat", 8)),
    # He takes the cane, sets it up in front of him, draws his feet in, and rises on it hand over hand.
    "old.rise": Cut("old.rise", settling_at(6, 1.2, 142, 152, 123), Joint("seat", 6), Joint("stand", 8)),
    # He puts his cane and his near foot forward, looks down at them with a slow blink, and goes two steps.
    "old.start": Cut("old.start", every(19, 66), Joint("stand", 5), Joint("walk", 5, 14, soft=16), cane=42),
}


def whole(picture: np.ndarray) -> np.ndarray:
    """The picture without what hangs on nothing: crumbs and hairs the matte or a warp has left in the air beside him."""
    n, parts, stats, _ = raws.cv2.connectedComponentsWithStats((picture[..., 3] > 0.08).astype(np.uint8), connectivity=8)
    firm = np.zeros(n, bool)
    firm[np.unique(parts[picture[..., 3] > 0.6])] = True
    crumbs = [k for k in range(1, n) if stats[k, raws.cv2.CC_STAT_AREA] < CRUMB or not firm[k]]
    near = raws.cv2.dilate((picture[..., 3] > 0.5).astype(np.uint8), np.ones((9, 9), np.uint8))
    made_ = np.where((np.isin(parts, crumbs) | (near == 0))[..., None], 0, picture)
    # what hangs on him by a veil only is a crumb too
    n, parts, stats, _ = raws.cv2.connectedComponentsWithStats((made_[..., 3] > 0.5).astype(np.uint8), connectivity=8)
    loose = np.isin(parts, [k for k in range(1, n) if stats[k, raws.cv2.CC_STAT_AREA] < CRUMB]).astype(np.uint8)
    if not loose.any():
        return made_
    firm = raws.cv2.dilate(((parts > 0) & (loose == 0)).astype(np.uint8), np.ones((3, 3), np.uint8))
    return np.where(((raws.cv2.dilate(loose, np.ones((5, 5), np.uint8)) > 0) & (firm == 0))[..., None], 0, made_)


#: A piece of him that touches nothing of him and is smaller than this is none (px of a take); his scarf's end and the older man's cane are larger.
CRUMB = 1500


def save(word: str, cut: Cut, pictures: list[np.ndarray], folder: Path = CLIPS) -> dict:
    to = folder / word
    to.mkdir(parents=True, exist_ok=True)
    then = None if cut.ends.at is None else cut.ends.at + 1
    beside = (cut.begins.at or 0) % 3 + -(then or 0) % 3                     # the walk's own pictures up to the whole tenth go with it (score30.py)
    if (len(pictures) + beside) % 3:
        raise ValueError(f"{word}: {len(pictures)} pictures and {beside} of the walk's are no whole tenths")
    cover = np.max([p[..., 3] for p in pictures], axis=0) > 0.02
    ys, xs = np.nonzero(cover)
    take = raws.take(cut.take)
    x0, y0, x1, y1 = max(xs.min() - 4, 0), max(ys.min() - 4, 0), min(xs.max() + 5, take.size[0]), min(ys.max() + 5, take.size[1])
    for old in to.glob("*.webp"):
        if int(old.stem) >= len(pictures):
            old.unlink()
    for k, picture in enumerate(pictures):
        Image.fromarray(raws.straight(picture)[y0:y1, x0:x1], "RGBA").save(to / f"{k:03d}.webp", quality=95, alpha_quality=100, method=4)
    note = {"clip": word, "frames": len(pictures), "fps": 30, "pxPerUnit": take.px, "canvas": [int(x1 - x0), int(y1 - y0)],
            "originPx": [round(take.origin[0] - x0, 2), round(take.origin[1] - y0, 2)],
            "from": cut.begins.to, "to": cut.ends.to, "first": cut.begins.at, "then": then,
            "source": {"take": take.source, "pictures": [round(t, 2) for t in cut.times]},
            "joints": {"begins": cut.begins.over, "ends": cut.ends.over}}
    (to / "build.json").write_text(json.dumps(note, indent=1), encoding="utf-8")
    return note


def main(words: list[str]) -> int:
    for word in words or list(CUTS):
        pictures = [whole(picture) for picture in made(CUTS[word])]
        note = save(word, CUTS[word], pictures)
        print(word, note["frames"], "pictures", note["canvas"], "ground point", note["originPx"], flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
