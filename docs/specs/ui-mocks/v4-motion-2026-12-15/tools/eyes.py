import sys, os, numpy as np
from PIL import Image
d = sys.argv[1]; fs = sorted(f for f in os.listdir(d) if f.endswith('.png')); res = []
for i, f in enumerate(fs):
    im = np.asarray(Image.open(os.path.join(d, f)).convert('RGBA')).astype(int); a = im[..., 3] > 128
    rows = np.where(a.any(1))[0]; top, bot = rows[0], rows[-1]; h = bot - top
    band = a[top:top + int(h * 0.17)]; xs = np.where(band.any(0))[0]; right = xs.max(); side = int(h * 0.17)
    c = im[top + int(side * 0.35):top + int(side * 0.7), right - int(side * 0.45):right - int(side * 0.05)]
    v = c[..., :3].max(2); dark = ((v < 70) & (c[..., 3] > 200)).sum()
    res.append(int(dark))
print(' '.join(f'{i}:{v}' for i, v in enumerate(res)))
