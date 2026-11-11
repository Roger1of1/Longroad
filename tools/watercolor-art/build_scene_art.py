#!/usr/bin/env python3
"""Watercolor scene art for the picture (D-UI-13, 24 October 2026): the sky, hill, sun, cloud and rain painted procedurally in
the watercolor manner of the illustrator's figure until she paints them.

Usage (a Python with numpy and Pillow; run with -I):
    python3 -I tools/watercolor-art/build_scene_art.py --out Sources/SceneRendering/Resources
    python3 -I tools/watercolor-art/build_scene_art.py --check      # the package's resources are what this script writes

What it writes: loose PNGs `watercolor-<name>.png` (and `watercolor-<name>-dark.png` where the dark theme differs), the
SceneRendering package's resources, read through `Bundle.module` by `WatercolorArt` (so the app, the widget and
`swift test` all draw the same art): sky-clear, sky-cloudy, sky-rain (light and dark), hill (light and dark), sun, cloud,
rain (light and dark), the night's moon, and the figure's ground shadow.

The ground shadow (picture 2, 10 November 2026) is not painted from nothing: it is a patch of the day's hill wash, its own
pixels as the pigment and its own pooling and grain as the edge (`paint_shadow`), so it is the hill's paint laid down once
more under the feet. When the illustrator paints the hill, this script cuts the shadow from her wash the same way.

The figure is no longer made here: since 28 October 2026 it is the PSD's 20 parts (the parts lab), written by
build_figure_parts.py. Until then this script also cut the PSD into five pieces (`watercolor-figure-*.png`, `figure.json`).

Everything is deterministic (fixed seeds): the same numpy and Pillow give byte-identical PNGs.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image

# Scene tokens (Sources/SceneRendering/SceneTheme.swift), 0-255.
LIGHT = dict(paper=(247, 244, 238), apricot=(242, 214, 190), lavender=(201, 207, 230), mist=(221, 227, 236),
             grayBlue=(111, 127, 166), sand=(217, 185, 138), ochre=(185, 138, 78), ink=(63, 71, 86))
DARK = dict(paper=(23, 27, 38), apricot=(107, 84, 51), lavender=(35, 42, 64), mist=(46, 53, 70),
            grayBlue=(131, 145, 184), sand=(74, 61, 44), ochre=(176, 138, 85), ink=(236, 230, 218))

# Washes are soft, so they are painted smaller than the app's 3x picture (1110 x 837 px) and scaled up: a widget decodes every
# image it draws at full size, against a memory limit of about 30 MB.
SKY_SIZE = (580, 760)
HILL_SIZE = (420, 760)


def mix(a, b, t):
    return tuple(a[i] * (1 - t) + b[i] * t for i in range(3))


# --- noise and blur (numpy only) -------------------------------------------------------------------------------------------

def value_noise(rng, h, w, cells_y, cells_x):
    grid = rng.random((cells_y + 3, cells_x + 3)).astype(np.float32)
    big = Image.fromarray(grid, mode="F").resize((w + 3 * w // cells_x, h + 3 * h // cells_y), Image.BICUBIC)
    a = np.asarray(big, dtype=np.float32)
    oy, ox = h // max(cells_y, 1) // 2, w // max(cells_x, 1) // 2
    return a[oy:oy + h, ox:ox + w]


def fbm(rng, h, w, base, octaves=5, aspect=1.0, gain=0.55):
    """Fractal noise in [0, 1]: `base` cells across the short side at the coarsest octave; `aspect` > 1 stretches it across."""
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    cells = base
    for _ in range(octaves):
        cy = max(1, int(round(cells * h / min(h, w))))
        cx = max(1, int(round(cells * w / min(h, w) / aspect)))
        total += amp * value_noise(rng, h, w, cy, cx)
        norm += amp
        amp *= gain
        cells *= 2
    total /= norm
    lo, hi = np.percentile(total, 1), np.percentile(total, 99)
    return np.clip((total - lo) / max(hi - lo, 1e-6), 0, 1)


def box_blur(a, r):
    if r < 1:
        return a
    r = int(r)
    k = 2 * r + 1
    p = np.pad(a, ((0, 0), (r + 1, r)), mode="edge")
    c = np.cumsum(p, axis=1)
    a = (c[:, k:] - c[:, :-k]) / k
    p = np.pad(a, ((r + 1, r), (0, 0)), mode="edge")
    c = np.cumsum(p, axis=0)
    return (c[k:, :] - c[:-k, :]) / k


def blur(a, sigma):
    r = max(1, int(round(sigma * 0.9)))
    for _ in range(3):
        a = box_blur(a, r)
    return a


# --- painting ---------------------------------------------------------------------------------------------------------------

def wash(rng, h, w, top, bottom, paper, horizon=1.0, streaks=0.0, blooms=0, strength=1.0):
    """A full-bleed wash from `top` to `bottom` (reached at `horizon` of the height), with pigment pooling, granulation, a
    paper grain and lighter blooms: watercolor laid wet in one pass."""
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    t = np.clip(y / horizon, 0, 1)
    t = t * t * (3 - 2 * t)
    base = np.stack([top[i] * (1 - t) + bottom[i] * t for i in range(3)], axis=-1) * np.ones((h, w, 1), np.float32)
    paper = np.array(paper, np.float32)
    pooling = fbm(rng, h, w, 3, octaves=4)                       # where the pigment settled more or less
    granulation = fbm(rng, h, w, 90, octaves=2)                  # the pigment's grain on the paper's tooth
    grain = fbm(rng, h, w, 260, octaves=1)                       # the paper
    out = base.copy()
    lighter = np.clip((pooling - 0.55) * 1.6, 0, 1)[..., None] * 0.55 * strength
    darker = np.clip((0.45 - pooling) * 1.6, 0, 1)[..., None] * 0.10 * strength
    out = out + (paper - out) * lighter
    out = out * (1 - darker)
    if streaks > 0:
        brush = fbm(rng, h, w, 4, octaves=4, aspect=7.0)
        out = out * (1 - streaks * (brush[..., None] - 0.5) * strength)
    for _ in range(blooms):
        cx, cy = rng.random() * w, rng.random() * h * 0.8
        radius = (0.08 + rng.random() * 0.12) * min(h, w)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        ragged = 1 + 0.25 * (fbm(rng, h, w, 9, octaves=3) - 0.5)
        d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (radius * ragged)
        inside = np.clip(1 - d, 0, 1)
        rim = np.exp(-((d - 1) / 0.06) ** 2)
        out = out + (paper - out) * (inside ** 1.4)[..., None] * 0.16 * strength
        out = out * (1 - rim[..., None] * 0.012 * strength)
    out = out * (1 - (granulation[..., None] - 0.5) * 0.05 * strength) * (1 - (grain[..., None] - 0.5) * 0.025)
    return np.clip(out, 0, 255)


def blot(rng, h, w, mask, color, density=0.85, edge=0.55, edge_width=None, pooling=0.35, ragged=0.12, soften=0.012):
    """A pigment blot on a transparent sheet: `mask` (0..1) gets a ragged edge, a darker wet rim, uneven pooling and grain.
    Returns RGBA float (straight alpha)."""
    edge_width = edge_width or max(2.0, min(h, w) * 0.025)
    noise = fbm(rng, h, w, 14, octaves=4)
    soft = blur(mask, max(0.5, min(h, w) * soften)) if soften > 0 else mask
    shape = np.clip((soft + ragged * (noise - 0.5) - 0.5) * 8 + 0.5, 0, 1)
    rim = np.clip(shape - blur(shape, edge_width), 0, 1)
    rim = rim / max(rim.max(), 1e-6)
    pool = fbm(rng, h, w, 3, octaves=3)
    grain = fbm(rng, h, w, 70, octaves=2)
    d = shape * density * (1 - pooling * (pool - 0.5)) * (1 - 0.18 * (grain - 0.5)) + edge * rim * shape
    d = np.clip(d, 0, 1)
    col = np.array(color, np.float32)[None, None, :] * (1 - 0.35 * (d[..., None] - 0.6))
    return np.dstack([np.clip(col, 0, 255), np.clip(d * 255, 0, 255)])


def strokes(rng, h, w, segments, color, width, density=0.8, curl=0.25):
    """Loose brush or pencil strokes (doodled rays, rain): each segment tapers at both ends and bends a little."""
    mask = np.zeros((h, w), np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for (x0, y0, x1, y1) in segments:
        bend = (rng.random() - 0.5) * 2 * curl
        nx, ny = -(y1 - y0), (x1 - x0)
        length = max(math.hypot(nx, ny), 1e-6)
        nx, ny = nx / length, ny / length
        n = max(12, int(length / max(width * 0.4, 1)))
        for k in range(n):
            t = k / (n - 1)
            off = bend * length * 0.25 * math.sin(math.pi * t)
            px = x0 + (x1 - x0) * t + nx * off
            py = y0 + (y1 - y0) * t + ny * off
            r = width * (0.25 + 0.75 * math.sin(math.pi * min(max(t, 0.03), 0.97)))
            mask = np.maximum(mask, np.clip(1 - np.sqrt((xx - px) ** 2 + (yy - py) ** 2) / max(r, 0.6), 0, 1) ** 0.6)
    return blot(rng, h, w, mask, color, density=density, edge=0.25, ragged=0.03, edge_width=max(1.0, width * 0.3), pooling=0.2,
                soften=0)


def pencil_outline(rng, shape, color, width=2.2, broken=0.12, alpha=0.85):
    """A thin, slightly broken dark line around a painted shape, as the illustrator outlines the figure's parts."""
    h, w = shape.shape
    inside = (blur(shape, 3.0) > 0.35).astype(np.float32)
    band = np.abs(inside - blur(inside, width * 0.6))
    band = np.clip(band / max(band.max(), 1e-6) * 2.2 - 0.35, 0, 1)
    gaps = fbm(rng, h, w, 18, octaves=3)
    band *= np.clip((gaps - broken) * 4, 0, 1)
    col = np.array(color, np.float32)[None, None, :] * np.ones((h, w, 1), np.float32)
    return np.dstack([col, band * alpha * 255])


