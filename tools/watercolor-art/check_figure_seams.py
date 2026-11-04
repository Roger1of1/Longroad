#!/usr/bin/env python3
"""The walk's joined parts drawn as the app draws them: no hole through the paint, and the outline laid down twice almost
nowhere (29 October 2026).

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export /tmp/walk-poses.json 66      # the app's own poses, from Swift
    python3 -I tools/watercolor-art/check_figure_seams.py --poses /tmp/walk-poses.json

`tools/figure-rig/app-probe/run.sh check` runs both, and again on `export-focus-end` (the stretch at a focus session's end,
whose hair bends in strips too). Every part in several strips, in every frame and still of the export (the app's normal walk,
already settled), is drawn alone at @3x on Home (a 402-pt iPhone), twice: as `WatercolorFigure` draws it
(figure_parts.draw_pose: each strip replacing what lies under its aliased clip, in one layer, or in two where the part folds),
and each strip on its own, composited normally (the reference). It fails on

- a hole: a pixel inside the reference's paint (opaque within 2 px all round) under 50 % alpha in the app's drawing. With one
  `.copy` layer per part (before 29 October 2026) the shoe's toe erased its heel across the fold at walk C's push-off: up to
  26 px on about 4 of 33 frames per shoe;
- doubled outlines: more than 2 pixels a pose on average over 10 % more opaque than the part's most opaque strip there. Drawn
  with normal blending throughout, about 420 a pose are; with the fold's two layers, under 1.

Deterministic; Pillow only.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402

REACH_PT = 0.5                                # FigureDrawing.seamOverlap
K = 3                                         # device pixels per point
POINTS_PER_UNIT = 0.26 * 354 * 1.2 / 1168     # Home on a 402-pt iPhone (tools/figure-rig/app-probe/main.swift, homeScales)
OPAQUE = 250                                  # the reference's paint
INTERIOR_RING = 5                             # opaque within 2 px all round
HOLE = 128                                    # under 50 % alpha
DOUBLED = 26                                  # 10 % alpha over the most opaque strip
DOUBLED_PER_POSE = 2


def measure(part, scale: float, size, origin):
    """(holes, doubled pixels) of one part with several strips."""
    reach = REACH_PT * K
    app = Image.new("RGBA", size, (0, 0, 0, 0))
    figure_parts.draw_pose(app, [part], origin, scale, reach)
    # The reference and the most opaque strip at each pixel, from the same aliased clips.
    reference = Image.new("RGBA", size, (0, 0, 0, 0))
    strongest = Image.new("L", size, 0)
    for _, _, image, clip, left, top in figure_parts.strip_layers([part], origin, scale, reach, antialiased=False):
        box = (left, top, left + image.width, top + image.height)
        alpha = ImageChops.multiply(image.getchannel("A"), clip)
        strongest.paste(ImageChops.lighter(strongest.crop(box), alpha), box)
        image.putalpha(alpha)
        reference.alpha_composite(image, (left, top))
    drawn = app.getchannel("A")
    interior = reference.getchannel("A").point(lambda v: 255 if v >= OPAQUE else 0).filter(ImageFilter.MinFilter(INTERIOR_RING))
    holes = ImageChops.multiply(interior, drawn.point(lambda v: 255 if v < HOLE else 0)).histogram()[255]
    doubled = ImageChops.subtract(drawn, strongest).point(lambda v: 255 if v > DOUBLED else 0).histogram()[255]
    return holes, doubled


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, required=True,
                        help="tools/figure-rig/app-probe/run.sh export's (or export-focus-end's, export-alive's) JSON")
    args = parser.parse_args()

    document = json.loads(args.poses.read_text())
    # A frame is a pose, or (export-focus-end, export-alive) a record holding one under "pose" (export-alive's frames outside
    # its windows hold none).
    poses = [(f"frame {index}", frame["pose"] if isinstance(frame, dict) else frame)
             for index, frame in enumerate(document["frames"]) if not isinstance(frame, dict) or "pose" in frame]
    poses += [(f"still {phase}", pose) for phase, pose in sorted(document.get("stills", {}).items())]
    height = figure_parts.TABLE["figureHeight"]
    scale = POINTS_PER_UNIT * K
    # The figure's canvas (WatercolorArt.figureCanvas: 0.8 of its height to either side, 1.3 above, 0.25 below) and a margin.
    size = (round(1.6 * height * scale) + 16, round(1.55 * height * scale) + 16)
    origin = (0.8 * height * scale + 8, 1.3 * height * scale + 8)

    holes: dict[str, list] = {}
    doubled = 0
    for name, pose in poses:
        for part in pose:
            if len(part["strips"]) < 2:
                continue
            found, twice = measure(part, scale, size, origin)
            doubled += twice
            if found:
                holes.setdefault(part["part"], []).append((name, found))

    allowed = DOUBLED_PER_POSE * len(poses)
    print(f"check_figure_seams: {len(poses)} poses ({document.get('state', 'no state recorded')}); "
          f"{doubled} doubled outline px (allowed {allowed})")
    for part, found in sorted(holes.items()):
        worst = max(found, key=lambda item: item[1])
        print(f"  holes in {part}: {len(found)} poses, the worst {worst[1]} px ({worst[0]})")
    if holes or doubled > allowed:
        print("check_figure_seams: FAILED")
        return 1
    print("check_figure_seams: no holes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
