#!/usr/bin/env python3
"""The figure drawn from fixed meshes (FigureRig's `FigureMesh`) beside today's strips, for review off the Mac (the GPU mesh plan,
phase P1; docs/research/2026-11-02-mesh-p1.md). A CPU reference for what the Metal renderer of phase P2 would draw.

Usage (a Python with numpy and Pillow; run with -I):
    tools/figure-rig/mesh-probe/run.sh export /tmp/walk-mesh.json walk
    tools/figure-rig/mesh-probe/run.sh export /tmp/sit-mesh.json sit_idle --seconds 6
    python3 -I tools/figure-rig/mesh-probe/render_mesh_pair.py --frames /tmp/walk-mesh.json \\
        --out docs/specs/ui-mocks/actions/mesh/walk-mesh-vs-strips.gif [--box L T R B] [--zoom Z] [--fps F] [--diff]
        [--still N --still-out PNG]

Each frame of the export holds the same pose twice: its strips (`FigurePose`, as tools/figure-rig/app-probe exports them) and
its mesh frame (`FigureMeshFrame`: every vertex in figure space and the draw list). Both are drawn on Home's picture as
render_figure_pair.py draws a run (render_figure_still.py's backdrop at @3x, the figure's ground point on the line at u 0.62):

- left, the strips as `WatercolorFigure` draws them (figure_parts.draw_pose: each strip's slice, bicubic, a part in several
  strips in one `.copy` layer, two where it folds);
- right, the mesh as a GPU would draw it with the plan's settings: every triangle of every part back to front, the part's
  image sampled bilinearly in premultiplied alpha at the triangle's interpolated part-space point (no mipmaps: the images are
  only 1.3 times the screen's density here), composited `one, oneMinusSourceAlpha`; pixel centres inside a triangle, a shared
  edge's pixels to exactly one of its two triangles (a top-left style rule), no antialiasing (the paint's own alpha edges the
  silhouette). A rigid part is one quad over its image's rect (an attachment's own rect included) on the part's map.
- with `--diff`, a third panel: where the two differ by more than 8/255 in any channel, in red, over a faded copy of the strips.

Then each is cropped round the ground point to `--box` (figure heights: left, top, right, bottom; y down), magnified by
`--zoom` (nearest neighbour: one @3x device pixel a block) and set side by side. It prints, per run, the share of figure pixels
that differ by more than 8/255, the share that still differs when the mesh's drawing may shift by one device pixel (what
filtering and sub-pixel placement alone do not explain), and the pixels a fold paints twice in the mesh (two triangles of one
part). Deterministic.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ART = ROOT / "tools" / "watercolor-art"
sys.path.insert(0, str(ART))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5   # FigureDrawing.seamOverlap
LABEL_H = 18
_IMAGES: dict = {}


def premultiplied(name: str) -> np.ndarray:
    """A part image (or attachment) as premultiplied float RGBA, 0..1."""
    if name not in _IMAGES:
        a = np.asarray(figure_parts.part_image(name), dtype=np.float64) / 255.0
        a[..., :3] *= a[..., 3:4]
        _IMAGES[name] = a
    return _IMAGES[name]


def bilinear(image: np.ndarray, tx: np.ndarray, ty: np.ndarray) -> np.ndarray:
    """Samples at texel-centre coordinates (texel i's centre at i), clamped to the edge."""
    h, w = image.shape[:2]
    tx = np.clip(tx, 0, w - 1)
    ty = np.clip(ty, 0, h - 1)
    x0 = np.floor(tx).astype(int)
    y0 = np.floor(ty).astype(int)
    x1 = np.minimum(x0 + 1, w - 1)
    y1 = np.minimum(y0 + 1, h - 1)
    fx = (tx - x0)[:, None]
    fy = (ty - y0)[:, None]
    top = image[y0, x0] * (1 - fx) + image[y0, x1] * fx
    bottom = image[y1, x0] * (1 - fx) + image[y1, x1] * fx
    return top * (1 - fy) + bottom * fy


def owns_ties(dx: float, dy: float) -> bool:
    """Whether an edge, in a triangle wound with positive area (y down), takes the pixels exactly on it: of two triangles sharing
    an edge, which run it in opposite directions, exactly one does."""
    return dy > 0 or (dy == 0 and dx < 0)


def raster_triangle(canvas, coverage, verts, uvs, image):
    """One triangle into a premultiplied float canvas: `verts` its three device-pixel corners, `uvs` their texel coordinates."""
    (x0, y0), (x1, y1), (x2, y2) = verts
    area = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0)
    if area == 0 or not all(math.isfinite(v) for p in verts for v in p):
        return
    if area < 0:   # a folded triangle: wind it the other way round (no culling, as the GPU draws it)
        verts = [verts[0], verts[2], verts[1]]
        uvs = [uvs[0], uvs[2], uvs[1]]
        (x0, y0), (x1, y1), (x2, y2) = verts
        area = -area
    h, w = canvas.shape[:2]
    left = max(0, int(math.floor(min(x0, x1, x2))))
    right = min(w, int(math.ceil(max(x0, x1, x2))) + 1)
    top = max(0, int(math.floor(min(y0, y1, y2))))
    bottom = min(h, int(math.ceil(max(y0, y1, y2))) + 1)
    if left >= right or top >= bottom:
        return
    px, py = np.meshgrid(np.arange(left, right) + 0.5, np.arange(top, bottom) + 0.5)
    inside = np.ones(px.shape, dtype=bool)
    weights = []
    for (ax, ay), (bx, by) in [((x1, y1), (x2, y2)), ((x2, y2), (x0, y0)), ((x0, y0), (x1, y1))]:
        e = (bx - ax) * (py - ay) - (by - ay) * (px - ax)
        inside &= (e > 0) | ((e == 0) & owns_ties(bx - ax, by - ay))
        weights.append(e / area)
    if not inside.any():
        return
    ys, xs = np.nonzero(inside)
    w0, w1, w2 = (wt[inside] for wt in weights)
    tx = w0 * uvs[0][0] + w1 * uvs[1][0] + w2 * uvs[2][0]
    ty = w0 * uvs[0][1] + w1 * uvs[1][1] + w2 * uvs[2][1]
    src = bilinear(image, tx, ty)
    region = canvas[top:bottom, left:right]
    dst = region[ys, xs]
    region[ys, xs] = src + dst * (1 - src[:, 3:4])
    cov = coverage[top:bottom, left:right]
    cov[ys, xs] += (src[:, 3] > 0.02).astype(np.int32)


