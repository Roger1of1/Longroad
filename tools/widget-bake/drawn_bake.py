#!/usr/bin/env python3
"""The drawn-figure loops as timer-font banks (18 November 2026; D-UI-21, the Internal and Beta builds' drawn-figure widget
prototype): a folder of drawn frames and its loops.json become plan A banks (transparent square tiles for the exclusive lane
scheme of examples/widget-animation-mvp/Shared/FigureOverlayAnimation.swift), checked, and described in the table the widget
reads (`drawn-loops.json`). Run by `bake.sh --drawn FRAMES` beside it; the subcommands:

  standin OUT                          a STAND-IN frame folder made from Widget/DrawnFigure/drawn-walking.png (the still slid a
                                       few pixels per frame), labelled as one in its loops.json, so the widget's table and the
                                       release harness say so; never the drawn frames
  assemble OUT                         a sequence folder ASSEMBLED FROM the drawn loops (tools/widget-bake/drawn-frames: walk 4 s,
                                       stand 2 s, standing yawn 2 s, walk 2 s; and stand 2 s, standing yawn 2 s, seated yawn 2 s),
                                       at SEQUENCE_FPS with hard cuts, labelled "assembledFromLoops" (real drawn frames, not a synthetic
                                       stand-in), until the drawn sequences exist
  bake FRAMES --out RUN [--scale K]    the banks: tiles at K px per pt of the 170 pt reference (default 3, `SCALE`), fonts,
       [--sequences SEQ] [--as A=B]    the checks, RUN/drawn-loops.json and RUN/report.json; exit 1 on a breach; with
       [--fonts-only]                  --sequences, the multi-second sequences in SEQ too (below); --as renames one of them
  compare RUN1 RUN2                    every font of RUN2 byte-identical to RUN1's; exit 1 otherwise
  install RUN [--widget DIR]           the fonts and the table into Widget/DrawnFigure/ (the old bank fonts removed first), and
                                       the Internal and Beta Info.plists (`plists`, below)
  plists [--widget DIR]                from the installed table: Widget/DrawnFigure/Info-Prototype.plist (Widget/Info.plist with the
                                       fonts in UIAppFonts, the Internal and Beta widget's) and App/Info-Prototype.plist
                                       (App/Info.plist with the same fonts, the Internal and Beta app's: since 18 November 2026 the
                                       app bundles the fonts too, as the October MVP did, so the system finds them whichever
                                       process draws the timer)

The frame folder (the frame lanes' output): loops.json with one entry per loop, `walk` (played for the walking drawing, required)
and any of `stand`, `standYawn`, `seated`, `seatedYawn` and `knees` (the other five drawings, WidgetCore's `DrawnFigureLoopName`);
any other loop is reported and left out. Each entry: "pxPerUnit" (image pixels per
figure unit, FigureRig's unit: one pixel of the illustrator's PSD), "originPx" ([x, y], the image pixel at figure space's origin,
the ground point under the standing hip, y down), and its 30 frames (one second at 30 fps): "frames" (file names relative to the
folder), or "dir" (a folder of PNGs, in name order), or else a folder named after the loop, or else the folder's `<loop>*.png`.
Every frame is a transparent PNG on the loop's one canvas. "standIn" (optional, a sentence) marks frames that are not the drawn
ones. The entries may also sit at the top level instead of under "loops".

Checks (each bank; thresholds from catalog.json's "checks" where the rig's banks have the same one): 30 frames on one canvas
with alpha, no paint on the canvas's edge (cut off); the origin inside the canvas, the loop standing on the ground line through
it and no frame sinking below it (level ground: the drawn figure ignores the slope; frames standing higher are reported); the
loop's seam (the step from frame 29 to frame 0 against
the loop's median step); no paint on the tile's border; the tile over a light and a dark sky against the frame laid on the same
sky at full size and scaled (a matte halo shows as a large difference); the fonts re-opened (names, all 60 seconds pairs, every
picture one of the bank's, an em-high line so the picture fills its frame exactly); the lane timers played at 1 ms steps for
two minutes on the bank's own fonts (lanes.py); bytes and decoded memory against the budget (`check_budget`).

The scale: 3 tile pixels a point since 18 November 2026 (Roger, TestFlight 1962.2: the motion test moved on his iPhone 17 Pro,
a 3x screen, "但是清晰度感觉差（模糊）"). At 2x a tile drawn at the still's scale put 1.5 device pixels on each tile pixel, and the
motion test stretched it to 2.7; at 3x the still's scale is one device pixel a tile pixel, and the widget never draws a tile
larger than that (WidgetCore's `DrawnFigureTile`). The frames hold 0.48 px a figure unit, three times what 3x takes (0.157).

Sequences (19 November 2026; Roger, after TestFlight 1970.2: the walk loop moved but "没有动作变化", and he wants "至少有两个动作
变化，不卡能动的widget"): a sequence is L seconds at F frames a second (L dividing 60), played by F L relay lanes (lanes.py,
"relay sequence"; since TestFlight 1975.2 flickered on Roger's phone: "MVP闪的很严重", "proto其实打哈欠也会闪"): lane i open
two frames of every L seconds through two pulse shutters of period L (`pulse_family`, LRDrawnPulse<L>-Regular), its font
holding frame i - 1 and frame i and its picture timer turning from one to the other inside the window, so two lanes draw the
frame due at every moment and any timer may be a frame late (F = 10, `SEQUENCE_FPS`: 100 ms). Frames drawn at another rate
(12 fps) are sampled at F, each the drawn frame nearest its time (`sequence_source_frames`), and baked for two copies laid on
each other (`resample(..., copies=2)`). The folder SEQ: sequences.json with one entry per sequence (under "sequences" or at the
top level), `walkStopStretch` (sequence A: the fine stand and walk, and the motion test) and `tiredYawn` (sequence B: the
tired drawings), each with "fps" (the rate drawn), "seconds", "pxPerUnit", "originPx", optional "canvas", and its frames:
"frames" (a list of file names, or a count) or else SEQ/<name>/*.png in name order; "standIn" marks a synthetic stand-in and
"assembledFromLoops" a sequence cut together from the drawn loops (`assemble`). The tile is a W x H rectangle round the box the
frames sweep (not a square: the figure is tall), at the same 3 px a point, in fonts whose em is the tile's height in units (one
unit one tile pixel) and whose every glyph advances its width, so the widget lays the picture pixel for pixel; each glyph's
picture is its frame's ink alone, placed in the tile (`crop_picture`: sequence A's raised arms make the tile 132 x 244 px, and
its 100 whole tiles would decode to 12.9 MB, its cropped pictures to 6.8). Checks as a loop's (the transparency with two copies
laid), plus every timer value's last glyph (the minutes never in the slot, lanes.check_timer_tail), every lane font's seconds
values against the plan, the pulse, the lanes played at 1 ms over two sequences and a minute's wrap on time and with every
timer up to a frame late (lanes.simulate_sequence), and memory: every frame decoded once plus the backdrop under spec 11.6's
15 MB (both lanes' copies and what is shown at once reported). The seam (last frame to first) is reported but not required of
a sequence assembled from loops (its cuts are hard by design).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import plistlib
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import lanes  # noqa: E402
import widget_bake as wb  # noqa: E402  (the rig bake: pack, the reference scale, the font checks, the catalog's thresholds)
from font_builder import BASE_GLYPHS, DIGIT_NAMES, UNITS_PER_EM, build_font, ligature_feature, square_glyph  # noqa: E402

FORMAT = "longroad-drawn-loops"
VERSION = 1
FPS = 30
FRAMES = 30
# The loops a drawing plays (WidgetCore's `DrawnFigureLoopName`, in its order), and their font families:
# LRDrawn<Loop><frame>-Regular, the loop's name with its first letter in capitals (`family`).
LOOPS = ("walk", "stand", "standYawn", "seated", "seatedYawn", "knees")
PREFIX = "LRDrawn"
BLINK_FAMILY = PREFIX + "Blink"
TABLE = "drawn-loops.json"
PLIST = "Info-Prototype.plist"
WIDGET = ROOT / "Widget" / "DrawnFigure"
APP = ROOT / "App"
STILLS = WIDGET
# Contact with the ground line (pt; positive above it): the rig bake's 1.6 pt pencil line plus 0.5 pt below, its top edge above.
CONTACT_ABOVE_PT = 0.8
CONTACT_BELOW_PT = 1.3
# The tiles are scaled down by area averaging (Pillow's BOX filter, on premultiplied alpha): no negative lobes, so no ringing
# round the ink on the sky and compositing commutes with the scaling. It reaches one output pixel round each: room for it
# inside the tile's clear border.
RESAMPLE = Image.BOX
RESAMPLE_REACH = 1
SEAM_FLOOR = 0.05   # a mean step this small (levels) is still: a standing loop's seam passes under it whatever its median
# Tile pixels per point of the 170 pt reference: a 3x screen's, so a tile drawn at the still's scale lays one tile pixel on one
# device pixel (WidgetCore's `DrawnFigureTile.bakedScale`; the table's `scale`).
SCALE = 3
# A loop's fonts at most (bytes on disk; Internal and Beta carry every loop twice, in the widget and in the app). Not the rig
# bake's walk-tile cap (catalog.json, 1.0 MB): that was set over its flat-coloured 3x walks (0.74-0.76 MB), and the drawn frames'
# watercolour grain compresses less (0.74-1.09 MB a loop at 3x, 18 November 2026). This one is about the October MVP's 510 px
# watercolour loop (examples/widget-animation-mvp/Banks/watercolor-walk-510-q88: 1.43 MB in 30 fonts of up to 48 KB, where the
# drawn loops' fonts are at most 37 KB each). It is about the bundle's size; memory, what a widget can run out of, is the
# on-screen check's (decoded tiles and backdrop against spec 11.6's 15 MB target).
FONT_BYTES_CAP = 1_500_000
# The sequences a drawing plays (WidgetCore's `DrawnFigureSequenceName`, in its order): A for the fine stand and walk (and the
# motion test), B for the tired drawings. Their fonts: LRDrawn<Sequence><lane>-Regular (`family`), and the pulse shutter of
# their period, LRDrawnPulse<L>-Regular (`pulse_family`).
SEQUENCES = ("walkStopStretch", "tiredYawn")
# The frame rate the sequences play at (WidgetCore's `DrawnFigureSequenceLanes.framesPerSecond`): a relay sequence stays whole
# while every timer is up to one frame late (lanes.py), so 10 fps stands up to 100 ms, about what the phone needs (TestFlight
# 1975.2, 19 November 2026). Frames drawn at another rate are sampled at it, each output frame the drawn one nearest its time.
SEQUENCE_FPS = 10
# A relay sequence draws every moment twice (two lanes open, both on the frame due), so its pictures are baked for two copies.
SEQUENCE_COPIES = 2
PULSE_PREFIX = PREFIX + "Pulse"
SEQUENCE_INPUT = "sequences.json"
# Other names the frames' maker may give them (lower case, letters and digits only).
SEQUENCE_ALIASES = {"walkstopstretch": "walkStopStretch", "a": "walkStopStretch", "sequencea": "walkStopStretch",
                    "seqa": "walkStopStretch", "fine": "walkStopStretch", "tiredyawn": "tiredYawn", "b": "tiredYawn",
                    "sequenceb": "tiredYawn", "seqb": "tiredYawn", "tired": "tiredYawn"}
# The sequences `assemble` cuts together from the drawn loops (seconds of each, in order).
ASSEMBLED = {
    "walkStopStretch": (("walk", 4), ("stand", 2), ("standYawn", 2), ("walk", 2)),
    "tiredYawn": (("stand", 2), ("standYawn", 2), ("seatedYawn", 2)),
}
LOOP_FRAMES = HERE / "drawn-frames"


def load(path: Path) -> dict:
    return json.loads(Path(path).read_text())


def family(name: str) -> str:
    """The loop's font family (`DrawnFigureLoopName.fontFamily`): LRDrawnWalk, LRDrawnStandYawn."""
    return PREFIX + name[:1].upper() + name[1:]


