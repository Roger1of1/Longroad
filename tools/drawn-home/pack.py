#!/usr/bin/env python3
"""Packs the drawn figure's frames for the app's scene Home (D-UI-23, 1 December 2026).

Roger, 1 December 2026: the figure in the app moves from the drawn frames, not the rig ("我非常不喜欢那个骨架"), and the widget
plays a reduced version of the same animation. The widget's timer fonts are 3x tiles with dithered alpha, too small and too coarse
for Home's figure, so Home gets its own copy of the same drawings, made here from the sources the widget's bake reads:

- the walks and runs of each age, tools/widget-bake/drawn-ages/<loop>/ (ages.json: 30 fps), played at 30 (since 25 December
  2026, for the road that moves back under them; before, every second frame at 15);
- the rests, their blinks and the transitions, tools/widget-bake/drawn-ages/ too, at 15 fps;
- the child's loops, tools/widget-bake/drawn-frames/<loop>/ (loops.json: 30 fps), his walk at 30 fps, the others at 15;
- the child's two sequences, tools/widget-bake/drawn-sequences/ (sequences.json: their frames retimed to 10 fps), at 10 fps.

Each clip's frames are cropped to the box round the ink of all of them (one size and one origin per clip), encoded as lossy WebP
with lossless alpha, and written one after another into one file per clip (`drawn-home-<clip>.frames`); the table
(`drawn-home.json`) gives each frame's byte range, the clip's rate, size and origin pixel (figure space's origin, the ground point
under the standing hip, one figure unit = one pixel of the illustrator's PSD, `pixelsPerUnit` pixels to a unit). The app reads
the table and decodes each frame with ImageIO (App/Home/Scene/DrawnHomeFrames.swift). Every build bundles them (Release since 28
December 2026, D-UI-34), and the release harness asks for each in every shipping build.

    python3 tools/drawn-home/pack.py pack            # writes App/DrawnHome/
    python3 tools/drawn-home/pack.py moves           # writes only the table's moves (tools/drawn-moves/moves.json)
    python3 tools/drawn-home/pack.py grounds         # writes only the table's grounds (`grounds()`)
    python3 tools/drawn-home/pack.py road            # writes only the table's roads, and says how each planted shoe holds
    python3 tools/drawn-home/pack.py check           # reads App/DrawnHome/ back against the sources

The table also carries the moves table (`moves`, 2 December 2026): tools/drawn-moves/moves.json, the packs of moves each idle
state composes its idles from (the app's SceneMoves and SceneIdleTimeline), checked against the clips here (every drawn move's
clip and frames; every composed name drawn or planned). `moves` rewrites only the table's `moves`, so a change of the moves does
not encode the frames again.

Each clip also says how its frames meet ground that is not level (`ground`, 2 December 2026; the app's SceneFrameGround): a
seated clip turns with the slope, any other shears its low body; then each frame is dropped onto the line and the parts drawn
just over the ground are brought onto it. Its numbers come from `grounds()` and the constants under `HIP_SHARE`, in pixels
of the clip, from each age's standing height. Since 6 December 2026 the walks and runs also lean into the slope (`lean`, Roger's
A: the constants under `LEAN`), the child's walk-stop-stretch frame by frame, plumb while he stands; `grounds` rewrites only the
grounds, so a change of their numbers does not encode the frames again, and `check` refuses a move that would play a leaning
frame (every move is an idle, played standing or seated).

Each clip that walks or runs says how far the ground passes under him (`road`, 25 December 2026; the plan of that day, section
3.2): for every frame the pixels of ground from it to the next one, 0 where he stands. road.py measures it from the shoes that
stand on the ground in the packed frames themselves, by the numbers in `GAITS`; the app moves the road of the scene Home back by
it, so that a planted shoe and the road never part. `road --footprints FOLDER` draws each clip's footprints for the eye; `check`
measures again and refuses a road that is not the pictures', or a clip whose shoe slips by more than its `MAX_SLIP`.

The packer uses Pillow with WebP support and numpy (the system python3 here: Pillow 13.0.0, numpy 2.5.3); the versions of
Pillow and libwebp go into the table.
The encoder is deterministic for one libwebp version, so `check` compares pictures, not bytes: every frame decodes at its clip's
size, its alpha equals the source's, and its colour stays within `MAX_MEAN_ERROR` of the source on average where it is opaque.
"""
from __future__ import annotations

import argparse
import io
import json
import sys
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, features

ROOT = Path(__file__).resolve().parents[2]
BAKE = ROOT / "tools" / "widget-bake"
AGES = BAKE / "drawn-ages"
LOOPS = BAKE / "drawn-frames"
SEQUENCES = BAKE / "drawn-sequences"
OUT = ROOT / "App" / "DrawnHome"
# The moves table and its one reader (tools/drawn-moves/moves.py, 2 December 2026), shared with the widget's bake.
sys.path.insert(0, str(ROOT / "tools" / "drawn-moves"))
import moves as moves_table  # noqa: E402

sys.path.insert(0, str(ROOT / "tools" / "drawn-home"))
import road  # noqa: E402

MOVES = moves_table.TABLE
MOVES_FORMAT = moves_table.FORMAT
MOVES_VERSION = moves_table.VERSION
# The ages and the idle states a composition may be for (the app's SceneFrameAge and SceneFrameState).
AGES_NAMED = moves_table.AGES
IDLE_STATES = moves_table.IDLE_STATES

