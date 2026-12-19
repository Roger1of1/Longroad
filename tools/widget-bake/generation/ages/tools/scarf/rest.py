"""The grown-up's (and the child's stand loops') tail per frame: how far it leans from hanging straight down.

The tail is the scarf's red paint below the collar's lower edge (y about the origin > CUT). Root: its pixels in the
first 12 px under the cut; tip: its lowest 12 px. Printed per frame 0..15 (the loops are palindromes): the leftmost
reach, the root-to-tip angle from vertical, and the mean horizontal distance of the tail's paint behind the root.
At rest under gravity the tail hangs straight down: the smaller all three, the nearer to rest; frames are ranked by
the mean distance behind the root (it weighs the whole tail), then by the angle.
Usage: rest.py   (needs track/<loop>-scarfmasks.npy from masks.py; rebuild.sh writes it to checks/rest.txt)
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, WORK, build_of

CUT = {'middle-seat': -285, 'middle-stand2': -555, 'stand': -440, 'standYawn': -440}
for name, cut in CUT.items():
    ox, oy = build_of(LOOPS[name])['originPx']
    ms = np.load(os.path.join(WORK, 'track', f'{name}-scarfmasks.npy'))
    print(name)
    rows = []
    for k in range(0, 16):
        ys, xs = np.nonzero(ms[k])
        sel = (ys - oy) > cut
        X, Y = xs[sel] - ox, ys[sel] - oy
        root = Y < cut + 12
        tip = Y > Y.max() - 12
        rx, ry, tx, ty = X[root].mean(), Y[root].mean(), X[tip].mean(), Y[tip].mean()
        ang = np.degrees(np.arctan2(rx - tx, ty - ry))
        rows.append((k, X.min(), ang, (rx - X).mean()))
        print(f'  frame {k:2d}: leftmost x {X.min():+5.0f}, root-to-tip {ang:6.2f} deg from vertical, '
              f'mean distance behind the root {(rx - X).mean():6.2f} px')
    best = min(rows, key=lambda r: (round(r[3], 2), r[2]))
    print(f'  nearest to hanging straight down (least paint behind the root, then the smallest angle): frame {best[0]}')
