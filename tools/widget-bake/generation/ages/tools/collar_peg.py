"""Round 7 clean-up (the lead's review, 28 November 2026, 00:21 Seattle): in every frame of old-walk5-3s a small tan peg
(about 8 x 3 px) and a pale dot stick out into the background from under the collar's front lower tip; they are in neither
round 5's painting nor old-stand3. Also single detached specks in a few frames. Matte only: nothing is painted in.

    collar_peg.py --work DIR LOOP [--specks-only]     (W = DIR/ages; writes the frames in place; --specks-only for loops
                                                      without old-walk5-3s's peg, e.g. old-walk6-3s)

- The peg: in a 26 x 21 px box round the place the lead found it in frame 0 (x 196-206, y 150-156), moved with the
  collar's centre in each frame, the figure's thin parts (opaque pixels an opening with a 7 px disc removes; the peg is 4-5 px thick, or pieces not joined to the figure there) that
  are not the collar get alpha 0.
- Specks: pieces of alpha over 40 not joined edge to edge to the figure's largest such piece (4-connected) and under
  20 px get alpha 0 (the lead's frames 10, 22, 54, 58, 67, 71).
Prints and records per frame the pixels cut in W/LOOP/build.json ("collarPeg"). Exit codes: 0 done, 1 input missing, 2 usage.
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
    specks_only = workdir._take('--specks-only') is not None if False else ('--specks-only' in sys.argv and not sys.argv.remove('--specks-only'))
    (loop,) = workdir.positional(__doc__, 1, 1)
    d = os.path.join(W, loop)
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    log = []
    for k in range(n):
        p = os.path.join(d, f'frame-{k:02d}.png')
        a = np.asarray(Image.open(p).convert('RGBA')).copy()
        _, col, _ = HW.parts(a)
        cy, cx = np.nonzero(col)
        if k == 0:
            c0 = (cx.mean(), cy.mean())
        dx, dy = int(round(cx.mean() - c0[0])), int(round(cy.mean() - c0[1]))
        px, py = 201 + dx, 153 + dy
        zone = np.zeros(a.shape[:2], bool)
        zone[max(0, py - 10):py + 11, max(0, px - 12):px + 14] = True
        solid = (a[..., 3] > 0).astype(np.uint8)
        opaque = (a[..., 3] > 128).astype(np.uint8)          # the faint edge would make the peg read thicker than it is
        opened = cv2.morphologyEx(opaque, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7)))
        nl, lab, st, _ = cv2.connectedComponentsWithStats(opened, connectivity=8)
        body = lab == (1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA])))
        peg = zone & (solid > 0) & ~body & ~col
        if specks_only:
            peg[:] = False
        a[peg, 3] = 0
        fig = (a[..., 3] > 40).astype(np.uint8)
        nl, lab, st, _ = cv2.connectedComponentsWithStats(fig, connectivity=4)   # a speck touching only at a corner is detached
        big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
        specks = 0
        for c in range(1, nl):
            if c != big and st[c, cv2.CC_STAT_AREA] < 20:
                a[lab == c, 3] = 0; specks += int(st[c, cv2.CC_STAT_AREA])
        Image.fromarray(a, 'RGBA').save(p)
        log.append({'frame': k, 'pegPx': int(peg.sum()), 'speckPx': specks, 'corner': [px, py]})
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path)); info['collarPeg'] = log
    json.dump(info, open(info_path, 'w'), indent=1)
    pg = [x['pegPx'] for x in log]
    print(json.dumps({'pegPx': [min(pg), max(pg)], 'specksIn': [x['frame'] for x in log if x['speckPx']]}))


if __name__ == '__main__':
    main()
