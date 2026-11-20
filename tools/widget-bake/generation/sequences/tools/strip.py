"""strip.py CLIP A B [STEP] [SCALE]: raw frames A..B (every STEP) side by side, cropped to the figure -> work/CLIP/strip-A-B.jpg"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
clip, a, b = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
step = int(sys.argv[4]) if len(sys.argv) > 4 else 1
sc = float(sys.argv[5]) if len(sys.argv) > 5 else 0.5
base = os.path.join(W, 'work', clip)
fs = sorted(os.listdir(os.path.join(base, 'raw')))
idx = list(range(a, b + 1, step))
al = np.max([np.asarray(Image.open(os.path.join(base, 'matte', fs[i])))[..., 3] for i in idx], 0)
ys, xs = np.where(al > 5)
box = (max(0, xs.min() - 8), max(0, ys.min() - 8), xs.max() + 8, ys.max() + 8)
ims = [Image.open(os.path.join(base, 'raw', fs[i])).convert('RGB').crop(box) for i in idx]
ims = [im.resize((int(im.width * sc), int(im.height * sc)), Image.LANCZOS) for im in ims]
w, h = ims[0].size
g = Image.new('RGB', (w * len(ims), h + 16), (255, 255, 255)); d = ImageDraw.Draw(g)
for n, (i, im) in enumerate(zip(idx, ims)):
    g.paste(im, (n * w, 16)); d.text((n * w + 3, 2), str(i), fill=(0, 0, 0))
g.save(os.path.join(base, f'strip-{a}-{b}.jpg'), quality=88)
print(os.path.join(base, f'strip-{a}-{b}.jpg'), g.size)