CATALOG = load(HERE / "catalog.json")


def reference_px_per_unit(k: float) -> float:
    """Tile pixels per figure unit at k px per pt of the 170 pt reference: the drawn still's scale in the widget
    (`FigurePlacement.scene`: the layout's figure height over FigurePartArt.figureHeight, 1168 units)."""
    return wb.px_per_psd(CATALOG, k)


def points_per_unit() -> float:
    return reference_px_per_unit(1)


# MARK: - Reading a frame folder

def read_loops(folder: Path) -> tuple[dict, list[str]]:
    """loops.json's entries for the loops a drawing plays, each with its frame paths resolved; and notes (loops left out)."""
    table = load(folder / "loops.json")
    entries = table.get("loops", table)
    notes = []
    loops = {}
    for name, entry in entries.items():
        if not isinstance(entry, dict):
            continue
        if name not in LOOPS:
            notes.append(f"loop {name!r} left out: no drawing plays it (the widget plays {', '.join(LOOPS)})")
            continue
        loops[name] = dict(entry, paths=frame_paths(folder, name, entry))
    if "walk" not in loops:
        raise SystemExit(f"drawn-bake: {folder / 'loops.json'} has no walk loop")
    return loops, notes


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

def cmd_standin(args) -> int:
    make_standin(Path(args.out))
    print(f"drawn-bake standin: {FRAMES} STAND-IN walk frames -> {args.out}")
    return 0


def make_standin(out: Path) -> None:
    """30 frames of the walking still slid along a small one-second path (sway ±10 px, a bob of up to 6 px twice a second,
    at 0.48 px a unit: about ±1.1 pt and 0.65 pt in the widget), on a canvas with room for it: a STAND-IN for the drawn walk,
    so the pipeline and the widget can be tried before the drawn frames exist. Its loops.json says so ("standIn"), and so does
    every frame's name."""
    out.mkdir(parents=True, exist_ok=True)
    stills = load(STILLS / "drawn-figure.json")["drawings"]
    still = stills["walking"]
    picture = Image.open(STILLS / still["file"]).convert("RGBA")
    room = 16
    canvas = (picture.width + 2 * room, picture.height + 2 * room)
    (out / "walk").mkdir(exist_ok=True)
    names = []
    for i in range(FRAMES):
        dx = round(10 * math.sin(2 * math.pi * i / FRAMES))
        dy = -round(3 - 3 * math.cos(4 * math.pi * i / FRAMES))
        frame = Image.new("RGBA", canvas, (0, 0, 0, 0))
        frame.alpha_composite(picture, (room + dx, room + dy))
        name = f"walk/STAND-IN-walk-{i:02d}.png"
        frame.save(out / name, optimize=True)
        names.append(name)
    origin = [round(still["originPx"][0] + room, 4), round(still["originPx"][1] + room, 4)]
    table = {"loops": {"walk": {
        "standIn": "STAND-IN: the walking still (Widget/DrawnFigure/drawn-walking.png) slid a few pixels per frame by "
                   "tools/widget-bake/drawn_bake.py standin; not drawn frames, never for a TestFlight build",
        "pxPerUnit": still["pxPerUnit"], "originPx": origin, "fps": FPS, "frames": names}}}
    (out / "loops.json").write_text(json.dumps(table, indent=1) + "\n")