def painted(rng, h, w, mask, fill, line, density=0.82, pooling=0.45, ragged=0.10):
    """A watercolor fill with a pencil outline: the illustrator's manner (soft pooled colour, thin dark contour)."""
    sheet = blot(rng, h, w, mask, fill, density=density, edge=0.35, pooling=pooling, ragged=ragged)
    shape = sheet[..., 3] / 255
    return over(sheet, pencil_outline(rng, shape, line))


def over(bottom, top):
    """Straight-alpha `top` over `bottom` (both RGBA float, alpha 0..255)."""
    ta, ba = top[..., 3:] / 255, bottom[..., 3:] / 255
    a = ta + ba * (1 - ta)
    rgb = (top[..., :3] * ta + bottom[..., :3] * ba * (1 - ta)) / np.maximum(a, 1e-6)
    return np.dstack([rgb, a * 255])


def disc_mask(h, w, cx, cy, r):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    return np.clip((r - np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)) / 2 + 0.5, 0, 1)


# The pencil's colour: the warm near-black of the figure's outlines; in the dark appearance the pencil turns chalky.
PENCIL_LIGHT = (58, 44, 38)
PENCIL_DARK = (226, 214, 196)


def paint_sun(seed, dark):
    rng = np.random.default_rng(seed)
    size = 360
    c = size / 2
    fill = (244, 192, 84) if not dark else (232, 190, 112)
    ray = (214, 120, 60) if not dark else (222, 150, 92)
    out = painted(rng, size, size, disc_mask(size, size, c, c, size * 0.19), fill, PENCIL_DARK if dark else PENCIL_LIGHT,
                  density=0.86, pooling=0.55, ragged=0.07)
    rays = []
    count = 12
    for k in range(count):
        ang = k / count * 2 * math.pi + (rng.random() - 0.5) * 0.18
        r0 = size * (0.26 + rng.random() * 0.03)
        r1 = size * (0.36 + rng.random() * 0.10) if k % 2 == 0 else size * (0.33 + rng.random() * 0.05)
        rays.append((c + math.cos(ang) * r0, c + math.sin(ang) * r0, c + math.cos(ang) * r1, c + math.sin(ang) * r1))
    out = over(strokes(rng, size, size, rays, ray, width=size * 0.016, density=0.95, curl=0.35), out)
    return out


