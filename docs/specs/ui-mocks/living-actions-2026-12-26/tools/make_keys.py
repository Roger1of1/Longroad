#!/usr/bin/env python3
"""The keys (first and last pictures) for the video model, made again from the installed packs:
    make_keys.py REPO OUT_DIR
720 x 1280, flat blue (8, 60, 250), ground at 86 per cent of the height, every pack's origin at one common point.
Child 0.72 px a figure unit (a quarter of his height stays free above his head), grown-up 0.62, older man 0.70.
A pack picture is enlarged once, premultiplied, by a Lanczos resample (no halo), and laid on the blue."""
import json, os, sys, hashlib
import cv2, numpy as np
from PIL import Image
REPO, OUT = sys.argv[1:3]
W, H, BLUE, OX, OY = 720, 1280, (8, 60, 250), 360.0, 1100.8
PX = dict(child=0.72, middle=0.62, old=0.70)
AT = {'child-seat': 429.0}      # his scarf reaches far behind him: his origin stands 69 px to the right, so that nothing is cut off
T = 'tools/widget-bake/'
KEYS = {
    'child-walk': (T + 'drawn-frames/walk', 'frame-00.png'), 'child-stand': (T + 'drawn-frames/stand', 'frame-00.png'),
    'child-seat': (T + 'drawn-frames/seated', 'frame-00.png'),
    'middle-seat': (T + 'drawn-ages/rest-middle-seat', 'rest.png'), 'old-seat': (T + 'drawn-ages/rest-old-seat', 'rest.png')}
os.makedirs(OUT, exist_ok=True); rec = {}
for name, (d, f) in KEYS.items():
    p = os.path.join(REPO, d, f); b = json.load(open(os.path.join(REPO, d, 'build.json')))
    m = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255
    s = PX[name.split('-')[0]] / b['pxPerUnit']; ox, oy = b['originPx']
    pm = np.dstack([m[..., :3] * m[..., 3:], m[..., 3]])
    cx = AT.get(name, OX); M = np.float32([[s, 0, cx - ox * s], [0, s, OY - oy * s]])
    o = np.clip(cv2.warpAffine(pm, M, (W, H), flags=cv2.INTER_LANCZOS4, borderValue=0), 0, 1)
    o[..., :3] = np.minimum(o[..., :3], o[..., 3:])
    rgb = o[..., :3] * 255 + (1 - o[..., 3:]) * np.array(BLUE, np.float32)
    Image.fromarray(np.clip(rgb + 0.5, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + '.png'))
    ys, xs = np.nonzero(o[..., 3] > 0.5)
    rec[name] = dict(source=d + '/' + f, sourceSha256=hashlib.sha256(open(p, 'rb').read()).hexdigest(), pxPerUnit=PX[name.split('-')[0]],
                     enlarged=round(s, 4), originPx=[cx, OY], box=[int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())])
    print(name, rec[name]['box'], round(s, 3))
json.dump(rec, open(os.path.join(OUT, 'keys-made.json'), 'w'), indent=1)
