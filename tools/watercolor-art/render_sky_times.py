#!/usr/bin/env python3
"""Home's picture at several local times of day, in the light and the dark appearance, side by side (D-UI-17, 9 November 2026:
the picture's light follows the real time of day in both appearances; only the page and the cards around it are dark).

Usage (a Python with numpy and Pillow; run with -I):
    python3 -I tools/watercolor-art/render_sky_times.py [--out docs/specs/ui-mocks/sky/sky-times.png] [--weather clear]
        [--times 06:15,09:00,17:15,18:00,18:45,22:00]

It mirrors the app's drawing from the app's own files, as render_figure_still.py does (whose helpers it uses): the day art and
the night art crossfaded by the night's share, the twilight glow multiplied over the sky and the hill, the sun and the clouds tinted
by the glow, the sun fading out at dusk, the moon fading in, the pencil turning chalky, the figure's light, then Home's frame (`WashFrame`)
on the pad of each appearance. The light at each minute of the day is `SceneDaylight` (Sources/SceneRendering/SceneDaylight.swift
with SceneRenderingConstants+Daylight.swift), and the colours are `WatercolorArt.Daylight`'s: the constants below are copies of
both, so change them together. The figure stands in the PSD's drawn pose (`RestPoseProvider`). Drawn at @3x with the app's @3x
masks and reduced to @1x for the sheet.

Not drawn: the pad's grid, grain and margin rule, the text around the picture. Deterministic.
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402
import scene_picture as sp  # noqa: E402

K = still.K

# SceneRenderingConstants.Daylight (minutes after local midnight): each ramp eases (smoothstep) from its first to its second
# minute. Fixed civil hours: the app knows no location, so no sunrise or sunset.
NIGHT_ENDS = (300, 390)          # 05:00–06:30, the night painting gives way to the day's
NIGHT_BEGINS = (1080, 1170)      # 18:00–19:30
DAWN_GLOW = (300, 375, 450)      # rises 05:00, peaks 06:15, gone 07:30
DUSK_GLOW = (990, 1080, 1185)    # rises 16:30, peaks 18:00, gone 19:45
DAWN_GLOW_PEAK = 0.8
SUN_RISES = (345, 390)           # 05:45–06:30
SUN_SETS = (1080, 1125)          # 18:00–18:45
MOON_SETS = (285, 330)           # 04:45–05:30
MOON_RISES = (1140, 1185)        # 19:00–19:45
INK_SHARE = (0.35, 0.75)         # the lines turn chalky as the night's share passes from 0.35 to 0.75
# The night falls from the top of the sky down (and lifts from the top up): its painting shows through a band this share of
# the way from the top to the horizon, so the horizon keeps the day's warmth longest.
NIGHT_BAND = 0.6

# WatercolorArt.Daylight: the twilight glow (multiplied; dusk warm, dawn cooler and pinker), the sun at sunset, the figure's
# light, how far the sun sinks as it fades.
GLOW_TOP = (232, 214, 230)
GLOW_MIDDLE = (246, 208, 196)
GLOW_HORIZON = (250, 200, 148)
DAWN_GLOW_TOP = (228, 220, 238)
DAWN_GLOW_MIDDLE = (246, 218, 218)
DAWN_GLOW_HORIZON = (250, 216, 184)
SUN_DROP = 0.35
GLOW_MIDDLE_AT = 0.55            # of the way from the top to the horizon
HILL_GLOW = (244, 210, 170)
HILL_GLOW_SHARE = 0.6
GLOW_SHARE = dict(clear=1.0, cloudy=0.75, rain=0.45)   # an overcast or rainy dusk is muted
SUN_GLOW = (255, 226, 190)       # sunsetSun
SUNRISE_SUN = (255, 236, 210)
GLOW_CLOUD = (252, 222, 206)
FIGURE_NIGHT = (200, 206, 222)
FIGURE_GLOW = (255, 234, 212)


def ramp(t: float, a: float, b: float) -> float:
    x = min(max((t - a) / (b - a), 0.0), 1.0)
    return x * x * (3 - 2 * x)


def daylight(minute: float) -> dict:
    """`SceneDaylight(minuteOfDay:)`."""
    night = 1 - ramp(minute, *NIGHT_ENDS) + ramp(minute, *NIGHT_BEGINS)
    glow = DAWN_GLOW_PEAK * ramp(minute, DAWN_GLOW[0], DAWN_GLOW[1]) * (1 - ramp(minute, DAWN_GLOW[1], DAWN_GLOW[2])) \
        + ramp(minute, DUSK_GLOW[0], DUSK_GLOW[1]) * (1 - ramp(minute, DUSK_GLOW[1], DUSK_GLOW[2]))
    sun = ramp(minute, *SUN_RISES) * (1 - ramp(minute, *SUN_SETS))
    moon = 1 - ramp(minute, *MOON_SETS) + ramp(minute, *MOON_RISES)
    ink = ramp(night, *INK_SHARE)
    return dict(night=night, glow=glow, dawn=glow > 0 and minute < 720, sun=sun, moon=moon, ink=ink)


def night_stops(night: float, band: float = NIGHT_BAND) -> list[tuple[float, float]]:
    """`SceneDaylight.nightStops`: the night painting's opacity from the top of the sky (0) to the horizon (1),
    a ramp `band` wide whose lower end moves from the top to below the horizon as the night's share grows."""
    reach = night * (1 + band)
    alpha = lambda y: min(max((reach - y) / band, 0.0), 1.0)
    points = sorted({0.0, 1.0, min(max(reach - band, 0.0), 1.0), min(max(reach, 0.0), 1.0)})
    return [(y, alpha(y)) for y in points]


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def blend(a: Image.Image, b: Image.Image, t: float) -> Image.Image:
    """`b` over `a` at opacity t (both opaque RGBA)."""
    return Image.blend(a, b, t) if t > 0 else a


