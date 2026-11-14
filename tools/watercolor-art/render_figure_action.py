#!/usr/bin/env python3
"""Actions on Home's picture as GIFs at 30 fps, from the app's Swift code, for review off the Mac (30 October 2026).

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export-focus-end /tmp/focus-end.json      # RigPoseSource at a focus session's end
    python3 -I tools/watercolor-art/render_figure_action.py --focus-end /tmp/focus-end.json \
        [--out docs/specs/ui-mocks/actions/app-focus-end-stretch.gif] [--scale 1.5]
    tools/figure-rig/app-probe/run.sh export-clips /tmp/clips.json             # the Swift FigureActionPlayer, the lab's scenes
    python3 -I tools/watercolor-art/render_figure_action.py --clips /tmp/clips.json --clip stretch \
        [--out docs/specs/ui-mocks/actions/swift-stretch.gif] [--scale 1.0]

Each frame is drawn as render_figure_walk.py draws the walk: render_figure_still.py's Home picture (a gentle 5° slope, a clear
sky, u = 0.62, @3x, then Home's frame on the pad), the figure strip by strip as `WatercolorFigure` draws it
(figure_parts.draw_pose) with its ground point on the line at u, then reduced to `--scale` pixels per point.

- `--focus-end`: the app's own frames (`RigPoseSource`, the app's pose source) around a focus session's end on Home: half a
  second of the reading posture's drawn pose with its book (drawn here as `FigureDrawing` draws it, after the torso), then the
  stretch, the player's step into the walk, the walk blending in, and the walk. The figure stays at its place on the hill, as on
  Home.
- `--clips`: one of the parts lab's three action scenes (`lab/scene.js`, as docs/specs/ui-mocks/actions/action-*.gif run them),
  played by the Swift `FigureActionPlayer`: walking, a stop on a foot plant, the clip and its chain, a pause, walking on. The
  figure stays at its place on the hill and the world moves past it (figure space follows its root): the lab's placeholder stone
  for the sitting clips is drawn where the seat is, sliding with the ground. Attachments (closed eyes, open hands) have no art
  yet, as in the app.

One palette for the run (the first frame and the figure's area across the run), no dithering: the still backdrop is the same in every frame, so each frame stores
only what moves. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5                             # FigureDrawing.seamOverlap
UNIT = 240.0                               # RigSkeleton.unit: PSD px per lab unit (the clips' seats)
# FigureDrawing.Book and WatercolorArt.book*: ochre boards, paper pages, a pencil outline; in the far hand's part space. The book
# a reader holds, in side view (14 November 2026; before, a shallow V seen edge-on, 88 x 60 PSD px: on the phone a 6 px white tick):
# the back of the near cover as a quadrilateral about the face's size (`size`, PSD px), its lower edge by the grip, tilted `tilt`
# degrees about the grip (its top towards the eyes), the page block a light sliver along its upper and far edges (`pages`, PSD px).
BOOK = dict(boards=(0xB9, 0x8A, 0x4E), pages=(0xF2, 0xEB, 0xDA), outline=(0x3A, 0x2C, 0x26), grip=(50 / 101, 55 / 109), size=(150, 110),
            reach=(0.55, 0.05), tilt=-30.0, page_px=11, outline_px=2.4, outline_min_pt=0.45, outline_alpha=0.8)


def book_quad(grip, scale: float = 1.0, inset: float = 0.0, turn: float = 0.0):
    """The cover's corners in the far hand's part space (lower left, lower right, upper right, upper left), shrunk by `inset` PSD
    px on every side (the page block's edge); the rectangle's lower edge is `reach[1]` of its height below the grip, its right
    edge `1 - reach[0]` of its width right of it, then turned by `tilt` about the grip."""
    gx, gy = grip
    w, h = BOOK["size"][0] * scale, BOOK["size"][1] * scale
    rx, ry = BOOK["reach"]
    left, right = gx - w * rx, gx + w * (1 - rx)
    bottom, top = gy + h * ry, gy + h * ry - h
    corners = [(left + inset, bottom - inset), (right - inset, bottom - inset), (right - inset, top + inset), (left + inset, top + inset)]
    c, s_ = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    return [(gx + (x - gx) * c - (y - gy) * s_, gy + (x - gx) * s_ + (y - gy) * c) for x, y in corners]


def book_turn(strip, grip, scale: float = 1.0) -> float:
    """Degrees to turn the cover about the grip in the hand's part space so that its lower edge lies at `BOOK["tilt"]` in figure
    space (the strip's map is a turn and a scale, so a turn in part space is the same turn on the page)."""
    corners = [apply(strip, x, y) for x, y in book_quad(grip, scale)[:2]]
    angle = math.degrees(math.atan2(corners[1][1] - corners[0][1], corners[1][0] - corners[0][0]))
    return BOOK["tilt"] - angle


def book_pages(grip, scale: float = 1.0, turn: float = 0.0):
    """The page block: a light sliver between the cover and an inner quadrilateral, along the upper and the far (right) edges."""
    outer = book_quad(grip, scale, 0.0, turn)
    inner = book_quad(grip, scale, BOOK["page_px"], turn)
    # the sliver: the cover's upper-left -> upper-right -> lower-right corners, then back along the inner ones
    return [outer[3], outer[2], outer[1], inner[1], inner[2], inner[3]]


def apply(strip, x: float, y: float):
    """A part-space point through a strip's map into figure space."""
    a, b, c, d, tx, ty = strip[4:10]
    return a * x + c * y + tx, b * x + d * y + ty


def draw_book(sheet: Image.Image, pose, origin, scale: float, body_scale: float = 1.0) -> None:
    """The book in the far hand, as `FigureDrawing.drawBook`: the back of the near cover as a quadrilateral, the page block a light
    sliver along its upper and far edges, ochre boards, a pencil outline, following the far hand's strip that holds the grip point."""
    hand = next((p for p in pose if p["part"] == "hand_far"), None)
    if not hand or not hand["strips"]:
        return
    box_w = max(s[0] + s[2] for s in hand["strips"])
    box_h = max(s[1] + s[3] for s in hand["strips"])
    grip = (box_w * BOOK["grip"][0], box_h * BOOK["grip"][1])
    gx, gy = grip
    holding = [s for s in hand["strips"] if s[0] <= gx <= s[0] + s[2] and s[1] <= gy <= s[1] + s[3]]
    strip = (holding or hand["strips"])[0]

    def through(points):
        out = []
        for px, py in points:
            fx, fy = apply(strip, px, py)
            out.append((origin[0] + scale * fx, origin[1] + scale * fy))
        return out

    linear = math.sqrt(abs(strip[4] * strip[7] - strip[5] * strip[6]))
    width = max(BOOK["outline_px"] * scale * linear, BOOK["outline_min_pt"] * still.K)
    layer = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    turn = book_turn(strip, grip, body_scale)
    outer = through(book_quad(grip, body_scale, 0.0, turn))
    draw.polygon(outer, fill=BOOK["boards"] + (255,))
    draw.polygon(through(book_pages(grip, body_scale, turn)), fill=BOOK["pages"] + (255,))
    draw.line(outer + [outer[0]], fill=BOOK["outline"] + (round(255 * BOOK["outline_alpha"]),), width=max(1, round(width)), joint="curve")
    sheet.alpha_composite(layer)


def bezier(p0, p1, p2, p3, n: int = 16):
    return [((1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t * t * p2[0] + t ** 3 * p3[0],
             (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t * t * p2[1] + t ** 3 * p3[1])
            for t in (i / n for i in range(1, n + 1))]


def draw_stone(sheet: Image.Image, seat, root_x: float, origin, scale: float) -> None:
    """The lab's placeholder stone (`drawStone` in lab/scene.js): a pencil outline and a grey wash, its top at the seat's height.
    `seat`: x of its front top corner, height and depth (PSD px, the player's world); `root_x`: the figure's root there."""
    s = scale * UNIT
    tangent = math.tan(math.radians(still.SLOPE_DEG))
    X = lambda x: origin[0] + (x - root_x / UNIT) * s
    gy = lambda x: origin[1] - (x - root_x / UNIT) * s * tangent
    sx, height, depth = (v / UNIT for v in seat)
    x0, x1, top = sx - depth, sx, gy(sx) - height * s
    start = (X(x0) - 0.06 * s, gy(x0) + 0.02 * s)
    outline = [start]
    outline += bezier(start, (X(x0) - 0.1 * s, top + 0.35 * s), (X(x0) + 0.1 * s, top + 0.02 * s), (X(x0) + 0.35 * s, top + 0.01 * s))
    outline += bezier(outline[-1], (X(x0 + depth * 0.5), top - 0.04 * s), (X(x1) - 0.3 * s, top - 0.02 * s),
                      (X(x1) - 0.08 * s, top + 0.06 * s))
    outline += bezier(outline[-1], (X(x1) + 0.12 * s, top + 0.2 * s), (X(x1) + 0.14 * s, gy(x1) - 0.25 * s),
                      (X(x1) + 0.08 * s, gy(x1) + 0.02 * s))
    shape = Image.new("L", sheet.size, 0)
    ImageDraw.Draw(shape).polygon(outline, fill=255)
    # The wash: from (150, 140, 128) at the top to (112, 104, 96) at the ground, 92–95 % opaque.
    y0, y1 = top, gy(x1)
    wash = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(wash)
    for y in range(max(0, math.floor(y0 - 0.1 * s)), min(sheet.size[1], math.ceil(y1 + 0.1 * s))):
        t = min(max((y - y0) / max(y1 - y0, 1), 0), 1)
        c = tuple(round(a + (b - a) * t) for a, b in zip((150, 140, 128), (112, 104, 96)))
        draw.line([(0, y), (sheet.size[0], y)], fill=c + (round(255 * (0.92 + 0.03 * t)),))
    stone = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    stone.paste(wash, (0, 0), shape)
    ImageDraw.Draw(stone).line(outline + [outline[0]], fill=(58, 44, 38, round(255 * 0.75)), width=max(1, round(1.4 * still.K)),
                               joint="curve")
    sheet.alpha_composite(stone)


def draw_figure(sheet: Image.Image, pose, origin, scale: float, book: bool, body_height: float = 1.0) -> None:
    """The pose as `WatercolorFigure` draws it; with `book`, the book after the torso (drawn in proportion to the body: `body_height`
    is the body's height over the reference's, `FigureBodyFit`'s)."""
    reach = REACH_PT * still.K
    if not book:
        figure_parts.draw_pose(sheet, pose, origin, scale, reach)
        return
    torso = next((i for i, p in enumerate(pose) if p["part"] == "torso"), len(pose) - 1)
    # after the torso, or after the cane when the pose carries one (FigureDrawing.draw's `bookIndex`)
    cane = max((i for i, p in enumerate(pose) if p.get("image") == "cane"), default=-1)
    after = max(torso, cane)
    figure_parts.draw_pose(sheet, pose[: after + 1], origin, scale, reach)
    draw_book(sheet, pose, origin, scale, body_height)
    figure_parts.draw_pose(sheet, pose[after + 1:], origin, scale, reach)


def save_gif(frames, out: Path, figure_box) -> None:
    """One palette for the run, from the first frame and the figure's area in nine frames across it (the sky and the hill would
    take most of the colours, and the trousers' browns would go to the scarf's reds)."""
    picks = [frames[round(i * (len(frames) - 1) / 8)] for i in range(9)]
    crops = [frame.crop(figure_box) for frame in picks]
    width, height = crops[0].size
    montage = Image.new("RGB", (max(frames[0].width, width * 3), frames[0].height + height * 3))
    montage.paste(frames[0], (0, 0))
    for i, crop in enumerate(crops):
        montage.paste(crop, ((i % 3) * width, frames[0].height + (i // 3) * height))
    palette = montage.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    durations = [40 if i % 3 == 2 else 30 for i in range(len(indexed))]   # 30 fps in centiseconds
    out.parent.mkdir(parents=True, exist_ok=True)
    indexed[0].save(out, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--focus-end", type=Path, help="tools/figure-rig/app-probe/run.sh export-focus-end's JSON")
    source.add_argument("--clips", type=Path, help="tools/figure-rig/app-probe/run.sh export-clips's JSON")
    parser.add_argument("--clip", choices=["sit_down", "scratch_head", "stretch"], help="with --clips: the scene to draw")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--scale", type=float, help="output pixels per point (default 1.5 for --focus-end, 1.0 for --clips)")
    parser.add_argument("--u", type=float, default=0.62)
    args = parser.parse_args()
    if args.clips and not args.clip:
        parser.error("--clips needs --clip")

    document = json.loads((args.focus_end or args.clips).read_text())
    frames_in = document["frames"] if args.focus_end else document["scenes"][args.clip]
    scale_out = args.scale or (1.5 if args.focus_end else 1.0)
    out = args.out or (ROOT / "docs" / "specs" / "ui-mocks" / "actions" /
                       ("app-focus-end-stretch.gif" if args.focus_end else f"swift-{args.clip}.gif"))
    backdrop, foot, height_pt = still.backdrop(False, args.u, 0.86)
    K = still.K
    scale = height_pt * K / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * K, foot[1] * K)
    size = (round(still.FRAME_PT[0] * scale_out), round(still.FRAME_PT[1] * scale_out))
    seat = next((f["seat"] for f in frames_in if f.get("seat")), None)

    frames = []
    for frame in frames_in:
        pic = backdrop.copy()
        if seat and args.clips:
            draw_stone(pic, seat, frame["rootX"], origin, scale)
        draw_figure(pic, frame["pose"], origin, scale, bool(frame.get("book")))
        frames.append(still.finish(pic, False).resize(size, Image.LANCZOS))
    fx, fy, h = foot[0] * scale_out, foot[1] * scale_out, height_pt * scale_out
    box = (max(0, round(fx - 0.8 * h)), max(0, round(fy - 1.35 * h)), min(size[0], round(fx + 0.8 * h)), min(size[1], round(fy + 0.3 * h)))
    save_gif(frames, out, box)
    shown = out.relative_to(ROOT) if out.is_relative_to(ROOT) else out
    print(f"{shown}: {len(frames)} frames ({len(frames) / 30:.2f} s), {size[0]} x {size[1]}, {out.stat().st_size:,} bytes "
          f"({document.get('state', '')})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
