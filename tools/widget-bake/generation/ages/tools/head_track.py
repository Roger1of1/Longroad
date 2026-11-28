"""The older man's head and back hand through a loop (round 6: the face must stay level in every frame; the hand on his back
must not move).

    head_track.py --work DIR LOOP [REF_IMAGE]      (W = DIR/ages; prints JSON and writes W/LOOP/head_track.json)

Per frame:
- headTurnDeg: how far the head (hair and face above the collar's lowest row) is turned against frame 0, by silhouette
  matching (headup_warp.turn_against; + = chin up). With REF_IMAGE (the key painting) also frame 0's turn against it.
- eyeAboveShoulderPx: the eye's centre (the largest blob of dark pixels inside the face's skin, its outline left out) above the collar's top-front
  corner (where the neck comes out over the shoulders), in loop px; a head that sinks shows as this falling; also the
  head's top (the figure's top row) above the same point.
- handVsCollarPx: the back hand's centre (skin pixels behind the collar's back edge, below the collar) against the
  collar's centre, x and y.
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


def one(a):
    op, collar, skin = HW.parts(a)
    cy, cx = np.nonzero(collar)
    band = cy < cy.min() + 0.25 * (cy.max() - cy.min())
    nx, ny = cx[band].max(), cy[band][np.argmax(cx[band])]
    head = np.zeros_like(op); head[:int(cy.max())] = op[:int(cy.max())]
    head[:, :int(cx.mean())] = False
    g = a[..., :3].astype(int).max(2)
    face = cv2.morphologyEx((skin & head).astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))) > 0
    face = cv2.erode(face.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0       # inside the face, not its outline
    dark = face & (g < 70)
    n_, lab, st, _ = cv2.connectedComponentsWithStats(dark.astype(np.uint8), connectivity=8)
    dark = lab == (1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))) if n_ > 1 else dark   # the pupil: the largest dark blob
    ey, ex = np.nonzero(dark)
    eye = (float(ex.mean()), float(ey.mean())) if len(ey) else (np.nan, np.nan)
    hand = skin & ~head.astype(bool)
    hand[:int(cy.max())] = False
    hand[:, int(cx.min()) + 15:] = False
    hy, hx = np.nonzero(hand)
    hc = (float(hx.mean() - cx.mean()), float(hy.mean() - cy.mean())) if len(hy) > 20 else (np.nan, np.nan)
    ys = np.nonzero(op.any(1))[0]
    return {'eyeAboveShoulderPx': round(ny - eye[1], 1), 'headTopAboveShoulderPx': int(ny - ys[0]), 'handVsCollarPx': [round(hc[0], 1), round(hc[1], 1)],
            'handPx': int(len(hy))}


def main():
    args = workdir.positional(__doc__, 1, 2)
    d = os.path.join(W, args[0])
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    fr = [np.asarray(Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA')) for k in range(n)]
    rows = []
    for k, a in enumerate(fr):
        r = {'frame': k, 'headTurnDeg': HW.turn_against(fr[0], a, 'head')[0]}
        r.update(one(a))
        rows.append(r)
    rec = {'perFrame': rows}
    if len(args) > 1:
        rec['frame0VsKey'] = HW.turn_against(np.asarray(Image.open(args[1]).convert('RGB')), fr[0], 'head')
    ht = [r['headTurnDeg'] for r in rows]; ea = [r['eyeAboveShoulderPx'] for r in rows]
    hx = [r['handVsCollarPx'][0] for r in rows if not np.isnan(r['handVsCollarPx'][0])]
    hy = [r['handVsCollarPx'][1] for r in rows if not np.isnan(r['handVsCollarPx'][1])]
    tp = [r['headTopAboveShoulderPx'] for r in rows]
    rec['summary'] = {'headTurnRange': [min(ht), max(ht)], 'eyeAboveShoulderRange': [min(ea), max(ea)],
                      'headTopAboveShoulderRange': [min(tp), max(tp)],
                      'handXRange': [min(hx), max(hx)] if hx else None, 'handYRange': [min(hy), max(hy)] if hy else None,
                      'framesWithHand': len(hx)}
    json.dump(rec, open(os.path.join(d, 'head_track.json'), 'w'), indent=1)
    print(json.dumps(rec['summary']), json.dumps(rec.get('frame0VsKey')))


if __name__ == '__main__':
    main()
