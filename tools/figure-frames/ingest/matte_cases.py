#!/usr/bin/env python3
"""The matte measured on the stand-in hard cases (standin.py hard), against their true alpha.

    python3 -I tools/figure-frames/ingest/matte_cases.py HARD_DIR [OUT.json] [--sheet OUT.png]

Per case: the silhouette's overlap with the truth (IoU of alpha > 0.5), the alpha's mean error in the edge band, what the
matte lost inside the figure (true figure pixels it made background) and kept outside it (background it kept), the edge
colours' fringe (how much lighter, or greener, the kept edge pixels are than the truth's), and for the named parts (the pale
skin, the shoes) how much of the part survived. The sheet shows each case at 4x round its hardest place.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402
import matte  # noqa: E402

FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"


def evaluate(case_dir: Path, name: str):
    rgb = np.asarray(Image.open(case_dir / f"{name}.png").convert("RGB"))
    truth = np.asarray(Image.open(case_dir / f"{name}-truth.png"), np.float32) / 255
    background = "green" if name == "green" else "white"
    out, report = matte.matte(rgb, background=background)
    a = out[..., 3]
    t = truth > 0.5
    m = a > 0.5
    iou = (t & m).sum() / max((t | m).sum(), 1)
    band = fflib.dilate(t, 3) & ~fflib.erode(t, 3)
    lost = (t & ~m).sum()
    extra = (m & ~t).sum()
    edge = (a > 0.02) & (a < 0.98)
    res = dict(iou=round(float(iou), 4), edgeAlphaError=round(float(np.abs(a - truth)[band].mean()), 4),
               lostPixels=int(lost), extraPixels=int(extra), figurePixels=int(t.sum()),
               semiTransparentShare=round(float(edge.sum() / max(m.sum(), 1)), 4),
               shadowPixelsCut=report.get("shadowPixels"), removedPieces=report.get("removedPieceCount"))
    # fringe: kept edge pixels' colour against the truth's colour there (the render's own colour at that pixel)
    src = rgb.astype(np.float32) / 255
    ring = (a > 0.05) & (a < 0.95)
    if ring.any():
        lum = out[..., :3] @ np.array([0.299, 0.587, 0.114], np.float32)
        res["edgeLuma"] = round(float(lum[ring].mean()), 4)
        res["edgeGreenExcess"] = round(float((out[..., 1] - np.maximum(out[..., 0], out[..., 2]))[ring].clip(0).mean()), 4)
    for part in ("skin", "shoes"):
        if (case_dir / f"{name}-{part}.npy").exists():
            pm = np.load(case_dir / f"{name}-{part}.npy")
            res["partKept"] = round(float((m & pm).sum() / max(pm.sum(), 1)), 4)
    # where it went most wrong: the box round the largest error
    err = np.abs(a - truth)
    ys, xs = np.nonzero(err > 0.5)
    if len(xs):
        cy, cx = int(np.median(ys)), int(np.median(xs))
    else:
        ys, xs = np.nonzero(t)
        cy, cx = int(ys.max()) - 20, int(np.median(xs))
    return res, out, src, truth, (cx, cy)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("hard", type=Path)
    parser.add_argument("out", type=Path, nargs="?")
    parser.add_argument("--sheet", type=Path)
    args = parser.parse_args()
    cases = json.loads((args.hard / "hard.json").read_text())["cases"]
    results, tiles = {}, []
    font = ImageFont.truetype(FONT, 18)
    for name in cases:
        res, out, src, truth, (cx, cy) = evaluate(args.hard, name)
        results[name] = res
        print(name, res)
        if args.sheet:
            r = 60
            box = (cx - r, cy - r, cx + r, cy + r)
            checker = np.indices((2 * r * 4, 2 * r * 4)).sum(0) // 16 % 2
            under = np.where(checker[..., None] == 1, 0.85, 0.65).astype(np.float32) * np.ones(3)
            crop = fflib.to_image(out).crop(box).resize((8 * r, 8 * r), Image.NEAREST)
            c = fflib.rgba_array(crop)
            shown = fflib.to_image(c[..., :3] * c[..., 3:] + under * (1 - c[..., 3:]))
            orig = fflib.to_image(src).crop(box).resize((8 * r, 8 * r), Image.NEAREST)
            tile = Image.new("RGB", (16 * r + 8, 8 * r + 28), "white")
            tile.paste(orig, (0, 28))
            tile.paste(shown, (8 * r + 8, 28))
            ImageDraw.Draw(tile).text((4, 4), f"{name}: in | matte on grey checker (4x)  IoU {res['iou']}", fill=(0, 0, 0), font=font)
            tiles.append(tile)
    if args.out:
        fflib.write_json(results, args.out)
    if args.sheet and tiles:
        w = tiles[0].width
        sheet = Image.new("RGB", (w, sum(t.height + 6 for t in tiles)), "white")
        y = 0
        for t in tiles:
            sheet.paste(t, (0, y))
            y += t.height + 6
        sheet.save(args.sheet)
    return 0


if __name__ == "__main__":
    sys.exit(main())
