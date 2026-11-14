#!/usr/bin/env python3
"""Lift the near arm's shadow out of the child's coat (14 November 2026), from the illustrator's own paint. INTERIM art.

    python3 -I tools/watercolor-art/fill_coat_shadow.py             # report: what is lifted, from art/original/torso.png
    python3 -I tools/watercolor-art/fill_coat_shadow.py OUT.png     # also write the repaired part (lab resolution) to OUT.png
    python3 -I tools/watercolor-art/fill_coat_shadow.py --compare OUT.png   # before | after, side by side, on paper

Roger, 14 November 2026, on the moving figure: "主要是你要修补（隐去）一些根据特定动作儿发生的细节" (repair or hide the details that
particular actions bring out). One is in the art. In her drawing the near arm hangs over the child's coat, and she painted the arm's
shadow into the coat itself: a darker wash on its front half, about the middle of its height (the reference figure's `torso`, 257 x 516
PSD px). In the app the arm moves. Wherever it leaves that place the shadow stays behind and reads as a stain: the walk's back swing,
the run, and the whole time the figure sits, when it lies in the open under the horizontal sleeve (resting, reading).

What this does, on her pixels only (NumPy only; no model of any kind and no new painting: D-UI-2, D-UI-13):
  1. the coat's wash: her coat is one flat fill (the same RGB on 98 % of the pixels in a clean patch), so the coat's colour is the
     most common colour of the part's interior: found, not chosen;
  2. the shadow: inside the part, each pixel's colour (a small blur, SIGMA_SEE) is compared with that wash; the shadow is where it is
     darker by more than SEE_FROM of the wash's brightness (all of it from SEE_FULL), grown by GROW px and feathered by FEATHER px
     so that none of its soft edge is left over;
  3. the fill: the pixel becomes that wash. This is her own paint, and it is how the rest of her coat looks, grain included: the coat's
     clean half has none to carry over, so a texture put back into the fill would be invented, not hers;
  4. her pencil outline and the part's edge are kept: the outer RIM px are not replaced. Where the shadow reaches the edge, the outline
     pixel there is darker than the outline of the clean coat by the shadow's share, so it is divided by the shadow's ratio (her
     outline's own darkness is kept; the shadow's tint is taken out), the ratio read from the interior just inside it;
  5. the alpha of every pixel is untouched, so everything that reads the part's shape (the rig's paint masks, the strips and the pose
     digests, the seams) is unchanged.

Not touched: the coat's other tones. The wash is flat in her art, so after this the coat is evenly painted, and her sleeve and
the parts over the coat give it its form, as the walk's clean frames already show.

The arm's own shadow on the coat is something she may want back as its own layer, under the arm, drawn only while the arm is over it:
docs/ui-artist/parts-v2-spec.md, "Coat painted under the arm". Until she paints it, this repaired part ships (interim):
tools/watercolor-art/build_figure_parts.py applies `repair` to the reference figure's `torso` when it builds the app's part image
(the lab's art/torso.png and art/original/torso.png stay hers, untouched), and records it under `interim` in figure-parts.json.

Deterministic: the same part gives the same pixels. Build-time only.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ORIGINAL = ROOT / "examples" / "character-parts-lab" / "art" / "original" / "torso.png"

RIM = 4            # px of the part's edge that hold her outline: kept, only un-tinted
SIGMA_SEE = 1.2    # blur before comparing the colour with the wash
SEE_FROM = 0.015   # darker than the wash by this share of its brightness: the start of the shadow
SEE_FULL = 0.04    # ... all of it from here
GROW = 2           # the shadow's mask is grown by this many px (its feathered edge is darker than the wash by less than SEE_FROM)
FEATHER = 1.0      # then softened by this sigma, so the fill meets her paint without a step
SIGMA_EDGE = 4.0   # the shadow's ratio read from the interior just inside the edge, blurred along it

INTERIM = {
    "torso": {
        "from": "the illustrator's torso with the near arm's baked shadow lifted out of the coat (tools/watercolor-art/fill_coat_shadow.py)",
        "replacedBy": "the coat painted evenly under the arm, the arm's shadow as its own layer (docs/ui-artist/parts-v2-spec.md)",
    },
}


def gaussian(a: np.ndarray, sigma: float) -> np.ndarray:
    """Separable Gaussian blur of a 2-D or H x W x C array, edges by reflection (float64)."""
    radius = max(1, int(np.ceil(sigma * 3)))
    x = np.arange(-radius, radius + 1)
    k = np.exp(-(x * x) / (2 * sigma * sigma))
    k /= k.sum()
    out = np.asarray(a, np.float64)
    for axis in (0, 1):
        pad = [(0, 0)] * out.ndim
        pad[axis] = (radius, radius)
        p = np.pad(out, pad, mode="reflect")
        acc = np.zeros_like(out)
        n = out.shape[axis]
        for i, w in enumerate(k):
            acc += w * np.take(p, np.arange(i, i + n), axis=axis)
        out = acc
    return out


def grow(mask: np.ndarray, steps: int) -> np.ndarray:
    out = mask.copy()
    for _ in range(steps):
        p = np.pad(out, 1)
        out = (p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
               | p[:-2, :-2] | p[:-2, 2:] | p[2:, :-2] | p[2:, 2:])
    return out


def interior(alpha: np.ndarray, rim: int) -> np.ndarray:
    """Pixels fully inside the part, more than `rim` px from anything not fully opaque."""
    solid = alpha == 255
    p = solid
    for _ in range(rim):
        q = np.pad(p, 1)
        p = (q[1:-1, 1:-1] & q[:-2, 1:-1] & q[2:, 1:-1] & q[1:-1, :-2] & q[1:-1, 2:]
             & q[:-2, :-2] & q[:-2, 2:] & q[2:, :-2] & q[2:, 2:])
    return p


def wash_colour(rgb: np.ndarray, inside: np.ndarray) -> np.ndarray:
    colours, counts = np.unique(rgb[inside], axis=0, return_counts=True)
    return colours[counts.argmax()].astype(np.float64)


def shadow_weight(rgb: np.ndarray, inside: np.ndarray, wash: np.ndarray) -> np.ndarray:
    """0 in her clean wash, up to 1 in the shadow (and the soft edge round it), inside the part."""
    seen = gaussian(rgb, SIGMA_SEE)
    ratio = (seen @ [0.299, 0.587, 0.114]) / float(wash @ [0.299, 0.587, 0.114])
    deficit = 1.0 - ratio
    w = np.clip((deficit - SEE_FROM) / (SEE_FULL - SEE_FROM), 0, 1)
    w = (w > 0) & inside
    w = grow(w, GROW) & inside
    return np.clip(gaussian(w.astype(np.float64), FEATHER) * 1.0, 0, 1) * inside


def repair(image: Image.Image) -> Image.Image:
    """The part with the near arm's baked shadow lifted out of the coat (see the module docstring); alpha untouched."""
    a = np.asarray(image.convert("RGBA"), np.uint8)
    rgb = a[..., :3].astype(np.float64)
    alpha = a[..., 3]
    inside = interior(alpha, RIM)
    wash = wash_colour(a[..., :3], inside)
    w = shadow_weight(rgb, inside, wash)
    out = rgb.copy()
    # the interior: her wash where the shadow was
    out = rgb * (1 - w[..., None]) + wash * w[..., None]
    # the rim: her outline kept, the shadow's tint taken out, read from the interior just inside
    ratio = np.ones_like(rgb)
    ratio[inside] = np.clip(gaussian(rgb, 2.5)[inside] / wash, 0.2, 1.0)
    weight = w * inside
    num = gaussian(ratio * weight[..., None], SIGMA_EDGE)
    den = gaussian(weight, SIGMA_EDGE)
    near = gaussian(inside.astype(np.float64), SIGMA_EDGE)
    have = den > 1e-3
    rho = np.ones_like(rgb)
    rho[have] = num[have] / den[have][:, None]
    share = np.where(near > 1e-3, den / np.maximum(near, 1e-3), 0.0)
    share = np.clip(share, 0, 1)
    eff = 1.0 + share[..., None] * (rho - 1.0)
    rim_px = (alpha > 0) & ~inside
    lifted = np.clip(rgb[rim_px] / eff[rim_px], 0, 255)
    # her edge wash is thinner than the shadow's, so the ratio can lift it past her coat colour: never lighter than the wash
    out[rim_px] = np.where(eff[rim_px] < 1.0, np.minimum(lifted, np.maximum(rgb[rim_px], wash)), lifted)
    rgb8 = np.where(alpha[..., None] > 0, np.round(np.clip(out, 0, 255)).astype(np.uint8), a[..., :3])
    return Image.fromarray(np.concatenate([rgb8, alpha[..., None]], axis=2), "RGBA")


