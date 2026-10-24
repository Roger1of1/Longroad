#!/usr/bin/env python3
"""Watercolor scene art for the picture (D-UI-13, 24 October 2026): the figure from the illustrator's PSD, and the sky, hill,
sun, cloud and rain painted procedurally in the same watercolor manner until the illustrator paints them.

Usage (a Python with numpy, Pillow and psd-tools; run with -I, the PSD stays outside the repository):
    python3 -I tools/watercolor-art/build_scene_art.py --psd /path/to/figure.psd --out Sources/SceneRendering/Resources

What it writes: loose PNGs `watercolor-<name>.png` (and `watercolor-<name>-dark.png` where the dark theme differs), the
SceneRendering package's resources, read through `Bundle.module` by `WatercolorArt` (so the app, the widget and
`swift test` all draw the same art):
- figure-legs, figure-torso, figure-head, figure-scarf-tail, figure-scarf-collar: the PSD's visible layers in five groups,
  cropped to one shared frame (the figure's), at half the PSD's size. The renderer stacks them in this order; everything
  above the legs bends forward at the hip (the spine axis), the head turns about the neck (spirit) and the scarf's tail sways
  about its knot. `figure.json` beside this script records the frame, each piece's box and the feet; the pivots are read off
  the pieces and kept in `WatercolorArt.swift`, to be checked by eye when the art changes.
- sky-clear, sky-cloudy, sky-rain (light and dark), hill (light and dark), sun, cloud, rain (light and dark).

Everything is deterministic (fixed seeds): the same PSD gives byte-identical PNGs.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent

# Scene tokens (Sources/SceneRendering/SceneTheme.swift), 0-255.
LIGHT = dict(paper=(247, 244, 238), apricot=(242, 214, 190), lavender=(201, 207, 230), mist=(221, 227, 236),
             grayBlue=(111, 127, 166), sand=(217, 185, 138), ochre=(185, 138, 78), ink=(63, 71, 86))
DARK = dict(paper=(23, 27, 38), apricot=(107, 84, 51), lavender=(35, 42, 64), mist=(46, 53, 70),
            grayBlue=(131, 145, 184), sand=(74, 61, 44), ochre=(176, 138, 85), ink=(236, 230, 218))

# The illustrator's file of 24 October 2026: visible layers bottom to top, after the white background. Groups of the figure.
FIGURE_GROUPS = {
    # far shin, far thigh, near shin, near thigh, near shoe, far shoe
    "legs": [1, 2, 3, 4, 5, 6],
    # neck, near hand, far hand, far upper arm, far forearm, coat, near upper arm, near forearm (the file's order: the far arm
    # under the coat, the near arm over it)
    "torso": [0, 7, 8, 9, 10, 11, 12, 13],
    "head": [14],
    "scarf-tail": [15],
    "scarf-collar": [16],
}
FIGURE_LAYER_COUNT = 17
FIGURE_SCALE = 0.5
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


# --- the figure ---------------------------------------------------------------------------------------------------------------

def figure_pieces(psd_path):
    from psd_tools import PSDImage

    psd = PSDImage.open(psd_path)
    layers = [layer for layer in psd if layer.visible][1:]
    if len(layers) != FIGURE_LAYER_COUNT:
        raise SystemExit(f"expected {FIGURE_LAYER_COUNT} visible figure layers after the background, found {len(layers)}")
    full = (0, 0, psd.width, psd.height)
    pieces = {}
    for name, indices in FIGURE_GROUPS.items():
        sheet = Image.new("RGBA", (psd.width, psd.height), (0, 0, 0, 0))
        for i in indices:
            sheet.alpha_composite(strip_specks(layers[i].composite(viewport=full).convert("RGBA")))
        pieces[name] = sheet
    # One frame for all pieces: their union, without stray specks (anything under 40 alpha or outside the main body).
    union = None
    for sheet in pieces.values():
        box = sheet.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox()
        union = box if union is None else (min(union[0], box[0]), min(union[1], box[1]), max(union[2], box[2]), max(union[3], box[3]))
    return pieces, union


def strip_specks(sheet):
    """Clears ink outside the piece's main body: columns and rows of ink split into clusters wherever 40 px pass without ink,
    and only the heaviest cluster each way is kept (the 24 October file has a stray dot far right of the coat)."""
    alpha = np.asarray(sheet.split()[3], np.uint8).copy()
    ink = alpha > 40

    def main_run(profile):
        idx = np.where(profile > 0)[0]
        if len(idx) == 0:
            return None
        clusters, start = [], idx[0]
        for a, b in zip(idx[:-1], idx[1:]):
            if b - a > 40:
                clusters.append((start, a))
                start = b
        clusters.append((start, idx[-1]))
        return max(clusters, key=lambda c: profile[c[0]:c[1] + 1].sum())

    cols = main_run(ink.sum(axis=0))
    rows = main_run(ink.sum(axis=1))
    if cols is None or rows is None:
        return sheet
    keep = np.zeros_like(alpha)
    keep[rows[0]:rows[1] + 1, cols[0]:cols[1] + 1] = 1
    rgba = np.asarray(sheet, np.uint8).copy()
    rgba[..., 3] = alpha * keep
    return Image.fromarray(rgba, mode="RGBA")


def lowest_ink(alpha, x0, x1):
    """The bottom of the ink between columns x0 and x1: [mean x, y just below it], in the figure's pixels."""
    for y in range(alpha.shape[0] - 1, -1, -1):
        xs = np.where(alpha[y, x0:x1] > 40)[0]
        if len(xs):
            return [round(float(x0 + xs.mean()), 1), y + 1]
    return None


