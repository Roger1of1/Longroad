"""One picture of the widget at thirty pictures a second: the stage of the old film (../film.py), with drawings of any size on it and a ground that goes back a third
as far from picture to picture. A module; film30.py puts the film together.

- **Him.** The raw takes are 0.72, 0.62 and 0.70 px to a figure unit, the widget's picture here 0.42. Each drawing is brought to its place once, onto pixels twice as
  fine, and those are averaged: a line that goes over the pixels slowly neither flickers nor crawls.
- **The ground** is blurred along the road by half of what it goes in a picture, as a film camera would blur it, and not at all at a rest.
"""
from __future__ import annotations

import math
import sys
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import film  # noqa: E402
import score30 as score  # noqa: E402

living = film.living
#: The old film's shadows come out of this file (chapters.py says how it is made).
POOLS = Path("/tmp/claude-0/s/738872949850/scratchpad/lanes/film/widgets.json")
#: How many times finer than the picture he is laid.
FINER = 2
#: Of what the ground goes in a picture, up to which share of the walk's pace it counts as slow, and from which on as a run.
SLOW, FAST = 0.45, 1.3


@lru_cache(160)
def drawn(file: str) -> Image.Image:
    return Image.open(file).convert("RGBA").convert("RGBa")


class Stage(film.Stage):
    """One widget of one age, as the old film's."""

    def __init__(self, age: str = "child", slope: str = "steady", weather: str = "clear", night: bool = False, family: str = "systemSmall", fine: int = 2,
                 export: Path | None = POOLS):
        super().__init__(family, slope, weather, night, age, fine, export)
        shelf = score.library(age)
        self.pace = shelf.round / shelf.long

    def moment(self, made: score.Film, n: int) -> Image.Image:
        """The film's picture `n`."""
        return self.picture(made.places[n], made.speeds[n], [(made.age, made.shots[n], 0)])

    def lay_ground(self, picture: Image.Image, age: str, place: float, speed: float) -> None:
        """The strip at `place` (px of the widget from its left edge), which has come `speed` px in this picture."""
        speed = abs(speed)
        over = 0 if speed <= 1 else self.pace / 4 if speed <= SLOW * self.pace else self.pace / 2 if speed <= FAST * self.pace else self.pace
        art, scale = film._ground(age, self.light, over, self.fine), film.strip.SOFT_SCALE * self.fine
        down = scale / self.k
        wide = int(np.ceil(self.size[0] * down)) + 3
        first = place * scale / film.POINT
        tile = art[:, np.arange(math.floor(first), math.floor(first) + wide) % art.shape[1]]
        sheet = Image.fromarray(tile, "RGBa")
        top = film.strip.LINE * self.k / film.POINT - self.foot[1] + self.fall * self.foot[0]
        picture.alpha_composite(sheet.transform(self.size, Image.AFFINE, (down, 0, first - math.floor(first), -self.fall * down, down, top * down),
                                                Image.BICUBIC).convert("RGBA"))

    def lay_person(self, picture: Image.Image, age: str, shot: score.Shot, x: float = 0) -> None:
        """Him: the drawing with its ground point `shot.offset` px beside his place, bent to the road about that place."""
        sheet, box = self.person(age, shot, x)
        picture.alpha_composite(sheet, box)

    @lru_cache(400)
    def person(self, age: str, shot: score.Shot, x: float = 0) -> tuple[Image.Image, tuple[int, int]]:
        """Him alone, cut out, and where that piece belongs."""
        art, scale = drawn(shot.drawing.file), self.unit / shot.drawing.px
        tall, foot = self.bend(age, x)
        origin = (shot.drawing.x - shot.offset * self.fine / scale, shot.drawing.y)
        a, b, c, d, e, f, g, h = living.bend(self.fall, tall, foot, scale, origin)
        # where his drawing's corners come to: the piece of the picture he needs
        left, right = foot[0] - origin[0] * scale * 1.06 - 4, foot[0] + (art.width - origin[0]) * scale * 1.06 + 4
        rise = abs(self.fall) * max(foot[0] - left, right - foot[0])
        top, low = foot[1] - origin[1] * scale - rise - 4, foot[1] + (art.height - origin[1]) * scale + rise + 4
        x0, y0 = max(math.floor(left), 0), max(math.floor(top), 0)
        x1, y1 = min(math.ceil(right), self.size[0]), min(math.ceil(low), self.size[1])
        whole = g * x0 + h * y0 + 1
        back = [v / whole for v in (a / FINER, b / FINER, a * x0 + b * y0 + c, d / FINER, e / FINER, d * x0 + e * y0 + f, g / FINER, h / FINER)]
        fine = art.transform(((x1 - x0) * FINER, (y1 - y0) * FINER), Image.PERSPECTIVE, back, Image.BICUBIC)
        return fine.resize((x1 - x0, y1 - y0), Image.BOX).convert("RGBA"), (x0, y0)

    @lru_cache(None)
    def hair(self, age: str, seated: bool = False) -> tuple[float, float]:
        """The middle of his hair and its highest point, px, over all he shows while he walks and stands, or where he sits."""
        shelf, tops = score.library(age), []
        for shot in (shelf.rest("seat"),) if seated else (*shelf.walk, shelf.rest("stand")):
            sheet = Image.new("RGBA", self.size)
            self.lay_person(sheet, age, shot)
            inked = np.asarray(sheet.getchannel("A")) > 127
            tops.append(np.where(inked.any(axis=0), inked.argmax(axis=0), np.inf))
        over = np.min(tops, axis=0)
        near = np.flatnonzero(over <= over.min() + film.STROKES["hair"] * (self.foot[1] - over.min()))
        return (near.min() + near.max() + 1) / 2, float(over.min())
