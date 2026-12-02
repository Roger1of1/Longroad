"""Is frame 0 of each child's loop the illustrator's still?

For standYawn, seated, seatedYawn and knees: the still placed at loops.json's stillOffsetPx against frame 0, byte for
byte and premultiplied. For stand (no stillOffsetPx): the best whole-pixel and sub-pixel placement of
Widget/DrawnFigure/drawn-standing.png on frame 0, and how far apart they are there.
Usage: stills.py   (prints; rebuild.sh writes it to checks/stills.txt)
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, R, frames_of
from carry import premultiply

lj = json.load(open(os.path.join(R, 'tools/widget-bake/drawn-frames/loops.json')))['loops']
fig = json.load(open(os.path.join(R, 'Widget/DrawnFigure/drawn-figure.json')))['drawings']


def place(still, off, shape):
    c = np.zeros(shape, np.uint8)
    h, w = still.shape[:2]
    c[off[1]:off[1] + h, off[0]:off[0] + w] = still
    return c


for name in ['standYawn', 'seated', 'seatedYawn', 'knees']:
    e = lj[name]
    still = np.asarray(Image.open(os.path.join(R, e['still'])).convert('RGBA'))
    f0 = frames_of(LOOPS[name])[0][0]
    c = place(still, e['stillOffsetPx'], f0.shape)
    raw = np.abs(c.astype(int) - f0.astype(int)).max(axis=2)
    pre = np.abs(premultiply(c) - premultiply(f0)).max(axis=2)
    print(f"{name}: {e['still']} at {e['stillOffsetPx']}: premultiplied max difference {pre.max():.3f}; raw bytes differ "
          f"at {int((raw > 0).sum())} px, all of them alpha 0 in both: {bool((c[..., 3][raw > 0] == 0).all() and (f0[..., 3][raw > 0] == 0).all())}")

still = np.asarray(Image.open(os.path.join(R, 'Widget/DrawnFigure/drawn-standing.png')).convert('RGBA'))
f0 = frames_of(LOOPS['stand'])[0][0]
H, W = f0.shape[:2]
res = []
for oy in range(0, H - still.shape[0] + 1):
    for ox in range(0, W - still.shape[1] + 1):
        c = place(still, (ox, oy), f0.shape)
        paint = (c[..., 3] > 0) | (f0[..., 3] > 0)
        d = np.abs(premultiply(c) - premultiply(f0)).max(axis=2)
        iou = ((c[..., 3] > 127) & (f0[..., 3] > 127)).sum() / ((c[..., 3] > 127) | (f0[..., 3] > 127)).sum()
        res.append((float(d[paint].mean()), ox, oy, float(d.max()), float(iou)))
res.sort()
m, ox, oy, mx, iou = res[0]
print(f'stand: drawn-standing.png best whole-pixel placement ({ox}, {oy}): mean |difference| on the paint {m:.2f} levels '
      f'(premultiplied, 0..255), max {mx:.0f}, alpha IoU {iou:.4f}; next best {[(r[1], r[2], round(r[0], 2)) for r in res[1:3]]}')
best = None
sp = premultiply(still)
for sy in np.arange(oy - 0.5, oy + 0.51, 0.125):
    for sx in np.arange(ox - 0.5, ox + 0.51, 0.125):
        c = cv2.warpAffine(sp, np.float32([[1, 0, sx], [0, 1, sy]]), (W, H), flags=cv2.INTER_CUBIC,
                           borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
        paint = (c[..., 3] > 0) | (f0[..., 3] > 0)
        v = float(np.abs(c - premultiply(f0)).max(axis=2)[paint].mean())
        if best is None or v < best[0]:
            best = (v, sx, sy)
print(f'stand: best sub-pixel placement ({best[1]:.3f}, {best[2]:.3f}): mean |difference| on the paint {best[0]:.2f} levels')
o = fig['standing']['originPx']
print(f'stand: loop origin [149.0, 607.0] minus the still\'s origin {o} = ({149.0 - o[0]:.2f}, {607.0 - o[1]:.2f}); '
      f'the stand build records groundSnapPx 1.26')