# MARK: - The tile

def tile_geometry(frames: list[Image.Image], source_ppu: float, k: float) -> dict:
    """The square tile round the box the frames sweep, at the widget's scale: its edge (tile px), the source square it is
    resampled from (left, top, side; source px) and the scale factor."""
    boxes = [f.getchannel("A").getbbox() for f in frames]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    factor = reference_px_per_unit(k) / source_ppu
    pad = CATALOG["checks"]["tileMarginPx"] + 1 + RESAMPLE_REACH
    edge = math.ceil(max(x1 - x0, y1 - y0) * factor) + 2 * pad
    side = edge / factor
    left = (x0 + x1) / 2 - side / 2
    top = (y0 + y1) / 2 - side / 2
    return {"edge": edge, "left": left, "top": top, "side": side, "factor": factor, "swept": (x0, y0, x1, y1)}


def resample(frame: Image.Image, g: dict, copies: int = 1) -> Image.Image:
    """The frame's source square at the tile's size: area averaging on premultiplied alpha (no matte fringe, no ringing), in
    32-bit float with one rounding at the end, the canvas padded with clear pixels first so the square may reach past it.

    `copies` (a relay sequence's: 2, lanes.py): the widget lays that many copies of the picture on each other at every moment,
    so the tile's alpha is a' = 1 - (1 - a) ^ (1 / copies), the colour unchanged: the copies laid on each other give alpha a and
    the drawn colour, and a lone copy (a timer late, for a moment) is a little lighter at the edges and in the washes."""
    rgba = np.asarray(frame, np.float32) / 255
    alpha = rgba[..., 3]
    planes = [rgba[..., c] * alpha for c in range(3)] + [alpha]
    r, gg, b, a = (scale_plane(plane, g) for plane in planes)
    colour = np.stack([r, gg, b], axis=-1) / np.maximum(a, 1e-12)[..., None]
    colour = np.where(a[..., None] > 0, colour, 0)
    if copies > 1:
        a = 1 - (1 - np.clip(a, 0, 1)) ** (1 / copies)
    out = np.concatenate([colour, a[..., None]], axis=-1)
    return Image.fromarray(np.clip(np.rint(out * 255), 0, 255).astype(np.uint8), "RGBA")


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