def paint_moon(seed):
    """The night's clear sky (D-UI-17, 9 November 2026): a crescent in pale moonlight with a soft warm-grey contour and three
    doodled stars to its left, the size of the sun's sheet so it takes the sun's place. Only at night, so it has one version."""
    rng = np.random.default_rng(seed)
    size = 360
    c = size / 2
    r = size * 0.175
    disc = disc_mask(size, size, c, c, r)
    bite = disc_mask(size, size, c + r * 0.46, c - r * 0.34, r * 0.86)
    crescent = np.clip(disc - bite, 0, 1)
    out = painted(rng, size, size, crescent, MOON_FILL, MOON_LINE, density=0.9, pooling=0.45, ragged=0.05)
    rays = []
    for (sx, sy, arm) in [(0.17, 0.42, 0.030), (0.30, 0.76, 0.022), (0.10, 0.66, 0.017)]:
        x, y, a = sx * size, sy * size, arm * size
        tilt = (rng.random() - 0.5) * 0.5
        for k in range(4):
            ang = tilt + k * math.pi / 2
            rays.append((x, y, x + math.cos(ang) * a, y + math.sin(ang) * a))
    return over(strokes(rng, size, size, rays, MOON_FILL, width=size * 0.009, density=0.95, curl=0.2), out)


