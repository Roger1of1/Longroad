#!/usr/bin/env python3
"""The torn pictures of the three walks made whole: into CLIPS/<age>.walk, where the film and the cutting look for the walks first.

    V=<a python with OpenCV, numpy, Pillow>
    $V tools/widget-film/thirty/walks.py middle old child

The walk is shown more than anything else, each of its pictures once a round. Where one leg passes the other some of them are torn: a shoe like smoke, a light slit between two legs,
a cane with a knee in it. Nobody saw that at ten pictures a second; at thirty it is a flicker once a second. Nothing is drawn by hand here:

- `Legs`: the legs are those of another round of the same take, where the same moment is whole. They are laid so that the shoe that stands lies where it lay: the ground knows that place;
- `Pieces`: single legs of the neighbour, each whole, turned and moved to where they are in this picture;
- `shut`: a slit narrower than two points of his outline is his outline; `plain`: a stain of the coat's colour in a trouser leg has the trousers' colour; `away`: a wisp in the air is none;
- the older man's cane is laid straight again (cane.py), and the ends of the grown-up's scarf, which jumped where the walk begins anew, go on from where they were (`calm`, scarf.py).
"""
from __future__ import annotations

import json
import shutil
import sys
from dataclasses import dataclass
from functools import lru_cache, partial
from pathlib import Path
from types import SimpleNamespace
from typing import Callable

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cane  # noqa: E402
import cut  # noqa: E402
import raws  # noqa: E402
import scarf  # noqa: E402

CLIPS, BAKE, LOOPS = cut.CLIPS, raws.BAKE, raws.LOOPS
#: The ink of his outlines.
INK = np.float32([0.27, 0.16, 0.12])
#: How high each stands over the ground's line with what is his legs (figure units).
LEGS = {"child": 330, "middle": 330, "old": 430}


def drawing(age: str, k: int) -> Path:
    """The walk's picture as it was before this tool: what the lane of the takes has made for the child, the bake's for the other two."""
    name, pack = f"frame-{k:02d}.png", LOOPS[f"{age}.walk"][0]
    return next(p for p in (CLIPS / f"{age}.walk-before" / name, BAKE / f"{pack}-mended" / name, BAKE / pack / name) if p.is_file())


@lru_cache(None)
def before(age: str, k: int) -> np.ndarray:
    return raws.premultiplied(np.asarray(Image.open(drawing(age, k)).convert("RGBA")))


def places(age: str) -> tuple[np.ndarray, np.ndarray]:
    """For every pixel of the walk's drawings how far right of his ground point it is, and how high over it (figure units)."""
    loop = raws.take(f"{age}.loop")
    x, y = raws.grid(loop.size[1], loop.size[0])
    return (x - loop.origin[0]) / loop.px, (loop.origin[1] - y) / loop.px