TABLE = "drawn-home.json"
FORMAT = "longroad-drawn-home"
VERSION = 1
PIXELS_PER_UNIT = 0.48
# Lossy WebP at this quality, alpha lossless: the eight packs measured 7.3 MB at 90 against 37.9 MB as PNG (30 November 2026),
# with no visible change at the phone's scale (about one source pixel to a screen pixel at 3x).
QUALITY = 90
METHOD = 4
# The most the colour may move on average over a frame's opaque pixels (0-255 levels, per channel).
MAX_MEAN_ERROR = 3.0
# The still rests and their blinks (16 December 2026) are encoded lossless: a lossy frame's noise is its own, so a lossy blink
# would decode a level or two off the lossy rest over the whole body (hundreds of pixels more than 8 levels off) and the still
# figure would shimmer at every blink. Lossless, every pixel but the eye decodes the same as the rest's.
LOSSLESS_KINDS = ("still", "blink")

# The rate each clip plays at, by its action: the walks and runs at the drawings' own 30 (the road moves with every drawing, and
# at 15 it jerked), every other loop at 15.
FULL_RATE = ("walk", "run")

# How each clip's road is measured (road.py's `Gait`; the paces are only where the search looks, found by a first look at the
# drawings). `near` follows how far over the line each age's far shoe is drawn. The clips a stop or a start joins lead its road
# over the join (`roads`). A clip not named here has no road: he sits, stands or changes his pose on the spot.
GAITS = {
    "child.walk": road.Gait(near=17, pace=17.4),
    "child.walkStopStretch": road.Gait(near=17, pace=50, spans=(1, 2), worst=60),
    "child.run": road.Gait(near=17, pace=33, spans=(1, 2, 3), worst=45, flies=True),
    "middle.walk": road.Gait(near=14, pace=15.6),
    "middle.run": road.Gait(near=14, pace=29, spans=(1, 2, 3), worst=45, flies=True),
    "middle.stop": road.Gait(near=14, pace=30, spans=(1, 2, 3), worst=45, loops=False),
    "middle.start": road.Gait(near=14, pace=38, spans=(1, 2, 3), worst=45, loops=False),
    "old.walk": road.Gait(near=17, pace=7.9),
    "old.stop": road.Gait(near=17, pace=16, spans=(1, 2, 3, 4), worst=30, loops=False),
    "old.start": road.Gait(near=17, pace=9, spans=(1, 2, 3, 4), worst=30, loops=False),
}
# Clear pixels round a clip's frames while its road is measured.
ROOM = 8
# How many of the walk's frames lead into a stop, and how many follow a start.
JOINED = 4
# How far a planted shoe of each clip may lie from its place on the road (points on a 402 x 874 Home): what the drawings of 25 December
# 2026 measure and a twentieth more, rounded up to a tenth. The walks hold. The child's run slips where its loop closes and as he comes to
# his stretch, the grown-up as she sets off; one drawing of the older man's stop stands 3.3 points off. A clip drawn anew may do better,
# and then its limit comes down; none does worse unseen.
MAX_SLIP = {
    "child.walk": 0.1, "child.walkStopStretch": 2.2, "child.run": 2.7,
    "middle.walk": 0.1, "middle.run": 0.5, "middle.stop": 1.4, "middle.start": 1.7,
    "old.walk": 0.6, "old.stop": 3.4, "old.start": 1.3,
}
# How far a road may be from what the frames measure (pixels a frame): the same frames give the same road but for rounding.
ROAD_ERROR = 0.05

# The child's loops (loops.json) and sequences (sequences.json) under the app's clip names (moves.py's, which the widget's bake
# reads too, so a clip is named alike on both sides).
CHILD_LOOPS = moves_table.CHILD_LOOPS
CHILD_SEQUENCES = moves_table.CHILD_SEQUENCES

# How each clip meets ground that is not level (2 December 2026; Sources/SceneRendering/SceneFrameGround.swift says what each
# number does). By the clip's action (its name after the age):
#   - "turn" (seated): the whole slope under `from`, `body` of it over `to`, both shares of the clip's own height over the ground;
#   - "shear" (any other): the whole slope at the ground, none from the hip up (`HIP_SHARE` of the age's standing height, its
#     stand clip's origin row: the stand's box starts at the top of its head);
#   - `drop`: "each" (a pose held in place: onto the line frame by frame), "raise" (a run: only out of the ground, so its flight
#     stays), "never" (a walk: its body rises and falls as drawn; dropping each frame onto its lowest foot bobbed the child's head
#     21 px where the drawing bobs it 8, a limp);
#   - `part`, `contact`: the snap's reach and catch (pixels): a part is a run of columns with ink within `part` px of the line,
#     and it comes onto the line, from over it or under it, when its lowest strong ink is at most `contact` px off it (a walk
#     snaps only its lowest part, the foot bearing the weight). The catch is small, 6 px, after the outside review of 2
#     December 2026: the seated child's hand (3 px), the older man's stick (4 px), the grown-up's walking foot (up to 5 px under
#     the line). What the drawings put further off the line (the far foot drawn higher for depth, the seats over the ground,
#     the child's far foot in his walk) stays as drawn until it is redrawn (Roger, 2 December 2026).
HIP_SHARE = 0.47
SEAT_FROM = 0.2
SEAT_TO = 0.75
SEAT_BODY = 0.4
SNAP = {
    "seat": (15.0, 6.0),
    "seatYawn": (15.0, 6.0),
    # The rests' blinks (16 December 2026) meet the ground exactly as their rests do: the same pixels but the eye.
    "seatBlink": (15.0, 6.0),
    "standBlink": (15.0, 6.0),
    "stand": (15.0, 6.0),
    "standYawn": (15.0, 6.0),
    "tiredYawn": (15.0, 6.0),
    "knees": (15.0, 6.0),
    "walk": (15.0, 6.0),
    "walkStopStretch": (15.0, 6.0),
    "run": (0.0, 0.0),
    # The transitions (16 December 2026): stop and start walk at one end, sit and rise are held poses that move.
    "stop": (15.0, 6.0),
    "start": (15.0, 6.0),
    "sit": (15.0, 6.0),
    "rise": (15.0, 6.0),
}
# A stop or a start is not dropped, as its walk is not; a sit or a rise is a pose dropped onto the line frame by frame (round 2
# snapped every frame of them to the ground already, so the drop moves them by under a pixel).
DROP = {"walk": "never", "walkStopStretch": "never", "run": "raise", "stop": "never", "start": "never"}
# The seated actions, which turn with the slope; every other action shears its low body.
SEATED = ("seat", "seatYawn", "seatBlink")

