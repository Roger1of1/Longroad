#!/usr/bin/env python3
"""What the bakes of timer fonts share (18 November 2026, D-UI-21): where the drawn frames lie and how they are read (`cycle_sources`), a
frame made a tile with a binary, dithered alpha (`resample`, `dither_alpha`), a font that shows a picture by the timer's seconds
(`build_sequence_font`, `pack_sequence`), the checks of a tile's border and of its dither, the pinned tools (`environment`) and the
Info.plists that register the fonts (`registered`).

clip_bake.py bakes the clips of the widget in which he lives with it, ground_bake.py and ground_film.py the moving ground that was tried,
and blue_noise.py makes the dither's matrix. A module: it has no command. Until 26 December 2026 it was the bake of the widget before that
one, its loops, sequences, ages and minutes (docs/handoffs/widget-animation.md).
"""
from __future__ import annotations

import hashlib
import json
import math
import os
import re
import sys
from pathlib import Path

# Fonts carry a creation time; a fixed one makes two runs byte-identical (fontTools honours SOURCE_DATE_EPOCH). bake.sh sets the
# same value; set here too, so running this script directly does not rewrite every font with today's time (the review's B-19).
os.environ.setdefault("SOURCE_DATE_EPOCH", "1793750400")   # 4 November 2026, 00:00 UTC

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(ROOT / "tools" / "drawn-moves"))
import lanes  # noqa: E402
import moves as moves_table  # noqa: E402  (the drawn figure's moves table, tools/drawn-moves: shared with the app's packer)
import widget_bake as wb  # noqa: E402  (the rig bake: pack, the reference scale, the font checks, the catalog's thresholds)
from font_builder import BASE_GLYPHS, DIGIT_NAMES, build_font, ligature_feature, square_glyph  # noqa: E402

