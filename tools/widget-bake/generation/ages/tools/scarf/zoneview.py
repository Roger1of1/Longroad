"""The zone over a frame: blue where the master is used, the zone's edge coloured by how much the frames and the
carried master disagree there over the loop (green <= 8 levels, orange <= 20, red above). Usage: zoneview.py <zones
dir> <loop> <x0,x1,y0,y1 about origin> <scale> <frame> <out.png>"""
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, frames_of, build_of, on_stage

zd, name = sys.argv[1], sys.argv[2]
x0, x1, y0, y1 = map(int, sys.argv[3].split(','))
k, fi, out = int(sys.argv[4]), int(sys.argv[5]), sys.argv[6]
fr, _ = frames_of(LOOPS[name])
ox, oy = build_of(LOOPS[name])['originPx']
w = np.load(os.path.join(zd, f'{name}-w.npy'))
D = np.load(os.path.join(zd, f'{name}-D.npy'))
Z = w > 0
ring = Z & ~cv2.erode(Z.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
vis = on_stage(fr[fi]).astype(np.float32)
vis[Z] = vis[Z] * 0.7 + np.array([60, 110, 255]) * 0.3 * w[Z][:, None] + vis[Z] * 0.3 * (1 - w[Z][:, None])
vis[ring & (D <= 8)] = (0, 170, 0)
vis[ring & (D > 8) & (D <= 20)] = (255, 140, 0)
vis[ring & (D > 20)] = (230, 0, 0)
sl = (slice(max(0, int(round(oy + y0))), int(round(oy + y1))), slice(max(0, int(round(ox + x0))), int(round(ox + x1))))
im = Image.fromarray(np.clip(vis[sl], 0, 255).astype(np.uint8))
im.resize((im.width * k, im.height * k), Image.NEAREST).save(out)
print(out)
