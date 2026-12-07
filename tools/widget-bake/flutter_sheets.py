#!/usr/bin/env python3
"""Before-and-after contact sheets for the drawn widget's flicker and stutter fixes (23 November 2026; Roger, TestFlight 2062.2:
"会有轻微闪烁和卡顿感"), for docs/reviews/2026-11-24-widget-black-and-flutter.md. Made from the committed drawn frames with
drawn_bake.py's own functions, so they show what the bake makes:

  flutter.png   a few frames of the seated loop and of sequence A, a soft edge enlarged 4x, laid on the light sky as one, two and
                three copies (what the relay lanes draw when every timer is on time: two; when one is late, for an instant: one or
                three), with the difference of one copy from two, amplified 6x. Before: the alpha baked for two copies (until 24
                November 2026). After: the alpha dithered (any number of copies, the same pixels).
  cadence.png   the first 1.4 s of sequence A's walk (14 played frames at 10 fps), the legs: before, the drawn frame nearest
                each time (12 fps played at 10: 0, 1, 2, 4, 5, 6, 7, 8, 10, ...: a frame skipped twice a second); tried and
                not used, the two nearest laid together at each frame's own time (ghost legs); after, the nearer drawn frame
                moved to each frame's time by optical flow (the committed retimed frames, generation/sequences/tools/retime.py),
                then dithered. Under each, the drawn frames or the drawn time it shows.
  steps.json    for the same walk, how far the picture moves from one played frame to the next (the mean difference of
                consecutive smooth tiles, premultiplied, in levels), and the step at a skipped frame against the others: a
                jump before, even after.

    python -I tools/widget-bake/flutter_sheets.py OUT_DIR     # Pillow, numpy and fontTools (bake.sh's environment)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drawn_bake as db  # noqa: E402

SKY = db.SKIES["light"]
ZOOM = 4
CROP = 44          # tile px of the enlarged edge
GAP = 6


def font(size: int = 13):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:                                    # an older Pillow without a scalable default
        return ImageFont.load_default()


def on_sky(tile: Image.Image, copies: int) -> Image.Image:
    return Image.fromarray(db.laid_copies(tile, SKY, copies).astype(np.uint8), "RGB")


def enlarged(image: Image.Image, box: tuple[int, int, int, int]) -> Image.Image:
    part = image.crop(box)
    return part.resize((part.width * ZOOM, part.height * ZOOM), Image.NEAREST)


def difference(a: Image.Image, b: Image.Image, box) -> Image.Image:
    d = np.abs(np.asarray(a, np.int16) - np.asarray(b, np.int16)).max(axis=-1)
    picture = Image.fromarray(np.clip(255 - 6 * d, 0, 255).astype(np.uint8), "L").convert("RGB")
    return enlarged(picture, box)


def soft_edge(tile: Image.Image) -> tuple[int, int, int, int]:
    """A CROP x CROP box round the tile's most partly transparent patch (the edges and washes that flickered)."""
    a = np.asarray(tile.getchannel("A"), np.int16)
    partial = ((a > 0) & (a < 255)).astype(np.float64)
    best, at = -1.0, (0, 0)
    for y in range(0, a.shape[0] - CROP, 4):
        for x in range(0, a.shape[1] - CROP, 4):
            score = partial[y:y + CROP, x:x + CROP].sum()
            if score > best:
                best, at = score, (x, y)
    return at[0], at[1], at[0] + CROP, at[1] + CROP


def clip_frames(kind: str, name: str):
    """The drawn frames, their rate and seconds, and the clip's tile geometry, as the bake lays them."""
    if kind == "loop":
        loops, _ = db.read_loops(HERE / "drawn-frames")
        entry = loops[name]
        drawn = [Image.open(p).convert("RGBA") for p in entry["paths"]] * db.LOOP_SECONDS
        drawn_fps, seconds = db.FPS, db.LOOP_SECONDS
    else:
        sequences, _ = db.read_sequences(HERE / "drawn-sequences")
        entry = sequences[name]
        drawn = [Image.open(p).convert("RGBA") for p in entry["paths"]]
        drawn_fps, seconds = entry["fps"], int(entry["seconds"])
    retimed = [Image.open(p).convert("RGBA") for p in entry["playedPaths"]] if entry.get("playedPaths") else None
    frames, _, _ = db.played_frames(drawn, drawn_fps, db.SEQUENCE_FPS, seconds, retimed)
    g = db.sequence_geometry(frames, entry["pxPerUnit"], db.SCALE)
    return entry, drawn, drawn_fps, seconds, frames, g


