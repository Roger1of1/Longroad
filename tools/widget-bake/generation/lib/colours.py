"""Compare a loop's colours with its still: colours.py LOOP STILL.png
Per region (by hue/saturation/value of opaque pixels): coat (yellow), scarf (red), trousers (dark brown-red), skin (pale warm),
hair (mid brown); median HSV in the still and over all frames, and the frames' spread (frame-to-frame std of the medians)."""
import os, sys, json
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def hsv(a):
    rgb = a[..., :3].astype(np.float32) / 255
    mx, mn = rgb.max(-1), rgb.min(-1); d = mx - mn
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    dd = np.maximum(d, 1e-6)
    h = np.where(mx == r, ((g - b) / dd) % 6, np.where(mx == g, (b - r) / dd + 2, (r - g) / dd + 4)) * 60
    s = d / np.maximum(mx, 1e-6)
    return h, s, mx


REGIONS = {
    'coat': lambda h, s, v: (h > 35) & (h < 60) & (s > 0.35) & (v > 0.75),
    'scarf': lambda h, s, v: ((h < 12) | (h > 345)) & (s > 0.55) & (v > 0.45) & (v < 0.9),
    'trousers': lambda h, s, v: (h > 5) & (h < 30) & (s > 0.35) & (v > 0.25) & (v < 0.55),
    'skin': lambda h, s, v: (h > 10) & (h < 40) & (s > 0.08) & (s < 0.35) & (v > 0.88),
}


def stats(a):
    m = a[..., 3] > 240
    h, s, v = hsv(a)
    out = {}
    for k, f in REGIONS.items():
        sel = m & f(h, s, v)
        if sel.sum() < 30:
            out[k] = None; continue
        out[k] = [float(np.median(h[sel])), float(np.median(s[sel])), float(np.median(v[sel])), int(sel.sum())]
    return out


loop, still = sys.argv[1], sys.argv[2]
d = os.path.join(W, loop)
frames = [np.asarray(Image.open(os.path.join(d, f)).convert('RGBA')) for f in sorted(os.listdir(d)) if f.startswith('frame-')]
st = stats(np.asarray(Image.open(still).convert('RGBA')))
fs = [stats(a) for a in frames]
res = {}
for k in REGIONS:
    vals = np.array([f[k][:3] for f in fs if f[k]])
    res[k] = {'still': [round(x, 3) for x in st[k][:3]] if st[k] else None,
              'frames': [round(float(x), 3) for x in vals.mean(0)], 'spread': [round(float(x), 4) for x in vals.std(0)]}
print(json.dumps(res, indent=1))
