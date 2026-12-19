"""List the places on a zone's edge where the frames and the carried master disagree by more than a level.
Usage: edgecheck.py <zones dir> <loop> [level]"""
import json
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, build_of

zd, name = sys.argv[1], sys.argv[2]
lev = float(sys.argv[3]) if len(sys.argv) > 3 else 15
ox, oy = build_of(LOOPS[name])['originPx']
w = np.load(os.path.join(zd, f'{name}-w.npy'))
D = np.load(os.path.join(zd, f'{name}-D.npy'))
Z = w > 0
ring = Z & ~cv2.erode(Z.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
bad = ring & (D > lev)
k, lab, st, cen = cv2.connectedComponentsWithStats(bad.astype(np.uint8), connectivity=8)
print(f'{name}: zone edge {int(ring.sum())} px; above {lev:g} levels: {int(bad.sum())} px in {k - 1} places')
for i in np.argsort(-st[1:, cv2.CC_STAT_AREA])[:12] + 1:
    ys, xs = np.nonzero(lab == i)
    print(f'   ({cen[i][0] - ox:+.0f}, {cen[i][1] - oy:+.0f}) about the origin: {int(st[i, cv2.CC_STAT_AREA])} px, max {D[lab == i].max():.0f}')
