"""Lay an open-eyed head over blinking frames of a built loop of the older man (round 6: old-walk4-3s blinks in frames
20-25; eye_open.py does the same on a clip's matte, cut at the child's scarf).

    head_patch.py --work DIR LOOP DONOR FRAME [FRAME ...]      (W = DIR/ages; writes the frames in place)

The donor's head: its figure pixels above the collar's top-front corner (where the neck comes out), plus those right of
that corner down to 30 px below it (the face and chin beside the collar), never the collar itself. Per frame it is placed
by normalised correlation of its grey picture within 15 px and alpha-composited over the frame, its lowest 6 rows blended.
Records the offsets and scores in W/LOOP/build.json ("headPatch"). Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import headup_warp as HW  # noqa: E402

W = workdir.init('ages')


def main():
    args = workdir.positional(__doc__, 3, 40)
    loop, donor, frames = args[0], int(args[1]), [int(a) for a in args[2:]]
    d = os.path.join(W, loop)
    path = lambda k: os.path.join(d, f'frame-{k:02d}.png')
    dn = np.asarray(Image.open(path(donor)).convert('RGBA')).astype(np.float32)
    op, collar, skin = HW.parts(dn.astype(np.uint8))
    cy, cx = np.nonzero(collar)
    band = cy < cy.min() + 0.25 * (cy.max() - cy.min())
    nx, ny = int(cx[band].max()), int(cy[band][np.argmax(cx[band])])
    m = np.zeros(op.shape, bool)
    m[:ny] = op[:ny]
    m[ny:ny + 30, nx:] = op[ny:ny + 30, nx:]
    m &= ~(cv2.dilate(collar.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)
    ys, xs = np.nonzero(m)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    head = dn[y0:y1, x0:x1].copy(); head[..., 3] *= m[y0:y1, x0:x1]
    ramp = np.ones(y1 - y0, np.float32); ramp[-6:] = np.linspace(1, 0, 6); head[..., 3] *= ramp[:, None]
    tpl = cv2.cvtColor(np.ascontiguousarray(dn[y0:y1, x0:x1, :3].astype(np.uint8)), cv2.COLOR_RGB2GRAY)
    log = []
    for k in frames:
        a = np.asarray(Image.open(path(k)).convert('RGBA')).astype(np.float32)
        g = cv2.cvtColor(np.ascontiguousarray(a[..., :3].astype(np.uint8)), cv2.COLOR_RGB2GRAY)
        sy, sx = max(0, y0 - 15), max(0, x0 - 15)
        win = g[sy:y1 + 15, sx:x1 + 15]
        res = cv2.matchTemplate(win, tpl, cv2.TM_CCOEFF_NORMED)
        _, score, _, loc = cv2.minMaxLoc(res)
        ty, tx = sy + loc[1], sx + loc[0]
        dst = a[ty:ty + head.shape[0], tx:tx + head.shape[1]]
        al = head[..., 3:4] / 255; da = dst[..., 3:4] / 255
        oa = al + da * (1 - al)
        rgb = (head[..., :3] * al + dst[..., :3] * da * (1 - al)) / np.maximum(oa, 1e-3)
        a[ty:ty + head.shape[0], tx:tx + head.shape[1]] = np.concatenate([rgb, oa * 255], 2)
        Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(path(k))
        log.append({'frame': k, 'dx': int(tx - x0), 'dy': int(ty - y0), 'match': round(float(score), 3)})
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path))
    info.setdefault('headPatch', []).append({'donor': donor, 'box': [int(x0), int(y0), int(x1), int(y1)], 'frames': log})
    json.dump(info, open(info_path, 'w'), indent=1)
    print(json.dumps(log))


if __name__ == '__main__':
    main()
