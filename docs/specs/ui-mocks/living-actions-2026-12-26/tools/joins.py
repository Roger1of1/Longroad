#!/usr/bin/env python3
"""The head at the joins with a rest, as the eye meets it: joins.py PACK_DIR...
For the first and the last step: how far the head's outline goes (px: its top, its back and its front edge between 25 and 75 px under the top; no arm is up there at a join) and the hair's mean colour in both pictures."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la
def outline(f):
    a = f[..., 3] > 127; a[:, :230] = False; a[:, 500:] = False; t = int(np.nonzero(a.sum(1) > 6)[0][0]); r = a[t + 25:t + 75]; return t, np.median([np.nonzero(q)[0][0] for q in r]), np.median([np.nonzero(q)[0][-1] for q in r])
for d in sys.argv[1:]:
    fr, b = la.load_pack(d); out = []
    for end, i, j in (('from', 0, 1), ('to', -1, -2)):
        if b[end] == 'W': continue
        m, n = la.hair(fr[i], b['age'])[0], la.hair(fr[j], b['age'])[0]; s, t = outline(fr[i]), outline(fr[j])
        out.append(f"{end} {b[end]}: top {t[0] - s[0]:+d}, back {t[1] - s[1]:+.0f}, front {t[2] - s[2]:+.0f}, hair {tuple(fr[i][m][:, :3].mean(0).round().astype(int).tolist())} -> {tuple(fr[j][n][:, :3].mean(0).round().astype(int).tolist())}")
    print(f"{os.path.basename(d.rstrip('/')):20s}", ' | '.join(out))
