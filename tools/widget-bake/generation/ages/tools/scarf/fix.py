"""Hold the scarf still: every frame takes, inside one fixed zone, the master's pixels carried by the torso's motion.

Usage: fix.py <loop name> [--out DIR]   (settings in config.py; the track from track/<loop>.json, finetrack.py)

1. The master is frame 0 in all seven loops (the illustrator's still for the child's anchored loops; for `stand` and the
   grown-up, the frame whose tail hangs nearest to rest). It is fixed once, in its own coordinates.
2. The carry: the torso track (finetrack.py: shift + turn about the neck and shoulders, per frame). A loop whose track
   never moves the scarf by IDENTITY_PX or more is carried by the identity: the master's bytes themselves (the five
   loops whose body does not move at the neck). For the two yawns the carry is the track's rigid motion, except within
   junction_radius px of the point where the tail's outline meets the collar's lobe, where it fades (cosine) into the
   lobe's own shift (lobetrack.py), so the tail's root stays attached to the collar, which moves with the head.
3. The zone, one mask in frame coordinates for the whole loop (never cut per frame):
   - identity loops: every place near the scarf's paint (all frames' and the master's) where some frame differs from
     the master by more than tau (premultiplied RGBA) or has any paint where the master has none, joined to the
     scarf's own moving paint: the swinging tail, its outline and faintest fringe, its shading on the coat. Its edge
     therefore falls where the frames already agree with the master (within tau);
   - the yawns: the tail's whole paint (red, pale highlights and outline) in every frame and in the carried master,
     grown r px, and in the air (away from the coat and the collar) grown air px; the collar and the head are kept out
     (keep polygons, traced along the collar's lower outline, where the collar hides the tail's root);
   - closed, holes filled, grown margin px, minus the keep polygons. Its weight w rises from 0 at its edge to 1 over
     feather px, inside the zone only.
4. Frame f = w * carried master + (1 - w) * frame f, in premultiplied RGBA. w = 0 keeps the frame's bytes exactly;
   where the carry is the identity and w = 1, the master's bytes are copied exactly.
Writes <out>/<loop>/frame-NN.png (same size, RGBA, same names) with build.json copied unchanged, and
<out>/zones/<loop>.png (the zone's weight), <loop>-w.npy, <loop>-D.npy and <loop>.json (its numbers).
"""
import json
import os
import shutil
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, WORK, frames_of, build_of
from carry import premultiply, unpremultiply, carry_prem, carry_mask, field_maps, carry_prem_field, carry_mask_field
from config import LOOPCFG, ZONECFG
from scarfmask import hsv
from scarfmask2 import scarf_mask, scarf_paint, box_mask

IDENTITY_PX = 0.1


def disc(r):
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))


def fill_holes(m):
    inv = (~m).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(inv, connectivity=4)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])).tolist())
    out = m.copy()
    for k in range(1, n):
        if k not in border:
            out |= lab == k
    return out


def poly_mask(shape, origin, pts):
    ox, oy = origin
    m = np.zeros(shape, np.uint8)
    p = np.array([[ox + x, oy + y] for x, y in pts], np.float64)
    cv2.fillPoly(m, [np.round(p * 16).astype(np.int32)], 1, lineType=cv2.LINE_8, shift=4)
    return m.astype(bool)


def max_motion(track, centre, pts):
    """Largest displacement (px) the track gives any of pts (canvas coordinates) over the loop."""
    C = np.asarray(centre, np.float64)
    worst = 0.0
    for t in track:
        th = np.deg2rad(t['turn'])
        R = np.array([[np.cos(th), -np.sin(th)], [np.sin(th), np.cos(th)]])
        d = (pts - C) @ R.T + C + np.array([t['dx'], t['dy']]) - pts
        worst = max(worst, float(np.hypot(d[:, 0], d[:, 1]).max()))
    return worst


