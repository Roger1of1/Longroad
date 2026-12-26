#!/usr/bin/env python3
"""The ground that moves back under him in the Home Screen widget (26 December 2026; docs/handoffs/coast-widget.md, "The ground that
moves"; Roger: he must not look "在原地踏步", marching on the spot): a proof for one walk, the grown-up's, in one light, a clear
day, in the Internal build alone.

**The ground.** The path with the grass beside it is one strip, and one font holds it once, in five pieces. The font's rules turn
the last seconds pair of a timer's text into a place of the strip: a blank, some pieces, a blank, together always as wide. So the
text's right end stays where it is, and what the blanks differ by moves the strip. Twenty relay lanes show it, dated as the lanes
that play him (lanes.py): lane i draws the same font i steps further on, by an offset that never changes. The place of a seconds
value is the one of the frame a lane shows at it, so the ground runs on for a whole minute, in which the strip passes a whole
number of times, and the minute's last frame leads to its first.

**He** is baked again, in fonts of his own (the widget's other plays keep theirs): his second of walking is exactly the ground's ten
steps, and each frame is laid where the evenly moving ground needs it. His drawn steps are not even, the ground is, so he sways a
little forward and back and his planted shoe keeps its place on the ground (`slip`).

**One number sets the size of it all** (`PX_PER_UNIT`): his tiles, the ground's step, the strip's length and height. To change it,
change that line, then `bake` and `install`; the widget reads the rest from the table.

    P=<bake.sh's python>
    $P -I -B tools/widget-bake/ground_bake.py bake --out RUN   # the fonts, the table, the checks and report.json; exit 1 on a breach
    $P -I -B tools/widget-bake/ground_bake.py install RUN      # into Widget/DrawnGround/, with the Internal build's two Info.plists
    $P -I -B tools/widget-bake/ground_bake.py check            # what is installed, read back as a phone reads it

`check` needs no pinned versions: it reads the fonts, it makes none. ground_film.py beside this file draws the video of it.
"""
from __future__ import annotations

import argparse
import base64
import ctypes
import ctypes.util
import hashlib
import io
import json
import math
import re
import shutil
import sys
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path[:0] = [str(HERE), str(ROOT / "tools" / "coast"), str(ROOT / "tools" / "drawn-home")]
import drawn_bake as db  # noqa: E402  (sets SOURCE_DATE_EPOCH before fontTools reads it)
import bake as coast  # noqa: E402  (tools/coast: the still coast's strips)
import lanes  # noqa: E402
import road  # noqa: E402  (tools/drawn-home: how far the ground passes under his steps)

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

FPS, SECONDS = db.SEQUENCE_FPS, db.LOOP_SECONDS
LANES, MINUTE = FPS * SECONDS, 60 * FPS             # MINUTE: in frames
WALK, WALK_GAIT = "middle.walk", road.Gait(near=14, pace=15.6)      # as tools/drawn-home/pack.py measures it


def walk_entry() -> dict:
    """The grown-up's walk as `drawn-ages/ages.json` names it: its drawings, their pixels a figure unit, their ground point."""
    return db.read_ages(db.AGE_FRAMES)[0][WALK]


def walk_road() -> list[float]:
    """How far the ground passes under each of its drawings (their pixels), as the scene Home plays it."""
    return json.loads(db.APP_TABLE.read_text(encoding="utf-8"))["clips"][WALK]["road"]


# How large he is drawn, in pixels a figure unit, three pixels to a point on a widget 170 pt high: 0.6 of its height (the lead,
# 26 December 2026). LARGER: against the widget's other plays; the coast behind him is as much larger.
PX_PER_UNIT = 0.21
LARGER = PX_PER_UNIT / db.reference_px_per_unit(db.SCALE)
# The ground's step a frame. Whole pixels, so that every frame lies on whole pixels and the strip's hard edge stays hard.
STEP = round(sum(walk_road()) / walk_entry()["pxPerUnit"] * PX_PER_UNIT / FPS)
# The strip is cut into pieces, so that a line of text need not hold it twice over. Its length: the least that is wider than the
# widest medium widget (348 x 157 pt), so that nothing is in sight twice, whole steps to a piece, and goes into a minute's way.
PIECES = 5
WIDEST = math.ceil(348 / 157 * 170 * db.SCALE)
ROUND = next(steps for steps in range(PIECES, MINUTE + 1, PIECES) if MINUTE % steps == 0 and steps * STEP >= WIDEST)
LENGTH, PIECE = STEP * ROUND, STEP * ROUND // PIECES
# The pieces of a line: as many as cover the widest widget at every place and in every lane's window (`widest`).
SHOWN = math.ceil((WIDEST + PIECE - STEP + (LANES - 1) * STEP) / PIECE)
# Rows. The walking line lies LINE under the strip's top, where it lies in the still path; UNDER is what is left of the medium
# widget under that line on a level road, and as much as keeps its 60 texts within the layers of the widget's longest sequence.
COAST = coast.WIDGET_PIXELS * LARGER                # pixels a unit of the coast
LINE = -coast.WIDGET_LAYERS["path"]["edge"] * COAST
UNDER = 77
HEIGHT = round(LINE) + UNDER
# From FOOT's first row to its last the grass goes over to the one colour that runs on below, and within AWAY the strip itself ends,
# dithered, over that same colour. Above EDGE the alpha is drawn together about its middle first (FIRM): the thin blades stay lines,
# and the paint's faint stains do not turn into single dots.
FOOT, AWAY, EDGE, FIRM = (HEIGHT - 40, HEIGHT - 4), (HEIGHT - 12, HEIGHT), round(LINE) + 10, (0.35, 0.65)
# A lane is cut to its two frames by shutters as wide as the widget: one for the small size, one for the medium.
SHUTTERS = {"small": 516, "medium": 1140}
SIZES = {"small": (170, 170), "medium": (364, 170)}

