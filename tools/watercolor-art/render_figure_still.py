#!/usr/bin/env python3
"""A still of the figure on Home's picture, light and dark side by side, for reviewing the figure off the Mac (28 October 2026).

Usage (a Python with Pillow; run with -I):
    python3 -I tools/watercolor-art/render_figure_still.py [--out docs/specs/ui-mocks/walk/render-rest.png] [--u 0.62]

It mirrors the app's drawing from the app's own files: the watercolor renderer (`WatercolorSceneView`: `PlaceholderLayout` with
the app-screen metrics inside Home's scene insets, the sky and hill washes filled to the frame, the hill under the ground line,
the pencil line, the projection's dashes, the sun at the weather place) and the figure in the PSD's drawn pose
(`RestPoseProvider`: the 20 parts composed in the PSD's layer order by figure_parts.py) with its ground point (under the hip,
`figure_parts.drawn_origin`) on the line at u and the height `WatercolorArt.figureHeightShare` of the layout's figure box.
Then Home's frame (`WashFrame`): the rim's warm grey multiplied, the ragged edge, the recess's shadow and lip, on the aged pad.
Drawn at @3x with the app's @3x masks and reduced to @2x. The state: a gentle slope (5 degrees), a clear sky, u = 0.62,
projected 0.86.

Not drawn: the pad's grid, grain and margin rule, and the text around the picture. Deterministic.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402

RESOURCES = ROOT / "Sources" / "SceneRendering" / "Resources"
ASSETS = ROOT / "App" / "Assets.xcassets"

FRAME_PT = (386, 428)                      # WashMasks.home
INSETS_PT = dict(top=22, leading=16, bottom=16, trailing=16)   # WashMasks.sceneInsets
# App-screen canvas metrics (SceneTheme+Placeholder.swift, case .appScreen).
M = dict(slopeStartX=0.1, slopeEndX=0.84, baselineY=0.7, topMarginY=0.12, figureSize=0.26,
         weatherCenterX=0.82, weatherCenterY=0.12, weatherSize=0.2)
SLOPE_DEG = 5.0                            # SceneConstants.Scene.Slope.gentleDegrees
FIGURE_SHARE = 1.2                         # WatercolorArt.figureHeightShare
SUN_WIDTH = 1.9                            # WatercolorArt.Weather.sunWidth
PENCIL = {False: (0x3A, 0x2C, 0x26), True: (0xE2, 0xD6, 0xC4)}   # WatercolorArt.pencil(dark:)
PENCIL_WIDTH, PENCIL_OPACITY = 1.6, 0.9
OCHRE = {False: (0xB9, 0x8A, 0x4E), True: (0xB0, 0x8A, 0x55)}    # SceneTheme ochre (the projection)
PROJECTION = dict(width=1.5, opacity=0.85, dash=(3, 4), lift=4, end=2.5)
RIM = (150, 138, 126)                      # WashMasks.rimPigment
PAD = {False: (0xF2, 0xEB, 0xDA), True: (0x2A, 0x24, 0x1C)}      # tokens.json paper
RECESS_SHADOW = {False: (84, 62, 30, 0.42), True: (0, 0, 0, 0.7)}
RECESS_LIP = {False: (255, 252, 240, 0.85), True: (255, 236, 200, 0.12)}
K = 3


def art(name: str, dark: bool) -> Image.Image:
    path = RESOURCES / f"watercolor-{name}{'-dark' if dark else ''}.png"
    if not path.exists():
        path = RESOURCES / f"watercolor-{name}.png"
    return Image.open(path).convert("RGBA")


def mask(name: str, dark: bool | None = None) -> Image.Image:
    """The alpha of one of Home's @3x template masks."""
    suffix = "" if dark is None else ("-dark" if dark else "-light")
    return Image.open(ASSETS / f"{name}.imageset" / f"{name}{suffix}@3x.png").convert("RGBA").split()[3]


def fill(image: Image.Image, w: int, h: int) -> Image.Image:
    """scaledToFill + clipped, centred (SwiftUI)."""
    s = max(w / image.width, h / image.height)
    r = image.resize((max(1, round(image.width * s)), max(1, round(image.height * s))), Image.LANCZOS)
    x, y = (r.width - w) // 2, (r.height - h) // 2
    return r.crop((x, y, x + w, y + h))


def tint(alpha: Image.Image, rgba) -> Image.Image:
    layer = Image.new("RGBA", alpha.size, rgba[:3] + (0,))
    layer.putalpha(alpha.point(lambda v: round(v * rgba[3])))
    return layer


