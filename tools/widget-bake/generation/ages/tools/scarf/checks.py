"""Checks of one fixed loop against its original (numbers for REPORT.md).

Usage: checks.py <loop> <after root>   (writes <after root>/checks/<loop>.json and prints a summary)

- zone: changed pixels per frame inside the zone (weight > 0) and outside it (must be 0), byte for byte (RGBA);
- holes: the see-through holes of holes.py (pixels below alpha 250 that the outside cannot reach) per frame, before and
  after; every hole after the fix is checked against the original frame's holes and the carried master's holes; a
  hole in neither is new;
- leftover: any paint in a ring just outside the zone, away from the master's paint (an old tail's fringe left behind);
- seam: the step from frame 29 to frame 0 against the median and largest step (mean absolute difference of
  premultiplied RGBA over the canvas, 0..255), before and after; and the same inside the zone's box only;
- palindrome: whether frame k equals frame 30 - k, before and after.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, frames_of, build_of
from carry import premultiply


def holes(a, A=250):
    opaque = a >= A
    inv = Image.fromarray(((~opaque) * 255).astype(np.uint8))
    pad = Image.new('L', (inv.width + 2, inv.height + 2), 255)
    pad.paste(inv, (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 128)
    outside = np.asarray(pad)[1:-1, 1:-1] == 128
    return ~opaque & ~outside


def steps(fr):
    p = [premultiply(f) for f in fr]
    s = [float(np.abs(p[(i + 1) % len(p)] - p[i]).mean()) for i in range(len(p))]
    return s  # s[i]: step from frame i to frame i+1; s[-1]: the seam 29 -> 0


def main():
    name, root = sys.argv[1], sys.argv[2]
    before, _ = frames_of(LOOPS[name])
    after, _ = frames_of(os.path.join(root, name))
    ox, oy = build_of(LOOPS[name])['originPx']
    w = np.load(os.path.join(root, 'zones', f'{name}-w.npy'))
    Z = w > 0
    n = len(before)
    res = dict(loop=name)
    inside, outside = [], []
    for b, a in zip(before, after):
        assert a.shape == b.shape and a.dtype == np.uint8
        ch = (a != b).any(axis=2)
        inside.append(int((ch & Z).sum()))
        outside.append(int((ch & ~Z).sum()))
    res['zone'] = dict(px=int(Z.sum()), changedInside=inside, changedOutsideTotal=int(sum(outside)))
    # holes
    hb = [holes(f[..., 3]) for f in before]
    ha = [holes(f[..., 3]) for f in after]
    master_holes = hb[0]
    new = []
    for f in range(n):
        extra = ha[f] & ~hb[f]
        # a hole the master has (the fix carries the master's own gaps) is not new; allow 1 px for the carry
        mh = cv2.dilate(master_holes.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool)
        new.append(int((extra & ~mh).sum()))
    res['holes'] = dict(beforePxPerFrame=[int(h.sum()) for h in hb], afterPxPerFrame=[int(h.sum()) for h in ha],
                        framesWithHolesBefore=int(sum(h.any() for h in hb)), framesWithHolesAfter=int(sum(h.any() for h in ha)),
                        newPxPerFrame=new)
    # leftover old tail outside the zone: any paint (alpha > 0) in a 6 px ring outside the zone, at least 2 px from
    # the master's (frame 0's) paint, in any frame: the old tail's faintest fringe left behind (the widget's dithered
    # alpha could turn even alpha 1..3 into a dark dot). Counted for the fixed loop and, for comparison, the original.
    ring = cv2.dilate(Z.astype(np.uint8), np.ones((13, 13), np.uint8)).astype(bool) & ~Z
    farm = ~cv2.dilate((after[0][..., 3] > 0).astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool)
    la = [int((ring & farm & (f[..., 3] > 0)).sum()) for f in after]
    lb = [int((ring & farm & (f[..., 3] > 0)).sum()) for f in before]
    ma = max(int(f[..., 3][ring & farm].max()) if (ring & farm).any() else 0 for f in after)
    res['leftover'] = dict(pxFramesAfter=sum(la), maxAlphaAfter=ma, pxFramesBefore=sum(lb))
    # seam
    sb, sa = steps(before), steps(after)
    res['seam'] = dict(before=dict(seam=round(sb[-1], 4), median=round(float(np.median(sb)), 4), max=round(max(sb), 4)),
                       after=dict(seam=round(sa[-1], 4), median=round(float(np.median(sa)), 4), max=round(max(sa), 4)),
                       stepsBefore=[round(v, 4) for v in sb], stepsAfter=[round(v, 4) for v in sa])
    ys, xs = np.nonzero(Z)
    sl = (slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1))
    zb = steps([f[sl] for f in before])
    za = steps([f[sl] for f in after])
    res['seamZoneBox'] = dict(before=dict(seam=round(zb[-1], 4), median=round(float(np.median(zb)), 4), max=round(max(zb), 4)),
                              after=dict(seam=round(za[-1], 4), median=round(float(np.median(za)), 4), max=round(max(za), 4)))
    res['palindrome'] = dict(before=all((before[k] == before[n - k]).all() for k in range(1, n // 2)),
                             after=all((after[k] == after[n - k]).all() for k in range(1, n // 2)))
    os.makedirs(os.path.join(root, 'checks'), exist_ok=True)
    json.dump(res, open(os.path.join(root, 'checks', f'{name}.json'), 'w'), indent=1)
    print(f"{name}: zone {res['zone']['px']} px; changed inside per frame {min(inside)}..{max(inside)}, outside {sum(outside)}")
    print(f"   holes: frames with holes {res['holes']['framesWithHolesBefore']} -> {res['holes']['framesWithHolesAfter']}; "
          f"px per frame before {min(res['holes']['beforePxPerFrame'])}..{max(res['holes']['beforePxPerFrame'])}, after "
          f"{min(res['holes']['afterPxPerFrame'])}..{max(res['holes']['afterPxPerFrame'])}; new (in neither the frame nor the master) {sum(new)}")
    print(f"   leftover paint near the zone: {res['leftover']}")
    print(f"   seam (canvas): before {res['seam']['before']}, after {res['seam']['after']}")
    print(f"   seam (zone box): before {res['seamZoneBox']['before']}, after {res['seamZoneBox']['after']}")
    print(f"   palindrome: {res['palindrome']}")


if __name__ == '__main__':
    main()