def multiply(image: Image.Image, layer: np.ndarray, opacity: float) -> Image.Image:
    """`layer` (h x w x 3, 0–255) multiplied over `image` at `opacity`: SwiftUI's `.blendMode(.multiply)` with `.opacity`."""
    if opacity <= 0:
        return image
    a = np.asarray(image.convert("RGBA"), np.float32)
    factor = 1 - opacity + opacity * layer / 255
    a[..., :3] = a[..., :3] * factor
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8), "RGBA")


def gradient(h: int, w: int, horizon_y: float, dawn: bool) -> np.ndarray:
    """The glow's `LinearGradient`: top, middle (at `GLOW_MIDDLE_AT` of the way) and horizon colour, flat below the horizon."""
    top, middle, low = (DAWN_GLOW_TOP, DAWN_GLOW_MIDDLE, DAWN_GLOW_HORIZON) if dawn else (GLOW_TOP, GLOW_MIDDLE, GLOW_HORIZON)
    stops = [(0.0, top), (GLOW_MIDDLE_AT * horizon_y / h, middle), (horizon_y / h, low), (1.0, low)]
    y = (np.arange(h, dtype=np.float32) + 0.5) / h
    out = np.zeros((h, 3), np.float32)
    for c in range(3):
        out[:, c] = np.interp(y, [s[0] for s in stops], [s[1][c] for s in stops])
    return np.repeat(out[:, None, :], w, axis=1)


def layout():
    """`PlaceholderLayout` inside Home's scene insets (render_figure_still.layout, as scene_picture.py copies it)."""
    L = still.layout()
    return dict(layout=L, g0=L.ground_start, g1=L.ground_end, line=L.ground_polyline)


def painted(name: str, box, mirrored: bool = False, night: float = 0.0) -> Image.Image:
    """One of the sky's pieces `box` px large, turned over left for right if `mirrored`: the day's paint, or `night` of the way to the
    night's, the two added as thin washes are (`WatercolorBackdrop.paint`)."""
    def sheet(dark: bool) -> Image.Image:
        image = still.art(name, dark).resize(box, Image.LANCZOS)
        return image.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if mirrored else image

    if not 0 < night < 1:
        return sheet(night >= 1)
    day, dark = (np.asarray(sheet(is_dark).convert("RGBa"), np.float32) for is_dark in (False, True))
    both = np.clip(np.round(day * (1 - night) + dark * night), 0, 255).astype(np.uint8)
    return Image.frombytes("RGBa", box, both.tobytes()).convert("RGBA")


