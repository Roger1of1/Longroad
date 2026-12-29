#!/usr/bin/env python3
"""check_walk.py PACK [ROWS]: a W to W action against the walk it joins. Ends: byte for byte the walk's frame 00. Every other frame: its lowest ROWS px (legs,
shoes, cane) against the walk loop's own frame at that moment, as they are drawn (0 to 255), so the planted foot goes back exactly as in the walk; no blue under
transparent pixels."""
import sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la
d = sys.argv[1]; R = int(sys.argv[2]) if len(sys.argv) > 2 else 150; fr, b = la.load_pack(d); age = b['age']; L = la.AGES[age]['loop']; y = la.ORIGIN[1] - R
W = la.key(age, 'W'); print(os.path.basename(d.rstrip('/')), 'first == W:', bool((fr[0] == W).all()), ' last == W:', bool((fr[-1] == W).all()))
worst = []
for k, f in enumerate(fr):
    w = la.walk(age, 3 * k); a, c = la.premul(f)[y:], la.premul(w)[y:]; m = np.abs(a - c)[..., :3].max(2) * 255; worst.append((round(float(np.percentile(m[(a[..., 3] > 0) | (c[..., 3] > 0)], 99)), 1), int(np.abs(f[y:, :, 3].astype(int) - w[y:, :, 3]).max())))
print(' lowest', R, 'px: 99th percentile of the colour difference, largest', max(x[0] for x in worst), '; largest alpha difference', max(x[1] for x in worst))

if age == 'child':                                      # the seam under the jacket: where the action's trousers show, and what the walk has there
    import cv2, child_walk_parts as P
    rows = []; grow = lambda m, n: cv2.dilate(m.astype(np.uint8), np.ones((n, n), np.uint8)) > 0
    def brown(p): c = np.where(p[..., 3:] > .1, p[..., :3] / np.maximum(p[..., 3:], .1), 0); m = (p[..., 3] > .5) & (c[..., 0] < .66) & (c[..., 0] - c[..., 2] > .08) & (c[..., 1] < .42); m[:la.ORIGIN[1] - 275] = False; m[la.ORIGIN[1] - 120:] = False; return cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)) > 0
    for k, f in enumerate(fr):
        p, w = la.premul(f), la.premul(la.walk(age, 3 * k)); t = brown(p); own = grow(brown(w), 5); y_, s_ = P.colours(w); hand, coat = grow(s_, 7), grow(y_, 7)
        rest = t & ~own; rows.append((k, int((rest & ~hand & ~coat).sum()), int((rest & hand).sum()), int((rest & coat & ~hand).sum())))
    print(' trousers beyond the walk\'s own, px a frame: outside its picture', [r[1] for r in rows], '\n where its hand hid them', [r[2] for r in rows], '\n where its jacket hung', [r[3] for r in rows])
