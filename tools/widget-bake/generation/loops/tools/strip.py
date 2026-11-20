"""A strip of selected matted frames of a clip, larger, for judging the gait:
    strip.py --work DIR CLIP OUT.jpg i0 i1 [--unique] [--scale .5]
--unique keeps only frames that differ from the previous kept one (drops held duplicates)."""
import argparse, os, sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('loops')
ap = argparse.ArgumentParser(description=__doc__.split('\n')[0], epilog=workdir.EPILOG); ap.add_argument('clip'); ap.add_argument('out'); ap.add_argument('i0', type=int); ap.add_argument('i1', type=int)
ap.add_argument('--unique', action='store_true'); ap.add_argument('--scale', type=float, default=0.5); ap.add_argument('--cols', type=int, default=10)
ap.add_argument('--dir', default='matte')
a = ap.parse_args()
base = os.path.join(W, 'work', a.clip, a.dir)
fs = sorted(os.listdir(base))
ims, idx, prev = [], [], None
for i in range(a.i0, a.i1 + 1):
    im = Image.open(os.path.join(base, fs[i])).convert('RGBA')
    arr = np.asarray(im).astype(np.int16)
    if a.unique and prev is not None and np.abs(arr - prev).mean() < 0.6:
        continue
    prev = arr; ims.append(im); idx.append(i)
boxes = [im.getbbox() for im in ims]
x0 = min(b[0] for b in boxes) - 8; y0 = min(b[1] for b in boxes) - 8
x1 = max(b[2] for b in boxes) + 8; y1 = max(b[3] for b in boxes) + 8
gy = max(b[3] for b in boxes)
tw, th = int((x1 - x0) * a.scale), int((y1 - y0) * a.scale)
rows = (len(ims) + a.cols - 1) // a.cols
sheet = Image.new('RGB', (a.cols * tw, rows * th), (238, 240, 244)); dr = ImageDraw.Draw(sheet)
for k, (i, im) in enumerate(zip(idx, ims)):
    c = im.crop((x0, y0, x1, y1)); bg = Image.new('RGBA', c.size, (238, 240, 244, 255)); bg.alpha_composite(c)
    x, y = (k % a.cols) * tw, (k // a.cols) * th
    sheet.paste(bg.convert('RGB').resize((tw, th), Image.LANCZOS), (x, y))
    dr.line([(x, y + int((gy - y0) * a.scale)), (x + tw, y + int((gy - y0) * a.scale))], fill=(210, 120, 120))
    dr.line([(x + tw - 1, y), (x + tw - 1, y + th)], fill=(200, 200, 200))
    dr.text((x + 4, y + 4), str(i), fill=(0, 0, 0))
sheet.save(a.out, quality=90)
print(len(ims), 'frames:', idx)
