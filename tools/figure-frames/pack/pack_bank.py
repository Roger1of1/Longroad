#!/usr/bin/env python3
"""The app's bank of drawn frames (D-UI-21): ingested drawings packed for SceneRendering to draw instead of the rig's parts.

    python3 -I tools/figure-frames/pack/pack_bank.py --kit KIT_DIR --keys KEYS_DIR             # the key drawings, pose to pose
    python3 -I tools/figure-frames/pack/pack_bank.py --kit KIT_DIR [--keys KEYS_DIR] \\
        --clip down=CLIP_DIR --clip rest=CLIP_DIR --clip up=CLIP_DIR                           # in-betweens at a rate
    python3 -I tools/figure-frames/pack/pack_bank.py ... --check                               # rebuild elsewhere, compare bytes
    python3 -I tools/figure-frames/pack/pack_bank.py ... --measure                             # PNG and WebP sizes, nothing written

Inputs, all from the other tools of `tools/figure-frames/`:
- KIT_DIR, the generation kit (`kit/make_kit.py`): `kit.json`'s `moments` give the export second each of the ground seat's rig
  clips starts at (`sitGroundDownStarts`, `sitGroundIdleStarts`, `sitGroundUpStarts`), so a drawing timed in the export is timed
  in its rig clip's own time.
- KEYS_DIR, the key drawings (`ingest/keys_clip.py`: `keys.json` and each key's `KNN/clip.json` and `KNN/frames/0000.png`). Played
  pose to pose, each key from its time until the next key's, nothing in between: the lowering (`sit_ground_down`) from the key
  held when it starts (its first frame) through the keys inside it; the rest (`sit_ground_idle`, a loop) from the keys timed
  inside the hold, or, with none, the one held as it starts; the rise (`sit_ground_up`) as the lowering. A key timed after its
  clip's end, or with no drawing, is left out and listed under `source.skipped`.
- CLIP_DIR, an ingested clip (`ingest/ingest.py --fps 15` for the lowering and the rise, `--fps 10` for the rest; `clip.json`
  and `frames/NNNN.png`): held at its own rate, which must divide 30 (each drawing a whole number of display frames; 12, the
  ingest's default, does not). The lowering and the rise are laid on their rig clip's time from its first frame (each slot
  `i / rate` takes the drawing nearest to it in the export: a constant shift of less than half a drawing), up to the clip's end;
  the rest is the clip's frames as one loop. A clip given here replaces the keys' version of it.

Writes OUT (default `Sources/SceneRendering/Resources/DrawnFrames/reference/`): `drawn-reference.json` (format
`longroad-drawn-frames`, version 1, FigureRig's `FigureFrameBank` reads it and holds the rules) and one image per distinct
drawing, `drawn-reference-<clip>-<NN>.webp` (lossless WebP with alpha, which ImageIO decodes on iOS 14 and later; `--format png`
or `--quality Q` for lossy WebP instead), each cropped to its own box in the ingest's cell. Stale `drawn-reference*` files are
removed. The anchor is the cell's (the ground point under the hips: figure space's origin), and the pixels per figure unit are
the cell's (`ingest.PAGE_PX_PER_PT` pixels a point, the child `ingest.FIGURE_PT` points tall for `fflib.FIGURE_UNITS` units),
brought down to `CAP_PX_PER_UNIT` (sharp at @3x for a figure 150 points tall, no larger) when the cell is finer; never up.

Python with Pillow and NumPy only, no network; deterministic: the same inputs give the same bytes (`--check`).
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import shutil
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "ingest"))
import fflib  # noqa: E402
import ingest  # noqa: E402

ROOT = fflib.ROOT
FORMAT = "longroad-drawn-frames"
VERSION = 1
DISPLAY_RATE = 30
BODY = "reference"
PREFIX = "drawn-reference"
DEFAULT_OUT = ROOT / "Sources" / "SceneRendering" / "Resources" / "DrawnFrames" / BODY
CLIPS_DIR = ROOT / "Sources" / "FigureRig" / "Resources"
# The bank's clips: the ingest's name, the rig clip it stands for, the kit moment its start is, whether it loops, and the rate
# its in-betweens are made at (an action 15 a second, a hold 10).
CLIPS = [
    dict(name="down", rig="sit_ground_down", moment="sitGroundDownStarts", loops=False, rate=15),
    dict(name="rest", rig="sit_ground_idle", moment="sitGroundIdleStarts", loops=True, rate=10),
    dict(name="up", rig="sit_ground_up", moment="sitGroundUpStarts", loops=False, rate=15),
]
# Sharp at @3x for a figure about 150 pt tall (450 device pixels for the child's height), and no larger: the part images'
# own scale (FigurePartArt.imageScale 0.375) is about the same.
CAP_PX_PER_UNIT = 450.0 / fflib.FIGURE_UNITS


def frames_of(seconds: float) -> int:
    """Whole display frames nearest to `seconds`."""
    return int(round(seconds * DISPLAY_RATE))


def clip_frames(duration: float) -> int:
    """How many display frames a rig clip of `duration` seconds is on screen: its own time on its k-th tick lies in
    (k/30, (k+1)/30] and stops at its duration (FigureFrameBank.frame), so frames 0 to ceil(duration x 30) - 1."""
    return int(np.ceil(duration * DISPLAY_RATE - 1e-6))


def seconds(frames: int) -> float:
    return round(frames / DISPLAY_RATE, 6)


def rig_clip(name: str) -> dict:
    """A rig clip's duration and loop, from the clip FigureRig bundles."""
    data = json.loads((CLIPS_DIR / f"{name}.json").read_text())
    return dict(duration=float(data["duration"]), loop=data.get("loop"))


