#!/usr/bin/env python3
"""The drawn-figure loops as timer-font banks (18 November 2026; D-UI-21, the Internal and Beta builds' drawn-figure widget
prototype): a folder of drawn frames and its loops.json become plan A banks (transparent square tiles for the exclusive lane
scheme of examples/widget-animation-mvp/Shared/FigureOverlayAnimation.swift), checked, and described in the table the widget
reads (`drawn-loops.json`). Run by `bake.sh --drawn FRAMES` beside it; the subcommands:

  standin OUT                          a STAND-IN frame folder made from Widget/DrawnFigure/drawn-walking.png (the still slid a
                                       few pixels per frame), labelled as one in its loops.json, so the widget's table and the
                                       release harness say so; never the drawn frames
  bake FRAMES --out RUN [--scale K]    the banks: tiles at K px per pt of the 170 pt reference (default 3, `SCALE`), fonts,
       [--fonts-only]                  the checks, RUN/drawn-loops.json and RUN/report.json; exit 1 on a breach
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
from font_builder import UNITS_PER_EM, build_font, ligature_feature, square_glyph  # noqa: E402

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


def resample(frame: Image.Image, g: dict) -> Image.Image:
    """The frame's source square at the tile's size: area averaging on premultiplied alpha (no matte fringe, no ringing), in
    32-bit float with one rounding at the end, the canvas padded with clear pixels first so the square may reach past it."""
    rgba = np.asarray(frame, np.float32) / 255
    alpha = rgba[..., 3]
    planes = [rgba[..., c] * alpha for c in range(3)] + [alpha]
    r, gg, b, a = (scale_plane(plane, g) for plane in planes)
    colour = np.stack([r, gg, b], axis=-1) / np.maximum(a, 1e-12)[..., None]
    colour = np.where(a[..., None] > 0, colour, 0)
    out = np.concatenate([colour, a[..., None]], axis=-1)
    return Image.fromarray(np.clip(np.rint(out * 255), 0, 255).astype(np.uint8), "RGBA")


def scale_plane(plane: np.ndarray, g: dict) -> np.ndarray:
    """One float plane's source square at the tile's size (Pillow's BOX filter on a mode F image), zeros round it."""
    room = math.ceil(g["side"]) + 2
    padded = np.zeros((plane.shape[0] + 2 * room, plane.shape[1] + 2 * room), np.float32)
    padded[room:room + plane.shape[0], room:room + plane.shape[1]] = plane
    box = (g["left"] + room, g["top"] + room, g["left"] + room + g["side"], g["top"] + room + g["side"])
    return np.asarray(Image.fromarray(padded, "F").resize((g["edge"], g["edge"]), RESAMPLE, box=box), np.float32)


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
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{BLINK_FAMILY}-Regular.ttf"
    feature = ligature_feature(lambda s: "ligaturefull" if s % 2 == 0 else "ligatureempty")
    build_font(BLINK_FAMILY, ["ligatureempty", "ligaturefull"], {"ligaturefull": square_glyph()}, feature, [], path)
    em_line(path)
    return {"file": path.name, "postScriptName": f"{BLINK_FAMILY}-Regular", "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}


# MARK: - Checks

def check_frames(name: str, entry: dict, frames: list[Image.Image]) -> dict:
    sizes = sorted({f.size for f in frames})
    problems = []
    if len(frames) != FRAMES:
        problems.append(f"{len(frames)} frames, not {FRAMES} (one second at {FPS} fps)")
    if entry.get("fps", FPS) != FPS:
        problems.append(f"fps {entry.get('fps')}, not {FPS}")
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


def check_halo(frames: list[Image.Image], tiles: list[Image.Image], g: dict) -> dict:
    """The tile over a light and a dark sky (the widget's) against the frame laid on that sky at full size, then scaled the same
    way: the largest channel difference over every frame (a matte halo or fringe shows as a large one)."""
    skies = {"light": (0xDC, 0xE6, 0xEE), "dark": (0x1E, 0x2A, 0x3C)}
    result = {}
    for label, rgb in skies.items():
        worst = 0
        for frame, tile in zip(frames, tiles):
            laid = Image.new("RGBA", tile.size, rgb + (255,))
            laid.alpha_composite(tile)
            direct = laid_then_scaled(frame, rgb, g)
            worst = max(worst, int(np.abs(np.asarray(laid.convert("RGB"), np.int16) - direct).max()))
        result[f"{label}SkyMaxDelta"] = worst
    result["ok"] = max(result.values()) <= CATALOG["checks"]["haloMaxDelta"]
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


def check_em_line(folder: Path, fonts: list[dict]) -> list[str]:
    from fontTools.ttLib import TTFont
    problems = []
    for font in fonts:
        f = TTFont(folder / font["file"])
        hhea, os2 = f["hhea"], f["OS/2"]
        if (f["head"].unitsPerEm, hhea.ascent, hhea.descent, hhea.lineGap, os2.sTypoLineGap) != (UNITS_PER_EM, UNITS_PER_EM, 0, 0, 0):
            problems.append(f"{font['file']}: the line is not one em high")
    return problems


def check_blink(folder: Path, blink: dict) -> dict:
    """The shutter: every even seconds pair the full square, every odd one nothing, the square one em."""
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
    wrong = [s for s in range(60) if table.get(s) != ("ligaturefull" if s % 2 == 0 else "ligatureempty")]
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
    blink = pack_blink(out / "Fonts")
    table = {"format": FORMAT, "version": VERSION, "fps": FPS, "lanes": lanes.LANES,
             "note": "Written by tools/widget-bake/drawn_bake.py (bake.sh --drawn); the drawn-figure widget prototype's loops "
                     "(Widget/DrawnFigure/DrawnFigureLoopView.swift): each loop's 30 fonts hold one transparent square tile each, "
                     "originPx its pixel at figure space's origin, placed as the drawn stills are.",
             "blinkFont": blink["postScriptName"], "blinkFile": blink["file"],
             "loops": {b["loop"]: table_entry(b) for b in banks if "fonts" in b}}
    (out / TABLE).write_text(json.dumps(table, indent=1) + "\n")
    if args.fonts_only:
        print(f"drawn-bake: {len(banks)} loop(s) (fonts only) -> {out}")
        return 0
    blink_check = check_blink(out / "Fonts", blink)
    report = {"frames": str(folder), "notes": notes, "blink": blink_check,
              "loops": {b["loop"]: {k: v for k, v in b.items() if k != "pictureDigests"} for b in banks}}
    (out / "report.json").write_text(json.dumps(report, indent=1) + "\n")
    failed = [b["loop"] for b in banks if not b["ok"]] + ([] if blink_check["ok"] else ["blink"])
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


# MARK: - Install

def prototype_plist(base: Path, files: list[str]) -> bytes:
    """`base` (Widget/Info.plist or App/Info.plist) with the bank's font files added to UIAppFonts: the Internal and Beta
    widget's or app's Info.plist."""
    info = plistlib.loads(base.read_bytes())
    info["UIAppFonts"] = list(info.get("UIAppFonts", [])) + files
    return plistlib.dumps(info, sort_keys=True)


def table_files(table: dict) -> list[str]:
    files = [f for loop in LOOPS if loop in table["loops"] for f in table["loops"][loop]["files"]]
    return files + [table["blinkFile"]]


def cmd_install(args) -> int:
    run = Path(args.run)
    widget = Path(args.widget)
    table = load(run / TABLE)
    report = load(run / "report.json")
    if not all(b.get("ok") for b in report["loops"].values()) or not report["blink"]["ok"]:
        print(f"drawn-bake install: {run} has a breach; nothing installed")
        return 1
    for old in widget.glob(f"{PREFIX}*.ttf"):
        old.unlink()
    files = table_files(table)
    for name in files:
        shutil.copyfile(run / "Fonts" / name, widget / name)
    shutil.copyfile(run / TABLE, widget / TABLE)
    write_plists(widget, Path(args.plist), Path(args.app_plist), Path(args.app_out))
    stand_in = [name for name, loop in table["loops"].items() if loop.get("standIn")]
    print(f"drawn-bake install: {len(files)} fonts, {TABLE} and the two {PLIST}s -> {widget}, {Path(args.app_out).parent}"
          + (f" (STAND-IN: {', '.join(stand_in)}; the release harness refuses it in Internal and Beta)" if stand_in else ""))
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
    p = sub.add_parser("bake")
    p.add_argument("frames")
    p.add_argument("--out", required=True)
    p.add_argument("--scale", type=int, choices=(2, 3), default=SCALE)
    p.add_argument("--fonts-only", action="store_true")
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
    commands = {"standin": cmd_standin, "bake": cmd_bake, "compare": cmd_compare, "install": cmd_install, "plists": cmd_plists}
    return commands[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