def report(before: Image.Image, after: Image.Image) -> None:
    b = np.asarray(before.convert("RGBA"), np.int16)
    f = np.asarray(after.convert("RGBA"), np.int16)
    assert (b[..., 3] == f[..., 3]).all(), "alpha moved"
    changed = (np.abs(b[..., :3] - f[..., :3]).max(axis=2) > 0) & (b[..., 3] > 0)
    solid = b[..., 3] == 255
    inside = interior(b[..., 3].astype(np.uint8), RIM)
    print(f"torso {before.size[0]} x {before.size[1]}: {int(changed.sum())} px changed "
          f"({100 * changed.sum() / max(1, int(solid.sum())):.1f} % of the opaque pixels), alpha identical")
    wash = wash_colour(np.asarray(before.convert("RGB"), np.uint8), inside)
    print(f"coat wash (her most common interior colour): {tuple(int(v) for v in wash)}; "
          f"interior pixels off it before {int((np.abs(b[..., :3] - wash).max(axis=2) > 0)[inside].sum())}, "
          f"after {int((np.abs(f[..., :3] - wash).max(axis=2) > 0)[inside].sum())}")


def main(argv: list[str]) -> int:
    compare = "--compare" in argv
    args = [x for x in argv if x != "--compare"]
    before = Image.open(ORIGINAL).convert("RGBA")
    after = repair(before)
    report(before, after)
    if args:
        out = Path(args[0])
        if compare:
            paper = (230, 226, 215, 255)
            sheet = Image.new("RGBA", (before.width * 2 + 30, before.height + 20), paper)
            for i, im in enumerate((before, after)):
                tile = Image.new("RGBA", im.size, paper)
                tile.alpha_composite(im)
                sheet.paste(tile, (10 + i * (before.width + 10), 10))
            sheet.convert("RGB").save(out)
        else:
            after.save(out)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
