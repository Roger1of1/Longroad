#!/usr/bin/env python3
"""Two runs of the app's figure side by side as one GIF, cropped round the figure, for before-and-after review off the Mac.

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export-walk-change /tmp/cut.json cut
    tools/figure-rig/app-probe/run.sh export-walk-change /tmp/blend.json
    python3 -I tools/watercolor-art/render_figure_pair.py --left /tmp/cut.json --right /tmp/blend.json \\
        --labels "before: cut" "after: blended" --out docs/specs/ui-mocks/actions/smooth/render/walk-body-change.gif

Each frame of each run is drawn as the app draws it on Home (render_figure_walk.py's way: Home's picture at @3x, the figure
strip by strip as `WatercolorFigure` does, figure_parts.draw_pose, its ground point on the line at u), then cropped round the
ground point to `--box` (in figure heights: left, top, right, bottom from the ground point; y down), magnified by `--zoom` with
nearest-neighbour sampling (each @3x device pixel a block, so a jump of one device pixel shows as one), and the two crops are set
side by side with their labels. `--fps` is the playback rate (the runs' own rate in the JSON, or lower for slow motion).
Only her painted parts and the app's own backdrop are drawn; nothing is generated. One shared palette, no dithering.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5   # FigureDrawing.seamOverlap
LABEL_H = 18


def frames(path: Path, box, zoom: float, limit: int | None):
    document = json.loads(path.read_text())
    poses = document["frames"][:limit] if limit else document["frames"]
    backdrop, foot, height_pt = still.backdrop(False, 0.62, 0.86)
    K = still.K
    scale = height_pt * K / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * K, foot[1] * K)
    h = height_pt * K
    crop = tuple(round(v) for v in (origin[0] + box[0] * h, origin[1] + box[1] * h, origin[0] + box[2] * h, origin[1] + box[3] * h))
    out = []
    for pose in poses:
        pic = backdrop.copy()
        if isinstance(pose, dict):
            pose = pose["pose"]
        figure_parts.draw_pose(pic, pose, origin, scale, REACH_PT * K)
        image = still.finish(pic, False).crop(crop)
        if zoom != 1:
            image = image.resize((round(image.width * zoom), round(image.height * zoom)), Image.NEAREST if zoom > 1 else Image.LANCZOS)
        out.append(image)
    return out, document


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--left", type=Path, required=True)
    parser.add_argument("--right", type=Path, required=True)
    parser.add_argument("--labels", nargs=2, default=["before", "after"])
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--box", type=float, nargs=4, default=[-0.55, -1.12, 0.55, 0.08],
                        help="crop, in figure heights from the ground point: left top right bottom")
    parser.add_argument("--zoom", type=float, default=1.0)
    parser.add_argument("--fps", type=float, default=30)
    parser.add_argument("--frames", type=int, default=None)
    args = parser.parse_args()

    left, a = frames(args.left, args.box, args.zoom, args.frames)
    right, b = frames(args.right, args.box, args.zoom, args.frames)
    count = min(len(left), len(right))
    w, h = left[0].size
    sheets = []
    for i in range(count):
        sheet = Image.new("RGB", (2 * w + 4, h + LABEL_H), (255, 255, 255))
        sheet.paste(left[i], (0, LABEL_H))
        sheet.paste(right[i], (w + 4, LABEL_H))
        draw = ImageDraw.Draw(sheet)
        draw.text((4, 3), args.labels[0], fill=(40, 40, 40))
        draw.text((w + 8, 3), args.labels[1], fill=(40, 40, 40))
        sheets.append(sheet)
    palette = sheets[0].quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [sheet.quantize(palette=palette, dither=Image.Dither.NONE) for sheet in sheets]
    # Centiseconds: spread the rounding so the average rate is --fps.
    durations = []
    shown = 0.0
    for i in range(count):
        end = round((i + 1) * 100 / args.fps)
        durations.append(max(2, end - round(shown)) * 10)
        shown = end
    args.out.parent.mkdir(parents=True, exist_ok=True)
    indexed[0].save(args.out, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)
    shown_path = args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out
    print(f"{shown_path}: {count} frames, {sheets[0].width} x {sheets[0].height}, {args.out.stat().st_size:,} bytes")
    print(f"  left: {a.get('state', '')}")
    print(f"  right: {b.get('state', '')}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