# The moon's paint: a pale, slightly warm moonlight, outlined in a soft warm grey (the chalky night pencil would vanish on it).
MOON_FILL = (238, 226, 192)
MOON_LINE = (132, 120, 108)


def cloud_mask(h, w, lumps):
    m = np.zeros((h, w), np.float32)
    for (cx, cy, r) in lumps:
        m = np.maximum(m, disc_mask(h, w, cx * w, cy * h, r * min(h, w)))
    return m


def paint_cloud(seed, dark):
    rng = np.random.default_rng(seed)
    h, w = 260, 420
    lumps = [(0.26, 0.64, 0.24), (0.45, 0.44, 0.32), (0.66, 0.52, 0.27), (0.5, 0.7, 0.22), (0.8, 0.68, 0.19)]
    fill = (168, 178, 200) if not dark else (104, 114, 140)
    return painted(rng, h, w, cloud_mask(h, w, lumps), fill, PENCIL_DARK if dark else PENCIL_LIGHT, density=0.95, pooling=0.4, ragged=0.08)


def paint_rain(seed, dark):
    rng = np.random.default_rng(seed)
    h, w = 220, 360
    color = (104, 122, 162) if not dark else (150, 164, 198)
    segs = []
    for k in range(7):
        x = w * (0.16 + k * 0.11) + rng.random() * 8
        y = h * (0.10 + (k % 3) * 0.10 + rng.random() * 0.05)
        length = h * (0.30 + rng.random() * 0.14)
        segs.append((x, y, x - length * 0.28, y + length))
    return strokes(rng, h, w, segs, color, width=4.5, density=0.9, curl=0.08)


