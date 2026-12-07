"""Round 8's checks on a loop built with head_place.py --layer (the lead, 28 November 2026, 00:31 Seattle), every frame:

    round8_checks.py --work DIR LOOP HEADLAYER SCALE REF_LOOP     (W = DIR/ages; REF_LOOP old-walk4-3s; writes LOOP/round8_checks.json)

- jawToCollarPx: the neck that shows at the front: the vertical distance from the jaw's lowest point in the 30 px behind
  the chin (columns where the placed head's lowest pixel is skin, not hair) down to the top of the collar's front-most
  column under the head (within 70 px behind the chin). No collar lies under the front of the jaw itself. (Measured
  column by column, the collar's tall back, behind the neck and partly under the hair, reads as a negative gap.)
- collarOverHairPx: pixels of the placed head layer's hair (grey) that the frame shows as collar red.
- carriage: hair centre ahead of / above the ground origin, face front ahead (carriage.py), against REF_LOOP frame 0.
- hair size (hair_measure.py) and the top of the head over the ground.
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
import carriage as CA  # noqa: E402
import hair_measure as HM  # noqa: E402

W = workdir.init('ages')


def main():
    loop, layer, scale, ref = workdir.positional(__doc__, 4, 4)
    scale = float(scale)
    d = os.path.join(W, loop)
    info = json.load(open(os.path.join(d, 'build.json')))
    place = info['headPlace8']['frames']
    x = np.asarray(Image.open(os.path.join(W, 'prep', layer)).convert('RGBA'))
    im = np.asarray(Image.fromarray(x, 'RGBA').resize((round(x.shape[1] * scale), round(x.shape[0] * scale)), Image.LANCZOS))
    ys, xs = np.nonzero(im[..., 3] > 20)
    lay = im[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    lm = lay[..., 3] > 128
    hsv = cv2.cvtColor(np.ascontiguousarray(lay[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    hair = lm & (hsv[..., 1] < 0.15 * 255) & (hsv[..., 2] > 0.45 * 255)
    H = lm.shape[0]
    low = lm.copy(); low[:int(H * 0.66)] = False
    chin_x = int(np.nonzero(low.any(0))[0].max())
    jaw_cols, jaw_bot = [], {}
    for c in range(chin_x - 60, chin_x - 2):
        hc = np.nonzero(lm[:, c])[0]
        if len(hc) and not hair[hc.max(), c] and hc.max() > H * 0.6:
            jaw_cols.append(c); jaw_bot[c] = int(hc.max())
    ref_o = json.load(open(os.path.join(W, ref, 'build.json')))['originPx']
    ref_c = CA.measure(Image.open(os.path.join(W, ref, 'frame-00.png')).convert('RGBA'), ref_o)
    origin = info['originPx']
    rows = []
    for k, pl in enumerate(place):
        a = np.asarray(Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA'))
        _, col, _ = HW.parts(a)
        gaps = []
        # the collar's front-most column under the head (within 70 px behind the chin), and the jaw's lowest point in the
        # front 30 px: the vertical distance between them is the neck that shows at the front
        cols_ = [c for c in range(chin_x - 70, chin_x + 1) if 0 <= pl['x'] + c < a.shape[1] and col[:, pl['x'] + c].any()]
        front_jaw = [jaw_bot[c] for c in jaw_cols if c >= chin_x - 30]
        if cols_ and front_jaw:
            cf = max(cols_)
            gaps.append(int(np.nonzero(col[:, pl['x'] + cf])[0].min() - (pl['y'] + max(front_jaw)) - 1))
        hy, hx = np.nonzero(hair)
        fy_, fx_ = hy + pl['y'], hx + pl['x']
        ok = (fy_ < a.shape[0]) & (fx_ < a.shape[1])
        over = int(col[fy_[ok], fx_[ok]].sum())
        c_ = CA.measure(a, origin)
        h_ = HM.measure(a)
        rows.append({'frame': k, 'jawToCollarPx': min(gaps) if gaps else None, 'collarOverHairPx': over,
                     'hairAhead': c_['hairAhead'], 'hairAbove': c_['hairAbove'], 'faceFrontAhead': c_['faceFrontAhead'],
                     'hairPx': h_['hairPx'], 'axes': h_['axes'], 'headTopOverGround': h_['headTopOverGround']})
    g = [r['jawToCollarPx'] for r in rows if r['jawToCollarPx'] is not None]
    summ = {'jawToCollarPx': [min(g), max(g)] if g else None, 'framesWithCollarUnderJaw': len(g),
            'framesNoCollarUnderJaw': len(rows) - len(g),
            'collarOverHairPx': [min(r['collarOverHairPx'] for r in rows), max(r['collarOverHairPx'] for r in rows)],
            'hairAhead': [min(r['hairAhead'] for r in rows), max(r['hairAhead'] for r in rows)],
            'faceFrontAhead': [min(r['faceFrontAhead'] for r in rows), max(r['faceFrontAhead'] for r in rows)],
            'hairPx': [min(r['hairPx'] for r in rows), max(r['hairPx'] for r in rows)],
            'headTopOverGround': [min(r['headTopOverGround'] for r in rows), max(r['headTopOverGround'] for r in rows)],
            'ref': {'loop': ref, 'frame0': ref_c}}
    json.dump({'perFrame': rows, 'summary': summ}, open(os.path.join(d, 'round8_checks.json'), 'w'), indent=1)
    print(json.dumps(summ))


if __name__ == '__main__':
    main()
