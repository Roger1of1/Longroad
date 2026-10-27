#!/usr/bin/env python3
"""The aged pad's static art (D-UI-15 v3, 27 October 2026): the cards' ambient shadow and the paper grain.

Usage (a Python with numpy and Pillow, as for build_wash_masks.py; run with -I):
    python3 -I tools/watercolor-art/build_paper_art.py [--out App/Assets.xcassets]

What it writes, each at @2x and @3x with a light and a dark appearance, so the app never blurs or filters at run time:
- piece-ambient: the wide, soft shadow under a card, a rounded rectangle (the cards' 16-pt corners) blurred once, as a
  9-slice: corners stay put, edges and middle stretch, so one small image fits a card of any size. An alpha mask (template),
  tinted by the `piece-ambient` token. Its geometry (side, cap and margin, printed by this script) is `NotebookPieceStyle`'s.
- paper-grain: a seamless 240-pt tile of very faint mottling, fine grain and a few fibres, tiled over the pad (never the
  cards). Each pixel carries its own colour: warm brown where the paper is darker, warm white where it is lighter, at a few
  percent alpha.

Ports of the designer's docs/specs/ui-mocks/yellow-pad/src/depth.py (`ambient`) and src/paper.py (`tile`), with their
parameters: at @2x they reproduce the mock's assets/piece-ambient-*@2x.png and paper-grain-*@2x.png pixel for pixel. At @3x the
ambient shadow is the same shape at the finer scale; the grain is a new tile with the same features in points (its noise is
drawn at the tile's pixel size). Deterministic: the same numpy and Pillow give byte-identical PNGs.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SCALES = (2, 3)

# depth.py's AMBIENT: sigma is the Gaussian standard deviation, pt; core the uniform part kept in the caps; radius the corners.
AMBIENT = {
    "light": {"sigma": 7.0, "core": 24.0, "radius": 16.0},
    "dark": {"sigma": 10.0, "core": 24.0, "radius": 16.0},
}
# paper.py's TILE (pt) and GRAIN: (darker colour, lighter colour, mottle alpha, grain alpha, fibre alpha), and its seed.
TILE = 240
GRAIN = {
    "light": ((112, 86, 48), (255, 250, 236), 0.035, 0.025, 0.05),
    "dark": ((0, 0, 0), (255, 232, 196), 0.06, 0.035, 0.05),
}
GRAIN_SEED = 17


# ---------------------------------------------------------------- the ambient shadow (depth.py)

def rrect_inside(w_px: int, h_px: int, x0: float, y0: float, x1: float, y1: float, r: float) -> np.ndarray:
    """Anti-aliased coverage of a rounded rectangle (pixels), 1 inside."""
    yy, xx = np.mgrid[0:h_px, 0:w_px].astype(np.float32) + 0.5
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    qx, qy = np.abs(xx - cx) - hx, np.abs(yy - cy) - hy
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    return np.clip(0.5 - d, 0, 1)


def blur(a: np.ndarray, sigma_px: float) -> np.ndarray:
    """Separable Gaussian blur (standard deviation in pixels), edges padded with their nearest value."""
    if sigma_px <= 0:
        return a
    r = int(np.ceil(3.5 * sigma_px))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma_px) ** 2)
    k /= k.sum()
    p = np.pad(a, ((r, r), (0, 0)), mode="edge")
    a = sum(k[i] * p[i:i + a.shape[0], :] for i in range(2 * r + 1))
    p = np.pad(a, ((0, 0), (r, r)), mode="edge")
    return sum(k[i] * p[:, i:i + a.shape[1]] for i in range(2 * r + 1))


def alpha_png(a: np.ndarray) -> Image.Image:
    image = Image.new("RGBA", (a.shape[1], a.shape[0]), (255, 255, 255, 0))
    image.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8), "L"))
    return image


def ambient(theme: str, scale: int) -> tuple[Image.Image, dict]:
    p = AMBIENT[theme]
    m = 3 * p["sigma"]                    # blur margin
    side = 2 * (m + p["core"]) + 2        # 2 pt of uniform middle to stretch
    n = int(round(side * scale))
    a = rrect_inside(n, n, m * scale, m * scale, n - m * scale, n - m * scale, p["radius"] * scale)
    a = blur(a, p["sigma"] * scale)
    return alpha_png(a), {"side_pt": side, "cap_pt": m + p["core"], "margin_pt": m}


# ---------------------------------------------------------------- the paper grain (paper.py)

def periodic_noise(n: int, feature_px: float, rng: np.random.Generator) -> np.ndarray:
    """Seamless noise in [-1, 1] with features around `feature_px`: white noise low-passed in the Fourier domain."""
    w = rng.standard_normal((n, n))
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    f = np.hypot(fx, fy)
    g = np.exp(-0.5 * (f * feature_px) ** 2)
    v = np.real(np.fft.ifft2(np.fft.fft2(w) * g))
    return v / max(1e-6, np.abs(v).max())


def fibres(n: int, count: int, rng: np.random.Generator, scale: int) -> np.ndarray:
    """Short, thin, gently curved fibres, drawn on a 3 x 3 canvas and folded back so the tile wraps."""
    big = Image.new("F", (3 * n, 3 * n), 0.0)
    d = ImageDraw.Draw(big)
    for _ in range(count):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        length = rng.uniform(6, 22) * scale
        a = rng.uniform(0, math.pi)
        bend = rng.uniform(-0.04, 0.04)
        sign = 1.0 if rng.random() < 0.6 else -1.0          # most fibres darker, some lighter
        pts = []
        for i in range(12):
            t = i / 11
            ang = a + bend * (t - 0.5) * 12
            pts.append((n + x + math.cos(ang) * length * (t - 0.5), n + y + math.sin(ang) * length * (t - 0.5)))
        d.line(pts, fill=sign, width=1)
    a = np.asarray(big, dtype=np.float32)
    out = np.zeros((n, n), np.float32)
    for j in range(3):
        for i in range(3):
            out += a[j * n:(j + 1) * n, i * n:(i + 1) * n]
    return np.clip(out, -1, 1)


def grain(theme: str, scale: int) -> Image.Image:
    dark_c, light_c, a_m, a_g, a_f = GRAIN[theme]
    n = TILE * scale
    rng = np.random.default_rng(GRAIN_SEED)
    v = (a_m * (0.6 * periodic_noise(n, 70 * scale, rng) + 0.4 * periodic_noise(n, 22 * scale, rng))
         + a_g * periodic_noise(n, 0.9 * scale, rng) + a_f * fibres(n, 70, rng, scale))
    rgba = np.zeros((n, n, 4), np.float32)
    pos = v >= 0
    rgba[pos, :3] = dark_c
    rgba[~pos, :3] = light_c
    rgba[:, :, 3] = np.clip(np.abs(v), 0, 1) * 255
    return Image.fromarray(rgba.round().astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- the asset catalog

def write_image_set(catalog: Path, name: str, images: dict[tuple[int, str], Image.Image], template: bool) -> None:
    """An image set with a light (any) and a dark appearance per scale."""
    folder = catalog / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    for stale in folder.glob("*.png"):
        stale.unlink()
    dark = [{"appearance": "luminosity", "value": "dark"}]
    entries: list[dict] = [{"idiom": "universal", "scale": "1x"}, {"appearances": dark, "idiom": "universal", "scale": "1x"}]
    for scale in SCALES:
        for appearance in ("light", "dark"):
            filename = f"{name}-{appearance}@{scale}x.png"
            images[(scale, appearance)].save(folder / filename, optimize=True)
            entry: dict = {"filename": filename, "idiom": "universal", "scale": f"{scale}x"}
            if appearance == "dark":
                entry = {"appearances": dark, **entry}
            entries.append(entry)
    contents: dict = {"images": entries, "info": {"author": "xcode", "version": 1}}
    if template:
        contents["properties"] = {"template-rendering-intent": "template"}
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2, separators=(",", " : ")) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", type=Path, default=ROOT / "App" / "Assets.xcassets", help="the asset catalog to write into")
    args = parser.parse_args()
    shadows: dict[tuple[int, str], Image.Image] = {}
    tiles: dict[tuple[int, str], Image.Image] = {}
    geometry: dict[str, dict] = {}
    for scale in SCALES:
        for appearance in ("light", "dark"):
            shadows[(scale, appearance)], geometry[appearance] = ambient(appearance, scale)
            tiles[(scale, appearance)] = grain(appearance, scale)
    write_image_set(args.out, "piece-ambient", shadows, template=True)
    write_image_set(args.out, "paper-grain", tiles, template=False)
    print(f"piece-ambient and paper-grain, light and dark, at {', '.join(f'@{s}x' for s in SCALES)} -> {args.out}")
    for appearance, info in geometry.items():
        print(f"piece-ambient {appearance}: {info} (NotebookPieceStyle.Ambient)")


if __name__ == "__main__":
    main()