def backdrop(dark: bool, u: float, u_projected: float | None):
    """Home's picture without the figure, at @3x: the image, the ground point at u (points) and the figure's height (points)."""
    W, H = FRAME_PT[0] * K, FRAME_PT[1] * K
    # PlaceholderLayout inside the insets.
    lx, ly = INSETS_PT["leading"], INSETS_PT["top"]
    lw = FRAME_PT[0] - INSETS_PT["leading"] - INSETS_PT["trailing"]
    lh = FRAME_PT[1] - INSETS_PT["top"] - INSETS_PT["bottom"]
    short = min(lw, lh)
    box = short * M["figureSize"]
    start_x = max(lw * M["slopeStartX"], box / 2)
    end_x = min(lw * M["slopeEndX"], lw - box / 2)
    base = lh * M["baselineY"]
    tangent = math.tan(math.radians(SLOPE_DEG))
    rise = max(base - lh * M["topMarginY"] - box, 0)
    span = min(end_x - start_x, rise / tangent) if tangent > 1e-9 else end_x - start_x
    g0 = (lx + start_x, ly + base)
    g1 = (g0[0] + span, g0[1] - span * tangent)
    point = lambda t: (g0[0] + (g1[0] - g0[0]) * t, g0[1] + (g1[1] - g0[1]) * t)
    line = [(0, g0[1]), g0, g1, (FRAME_PT[0], g1[1])]

    pic = fill(art("sky-clear", dark), W, H)
    ground = Image.new("L", (W, H), 0)
    ImageDraw.Draw(ground).polygon([(x * K, y * K) for x, y in line] + [(W, H), (0, H)], fill=255)
    pic.paste(fill(art("hill", dark), W, H), (0, 0), ground)

    sun = art("sun", dark)
    sun_w = short * M["weatherSize"] * SUN_WIDTH
    sun = sun.resize((round(sun_w * K), round(sun_w * K * sun.height / sun.width)), Image.LANCZOS)
    cx, cy = lx + lw * M["weatherCenterX"], ly + lh * M["weatherCenterY"]
    pic.alpha_composite(sun, (round(cx * K - sun.width / 2), round(cy * K - sun.height / 2)))

    lines = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(lines)
    draw.line([(x * K, y * K) for x, y in line], fill=PENCIL[dark] + (round(255 * PENCIL_OPACITY),),
              width=round(PENCIL_WIDTH * K), joint="curve")
    up = (-math.sin(math.radians(SLOPE_DEG)), -math.cos(math.radians(SLOPE_DEG)))
    a, b = point(u), point(u_projected if u_projected is not None else u)
    a = (a[0] + up[0] * PROJECTION["lift"], a[1] + up[1] * PROJECTION["lift"])
    b = (b[0] + up[0] * PROJECTION["lift"], b[1] + up[1] * PROJECTION["lift"])
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    # No projection (`u_projected` None, the scene's `projectedPosition` nil, or one at u): nothing drawn for it.
    if length > 1e-9:
        ux, uy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
        ochre = OCHRE[dark] + (round(255 * PROJECTION["opacity"]),)
        s = 0.0
        while s < length:
            e = min(s + PROJECTION["dash"][0], length)
            draw.line([((a[0] + ux * s) * K, (a[1] + uy * s) * K), ((a[0] + ux * e) * K, (a[1] + uy * e) * K)], fill=ochre,
                      width=round(PROJECTION["width"] * K))
            s += sum(PROJECTION["dash"])
        r = PROJECTION["end"] * K
        draw.ellipse((b[0] * K - r, b[1] * K - r, b[0] * K + r, b[1] * K + r), fill=ochre)
    pic.alpha_composite(lines)
    return pic, point(u), box * FIGURE_SHARE


def finish(pic: Image.Image, dark: bool) -> Image.Image:
    """Home's frame (`WashFrame`) round a @3x picture: the rim multiplied, the edge as the mask, the recess over it, on the pad."""
    W, H = pic.size
    rim = tint(mask("wash-rim"), RIM + (1.0,))
    multiplied = ImageChops.multiply(pic.convert("RGB"), Image.alpha_composite(
        Image.new("RGBA", (W, H), (255, 255, 255, 255)), rim).convert("RGB"))
    painted = multiplied.convert("RGBA")
    painted.putalpha(mask("wash-edge"))
    page = Image.new("RGBA", (W, H), PAD[dark] + (255,))
    page.alpha_composite(painted)
    page.alpha_composite(tint(mask("wash-recess-shadow", dark), RECESS_SHADOW[dark]))
    page.alpha_composite(tint(mask("wash-recess-lip", dark), RECESS_LIP[dark]))
    return page.convert("RGB")


def picture(dark: bool, u: float, u_projected: float) -> Image.Image:
    """The picture with the figure in the PSD's drawn pose (`RestPoseProvider`), its ground point on the line at u, at @2x."""
    pic, foot, height_pt = backdrop(dark, u, u_projected)
    figure, (gx, gy) = figure_parts.rest_figure(height_pt * K / figure_parts.TABLE["figureHeight"], SLOPE_DEG)
    pic.alpha_composite(figure, (round(foot[0] * K - gx), round(foot[1] * K - gy)))
    return finish(pic, dark).resize((FRAME_PT[0] * 2, FRAME_PT[1] * 2), Image.LANCZOS)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "specs" / "ui-mocks" / "walk" / "render-rest.png")
    parser.add_argument("--u", type=float, default=0.62)
    args = parser.parse_args()
    gap = 24
    light, dark = picture(False, args.u, 0.86), picture(True, args.u, 0.86)
    sheet = Image.new("RGB", (light.width * 2 + gap * 3, light.height + gap * 2), (0xE6, 0xE1, 0xD6))
    sheet.paste(light, (gap, gap))
    sheet.paste(dark, (light.width + gap * 2, gap))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out, optimize=True)
    print(f"{args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out}: {sheet.size[0]} x {sheet.size[1]}, "
          f"{args.out.stat().st_size:,} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
