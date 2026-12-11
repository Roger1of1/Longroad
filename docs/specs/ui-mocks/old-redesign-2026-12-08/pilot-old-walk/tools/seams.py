import sys, os, numpy as np
from PIL import Image
d = sys.argv[1]; fs = sorted(os.listdir(d))
def load(f):
    a = np.asarray(Image.open(os.path.join(d, f)).convert('RGBA').resize((180, 320), Image.BILINEAR)).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], 2)
P = [load(f) for f in fs]
step = [np.abs(P[i + 1] - P[i]).mean() for i in range(len(P) - 1)]; med = float(np.median(step))
lo, hi, nmin, nmax = [int(v) for v in sys.argv[2:6]]
res = []
for i in range(lo, hi + 1):
    for n in range(nmin, nmax + 1):
        if i + n < len(P): res.append((np.abs(P[i + n] - P[i]).mean() / med, i, n))
for r, i, n in sorted(res)[:12]: print(f'start {i} length {n}: seam/median {r:.2f}')
