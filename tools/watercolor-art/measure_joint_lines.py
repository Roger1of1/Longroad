#!/usr/bin/env python3
"""How dark the lines across the moving figure's joints are (the joint-lines notes, 9 November 2026), per joint.

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export /tmp/walk.json 66                  # the app's own poses (any export's JSON)
    python3 -I tools/watercolor-art/measure_joint_lines.py --poses /tmp/walk.json [/tmp/run.json ...] [--every 3]
        [--res DIR] [--before DIR] [--ppu PX]

Each pose is drawn as `WatercolorFigure` draws it (figure_parts.draw_pose) at Home's size on a 402-pt iPhone at @3x (as
check_figure_seams.py draws it; `--ppu` for another scale), from the app's part images (`--res`: another folder of
figure-part-*.png; `--before`: also from that folder, for example a copy taken before a change, and both printed).

A joint's line is where one part's edge lies over the part it joins (SEAMS, in the rig's draw order): the band within 2 px of the
upper part's edge, over the lower part's paint (opaque within 2 px all round), within the joint's disc (its radius in PSD px,
placed through the upper part's strips), inside the figure (so no silhouette counts). There each pixel's line darkness is its
black top-hat: how far its luminance lies below the picture closed by a 5-px square (a line up to 3 px wide is closed, a step
from one paint to another is not), less a small allowance for the wash's grain. Printed per seam: the mean darkness a pose (the
sum over the band, in luminance x pixels) and the line pixels a pose (more than LINE below the closed picture). `softened`
seams are the ends examples/character-parts-lab/tools/joint_lines.py fades; `kept` are her clothing edges.

Deterministic; Pillow only.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402

REACH_PT = 0.5                                # FigureDrawing.seamOverlap
K = 3                                         # device pixels per point
POINTS_PER_UNIT = 0.26 * 354 * 1.2 / 1168     # Home on a 402-pt iPhone (check_figure_seams.py)
GRAIN = 0.015                                 # luminance below the closed picture that is the wash, not a line
LINE = 0.04                                   # a line pixel: this much below it
# (joint, the upper part, the lower part, the landmark at the joint, the disc's radius in PSD px, softened or kept)
SEAMS = [
    ("knee (near)", "thigh_near", "shin_near", "kneeN", 60, "softened"),
    ("knee (far)", "thigh_far", "shin_far", "kneeF", 60, "softened"),
    ("elbow (near)", "farm_near", "uarm_near", "elbowN", 60, "softened"),
    ("elbow (far)", "uarm_far", "farm_far", "elbowF", 60, "softened"),
    ("shoulder (near)", "uarm_near", "torso", "shoulderN", 70, "softened"),
    ("wrist (near): cuff", "farm_near", "hand_near", "wristN", 45, "kept"),
    ("wrist (far): cuff", "farm_far", "hand_far", "wristF", 45, "kept"),
    ("ankle (near): shoe top", "shoe_near", "shin_near", "ankleN", 45, "kept"),
    ("ankle (far): shoe top", "shoe_far", "shin_far", "ankleF", 45, "kept"),
    ("hip: sweater hem", "torso", "thigh_near", "hip", 90, "kept"),
    ("shoulder (far): sweater", "torso", "uarm_far", "shoulderF", 70, "kept"),
]
LANDMARKS = json.loads((ROOT / figure_parts.TABLE["source"] / "landmarks.json").read_text())


def place(pose, landmark, part):
    """A landmark (PSD px, in the part as drawn) in figure space through the part's nearest strip, or None if it is hidden."""
    entry = next((p for p in pose if p["part"] == part and p.get("attachment") != "none"), None)
    if entry is None or not entry["strips"]:
        return None
    box = figure_parts.TABLE["parts"][part]["box"]
    px, py = LANDMARKS[landmark][0] - box[0], LANDMARKS[landmark][1] - box[1]
    best, dist = None, math.inf
    for sx, sy, sw, sh, a, b, c, d, tx, ty in entry["strips"]:
        cx, cy = min(max(px, sx), sx + sw), min(max(py, sy), sy + sh)
        if (cx - px) ** 2 + (cy - py) ** 2 < dist:
            best, dist = (a, b, c, d, tx, ty), (cx - px) ** 2 + (cy - py) ** 2
    a, b, c, d, tx, ty = best
    return a * px + c * py + tx, b * px + d * py + ty