def sky(seed, theme, weather):
    rng = np.random.default_rng(seed)
    h, w = SKY_SIZE
    t = theme
    if weather == "clear":
        top, bottom = t["lavender"], t["apricot"] if theme is LIGHT else mix(t["apricot"], t["lavender"], 0.35)
    elif weather == "cloudy":
        top, bottom = t["mist"], mix(t["apricot"], t["mist"], 0.5)
    else:
        top, bottom = mix(t["grayBlue"], t["mist"], 0.55), t["mist"]
    return wash(rng, h, w, top, bottom, t["paper"], horizon=0.75, streaks=0.10, blooms=3, strength=0.8 if theme is LIGHT else 0.55)


def hill(seed, theme):
    rng = np.random.default_rng(seed)
    h, w = HILL_SIZE
    t = theme
    deep = mix(t["sand"], t["ochre"], 0.45)
    out = wash(rng, h, w, t["sand"], deep, t["paper"], horizon=1.0, streaks=0.14, blooms=4, strength=0.9 if theme is LIGHT else 0.6)
    return out


# The ground shadow's sheet (px): a pool hanging under a level line `SHADOW_LINE` px from the sheet's top (the ground line; the
# few rows above it only feather the pool's upper edge). `WatercolorArt.Shadow` holds the same two numbers.
SHADOW_SIZE = (96, 384)
SHADOW_LINE = 8


def paint_shadow(hill_light):
    """The pool of darker ground pigment under the figure: a loaded brush stroke along the ground line, uneven, wet below.
    `hill_light`: the day's hill wash (h x w x 3, 0..255). Returns RGBA float (straight alpha): the colour to multiply the
    hill by, and how much of it.

    Everything comes from the wash itself, no random source:
    - the pigment is a band of the wash (twice the sheet's height, the wash's whole width, reduced to the sheet), glazed once
      more over itself by half and cooled a little with the sky's own lavender, as a painter mixes a shadow from the ground's
      colour and the sky's;
    - how deep the stroke hangs along its length follows the patch's pooling, so it is not a lens;
    - its lower edge is crisp where the patch's pigment pooled and soft where it bled, ragged by the patch's grain, with a
      broken darker rim where a wet edge dried; its ends taper to nothing."""
    h, w = SHADOW_SIZE
    hh = hill_light.shape[0]
    top = int(hh * 0.30)
    patch = np.clip(np.round(hill_light[top: top + 2 * h]), 0, 255).astype(np.uint8)   # a band across the whole wash
    patch = np.asarray(Image.fromarray(patch, mode="RGB").resize((w, h), Image.LANCZOS), np.float32)
    lum = patch.mean(axis=2)

    def unit(a):
        lo, hi = np.percentile(a, 2), np.percentile(a, 98)
        return np.clip((a - lo) / max(hi - lo, 1e-6), 0, 1)

    pooled = unit(blur(lum, 14) - blur(lum, 60))                # the wash's pooling
    grain = unit(lum - blur(lum, 2.0))                           # its granulation
    along = unit(blur(lum, 18).mean(axis=0, keepdims=True) - blur(lum, 70).mean(axis=0, keepdims=True))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x = (xx + 0.5) / w * 2 - 1
    y = yy - SHADOW_LINE
    room = h - SHADOW_LINE
    depth = room * 0.78 * np.clip(1 - np.abs(x) ** 2.0, 0, 1) ** 1.25 * (0.725 + 0.55 * along)
    feather = 1.2 + 5.0 * unit(blur(pooled, 8))
    edge = np.clip((depth - y + 0.30 * room * 0.35 * (0.6 * pooled + 0.4 * grain - 0.5)) / feather + 0.5, 0, 1)
    shape = edge * edge * (3 - 2 * edge)
    shape = shape * np.clip(y / 1.5 + 1.0, 0, 1) * np.clip(depth / 2.0, 0, 1)   # nothing above the line or past the ends
    fall = np.clip(1 - y / np.maximum(depth, 1.0), 0, 1)
    core = (0.45 + 0.55 * fall ** 0.8) * (0.6 + 0.4 * np.clip(1 - np.abs(x) ** 1.5, 0, 1))
    inner = np.clip(shape - blur(shape, 4.0), 0, 1)
    rim = inner / max(inner.max(), 1e-6) * np.clip(y / 5.0, 0, 1) * np.clip((pooled - 0.35) * 2.5, 0, 1)
    density = shape * 0.95 * core * (1 - 0.45 * (pooled - 0.5)) * (1 - 0.15 * (grain - 0.5)) + 0.35 * rim * shape
    pigment = patch / 255
    pigment = pigment * (0.5 + 0.5 * pigment)                    # the same pigment once more, by half
    lavender = np.array(LIGHT["lavender"], np.float32) / 255
    pigment = pigment * (0.65 + 0.35 * lavender)                 # cooled with the sky's violet
    return np.dstack([np.clip(pigment * 255, 0, 255), np.clip(density, 0, 1) * 255])