# The lean into the slope (Roger chose A on 6 December 2026, "a看着可以", after the 18° sheet and the child's walk on 18°;
# docs/reviews/2026-12-05-slope-lean-proposal.md): a walk or a run leans `LEAN` degrees a degree of slope from its ground point,
# forward uphill and the same share back downhill (3.3° on Care's 11°, 5.4° on Recover's 18°, 1.8° back on Go's −6°; the app's
# SceneFrameGround.Lean); stands, seats, crouches and yawns stand plumb (`LEAN_ACTIONS` names the rest). A clip in `PLUMB` walks
# and stands: its weights (one a frame) keep the whole lean up to the first span's start, ease (smoothstep) to none at its end,
# stay at none to the second span's start and ease back to the whole lean at its end. The child's walk-stop-stretch: measured on
# its played frames (6 December 2026), the ink below the hip changes by about 85 thousandths a frame while he walks, falls
# through his last step over frames 37 to 43 (53, 47, 52, 26, 14, then under 1) and climbs again over 76 to 80 (8, 26, 31, 54,
# 109) as he sets off: so plumb over 43 to 76, which hold the stretch his standing idle plays (frames 44 to 74,
# tools/drawn-moves/moves.json's `child.stretch`).
LEAN = {"uphill": 0.3, "downhill": 0.3}
LEAN_ACTIONS = ("walk", "walkStopStretch", "run", "stop", "start")
# The transitions that walk at one end (16 December 2026): their lean follows their own road speed (build.json's
# roadPxPerFrameList at the frames played): the whole lean at the walking end, none where he stands, eased between, so a stop
# eases from the walk's lean to plumb and a start back (`transition_lean_weights`).
ROAD_LEAN = ("stop", "start")
# The share of the walking end's road speed under which he counts as standing (`transition_lean_weights`).
MOVING = 0.1
PLUMB = {"walkStopStretch": ((37, 43), (76, 81))}


@dataclass
class Clip:
    """One clip as the app plays it: its frames (paths, in order), the rate it plays at, and its origin pixel in the sources."""

    name: str
    paths: list[Path]
    fps: int
    origin: tuple[float, float]
    source: str
    lossless: bool = False
    # Frames of a lossy clip encoded lossless (a transition's frames that are a rest picture exactly, 16 December 2026: the cut
    # onto the lossless rest then decodes the same picture).
    lossless_frames: tuple[int, ...] = ()


def load_json(path: Path) -> dict:
    with path.open() as f:
        return json.load(f)


def every(paths: list[Path], step: int) -> list[Path]:
    """Every `step`-th path from the first; the drawn count must be a multiple of `step`, so the loop's seam keeps its step."""
    if len(paths) % step:
        raise ValueError(f"{len(paths)} frames do not divide by {step}")
    return paths[::step]


def once(paths: list[Path]) -> list[Path]:
    """A loop's frames once: some sources hold the same loop twice or more, file by file the same (the older man's walk)."""
    data = [path.read_bytes() for path in paths]
    for count in range(1, len(paths)):
        if len(paths) % count == 0 and data[count:] == data[:-count]:
            return paths[:count]
    return paths


def frame_paths(folder: Path) -> list[Path]:
    paths = sorted(folder.glob("frame-*.png"))
    if not paths:
        raise FileNotFoundError(f"no frame-*.png in {folder}")
    return paths


def loop_clip(name: str, paths: list[Path], drawn: int, origin: list[float], source: str) -> Clip:
    """A loop drawn at `drawn` frames a second, at the rate its action plays (`FULL_RATE`), each frame once."""
    rate = 30 if name.split(".", 1)[1] in FULL_RATE else 15
    step = drawn // rate
    kept = every(once(paths), step)
    return Clip(name, kept, rate, (float(origin[0]), float(origin[1])),
                f"tools/widget-bake/{source} ({drawn} fps, every {step}; {len(kept)} of {len(paths)})")