def alone(pose, part, size, origin, scale):
    """A part's alpha as drawn alone, opaque (>= 128) or not."""
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    figure_parts.draw_pose(sheet, [p for p in pose if p["part"] == part and p.get("attachment") != "none"], origin, scale,
                           REACH_PT * K)
    return sheet.getchannel("A").point(lambda v: 255 if v >= 128 else 0)


def darkness(pose, scale: float):
    """{seam: (darkness, line pixels)} of one pose."""
    height = figure_parts.TABLE["figureHeight"]
    size = (round(1.8 * height * scale) + 40, round(1.7 * height * scale) + 40)
    origin = (0.9 * height * scale + 20, 1.35 * height * scale + 20)
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    figure_parts.draw_pose(sheet, pose, origin, scale, REACH_PT * K)
    inside = sheet.getchannel("A").point(lambda v: 255 if v >= 250 else 0).filter(ImageFilter.MinFilter(5))
    luminance = sheet.convert("RGB").convert("L")
    closed = luminance.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    tophat = ImageChops.subtract(closed, luminance, 1.0, -round(GRAIN * 255))   # floored at 0
    masks = {}
    out = {}
    for name, upper, lower, landmark, radius, _ in SEAMS:
        at = place(pose, landmark, upper)
        if at is None:
            out[name] = (0.0, 0)
            continue
        for part in (upper, lower):
            if part not in masks:
                masks[part] = alone(pose, part, size, origin, scale)
        edge = ImageChops.subtract(masks[upper].filter(ImageFilter.MaxFilter(5)), masks[upper].filter(ImageFilter.MinFilter(5)))
        under = masks[lower].filter(ImageFilter.MinFilter(5))
        disc = Image.new("L", size, 0)
        cx, cy, r = origin[0] + scale * at[0], origin[1] + scale * at[1], radius * scale
        ImageDraw.Draw(disc).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
        zone = ImageChops.multiply(ImageChops.multiply(edge, under), ImageChops.multiply(disc, inside))
        values = ImageChops.multiply(tophat, zone).histogram()
        out[name] = (sum(i * n for i, n in enumerate(values)) / 255.0, sum(values[round((LINE - GRAIN) * 255):]))
    return out


def poses_of(path: Path, every: int):
    document = json.loads(path.read_text())
    frames = [f["pose"] if isinstance(f, dict) else f for f in document["frames"] if not isinstance(f, dict) or "pose" in f]
    return frames[::every]


def measure(poses, res: Path | None, scale: float):
    figure_parts.RESOURCES = res if res is not None else figure_parts.ROOT / "Sources" / "SceneRendering" / "Resources"
    figure_parts._IMAGES.clear()
    sums = {seam[0]: [0.0, 0] for seam in SEAMS}
    for pose in poses:
        for name, (total, lines) in darkness(pose, scale).items():
            sums[name][0] += total
            sums[name][1] += lines
    return {name: (total / len(poses), lines / len(poses)) for name, (total, lines) in sums.items()}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, nargs="+", required=True, help="app-probe exports (export, export-run, export-sit, ...)")
    parser.add_argument("--every", type=int, default=1, help="every n-th pose of each export")
    parser.add_argument("--res", type=Path, default=None, help="the part images to draw (default the app's)")
    parser.add_argument("--before", type=Path, default=None, help="also draw from this folder of part images and compare")
    parser.add_argument("--ppu", type=float, default=POINTS_PER_UNIT * K, help="device px per PSD px (default Home @3x)")
    args = parser.parse_args()

    poses = [pose for path in args.poses for pose in poses_of(path, args.every)]
    after = measure(poses, args.res, args.ppu)
    before = measure(poses, args.before, args.ppu) if args.before is not None else None
    print(f"measure_joint_lines: {len(poses)} poses at {args.ppu:.3f} px per PSD px; a pose's line darkness (luminance x px) and "
          f"line pixels (over {LINE:.2f} below the closed picture) along each seam")
    for name, _, _, _, _, kind in SEAMS:
        a, al = after[name]
        if before is None:
            print(f"  {name:26s} {kind:9s} darkness {a:6.2f}   line px {al:6.1f}")
            continue
        b, bl = before[name]
        change = f"{(a - b) / b:+5.0%}" if b else "  n/a"
        line_change = f"{(al - bl) / bl:+5.0%}" if bl else "  n/a"
        print(f"  {name:26s} {kind:9s} darkness {b:6.2f} -> {a:6.2f} ({change})   line px {bl:6.1f} -> {al:6.1f} ({line_change})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
