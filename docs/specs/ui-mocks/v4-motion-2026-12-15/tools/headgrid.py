"""Every frame's head at a FIXED crop (the box round frame 0's head, kept for all frames, so a nod or a drop shows), at 2x.
Usage: headgrid.py DIR OUT.png [--from A --to B] [--cols 12] [--scale 2]"""
import sys, os, numpy as np
from PIL import Image, ImageDraw
d, out = sys.argv[1], sys.argv[2]
def opt(k, v): return type(v)(sys.argv[sys.argv.index(k) + 1]) if k in sys.argv else v
a0, cols, sc = opt('--from', 0), opt('--cols', 12), opt('--scale', 2.0)
fs = sorted(f for f in os.listdir(d) if f.endswith('.png'))
b = opt('--to', len(fs) - 1)
al = np.asarray(Image.open(os.path.join(d, fs[a0])).convert('RGBA'))[..., 3] > 128
ys, xs = np.where(al); top = ys.min(); h = ys.max() - top
right = np.where(al[top:top + int(0.12 * h) + 10].any(0))[0].max()
side = int(opt('--side', 0.16 if h > 400 else 0.22) * h)
box = (right - side, top - 10, right + 15, top - 10 + side + 25)
idx = list(range(a0, b + 1)); w = int((box[2] - box[0]) * sc); hh = int((box[3] - box[1]) * sc)
rows = (len(idx) + cols - 1) // cols
S = Image.new('RGB', (cols * w, rows * (hh + 14)), (246, 241, 230)); dr = ImageDraw.Draw(S)
for n, i in enumerate(idx):
    im = Image.open(os.path.join(d, fs[i])).convert('RGBA').crop(box).resize((w, hh), Image.LANCZOS)
    r, c = divmod(n, cols); S.paste(im, (c * w, r * (hh + 14)), im); dr.text((c * w + 3, r * (hh + 14) + hh), str(i), fill=(200, 0, 0))
S.save(out); print(out, S.size)
