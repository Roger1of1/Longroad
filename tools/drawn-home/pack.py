#!/usr/bin/env python3
"""Packs the drawn figure's frames for the app's scene Home (D-UI-23, 1 December 2026).

Roger, 1 December 2026: the figure in the app moves from the drawn frames, not the rig ("我非常不喜欢那个骨架"), and the widget
plays a reduced version of the same animation. The widget's timer fonts are 3x tiles with dithered alpha, too small and too coarse
for Home's figure, so Home gets its own copy of the same drawings, made here from the sources the widget's bake reads:

- the eight age packs, tools/widget-bake/drawn-ages/<loop>/ (ages.json: 30 fps), played at 15 fps (every second frame);
- the child's six loops, tools/widget-bake/drawn-frames/<loop>/ (loops.json: 30 fps), at 15 fps;
- the child's two sequences, tools/widget-bake/drawn-sequences/ (sequences.json: their frames retimed to 10 fps), at 10 fps.

Each clip's frames are cropped to the box round the ink of all of them (one size and one origin per clip), encoded as lossy WebP
with lossless alpha, and written one after another into one file per clip (`drawn-home-<clip>.frames`); the table
(`drawn-home.json`) gives each frame's byte range, the clip's rate, size and origin pixel (figure space's origin, the ground point
under the standing hip, one figure unit = one pixel of the illustrator's PSD, `pixelsPerUnit` pixels to a unit). The app reads
the table and decodes each frame with ImageIO (App/Home/Scene/DrawnHomeFrames.swift); Release leaves every `drawn-home*` file out
(project.yml) and the release harness refuses one there.

    python3 tools/drawn-home/pack.py pack            # writes App/DrawnHome/
    python3 tools/drawn-home/pack.py check           # reads App/DrawnHome/ back against the sources

The packer uses Pillow with WebP support and numpy (the system python3 here: Pillow 13.0.0, numpy 2.5.3); the versions of
Pillow and libwebp go into the table.
The encoder is deterministic for one libwebp version, so `check` compares pictures, not bytes: every frame decodes at its clip's
size, its alpha equals the source's, and its colour stays within `MAX_MEAN_ERROR` of the source on average where it is opaque.

Each clip also carries its "ground" (3 December 2026; Roger: "人在坐着和走路的时候跟地面的接触要自然一点"): how the scene Home stands
it on a slope (the Metal function `standOnSlope`, App/Home/Scene/StandOnSlope.metal, which SceneRendering's `SceneSlopeContact`
feeds), measured on the frames it plays by the rules of tools/widget-bake/ground_contact.py, in figure units from its origin:
"rule" (stand, walk, run, cane, seat or crouch), "height" (the body's, measured), "anchorX" (where the shear is zero: the origin,
or a seat's contact), "ramp" (w is 0 at the first height and 1 at the second and below), "rampLinear", "legs" (a seat's legs box:
x from the anchor where its weight is 0 and 1, the heights where it is 0 and 1; null for any other body), "leanPerDegree", and
"padding" ("top", "bottom", "behind", "ahead") and "maxSampleOffset", how far the slopes `ground_contact.SLOPES` move ink out of
the clip's box (the frames are cropped to their ink) and how far a pixel moves at most, for the range of "slopes" (degrees). An
optional key read leniently: the table's version stays 1, and a table without it stands every frame as drawn. `check` rebuilds
every clip's ground from the sources and compares.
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
sys.path.insert(0, str(BAKE))
import ground_contact  # noqa: E402  (the rules for the figure on sloped ground, shared with the widget's bake)
AGES = BAKE / "drawn-ages"
LOOPS = BAKE / "drawn-frames"
SEQUENCES = BAKE / "drawn-sequences"
OUT = ROOT / "App" / "DrawnHome"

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

# The child's loops (loops.json) and sequences (sequences.json) under the app's clip names.
CHILD_LOOPS = {
    "walk": "child.walk",
    "stand": "child.stand",
    "standYawn": "child.standYawn",
    "seated": "child.seat",
    "seatedYawn": "child.seatYawn",
    "knees": "child.knees",
}
CHILD_SEQUENCES = {
    "walkStopStretch": "child.walkStopStretch",
    "tiredYawn": "child.tiredYawn",
}


@dataclass
class Clip:
    """One clip as the app plays it: its frames (paths, in order), the rate it plays at, and its origin pixel in the sources."""

    name: str
    paths: list[Path]
    fps: int
    origin: tuple[float, float]
    source: str


def load_json(path: Path) -> dict:
    with path.open() as f:
        return json.load(f)


def every(paths: list[Path], step: int) -> list[Path]:
    """Every `step`-th path from the first; the drawn count must be a multiple of `step`, so the loop's seam keeps its step."""
    if len(paths) % step:
        raise ValueError(f"{len(paths)} frames do not divide by {step}")
    return paths[::step]


