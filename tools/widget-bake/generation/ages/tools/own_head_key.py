"""Round 7: the key painting with his own head (the lead's review of round 6, 27 November 2026, 23:50 Seattle).

    own_head_key.py --work DIR compose BODY HEAD TURN OUT        (W = DIR/ages; files in W/prep)
    own_head_key.py --work DIR restore REPAINT COMPOSED TURN OUT  (REPAINT in W/clips; writes W/prep/OUT-key.png, -in.png)
    own_head_key.py --work DIR grade NAME REF_LOOP                (the clothes to REF_LOOP's colours; the head untouched)
    own_head_key.py --work DIR compose8 BODY HEAD TURN DX DY STROKE OUT   (round 8: see compose8)

compose: BODY (pose A, prep/old-walk4-in.png) loses its own head (every figure pixel above the collar's top row, and right
  of the collar down to 48 px below the collar's top-front corner, never the collar or the sweater's yellow); HEAD (round 5's painting,
  prep/old-walk3-in.png: the head old-stand3 and old-walk3 share) is cut with headup_warp.py's head box, scaled by BODY's
  scale against HEAD's (both prepped at 0.70 px a unit, so 1.0: his own size), turned TURN degrees (chin up) about its neck
  point and moved so its collar's top-front corner sits on BODY's; BODY's collar is laid on top; under his chin (below row 430) only what lies inside
  the outline of his face and hair (holes filled, so the mouth stays) is kept from round 5 (the collar's brown shadow there would read as stubble); his neck (the gap between chin and collar) is filled
  from the paint round it; specks under 200 px not joined to the figure are dropped. Written on the blue key
  for the repaint of the join (OUT-key.png) and as RGBA (OUT-in.png), with the head's mask (OUT-headmask.png).
restore: the repaint (2K) is matted and brought back to the key's frame by the figure's box; its own head is taken out (as
  in compose) and his head is laid on the repaint's own collar corner, rigidly (the repaint may only change the join: the
  neck, the collar's edge; it moved the head forward and redrew the face, so nothing of its head is kept).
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
KEY = (8, 60, 250)
P = lambda n: os.path.join(W, 'prep', n)


def corner(collar):
    cy, cx = np.nonzero(collar)
    band = cy < cy.min() + 0.25 * (cy.max() - cy.min())
    return float(cx[band].max()), float(cy[band][np.argmax(cx[band])])


def head_layer(hk, turn, target_corner, shape, trim_shadow=True, ref=None):
    op, collar, _ = HW.parts(hk if ref is None else ref)      # the collar (and its corner) of the unedited painting
    hm = np.zeros(op.shape, bool); hm[HW.BOX[1]:HW.BOX[3], HW.BOX[0]:HW.BOX[2]] = True
    hm &= (hk[..., 3] > 0) & ~(cv2.dilate(collar.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)
    # under the chin round 5's painting carries the collar's brown shadow: below 430 only what lies inside the face stays
    hsv = cv2.cvtColor(np.ascontiguousarray(hk[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    hh, ss, vv = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    skin_ = (hh > 5) & (hh < 40) & (ss > 0.06) & (ss < 0.5) & (vv > 0.8) & (hk[..., 3] > 128)
    hair_ = (ss < 0.15) & (vv > 0.45) & (hk[..., 3] > 128)
    hair_[430:] = False                                  # no hair under his chin: grey there is the collar's shadow
    from scipy.ndimage import binary_fill_holes
    face = binary_fill_holes(cv2.morphologyEx((skin_ | hair_).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)) > 0)
    face = cv2.dilate(face.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0     # and its outline
    shadow = ~face
    shadow[:430] = False
    if trim_shadow:
        hm &= ~shadow
    pm = hk.astype(np.float32); pm[..., :3] *= pm[..., 3:] / 255; pm *= hm[..., None]
    kc = corner(collar)
    M = cv2.getRotationMatrix2D(HW.NECK, turn, 1.0)
    M[0, 2] += target_corner[0] - kc[0]; M[1, 2] += target_corner[1] - kc[1]
    return cv2.warpAffine(pm, M, (shape[1], shape[0]), flags=cv2.INTER_CUBIC, borderValue=0)


def unpm(b):
    A = np.clip(b[..., 3:], 0, 255)
    rgb = np.where(A > 0, b[..., :3] * 255 / np.maximum(A, 1e-3), 0)
    return np.clip(np.concatenate([rgb, A], 2) + 0.5, 0, 255).astype(np.uint8)


def compose(body, head, turn, out):
    a = np.asarray(Image.open(P(body)).convert('RGBA')).copy()
    hk = np.asarray(Image.open(P(head)).convert('RGBA'))
    op, col, _ = HW.parts(a)
    fc = corner(col)
    cy, cx = np.nonzero(col)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    rowmax = np.full(a.shape[0], -1)
    for y in range(int(cy.min()), int(cy.max()) + 1):
        r = np.nonzero(col[y])[0]
        if len(r):
            rowmax[y] = r.max()
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    sweater = (h >= 35) & (h <= 62) & (s > 0.2) & (v > 0.6)
    old = (a[..., 3] > 0) & ~col & ((yy < cy.min()) | ((yy < fc[1] + 48) & (xx > rowmax[:, None]) & (rowmax[:, None] >= 0) & ~sweater))
    b = a.astype(np.float32); b[..., :3] *= b[..., 3:] / 255
    b[old] = 0
    hp = head_layer(hk, turn, fc, a.shape)
    al = hp[..., 3:] / 255
    b = hp + b * (1 - al)
    orig = a.astype(np.float32); orig[..., :3] *= orig[..., 3:] / 255
    cm = col[..., None].astype(np.float32)
    b = orig * cm + b * (1 - cm)
    res = unpm(b)
    # his neck: the gap between his chin and the collar (the alpha closed with a 25 px disc round the collar's front
    # corner), filled from the skin and collar round it
    solid = (res[..., 3] > 128).astype(np.uint8)
    closed = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (25, 25)))
    gap = ((closed > 0) & (solid == 0)).astype(np.uint8)
    zone = np.zeros_like(gap); zone[int(fc[1]) - 30:int(fc[1]) + 60, int(fc[0]) - 20:int(fc[0]) + 90] = 1
    gap &= zone
    if gap.any():
        res[..., :3] = cv2.inpaint(np.ascontiguousarray(res[..., :3]), gap, 5, cv2.INPAINT_TELEA)
        res[..., 3][gap > 0] = 255
    # specks the old head's soft edge left beside the new face: small pieces not joined to the figure
    n_, lab, st, _ = cv2.connectedComponentsWithStats((res[..., 3] > 0).astype(np.uint8), connectivity=8)
    big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    for c in range(1, n_):
        if c != big and st[c, cv2.CC_STAT_AREA] < 200:
            res[lab == c] = 0
    Image.fromarray(res, 'RGBA').save(P(f'{out}-in.png'))
    Image.fromarray(((hp[..., 3] > 128) & ~col).astype(np.uint8) * 255).save(P(f'{out}-headmask.png'))
    key = Image.new('RGBA', res.shape[1::-1], KEY + (255,)); key.alpha_composite(Image.fromarray(res, 'RGBA'))
    key.convert('RGB').save(P(f'{out}-key.png'))
    json.dump({'body': body, 'head': head, 'turn': turn, 'collarCorner': fc, 'oldHeadPx': int(old.sum())},
              open(P(f'{out}-compose.json'), 'w'), indent=1)
    print('composed', out, int(old.sum()))


def restore(repaint, composed, turn, out):
    import importlib.util
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))))
    spec = importlib.util.spec_from_file_location('matte', os.path.join(root, 'tools', 'figure-frames', 'ingest', 'matte.py'))
    rp = np.asarray(Image.open(os.path.join(W, 'clips', repaint)).convert('RGB'))
    r, g, bl = [rp[..., i].astype(int) for i in range(3)]
    fig = ~((bl > 150) & (bl - r > 90) & (bl - g > 60))
    n, lab, st, _ = cv2.connectedComponentsWithStats(fig.astype(np.uint8), connectivity=8)
    fig = np.isin(lab, [c for c in range(1, n) if st[c, cv2.CC_STAT_AREA] > 3000])
    alpha = cv2.GaussianBlur(fig.astype(np.float32), (0, 0), 0.8) * 255
    rgba = np.dstack([rp, alpha.astype(np.uint8)])
    comp = np.asarray(Image.open(P(f'{composed}-in.png')).convert('RGBA'))
    # bring the repaint back to the composed key's frame: the figure's box (the repaint keeps the framing, at 2K)
    cb = Image.fromarray(comp).getbbox(); ys, xs = np.nonzero(fig); rb = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    crop = Image.fromarray(rgba, 'RGBA').crop(rb).resize((cb[2] - cb[0], cb[3] - cb[1]), Image.LANCZOS)
    base = Image.new('RGBA', comp.shape[1::-1], (0, 0, 0, 0)); base.paste(crop, (cb[0], cb[1]))
    a = np.asarray(base).copy()
    hk = np.asarray(Image.open(P('old-walk3-in.png')).convert('RGBA'))
    # the repaint draws its own head, and not always where the composed one was: take it out, and lay his head on the
    # repaint's own collar corner
    op, col, _ = HW.parts(a)
    fc = corner(col)
    cy, cx = np.nonzero(col)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    rowmax = np.full(a.shape[0], -1)
    for y in range(int(cy.min()), int(cy.max()) + 1):
        rr = np.nonzero(col[y])[0]
        if len(rr):
            rowmax[y] = rr.max()
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    hh, ss, vv = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    sweater = (hh >= 35) & (hh <= 62) & (ss > 0.2) & (vv > 0.6)
    oldh = (a[..., 3] > 0) & ~col & ((yy < cy.min()) | ((yy < fc[1] + 8) & (xx > rowmax[:, None]) & (rowmax[:, None] >= 0) & ~sweater))
    hp = head_layer(hk, float(turn), fc, a.shape)
    b = a.astype(np.float32); b[..., :3] *= b[..., 3:] / 255
    # what the old head leaves that his head does not cover is the repaint's neck below his chin: keep it only under the
    # collar's top-front corner, clear the rest
    b[oldh & ~(hp[..., 3] > 0) & (yy < fc[1] - 2)] = 0
    al = hp[..., 3:] / 255
    b = hp + b * (1 - al)
    _, col, _ = HW.parts(a)
    cm = (col & ~(hp[..., 3] > 200))[..., None].astype(np.float32)        # the repaint's collar stays on top of the neck
    orig = a.astype(np.float32); orig[..., :3] *= orig[..., 3:] / 255
    b = orig * cm + b * (1 - cm)
    res = unpm(b)
    Image.fromarray(res, 'RGBA').save(P(f'{out}-in.png'))
    key = Image.new('RGBA', res.shape[1::-1], KEY + (255,)); key.alpha_composite(Image.fromarray(res, 'RGBA'))
    key.convert('RGB').save(P(f'{out}-key.png'))
    print('restored', out, rb, cb)


def grade(name, ref_loop):
    """The clothes graded to his stand's (REF loop, e.g. old-stand3): the collar's, the sweater's, the waistcoat's and the
    trousers' mean saturation and value (own_head.garments, over every fifth frame of REF) set by one gain each on
    NAME-in.png, the head untouched (the garments are found below the collar's top row only). Rewrites NAME-in/-key."""
    import own_head as OH
    a = np.asarray(Image.open(P(f'{name}-in.png')).convert('RGBA')).copy()
    rd = os.path.join(W, ref_loop)
    rf = [np.asarray(Image.open(os.path.join(rd, x)).convert('RGBA')) for x in sorted(os.listdir(rd)) if x.startswith('frame-')][::5]

    def means(fr):
        acc = {}
        for x in fr:
            g, (h, s, v) = OH.garments(x)
            for nm, m in g.items():
                acc.setdefault(nm, [[], []]); acc[nm][0].append(s[m]); acc[nm][1].append(v[m])
        return {nm: (float(np.concatenate(q[0]).mean()), float(np.concatenate(q[1]).mean())) for nm, q in acc.items()}
    mr, mo = means(rf), means([a])
    g, _ = OH.garments(a)
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    gains = {}
    for nm, m in g.items():
        ks, kv = mr[nm][0] / mo[nm][0], mr[nm][1] / mo[nm][1]
        gains[nm] = {'sat': round(ks, 3), 'val': round(kv, 3), 'before': [round(mo[nm][0], 3), round(mo[nm][1], 3)],
                     'ref': [round(mr[nm][0], 3), round(mr[nm][1], 3)]}
        hsv[..., 1][m] = np.clip(hsv[..., 1][m] * ks, 0, 255); hsv[..., 2][m] = np.clip(hsv[..., 2][m] * kv, 0, 255)
    a[..., :3] = cv2.cvtColor(np.clip(hsv + 0.5, 0, 255).astype(np.uint8), cv2.COLOR_HSV2RGB_FULL)
    Image.fromarray(a, 'RGBA').save(P(f'{name}-in.png'))
    key = Image.new('RGBA', a.shape[1::-1], KEY + (255,)); key.alpha_composite(Image.fromarray(a, 'RGBA'))
    key.convert('RGB').save(P(f'{name}-key.png'))
    json.dump(gains, open(P(f'{name}-grade.json'), 'w'), indent=1)
    print(json.dumps(gains))


def compose8(body, head, turn, dx, dy, stroke, out):
    """Round 8 (Roger, 28 November 2026, about 00:28 Seattle: too young; the neck stuck in the scarf; still head down).
    BODY (round 7's key: his size, the graded clothes) loses its head as in compose; HEAD (round 5's painting) is turned
    TURN degrees and laid as in compose, then moved DX px forward and DY px up (round 6's carriage, which Roger approved);
    its cheek stroke at STROKE strength (1 as she drew it, 0.5 half, 0 painted out; head_place.soften). Layers, back to
    front: the body, his neck (a plain piece of her skin wash from under the jaw down into the collar, with her edge line
    at the front), the collar again (so it wraps the neck's foot), the head (over the collar: the hair keeps its own
    edge, completed where round 5's collar hid it)."""
    import head_place as HP
    a = np.asarray(Image.open(P(body)).convert('RGBA')).copy()
    hk = np.asarray(Image.open(P(head)).convert('RGBA'))
    hk0 = hk.copy()
    if stroke < 1:
        soft, _ = HP.soften(hk)
        hk = np.clip(hk.astype(np.float32) * stroke + soft.astype(np.float32) * (1 - stroke) + 0.5, 0, 255).astype(np.uint8)
    op, col, _ = HW.parts(a)
    fc = corner(col)
    cy, cx = np.nonzero(col)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    rowmax = np.full(a.shape[0], -1)
    for y in range(int(cy.min()), int(cy.max()) + 1):
        r = np.nonzero(col[y])[0]
        if len(r):
            rowmax[y] = r.max()
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    sweater = (h >= 35) & (h <= 62) & (s > 0.2) & (v > 0.6)
    headish = ((h < 36) & (s < 0.45) & (v > 0.7)) | (s < 0.15) | (v < 0.3)     # skin, grey hair, dark lines: never the sweater
    old = (a[..., 3] > 0) & ~col & ((yy < cy.min()) | ((yy < fc[1] + 60) & (xx > rowmax[:, None]) & (rowmax[:, None] >= 0) & headish & ~sweater))
    # round 7's head as it was laid (its saved mask), grown 3 px: its mouth and chin are not found by colour
    hm_path = P(body.replace('-in.png', 'c-headmask.png'))
    if os.path.exists(hm_path):
        r7 = np.asarray(Image.open(hm_path)) > 0
        ty7, tx7 = np.nonzero(col)
        tip_y = int(ty7[np.argmax(tx7)])
        old |= (cv2.dilate(r7.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0) & ~col & (yy < tip_y + 4)
    # round 7's own hair left beside the collar's back (grey, above the collar's top-front corner): it goes too
    grey_left = (a[..., 3] > 0) & ~col & (s < 0.15) & (v > 0.35) & (yy < fc[1] + 20) & (xx < cx.mean())
    old |= grey_left
    body_pm = a.astype(np.float32); body_pm[..., :3] *= body_pm[..., 3:] / 255
    body_pm[old] = 0
    # the jaw: round 5's head is cut along a line from under the chin (466, 462) back towards the ear (400, 432): below it
    # is the collar's shadow and the collar's bite, not his face
    hk = hk.copy()
    ky, kx = np.mgrid[0:hk.shape[0], 0:hk.shape[1]]
    j0, j1 = np.array([466.0, 462.0]), np.array([400.0, 432.0])
    below = ((kx - j0[0]) * (j1[1] - j0[1]) - (ky - j0[1]) * (j1[0] - j0[0])) > 0
    below &= (ky > 400) & (kx > 380)
    hk[below, 3] = 0
    # and round 5's collar's black edge line where it crossed his face (dark pixels within 6 px of that collar)
    _, kc_, _ = HW.parts(hk)
    near = cv2.dilate(kc_.astype(np.uint8), np.ones((13, 13), np.uint8)) > 0
    hk[near & (hk[..., :3].max(2) < 170) & (ky > 380) & (kx < 430), 3] = 0     # behind the mouth: the mouth keeps its line
    target = (fc[0] + dx, fc[1] - dy)
    hp = head_layer(hk, turn, target, a.shape, trim_shadow=False, ref=hk0)
    _, kcol, _ = HW.parts(hk0)
    kc = corner(kcol)
    M = cv2.getRotationMatrix2D(HW.NECK, turn, 1.0); M[0, 2] += target[0] - kc[0]; M[1, 2] += target[1] - kc[1]
    T = lambda p_: (float(M[0, 0] * p_[0] + M[0, 1] * p_[1] + M[0, 2]), float(M[1, 0] * p_[0] + M[1, 1] * p_[1] + M[1, 2]))
    # the hair's back, hidden under the collar in round 5's painting, completed to its own round outline: the convex hull
    # of the head, only behind the neck and below the hair's middle, filled from the hair round it, with her outline
    # round 5's earring hole (a gap in its matte by the ear, round 5 follow-up item 3): filled from the skin round it
    from scipy.ndimage import binary_fill_holes
    hm0 = hp[..., 3] > 128
    ear = binary_fill_holes(hm0) & ~hm0
    if ear.any():
        rgb0 = np.ascontiguousarray(np.clip(unpm(hp)[..., :3], 0, 255))
        fill0 = cv2.inpaint(rgb0, cv2.dilate(ear.astype(np.uint8), np.ones((3, 3), np.uint8)), 3, cv2.INPAINT_TELEA)
        e2 = cv2.dilate(ear.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
        hp[e2, :3] = fill0[e2].astype(np.float32); hp[e2, 3] = 255
    hm = (hp[..., 3] > 128).astype(np.uint8)
    cnts, _ = cv2.findContours(hm, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    hull = np.zeros_like(hm); cv2.fillPoly(hull, [cv2.convexHull(max(cnts, key=cv2.contourArea))], 1)
    hy_, hx_ = np.nonzero(hm)
    back_x = T((395, 440))[0]
    add = (hull > 0) & (hm == 0) & (xx < back_x) & (yy > hy_.mean())
    # and the face's lower part that round 5's collar hid (between the jaw's back and the chin, below the mouth)
    jaw_back, chin_pt, mouth = T((400, 432)), T((466, 462)), T((440, 436))
    add_jaw = (hull > 0) & (hm == 0) & (xx > jaw_back[0]) & (xx < chin_pt[0]) & (yy > mouth[1])
    add |= add_jaw
    head_rgb = np.ascontiguousarray(np.clip(unpm(hp)[..., :3], 0, 255))
    filled = cv2.inpaint(head_rgb, add.astype(np.uint8), 6, cv2.INPAINT_TELEA)
    hp[add, :3] = filled[add].astype(np.float32); hp[add, 3] = 255
    # the face's hidden part takes her plain skin wash, not the inpaint (which pulls the collar's shadow in as stubble)
    hsv_h = cv2.cvtColor(head_rgb, cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    sk_h = (hm > 0) & (hsv_h[..., 0] * 360 / 256 > 5) & (hsv_h[..., 0] * 360 / 256 < 40) & (hsv_h[..., 1] < 0.5 * 255) & (hsv_h[..., 2] > 0.85 * 255)
    wash_h = np.median(head_rgb[sk_h], 0).astype(np.float32)
    hp[add_jaw, :3] = wash_h
    # round 5's collar cast a shadow on his face under the ear; the collar is now lower, so that shadow goes back to her
    # skin wash (dark, non-grey pixels within 18 px above the jaw line, behind the neck's front)
    jl = np.zeros(hm.shape, np.uint8)
    cv2.line(jl, tuple(map(int, T((400, 432)))), tuple(map(int, T((466, 462)))), 1, 36)
    shade = (hm > 0) & (jl > 0) & (((hsv_h[..., 1] > 0.15 * 255) & (hsv_h[..., 2] < 0.75 * 255)) | (hsv_h[..., 2] < 0.45 * 255)) & (xx < T((428, 440))[0] + 4)
    shade &= ~(cv2.dilate(rim.astype(np.uint8) if 'rim' in dir() else np.zeros_like(hm), np.ones((1, 1), np.uint8)) > 0)
    hp[shade, :3] = wash_h
    full = ((hp[..., 3] > 128) | add).astype(np.uint8)
    rim = (full > 0) & ~(cv2.erode(full, np.ones((3, 3), np.uint8)) > 0) & (cv2.dilate(add.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)
    line_rgb = np.array([110, 72, 58], np.float32)       # her thin brown outline, once, on the new edge only
    hp[rim, :3] = line_rgb; hp[rim, 3] = 255
    # his neck: behind the head, its top up under the jaw and the hair, its foot down behind the collar; her skin wash;
    # her edge line on the front only, from under the jaw (round 5's jaw, (432, 447)) down to the collar
    f_top = T((428, 440)); b_top = T((378, 392)); f_in = T((436, 425))
    def collar_top(x):
        c_ = np.nonzero(col[:, int(round(x))])[0]
        return int(c_.min()) if len(c_) else int(fc[1]) + 30
    fx_, bx_ = f_top[0], b_top[0]
    # the collar's opening at the front: its right-most pixel in the band 12-40 px above its front tip; the neck slants down
    # and back into it (the head is carried forward, as in round 6)
    ty_, tx_ = np.nonzero(col)
    tip_y = int(ty_[np.argmax(tx_)])
    band_ = (ty_ > tip_y - 40) & (ty_ < tip_y - 12)
    cfx = int(tx_[band_].max()) if band_.any() else int(tx_.max())
    cfy = int(ty_[band_][np.argmax(tx_[band_])]) if band_.any() else tip_y
    f_bot = (cfx - 3, cfy + 16)                           # into the collar, which then wraps the neck's foot
    b_bot = (bx_ - 4, collar_top(bx_ - 4) + 18)
    poly = np.array([f_in, f_top, f_bot, b_bot, b_top], np.int32)
    bottom = f_bot[1]
    neck = np.zeros(a.shape[:2], np.uint8); cv2.fillPoly(neck, [poly], 1, lineType=cv2.LINE_AA)
    sk = (hp[..., 3] > 200)
    hsv2 = cv2.cvtColor(head_rgb, cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    skin_ = sk & (hsv2[..., 0] * 360 / 256 > 5) & (hsv2[..., 0] * 360 / 256 < 40) & (hsv2[..., 1] < 0.5 * 255) & (hsv2[..., 2] > 0.85 * 255)
    wash = np.median(head_rgb[skin_], 0).astype(np.float32)
    tex = 1 + (cv2.GaussianBlur(np.random.default_rng(7).normal(0, 1, a.shape[:2]).astype(np.float32), (0, 0), 3) * 0.02)
    neck_pm = np.zeros_like(body_pm)
    neck_pm[..., :3] = (wash[None, None, :] * tex[..., None]) * neck[..., None]
    neck_pm[..., 3] = neck * 255
    edge = np.zeros(a.shape[:2], np.float32)
    cv2.line(edge, (int(f_top[0]), int(f_top[1])), (int(f_bot[0]), int(f_bot[1])), 1.0, 2, cv2.LINE_AA)
    neck_pm[..., :3] = neck_pm[..., :3] * (1 - edge[..., None]) + line_rgb * edge[..., None] * (neck[..., None] > 0)
    Image.fromarray(unpm(hp), 'RGBA').save(P(f'{out}-headlayer.png'))   # the head alone, for laying into the loop's frames
    # body, then the neck over it (it covers what round 7 left under the jaw), then the collar again (it wraps the neck's
    # foot), then the head
    b = body_pm
    al = neck_pm[..., 3:] / 255
    b = neck_pm + b * (1 - al)
    cm = col[..., None].astype(np.float32)
    b = body_pm * cm + b * (1 - cm)
    al = hp[..., 3:] / 255
    b = hp + b * (1 - al)
    res = unpm(b)
    # pinholes inside the head and neck (where round 5's collar line was taken out): closed and filled from the paint round
    solid = (res[..., 3] > 128).astype(np.uint8)
    closed = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13)))
    holes = ((closed > 0) & (solid == 0) & (yy < bottom + 10) & (yy > int(T((400, 400))[1]))).astype(np.uint8)
    if holes.any():
        res[..., :3] = cv2.inpaint(np.ascontiguousarray(res[..., :3]), holes, 3, cv2.INPAINT_TELEA)
        res[..., 3][holes > 0] = 255
    n_, lab, st, _ = cv2.connectedComponentsWithStats((res[..., 3] > 0).astype(np.uint8), connectivity=8)
    big = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    for c in range(1, n_):
        if c != big and st[c, cv2.CC_STAT_AREA] < 200:
            res[lab == c] = 0
    Image.fromarray(res, 'RGBA').save(P(f'{out}-in.png'))
    key = Image.new('RGBA', res.shape[1::-1], KEY + (255,)); key.alpha_composite(Image.fromarray(res, 'RGBA'))
    key.convert('RGB').save(P(f'{out}-key.png'))
    json.dump({'body': body, 'head': head, 'turn': turn, 'dx': dx, 'dy': dy, 'stroke': stroke, 'collarCorner': fc,
               'neckPoly': poly.tolist(), 'wash': wash.tolist(), 'hairCompletedPx': int(add.sum())}, open(P(f'{out}-compose.json'), 'w'), indent=1)
    print('composed8', out)


if __name__ == '__main__':
    args = workdir.positional(__doc__, 3, 8)
    if args[0] == 'compose8':
        compose8(args[1], args[2], float(args[3]), float(args[4]), float(args[5]), float(args[6]), args[7])
    elif args[0] == 'grade':
        grade(args[1], args[2])
    else:
        (compose if args[0] == 'compose' else restore)(args[1], args[2], float(args[3]), args[4])

