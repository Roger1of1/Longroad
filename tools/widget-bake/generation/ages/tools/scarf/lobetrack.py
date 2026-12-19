"""Where the tail meets the collar (the yawns): the collar's lobe, just above the cut, moves with the head a little more
than the torso's rigid fit says. This measures the lobe's own shift per frame (translation only, robust, down to 1/32
px) on the kept collar's opaque pixels inside a small box, so the tail's root can follow it near the junction.

Usage: lobetrack.py <loop> [--palindrome]   (writes scarf-work/track/<loop>-lobe.json)
"""
import json
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, WORK, frames_of, build_of
from carry import premultiply
from config import ZONECFG

PAPER = np.array([245, 241, 234], np.float32)


def poly_mask(shape, origin, pts):
    ox, oy = origin
    m = np.zeros(shape, np.uint8)
    p = np.array([[ox + x, oy + y] for x, y in pts], np.float64)
    cv2.fillPoly(m, [np.round(p * 16).astype(np.int32)], 1, lineType=cv2.LINE_8, shift=4)
    return m.astype(bool)


def main():
    name = sys.argv[1]
    pal = '--palindrome' in sys.argv
    fr, _ = frames_of(LOOPS[name])
    ox, oy = build_of(LOOPS[name])['originPx']
    zc = ZONECFG[name]
    H, W = fr[0].shape[:2]
    keep = np.zeros((H, W), bool)
    for poly in zc['keep']:
        keep |= poly_mask((H, W), (ox, oy), poly)
    x0, x1, y0, y1 = zc['lobe_box']
    X0, Y0 = int(round(ox + x0)), int(round(oy + y0))
    w, h = x1 - x0, y1 - y0
    comp = lambda f: (premultiply(f)[..., :3] + PAPER * (1 - premultiply(f)[..., 3:4] / 255.0))[Y0:Y0 + h, X0:X0 + w]
    M = comp(fr[0]).astype(np.float32)
    m = keep[Y0:Y0 + h, X0:X0 + w] & (fr[0][Y0:Y0 + h, X0:X0 + w, 3] > 200)
    m[:4] = m[-4:] = False
    m[:, :4] = m[:, -4:] = False

    def cost(F, dx, dy):
        T = np.float32([[1, 0, -dx], [0, 1, -dy]])
        sh = cv2.warpAffine(M, T, (w, h), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP, borderMode=cv2.BORDER_REPLICATE)
        return float(np.minimum(np.abs(sh - F).max(axis=2), 60)[m].mean())

    todo = range(0, 16) if pal else range(len(fr))
    out = {}
    p = [0.0, 0.0]
    for i in todo:
        F = comp(fr[i]).astype(np.float32)
        best = cost(F, *p)
        for s in (0.5, 0.25, 0.125, 1 / 16, 1 / 32):
            moved = True
            while moved:
                moved = False
                for j in (0, 1):
                    for sg in (-1, 1):
                        q = list(p)
                        q[j] += sg * s
                        c = cost(F, *q)
                        if c < best - 1e-7:
                            best, p, moved = c, q, True
        out[i] = dict(frame=i, dx=round(p[0], 4), dy=round(p[1], 4), error=round(best, 3), errorIdentity=round(cost(F, 0, 0), 3))
        print(out[i], flush=True)
    if pal:
        for i in range(16, len(fr)):
            out[i] = dict(out[len(fr) - i], frame=i, mirrorOf=len(fr) - i)
    json.dump(dict(loop=name, box=zc['lobe_box'], frames=[out[i] for i in range(len(fr))]),
              open(os.path.join(WORK, 'track', f'{name}-lobe.json'), 'w'), indent=1)


if __name__ == '__main__':
    main()