def frame_paths(folder: Path) -> list[Path]:
    paths = sorted(folder.glob("frame-*.png"))
    if not paths:
        raise FileNotFoundError(f"no frame-*.png in {folder}")
    return paths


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
        step = int(entry["fps"]) // 15
        clips.append(Clip(name, every(frame_paths(folder), step), 15, (float(origin[0]), float(origin[1])),
                          f"tools/widget-bake/drawn-ages/{entry['loop']} ({entry['fps']} fps, every {step})"))
    loops = load_json(LOOPS / "loops.json")["loops"]
    for given, name in sorted(CHILD_LOOPS.items()):
        entry = loops[given]
        if abs(float(entry["pxPerUnit"]) - PIXELS_PER_UNIT) > 1e-9:
            raise ValueError(f"{name}: {entry['pxPerUnit']} pixels a unit, not {PIXELS_PER_UNIT}")
        step = int(entry["fps"]) // 15
        origin = entry["originPx"]
        clips.append(Clip(name, every(frame_paths(LOOPS / given), step), 15, (float(origin[0]), float(origin[1])),
                          f"tools/widget-bake/drawn-frames/{given} ({entry['fps']} fps, every {step})"))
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


def ink_box(frames: list[Image.Image]) -> tuple[int, int, int, int]:
    """The box round every frame's ink (alpha above 0), as (left, top, right, bottom)."""
    boxes = [f.getchannel("A").getbbox() for f in frames]
    boxes = [b for b in boxes if b]
    if not boxes:
        raise ValueError("no ink in any frame")
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def encode(frame: Image.Image, quality: int = QUALITY) -> bytes:
    buffer = io.BytesIO()
    frame.save(buffer, "WEBP", quality=quality, alpha_quality=100, method=METHOD)
    return buffer.getvalue()


def pack_clip(frames: list[Image.Image], origin: tuple[float, float], quality: int = QUALITY) -> tuple[bytes, dict]:
    """One clip's frames cropped to their common ink box and encoded one after another: the bytes and the table's geometry."""
    sizes = {f.size for f in frames}
    if len(sizes) != 1:
        raise ValueError(f"frames of different sizes: {sorted(sizes)}")
    box = ink_box(frames)
    blob = bytearray()
    ranges: list[list[int]] = []
    for frame in frames:
        data = encode(frame.crop(box), quality)
        ranges.append([len(blob), len(data)])
        blob += data
    entry = {
        "size": [box[2] - box[0], box[3] - box[1]],
        "originPx": [round(origin[0] - box[0], 2), round(origin[1] - box[1], 2)],
        "frames": ranges,
    }
    return bytes(blob), entry


def ground_of(clip: Clip, frames: list[Image.Image]) -> dict:
    """The clip's "ground": how the scene Home stands it on a slope (tools/widget-bake/ground_contact.py), measured on the
    frames it plays."""
    age, action = clip.name.split(".", 1)
    return ground_contact.app_ground(age, action, frames, clip.origin, PIXELS_PER_UNIT)


