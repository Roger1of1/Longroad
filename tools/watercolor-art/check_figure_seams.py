#!/usr/bin/env python3
"""The walk's joined parts drawn as the app draws them: no hole through the paint, the outline laid down twice almost
nowhere (29 October 2026), and no paint torn off a shoe (4 November 2026).

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export /tmp/walk-poses.json 66      # the app's own poses, from Swift
    python3 -I tools/watercolor-art/check_figure_seams.py --poses /tmp/walk-poses.json [--specks-only]

`tools/figure-rig/app-probe/run.sh check` runs both, and again on `export-focus-end` (the stretch at a focus session's end,
whose hair bends in strips too), on `export-alive` and on `export-walk` (walk set C at the four slope tiers and two bodies, at
30 fps and 240 Hz, `--specks-only`). Every part in several strips, in every frame and still of the export (the app's normal
walk, already settled), is drawn alone at @3x on Home (a 402-pt iPhone), twice: as `WatercolorFigure` draws it
(figure_parts.draw_pose: each strip replacing what lies under its aliased clip, in one layer, or in two where the part folds),
and each strip on its own, composited normally (the reference). It fails on

- a hole: a pixel inside the reference's paint (opaque within 2 px all round) under 50 % alpha in the app's drawing. With one
  `.copy` layer per part (before 29 October 2026) the shoe's toe erased its heel across the fold at walk C's push-off: up to
  26 px on about 4 of 33 frames per shoe;
- doubled outlines: more than 2 pixels a pose on average over 10 % more opaque than the part's most opaque strip there. Drawn
  with normal blending throughout, about 420 a pose are; with the fold's two layers, under 1;
- specks: a shoe pixel at least 50 % opaque that is not joined (8-connected, at that opacity) to the rest of the shoe, the paint
  the strips carried off the instep across its fold at push-off: 7–15 such pixels a walk at each push-off until 4 November 2026
  (docs/research/2026-11-04-shoe-specks.md; the widget bake's count, tools/widget-bake/widget_bake.py `shoe_body`). With
  `--all-parts` (9 November 2026), the same on every part in several strips: the limbs folded past the walk's knee (the run's
  bent knee and elbows, the ground seat's knees, hips and elbows: the frayed dark spike at the knee, the specks on the sleeve).
  Any fails.

The run and the ground seat (9 November 2026, docs/research/2026-11-09-run-cycle.md): a limb folded past the walk's knee is cut
finer and drawn without the seam's reach (`PartPose.creases`), which leaves no hole in the run; the seat's deepest knee fold
still leaves a few, and its doubled outlines at the folds are more than the walk's. `--hole-px`, `--speck-px` (the most a part
may have in one pose) and `--doubled-per-pose` hold those cases to their measured level (app-probe/run.sh check); the defaults
are the walk's (none, none, 2).

The poses are checked in parallel (`--jobs`; by default one a processor), and the report is the same with any number of jobs.
Each part's strips are cut once for both drawings, the holes and doubled outlines are counted in the part's neighbourhood only,
and loose paint from each row's runs (5 December 2026: the 289 poses of a 240 Hz window took 102 s, now 27 s on one processor
and 7 s on four; the 77 checks of `app-probe/run.sh check` print the same reports as before, byte for byte).

Deterministic; Pillow only.
"""
from __future__ import annotations

import argparse
import json
import math
import multiprocessing
import os
import re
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
SPECK = 128                                   # a shoe's paint, as the widget bake's contact check reads it


