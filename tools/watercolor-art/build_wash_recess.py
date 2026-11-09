#!/usr/bin/env python3
"""The recess that sinks Home's picture into the pad (D-UI-15 v3, 27 October 2026): two static alpha masks.

Usage (a Python with numpy and Pillow, as for build_wash_masks.py; run with -I):
    python3 -I tools/watercolor-art/build_wash_recess.py [--params recess.json] [--out App/Assets.xcassets]
    python3 -I tools/watercolor-art/build_wash_recess.py --name tour-wash   # the onboarding tour's example, from tour-wash-edge

The picture has no rectangular well: the recess follows the painting's own ragged wash edge (`wash-edge`), as if the paper
had been dug out along it. With light from the top left, the shadow falls inside the shape along its top and left, and a lit
lip sits just outside its lower and right edges. Both are drawn over the animated picture as pre-made images the size of the
picture's frame, so nothing blurs or redraws per frame:
- wash-recess-shadow: the shadow, a cast shadow plus a crisp edge shadow, each directional.
- wash-recess-lip: the lit lip.
Both are alpha masks (white with alpha), template images tinted by the `recess-shadow` and `recess-lip` colour tokens, with a
light and a dark appearance (the night shadow is softer), at @2x and @3x of the 386 x 428 pt frame (the same pixel sizes as
`wash-edge`, so `WashFrame` stretches all of them over the frame alike). `--name` reads `<name>-edge` and writes
`<name>-recess-shadow` and `<name>-recess-lip` instead: another frame's masks (build_wash_masks.py `--frame` and `--name`).

A port of the designer's docs/specs/ui-mocks/yellow-pad/src/depth.py (`recess`), with its parameters (`RECESS` below), run at
each scale from the matching `wash-edge` image: at @2x the light masks reproduce the mock's assets/wash-recess-*@2x.png pixel
for pixel. Since D-UI-17 (9 November 2026) the dark shadow adds `soft`, an all-round soft inner edge (sigma and weight in pt):
the picture is lit by the time of day, so by day a bright painting sits in the night pad, and its wash now fades into the pad's
shadow on every side instead of ending in a hard bright line along its lower and right edges (docs/specs/ui-mocks/sky/).
`--params` takes a JSON table in the same shape (any of the keys) to retune it. Deterministic: the same numpy and Pillow give
byte-identical PNGs.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SCALES = (2, 3)

# depth.py's RECESS (yellow-pad v3): cast and edge are (dx, dy, sigma, weight) in pt; lip is its width, lip_soft its softness.
# The dark appearance's `soft` (D-UI-17): the all-round inner edge, (sigma, weight); 8 pt at 0.6 chosen from 5/0.45, 8/0.6 and
# 12/0.7 on the side-by-side renders (the first left the lower edge hard, the last read as a vignette on the night picture).
RECESS = {
    "light": {"cast": [2.0, 3.0, 4.5, 0.85], "edge": [0.5, 0.8, 0.8, 0.6], "lip": 1.3, "lip_soft": 0.4},
    "dark": {"cast": [2.2, 3.4, 6.0, 0.85], "edge": [0.5, 0.8, 1.0, 0.6], "lip": 1.1, "lip_soft": 0.5, "soft": [8.0, 0.6]},
}


def blur(a: np.ndarray, sigma_px: float) -> np.ndarray:
    """Separable Gaussian blur (standard deviation in pixels), edges padded with their nearest value (depth.py's)."""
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


def shift(a: np.ndarray, dx_px: float, dy_px: float, fill: float) -> np.ndarray:
    """Shift by whole pixels (dx, dy rounded), padding with `fill` (depth.py's)."""
    dx, dy = int(round(dx_px)), int(round(dy_px))
    out = np.full_like(a, fill)
    h, w = a.shape
    xs, xd = (0, dx) if dx >= 0 else (-dx, 0)
    ys, yd = (0, dy) if dy >= 0 else (-dy, 0)
    out[yd:h - ys if ys else h, xd:w - xs if xs else w] = a[ys:h - yd if yd else h, xs:w - xd if xd else w]
    return out


def alpha_png(a: np.ndarray) -> Image.Image:
    image = Image.new("RGBA", (a.shape[1], a.shape[0]), (255, 255, 255, 0))
    image.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8), "L"))
    return image


