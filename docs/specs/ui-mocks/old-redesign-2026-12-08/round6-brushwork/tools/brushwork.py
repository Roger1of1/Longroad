"""Carry the child's own watercolour washes (the illustrator's parts) onto a new figure's fills, leaving every line as it is.

Usage: brushwork.py PARTS_DIR TARGET_IMG OUT_IMG [STRENGTH]
For each source part (the child's sweater, arm, trousers, shin, scarf) the wash is its colour divided by the part's median
colour, channel by channel: the soft darker blooms, the gradients and the granulation, with their hue. Each fill region of
the target (the areas the dark lines enclose, found by colour) gets the map of the matching colour family, stretched over
the region's box, as a multiply. Lines, shoes, the white ground and skin are left alone.
"""
import colorsys
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

parts_dir, target_path, out_path = sys.argv[1:4]
strength = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0


def wash_map(name):
    im = np.asarray(Image.open(f"{parts_dir}/{name}.png").convert("RGBA")).astype(np.float32)
    rgb, a = im[..., :3], im[..., 3] > 250
    lum = rgb.mean(axis=2)
    ink = ndi.binary_dilation(lum < 90, iterations=3)
    m = ndi.binary_erosion(a & ~ink, iterations=4)
    med = np.median(rgb[m], axis=0)
    # keep only the part's own colour (not a sock, a cuff or a hand)
    m &= np.linalg.norm(rgb - med, axis=2) < 70
    med = np.median(rgb[m], axis=0)
    r = np.ones_like(rgb)
    r[m] = rgb[m] / med
    idx = ndi.distance_transform_edt(~m, return_distances=False, return_indices=True)
    r = r[idx[0], idx[1]]
    ys, xs = np.where(m)
    r = r[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return np.clip(r, 0.7, 1.25)


maps = {
    "yellow": wash_map("torso"),
    "yellow2": wash_map("uarm_near"),
    "brown": wash_map("thigh_near"),
    "red": wash_map("scarf_tail"),
}
for k, v in maps.items():
    print(f"map {k}: {v.shape[1]}x{v.shape[0]}, spread {float(v.std()):.3f}")

img = np.asarray(Image.open(target_path).convert("RGB")).astype(np.float32)
H, W, _ = img.shape
lum = img.mean(axis=2)
# the white ground: near-white pixels connected to the border
light = lum > 238
lab, n = ndi.label(light)
border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
ground = np.isin(lab, list(border))
ink = lum < 105
fill = ~ground & ~ink
labels, n = ndi.label(fill)
out = img.copy()


def classify(rgb):
    r, g, b = (rgb / 255.0).tolist()
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    h *= 360
    if s < 0.12 and l > 0.75:
        return "white"
    if (h < 14 or h > 340) and s > 0.35:
        return "red"
    if 30 <= h <= 55 and s > 0.45 and l < 0.75:
        return "yellow"
    if 35 <= h <= 65 and l >= 0.75:
        return "cream"
    if 8 <= h < 35 and l < 0.55:
        return "brown"
    if 8 <= h < 35 and l >= 0.7:
        return "skin"
    return "other"


counts = {}
for i in range(1, n + 1):
    m = labels == i
    area = int(m.sum())
    if area < 1500:
        continue
    med = np.median(img[m], axis=0)
    kind = classify(med)
    counts[kind] = counts.get(kind, 0) + 1
    if kind == "yellow":
        src, s = maps["yellow"], 1.0
    elif kind == "cream":
        src, s = maps["yellow2"], 0.45
    elif kind == "brown":
        src, s = maps["brown"], 0.8
    elif kind == "red":
        src, s = maps["red"], 0.8
    else:
        continue
    ys, xs = np.where(m)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    mh, mw = y1 - y0, x1 - x0
    stretched = np.stack([
        np.asarray(Image.fromarray(src[..., c].astype(np.float32), mode="F").resize((mw, mh), Image.BICUBIC))
        for c in range(3)
    ], axis=2)
    k = 1 + strength * s * (stretched - 1)
    sub = out[y0:y1, x0:x1]
    mm = m[y0:y1, x0:x1]
    sub[mm] = sub[mm] * k[mm]
print("regions", counts)
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(out_path, quality=95)
print("wrote", out_path)
