#!/usr/bin/env python3
"""The recess that sinks Home's picture into the pad (D-UI-15 as revised by Roger on 27 October 2026): two static overlays.

Usage (a Python with numpy and Pillow, as for build_wash_masks.py; run with -I):
    python3 -I tools/watercolor-art/build_wash_recess.py [--params recess.json] [--out App/Assets.xcassets]

The picture has no rectangular well: the recess follows the painting's own ragged wash edge (`wash-edge`). With light from
the top left, the wash's top and leading walls throw a shadow onto the painting just inside them, and its lower and trailing
lip catches the light just outside. Both are drawn over the animated picture as pre-made images the size of the picture's
frame, so nothing blurs or redraws per frame:
- wash-recess-shadow: the inner shadow along the wash shape's top and left (a cast shadow plus a crisp edge shadow).
- wash-recess-lip: the lit lip just outside its lower right.
Each has a light and a dark appearance, at @2x and @3x of the 386 x 428 pt frame (the same pixel sizes as `wash-edge`, so
`HomePicture` stretches all of them over the frame alike).

These are placeholders, derived from `App/Assets.xcassets/wash-edge.imageset`. The colours, strengths, offsets and blurs are
the table below (points, at the frame's 386 x 428 pt); a designer's table in the same shape (`--params`, a JSON object with
any of these keys) replaces them, and their finished art replaces the images outright. Deterministic: the same numpy and
Pillow give byte-identical PNGs.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SCALES = (2, 3)
SOURCE = "wash-edge"

# Placeholder values (the yellow-pad v2 mock's well, applied to the wash shape). Points; colours as 0-255 RGB.
PARAMS = {
    # The walls' cast shadow: the outside of the wash shape moved down and right by (dx, dy), blurred by sigma.
    "cast": {"dx": 2.0, "dy": 3.2, "sigma": 5.0},
    # A crisp shadow right at the edge, mixed in at `weight`.
    "edge": {"dx": 0.4, "dy": 0.7, "sigma": 0.7, "weight": 0.6},
    # The lit lip: the band just outside the lower and trailing edge, `width` wide, softened by sigma.
    "lip": {"width": 1.3, "sigma": 0.5},
    # Per appearance: the shadow's colour and its strongest alpha, the lip's colour and alpha.
    "light": {"shadow": [96, 70, 28], "shadowAlpha": 0.39, "lip": [255, 255, 255], "lipAlpha": 0.9},
    "dark": {"shadow": [0, 0, 0], "shadowAlpha": 0.55, "lip": [255, 238, 205], "lipAlpha": 0.11},
}


def merged(params: dict, update: dict) -> dict:
    out = json.loads(json.dumps(params))
    for key, value in update.items():
        if isinstance(value, dict) and isinstance(out.get(key), dict):
            out[key].update(value)
        else:
            out[key] = value
    return out


def load_mask(catalog: Path, scale: int) -> np.ndarray:
    """The wash shape at this scale: 1 inside the wash, 0 outside."""
    image = Image.open(catalog / f"{SOURCE}.imageset" / f"{SOURCE}@{scale}x.png").convert("RGBA")
    return np.asarray(image.getchannel("A"), dtype=np.float32) / 255.0


def shifted(values: np.ndarray, dx: float, dy: float, fill: float) -> np.ndarray:
    """`values` moved right by dx and down by dy pixels (bilinear), with `fill` where nothing moved in."""
    image = Image.fromarray(values.astype(np.float32), "F")
    moved = image.transform(image.size, Image.AFFINE, (1, 0, -dx, 0, 1, -dy), resample=Image.BILINEAR, fillcolor=fill)
    return np.asarray(moved, dtype=np.float32)


def blurred(values: np.ndarray, sigma: float) -> np.ndarray:
    if sigma <= 0:
        return values
    image = Image.fromarray(np.clip(values * 255.0, 0, 255).astype(np.uint8), "L")
    return np.asarray(image.filter(ImageFilter.GaussianBlur(sigma)), dtype=np.float32) / 255.0


def recess(inside: np.ndarray, scale: int, params: dict) -> tuple[np.ndarray, np.ndarray]:
    """The shadow's and the lip's strength (0-1) for a wash shape at `scale` pixels per point."""
    outside = 1.0 - inside
    cast, edge, lip = params["cast"], params["edge"], params["lip"]
    thrown = blurred(shifted(outside, cast["dx"] * scale, cast["dy"] * scale, 1.0), cast["sigma"] * scale)
    crisp = blurred(shifted(outside, edge["dx"] * scale, edge["dy"] * scale, 1.0), edge["sigma"] * scale) * edge["weight"]
    shadow = inside * (1.0 - (1.0 - thrown) * (1.0 - crisp))
    reach = lip["width"] * scale
    band = outside * shifted(inside, reach, reach, 0.0)
    return np.clip(shadow, 0, 1), np.clip(blurred(band, lip["sigma"] * scale), 0, 1)


def tinted(strength: np.ndarray, rgb: list[int], alpha: float) -> Image.Image:
    height, width = strength.shape
    pixels = np.zeros((height, width, 4), dtype=np.uint8)
    pixels[..., 0], pixels[..., 1], pixels[..., 2] = rgb
    pixels[..., 3] = np.clip(np.rint(strength * alpha * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(pixels, "RGBA")


def write_image_set(catalog: Path, name: str, images: dict[tuple[int, str], Image.Image]) -> None:
    """An image set with a light (any) and a dark appearance per scale."""
    folder = catalog / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    dark = [{"appearance": "luminosity", "value": "dark"}]
    entries: list[dict] = [{"idiom": "universal", "scale": "1x"}, {"appearances": dark, "idiom": "universal", "scale": "1x"}]
    for scale in SCALES:
        for appearance in ("light", "dark"):
            suffix = "" if appearance == "light" else "-dark"
            filename = f"{name}{suffix}@{scale}x.png"
            images[(scale, appearance)].save(folder / filename, optimize=True)
            entry: dict = {"filename": filename, "idiom": "universal", "scale": f"{scale}x"}
            if appearance == "dark":
                entry = {"appearances": dark, **entry}
            entries.append(entry)
    contents = {"images": entries, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2, separators=(",", " : ")) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--params", type=Path, help="a JSON table overriding the placeholder values (same keys)")
    parser.add_argument("--out", type=Path, default=ROOT / "App" / "Assets.xcassets", help="the asset catalog to read and write")
    args = parser.parse_args()
    params = merged(PARAMS, json.loads(args.params.read_text()) if args.params else {})
    shadows: dict[tuple[int, str], Image.Image] = {}
    lips: dict[tuple[int, str], Image.Image] = {}
    for scale in SCALES:
        shadow, lip = recess(load_mask(args.out, scale), scale, params)
        for appearance in ("light", "dark"):
            look = params[appearance]
            shadows[(scale, appearance)] = tinted(shadow, look["shadow"], look["shadowAlpha"])
            lips[(scale, appearance)] = tinted(lip, look["lip"], look["lipAlpha"])
    write_image_set(args.out, "wash-recess-shadow", shadows)
    write_image_set(args.out, "wash-recess-lip", lips)
    print(f"wash-recess-shadow and wash-recess-lip, light and dark, at {', '.join(f'@{s}x' for s in SCALES)} -> {args.out}")


if __name__ == "__main__":
    main()
