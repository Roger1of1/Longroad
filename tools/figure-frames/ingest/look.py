#!/usr/bin/env python3
"""A matte close up, to look at: crops of an RGBA frame at 4x over a dark and a light background, side by side.

    python3 -I tools/figure-frames/ingest/look.py FRAME.png OUT.png [--box X0,Y0,X1,Y1 ...] [--scale 4]

Without --box: four crops found from the silhouette (the head, the front hand, the back of the body at mid height, the
feet). Every crop shows the matte over #1E2430 (dark) and #F4EFE6 (light), nearest-neighbour enlarged, so a fringe of any
colour, a hard or a soft edge, or a hole shows.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402

DARK, LIGHT = (0x1E, 0x24, 0x30), (0xF4, 0xEF, 0xE6)
FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"


def auto_boxes(alpha: np.ndarray, size: int):
    solid = alpha > 0.5
    ys, xs = np.nonzero(solid)
    top, bottom = ys.min(), ys.max()
    h = bottom - top
    half = size // 2

    def box(cx, cy):
        return (int(cx - half), int(cy - half), int(cx + half), int(cy + half))

    head_rows = solid[top:top + int(0.18 * h)]
    hx = np.nonzero(head_rows.any(axis=0))[0]
    mid = top + int(0.55 * h)
    row = np.nonzero(solid[mid])[0]
    feet = np.nonzero(solid[bottom - int(0.04 * h):bottom + 1].any(axis=0))[0]
    front = np.nonzero(solid[top + int(0.45 * h):top + int(0.8 * h)].any(axis=0))[0]
    return [("head", box(hx.max() - half * 0.6, top + 0.1 * h)),
            ("front", box(front.max() - half * 0.6, top + 0.6 * h)),
            ("back", box(row.min() + half * 0.6, mid)),
            ("feet", box((feet.min() + feet.max()) / 2, bottom - half * 0.6))]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("frame", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--box", action="append", default=[])
    parser.add_argument("--scale", type=int, default=4)
    parser.add_argument("--size", type=int, default=90, help="crop size in source px (auto boxes)")
    args = parser.parse_args()
    rgba = fflib.rgba_array(Image.open(args.frame))
    boxes = [(f"box {i}", tuple(int(v) for v in b.split(","))) for i, b in enumerate(args.box)] or \
        auto_boxes(rgba[..., 3], args.size)
    font = ImageFont.truetype(FONT, 16)
    tiles = []
    for name, (x0, y0, x1, y1) in boxes:
        crop = Image.fromarray(np.clip(np.round(rgba * 255), 0, 255).astype(np.uint8), "RGBA").crop((x0, y0, x1, y1))
        big = crop.resize((crop.width * args.scale, crop.height * args.scale), Image.NEAREST)
        pair = Image.new("RGB", (big.width * 2 + 6, big.height + 22), "white")
        for i, colour in enumerate((DARK, LIGHT)):
            under = Image.new("RGBA", big.size, colour + (255,))
            under.alpha_composite(big)
            pair.paste(under.convert("RGB"), (i * (big.width + 6), 22))
        ImageDraw.Draw(pair).text((4, 2), f"{name} ({x0},{y0})-({x1},{y1}) x{args.scale}", fill=(0, 0, 0), font=font)
        tiles.append(pair)
    w = max(t.width for t in tiles)
    sheet = Image.new("RGB", (w, sum(t.height + 6 for t in tiles)), "white")
    y = 0
    for t in tiles:
        sheet.paste(t, (0, y))
        y += t.height + 6
    args.out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(args.out)
    print(f"look: {len(tiles)} crops -> {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
