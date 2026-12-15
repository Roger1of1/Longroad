"""Head height of a matted figure: rows from the crown to the scarf's top edge under the face (the first row in the head's
front half where at least a third of the opaque pixels are scarf red). Usage: headh.py MATTE.png [...]"""
import sys, numpy as np
from PIL import Image
def head(path):
    a = np.asarray(Image.open(path).convert('RGBA')).astype(int); al = a[..., 3] > 128
    ys, xs = np.where(al); top = ys.min()
    band = al[top:top + 400]; cols = np.where(band.any(0))[0]
    # the head's front: the rightmost opaque column within the first 200 rows
    r = np.where(al[top:top + 200].any(0))[0].max()
    x0 = r - 180
    red = (a[..., 0] > 150) & (a[..., 0] - a[..., 1] > 85) & (np.abs(a[..., 1] - a[..., 2]) < 30) & al
    for y in range(top + 60, top + 900):
        seg = al[y, x0:r]; n = seg.sum()
        if n > 10 and red[y, x0:r].sum() > n / 3:
            return y - top, top, int(ys.max() - top)
    return None
for p in sys.argv[1:]:
    print(p.split('/')[-1], head(p))
