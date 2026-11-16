#!/usr/bin/env python3
"""The matte: a figure on a plain white (or flat green) background becomes the figure with a soft, clean alpha.

    python3 -I tools/figure-frames/ingest/matte.py IN.png OUT.png [--background white|green] [--feather 0.5] [--grow 0]

(a module for ingest.py; the command mattes one still, for looking at a case). It only ever cuts: every colour it keeps is
the image's own, except where an edge pixel's colour is unmixed from the background it was blended with (a pixel that is
40 % white paper and 60 % coat keeps the coat's 60 %). Steps:

1. The background's colour from the image border (median) and its grain (median absolute deviation).
2. The background region: pixels connected to the border whose distance to the background colour is within the tolerance
   (white: RGB distance; green: chromaticity distance, so a darker green shadow is background too). Whites inside the
   figure (the eye's highlight, pale skin enclosed by the outline) are not connected to the border and stay.
3. White only: a soft grey shadow under the feet joins the background where it is grey (low chroma), lighter than the
   outline, smooth, and within a band above the lowest point of the figure.
4. A thin ground line (long horizontal runs no thicker than a few pixels) is cut away; pixels where it runs under a shoe stay.
5. A trimap round the edge (2 px either side); in it alpha is the projection of the pixel between the local background
   colour and the nearest inside colour. Feather (Gaussian, px) and grow (px, fractional, negative shrinks) act on that alpha.
6. Colours of edge pixels unmixed from the local background (no white or green fringe); green: despill (G no higher than the
   larger of R and B) near the edge.
7. Only the figure's own pieces stay: the largest connected piece and pieces close to it (a scarf's tip); a watermark in a
   corner, specks and stray marks go.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402

DEFAULTS = dict(
    background="white",
    tolerance=0.06,          # white: RGB distance to the background colour (0..1 per channel, Euclidean / sqrt 3)
    green_tolerance=0.10,    # green: chromaticity distance (r, g, b sum to 1)
    green_min_luma=0.08,     # chromaticity is noise below this luma: such pixels are never background
    shadow=True,             # white: a soft grey shadow under the feet becomes background
    shadow_chroma=9.0,       # Lab chroma below which a pixel can be shadow
    shadow_min_l=55.0,       # Lab L above which a pixel can be shadow (the outline is darker)
    shadow_band=0.12,        # of the figure's height, above its lowest point, where shadow may be
    shadow_smooth=0.035,     # local standard deviation (0..1) below which a pixel is smooth enough to be shadow
    line_thickness=0.008,    # of the image height (at least 4 px): runs no thicker are a ground line's
    line_share=0.25,         # of the width: a row with that many thin pixels is a line's row
    hole_min_area=0.002,     # white: of the figure's area, the smallest enclosed piece that can be a hole
    hole_delta_e=2.0,        # white: a hole's mean colour within this CIEDE2000 of the paper's (pale skin is about 5)
    band=2,                  # px either side of the background's edge where alpha is estimated
    feather=0.5,             # px (Gaussian sigma on alpha)
    grow=0.0,                # px (edge moved outward; negative inward)
    keep_near=0.04,          # of the figure's height: pieces within this of the main piece stay
    keep_min_area=0.0005,    # of the main piece's area: smaller pieces go regardless
)


def _chromaticity(p: np.ndarray) -> np.ndarray:
    s = p.sum(axis=2, keepdims=True)
    return p / np.maximum(s, 1e-6)


def _local_std(gray: np.ndarray, r: int = 2) -> np.ndarray:
    m = fflib.box_blur(gray, r)
    m2 = fflib.box_blur(gray * gray, r)
    return np.sqrt(np.maximum(m2 - m * m, 0))


def _thin_line(mask: np.ndarray, thickness: int, share: float) -> np.ndarray:
    """Pixels of `mask` that belong to a long horizontal line no thicker than `thickness`: in vertical runs no longer than
    that, on rows where at least `share` of the width is such pixels."""
    h, w = mask.shape
    # length of the vertical run each pixel is in
    m = mask.astype(np.int32)
    down = np.zeros_like(m)
    up = np.zeros_like(m)
    for y in range(h):
        down[y] = (down[y - 1] + 1) * m[y] if y else m[y]
    for y in range(h - 1, -1, -1):
        up[y] = (up[y + 1] + 1) * m[y] if y < h - 1 else m[y]
    run = down + up - 1
    thin = mask & (run <= thickness)
    rows = thin.sum(axis=1) >= share * w
    rows = rows | np.r_[rows[1:], False] | np.r_[False, rows[:-1]]
    return thin & rows[:, None]


def _propagate(values: np.ndarray, known: np.ndarray, steps: int) -> tuple[np.ndarray, np.ndarray]:
    """Fills unknown pixels with the mean of known neighbours, `steps` rings outward."""
    v = values * known[..., None]
    k = known.astype(np.float32)
    for _ in range(steps):
        cnt = fflib.box_blur(k, 1)
        new = (cnt > 0) & (k == 0)
        if not new.any():
            break
        for c in range(v.shape[2]):
            s = fflib.box_blur(v[..., c], 1)
            v[..., c] = np.where(new, s / np.maximum(cnt, 1e-6), v[..., c])
        k = np.where(new, 1.0, k)
    return v, k > 0


def matte(rgb: np.ndarray, **params) -> tuple[np.ndarray, dict]:
    """`rgb` uint8 H x W x 3. Returns RGBA float 0..1 (straight alpha) and a report of what was found and used."""
    p = dict(DEFAULTS, **params)
    img = rgb.astype(np.float32) / 255.0
    h, w, _ = img.shape
    edge = fflib.border((h, w))
    bg_colour = np.median(img[edge], axis=0)
    green = p["background"] == "green"
    if green:
        chroma = _chromaticity(img)
        key = _chromaticity(bg_colour[None, None, :])[0, 0]
        luma = img @ np.array([0.299, 0.587, 0.114], np.float32)
        dist = np.linalg.norm(chroma - key, axis=2)
        dist = np.where(luma < p["green_min_luma"], 1.0, dist)
        tol = p["green_tolerance"]
    else:
        dist = np.linalg.norm(img - bg_colour, axis=2) / np.sqrt(3)
        tol = p["tolerance"]
    grain = float(np.median(np.abs(dist[edge] - np.median(dist[edge]))) * 1.4826)
    tol = max(tol, 4 * grain)
    background = fflib.flood(dist < tol, edge)
    report = dict(background=p["background"], backgroundColour=[round(float(v) * 255, 1) for v in bg_colour],
                  grain=round(grain, 4), tolerance=round(float(tol), 4))

    # the figure's extent so far (for the shadow band): its largest piece, so that a watermark does not count
    fg = ~background
    if not fg.any():
        return np.zeros((h, w, 4), np.float32), dict(report, empty=True)
    _, bottom, height = _main_extent(fg)

    # 4. a thin ground line
    thickness = max(4, int(round(p["line_thickness"] * h)))
    line = _thin_line(fg, thickness, p["line_share"])
    report["groundLinePixels"] = int(line.sum())
    if line.any():
        background = fflib.flood((dist < tol) | line, edge)
        fg = ~background
        _, bottom, height = _main_extent(fg)

    # 3. a soft grey shadow under the feet (white only)
    shadow_pixels = 0
    if not green and p["shadow"]:
        y0 = max(0, bottom - int(p["shadow_band"] * height))
        lab = fflib.srgb_to_lab(img[y0:])                           # only the band where a shadow may be
        chroma_ab = np.hypot(lab[..., 1], lab[..., 2])
        smooth = _local_std(img[y0:].mean(axis=2), 1) < p["shadow_smooth"]
        shadowy = np.zeros((h, w), bool)
        shadowy[y0:] = (chroma_ab < p["shadow_chroma"]) & (lab[..., 0] > p["shadow_min_l"]) & smooth
        grown = fflib.flood((dist < tol) | shadowy | line, edge)
        shadow_pixels = int((grown & ~background).sum())
        background = grown
        fg = ~background
        _, bottom, height = _main_extent(fg)
    report["shadowPixels"] = shadow_pixels

    # 2b. holes: background enclosed by the figure (between an arm and the body, between the legs). Green: every enclosed
    # piece of the key colour. White: an enclosed piece is a hole only when it is large and its mean colour is the paper's
    # (CIEDE2000 under 2; the paper's grain is under 1, the palest skin painted about 5), so that the eye's
    # highlight and pale skin inside the outline stay.
    near = (dist < tol) & ~background
    holes = np.zeros((h, w), bool)
    if near.any():
        labels, n = fflib.label(near)
        areas = np.bincount(labels.ravel(), minlength=n + 1)
        fig_area = max(int(fg.sum()), 1)
        if not green:
            paper_lab = fflib.srgb_to_lab(bg_colour[None, :].astype(np.float64))[0]
            inside = labels > 0
            near_lab = fflib.srgb_to_lab(img[inside].astype(np.float64))
            means = np.stack([np.bincount(labels[inside], weights=near_lab[:, c], minlength=n + 1) for c in range(3)], -1)
            means = means / np.maximum(areas, 1)[:, None]
            closeness = fflib.delta_e2000(means, paper_lab[None, :])
        for k in range(1, n + 1):
            if green or (areas[k] >= p["hole_min_area"] * fig_area and closeness[k] < p["hole_delta_e"]):
                holes |= labels == k
    report["holePixels"] = int(holes.sum())
    background = background | holes
    fg = ~background

    # 5. trimap and alpha
    band = int(p["band"])
    near_bg = fflib.dilate(background, band)
    near_fg = fflib.dilate(fg, band)
    unknown = near_bg & near_fg
    sure_fg = fg & ~unknown
    sure_bg = background & ~unknown
    # local background colour: the background's own pixels averaged nearby (grain, a shadow, a vignette)
    wbg = fflib.gaussian(sure_bg.astype(np.float32), 4.0)
    local_bg = np.stack([fflib.gaussian(img[..., c] * sure_bg, 4.0) for c in range(3)], -1) / np.maximum(wbg, 1e-4)[..., None]
    local_bg = np.where((wbg > 1e-3)[..., None], local_bg, bg_colour)
    inside, have = _propagate(img, sure_fg, band * 2 + 2)
    inside = np.where(have[..., None], inside, img)
    fb = inside - local_bg
    denom = (fb * fb).sum(axis=2)
    proj = ((img - local_bg) * fb).sum(axis=2) / np.maximum(denom, 1e-6)
    weak = denom < 0.006                                   # inside colour too close to the background's: ramp on distance
    ramp = np.clip((dist - tol * 0.5) / max(tol, 1e-6), 0, 1)
    est = np.where(weak, ramp, np.clip(proj, 0, 1))
    alpha = np.where(sure_fg, 1.0, np.where(sure_bg, 0.0, est)).astype(np.float32)
    # background pixels inside the band with almost no difference are background
    alpha = np.where(background & (dist < tol * 0.5), 0.0, alpha)

    # feather and grow: alpha through a Gaussian, the edge moved by `grow` px (exact for a straight edge)
    if p["feather"] > 0 or p["grow"]:
        sigma = max(p["feather"], 0.35)
        blurred = fflib.gaussian(alpha, sigma)
        shifted = fflib.ndtr(fflib.ndtri(blurred) + p["grow"] / sigma)
        alpha = np.where((blurred > 1e-4) & (blurred < 1 - 1e-4), shifted, blurred).astype(np.float32)
        alpha = np.where(sure_fg & ~fflib.dilate(~sure_fg, 2), 1.0, alpha)

    # 7. only the figure's pieces
    solid = alpha > 0.5
    labels, n = fflib.label(solid)
    keep = np.zeros_like(solid)
    removed = []
    if n:
        areas = np.bincount(labels.ravel(), minlength=n + 1)
        areas[0] = 0
        main = int(np.argmax(areas))
        mys, mxs = np.nonzero(labels == main)
        mh = mys.max() - mys.min() + 1
        reach = p["keep_near"] * mh
        box = (mxs.min() - reach, mys.min() - reach, mxs.max() + reach, mys.max() + reach)
        near = fflib.dilate(labels == main, max(1, int(round(reach))))
        for k in range(1, n + 1):
            if k == main:
                keep |= labels == k
                continue
            ys, xs = np.nonzero(labels == k)
            close = near[ys, xs].any() and xs.min() >= box[0] and xs.max() <= box[2] and ys.min() >= box[1] and ys.max() <= box[3]
            if close and areas[k] >= p["keep_min_area"] * areas[main]:
                keep |= labels == k
            else:
                removed.append(dict(pixels=int(areas[k]), box=[int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]))
    alpha = alpha * fflib.dilate(keep, band + 2)
    report["removedPieces"] = removed[:12]
    report["removedPieceCount"] = len(removed)

    # 6. unmix the edge colours from the background; despill green
    a3 = np.maximum(alpha, 1e-3)[..., None]
    unmixed = np.clip((img - (1 - alpha[..., None]) * local_bg) / a3, 0, 1)
    wgt = np.clip((alpha - 0.15) / 0.6, 0, 1)[..., None]
    colour = np.where(sure_fg[..., None], img, wgt * unmixed + (1 - wgt) * inside)
    if green:
        near_edge = fflib.dilate(~sure_fg, 4) | (alpha < 1)
        rb = np.maximum(colour[..., 0], colour[..., 2])
        colour[..., 1] = np.where(near_edge, np.minimum(colour[..., 1], rb), colour[..., 1])
    out = np.concatenate([np.clip(colour, 0, 1), alpha[..., None]], axis=2)
    out[alpha <= 0] = 0
    report["params"] = {k: v for k, v in p.items()}
    report["figureBox"] = [int(v) for v in _box(alpha > 0.5)]
    return out.astype(np.float32), report


def _main_extent(fg: np.ndarray) -> tuple[int, int, int]:
    """Top, bottom and height of the largest 8-connected piece of `fg` (found at a quarter of the size, for speed)."""
    small = fg[::4, ::4]
    labels, n = fflib.label(small)
    if n == 0:
        return 0, 0, 1
    areas = np.bincount(labels.ravel(), minlength=n + 1)
    areas[0] = 0
    ys = np.nonzero((labels == int(np.argmax(areas))).any(axis=1))[0]
    top, bottom = int(ys[0]) * 4, min(fg.shape[0] - 1, int(ys[-1]) * 4 + 3)
    return top, bottom, bottom - top + 1


def _box(mask: np.ndarray):
    ys, xs = np.nonzero(mask)
    if not len(xs):
        return (0, 0, 0, 0)
    return (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--background", choices=["white", "green"], default="white")
    parser.add_argument("--feather", type=float, default=DEFAULTS["feather"])
    parser.add_argument("--grow", type=float, default=DEFAULTS["grow"])
    args = parser.parse_args()
    rgb = np.asarray(Image.open(args.input).convert("RGB"))
    out, report = matte(rgb, background=args.background, feather=args.feather, grow=args.grow)
    fflib.save_png(fflib.to_image(out), args.output)
    print({k: v for k, v in report.items() if k != "params"})
    return 0


if __name__ == "__main__":
    sys.exit(main())
