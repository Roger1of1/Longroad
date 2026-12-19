"""The child's run key, round 5 again (the lead's review of 27 November 2026, 19:45 Seattle: b1 took its paint AND its person
from the grown-up's run). Builds the inputs for a repaint where only the paint changes:

    child_compose.py --work DIR      (W = DIR/ages; reads and writes W/prep)

- child-run4pose-key.png: b1's running pose (prep/child-run3-key.png) with her child's head put back: the head (every figure
  pixel above the scarf, see child_measure.py) of the November key (prep/child-run-key.jpg, her child, 720 x 1280), scaled so
  that its height is the November head-to-figure ratio (0.170) of b1's figure, its neck row on b1's neck row and its face
  front on b1's face front; b1's own head is removed first. The clothes take the November hues: the jumper's saturation and
  value, the scarf's, scaled per pixel to the November means; the trousers 15 % darker.
- child-likeness.png: the November key as it is (her child large and whole, face included).
- middle-texture-coat.png: the grown-up's run repaint (prep/middle-texture-run.png) below its scarf only, so the brushwork
  is there but not his face.
Prints the measurements of the composed pose (child_measure.py). Exit codes: 0 done, 1 an input is missing.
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
import child_measure as CM  # noqa: E402

W = workdir.init('ages')
KEY = (8, 60, 250)


def figure_mask(a):
    r, g, b = a[..., 0].astype(int), a[..., 1].astype(int), a[..., 2].astype(int)
    fig = ~((b > 150) & (b - r > 90) & (b - g > 60))
    n, lab, st, _ = cv2.connectedComponentsWithStats(fig.astype(np.uint8), connectivity=8)
    keep = np.zeros_like(fig)
    for c in range(1, n):
        if st[c, cv2.CC_STAT_AREA] > 2000:
            keep |= lab == c
    return keep


def main():
    P = lambda n: os.path.join(W, 'prep', n)
    for n in ('child-run3-key.png', 'child-run-key.jpg', 'middle-texture-run.png'):
        if not os.path.exists(P(n)):
            print('missing', P(n)); sys.exit(1)
    pose = np.asarray(Image.open(P('child-run3-key.png')).convert('RGB')).copy()
    nov = np.asarray(Image.open(P('child-run-key.jpg')).convert('RGB'))
    mp, mn = CM.measure(P('child-run3-key.png')), CM.measure(P('child-run-key.jpg'))
    fp, fn = figure_mask(pose), figure_mask(nov)
    tp, tn = np.nonzero(fp.any(1))[0][0], np.nonzero(fn.any(1))[0][0]
    neck_p, neck_n = tp + mp['headH'], tn + mn['headH']
    # the November head, cut at its neck, scaled
    k = (mn['headH/figureH'] * mp['figureH']) / mn['headH']
    head = np.zeros(nov.shape[:2], bool); head[:neck_n] = fn[:neck_n]
    hy, hx = np.nonzero(head)
    crop = nov[hy.min():neck_n + 1, hx.min():hx.max() + 1]
    cm = head[hy.min():neck_n + 1, hx.min():hx.max() + 1]
    nh, nw = int(round(crop.shape[0] * k)), int(round(crop.shape[1] * k))
    crop = cv2.resize(crop, (nw, nh), interpolation=cv2.INTER_AREA)
    cm = cv2.resize(cm.astype(np.float32), (nw, nh), interpolation=cv2.INTER_AREA)
    # remove b1's head
    py, px = np.nonzero(fp[:neck_p])
    front_p = px.max()
    pose[:neck_p][fp[:neck_p]] = KEY
    # recolour the clothes towards the November hues
    hsv = cv2.cvtColor(pose, cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    body = fp.copy(); body[:neck_p] = False
    yel = body & (h >= 35) & (h <= 60) & (s > 0.15) & (v > 0.5)
    red = body & ((h < 7) | (h > 345)) & (s > 0.4) & (v > 0.35)
    brown = body & (h >= 5) & (h <= 35) & (s > 0.3) & (v < 0.75) & ~yel & ~red
    brown[:neck_p + int(0.35 * mp['figureH'])] = False
    for m, ks, kv in ((yel, mn['jumper']['sat'] / mp['jumper']['sat'], mn['jumper']['val'] / mp['jumper']['val']),
                      (red, mn['scarf']['sat'] / mp['scarf']['sat'], mn['scarf']['val'] / mp['scarf']['val']),
                      (brown, 1.0, 0.85)):
        hsv[..., 1][m] = np.clip(hsv[..., 1][m] * ks, 0, 255)
        hsv[..., 2][m] = np.clip(hsv[..., 2][m] * kv, 0, 255)
    pose = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB_FULL)
    # paste her child's head: neck on neck, face front on face front
    y0 = neck_p + 1 - nh
    x0 = front_p - (nw - 1)
    reg = pose[y0:y0 + nh, x0:x0 + nw].astype(np.float32)
    al = cm[..., None]
    pose[y0:y0 + nh, x0:x0 + nw] = np.clip(crop * al + reg * (1 - al) + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(pose).save(P('child-run4pose-key.png'))
    Image.open(P('child-run-key.jpg')).convert('RGB').save(P('child-likeness.png'))
    tex = np.asarray(Image.open(P('middle-texture-run.png')).convert('RGB'))
    mt = CM.measure(P('middle-texture-run.png'))
    ft = figure_mask(tex); tt = np.nonzero(ft.any(1))[0][0]
    cut = tt + mt['headH'] + int(0.04 * mt['figureH'])
    t2 = tex.copy(); t2[:cut] = KEY
    Image.fromarray(t2).save(P('middle-texture-coat.png'))
    print(json.dumps({'scale': round(k, 3), 'headPaste': [int(x0), int(y0), int(nw), int(nh)], 'textureCutRow': int(cut)}))
    print(json.dumps(CM.measure(P('child-run4pose-key.png'))))


if __name__ == '__main__':
    main()
