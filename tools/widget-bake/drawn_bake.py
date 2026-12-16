#!/usr/bin/env python3
"""The drawn-figure loops and sequences as timer-font banks (18 November 2026; D-UI-21, the Internal and Beta builds'
drawn-figure widget prototype): a folder of drawn frames and its loops.json, and the drawn sequences, become relay banks (lanes.py,
"relay sequence"), checked, and described in the table the widget reads (`drawn-loops.json`). Run by `bake.sh --drawn FRAMES`
beside it; the subcommands:

  standin OUT                          a STAND-IN frame folder made from Widget/DrawnFigure/drawn-walking.png (the still slid a
                                       few pixels per frame), labelled as one in its loops.json, so the widget's table and the
                                       release harness say so; never the drawn frames
  assemble OUT                         a sequence folder ASSEMBLED FROM the drawn loops (tools/widget-bake/drawn-frames: walk 4 s,
                                       stand 2 s, standing yawn 2 s, walk 2 s; and stand 2 s, standing yawn 2 s, seated yawn 2 s),
                                       at SEQUENCE_FPS with hard cuts, labelled "assembledFromLoops" (real drawn frames, not a synthetic
                                       stand-in), until the drawn sequences exist
  bake FRAMES --out RUN [--scale K]    the banks: tiles at K px per pt of the 170 pt reference (default 3, `SCALE`), fonts,
       [--sequences SEQ] [--as A=B]    the checks, RUN/drawn-loops.json and RUN/report.json; exit 1 on a breach; with
       [--fonts-only] [--ages DIR]     --sequences, the multi-second sequences in SEQ too (below); --as renames one of them;
       [--cycles DIR]                  with --ages, the drawn ages' clips in DIR too (below); with --cycles, the cycles in DIR.
                                       RUN must be outside the repository and new or an earlier run's (it is replaced)
  compare RUN1 RUN2                    every font of RUN2 and the table byte-identical to RUN1's; exit 1 otherwise
  installed RUN [--widget DIR]         every font RUN's table names, and the table, byte-identical to the ones installed in
                                       Widget/DrawnFigure/ (the committed fonts are the committed frames' bake); exit 1 otherwise
  install RUN [--widget DIR]           the fonts and the table into Widget/DrawnFigure/ (staged first, then the old bank fonts
                                       replaced), and the Internal and Beta Info.plists (`plists`, below)
  plists [--widget DIR]                from the installed table: Widget/DrawnFigure/Info-Prototype.plist (Widget/Info.plist with the
                                       fonts in UIAppFonts, the Internal and Beta widget's) and App/Info-Prototype.plist
                                       (App/Info.plist with the same fonts, the Internal and Beta app's: since 18 November 2026 the
                                       app bundles the fonts too, as the October MVP did, so the system finds them whichever
                                       process draws the timer)

Exit status: 0 done (every check passed); 1 a breach, or runs that differ; 2 a usage or input error (a missing or unreadable
file, a malformed table), with one line saying which.

The frame folder (the frame lanes' output): loops.json with one entry per loop, `walk` (played for the walking drawing, required)
and any of `stand`, `standYawn`, `seated`, `seatedYawn` and `knees` (the other five drawings, WidgetCore's `DrawnFigureLoopName`);
any other loop is reported and left out. Each entry: "pxPerUnit" (image pixels per
figure unit, FigureRig's unit: one pixel of the illustrator's PSD), "originPx" ([x, y], the image pixel at figure space's origin,
the ground point under the standing hip, y down), and its 30 frames (one second at 30 fps): "frames" (file names relative to the
folder), or "dir" (a folder of PNGs, in name order), or else a folder named after the loop, or else the folder's `<loop>*.png`.
Every frame is a transparent PNG on the loop's one canvas. "standIn" (optional, a sentence) marks frames that are not the drawn
ones. The entries may also sit at the top level instead of under "loops".

A loop plays as a relay sequence (20 November 2026, the outside review's W-1: until then the loops played the October MVP's
exclusive lanes, 60 lanes over two seconds each open exactly 1/30 s, every frame change two shutters meeting in the same
instant, which is what flickered on Roger's phone, TestFlight 1975.2): its one drawn second twice over L = 2 seconds (the
shortest period a pulse shutter has) at SEQUENCE_FPS, so 20 lanes and 60 timers where the exclusive lanes had 180, each output
frame the drawn frame nearest its time (frames 0, 3, ..., 27 of the 30, twice), with the shutter of period 2
(LRDrawnPulse2-Regular) every loop shares. Everything below about sequences holds for the loops too.

Checks (each bank; thresholds from catalog.json's "checks" where the rig's banks have the same one): the frames on one canvas
with alpha, no paint on the canvas's edge (cut off); the origin inside the canvas, the clip standing on the ground line through
it and no frame sinking below it (level ground: the drawn figure ignores the slope; frames standing higher are reported); the
seam (the step from the last frame to the first against the median step; waived for a sequence assembled from loops); no paint
on the tile's border; the tile (before its dither) over a light and a dark sky against the frame laid on the same sky at full
size and scaled (a matte halo shows as a large difference); the dither (`check_dither`: binary alpha, the kept colour the drawn
one, the coverage kept over every 8 px block, one to three copies alike); the fonts re-opened (names, all 60 seconds pairs, every picture one of
the bank's, an em-high line so the picture fills its frame exactly, the minutes never in the slot); the lanes played at 1 ms
steps on the bank's own fonts, on time and late (lanes.simulate_sequence); bytes and decoded memory against the budget
(`check_sequence_budget`); and all the fonts together against `TOTAL_FONT_BYTES_CAP`.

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
(12 fps) play their retimed frames where sequences.json gives them ("played": each the nearer drawn frame moved to its time by
optical flow, generation/sequences/tools/retime.py; since 23 November 2026), else the drawn frame nearest each time
(`sequence_source_frames`: one skipped where the rates do not divide); every picture's alpha is dithered (`resample(...,
dither=True)`), so the lanes' one, two or three copies look the same. The folder SEQ: sequences.json with one entry per sequence (under "sequences" or at the
top level), `walkStopStretch` (sequence A: the fine stand and walk, and the motion test) and `tiredYawn` (sequence B: the
tired drawings), each with "fps" (the rate drawn), "seconds", "pxPerUnit", "originPx", optional "canvas", and its frames:
"frames" (a list of file names, or a count) or else SEQ/<name>/*.png in name order; "standIn" marks a synthetic stand-in and
"assembledFromLoops" a sequence cut together from the drawn loops (`assemble`). The tile is a W x H rectangle round the box the
frames sweep (not a square: the figure is tall), at the same 3 px a point, in fonts whose em is the tile's height in units (one
unit one tile pixel) and whose every glyph advances its width, so the widget lays the picture pixel for pixel; each glyph's
picture is its frame's ink alone, placed in the tile (`crop_picture`: sequence A's raised arms make the tile 132 x 244 px, and
its 100 whole tiles would decode to 12.9 MB, its cropped pictures to 6.8). A tile wider than it is high is made as high as it
is wide (the pulse shutter's square is one em, the tile's height: narrower, it would leave the tile's sides unmasked). Checks
above, plus every lane font's seconds values against the plan, the pulse, the lanes played at 1 ms over two sequences and a
minute's wrap on time and with every timer up to a frame late, and memory: every frame decoded once plus the backdrop under
spec 11.6's 15 MB (both lanes' copies and what is shown at once reported).

Ages (27 November 2026; Roger asked for the whole set of drawn ages on the main line to try it on the phone): `--ages DIR`
(tools/widget-bake/drawn-ages) bakes the drawn clips of DIR/ages.json, one entry per "<age>.<action>" (the age one of `AGES`, the action an open name) ("loop":
the folder DIR/<loop> of frame-NN.png and build.json, which gives pxPerUnit, originPx and the canvas; "fps"; "seconds"; an
"originPx" of its own overrides build.json's). A one-second loop is baked as the loops are (its drawn second twice, 20 lanes,
LRDrawnPulse2); a two- or three-second one as a sequence of that period (20 or 30 lanes, LRDrawnPulse2 or LRDrawnPulse3), every
check above applying. Fonts LRDrawn<Age><Action><lane>-Regular (`age_family`); the table's optional "ages": ages[<age>][<action>],
each entry as a loop's or sequence's. The action is an open name (ACTION_FORM): a new pack is one entry in ages.json and a
bake, no code. Without --ages the table and fonts are exactly what they were. tools/widget-bake/drawn-ages/NOTES.md says how
to add a pack or swap one loop.

Cycles (2 December 2026; Roger: "主要是现在把微静的很僵硬的动态问题改掉", the idle states played a loop of a second or two for
hours): `--cycles DIR` (tools/widget-bake/drawn-cycles) bakes the cycles of DIR/cycles.json, one entry per "<age>.<action>" (the
action an open name of the packs' namespace, never a pack's: `idleTiredSeat`), each a period of 20, 30 or 60 s at SEQUENCE_FPS
that rests and acts. Since the night of 2 to 3 December 2026 an entry is composed from the moves table the app plays too
(tools/drawn-moves/moves.json; Roger: "每隔几秒都要变两下", composed from reusable packs): {"moves": "<age>.<state>"} plays that
composition's drawn moves, drawn as the app's SceneIdleTimeline draws them (`compose_cycle`, moves.py's `Random` and `seed`), in
the period that plays them most often a minute ("seconds" sets it). An entry may still be written out: its "steps" fill the
period from second 0, each playing one source's frames in order ("frames", "times") or holding one of them ("hold", "seconds");
a source is one of the child's loops ("loop", FRAMES/loops.json), sequences ("sequence", their frames as they play) or a drawn
pack ("pack", the --ages DIR's ages.json). Its frames are laid on one canvas by their origins (`cycle_canvas`), each distinct one
resampled and dithered once, and played on lanes (lanes.py, cycles): every run of one picture of 1.1 s or more on hold lanes (one
picture, a plain text, between two window shutters of the period, LRDrawnWindow30 for a minute and LRDrawnWindow<k>Of<P>
otherwise: a square for the seconds values s with s mod P below P/2), everything else on relay lanes of the period
(LRDrawnPulse<P>) whose pictures are packed in chain fonts LRDrawnCycle<Age><Action><n> (`cycle_family`; each picture once a
font, and lanes with the same two pictures in one place, so a move played twice is stored once). Checks: the frames, the ground,
the tile's border, the transparency, the dither, every font's seconds values against the plan and its timer tail, both shutters,
the lanes played at 1 ms on the fonts on time, late and a little early (`lanes.simulate_cycle`), and the budget. The table's
optional "cycles": cycles[<age>][<action>] (`cycle_table_entry`: the lanes as "relays" and "holds", the fonts' "values", the
period's "score", and for a composed cycle its "moves" and "plays"). Without --cycles the table and fonts are exactly what they
were.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import plistlib
import re
import shutil
import sys
from fractions import Fraction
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
from font_builder import BASE_GLYPHS, DIGIT_NAMES, UNITS_PER_EM, build_font, ligature_feature, square_glyph  # noqa: E402

FORMAT = "longroad-drawn-loops"
# 2 since 20 November 2026: the loops are relay banks like the sequences (no `fps`, `lanes`, `blinkFont` or `blinkFile` at the
# top; WidgetCore's `DrawnFigureLoops.version`).
VERSION = 2
# The drawn loops' rate and length: one second at 30 fps.
FPS = 30
FRAMES = 30
# The loops a drawing plays (WidgetCore's `DrawnFigureLoopName`, in its order), and their font families:
# LRDrawn<Loop><lane>-Regular, the loop's name with its first letter in capitals (`family`).
LOOPS = ("walk", "stand", "standYawn", "seated", "seatedYawn", "knees")
# A loop's relay period: its drawn second twice (a pulse shutter's period is at least 2 s, lanes.check_sequence_plan).
LOOP_SECONDS = 2
PREFIX = "LRDrawn"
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
# A loop whose median step is at most this (levels) barely moves: since 2 December 2026 the child's stand holds its scarf still
# and keeps only a breath and the outline's shimmer, so its ordinary steps fall to 0.04-0.12 and the ratio to the median means
# nothing. Its seam passes when it is no larger than the loop's own largest other step: one of its small moves, not a jump.
STILL_MEDIAN = 0.1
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
# Every font the table names together, at most (bytes on disk; the review's B-16: each clip's own cap grows with its frames, so
# a third sequence or a longer one would add megabytes unseen). Internal and Beta carry each font twice (the widget and the
# app). Set on 20 November 2026 a little over the bake then (the six relay loops, sequences A and B, three pulse shutters):
# raise it on purpose, never quietly.
# Raised on purpose to 25 MB on 27 November 2026 (16 MB until then; 14.87 MB baked on 20 November 2026, 14.45 MB on 27 November
# before the ages): Roger asked for the whole set of drawn ages on the main line for a test build ("我主要是想把整一套动画都推到主线
# 上，然后合一下看看效果怎么样"). Measured on 27 November 2026 with the ages (tools/widget-bake/drawn-ages/NOTES.md): 22.72 MB in
# 453 fonts with seven age clips; the older man's three-second walk, when it is named, adds about 1.6 MB in 30 fonts (about
# 24.3 MB in 484). Internal and Beta carry every font twice (the widget and the app), so about 49 MB in the bundle. The
# fallback, if that is too much: keep only the grown-up's walk in drawn-ages/ages.json (delete the other entries) and bake
# again: 15.8 MB, under the old 16 MB.
TOTAL_FONT_BYTES_CAP = 25_000_000
# The sequences a drawing plays (WidgetCore's `DrawnFigureSequenceName`, in its order): A for the fine stand and walk (and the
# motion test), B for the tired drawings. Their fonts: LRDrawn<Sequence><lane>-Regular (`family`), and the pulse shutter of
# their period, LRDrawnPulse<L>-Regular (`pulse_family`).
SEQUENCES = ("walkStopStretch", "tiredYawn")
# The frame rate the sequences play at (WidgetCore's `DrawnFigureSequenceLanes.framesPerSecond`): a relay sequence stays whole
# while every timer is up to one frame late (lanes.py), so 10 fps stands up to 100 ms, about what the phone needs (TestFlight
# 1975.2, 19 November 2026). Frames drawn at another rate are sampled at it, each output frame the drawn one nearest its time.
SEQUENCE_FPS = 10
# A relay sequence draws every moment twice (two lanes open, both on the frame due), and once or three times for an instant when
# a timer is late. Until 23 November 2026 its pictures were baked for two copies (alpha 1 - sqrt(1 - a), `resample(...,
# copies=2)`), so a lone copy flashed lighter and three darker wherever the alpha was partial (Roger, TestFlight 2062.2: "会有轻微
# 闪烁"; 14-17 % of the ink's pixels, up to 57 levels on the light sky). Since then every picture's alpha is binary, dithered by
# the blue-noise thresholds of blue_noise.py at the tile's own pixels (`dither`): a pixel is the drawn colour or nothing, so 1, 2
# or 3 copies laid on each other give the very same pixels, and the edges and washes still read soft at 3x. The table says so
# ("alpha": "dithered"); the colour of every pixel kept is the drawn one.
SEQUENCE_COPIES = 1
ALPHA = "dithered"
# The dither check's block (tile px) and the most its coverage may differ from the drawn alpha's (a share of the block): blue
# noise at 64 x 64 holds a flat alpha to within 3 of 64 pixels over any 8 x 8 block (blue_noise.py), the edges' slopes add a
# little; a broken dither (thresholds off the tile's grid, a level dropped) misses by far more.
DITHER_BLOCK = 8
DITHER_BLOCK_ERROR = 0.12
# The probes (23 November 2026): clips the motion test plays beside the others and no drawing does, to compare on the phone.
# `seated15`: the seated loop at 15 fps (its drawn second twice, frames 0, 2, ..., 28: 30 lanes, a frame of lag tolerated is 67
# ms), beside the seated loop at 10 fps, so Roger can see whether 15 fps reads smoother on his phone ("10 fps" / "15 fps").
PROBES = {"seated15": {"loop": "seated", "fps": 15, "family": PREFIX + "ProbeSeated"}}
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
# The sequences whose arms-overhead frames the table records ("overheadFrames": [first, last], frames at F, inclusive; the
# simulator's timed check, tools/widget-sim-check/timed_check.py, judges screenshots against them): sequence A's stretch.
OVERHEAD_SEQUENCES = ("walkStopStretch",)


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


def premultiplied(frame: Image.Image) -> np.ndarray:
    """A frame's pixels as premultiplied float RGBA (0..1)."""
    rgba = np.asarray(frame, np.float32) / 255
    return np.concatenate([rgba[..., :3] * rgba[..., 3:4], rgba[..., 3:4]], axis=-1)