def file_name(clip: str) -> str:
    return "drawn-home-" + clip.replace(".", "-") + ".frames"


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
                 "length] in the file. pixelsPerUnit: pixels to one figure unit (one pixel of the illustrator's PSD). ground: "
                 "how the scene Home stands the clip on a slope, in figure units (tools/widget-bake/ground_contact.py)."),
        "encoder": {"pillow": Image.__version__, "webp": features.version("webp"), "quality": args.quality,
                    "alphaQuality": 100, "method": METHOD},
        "pixelsPerUnit": PIXELS_PER_UNIT,
        "clips": {},
    }
    keep = {TABLE}
    total = 0
    for clip in clips:
        frames = [Image.open(p).convert("RGBA") for p in clip.paths]
        blob, entry = pack_clip(frames, clip.origin, args.quality)
        name = file_name(clip.name)
        (out / name).write_bytes(blob)
        keep.add(name)
        total += len(blob)
        table["clips"][clip.name] = dict(file=name, fps=clip.fps, loops=True, source=clip.source, ground=ground_of(clip, frames),
                                         **entry)
        print(f"drawn-home: {clip.name:22} {len(frames):3} frames at {clip.fps:2} fps, {entry['size'][0]}x{entry['size'][1]}, "
              f"{len(blob) / 1e6:.2f} MB")
    (out / TABLE).write_text(json.dumps(table, indent=1, sort_keys=True) + "\n")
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
    for name, entry in sorted(table["clips"].items()):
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
        problems += compare_ground(name, entry.get("ground"), ground_of(source, frames))
        for index, (frame, (offset, length)) in enumerate(zip(frames, entry["frames"])):
            problems += compare(name, index, frame.crop(box), Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA"))
    return problems


def compare_ground(name: str, packed: dict | None, rebuilt: dict) -> list[str]:
    """The table's ground for a clip against the one its sources give now: equal, but for the padding and the largest sample
    offset, which may round a unit apart on another machine's floating point."""
    if packed is None:
        return [f"{name}: no ground (pack again)"]
    loose = ("padding", "maxSampleOffset")
    if {k: v for k, v in packed.items() if k not in loose} != {k: v for k, v in rebuilt.items() if k not in loose}:
        return [f"{name}: ground {json.dumps(packed)}, the sources' {json.dumps(rebuilt)}"]
    pads = [(packed["padding"][k], rebuilt["padding"][k]) for k in rebuilt["padding"]]
    pads.append((packed["maxSampleOffset"], rebuilt["maxSampleOffset"]))
    if set(packed["padding"]) != set(rebuilt["padding"]) or any(abs(a - b) > 1 for a, b in pads):
        return [f"{name}: padding {packed['padding']} and offset {packed['maxSampleOffset']}, the sources' "
                f"{rebuilt['padding']} and {rebuilt['maxSampleOffset']}"]
    return []


def compare(name: str, index: int, source: Image.Image, packed: Image.Image) -> list[str]:
    """The source frame against its packed copy: alpha exactly, colour on average where the source is opaque."""
    a = np.asarray(source, dtype=np.int16)
    b = np.asarray(packed, dtype=np.int16)
    if a.shape != b.shape:
        return [f"{name} frame {index}: {b.shape} against the source's {a.shape}"]
    if not np.array_equal(a[..., 3], b[..., 3]):
        return [f"{name} frame {index}: the alpha differs from the source"]
    opaque = a[..., 3] == 255
    mean = float(np.abs(a[..., :3] - b[..., :3])[opaque].mean()) if opaque.any() else 0.0
    if mean > MAX_MEAN_ERROR:
        return [f"{name} frame {index}: colour off by {mean:.2f} levels on average (at most {MAX_MEAN_ERROR})"]
    return []


def cmd_check(args) -> int:
    folder = Path(args.dir)
    problems = check_folder(folder, None if args.no_sources else clips_from_sources())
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
