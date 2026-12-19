"""Before | after | weight at k x for one frame and one box (about the origin), on the stage colour.
Usage: zoompair.py <loop> <after root> <x0,x1,y0,y1> <k> <frames comma> <out.png>"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, frames_of, build_of, on_stage

name, root = sys.argv[1], sys.argv[2]
x0, x1, y0, y1 = map(int, sys.argv[3].split(','))
k = int(sys.argv[4])
fis = [int(v) for v in sys.argv[5].split(',')]
out = sys.argv[6]
before, _ = frames_of(LOOPS[name])
after, _ = frames_of(os.path.join(root, name))
ox, oy = build_of(LOOPS[name])['originPx']
wpath = os.path.join(root, 'zones', f'{name}-w.npy')
w = np.load(wpath) if os.path.exists(wpath) else None
X0, Y0 = int(np.floor(ox + x0)), int(np.floor(oy + y0))
sl = (slice(max(0, Y0), Y0 + (y1 - y0)), slice(max(0, X0), X0 + (x1 - x0)))
cols = 3 if w is not None else 2
tiles = []
for fi in fis:
    row = [on_stage(before[fi])[sl], on_stage(after[fi])[sl]]
    if w is not None:
        g = (w[sl] * 255).astype(np.uint8)
        row.append(np.stack([g] * 3, axis=2))
    tiles.append(row)
h, wd = tiles[0][0].shape[:2]
sheet = Image.new('RGB', (cols * (wd * k + 6), len(fis) * (h * k + 16)), (255, 255, 255))
d = ImageDraw.Draw(sheet)
for r, (fi, row) in enumerate(zip(fis, tiles)):
    for c, a in enumerate(row):
        im = Image.fromarray(a).resize((wd * k, h * k), Image.NEAREST)
        sheet.paste(im, (c * (wd * k + 6), r * (h * k + 16) + 14))
        d.text((c * (wd * k + 6) + 2, r * (h * k + 16) + 1), f'{name} f{fi} ' + ['before', 'after', 'zone weight'][c], fill=(0, 0, 0))
sheet.save(out)
print(out, sheet.size)