def cell_of(clip_json: dict) -> dict:
    """The ingest's cell: size (px), anchor (px), pixels per figure unit."""
    px_per_unit = float(clip_json["pxPerPoint"]) * ingest.FIGURE_PT / fflib.FIGURE_UNITS
    return dict(size=tuple(int(v) for v in clip_json["cell"]), anchor=tuple(float(v) for v in clip_json["anchor"]),
                px_per_unit=px_per_unit)


class Drawing:
    """One drawing: its pixels cropped to its box in the (scaled) cell, where it came from, and its time if pose to pose."""

    def __init__(self, image: Image.Image, box: tuple[int, int, int, int], source: dict, frame: int | None = None):
        self.image = image
        self.box = box
        self.source = source
        self.frame = frame

    def key(self) -> str:
        h = hashlib.sha256(self.image.tobytes())
        h.update(repr((self.image.size, self.box)).encode())
        return h.hexdigest()


def load_drawing(path: Path, scale: float, source: dict, frame: int | None = None) -> Drawing:
    """A cell's frame, brought down to the cap when it is finer (Lanczos on premultiplied alpha), cropped to its alpha's box."""
    rgba = Image.open(path).convert("RGBA")
    if scale < 1:
        size = (max(1, round(rgba.width * scale)), max(1, round(rgba.height * scale)))
        rgba = rgba.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
    box = rgba.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
    if box is None:
        raise SystemExit(f"pack_bank: {path} holds no drawing (all transparent)")
    cropped = rgba.crop(box)
    return Drawing(cropped, (box[0], box[1], box[2] - box[0], box[3] - box[1]), source, frame)


def scale_for(cell: dict) -> float:
    return min(1.0, CAP_PX_PER_UNIT / cell["px_per_unit"])


