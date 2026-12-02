"""Fine rigid track of the torso at the neck and upper back: shift + turn that carry the master onto each frame.

Same model and conventions as torsotrack.py (a point X of the master lies in frame f at R(turn)(X - C) + C + (dx, dy),
C the centre of the track box), but the master is carried forward by carry.py's premultiplied cubic warp (the warp the
fix uses), the search goes down to 1/64 px and 1/128 degree, and the pixels of the swinging tail (its union over the
loop, dilated) and fully transparent paper are left out of the fit. A robust cost as torsotrack's: mean over the fit
pixels of min(max channel |carried - frame| on paper, 60), refitted twice without pixels that disagree by 40 or more.

Usage: finetrack.py <loop name> [--palindrome]   (writes scarf-work/track/<loop>.json)
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, WORK, frames_of, build_of
from carry import premultiply, inverse_matrix
from config import LOOPCFG

PAPER = np.array([245, 241, 234], np.float32)
MARGIN = 12


def on_paper(prem):
    return prem[..., :3] + PAPER * (1 - prem[..., 3:4] / 255.0)


def main():
    name = sys.argv[1]
    pal = '--palindrome' in sys.argv
    d = LOOPS[name]
    fr, _ = frames_of(d)
    ox, oy = build_of(d)['originPx']
    cfg = LOOPCFG[name]
    x0, x1, y0, y1 = cfg['track_box']
    X0, Y0 = int(round(ox + x0)), int(round(oy + y0))
    w, h = x1 - x0, y1 - y0
    C = np.array([X0 + w / 2.0 - 0.5, Y0 + h / 2.0 - 0.5])  # turn centre, canvas pixel-index coordinates
    # crop with margin (all arrays below live in crop coordinates)
    cx0, cy0 = X0 - MARGIN, Y0 - MARGIN
    cw, ch = w + 2 * MARGIN, h + 2 * MARGIN
    H, W = fr[0].shape[:2]

    def crop(a):
        out = np.zeros((ch, cw) + a.shape[2:], a.dtype)
        sx0, sy0 = max(0, cx0), max(0, cy0)
        sx1, sy1 = min(W, cx0 + cw), min(H, cy0 + ch)
        out[sy0 - cy0:sy1 - cy0, sx0 - cx0:sx1 - cx0] = a[sy0:sy1, sx0:sx1]
        return out

    Cc = C - np.array([cx0, cy0])
    master = crop(premultiply(fr[0]))
    frames = [on_paper(crop(premultiply(f))) for f in fr]
    masks = np.load(os.path.join(WORK, 'track', f'{name}-scarfmasks.npy'))
    union = masks.any(axis=0)
    # the collar stays in the fit; the tail (scarf pixels that are not scarf in every frame, and the tail's whole
    # extent below the collar) is left out: everything of the union that is not in every frame's mask, dilated 6 px
    moving = union & ~masks.all(axis=0)
    moving = cv2.dilate(moving.astype(np.uint8), np.ones((13, 13), np.uint8)).astype(bool)
    fx0, fx1, fy0, fy1 = cfg['track_fit']
    base = np.zeros((H, W), bool)
    base[int(round(oy + fy0)):int(round(oy + fy1)), int(round(ox + fx0)):int(round(ox + fx1))] = True
    base &= ~moving
    base &= fr[0][..., 3] > 0
    base = crop(base.astype(np.uint8)).astype(bool)
    inner = np.zeros_like(base)
    inner[MARGIN:-MARGIN, MARGIN:-MARGIN] = True
    base &= inner

    def carried(p):
        M = inverse_matrix(p[0], p[1], p[2], Cc)
        out = cv2.warpAffine(master, M, (cw, ch), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP,
                             borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
        out[..., 3] = np.clip(out[..., 3], 0, 255)
        out[..., :3] = np.clip(out[..., :3], 0, out[..., 3:4])
        return on_paper(out)

    def cost(p, F, mask):
        dd = np.abs(carried(p) - F).max(axis=2)
        return float(np.minimum(dd, 60)[mask].mean()), dd

    def fit(F, mask, start):
        p = list(start)
        best, _ = cost(p, F, mask)
        for sxy, sdeg in ((0.5, 0.25), (0.25, 0.125), (0.125, 0.0625), (1 / 16, 1 / 32), (1 / 32, 1 / 64), (1 / 64, 1 / 128)):
            moved = True
            while moved:
                moved = False
                for i, s in ((0, sxy), (1, sxy), (2, sdeg)):
                    for sign in (-1, 1):
                        q = list(p)
                        q[i] += sign * s
                        c, _ = cost(q, F, mask)
                        if c < best - 1e-7:
                            best, p, moved = c, q, True
        return p, best

    todo = list(range(0, 16)) if pal else list(range(len(fr)))
    track = {}
    p = [0.0, 0.0, 0.0]
    for i in todo:
        F = frames[i]
        mask = base.copy()
        for _ in range(3):
            p, c = fit(F, mask, p)
            _, dd = cost(p, F, base)
            mask = base & (dd < 40)
        ident, _ = cost([0.0, 0.0, 0.0], F, mask)
        track[i] = dict(frame=i, dx=round(p[0], 4), dy=round(p[1], 4), turn=round(p[2], 4), error=round(c, 3),
                        errorIdentity=round(ident, 3), kept=int(mask.sum()), of=int(base.sum()))
        print(i, track[i], flush=True)
    if pal:
        for i in range(16, len(fr)):
            t = dict(track[len(fr) - i])
            t['frame'] = i
            t['mirrorOf'] = len(fr) - i
            track[i] = t
    out = dict(loop=name, centrePx=[round(float(C[0]), 3), round(float(C[1]), 3)], box=cfg['track_box'], fit=cfg['track_fit'],
               palindrome=pal, frames=[track[i] for i in range(len(fr))])
    os.makedirs(os.path.join(WORK, 'track'), exist_ok=True)
    json.dump(out, open(os.path.join(WORK, 'track', f'{name}.json'), 'w'), indent=1)


if __name__ == '__main__':
    main()