def blend(first: Image.Image, second: Image.Image, weight: float) -> Image.Image:
    """`first` and `second` laid together in premultiplied RGBA, `weight` of the second (0: `first` itself), rounded once to an
    8-bit RGBA frame: a played frame between two drawn ones (`sequence_blend_plan`)."""
    if weight == 0:
        return first
    mixed = (1 - np.float32(weight)) * premultiplied(first) + np.float32(weight) * premultiplied(second)
    a = mixed[..., 3:4]
    colour = np.where(a > 0, mixed[..., :3] / np.maximum(a, 1e-12), 0)
    out = np.concatenate([colour, a], axis=-1)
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


def pulse_family(seconds: int) -> str:
    """A relay sequence's shutter of period L (lanes.py): LRDrawnPulse10 for sequence A's ten seconds."""
    return f"{PULSE_PREFIX}{seconds}"


def pack_shutter(folder: Path, family_name: str, period: int) -> dict:
    """A shutter font: the full em square for seconds values 0 mod `period`, nothing for the others (a relay clip's pulse: its
    L, `lanes.pulse_seconds`; the loops' period is 2)."""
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
    largest = max(steps[:-1])
    ratio = CATALOG["checks"]["seamStepRatio"]
    result = {"seamStep": round(steps[-1], 4), "medianStep": round(median, 4), "maxStep": round(max(steps), 4),
              "allowedRatio": ratio}
    still: bool = median <= STILL_MEDIAN and steps[-1] <= largest * 1.02
    result["ok"] = steps[-1] <= ratio * median or steps[-1] <= SEAM_FLOOR or still
    if still and steps[-1] > ratio * median and steps[-1] > SEAM_FLOOR:
        result["still"] = "a still loop: its seam is no larger than its largest other step"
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


def check_shutter(folder: Path, shutter: dict, period: int) -> dict:
    """A pulse shutter: every seconds pair 0 mod `period` the full square, every other one nothing, the square one em."""
    from fontTools.ttLib import TTFont
    font = TTFont(folder / shutter["file"])
    table = lanes.seconds_ligatures(font)
    problems = check_em_line(folder, [shutter])
    if font["name"].getDebugName(6) != shutter["postScriptName"]:
        problems.append(f"PostScript name {font['name'].getDebugName(6)}")
    wrong = [s for s in range(60) if table.get(s) != ("ligaturefull" if s % period == 0 else "ligatureempty")]
    if wrong:
        problems.append(f"seconds pairs {wrong[:6]} map to the wrong shutter")
    glyph = font["glyf"]["ligaturefull"]
    if (glyph.xMin, glyph.yMin, glyph.xMax, glyph.yMax) != (0, 0, UNITS_PER_EM, UNITS_PER_EM):
        problems.append("the open shutter is not the whole em")
    return {"problems": problems, "ok": not problems}


# MARK: - A bank

def bake_loop(name: str, entry: dict, k: int, out: Path, fonts_only: bool) -> dict:
    """A drawn loop (one second at 30 fps) as a relay bank (20 November 2026, the review's W-1): its second twice over
    LOOP_SECONDS at SEQUENCE_FPS (`bake_sequence`: frames 0, 3, ..., 27 of the 30, twice), 20 lanes, the pulse shutter of period
    2, every sequence check. Its result is a sequence's, with "loop" naming it."""
    paths = list(entry["paths"])
    if len(paths) != FRAMES:
        problem = f"{len(paths)} frames, not {FRAMES} (one second at {FPS} fps)"
        return {"loop": name, "sequence": name, "checks": {"frames": {"problems": [problem], "ok": False}}, "ok": False}
    relay = dict(entry, fps=entry.get("fps", FPS), seconds=LOOP_SECONDS, paths=paths * LOOP_SECONDS, given=name)
    result = bake_sequence(name, relay, k, out, fonts_only)
    result["loop"] = name
    return result


