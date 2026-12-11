"""Matte a figure off a plain white background: background = near-white pixels connected to the border; a soft edge
where the paint mixes with white (alpha from darkness, colour un-mixed from white). Usage: matte_white.py IN OUT"""
import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
src, dst = sys.argv[1], sys.argv[2]
a = np.asarray(Image.open(src).convert('RGB')).astype(np.float32)
mn = a.min(axis=2)
cand = mn > 232
lab, n = nd.label(cand)
border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
bg = np.isin(lab, list(border))
# enclosed white gaps (between the stick and a leg, say): near-white regions not on the border, larger than 300 px
sizes = nd.sum(cand, lab, range(1, n + 1))
gaps = [i + 1 for i, s_ in enumerate(sizes) if s_ > 300 and (i + 1) not in border]
print('enclosed gaps cleared', [int(sizes[g - 1]) for g in gaps])
bg |= np.isin(lab, gaps)
# soft band: pixels within 2 px of the background get alpha from their whiteness
near = nd.binary_dilation(bg, iterations=2) & ~bg
alpha = np.ones(mn.shape, np.float32)
alpha[bg] = 0
w = np.clip((255 - mn) / (255 - 200), 0, 1)
alpha[near] = w[near]
rgb = a.copy()
m = near & (alpha > 0.05)
rgb[m] = np.clip((a[m] - (1 - alpha[m, None]) * 255) / alpha[m, None], 0, 255)
# drop specks not joined to the figure
solid = alpha > 0.5
lab2, n2 = nd.label(solid)
if n2:
    sizes = nd.sum(solid, lab2, range(1, n2 + 1))
    keep = [i + 1 for i, s_ in enumerate(sizes) if s_ >= 0.01 * sizes.max()]   # the body, and a prop lying apart (a stick)
    body = nd.binary_dilation(np.isin(lab2, keep), iterations=3)
    alpha[~body] = 0
out = np.dstack([rgb, alpha * 255]).astype(np.uint8)
Image.fromarray(out, 'RGBA').save(dst)
bb = Image.fromarray(out, 'RGBA').getbbox(); print('bbox', bb)
