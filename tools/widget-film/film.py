#!/usr/bin/env python3
"""The preview of the one film (docs/plans/2027-01-01-widget-film.md, section 9): what the Home Screen widget will show, tenth by tenth, drawn off the Mac
straight from the score (score.py) and the drawings. This module draws one picture of a widget; chapters.py puts the film together.

`Stage` is a widget of one size on one road in one light. Back to front: the bay with its lighthouse, the sky's piece, the dunes (as
tools/watercolor-art/render_living_widget.py draws them), the road's colours that stand still, the strip of ground at its place (strip.py), his pool of
shadow, him, bent to the road as `SceneFigureBend` bends him. Lengths of the score are pixels at three a point; a stage draws `fine` times as many:
the film shows the widget twice as large as a phone does, and everything in it is twice as fine as there, the soft ground too.
"""
from __future__ import annotations

import math
import subprocess
import sys
from functools import lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
sys.path[:0] = [str(HERE), str(TOOLS / "widget-bake"), str(TOOLS / "watercolor-art")]
import footing  # noqa: E402
import life  # noqa: E402
import render_living_widget as living  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

FPS = score.FPS
#: Where he stands, as a share of the picture's width (section 3.4).
STANDS = {"systemSmall": 0.36, "systemMedium": 0.32}
CORNER = 22                                          # pt: a widget's corners
#: The three pencil strokes over his hair that say at once that a finger was felt (Sources/SceneRendering/SceneTouchPlace.swift, points on a picture
#: 170 high): from a point so far under the top of his hair, from so far out to so far out, at these angles, so thick; what comes this near to his
#: highest point, a share of his height, is his hair. The pencil by day and at night.
STROKES = {"under": 6, "from": 11, "to": 18.5, "angles": (-28, 0, 28), "thick": 1.8, "hair": 0.08}
PENCIL = ((0x3A, 0x2C, 0x26), (0xE2, 0xD6, 0xC4))
#: A fingertip as the film shows it (the phone shows none): its radius in points.
FINGER = 13
POINT = 3                                            # the score's pixels a point


@lru_cache(4)
def pools(export: Path | None) -> dict | None:
    return living.swift_pools(export)