def bake_probe(name: str, loops: dict, k: int, out: Path, fonts_only: bool) -> dict:
    """A probe (`PROBES`): its loop's drawn second twice at the probe's rate, as `bake_loop` does at SEQUENCE_FPS, in the probe's
    own fonts; the loops' pulse of period 2. Its result is a sequence's, with "probe" naming it and "probeOf" its loop."""
    spec = PROBES[name]
    entry = loops[spec["loop"]]
    paths = list(entry["paths"])
    relay = dict(entry, fps=entry.get("fps", FPS), seconds=LOOP_SECONDS, paths=paths * LOOP_SECONDS, given=name)
    result = bake_sequence(name, relay, k, out, fonts_only, fps=spec["fps"], font_family=spec["family"])
    result.update(probe=name, probeOf=spec["loop"])
    return result


def age_family(age: str, role: str) -> str:
    """An age clip's font family: LRDrawnMiddleWalk, LRDrawnOldSeat, LRDrawnChildRun (letters only)."""
    return PREFIX + age[:1].upper() + age[1:] + role[:1].upper() + role[1:]


def age_key(age: str, role: str) -> str:
    return f"{age}.{role}"


def age_clip_order(pairs) -> list[tuple[str, str]]:
    """(age, action) pairs in the table's order: the ages in AGES order, each age's actions sorted (as Swift's `sorted()` and
    Python's agree on ASCII names)."""
    return sorted(pairs, key=lambda pair: (AGES.index(pair[0]), pair[1]))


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


def bake_age(age: str, role: str, entry: dict, k: int, out: Path, fonts_only: bool) -> dict:
    """An age clip as a relay bank: a one-second loop as the loops are (`bake_loop`: its drawn second twice over LOOP_SECONDS,
    the pulse of period 2), a longer one over its own seconds at SEQUENCE_FPS (the pulse of that period); in its own fonts
    (`age_family`), with every check a loop or sequence has. Its result is a sequence's, with "age" and "role"."""
    name = age_key(age, role)
    seconds = entry["seconds"]
    paths = list(entry["paths"])
    problems = list(entry.get("inputProblems", []))
    if seconds == 1 and len(paths) != FRAMES:
        problems.append(f"{len(paths)} frames, not {FRAMES} (one second at {FPS} fps)")
    if problems:
        return {"age": age, "role": role, "loop": entry.get("loop"), "sequence": name,
                "checks": {"frames": {"problems": problems, "ok": False}}, "ok": False}
    if seconds == 1:
        relay = dict(entry, seconds=LOOP_SECONDS, paths=paths * LOOP_SECONDS, given=name)
    else:
        relay = dict(entry, given=name)
    # bake_sequence checks every frame against build.json's canvas, and the count against fps x seconds.
    result = bake_sequence(name, relay, k, out, fonts_only, font_family=age_family(age, role))
    result.update(age=age, role=role, loop=entry["loop"], drawnSeconds=seconds)
    return result


def ages_table(clips: list[dict]) -> dict:
    """The table's "ages": ages[<age>][<action>], each a clip's entry as the loops' and sequences' are."""
    table: dict = {}
    for clip in clips:
        if "fonts" in clip:
            table.setdefault(clip["age"], {})[clip["role"]] = sequence_table_entry(clip)
    return table


def cmd_bake(args) -> int:
    folder = Path(args.frames)
    loops, notes = read_loops(folder)
    if any("=" not in pair for pair in args.rename):
        refuse(f"--as takes GIVEN=SEQUENCE, not {[p for p in args.rename if '=' not in p][0]!r}")
    out = prepare_out(Path(args.out))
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
    probes = [bake_probe(name, loops, args.scale, out, args.fonts_only) for name, spec in PROBES.items() if spec["loop"] in loops]
    ages, cycles = [], []
    if args.ages:
        found, age_notes = read_ages(Path(args.ages))
        notes += age_notes
        for note in age_notes:
            print(f"drawn-bake: {note}")
        pairs = age_clip_order(tuple(key.split(".", 1)) for key in found)
        ages = [bake_age(a, r, found[age_key(a, r)], args.scale, out, args.fonts_only) for a, r in pairs]
    if getattr(args, "cycles", None):
        found, cycle_notes = read_cycles(Path(args.cycles), folder, Path(args.ages) if args.ages else AGE_FRAMES,
                                         Path(args.sequences[0]) if args.sequences else SEQUENCE_FRAMES)
        notes += cycle_notes
        for note in cycle_notes:
            print(f"drawn-bake: {note}")
        pairs = age_clip_order(tuple(key.split(".", 1)) for key in found)
        cycles = [bake_cycle(a, r, found[age_key(a, r)], args.scale, out, args.fonts_only) for a, r in pairs]
    table = {"format": FORMAT, "version": VERSION,
             "note": "Written by tools/widget-bake/drawn_bake.py (bake.sh --drawn); the drawn-figure widget prototype's loops "
                     "and sequences (Widget/DrawnFigure/DrawnFigureLoopView.swift). Each plays over seconds at fps on fps x "
                     "seconds relay lanes, one font each (the lane's frame and the one before it, on a widthPx x heightPx tile, "
                     "its alpha binary and dithered, so any number of copies laid on each other look the same), shuttered by "
                     "pulseFont (lanes.py, relay sequence); originPx is the tile's pixel at figure space's origin, placed as the "
                     "drawn stills are. A loop is its drawn second twice; a probe (probeOf) is a loop at another rate, for the "
                     "motion test only.",
             "loops": {b["loop"]: sequence_table_entry(b) for b in banks if "fonts" in b}}
    if sequences:
        table["sequences"] = {s["sequence"]: sequence_table_entry(s) for s in sequences if "fonts" in s}
    if probes:
        table["probes"] = {p["probe"]: sequence_table_entry(p) for p in probes if "fonts" in p}
    if ages:
        # Only with --ages: without it the table is byte for byte what it was before the ages.
        table["note"] += (" ages[<age>][<action>]: the drawn ages' clips (the ages FigureAgeLevel's raw values, the actions open "
                          "names), each as a loop or sequence is; seconds is its period as it plays.")
        table["ages"] = ages_table(ages)
    if cycles:
        # Only with --cycles (2 December 2026): without it the table is byte for byte what it was before the cycles.
        table["note"] += (" cycles[<age>][<action>]: a cycle of seconds (20, 30 or 60) that rests and acts (lanes.py, cycles): "
                          "relays are relay lanes of that period whose pictures turn from value - 1 to value of their chain "
                          "font at frame / fps, holds are hold lanes drawing one value over frames [opens, closes) of every "
                          "period through windowFont; values[f][s] is the picture font f draws for seconds value s, score the "
                          "pictures of the period's frames as [count, picture] runs; moves and plays, where given, the "
                          "composition of tools/drawn-moves/moves.json it plays.")
        table["cycles"] = cycles_table(cycles)
    (out / TABLE).write_text(json.dumps(table, indent=1) + "\n")
    if args.fonts_only:
        print(f"drawn-bake: {len(banks)} loop(s), {len(sequences)} sequence(s), {len(probes)} probe(s), {len(ages)} age "
              f"clip(s), {len(cycles)} cycle(s) (fonts only) -> {out}")
        return 0
    total = check_total(out, table)
    report = {"frames": str(folder), "sequencesFolder": args.sequences, "agesFolder": args.ages,
              "cyclesFolder": getattr(args, "cycles", None), "notes": notes,
              "environment": environment(),
              "total": total,
              "loops": {b["loop"]: {k: v for k, v in b.items() if k != "pictureDigests"} for b in banks},
              "sequences": {s["sequence"]: {k: v for k, v in s.items() if k != "pictureDigests"} for s in sequences},
              "probes": {p["probe"]: {k: v for k, v in p.items() if k != "pictureDigests"} for p in probes}}
    if ages:
        report["ages"] = {a["sequence"]: {k: v for k, v in a.items() if k != "pictureDigests"} for a in ages}
    if cycles:
        report["cycles"] = {c["cycle"]: {k: v for k, v in c.items() if k != "pictureDigests"} for c in cycles}
    (out / "report.json").write_text(json.dumps(report, indent=1) + "\n")
    failed = ([b["loop"] for b in banks if not b["ok"]] + [s["sequence"] for s in sequences if not s["ok"]]
              + [p["probe"] for p in probes if not p["ok"]] + [a["sequence"] for a in ages if not a["ok"]]
              + [c["cycle"] for c in cycles if not c["ok"]])
    for bank in banks:
        print_clip("loop", bank["loop"], bank)
    for s in sequences:
        print_clip("sequence", s["sequence"], s)
    for p in probes:
        print_clip("probe", p["probe"], p)
    for a in ages:
        print_clip("age clip", a["sequence"], a)
    for c in cycles:
        print_cycle(c["cycle"], c)
    print(f"drawn-bake: {total['fonts']} fonts, {total['fontBytes'] / 1e6:.2f} MB together (at most "
          f"{total['cap'] / 1e6:.2f} MB): {'ok' if total['ok'] else 'BREACH'}")
    if not total["ok"]:
        failed.append("total")
    return 1 if failed else 0