def measure(part, scale: float, size, origin):
    """(holes, doubled pixels) of one part with several strips."""
    app = Image.new("RGBA", size, (0, 0, 0, 0))
    strips: list = []
    figure_parts.draw_pose(app, [part], origin, scale, REACH_PT * K, strips_out=strips)
    # The reference and the most opaque strip at each pixel, from the same aliased clips: the strips the app's drawing cut
    # (with the part's seam reach, `figure_parts.seam_reach`), each once.
    reference = Image.new("RGBA", size, (0, 0, 0, 0))
    strongest = Image.new("L", size, 0)
    for image, clip, left, top in strips:
        box = (left, top, left + image.width, top + image.height)
        alpha = ImageChops.multiply(image.getchannel("A"), clip)
        strongest.paste(ImageChops.lighter(strongest.crop(box), alpha), box)
        image.putalpha(alpha)
        reference.alpha_composite(image, (left, top))
    drawn = app.getchannel("A")
    covered = reference.getchannel("A")
    # Only the part's neighbourhood counts: a hole lies inside the reference's paint, a doubled pixel inside the app's. A margin
    # of empty pixels (or the sheet's own edge) round it lets the interior's filter read there what it reads on the whole sheet.
    boxes = [box for box in (drawn.getbbox(), covered.getbbox()) if box]
    if not boxes:
        return 0, 0
    margin = INTERIOR_RING // 2 + 1
    box = (max(0, min(b[0] for b in boxes) - margin), max(0, min(b[1] for b in boxes) - margin),
           min(size[0], max(b[2] for b in boxes) + margin), min(size[1], max(b[3] for b in boxes) + margin))
    drawn, covered, strongest = drawn.crop(box), covered.crop(box), strongest.crop(box)
    interior = covered.point(lambda v: 255 if v >= OPAQUE else 0).filter(ImageFilter.MinFilter(INTERIOR_RING))
    holes = ImageChops.multiply(interior, drawn.point(lambda v: 255 if v < HOLE else 0)).histogram()[255]
    doubled = ImageChops.subtract(drawn, strongest).point(lambda v: 255 if v > DOUBLED else 0).histogram()[255]
    return holes, doubled


def specks(part, scale: float, origin) -> int:
    """The pixels of a part in several strips (a shoe, a limb), drawn alone as the app draws it with figure space's origin at
    `origin`, that are at least SPECK opaque and not joined to its largest 8-connected patch at that opacity."""
    reach = REACH_PT * K
    ox, oy = origin
    # Only the shoe's neighbourhood, on the same pixel grid: its strips' slices (grown by the reach, however squeezed) and a
    # margin.
    xs, ys = [], []
    for sx, sy, sw, sh, a, b, c, d, tx, ty in part["strips"]:
        det = abs(a * d - b * c)
        if det < 1e-12:
            continue
        grow = reach / (scale * math.sqrt(det))
        for x, y in ((sx - grow, sy - grow), (sx + sw + grow, sy - grow), (sx - grow, sy + sh + grow), (sx + sw + grow, sy + sh + grow)):
            xs.append(ox + scale * (a * x + c * y + tx))
            ys.append(oy + scale * (b * x + d * y + ty))
    if not xs:
        return 0
    left, top = math.floor(min(xs)) - 4, math.floor(min(ys)) - 4
    sheet = Image.new("RGBA", (math.ceil(max(xs)) + 4 - left, math.ceil(max(ys)) + 4 - top), (0, 0, 0, 0))
    figure_parts.draw_pose(sheet, [part], (ox - left, oy - top), scale, reach)
    return loose_pixels(sheet.getchannel("A"))


RUN = re.compile(rb"\x01+")


def loose_pixels(alpha: Image.Image) -> int:
    """The pixels of `alpha` at least SPECK opaque that are not in its largest 8-connected patch at that opacity. Each row's
    runs of such pixels are joined to the runs of the row above that they touch, at a side or a corner."""
    width, height = alpha.size
    mask = alpha.point(lambda v: 1 if v >= SPECK else 0).tobytes()
    parent: list[int] = []
    size: list[int] = []

    def root(run: int) -> int:
        while parent[run] != run:
            parent[run] = parent[parent[run]]
            run = parent[run]
        return run

    above: list[tuple[int, int, int]] = []
    for y in range(height):
        row = []
        offset = y * width
        for match in RUN.finditer(mask, offset, offset + width):
            start, end = match.start() - offset, match.end() - offset
            run = len(parent)
            parent.append(run)
            size.append(end - start)
            row.append((start, end, run))
        # The runs above, in order: one touches [start, end) when it ends at start or later and starts at end or sooner.
        first = 0
        for start, end, run in row:
            while first < len(above) and above[first][1] < start:
                first += 1
            k = first
            while k < len(above) and above[k][0] <= end:
                a, b = root(run), root(above[k][2])
                if a != b:
                    if size[a] < size[b]:
                        a, b = b, a
                    parent[b] = a
                    size[a] += size[b]
                k += 1
        above = row
    patches = [size[run] for run in range(len(parent)) if parent[run] == run]
    return sum(patches) - max(patches, default=0)


def processors() -> int:
    """The processors this process may run on."""
    return len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count() or 1


# What every pose is checked with (`check_pose`), set in each worker by `setup`.
_CHECK: dict = {}