def flutter_sheet(out: Path) -> None:
    rows = [("loop", "seated", 0), ("loop", "seated", 12), ("sequence", "walkStopStretch", 8), ("sequence", "walkStopStretch", 60)]
    cell = CROP * ZOOM
    labels = ["1 copy", "2 copies", "3 copies", "1 vs 2, x6"]
    width = 8 * cell + 9 * GAP + 2 * GAP
    head = 44
    sheet = Image.new("RGB", (width, head + len(rows) * (cell + 22 + GAP) + GAP), (255, 255, 255))
    draw = ImageDraw.Draw(sheet)
    draw.text((GAP, 4), "BEFORE: alpha baked for two copies (until 23 Nov 2026)", fill=(160, 30, 30), font=font(14))
    draw.text((GAP + 4 * (cell + GAP) + 2 * GAP, 4), "AFTER: alpha dithered (any number of copies alike)", fill=(20, 110, 40),
              font=font(14))
    for i, label in enumerate(labels * 2):
        x = GAP + i * (cell + GAP) + (2 * GAP if i >= 4 else 0)
        draw.text((x, 24), label, fill=(60, 60, 60), font=font(12))
    cache = {}
    for r, (kind, name, k) in enumerate(rows):
        if name not in cache:
            cache[name] = clip_frames(kind, name)
        _, _, _, _, frames, g = cache[name]
        frame = frames[k]
        before = db.resample(frame, g, copies=2)
        after = db.resample(frame, g, dither=True)
        box = soft_edge(db.resample(frame, g))
        y = head + r * (cell + 22 + GAP)
        cells = []
        for tile in (before, after):
            one, two, three = (on_sky(tile, n) for n in (1, 2, 3))
            cells += [enlarged(one, box), enlarged(two, box), enlarged(three, box), difference(one, two, box)]
        for i, picture in enumerate(cells):
            x = GAP + i * (cell + GAP) + (2 * GAP if i >= 4 else 0)
            sheet.paste(picture, (x, y))
        draw.text((GAP, y + cell + 3), f"{kind} {name}, frame {k} (played at 10 fps); tile px {box[0]}-{box[2]} x "
                  f"{box[1]}-{box[3]}, enlarged {ZOOM}x on the light sky", fill=(60, 60, 60), font=font(12))
    sheet.save(out / "flutter.png", optimize=True)


def cadence_sheet(out: Path) -> dict:
    entry, drawn, drawn_fps, seconds, frames, g = clip_frames("sequence", "walkStopStretch")
    count = 14
    nearest = [drawn[i] for i in db.sequence_source_frames(drawn_fps, db.SEQUENCE_FPS, seconds)]
    plan = db.sequence_blend_plan(drawn_fps, db.SEQUENCE_FPS, seconds)
    blended = [db.blend(drawn[i], drawn[j], w) for i, j, w in plan[:20]]
    before = [db.resample(f, g, copies=2) for f in nearest[:20]]
    tried = [db.resample(f, g, dither=True) for f in blended]
    after = [db.resample(f, g, dither=True) for f in frames[:20]]
    # The legs: the lower 45% of the tile.
    top = int(g["height"] * 0.55)
    box = (0, top, g["width"], g["height"])
    cw, ch = box[2] - box[0], box[3] - box[1]
    head = 24
    sheet = Image.new("RGB", (GAP + count * (cw + GAP), head + 3 * (ch + 34 + GAP + 18) + GAP), (255, 255, 255))
    draw = ImageDraw.Draw(sheet)
    moved = [f"{round(k * 1.2, 1):g}" for k in range(20)]
    rows = (("BEFORE: the nearest drawn frame (12 fps played at 10: drawn frames 3, 9, 15, ... skipped)", before,
             [str(i) for i in db.sequence_source_frames(drawn_fps, db.SEQUENCE_FPS, seconds)], (160, 30, 30)),
            ("TRIED, NOT USED: the two nearest laid together at each frame's time (two ghost legs, sharp every fifth frame)",
             tried, [str(i) if w == 0 else f"{i}+{j} ({w:.1f})" for i, j, w in plan], (150, 110, 20)),
            ("AFTER: the nearer drawn frame moved to each frame's time by optical flow (retime.py), then dithered", after,
             [f"t {m}" for m in moved], (20, 110, 40)))
    for r, (title, tiles, sources, colour) in enumerate(rows):
        y = head + r * (ch + 34 + GAP + 18)
        draw.text((GAP, y - 18), title, fill=colour, font=font(13))
        for k in range(count):
            x = GAP + k * (cw + GAP)
            sheet.paste(on_sky(tiles[k], 2).crop(box), (x, y))
            draw.text((x, y + ch + 2), f"{k / 10:.1f} s", fill=(60, 60, 60), font=font(11))
            draw.text((x, y + ch + 16), sources[k], fill=(60, 60, 60), font=font(11))
    sheet.save(out / "cadence.png", optimize=True)

    def steps(played):
        arrays = [np.asarray(db.resample(f, g).convert("RGBa"), np.float64) for f in played]
        return [round(float(np.abs(b - a).mean()), 3) for a, b in zip(arrays, arrays[1:])]
    sources = db.sequence_source_frames(drawn_fps, db.SEQUENCE_FPS, seconds)[:20]
    skips = [k for k in range(19) if sources[k + 1] - sources[k] == 2]
    found = {"clip": "walkStopStretch, played frames 0-19 (its walk, 2 s)",
             "measure": "mean absolute difference of consecutive smooth tiles (before the dither), premultiplied RGBA, levels",
             "drawnFramesAdvancedBefore": [b - a for a, b in zip(sources, sources[1:])],
             "drawnFramesAdvancedAfter": 1.2, "stepsAtSkippedFrames": skips,
             "before": steps(nearest[:20]), "blendTried": steps(blended), "after": steps(frames[:20])}
    for key in ("before", "blendTried", "after"):
        values = found[key]
        at = [values[k] for k in skips]
        rest = [v for k, v in enumerate(values) if k not in skips]
        found[key + "SkipToOthers"] = round(float(np.mean(at)) / float(np.mean(rest)), 3)
    (out / "steps.json").write_text(json.dumps(found, indent=1) + "\n")
    return found


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__.split("\n\n")[-1].strip(), file=sys.stderr)
        return 2
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    flutter_sheet(out)
    found = cadence_sheet(out)
    print(f"flutter-sheets: flutter.png, cadence.png, steps.json -> {out}; the step at a skipped frame against the others: "
          f"before {found['beforeSkipToOthers']}, blend {found['blendTriedSkipToOthers']}, after {found['afterSkipToOthers']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