def print_clip(kind: str, name: str, bank: dict) -> None:
    """One clip's lines of the bake's output: its size and memory, its checks, how its lanes played, and every breach."""
    c = bank["checks"]
    if "widthPx" in bank:
        budget = c["budget"]
        print(f"drawn-bake: {kind} {name:15} {bank['frames']} frames ({bank['seconds']} s at {bank['fps']} fps from "
              f"{bank['sourceFps']}, {bank['lanes']} lanes, {3 * bank['lanes']} timers), tile {bank['widthPx']} x "
              f"{bank['heightPx']} px at {bank['scale']}x, fonts {bank['fontBytes'] / 1e3:.0f} KB ({budget['picturesStored']} "
              f"pictures), decoded {budget['decodedBytes'] / 1e6:.2f} MB (every frame once, cropped to its ink; both copies "
              f"{budget['storedPicturesDecodedBytes'] / 1e6:.2f} MB; whole tiles {budget['wholeTilesWouldDecode'] / 1e6:.2f} "
              f"MB; shown at once {budget['decodedAtOnceBytes'] / 1e6:.2f} MB), on screen "
              f"{budget['onScreenBytes'] / 1e6:.2f} MB" + ("  [STAND-IN]" if bank.get("standIn") else "")
              + ("  [ASSEMBLED FROM LOOPS]" if bank.get("assembledFromLoops") else ""))
    print(f"drawn-bake: {kind} {name:15} " + " ".join(f"{n} {'ok' if v['ok'] else 'FAIL'}" for n, v in c.items()))
    if "dither" in c:
        d = c["dither"]
        copies = c.get("lanes", {}).get("copies", {})
        print(f"drawn-bake: {kind} {name:15} alpha dithered: {100 * d['partialInkShareBefore']:.1f}% of the ink was partly "
              f"transparent; now {d['pixelsNotBinary']} pixels not 0 or 255, 1 or 3 copies against 2 at most "
              f"{d['oneOrThreeCopiesVsTwoMaxDelta']} levels (the fonts' pictures: "
              f"{copies.get('oneOrThreeVsTwoMaxDelta', '?')}), {d['blockPx']} px blocks within "
              f"{100 * d['blockCoverageErrorMax']:.1f}% of the drawn coverage (mean {100 * d['blockCoverageErrorMean']:.1f}%); "
              f"{bank.get('resampling', '')}")
    played = c.get("lanes", {})
    if "late" in played:
        late = played["late"]
        print(f"drawn-bake: {kind} {name:15} lanes on time: {played['msWithWrongFrame']} ms off the frame due, "
              f"{played['msWithNoLane']} with no lane, {played['lanesDrawing']} lanes drawing; every timer up to "
              f"{late['boundMs']} ms late ({len(late['runs'])} runs of {late['msPerRun']} ms): {late['msWithNoLane']} ms "
              f"with no lane, {late['msWithWrongFrame']} with a frame not due nor just before, two pictures at most "
              f"{100 * late['twoPicturesShareMax']:.1f}% of the time, one lane at most {100 * late['oneLaneShareMax']:.1f}%, "
              f"three at most {100 * late['threeLanesShareMax']:.1f}%; at {late['beyondBound']['boundMs']} ms "
              f"{late['beyondBound']['msWithNoLaneOrWrongFrame']} ms fail (the bound is one frame)")
    lifted = c.get("ground", {}).get("liftedFrames")
    if lifted:
        print(f"drawn-bake: {kind} {name:15} NOTE {len(lifted)} frame(s) stand above the ground line (pt; a far foot drawn "
              f"higher for depth, or a float; look at them): {lifted}")
    for n, v in c.items():
        if not v["ok"]:
            print(f"drawn-bake: BREACH {name} {n}: {json.dumps({k: x for k, x in v.items() if k != 'ok'})[:400]}")


def check_total(out: Path, table: dict) -> dict:
    """Every font the table names, together, against `TOTAL_FONT_BYTES_CAP`."""
    files = table_files(table)
    total = sum((out / "Fonts" / f).stat().st_size for f in files)
    return {"fonts": len(files), "fontBytes": total, "cap": TOTAL_FONT_BYTES_CAP, "ok": total <= TOTAL_FONT_BYTES_CAP}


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


# What an earlier run leaves in its folder (cmd_bake, bake.sh's compare.txt, tests.txt and installed.txt).
RUN_FILES = {TABLE, "report.json", "Fonts", "compare.txt", "tests.txt", "installed.txt"}


def prepare_out(out: Path) -> Path:
    """The run folder, emptied (the review's B-23): refused inside the repository (a mistyped --out would delete part of it) and
    where it holds anything an earlier run does not leave there; nothing is removed then."""
    out = out.resolve()
    if out == ROOT or ROOT in out.parents:
        refuse(f"--out {out} is inside the repository: give a folder outside it (bake.sh uses WIDGET_BAKE_OUT)")
    if out.exists():
        if not out.is_dir():
            refuse(f"--out {out} is a file")
        stray = sorted(p.name for p in out.iterdir() if p.name not in RUN_FILES)
        if stray:
            refuse(f"--out {out} holds {stray[:3]}: not an earlier bake's folder, so nothing is removed")
        shutil.rmtree(out)
    (out / "Fonts").mkdir(parents=True)
    return out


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
        played = entry.get("played")
        extra = {}
        if isinstance(played, dict) and isinstance(played.get("frames"), list):
            # The frames retimed to the played rate (generation/sequences/tools/retime.py), played as they are.
            extra = {"playedPaths": [folder / f for f in played["frames"]], "playedFps": played.get("fps")}
        found[name] = dict(entry, paths=paths, given=given, **extra)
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
    # The pulse shutter's square is one em, the tile's height: in a tile wider than that it would leave the sides unmasked (the
    # review's B-12), so a wide tile is made as high as it is wide, the room shared above and below. Sequences A and B and the
    # loops are taller than wide; nothing of theirs changes.
    height = max(height, width)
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
    """The drawn frame nearest each played frame's time (every one when the rates divide: a loop's 30 fps at 10 or 15; at 10
    fps from 12, five of every six, a drawn frame skipped twice a second: the hitch of the outside review's B-39). What the bake
    plays for a clip without retimed frames (`played_frames`)."""
    return [nearest_frame(k, drawn_fps, fps) for k in range(fps * seconds)]


def sequence_blend_plan(drawn_fps: int, fps: int, seconds: int) -> list[tuple[int, int, float]]:
    """Each played frame (F L of them) as (i, j, w): drawn frames i and j = i + 1 (mod the drawn count) laid together with w of
    j (`blend`), at the played frame's own time k drawn_fps / F. Tried on 23 November 2026 against the hitch and not used: two
    poses laid together show two half-transparent legs at every stride, sharp only every fifth frame (a pulse twice a second;
    docs/reviews/2026-11-24-widget-black-and-flutter/cadence.png). Kept for that sheet (flutter_sheets.py). The sequences play
    frames retimed by optical flow instead (`played_frames`)."""
    count = drawn_fps * seconds
    plan = []
    for k in range(fps * seconds):
        i, rest = divmod(k * drawn_fps, fps)
        plan.append((i % count, (i + 1) % count, rest / fps))
    return plan


RETIMED = "optical flow (tools/widget-bake/generation/sequences/tools/retime.py)"


def played_frames(drawn: list[Image.Image], drawn_fps: int, fps: int, seconds: int,
                  retimed: list[Image.Image] | None = None) -> tuple[list[Image.Image], list, str]:
    """The frames a clip plays at `fps`, which drawn frame each is (for the report), and how they were made: the retimed frames
    when the clip has them (a sequence's "played" frames, each the nearer drawn frame moved to its time by optical flow, 24
    November 2026: the review's B-39), else the drawn frames themselves where the rates divide, else the nearest drawn frame
    (a skip where they do not: retime the clip)."""
    if retimed is not None:
        return list(retimed), [round(k * drawn_fps / fps, 4) for k in range(fps * seconds)], RETIMED
    sources = sequence_source_frames(drawn_fps, fps, seconds)
    how = "drawn frames" if drawn_fps % fps == 0 else "nearest drawn frame (one skipped where the rates do not divide)"
    return [drawn[i] for i in sources], sources, how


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


def bake_sequence(name: str, entry: dict, k: int, out: Path, fonts_only: bool, fps: int = SEQUENCE_FPS,
                  font_family: str | None = None) -> dict:
    """A relay sequence (lanes.py) at `fps` from its drawn frames (at the entry's "fps", resampled at `fps` by
    `sequence_blend_plan`), its alpha dithered (`resample(..., dither=True)`), its lane fonts (`font_family`, by default the
    name's, `family`) and its pulse shutter into out/Fonts, and its checks."""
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
    retimed = None
    if entry.get("playedPaths") is not None:
        retimed = [Image.open(path).convert("RGBA") for path in entry["playedPaths"]]
        if len(retimed) != fps * seconds or entry.get("playedFps") != fps or any(im.size != drawn[0].size for im in retimed):
            checks["frames"]["problems"].append(f"{len(retimed)} played frames at {entry.get('playedFps')} fps, not {fps * seconds} "
                                                f"at {fps} on the drawn frames' canvas")
            return dict(result, checks=dict(checks, frames=dict(checks["frames"], ok=False)), ok=False)
    frames, source_frames, resampling = played_frames(drawn, drawn_fps, fps, seconds, retimed)
    g = sequence_geometry(frames, entry["pxPerUnit"], k)
    smooth = [resample(f, g) for f in frames]
    tiles = [resample(f, g, dither=True) for f in frames]
    faint = [i for i, t in enumerate(tiles) if t.getchannel("A").getbbox() is None]
    if faint:
        checks["frames"]["problems"].append(f"frames {faint[:8]} have no paint left at the tile's size (too faint)")
        return dict(result, checks=dict(checks, frames=dict(checks["frames"], ok=False)), ok=False)
    digests = sequence_digests(tiles)
    fonts = pack_sequence(tiles, fps, seconds, font_family or family(name), out / "Fonts")
    pulse = pack_shutter(out / "Fonts", pulse_family(seconds), seconds)
    crops = [crop_picture(t) for t in tiles]
    origin = [round((entry["originPx"][0] - g["left"]) * g["factor"], 4), round((entry["originPx"][1] - g["top"]) * g["factor"], 4)]
    result.update({
        "scale": k, "fps": fps, "seconds": seconds, "lanes": fps * seconds, "frames": len(frames), "sourceFps": drawn_fps,
        "sourceFrames": source_frames, "resampling": resampling, "alpha": ALPHA, "widthPx": g["width"], "heightPx": g["height"],
        "pxPerUnit": round(reference_px_per_unit(k), 6), "originPx": origin,
        "fonts": [f["postScriptName"] for f in fonts], "files": [f["file"] for f in fonts],
        "pulseFont": pulse["postScriptName"], "pulseFile": pulse["file"],
        "glyphsPerFont": [f["glyphs"] for f in fonts], "picturePixels": sum(f["pixels"] for f in fonts),
        "framePixels": sum(c[3] * c[4] for c in dict.fromkeys(crops)), "atOncePixels": sequence_at_once_pixels(fonts, crops, fps, seconds),
        "fontBytes": sum(f["bytes"] for f in fonts), "pulseBytes": pulse["bytes"], "pictureDigests": digests,
        "framesDigest": hashlib.sha256("".join(digests).encode()).hexdigest()[:16],
        "fontsDigest": hashlib.sha256("".join(f["sha256"] for f in fonts + [pulse]).encode()).hexdigest()[:16],
        "inputDigest": input_digest(entry["paths"] + list(entry.get("playedPaths") or [])),
        "source": {"canvas": list(drawn[0].size), "pxPerUnit": entry["pxPerUnit"], "originPx": entry["originPx"],
                   "sweptBox": list(g["swept"]), "folder": str(Path(entry["paths"][0]).parent.name)},
    })
    for key in ("standIn", "assembledFromLoops"):
        if entry.get(key):
            result[key] = entry[key]
    if name in OVERHEAD_SEQUENCES:
        overhead = overhead_frames(frames)
        if overhead is not None:
            result["overheadFrames"] = overhead
    if fonts_only:
        return result
    checks["ground"] = check_ground(entry, frames)
    checks["seam"] = check_seam(tiles)
    if result.get("assembledFromLoops") and not checks["seam"]["ok"]:
        checks["seam"] = dict(checks["seam"], ok=True, waived="assembled from loops: its cuts, the seam among them, are hard")
    checks["border"] = check_border(tiles)
    # The resample against the frame laid on the sky (no matte fringe), before the dither; then the dither against it.
    checks["transparency"] = check_halo(frames, smooth, g, SEQUENCE_COPIES)
    checks["dither"] = check_dither(smooth, tiles)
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
    checks["pulse"] = check_shutter(out / "Fonts", pulse, seconds)
    pictures = {}
    for font in fonts:
        pictures.update(lanes.read_pictures(out / "Fonts" / font["file"]))
    checks["lanes"] = lanes.simulate_sequence(tables, digests, fps, seconds, lanes.read_pulse(out / "Fonts" / pulse["file"]),
                                              pictures=pictures)
    checks["budget"] = check_sequence_budget(result)
    result["checks"] = checks
    result["ok"] = all(c["ok"] for c in checks.values())
    return result


