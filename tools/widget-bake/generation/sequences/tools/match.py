"""Find where a clip's own walk best joins the walk-v2 cycle: match.py --work DIR CLIP ORIGIN_X ORIGIN_Y I0 I1 [--step 2]

For each clip frame i in I0..I1 and each walk-v2 cycle frame t in 8..34, both put with their origin on one point (the clip's
origin given; walk-v2's walk_origin(t)), the mean absolute difference (premultiplied RGBA, levels, quarter size, over the
union box) of the pose AND of the frames STEP before and after (so the motion matches, not only the pose). Then for the best
pairs the ECC shift that would make them agree best. Prints the ten best and writes W/work/CLIP/match.json.
"""
import argparse, json, os, sys
import numpy as np
import cv2
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402
import reg as R  # noqa: E402

ap = argparse.ArgumentParser(description=__doc__.split('\n')[0], epilog=L.workdir.EPILOG); ap.add_argument('clip'); ap.add_argument('ox', type=float); ap.add_argument('oy', type=float)
ap.add_argument('i0', type=int); ap.add_argument('i1', type=int); ap.add_argument('--step', type=int, default=2)
ap.add_argument('--reverse', action='store_true', help='clip leads INTO walk-v2 is default; with this walk-v2 leads into clip')
a = ap.parse_args()
base = L.workdir.need(os.path.join(L.W, 'work', a.clip), f'{a.clip} matte (run lib/extract.py)')
files = sorted(os.listdir(os.path.join(base, 'matte')))
REF = np.array([360.0, 1125.5])
q = 0.25


def small(pm, o):
    sh = REF - o
    m = L.affine(pm, [[q, 0, sh[0] * q], [0, q, sh[1] * q]], (int(720 * q), int(1280 * q)))
    return m


C = {i: small(L.load_pm(os.path.join(base, 'matte', files[i])), np.array([a.ox, a.oy]))
     for i in range(max(0, a.i0 - a.step), min(len(files), a.i1 + a.step + 1))}
Wk = {}
for t in range(8, 35):
    Wk[t] = small(L.walk_matte(t), L.walk_origin(t))
wrap = lambda t: 8 + (t - 8) % 27
res = []
for i in range(a.i0, a.i1 + 1):
    for t in range(8, 35):
        d0 = np.abs(C[i] - Wk[t]).mean() * 255
        dm = np.abs(C[i - a.step] - Wk[wrap(t - a.step)]).mean() * 255 if (i - a.step) in C else d0
        dp = np.abs(C[i + a.step] - Wk[wrap(t + a.step)]).mean() * 255 if (i + a.step) in C else d0
        res.append((float(d0 + 0.5 * (dm + dp)), float(d0), float(dm), float(dp), i, t))
res.sort()
best_i = {}
for r in res:
    best_i.setdefault(r[4], r)
print("best per i:", " ".join("%d:t%d %.1f" % (i, r[5], r[0]) for i, r in sorted(best_i.items())))
out = []
for score, d0, dm, dp, i, t in res[:10]:
    pa = L.load_pm(os.path.join(base, 'matte', files[i])); pb = L.walk_matte(t)
    # move the clip frame so its origin is walk-v2 t's origin, then ECC
    o = L.walk_origin(t); sh = o - np.array([a.ox, a.oy])
    pa2 = L.affine(pa, [[1, 0, sh[0]], [0, 1, sh[1]]], (720, 1280))
    try:
        dx, dy = R.ecc(pa2, pb)
    except cv2.error:
        dx, dy = float('nan'), float('nan')
    out.append(dict(i=i, t=t, score=round(score, 2), pose=round(d0, 2), before=round(dm, 2), after=round(dp, 2),
                    ecc=[round(dx, 2), round(dy, 2)]))
    print(out[-1])
json.dump(out, open(os.path.join(base, 'match.json'), 'w'), indent=1)