class Stage:
    """One widget: its still picture, and what moves in it."""

    def __init__(self, family: str = "systemSmall", slope: str = "steady", weather: str = "clear", night: bool = False, age: str = "child",
                 fine: int = 2, export: Path | None = None, moving: str = "soft", known: bool = True):
        """`age`: whose strip of ground it is, and whom the lighthouse keeps clear of. `moving`: how the ground looks while it runs: `soft`, the slower the
        less (strip.reach); `even`, always as in full walk; `sharp`. `known`: whether the recovery of the day is; if not, the road is pale, with dashes,
        and he throws no shadow on it."""
        self.family, self.slope, self.weather, self.night, self.age, self.fine, self.moving = family, slope, weather, night, age, fine, moving
        self.known = known
        self.k = POINT * fine
        points = living.sp.REFERENCE_SIZE[family]
        self.widget = living.Widget(family, slope, self._place(family, slope, points), weather, night, age)
        self.size = (round(points[0] * self.k), round(points[1] * self.k))
        layout = self.widget.layout
        self.fall = layout.figure_shear
        self.foot = tuple(value * self.k for value in layout.ground_point(self.widget.u))
        self.unit = layout.figure_height * self.k / living.figure_parts.TABLE["figureHeight"]
        self.light = ("night" if night else weather) if known else ("pale-night" if night else "pale")
        self.export = export
        self.still = self._still()

    @staticmethod
    def _place(family: str, slope: str, points: tuple[float, float]) -> float:
        """The place on his road that lies at `STANDS` of the width, or the road's end where it does not reach so far (the medium widget's steepest)."""
        layout = living.Widget(family, slope, 0, "clear").layout
        (x0, _), (x1, _) = layout.ground_point(0), layout.ground_point(1)
        return min(max((STANDS[family] * points[0] - x0) / (x1 - x0), 0), 1)

    def _still(self) -> Image.Image:
        """The bay, the sky's piece, the dunes, and the road's colours from the line he walks on down."""
        before, living.K = living.K, self.k                       # the renderer's own pixels a point
        try:
            widget = living.Widget(self.family, self.slope, self.widget.u, self.weather, self.night, self.age, knows_road=self.known)
            picture = Image.new("RGBA", widget.size, (0, 0, 0, 255))
            widget.layer(picture, "bay")
            widget.draw_piece(picture)
            widget.layer(picture, "dunes")
        finally:
            living.K = before
        high = picture.height
        rows = (np.arange(high)[:, None] + 0.5 - self._line(np.arange(picture.width) + 0.5)[None]) * POINT / self.k + strip.LINE
        stops = strip.below(self.light)
        at = [strip.ground_bake.AWAY[0] + strip.ground_bake.STOP * n for n in range(len(stops))]
        colours = np.stack([np.interp(rows, at, [stop[c] for stop in stops]) for c in range(3)], axis=-1)
        pixels = np.asarray(picture).copy()
        share = np.clip(rows - strip.LINE + 0.5, 0, 1)[..., None]
        pixels[..., :3] = np.rint(pixels[..., :3] * (1 - share) + colours * share)
        return Image.fromarray(pixels, "RGBA")

    def _line(self, x: np.ndarray) -> np.ndarray:
        """The height of the line he walks on at the columns `x`."""
        return self.foot[1] + self.fall * (x - self.foot[0])

    def picture(self, place: int, speed: int, people: list[tuple[str, score.Shot, float]], strip_of: str | None = None) -> Image.Image:
        """One moment: the ground at `place`, running at `speed` px a tenth, and the people, the last in front: whose picture, which, and how far along
        the road from the place he always stands at (px)."""
        made, people = self.still.copy(), [one for one in people if one[1] != score.NOBODY]
        self.lay_ground(made, strip_of or self.age, place, speed)
        for age, _, x in people:
            self.lay_pool(made, age, x)
        for age, shot, x in people:
            self.lay_person(made, age, shot, x)
        return made

    def lay_ground(self, picture: Image.Image, age: str, place: int, speed: int) -> None:
        """The strip with the pixel `place` of it at the widget's left edge."""
        over = 0 if not speed or self.moving == "sharp" else strip.reach(age, speed if self.moving == "soft" else 99)
        art, scale = _ground(age, self.light, over, self.fine), strip.SOFT_SCALE * self.fine
        down = scale / self.k                                     # the strip's pixels for one of the picture
        wide = int(np.ceil(self.size[0] * down)) + 3
        first = place * scale / POINT
        tile = art[:, np.arange(int(first), int(first) + wide) % art.shape[1]]
        sheet = Image.fromarray(tile, "RGBa")
        top = strip.LINE * self.k / POINT - self.foot[1] + self.fall * self.foot[0]
        picture.alpha_composite(sheet.transform(self.size, Image.AFFINE, (down, 0, first - int(first), -self.fall * down, down, top * down),
                                                Image.BICUBIC).convert("RGBA"))

    def lay_pool(self, picture: Image.Image, age: str, x: float) -> None:
        """His pool of shadow, where he stands."""
        sheet = self._pool(age)
        if sheet is not None:
            right, down = round(x * self.fine), round(x * self.fine * self.fall)
            moved = Image.new("RGBA", picture.size)
            moved.paste(sheet, (right, down))
            picture.alpha_composite(moved)

    @lru_cache(None)
    def _pool(self, age: str) -> Image.Image | None:
        given = pools(self.export)
        if given is None or not self.known:
            return None
        before, living.K = living.K, self.k
        try:
            widget = living.Widget(self.family, self.slope, self.widget.u, self.weather, self.night, age)
            sheet = Image.new("RGBA", self.size)
            widget.draw_pool(sheet, given)
            return sheet
        finally:
            living.K = before

    def bend(self, age: str, x: float = 0) -> tuple[float, tuple[float, float]]:
        """How tall he stands in the picture, and where (px)."""
        return living.TALL[age] * self.unit, (self.foot[0] + x * self.fine, self.foot[1] + x * self.fine * self.fall)

    def lay_person(self, picture: Image.Image, age: str, shot: score.Shot, x: float = 0) -> None:
        """Him: the drawing with its ground point `shot.offset` px beside his place, bent to the road about that place."""
        drawn, ground = _drawn(shot.pack, shot.frame)
        tall, foot = self.bend(age, x)
        scale = self.unit / life.PACK_PX_PER_UNIT
        origin = (ground.x - shot.offset * self.fine / scale, ground.y)
        back = living.bend(self.fall, tall, foot, scale, origin)
        picture.alpha_composite(drawn.transform(self.size, Image.PERSPECTIVE, back, Image.BICUBIC).convert("RGBA"))


    @lru_cache(None)
    def hair(self, age: str, seated: bool = False) -> tuple[float, float]:
        """The middle of his hair and its highest point, px, over all he shows while he walks and stands, or where he sits."""
        shelf, tops = score.library(age), []
        for shot in (shelf.rest("seat"),) if seated else (*shelf.clip("walk").shots, shelf.rest("stand")):
            sheet = Image.new("RGBA", self.size)
            self.lay_person(sheet, age, shot)
            inked = np.asarray(sheet.getchannel("A")) > 127
            tops.append(np.where(inked.any(axis=0), inked.argmax(axis=0), np.inf))
        over = np.min(tops, axis=0)
        near = np.flatnonzero(over <= over.min() + STROKES["hair"] * (self.foot[1] - over.min()))
        return (near.min() + near.max() + 1) / 2, float(over.min())

    def lay_strokes(self, picture: Image.Image, age: str, shown: float, seated: bool = False) -> None:
        """The three pencil strokes over him, `shown` from 0 to 1."""
        x, top = self.hair(age, seated)
        by = self.size[1] / 170
        fine = 4                                                          # drawn four times as large: Pillow's lines have hard edges
        box = (round(x - 30 * by), round(top - 30 * by), round(x + 30 * by), round(top + 10 * by))
        sheet = Image.new("L", ((box[2] - box[0]) * fine, (box[3] - box[1]) * fine))
        pen, thick = ImageDraw.Draw(sheet), STROKES["thick"] * by * fine
        for angle in STROKES["angles"]:
            right, up = math.sin(math.radians(angle)) * by, math.cos(math.radians(angle)) * by
            ends = [((x + right * far - box[0]) * fine, (top + STROKES["under"] * by - up * far - box[1]) * fine) for far in (STROKES["from"], STROKES["to"])]
            pen.line([*ends[0], *ends[1]], fill=255, width=round(thick))
            for ex, ey in ends:
                pen.ellipse((ex - thick / 2, ey - thick / 2, ex + thick / 2, ey + thick / 2), fill=255)
        ink = Image.new("RGBA", sheet.size, (*PENCIL[self.night], 255))
        ink.putalpha(sheet.point(lambda value: round(value * shown)))
        picture.alpha_composite(ink.convert("RGBa").resize((box[2] - box[0], box[3] - box[1]), Image.BOX).convert("RGBA"), box[:2])

    def lay_finger(self, picture: Image.Image, age: str, shown: float, wide: float = 1, seated: bool = False) -> None:
        """A fingertip on him, `shown` from 0 to 1, `wide` times its size."""
        x, top = self.hair(age, seated)
        y, radius, fine = top + 0.36 * (self.foot[1] - top), FINGER * self.k * wide, 3
        side = round(2 * radius) + 8
        sheet = Image.new("RGBA", (side * fine, side * fine))
        edge = 4 * fine
        ImageDraw.Draw(sheet).ellipse((edge, edge, side * fine - edge, side * fine - edge), fill=(255, 255, 255, round(150 * shown)),
                                      outline=(70, 60, 54, round(190 * shown)), width=round(0.9 * self.k * fine))
        picture.alpha_composite(sheet.convert("RGBa").resize((side, side), Image.BOX).convert("RGBA"), (round(x - side / 2), round(y - side / 2)))


