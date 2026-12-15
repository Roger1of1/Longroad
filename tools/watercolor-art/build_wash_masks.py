#!/usr/bin/env python3
"""The wash-edge masks that join Home's picture to the page (D-UI-14, variant P1 "painted on the page", 26 October 2026).

Usage (a Python with numpy and Pillow, as for build_scene_art.py; run with -I):
    python3 -I tools/watercolor-art/build_wash_masks.py [--out App/Assets.xcassets]
    python3 -I tools/watercolor-art/build_wash_masks.py --frame 386 204 --name card-wash   # another frame under another name

What it writes: two image sets in the app's asset catalog, each a white image whose alpha channel is the mask, at @2x
(772 x 856 px) and @3x (1158 x 1284 px) of the picture's 386 x 428 pt frame. The frame is (screen width - 16) wide at that
aspect on every iPhone, so one pair fits every device (`WashFrame` stretches them over the frame).
- wash-edge: where the wash is. A ragged edge about 9 pt inside the frame, crisp like a dried wash, a little lighter just inside
  it, with a faint bleed beyond it. `WashFrame` masks the picture with it.
- wash-rim: the darker line where the pigment pooled as the wash dried, a band 3.5 pt wide just inside the edge whose strength
  varies along it (peak alpha 0.6). `WashFrame` multiplies a warm grey through it.

`--frame` and `--name` make the same pair for another frame, in points, under another name (`<name>-edge`, `<name>-rim`). The
onboarding tour's example, 386 x 204 pt, had such a pair (`tour-wash`, 28 October 2026): stretched to that wide frame, Home's
pair would have squashed sides and a thin top and bottom. The example has had no wash edge since 23 November 2026 (U-10 of the
UI plan), and its pair left the asset catalog on 14 December 2026; Home's is the only one the app holds now. (The parts lab
keeps that pair's @2x images for its wide picture: examples/character-parts-lab/lab/backdrop/.)

A port of the mock-ups' docs/specs/ui-mocks/home-clarity/src/edges.py with the P1 parameters and seed 3, written in points and
scaled per output: the noise grids have the same size at both scales, so @3x is the @2x shape at 3x (only the 0.2-pt grain,
whose cell is rounded to whole pixels, differs), and @2x reproduces the mock's reference masks (home-clarity/assets/).
Everything is deterministic: the same numpy and Pillow give byte-identical PNGs. Run it again only when the parameters change.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]

# The picture's frame on a 402-pt screen (README "Building P1 in the app").
FRAME_PT = (386, 428)
SCALES = (2, 3)
SEED = 3

# P1's mask, in points (the mock's @2x pixels / 2).
INSET = 9.0            # mean distance of the edge from the frame
CELLS = (75.0, 20.0, 1.5)  # value-noise cells: the edge's slow undulation, its smaller wobble, the grain
AMPLITUDES = (8.0, 2.0, 0.2)
FEATHER = 0.6          # half-width of the edge's smoothstep
CORNER = 8.0           # smooth-minimum radius that rounds the corners
THIN_WIDTH = 13.0      # how far in from the edge the wash is lighter
THIN_AMOUNT = 0.12     # how much lighter at the edge
BLEED = 0.1            # peak alpha of the halo beyond the edge
BLEED_FADE = 3.0       # the halo's fade length
BLEED_CELL = 6.0       # the halo's breakup
RIM_WIDTH = 3.5        # the pooled band's width
RIM_ALPHA = 0.6        # its peak alpha
POOLING_CELL = 30.0    # how the pooling varies along the edge


def smooth_noise(w: int, h: int, cell: int, seed: int) -> np.ndarray:
    """Value noise in [-1, 1]: a coarse random grid resized with bicubic interpolation (as edges.py)."""
    rng = np.random.default_rng(seed)
    gw, gh = max(2, int(w / cell) + 3), max(2, int(h / cell) + 3)
    grid = rng.uniform(0, 255, (gh, gw)).astype(np.uint8)
    image = Image.fromarray(grid, "L").resize((gw * cell, gh * cell), Image.BICUBIC).crop((cell, cell, cell + w, cell + h))
    return np.asarray(image, dtype=np.float32) / 127.5 - 1.0


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def cell(points: float, scale: int) -> int:
    """A noise cell in whole pixels (at least one)."""
    return max(1, int(round(points * scale)))


def masks(scale: int, frame: tuple[int, int] = FRAME_PT) -> tuple[Image.Image, Image.Image]:
    """The edge and rim masks (8-bit alpha) of a `frame` in points, at `scale` pixels per point."""
    w, h = frame[0] * scale, frame[1] * scale
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    sides = np.stack([xx, w - 1 - xx, yy, h - 1 - yy])
    nearest = sides.min(0)
    corner = CORNER * scale
    distance = nearest - corner * np.log(np.exp(-(sides - nearest) / corner).sum(0))   # smooth minimum: rounded, uneven corners
    noise = sum(
        amplitude * scale * smooth_noise(w, h, cell(size, scale), SEED + index)
        for index, (amplitude, size) in enumerate(zip(AMPLITUDES, CELLS))
    )
    inside = distance - INSET * scale + noise                                             # > 0 inside the wash
    feather = FEATHER * scale
    core = smoothstep(-feather, feather, inside)
    vary = 0.5 + 0.5 * smooth_noise(w, h, cell(POOLING_CELL, scale), SEED + 7)          # pooling is uneven along the edge
    thin = 1 - THIN_AMOUNT * np.exp(-np.maximum(inside, 0) / (THIN_WIDTH * scale)) * (0.6 + 0.4 * vary)
    halo = BLEED * np.exp(np.minimum(inside, 0) / (BLEED_FADE * scale))
    halo = halo * (0.5 + 0.5 * smooth_noise(w, h, cell(BLEED_CELL, scale), SEED + 3)) * (inside < 0)
    edge = np.clip(np.maximum(core * thin, halo), 0, 1)
    rim_width = RIM_WIDTH * scale
    band = np.exp(-((inside - rim_width * 0.5) / rim_width) ** 2)
    rim = np.clip(band * RIM_ALPHA * (0.35 + 0.65 * vary), 0, 1) * core
    return gray(edge), gray(rim)


def gray(values: np.ndarray) -> Image.Image:
    return Image.fromarray((values * 255).astype(np.uint8), "L")


def alpha_png(mask: Image.Image) -> Image.Image:
    """A white RGBA image whose alpha is `mask`."""
    image = Image.new("RGBA", mask.size, (255, 255, 255, 0))
    image.putalpha(mask)
    return image


def write_image_set(catalog: Path, name: str, images: dict[int, Image.Image]) -> None:
    folder = catalog / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    entries = [{"idiom": "universal", "scale": "1x"}]
    for scale, image in sorted(images.items()):
        filename = f"{name}@{scale}x.png"
        alpha_png(image).save(folder / filename, optimize=True)
        entries.append({"filename": filename, "idiom": "universal", "scale": f"{scale}x"})
    contents = {"images": entries, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2, separators=(",", " : ")) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", type=Path, default=ROOT / "App" / "Assets.xcassets", help="the asset catalog to write into")
    parser.add_argument("--frame", type=int, nargs=2, default=list(FRAME_PT), metavar=("WIDTH", "HEIGHT"),
                        help="the picture's frame in points (default: Home's 386 x 428)")
    parser.add_argument("--name", default="wash", help="the image sets' name prefix (default: wash)")
    args = parser.parse_args()
    frame = (args.frame[0], args.frame[1])
    edges: dict[int, Image.Image] = {}
    rims: dict[int, Image.Image] = {}
    for scale in SCALES:
        edges[scale], rims[scale] = masks(scale, frame)
    write_image_set(args.out, f"{args.name}-edge", edges)
    write_image_set(args.out, f"{args.name}-rim", rims)
    scales = ", ".join(f"@{s}x" for s in SCALES)
    print(f"{args.name}-edge and {args.name}-rim, {frame[0]} x {frame[1]} pt, at {scales} -> {args.out}")


if __name__ == "__main__":
    main()
