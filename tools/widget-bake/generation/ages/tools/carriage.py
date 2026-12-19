"""The older man's head carriage, the lead's round-8 ruler (28 November 2026, 00:31 Seattle): on one ruler per frame, origin
at the loop's ground point (build.json originPx), the hair's centre (hair_measure.py's region) ahead of and above the
origin, the face's front (the figure's right-most pixel in the head's rows) ahead of it, and the gap between the jaw's
underside and the collar's top edge at the front (rows of skin-or-face pixels between the chin and the collar, in the
column band 0-12 px behind the face's front: the lowest face pixel to the highest collar pixel there).

    carriage.py --work DIR LOOP [FRAME ...]      (W = DIR/ages; all frames when none are given)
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


def measure(a, origin):
    a = np.asarray(a)
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    s, v = hsv[..., 1] / 255, hsv[..., 2] / 255
    op = a[..., 3] > 128
    grey = op & (s < 0.15) & (v > 0.45) & (v < 0.92); grey[a.shape[0] // 2:] = False
    n, lab, st, _ = cv2.connectedComponentsWithStats(grey.astype(np.uint8), connectivity=8)
    hair = lab == (1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA])))
    hy, hx = np.nonzero(hair)
    _, col, skin = HW.parts(a)
    cy, cx = np.nonzero(col)
    head_rows = slice(int(hy.min()), int(cy.min()) + 40)
    face_front = int(np.nonzero(op[head_rows].any(0))[0].max())
    # jaw to collar at the front: columns 0-12 px behind the face's front
    gaps = []
    for x in range(face_front - 12, face_front + 1):
        colx = np.nonzero(col[:, x])[0]
        facex = np.nonzero((op[:, x]) & ~col[:, x])[0]
        if len(colx) and len(facex):
            ctop = colx.min()
            above = facex[facex < ctop]
            if len(above):
                # the face's lowest pixel above the collar, skipping the neck: the chin is where skin turns into a run
                gaps.append(int(ctop - above.max() - 1))
    return {'hairAhead': round(float(hx.mean() - origin[0]), 1), 'hairAbove': round(float(origin[1] - hy.mean()), 1),
            'faceFrontAhead': int(face_front - origin[0]), 'jawToCollarPx': max(gaps) if gaps else None}


def main():
    args = workdir.positional(__doc__, 1, 100)
    d = os.path.join(W, args[0])
    origin = json.load(open(os.path.join(d, 'build.json')))['originPx']
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    frames = [int(x) for x in args[1:]] or list(range(n))
    out = {k: measure(Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA'), origin) for k in frames}
    print(json.dumps(out if len(frames) < 6 else {'n': len(out), 'hairAhead': [min(v['hairAhead'] for v in out.values()), max(v['hairAhead'] for v in out.values())], 'faceFrontAhead': [min(v['faceFrontAhead'] for v in out.values()), max(v['faceFrontAhead'] for v in out.values())]}))
    return out


if __name__ == '__main__':
    main()