@lru_cache(256)
def _drawn(pack: str, frame: int | str):
    """A drawing, premultiplied, and his ground point in it."""
    picture = life.Picture(pack, frame)
    return footing.drawings().frame(picture).convert("RGBa"), footing.drawings().ground(picture)


@lru_cache(None)
def _ground(age: str, light: str, over: float, fine: int) -> np.ndarray:
    return np.rint(np.clip(strip.soft(age, light, over, fine), 0, 1) * 255).astype(np.uint8)


def rounded(picture: Image.Image, k: int) -> Image.Image:
    """The corners a Home Screen gives a widget."""
    return _cut(picture, _corners(picture.size, k))


def _cut(picture: Image.Image, mask: Image.Image) -> Image.Image:
    made = picture.copy()
    made.putalpha(mask)
    return made


@lru_cache(None)
def _corners(size: tuple[int, int], k: int) -> Image.Image:
    mask = Image.new("L", (size[0] * 2, size[1] * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), CORNER * k * 2, fill=255)
    return mask.resize(size, Image.LANCZOS)


class Writer:
    """An mp4 at 30 frames a second from pictures at ten."""

    def __init__(self, path: Path, size: tuple[int, int]):
        self.path, self.count = path, 0
        self.pipe = subprocess.Popen(
            ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{size[0]}x{size[1]}", "-r", str(FPS), "-i", "-", "-r", "30",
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