def overhead_frames(frames: list[Image.Image]) -> list[int] | None:
    """The played frames with the arms overhead, [first, last] (inclusive), as tools/widget-sim-check/timed_check.py finds them:
    each frame's ink top (its first row with alpha above 0), and the frames whose top is above the middle between the highest
    and the lowest; None when those are not one run of frames (the timed check's two states would not fit)."""
    tops = [f.getchannel("A").getbbox()[1] for f in frames]
    middle = (min(tops) + max(tops)) / 2
    overhead = [k for k, top in enumerate(tops) if top < middle]
    if not overhead or overhead != list(range(overhead[0], overhead[-1] + 1)):
        return None
    return [overhead[0], overhead[-1]]


CYCLE_INPUT = "cycles.json"
CYCLE_FRAMES = HERE / "drawn-cycles"
SEQUENCE_FRAMES = HERE / "drawn-sequences"
# The app's frames' table (tools/drawn-home/pack.py): the clips the moves table names, their rates and frames.
APP_TABLE = ROOT / "App" / "DrawnHome" / "drawn-home.json"
# A cycle's picture fonts: LRDrawnCycle<Age><Action><n>-Regular (`cycle_family`); its relay lanes' shutter is the pulse of its
# period (`pulse_family(P)`), its hold lanes' the window shutter of its period (`window_family`).
CYCLE_PREFIX = PREFIX + "Cycle"
WINDOW_PREFIX = PREFIX + "Window"


def cycle_family(age: str, action: str) -> str:
    """A cycle's picture fonts' family: LRDrawnCycleChildIdleTiredSeat (letters only)."""
    return CYCLE_PREFIX + age[:1].upper() + age[1:] + action[:1].upper() + action[1:]


def window_family(square: int, period: int = lanes.CYCLE_SECONDS) -> str:
    """The hold lanes' window shutter of `square` seconds every `period` (lanes.py, cycles): LRDrawnWindow30 for a minute's,
    LRDrawnWindow10Of20 for a 20-second cycle's."""
    return f"{WINDOW_PREFIX}{square}" if period == lanes.CYCLE_SECONDS else f"{WINDOW_PREFIX}{square}Of{period}"