def main():
    name = sys.argv[1]
    out_root = sys.argv[sys.argv.index('--out') + 1] if '--out' in sys.argv else WORK
    src = LOOPS[name]
    fr, paths = frames_of(src)
    n = len(fr)
    H, W = fr[0].shape[:2]
    origin = build_of(src)['originPx']
    cfg = dict(LOOPCFG[name])
    zc = ZONECFG[name]
    mi = zc.get('master', 0)
    M8 = fr[mi]
    Mp = premultiply(M8)
    tr = json.load(open(os.path.join(WORK, 'track', f'{name}.json')))
    C = tr['centrePx']
    track = tr['frames']

    # scarf paint per frame (measurement only) and the master's, carried
    masks = np.stack([scarf_mask(f, origin, cfg) for f in fr])
    ys, xs = np.nonzero(masks[mi])
    moved = max_motion(track, C, np.stack([xs, ys], axis=1).astype(np.float64))
    identity = moved < IDENTITY_PX
    if identity:
        track = [dict(t, dx=0.0, dy=0.0, turn=0.0) for t in track]
    # the carry: the torso's rigid track; for the yawns, near the junction of the tail and the collar's lobe, blended
    # (cosine over junction_radius px) into the lobe's own shift (lobetrack.py), so the tail's root meets the lobe
    alpha, lobe = None, None
    if not identity and 'junction' in zc:
        jx, jy = origin[0] + zc['junction'][0], origin[1] + zc['junction'][1]
        yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
        dist = np.hypot(xx - jx, yy - jy)
        alpha = 0.5 * (1 + np.cos(np.pi * np.minimum(dist / zc['junction_radius'], 1.0)))
        lobe = json.load(open(os.path.join(WORK, 'track', f'{name}-lobe.json')))['frames']
    maps = []
    for f, t in enumerate(track):
        if identity:
            maps.append(None)
        else:
            sh = (lobe[f]['dx'], lobe[f]['dy']) if lobe is not None else None
            maps.append(field_maps((H, W), t['dx'], t['dy'], t['turn'], C, alpha, sh))

    def still(f):
        t = track[f]
        sh = (0, 0) if lobe is None else (lobe[f]['dx'], lobe[f]['dy'])
        return maps[f] is None or (t['dx'] == 0 and t['dy'] == 0 and t['turn'] == 0 and sh[0] == 0 and sh[1] == 0)

    def carry_img(f):
        return Mp.copy() if still(f) else carry_prem_field(Mp, maps[f])

    def carry_msk(m, f):
        return m.astype(np.float32) if maps[f] is None else carry_mask_field(m.astype(np.float32), maps[f])

    footprint = masks.any(axis=0)
    for f in range(n):
        footprint |= carry_msk(masks[mi], f) > 0.5

    # carried masters, premultiplied float (identity: the master itself)
    carried = [carry_img(f) for f in range(n)]
    Fp = [premultiply(f) for f in fr]
    D = np.zeros((H, W), np.float32)
    for f in range(n):
        D = np.maximum(D, np.abs(carried[f] - Fp[f]).max(axis=2))

    R, TAU, MARGIN, FEATHER = zc['r'], zc['tau'], zc['margin'], zc['feather']
    keep = np.zeros((H, W), bool)
    for poly in zc.get('keep', []):
        keep |= poly_mask((H, W), origin, poly)
    if identity and TAU is not None:
        # static body: the zone is where the frames differ from the master near the scarf, joined to the scarf's own
        # moving paint; its edge then falls where they agree (D <= TAU), MARGIN px out
        near = cv2.dilate(footprint.astype(np.uint8), disc(zc.get('near', 14))).astype(bool) & ~keep
        # also any paint at all where the master has none (the old tail's faintest fringe, alpha 1..8, which the
        # level test alone would leave behind for the widget's dithered alpha to pick up)
        amax = np.max(np.stack([f[..., 3] for f in fr]), axis=0)
        mv = ((D > TAU) | ((amax > 0) & (M8[..., 3] == 0))) & near
        seed = footprint & (D > zc.get('seed', 32))
        k, lab, st, _ = cv2.connectedComponentsWithStats(mv.astype(np.uint8), connectivity=8)
        hit = np.unique(lab[seed & mv])
        hit = [h for h in hit if h > 0 and st[h, cv2.CC_STAT_AREA] >= zc.get('island', 30)]
        Z0 = np.isin(lab, hit)
    else:
        # moving body: the tail's whole paint (red, its pale highlights and its outline; scarf_paint) in every frame
        # and in the master carried to every frame, the collar and head kept out, grown R px; in the air (far from
        # the body's paint: the coat's yellow and anything outside the scarf box in every carried master, and the
        # kept collar) grown AIR px, so the old tail's soft fringe goes with it
        tail = np.zeros((H, W), bool)
        for f in range(n):
            tail |= scarf_paint(fr[f], origin, cfg, keep)
        mpaint = scarf_paint(M8, origin, cfg, keep)
        for f in range(n):
            tail |= carry_msk(mpaint, f) > 0.02
        tail &= ~keep
        Z0 = cv2.dilate(tail.astype(np.uint8), disc(R)).astype(bool)
        if zc.get('air', 0) > 0:
            hh, ss, vv = hsv(M8[..., :3])
            yellow = (hh >= 35) & (hh <= 70) & (ss >= 0.12) & (vv >= 0.5)
            mbody = (M8[..., 3] > 16) & (yellow | ~box_mask((H, W), origin, cfg['scarf_box']))
            body = keep.copy()
            for f in range(n):
                body |= carry_msk(mbody, f) > 0.02
            far = ~cv2.dilate(body.astype(np.uint8), disc(zc.get('air_gap', 4))).astype(bool)
            Z0 |= cv2.dilate(tail.astype(np.uint8), disc(zc['air'])).astype(bool) & far
        Z0 &= ~keep
    Z0 = cv2.morphologyEx(Z0.astype(np.uint8), cv2.MORPH_CLOSE, disc(2)).astype(bool)
    Z0 = fill_holes(Z0)
    Z = cv2.dilate(Z0.astype(np.uint8), disc(MARGIN)).astype(bool) if MARGIN > 0 else Z0
    Z &= ~keep
    # weight: 0 outside, rising to 1 over FEATHER px inside
    dist = cv2.distanceTransform(Z.astype(np.uint8), cv2.DIST_L2, 5)
    w = np.clip(dist / float(FEATHER), 0, 1).astype(np.float32) if FEATHER > 0 else Z.astype(np.float32)
    w[~Z] = 0

    # composite
    od = os.path.join(out_root, name)
    os.makedirs(od, exist_ok=True)
    changed = []
    for f in range(n):
        F8 = fr[f]
        C8 = M8 if still(f) else unpremultiply(carried[f])
        O = F8.copy()
        full = (w >= 1.0)
        part = (w > 0) & (w < 1.0)
        O[full] = C8[full]
        # partial weights: premultiplied blend, only where the two differ
        diff = (C8 != F8).any(axis=2)
        sel = part & diff
        if sel.any():
            wp = w[sel][:, None]
            blend = wp * carried[f][sel] + (1 - wp) * Fp[f][sel]
            O[sel] = unpremultiply(blend[None])[0]
        same_src = part & ~diff
        O[same_src] = F8[same_src]
        outside = (w == 0)
        assert (O[outside] == F8[outside]).all()
        changed.append(int((O != F8).any(axis=2).sum()))
        p = os.path.join(od, os.path.basename(paths[f]))
        if (O == F8).all():
            shutil.copyfile(paths[f], p)
        else:
            Image.fromarray(O, 'RGBA').save(p)
    shutil.copyfile(os.path.join(src, 'build.json'), os.path.join(od, 'build.json'))

    zd = os.path.join(out_root, 'zones')
    os.makedirs(zd, exist_ok=True)
    np.save(os.path.join(zd, f'{name}-w.npy'), w)
    Image.fromarray((w * 255).astype(np.uint8)).save(os.path.join(zd, f'{name}.png'))
    ring = Z & ~cv2.erode(Z.astype(np.uint8), disc(1)).astype(bool)
    info = dict(loop=name, master=mi, identity=bool(identity), maxTrackMotionPx=round(moved, 3),
                zonePx=int(Z.sum()), fullPx=int((w >= 1).sum()), featherPx=int(((w > 0) & (w < 1)).sum()),
                zoneBoxAboutOrigin=None, edgeDisagreement=dict(
                    median=float(np.median(D[ring])), p99=float(np.percentile(D[ring], 99)), max=float(D[ring].max())),
                changedPerFrame=changed, settings=zc)
    ys, xs = np.nonzero(Z)
    ox, oy = origin
    info['zoneBoxAboutOrigin'] = [int(np.floor(xs.min() - ox)), int(np.ceil(xs.max() + 1 - ox)),
                                  int(np.floor(ys.min() - oy)), int(np.ceil(ys.max() + 1 - oy))]
    json.dump(info, open(os.path.join(zd, f'{name}.json'), 'w'), indent=1)
    np.save(os.path.join(zd, f'{name}-D.npy'), D)
    print(json.dumps({k: v for k, v in info.items() if k != 'settings'}))


if __name__ == '__main__':
    main()