FORMAT = "longroad-drawn-loops"
# 2 since 20 November 2026: the loops are relay banks like the sequences (no `fps`, `lanes`, `blinkFont` or `blinkFile` at the
# top; WidgetCore's `DrawnFigureLoops.version`).
VERSION = 2
# The drawn loops' rate and length: one second at 30 fps.
FPS = 30
# A loop's relay period: its drawn second twice (a pulse shutter's period is at least 2 s, lanes.check_sequence_plan).
LOOP_SECONDS = 2
PREFIX = "LRDrawn"
WIDGET = ROOT / "Widget" / "DrawnFigure"
APP = ROOT / "App"
# The tiles are scaled down by area averaging (Pillow's BOX filter, on premultiplied alpha): no negative lobes, so no ringing
# round the ink on the sky and compositing commutes with the scaling. It reaches one output pixel round each: room for it
# inside the tile's clear border.
RESAMPLE = Image.BOX
RESAMPLE_REACH = 1
# Tile pixels per point of the 170 pt reference: a 3x screen's, so a tile drawn at the still's scale lays one tile pixel on one
# device pixel (WidgetCore's `DrawnFigureTile.bakedScale`; the table's `scale`).
SCALE = 3
# Every font the table names together, at most (bytes on disk; the review's B-16: each clip's own cap grows with its frames, so
# a third sequence or a longer one would add megabytes unseen). A build carries each font twice (the widget and the
# app; Internal and Beta alone until 28 December 2026, D-UI-34, every build since). Set on 20 November 2026 a little over the bake then (the six relay loops, sequences A and B, three pulse shutters):
# raise it on purpose, never quietly.
# Raised on purpose to 25 MB on 27 November 2026 (16 MB until then; 14.87 MB baked on 20 November 2026, 14.45 MB on 27 November
# before the ages): Roger asked for the whole set of drawn ages on the main line for a test build ("我主要是想把整一套动画都推到主线
# 上，然后合一下看看效果怎么样"). Measured on 27 November 2026 with the ages (tools/widget-bake/drawn-ages/NOTES.md): 22.72 MB in
# 453 fonts with seven age clips; the older man's three-second walk, when it is named, adds about 1.6 MB in 30 fonts (about
# 24.3 MB in 484). Internal and Beta carry every font twice (the widget and the app), so about 49 MB in the bundle. The
# fallback, if that is too much: keep only the grown-up's walk in drawn-ages/ages.json (delete the other entries) and bake
# again: 15.8 MB, under the old 16 MB.
# Raised on purpose to 30 MB on 26 December 2026: the 43 new actions of the living widget (tools/widget-bake/drawn-actions, Roger: the
# widget must be "多变性拉满", as varied as it can be) bring the fonts from 10.5 to 27.3 MB in 200 files. What Internal and Beta carry
# twice is about 55 MB then; no action is made smaller or worse to fit. The public build carried none of them until 28 December 2026.
TOTAL_FONT_BYTES_CAP = 30_000_000
# The sequences a drawing plays (WidgetCore's `DrawnFigureSequenceName`, in its order): A for the fine stand and walk (and the
# motion test), B for the tired drawings. Their fonts: LRDrawn<Sequence><lane>-Regular (`family`), and the pulse shutter of
# their period, LRDrawnPulse<L>-Regular (`pulse_family`).
SEQUENCES = ("walkStopStretch", "tiredYawn")
# The frame rate the sequences play at (WidgetCore's `DrawnFigureSequenceLanes.framesPerSecond`): a relay sequence stays whole
# while every timer is up to one frame late (lanes.py), so 10 fps stands up to 100 ms, about what the phone needs (TestFlight
# 1975.2, 19 November 2026). Frames drawn at another rate are sampled at it, each output frame the drawn one nearest its time.
SEQUENCE_FPS = 10
ALPHA = "dithered"
# The dither check's block (tile px) and the most its coverage may differ from the drawn alpha's (a share of the block): blue
# noise at 64 x 64 holds a flat alpha to within 3 of 64 pixels over any 8 x 8 block (blue_noise.py), the edges' slopes add a
# little; a broken dither (thresholds off the tile's grid, a level dropped) misses by far more.
DITHER_BLOCK = 8
DITHER_BLOCK_ERROR = 0.12
PULSE_PREFIX = PREFIX + "Pulse"
SEQUENCE_INPUT = "sequences.json"
# Other names the frames' maker may give them (lower case, letters and digits only).
SEQUENCE_ALIASES = {"walkstopstretch": "walkStopStretch", "a": "walkStopStretch", "sequencea": "walkStopStretch",
                    "seqa": "walkStopStretch", "fine": "walkStopStretch", "tiredyawn": "tiredYawn", "b": "tiredYawn",
                    "sequenceb": "tiredYawn", "seqb": "tiredYawn", "tired": "tiredYawn"}
LOOP_FRAMES = HERE / "drawn-frames"
# The age clips (27 November 2026; Roger asked for the whole set of drawn ages on the main line): packs of one action drawn
# for one age, from tools/widget-bake/drawn-ages (its ages.json; `bake --ages`), under the table's "ages" as
# ages[<age>][<action>]. The ages are FigureAgeLevel's raw values (`AGES`); the action is an open name (28 November 2026, Roger:
# the actions and the ages are packs to combine freely, more will come, no set is final), checked for its form only
# (`ACTION_FORM`: letters and digits from a lower-case letter, so the font family stays alphanumeric). Order (the fonts' in the
# plists): the ages in AGES order, each age's actions sorted (`age_clip_order`). Fonts LRDrawn<Age><Action><lane>-Regular
# (`age_family`). A one-second loop plays as the loops do (its drawn second twice, LOOP_SECONDS); a longer one once over its own
# seconds, as a sequence of that period does (the pulse of that period: 2 or 3 today).
AGES = ("child", "middle", "old")
ACTION_FORM = re.compile(r"[a-z][A-Za-z0-9]*")
AGE_INPUT = "ages.json"
AGE_FRAMES = HERE / "drawn-ages"


def load(path: Path) -> dict:
    return json.loads(Path(path).read_text())