NAME = ("middle", "walkGround")
PREFIX = "LRGround"
TABLE = "drawn-ground.json"
FOLDER = ROOT / "Widget" / "DrawnGround"
PLIST = "Info-Internal.plist"
# His lanes' shutter is the one his other plays have.
PULSE = db.WIDGET / f"{db.pulse_family(SECONDS)}-Regular.ttf"
SLOPES = ("go", "steady", "care", "recover")
MOST_SLIP = 0.4                                     # pt: what his planted shoe may move on the ground


# MARK: - The strip

class Strip(NamedTuple):
    """The path and the grass as one picture: its pixels (RGBA, every alpha 0 or 255), the same as numbers of one palette, and the
    colour that runs on below."""

    pixels: np.ndarray
    numbers: np.ndarray
    palette: list[int]
    below: tuple[int, int, int]


def eased(first: float, last: float) -> np.ndarray:
    """0 above the row `first`, 1 under `last`, and an even going over between them, for every row of the strip."""
    share = np.clip((np.arange(HEIGHT) + 0.5 - first) / (last - first), 0, 1)
    return (share * share * (3 - 2 * share))[:, None, None]


def painted_strip() -> tuple[np.ndarray, np.ndarray]:
    """The strip before its alpha is made hard, straight colours and alpha (0..1), and the colour below. The still coast's own path
    and grass of a clear day (tools/coast/bake.py), each drawn as long as the strip, so each still joins itself."""
    path, _ = coast.widget_strip("path", coast.lights_of("path")["clear"], COAST, LENGTH)
    grass, deep = coast.widget_strip("bank", coast.lights_of("bank", coast.widget_grass(coast.painted("bank")))["clear"], COAST, LENGTH)
    below = np.round(deep.mean(axis=0) * 255) / 255
    down = round(LINE + coast.WIDGET_LAYERS["bank"]["edge"] * COAST)
    art = np.zeros((HEIGHT, LENGTH, 4))
    art[:len(path)] = path
    under, over = coast.premultiplied(art[down:]), coast.premultiplied(grass[:HEIGHT - down])
    art[down:] = coast.straight(over + under * (1 - over[..., 3:]))
    low = eased(*FOOT)
    art[..., :3] = art[..., :3] * (1 - low) + below * low
    art[:EDGE, :, 3] = np.clip((art[:EDGE, :, 3] - FIRM[0]) / (FIRM[1] - FIRM[0]), 0, 1)
    art[..., 3:] *= 1 - eased(*AWAY)
    return art, below


def hard(art: np.ndarray) -> np.ndarray:
    """`art` with every alpha 0 or 255, by the blue noise his tiles are dithered with, and no colour where nothing is drawn."""
    drawn = db.dither_alpha(np.rint(art[..., 3] * 255) / 255)[..., None]
    return np.concatenate([np.rint(np.clip(art[..., :3], 0, 1) * 255) * drawn, drawn * 255], axis=-1).astype(np.uint8)


def in_colours(pixels: np.ndarray, below: tuple[int, int, int]) -> tuple[np.ndarray, list[int]]:
    """The strip in 256 numbers: 0 nothing, 255 exactly the colour below, and 254 chosen over its own colours (Pillow's maximum
    coverage, which holds the grass's few light tips as well as the sand)."""
    drawn = pixels[..., 3] > 0
    chosen = Image.fromarray(pixels[..., :3][drawn][None], "RGB").quantize(254, method=Image.Quantize.MAXCOVERAGE, kmeans=3)
    colours = np.array(chosen.getpalette()[:254 * 3] + list(below)).reshape(-1, 3)
    numbers = np.zeros(pixels.shape[:2], np.uint8)
    for row in range(len(pixels)):
        apart = ((pixels[row, :, None, :3].astype(int) - colours[None]) ** 2).sum(axis=-1)
        numbers[row] = np.where(drawn[row], apart.argmin(axis=-1) + 1, 0)
    return numbers, [0, 0, 0] + [int(value) for value in colours.ravel()]


def make_strip() -> Strip:
    art, below = painted_strip()
    plain = tuple(int(round(value * 255)) for value in below)
    pixels = hard(art)
    numbers, palette = in_colours(pixels, plain)
    drawn = np.array(palette).reshape(-1, 3)[numbers]
    return Strip(np.concatenate([drawn, pixels[..., 3:]], axis=-1).astype(np.uint8), numbers, palette, plain)


def png(image: Image.Image, **more) -> bytes:
    data = io.BytesIO()
    image.save(data, "PNG", optimize=True, **more)
    return data.getvalue()


def numbered(numbers: np.ndarray, palette: list[int]) -> bytes:
    """A picture in the strip's colours as a PNG, number 0 clear."""
    image = Image.fromarray(numbers, "P")
    image.putpalette(palette)
    return png(image, transparency=0)


def pieces(strip: Strip) -> list[bytes]:
    """The strip's pieces, left to right, each a pixel wider than its place: where the widget is not drawn pixel for pixel, no seam
    shows between two of them."""
    return [numbered(strip.numbers.take(range(at, at + PIECE + 1), axis=1, mode="wrap"), strip.palette) for at in range(0, LENGTH, PIECE)]