def clips_from_sources() -> list[Clip]:
    """Every clip the app plays, from the tables the widget's bake reads."""
    clips: list[Clip] = []
    ages = load_json(AGES / "ages.json")["ages"]
    for name, entry in sorted(ages.items()):
        folder = AGES / entry["loop"]
        build = load_json(folder / "build.json")
        if abs(float(build["pxPerUnit"]) - PIXELS_PER_UNIT) > 1e-9:
            raise ValueError(f"{name}: {build['pxPerUnit']} pixels a unit, not {PIXELS_PER_UNIT}")
        origin = entry.get("originPx") or build["originPx"]
        clips.append(loop_clip(name, frame_paths(folder), int(entry["fps"]), origin, f"drawn-ages/{entry['loop']}"))
    # The still rests and their blinks (Three Ages v4, 16 December 2026; ages.json's `rests`): the rest one picture, the blink
    # at 15 fps (every second drawn frame and the last, the rest itself; moves.py's `blink_frames`).
    for name, rest in moves_table.rest_clips(AGES).items():
        if abs(float(rest["pxPerUnit"]) - PIXELS_PER_UNIT) > 1e-9:
            raise ValueError(f"{name}: {rest['pxPerUnit']} pixels a unit, not {PIXELS_PER_UNIT}")
        origin = (float(rest["originPx"][0]), float(rest["originPx"][1]))
        if rest["kind"] == "still":
            clips.append(Clip(name, rest["paths"], 15, origin, f"tools/widget-bake/drawn-ages/{rest['folder']}/rest.png (still)",
                              lossless=rest["kind"] in LOSSLESS_KINDS))
            continue
        step = int(rest["fps"]) // 15
        picked = moves_table.blink_frames(len(rest["paths"]), step)
        clips.append(Clip(name, [rest["paths"][i] for i in picked], 15, origin,
                          f"tools/widget-bake/drawn-ages/{rest['folder']}/blink ({rest['fps']} fps, frames {picked})",
                          lossless=rest["kind"] in LOSSLESS_KINDS))
    # The transitions (Three Ages v4 round 2, 16 December 2026; ages.json's `transitions`): their kept frames at 15 fps, a
    # frame that is its end's rest picture exactly encoded lossless.
    for name, transition in transition_sources().items():
        if abs(float(transition["pxPerUnit"]) - PIXELS_PER_UNIT) > 1e-9:
            raise ValueError(f"{name}: {transition['pxPerUnit']} pixels a unit, not {PIXELS_PER_UNIT}")
        origin = (float(transition["originPx"][0]), float(transition["originPx"][1]))
        clips.append(Clip(name, transition["paths"], 15, origin,
                          f"tools/widget-bake/drawn-ages/{transition['folder']} (30 fps, every second frame and the last)",
                          lossless_frames=tuple(transition["restFrames"])))
    loops = load_json(LOOPS / "loops.json")["loops"]
    for given, name in sorted(CHILD_LOOPS.items()):
        entry = loops[given]
        if abs(float(entry["pxPerUnit"]) - PIXELS_PER_UNIT) > 1e-9:
            raise ValueError(f"{name}: {entry['pxPerUnit']} pixels a unit, not {PIXELS_PER_UNIT}")
        clips.append(loop_clip(name, frame_paths(LOOPS / given), int(entry["fps"]), entry["originPx"], f"drawn-frames/{given}"))
    sequences = load_json(SEQUENCES / "sequences.json")["sequences"]
    for given, name in sorted(CHILD_SEQUENCES.items()):
        entry = sequences[given]
        played = entry["played"]
        if abs(float(entry["pxPerUnit"]) - PIXELS_PER_UNIT) > 1e-9:
            raise ValueError(f"{name}: {entry['pxPerUnit']} pixels a unit, not {PIXELS_PER_UNIT}")
        origin = entry["originPx"]
        clips.append(Clip(name, [SEQUENCES / f for f in played["frames"]], int(played["fps"]),
                          (float(origin[0]), float(origin[1])),
                          f"tools/widget-bake/drawn-sequences/{given} (retimed to {played['fps']} fps)"))
    return sorted(clips, key=lambda c: c.name)


def transition_sources() -> dict:
    """ages.json's `transitions`, each with its kept frames' paths (build.json's keptFrames, checked against the folder), its
    origin, its road per played frame (`roadPxPerFrameList` at the kept frames, or none) and the played frames that are a rest
    picture of its age exactly (its first or last frame where `startsOn` or `endsOn` is a rest of ages.json's `rests`)."""
    table = load_json(AGES / "ages.json")
    rests = set(table.get("rests", {}))
    out: dict = {}
    for name, entry in sorted(table.get("transitions", {}).items()):
        folder = AGES / entry["folder"]
        build = load_json(folder / "build.json")
        kept = build["keptFrames"]["kept"]
        paths = frame_paths(folder)
        if len(paths) != len(kept) or int(entry["fps"]) != 2 * 15 or kept != moves_table.blink_frames(build["frames"], 2):
            raise ValueError(f"{name}: {len(paths)} frames kept, build.json keeps {kept} of {build['frames']}")
        road = build.get("roadPxPerFrameList")
        rest_frames = ([0] if entry["startsOn"] in rests else []) + ([len(paths) - 1] if entry["endsOn"] in rests else [])
        out[name] = {"paths": paths, "folder": entry["folder"], "originPx": build["originPx"], "pxPerUnit": build["pxPerUnit"],
                     "road": [float(road[i]) for i in kept] if road else None, "restFrames": rest_frames,
                     "startsOn": entry["startsOn"], "endsOn": entry["endsOn"]}
    return out


def transition_lean_weights(action: str, road: list[float]) -> list[float]:
    """A stop's or a start's share of the walk's lean, frame by frame: an ease (smoothstep) over the frames he moves, from the
    whole lean at its walking end (a stop's first frame, a start's last) to none where he stands. He moves from its first frame
    to the last whose road speed is at least `MOVING` of the walking end's (a stop), or from the first such frame to its last
    (a start). The road speed itself dips at every step, so it sets only where the ease starts and ends. Three decimals."""
    pace = road[0] if action == "stop" else road[-1]
    if pace <= 0:
        raise ValueError(f"{action}: no road speed at its walking end")
    moving = [i for i, r in enumerate(road) if r >= MOVING * pace]

    def smooth(t: float) -> float:
        t = min(1.0, max(0.0, t))
        return t * t * (3 - 2 * t)

    if action == "stop":
        end = max(moving[-1], 1)
        return [round(1 - smooth(i / end), 3) for i in range(len(road))]
    begin = min(moving[0], len(road) - 2)
    return [round(smooth((i - begin) / (len(road) - 1 - begin)), 3) for i in range(len(road))]


