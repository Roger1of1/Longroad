"""Look at a clip: look.py --work DIR --lane LANE CLIP [--every 4] [--first 12]
work/CLIP/sheet.jpg: every EVERY-th raw frame (whole clip), small; work/CLIP/first.jpg: the first FIRST frames, cropped to the
figure, larger; prints per frame the mean absolute difference from frame 0 and from the previous frame (matted, premultiplied,
levels over the figure's box) and how much of it is in the scarf (red pixels) vs the rest."""
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import workdir  # noqa: E402
W = workdir.init(None)
ap = argparse.ArgumentParser(description=__doc__.split('\n')[0], epilog=workdir.EPILOG); ap.add_argument('clip'); ap.add_argument('--every', type=int, default=4)
ap.add_argument('--first', type=int, default=12)
a = ap.parse_args()
base = workdir.need(os.path.join(W, 'work', a.clip), f'{a.clip} matte (run lib/extract.py first)')
raw = sorted(os.listdir(os.path.join(base, 'raw')))
mat = sorted(os.listdir(os.path.join(base, 'matte')))
def pm(f):
    x = np.asarray(Image.open(os.path.join(base, 'matte', f)).convert('RGBA')).astype(np.float32) / 255
    return np.concatenate([x[..., :3] * x[..., 3:], x[..., 3:]], -1)
P = [pm(f) for f in mat]
al = np.max([p[..., 3] for p in P], 0)
ys, xs = np.where(al > 0.02)
y0, y1, x0, x1 = max(0, ys.min() - 10), ys.max() + 10, max(0, xs.min() - 10), xs.max() + 10
P = [p[y0:y1, x0:x1] for p in P]
p0 = P[0]
rgb0 = np.where(p0[..., 3:] > 0.3, p0[..., :3] / np.maximum(p0[..., 3:], 1e-3), 0)
import outfit  # noqa: E402
SM = outfit.load().get('scarfMotion', {'minRed': 0.55, 'maxGreen': 0.45})   # the scarf, roughly: red, not orange
red = (rgb0[..., 0] > SM['minRed']) & (rgb0[..., 1] < SM['maxGreen']) & (p0[..., 3] > 0.3)
from scipy import ndimage
red = ndimage.binary_dilation(red, iterations=12)
rows = []
for k, p in enumerate(P):
    d0 = np.abs(p - p0).mean(-1) * 255
    dp = np.abs(p - P[k - 1]).mean(-1) * 255 if k else d0 * 0
    rows.append((k, float(d0.mean()), float(dp.mean()), float(d0[red].sum() / max(d0.sum(), 1e-6))))
print('frame  d0  dprev  scarfShare')
for r in rows[:40]:
    print('%3d %6.3f %6.3f %5.2f' % r)
print('... max d0 %.3f at %d' % max((r[1], r[0]) for r in rows))
# sheets
ims = [Image.open(os.path.join(base, 'raw', f)).convert('RGB').crop((x0, y0, x1, y1)) for f in raw]
def grid(idx, scale, cols):
    t = [ims[i].resize((int(ims[i].width * scale), int(ims[i].height * scale))) for i in idx]
    w, h = t[0].size; r = (len(t) + cols - 1) // cols
    g = Image.new('RGB', (cols * w, r * (h + 14)), (255, 255, 255)); d = ImageDraw.Draw(g)
    for n, (i, im) in enumerate(zip(idx, t)):
        g.paste(im, ((n % cols) * w, (n // cols) * (h + 14) + 14)); d.text(((n % cols) * w + 3, (n // cols) * (h + 14)), str(i), fill=(0, 0, 0))
    return g
grid(list(range(0, len(ims), a.every)), 0.3, 8).save(os.path.join(base, 'sheet.jpg'), quality=85)
grid(list(range(0, a.first)), 0.5, 6).save(os.path.join(base, 'first.jpg'), quality=88)
json.dump(rows, open(os.path.join(base, 'motion.json'), 'w'))
