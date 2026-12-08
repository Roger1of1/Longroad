"""A soft wash toward the shadow side of each garment (the back and underneath; the figure faces right), so the clothes
read round, as the child's do. Lines are left as they are.

Usage: formshade.py TARGET_IMG OUT_IMG [STRENGTH]
"""
import colorsys
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

target, out_path = sys.argv[1], sys.argv[2]
strength = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
img = np.asarray(Image.open(target).convert("RGB")).astype(np.float32)
H, W, _ = img.shape
tl = img.mean(axis=2)
ink_closed = ndi.binary_dilation(tl < 105, iterations=2)
light = (tl > 244) & ~ink_closed
lab, _ = ndi.label(light)
border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
ground = np.isin(lab, list(border))
fill = ~ground & ~(tl < 105)
labels, n = ndi.label(fill)
rng = np.random.default_rng(11)
noise = ndi.gaussian_filter(rng.standard_normal((H, W)).astype(np.float32), 18)
noise /= max(float(noise.std()), 1e-6)
out = img.copy()


def smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


done = 0
for i in range(1, n + 1):
    m = labels == i
    if int(m.sum()) < 1500:
        continue
    med = np.median(img[m], axis=0)
    h, l, s = colorsys.rgb_to_hls(*(med / 255.0).tolist())
    h *= 360
    skin = 8 <= h < 35 and l >= 0.7
    white = s < 0.12 and l > 0.75
    if skin or white:
        continue
    ys, xs = np.where(m)
    y0, y1 = ys.min(), ys.max()
    # per row: how far from the back (left) edge, 0 at the back, 1 at the front
    xmin = np.full(H, W, dtype=np.float32)
    xmax = np.zeros(H, dtype=np.float32)
    np.minimum.at(xmin, ys, xs.astype(np.float32))
    np.maximum.at(xmax, ys, xs.astype(np.float32))
    width = np.maximum(xmax - xmin, 1)
    xrel = (xs - xmin[ys]) / width[ys]
    yrel = (ys - y0) / max(y1 - y0, 1)
    back = smooth(0.5, 0.0, xrel)
    under = smooth(0.75, 1.0, yrel) * 0.5
    wash = np.clip(back + under, 0, 1) * (0.75 + 0.25 * noise[ys, xs])
    amp = 0.13 * strength * (0.6 if l > 0.75 else 1.0)
    # pigment pools warmer and deeper: blue drops most, red least
    k = np.stack([1 - amp * 0.75 * wash, 1 - amp * wash, 1 - amp * 1.35 * wash], axis=1)
    out[ys, xs] = out[ys, xs] * np.clip(k, 0.5, 1)
    done += 1
out = ndi.gaussian_filter(out, sigma=(0.6, 0.6, 0)) * (fill[..., None]) + out * (~fill[..., None])
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(out_path)
print(f"shaded {done} regions; wrote {out_path}")