def ink_box(frames: list[Image.Image]) -> tuple[int, int, int, int]:
    """The box round every frame's ink (alpha above 0), as (left, top, right, bottom)."""
    boxes = [f.getchannel("A").getbbox() for f in frames]
    boxes = [b for b in boxes if b]
    if not boxes:
        raise ValueError("no ink in any frame")
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def encode(frame: Image.Image, quality: int = QUALITY, lossless: bool = False) -> bytes:
    buffer = io.BytesIO()
    if lossless:
        frame.save(buffer, "WEBP", lossless=True, quality=100, method=METHOD, exact=True)
    else:
        frame.save(buffer, "WEBP", quality=quality, alpha_quality=100, method=METHOD)
    return buffer.getvalue()


def pack_clip(frames: list[Image.Image], origin: tuple[float, float], quality: int = QUALITY,
              lossless: bool = False, lossless_frames: tuple[int, ...] = ()) -> tuple[bytes, dict]:
    """One clip's frames cropped to their common ink box and encoded one after another: the bytes and the table's geometry."""
    sizes = {f.size for f in frames}
    if len(sizes) != 1:
        raise ValueError(f"frames of different sizes: {sorted(sizes)}")
    box = ink_box(frames)
    blob = bytearray()
    ranges: list[list[int]] = []
    for index, frame in enumerate(frames):
        data = encode(frame.crop(box), quality, lossless or index in lossless_frames)
        ranges.append([len(blob), len(data)])
        blob += data
    entry = {
        "size": [box[2] - box[0], box[3] - box[1]],
        "originPx": [round(origin[0] - box[0], 2), round(origin[1] - box[1], 2)],
        "frames": ranges,
    }
    return bytes(blob), entry


def file_name(clip: str) -> str:
    return "drawn-home-" + clip.replace(".", "-") + ".frames"


def lean_weights(count: int, spans: tuple[tuple[int, int], tuple[int, int]]) -> list[float]:
    """Each of `count` frames' share of the lean (the note above `LEAN`): the whole lean up to the first span's start, easing
    to none at its end, none to the second span's start, easing back to the whole lean at its end; three decimals."""
    (out_start, out_end), (in_start, in_end) = spans
    if not 0 <= out_start < out_end <= in_start < in_end <= count:
        raise ValueError(f"lean spans {spans} do not fit {count} frames in order")

    def smooth(t: float) -> float:
        return t * t * (3 - 2 * t)

    weights: list[float] = []
    for frame in range(count):
        if frame <= out_start or frame >= in_end:
            weight = 1.0
        elif frame < out_end:
            weight = 1 - smooth((frame - out_start) / (out_end - out_start))
        elif frame <= in_start:
            weight = 0.0
        else:
            weight = smooth((frame - in_start) / (in_end - in_start))
        weights.append(round(weight, 3))
    return weights


def grounds(entries: dict[str, dict]) -> dict[str, dict]:
    """Each clip's `ground` (the note above `HIP_SHARE` says what each number does, the one above `LEAN` its lean) from the
    table's entries: their actions, their own heights over the ground, their frame counts and each age's standing height (its
    `<age>.stand` clip's origin row)."""
    out: dict[str, dict] = {}
    for name, entry in entries.items():
        age, action = name.split(".", 1)
        if action not in SNAP:
            raise ValueError(f"{name}: no ground for the action {action!r} (pack.py, SNAP)")
        part, contact = SNAP[action]
        if action in SEATED:
            height = float(entry["originPx"][1])
            ground = {"bend": "turn", "from": round(SEAT_FROM * height, 1), "to": round(SEAT_TO * height, 1), "body": SEAT_BODY}
        else:
            stand = entries.get(f"{age}.stand")
            if stand is None:
                raise ValueError(f"{name}: no {age}.stand clip to take the hip's height from")
            ground = {"bend": "shear", "from": 0.0, "to": round(HIP_SHARE * float(stand["originPx"][1]), 1), "body": 0.0}
        ground.update(drop=DROP.get(action, "each"), part=part, contact=contact)
        if action in LEAN_ACTIONS:
            lean: dict = dict(LEAN)
            if action in PLUMB:
                lean["weights"] = lean_weights(len(entry["frames"]), PLUMB[action])
            if action in ROAD_LEAN:
                road = transition_sources().get(name, {}).get("road")
                if not road or len(road) != len(entry["frames"]):
                    raise ValueError(f"{name}: no road speed for each of its {len(entry['frames'])} frames")
                lean["weights"] = transition_lean_weights(action, road)
            ground["lean"] = lean
        out[name] = ground
    return out


