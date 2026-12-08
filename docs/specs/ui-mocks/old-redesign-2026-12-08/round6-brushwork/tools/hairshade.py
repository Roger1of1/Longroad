"""Give a figure's hair the child's kind of volume: darker toward the back and underneath, a soft light on the top front,
a little pooling at the back edge, and faint strokes along the hair's sweep. Lines are left as they are.

Usage: hairshade.py TARGET_IMG OUT_IMG SEED_FX SEED_FY [STRENGTH]
The hair is the region its outline encloses around the seed (fractions of width and height). The figure faces right.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

target, out_path, fx, fy = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
strength = float(sys.argv[5]) if len(sys.argv) > 5 else 1.0
# the line threshold: 150 for white hair (its lines are grey), lower for dark hair, which is itself darker than 150
line = float(sys.argv[6]) if len(sys.argv) > 6 else 150.0
grow = 3 if line >= 120 else 2
img = np.asarray(Image.open(target).convert("RGB")).astype(np.float32)
H, W, _ = img.shape
tl = img.mean(axis=2)
barrier = ndi.binary_dilation(tl < line, iterations=grow)
lab, _ = ndi.label(~barrier)
sy, sx = int(fy * H), int(fx * W)
yy, xx = np.where(~barrier[sy - 15:sy + 16, sx - 15:sx + 16])
j = int(np.argmin((yy - 15) ** 2 + (xx - 15) ** 2))
core = lab == lab[sy - 15 + yy[j], sx - 15 + xx[j]]
mask = ndi.binary_dilation(core, iterations=grow) & (tl >= line)
ys, xs = np.where(mask)
cy, cx = ys.mean(), xs.mean()
R = max(ys.max() - ys.min(), xs.max() - xs.min()) / 2
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)
# toward the light: up and to the front (right)
proj = ((X - cx) * 0.55 + (cy - Y) * 0.85) / R


def smooth(e0, e1, v):
    t = np.clip((v - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


shade = smooth(0.1, -0.9, proj)  # 0 on the lit side, 1 at the back and underneath
d = ndi.distance_transform_edt(mask)
dn = d / max(d.max(), 1)
edge = (1 - smooth(0.0, 0.22, dn)) * smooth(0.4, -0.4, proj)
highlight = np.exp(-((proj - 0.45) ** 2) / 0.02) * smooth(0.05, 0.3, dn)
# strokes along the sweep (from the front top toward the back), faint
rng = np.random.default_rng(7)
noise = rng.standard_normal((H, W)).astype(np.float32)
ang = -28.0
rot = ndi.rotate(noise, ang, reshape=False, order=1, mode="reflect")
rot = ndi.gaussian_filter(rot, sigma=(1.2, 14))
strokes = ndi.rotate(rot, -ang, reshape=False, order=1, mode="reflect")
strokes /= max(float(np.abs(strokes[mask]).std()), 1e-6)
med = np.median(img[mask], axis=0)
white = (med.max() - med.min()) < 40 and med.mean() > 190
k = 1 - strength * (0.20 * shade + 0.08 * edge - 0.07 * highlight + 0.035 * strokes * (0.4 + 0.6 * shade))
k = ndi.gaussian_filter(k, 0.8)
out = img.copy()
if white:
    # white hair: shade toward a soft warm grey rather than darker cream
    grey = np.array([150, 150, 145], dtype=np.float32)
    t = np.clip(1 - k, 0, 1)[..., None] * 1.6
    blend = out * (1 - t) + grey * t
    out[mask] = blend[mask]
else:
    out[mask] = out[mask] * k[mask][:, None]
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(out_path)
print(f"hair {'white' if white else 'coloured'}: {int(mask.sum())} px; wrote {out_path}")