def keys_clips(keys_dir: Path, moments: dict) -> tuple[dict, dict, list]:
    """The key drawings as pose-to-pose clips: {name: [Drawing]}, the cell, and the keys left out (with why)."""
    doc = json.loads((keys_dir / "keys.json").read_text())
    cells, keys = [], []
    for k in doc["keys"]:
        clip_json = json.loads((keys_dir / k["tag"] / "clip.json").read_text())
        cells.append(cell_of(clip_json))
        keys.append(k)
    if not keys:
        raise SystemExit("pack_bank: the keys folder has no key drawings")
    cell = cells[0]
    if any(c != cell for c in cells):
        raise SystemExit("pack_bank: the keys were ingested into different cells")
    scale = scale_for(cell)
    skipped = [dict(tag=f"K{int(s['index']):02d}", name=s["name"], t=s["t"], why=s.get("why", "no usable drawing"))
               for s in doc.get("skipped", [])]
    keys.sort(key=lambda k: float(k["t"]))
    out: dict[str, list[Drawing]] = {}
    used: set[str] = set()
    for n, spec in enumerate(CLIPS):
        start = float(moments[spec["moment"]])
        rig = rig_clip(spec["rig"])
        end_frame = clip_frames(rig["duration"])
        # A clip is on top of the body track until the next one starts (the playhead follows the top): its keys are those
        # timed before then, and before its own end.
        top_until = frames_of(float(moments[CLIPS[n + 1]["moment"]]) - start) if n + 1 < len(CLIPS) else end_frame
        locals_ = [(frames_of(float(k["t"]) - start), k) for k in keys]
        inside = [(f, k) for f, k in locals_ if 0 <= f < min(end_frame, top_until) or (spec["loops"] and 0 <= f < top_until)]
        before = [(f, k) for f, k in locals_ if f < 0]
        if spec["loops"]:
            # A hold's drawings are the keys timed inside it (the first from its start); with none, the one held as it starts.
            chosen = [(f - inside[0][0], k) for f, k in inside] if inside else [(0, before[-1][1])] if before else []
            end_frame = frames_of(float(rig["loop"]["end"]) - float(rig["loop"]["start"])) if rig["loop"] else end_frame
        else:
            chosen = list(inside)
            if before and (not chosen or chosen[0][0] > 0):
                chosen.insert(0, (0, before[-1][1]))          # the key held as the clip starts
        drawings = []
        for f, k in chosen:
            if drawings and drawings[-1].frame == f:
                drawings.pop()                                # two keys on one frame: the later one
            path = keys_dir / k["tag"] / "frames" / "0000.png"
            source = dict(tag=k["tag"], name=k["name"], exportSeconds=k["t"], generation=k.get("source"),
                          generationSha256=k.get("sha256"))
            drawings.append(load_drawing(path, scale, source, frame=f))
            used.add(k["tag"])
        if drawings:
            out[spec["name"]] = dict(drawings=drawings, end_frame=end_frame)
    for f_k in keys:
        if f_k["tag"] not in used:
            skipped.append(dict(tag=f_k["tag"], name=f_k["name"], t=f_k["t"],
                                why="timed after the end of the seat's clips (the rig draws the stand after the rise)"))
    skipped.sort(key=lambda s: s["tag"])
    return out, dict(cell, scale=scale), skipped


