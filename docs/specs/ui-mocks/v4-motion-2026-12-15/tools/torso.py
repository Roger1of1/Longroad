"""Per frame: the opaque area of the torso band (rows 25 %-60 % of the figure's height, from the top) against frame 0, in %."""
import sys, os, numpy as np
from PIL import Image
d = sys.argv[1]; fs = sorted(os.listdir(d)); out = []
a0 = None
for f in fs:
    al = np.asarray(Image.open(os.path.join(d, f)))[..., 3] > 128
    ys = np.where(al.any(1))[0]; t, b = ys[0], ys[-1]; h = b - t
    area = al[t + int(0.25 * h): t + int(0.60 * h)].sum()
    a0 = a0 or area
    out.append(round(100 * (area - a0) / a0, 1))
print(' '.join(f'{i}:{v}' for i, v in enumerate(out) if i <= 40))