def setup(body, scale: float, size, origin, all_parts: bool, specks_only: bool) -> None:
    figure_parts.use_body(body)
    _CHECK.update(scale=scale, size=size, origin=origin, all_parts=all_parts, specks_only=specks_only)


def check_pose(pose):
    """One pose's findings, its parts in order: [(part, hole px)], [(part, speck px)], doubled outline px."""
    scale, size, origin = _CHECK["scale"], _CHECK["size"], _CHECK["origin"]
    holes, torn, doubled = [], [], 0
    for part in pose:
        if len(part["strips"]) < 2:
            continue
        if (_CHECK["all_parts"] or part["part"] in figure_parts.SHOES) and part.get("attachment") != "none":
            loose = specks(part, scale, origin)
            if loose:
                torn.append((part["part"], loose))
        if _CHECK["specks_only"]:
            continue
        found, twice = measure(part, scale, size, origin)
        doubled += twice
        if found:
            holes.append((part["part"], found))
    return holes, torn, doubled


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, required=True,
                        help="tools/figure-rig/app-probe/run.sh export's (or export-focus-end's, export-alive's, export-walk's) JSON")
    parser.add_argument("--specks-only", action="store_true", help="only the specks (fast, for long exports)")
    parser.add_argument("--all-parts", action="store_true", help="specks on every part in several strips, not only the shoes")
    parser.add_argument("--hole-px", type=int, default=0, help="the most hole pixels a part may have in one pose (default none)")
    parser.add_argument("--speck-px", type=int, default=0, help="the most speck pixels a part may have in one pose (default none)")
    parser.add_argument("--doubled-per-pose", type=float, default=DOUBLED_PER_POSE,
                        help=f"doubled outline pixels allowed a pose on average (default {DOUBLED_PER_POSE})")
    parser.add_argument("--jobs", type=int, default=0, help="poses checked at once (default one a processor)")
    args = parser.parse_args()

    document = json.loads(args.poses.read_text())
    # Another body (export-home --body ID): its parts are drawn from its own images, as the app draws it.
    body = document.get("body") if isinstance(document, dict) else None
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
    torn: dict[str, list] = {}
    doubled = 0
    settings = (body, scale, size, origin, args.all_parts, args.specks_only)
    jobs = min(args.jobs or processors(), len(poses))
    if jobs > 1:
        with multiprocessing.Pool(jobs, initializer=setup, initargs=settings) as pool:
            found = pool.map(check_pose, [pose for _, pose in poses], chunksize=1)
    else:
        setup(*settings)
        found = [check_pose(pose) for _, pose in poses]
    # In the poses' order, as one process would find them.
    for (name, _), (pose_holes, pose_torn, pose_doubled) in zip(poses, found):
        for part, n in pose_torn:
            torn.setdefault(part, []).append((name, n))
        for part, n in pose_holes:
            holes.setdefault(part, []).append((name, n))
        doubled += pose_doubled

    allowed = round(args.doubled_per_pose * len(poses))
    state = document.get("state", "no state recorded")
    if args.specks_only:
        print(f"check_figure_seams: {len(poses)} poses ({state}); specks only")
    else:
        print(f"check_figure_seams: {len(poses)} poses ({state}); {doubled} doubled outline px (allowed {allowed})")
    for part, found in sorted(holes.items()):
        worst = max(found, key=lambda item: item[1])
        print(f"  holes in {part}: {len(found)} poses, the worst {worst[1]} px ({worst[0]})")
    for part, found in sorted(torn.items()):
        worst = max(found, key=lambda item: item[1])
        print(f"  specks off {part}: {len(found)} poses, {sum(n for _, n in found)} px, the worst {worst[1]} px ({worst[0]})")
    too_many_holes = any(n > args.hole_px for found in holes.values() for _, n in found)
    too_many_specks = any(n > args.speck_px for found in torn.values() for _, n in found)
    if args.hole_px or args.speck_px:
        print(f"  allowed: {args.hole_px} hole px and {args.speck_px} speck px a part in a pose")
    if too_many_holes or too_many_specks or doubled > allowed:
        print("check_figure_seams: FAILED")
        return 1
    if args.hole_px or args.speck_px:
        print("check_figure_seams: holes and specks within the allowed" if not args.specks_only else "check_figure_seams: specks within the allowed")
    else:
        print("check_figure_seams: no holes, no specks" if not args.specks_only else "check_figure_seams: no specks")
    return 0


if __name__ == "__main__":
    sys.exit(main())