def rate_clip(spec: dict, clip_dir: Path, moments: dict) -> tuple[dict, dict]:
    """An ingested clip held at its own rate: {drawings, end_frame, rate} and its cell."""
    clip_json = json.loads((clip_dir / "clip.json").read_text())
    fps = float(clip_json["fps"])
    rate = int(round(fps))
    if abs(fps - rate) > 1e-6 or rate < 1 or DISPLAY_RATE % rate:
        raise SystemExit(f"pack_bank: {clip_dir} was sampled at {fps} a second; ingest it with --fps 15 (an action) or 10 "
                         f"(a hold), a rate that divides {DISPLAY_RATE}")
    if rate != spec["rate"]:
        print(f"pack_bank: note: {spec['name']} at {rate} a second (the plan says {spec['rate']})")
    cell = cell_of(clip_json)
    scale = scale_for(cell)
    frames = sorted((clip_dir / "frames").glob("*.png"))
    if not frames:
        raise SystemExit(f"pack_bank: {clip_dir} has no frames")
    blocking = clip_json.get("blocking", {})
    first = float(blocking.get("start", 0.0)) + float(blocking.get("offsetSeconds", 0.0))   # the export second frame 0 shows
    each = DISPLAY_RATE // rate
    rig = rig_clip(spec["rig"])
    source = dict(clip=clip_dir.name, fps=fps, frames=len(frames), file=clip_json.get("source", {}).get("file"),
                  sha256=clip_json.get("source", {}).get("sha256"), exportStart=first)
    if spec["loops"]:
        picks = list(range(len(frames)))
    else:
        start = float(moments[spec["moment"]])
        slots = -(-clip_frames(rig["duration"]) // each)                 # enough drawings to reach the clip's last frame
        picks = []
        for i in range(slots):
            k = int(round((start + i / rate - first) * fps))            # the source frame nearest the slot's start
            if not 0 <= k < len(frames):
                break
            picks.append(k)
        if not picks:
            raise SystemExit(f"pack_bank: {clip_dir} does not cover {spec['rig']} from its start ({start} s in the export)")
    drawings = [load_drawing(frames[k], scale, dict(source, frame=k)) for k in picks]
    return dict(drawings=drawings, end_frame=len(drawings) * each, rate=rate, source=source), dict(cell, scale=scale)


def encode(image: Image.Image, fmt: str, quality: int | None) -> bytes:
    buf = io.BytesIO()
    if fmt == "png":
        image.save(buf, format="PNG", optimize=True)
    elif quality is None:
        image.save(buf, format="WEBP", lossless=True, quality=100, method=6)
    else:
        image.save(buf, format="WEBP", quality=quality, method=6, alpha_quality=100)
    return buf.getvalue()


def build(args, out: Path) -> dict:
    kit = json.loads((args.kit / "kit.json").read_text())
    moments = kit.get("moments") or {}
    for spec in CLIPS:
        if spec["moment"] not in moments:
            raise SystemExit(f"pack_bank: the kit's moments have no {spec['moment']}")
    clips: dict[str, dict] = {}
    cells: dict[str, dict] = {}
    skipped: list = []
    if args.keys:
        keyed, cell, skipped = keys_clips(args.keys, moments)
        for name, c in keyed.items():
            clips[name] = dict(c, rate=None, source=dict(keys=args.keys.name))
            cells[name] = cell
    for item in args.clip:
        name, _, folder = item.partition("=")
        spec = next((s for s in CLIPS if s["name"] == name), None)
        if spec is None or not folder:
            raise SystemExit(f"pack_bank: --clip NAME=DIR with NAME one of {', '.join(s['name'] for s in CLIPS)}")
        clips[name], cells[name] = rate_clip(spec, Path(folder), moments)
    if not clips:
        raise SystemExit("pack_bank: nothing to pack (give --keys, --clip, or both)")

    fmt = args.format
    ext = "png" if fmt == "png" else "webp"
    files: dict[str, str] = {}      # drawing key -> file name
    written: dict[str, bytes] = {}
    manifest_clips = []
    for spec in CLIPS:
        c = clips.get(spec["name"])
        if c is None:
            continue
        cell = cells[spec["name"]]
        scale = cell["scale"]
        size = (round(cell["size"][0] * scale), round(cell["size"][1] * scale)) if scale < 1 else cell["size"]
        entries = []
        for i, d in enumerate(c["drawings"]):
            key = d.key()
            if key not in files:
                files[key] = f"{PREFIX}-{spec['name']}-{i:02d}.{ext}"
                written[files[key]] = encode(d.image, fmt, args.quality)
            entry = dict(file=files[key], at=[d.box[0], d.box[1]], size=[d.box[2], d.box[3]])
            if c["rate"] is None:
                entry["t"] = seconds(d.frame)
            entry["source"] = d.source
            entries.append(entry)
        manifest_clips.append(dict(
            name=spec["name"], rigClip=spec["rig"], **{"from": 0.0}, to=seconds(c["end_frame"]), loops=spec["loops"],
            rate=c["rate"], canvas=list(size), anchor=[round(v * scale, 3) for v in cell["anchor"]],
            pixelsPerUnit=round(cell["px_per_unit"] * scale, 6), drawings=entries, source=c["source"],
        ))
    manifest = {
        "format": FORMAT, "version": VERSION, "body": BODY, "displayRate": DISPLAY_RATE,
        "note": "Written by tools/figure-frames/pack/pack_bank.py; read by FigureRig's FigureFrameBank, drawn by SceneRendering "
                "(D-UI-21). Do not edit by hand.",
        "source": dict(kit=args.kit.name, kitGitCommit=kit.get("gitCommit"), moments={s["moment"]: moments[s["moment"]] for s in CLIPS},
                       format=fmt if fmt == "png" else ("webp lossless" if args.quality is None else f"webp q{args.quality}"),
                       skipped=skipped),
        "clips": manifest_clips,
    }
    out.mkdir(parents=True, exist_ok=True)
    for stale in out.glob(f"{PREFIX}*"):
        stale.unlink()
    for name, data in sorted(written.items()):
        (out / name).write_bytes(data)
    fflib.write_json(manifest, out / f"{PREFIX}.json")
    total = sum(len(b) for b in written.values()) + (out / f"{PREFIX}.json").stat().st_size
    return dict(manifest=manifest, files=sorted(written), bytes=total)


def measure(args) -> None:
    """Every distinct drawing's size as PNG and as WebP (lossless, q95, q90), the bank written nowhere."""
    with tempfile.TemporaryDirectory() as tmp:
        args.format, args.quality = "png", None
        result = build(args, Path(tmp) / "bank")
        sizes = {"png (optimize)": 0, "webp lossless": 0, "webp q95": 0, "webp q90": 0}
        for name in result["files"]:
            image = Image.open(Path(tmp) / "bank" / name).convert("RGBA")
            sizes["png (optimize)"] += len(encode(image, "png", None))
            sizes["webp lossless"] += len(encode(image, "webp", None))
            sizes["webp q95"] += len(encode(image, "webp", 95))
            sizes["webp q90"] += len(encode(image, "webp", 90))
        print(f"pack_bank: {len(result['files'])} drawings")
        for k, v in sizes.items():
            print(f"  {k:16s} {v / 1024:8.1f} KB")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--kit", type=Path, required=True, help="the generation kit (kit.json's moments)")
    parser.add_argument("--keys", type=Path, help="keys_clip.py's output: the key drawings, pose to pose")
    parser.add_argument("--clip", action="append", default=[], help="NAME=DIR: an ingested clip (down, rest, up) at its rate")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    parser.add_argument("--format", choices=["webp", "png"], default="webp")
    parser.add_argument("--quality", type=int, help="lossy WebP at this quality (default: lossless)")
    parser.add_argument("--check", action="store_true", help="rebuild in a temporary folder and compare with OUT, byte for byte")
    parser.add_argument("--measure", action="store_true", help="print the drawings' sizes as PNG and WebP; write nothing")
    args = parser.parse_args()
    if args.measure:
        measure(args)
        return 0
    if args.check:
        with tempfile.TemporaryDirectory() as tmp:
            fresh = Path(tmp) / "bank"
            build(args, fresh)
            want = sorted(p.name for p in fresh.iterdir())
            have = sorted(p.name for p in args.out.glob(f"{PREFIX}*")) if args.out.exists() else []
            if want != have:
                print(f"pack_bank --check: the files differ: written {want}, in {args.out} {have}")
                return 1
            differ = [n for n in want if (fresh / n).read_bytes() != (args.out / n).read_bytes()]
            if differ:
                print(f"pack_bank --check: these differ byte for byte: {differ}")
                return 1
            print(f"pack_bank --check: {args.out} is what the tool writes ({len(want)} files)")
        return 0
    result = build(args, args.out)
    m = result["manifest"]
    for c in m["clips"]:
        how = f"{c['rate']} a second" if c["rate"] else "pose to pose"
        print(f"pack_bank: {c['name']} ({c['rigClip']}): {len(c['drawings'])} drawings, {how}, {c['from']}-{c['to']} s"
              f"{', loops' if c['loops'] else ''}; canvas {c['canvas'][0]}x{c['canvas'][1]}, {c['pixelsPerUnit']} px a unit")
    for s in m["source"]["skipped"]:
        print(f"pack_bank: left out {s['tag']} {s['name']} ({s['t']} s): {s['why']}")
    print(f"pack_bank: {len(result['files'])} images and the manifest, {result['bytes'] / 1024:.1f} KB -> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