def decoded(folder: Path, entry: dict) -> list[np.ndarray]:
    """A clip's packed frames, RGBA, for road.py."""
    blob = (folder / entry["file"]).read_bytes()
    return [np.asarray(Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA"), dtype=np.float32)
            for offset, length in entry["frames"]]


def laid(frames: list[np.ndarray], left: int, top: int, size: tuple[int, int]) -> list[np.ndarray]:
    """`frames` on a clear canvas of `size` (width, height), `left` and `top` from its corner."""
    out = []
    for frame in frames:
        canvas = np.zeros((size[1], size[0], 4), dtype=np.float32)
        canvas[top:top + frame.shape[0], left:left + frame.shape[1]] = frame
        out.append(canvas)
    return out


def measured(folder: Path, clips: dict[str, dict], name: str) -> tuple[list[float], list, list[np.ndarray], float]:
    """A clip's road and its shoes' stances (road.py) from its packed frames, with those frames and their ground row; a stop's led
    in by the walk it leaves, a start's followed by the walk it joins, at the transition's own rate."""
    entry, gait = clips[name], GAITS[name]
    entries = [entry]
    if not gait.loops:
        age, action = name.split(".", 1)
        entries.append(clips[f"{age}.walk"])
    # Every clip on one canvas, their origins on one point, with clear room round them for the shoe's strips.
    x, y = (max(e["originPx"][k] for e in entries) + ROOM for k in (0, 1))
    size = tuple(round(max(o - e["originPx"][k] + e["size"][k] for e in entries)) + ROOM for k, o in ((0, x), (1, y)))
    placed = [laid(decoded(folder, e), round(x - e["originPx"][0]), round(y - e["originPx"][1]), size) for e in entries]
    if gait.loops:
        return (*road.measure(placed[0], y, gait), placed[0], y)
    frames, walk = placed
    step = entries[1]["fps"] // entry["fps"]
    joined = [walk[k * step % len(walk)] for k in (range(-JOINED, 0) if action == "stop" else range(1, JOINED + 1))]
    return (*road.measure(frames, y, gait, *((joined, None) if action == "stop" else (None, joined))), frames, y)


def slipping(name: str, stood: list) -> list[str]:
    """Every planted shoe that leaves its place on the road by more than the clip's `MAX_SLIP` points."""
    return [f"{name}: the shoe planted from frame {stance.first} on slips {stance.slip() * road.POINTS:.2f} pt on the road (at "
            f"most {MAX_SLIP[name]})" for stance in stood if stance.shoe and stance.slip() * road.POINTS > MAX_SLIP[name]]


def leaning_moves(clips: dict, moves: dict) -> list[str]:
    """Every drawn move that would play a leaning frame (`clips`: name -> entry with its `ground`): a move is an idle, played
    standing or seated from a plumb rest, so each frame it plays must have no lean (a weight of 0)."""
    problems: list[str] = []
    for name, move in sorted(moves.get("moves", {}).items()):
        lean = clips.get(move["clip"], {}).get("ground", {}).get("lean")
        if lean is None or (lean["uphill"] == 0 and lean["downhill"] == 0):
            continue
        count = len(clips[move["clip"]]["frames"])
        first, last = move.get("frames", [0, count - 1])
        weights = lean.get("weights") or [1.0] * count
        leaning = [frame for frame in range(max(first, 0), min(last, count - 1) + 1) if weights[frame] != 0]
        if leaning:
            problems.append(f"moves: {name} plays frames {leaning[0]}-{leaning[-1]} of {move['clip']}, which lean (pack.py, PLUMB)")
    return problems


def check_moves(moves: dict, clips: dict) -> list[str]:
    """Every problem with the moves table against the table's clips (name -> entry with `frames` and `fps`): its format, each
    move's clip, frames, times, hold and cooldown, and each composition's key, rest, ranges and moves (drawn or planned). The
    one reader of the table, tools/drawn-moves/moves.py's `check`, which the widget's bake asks too; the ages `AGES_NAMED`."""
    return moves_table.check(moves, clips, AGES_NAMED)


def read_moves(clips: dict) -> dict:
    """The moves table (tools/drawn-moves/moves.json), refused with every problem against `clips` (a move that would play a
    leaning frame among them)."""
    moves = load_json(MOVES)
    problems = check_moves(moves, clips) + leaning_moves(clips, moves)
    if problems:
        raise ValueError("; ".join(problems))
    return moves


def write_table(out: Path, table: dict) -> None:
    (out / TABLE).write_text(json.dumps(table, indent=1, sort_keys=True) + "\n")


def cmd_moves(args) -> int:
    out = Path(args.out)
    table = read_table(out)
    table["moves"] = read_moves(table["clips"])
    write_table(out, table)
    drawn = table["moves"]["moves"]
    print(f"drawn-home: moves written ({len(drawn)} drawn: {', '.join(sorted(drawn))}; "
          f"{len(table['moves']['planned'])} planned)")
    return 0


def cmd_grounds(args) -> int:
    out = Path(args.out)
    table = read_table(out)
    for name, ground in grounds(table["clips"]).items():
        table["clips"][name]["ground"] = ground
    problems = leaning_moves(table["clips"], table.get("moves", {}))
    if problems:
        raise ValueError("; ".join(problems))
    write_table(out, table)
    leaning = sorted(name for name, entry in table["clips"].items() if "lean" in entry["ground"])
    print(f"drawn-home: grounds written ({len(table['clips'])} clips; leaning {', '.join(leaning)})")
    return 0


def cmd_road(args) -> int:
    out = Path(args.out)
    table = read_table(out)
    problems: list[str] = []
    for name in sorted(GAITS):
        entry = table["clips"][name]
        entry["road"], stood, frames, line = measured(out, table["clips"], name)
        problems += slipping(name, stood)
        total = sum(entry["road"]) * road.POINTS
        shoes = ", ".join(f"{s.first} ({len(s.slips)} frames, {s.slip() * road.POINTS:.2f} pt)" for s in stood if s.shoe)
        print(f"drawn-home: {name:22} {total:4.0f} pt of road in {len(entry['frames']) / entry['fps']:.1f} s; shoes planted from "
              f"frame {shoes}")
        tips = [f"{s.first} ({len(s.slips)} frames, {(max(s.slips) - min(s.slips)) * road.POINTS:.1f} pt)" for s in stood if not s.shoe]
        if tips:
            print(f"{'':35} a cane's tip or the end of a shoe from frame {', '.join(tips)}")
        if args.footprints:
            folder = Path(args.footprints)
            folder.mkdir(parents=True, exist_ok=True)
            road.footprints(frames, line, GAITS[name].near, entry["road"], 2 if GAITS[name].loops else 1).save(folder / f"{name}.png")
    for problem in problems:
        print(f"drawn-home: FAIL {problem}")
    if not problems:
        write_table(out, table)
    return 1 if problems else 0


def cmd_pack(args) -> int:
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    clips = clips_from_sources()
    table: dict = {
        "format": FORMAT,
        "version": VERSION,
        "note": ("The drawn figure's frames for the app's scene Home (tools/drawn-home/pack.py; D-UI-23). Each clip: its file "
                 "(the frames' WebP bytes one after another), the rate it plays at, the size every frame shares (pixels), the "
                 "origin pixel (figure space's origin, the ground point under the standing hip), and each frame's [offset, "
                 "length] in the file; ground: how its frames meet ground that is not level (the app's SceneFrameGround); "
                 "road: how far the ground passes under him from each frame to the next, in pixels (a clip that walks). "
                 "pixelsPerUnit: pixels to one figure unit (one pixel of the illustrator's PSD)."),
        "encoder": {"pillow": Image.__version__, "webp": features.version("webp"), "quality": args.quality,
                    "alphaQuality": 100, "method": METHOD},
        "pixelsPerUnit": PIXELS_PER_UNIT,
        "clips": {},
    }
    keep = {TABLE}
    total = 0
    for clip in clips:
        frames = [Image.open(p).convert("RGBA") for p in clip.paths]
        blob, entry = pack_clip(frames, clip.origin, args.quality, clip.lossless, clip.lossless_frames)
        name = file_name(clip.name)
        (out / name).write_bytes(blob)
        keep.add(name)
        total += len(blob)
        table["clips"][clip.name] = dict(file=name, fps=clip.fps, loops=True, source=clip.source, **entry)
        if clip.lossless:
            table["clips"][clip.name]["lossless"] = True
        if clip.lossless_frames:
            table["clips"][clip.name]["losslessFrames"] = list(clip.lossless_frames)
        print(f"drawn-home: {clip.name:22} {len(frames):3} frames at {clip.fps:2} fps, {entry['size'][0]}x{entry['size'][1]}, "
              f"{len(blob) / 1e6:.2f} MB")
    for name, ground in grounds(table["clips"]).items():
        table["clips"][name]["ground"] = ground
    for name in sorted(GAITS):
        table["clips"][name]["road"], stood, _, _ = measured(out, table["clips"], name)
        if slipping(name, stood):
            raise ValueError("; ".join(slipping(name, stood)))
    table["moves"] = read_moves(table["clips"])
    write_table(out, table)
    for stale in out.glob("drawn-home-*.frames"):
        if stale.name not in keep:
            stale.unlink()
            print(f"drawn-home: removed {stale.name}, no clip names it")
    print(f"drawn-home: {len(clips)} clips, {total / 1e6:.2f} MB of frames in {out}")
    return 0


def read_table(folder: Path) -> dict:
    table = load_json(folder / TABLE)
    if table.get("format") != FORMAT or table.get("version") != VERSION:
        raise ValueError(f"{folder / TABLE}: not {FORMAT} version {VERSION}")
    return table


def check_folder(folder: Path, clips: list[Clip] | None) -> list[str]:
    """Every problem with the table in `folder`: a missing file, a frame outside its file or not decoding at the clip's size,
    and, with `clips` (the sources), a frame count, alpha or colour that differs from the source."""
    problems: list[str] = []
    table = read_table(folder)
    sources = {c.name: c for c in clips} if clips is not None else None
    if sources is not None and set(sources) != set(table["clips"]):
        problems.append(f"clips {sorted(table['clips'])} against the sources' {sorted(sources)}")
    try:
        expected_grounds = grounds(table["clips"])
    except ValueError as error:
        problems.append(str(error))
        expected_grounds = {}
    if "moves" in table:
        problems += check_moves(table["moves"], table["clips"])
        problems += leaning_moves(table["clips"], table["moves"])
    for name, entry in sorted(table["clips"].items()):
        if name in expected_grounds and entry.get("ground") != expected_grounds[name]:
            problems.append(f"{name}: ground {entry.get('ground')}, the packer's {expected_grounds[name]}")
        path = folder / entry["file"]
        if not path.exists():
            problems.append(f"{name}: {entry['file']} is missing")
            continue
        blob = path.read_bytes()
        width, height = entry["size"]
        expected_end = 0
        for index, (offset, length) in enumerate(entry["frames"]):
            if offset != expected_end or length <= 0 or offset + length > len(blob):
                problems.append(f"{name} frame {index}: bytes {offset}+{length} do not follow on in a {len(blob)}-byte file")
                break
            expected_end = offset + length
            picture = Image.open(io.BytesIO(blob[offset:offset + length]))
            picture.load()
            if picture.size != (width, height) or picture.mode != "RGBA":
                problems.append(f"{name} frame {index}: {picture.mode} {picture.size}, not RGBA {width}x{height}")
        if expected_end != len(blob):
            problems.append(f"{name}: {len(blob) - expected_end} bytes after the last frame")
            continue
        problems += check_road(folder, table["clips"], name)
        if sources is None or name not in sources:
            continue
        source = sources[name]
        if len(source.paths) != len(entry["frames"]) or source.fps != entry["fps"]:
            problems.append(f"{name}: {len(entry['frames'])} frames at {entry['fps']} fps, the sources {len(source.paths)} at "
                            f"{source.fps}")
            continue
        frames = [Image.open(p).convert("RGBA") for p in source.paths]
        box = ink_box(frames)
        if [box[2] - box[0], box[3] - box[1]] != [width, height]:
            problems.append(f"{name}: size {width}x{height}, the sources' ink {box[2] - box[0]}x{box[3] - box[1]}")
            continue
        origin = [round(source.origin[0] - box[0], 2), round(source.origin[1] - box[1], 2)]
        if origin != entry["originPx"]:
            problems.append(f"{name}: origin {entry['originPx']}, the sources' {origin}")
        if bool(entry.get("lossless")) != source.lossless:
            problems.append(f"{name}: lossless {bool(entry.get('lossless'))}, the packer's {source.lossless}")
        if entry.get("losslessFrames", []) != list(source.lossless_frames):
            problems.append(f"{name}: lossless frames {entry.get('losslessFrames', [])}, the packer's {list(source.lossless_frames)}")
        for index, (frame, (offset, length)) in enumerate(zip(frames, entry["frames"])):
            problems += compare(name, index, frame.crop(box), Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA"),
                                exact=source.lossless or index in source.lossless_frames)
    return problems


def check_road(folder: Path, clips: dict[str, dict], name: str) -> list[str]:
    """Every problem with a clip's road against its own frames: one where he walks and none elsewhere, one number a frame, each
    what the frames measure, and its planted shoes held."""
    given = clips[name].get("road")
    if name not in GAITS:
        return [f"{name}: a road, but the packer measures none (GAITS)"] if given is not None else []
    if given is None or len(given) != len(clips[name]["frames"]):
        return [f"{name}: {len(given or [])} numbers of road for {len(clips[name]['frames'])} frames"]
    if not GAITS[name].loops and not (folder / clips[f"{name.split('.', 1)[0]}.walk"]["file"]).exists():
        return []  # said already: the walk it joins is missing
    now, stood, _, _ = measured(folder, clips, name)
    off = [k for k, (a, b) in enumerate(zip(given, now)) if abs(a - b) > ROAD_ERROR]
    problems = [f"{name}: the road at frames {off} is {[given[k] for k in off]}, the frames' {[now[k] for k in off]}"] if off else []
    return problems + slipping(name, stood)


def compare(name: str, index: int, source: Image.Image, packed: Image.Image, exact: bool = False) -> list[str]:
    """The source frame against its packed copy: alpha exactly, colour on average where the source is opaque; `exact` (a
    lossless clip), every visible pixel's colour exactly."""
    a = np.asarray(source, dtype=np.int16)
    b = np.asarray(packed, dtype=np.int16)
    if a.shape != b.shape:
        return [f"{name} frame {index}: {b.shape} against the source's {a.shape}"]
    if not np.array_equal(a[..., 3], b[..., 3]):
        return [f"{name} frame {index}: the alpha differs from the source"]
    if exact and not np.array_equal(a[..., :3][a[..., 3] > 0], b[..., :3][a[..., 3] > 0]):
        return [f"{name} frame {index}: a lossless frame's colour differs from the source"]
    opaque = a[..., 3] == 255
    mean = float(np.abs(a[..., :3] - b[..., :3])[opaque].mean()) if opaque.any() else 0.0
    if mean > MAX_MEAN_ERROR:
        return [f"{name} frame {index}: colour off by {mean:.2f} levels on average (at most {MAX_MEAN_ERROR})"]
    return []


def check_moves_copy(folder: Path) -> list[str]:
    """Whether the table in `folder` carries tools/drawn-moves/moves.json as it is."""
    table = read_table(folder)
    if "moves" not in table:
        return ["moves: the table has none (pack.py moves writes them)"]
    if table["moves"] != load_json(MOVES):
        return [f"moves: the table's differ from {MOVES.relative_to(ROOT)} (pack.py moves writes them)"]
    return []


def cmd_check(args) -> int:
    folder = Path(args.dir)
    problems = check_folder(folder, None if args.no_sources else clips_from_sources()) + check_moves_copy(folder)
    for problem in problems:
        print(f"drawn-home: FAIL {problem}")
    if not problems:
        table = read_table(folder)
        total = sum((folder / e["file"]).stat().st_size for e in table["clips"].values())
        print(f"drawn-home: {len(table['clips'])} clips checked, {total / 1e6:.2f} MB")
    return 1 if problems else 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    pack = commands.add_parser("pack", help="write the frames and their table")
    pack.add_argument("--out", default=str(OUT))
    pack.add_argument("--quality", type=int, default=QUALITY)
    pack.set_defaults(run=cmd_pack)
    moves = commands.add_parser("moves", help="write only the table's moves (tools/drawn-moves/moves.json)")
    moves.add_argument("--out", default=str(OUT))
    moves.set_defaults(run=cmd_moves)
    ground = commands.add_parser("grounds", help="write only the table's grounds (pack.py's grounds(), its lean included)")
    ground.add_argument("--out", default=str(OUT))
    ground.set_defaults(run=cmd_grounds)
    ways = commands.add_parser("road", help="write only the table's roads, measured from its packed frames (road.py)")
    ways.add_argument("--out", default=str(OUT))
    ways.add_argument("--footprints", help="a folder for a picture of each clip's footprints on its road")
    ways.set_defaults(run=cmd_road)
    check = commands.add_parser("check", help="read the table and the frames back")
    check.add_argument("--dir", default=str(OUT))
    check.add_argument("--no-sources", action="store_true", help="check the files alone, not against the sources")
    check.set_defaults(run=cmd_check)
    args = parser.parse_args(argv)
    if not features.check("webp"):
        print("drawn-home: this Pillow cannot write WebP", file=sys.stderr)
        return 2
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