def piece(size, name: str, rect, mirrored: bool = False, night: float = 0.0) -> Image.Image:
    """One of the sky's pieces drawn in `rect` (points) on a transparent sheet of `size` px."""
    x, y, w, h = (v * K for v in rect)
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    sheet.paste(painted(name, (max(1, round(w)), max(1, round(h))), mirrored, night), (round(x), round(y)))
    return sheet


def night_fallen(night: float, ends: float, band: float = NIGHT_BAND):
    """`SceneDaylight.night(at:band:)`: how much of the night has come down to a height (points) in a sky that ends at `ends`."""
    return lambda y: min(max((night * (1 + band) - min(max(y / ends, 0.0), 1.0)) / band, 0.0), 1.0)


def sky_layer(size, pieces, light: dict, weather: str, weather_size: float, fallen) -> Image.Image:
    """`pieces` (`scene_picture.sky_pieces`) at rest in `light`, on a transparent sheet of `size` px, as `WatercolorBackdrop` draws them:
    the sun warm in the glow, sinking as it fades; the moon in its place by night; the clouds and the rain in the light of the sky at their
    height (`fallen`: how much of the night has come down to it)."""
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    for name, (x, y, w, h), mirrored in pieces:
        if name == "sun" and light["sun"] > 0:
            low = (x, y + SUN_DROP * weather_size * (1 - light["sun"]), w, h)
            sheet.alpha_composite(fade(tint(piece(size, name, low), sun_glow(light), light["glow"]), light["sun"]))
        elif name == "moon" and light["moon"] > 0:
            sheet.alpha_composite(fade(piece(size, name, (x, y, w, h), night=1), light["moon"]))
        elif name not in ("sun", "moon"):
            cloud = piece(size, name, (x, y, w, h), mirrored, fallen(y + h / 2))
            sheet.alpha_composite(tint(cloud, GLOW_CLOUD, light["glow"] * GLOW_SHARE[weather]))
    return sheet


def sun_glow(light: dict):
    """The colour the glow multiplies the sun by: the morning's is paler."""
    return SUNRISE_SUN if light["dawn"] else SUN_GLOW


def fade(image: Image.Image, opacity: float) -> Image.Image:
    r, g, b, a = image.split()
    return Image.merge("RGBA", (r, g, b, a.point(lambda v: round(v * opacity))))


def tint(image: Image.Image, color, amount: float) -> Image.Image:
    """`.colorMultiply(white mixed with color by amount)` on an RGBA sheet."""
    if amount <= 0:
        return image
    a = np.asarray(image, np.float32)
    factor = np.array(mix((255, 255, 255), color, amount), np.float32) / 255
    a[..., :3] = a[..., :3] * factor
    return Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8), "RGBA")