def area(age: str, corners, soft: float = 1.0) -> np.ndarray:
    """1 inside a polygon (figure units: right, up), 0 outside it."""
    loop = raws.take(f"{age}.loop")
    at = np.array([[loop.origin[0] + r * loop.px, loop.origin[1] - u * loop.px] for r, u in corners])
    sheet = np.zeros((loop.size[1], loop.size[0]), np.uint8)
    cv2.fillPoly(sheet, [np.round(at * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
    return cv2.GaussianBlur(sheet.astype(np.float32) / 255, (0, 0), soft) if soft else sheet.astype(np.float32) / 255


def over(top: np.ndarray, under: np.ndarray) -> np.ndarray:
    return top + under * (1 - top[..., 3:])


# ---------------------------------------------------------------------------------------------------------------------------
# Legs of another round

class Free(cut.Mended):
    """The older man's walk without the shaft of his cane, and close beside it nothing else taken away."""

    @lru_cache(8)
    def frame(self, k: int) -> np.ndarray:
        return cane.bare(super().frame.__wrapped__(self, k), cane.of_take(self.name, k), self, 2.5)


@dataclass(frozen=True)
class Legs:
    """The legs of the take's picture `raw`; `by`: where the shoe that stands is in the walk's picture (figure units: from, to, and from, to over the line), which it is laid on. At their
    upper end they go over into his own: there they lie where his body does. `aside`: what is right of it stays the walk's own (the cane)."""
    raw: float
    by: tuple[float, float, float, float]
    aside: float = 1e9
    free: bool = False                                                      # without the shaft of his cane, which is laid on them afterwards

    def __call__(self, age: str, k: int, picture: np.ndarray) -> np.ndarray:
        right, up = places(age)
        if age == "middle":                                                 # his coat is the walk's own, and its hem goes round both legs
            other = self.laid(age, picture, k, None)
            coat = np.clip(hem(picture, age)[None] + 0.5 - np.arange(len(picture))[:, None], 0, 1)[..., None]
            for c, first in enumerate(np.ceil(hem(other, age)).astype(int) + 2):    # where the other coat hangs lower his leg goes on up to this one
                other[:first, c] = other[first, c]
            return picture * coat + other * (1 - coat)
        top = LEGS[age]
        other = self.laid(age, picture, k, (-200, min(self.aside, 200), top - 20, top + 90))
        legs = np.clip((top - up) / 8 + 0.5, 0, 1) * np.clip((self.aside - right) / 6 + 0.5, 0, 1)
        return picture * (1 - legs)[..., None] + other * legs[..., None]

    def laid(self, age: str, picture: np.ndarray, k: int, body: tuple[float, float, float, float] | None) -> np.ndarray:
        """The take's picture on the walk's sheet, its standing shoe on his, and its body at `body` on his."""
        whole = sorted({int(np.floor(self.raw)), int(np.ceil(self.raw))})
        raws.mattes(f"{age}.walk", whole)
        take, loop = (Free if self.free else cut.Mended)(f"{age}.walk"), raws.take(f"{age}.loop")
        z = loop.px / take.px
        frame = cv2.GaussianBlur(take.at(self.raw), (0, 0), 0.3 / z)
        right, up = places(age)
        x, y = raws.grid(loop.size[1], loop.size[0])

        def there(shoe: tuple[float, float], trunk: tuple[float, float] | None = None) -> np.ndarray:
            much = 0 if trunk is None else cut.eased_all((up - 90) / (LEGS[age] - 100))
            move = [shoe[c] if trunk is None else shoe[c] + (trunk[c] - shoe[c]) * much for c in (0, 1)]
            u = (x - move[0] - loop.origin[0]) / z + take.origin[0]
            v = (y - move[1] - loop.origin[1]) / z + take.origin[1]
            made = np.clip(cv2.remap(frame, np.float32(u), np.float32(v), cv2.INTER_CUBIC, borderValue=0), 0, 1)
            made[..., :3] = np.minimum(made[..., :3], made[..., 3:])
            return made

        def fitted(part: tuple[float, float, float, float]) -> tuple[tuple[float, float], float]:
            a, b, low, high = part
            ys, xs = np.nonzero((right > a) & (right < b) & (up > low) & (up < high))
            box = np.s_[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

            def off(at: tuple[float, float]) -> float:
                return float(np.abs(there(at)[box] - picture[box]).sum())

            best = min(((float(r), 0.0) for r in np.arange(-14, 14.1, 1)), key=off)
            least, step = off(best), 1.0
            while step > 0.1:
                now = min(((best[0] + r, best[1] + d) for r, d in ((step, 0), (-step, 0), (0, step), (0, -step))), key=off)
                if off(now) < least:
                    best, least = now, off(now)
                else:
                    step /= 2
            return best, least / 4 / picture[box][..., 3].size * 255

        shoe, off = fitted(self.by)
        trunk = fitted(body)[0] if body else None
        print(f"   {age} {k}: the legs of {self.raw:g}, laid {shoe} px aside, his body {trunk}; the shoe differs by {off:.1f}", flush=True)
        return there(shoe, trunk)


def hem(picture: np.ndarray, age: str) -> np.ndarray:
    """In each column the row the grown-up's coat ends in, with its dark line: smooth, as it is drawn; beside the coat as at its corner."""
    loop = raws.take(f"{age}.loop")
    colour = np.where(picture[..., 3:] > 0.3, picture[..., :3] / np.maximum(picture[..., 3:], 1e-3), 0)
    yellow = (colour[..., 0] > 0.6) & (colour[..., 1] - colour[..., 2] > 0.25) & (colour[..., 1] > 0.45)
    first, last = (int(loop.origin[1] - up * loop.px) for up in (480, 220))
    rows = np.full(picture.shape[1], np.nan)
    for c in range(picture.shape[1]):
        at = np.nonzero(yellow[first:last, c])[0]
        if len(at):
            rows[c] = first + at[-1]
    inside = np.nonzero(~np.isnan(rows))[0]
    inside = inside[rows[inside] > np.nanmax(rows) - 60]                    # the corner of a skirt far behind is not his front's hem
    a, b = inside[0], inside[-1]
    line = np.interp(np.arange(len(rows)), inside, rows[inside])
    bell = np.exp(-(np.arange(-6, 7) / 2.5) ** 2)
    line = np.convolve(np.pad(line, 6, "edge"), bell / bell.sum(), "valid")
    line[:a + 1], line[b:] = line[a + 1], line[b - 1]
    return line + 2.2


# ---------------------------------------------------------------------------------------------------------------------------
# Legs of a neighbour

@dataclass(frozen=True)
class Piece:
    """A part of the walk's picture `like` (a polygon in figure units), which is to lie where it lies in this picture; `first`: about how far that is (figure units to the right)."""
    like: int
    corners: tuple[tuple[float, float], ...]
    first: float


@dataclass(frozen=True)
class Pieces:
    """The pieces one over the other, the last one on top, in the place of what was within `clear`."""
    clear: tuple[tuple[float, float], ...]
    pieces: tuple[Piece, ...]

    def __call__(self, age: str, k: int, picture: np.ndarray) -> np.ndarray:
        loop = raws.take(f"{age}.loop")
        gone = area(age, self.clear)
        made = np.zeros_like(picture)
        for piece in self.pieces:
            source, mask = before(age, piece.like), area(age, piece.corners, 0)
            ys, xs = np.nonzero(mask > 0.5)
            pad = int(abs(piece.first) * loop.px) + 12
            box = np.s_[max(ys.min() - pad, 0):ys.max() + pad, max(xs.min() - pad, 0):xs.max() + pad]
            warp = np.float32([[1, 0, piece.first * loop.px], [0, 1, 0]])
            stop = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6)
            fit, warp = cv2.findTransformECC(raws.grey(source)[box], raws.grey(picture)[box], warp, cv2.MOTION_EUCLIDEAN, stop, np.uint8(mask[box] > 0.5) * 255, 5)
            shift = np.array([box[1].start, box[0].start], np.float32)
            warp[:, 2] += shift - warp[:, :2] @ shift
            laid = cv2.warpAffine(source * cv2.GaussianBlur(mask, (0, 0), 0.8)[..., None], warp, loop.size, flags=cv2.INTER_CUBIC, borderValue=0)
            laid = np.clip(laid, 0, 1)
            laid[..., :3] = np.minimum(laid[..., :3], laid[..., 3:])
            made = over(laid, made)
            print(f"   {age} {k}: a piece of {piece.like}, turned {np.degrees(np.arctan2(warp[1, 0], warp[0, 0])):.1f} degrees, fits {fit:.3f}", flush=True)
        return over(made, picture * (1 - gone)[..., None])


# ---------------------------------------------------------------------------------------------------------------------------
# Small things

def shut(age: str, k: int, picture: np.ndarray, corners, blue: bool = False) -> np.ndarray:
    """Within a polygon: a pale thread between two parts of him, or round one of them, becomes the outline it lies beside. `blue`: only what is bluer than it is red is such a thread
    (the grown-up's shoes have a grey light on them)."""
    colour = np.where(picture[..., 3:] > 0.2, picture[..., :3] / np.maximum(picture[..., 3:], 1e-3), 0)
    most, least = colour.max(2), colour.min(2)
    pale = np.clip((colour[..., 2] / np.maximum(colour[..., 0], 1e-3) - 0.8) / 0.15, 0, 1) if blue else np.clip((0.36 - (most - least) / np.maximum(most, 1e-3)) / 0.08, 0, 1)
    pale = np.float32(pale * np.clip((most - 0.4) / 0.08, 0, 1))
    much = np.clip(cv2.GaussianBlur(cv2.dilate(pale, np.ones((3, 3), np.uint8)), (0, 0), 0.7), 0, 1) * area(age, corners)
    made = picture.copy()
    made[..., :3] += much[..., None] * (np.minimum(picture[..., :3], INK * picture[..., 3:]) - picture[..., :3])
    return made


def plain(age: str, k: int, picture: np.ndarray, corners, like: tuple[int, tuple[float, float, float, float]], over_: float = 0.05) -> np.ndarray:
    """Where the coat's ochre has run into a trouser leg: the colour of the leg as it is in the walk's picture `like` within a box (figure units: from, to, from, to), as light as it is
    here. The grown-up's coat itself is not touched."""
    right, up = places(age)
    a, b, low, high = like[1]
    clean = before(age, like[0])[(right > a) & (right < b) & (up > low) & (up < high)]
    clean = np.median(clean[clean[:, 3] > 0.95][:, :3], axis=0)
    light = picture[..., :3].sum(2)

    def ochre(c: np.ndarray) -> np.ndarray:
        return (c[..., 1] - c[..., 2]) / np.maximum(c[..., 0], 1e-3)

    much = np.clip((ochre(picture) - ochre(clean)) / over_ - 0.2, 0, 1) * (light > 0.9 * picture[..., 3])
    if age == "middle":
        much = much * np.clip(np.arange(len(picture))[:, None] - hem(picture, age)[None], 0, 1)
    much = (cv2.GaussianBlur(np.float32(much), (0, 0), 0.8) * area(age, corners))[..., None]
    return np.dstack([picture[..., :3] * (1 - much) + much * clean / clean.sum() * np.minimum(light, clean.sum() * 1.08)[..., None], picture[..., 3]])


def no_blue(age: str, picture: np.ndarray) -> np.ndarray:
    """What the blue ground threw on the legs and shoes of the two grown figures is taken out, as in their takes (cut.no_blue)."""
    if age == "child":
        return picture
    made, low = picture.copy(), int(raws.take(f"{age}.loop").origin[1] - cut.LEGS[age] * raws.DRAWN)
    made[low:, :, 2] = np.minimum(made[low:, :, 2], made[low:, :, 1])
    return made


def away(age: str, k: int, picture: np.ndarray, corners) -> np.ndarray:
    return picture * (1 - area(age, corners, 0.5))[..., None]


def straight_cane(age: str, k: int, picture: np.ndarray, sides: tuple[int, int], knee: float | None = 200) -> np.ndarray:
    """The shaft of his cane laid again, straight, between where it is in the two neighbours `sides`. Under the height `knee` its old lower part stands aside, and is taken away first."""
    loop = raws.take(f"{age}.loop")
    here = [cane.found(before(age, j), loop) for j in sides]
    shaft = here[0].towards(here[1], (k - sides[0]) / (sides[1] - sides[0]))
    if knee:
        y0, y1 = cane.rows(loop)
        at, mids = [], []
        r, g, b = (picture[..., c] for c in range(3))
        for y in range(int(loop.origin[1] - 0.8 * knee * loop.px), int(loop.origin[1] - 60 * loop.px)):
            x = shaft.top + (shaft.tip - shaft.top) * (y - y0) / (y1 - y0)
            xs = int(x) - 16 + np.nonzero(((r - b > 0.24) & (r > 0.37) & (g - b > 0.09))[y, int(x) - 16:int(x) + 17])[0]
            if 5 <= len(xs) <= 15:
                at.append(y), mids.append(xs.mean())
        lean, mid = np.polyfit(at, mids, 1)
        old = cane.Shaft(mid + lean * y0, mid + lean * y1, shaft.end, shaft.half)
        print(f"   {age} {k}: his cane's tip stood {(old.tip - shaft.tip) / loop.px:.1f} units aside", flush=True)
        picture = cane.bare(picture, old, loop, 3.0, knee)
    free = before(age, 17)
    return cane.laid(picture, shaft, cane.Look.of(free, cane.found(free, loop), loop), loop)


#: The walk's picture whose scarf the search for its ends goes by, and where the jump is taken up: over so many pictures from the round's first on.
KEY, CALM = 9, 9


@lru_cache(None)
def jump() -> tuple[complex, complex]:
    """How far the two tips of the grown-up's scarf jump where the walk begins anew: from where the last pictures' swing would bring them to where the first picture has them (figure
    units, right and down)."""
    loop, at, seen = raws.take("middle.loop"), None, []
    for k in (28, 29, 30):
        at, _ = scarf.found(before("middle", k % 30), ("middle.walk", "middle.loop", KEY), loop, at)
        seen.append(at)
    ahead = seen[1].towards(seen[0], -0.5)
    made = (seen[2].outer - ahead.outer) / loop.px, (seen[2].inner - ahead.inner) / loop.px
    print("   the tips of his scarf jump by", [f"{v.real:.0f}, {v.imag:.0f}" for v in made], "units", flush=True)
    return made


def calm(age: str, k: int, picture: np.ndarray, take: raws.Take | None = None) -> np.ndarray:
    """The ends of the grown-up's scarf in the round's picture `k`: the jump is taken back, all of it in the first and less and less to the picture CALM. They go in towards his back by it, so
    that nothing has to be made up; he himself stays as he is. With `take` it is the picture of a clip that follows the walk's last picture."""
    loop = take or raws.take("middle.loop")
    much = 1 - cut.eased(k / CALM)
    outer, inner = (-much * v * loop.px for v in jump())
    knot, (x, y) = scarf._knot(loop), raws.grid(*picture.shape[:2])
    own = scarf.own(loop)
    here, want = scarf.Pose(own.outer, own.inner), scarf.Pose(own.outer + outer, own.inner + inner)
    rows, back = scarf._back(picture, loop)
    line = np.zeros(len(picture), np.float32)
    line[rows.start:rows.stop] = cv2.GaussianBlur(np.float32(back)[:, None], (1, 9), 0)[:, 0] - 3.5
    beside = np.clip(line[:, None] - x + 0.5, 0, 1) * np.clip((y - rows.start) / 8, 0, 1) * np.clip((rows.stop - y) / 8, 0, 1)
    went = scarf._laid(picture * np.clip(line[:, None] + 1.0 - x, 0, 1)[..., None], want, here, knot, x, y)
    return picture * (1 - beside[..., None]) + went * beside[..., None]


# ---------------------------------------------------------------------------------------------------------------------------
# What is mended

NEAR_SHIN = ((-190, 300), (14, 300), (3, 265), (-20, 190), (-58, 112), (6, 78), (6, -14), (-190, -14))
FAR_SHIN = ((-8, 300), (12, 190), (14, 24), (210, 24), (210, 300))
#: Between the older man's near trouser leg and the cane beside it.
AT_CANE = ((96, 330), (152, 330), (140, 112), (96, 112))
MENDS: dict[str, dict[int, list[Callable]]] = {
    "child": {
        15: [Legs(48, (-35, 100, 15, 80))],                                 # his swinging foot stood still for a picture here, and its sock was drawn out
        16: [Legs(49, (-75, 55, 15, 55))],                                  # a near shoe like smoke
    },
    "middle": {
        19: [Legs(47, (20, 140, -12, 70))],
        20: [Legs(48, (-60, 95, -12, 30))],
        **{k: [calm] for k in range(CALM)},
        5: [partial(plain, corners=((-60, 300), (100, 300), (60, 88), (-60, 88)), like=(4, (10, 60, 120, 240))), calm],
        6: [partial(shut, corners=((15, 275), (48, 275), (40, 80), (5, 80)), blue=True), calm],
    },
    "old": {
        1: [Legs(78, (-110, 65, -8, 75), aside=215), partial(shut, corners=((40, 420), (90, 420), (20, 120), (80, 60), (80, 30), (40, 30), (-30, 85), (-30, 130)))],
        2: [partial(shut, corners=((0, 290), (32, 290), (5, 120), (20, 90), (70, 50), (70, 25), (-10, 50), (-50, 75), (-50, 110)))],
        3: [partial(shut, corners=((-15, 300), (20, 300), (-10, 100), (-45, 100)))],
        4: [Pieces(((-215, 285), (215, 285), (215, -14), (-215, -14)), (Piece(5, FAR_SHIN, -47), Piece(5, NEAR_SHIN, 18))),
            partial(shut, corners=((-30, 335), (45, 335), (45, 260), (-40, 260)))],
        22: [partial(shut, corners=((-140, 260), (60, 260), (60, 80), (-140, 80)))],
        24: [partial(shut, corners=((-80, 115), (-40, 115), (40, 60), (40, 30), (10, 30), (-80, 85)))],
        25: [partial(shut, corners=((-15, 310), (20, 310), (-5, 150), (-10, 90), (30, 65), (25, 40), (-40, 70), (-45, 120))), partial(straight_cane, sides=(24, 27)),
             partial(away, corners=((124, 70), (131, 70), (131, 4), (124, 4)))],
        26: [Legs(60.533, (-170, 0, -8, 80), free=True), partial(plain, corners=((60, 260), (150, 260), (150, 90), (60, 90)), like=(28, (30, 90, 130, 260))),
             partial(straight_cane, sides=(24, 27), knee=None)],
        27: [partial(shut, corners=AT_CANE), partial(plain, corners=((60, 260), (126, 260), (118, 90), (60, 90)), like=(28, (30, 90, 130, 260)))],
        29: [partial(away, corners=((153, 210), (195, 210), (195, 112), (153, 112)))],
        31: [partial(away, corners=((153, 230), (190, 230), (190, 112), (153, 112)))],
    },
}


def calm_clip(word: str) -> None:
    """A clip that begins where the round begins anew (the grown-up's wave) has the same jump before it: it is taken back in the clip's first pictures, once."""
    folder = CLIPS / word
    note = json.loads((folder / "build.json").read_text(encoding="utf-8"))
    if note.get("calmed"):
        return
    where = SimpleNamespace(age="middle", px=note["pxPerUnit"], origin=tuple(note["originPx"]), size=tuple(note["canvas"]))
    for k in range(CALM):
        file = folder / f"{k:03d}.webp"
        picture = raws.premultiplied(np.asarray(Image.open(file).convert("RGBA")))
        Image.fromarray(raws.straight(calm("middle", k, picture, where)), "RGBA").save(file, quality=95, alpha_quality=100, method=4)
    note["calmed"] = "walks.py: the ends of his scarf go on from the walk's last picture"
    (folder / "build.json").write_text(json.dumps(note, indent=1), encoding="utf-8")
    print(word, "goes on from the walk's last picture", flush=True)


def main(ages: list[str]) -> int:
    for age in ages or list(MENDS):
        to, long = CLIPS / f"{age}.walk", LOOPS[f"{age}.walk"][1]
        if to.is_dir() and not (CLIPS / f"{age}.walk-before").is_dir() and not (to / "mended").is_file():
            shutil.copytree(to, CLIPS / f"{age}.walk-before")                # what another lane has made of the walk is kept
        to.mkdir(parents=True, exist_ok=True)
        for k in range(long):
            picture, mends = before(age, k), MENDS[age].get(k, [])
            for mend in mends:
                picture = np.clip(mend(age, k, picture), 0, 1).astype(np.float32)
            if not mends and age == "child":
                shutil.copyfile(drawing(age, k), to / f"frame-{k:02d}.png")
                continue
            Image.fromarray(raws.straight(cut.whole(no_blue(age, picture))), "RGBA").save(to / f"frame-{k:02d}.png")
        (to / "mended").write_text(f"made by tools/widget-film/thirty/walks.py: pictures {sorted(MENDS[age])}\n", encoding="utf-8")
        print(to, long, "pictures, made whole:", sorted(MENDS[age]), flush=True)
        if age == "middle" and (CLIPS / "middle.waveWalk/build.json").is_file():
            calm_clip("middle.waveWalk")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