def pack_loop(pictures: list[bytes], prefix: str, folder: Path) -> list[dict]:
    fonts = wb.pack([[p] for p in pictures], lambda f, s: 0, prefix, "image/png", folder)
    for font in fonts:
        path = folder / font["file"]
        em_line(path)
        font["bytes"] = path.stat().st_size
        font["sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
    return fonts


def pack_blink(folder: Path) -> dict:
    """The shutter: a full em square on even seconds, nothing on odd ones (the MVP's LongroadBlink, under this bank's name)."""
    return pack_shutter(folder, BLINK_FAMILY, 2)


def pulse_family(seconds: int) -> str:
    """A relay sequence's shutter of period L (lanes.py): LRDrawnPulse10 for sequence A's ten seconds."""
    return f"{PULSE_PREFIX}{seconds}"


def pack_shutter(folder: Path, family_name: str, period: int) -> dict:
    """A shutter font: the full em square for seconds values 0 mod `period`, nothing for the others (the loops' blink: 2; a
    relay sequence's pulse: its L, `lanes.pulse_seconds`)."""
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{family_name}-Regular.ttf"
    feature = ligature_feature(lambda s: "ligaturefull" if s % period == 0 else "ligatureempty")
    build_font(family_name, ["ligatureempty", "ligaturefull"], {"ligaturefull": square_glyph()}, feature, [], path)
    em_line(path)
    return {"file": path.name, "postScriptName": f"{family_name}-Regular", "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "period": period}


# MARK: - Checks

def check_frames(name: str, entry: dict, frames: list[Image.Image], fps: int = FPS, seconds: int = 1) -> dict:
    sizes = sorted({f.size for f in frames})
    problems = []
    if len(frames) != fps * seconds:
        problems.append(f"{len(frames)} frames, not {fps * seconds} ({seconds} s at {fps} fps)")
    if entry.get("fps", fps) != fps:
        problems.append(f"fps {entry.get('fps')}, not {fps}")
    if len(sizes) != 1:
        problems.append(f"frames on {len(sizes)} canvases: {sizes[:4]}")
    if any(f.getchannel("A").getbbox() is None for f in frames):
        problems.append("a frame with no paint")
    ppu = entry.get("pxPerUnit")
    if not (isinstance(ppu, (int, float)) and math.isfinite(ppu) and ppu > 0):
        problems.append(f"pxPerUnit {ppu!r} is not a positive number")
    origin = entry.get("originPx")
    if not (isinstance(origin, list) and len(origin) == 2 and all(isinstance(v, (int, float)) and math.isfinite(v) for v in origin)):
        problems.append(f"originPx {origin!r} is not two numbers")
    elif sizes and not (0 <= origin[0] <= sizes[0][0] and 0 <= origin[1] <= sizes[0][1]):
        problems.append(f"originPx {origin} outside the {sizes[0]} canvas")
    cut = []
    for i, f in enumerate(frames):
        a = np.asarray(f.getchannel("A"))
        if a[0].any() or a[-1].any() or a[:, 0].any() or a[:, -1].any():
            cut.append(i)
    if cut:
        problems.append(f"paint on the canvas edge (cut off) in frames {cut[:8]}")
    return {"frames": len(frames), "canvas": list(sizes[0]) if len(sizes) == 1 else None, "problems": problems,
            "ok": not problems}


def check_ground(entry: dict, frames: list[Image.Image]) -> dict:
    """The loop stands on the ground line through the origin (pt in the widget; each frame's lowest paint, alpha >= 128): no
    frame sinks more than CONTACT_BELOW_PT below it, and the loop's lowest paint reaches it (within CONTACT_ABOVE_PT above), so
    an origin that is not the ground point fails. Frames whose lowest paint stands higher than CONTACT_ABOVE_PT are reported
    (`liftedFrames`), not refused: a whole drawing's pixels cannot tell a far foot drawn higher for depth (the illustrator's own
    walking still draws hers 11 px up, 1.2 pt) from a float, which the rig bake tells apart by measuring the shoe parts. Look at
    them in the widget."""
    pt_per_px = points_per_unit() / entry["pxPerUnit"]
    oy = entry["originPx"][1]
    heights = []
    for f in frames:
        rows = np.nonzero((np.asarray(f.getchannel("A")) >= 128).any(axis=1))[0]
        heights.append(float((oy - (int(rows[-1]) + 1)) * pt_per_px))
    lifted = {i: round(h, 2) for i, h in enumerate(heights) if h > CONTACT_ABOVE_PT}
    result = {"lowestPaintAboveGroundPt": [round(min(heights), 3), round(max(heights), 3)],
              "allowedPt": [-CONTACT_BELOW_PT, CONTACT_ABOVE_PT], "liftedFrames": lifted,
              "note": "liftedFrames: frames whose lowest paint stands above the line (a far foot drawn higher for depth, or a "
                      "float): reported, not a breach"}
    result["ok"] = bool(-CONTACT_BELOW_PT <= min(heights) <= CONTACT_ABOVE_PT)
    return result


def check_seam(tiles: list[Image.Image]) -> dict:
    """The step from frame 29 to frame 0 (mean premultiplied difference, levels) against the loop's median step: a loop that
    does not close jumps there once a second."""
    arrays = [np.asarray(t.convert("RGBa"), np.int16) for t in tiles]
    steps = [float(np.abs(arrays[(i + 1) % len(arrays)] - arrays[i]).mean()) for i in range(len(arrays))]
    median = float(np.median(steps[:-1]))
    ratio = CATALOG["checks"]["seamStepRatio"]
    result = {"seamStep": round(steps[-1], 4), "medianStep": round(median, 4), "maxStep": round(max(steps), 4),
              "allowedRatio": ratio}
    result["ok"] = steps[-1] <= ratio * median or steps[-1] <= SEAM_FLOOR
    return result


def check_border(tiles: list[Image.Image]) -> dict:
    margin = CATALOG["checks"]["tileMarginPx"]
    worst = 0
    for t in tiles:
        a = np.asarray(t.getchannel("A"))
        ring = np.ones(a.shape, bool)
        ring[margin:-margin, margin:-margin] = False
        worst = max(worst, int(a[ring].max()))
    return {"tileBorderAlphaMax": worst, "ok": worst == 0}


def check_halo(frames: list[Image.Image], tiles: list[Image.Image], g: dict, copies: int = 1) -> dict:
    """The tile over a light and a dark sky (the widget's) against the frame laid on that sky at full size, then scaled the same
    way: the largest channel difference over every frame (a matte halo or fringe shows as a large one). A relay sequence's
    tile is laid `copies` times (2: what the widget shows at every moment, `resample`), and a single copy is reported too."""
    skies = {"light": (0xDC, 0xE6, 0xEE), "dark": (0x1E, 0x2A, 0x3C)}
    result = {}
    lone = {}
    for label, rgb in skies.items():
        worst = lone_worst = 0
        for frame, tile in zip(frames, tiles):
            direct = laid_then_scaled(frame, rgb, g)
            if copies == 1:
                laid = Image.new("RGBA", tile.size, rgb + (255,))
                laid.alpha_composite(tile)
                worst = max(worst, int(np.abs(np.asarray(laid.convert("RGB"), np.int16) - direct).max()))
            else:
                worst = max(worst, int(np.abs(laid_copies(tile, rgb, copies) - direct).max()))
                lone_worst = max(lone_worst, int(np.abs(laid_copies(tile, rgb, 1) - direct).max()))
        result[f"{label}SkyMaxDelta"] = worst
        lone[f"{label}SkyMaxDelta"] = lone_worst
    result["ok"] = max(result.values()) <= CATALOG["checks"]["haloMaxDelta"]
    if copies > 1:
        result["copies"] = copies
        result["oneCopyOnly"] = dict(lone, note="a lone copy, for a moment when a timer is late: lighter edges and washes, "
                                                "reported, not a breach")
    return result


def laid_then_scaled(frame: Image.Image, rgb, g: dict) -> np.ndarray:
    """The frame laid on a sky of colour `rgb` at full size, then scaled as the tiles are (float, one rounding): what the
    widget would show if the frame were drawn straight onto the sky."""
    rgba = np.asarray(frame, np.float32) / 255
    alpha = rgba[..., 3]
    sky = np.asarray(rgb, np.float32) / 255
    planes = [rgba[..., c] * alpha + sky[c] * (1 - alpha) - sky[c] for c in range(3)]   # relative to the sky: zero round it
    scaled = np.stack([scale_plane(plane, g) + sky[c] for c, plane in enumerate(planes)], axis=-1)
    return np.clip(np.rint(scaled * 255), 0, 255).astype(np.int16)


def check_em_line(folder: Path, fonts: list[dict], upem: int = UNITS_PER_EM) -> list[str]:
    from fontTools.ttLib import TTFont
    problems = []
    for font in fonts:
        f = TTFont(folder / font["file"])
        hhea, os2 = f["hhea"], f["OS/2"]
        if (f["head"].unitsPerEm, hhea.ascent, hhea.descent, hhea.lineGap, os2.sTypoLineGap) != (upem, upem, 0, 0, 0):
            problems.append(f"{font['file']}: the line is not one em high")
    return problems


def check_blink(folder: Path, blink: dict, period: int = 2) -> dict:
    """The shutter: every seconds pair 0 mod `period` (the blink: every even one) the full square, every other one nothing, the
    square one em."""
    from fontTools.ttLib import TTFont
    font = TTFont(folder / blink["file"])
    digits = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
    table = {}
    for subtable in (s for lookup in font["GSUB"].table.LookupList.Lookup for s in lookup.SubTable):
        for first, ligatures in subtable.ligatures.items():
            for ligature in ligatures:
                table[digits.index(first) * 10 + digits.index(ligature.Component[0])] = ligature.LigGlyph
    problems = check_em_line(folder, [blink])
    if font["name"].getDebugName(6) != blink["postScriptName"]:
        problems.append(f"PostScript name {font['name'].getDebugName(6)}")
    wrong = [s for s in range(60) if table.get(s) != ("ligaturefull" if s % period == 0 else "ligatureempty")]
    if wrong:
        problems.append(f"seconds pairs {wrong[:6]} map to the wrong shutter")
    glyph = font["glyf"]["ligaturefull"]
    if (glyph.xMin, glyph.yMin, glyph.xMax, glyph.yMax) != (0, 0, UNITS_PER_EM, UNITS_PER_EM):
        problems.append("the open shutter is not the whole em")
    return {"problems": problems, "ok": not problems}


def check_budget(entry: dict) -> dict:
    """Font bytes against the drawn loops' cap (`FONT_BYTES_CAP`); on screen, every frame decoded at the tile's size plus the
    systemMedium backdrop at the bank's scale, against spec 11.6's 15 MB target (the widget extension's limit is about 30 MB)."""
    limits = CATALOG["checks"]
    w, h = CATALOG["widget"]["families"]["systemMedium"]
    k = entry["scale"]
    backdrop = round(w * k) * round(h * k) * 4
    decoded = entry["edgePx"] ** 2 * 4 * entry["frames"]
    on_screen = decoded + backdrop
    result = {"fontBytes": entry["fontBytes"], "fontBytesCap": FONT_BYTES_CAP, "decodedBytes": decoded,
              "backdropBytes": backdrop, "onScreenBytes": on_screen, "onScreenCap": limits["onScreenBytes"]}
    result["ok"] = entry["fontBytes"] <= result["fontBytesCap"] and on_screen <= limits["onScreenBytes"]
    return result


# MARK: - A bank

def bake_loop(name: str, entry: dict, k: int, out: Path, fonts_only: bool) -> dict:
    originals = [Image.open(p) for p in entry["paths"]]
    has_alpha = all("A" in im.getbands() or "transparency" in im.info for im in originals)
    frames = [im.convert("RGBA") for im in originals]
    checks = {"frames": check_frames(name, entry, frames)}
    if not has_alpha:
        checks["frames"]["problems"].append("a frame without alpha (the tile must be transparent)")
        checks["frames"]["ok"] = False
    if not checks["frames"]["ok"]:
        return {"loop": name, "checks": checks, "ok": False}
    g = tile_geometry(frames, entry["pxPerUnit"], k)
    tiles = [resample(f, g) for f in frames]
    pictures = [wb.png(t) for t in tiles]
    digests = [lanes.picture_digest(p) for p in pictures]
    fonts = pack_loop(pictures, family(name), out / "Fonts")
    origin = [round((entry["originPx"][0] - g["left"]) * g["factor"], 4), round((entry["originPx"][1] - g["top"]) * g["factor"], 4)]
    result = {
        "loop": name, "scale": k, "edgePx": g["edge"], "pxPerUnit": round(reference_px_per_unit(k), 6), "originPx": origin,
        "frames": len(frames), "fonts": [f["postScriptName"] for f in fonts], "files": [f["file"] for f in fonts],
        "fontBytes": sum(f["bytes"] for f in fonts), "pictureDigests": digests,
        "framesDigest": hashlib.sha256("".join(digests).encode()).hexdigest()[:16],
        "fontsDigest": hashlib.sha256("".join(f["sha256"] for f in fonts).encode()).hexdigest()[:16],
        "source": {"canvas": list(frames[0].size), "pxPerUnit": entry["pxPerUnit"], "originPx": entry["originPx"],
                   "sweptBox": list(g["swept"]), "files": [p.name for p in entry["paths"]]},
    }
    if entry.get("standIn"):
        result["standIn"] = entry["standIn"]
    if fonts_only:
        return result
    checks["ground"] = check_ground(entry, frames)
    checks["seam"] = check_seam(tiles)
    checks["border"] = check_border(tiles)
    checks["transparency"] = check_halo(frames, tiles, g)
    font_check = wb.check_fonts({"fonts": fonts, "pictureDigests": digests}, out / "Fonts")
    font_check["problems"] += check_em_line(out / "Fonts", fonts)
    font_check["ok"] = not font_check["problems"]
    checks["fonts"] = font_check
    checks["lanes"] = lanes.simulate("exclusive-loop", [lanes.read_font(out / "Fonts" / f["file"]) for f in fonts], digests,
                                     seconds=120)
    checks["budget"] = check_budget(result)
    result["checks"] = checks
    result["ok"] = all(c["ok"] for c in checks.values())
    return result


def table_entry(bank: dict) -> dict:
    keep = ("scale", "edgePx", "pxPerUnit", "originPx", "frames", "fonts", "files", "fontBytes", "framesDigest", "fontsDigest",
            "standIn")
    return {key: bank[key] for key in keep if key in bank}


def cmd_bake(args) -> int:
    folder = Path(args.frames)
    loops, notes = read_loops(folder)
    out = Path(args.out)
    if out.exists():
        shutil.rmtree(out)
    (out / "Fonts").mkdir(parents=True)
    for note in notes:
        print(f"drawn-bake: {note}")
    banks = [bake_loop(name, loops[name], args.scale, out, args.fonts_only) for name in LOOPS if name in loops]
    sequences = []
    if args.sequences:
        # Several folders: a sequence comes from the first that has it (the drawn frames first, then an assembled stand-in).
        renames = dict(pair.split("=", 1) for pair in args.rename)
        found = {}
        for seq_folder in args.sequences:
            more, seq_notes = read_sequences(Path(seq_folder), renames)
            for name in more:
                if name in found:
                    seq_notes.append(f"sequence {name} of {seq_folder} left out: {found[name]['folder']} has it")
                else:
                    found[name] = dict(more[name], folder=str(seq_folder))
            notes += seq_notes
            for note in seq_notes:
                print(f"drawn-bake: {note}")
        sequences = [bake_sequence(name, found[name], args.scale, out, args.fonts_only) for name in SEQUENCES if name in found]
    blink = pack_blink(out / "Fonts")
    table = {"format": FORMAT, "version": VERSION, "fps": FPS, "lanes": lanes.LANES,
             "note": "Written by tools/widget-bake/drawn_bake.py (bake.sh --drawn); the drawn-figure widget prototype's loops "
                     "(Widget/DrawnFigure/DrawnFigureLoopView.swift): each loop's 30 fonts hold one transparent square tile each, "
                     "originPx its pixel at figure space's origin, placed as the drawn stills are. Each sequence plays over "
                     "seconds at fps on fps x seconds lanes, one font each (the lane's frame and the one before it, on a "
                     "widthPx x heightPx tile, baked for copies laid on each other), shuttered by pulseFont (lanes.py, relay "
                     "sequence).",
             "blinkFont": blink["postScriptName"], "blinkFile": blink["file"],
             "loops": {b["loop"]: table_entry(b) for b in banks if "fonts" in b}}
    if sequences:
        table["sequences"] = {s["sequence"]: sequence_table_entry(s) for s in sequences if "fonts" in s}
    (out / TABLE).write_text(json.dumps(table, indent=1) + "\n")
    if args.fonts_only:
        print(f"drawn-bake: {len(banks)} loop(s), {len(sequences)} sequence(s) (fonts only) -> {out}")
        return 0
    blink_check = check_blink(out / "Fonts", blink)
    report = {"frames": str(folder), "sequencesFolder": args.sequences, "notes": notes, "blink": blink_check,
              "loops": {b["loop"]: {k: v for k, v in b.items() if k != "pictureDigests"} for b in banks},
              "sequences": {s["sequence"]: {k: v for k, v in s.items() if k != "pictureDigests"} for s in sequences}}
    (out / "report.json").write_text(json.dumps(report, indent=1) + "\n")
    failed = [b["loop"] for b in banks if not b["ok"]] + ([] if blink_check["ok"] else ["blink"])
    failed += [s["sequence"] for s in sequences if not s["ok"]]
    for s in sequences:
        c = s["checks"]
        if "widthPx" in s:
            budget = c["budget"]
            print(f"drawn-bake: {s['sequence']:15} {s['frames']} frames ({s['seconds']} s at {s['fps']} fps from {s['sourceFps']}, "
                  f"{s['lanes']} lanes, {3 * s['lanes']} timers), tile {s['widthPx']} x {s['heightPx']} px at {s['scale']}x, "
                  f"fonts {s['fontBytes'] / 1e3:.0f} KB ({budget['picturesStored']} pictures), decoded "
                  f"{budget['decodedBytes'] / 1e6:.2f} MB (every frame once, cropped to its ink; both copies "
                  f"{budget['storedPicturesDecodedBytes'] / 1e6:.2f} MB; whole tiles {budget['wholeTilesWouldDecode'] / 1e6:.2f} "
                  f"MB; shown at once {budget['decodedAtOnceBytes'] / 1e6:.2f} MB), on screen "
                  f"{budget['onScreenBytes'] / 1e6:.2f} MB" + ("  [STAND-IN]" if s.get("standIn") else "")
                  + ("  [ASSEMBLED FROM LOOPS]" if s.get("assembledFromLoops") else ""))
        print(f"drawn-bake: {s['sequence']:15} " + " ".join(f"{n} {'ok' if v['ok'] else 'FAIL'}" for n, v in c.items()))
        played = c.get("lanes", {})
        if "late" in played:
            late = played["late"]
            print(f"drawn-bake: {s['sequence']:15} lanes on time: {played['msWithWrongFrame']} ms off the frame due, "
                  f"{played['msWithNoLane']} with no lane, {played['lanesDrawing']} lanes drawing; every timer up to "
                  f"{late['boundMs']} ms late ({len(late['runs'])} runs of {late['msPerRun']} ms): {late['msWithNoLane']} ms "
                  f"with no lane, {late['msWithWrongFrame']} with a frame not due nor just before, two pictures at most "
                  f"{100 * late['twoPicturesShareMax']:.1f}% of the time; at {late['beyondBound']['boundMs']} ms "
                  f"{late['beyondBound']['msWithNoLaneOrWrongFrame']} ms fail (the bound is one frame)")
        for n, v in c.items():
            if not v["ok"]:
                print(f"drawn-bake: BREACH {s['sequence']} {n}: {json.dumps({k: x for k, x in v.items() if k != 'ok'})[:400]}")
    for b in banks:
        c = b["checks"]
        marks = " ".join(f"{n} {'ok' if v['ok'] else 'FAIL'}" for n, v in c.items())
        if "edgePx" in b:
            budget = c["budget"]
            print(f"drawn-bake: {b['loop']:10} {b['frames']} frames, tile {b['edgePx']} px at {b['scale']}x, fonts "
                  f"{b['fontBytes'] / 1e3:.0f} KB, decoded {budget['decodedBytes'] / 2**20:.2f} MiB, on screen "
                  f"{budget['onScreenBytes'] / 1e6:.2f} MB" + ("  [STAND-IN]" if b.get("standIn") else ""))
        print(f"drawn-bake: {b['loop']:10} {marks}")
        lifted = c.get("ground", {}).get("liftedFrames")
        if lifted:
            print(f"drawn-bake: {b['loop']:10} NOTE {len(lifted)} frame(s) stand above the ground line (pt; a far foot drawn "
                  f"higher for depth, or a float; look at them): {lifted}")
        for n, v in c.items():
            if not v["ok"]:
                print(f"drawn-bake: BREACH {b['loop']} {n}: {json.dumps({k: x for k, x in v.items() if k != 'ok'})[:400]}")
    print(f"drawn-bake: blink {'ok' if blink_check['ok'] else 'FAIL ' + '; '.join(blink_check['problems'])}")
    return 1 if failed else 0


def cmd_compare(args) -> int:
    a, b = Path(args.first), Path(args.second)
    fonts_a = sorted(p.name for p in (a / "Fonts").glob("*.ttf"))
    fonts_b = sorted(p.name for p in (b / "Fonts").glob("*.ttf"))
    if fonts_a != fonts_b:
        print(f"drawn-bake compare: the runs made different font files ({len(fonts_a)} and {len(fonts_b)})")
        return 1
    differ = [n for n in fonts_a if (a / "Fonts" / n).read_bytes() != (b / "Fonts" / n).read_bytes()]
    if (a / TABLE).read_bytes() != (b / TABLE).read_bytes():
        differ.append(TABLE)
    print(f"drawn-bake compare: {len(fonts_a)} fonts and the table, {len(differ)} differ" + (f": {differ[:5]}" if differ else ""))
    return 1 if differ else 0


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
        found[name] = dict(entry, paths=paths, given=given)
    return found, notes


def cmd_assemble(args) -> int:
    made = make_assembled(Path(args.out), Path(args.loops))
    for name, entry in made.items():
        print(f"drawn-bake assemble: {name}: {len(entry['frames'])} frames at {entry['fps']} fps ({entry['seconds']} s), "
              f"ASSEMBLED FROM LOOPS: {entry['assembledFromLoops']}")
    return 0


def make_assembled(out: Path, loops_folder: Path = LOOP_FRAMES) -> dict:
    """The sequences of `ASSEMBLED` cut together from the drawn loops (loops_folder: loops.json and <loop>/frame-NN.png, one
    second at 30 fps each): every loop laid on one canvas with its origin on the sequence's origin (offsets rounded to the
    pixel: at most half a pixel, 0.05 pt), sampled at SEQUENCE_FPS by the sequence's own clock (frame k of a part shows the
    loop's frame nearest k/F s after the sequence's start, mod one second, so the walk's two parts join across the sequence's wrap), hard
    cuts between the parts. Real drawn frames, so not a stand-in; labelled "assembledFromLoops" all the way to the widget's
    table and diagnostic line."""
    source = load(loops_folder / "loops.json")["loops"]
    out.mkdir(parents=True, exist_ok=True)
    entries = {}
    for name, parts in ASSEMBLED.items():
        used = sorted({loop for loop, _ in parts})
        ppu = {source[loop]["pxPerUnit"] for loop in used}
        if len(ppu) != 1:
            raise SystemExit(f"drawn-bake assemble: the loops of {name} are drawn at {sorted(ppu)} px a unit")
        frames = {loop: [Image.open(p).convert("RGBA") for p in frame_paths(loops_folder, loop, {})] for loop in used}
        for loop in used:
            if len(frames[loop]) != FRAMES:
                raise SystemExit(f"drawn-bake assemble: {loop} has {len(frames[loop])} frames, not {FRAMES}")
        ox = math.ceil(max(source[loop]["originPx"][0] for loop in used))
        oy = math.ceil(max(source[loop]["originPx"][1] for loop in used))
        offsets = {loop: (round(ox - source[loop]["originPx"][0]), round(oy - source[loop]["originPx"][1])) for loop in used}
        width = max(offsets[loop][0] + frames[loop][0].width for loop in used)
        height = max(offsets[loop][1] + frames[loop][0].height for loop in used)
        (out / name).mkdir(exist_ok=True)
        names, k = [], 0
        for loop, seconds in parts:
            for _ in range(seconds * SEQUENCE_FPS):
                source_frame = nearest_frame(k, FPS, SEQUENCE_FPS) % FRAMES    # 30 k / F, to the nearer frame
                frame = Image.new("RGBA", (width, height), (0, 0, 0, 0))
                frame.alpha_composite(frames[loop][source_frame], offsets[loop])
                file = f"{name}/frame-{k:03d}.png"
                frame.save(out / file, optimize=True)
                names.append(file)
                k += 1
        label = ", ".join(f"{loop} {seconds} s" for loop, seconds in parts)
        entries[name] = {
            "assembledFromLoops": f"{label}: the drawn 30 fps loops of tools/widget-bake/drawn-frames sampled at "
                                  f"{SEQUENCE_FPS} fps on one canvas, hard cuts between them; not the drawn sequence",
            "fps": SEQUENCE_FPS, "seconds": k // SEQUENCE_FPS, "canvas": [width, height], "pxPerUnit": ppu.pop(),
            "originPx": [float(ox), float(oy)], "frames": names}
    (out / SEQUENCE_INPUT).write_text(json.dumps({"sequences": entries}, indent=1) + "\n")
    return entries


def sequence_geometry(frames: list[Image.Image], source_ppu: float, k: float) -> dict:
    """The sequence's tile: a W x H rectangle round the box the frames sweep, at the widget's scale (tile px), the source
    rectangle it is resampled from (left, top, sideW, sideH; source px, the same factor both ways) and the factor."""
    boxes = [f.getchannel("A").getbbox() for f in frames]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    factor = reference_px_per_unit(k) / source_ppu
    pad = CATALOG["checks"]["tileMarginPx"] + 1 + RESAMPLE_REACH
    width = math.ceil((x1 - x0) * factor) + 2 * pad
    height = math.ceil((y1 - y0) * factor) + 2 * pad
    side_w, side_h = width / factor, height / factor
    return {"width": width, "height": height, "edge": max(width, height), "side": max(side_w, side_h), "sideW": side_w,
            "sideH": side_h, "left": (x0 + x1) / 2 - side_w / 2, "top": (y0 + y1) / 2 - side_h / 2, "factor": factor,
            "swept": (x0, y0, x1, y1)}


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


def nearest_frame(k: int, drawn_fps: int, fps: int) -> int:
    """The drawn frame (at `drawn_fps`) nearest the time of frame k at `fps`: k drawn_fps / fps, rounded half up."""
    return (2 * k * drawn_fps + fps) // (2 * fps)


def sequence_source_frames(drawn_fps: int, fps: int, seconds: int) -> list[int]:
    """The drawn frames a sequence plays at `fps`: for each of its F L frames the drawn one nearest its time (every one when
    the rates are the same; at 10 fps from 12, five frames from every six)."""
    return [nearest_frame(k, drawn_fps, fps) for k in range(fps * seconds)]


def sequence_at_once_pixels(fonts: list[dict], crops: list[tuple], fps: int, seconds: int) -> int:
    """The most picture pixels the lanes' picture timers show at any one moment, open or not (lanes.py: 2F lanes have a
    picture glyph at a time, the others the empty one), from each frame's ink box (`crop_picture`)."""
    step = lanes.TICK // fps
    most = 0
    for j in range(fps * seconds):
        now = j * step + step // 2
        pixels = 0
        for lane, font in enumerate(fonts):
            value = ((now - lane * step) // lanes.TICK) % 60
            picture = lanes.sequence_glyph_for_seconds(value, seconds)
            if picture is not None:
                frame = font["frames"][picture]
                pixels += crops[frame][3] * crops[frame][4]
        most = max(most, pixels)
    return most


def check_sequence_budget(entry: dict) -> dict:
    """Font bytes against the loops' cap per picture stored (`FONT_BYTES_CAP` for 30; a relay sequence stores each frame in
    two lanes' fonts); on screen, every frame of the sequence decoded once at its ink's size (as a loop's every frame is) plus
    the systemMedium backdrop at the bank's scale, against spec 11.6's 15 MB target. Reported too: every stored picture
    decoded (if the system kept both lanes' copies of every frame), what the picture timers show at any one moment, and what
    whole tiles would decode to."""
    limits = CATALOG["checks"]
    w, h = CATALOG["widget"]["families"]["systemMedium"]
    k = entry["scale"]
    backdrop = round(w * k) * round(h * k) * 4
    picture = entry["widthPx"] * entry["heightPx"] * 4
    stored = sum(entry.get("glyphsPerFont", []))
    result = {"fontBytes": entry["fontBytes"], "fontBytesCap": FONT_BYTES_CAP * stored // FRAMES,
              "decodedBytes": entry["framePixels"] * 4, "framesDecoded": entry["frames"],
              "picturesStored": stored, "storedPicturesDecodedBytes": entry["picturePixels"] * 4,
              "decodedAtOnceBytes": entry["atOncePixels"] * 4, "backdropBytes": backdrop,
              "onScreenBytes": entry["framePixels"] * 4 + backdrop, "onScreenCap": limits["onScreenBytes"],
              "wholeTilesWouldDecode": picture * entry["frames"]}
    result["ok"] = entry["fontBytes"] <= result["fontBytesCap"] and result["onScreenBytes"] <= limits["onScreenBytes"]
    return result


def bake_sequence(name: str, entry: dict, k: int, out: Path, fonts_only: bool, fps: int = SEQUENCE_FPS) -> dict:
    """A relay sequence (lanes.py) at `fps` from its drawn frames (at the entry's "fps", sampled at `fps`), its lane fonts and
    its pulse shutter into out/Fonts, and its checks."""
    drawn_fps, seconds = entry.get("fps"), entry.get("seconds")
    if isinstance(seconds, float) and seconds.is_integer():
        seconds = int(seconds)                          # "seconds": 10.0
    result = {"sequence": name, "given": entry.get("given", name), "folder": entry.get("folder")}
    try:
        lanes.check_sequence_plan(fps, seconds)
        if not isinstance(drawn_fps, int) or drawn_fps < fps:
            raise ValueError(f"drawn at {drawn_fps!r} fps: at least the {fps} fps it plays at")
    except (TypeError, ValueError) as error:
        return dict(result, checks={"frames": {"problems": [f"fps {drawn_fps!r}, seconds {seconds!r}: {error}"], "ok": False}},
                    ok=False)
    originals = [Image.open(p) for p in entry["paths"]]
    has_alpha = all("A" in im.getbands() or "transparency" in im.info for im in originals)
    drawn = [im.convert("RGBA") for im in originals]
    checks = {"frames": check_frames(name, entry, drawn, drawn_fps, seconds)}
    if entry.get("canvas") and drawn and list(drawn[0].size) != list(entry["canvas"]):
        checks["frames"]["problems"].append(f"frames {list(drawn[0].size)}, the table says {entry['canvas']}")
        checks["frames"]["ok"] = False
    if not has_alpha:
        checks["frames"]["problems"].append("a frame without alpha (the tile must be transparent)")
        checks["frames"]["ok"] = False
    if not checks["frames"]["ok"]:
        return dict(result, checks=checks, ok=False)
    source_frames = sequence_source_frames(drawn_fps, fps, seconds)
    frames = [drawn[i] for i in source_frames]
    g = sequence_geometry(frames, entry["pxPerUnit"], k)
    tiles = [resample(f, g, SEQUENCE_COPIES) for f in frames]
    digests = sequence_digests(tiles)
    fonts = pack_sequence(tiles, fps, seconds, family(name), out / "Fonts")
    pulse = pack_shutter(out / "Fonts", pulse_family(seconds), seconds)
    crops = [crop_picture(t) for t in tiles]
    origin = [round((entry["originPx"][0] - g["left"]) * g["factor"], 4), round((entry["originPx"][1] - g["top"]) * g["factor"], 4)]
    result.update({
        "scale": k, "fps": fps, "seconds": seconds, "lanes": fps * seconds, "frames": len(frames), "sourceFps": drawn_fps,
        "sourceFrames": source_frames, "copies": SEQUENCE_COPIES, "widthPx": g["width"], "heightPx": g["height"],
        "pxPerUnit": round(reference_px_per_unit(k), 6), "originPx": origin,
        "fonts": [f["postScriptName"] for f in fonts], "files": [f["file"] for f in fonts],
        "pulseFont": pulse["postScriptName"], "pulseFile": pulse["file"],
        "glyphsPerFont": [f["glyphs"] for f in fonts], "picturePixels": sum(f["pixels"] for f in fonts),
        "framePixels": sum(c[3] * c[4] for c in dict.fromkeys(crops)), "atOncePixels": sequence_at_once_pixels(fonts, crops, fps, seconds),
        "fontBytes": sum(f["bytes"] for f in fonts), "pulseBytes": pulse["bytes"], "pictureDigests": digests,
        "framesDigest": hashlib.sha256("".join(digests).encode()).hexdigest()[:16],
        "fontsDigest": hashlib.sha256("".join(f["sha256"] for f in fonts + [pulse]).encode()).hexdigest()[:16],
        "source": {"canvas": list(drawn[0].size), "pxPerUnit": entry["pxPerUnit"], "originPx": entry["originPx"],
                   "sweptBox": list(g["swept"]), "folder": str(Path(entry["paths"][0]).parent.name)},
    })
    for key in ("standIn", "assembledFromLoops"):
        if entry.get(key):
            result[key] = entry[key]
    if fonts_only:
        return result
    checks["ground"] = check_ground(entry, frames)
    checks["seam"] = check_seam(tiles)
    if result.get("assembledFromLoops") and not checks["seam"]["ok"]:
        checks["seam"] = dict(checks["seam"], ok=True, waived="assembled from loops: its cuts, the seam among them, are hard")
    checks["border"] = check_border(tiles)
    checks["transparency"] = check_halo(frames, tiles, g, SEQUENCE_COPIES)
    # None: the empty glyph, for the seconds values a lane shows nothing at (checked against the plan below).
    font_check = wb.check_fonts({"fonts": fonts, "pictureDigests": digests + [None]}, out / "Fonts")
    font_check["problems"] += check_em_line(out / "Fonts", fonts, g["height"])
    tails = [lanes.check_timer_tail(out / "Fonts" / f["file"]) for f in fonts]
    font_check["problems"] += [f"{f['file']}: {p}" for f, t in zip(fonts, tails) for p in t["problems"]]
    font_check["timerTail"] = {"fonts": len(tails), "timerValuesEach": tails[0]["timerValuesChecked"],
                               "advanceUnits": sorted({t["advanceUnits"] for t in tails}),
                               "unitsPerEm": sorted({t["unitsPerEm"] for t in tails})}
    tables = [lanes.read_font(out / "Fonts" / f["file"]) for f in fonts]
    for font, table in zip(fonts, tables):
        held = [digests[f] for f in font["frames"]]
        wanted = [None if (m := lanes.sequence_glyph_for_seconds(s, seconds)) is None else held[m] for s in range(60)]
        if table["seconds"] != wanted:
            font_check["problems"].append(f"{font['file']}: its seconds values do not show frames {font['frames']} as planned")
    font_check["ok"] = not font_check["problems"]
    checks["fonts"] = font_check
    checks["pulse"] = check_blink(out / "Fonts", pulse, seconds)
    checks["lanes"] = lanes.simulate_sequence(tables, digests, fps, seconds, lanes.read_pulse(out / "Fonts" / pulse["file"]))
    checks["budget"] = check_sequence_budget(result)
    result["checks"] = checks
    result["ok"] = all(c["ok"] for c in checks.values())
    return result


def sequence_table_entry(bank: dict) -> dict:
    keep = ("fps", "seconds", "lanes", "frames", "sourceFps", "copies", "scale", "widthPx", "heightPx", "pxPerUnit", "originPx",
            "fonts", "files", "pulseFont", "pulseFile", "fontBytes", "framesDigest", "fontsDigest", "standIn", "assembledFromLoops")
    return {key: bank[key] for key in keep if key in bank}


# MARK: - Install

def prototype_plist(base: Path, files: list[str]) -> bytes:
    """`base` (Widget/Info.plist or App/Info.plist) with the bank's font files added to UIAppFonts: the Internal and Beta
    widget's or app's Info.plist."""
    info = plistlib.loads(base.read_bytes())
    info["UIAppFonts"] = list(info.get("UIAppFonts", [])) + files
    return plistlib.dumps(info, sort_keys=True)


def table_files(table: dict) -> list[str]:
    files = [f for loop in LOOPS if loop in table["loops"] for f in table["loops"][loop]["files"]]
    sequences = table.get("sequences", {})
    files += [f for name in SEQUENCES if name in sequences for f in sequences[name]["files"]]
    # The pulse shutters, one per period (two sequences of the same length share one), then the loops' blink, last.
    files += list(dict.fromkeys(sequences[name]["pulseFile"] for name in SEQUENCES if "pulseFile" in sequences.get(name, {})))
    return files + [table["blinkFile"]]


def cmd_install(args) -> int:
    run = Path(args.run)
    widget = Path(args.widget)
    table = load(run / TABLE)
    report = load(run / "report.json")
    banks = list(report["loops"].values()) + list(report.get("sequences", {}).values())
    if not all(b.get("ok") for b in banks) or not report["blink"]["ok"]:
        print(f"drawn-bake install: {run} has a breach; nothing installed")
        return 1
    for old in widget.glob(f"{PREFIX}*.ttf"):
        old.unlink()
    files = table_files(table)
    for name in files:
        shutil.copyfile(run / "Fonts" / name, widget / name)
    shutil.copyfile(run / TABLE, widget / TABLE)
    write_plists(widget, Path(args.plist), Path(args.app_plist), Path(args.app_out))
    entries = dict(table["loops"], **table.get("sequences", {}))
    stand_in = [name for name, loop in entries.items() if loop.get("standIn")]
    assembled = [name for name, loop in entries.items() if loop.get("assembledFromLoops")]
    print(f"drawn-bake install: {len(files)} fonts, {TABLE} and the two {PLIST}s -> {widget}, {Path(args.app_out).parent}"
          + (f" (STAND-IN: {', '.join(stand_in)}; the release harness refuses it in Internal and Beta)" if stand_in else "")
          + (f" (ASSEMBLED FROM LOOPS: {', '.join(assembled)})" if assembled else ""))
    return 0


def write_plists(widget: Path, widget_base: Path, app_base: Path, app_out: Path) -> list[str]:
    """The Internal and Beta Info.plists from the installed table's fonts: the widget's beside the table, the app's at app_out."""
    files = table_files(load(widget / TABLE))
    (widget / PLIST).write_bytes(prototype_plist(widget_base, files))
    app_out.write_bytes(prototype_plist(app_base, files))
    return files


def cmd_plists(args) -> int:
    files = write_plists(Path(args.widget), Path(args.plist), Path(args.app_plist), Path(args.app_out))
    print(f"drawn-bake plists: {len(files)} fonts in {Path(args.widget) / PLIST} and {args.app_out}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("standin")
    p.add_argument("out")
    p = sub.add_parser("assemble")
    p.add_argument("out")
    p.add_argument("--loops", default=str(LOOP_FRAMES))
    p = sub.add_parser("bake")
    p.add_argument("frames")
    p.add_argument("--out", required=True)
    p.add_argument("--scale", type=int, choices=(2, 3), default=SCALE)
    p.add_argument("--fonts-only", action="store_true")
    p.add_argument("--sequences", action="append", default=[], metavar="SEQ")
    p.add_argument("--as", dest="rename", action="append", default=[], metavar="GIVEN=SEQUENCE")
    p = sub.add_parser("compare")
    p.add_argument("first")
    p.add_argument("second")
    for command in ("install", "plists"):
        p = sub.add_parser(command)
        if command == "install":
            p.add_argument("run")
        p.add_argument("--widget", default=str(WIDGET))
        p.add_argument("--plist", default=str(ROOT / "Widget" / "Info.plist"))
        p.add_argument("--app-plist", default=str(APP / "Info.plist"))
        p.add_argument("--app-out", default=str(APP / PLIST))
    args = parser.parse_args()
    commands = {"standin": cmd_standin, "assemble": cmd_assemble, "bake": cmd_bake, "compare": cmd_compare, "install": cmd_install, "plists": cmd_plists}
    return commands[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