def write_art(folder, name, light, dark=None):
    light.save(folder / f"watercolor-{name}.png", optimize=True)
    if dark is not None:
        dark.save(folder / f"watercolor-{name}-dark.png", optimize=True)


def to_image(a, alpha=False):
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    return Image.fromarray(a, mode="RGBA" if alpha else "RGB")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--psd", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    folder = Path(args.out)
    folder.mkdir(parents=True, exist_ok=True)
    for stale in folder.glob("watercolor-*.png"):
        stale.unlink()

    for k, weather in enumerate(["clear", "cloudy", "rain"]):
        write_art(folder, f"sky-{weather}", to_image(sky(10 + k, LIGHT, weather)), to_image(sky(20 + k, DARK, weather)))
    write_art(folder, "hill", to_image(hill(30, LIGHT)), to_image(hill(31, DARK)))
    write_art(folder, "sun", to_image(paint_sun(40, False), True), to_image(paint_sun(41, True), True))
    write_art(folder, "cloud", to_image(paint_cloud(50, False), True), to_image(paint_cloud(51, True), True))
    write_art(folder, "rain", to_image(paint_rain(60, False), True), to_image(paint_rain(61, True), True))

    pieces, frame = figure_pieces(args.psd)
    fw, fh = frame[2] - frame[0], frame[3] - frame[1]
    size = (round(fw * FIGURE_SCALE), round(fh * FIGURE_SCALE))
    record = {"source": Path(args.psd).name, "scale": FIGURE_SCALE, "frame": list(frame), "size": list(size), "pieces": {}}
    for name, sheet in pieces.items():
        piece = sheet.crop(frame).resize(size, Image.LANCZOS)
        write_art(folder, f"figure-{name}", piece)
        box = piece.split()[3].point(lambda v: 255 if v > 40 else 0).getbbox()
        record["pieces"][name] = list(box) if box else None
    legs = np.asarray(pieces["legs"].crop(frame).resize(size, Image.LANCZOS).split()[3])
    record["feet"] = {"back": lowest_ink(legs, 0, size[0] // 3), "front": lowest_ink(legs, size[0] // 2, size[0])}
    (HERE / "figure.json").write_text(json.dumps(record, indent=2) + "\n")
    print("figure frame", frame, "->", size)


if __name__ == "__main__":
    main()