def draw_mesh(size, frame, mesh, origin, scale):
    """The mesh frame's figure as a straight-alpha RGBA image, and the pixels a part paints twice (folds)."""
    w, h = size
    canvas = np.zeros((h, w, 4), dtype=np.float64)
    doubled = 0
    positions = frame["positions"]
    local = mesh["local"]
    indices = mesh["indices"]
    ox, oy = origin
    for item in frame["items"]:
        if item.get("attachment") == "none" or not item.get("drawable", True):
            continue
        name = item["part"]
        key = figure_parts.drawn_attachment(item)
        image = premultiplied(key or name)
        ih, iw = image.shape[:2]
        rx, ry, rw, rh = figure_parts.image_rect(name, key)
        coverage = np.zeros((h, w), dtype=np.int32)

        def texel(lx, ly):
            return ((lx - rx) / rw * iw - 0.5, (ly - ry) / rh * ih - 0.5)

        if item.get("map") is not None:
            a, b, c, d, tx, ty = item["map"]
            corners = [(rx, ry), (rx + rw, ry), (rx, ry + rh), (rx + rw, ry + rh)]
            device = [(ox + scale * (a * x + c * y + tx), oy + scale * (b * x + d * y + ty)) for x, y in corners]
            uv = [texel(x, y) for x, y in corners]
            for tri in [(0, 1, 2), (1, 3, 2)]:
                raster_triangle(canvas, coverage, [device[k] for k in tri], [uv[k] for k in tri], image)
        else:
            for start, end in item["layers"]:
                for t in range(start, end, 3):
                    tri = indices[t:t + 3]
                    device = [(ox + scale * positions[2 * k], oy + scale * positions[2 * k + 1]) for k in tri]
                    uv = [texel(local[2 * k], local[2 * k + 1]) for k in tri]
                    raster_triangle(canvas, coverage, device, uv, image)
        doubled += int((coverage > 1).sum())
    alpha = canvas[..., 3:4]
    rgb = np.where(alpha > 0, canvas[..., :3] / np.maximum(alpha, 1e-12), 0)
    out = np.concatenate([rgb, alpha], axis=-1)
    return Image.fromarray(np.clip(np.round(out * 255), 0, 255).astype(np.uint8), "RGBA"), doubled


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--frames", type=Path, required=True, help="tools/figure-rig/mesh-probe/run.sh export's JSON")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--labels", nargs=2, default=["strips (today)", "mesh (P1, CPU reference)"])
    parser.add_argument("--box", type=float, nargs=4, default=[-0.55, -1.12, 0.55, 0.08],
                        help="crop, in figure heights from the ground point: left top right bottom")
    parser.add_argument("--zoom", type=float, default=1.0)
    parser.add_argument("--fps", type=float, default=None, help="playback rate (default: the export's)")
    parser.add_argument("--start", type=int, default=0, help="the first frame to draw (0-based)")
    parser.add_argument("--limit", type=int, default=None, help="draw at most N frames")
    parser.add_argument("--diff", action="store_true", help="a third panel: pixels that differ by more than 8/255")
    parser.add_argument("--still", type=int, default=None, help="also save the N-th drawn frame (0-based) as a PNG")
    parser.add_argument("--still-out", type=Path, default=None)
    args = parser.parse_args()

    document = json.loads(args.frames.read_text())
    frames = document["frames"][args.start:]
    frames = frames[: args.limit] if args.limit else frames
    mesh = document["mesh"]
    backdrop, foot, height_pt = still.backdrop(False, 0.62, 0.86)
    K = still.K
    scale = height_pt * K / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * K, foot[1] * K)
    hh = height_pt * K
    crop = tuple(round(v) for v in (origin[0] + args.box[0] * hh, origin[1] + args.box[1] * hh,
                                    origin[0] + args.box[2] * hh, origin[1] + args.box[3] * hh))

    sheets = []
    differing, shifted_differs, figure_pixels, doubled_total = 0, 0, 0, 0
    for frame in frames:
        left = backdrop.copy()
        figure_parts.draw_pose(left, frame["pose"], origin, scale, REACH_PT * K)
        figure, doubled = draw_mesh(backdrop.size, frame["mesh"], mesh, origin, scale)
        doubled_total += doubled
        right = backdrop.copy()
        right.alpha_composite(figure)
        a = still.finish(left, False).crop(crop)
        b = still.finish(right, False).crop(crop)
        # The difference, over the figure's pixels in either drawing.
        da = np.asarray(a.convert("RGB"), dtype=np.int16)
        db = np.asarray(b.convert("RGB"), dtype=np.int16)
        bare = np.asarray(still.finish(backdrop.copy(), False).crop(crop).convert("RGB"), dtype=np.int16)
        on_figure = (np.abs(da - bare).max(axis=-1) > 8) | (np.abs(db - bare).max(axis=-1) > 8)
        differs = (np.abs(da - db).max(axis=-1) > 8) & on_figure
        differing += int(differs.sum())
        # Beyond a one-pixel shift: no pixel of the mesh's drawing within one device pixel matches within 8/255.
        nearest = np.full(differs.shape, 255, dtype=np.int16)
        padded = np.pad(db, ((1, 1), (1, 1), (0, 0)), mode="edge")
        for dy in (0, 1, 2):
            for dx in (0, 1, 2):
                shifted = padded[dy:dy + db.shape[0], dx:dx + db.shape[1]]
                nearest = np.minimum(nearest, np.abs(da - shifted).max(axis=-1))
        shifted_differs += int(((nearest > 8) & on_figure).sum())
        figure_pixels += int(on_figure.sum())
        panels = [a, b]
        if args.diff:
            faded = Image.blend(a.convert("RGB"), Image.new("RGB", a.size, (255, 255, 255)), 0.7)
            marked = np.asarray(faded).copy()
            marked[differs] = (200, 30, 30)
            panels.append(Image.fromarray(marked))
        if args.zoom != 1:
            panels = [p.resize((round(p.width * args.zoom), round(p.height * args.zoom)),
                               Image.NEAREST if args.zoom > 1 else Image.LANCZOS) for p in panels]
        w, h = panels[0].size
        sheet = Image.new("RGB", (len(panels) * w + 4 * (len(panels) - 1), h + LABEL_H), (255, 255, 255))
        labels = args.labels + (["differs > 8/255"] if args.diff else [])
        draw = ImageDraw.Draw(sheet)
        for i, panel in enumerate(panels):
            sheet.paste(panel.convert("RGB"), (i * (w + 4), LABEL_H))
            draw.text((i * (w + 4) + 4, 3), labels[i], fill=(40, 40, 40))
        sheets.append(sheet)

    if args.still is not None and args.still_out:
        args.still_out.parent.mkdir(parents=True, exist_ok=True)
        sheets[args.still].save(args.still_out, optimize=True)
        print(f"{args.still_out.relative_to(ROOT) if args.still_out.is_relative_to(ROOT) else args.still_out}: frame {args.still}")
    fps = args.fps or document.get("fps", 30)
    palette = sheets[0].quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [sheet.quantize(palette=palette, dither=Image.Dither.NONE) for sheet in sheets]
    durations, shown = [], 0.0
    for i in range(len(indexed)):
        end = round((i + 1) * 100 / fps)
        durations.append(max(2, end - round(shown)) * 10)
        shown = end
    args.out.parent.mkdir(parents=True, exist_ok=True)
    indexed[0].save(args.out, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)
    shown_path = args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out
    print(f"{shown_path}: {len(indexed)} frames, {sheets[0].width} x {sheets[0].height}, {args.out.stat().st_size:,} bytes "
          f"({document.get('state', '')})")
    print(f"  figure pixels differing by more than 8/255: {differing / max(1, figure_pixels):.1%} of {figure_pixels:,} "
          f"(over {len(frames)} frames); beyond a one-pixel shift: {shifted_differs / max(1, figure_pixels):.2%}; "
          f"pixels a fold paints twice in the mesh: {doubled_total / max(1, len(frames)):.0f} a frame")
    return 0


if __name__ == "__main__":
    sys.exit(main())