def family(name: str) -> str:
    """The loop's font family (`DrawnFigureLoopName.fontFamily`): LRDrawnWalk, LRDrawnStandYawn."""
    return PREFIX + name[:1].upper() + name[1:]


CATALOG = load(HERE / "catalog.json")


# MARK: - Reading a frame folder


def frame_paths(folder: Path, name: str, entry: dict) -> list[Path]:
    if isinstance(entry.get("frames"), list):
        return [folder / f for f in entry["frames"]]
    for key in ("dir", "folder"):
        if isinstance(entry.get(key), str):
            return sorted((folder / entry[key]).glob("*.png"))
    if (folder / name).is_dir():
        return sorted((folder / name).glob("*.png"))
    return sorted(folder.glob(f"{name}*.png"))


# MARK: - A stand-in


# MARK: - The tile (`sequence_geometry` lays it out)

def resample(frame: Image.Image, g: dict, copies: int = 1, dither: bool = False) -> Image.Image:
    """The frame's source square at the tile's size: area averaging on premultiplied alpha (no matte fringe, no ringing), in
    32-bit float with one rounding at the end, the canvas padded with clear pixels first so the square may reach past it.

    `dither` (every clip's since 23 November 2026): the alpha made binary by the blue-noise thresholds at the tile's pixels
    (`dither_alpha`), the colour of every pixel kept the drawn one and of every other none, so any number of copies laid on
    each other give the same pixels.

    `copies` (the bake until 23 November 2026, kept for the notes' before-and-after sheets): the alpha baked so that that many
    copies laid on each other give the drawn one, a' = 1 - (1 - a) ^ (1 / copies), the colour unchanged; one copy alone is
    lighter at the edges and in the washes, three darker."""
    rgba = np.asarray(frame, np.float32) / 255
    alpha = rgba[..., 3]
    planes = [rgba[..., c] * alpha for c in range(3)] + [alpha]
    r, gg, b, a = (scale_plane(plane, g) for plane in planes)
    colour = np.stack([r, gg, b], axis=-1) / np.maximum(a, 1e-12)[..., None]
    colour = np.where(a[..., None] > 0, colour, 0)
    if dither:
        # The 8-bit alpha the smooth tile would have, dithered: a pixel kept is one the smooth tile has (check_dither).
        a = dither_alpha(np.rint(np.clip(a, 0, 1) * 255) / 255)
        colour = np.where(a[..., None] > 0, colour, 0)
    elif copies > 1:
        a = 1 - (1 - np.clip(a, 0, 1)) ** (1 / copies)
    out = np.concatenate([colour, a[..., None]], axis=-1)
    return Image.fromarray(np.clip(np.rint(out * 255), 0, 255).astype(np.uint8), "RGBA")


_THRESHOLDS: list = []