def directional(outside: np.ndarray, inside: np.ndarray, dx: float, dy: float, sigma: float, scale: int) -> np.ndarray:
    """Shadow cast into `inside` by walls facing away from a light at the top left: the blurred outside shifted toward the
    light's direction minus the blurred outside in place, so the lit lower and right edges stay clear. Normalised to 1."""
    d = blur(shift(outside, dx * scale, dy * scale, 1.0), sigma * scale) - blur(outside, sigma * scale)
    d = np.clip(d, 0, None) * inside
    return d / max(1e-6, float(d.max()))


def recess(edge_png: Path, params: dict, scale: int) -> tuple[Image.Image, Image.Image]:
    a = np.asarray(Image.open(edge_png).convert("RGBA"))[:, :, 3].astype(np.float32) / 255
    t = np.clip((a - 0.35) / 0.3, 0, 1)
    inside = t * t * (3 - 2 * t)          # the wash's edge without its faint bleed halo
    outside = 1 - inside
    dx, dy, sigma, weight = params["cast"]
    cast = directional(outside, inside, dx, dy, sigma, scale) * weight
    dx, dy, sigma, weight = params["edge"]
    edge = directional(outside, inside, dx, dy, sigma, scale) * weight
    shadow = 1 - (1 - cast) * (1 - edge)
    if "soft" in params:
        # An all-round soft inner edge (the dark appearance, D-UI-17): the picture's light follows the time of day, so by day a
        # bright painting sits in the night pad; its wash fades into the pad's shadow on every side, not only the walls facing
        # away from the light, so its lower and right edges are not a hard bright line.
        sigma, weight = params["soft"]
        soft = np.clip(blur(outside, sigma * scale) * inside, 0, None)
        soft = soft / max(1e-6, float(soft.max())) * weight
        shadow = 1 - (1 - shadow) * (1 - soft)
    lip = np.clip(shift(inside, params["lip"] * scale, params["lip"] * scale, 0.0) - inside, 0, 1)
    lip = blur(lip, params["lip_soft"] * scale)
    lip = lip / max(1e-6, float(lip.max()))
    return alpha_png(shadow), alpha_png(lip)


def write_image_set(catalog: Path, name: str, images: dict[tuple[int, str], Image.Image]) -> None:
    """A template image set with a light (any) and a dark appearance per scale."""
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
    contents = {"images": entries, "info": {"author": "xcode", "version": 1},
                "properties": {"template-rendering-intent": "template"}}
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2, separators=(",", " : ")) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--params", type=Path, help="a JSON table overriding RECESS (same shape)")
    parser.add_argument("--out", type=Path, default=ROOT / "App" / "Assets.xcassets", help="the asset catalog to read and write")
    parser.add_argument("--name", default="wash", help="the image sets' name prefix: reads <name>-edge (default: wash)")
    args = parser.parse_args()
    source = f"{args.name}-edge"
    params = json.loads(json.dumps(RECESS))
    if args.params:
        for appearance, values in json.loads(args.params.read_text()).items():
            params[appearance].update(values)
    shadows: dict[tuple[int, str], Image.Image] = {}
    lips: dict[tuple[int, str], Image.Image] = {}
    for scale in SCALES:
        edge_png = args.out / f"{source}.imageset" / f"{source}@{scale}x.png"
        for appearance in ("light", "dark"):
            shadows[(scale, appearance)], lips[(scale, appearance)] = recess(edge_png, params[appearance], scale)
    write_image_set(args.out, f"{args.name}-recess-shadow", shadows)
    write_image_set(args.out, f"{args.name}-recess-lip", lips)
    scales = ", ".join(f"@{s}x" for s in SCALES)
    print(f"{args.name}-recess-shadow and {args.name}-recess-lip, light and dark, at {scales} -> {args.out}")


if __name__ == "__main__":
    main()
