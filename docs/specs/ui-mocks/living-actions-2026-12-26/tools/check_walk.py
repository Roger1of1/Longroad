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