def pack_window(folder: Path, square: int, period: int = lanes.CYCLE_SECONDS) -> dict:
    """A window shutter font: the full em square for the seconds values s with s mod `period` in 0 .. square - 1, nothing for
    the others (`lanes.window_seconds`)."""
    folder.mkdir(parents=True, exist_ok=True)
    family_name = window_family(square, period)
    path = folder / f"{family_name}-Regular.ttf"
    feature = ligature_feature(lambda s: "ligaturefull" if lanes.window_seconds(s, square, period) else "ligatureempty")
    build_font(family_name, ["ligatureempty", "ligaturefull"], {"ligaturefull": square_glyph()}, feature, [], path)
    em_line(path)
    return {"file": path.name, "postScriptName": f"{family_name}-Regular", "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "square": square, "period": period}


def check_window(folder: Path, shutter: dict, square: int, period: int = lanes.CYCLE_SECONDS) -> dict:
    """A window shutter: the seconds pairs s with s mod `period` in 0 .. square - 1 the full square, every other one nothing,
    the square one em."""
    from fontTools.ttLib import TTFont
    font = TTFont(folder / shutter["file"])
    table = lanes.seconds_ligatures(font)
    problems = check_em_line(folder, [shutter])
    if font["name"].getDebugName(6) != shutter["postScriptName"]:
        problems.append(f"PostScript name {font['name'].getDebugName(6)}")
    wrong = [s for s in range(60)
             if table.get(s) != ("ligaturefull" if lanes.window_seconds(s, square, period) else "ligatureempty")]
    if wrong:
        problems.append(f"seconds pairs {wrong[:6]} map to the wrong shutter")
    glyph = font["glyf"]["ligaturefull"]
    if (glyph.xMin, glyph.yMin, glyph.xMax, glyph.yMax) != (0, 0, UNITS_PER_EM, UNITS_PER_EM):
        problems.append("the open shutter is not the whole em")
    return {"problems": problems, "ok": not problems}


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


def half_up(value) -> int:
    """`value` (a Fraction or a number from 0 up) rounded to the nearest whole number, halves up."""
    return math.floor(value + Fraction(1, 2))


def widget_pick(name: str, weight: float, move: dict, clip: dict, source: dict, fps: int) -> dict | None:
    """One drawn move as the widget plays it at `fps`: the source frames of each of its frames (its clip's frames first ..
    last at the app's rate, `clip["fps"]`, sampled at `fps` from the frames drawn at `source["fps"]`, `times` over), where its
    hold frame falls among them, and its weight and cooldown. None when the source has no such frames."""
    rate, count, drawn = clip["fps"], len(clip["frames"]), source.get("fps")
    first, last = move.get("frames", [0, count - 1])
    if not isinstance(drawn, int) or drawn < fps or not source["paths"]:
        return None
    span = Fraction(last - first + 1, rate)
    one_pass = [half_up((Fraction(first, rate) + Fraction(j, fps)) * drawn) for j in range(half_up(span * fps))]
    if not one_pass or one_pass[-1] >= len(source["paths"]):
        return None
    hold = None
    if move.get("hold"):
        index = min(len(one_pass) - 1, half_up(Fraction(move["hold"]["frame"] - first, rate) * fps))
        hold = (index, tuple(move["hold"]["seconds"]))
    return {"move": name, "weight": weight, "frames": one_pass * move.get("times", 1), "hold": hold,
            "cooldown": tuple(move["cooldown"])}


def compose_cycle(key: str, table: dict, clips: dict, sources: dict, seconds: int, fps: int) -> dict:
    """The widget's cycle of `seconds` for the composition `key` (`<age>.<state>`) of the moves table `table`
    (tools/drawn-moves/moves.json; `clips`: the app's clips it names, App/DrawnHome/drawn-home.json): its moves drawn as the
    app's timeline draws them from a glance at 0 (SceneRendering's SceneIdleTimeline: the same seed, `moves.seed(key)`, and
    the same draws, mulberry32), the first `first` after second 0, each by weight among the moves ready, never the one just
    played while another is ready, each `every` after the one before ends and not before its own cooldown, at `fps` instead of
    the app's rate; then the most of them, in order from the first, that the period holds round its end (`period_holds`;
    drawing goes on while the moves end inside the period, since a longer run may hold where a shorter one did not: a yawn, a
    stretch and a yawn would open the next period with the move it closed with, a fourth move ends that):
    - each ends inside the period, so its first frame shows the rest (the UI tests freeze the figure at time 0);
    - the rest across the period's end is at least the shortest `every`, every move waits at least its shortest cooldown
      before it plays again in the next period, and the last move is not the first while another is drawn;
    - the lanes (`lanes.cycle_plan`, each distinct frame a picture) are at most SEQUENCE_MAX_LANES.
    A hold too short for hold lanes (`lanes.hold_min_frames`, with its frame) is not played: each of its frames would cost a
    relay lane. Returns its steps (the rest held between the moves: a cycle's recipe, as cycles.json's "steps"), its plays
    (move, start and length in seconds) and its rest; no plays when none fits or none is drawn."""
    idle = table["idles"][key]
    rest = move_source(idle["rest"])
    picks = []
    for name in sorted(idle["moves"]):                      # SceneIdleCell's order
        weight, move = idle["moves"][name], table["moves"].get(name)
        if weight <= 0 or move is None or move["clip"] not in clips or move_source(move["clip"]) not in sources:
            continue
        pick = widget_pick(name, weight, move, clips[move["clip"]], sources[move_source(move["clip"])], fps)
        if pick is not None:
            picks.append(dict(pick, source=move_source(move["clip"])))
    count = seconds * fps
    result = {"rest": rest, "plays": [], "steps": [], "moves": key}
    if not picks or rest not in sources:
        return result

    def frames_of(seconds_value: float) -> int:
        return half_up(Fraction(seconds_value) * fps)

    random = moves_table.Random(moves_table.seed(key))
    upcoming = frames_of(random.uniform(idle["first"]))
    last, ready, drawn, plays = None, {}, [], []
    shortest_every = frames_of(idle["every"][0])
    while True:
        choices = [p for p in picks if last is None or p["move"] != last] if any(p["move"] != last for p in picks) else picks
        readiness = [ready.get(p["move"], -math.inf) for p in choices]
        start = max(upcoming, min(readiness))
        eligible = [p for p in choices if ready.get(p["move"], -math.inf) <= start]
        remaining = random.next() * sum(p["weight"] for p in eligible)
        picked = eligible[-1]
        for choice in eligible:
            remaining -= choice["weight"]
            if remaining < 0:
                picked = choice
                break
        frames = list(picked["frames"])
        if picked["hold"] is not None:
            index, span = picked["hold"]
            extra = frames_of(random.uniform(span))
            if extra + 1 >= lanes.hold_min_frames(fps):
                frames[index + 1:index + 1] = [frames[index]] * extra
        end = start + len(frames)
        ready[picked["move"]] = end + frames_of(random.uniform(picked["cooldown"]))
        last = picked["move"]
        upcoming = end + frames_of(random.uniform(idle["every"]))
        if end > count:
            break
        drawn = drawn + [{"move": picked["move"], "source": picked["source"], "start": start, "frames": frames,
                          "cooldown": frames_of(picked["cooldown"][0])}]
        if period_holds(drawn, count, shortest_every, len({p["move"] for p in picks}) > 1, rest, fps, seconds):
            plays = drawn
    steps, cursor = [], 0
    for play in plays:
        if play["start"] > cursor:
            steps.append(source_step(rest, hold=0, frames=play["start"] - cursor, fps=fps))
        steps.append(source_step(play["source"], indices=play["frames"]))
        cursor = play["start"] + len(play["frames"])
    if cursor < count:
        steps.append(source_step(rest, hold=0, frames=count - cursor, fps=fps))
    result["plays"] = [{"move": p["move"], "start": p["start"] / fps, "seconds": len(p["frames"]) / fps} for p in plays]
    result["steps"] = steps if plays else []
    return result


def period_holds(plays: list[dict], count: int, shortest_every: int, several: bool, rest: str, fps: int, seconds: int) -> bool:
    """Whether `plays` (in order, frames from second 0) make a cycle of `count` frames (`compose_cycle`): each inside the period,
    the rest across its end at least `shortest_every` frames, each move's next play (the next period's first) at least its
    shortest cooldown after its last, the last move not the first when `several` moves are drawn, and lanes enough."""
    first, last = plays[0], plays[-1]
    end = last["start"] + len(last["frames"])
    if first["start"] < 1 or end > count or count - end + first["start"] < shortest_every:
        return False
    if several and len(plays) > 1 and last["move"] == first["move"]:
        return False
    for move in {p["move"] for p in plays}:
        mine = [p for p in plays if p["move"] == move]
        if mine[0]["start"] + count - (mine[-1]["start"] + len(mine[-1]["frames"])) < mine[0]["cooldown"]:
            return False
    codes = [(rest, 0)] * count
    for play in plays:
        codes[play["start"]:play["start"] + len(play["frames"])] = [(play["source"], i) for i in play["frames"]]
    try:
        lanes.cycle_plan(codes, fps, seconds=seconds)
    except ValueError:
        return False
    return True


def source_step(source: str, hold: int | None = None, frames: int = 0, fps: int = SEQUENCE_FPS,
                indices: list[int] | None = None) -> dict:
    """One step of a cycle's recipe on `source` ("loop:stand"): its frame `hold` held `frames` frames, or its frames `indices`
    played once."""
    kind, _, name = source.partition(":")
    step = {kind: name}
    if hold is not None:
        step.update(hold=hold, seconds=round(frames / fps, 6))
    else:
        step["frames"] = list(indices)
    return step


def read_cycles(folder: Path, loops_folder: Path = LOOP_FRAMES, ages_folder: Path = AGE_FRAMES,
                sequences_folder: Path = SEQUENCE_FRAMES) -> tuple[dict, list[str]]:
    """cycles.json's entries ("<age>.<action>"), each with its frames resolved: a list of (source, frame index) for every
    frame of its period, from second 0. An entry is either composed from the moves table ({"moves": "<age>.<state>"}:
    `compose_cycle`, the moves of tools/drawn-moves/moves.json that are drawn, against the app's clips, in the period of
    lanes.CYCLE_PERIODS that plays them most often a minute, the longest of those for the most variety; "seconds" sets the
    period instead) or written out ({"fps", "seconds", "steps", "placeholder"}). A step plays one source's
    frames in order ("frames": indices at the cycle's rate, "times": how often, default once) or holds one of them ("hold": an
    index, "seconds"); its source is "loop" (one of the child's loops), "sequence" (one of his sequences, its frames as they
    play) or "pack" (a drawn pack, "<age>.<action>"). Notes: entries left out (an age no drawing has, a composition with no
    drawn move that fits). An action of another form, a source that does not exist, a frame it does not have, or a moves table
    the app's clips refuse is refused."""
    table = load(folder / CYCLE_INPUT)
    sources = cycle_sources(loops_folder, ages_folder, sequences_folder)
    notes, found = [], {}
    moves, clips = None, None
    for key, entry in table.get("cycles", {}).items():
        if not isinstance(entry, dict):
            continue
        age, _, action = key.partition(".")
        if age not in AGES:
            notes.append(f"cycle {key!r} left out: the ages are {', '.join(AGES)} (FigureAgeLevel)")
            continue
        if not ACTION_FORM.fullmatch(action):
            refuse(f"{folder / CYCLE_INPUT}: {key!r}: the action must be letters and digits from a lower-case letter")
        fps = entry.get("fps", SEQUENCE_FPS)
        composed = None
        if "moves" in entry:
            if moves is None:
                moves, clips = moves_table.load(), load(APP_TABLE)["clips"]
                problems = moves_table.check(moves, clips)
                if problems:
                    refuse(f"{moves_table.TABLE}: {'; '.join(problems)}")
            if entry["moves"] not in moves["idles"] or entry["moves"].split(".")[0] != age:
                refuse(f"{folder / CYCLE_INPUT}: {key}: {entry['moves']!r} is not a composition of {age} in {moves_table.TABLE}")
            for period in [entry["seconds"]] if "seconds" in entry else lanes.CYCLE_PERIODS:
                tried = dict(compose_cycle(entry["moves"], moves, clips, sources, period, fps), seconds=period)
                pace = (Fraction(len(tried["plays"]) * lanes.CYCLE_SECONDS, period), period)
                if tried["plays"] and (composed is None or pace > composed["pace"]):
                    composed = dict(tried, pace=pace)
            if composed is None:
                notes.append(f"cycle {key!r} left out: {entry['moves']} has no drawn move that fits")
                continue
            steps = composed["steps"]
        else:
            steps = entry.get("steps", [])
        frames = []
        for step in steps:
            kind = next((k for k in ("loop", "sequence", "pack") if k in step), "pack")
            name = f"{kind}:{step.get(kind)}"
            source = sources.get(name)
            if source is None:
                refuse(f"{folder / CYCLE_INPUT}: {key}: no source {name}")
            if "hold" in step:
                indices = [step["hold"]] * round(step["seconds"] * fps)
            else:
                indices = list(step["frames"]) * step.get("times", 1)
            if any(not isinstance(i, int) or not 0 <= i < len(source["paths"]) for i in indices):
                refuse(f"{folder / CYCLE_INPUT}: {key}: {name} has {len(source['paths'])} frames, not {sorted(set(indices))}")
            frames += [(name, i) for i in indices]
        found[key] = {"fps": fps, "seconds": composed["seconds"] if composed else entry.get("seconds", lanes.CYCLE_SECONDS),
                      "frames": frames, "sources": {name: sources[name] for name in dict.fromkeys(n for n, _ in frames)},
                      "steps": steps, "placeholder": entry.get("placeholder")}
        if composed:
            found[key].update(moves=composed["moves"], plays=composed["plays"])
    return found, notes


def cycle_canvas(sources: dict) -> tuple[dict, list[int], list[float]]:
    """The sources laid on one canvas with their origins on one point (offsets rounded to the pixel: at most half a pixel,
    0.05 pt, as `make_assembled` lays the loops): each source's offset, the canvas's size and the shared origin."""
    ox = math.ceil(max(s["originPx"][0] for s in sources.values()))
    oy = math.ceil(max(s["originPx"][1] for s in sources.values()))
    offsets, width, height = {}, 0, 0
    for name, source in sources.items():
        offsets[name] = (round(ox - source["originPx"][0]), round(oy - source["originPx"][1]))
        with Image.open(source["paths"][0]) as first:
            width = max(width, offsets[name][0] + first.width)
            height = max(height, offsets[name][1] + first.height)
    return offsets, [width, height], [float(ox), float(oy)]


def bake_cycle(age: str, action: str, entry: dict, k: int, out: Path, fonts_only: bool) -> dict:
    """A cycle (lanes.py, cycles): its period's frames laid on one canvas (`cycle_canvas`), every distinct frame resampled
    and dithered once (`resample(..., dither=True)`), the lanes planned (`lanes.cycle_plan`: holds on hold lanes, the rest on
    relay lanes of the period, their pictures in chain fonts), the chain fonts (`cycle_family`), the pulse of the period and
    its window shutter (`pack_window`) into out/Fonts, and the checks: the frames, the ground, the tile's border, the
    transparency, the dither, the fonts (each one's seconds values against the plan), both shutters, the lanes played on the
    fonts at 1 ms on time, late and a little early (`lanes.simulate_cycle`), and the budget."""
    name = age_key(age, action)
    fps, seconds = entry["fps"], entry["seconds"]
    result = {"cycle": name, "age": age, "role": action}
    problems = []
    if seconds not in lanes.CYCLE_PERIODS:
        problems.append(f"{seconds} s: a cycle's period is one of {', '.join(map(str, lanes.CYCLE_PERIODS))} s")
    if fps != SEQUENCE_FPS:
        problems.append(f"{fps} fps: the lanes play {SEQUENCE_FPS}")
    if len(entry["frames"]) != fps * seconds:
        problems.append(f"its steps fill {len(entry['frames'])} frames, not {fps * seconds} ({seconds} s at {fps} fps)")
    ppu = {s["pxPerUnit"] for s in entry["sources"].values()}
    if len(ppu) != 1:
        problems.append(f"its sources are drawn at {sorted(ppu)} px a unit")
    if problems:
        return dict(result, checks={"frames": {"problems": problems, "ok": False}}, ok=False)
    offsets, canvas, origin = cycle_canvas(entry["sources"])
    keys = list(dict.fromkeys(entry["frames"]))
    laid, has_alpha = {}, True
    for key in keys:
        with Image.open(entry["sources"][key[0]]["paths"][key[1]]) as original:
            has_alpha &= "A" in original.getbands() or "transparency" in original.info
            frame = Image.new("RGBA", tuple(canvas), (0, 0, 0, 0))
            frame.alpha_composite(original.convert("RGBA"), offsets[key[0]])
        laid[key] = frame
    frames = [laid[key] for key in keys]
    ppu = ppu.pop()
    placed = {"pxPerUnit": ppu, "originPx": origin}
    # The distinct frames, each once: one canvas, paint on each, none cut off at the canvas's edge, the origin inside it.
    checks = {"frames": check_frames(name, placed, frames, len(frames), 1)}
    if not has_alpha:
        checks["frames"]["problems"].append("a frame without alpha (the tile must be transparent)")
    checks["frames"]["ok"] = not checks["frames"]["problems"]
    if not checks["frames"]["ok"]:
        return dict(result, checks=checks, ok=False)
    g = sequence_geometry(frames, ppu, k)
    smooth = [resample(f, g) for f in frames]
    tiles = [resample(f, g, dither=True) for f in frames]
    if any(t.getchannel("A").getbbox() is None for t in tiles):
        checks["frames"].update(ok=False, problems=["a frame has no paint left at the tile's size (too faint)"])
        return dict(result, checks=checks, ok=False)
    crops = [crop_picture(t) for t in tiles]
    keyed = [picture_key(data, x, y) for data, x, y, _, _ in crops]
    digests = list(dict.fromkeys(keyed))                    # each distinct picture once, in the order the minute first shows it
    code_of = {key: digests.index(keyed[n]) for n, key in enumerate(keys)}
    crop_of = {digests.index(keyed[n]): crops[n] for n in range(len(keys))}
    score = [code_of[key] for key in entry["frames"]]
    try:
        plan = lanes.cycle_plan(score, fps, seconds=seconds)
    except ValueError as error:
        checks["frames"].update(ok=False, problems=[f"the lanes cannot play it: {error}"])
        return dict(result, checks=checks, ok=False)
    family_name = cycle_family(age, action)
    fonts = []
    for index, values in enumerate(plan["fonts"]):
        used = list(dict.fromkeys(v for v in values if v is not None))

        def glyph(s: int, v=values, u=used) -> int | None:
            return None if v[s] is None else u.index(v[s])
        path = out / "Fonts" / f"{family_name}{index}-Regular.ttf"
        (out / "Fonts").mkdir(parents=True, exist_ok=True)
        size = build_sequence_font(f"{family_name}{index}", [crop_of[c] for c in used], glyph, g["width"], g["height"], path)
        fonts.append({"file": path.name, "postScriptName": f"{family_name}{index}-Regular", "bytes": size, "glyphs": len(used),
                      "pixels": sum(crop_of[c][3] * crop_of[c][4] for c in used),
                      "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
    pulse = pack_shutter(out / "Fonts", pulse_family(seconds), seconds)
    square = lanes.window_square(seconds)
    window = pack_window(out / "Fonts", square, seconds)
    runs = []
    for code in score:
        if runs and runs[-1][1] == code:
            runs[-1][0] += 1
        else:
            runs.append([1, code])
    paths = [entry["sources"][s]["paths"][i] for s, i in keys]
    result.update({
        "scale": k, "fps": fps, "seconds": seconds, "frames": len(score), "lanes": plan["lanes"], "alpha": ALPHA,
        "widthPx": g["width"], "heightPx": g["height"], "pxPerUnit": round(reference_px_per_unit(k), 6),
        "originPx": [round((origin[0] - g["left"]) * g["factor"], 4), round((origin[1] - g["top"]) * g["factor"], 4)],
        "fonts": [f["postScriptName"] for f in fonts], "files": [f["file"] for f in fonts], "values": plan["fonts"],
        "pictures": len(digests), "score": runs, "relays": plan["relays"], "holds": plan["holds"],
        "pulseFont": pulse["postScriptName"], "pulseFile": pulse["file"], "windowFont": window["postScriptName"],
        "windowFile": window["file"], "windowSeconds": square,
        "relayLanes": len(plan["relays"]), "holdLanes": len(plan["holds"]), "holdRuns": plan["holdRuns"],
        "timers": 3 * len(plan["relays"]) + 2 * len(plan["holds"]), "glyphsPerFont": [f["glyphs"] for f in fonts],
        "picturePixels": sum(f["pixels"] for f in fonts), "framePixels": sum(c[3] * c[4] for c in crop_of.values()),
        "fontBytes": sum(f["bytes"] for f in fonts), "shutterBytes": pulse["bytes"] + window["bytes"], "pictureDigests": digests,
        "framesDigest": hashlib.sha256("".join(digests[c] for c in score).encode()).hexdigest()[:16],
        "fontsDigest": hashlib.sha256("".join(f["sha256"] for f in fonts + [pulse, window]).encode()).hexdigest()[:16],
        "inputDigest": input_digest(paths), "steps": entry["steps"],
        "source": {"canvas": canvas, "pxPerUnit": ppu, "originPx": origin, "sweptBox": list(g["swept"]),
                   "sources": sorted(entry["sources"])},
    })
    if entry.get("placeholder"):
        result["placeholder"] = entry["placeholder"]
    if entry.get("moves"):
        result.update(moves=entry["moves"], plays=entry["plays"])
    if fonts_only:
        return result
    checks["ground"] = check_ground(placed, frames)
    checks["border"] = check_border(tiles)
    checks["transparency"] = check_halo(frames, smooth, g, SEQUENCE_COPIES)
    checks["dither"] = check_dither(smooth, tiles)
    font_check = wb.check_fonts({"fonts": fonts, "pictureDigests": digests + [None]}, out / "Fonts")
    font_check["problems"] += check_em_line(out / "Fonts", fonts, g["height"])
    tails = [lanes.check_timer_tail(out / "Fonts" / f["file"]) for f in fonts]
    font_check["problems"] += [f"{f['file']}: {p}" for f, t in zip(fonts, tails) for p in t["problems"]]
    tables = [lanes.read_font(out / "Fonts" / f["file"]) for f in fonts]
    for font, table, values in zip(fonts, tables, plan["fonts"]):
        if table["seconds"] != [None if v is None else digests[v] for v in values]:
            font_check["problems"].append(f"{font['file']}: its seconds values do not draw the plan's pictures")
    font_check["timerTail"] = {"fonts": len(tails), "timerValuesEach": tails[0]["timerValuesChecked"]}
    font_check["ok"] = not font_check["problems"]
    checks["fonts"] = font_check
    checks["pulse"] = check_shutter(out / "Fonts", pulse, seconds)
    checks["window"] = check_window(out / "Fonts", window, square, seconds)
    pictures = {}
    for font in fonts:
        pictures.update(lanes.read_pictures(out / "Fonts" / font["file"]))
    checks["lanes"] = lanes.simulate_cycle(dict(plan, score=score), tables, digests,
                                           lanes.read_pulse(out / "Fonts" / pulse["file"]),
                                           lanes.read_pulse(out / "Fonts" / window["file"]), pictures=pictures)
    checks["budget"] = check_cycle_budget(result)
    result["checks"] = checks
    result["ok"] = all(c["ok"] for c in checks.values())
    return result


def check_cycle_budget(entry: dict) -> dict:
    """A cycle's fonts against the loops' cap per picture stored (`FONT_BYTES_CAP` for 30: a chain font stores each of its
    pictures once), and on screen every distinct picture decoded once at its ink's size plus the systemMedium backdrop at the
    cycle's scale, against spec 11.6's 15 MB target."""
    limits = CATALOG["checks"]
    w, h = CATALOG["widget"]["families"]["systemMedium"]
    k = entry["scale"]
    backdrop = round(w * k) * round(h * k) * 4
    stored = sum(entry["glyphsPerFont"])
    result = {"fontBytes": entry["fontBytes"], "fontBytesCap": FONT_BYTES_CAP * stored // FRAMES, "picturesStored": stored,
              "pictures": entry["pictures"], "decodedBytes": entry["framePixels"] * 4, "backdropBytes": backdrop,
              "onScreenBytes": entry["framePixels"] * 4 + backdrop, "onScreenCap": limits["onScreenBytes"]}
    result["ok"] = entry["fontBytes"] <= result["fontBytesCap"] and result["onScreenBytes"] <= limits["onScreenBytes"]
    return result


def cycle_table_entry(cycle: dict) -> dict:
    keep = ("fps", "seconds", "frames", "lanes", "alpha", "scale", "widthPx", "heightPx", "pxPerUnit", "originPx", "fonts", "files",
            "values", "pictures", "score", "relays", "holds", "pulseFont", "pulseFile", "windowFont", "windowFile", "windowSeconds",
            "fontBytes", "framesDigest", "fontsDigest", "inputDigest", "moves", "plays", "steps", "placeholder")
    return {key: cycle[key] for key in keep if key in cycle}


def cycles_table(cycles: list[dict]) -> dict:
    """The table's "cycles": cycles[<age>][<action>], each a cycle's entry (`cycle_table_entry`)."""
    table: dict = {}
    for cycle in cycles:
        if "fonts" in cycle:
            table.setdefault(cycle["age"], {})[cycle["role"]] = cycle_table_entry(cycle)
    return table


def print_cycle(name: str, cycle: dict) -> None:
    """One cycle's lines of the bake's output: its lanes and bytes, its checks, how its lanes played, and every breach."""
    c = cycle["checks"]
    if "widthPx" in cycle:
        budget = c.get("budget", {})
        holds = ", ".join(f"[{h['opens'] / cycle['fps']:g}, {h['closes'] / cycle['fps']:g}) s" for h in cycle["holds"])
        print(f"drawn-bake: cycle {name:15} {cycle['frames']} frames ({cycle['seconds']} s at {cycle['fps']} fps), "
              f"{cycle['relayLanes']} relay lanes and {cycle['holdLanes']} hold lanes ({cycle['timers']} timers; holds {holds}), "
              f"{cycle['pictures']} pictures in {len(cycle['fonts'])} font(s), tile {cycle['widthPx']} x {cycle['heightPx']} px at "
              f"{cycle['scale']}x, fonts {cycle['fontBytes'] / 1e3:.0f} KB and shutters {cycle['shutterBytes'] / 1e3:.1f} KB, "
              f"decoded {budget.get('decodedBytes', 0) / 1e6:.2f} MB")
    print(f"drawn-bake: cycle {name:15} " + " ".join(f"{n} {'ok' if v['ok'] else 'FAIL'}" for n, v in c.items()))
    played = c.get("lanes", {})
    if "late" in played:
        late = played["late"]
        print(f"drawn-bake: cycle {name:15} lanes on time: {played['msWithWrongFrame']} ms off the picture due, "
              f"{played['msWithNoLane']} with no lane, {played['lanesDrawing']} lanes drawing (at the hold lanes' edges "
              f"{played['atHoldEdges']['wrongOrNotTwoLanes']} of {played['atHoldEdges']['ms']} ms not two on the picture due); every "
              f"timer up to {late['boundMs']} ms late ({len(late['runs'])} runs of {late['msPerRun']} ms): {late['msWithNoLane']} ms "
              f"with no lane, {late['msWithWrongFrame']} with a picture not due nor just before; at "
              f"{late['beyondBound']['boundMs']} ms {late['beyondBound']['msWithNoLaneOrWrongFrame']} ms fail (the bound is one frame)")
    lifted = c.get("ground", {}).get("liftedFrames")
    if lifted:
        print(f"drawn-bake: cycle {name:15} NOTE {len(lifted)} frame(s) stand above the ground line (pt): {lifted}")
    for n, v in c.items():
        if not v["ok"]:
            print(f"drawn-bake: BREACH {name} {n}: {json.dumps({k: x for k, x in v.items() if k != 'ok'})[:400]}")


def sequence_table_entry(bank: dict) -> dict:
    keep = ("fps", "seconds", "lanes", "frames", "sourceFps", "resampling", "alpha", "scale", "widthPx", "heightPx", "pxPerUnit",
            "originPx", "fonts", "files", "pulseFont", "pulseFile", "fontBytes", "framesDigest", "fontsDigest", "inputDigest",
            "overheadFrames", "probeOf", "standIn", "assembledFromLoops")
    return {key: bank[key] for key in keep if key in bank}


def input_digest(paths: list[Path]) -> str:
    """The drawn frames' bytes, in the order played (a loop's second twice): the frames a clip was baked from, so the table
    says which committed frames made the committed fonts."""
    digest = hashlib.sha256()
    for path in paths:
        digest.update(hashlib.sha256(Path(path).read_bytes()).digest())
    return digest.hexdigest()[:16]


# MARK: - Install

def prototype_plist(base: Path, files: list[str]) -> bytes:
    """`base` (Widget/Info.plist or App/Info.plist) with the bank's font files added to UIAppFonts: the Internal and Beta
    widget's or app's Info.plist."""
    info = plistlib.loads(base.read_bytes())
    info["UIAppFonts"] = list(info.get("UIAppFonts", [])) + files
    return plistlib.dumps(info, sort_keys=True)


def table_files(table: dict) -> list[str]:
    """Every font file the table names: the loops' lanes (in LOOPS order), the sequences' (in SEQUENCES order), the probes' (in
    PROBES order), the age clips' (`age_clip_order`), the cycles' picture fonts (in the same order), then each shutter once
    (clips of the same period share one; the loops' first), the cycles' pulse and window shutters after the clips'."""
    loops, sequences, probes = table.get("loops", {}), table.get("sequences", {}), table.get("probes", {})
    ages, cycles = table.get("ages", {}), table.get("cycles", {})
    clips = ([loops[n] for n in LOOPS if n in loops] + [sequences[n] for n in SEQUENCES if n in sequences]
             + [probes[n] for n in PROBES if n in probes]
             + [ages[a][r] for a, r in age_clip_order((a, r) for a in ages for r in ages[a])])
    minutes = [cycles[a][r] for a, r in age_clip_order((a, r) for a in cycles for r in cycles[a])]
    files = [f for clip in clips + minutes for f in clip["files"]]
    shutters = [clip["pulseFile"] for clip in clips if "pulseFile" in clip]
    shutters += [f for cycle in minutes for f in (cycle.get("pulseFile"), cycle.get("windowFile")) if f]
    return files + list(dict.fromkeys(shutters))


def cmd_install(args) -> int:
    run = Path(args.run)
    widget = Path(args.widget)
    table = load(run / TABLE)
    report = load(run / "report.json")
    banks = (list(report["loops"].values()) + list(report.get("sequences", {}).values())
             + list(report.get("probes", {}).values()) + list(report.get("ages", {}).values())
             + list(report.get("cycles", {}).values()))
    if not all(b.get("ok") for b in banks) or not report.get("total", {}).get("ok"):
        print(f"drawn-bake install: {run} has a breach; nothing installed")
        return 1
    files = table_files(table)
    # Staged first (the review's B-23): every new file copied into the widget's folder under a hidden name before any old one
    # goes, so a copy that fails leaves the installed fonts as they were; then the old bank fonts go and the new ones are
    # renamed into place.
    staging = widget / ".drawn-bake-install"
    if staging.exists():
        shutil.rmtree(staging)
    staging.mkdir()
    sources = [(run / "Fonts" / name, name) for name in files] + [(run / TABLE, TABLE)]
    try:
        for source, name in sources:
            shutil.copyfile(source, staging / name)
    except OSError as error:
        shutil.rmtree(staging, ignore_errors=True)
        print(f"drawn-bake install: {error}; nothing installed")
        return 1
    for old in widget.glob(f"{PREFIX}*.ttf"):
        if old.name not in files:
            old.unlink()
    for _, name in sources:
        os.replace(staging / name, widget / name)
    staging.rmdir()
    write_plists(widget, Path(args.plist), Path(args.app_plist), Path(args.app_out))
    entries = dict(table["loops"], **table.get("sequences", {}), **table.get("probes", {}),
                   **{age_key(a, r): clip for a, roles in table.get("ages", {}).items() for r, clip in roles.items()})
    stand_in = [name for name, loop in entries.items() if loop.get("standIn")]
    assembled = [name for name, loop in entries.items() if loop.get("assembledFromLoops")]
    print(f"drawn-bake install: {len(files)} fonts, {TABLE} and the two {PLIST}s -> {widget}, {Path(args.app_out).parent}"
          + (f" (STAND-IN: {', '.join(stand_in)}; the release harness refuses it in Internal and Beta)" if stand_in else "")
          + (f" (ASSEMBLED FROM LOOPS: {', '.join(assembled)})" if assembled else ""))
    return 0


def cmd_installed(args) -> int:
    """Whether the widget's installed fonts and table are this run's, byte for byte (the review's B-20: the committed fonts are
    the bake of the committed frames): exit 0 when they are, 1 when any differs, is missing, or is not this run's."""
    run, widget = Path(args.run), Path(args.widget)
    files = table_files(load(run / TABLE))
    differ = [n for n in files if not (widget / n).is_file() or (widget / n).read_bytes() != (run / "Fonts" / n).read_bytes()]
    if not (widget / TABLE).is_file() or (widget / TABLE).read_bytes() != (run / TABLE).read_bytes():
        differ.append(TABLE)
    extra = sorted(p.name for p in widget.glob(f"{PREFIX}*.ttf") if p.name not in files)
    print(f"drawn-bake installed: {len(files)} fonts and {TABLE} against {widget}: {len(differ)} differ"
          + (f" ({differ[:3]})" if differ else "") + f", {len(extra)} installed font(s) not this run's"
          + (f" ({extra[:3]})" if extra else ""))
    return 1 if differ or extra else 0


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
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[1], epilog="exit status: 0 done, 1 a breach or a "
                                     "difference, 2 a usage or input error")
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("standin", help="a STAND-IN frame folder made from the walking still")
    p.add_argument("out")
    p = sub.add_parser("assemble", help="a sequence folder cut together from the drawn loops")
    p.add_argument("out")
    p.add_argument("--loops", default=str(LOOP_FRAMES))
    p = sub.add_parser("bake", help="the banks, their checks, the table and the report (exit 1 on a breach)")
    p.add_argument("frames")
    p.add_argument("--out", required=True)
    p.add_argument("--scale", type=int, choices=(2, 3), default=SCALE)
    p.add_argument("--fonts-only", action="store_true")
    p.add_argument("--sequences", action="append", default=[], metavar="SEQ")
    p.add_argument("--as", dest="rename", action="append", default=[], metavar="GIVEN=SEQUENCE")
    p.add_argument("--ages", metavar="DIR", help="the drawn ages' clips in DIR (its ages.json), under the table's \"ages\"")
    p.add_argument("--cycles", metavar="DIR", help="the cycles in DIR (its cycles.json), under the table's \"cycles\"")
    p = sub.add_parser("compare", help="two runs' fonts and tables byte-identical (exit 1 otherwise)")
    p.add_argument("first")
    p.add_argument("second")
    helps = {"install": "a run's fonts and table into the widget, and the two Info-Prototype.plists",
             "installed": "the widget's installed fonts and table byte-identical to a run's (exit 1 otherwise)",
             "plists": "the two Info-Prototype.plists from the installed table"}
    for command in ("install", "installed", "plists"):
        p = sub.add_parser(command, help=helps[command])
        if command != "plists":
            p.add_argument("run")
        p.add_argument("--widget", default=str(WIDGET))
        if command != "installed":
            p.add_argument("--plist", default=str(ROOT / "Widget" / "Info.plist"))
            p.add_argument("--app-plist", default=str(APP / "Info.plist"))
            p.add_argument("--app-out", default=str(APP / PLIST))
    args = parser.parse_args()
    commands = {"standin": cmd_standin, "assemble": cmd_assemble, "bake": cmd_bake, "compare": cmd_compare,
                "install": cmd_install, "installed": cmd_installed, "plists": cmd_plists}
    try:
        return commands[args.command](args)
    except (FileNotFoundError, NotADirectoryError, json.JSONDecodeError, KeyError) as error:
        # The review's B-33: an input that is missing or not what it should be, in one line rather than a traceback.
        print(f"drawn-bake {args.command}: cannot read the input: {type(error).__name__}: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