def dither_thresholds(height: int, width: int) -> np.ndarray:
    """The blue-noise thresholds (blue_noise.py's committed matrix) tiled over a `width` x `height` tile from its top-left
    pixel, so every frame of a clip meets the same threshold at the same tile pixel (a part that does not move keeps its
    pixels from frame to frame)."""
    if not _THRESHOLDS:
        import blue_noise
        _THRESHOLDS.append(blue_noise.thresholds().astype(np.float32))
    t = _THRESHOLDS[0]
    reps = (-(-height // t.shape[0]), -(-width // t.shape[1]))
    return np.tile(t, reps)[:height, :width]


def dither_alpha(alpha: np.ndarray) -> np.ndarray:
    """`alpha` (0..1, float) made binary: 1 where it is above the tile pixel's blue-noise threshold, else 0. Unbiased: over any
    patch the share of pixels kept is the patch's mean alpha (within the matrix's grain), so the eye, which cannot resolve a 3x
    pixel, sees the drawn edge and wash."""
    return (alpha > dither_thresholds(*alpha.shape)).astype(np.float32)


def laid_copies(tile: Image.Image, rgb, copies: int) -> np.ndarray:
    """`copies` copies of the tile laid on a sky of colour `rgb`, composited in float with one rounding (as a GPU does)."""
    rgba = np.asarray(tile, np.float32) / 255
    colour, alpha = rgba[..., :3], rgba[..., 3:4]
    out = np.broadcast_to(np.asarray(rgb, np.float32) / 255, colour.shape).copy()
    for _ in range(copies):
        out = colour * alpha + out * (1 - alpha)
    return np.clip(np.rint(out * 255), 0, 255).astype(np.int16)


def scale_plane(plane: np.ndarray, g: dict) -> np.ndarray:
    """One float plane's source square (or a sequence's rectangle: `sideW` x `sideH` to `width` x `height`) at the tile's size
    (Pillow's BOX filter on a mode F image), zeros round it."""
    side_w, side_h = g.get("sideW", g["side"]), g.get("sideH", g["side"])
    size = (g.get("width", g["edge"]), g.get("height", g["edge"]))
    room = math.ceil(max(side_w, side_h)) + 2
    padded = np.zeros((plane.shape[0] + 2 * room, plane.shape[1] + 2 * room), np.float32)
    padded[room:room + plane.shape[0], room:room + plane.shape[1]] = plane
    box = (g["left"] + room, g["top"] + room, g["left"] + room + side_w, g["top"] + room + side_h)
    return np.asarray(Image.fromarray(padded, "F").resize(size, RESAMPLE, box=box), np.float32)


# MARK: - Fonts

def em_line(path: Path) -> None:
    """The font's line exactly one em high (ascent one em, no descent, no line gap), so a timer glyph's picture fills the
    edge-high frame the widget lays it out in, whatever the system does with a line gap (font_builder gives 100 units)."""
    from fontTools.ttLib import TTFont
    font = TTFont(path)
    font["hhea"].lineGap = 0
    font["OS/2"].sTypoLineGap = 0
    font.save(path)


def pulse_family(seconds: int) -> str:
    """A relay sequence's shutter of period L (lanes.py): LRDrawnPulse10 for sequence A's ten seconds."""
    return f"{PULSE_PREFIX}{seconds}"


# MARK: - Checks


def check_border(tiles: list[Image.Image]) -> dict:
    margin = CATALOG["checks"]["tileMarginPx"]
    worst = 0
    for t in tiles:
        a = np.asarray(t.getchannel("A"))
        ring = np.ones(a.shape, bool)
        ring[margin:-margin, margin:-margin] = False
        worst = max(worst, int(a[ring].max()))
    return {"tileBorderAlphaMax": worst, "ok": worst == 0}


SKIES = {"light": (0xDC, 0xE6, 0xEE), "dark": (0x1E, 0x2A, 0x3C)}


def check_dither(smooth: list[Image.Image], tiles: list[Image.Image]) -> dict:
    """The dithered tiles (`resample(..., dither=True)`) against the smooth ones they were made from (the same resample without
    the dither, which the transparency check holds to the drawn frame): every alpha 0 or 255; every pixel kept in the smooth
    tile's colour; over every DITHER_BLOCK square with ink the share of pixels kept within DITHER_BLOCK_ERROR of the smooth
    alpha's mean (the dither is unbiased, so the edges and washes read as drawn); and 1, 2 and 3 copies laid on the light and
    the dark sky the same pixels (what a late timer shows for an instant is what is due). Reported: how many of the smooth
    tiles' ink pixels were partly transparent, the share that flickered before."""
    partial = ink = 0
    worst_block = 0.0
    block_errors = []
    not_binary = colour_off = copies_delta = 0
    for soft, tile in zip(smooth, tiles):
        s = np.asarray(soft, np.int16)
        t = np.asarray(tile, np.int16)
        sa, ta = s[..., 3], t[..., 3]
        ink += int((sa > 0).sum())
        partial += int(((sa > 0) & (sa < 255)).sum())
        not_binary += int(((ta != 0) & (ta != 255)).sum())
        kept = ta == 255
        colour_off = max(colour_off, int(np.abs(t[..., :3][kept] - s[..., :3][kept]).max(initial=0)))
        h, w = sa.shape
        hb, wb = h // DITHER_BLOCK * DITHER_BLOCK, w // DITHER_BLOCK * DITHER_BLOCK
        shape = (hb // DITHER_BLOCK, DITHER_BLOCK, wb // DITHER_BLOCK, DITHER_BLOCK)
        soft_mean = (sa[:hb, :wb] / 255).reshape(shape).mean(axis=(1, 3))
        kept_mean = (ta[:hb, :wb] / 255).reshape(shape).mean(axis=(1, 3))
        inked = soft_mean > 0
        if inked.any():
            errors = np.abs(kept_mean - soft_mean)[inked]
            worst_block = max(worst_block, float(errors.max()))
            block_errors.append(float(errors.mean()))
        for rgb in SKIES.values():
            two = laid_copies(tile, rgb, 2)
            for n in (1, 3):
                copies_delta = max(copies_delta, int(np.abs(laid_copies(tile, rgb, n) - two).max()))
    result = {"alpha": ALPHA, "pixelsNotBinary": not_binary, "keptColourMaxDelta": colour_off,
              "blockPx": DITHER_BLOCK, "blockCoverageErrorMax": round(worst_block, 4),
              "blockCoverageErrorMean": round(float(np.mean(block_errors)) if block_errors else 0.0, 4),
              "allowedBlockError": DITHER_BLOCK_ERROR, "oneOrThreeCopiesVsTwoMaxDelta": copies_delta,
              "partialInkShareBefore": round(partial / ink, 4) if ink else 0.0}
    result["ok"] = not_binary == 0 and colour_off == 0 and copies_delta == 0 and worst_block <= DITHER_BLOCK_ERROR
    return result


# MARK: - A bank


def read_ages(folder: Path) -> tuple[dict, list[str]]:
    """ages.json's entries ("<age>.<action>": {"loop": the folder of frame-NN.png and build.json, "fps", "seconds", optional
    "originPx"}), each with its frames, pxPerUnit, originPx (build.json's unless the entry gives one) and canvas resolved; and
    notes (entries left out: an age no drawing has). An action of any name of `ACTION_FORM` is baked; one of another form is
    refused."""
    table = load(folder / AGE_INPUT)
    entries = table.get("ages", {})
    notes, found = [], {}
    for key, entry in entries.items():
        if not isinstance(entry, dict):
            continue
        age, _, action = key.partition(".")
        if age not in AGES:
            notes.append(f"age clip {key!r} left out: the ages are {', '.join(AGES)} (FigureAgeLevel)")
            continue
        if not ACTION_FORM.fullmatch(action):
            refuse(f"{folder / AGE_INPUT}: {key!r}: the action must be letters and digits from a lower-case letter")
        loop = entry.get("loop")
        if not isinstance(loop, str) or not loop or "/" in loop or loop.startswith("."):
            refuse(f"{folder / AGE_INPUT}: {key} names no loop folder ({loop!r})")
        sub = folder / loop
        build = load(sub / "build.json")
        paths = sorted(sub.glob("frame-*.png"))
        seconds = entry.get("seconds")
        fps = entry.get("fps")
        problems = []
        if build.get("fps") != fps or build.get("frames") != len(paths):
            problems.append(f"{len(paths)} frames; build.json says {build.get('frames')} at {build.get('fps')} fps, "
                            f"ages.json {fps} fps")
        found[key] = {"loop": loop, "fps": fps, "seconds": seconds, "paths": paths, "pxPerUnit": build.get("pxPerUnit"),
                      "originPx": entry.get("originPx", build.get("originPx")), "canvas": build.get("canvas"),
                      "builtOriginPx": build.get("originPx"), "inputProblems": problems}
    return found, notes


# The build-time tools bake.sh pins (its PINS); the fonts are byte-identical across machines only with these.
PINNED = {"pillow": "13.0.0", "numpy": "2.4.6", "fonttools": "4.67.0"}


def environment() -> dict:
    """What baked: Python's and each pinned tool's version, and whether they are the pinned ones (the review's B-18)."""
    import fontTools
    import PIL
    found = {"pillow": PIL.__version__, "numpy": np.__version__, "fonttools": fontTools.version}
    return {"python": sys.version.split()[0], "tools": found, "pinned": found == PINNED,
            "sourceDateEpoch": os.environ.get("SOURCE_DATE_EPOCH")}


def refuse(message: str) -> None:
    """A usage or input error: one line, exit status 2."""
    print(f"drawn-bake: {message}", file=sys.stderr)
    raise SystemExit(2)


# MARK: - Sequences

def sequence_name(name: str) -> str | None:
    """The sequence a frame folder's entry is (WidgetCore's `DrawnFigureSequenceName`), by its name or a known alias."""
    if name in SEQUENCES:
        return name
    return SEQUENCE_ALIASES.get("".join(c for c in name.lower() if c.isalnum()))


def read_sequences(folder: Path, renames: dict | None = None) -> tuple[dict, list[str]]:
    """sequences.json's entries for the sequences a drawing plays, each with its frame paths resolved; and notes (left out)."""
    table = load(folder / SEQUENCE_INPUT)
    entries = table.get("sequences", table)
    renames = renames or {}
    notes, found = [], {}
    for given, entry in entries.items():
        if not isinstance(entry, dict):
            continue
        name = renames.get(given) or sequence_name(given)
        if name is None:
            notes.append(f"sequence {given!r} left out: no drawing plays it (the widget plays {', '.join(SEQUENCES)})")
            continue
        if name in found:
            notes.append(f"sequence {given!r} left out: {name} is given twice")
            continue
        if isinstance(entry.get("frames"), list):
            paths = [folder / f for f in entry["frames"]]
        else:
            sub = folder / given
            paths = sorted(sub.glob("frame-*.png")) or sorted(sub.glob("*.png"))
        played = entry.get("played")
        extra = {}
        if isinstance(played, dict) and isinstance(played.get("frames"), list):
            # The frames retimed to the played rate (generation/sequences/tools/retime.py), played as they are.
            extra = {"playedPaths": [folder / f for f in played["frames"]], "playedFps": played.get("fps")}
        found[name] = dict(entry, paths=paths, given=given, **extra)
    return found, notes


def crop_picture(tile: Image.Image) -> tuple[bytes, int, int, int, int]:
    """The tile's ink (alpha above 0) as a PNG and where it lies in the tile (x, y, w, h; tile px): what a sequence's glyph
    embeds, so a frame decodes to its own ink's box, not the whole tile (the raised arms make the tile 244 px high, the walk's
    frames are about 200; 0.55 of the tile's area over sequence A's 120 frames, 19 November 2026)."""
    x0, y0, x1, y1 = tile.getchannel("A").getbbox()
    return wb.png(tile.crop((x0, y0, x1, y1))), x0, y0, x1 - x0, y1 - y0


def picture_key(data: bytes, x: int, y: int) -> str:
    """A placed picture's digest (lanes.read_font's): the PNG's alone at the corner, the PNG's with its place otherwise."""
    return lanes.placed_picture_digest(data, x, y)


def build_sequence_font(family: str, pictures: list[tuple], glyph_for_seconds, width: int, height: int, path: Path) -> int:
    """One lane's font: its pictures as OT-SVG glyphs p0, p1, ... (each a PNG of its ink with its place in the `width` x
    `height` tile, `crop_picture`) and an empty glyph, the em `height` units (one unit one tile pixel, so the line is exactly the
    tile's height), every glyph `width` units wide with no outline, the `liga` rule mapping seconds value s to glyph
    p<glyph_for_seconds(s)>, or to the empty glyph where that is None. font_builder.build_font's tables otherwise, with no line
    gap (`em_line`)."""
    import base64
    from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from fontTools.ttLib.tables.S_V_G_ import table_S_V_G_
    names = [f"p{n}" for n in range(len(pictures))]
    order = BASE_GLYPHS + names + ["empty"]
    builder = FontBuilder(height, isTTF=True)
    builder.setupGlyphOrder(order)
    builder.setupCharacterMap({0x20: "space", 0xA0: "space", 0x3A: "colon",
                               **{0x30 + value: name for value, name in enumerate(DIGIT_NAMES)}})
    builder.setupGlyf({name: TTGlyphPen(None).glyph() for name in order})
    builder.setupHorizontalMetrics({name: (width, 0) for name in order})
    builder.setupHorizontalHeader(ascent=height, descent=0, lineGap=0)
    builder.setupNameTable({"familyName": family, "styleName": "Regular", "psName": f"{family}-Regular",
                            "fullName": f"{family} Regular", "version": "1.0"})
    builder.setupOS2(sTypoAscender=height, sTypoDescender=0, sTypoLineGap=0, usWinAscent=height, usWinDescent=0)
    builder.setupPost(isFixedPitch=1)

    def target(s: int) -> str:
        glyph = glyph_for_seconds(s)
        return "empty" if glyph is None else f"p{glyph}"
    addOpenTypeFeaturesFromString(builder.font, ligature_feature(target))
    svg = table_S_V_G_()
    svg.docList = []
    for name, (data, x, y, w, h) in zip(names, pictures):
        gid = builder.font.getGlyphID(name)
        document = ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" '
                    'id="glyph%d"><g transform="translate(0 -%d)"><image x="%d" y="%d" width="%d" height="%d" '
                    'xlink:href="data:image/png;base64,%s"/></g></svg>') % (width, height, gid, height, x, y, w, h,
                                                                             base64.b64encode(data).decode("ascii"))
        svg.docList.append((document, gid, gid))
    builder.font["SVG "] = svg
    builder.save(path)
    return path.stat().st_size


def pack_sequence(tiles: list[Image.Image], fps: int, seconds: int, prefix: str, folder: Path) -> list[dict]:
    """The relay sequence's F L lane fonts, <prefix><lane>-Regular: lane i's holds frames i - 1 and i (lanes.py), shown for the
    seconds values L - 1 and 0 (mod L), and nothing for the others; a picture once when the two frames are the same."""
    folder.mkdir(parents=True, exist_ok=True)
    width, height = tiles[0].size
    crops = [crop_picture(t) for t in tiles]
    fonts = []
    for lane in range(fps * seconds):
        frames = lanes.sequence_frames_of_font(lane, fps, seconds)
        unique = list(dict.fromkeys(crops[f] for f in frames))
        glyph_of = [unique.index(crops[f]) for f in frames]

        def glyph(s: int, g=glyph_of) -> int | None:
            picture = lanes.sequence_glyph_for_seconds(s, seconds)
            return None if picture is None else g[picture]
        family_name = f"{prefix}{lane}"
        path = folder / f"{family_name}-Regular.ttf"
        size = build_sequence_font(family_name, unique, glyph, width, height, path)
        fonts.append({"file": path.name, "postScriptName": f"{family_name}-Regular", "bytes": size, "glyphs": len(unique),
                      "pixels": sum(c[3] * c[4] for c in unique), "frames": frames,
                      "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
    return fonts


def sequence_digests(tiles: list[Image.Image]) -> list[str]:
    """Each frame's placed picture's digest, as lanes.read_font reads it from the fonts."""
    return [picture_key(data, x, y) for data, x, y, _, _ in (crop_picture(t) for t in tiles)]


SEQUENCE_FRAMES = HERE / "drawn-sequences"
# The app's frames' table (tools/drawn-home/pack.py): the clips the moves table names, their rates and frames.
APP_TABLE = ROOT / "App" / "DrawnHome" / "drawn-home.json"


def cycle_sources(loops_folder: Path, ages_folder: Path, sequences_folder: Path = SEQUENCE_FRAMES) -> dict:
    """What a cycle's steps may name: the child's loops (loops_folder/loops.json, as `read_loops` reads them) under
    "loop:<name>", his sequences' frames as they play (sequences_folder/sequences.json's "played": retimed to SEQUENCE_FPS) under
    "sequence:<name>", and the drawn packs (ages_folder/ages.json, `read_ages`) under "pack:<age>.<action>", each with its frame
    paths, the rate they were drawn (or retimed) at, pxPerUnit and originPx."""
    sources = {}
    if (loops_folder / "loops.json").is_file():
        table = load(loops_folder / "loops.json")
        for name, entry in table.get("loops", table).items():
            if isinstance(entry, dict):
                sources["loop:" + name] = {"paths": frame_paths(loops_folder, name, entry), "fps": entry.get("fps", FPS),
                                           "pxPerUnit": entry.get("pxPerUnit"), "originPx": entry.get("originPx")}
    if (sequences_folder / SEQUENCE_INPUT).is_file():
        found, _ = read_sequences(sequences_folder)
        for name, entry in found.items():
            if entry.get("playedPaths") is not None:
                sources["sequence:" + entry["given"]] = {"paths": entry["playedPaths"], "fps": entry.get("playedFps"),
                                                         "pxPerUnit": entry["pxPerUnit"], "originPx": entry["originPx"]}
    if (ages_folder / AGE_INPUT).is_file():
        found, _ = read_ages(ages_folder)
        for key, entry in found.items():
            sources["pack:" + key] = {"paths": entry["paths"], "fps": entry["fps"], "pxPerUnit": entry["pxPerUnit"],
                                      "originPx": entry["originPx"]}
        # The still rests and their blinks (ages.json's `rests`, Three Ages v4, 16 December 2026): sources of the cycles only,
        # never relay loops of their own; the rest one picture, the blink its drawn frames.
        for key, entry in moves_table.rest_clips(ages_folder).items():
            sources["pack:" + key] = {"paths": entry["paths"], "fps": entry["fps"], "pxPerUnit": entry["pxPerUnit"],
                                      "originPx": entry["originPx"]}
    return sources


def move_source(clip: str) -> str:
    """The cycle source holding the drawn frames the app's clip `clip` plays (tools/drawn-moves/moves.py: the child's loops
    and sequences under their app names; a drawn age's pack is named as the app names it)."""
    for given, name in moves_table.CHILD_LOOPS.items():
        if name == clip:
            return "loop:" + given
    for given, name in moves_table.CHILD_SEQUENCES.items():
        if name == clip:
            return "sequence:" + given
    return "pack:" + clip


def input_digest(paths: list[Path]) -> str:
    """The drawn frames' bytes, in the order played (a loop's second twice): the frames a clip was baked from, so the table
    says which committed frames made the committed fonts."""
    digest = hashlib.sha256()
    for path in paths:
        digest.update(hashlib.sha256(Path(path).read_bytes()).digest())
    return digest.hexdigest()[:16]


# MARK: - Install

FONTS_KEY = re.compile(r"(?m)^(?P<indent>[ \t]*)<key>UIAppFonts</key>\n(?P=indent)<array>\n(?P<fonts>(?:.*\n)*?)(?P=indent)</array>$")


def registered(text: str, files: list[str]) -> str:
    """An Info.plist's `text` (Widget/Info.plist's or App/Info.plist's) with `files` as the drawn widget's fonts, last in UIAppFonts. The
    rest stays as it is written, comments and the other fonts too."""
    found = FONTS_KEY.search(text)
    if found is None:
        raise ValueError("the Info.plist has no UIAppFonts")
    others = [line for line in found["fonts"].splitlines(keepends=True) if f"<string>{PREFIX}" not in line]
    ours = [f"{found['indent']}\t<string>{name}</string>\n" for name in files]
    return text[:found.start("fonts")] + "".join(others + ours) + text[found.end("fonts"):]
