#!/usr/bin/env python3
"""The bake of the widget in which he lives (26 December 2026, docs/handoffs/living-widget.md, "The engine"): the clips of the table of his
life (drawn-minutes/life.json, read by life.py) as timer fonts, and the table the widget reads (drawn-clips.json).

**Pictures.** Every clip is drawn at one size, 0.21 tile pixels a figure unit (0.07 pt on a widget 170 pt high, three pixels a point), on one
grid of pixels round the ground point, with the same blue-noise threshold at the same place: one drawn picture has the same pixels in every
clip, so a clip's first and last picture are the very pictures its neighbours show. The alpha is binary, as every drawn clip's since 23 November
2026. The colours are a palette of 255 an age, made from the pictures of its loops and rests alone, so a new action changes no font there is
(`--true-colour` keeps the drawn colours; a picture is then nearly three times as large).

**Fonts.** Ten pictures a second. A clip of N frames shows the pictures 0 to N on at most twenty lanes; lane j opens for two frames round the
change from picture j to j + 1, again two seconds later from j + 20 to j + 21, and so on. A font turns the seconds of a timer into a picture;
a lane needs two values for each window, and several lanes read one font, each its own stretch of it, so each picture is stored about once
(`chain`). A font repeats its values after `every` seconds: 60; 30 for the stop and the setting off, which a minute may play twice, half a
minute apart, on the same lanes; 6 for a blink, so that four in a minute can run on the lanes of one. A loop's twenty lanes need all sixty
values (`loop_fonts`). The shutters are shared by every clip.

    python -I tools/widget-bake/clip_bake.py renew                           # after a new drawing: all of it, baked and in the widget
    python -I tools/widget-bake/clip_bake.py life                            # after a change of the scenes, answers or hours alone
    python -I tools/widget-bake/clip_bake.py bake --out RUN                  # everything that is drawn, checked (exit 1 on a fault)
    python -I tools/widget-bake/clip_bake.py bake --out RUN --only child.stretch,middle.stop      # some clips, to look at or to measure
    python -I tools/widget-bake/clip_bake.py pictures --out DIR              # the drawn frames 0 to N of every clip, for a sample page
    python -I tools/widget-bake/clip_bake.py install RUN                     # a whole run's fonts and table into the widget, and both Info.plists
    python -I tools/widget-bake/clip_bake.py installed RUN                   # the installed fonts are this run's, byte for byte

Needs numpy, Pillow and fontTools at the versions of bake.sh.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
import os
import re
import shutil
import sys
import tempfile
from dataclasses import dataclass, replace
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drawn_bake as db  # noqa: E402
import lanes  # noqa: E402
import life  # noqa: E402

FORMAT, VERSION = "longroad-drawn-clips", 1
TABLE = "drawn-clips.json"
PREFIX = "LRDrawnLife"
WIDGET = db.WIDGET

FPS = life.FPS
LANES = 20
#: The windows a lane can open in a minute, two seconds apart.
WINDOWS = 30
#: Tile pixels a figure unit, and a point of a widget 170 pt high (SceneLayoutMetrics.living: figureSize 0.401).
PX_PER_UNIT = 0.21
SCALE = 3
#: The drawn colours kept in a palette: one entry is "nothing here".
COLOURS = 255
#: A picture stored in a font may differ this much from the picture its neighbour shows and still be taken for the same drawing (mean of the
#: premultiplied levels over both pictures' ink, at the tile's size): the packs of drawn-actions are WebP.
SAME_DRAWING = 4.0
#: Seconds after which a clip's fonts repeat (60 for every other act).
EVERY = {"stop": 30, "start": 30, "doze": 30, "wake": 30, "blink": 6, "seatBlink": 6}
#: Clips that change only what lies inside the outline of the posture they begin and end in: the posture's held picture stays under them.
OVER = ("blink", "seatBlink", "doze", "wake")
#: The columns (tile px) in which the table says how high his ink comes (`tops`), for the sky's piece to keep clear of.
COLUMN = 6


# MARK: - The drawn frames

@dataclass(frozen=True)
class Ground:
    """A pack's scale and the ground point under the standing hip, in its frames' pixels."""

    px_per_unit: float
    x: float
    y: float


def ground_of(pack: str, root: Path = HERE) -> Ground:
    """From the pack's build.json, its parent's (a rest's blink) or, for the child's first loops, drawn-frames/loops.json."""
    folder = root / pack
    for place in (folder, folder.parent):
        if (place / "build.json").is_file():
            build = json.loads((place / "build.json").read_text(encoding="utf-8"))
            return Ground(build["pxPerUnit"], *map(float, build["originPx"]))
    entry = json.loads((folder.parent / "loops.json").read_text(encoding="utf-8"))["loops"][folder.name]
    return Ground(entry["pxPerUnit"], *map(float, entry["originPx"]))


class Drawings:
    """The drawn frames, each read once."""

    def __init__(self, root: Path = HERE):
        self.root = Path(root)
        self._frames: dict[life.Picture, Image.Image] = {}
        self._grounds: dict[str, Ground] = {}

    def path(self, picture: life.Picture) -> Path:
        found = life.frame_file(self.root / picture.pack, picture.frame)
        if found is None:
            raise FileNotFoundError(f"{picture.pack} has no picture {picture.frame}")
        return found

    def frame(self, picture: life.Picture) -> Image.Image:
        if picture not in self._frames:
            self._frames[picture] = Image.open(self.path(picture)).convert("RGBA")
        return self._frames[picture]

    def ground(self, picture: life.Picture) -> Ground:
        if picture.pack not in self._grounds:
            self._grounds[picture.pack] = ground_of(picture.pack, self.root)
        return self._grounds[picture.pack]


# MARK: - Tiles

@dataclass(frozen=True)
class Tile:
    """A clip's tile: its size and the ground point in it, whole pixels."""

    width: int
    height: int
    x: int
    y: int


def tile_of(clip: life.Clip, drawings: Drawings) -> Tile:
    """The smallest tile that holds all the ink of the clip's pictures with a clear pixel round it. A shutter's square is one em, the tile's
    height, so a wide tile is made as high as it is wide, the room above him."""
    left = top = math.inf
    right = bottom = -math.inf
    for picture in dict.fromkeys(clip.pictures):
        ground, box = drawings.ground(picture), drawings.frame(picture).getchannel("A").getbbox()
        factor = PX_PER_UNIT / ground.px_per_unit
        left, right = min(left, (box[0] - ground.x) * factor), max(right, (box[2] - ground.x) * factor)
        top, bottom = min(top, (box[1] - ground.y) * factor), max(bottom, (box[3] - ground.y) * factor)
    x0, y0, x1, y1 = math.floor(left) - 1, math.floor(top) - 1, math.ceil(right) + 1, math.ceil(bottom) + 1
    y0 = min(y0, y1 - (x1 - x0))
    return Tile(x1 - x0, y1 - y0, -x0, -y0)


def thresholds(tile: Tile) -> np.ndarray:
    """The blue-noise thresholds over the tile, laid out from the ground point, so that every clip meets the same one at the same place."""
    noise = db.dither_thresholds(64, 64)
    rows, columns = (np.arange(tile.height) - tile.y) % 64, (np.arange(tile.width) - tile.x) % 64
    return noise[rows][:, columns]


def paint(frame: Image.Image, ground: Ground, tile: Tile) -> tuple[np.ndarray, np.ndarray]:
    """The frame at the tile's size: its colours (float, 0 to 1) and where there is ink. Area averaging on premultiplied alpha, then the
    alpha made binary by the thresholds."""
    factor = PX_PER_UNIT / ground.px_per_unit
    side_w, side_h = tile.width / factor, tile.height / factor
    box = {"width": tile.width, "height": tile.height, "edge": max(tile.width, tile.height), "side": max(side_w, side_h),
           "sideW": side_w, "sideH": side_h, "left": ground.x - tile.x / factor, "top": ground.y - tile.y / factor}
    rgba = np.asarray(frame, np.float32) / 255
    alpha = rgba[..., 3]
    r, g, b, a = (db.scale_plane(plane, box) for plane in [rgba[..., c] * alpha for c in range(3)] + [alpha])
    ink = np.rint(np.clip(a, 0, 1) * 255) / 255 > thresholds(tile)
    colour = np.stack([r, g, b], axis=-1) / np.maximum(a, 1e-12)[..., None]
    return np.where(ink[..., None], np.clip(colour, 0, 1), 0), ink


def same(first: tuple[np.ndarray, np.ndarray], second: tuple[np.ndarray, np.ndarray]) -> float:
    """How far apart two painted pictures on one tile are: the mean difference of their premultiplied levels over both pictures' ink."""
    (a, a_ink), (b, b_ink) = first, second
    ink = a_ink | b_ink
    apart = np.abs(np.dstack([a * a_ink[..., None], a_ink]) - np.dstack([b * b_ink[..., None], b_ink]))
    return float(apart[ink].mean() * 255) if ink.any() else math.inf


def with_own_ends(clip: life.Clip, table: life.Life, drawings: Drawings) -> tuple[life.Clip, dict[str, float], list[str]]:
    """An act whose first and last picture are the very pictures of its postures, so that nothing changes where two clips meet; how far the
    pack's own ends were from them, and the faults."""
    if clip.kind != "act":
        return clip, {}, []
    pictures, joins, problems = list(clip.pictures), {}, []
    for index, posture in ((0, clip.start), (-1, clip.end)):
        held = table.clips.get(f"{clip.age}.{posture}")
        if held is None:
            problems.append(f"{clip.age} has no {posture}")
            continue
        own = held.pictures[0]
        if pictures[index] == own:
            continue
        both = replace(clip, pictures=(pictures[index], own))
        tile = tile_of(both, drawings)
        joins[posture] = same(*(paint(drawings.frame(p), drawings.ground(p), tile) for p in both.pictures))
        if joins[posture] > SAME_DRAWING:
            problems.append(f"picture {index} is not {posture}'s: {joins[posture]:.2f} levels apart")
        pictures[index] = own
    return replace(clip, pictures=tuple(pictures)), joins, problems


# MARK: - The palette

def palette_of(colours: np.ndarray) -> np.ndarray:
    """255 colours (0 to 255, float) for `colours` (n x 3, 8 bits), from Pillow's median cut and its own k-means, then settled on whole
    colours. Sorted by brightness, which changes nothing but makes the bake's order its own."""
    strip = Image.fromarray(colours[: len(colours) // 512 * 512].reshape(-1, 512, 3), "RGB")
    found = strip.quantize(COLOURS, method=Image.Quantize.MEDIANCUT, kmeans=4, dither=Image.Dither.NONE).getpalette()
    palette = np.unique(np.asarray(found[: 3 * COLOURS], dtype=np.uint8).reshape(-1, 3), axis=0)
    order = np.lexsort((palette[:, 2], palette[:, 1], palette[:, 0], palette.astype(int) @ [299, 587, 114]))
    return palette[order].astype(np.float32)


def nearest(colours: np.ndarray, palette: np.ndarray) -> np.ndarray:
    """The palette's entry nearest to each of `colours` (n x 3, 8 bits)."""
    unique, back = np.unique(colours, axis=0, return_inverse=True)
    index = np.empty(len(unique), dtype=np.uint8)
    for start in range(0, len(unique), 4096):
        part = unique[start:start + 4096].astype(np.float32)
        index[start:start + 4096] = ((part[:, None, :] - palette[None]) ** 2).sum(axis=2).argmin(axis=1)
    return index[back.reshape(-1)]


@dataclass(frozen=True)
class Drawn:
    """One picture as a font holds it: a PNG of its ink with its place in the tile, and what it looks like wherever it is laid."""

    png: bytes
    x: int
    y: int
    width: int
    height: int
    #: The pixels with their place from the ground point: equal for one picture in two clips, whatever their tiles.
    digest: str
    #: The same for the ink's outline alone.
    outline: str
    error: float

    @property
    def crop(self) -> tuple[bytes, int, int, int, int]:
        return self.png, self.x, self.y, self.width, self.height


def store(colour: np.ndarray, ink: np.ndarray, tile: Tile, palette: np.ndarray | None) -> Drawn:
    rows, columns = np.where(ink.any(axis=1))[0], np.where(ink.any(axis=0))[0]
    y0, y1, x0, x1 = rows[0], rows[-1] + 1, columns[0], columns[-1] + 1
    colour, ink = np.rint(colour[y0:y1, x0:x1] * 255).astype(np.uint8), ink[y0:y1, x0:x1]
    buffer, error = io.BytesIO(), 0.0
    if palette is None:
        pixels = np.dstack([colour, ink.astype(np.uint8) * 255])
        Image.fromarray(pixels, "RGBA").save(buffer, format="PNG", optimize=True)
    else:
        pixels = np.zeros(ink.shape, dtype=np.uint8)
        pixels[ink] = nearest(colour[ink], palette) + 1
        shown = palette[pixels[ink].astype(int) - 1]
        error = float(np.sqrt(((shown - colour[ink]) ** 2).mean()))
        image = Image.fromarray(pixels, "P")
        image.putpalette([0, 0, 0] + palette.astype(np.uint8).reshape(-1).tolist())
        image.save(buffer, format="PNG", optimize=True, transparency=0)
    place = f"@{x0 - tile.x},{y0 - tile.y},{x1 - x0},{y1 - y0}".encode()
    return Drawn(buffer.getvalue(), int(x0), int(y0), int(x1 - x0), int(y1 - y0), hashlib.sha256(pixels.tobytes() + place).hexdigest(),
                 hashlib.sha256(ink.tobytes() + place).hexdigest(), error)


# MARK: - What a font shows at each of its seconds

def windows(frames: int, lane: int) -> int:
    """How many windows lane `lane` of an act of `frames` frames opens."""
    return (frames - lane - 1) // LANES + 1


def chain(frames: int, every: int) -> tuple[list[list[int | None]], list[tuple[int, int]]]:
    """The fonts of an act of `frames` frames, each a list of `every` pictures (None: nothing), and for each lane its place: the font and the
    value at which it shows its first window's own picture, lane + 1. A lane of n windows reads 2 n values in a row: j, j + 1, j + 20,
    j + 21 ... Lanes with one window overlap by a picture and so run on in one chain."""
    count = min(frames, LANES)
    fonts: list[list[int | None]] = []
    places: list[tuple[int, int]] = []
    follows = False
    for lane in range(count):
        word = [lane + LANES * k + step for k in range(windows(frames, lane)) for step in (0, 1)]
        if len(word) > every:
            raise ValueError(f"{frames} frames do not fit into fonts that repeat every {every} seconds")
        overlap = 1 if follows and len(word) == 2 and len(fonts[-1]) < every else 0
        if not fonts or len(fonts[-1]) + len(word) - overlap > every:
            fonts.append([])
            overlap = 0
        places.append((len(fonts) - 1, len(fonts[-1]) - overlap + 1))
        fonts[-1].extend(word[overlap:])
        follows = len(word) == 2
    return [font + [None] * (every - len(font)) for font in fonts], places


def loop_fonts(frames: int) -> tuple[list[list[int]], list[tuple[int, int]]]:
    """The fonts of a loop of `frames` frames that goes round in step with the minute, sixty pictures each, and each lane's place. Lane i
    draws the changes to the frames i + 20 k: its font g = i mod G, G the greatest common divisor of 20 and the loop's length, shows for the
    value 2 k the picture g + 20 k and for 2 k - 1 the one before it."""
    shared = math.gcd(LANES, frames)
    fonts = [[(font + LANES * (value // 2)) % frames if value % 2 == 0 else (font - 1 + LANES * ((value + 1) // 2)) % frames
              for value in range(60)] for font in range(shared)]
    places = []
    for lane in range(LANES):
        font = lane % shared
        turns = next(k for k in range(frames) if (font + LANES * k) % frames == lane % frames)
        places.append((font, 2 * turns))
    return fonts, places


def camel(name: str) -> str:
    return name[0].upper() + name[1:]


# MARK: - The shutters

def shutters(folder: Path) -> dict:
    """The masks every lane takes its two from: `trains[n - 1]` shows its square for the values 0, 2 ... 2 (n - 1) and nothing for the rest of
    the minute, `twice[n - 1]` the same again half a minute later, `holds` for the values 0 to 29 and 0 to 14 with 30 to 44."""
    def pack(name: str, shows) -> dict:
        family = f"{PREFIX}{name}"
        path = folder / f"{family}-Regular.ttf"
        feature = db.ligature_feature(lambda s: "ligaturefull" if shows(s) else "ligatureempty")
        db.build_font(family, ["ligatureempty", "ligaturefull"], {"ligaturefull": db.square_glyph()}, feature, [], path)
        db.em_line(path)
        return {"font": f"{family}-Regular", "file": path.name}
    half = WINDOWS // 2
    return {
        "trains": [pack(f"Train{n}", lambda s, n=n: s % 2 == 0 and s < 2 * n) for n in range(1, WINDOWS + 1)],
        "twice": [pack(f"Train{n}Twice", lambda s, n=n: s % 2 == 0 and s % WINDOWS < 2 * n) for n in range(1, half + 1)],
        "holds": [pack("Hold30", lambda s: s < 30), pack("Hold15Twice", lambda s: s % 30 < 15)],
    }


# MARK: - A clip

class Bake:
    """One run: the palettes, the clips, the shutters, the table and the report."""

    def __init__(self, table: life.Life, drawings: Drawings, out: Path, true_colour: bool = False):
        self.life, self.drawings, self.out = table, drawings, Path(out)
        self.fonts = self.out / "Fonts"
        self.true_colour = true_colour
        self._palettes: dict[str, np.ndarray] = {}

    def palette(self, age: str) -> np.ndarray | None:
        """The age's 255 colours: of its loops and its rests, whatever acts there are; not of him asleep, whose shut eyes are a drawing of
        their own for the child, nor of him looking at a finger: a new drawing must not change every other font."""
        if self.true_colour:
            return None
        if age not in self._palettes:
            colours = []
            others = {"sleep", *self.life.table["looks"].values()}
            for clip in (c for c in self.life.clips.values() if c.age == age and c.kind != "act" and c.action not in others):
                tile = tile_of(clip, self.drawings)
                for picture in dict.fromkeys(clip.pictures):
                    colour, ink = paint(self.drawings.frame(picture), self.drawings.ground(picture), tile)
                    colours.append(np.rint(colour[ink] * 255).astype(np.uint8))
            self._palettes[age] = palette_of(np.concatenate(colours))
        return self._palettes[age]

    def posture(self, age: str, posture: str) -> life.Picture | None:
        clip = self.life.clips.get(f"{age}.{posture}")
        return clip.pictures[0] if clip else None

    def clip(self, clip: life.Clip) -> tuple[dict, dict]:
        """The clip's fonts, its entry in the table and its report."""
        clip, joins, problems = with_own_ends(clip, self.life, self.drawings)
        pictures = clip.pictures
        tile, palette = tile_of(clip, self.drawings), self.palette(clip.age)
        painted = {p: paint(self.drawings.frame(p), self.drawings.ground(p), tile) for p in dict.fromkeys(pictures)}
        drawn = {p: store(*painted[p], tile, palette) for p in painted}
        shown = [drawn[p] for p in pictures]

        rest = self.rest_under(clip, tile, palette)
        over = clip.action in OVER
        if over and rest is not None and any(d.outline != rest.outline for d in shown):
            problems.append("its outline is not its posture's, which stays under it")

        if clip.kind == "loop":
            plans, places = loop_fonts(clip.frames)
            every = 60
        elif clip.kind == "rest":
            plans, places, every = [[0] * 60], [(0, 0)], 60
        else:
            every = EVERY.get(clip.action, 60)
            plans, places = chain(clip.frames, every)
        self.fonts.mkdir(parents=True, exist_ok=True)
        names, files, size, stored = [], [], 0, 0
        for number, plan in enumerate(plans):
            family = f"{PREFIX}{camel(clip.age)}{camel(clip.action)}{number}"
            path = self.fonts / f"{family}-Regular.ttf"
            held = list(dict.fromkeys(shown[index].digest for index in plan if index is not None))
            crops = [next(d.crop for d in shown if d.digest == digest) for digest in held]
            glyphs = [None if index is None else held.index(shown[index].digest) for index in plan]
            size += db.build_sequence_font(family, crops, lambda s, g=glyphs: g[s % len(g)], tile.width, tile.height, path)
            stored += len(held)
            names.append(f"{family}-Regular")
            files.append(path.name)
            problems += self.read_back(path, [None if index is None else shown[index] for index in plan], names[-1])
        ink = np.any([i for _, i in painted.values()], axis=0)
        entry = {
            "kind": clip.kind, "from": clip.start, "to": clip.end, "frames": clip.frames, "road": list(clip.road),
            "widthPx": tile.width, "heightPx": tile.height, "originPx": [tile.x, tile.y], "fonts": names, "files": files,
            "lanes": [list(place) for place in places], "every": every, "tops": tops(ink, tile),
        }
        if over:
            entry["over"] = True
        soles = [int(np.where(i.any(axis=1))[0][-1]) + 1 - tile.y for _, i in painted.values()]
        report = {
            "pictures": len({d.digest for d in shown}), "stored": stored, "fonts": len(names), "bytes": size,
            "pngBytes": sum(len(d.png) for d in {d.digest: d for d in shown}.values()), "tile": [tile.width, tile.height],
            "colourError": round(max(d.error for d in shown), 2), "joins": {k: round(v, 2) for k, v in joins.items()},
            "solesPx": [min(soles), max(soles)], "ends": [shown[0].digest, shown[-1].digest], "problems": problems,
        }
        return entry, report

    def rest_under(self, clip: life.Clip, tile: Tile, palette: np.ndarray | None) -> Drawn | None:
        """The held picture an `OVER` clip plays on."""
        own = self.posture(clip.age, clip.start)
        if clip.action not in OVER or own is None:
            return None
        return store(*paint(self.drawings.frame(own), self.drawings.ground(own), tile), tile, palette)

    @staticmethod
    def read_back(path: Path, plan: list[Drawn | None], name: str) -> list[str]:
        """The font as the system reads it: every seconds pair draws the picture planned for it, and the font has the name the table says."""
        font = lanes.read_font(path)
        wrong = [value for value in range(60)
                 if font["seconds"][value] != (None if plan[value % len(plan)] is None
                                               else lanes.placed_picture_digest(plan[value % len(plan)].png, plan[value % len(plan)].x, plan[value % len(plan)].y))]
        return ([f"{path.name}: the values {wrong[:6]} draw another picture"] if wrong else []) + (
            [f"{path.name}: named {font['postScriptName']}"] if font["postScriptName"] != name else [])


def tops(ink: np.ndarray, tile: Tile) -> dict:
    """How high the ink of all the clip's pictures comes over the ground, in columns of `COLUMN` pixels from `from` on (from the ground
    point), in pixels: the room he takes, for whatever has to keep clear of him."""
    first = math.floor(-tile.x / COLUMN)
    last = math.ceil((tile.width - tile.x) / COLUMN)
    heights = []
    for column in range(first, last):
        part = ink[:, max(column * COLUMN + tile.x, 0):max((column + 1) * COLUMN + tile.x, 0)]
        rows = np.where(part.any(axis=1))[0] if part.size else []
        heights.append(max(int(tile.y - rows[0]), 0) if len(rows) else 0)
    while heights and heights[-1] == 0:
        heights.pop()
    while heights and heights[0] == 0:
        heights.pop(0)
        first += 1
    return {"from": first * COLUMN, "column": COLUMN, "heights": heights}


# MARK: - Commands

def chosen(table: life.Life, only: str | None, without: str | None) -> life.Life:
    """The table with only the clips named, and the loops and rests of their ages (the palette and the joins are theirs)."""
    if without:
        packs = tuple(without.split(","))
        for name in [n for n, c in table.clips.items() if any(p.pack.endswith(packs) for p in c.pictures)]:
            table.missing[name] = "left out of this run"
            del table.clips[name]
    if only:
        names = set(only.split(","))
        unknown = names - set(table.clips)
        if unknown:
            raise life.Fault([f"no drawn clip {name}" for name in sorted(unknown)])
    return table


def write_table(baked: dict[str, dict], masks: dict, table: life.Life) -> dict:
    """What the widget reads: the clips, the shutters, and of the life what these clips can play."""
    playable = life.Life(table.table, {name: table.clips[name] for name in baked})

    def played(rows: list[dict]) -> list[dict]:
        found = []
        for row in rows:
            ages = [age for age in row["ages"] if playable.answers(row, age)]
            if ages:
                found.append({key: value for key, value in {**row, "ages": ages}.items() if key not in ("what", "looks")})
        return found

    return {
        "format": FORMAT, "version": VERSION, "fps": FPS,
        "note": "Written by tools/widget-bake/clip_bake.py from tools/widget-bake/drawn-minutes/life.json: change that and bake again.",
        "pxPerUnit": PX_PER_UNIT, "scale": SCALE, **masks, "rests": table.table["rests"], "looks": table.table["looks"],
        "day": table.table["day"], "touch": table.table["touch"], "scenes": played(table.table["scenes"]), "answers": played(table.table["answers"]), "clips": baked,
    }


def dump(table: dict) -> str:
    """The table as JSON with one clip, scene and answer a line."""
    lines = []
    for key, value in table.items():
        if key in ("clips",):
            body = ",\n".join(f"  {json.dumps(name)}: {json.dumps(entry)}" for name, entry in value.items())
            lines.append(f" {json.dumps(key)}: {{\n{body}\n }}")
        elif key in ("scenes", "answers"):
            body = ",\n".join(f"  {json.dumps(entry)}" for entry in value)
            lines.append(f" {json.dumps(key)}: [\n{body}\n ]")
        else:
            lines.append(f" {json.dumps(key)}: {json.dumps(value)}")
    return "{\n" + ",\n".join(lines) + "\n}\n"


def cmd_bake(args) -> int:
    table = chosen(life.read(Path(args.table)), args.only, args.without)
    out = Path(args.out)
    if out.exists() and any(out.iterdir()) and not (out / TABLE).exists():
        print(f"clip-bake: {out} is not a run's folder", file=sys.stderr)
        return 2
    shutil.rmtree(out / "Fonts", ignore_errors=True)
    out.mkdir(parents=True, exist_ok=True)
    bake = Bake(table, Drawings(), out, args.true_colour)
    played = table.played()
    names = [n for n in table.clips if (n in args.only.split(",") if args.only else n in played)]
    baked, reports = {}, {}
    for name in names:
        baked[name], reports[name] = bake.clip(table.clips[name])
        report = reports[name]
        print(f"{name:18s} {report['pictures']:3d} pictures, stored {report['stored']:3d} in {report['fonts']:2d} fonts, {report['bytes']:9,d} bytes "
              f"({report['bytes'] / report['pictures']:7,.0f} each), tile {report['tile'][0]} x {report['tile'][1]}, colours off by "
              f"{report['colourError']}, joins {report['joins']}, soles {report['solesPx']}"
              + "".join(f"\n    FAULT {problem}" for problem in report["problems"]), flush=True)
    masks = shutters(out / "Fonts")
    (out / TABLE).write_text(dump(write_table(baked, masks, table)), encoding="utf-8")
    total = sum(path.stat().st_size for path in (out / "Fonts").glob("*.ttf"))
    faults = [f"{name}: {problem}" for name, report in reports.items() for problem in report["problems"]]
    if total > db.TOTAL_FONT_BYTES_CAP:
        faults.append(f"{total:,} bytes of fonts are over the cap of {db.TOTAL_FONT_BYTES_CAP:,}")
    (out / "report.json").write_text(json.dumps({"clips": reports, "bytes": total, "ok": not faults, "faults": faults,
                                                "missing": table.missing, "environment": db.environment()}, indent=1) + "\n", encoding="utf-8")
    pictures = sum(report["pictures"] for report in reports.values())
    print(f"clip-bake: {len(baked)} clips, {pictures} pictures, {len(list((out / 'Fonts').glob('*.ttf')))} fonts, {total:,} bytes "
          f"(cap {db.TOTAL_FONT_BYTES_CAP:,}); {len(table.missing)} clips not drawn, {len(set(table.clips) - played)} that nothing plays; "
          f"{len(faults)} faults")
    return 1 if faults else 0


def cmd_pictures(args) -> int:
    """The drawn frames 0 to N of every clip at the drawings' own scale, DIR/<age>.<clip>/NNN.png on one canvas a clip, and pictures.json:
    each clip's kind, postures, frames, road (figure units a frame), canvas and the ground point in it (px)."""
    table, drawings, out = life.read(Path(args.table)), Drawings(), Path(args.out)
    index, faults = {}, []
    for name, drawn in table.clips.items():
        clip, _, problems = with_own_ends(drawn, table, drawings)
        faults += [f"{name}: {problem}" for problem in problems]
        folder = out / name
        folder.mkdir(parents=True, exist_ok=True)
        boxes = []
        for picture in dict.fromkeys(clip.pictures):
            ground, box = drawings.ground(picture), drawings.frame(picture).getchannel("A").getbbox()
            x, y = round(ground.x), round(ground.y)
            boxes.append((box[0] - x, box[1] - y, box[2] - x, box[3] - y))
        x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
        x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
        for number, picture in enumerate(clip.pictures):
            ground = drawings.ground(picture)
            canvas = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
            canvas.paste(drawings.frame(picture), (-x0 - round(ground.x), -y0 - round(ground.y)))
            canvas.save(folder / f"{number:03d}.png")
        index[name] = {"kind": clip.kind, "from": clip.start, "to": clip.end, "frames": clip.frames, "pictures": len(clip.pictures),
                       "sizePx": [x1 - x0, y1 - y0], "originPx": [-x0, -y0], "pxPerUnit": life.PACK_PX_PER_UNIT, "road": list(clip.road)}
    (out / "pictures.json").write_text(json.dumps({"fps": FPS, "clips": index}, indent=1) + "\n", encoding="utf-8")
    print("\n".join(faults + [f"clip-bake: the pictures of {len(index)} clips in {out}; {len(faults)} faults"]))
    return 1 if faults else 0


def run_files(run: Path) -> list[str]:
    """Every font file a run's table names, each once."""
    table = json.loads((run / TABLE).read_text(encoding="utf-8"))
    files = [file for entry in table["clips"].values() for file in entry["files"]]
    return files + [mask["file"] for key in ("trains", "twice", "holds") for mask in table[key]]


def cmd_install(args) -> int:
    run, widget = Path(args.run), Path(args.widget)
    report = json.loads((run / "report.json").read_text(encoding="utf-8"))
    if not report["ok"]:
        print("clip-bake install: the run has faults; nothing installed")
        return 1
    files = run_files(run)
    staging = widget / ".clip-bake-install"
    shutil.rmtree(staging, ignore_errors=True)
    staging.mkdir()
    for source, name in [(run / "Fonts" / file, file) for file in files] + [(run / TABLE, TABLE)]:
        shutil.copyfile(source, staging / name)
    for old in widget.glob(f"{PREFIX}*.ttf"):
        if old.name not in files:
            old.unlink()
    for name in files + [TABLE]:
        os.replace(staging / name, widget / name)
    staging.rmdir()
    registered = write_plists(widget, Path(args.app))
    print(f"clip-bake install: {len(files)} fonts, {report['bytes']:,} bytes, and {TABLE} -> {widget}; "
          f"{len(registered)} fonts registered in the two {db.PLIST}s")
    return 0


def write_plists(widget: Path, app: Path) -> list[str]:
    """The Internal and Beta builds' Info.plists of the widget and of the app: the ones of the repository with every font of the widget's folder
    registered (`UIAppFonts`), so that a timer finds its pictures."""
    files = sorted((path.name for path in widget.glob("LRDrawn*.ttf")),
                   key=lambda name: [int(part) if part.isdigit() else part for part in re.split(r"(\d+)", name)])
    (widget / db.PLIST).write_bytes(db.prototype_plist(db.WIDGET.parent / "Info.plist", files))
    (app / db.PLIST).write_bytes(db.prototype_plist(db.APP / "Info.plist", files))
    return files


def cmd_renew(args) -> int:
    """Every clip whose drawings are there, baked and put into the widget: the one step after a new drawing."""
    with tempfile.TemporaryDirectory() as scratch:
        args.run = args.run or scratch
        args.out, args.only, args.without, args.true_colour = args.run, None, None, False
        return cmd_bake(args) or cmd_install(args)


def cmd_life(args) -> int:
    """The scenes, the answers, the blinks and the hours of the installed table written anew from the table of his life. The clips stay: a
    clip that is another one now, or a new one, needs `renew`."""
    table, path = life.read(Path(args.table)), Path(args.widget) / TABLE
    installed = json.loads(path.read_text(encoding="utf-8"))
    changed = [name for name, entry in installed["clips"].items() if name not in table.clips or (entry["from"], entry["to"], entry["frames"]) != (
        table.clips[name].start, table.clips[name].end, table.clips[name].frames)]
    if changed:
        print(f"clip-bake life: {', '.join(changed)}: not the clips of the table any more; renew", file=sys.stderr)
        return 1
    masks = {key: installed[key] for key in ("trains", "twice", "holds")}
    path.write_text(dump(write_table(installed["clips"], masks, table)), encoding="utf-8")
    new = sorted(table.played() - set(installed["clips"]))
    print(f"clip-bake life: {path} written anew" + (f"; drawn but not in it: {', '.join(new)}" if new else ""))
    return 0


def cmd_installed(args) -> int:
    run, widget = Path(args.run), Path(args.widget)
    files = run_files(run)
    differ = [f for f in files if not (widget / f).is_file() or (widget / f).read_bytes() != (run / "Fonts" / f).read_bytes()]
    if not (widget / TABLE).is_file() or (widget / TABLE).read_bytes() != (run / TABLE).read_bytes():
        differ.append(TABLE)
    extra = sorted(path.name for path in widget.glob(f"{PREFIX}*.ttf") if path.name not in files)
    print(f"clip-bake installed: {len(files)} fonts and {TABLE}: {len(differ)} differ {differ[:3]}, {len(extra)} not this run's {extra[:3]}")
    return 1 if differ or extra else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0], epilog="exit status: 0 done, 1 a fault or a difference, 2 usage")
    commands = parser.add_subparsers(dest="command", required=True)
    p = commands.add_parser("bake", help="the fonts, the table and the report")
    p.add_argument("--out", required=True)
    p.add_argument("--table", default=str(life.LIFE))
    p.add_argument("--only", metavar="CLIP,CLIP", help="only these clips")
    p.add_argument("--without", metavar="PACK,PACK", help="as if these packs were not there")
    p.add_argument("--true-colour", action="store_true", help="the drawn colours, not a palette of 256")
    p = commands.add_parser("pictures", help="the drawn frames 0 to N of every clip")
    p.add_argument("--out", required=True)
    p.add_argument("--table", default=str(life.LIFE))
    for command, text in (("install", "a run's fonts and table into the widget, and both Info.plists"),
                          ("installed", "the installed ones are this run's"), ("renew", "everything that is drawn, baked and installed"),
                          ("life", "the installed table's scenes, answers and hours written anew")):
        p = commands.add_parser(command, help=text)
        if command in ("install", "installed"):
            p.add_argument("run")
        if command == "renew":
            p.add_argument("--run", help="keep the run in this folder")
        if command in ("renew", "life"):
            p.add_argument("--table", default=str(life.LIFE))
        p.add_argument("--widget", default=str(WIDGET))
        p.add_argument("--app", default=str(db.APP))
    args = parser.parse_args()
    try:
        return {"bake": cmd_bake, "pictures": cmd_pictures, "install": cmd_install, "installed": cmd_installed, "renew": cmd_renew,
                "life": cmd_life}[args.command](args)
    except life.Fault as fault:
        print("\n".join(fault.faults), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