def measured(strip: Strip) -> dict:
    """What the strip weighs as one PNG: in true colour, in its palette, and at two pixels a point (bytes)."""
    art, _ = painted_strip()
    small = coast.straight(np.stack([
        np.asarray(Image.fromarray(plane.astype(np.float32), "F").resize((LENGTH * 2 // 3, HEIGHT * 2 // 3), Image.BOX), float)
        for plane in np.moveaxis(coast.premultiplied(art), -1, 0)], -1))
    drawn = strip.pixels[..., 3] > 0
    return {"trueColour": len(png(Image.fromarray(hard(art), "RGBA"))), "palette256": len(numbered(strip.numbers, strip.palette)),
            "twoPixelsAPoint": len(png(Image.fromarray(hard(small), "RGBA"))),
            "paletteError": round(float(np.abs(strip.pixels[..., :3].astype(int) - hard(art)[..., :3])[drawn].mean()), 2)}


# MARK: - The fonts

def place(value: int) -> int:
    """The strip's place at the left edge of lane 0's window while its timer shows the seconds `value`, in steps. An even value is
    shown at the start of its second, by the frame that begins there; an odd one at its end, by the frame before the next even one."""
    frame = value * FPS + (FPS - 1 if value % SECONDS else 0)
    return frame % ROUND


def glyphs_of(value: int) -> list[str]:
    """The glyphs a seconds value is drawn with: a blank, the pieces from the one its place lies in, a blank (none of width 0)."""
    first, into = divmod(place(value) * STEP, PIECE)
    shown = [f"p{(first + n) % PIECES}" for n in range(SHOWN)]
    return [f"b{PIECE - into}", *shown] + ([f"b{into}"] if into else [])


def rules(drawn: dict[int, list[str]]) -> str:
    """The font's rules. Only the last pair of the text counts: a pair followed by a colon or a digit is hours or minutes. The pair
    becomes one glyph, and that glyph the ones it is `drawn` with."""
    digits = db.DIGIT_NAMES
    pairs = "\n".join(f"    sub {digits[v // 10]} {digits[v % 10]} by v{v:02d};" for v in range(60))
    places = "\n".join(f"    sub v{v:02d} by {' '.join(glyphs)};" for v, glyphs in sorted(drawn.items()))
    tens, ones = " ".join(digits[:6]), " ".join(digits)
    return (f"lookup PAIR {{\n{pairs}\n}} PAIR;\n"
            f"feature liga {{\n"
            f"  lookup LAST {{\n    ignore sub [{tens}]' [{ones}]' [{ones} colon];\n    sub [{tens}]' lookup PAIR [{ones}]';\n  }} LAST;\n"
            f"  lookup PLACES {{\n{places}\n  }} PLACES;\n"
            f"}} liga;\n")


def build(family: str, widths: dict[str, int], drawn: dict[int, list[str]], path: Path, pictures: dict[str, bytes] | None = None,
          square: str | None = None) -> dict:
    """A font whose em is the strip's height, so a unit is a pixel: the glyphs in `widths` (name to advance), each blank but the
    `pictures` (OT-SVG, as his fonts hold theirs) and the `square` (an outline as wide as its advance). Everything else in the text, the
    digits before the last pair and the colons, is blank and a unit wide."""
    from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from fontTools.ttLib.tables.S_V_G_ import table_S_V_G_

    def outline(name: str):
        pen = TTGlyphPen(None)
        if name == square:
            pen.moveTo((0, 0))
            for corner in ((widths[name], 0), (widths[name], HEIGHT), (0, HEIGHT)):
                pen.lineTo(corner)
            pen.closePath()
        return pen.glyph()

    order = [*db.BASE_GLYPHS, *(f"v{value:02d}" for value in range(60)), *widths]
    builder = FontBuilder(HEIGHT, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap({0x20: "space", 0xA0: "space", 0x3A: "colon", **{0x30 + n: name for n, name in enumerate(db.DIGIT_NAMES)}})
    builder.setupGlyf({name: outline(name) for name in order})
    builder.setupHorizontalMetrics({name: (widths.get(name, 1), 0) for name in order})
    builder.setupHorizontalHeader(ascent=HEIGHT, descent=0, lineGap=0)
    builder.setupNameTable({"familyName": family, "styleName": "Regular", "psName": f"{family}-Regular",
                            "fullName": f"{family} Regular", "version": "1.0"})
    builder.setupOS2(sTypoAscender=HEIGHT, sTypoDescender=0, sTypoLineGap=0, usWinAscent=HEIGHT, usWinDescent=0)
    builder.setupPost()
    addOpenTypeFeaturesFromString(builder.font, rules(drawn))
    if pictures:
        table = table_S_V_G_()
        table.docList = []
        for name, data in sorted(pictures.items()):
            number = builder.font.getGlyphID(name)
            width, height = Image.open(io.BytesIO(data)).size
            table.docList.append((
                f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{width}" height="{height}" '
                f'id="glyph{number}"><g transform="translate(0 -{HEIGHT})"><image x="0" y="0" width="{width}" height="{height}" '
                f'xlink:href="data:image/png;base64,{base64.b64encode(data).decode("ascii")}"/></g></svg>', number, number))
        builder.font["SVG "] = table
    builder.save(path)
    return {"file": path.name, "font": f"{family}-Regular", "bytes": path.stat().st_size}


def build_ground(strip: Strip, folder: Path) -> dict:
    """The strip's font."""
    blanks = {f"b{width}": width for width in range(STEP, PIECE + 1, STEP)}
    pictures = {f"p{n}": data for n, data in enumerate(pieces(strip))}
    drawn = {value: glyphs_of(value) for value in range(60)}
    family = f"{PREFIX}Strip"
    return build(family, blanks | {name: PIECE for name in pictures}, drawn, folder / f"{family}-Regular.ttf", pictures)


def build_shutter(size: str, folder: Path) -> dict:
    """A shutter of the ground's lanes: a square as wide as the widget of that size at the seconds values 0 mod SECONDS."""
    width, family = SHUTTERS[size], f"{PREFIX}Pulse{size.capitalize()}"
    drawn = {value: ["blank" if value % SECONDS else "open"] for value in range(60)}
    made = build(family, {"blank": width, "open": width}, drawn, folder / f"{family}-Regular.ttf", square="open")
    return made | {"widthPx": width}


# MARK: - Him

class Walk(NamedTuple):
    """His second of walking over the evenly moving ground: a tile a frame (and the same before its alpha is made hard), the ground
    point in it, how many pixels a figure unit is drawn with, how far each frame is laid ahead of its drawn place (pixels), and the
    drawings."""

    tiles: list[Image.Image]
    smooth: list[Image.Image]
    origin: tuple[float, float]
    scale: float
    ahead: list[float]
    paths: list[Path]


def make_walk(sways: bool = True) -> Walk:
    """`sways`: laid for the ground that moves; else each frame where it is drawn, as over a ground that stands still."""
    entry, way = walk_entry(), walk_road()
    every = len(entry["paths"]) // FPS
    paths = entry["paths"][::every]
    frames = [Image.open(path).convert("RGBA") for path in paths]
    # His drawn second is ten steps of the ground.
    factor = STEP * FPS / sum(way)
    ahead = [sum(way[:every * n]) * factor - STEP * n if sways else 0.0 for n in range(FPS)]
    boxes = [frame.getchannel("A").getbbox() for frame in frames]
    left = min(box[0] + on / factor for box, on in zip(boxes, ahead))
    right = max(box[2] + on / factor for box, on in zip(boxes, ahead))
    top, bottom = min(box[1] for box in boxes), max(box[3] for box in boxes)
    pad = db.CATALOG["checks"]["tileMarginPx"] + 1 + db.RESAMPLE_REACH
    width, height = math.ceil((right - left) * factor) + 2 * pad, math.ceil((bottom - top) * factor) + 2 * pad
    wide, high = width / factor, height / factor
    corner = ((left + right - wide) / 2, (top + bottom - high) / 2)

    def laid(frame: Image.Image, on: float, dither: bool) -> Image.Image:
        return db.resample(frame, {"width": width, "height": height, "edge": height, "side": high, "sideW": wide, "sideH": high,
                                   "left": corner[0] - on / factor, "top": corner[1], "factor": factor}, dither=dither)

    x, y = entry["originPx"]
    return Walk([laid(frame, on, True) for frame, on in zip(frames, ahead)], [laid(frame, on, False) for frame, on in zip(frames, ahead)],
                ((x - corner[0]) * factor, (y - corner[1]) * factor), factor * entry["pxPerUnit"], ahead, paths)


def leaning(tile: Image.Image, fall: float, pivot: float, room: int) -> np.ndarray:
    """The tile's alpha (0..1) as the widget lays it on a road that falls `fall` to the right for each pixel across: bent up or down
    about its ground point, `room` clear pixels added on every side."""
    sheet = Image.new("L", (tile.width + 2 * room, tile.height + 2 * room))
    sheet.paste(tile.getchannel("A"), (room, room))
    return np.asarray(sheet.transform(sheet.size, Image.AFFINE, (1, 0, 0, -fall, 1, fall * (pivot + room)), Image.BILINEAR), float) / 255


def planted(walk: Walk) -> tuple[list[list[int]], list[float]]:
    """The frames in which each of his shoes stands flat on the ground, and how far it moves on it meanwhile by the drawings (pixels):
    each stance's places against the road they were measured with (tools/drawn-home/road.py), at the frames played."""
    entry = walk_entry()
    drawings = [np.asarray(Image.open(path).convert("RGBA"), np.float32) for path in entry["paths"]]
    every, factor = len(drawings) // FPS, walk.scale / entry["pxPerUnit"]
    _, stances = road.measure(drawings, entry["originPx"][1], WALK_GAIT)
    frames, slips = [], []
    for stance in (one for one in stances if one.shoe):
        flat = [(stance.first + n, at) for n, (width, at) in enumerate(zip(stance.widths, stance.slips))
                if width >= road.FLAT * max(stance.widths) and (stance.first + n) % every == 0]
        frames.append([drawing // every % FPS for drawing, _ in flat])
        slips.append((max(at for _, at in flat) - min(at for _, at in flat)) * factor)
    return frames, slips


def heel(alpha: np.ndarray, line: float, fall: float, pivot: float, at: int, factor: float) -> float:
    """Where the back of a shoe's heel lies on a bent tile (pixels across), near the column `at`: where the paint begins, to a part of a
    pixel, over the rows a little above the ground line there (9 to 25 pixels of the drawings)."""
    columns = np.arange(at - round(14 * factor), at + round(18 * factor))
    ground = np.round(line + fall * (columns + 0.5 - pivot)).astype(int)
    rows = np.arange(-round(25 * factor), -round(9 * factor))
    band = alpha[ground[None] + rows[:, None], columns[None]].mean(axis=0)
    first = int(np.argmax(band >= 0.5))
    if first == 0:
        return math.nan                             # no edge there: he does not stand where the ground says
    return float(columns[first - 1] + 0.5 + (0.5 - band[first - 1]) / (band[first] - band[first - 1]))


def falls() -> dict[str, float]:
    """How far the road falls to the right on each slope of the widget (down a unit across): what bends him and the ground."""
    sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
    import render_widget_words as words
    return {slope: words.Widget("systemSmall", slope, 0.35, "sun", "grown").layout.figure_shear for slope in SLOPES}


def slip(walk: Walk) -> dict:
    """How far his planted shoe moves along the ground (points on a widget 170 pt high) while its sole is flat: by the drawings
    (`planted`), and by the baked tiles, the back of its heel at every frame against the ground's even steps, on every slope as the
    widget bends him. (The bend moves nothing across, so the slopes differ by the reading alone.)"""
    stances, drawn = planted(walk)
    factor, line, room = STEP * FPS / sum(walk_road()), round(walk.origin[1]), 40
    alphas = [np.asarray(tile.getchannel("A"), float) / 255 for tile in walk.tiles]
    places, most = {}, {}
    for name, fall in falls().items():
        sheets = [leaning(tile, fall, walk.origin[0], room) for tile in walk.tiles]
        places[name] = []
        for frames in stances:
            # Of the soles near the ground, the one that the next frame has a step further back.
            soles = [road.shoes(alphas[n], line, round(WALK_GAIT.near * factor)) for n in frames[:2]]
            back = min((abs((a[0] + a[1]) / 2 - STEP - (b[0] + b[1]) / 2), a[0]) for a in soles[0] for b in soles[1])[1]
            places[name].append([round((heel(sheets[n], line + room, fall, walk.origin[0] + room, room + back - STEP * k, factor)
                                        + STEP * k - room) / db.SCALE, 3) for k, n in enumerate(frames)])
        most[name] = round(max(max(stance) - min(stance) for stance in places[name]), 3)
    by_drawings = [round(value / db.SCALE, 3) for value in drawn]
    return {"byTheDrawingsPt": by_drawings, "byTheTilesPt": most, "allowedPt": MOST_SLIP, "plantedFrames": stances, "placesPt": places,
            "ok": len(stances) == 2 and all(value <= MOST_SLIP for value in [*by_drawings, *most.values()])}


# MARK: - The fonts read back

class Reading:
    """A font of the ground as a phone reads it: what stands in it for a seconds pair, and what that draws."""

    def __init__(self, path: Path):
        from fontTools.ttLib import TTFont
        font = TTFont(path)
        self.path, self.order = path, font.getGlyphOrder()
        self.em, self.name = font["head"].unitsPerEm, font["name"].getDebugName(6)
        self.advance = {name: width for name, (width, _) in font["hmtx"].metrics.items()}
        self.line = (font["hhea"].ascent, font["hhea"].descent, font["hhea"].lineGap, font["OS/2"].sTypoLineGap)
        glyf = font["glyf"]
        self.squares = {name: (glyf[name].xMin, glyf[name].yMin, glyf[name].xMax, glyf[name].yMax)
                        for name in self.order if getattr(glyf[name], "numberOfContours", 0)}
        self.pictures = {}
        for document in font["SVG "].docList if "SVG " in font else ():
            data = re.search(r"base64,([A-Za-z0-9+/=]+)", document.data).group(1)
            self.pictures[self.order[document.startGlyphID]] = np.asarray(Image.open(io.BytesIO(base64.b64decode(data))).convert("RGBA"))
        pairs, places = {}, {}
        for lookup in font["GSUB"].table.LookupList.Lookup:
            for table in lookup.SubTable:
                if lookup.LookupType == 4:
                    pairs |= {(first, one.Component[0]): one.LigGlyph for first, found in table.ligatures.items() for one in found}
                elif lookup.LookupType in (1, 2):   # one glyph for another (a shutter's), several for one (the strip's)
                    places |= {glyph: [by] if isinstance(by, str) else by for glyph, by in table.mapping.items()}
        digits = db.DIGIT_NAMES
        self.drawn = {value: list(places[pairs[digits[value // 10], digits[value % 10]]]) for value in range(60)}

    def width(self, value: int) -> int:
        return sum(self.advance[name] for name in self.drawn[value])

    def picture(self, value: int) -> np.ndarray:
        """What a seconds value draws, a pixel a unit, from the left end of its first glyph to the right end of its last."""
        sheet = np.zeros((self.em, self.width(value) + PIECE, 4), np.uint8)
        at = 0
        for name in self.drawn[value]:
            if name in self.pictures:
                drawn = self.pictures[name]
                here = sheet[:drawn.shape[0], at:at + drawn.shape[1]]
                here[:] = np.where(drawn[..., 3:] > 0, drawn, here)
            at += self.advance[name]
        return sheet[:, :at]


def window(lane: int) -> int:
    """Where lane `lane`'s window begins in a line of the ground (pixels from its left end)."""
    return PIECE + STEP * lane


def widest() -> int:
    """The widest window every lane covers at every seconds value (pixels)."""
    return SHOWN * PIECE - (PIECE - STEP) - (LANES - 1) * STEP


def check_places(font: Reading, strip: np.ndarray) -> dict:
    """The font's 60 seconds values against the strip: each line as wide as every other, and in each lane's window at each value exactly
    the strip as it lies at that lane's frame."""
    problems = []
    widths = {font.width(value) for value in range(60)}
    if len(widths) != 1:
        problems.append(f"lines of {sorted(widths)} pixels: the strip would jump")
    if font.em != HEIGHT or font.line != (HEIGHT, 0, 0, 0):
        problems.append(f"the line {font.line} is not one em of {HEIGHT} high")
    if min(font.advance.values()) < 0:
        problems.append("a glyph runs backwards")
    if widest() < WIDEST:
        problems.append(f"the lanes cover {widest()} pixels, the widest widget has {WIDEST}")
    twice = np.concatenate([strip] * (2 + widest() // LENGTH), axis=1)
    wrong = []
    for value in range(60):
        shown = font.picture(value)
        for lane in range(LANES):
            frame = value * FPS + lane + (FPS - 1 if value % SECONDS else 0)
            at = frame * STEP % LENGTH
            if not np.array_equal(shown[:, window(lane):window(lane) + widest()], twice[:, at:at + widest()]):
                wrong.append((value, lane))
    if wrong:
        problems.append(f"{len(wrong)} of {60 * LANES} windows do not show the strip at their frame, the first {wrong[:3]} (value, lane)")
    return {"windows": 60 * LANES, "linePx": sorted(widths), "widestWindowPx": widest(), "problems": problems, "ok": not problems}


def check_square(font: Reading, width: int) -> dict:
    """A shutter: at the seconds values 0 mod SECONDS a square the whole width and height, at the others nothing, in a line as wide."""
    problems = []
    for value in range(60):
        glyphs = font.drawn[value]
        squares = [font.squares[name] for name in glyphs if name in font.squares]
        if font.width(value) != width or squares != ([(0, 0, width, font.em)] if value % SECONDS == 0 else []):
            problems.append(f"value {value}: {glyphs}, {squares}")
    if font.em != HEIGHT or font.line != (HEIGHT, 0, 0, 0) or set(font.squares) & set(db.BASE_GLYPHS):
        problems.append("the line is not one em high, or a digit draws")
    return {"widthPx": width, "problems": problems[:4], "ok": not problems}


class Shaper:
    """HarfBuzz, where the machine has it (nothing is installed for this): what a text becomes in a font, glyph by glyph."""

    class Info(ctypes.Structure):
        _fields_ = [("glyph", ctypes.c_uint32), ("mask", ctypes.c_uint32), ("cluster", ctypes.c_uint32), ("rest", ctypes.c_uint32 * 2)]

    class Position(ctypes.Structure):
        _fields_ = [("advance", ctypes.c_int32), ("down", ctypes.c_int32), ("x", ctypes.c_int32), ("y", ctypes.c_int32),
                    ("rest", ctypes.c_uint32)]

    def __init__(self, path: Path, library: str):
        hb = self.hb = ctypes.CDLL(library)
        for name in ("hb_blob_create_from_file", "hb_face_create", "hb_font_create", "hb_buffer_create"):
            getattr(hb, name).restype = ctypes.c_void_p
        hb.hb_buffer_get_glyph_infos.restype = ctypes.POINTER(self.Info)
        hb.hb_buffer_get_glyph_positions.restype = ctypes.POINTER(self.Position)
        blob = ctypes.c_void_p(hb.hb_blob_create_from_file(str(path).encode()))
        self.font = ctypes.c_void_p(hb.hb_font_create(ctypes.c_void_p(hb.hb_face_create(blob, 0))))

    @staticmethod
    def library() -> str | None:
        return ctypes.util.find_library("harfbuzz")

    def shape(self, text: str) -> list[tuple[int, int, int]]:
        """Each glyph's number, its advance and its offset across, in the font's units."""
        hb, buffer, count = self.hb, ctypes.c_void_p(self.hb.hb_buffer_create()), ctypes.c_uint()
        hb.hb_buffer_add_utf8(buffer, text.encode(), -1, 0, -1)
        hb.hb_buffer_guess_segment_properties(buffer)
        hb.hb_shape(self.font, buffer, None, 0)
        infos, places = hb.hb_buffer_get_glyph_infos(buffer, ctypes.byref(count)), hb.hb_buffer_get_glyph_positions(buffer, None)
        found = [(infos[n].glyph, places[n].advance, places[n].x) for n in range(count.value)]
        hb.hb_buffer_destroy(buffer)
        return found


def check_shaping(font: Reading) -> dict:
    """Every text a timer shows (to 3 hours every second, to 50 every 7 s, to 1,000 every 997 s) and the stills' plain ones ("0:07"),
    shaped: what stands before the last pair is a unit a glyph and draws nothing, and the pair is its line's glyphs."""
    library = Shaper.library()
    if library is None:
        return {"shaper": "none on this machine: the rules were read, not run", "texts": 0, "problems": [], "ok": True}
    shaper = Shaper(font.path, library)
    seconds = [*range(3 * 3600 + 1), *range(3 * 3600 + 7, 50 * 3600 + 1, 7), *range(50 * 3600 + 997, 1000 * 3600 + 1, 997)]
    texts = {lanes.timer_text(elapsed) for elapsed in seconds} | {f"0:{value:02d}" for value in range(60)}
    base, wrong = set(db.BASE_GLYPHS), []
    for text in sorted(texts):
        value, shaped = int(text[-2:]), shaper.shape(text)
        names = [font.order[glyph] for glyph, _, _ in shaped]
        tail = len(font.drawn[value])
        if (names[-tail:] != font.drawn[value] or not set(names[:-tail]) <= base or any(x for _, _, x in shaped)
                or [across for _, across, _ in shaped] != [font.advance[name] for name in names]):
            wrong.append(text)
    problems = [f"{len(wrong)} texts are not shaped as meant: {wrong[:3]}"] if wrong else []
    return {"shaper": "HarfBuzz", "texts": len(texts), "problems": problems, "ok": not problems}


def ground_lanes(font: Reading, shutter: Reading, strip: np.ndarray, **more) -> dict:
    """The ground's twenty lanes played on its fonts at 1 ms steps as the bake plays a cycle's (`lanes.simulate_cycle`): two minutes on
    time, a minute with every change of every timer late by up to a frame, each on its own, and once more at half as much again."""
    starts = {strip.take(range(at * STEP, at * STEP + STEP), axis=1).tobytes(): at for at in range(ROUND)}
    steps = {value: starts[font.picture(value)[:, window(0):window(0) + STEP].tobytes()] for value in range(60)}
    names = [f"place {at}" for at in range(ROUND)]
    tables = [{"seconds": [names[(steps[value] + lane) % ROUND] for value in range(60)]} for lane in range(LANES)]
    plan = {"fps": FPS, "seconds": 60, "frames": MINUTE, "score": [frame % ROUND for frame in range(MINUTE)], "holds": [],
            "relays": [{"frame": lane, "font": lane, "value": 0} for lane in range(LANES)]}
    pulse = [any(name in shutter.squares for name in shutter.drawn[value]) for value in range(60)]
    return lanes.simulate_cycle(plan, tables, names, pulse, [False] * 60, **more)


def check_minute(strip: np.ndarray, width: int) -> dict:
    """Every frame of a minute against the one before it, the first against the last among them: the same ground, a step further on."""
    laid = np.concatenate([strip] * (2 + width // LENGTH), axis=1)

    def shown(frame: int) -> np.ndarray:
        at = frame % MINUTE * STEP % LENGTH
        return laid[:, at:at + width]
    wrong = [frame for frame in range(MINUTE) if not np.array_equal(shown(frame)[:, STEP:], shown(frame + 1)[:, :-STEP])]
    return {"frames": MINUTE, "stepPx": STEP, "stripsAMinute": MINUTE * STEP / LENGTH, "notAStepOn": wrong[:4], "ok": not wrong}


def check_strip(strip: np.ndarray) -> dict:
    """The strip's own joint, where its end meets its start: the step from its last column to its first is like the steps beside it. And
    its alpha is 0 or 255, whole from the path's middle to where its foot begins to end."""
    alpha = strip[..., 3]
    colours = strip[..., :3].astype(int) * (alpha[..., None] > 0)
    steps = np.abs(colours - np.roll(colours, 1, axis=1)).mean(axis=(0, 2))
    whole = np.flatnonzero((alpha == 255).all(axis=1))
    alphas = sorted(int(value) for value in np.unique(alpha))
    return {"jointStep": round(float(steps[0]), 2), "usualStep": round(float(np.median(steps)), 2),
            "largestStep": round(float(steps[1:].max()), 2), "alphas": alphas, "wholeRows": [int(whole[0]), int(whole[-1])],
            "ok": bool(steps[0] <= steps[1:].max() and alphas == [0, 255] and len(whole) == whole[-1] - whole[0] + 1
                       and whole[0] < LINE and whole[-1] >= AWAY[0] - 1)}


def layers() -> dict:
    """What the 60 texts of the ground take as layers, if the phone keeps each as large as its window (width x height x 9 pixels x 4 bytes
    x 60), and if it keeps whole lines of text, beside the same sums for the widget's longest sequence, which a phone has played (300
    texts of 130 x 244 pixels, their lines three to five ems long)."""
    found = {}
    line = (SHOWN + 1) * PIECE + 6
    for size, (wide, _) in SIZES.items():
        found[size] = {"windows": wide * db.SCALE * HEIGHT * 4 * 3 * LANES, "wholeLines": LANES * HEIGHT * 4 * (line + 2 * (SHUTTERS[size] + 6))}
    found["sequenceA"] = {"windows": 300 * 130 * 244 * 4, "wholeLines": [300 * ems * 130 * 244 * 4 for ems in (3, 5)]}
    return found


# MARK: - The bake

def table_of(walk: Walk, fonts: list[dict], digests: list[str], ground: dict, shutters: dict, strip: Strip) -> dict:
    """The widget's table: a play like any other of `drawn-loops.json`'s ages (WidgetCore's `DrawnFigureLoops`), with its ground."""
    pulse = f"{db.pulse_family(SECONDS)}-Regular"
    clip = {
        "fps": FPS, "seconds": SECONDS, "lanes": LANES, "frames": LANES, "sourceFps": db.FPS, "resampling": "drawn frames",
        "alpha": db.ALPHA, "scale": db.SCALE, "widthPx": walk.tiles[0].width, "heightPx": walk.tiles[0].height,
        "pxPerUnit": PX_PER_UNIT, "originPx": [round(value, 4) for value in walk.origin],
        "fonts": [font["postScriptName"] for font in fonts], "files": [font["file"] for font in fonts],
        "pulseFont": pulse, "pulseFile": f"{pulse}.ttf", "fontBytes": sum(font["bytes"] for font in fonts),
        "framesDigest": hashlib.sha256("".join(digests).encode()).hexdigest()[:16],
        "inputDigest": db.input_digest(walk.paths),
        "ground": {
            "font": ground["font"], "file": ground["file"],
            "shutters": [{"font": one["font"], "file": one["file"], "widthPx": one["widthPx"]} for one in shutters.values()],
            "heightPx": HEIGHT, "linePx": round(LINE, 4), "stepPx": STEP, "lengthPx": LENGTH, "piecePx": PIECE, "pieces": SHOWN,
            "below": "#%02x%02x%02x" % strip.below, "larger": round(LARGER, 6),
            "fontBytes": ground["bytes"] + sum(one["bytes"] for one in shutters.values()),
        },
    }
    age, action = NAME
    note = ("The ground that moves back under him, a proof (tools/widget-bake/ground_bake.py; docs/handoffs/coast-widget.md): one play for "
            "the Internal build's clip preview, never the day's own. Read as drawn-loops.json is and added to it.")
    return {"format": db.FORMAT, "version": db.VERSION, "note": note, "loops": {}, "ages": {age: {action: clip}}}


def files_of(table: dict) -> list[str]:
    """The fonts the table brings: his, the strip's and its shutters'. The pulse of his lanes is the other plays', in their table."""
    clip = table["ages"][NAME[0]][NAME[1]]
    return [*clip["files"], clip["ground"]["file"], *(one["file"] for one in clip["ground"]["shutters"])]


def read_back(folder: Path, table: dict) -> dict:
    """Everything that can be said of the fonts alone: the ground's places, shaping and lanes, his lanes, the bytes. The ground's lanes
    and his are both held to the frame of the same clock, so on time they show the same one at every moment."""
    clip = table["ages"][NAME[0]][NAME[1]]
    ground = clip["ground"]
    font = Reading(folder / ground["file"])
    shutters = {one["file"]: Reading(folder / one["file"]) for one in ground["shutters"]}
    strip = np.concatenate([font.pictures[f"p{n}"][:, :PIECE] for n in range(PIECES)], axis=1)
    checks = {"strip": check_strip(strip), "places": check_places(font, strip), "minute": check_minute(strip, widest()),
              "shaping": check_shaping(font)}
    for one in ground["shutters"]:
        size, shutter = f"{one['widthPx']}", shutters[one["file"]]
        checks[f"shutter {size}"] = check_square(shutter, one["widthPx"])
        checks[f"shutter {size} shaping"] = check_shaping(shutter)
        checks[f"lanes {size}"] = ground_lanes(font, shutter, strip)
    his = [lanes.read_font(folder / name) for name in clip["files"]]
    pictures = {digest: picture for name in clip["files"] for digest, picture in lanes.read_pictures(folder / name).items()}
    frames = [read["seconds"][0] for read in his]
    checks["his lanes"] = lanes.simulate_sequence(his, frames, FPS, SECONDS, lanes.read_pulse(PULSE), pictures=pictures)
    problems = [f"{name}: PostScript name {read['postScriptName']}" for name, read, meant in zip(clip["files"], his, clip["fonts"])
                if read["postScriptName"] != meant]
    problems += [f"{one.path.name}: PostScript name {one.name}" for one in (font, *shutters.values()) if f"{one.name}.ttf" != one.path.name]
    problems += [problem for name in clip["files"] for problem in lanes.check_timer_tail(folder / name)["problems"]]
    if frames[:FPS] != frames[FPS:] or len(set(frames)) != FPS:
        problems.append("his two seconds are not the same ten frames twice")
    checks["his fonts"] = {"fonts": len(his), "problems": problems, "ok": not problems}
    total = sum((folder / name).stat().st_size for name in files_of(table))
    shipped = sum(path.stat().st_size for path in db.WIDGET.glob(f"{db.PREFIX}*.ttf"))
    checks["bytes"] = {"fonts": len(files_of(table)), "fontBytes": total, "hisBytes": clip["fontBytes"], "groundBytes": ground["fontBytes"],
                       "withTheWidgets": total + shipped, "cap": db.TOTAL_FONT_BYTES_CAP, "ok": total + shipped <= db.TOTAL_FONT_BYTES_CAP}
    return checks


def said(checks: dict) -> list[str]:
    """The checks in lines."""
    left_out, found = ("ok", "late", "runs", "problems", "note", "placesPt", "notModelled"), []
    for name, check in checks.items():
        text = ", ".join(f"{key} {value}" for key, value in check.items() if key not in left_out)
        if "late" in check:
            late, lanes_seen = check["late"], check["lanesDrawing"]
            text = (f"{check['playedSeconds']} s on time: wrong {check['msWithWrongFrame']} ms, no lane {check['msWithNoLane']} ms, lanes "
                    f"{lanes_seen}; up to {late['boundMs']:.0f} ms late ({len(late['runs'])} runs of {late['msPerRun'] / 1000:.0f} s): no lane "
                    f"{late['msWithNoLane']} ms, wrong {late['msWithWrongFrame']} ms, lanes {late['lanesDrawing']}; at "
                    f"{late['beyondBound']['boundMs']:.0f} ms: {late['beyondBound']['msWithNoLaneOrWrongFrame']} ms")
        found.append(f"  {'ok    ' if check['ok'] else 'BREACH'} {name}: {text}" + "".join(f"\n         {p}" for p in check.get("problems", ())))
    return found


def emptied(out: Path) -> Path:
    """The run's folder, emptied: refused inside the repository, and where it holds anything an earlier run does not leave there."""
    out = out.resolve()
    if out == ROOT or ROOT in out.parents:
        db.refuse(f"--out {out} is inside the repository: give a folder outside it")
    if out.exists():
        stray = sorted(path.name for path in out.iterdir() if path.name not in ("Fonts", TABLE, "report.json"))
        if stray:
            db.refuse(f"--out {out} holds {stray[:3]}: not an earlier bake's folder, so nothing is removed")
        shutil.rmtree(out)
    (out / "Fonts").mkdir(parents=True)
    return out


def cmd_bake(args) -> int:
    out = emptied(Path(args.out))
    folder = out / "Fonts"
    strip, walk = make_strip(), make_walk()
    fonts = db.pack_sequence(walk.tiles * SECONDS, FPS, SECONDS, f"{PREFIX}Walk", folder)
    ground, shutters = build_ground(strip, folder), {size: build_shutter(size, folder) for size in SHUTTERS}
    table = table_of(walk, fonts, db.sequence_digests(walk.tiles), ground, shutters, strip)
    (out / TABLE).write_text(json.dumps(table, indent=1) + "\n", encoding="utf-8")
    checks = {"border": db.check_border(walk.tiles), "dither": db.check_dither(walk.smooth, walk.tiles), "slip": slip(walk)}
    checks |= read_back(folder, table)
    report = {"environment": db.environment(), "pxPerUnit": PX_PER_UNIT, "larger": round(LARGER, 4),
              "drawnPxPerUnit": round(walk.scale, 6), "stripPx": [LENGTH, HEIGHT], "stepPx": STEP, "roundSeconds": ROUND / FPS,
              "tilePx": list(walk.tiles[0].size), "swayPt": [round(on / db.SCALE, 2) for on in walk.ahead],
              "stripBytes": measured(strip), "layerBytes": layers(), "checks": checks, "ok": all(c["ok"] for c in checks.values())}
    (out / "report.json").write_text(json.dumps(report, indent=1) + "\n", encoding="utf-8")
    for key, value in report.items():
        if key not in ("checks", "ok"):
            print(f"  {key}: {value}")
    print("\n".join(said(checks)))
    print(f"ground-bake: {'every check passes' if report['ok'] else 'BREACH'}; {out}")
    return 0 if report["ok"] else 1


def cmd_install(args) -> int:
    run, folder = Path(args.run), Path(args.folder)
    if not json.loads((run / "report.json").read_text(encoding="utf-8"))["ok"]:
        print(f"ground-bake install: {run} has a breach; nothing installed")
        return 1
    table = json.loads((run / TABLE).read_text(encoding="utf-8"))
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob(f"{PREFIX}*.ttf"):
        old.unlink()
    for name in files_of(table):
        (folder / name).write_bytes((run / "Fonts" / name).read_bytes())
    (folder / TABLE).write_bytes((run / TABLE).read_bytes())
    # The Internal build's Info.plists: the Beta's (`Info-Prototype.plist`) with these fonts added.
    for base, made in ((db.WIDGET / db.PLIST, folder / PLIST), (db.APP / db.PLIST, Path(args.app) / PLIST)):
        made.write_bytes(db.prototype_plist(base, files_of(table)))
    print(f"ground-bake: {len(files_of(table))} fonts, {TABLE} and {PLIST} in {folder}, {PLIST} in {args.app}")
    return 0


def cmd_check(args) -> int:
    folder = Path(args.folder)
    checks = read_back(folder, json.loads((folder / TABLE).read_text(encoding="utf-8")))
    print("\n".join(said(checks)))
    ok = all(check["ok"] for check in checks.values())
    print(f"ground-bake check: {'clean' if ok else 'BREACH'}")
    return 0 if ok else 1


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    for name, run, about in (("bake", cmd_bake, "make the fonts and their table, with every check"),
                             ("install", cmd_install, "a run's fonts into the widget's folder, and the Internal build's Info.plists"),
                             ("check", cmd_check, "read the installed fonts back")):
        command = commands.add_parser(name, help=about)
        if name == "bake":
            command.add_argument("--out", required=True)
        if name == "install":
            command.add_argument("run")
            command.add_argument("--app", default=str(db.APP), help="where the app's Info.plist goes")
        if name != "bake":
            command.add_argument("--folder", default=str(FOLDER))
        command.set_defaults(run_command=run)
    args = parser.parse_args(argv)
    return args.run_command(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
