"""Round 7 (the lead's review of round 6, 27 November 2026, 23:50 Seattle: old-walk4-3s passes below the collar, but its
head is not her older man: a smaller, realistic face invented by the repaint). Builds a loop from a passed loop's body and
his own head, frame by frame, with no repaint and no new clip:

    own_head.py --work DIR SRC_LOOP OUT_LOOP HEAD_KEY TURN [--ref LOOP]      (W = DIR/ages)

- His head: round 5's painting (HEAD_KEY, prep/old-walk3-in.png, the painting old-stand3 and old-walk3 share): its hair,
  face and ear (headup_warp.py's head box, not the collar), scaled to the loop (the loop's scale from its build.json, 0.6857)
  and turned TURN degrees counter-clockwise (chin up) about its neck point, rigidly. No other scaling.
- Per frame: SRC_LOOP's own head is taken out (every figure pixel above the collar's top row, and right of the collar in
  the collar's rows: the face and chin beside it; only the head's own paint, never the sweater or the waistcoat), his
  head is laid so that its collar's top-front corner (where the neck
  comes out) sits on the frame's, and turned further by the frame's own head turn against frame 0 (head_track.py, so the
  head still rides the step as the video drew it); the frame's collar is laid back on top; the gap between his chin and the
  collar (the alpha closed with a 25 px disc, only within the box round the collar's front corner) is filled from the paint
  round it: his neck.
- Clothes (with --ref, e.g. old-stand3): the collar's, the sweater's, the waistcoat's and the trousers' mean saturation and
  value over the whole loop are scaled to REF's (one gain per garment for every frame, so nothing flickers); hue is left.
Writes OUT_LOOP (frames, build.json with "ownHead"). Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import json
import os
import shutil
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import headup_warp as HW  # noqa: E402

W = workdir.init('ages')


def opt(name, default):
    v = workdir._take(name)
    return type(default)(v) if v is not None else default


def corner(collar):
    cy, cx = np.nonzero(collar)
    band = cy < cy.min() + 0.25 * (cy.max() - cy.min())
    return float(cx[band].max()), float(cy[band][np.argmax(cx[band])])


def garments(a):
    op, collar, skin = HW.parts(a)
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    cy, _ = np.nonzero(collar)
    body = op.copy(); body[:int(cy.min())] = False
    sweater = body & (h >= 35) & (h <= 62) & (s > 0.2) & (v > 0.6)
    vest = body & (h >= 10) & (h <= 45) & (s > 0.2) & (v <= 0.6) & (v > 0.15)
    ys = np.nonzero(op.any(1))[0]; top, bot = ys[0], ys[-1]
    trousers = vest.copy(); trousers[:top + int(0.55 * (bot - top))] = False
    vest[top + int(0.55 * (bot - top)):] = False
    return {'collar': collar, 'sweater': sweater, 'waistcoat': vest, 'trousers': trousers}, (h, s, v)


def main():
    ref = opt('--ref', '')
    src, out, key, turn = workdir.positional(__doc__, 4, 4)
    turn = float(turn)
    sd, od = os.path.join(W, src), os.path.join(W, out)
    if not os.path.isdir(sd):
        print('missing', sd); sys.exit(1)
    info = json.load(open(os.path.join(sd, 'build.json')))
    k = float(info['scale'])
    n = len([f for f in os.listdir(sd) if f.startswith('frame-')])
    # his head, at the loop's scale, turned level
    hk = np.asarray(Image.open(key if os.path.isabs(key) else os.path.join(W, 'prep', key)).convert('RGBA'))
    op, collar, skin = HW.parts(hk)
    hm = np.zeros(op.shape, bool); hm[HW.BOX[1]:HW.BOX[3], HW.BOX[0]:HW.BOX[2]] = True
    hm &= (hk[..., 3] > 0) & ~(cv2.dilate(collar.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)
    pm = hk.astype(np.float32); pm[..., :3] *= pm[..., 3:] / 255; pm *= hm[..., None]
    pm = cv2.resize(pm, (int(round(hk.shape[1] * k)), int(round(hk.shape[0] * k))), interpolation=cv2.INTER_AREA)
    kc = corner(cv2.resize(collar.astype(np.uint8), (pm.shape[1], pm.shape[0]), interpolation=cv2.INTER_NEAREST) > 0)
    neck = (HW.NECK[0] * k, HW.NECK[1] * k)
    track = json.load(open(os.path.join(sd, 'head_track.json')))['perFrame'] if os.path.exists(os.path.join(sd, 'head_track.json')) else None
    if os.path.exists(od):
        shutil.rmtree(od)
    os.makedirs(od)
    frames, log = [], []
    for f in range(n):
        a = np.asarray(Image.open(os.path.join(sd, f'frame-{f:02d}.png')).convert('RGBA')).copy()
        fop, fcol, _ = HW.parts(a)
        fc = corner(fcol)
        cy, cx = np.nonzero(fcol)
        # take out the frame's own head
        old = np.zeros(fop.shape, bool)
        old[:int(cy.min())] = fop[:int(cy.min())]
        for y in range(int(cy.min()), int(cy.max()) + 1):
            row = np.nonzero(fcol[y])[0]
            if len(row):
                old[y, row.max() + 1:] = fop[y, row.max() + 1:] | (a[y, row.max() + 1:, 3] > 0)
        old[:int(cy.min())] |= a[:int(cy.min()), :, 3] > 0
        old &= ~fcol
        # only the head's own paint goes (skin, hair, the face's lines): never the sweater or the waistcoat beside the collar
        g_, _ = garments(a)
        keep = g_['sweater'] | g_['waistcoat']
        keep[:int(fc[1]) + 15] = False                   # beside the collar's lower part only: the old nose and chin go
        old &= ~keep
        b = a.astype(np.float32); b[..., :3] *= b[..., 3:] / 255
        b[old] = 0
        # his head: turned about its neck, then moved so his collar corner lands on the frame's
        t = turn + (track[f]['headTurnDeg'] if track else 0.0)
        M = cv2.getRotationMatrix2D(neck, t, 1.0)
        M[0, 2] += fc[0] - kc[0]; M[1, 2] += fc[1] - kc[1]
        hp = cv2.warpAffine(pm, M, (a.shape[1], a.shape[0]), flags=cv2.INTER_CUBIC, borderValue=0)
        al = np.clip(hp[..., 3:], 0, 255) / 255
        b = hp + b * (1 - al)
        cm = fcol[..., None].astype(np.float32)
        orig = a.astype(np.float32); orig[..., :3] *= orig[..., 3:] / 255
        b = orig * cm + b * (1 - cm)
        A = np.clip(b[..., 3:], 0, 255)
        rgb = np.where(A > 0, b[..., :3] * 255 / np.maximum(A, 1e-3), 0)
        res = np.clip(np.concatenate([rgb, A], 2) + 0.5, 0, 255).astype(np.uint8)
        solid = (res[..., 3] > 128).astype(np.uint8)
        closed = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (25, 25)))
        gap = ((closed > 0) & (solid == 0)).astype(np.uint8)
        zone = np.zeros_like(gap)                         # only the neck, round the collar's front corner
        zone[int(fc[1]) - 40:int(fc[1]) + 45, int(fc[0]) - 50:int(fc[0]) + 40] = 1
        gap &= zone
        if gap.any():
            res[..., :3] = cv2.inpaint(np.ascontiguousarray(res[..., :3]), gap, 3, cv2.INPAINT_TELEA)
            res[..., 3][gap > 0] = 255
        frames.append(res)
        log.append({'frame': f, 'turn': round(t, 2), 'collarCorner': [round(fc[0], 1), round(fc[1], 1)], 'gapPx': int(gap.sum())})
    grade = None
    if ref:
        rd = os.path.join(W, ref)
        rf = [np.asarray(Image.open(os.path.join(rd, x)).convert('RGBA')) for x in sorted(os.listdir(rd)) if x.startswith('frame-')]

        def means(fr):
            acc = {}
            for a in fr[::5]:
                g, (h, s, v) = garments(a)
                for nm, m in g.items():
                    acc.setdefault(nm, [[], []]); acc[nm][0].append(s[m]); acc[nm][1].append(v[m])
            return {nm: (float(np.concatenate(x[0]).mean()), float(np.concatenate(x[1]).mean())) for nm, x in acc.items()}
        mr, mo = means(rf), means(frames)
        grade = {nm: {'sat': round(mr[nm][0] / mo[nm][0], 3), 'val': round(mr[nm][1] / mo[nm][1], 3),
                      'before': [round(mo[nm][0], 3), round(mo[nm][1], 3)], 'ref': [round(mr[nm][0], 3), round(mr[nm][1], 3)]}
                 for nm in mr}
        for i, a in enumerate(frames):
            g, _ = garments(a)
            hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
            for nm, m in g.items():
                hsv[..., 1][m] = np.clip(hsv[..., 1][m] * grade[nm]['sat'], 0, 255)
                hsv[..., 2][m] = np.clip(hsv[..., 2][m] * grade[nm]['val'], 0, 255)
            a[..., :3] = cv2.cvtColor(np.clip(hsv + 0.5, 0, 255).astype(np.uint8), cv2.COLOR_HSV2RGB_FULL)
    for f, a in enumerate(frames):
        Image.fromarray(a, 'RGBA').save(os.path.join(od, f'frame-{f:02d}.png'))
    info['loop'] = out
    info['ownHead'] = {'from': src, 'headKey': key, 'turn': turn, 'scale': k, 'grade': grade, 'frames': log}
    json.dump(info, open(os.path.join(od, 'build.json'), 'w'), indent=1)
    print(json.dumps({'grade': grade, 'gapPx': [min(x['gapPx'] for x in log), max(x['gapPx'] for x in log)]}))


if __name__ == '__main__':
    main()
