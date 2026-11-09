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

Since 9 November 2026 (the run cycle): `--slope DEG` draws Home's path at that angle (the app's layout takes the slope tier's
screen angle; the export's own `slopeDegrees` by default), a export's `captions` (one a frame, `run.sh export-run`) are drawn in a
bar under the picture (Chinese, for Roger), `--mp4 PATH` also writes the frames as an H.264 MP4 at the export's rate (ffmpeg),
and `--zoom` draws a close-up (the figure's surroundings only, as render_figure_alive.py's).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import shutil
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5   # FigureDrawing.seamOverlap
FONT = Path("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
INK = (0x3A, 0x2C, 0x26)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, required=True, help="tools/figure-rig/app-probe/run.sh export's JSON")
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "specs" / "ui-mocks" / "walk" / "app-walk-C.gif")
    parser.add_argument("--frames", type=int, default=65)
    parser.add_argument("--scale", type=float, default=1.5, help="output pixels per point")
    parser.add_argument("--u", type=float, default=0.62)
    parser.add_argument("--dark", action="store_true")
    parser.add_argument("--slope", type=float, default=None, help="the path's angle (degrees); default the export's slopeDegrees")
    parser.add_argument("--mp4", type=Path, default=None, help="also write an H.264 MP4 at the export's frame rate (ffmpeg)")
    parser.add_argument("--zoom", action="store_true", help="a close-up: the figure's surroundings only, --scale pixels per point")
    args = parser.parse_args()

    document = json.loads(args.poses.read_text())
    poses = document["frames"][: args.frames]
    captions = document.get("captions", [])[: args.frames]
    slope = args.slope if args.slope is not None else document.get("slopeDegrees", still.SLOPE_DEG)
    still.SLOPE_DEG = slope
    backdrop, foot, height_pt = still.backdrop(args.dark, args.u, 0.86)
    K = still.K
    scale = height_pt * K / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * K, foot[1] * K)
    size = (round(still.FRAME_PT[0] * args.scale), round(still.FRAME_PT[1] * args.scale))
    # The close-up: a box around the figure (points, from its ground point: 0.6 of its height either side, 1.2 above, 0.15 below).
    crop = None
    if args.zoom:
        crop = (foot[0] - 0.6 * height_pt, foot[1] - 1.2 * height_pt, foot[0] + 0.6 * height_pt, foot[1] + 0.15 * height_pt)
        size = (round((crop[2] - crop[0]) * args.scale), round((crop[3] - crop[1]) * args.scale))

    font_px = max(11, round(size[0] / 26))
    bar_h = round(font_px * 1.9) if captions else 0
    font = ImageFont.truetype(str(FONT), font_px) if FONT.exists() else ImageFont.load_default()
    frames = []
    for k, pose in enumerate(poses):
        pic = backdrop.copy()
        figure_parts.draw_pose(pic, pose, origin, scale, REACH_PT * K)
        finished = still.finish(pic, args.dark)
        if crop is not None:
            # finish() gives Home's frame at K pixels a point.
            finished = finished.crop(tuple(round(v * K) for v in crop))
        frame = finished.resize(size, Image.LANCZOS)
        if captions:
            composed = Image.new("RGB", (size[0], size[1] + bar_h), still.PAD[args.dark])
            composed.paste(frame, (0, 0))
            ImageDraw.Draw(composed).text((10, size[1] + bar_h / 2), captions[k], font=font, fill=INK, anchor="lm")
            frame = composed
        frames.append(frame)

    palette = frames[0].quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    # 30 fps in a GIF's centiseconds: 30, 30, 40 ms.
    fps = float(document.get("fps", 30))
    durations = [40 if i % 3 == 2 else 30 for i in range(len(indexed))] if fps == 30 else [round(1000 / fps)] * len(indexed)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    indexed[0].save(args.out, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)
    shown = args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out
    print(f"{shown}: {len(indexed)} frames, {size[0]} x {size[1]}, {args.out.stat().st_size:,} bytes ({document.get('state', '')})")
    if args.mp4:
        if not shutil.which("ffmpeg"):
            print("render_figure_walk: --mp4 needs ffmpeg", file=sys.stderr)
            return 1
        with tempfile.TemporaryDirectory() as scratch:
            for k, frame in enumerate(frames):
                frame.save(Path(scratch) / f"f{k:05d}.png")
            args.mp4.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", f"{fps:g}", "-i", str(Path(scratch) / "f%05d.png"),
                            "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20",
                            "-movflags", "+faststart", str(args.mp4)], check=True)
        shown = args.mp4.relative_to(ROOT) if args.mp4.is_relative_to(ROOT) else args.mp4
        print(f"{shown}: {len(frames)} frames at {fps:g} fps, {args.mp4.stat().st_size:,} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
