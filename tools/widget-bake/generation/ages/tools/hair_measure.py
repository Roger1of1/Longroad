"""The older man's head size and height, the lead's round-7 measures (27 November 2026, 23:50 Seattle).

    hair_measure.py FRAME [FRAME ...]      (matted RGBA frames at the loop scale)

- Hair: the largest connected region of grey pixels (saturation under 0.15, value 0.45-0.92, opaque) in the upper half of
  the frame; its area and its equivalent-ellipse axes (from second moments: 4 x the square roots of the eigenvalues).
- headTopOverGround: the figure's top row over its ground row (the lowest opaque row), px.
"""
import json
import sys

import cv2
import numpy as np
from PIL import Image


def measure(a):
    a = np.asarray(a)
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    s, v = hsv[..., 1] / 255, hsv[..., 2] / 255
    op = a[..., 3] > 128
    grey = op & (s < 0.15) & (v > 0.45) & (v < 0.92)
    grey[a.shape[0] // 2:] = False
    n, lab, st, _ = cv2.connectedComponentsWithStats(grey.astype(np.uint8), connectivity=8)
    m = lab == (1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA])))
    ys, xs = np.nonzero(m)
    c = np.cov(np.vstack([xs, ys]))
    ev = np.sort(np.linalg.eigvalsh(c))[::-1]
    oy = np.nonzero(op.any(1))[0]
    return {'hairPx': int(m.sum()), 'axes': [round(4 * float(np.sqrt(ev[0])), 1), round(4 * float(np.sqrt(ev[1])), 1)],
            'headTopOverGround': int(oy[-1] - oy[0])}


if __name__ == '__main__':
    for p in sys.argv[1:]:
        print(p.split('/')[-2] + '/' + p.split('/')[-1], json.dumps(measure(Image.open(p).convert('RGBA'))))
