#!/usr/bin/env python3
"""The app's walk on Home's picture as a GIF at 30 fps, for review off the Mac (28 October 2026).

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export /tmp/walk-poses.json 65     # the app's own poses, from Swift
    python3 -I tools/watercolor-art/render_figure_walk.py --poses /tmp/walk-poses.json \
        [--out docs/specs/ui-mocks/walk/app-walk-C.gif] [--frames 65] [--scale 1.5]

The poses come from the app's pose source (`RigPoseSource` over `FigureRig`, run by tools/figure-rig/app-probe on Linux or a
Mac): Home's normal state (young body, Steady, a gentle 5° slope, walk set C, strip tolerance 3 px) at 30 fps, already walking
when the first frame is asked for. Each frame is drawn as the app draws it: render_figure_still.py's Home picture (backdrop at
@3x, then Home's frame on the pad), with the figure drawn strip by strip as `WatercolorFigure` does (figure_parts.draw_pose:
each strip's slice of its part image, its clip grown by 0.5 pt, antialiased, composited back to front) with its ground point
on the line at u. The figure walks in place, as on Home. 65 frames are two cycles of set C (1.08 s each, 32.4 frames), so the
loop's seam is within half a frame of a whole cycle; the secondary motion's own beat does not repeat exactly.

One shared palette, no dithering: the still backdrop is identical in every frame, so each frame stores only what the figure
changes. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5   # FigureDrawing.seamOverlap


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, required=True, help="tools/figure-rig/app-probe/run.sh export's JSON")
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "specs" / "ui-mocks" / "walk" / "app-walk-C.gif")
    parser.add_argument("--frames", type=int, default=65)
    parser.add_argument("--scale", type=float, default=1.5, help="output pixels per point")
    parser.add_argument("--u", type=float, default=0.62)
    parser.add_argument("--dark", action="store_true")
    args = parser.parse_args()

    document = json.loads(args.poses.read_text())
    poses = document["frames"][: args.frames]
    backdrop, foot, height_pt = still.backdrop(args.dark, args.u, 0.86)
    K = still.K
    scale = height_pt * K / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * K, foot[1] * K)
    size = (round(still.FRAME_PT[0] * args.scale), round(still.FRAME_PT[1] * args.scale))

    frames = []
    for pose in poses:
        pic = backdrop.copy()
        figure_parts.draw_pose(pic, pose, origin, scale, REACH_PT * K)
        frames.append(still.finish(pic, args.dark).resize(size, Image.LANCZOS))

    palette = frames[0].quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    # 30 fps in a GIF's centiseconds: 30, 30, 40 ms.
    durations = [40 if i % 3 == 2 else 30 for i in range(len(indexed))]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    indexed[0].save(args.out, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)
    shown = args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out
    print(f"{shown}: {len(indexed)} frames, {size[0]} x {size[1]}, {args.out.stat().st_size:,} bytes ({document.get('state', '')})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