def picture(minute: float, weather: str, u: float = 0.62, u_projected: float = 0.86) -> Image.Image:
    """Home's picture at `minute`, at @3x, before Home's frame: the scene drawn as `WatercolorSceneView` draws it."""
    light = daylight(minute)
    L = layout()
    W, H = still.FRAME_PT[0] * K, still.FRAME_PT[1] * K
    night = light["night"]
    glow = light["glow"] * GLOW_SHARE[weather]

    horizon = (L["g0"][1] + L["g1"][1]) / 2 * K
    sky = still.fill(still.art(f"sky-{weather}", False), W, H)
    if night > 0:
        stops = night_stops(night)
        y = (np.arange(H, dtype=np.float32) + 0.5) / horizon
        alpha = np.interp(np.clip(y, 0, 1), [p[0] for p in stops], [p[1] for p in stops])
        dark = still.fill(still.art(f"sky-{weather}", True), W, H)
        mask = Image.fromarray(np.round(np.repeat(alpha[:, None], W, axis=1) * 255).astype(np.uint8), "L")
        sky = Image.composite(dark, sky, mask)
    sky = multiply(sky, gradient(H, W, horizon, light["dawn"]), glow)

    ground = Image.new("L", (W, H), 0)
    ImageDraw.Draw(ground).polygon([(x * K, y * K) for x, y in L["line"]] + [(W, H), (0, H)], fill=255)
    hill = blend(still.fill(still.art("hill", False), W, H), still.fill(still.art("hill", True), W, H), night)
    hill = multiply(hill, np.full((H, W, 3), HILL_GLOW, np.float32), glow * HILL_GLOW_SHARE)
    pic = sky.copy()
    pic.paste(hill, (0, 0), ground)

    pieces = sp.sky_pieces(weather, L["layout"], u)
    pic.alpha_composite(sky_layer((W, H), pieces, light, weather, L["layout"].weather_size, night_fallen(night, horizon / K)))

    lines = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(lines)
    pencil = tuple(round(v) for v in mix(still.PENCIL[False], still.PENCIL[True], light["ink"]))
    draw.line([(x * K, y * K) for x, y in L["line"]], fill=pencil + (round(255 * still.PENCIL_OPACITY),),
              width=round(still.PENCIL_WIDTH * K), joint="curve")
    point = L["layout"].ground_point
    a, b = L["layout"].projection_segment(u, u_projected)
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
    ochre = tuple(round(v) for v in mix(still.OCHRE[False], still.OCHRE[True], light["ink"])) \
        + (round(255 * still.PROJECTION["opacity"]),)
    s = 0.0
    while s < length:
        e = min(s + still.PROJECTION["dash"][0], length)
        draw.line([((a[0] + ux * s) * K, (a[1] + uy * s) * K), ((a[0] + ux * e) * K, (a[1] + uy * e) * K)], fill=ochre,
                  width=round(still.PROJECTION["width"] * K))
        s += sum(still.PROJECTION["dash"])
    r = still.PROJECTION["end"] * K
    draw.ellipse((b[0] * K - r, b[1] * K - r, b[0] * K + r, b[1] * K + r), fill=ochre)
    pic.alpha_composite(lines)

    height_pt = L["layout"].figure_height
    figure, (gx, gy) = figure_parts.rest_figure(height_pt * K / figure_parts.TABLE["figureHeight"], still.SLOPE_DEG)
    figure = tint(tint(figure, FIGURE_NIGHT, night), FIGURE_GLOW, glow)
    foot = point(u)
    pic.alpha_composite(figure, (round(foot[0] * K - gx), round(foot[1] * K - gy)))
    return pic


def framed(minute: float, weather: str, dark: bool) -> Image.Image:
    """The picture in Home's frame on the pad of the appearance, at @1x."""
    pic = still.finish(picture(minute, weather), dark)
    return pic.resize((still.FRAME_PT[0], still.FRAME_PT[1]), Image.LANCZOS)


def label_font(size: int):
    path = ROOT / "Shared" / "Fonts" / "AlegreyaSans-Regular.ttf"
    return ImageFont.truetype(str(path), size) if path.exists() else ImageFont.load_default()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "specs" / "ui-mocks" / "sky" / "sky-times.png")
    parser.add_argument("--weather", default="clear", choices=["clear", "cloudy", "rain"])
    parser.add_argument("--times", default="06:15,09:00,17:15,18:00,18:45,22:00")
    args = parser.parse_args()
    times = [t.strip() for t in args.times.split(",") if t.strip()]
    minutes = [int(t.split(":")[0]) * 60 + int(t.split(":")[1]) for t in times]
    gap, top, side = 18, 40, 150
    fw, fh = still.FRAME_PT
    sheet = Image.new("RGB", (side + len(times) * (fw + gap) + gap, top + 2 * (fh + gap) + gap), (0xE6, 0xE1, 0xD6))
    draw = ImageDraw.Draw(sheet)
    font, small = label_font(26), label_font(20)
    for row, dark in enumerate((False, True)):
        y = top + gap + row * (fh + gap)
        band = Image.new("RGB", (sheet.width, fh + gap), still.PAD[dark])
        sheet.paste(band, (0, y - gap // 2))
        draw.text((gap, y + fh // 2 - 30), "Dark" if dark else "Light", font=font, fill=(0xE2, 0xD6, 0xC4) if dark else (0x3A, 0x2C, 0x26))
        draw.text((gap, y + fh // 2 + 2), "appearance", font=small, fill=(0xB5, 0xB0, 0xA4) if dark else (0x4D, 0x55, 0x66))
        for col, minute in enumerate(minutes):
            sheet.paste(framed(minute, args.weather, dark), (side + gap + col * (fw + gap), y))
    for col, text in enumerate(times):
        draw.text((side + gap + col * (fw + gap) + fw // 2 - 28, 10), text, font=font, fill=(0x3A, 0x2C, 0x26))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out, optimize=True)
    print(f"{args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out}: {sheet.size[0]} x {sheet.size[1]}, "
          f"{args.out.stat().st_size:,} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