def write_art(folder, name, light, dark=None):
    light.save(folder / f"watercolor-{name}.png", optimize=True)
    if dark is not None:
        dark.save(folder / f"watercolor-{name}-dark.png", optimize=True)


def to_image(a, alpha=False):
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    return Image.fromarray(a, mode="RGBA" if alpha else "RGB")


def build(folder: Path) -> None:
    """Writes every piece of scene art into `folder`, replacing what is there."""
    folder.mkdir(parents=True, exist_ok=True)
    for stale in folder.glob("watercolor-*.png"):
        stale.unlink()

    for k, weather in enumerate(["clear", "cloudy", "rain"]):
        write_art(folder, f"sky-{weather}", to_image(sky(10 + k, LIGHT, weather)), to_image(sky(20 + k, DARK, weather)))
    hill_light = hill(30, LIGHT)
    write_art(folder, "hill", to_image(hill_light), to_image(hill(31, DARK)))
    write_art(folder, "sun", to_image(paint_sun(40, False), True), to_image(paint_sun(41, True), True))
    write_art(folder, "cloud", to_image(paint_cloud(50, False), True), to_image(paint_cloud(51, True), True))
    write_art(folder, "rain", to_image(paint_rain(60, False), True), to_image(paint_rain(61, True), True))
    write_art(folder, "moon", to_image(paint_moon(70), True))
    write_art(folder, "shadow", to_image(paint_shadow(hill_light), True))


def check(resources: Path) -> int:
    """Builds the art into a scratch folder and compares it byte for byte with the package's resources."""
    import tempfile

    with tempfile.TemporaryDirectory() as scratch:
        build(Path(scratch))
        made = {p.name: p.read_bytes() for p in sorted(Path(scratch).glob("watercolor-*.png"))}
    kept = {p.name: p.read_bytes() for p in sorted(resources.glob("watercolor-*.png"))}
    wrong = [name for name in sorted(set(made) | set(kept)) if made.get(name) != kept.get(name)]
    for name in wrong:
        state = "is not in the resources" if name not in kept else "is not written by this script" if name not in made else "differs"
        print(f"build_scene_art --check: {name} {state}")
    if wrong:
        print(f"build_scene_art --check: {len(wrong)} of {len(set(made) | set(kept))} files differ; run with --out {resources}")
        return 1
    print(f"build_scene_art --check: {len(made)} files ({sum(len(b) for b in made.values()):,} bytes) match")
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", help="the folder to write the art into (Sources/SceneRendering/Resources)")
    ap.add_argument("--check", action="store_true", help="compare the package's resources with what this script writes")
    args = ap.parse_args()
    if args.check:
        raise SystemExit(check(Path(__file__).resolve().parents[2] / "Sources" / "SceneRendering" / "Resources"))
    if not args.out:
        ap.error("--out or --check")
    build(Path(args.out))


if __name__ == "__main__":
    main()
