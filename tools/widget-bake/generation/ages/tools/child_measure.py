"""Measure a child figure against the November child (the lead's review of 27 November 2026, 19:45 Seattle: "the child is
not him"): the head's width and height, the figure's height, and the mean hue and saturation of the jumper and of the scarf.

    child_measure.py IMAGE [IMAGE ...]      (RGBA frames, or RGB on the blue key (8, 60, 250))

- Figure: the opaque (or not-blue-key) pixels' rows, top to bottom.
- Scarf: red pixels (hue under 7 or over 345 degrees, saturation over 0.5, value over 0.45; her child's red-brown hair
  is hue 11-18 and stays out).
- Head: every figure pixel above the scarf's top row near the neck (the first row in the figure's top 40 % with more than 8 scarf pixels),
  so hair and face, not the scarf's tail; width and height of that region.
- Jumper: yellow pixels (hue 35-60 degrees, saturation over 0.2, value over 0.5).
Prints one JSON line per image. Colours are mean hue (degrees) and mean saturation (0..1, HSV) over each region.
"""
import json
import sys

import cv2
import numpy as np
from PIL import Image


def measure(path):
    im = Image.open(path)
    a = np.asarray(im.convert('RGBA')).astype(np.int16)
    if im.mode == 'RGBA' and (a[..., 3] < 255).any():
        fig = a[..., 3] > 128
    else:
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        fig = ~((b > 150) & (b - r > 90) & (b - g > 60))
        n, lab, st, _ = cv2.connectedComponentsWithStats(fig.astype(np.uint8), connectivity=8)
        keep = np.zeros_like(fig)
        for c in range(1, n):
            if st[c, cv2.CC_STAT_AREA] > 2000:
                keep |= lab == c
        fig = keep
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3].astype(np.uint8)), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    ys, xs = np.nonzero(fig)
    top, bot = ys.min(), ys.max()
    H = bot - top + 1
    red = fig & ((h < 7) | (h > 345)) & (s > 0.5) & (v > 0.45)
    yel = fig & (h >= 35) & (h <= 60) & (s > 0.2) & (v > 0.5)
    ry = np.nonzero(red[top:top + int(0.4 * H)].sum(1) > 8)[0]
    neck = top + int(ry[0]) if len(ry) else top + int(0.2 * H)
    hy, hx = np.nonzero(fig[top:neck])
    circ = lambda m: float(np.degrees(np.arctan2(np.sin(np.radians(h[m])).mean(), np.cos(np.radians(h[m])).mean())) % 360)
    return {'image': path, 'figureH': int(H), 'headW': int(hx.max() - hx.min() + 1), 'headH': int(neck - top),
            'headH/figureH': round((neck - top) / H, 3),
            'jumper': {'hue': round(circ(yel), 1), 'sat': round(float(s[yel].mean()), 3), 'val': round(float(v[yel].mean()), 3)},
            'scarf': {'hue': round(circ(red), 1), 'sat': round(float(s[red].mean()), 3), 'val': round(float(v[red].mean()), 3)}}


if __name__ == '__main__':
    if len(sys.argv) < 2:
        print(__doc__); sys.exit(2)
    for p in sys.argv[1:]:
        print(json.dumps(measure(p)))
