"""Round 10 (Roger, 28 November 2026, 12:50 Seattle, on old-walk7-3s): her chin was flattened (the head's shape wrong),
and a strip under the waistcoat clips through onto the yellow sweater; the walk's posture and the hands are right.
Free composition, numpy + Pillow only.

    round10.py --work DIR stillsb MATTE  (round 10b: W/review/old-walk8b-key-{placements,waist}.jpg, -P1/P2/P3-f00.png,
                                          -f22.png, -f45.png and old-walk8b-key.json; MATTE is W/prep/old-walk3-matte.png)
    round10.py --work DIR crook|jawpart MATTE   (the crook try; the face part's free-scale profile fit, superseded)
    round10.py --work DIR stills MATTE   (W = DIR/ages: W/review/old-walk8-key-{chin,waist,whole,crook}.jpg and
                                          W/review/old-walk8-key.json; the new frames 0, 22, 45 as
                                          W/review/old-walk8-key-fNN.png)

The head: round9_neck.head_key2 (her drawn outline untouched; only the jaw the collar hid is completed). It is laid as in
round 9 (+3 over touching, on round 7's head track); the touching lift is found again for the new jaw.
The waist (waist_fix): two pieces from round 6's repaint lie on the yellow sweater between the waistcoat's bottom edge
and the sweater's hem: a grey band along the waistcoat's edge, and a Y-shaped grey-brown wedge from the band's front end
down into the trousers. Per frame: the hem's two yellow pieces (the back piece, the lowest yellow in the waist box; the
small front piece under the cuff, when it shows); the hem's lower edge from the back piece's bottom, carried straight
forward across the gap to the front piece (or along its own slope when the front piece is hidden); above that line,
going up each column from the hem line, the trouser-coloured pixels until the waistcoat's dark edge, a hand, the sleeve or
30 px become sweater (the back piece's own paint, mirrored across its top edge, so its brush marks keep their
direction); below the line, the wedge's greyer tail becomes trousers (the trousers' paint 10 px behind it).
The hands, the forearm, the sleeve, the stick and the trousers elsewhere are never touched.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import round9_neck as R  # noqa: E402  (it reads --work)
import round9_loop as L  # noqa: E402

WAIST_BOX = (40, 300, 240, 400)          # loop px (x0, y0, x1, y1): the waist, the hem and the top of the trousers


def comps(m):
    n, lab = R.label(m)
    out = []
    for c in range(1, n + 1):
        ys, xs = np.nonzero(lab == c)
        out.append({'mask': lab == c, 'area': len(ys), 'x0': int(xs.min()), 'x1': int(xs.max()), 'y0': int(ys.min()), 'y1': int(ys.max())})
    return out


def waist_classes(a):
    h, s, v = R.hsv(a)
    op = a[..., 3] > 200
    yel = op & (h >= 33) & (h <= 62) & (s > 0.18) & (v > 0.62)
    stop = op & ~yel & ((v < 0.40) | ((s > 0.47) & (v < 0.62)) | ((h < 33) & (s < 0.35) & (v > 0.75)))   # waistcoat edge, skin
    tr = op & ~yel & ~stop & (h < 38) & (v < 0.75)
    grey = tr & (s < 0.33)
    return yel, stop, tr, grey


def waist_geometry(a):
    x0, y0, x1, y1 = WAIST_BOX
    yel, stop, tr, grey = waist_classes(a)
    cs = [c for c in comps(yel[y0:y1, x0:x1]) if c['area'] > 120]
    # the back piece: the yellow piece with the most of its paint in the hem's stable middle (loop x 85-140, y 340-368;
    # the lowest yellow can be the stick's shaft), clipped to the piece's own extent (x <= 160, y >= 322) where it runs
    # into the sleeve
    mid = (slice(340 - y0, 368 - y0), slice(85 - x0, 140 - x0))
    H1 = max(cs, key=lambda c: int(c['mask'][mid].sum()))
    cs = [c for c in cs if c is not H1]
    m1 = H1['mask'].copy()
    m1[:, 160 - x0 + 1:] = False
    m1[:326 - y0] = False
    m1 = R.largest(m1)
    ys1, xs1 = np.nonzero(m1)
    H1 = {'mask': m1, 'area': int(m1.sum()), 'x0': int(xs1.min()), 'x1': int(xs1.max()), 'y0': int(ys1.min()), 'y1': int(ys1.max())}
    cs.sort(key=lambda c: -c['y1'])
    H2 = None
    for c in cs:
        if (c['x0'] > H1['x1'] - 4 and c['y1'] > H1['y0'] - 6 and c['area'] < 1500 and c['y0'] > H1['y0'] - 20
                and c['y1'] - c['y0'] <= 25 and c['y1'] <= H1['y1'] and c['x0'] <= H1['x1'] + 45):   # (not the stick's shaft)
            H2 = c
            break
    # the hem's lower edge: the back piece's bottom per column; across the gap a straight line to the front piece's
    # bottom-back corner (or the back piece's own slope over its last 20 columns)
    hb = {}
    for x in range(H1['x0'], H1['x1'] + 1):
        ys = np.nonzero(H1['mask'][:, x])[0]
        hb[x] = int(ys.max())
    xs_ = np.array(sorted(hb))
    tail = xs_[-20:]
    k, b = np.polyfit(tail, [hb[x] for x in tail], 1)
    if H2 is not None:
        ys2 = np.nonzero(H2['mask'][:, H2['x0']])[0]
        ex, ey = H2['x0'], int(ys2.max())
        sx, sy = H1['x1'], hb[H1['x1']]
        for x in range(H1['x1'] + 1, ex):
            hb[x] = int(round(sy + (ey - sy) * (x - sx) / max(1, ex - sx)))
        front = ex - 1
    else:
        front = H1['x1'] + 30
        for x in range(H1['x1'] + 1, front + 1):
            hb[x] = int(round(k * x + b))
    g = {'H1': {q: H1[q] + (x0 if q[0] == 'x' else y0) for q in ('x0', 'x1', 'y0', 'y1')},
         'H2': None if H2 is None else {q: H2[q] + (x0 if q[0] == 'x' else y0) for q in ('x0', 'x1', 'y0', 'y1')},
         'hem': {x + x0: y + y0 for x, y in hb.items()}, 'front': front + x0}
    return g


def stick_band(a, rows=(385, 480), xr=(130, 280)):
    """The stick's shaft as a band (bool): light runs 4-12 px wide below the hem, the straightest chain of them fitted
    with a line x = k y + b, and every pixel within half its width + 1.5 px of that line (any row)."""
    h, s, v = R.hsv(a)
    st = (a[..., 3] > 200) & (h >= 18) & (h < 44) & (v > 0.6) & (s > 0.15) & (s < 0.6)
    pts = []
    for y in range(rows[0], rows[1], 4):
        xs = np.nonzero(st[y, xr[0]:xr[1]])[0] + xr[0]
        runs = np.split(xs, np.nonzero(np.diff(xs) > 1)[0] + 1) if len(xs) else []
        pts.append((y, [((r[0] + r[-1]) / 2, len(r)) for r in runs if 4 <= len(r) <= 12]))
    best = None
    for y0, cands in pts:
        for c0, w0 in cands:
            chain = [(y0, c0, w0)]
            prev = c0
            for y, cs in pts:
                if y <= y0 or not cs:
                    continue
                c, w = min(cs, key=lambda q: abs(q[0] - prev))
                if abs(c - prev) < 5:
                    chain.append((y, c, w))
                    prev = c
            if best is None or len(chain) > len(best):
                best = chain
    band = np.zeros(a.shape[:2], bool)
    if not best or len(best) < 8:
        return band, None
    ys_ = np.array([q[0] for q in best], float)
    xs_ = np.array([q[1] for q in best], float)
    k, b = np.polyfit(ys_, xs_, 1)
    w = float(np.median([q[2] for q in best]))
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    band = np.abs(xx - (k * yy + b)) <= w / 2 + 1.5
    return band, (float(k), float(b), w)


def waist_fix(a, g=None, ov=None):
    """Returns the fixed frame (uint8 RGBA), the sweater-fill mask, the trousers-fill mask and the geometry (round 10b).
    - The waistcoat's bottom edge: measured above the back hem piece (its first dark or saturated pixel above the hem's
      own top line), median over 9 columns then averaged over 7 (a soft curve, as hers), carried on forward with its own
      slope until it runs in under the sleeve or the hand (and back the same way).
    - The hem's lower line: one straight fit through the back piece's bottom (its last 30 columns) and the front piece's
      bottom (or the back piece's own slope when the front piece is hidden): no step.
    - Everything between the edge and the hem line becomes sweater (the back piece's own paint mirrored across its top
      edge), except the hem's yellow below its old top line, a hand and the stick; yellow left below the hem line in the
      gap's columns, and the wedge's tail, become the trousers' paint from behind.
    - The waistcoat's edge is drawn along the curve in its own dark, at 1.3 px, into the sleeve (where it is hidden)."""
    g = g or waist_geometry(a)
    yel, stop, tr, grey = waist_classes(a)
    H1 = g['H1']
    h_, s_, v_ = R.hsv(a)
    xx_ = np.arange(a.shape[1])[None, :]
    vest = (a[..., 3] > 200) & (((s_ > 0.45) & (v_ < 0.62)) | (v_ < 0.36)) & ~yel
    skin0 = (h_ < 33) & (s_ < 0.35) & (v_ > 0.75) & (xx_ > H1['x1'] + 2)
    skin = np.zeros_like(skin0)                           # the hands only: pieces of over 60 px
    bx0, bx1 = H1['x1'], min(a.shape[1], H1['x1'] + 90)
    n_, lab = R.label(skin0[250:400, bx0:bx1])
    for c_ in range(1, n_ + 1):
        piece = lab == c_
        if piece.sum() > 60:
            skin[250:400, bx0:bx1] |= piece
    skin = R.dil(skin, 1) & skin0
    sband, sline = stick_band(a)                           # the stick's shaft, wherever it crosses the waist
    stick_col = (h_ >= 18) & (h_ < 44) & (v_ > 0.6) & (s_ > 0.15) & (s_ < 0.6) & ~yel
    sband = sband & R.dil(stick_col, 1)                    # (only its own light paint and outline within the band)
    g['stickLine'] = sline
    top, edge = {}, {}
    for x in range(H1['x0'], H1['x1'] + 1):
        ys = np.nonzero(yel[H1['y0']:H1['y1'] + 1, x])[0]
        if not len(ys):
            continue
        t = H1['y0'] + int(ys.min())
        if yel[t - 1, x]:                                 # the yellow runs on up (into the sleeve): no top here
            continue
        top[x] = t
        for y in range(t - 3, t - 22, -1):
            if vest[y, x]:
                edge[x] = y
                break
    xe = np.array(sorted(edge))
    ye = np.array([edge[x] for x in xe], float)
    med = np.array([np.median(ye[max(0, i - 4):i + 5]) for i in range(len(ye))])
    sm = np.array([med[max(0, i - 7):i + 8].mean() for i in range(len(med))])     # a soft curve: 15-column mean
    E = dict(zip(xe.tolist(), sm.tolist()))
    kf, bf = np.polyfit(xe[-12:], sm[-12:], 1)
    kb, bb = np.polyfit(xe[:12], sm[:12], 1)

    def efit(x):
        if x in E:
            return E[x]
        return kf * x + bf if x > xe[-1] else kb * x + bb
    # forward: until the edge runs in under the sleeve or a hand
    x_end = xe[-1]
    while x_end < xe[-1] + 60:
        y = int(round(efit(x_end + 1)))
        if yel[y, x_end + 1] or (h_[y, x_end + 1] < 33 and s_[y, x_end + 1] < 0.35 and v_[y, x_end + 1] > 0.75) or a[y, x_end + 1, 3] < 200:
            break
        x_end += 1
    if ov is not None:                                    # the loop's smoothed waistcoat edge (round 10, the loop)
        E_ov = ov['E']
        x_end = int(ov['x_end'])
        xo = np.array(sorted(E_ov))
        yo = np.array([E_ov[x] for x in xo])
        kf2, bf2 = np.polyfit(xo[-12:], yo[-12:], 1)
        kb2, bb2 = np.polyfit(xo[:12], yo[:12], 1)

        def efit(x, E_ov=E_ov, xo=xo):                   # continuous: carried on from the smoothed edge's own ends
            xi = int(round(x))
            if xi in E_ov and abs(x - xi) < 1e-6:
                return E_ov[xi]
            if xo[0] <= x <= xo[-1]:
                return float(np.interp(x, xo, [E_ov[q] for q in xo]))
            return kf2 * x + bf2 if x > xo[-1] else kb2 * x + bb2
    # the hem's lower line: one smooth quadratic through the back piece's bottom (its last 40 columns) and the front
    # piece's bottom, used from 25 columns before the back piece's corner (so it joins the piece's own outline)
    hb = {x: y for x, y in g['hem'].items() if H1['x0'] <= x <= H1['x1']}
    xs_ = [x for x in sorted(hb) if x > H1['x1'] - 40]
    ys_ = [hb[x] for x in xs_]
    if g['H2'] is not None:
        H2 = g['H2']
        for x in range(H2['x0'], H2['x1'] + 1):
            col = yel[H2['y0']:H2['y1'] + 2, x]
            if col.any():
                xs_.append(x)
                ys_.append(H2['y0'] + int(np.nonzero(col)[0].max()))
        front = H2['x0'] + 6
    else:
        front = None
    kh, bh = np.polyfit(xs_, ys_, 1)
    cq_h = np.polyfit(xs_, ys_, 2) if g['H2'] is not None else np.array([0.0, kh, bh])
    if ov is not None:
        cq_h = np.array(ov['hem'])
    hcurve = lambda x: float(np.polyval(cq_h, x))          # noqa: E731
    kh = float(2 * cq_h[0] * H1['x1'] + cq_h[1])
    bh = float(hcurve(H1['x1']) - kh * H1['x1'])
    if front is None:                                     # on along the hem line until the sleeve or a hand (at most as
        front = H1['x1']                                  # far as the front piece reaches when it shows)
        while front < H1['x1'] + 40:
            y = int(round(hcurve(front + 1)))
            px = (y, front + 1)
            if yel[px] or (h_[px] < 33 and s_[px] < 0.35 and v_[px] > 0.75) or a[px][3] < 200:
                break
            front += 1
    if ov is not None:
        front = int(ov['front'])
    hem = dict(hb)
    for x in range(H1['x1'] - 25, front + 1):
        hem[x] = int(round(hcurve(x)))
    g['hemCurve'] = [float(q) for q in cq_h]
    g['vestEdgeEnd'] = int(x_end)
    g['frontMeasured'] = int(front)
    x_back = H1['x0'] - 6
    x_last = max(front, x_end)
    sweater = np.zeros(a.shape[:2], bool)
    cover = np.zeros(a.shape[:2], np.float32)
    for x in range(x_back, x_last + 1):
        e = efit(x)
        if x > x_end:                                     # under the sleeve: from the sleeve's lower edge
            y = int(np.floor(e))
            while y > e - 12 and not yel[y - 1, x] and a[y - 1, x, 3] > 200 and v_[y - 1, x] >= 0.36 and not (s_[y - 1, x] > 0.45 and v_[y - 1, x] < 0.75):
                y -= 1
            e = float(y)
        yh = hem.get(x, int(round(e + 12)))
        t = top.get(x, -1)
        for y in range(int(np.floor(e)), yh + 1):
            if skin[y, x] or sband[y, x] or a[y, x, 3] < 200:
                continue
            if x > front and yel[y, x]:
                break
            if yel[y, x] and t >= 0 and y > t + 2:
                continue
            if yel[y, x] and t < 0:                       # beyond the back piece the yellow stays as it is
                continue
            if sline is not None and x >= sline[0] * y + sline[1] + sline[2] / 2 + 1.5:
                break                                     # beyond the stick's far edge the fill stops
            c = float(np.clip(y + 1 - e, 0, 1))
            if c <= 0:
                continue
            sweater[y, x] = True
            cover[y, x] = c
    # one-pixel spurs of the fill into the waistcoat (fewer than 2 of 4 neighbours fill or yellow): left as they were
    for _ in range(2):
        ring_ = sweater | yel
        nb4 = sum(np.roll(np.roll(ring_, dy, 0), dx, 1).astype(int) for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        spur = sweater & (nb4 < 2)
        sweater &= ~spur
        cover[spur] = 0
    out = a.copy()
    ys, xs = np.nonzero(sweater)
    for y, x in zip(ys, xs):
        xx = x if x >= H1['x0'] + 6 else 2 * (H1['x0'] + 6) - x
        xx = int(np.clip(xx, H1['x0'] + 6, H1['x1'] - 12))
        if xx not in top:                                 # the nearest column with a measured top
            xx = min(top, key=lambda q: abs(q - xx))
        t = top[xx]
        yy = int(np.clip(t + (t - y) + 4, t + 3, hb.get(xx, t + 10) - 3))
        while not yel[yy, xx] and yy < hb.get(xx, yy):
            yy += 1
        c = cover[y, x]
        out[y, x, :3] = np.clip(a[yy, xx, :3] * c + a[y, x, :3] * (1 - c) + 0.5, 0, 255).astype(np.uint8)
        out[y, x, 3] = 255
    # below the hem line in the gap's and the wedge's columns: the trousers' paint from 14-26 px behind
    # (the trousers' own tone carried in from round the area, then the trousers' grain at its own strength: no blocks)
    trousers = np.zeros_like(sweater)
    for x in range(H1['x1'] - 25, front + 5):
        yh = hem.get(x, hem[max(hem)])
        for y in range(yh + 1, yh + 24):
            if a[y, x, 3] > 200 and not skin[y, x] and not sband[y, x] and (not yel[y, x] or x <= H1['x1']):
                trousers[y, x] = True
    if trousers.any():
        ys_t, xs_t = np.nonzero(trousers)
        y0t, y1t, x0t, x1t = ys_t.min() - 4, ys_t.max() + 5, xs_t.min() - 4, xs_t.max() + 5
        V = a[y0t:y1t, x0t:x1t, :3].astype(np.float32)
        Tm = trousers[y0t:y1t, x0t:x1t]
        known = (~Tm) & (a[y0t:y1t, x0t:x1t, 3] > 200) & ~R.dil(yel, 2)[y0t:y1t, x0t:x1t] & (v_[y0t:y1t, x0t:x1t] >= 0.38) & ~R.dil(sband, 1)[y0t:y1t, x0t:x1t]
        V[Tm] = np.median(V[known], 0)
        kk_ = known | Tm
        for _ in range(400):
            acc = np.zeros_like(V)
            cnt = np.zeros(V.shape[:2], np.float32)
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                acc += np.roll(np.roll(V * kk_[..., None], dy, 0), dx, 1)
                cnt += np.roll(np.roll(kk_, dy, 0), dx, 1)
            V[Tm] = (acc / np.maximum(cnt, 1)[..., None])[Tm]
        lum = a[y0t:y1t, x0t:x1t, :3].astype(np.float32).mean(2)
        hp = lum - R.gblur(lum, 2.0)
        gs = float(1.4826 * np.median(np.abs(hp[known] - np.median(hp[known]))))
        nz = R.gblur(np.random.default_rng(12).normal(0, 1, V.shape[:2]), 0.8)
        nz *= gs / max(1e-6, float(nz.std()))
        V += (nz * Tm)[..., None]
        sub = out[y0t:y1t, x0t:x1t]
        sub[Tm, :3] = np.clip(V[Tm] + 0.5, 0, 255).astype(np.uint8)
        sub[Tm, 3] = 255
    # the waistcoat's edge, in its own dark, along the curve into the sleeve (hidden there)
    dark = vest & (v_ < 0.4)
    near = np.zeros_like(dark)
    for x in range(H1['x0'], H1['x1']):
        e = int(round(efit(x)))
        near[e - 3:e + 1, x] = True
    line_rgb = np.median(a[dark & near][:, :3].astype(np.float32), 0) if (dark & near).any() else np.array([70, 48, 34], np.float32)
    lm = R.line_mask(a.shape[:2], [(x, efit(x)) for x in np.arange(x_back, x_end + 4, 1.0)], 1.3)
    hide = R.dil(yel & ~sweater & (np.arange(a.shape[0])[:, None] < np.array([efit(x) for x in range(a.shape[1])])[None, :] + 1), 0) | skin
    lm[hide] = 0
    o = out.astype(np.float32)
    o[..., :3] = o[..., :3] * (1 - lm[..., None]) + line_rgb * lm[..., None]
    # the hem's lower outline carried along the fitted line across the gap, in its own dark (sampled under the back piece)
    hdark = np.zeros(a.shape[:2], bool)
    for x in range(H1['x1'] - 30, H1['x1'] - 8):
        if x in hb:
            hdark[hb[x] + 1:hb[x] + 3, x] = True
    hdark &= v_ < 0.5
    hem_rgb = np.median(a[hdark][:, :3].astype(np.float32), 0) if hdark.any() else line_rgb
    fill_cols = [x for x in range(H1['x1'] - 25, front + 1) if sweater[:, x].any()]
    xl = max(fill_cols) if fill_cols else H1['x1']
    hm_ = R.line_mask(a.shape[:2], [(x, hcurve(x) + 0.8) for x in np.arange(H1['x1'] - 25, xl + 0.5, 1.0)], 1.3)
    hm_[skin] = 0
    o[..., :3] = o[..., :3] * (1 - hm_[..., None]) + hem_rgb * hm_[..., None]
    out = np.clip(o + 0.5, 0, 255).astype(np.uint8)
    # pale rim pixels left between the fill and the front piece or the sleeve: from their yellow neighbours
    ho, so, vo = R.hsv(out)
    zone = np.zeros(a.shape[:2], bool)
    for x in range(H1['x1'] - 12, front + 5):
        zone[int(efit(min(x, x_end))) - 14:hem.get(x, hem[max(hem)]) + 1, x] = True
    pale = zone & (so < 0.22) & (vo > 0.85) & (out[..., 3] > 200) & ~skin & R.dil(sweater, 1) & ~R.dil(skin0, 1)
    pale |= sweater & (out[..., :3].min(2) >= 232)          # near-white dots anywhere in the fill
    if g['H2'] is not None:                                # the front piece's old left outline, now inside the yellow
        seam = np.zeros_like(pale)
        x2 = g['H2']['x0']
        for x in range(x2 - 2, x2 + 3):
            col_y = np.nonzero((ho[:, x] >= 33) & (ho[:, x] <= 62) & (so[:, x] > 0.18) & (vo[:, x] > 0.62))[0]
            lo_ = int(np.floor(efit(min(x, x_end)))) - 14
            seam[lo_:hem.get(x, hem[max(hem)]) + 1, x] = True
        nonyel = ~((ho >= 33) & (ho <= 62) & (so > 0.18) & (vo > 0.62))
        # only between yellow on both sides (left and right within 3 px): the seam, not the sleeve's or cuff's lines
        lefty = np.zeros_like(pale)
        righty = np.zeros_like(pale)
        yelo = ~nonyel
        for d_ in (1, 2, 3):
            lefty |= np.roll(yelo, d_, 1)
            righty |= np.roll(yelo, -d_, 1)
        pale |= seam & nonyel & lefty & righty & (out[..., 3] > 200) & ~skin
        pale |= seam & (so < 0.25) & (vo > 0.8) & (out[..., 3] > 200) & ~skin & (lefty | righty)
    for y, x in zip(*np.nonzero(pale)):
        nb = out[y - 2:y + 3, x - 2:x + 3].reshape(-1, 4).astype(np.float32)
        hn, sn, vn = R.hsv(out[y - 2:y + 3, x - 2:x + 3])
        okn = ((hn >= 33) & (hn <= 62) & (sn > 0.18)).reshape(-1)
        if okn.any():
            out[y, x, :3] = nb[okn, :3].mean(0).astype(np.uint8)
    # specks in the fill (more than 20 levels from the median of the fill round them): that median
    lum_o = out[..., :3].astype(np.float32).mean(2)
    topband = np.zeros_like(sweater)                       # and the back piece's old top line, just inside its yellow
    for x, t in top.items():
        topband[t:t + 5, x] = True
    cand = sweater | (topband & (out[..., 3] > 200))
    ys, xs = np.nonzero(cand)
    for y, x in zip(ys, xs):
        win = cand[y - 2:y + 3, x - 2:x + 3]
        if win.sum() < 8:
            continue
        vals = out[y - 2:y + 3, x - 2:x + 3][win][:, :3].astype(np.float32)
        med_ = np.median(vals, 0)
        if abs(lum_o[y, x] - med_.mean()) > 20:
            out[y, x, :3] = med_.astype(np.uint8)
    g['front'] = int(front)
    g['E_curve'] = {int(x): float(efit(x)) for x in range(x_back, max(front, x_end) + 1)}
    g['E_measured'] = {int(x): float(v) for x, v in E.items()}
    return out, sweater, trousers, g


MATTE = None                 # set in main: the matted round 5 painting (a file in the work folder, made by ingest/matte.py)
FRAMES = (0, 22, 45)
R9_TOUCH = 0.75               # round 9's touching lift (its head height; +3 on top)


def compose10(fr, hk, Ds, oy_touch, off, mode='rest'):
    """One frame: the waist fixed, round 7's head out, her head at +3 over touching on round 7's track, the scarf's top
    moved to lie 3 px under the jaw (per column, 5-column smoothing), the neck in the gap, her head on top."""
    fixed, sw, trm, g = waist_fix(fr)
    col = R.scarf(fixed)
    body, gone = R.strip_head(fixed, col)
    ox, oy = off
    head = R.head_loop(hk, R.DX + ox, oy_touch + L.UP - oy, fr.shape)
    hm = head[..., 3] > 128
    jb = R.columns_bottom(hm)
    st = R.columns_top(col)
    front = int(np.nonzero(col)[1].max())
    jx0 = int(np.ceil(R.K * R.JAW[0][0] + R.T7[0] + R.DX + ox))
    lift = np.zeros(fr.shape[1])
    for x in range(jx0, front + 1):
        if st[x] >= 0 and jb[x] >= 0:
            lift[x] = np.clip(st[x] - (jb[x] + 1 + L.UP), -(12 if mode == 'press' else L.PRESS), 12)
            if mode == 'front':
                lift[x] = max(0.0, lift[x])
    nz = lift != 0
    sm = lift.copy()
    for x in np.nonzero(nz)[0]:
        sm[x] = lift[max(jx0, x - 2):min(front, x + 2) + 1].mean()
    body = L.apply_lift(body, col, sm)
    col2 = R.scarf(R.unpm(body))
    st2 = R.columns_top(col2)
    neck = np.zeros(fr.shape[:2], bool)
    for x in range(int(np.ceil(R.K * 390 + R.T7[0] + R.DX + ox)), front):
        if jb[x] >= 0 and st2[x] >= 0 and st2[x] >= jb[x] - 3:
            neck[min(jb[x], st2[x]) - 2:max(jb[x], st2[x]) + 3, x] = True
    nk = np.zeros_like(body)
    tex = 1 + R.gblur(np.random.default_rng(11).normal(0, 1, fr.shape[:2]), 1.5) * 0.04 / 0.19
    nk[..., :3] = np.array([248, 233, 211], np.float32) * np.array(R.NECK_RATIO, np.float32) * tex[..., None]
    nk[..., 3] = 255
    nk *= neck[..., None]
    pic = R.over(head, R.over(body, nk))
    if mode == 'front':                                    # the scarf in front of the jaw's back (behind her chin)
        xc = int(R.K * R.CHIN_END[0] + R.T7[0] + R.DX + ox) - 2
        cm = col2.copy()
        cm[:, xc:] = False
        pic[cm] = body[cm]
    gaps = [int(st2[x] - jb[x] - 1) for x in range(jx0, front - 1) if st2[x] >= 0 and jb[x] >= 0]
    # her drawn area at the loop's scale (the head's own placement), eroded by 1 px: the pixel-for-pixel check's mask
    Dm = np.zeros(Ds.shape + (4,), np.float32)
    Dm[..., 3] = (R.ero(Ds > 0.99, 1)) * 255.0
    dmask = R.head_loop(Dm, R.DX + ox, oy_touch + L.UP - oy, fr.shape)[..., 3] > 250
    return R.unpm(pic), {'waist': g, 'waistSweaterPx': int(sw.sum()), 'waistTrousersPx': int(trm.sum()), 'gap': [min(gaps), int(np.median(gaps)), max(gaps)],
                         'neckPx': int(neck.sum()), 'headLoop': R.unpm(head), 'drawnMask': dmask, 'fixedWaist': fixed, 'sweaterMask': sw, 'trousersMask': trm}


def checks10(src, out, info):
    """Head: inside her drawn area the frame is the placed head layer (count of pixels off by more than 2 levels).
    Waist: trouser-grey pixels left between the waistcoat's edge and the hem; the fill's size; pixels changed outside
    the head, the scarf's top band and the waist band."""
    hl = info['headLoop']
    dm = info['drawnMask']
    d = np.abs(out[..., :3].astype(int) - hl[..., :3].astype(int)).max(2)
    head_diff = int((dm & (d > 2)).sum())
    yel, stop, tr, grey = waist_classes(out)
    g = info['waist']
    band = np.zeros(out.shape[:2], bool)
    for x, yh in g['hem'].items():
        if x <= g['front']:
            band[yh - 18:yh + 1, x] = True
    left = int((band & grey & ~info['sweaterMask'] & (R.hsv(out)[1] < 0.3)).sum())
    ch = np.abs(R.pm(out) - R.pm(src)).max(2) > 2
    allowed = R.dil(info['headLoop'][..., 3] > 0, 4)
    col = R.scarf(src)
    cys, cxs = np.nonzero(col)
    stp = R.columns_top(col)
    for x in np.nonzero(stp >= 0)[0]:                    # the scarf's top band (moved) and the neck above it
        allowed[max(0, stp[x] - 14):stp[x] + L.DEPTH + 2, x] = True
    wb = R.dil(info['sweaterMask'] | info['trousersMask'], 1)
    outside = int((ch & ~allowed & ~wb).sum())
    return {'headDiffPx': head_diff, 'drawnPx': int(dm.sum()), 'waistGreyLeftPx': left, 'waistFilledPx': int(info['sweaterMask'].sum()),
            'waistTrousersPx': int(info['trousersMask'].sum()), 'changedElsewherePx': outside}


def stills():
    hk, hinfo, Ds = R.head_key2(MATTE)
    tr_ = L.track()
    fr0 = R.load(R.P('loops', L.SRC, 'frame-00.png'))
    oy_touch, _ = R.touching(fr0, hk, R.DX)
    res, outs = {}, {}
    # the chosen placement (b): the head at round 9's height (0.75 px over its touching), the scarf's top moved, pressed
    # down where needed, to lie 3 px under her full jaw
    for k in FRAMES:
        fr = R.load(R.P('loops', L.SRC, f'frame-{k:02d}.png'))
        out, info = compose10(fr, hk, Ds, R9_TOUCH, tr_[k], 'press')
        Image.fromarray(out, 'RGBA').save(R.P('review', f'old-walk8-key-f{k:02d}.png'))
        c = checks10(fr, out, info)
        c.update({'gap': info['gap'], 'neckPx': info['neckPx'], 'hem': {'H1': info['waist']['H1'], 'H2': info['waist']['H2'], 'wedge': info['waist'].get('wedge')}})
        res[k] = c
        outs[k] = (fr, out, info)
    stand = R.load(R.P('loops', 'old-stand3', 'frame-00.png'))
    r6 = R.load(R.P('loops', 'old-walk4-3s', 'frame-00.png'))
    r9 = {k: R.load(R.P('loops', 'old-walk7-3s', f'frame-{k:02d}.png')) for k in FRAMES}
    font_ = R.font(14)

    def face_box(a, k=5):
        """brow to scarf: the box round the face's front (the face's front-most skin point, 70 x 70 px)."""
        h, s, v = R.hsv(a)
        sk = (a[..., 3] > 200) & (h > 5) & (h < 40) & (s > 0.05) & (s < 0.45) & (v > 0.85)
        sk[260:] = False
        ys, xs = np.nonzero(sk)
        fx = int(xs.max())
        fy = int(np.median(ys[xs > fx - 6]))
        box = (fx - 62, fy - 40, fx + 8, fy + 30)
        return R.on(a, R.PAPER).crop(box).resize((70 * k, 70 * k), Image.NEAREST)
    def fb(a, box, k=5):
        return R.on(a, R.PAPER).crop(box).resize(((box[2] - box[0]) * k, (box[3] - box[1]) * k), Image.NEAREST)
    hy = 0                                                # placement (b): round 9's head height
    tiles = [R.label_tile(fb(stand, (150, 66, 220, 136)), 'her stand (old-stand3 f0)'),
             R.label_tile(fb(r6, (175, 50, 245, 120)), 'round 6 (old-walk4-3s f0)'),
             R.label_tile(fb(r9[0], (180, 58, 250, 128)), 'round 9 (old-walk7-3s f0)'),
             R.label_tile(fb(outs[0][1], (180, 58 + hy, 250, 128 + hy)), 'round 10, new f0')]
    # the silhouette check: her drawn area (red) over the new frame's head (blue), 4x, frames 0, 22, 45
    sil = []
    for k in FRAMES:
        fr, out, info = outs[k]
        dm = info['drawnMask']
        fig = out[..., 3] > 128
        img = np.asarray(R.on(out, R.PAPER)).copy()
        e1 = fig & ~R.ero(fig, 1)
        e2 = R.dil(dm, 1) & ~dm
        img[e1] = (0, 110, 255)
        img[e2] = (220, 0, 0)
        ys, xs = np.nonzero(dm)
        box = (int(xs.max()) - 60, int(ys.max()) - 50, int(xs.max()) + 10, int(ys.max()) + 20)
        sil.append(R.label_tile(Image.fromarray(img).crop(box).resize((280, 280), Image.NEAREST), f'f{k}: red her drawn area, blue figure'))
    R.col_([R.row(tiles), R.row(sil)], gap=14).save(R.P('review', 'old-walk8-key-chin.jpg'), quality=92)
    # waist at 3x
    box = (40, 290, 240, 400)
    wt = [R.label_tile(R.on(stand, R.PAPER).crop((15, 270, 215, 380)).resize((600, 330), Image.NEAREST), 'her stand f0')]
    wt += [R.label_tile(R.on(r9[k], R.PAPER).crop(box).resize((600, 330), Image.NEAREST), f'round 9 f{k}') for k in FRAMES]
    wt2 = [R.label_tile(R.on(outs[k][1], R.PAPER).crop(box).resize((600, 330), Image.NEAREST), f'new f{k}') for k in FRAMES]
    R.col_([R.row(wt[:2]), R.row(wt[2:]), R.row(wt2[:2]), R.row(wt2[2:])], gap=12).save(R.P('review', 'old-walk8-key-waist.jpg'), quality=92)
    # whole figure
    o7 = json.load(open(R.P('loops', L.SRC, 'build.json')))['originPx']
    os_ = json.load(open(R.P('loops', 'old-stand3', 'build.json')))['originPx']
    blocks = []
    for kk, nm in ((2, '2x'), (200 / 585, 'page size')):
        for bg in (R.PAPER, R.SKY):
            gr = int(round(max(o7[1], os_[1]) * kk)) + 10
            r_ = R.row([R.figure_on_ground(outs[0][1], o7, bg, kk, gr), R.figure_on_ground(stand, os_, bg, kk, gr)], gap=0, bg=bg)
            blocks.append(R.label_tile(r_, f'{nm}: new f0 | her stand'))
    R.col_([R.row(blocks[:2], gap=16), R.row(blocks[2:], gap=16)], gap=16).save(R.P('review', 'old-walk8-key-whole.jpg'), quality=90)
    # the placements: (a) the head raised so the lower jaw rests 3 px over the scarf (as above); (b) the head at round 9's
    # height, the scarf's top pressed down to 3 px under the jaw; (c) the head at round 9's height, the scarf in front
    # of the jaw's back (her chin free in front of it)
    plc = {}
    fr = R.load(R.P('loops', L.SRC, 'frame-00.png'))
    for nm, oyt, md in (('a raised', oy_touch, 'rest'), ('b scarf pressed', 0.75, 'press'), ('c scarf in front', 0.75, 'front')):
        o_, inf_ = compose10(fr, hk, Ds, oyt, tr_[0], md)
        plc[nm] = (o_, inf_['gap'])
        Image.fromarray(o_, 'RGBA').save(R.P('review', f'old-walk8-key-place-{nm[0]}.png'))
    ptiles = [R.label_tile(R.on(r9[0], R.PAPER).crop((100, 0, 270, 200)).resize((340, 400), Image.LANCZOS), 'round 9 f0')]
    ptiles += [R.label_tile(R.on(o_, R.PAPER).crop((100, 0, 270, 200)).resize((340, 400), Image.LANCZOS), nm) for nm, (o_, _) in plc.items()]
    small = []
    for a_ in [r9[0]] + [o_ for o_, _ in plc.values()]:
        kk = 200 / 585
        im = R.on(a_, R.PAPER).resize((round(a_.shape[1] * kk), round(a_.shape[0] * kk)), Image.LANCZOS)
        small.append(R.label_tile(im.resize((im.width * 2, im.height * 2), Image.NEAREST).crop((40, 0, 200, 120)), 'page size, shown 2x', 340))
    R.col_([R.row(ptiles), R.row(small)], gap=14).save(R.P('review', 'old-walk8-key-placements.jpg'), quality=92)
    out_ = {'roger': '28 November 2026, 12:50 Seattle', 'placements': {nm: {'gap': gp} for nm, (_, gp) in plc.items()}, 'head': hinfo, 'touchingLiftLoopPx': oy_touch, 'round9TouchingLiftLoopPx': 0.75,
            'frames': {str(k): v for k, v in res.items()}}
    json.dump(out_, open(R.P('review', 'old-walk8-key.json'), 'w'), indent=1, default=float)
    print(json.dumps(out_, indent=1, default=float))


import workdir  # noqa: E402  (on the path through round9_neck)
CANE = os.path.join(workdir.REPO, 'examples', 'character-parts-lab', 'characters', 'old', 'cane.png')


def crook(a):
    """Her cane's handle (the crossbar with both ends curving down, examples/.../old/cane.png rows 0-90) on the frame's
    stick: scaled by the shafts' widths, turned with the frame's shaft, centred on the shaft's line at the top of the
    fist, laid behind the hand and the sleeve (it shows only where the frame has no skin and no yellow)."""
    h, s, v = R.hsv(a)
    st = (a[..., 3] > 200) & (h >= 20) & (h < 42) & (v > 0.6) & (s > 0.2) & (s < 0.55)
    pts = []
    for y in range(360, 560, 5):
        xs = np.nonzero(st[y, 140:300])[0] + 140
        runs = np.split(xs, np.nonzero(np.diff(xs) > 1)[0] + 1) if len(xs) else []
        runs = [r for r in runs if 5 <= len(r) <= 12]
        if runs:
            pts.append((y, runs, ))
    # the shaft: follow the run nearest the previous one, from the bottom up (the longest straight chain)
    ys_, xs_ = [], []
    prev = None
    for y, runs in reversed(pts):
        cands = [(r[0] + r[-1]) / 2 for r in runs]
        c = min(cands, key=lambda q: abs(q - prev)) if prev is not None else max(cands, key=lambda q: q)
        if prev is None or abs(c - prev) < 6:
            ys_.append(y)
            xs_.append(c)
            prev = c
    k_, b_ = np.polyfit(ys_, xs_, 1)                    # x = k y + b
    width = float(np.median([len(r) for _, rs in pts for r in rs if 5 <= len(r) <= 12]))
    skin = (a[..., 3] > 200) & (h < 33) & (s > 0.05) & (s < 0.4) & (v > 0.72)
    top = None
    for y in range(250, 420):
        x = k_ * y + b_
        if skin[y, int(x) - 10:int(x) + 11].any():
            top = y
            break
    cane = R.load(CANE)
    part = cane[:90].copy()
    sh = (part[60:, :, 3] > 128).sum(1)
    pw = float(np.median(sh))
    cx = float(np.median([np.nonzero(part[y, :, 3] > 128)[0].mean() for y in range(60, 90)]))
    sc = width / pw
    ang = np.degrees(np.arctan(k_))                     # the shaft's lean (top back when positive)
    th = np.radians(ang)
    # part px (cx, 8) (the crossbar's top middle) goes to the shaft's line at the fist's top
    ty = top + 6                                       # the crossbar runs through the fist
    tx = k_ * ty + b_
    c, s_ = np.cos(th), np.sin(th)
    M = np.array([[sc * c, sc * s_, 0.0], [-sc * s_, sc * c, 0.0]])
    M[:, 2] = np.array([tx, ty]) - M[:, :2] @ np.array([cx, 8.0])
    lay = R.affine(R.pm(part), M, a.shape)
    yel = (a[..., 3] > 200) & (h >= 33) & (h <= 62) & (s > 0.18) & (v > 0.6)
    behind = R.dil(skin, 3) | R.dil(yel, 1)               # behind the hand (its lines too) and the sleeve
    lay[behind] = 0
    lay[:, :int(round(tx)) - 1] = 0                        # its back half lies behind the hand and the sleeve
    out = R.unpm(R.over(lay, R.pm(a)))
    return out, {'shaftLeanDeg': round(float(ang), 2), 'shaftWidthPx': width, 'scale': round(sc, 3), 'fistTopY': top, 'at': [round(float(tx), 1), ty]}


def crook_still():
    blocks = []
    info = {}
    for k in (0, 30):
        a = R.load(R.P('loops', 'old-walk7-3s', f'frame-{k:02d}.png'))
        b, inf = crook(a)
        info[k] = inf
        box = (120, 250, 300, 430)
        blocks.append(R.label_tile(R.on(a, R.PAPER).crop(box).resize((540, 540), Image.LANCZOS), f'frame {k} as it is'))
        blocks.append(R.label_tile(R.on(b, R.PAPER).crop(box).resize((540, 540), Image.LANCZOS), f'frame {k} with her handle'))
        kk = 200 / 585
        small = [R.on(x, R.PAPER).resize((round(x.shape[1] * kk), round(x.shape[0] * kk)), Image.LANCZOS) for x in (a, b)]
        blocks.append(R.label_tile(R.row(small, gap=6, bg=R.PAPER), 'page size'))
    stand = R.load(R.P('loops', 'old-stand3', 'frame-00.png'))
    ref = R.label_tile(R.on(stand, R.PAPER).crop((66, 240, 246, 420)).resize((540, 540), Image.LANCZOS), 'her stand f0')
    R.col_([R.row([ref] + blocks[:3]), R.row(blocks[3:])], gap=14).save(R.P('review', 'old-walk8-key-crook.jpg'), quality=92)
    print(info)
    return info


# Round 10b (the lead, 28 November 2026): the painting's chin bottom line is where her collar cut across the face, not
# her chin. Her whole head is in her layered parts (examples/character-parts-lab/characters/old: face, neck, hair ...):
# the face part has the soft pointed chin as the lowest point and the jaw rising in one smooth curve to the ear.
PART_FIT = (32.0, 0.82, 334.0, 308.0)        # the face part on round 8's layer frame: turn, scale, shift (jawpart's fit)
PART_LINE = 1.8                              # her line's weight, key px
SS = 4                                       # supersampling of the part's outline


def part_matrix(ss=1):
    th, k, tx, ty = PART_FIT
    c, s_ = np.cos(np.radians(th)), np.sin(np.radians(th))
    return np.array([[k * c * ss, k * s_ * ss, tx * ss], [-k * s_ * ss, k * c * ss, ty * ss]])


def part_cover(shape, box=(370, 330, 540, 440)):
    """The fitted face part's coverage and its outline's coverage (her line's weight, inside the edge), 0..1 at key px,
    drawn at SS x and box-averaged (anti-aliased, no stair-steps)."""
    x0, y0, x1, y1 = box
    face = R.load(os.path.join(workdir.REPO, 'examples', 'character-parts-lab', 'characters', 'old', 'face.png'))
    fm = np.zeros(face.shape, np.float32)
    fm[..., 3] = (face[..., 3] > 128) * 255.0
    M = part_matrix(SS)
    M[0, 2] -= x0 * SS
    M[1, 2] -= y0 * SS
    hi = R.affine(fm, M, ((y1 - y0) * SS, (x1 - x0) * SS))[..., 3] > 128
    r = int(round(PART_LINE * SS))
    inner = np.asarray(Image.fromarray((hi * 255).astype(np.uint8)).filter(__import__('PIL.ImageFilter', fromlist=['x']).MinFilter(2 * r + 1))) > 127
    ring = hi & ~inner

    def down(m):
        a_ = m.astype(np.float32).reshape(y1 - y0, SS, x1 - x0, SS).mean((1, 3))
        o = np.zeros(shape, np.float32)
        o[y0:y1, x0:x1] = a_
        return o
    return down(hi), down(ring)


def head_key3(matte_path):
    """Round 10b's head (key px, premultiplied): her painting's drawn area pixel for pixel; everything the collar hid from
    her face part (its outline exactly, her line's colour and weight), filled by continuing the painting's own tone across
    the join (a diffusion from the join inwards, then the painting's grain at its own strength)."""
    s1 = R.load(R.P('prep', 'old-walk6s1-headlayer.png')).copy()
    keep = R.dil(R.largest(s1[..., 3] > 60), 1) & (s1[..., 3] > 0)
    s1[~keep] = 0
    m = R.load(matte_path)
    D = R.her_drawn(m)
    M = R.matte_transform()
    shape = s1.shape[:2]
    her = R.affine(R.pm(m) * D[..., None], M, shape)
    Dm = np.zeros(m.shape, np.float32)
    Dm[..., 3] = D * 255.0
    Ds = np.clip(R.affine(Dm, M, shape)[..., 3] / 255, 0, 1)
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    hu, su, vu = R.hsv(R.unpm(her))
    ear = R.dil((vu > 0.92) & (su < 0.12) & ((xx - 413) ** 2 + (yy - 369) ** 2 < 100) & (her[..., 3] > 0), 1)
    pc, ring = part_cover(shape)
    lower = (yy > 352) & (xx > 395)
    hidden = (pc > 0) & lower & (Ds < 0.99)
    # the collar's cut through her painting (its dark line and the paper beside it, the half-covered rim): 2 px of her
    # drawn area along the hidden part give way to the fill
    rgb_her = R.unpm(her)[..., :3].astype(int)
    cutband = R.dil(hidden, 4) & (Ds > 0) & lower & ((vu < 0.82) | (rgb_her.min(2) >= 236) | ((su < 0.1) & (vu > 0.88)) | (Ds < 0.99))
    cutband &= ~((xx > 494) & (yy < 397))                 # her chin's front line (hers) stays
    mx0, my0, mx1, my1 = R.MOUTH
    cutband &= ~((xx >= mx0 - 2) & (xx <= mx1 + 1) & (yy >= my0 - 2) & (yy <= my1 + 1))   # and her mouth, all of it
    drop = ear | cutband
    Ds = Ds * ~drop
    her = her * (~drop)[..., None]
    hs, ss_, vs = R.hsv(s1)
    hair = (ss_ < 0.16) & (vs > 0.35) & (s1[..., 3] > 0) & ~(lower & (xx >= 412))     # (grey under the face: the collar's line)
    holes = np.zeros(shape, bool)
    y0_, y1_, x0_, x1_ = 220, 480, 330, 540
    n_, lab = R.label(~(Ds > 0.5)[y0_:y1_, x0_:x1_])
    for c_ in range(1, n_ + 1):
        piece = lab == c_
        if piece.sum() < 400 and not (piece[0].any() or piece[-1].any() or piece[:, 0].any() or piece[:, -1].any()):
            holes[y0_:y1_, x0_:x1_] |= piece
    base = R.pm(s1) * ((yy < 352) | hair | (R.dil(holes, 1) & ~lower) | R.dil(ear, 2))[..., None]
    base *= (1 - (pc * lower * ~hair))[..., None]          # nothing of round 8's completions inside the part's lower face
    # the fill: fixed where her drawn area is solid, free in the hidden part (and the dropped rim)
    F = ((pc > 0) & lower & (Ds < 0.99)) | (drop & (pc > 0))
    fixed = (Ds >= 0.99)
    img = R.unpm(her)[..., :3].astype(np.float32)
    face_px = fixed & lower & (yy < 392) & (xx > 420) & (xx < 492) & (su < 0.3) & (vu > 0.8)
    wash = np.median(img[face_px], 0)
    yb0, yb1, xb0, xb1 = 330, 445, 370, 540
    V = img[yb0:yb1, xb0:xb1].copy()
    Fm = F[yb0:yb1, xb0:xb1]
    Xm = fixed[yb0:yb1, xb0:xb1]
    V[Fm] = wash
    known = Xm | Fm
    for _ in range(700):
        acc = np.zeros_like(V)
        cnt = np.zeros(V.shape[:2], np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(V, dy, 0), dx, 1)
            kn = np.roll(np.roll(known, dy, 0), dx, 1)
            acc += sh * kn[..., None]
            cnt += kn
        upd = acc / np.maximum(cnt, 1)[..., None]
        V[Fm] = upd[Fm]
    # the painting's grain at its own strength (the high-pass of her lower face)
    lum = img.mean(2)
    hp = lum - R.gblur(lum, 2.0)
    plain = R.ero(face_px, 2)
    g_std = float(1.4826 * np.median(np.abs(hp[plain] - np.median(hp[plain]))))    # robust: plain skin only
    noise = R.gblur(np.random.default_rng(10).normal(0, 1, V.shape[:2]), 0.8)
    noise *= g_std / max(1e-6, float(noise.std()))
    V += (noise * Fm)[..., None]
    fill = np.zeros(shape + (3,), np.float32)
    fill[yb0:yb1, xb0:xb1] = V
    # her line along the part's outline where the painting does not show it
    hl = np.zeros(shape, bool)
    lm_her = fixed & lower & (vu < 0.6) & (xx > 470)
    line_rgb = np.median(img[lm_her & (yy > 380)], 0) if (lm_her & (yy > 380)).any() else np.array([104, 94, 83], np.float32)
    lcov = ring * lower * (1 - Ds) * (~hair)
    cov = np.clip(pc * lower * (~hair), 0, 1)
    fl = np.zeros(shape + (4,), np.float32)
    fl[..., :3] = fill * (1 - lcov[..., None]) + line_rgb * lcov[..., None]
    fl[..., 3] = 255
    fl *= cov[..., None]
    out = R.over(fl, base)
    out = her + out * (1 - Ds[..., None])
    # pinholes inside the lower face (alpha under 230 with the silhouette closed round them): from their neighbours
    sol = out[..., 3] > 128
    closed = R.ero(R.dil(sol, 2), 2)
    pin = closed & (out[..., 3] < 230) & lower & R.ero(R.dil(pc > 0.5, 0), 1)
    for y, x in zip(*np.nonzero(pin)):
        nb = out[y - 1:y + 2, x - 1:x + 2].reshape(-1, 4)
        nb = nb[nb[:, 3] > 230]
        if len(nb):
            out[y, x] = nb.mean(0)
    info = {'partFit': PART_FIT, 'wash': wash.round(1).tolist(), 'line': line_rgb.round(1).tolist(), 'grainStd': round(g_std, 2),
            'filledPx': int((F & (pc > 0.5)).sum()), 'droppedRimPx': int(drop.sum())}
    return out.astype(np.float32), info, Ds, pc, F


# Round 10b, corrected (the lead): her layered head registers at the loops' own scale (0.48 loop px a canvas px, 0.70
# key px) by the upper head; a free-scale fit on the short front profile came out about 12 % too large. REG: the layered
# head (face, mouth.smile, eye.open, hair at their parts.json boxes, canvas crop from (880, 380)) on round 8's layer frame,
# by a grey match on the eye, brow, nose and cheek box (x 430-512, y 290-372): turn, shift (no scale).
REG = (32.75, 308.75, 296.5)
CROP0 = (880, 380)


def face_part_matrix():
    th, tx, ty = REG
    sc = 0.48 / R.K
    c, s_ = np.cos(np.radians(th)), np.sin(np.radians(th))
    Lm = np.array([[sc * c, sc * s_, tx], [-sc * s_, sc * c, ty]])
    import json as _j
    bb = _j.load(open(os.path.join(workdir.REPO, 'examples', 'character-parts-lab', 'characters', 'old', 'parts.json')))['images']
    o = np.array([bb['face']['bbox'][0] - CROP0[0], bb['face']['bbox'][1] - CROP0[1]], float)
    M = Lm.copy()
    M[:, 2] = Lm[:, :2] @ o + Lm[:, 2]
    return M


def head_key4(matte_path):
    """Her painting's drawn area pixel for pixel; below and behind the collar's cut, her own face part's pixels (wash and
    outline as she drew them), registered at the loops' scale, toned to the painting by one gain per channel (the means
    along the join), joined with a 3 px fade on the part's side only (the painting's colour carried out 3 px)."""
    s1 = R.load(R.P('prep', 'old-walk6s1-headlayer.png')).copy()
    keep = R.dil(R.largest(s1[..., 3] > 60), 1) & (s1[..., 3] > 0)
    s1[~keep] = 0
    m = R.load(matte_path)
    D = R.her_drawn(m)
    M = R.matte_transform()
    shape = s1.shape[:2]
    her = R.affine(R.pm(m) * D[..., None], M, shape)
    Dm = np.zeros(m.shape, np.float32)
    Dm[..., 3] = D * 255.0
    Ds = np.clip(R.affine(Dm, M, shape)[..., 3] / 255, 0, 1)
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    hu, su, vu = R.hsv(R.unpm(her))
    ear = R.dil((vu > 0.92) & (su < 0.12) & ((xx - 413) ** 2 + (yy - 369) ** 2 < 100) & (her[..., 3] > 0), 1)
    face = R.load(os.path.join(workdir.REPO, 'examples', 'character-parts-lab', 'characters', 'old', 'face.png'))
    part = R.affine(R.pm(face), face_part_matrix(), shape)
    pc = part[..., 3] / 255
    lower = (yy > 352) & (xx > 395)
    hidden = (pc > 0) & lower & (Ds < 0.99)
    rgb_her = R.unpm(her)[..., :3].astype(int)
    cutband = R.dil(hidden, 4) & (Ds > 0) & lower & ((vu < 0.82) | (rgb_her.min(2) >= 236) | ((su < 0.1) & (vu > 0.88)) | (Ds < 0.99))
    cutband &= ~((xx > 494) & (yy < 397))
    mx0, my0, mx1, my1 = R.MOUTH
    cutband &= ~((xx >= mx0 - 2) & (xx <= mx1 + 1) & (yy >= my0 - 2) & (yy <= my1 + 1))
    # the collar's cast shadow under the ear lobe (brown, below the lobe's line) and its rim: the collar's, not hers
    under_lobe = (xx >= 396) & (xx <= 418) & (yy >= 366) & (yy <= 392)
    lobe_shadow = under_lobe & (Ds > 0) & (((hu < 32) & (su > 0.22) & (vu < 0.88)) | (Ds < 0.99)) & ~((vu < 0.45) & (yy < 369))
    lobe_shadow = R.dil(lobe_shadow, 1) & under_lobe & (Ds > 0) & ~((hu < 32) & (su < 0.22) & (vu > 0.88) & (yy < 369))
    drop = ear | cutband | lobe_shadow
    Ds = Ds * ~drop
    her = her * (~drop)[..., None]
    hs, ss_, vs = R.hsv(s1)
    hair = (ss_ < 0.16) & (vs > 0.35) & (s1[..., 3] > 0) & ~(lower & (xx >= 412))
    # (round 8's earring fill only where her face part is: outside it, under the ear lobe, it was round 8's smudge)
    base = R.pm(s1) * ((yy < 352) | hair | (R.dil(ear, 2) & (pc > 0.5)))[..., None]
    base *= (1 - (pc * lower * ~hair))[..., None]
    # tone: the part's colour scaled per channel so its mean along the join equals the painting's
    fixed = Ds >= 0.99
    join_in = fixed & R.dil(hidden, 2) & lower & (vu > 0.8)
    pu = R.unpm(part)[..., :3].astype(np.float32)
    hv_p = R.hsv(R.unpm(part))[2]
    join_out = hidden & R.dil(fixed, 3) & (pc > 0.95) & (hv_p > 0.8)
    img = R.unpm(her)[..., :3].astype(np.float32)
    gain = img[join_in].mean(0) / np.maximum(pu[join_out].mean(0), 1)
    pt = np.clip(pu * gain, 0, 255)
    # the painting's colour carried out 3 px from the join (mean of the drawn neighbours), fading 3/4, 2/4, 1/4
    ext = img.copy()
    have = fixed & lower
    wmap = np.zeros(shape, np.float32)
    cur = have.copy()
    for k in (1, 2, 3):
        ring = R.dil(cur, 1) & ~cur & (pc > 0) & lower
        acc = np.zeros_like(ext)
        cnt = np.zeros(shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy or dx:
                    sh = np.roll(np.roll(ext * cur[..., None], dy, 0), dx, 1)
                    acc += sh
                    cnt += np.roll(np.roll(cur, dy, 0), dx, 1)
        ext[ring] = (acc[ring] / np.maximum(cnt[ring], 1)[:, None])
        wmap[ring] = 1 - k / 4
        cur = cur | ring
    dark_part = hv_p < 0.6                                     # her outline in the part: no fade over it
    wmap[dark_part] = 0
    col = pt * (1 - wmap[..., None]) + ext * wmap[..., None]
    pl = np.zeros(shape + (4,), np.float32)
    cov = np.clip(pc * lower * (~hair), 0, 1)
    pl[..., :3] = col * cov[..., None]
    pl[..., 3] = cov * 255
    out = R.over(pl, base)
    out = her + out * (1 - Ds[..., None])
    # the notch between the ear lobe and the jaw (where her neck layer lies behind the face): her neck's shadow tone
    solid = out[..., 3] > 128
    notch = R.ero(R.dil(solid, 5), 5) & ~solid & (xx >= 396) & (xx <= 425) & (yy >= 362) & (yy <= 392)
    skin_w = np.array([248, 233, 211], np.float32) * np.array(R.NECK_RATIO, np.float32)
    nk = np.zeros(shape + (4,), np.float32)
    nk[..., :3] = skin_w
    nk[..., 3] = 255
    nk *= R.gblur(notch.astype(np.float32), 0.6)[..., None].clip(0, 1) * notch[..., None] + 0 * nk
    out = R.over(out, nk)
    sol = out[..., 3] > 128
    closed = R.ero(R.dil(sol, 2), 2)
    pin = closed & (out[..., 3] < 230) & lower & R.ero(pc > 0.5, 1)
    for y, x in zip(*np.nonzero(pin)):
        nb = out[y - 1:y + 2, x - 1:x + 2].reshape(-1, 4)
        nb = nb[nb[:, 3] > 230]
        if len(nb):
            out[y, x] = nb.mean(0)
    # paper-bright pixels in the lower face: mine outside her drawn area, and (the lead, 28 November) the generator's
    # leftovers inside her painting (the lobe's rim, a ring round the mouth, the chin's front bottom; her layered face has
    # no white there): from their neighbours that are not bright
    ub = R.unpm(out)
    br = (ub[..., 3] > 200) & lower & (ub[..., :3].min(2) >= 240)
    for y, x in zip(*np.nonzero(br)):
        nb = out[y - 2:y + 3, x - 2:x + 3].reshape(-1, 4)
        ok = (nb[:, 3] > 230) & ((nb[:, :3] * 255 / np.maximum(nb[:, 3:], 1)).min(1) < 240)
        if ok.any():
            out[y, x] = nb[ok].mean(0)
    F = hidden | (drop & (pc > 0))
    info = {'reg': REG, 'scaleKey': round(0.48 / R.K, 4), 'gain': gain.round(3).tolist(), 'partPx': int((F & (pc > 0.5)).sum()),
            'droppedRimPx': int(drop.sum())}
    return out.astype(np.float32), info, Ds, pc, F


def head_checks(hk, Ds, pc, F):
    """Key px: the paper-bright pixels inside the head outside her drawn area (and in her lower face), the colour step
    across the join (her drawn area against the fill next to it, levels), and the largest distance between the head's
    lower outline and the fitted part's, along the chin and jaw (key px; x 0.6857 for loop px)."""
    u = R.unpm(hk)
    yy, xx = np.mgrid[0:u.shape[0], 0:u.shape[1]]
    lower = (yy > 352) & (xx > 395)
    inside = (u[..., 3] > 200) & lower
    paper = inside & (u[..., :3].min(2) >= 240) & ~(Ds >= 0.99)
    hv = R.hsv(u)[2]
    edge = (Ds >= 0.99) & R.dil(F & (pc > 0.5), 1) & lower & (hv > 0.8)     # her skin at the join (not her lines)
    steps = []
    for y, x in zip(*np.nonzero(edge)):
        nb = [(y + dy, x + dx) for dy in (-2, -1, 0, 1, 2) for dx in (-2, -1, 0, 1, 2) if F[y + dy, x + dx] and pc[y + dy, x + dx] > 0.9 and hv[y + dy, x + dx] > 0.8]
        if nb:
            f = np.mean([u[q][:3].astype(float) for q in nb], 0)
            steps.append(float(np.abs(u[y, x, :3].astype(float) - f).max()))
    hb = R.columns_bottom(u[..., 3] > 128)
    pb = R.columns_bottom(pc > 0.5)
    d = [abs(int(hb[x]) - int(pb[x])) for x in range(410, 500) if hb[x] >= 0 and pb[x] >= 0]
    return {'paperBrightPx': int(paper.sum()), 'joinStepMean': round(float(np.mean(steps)), 1) if steps else None,
            'joinStepMax': round(float(np.max(steps)), 1) if steps else None, 'joinPx': len(steps),
            'outlineVsPartMaxKeyPx': max(d) if d else None, 'outlineVsPartMaxLoopPx': round(max(d) * R.K, 2) if d else None}


def compose10b(fr, hk, off, raise_px, press_max):
    """One frame (round 10b): the waist fixed; round 7's head out; her head (head_key4) at round 9's height raised by
    raise_px loop px, on round 7's track; the scarf's top moved to lie 3 px under the jaw, pressed down by at most
    press_max; the neck (round 9's shadow ratio) in every gap between the head (hair included) and the scarf."""
    fixed, sw, trm, g = waist_fix(fr)
    col = R.scarf(fixed)
    body, gone = R.strip_head(fixed, col)
    ox, oy = off
    head = R.head_loop(hk, R.DX + ox, R9_TOUCH + L.UP + raise_px - oy, fr.shape)
    hm = head[..., 3] > 128
    jb = R.columns_bottom(hm)
    st = R.columns_top(col)
    front = int(np.nonzero(col)[1].max())
    jx0 = int(np.ceil(R.K * R.JAW[0][0] + R.T7[0] + R.DX + ox))
    lift = np.zeros(fr.shape[1])
    need = np.zeros(fr.shape[1])
    for x in range(jx0, front + 1):
        if st[x] >= 0 and jb[x] >= 0:
            need[x] = st[x] - (jb[x] + 1 + L.UP)
            lift[x] = np.clip(need[x], -press_max, 12)
    sm = lift.copy()
    for x in np.nonzero(lift != 0)[0]:
        sm[x] = lift[max(jx0, x - 2):min(front, x + 2) + 1].mean()
    body = L.apply_lift(body, col, sm)
    col2 = R.scarf(R.unpm(body))
    st2 = R.columns_top(col2)
    neck = np.zeros(fr.shape[:2], bool)
    for x in range(int(np.ceil(R.K * 390 + R.T7[0] + R.DX + ox)), front):   # from the hair's lowest point forward
        if jb[x] >= 0 and st2[x] >= 0 and st2[x] >= jb[x] - 3:
            neck[min(jb[x], st2[x]) - 2:max(jb[x], st2[x]) + 3, x] = True
    nk = np.zeros_like(body)
    tex = 1 + R.gblur(np.random.default_rng(11).normal(0, 1, fr.shape[:2]), 1.5) * 0.04 / 0.19
    nk[..., :3] = np.array([248, 233, 211], np.float32) * np.array(R.NECK_RATIO, np.float32) * tex[..., None]
    nk[..., 3] = 255
    nk *= neck[..., None]
    pic = R.over(head, R.over(body, nk))
    out = R.unpm(pic)
    gaps = [int(st2[x] - jb[x] - 1) for x in range(jx0, front - 1) if st2[x] >= 0 and jb[x] >= 0]
    # the scarf's height left at its front (4 px behind its front-most column)
    xf = int(np.nonzero(col2)[1].max()) - 4
    ys_ = np.nonzero(col2[:, xf])[0]
    return out, {'raisePx': raise_px, 'pressMaxPx': round(float(max(0.0, -sm.min())), 2), 'pressNeededPx': round(float(max(0.0, -need.min())), 2),
                 'scarfFrontHeightPx': int(ys_.max() - ys_.min() + 1) if len(ys_) else None,
                 'scarfFrontHeightBeforePx': int(np.ptp(np.nonzero(col[:, xf])[0]) + 1) if col[:, xf].any() else None,
                 'gap': [min(gaps), int(np.median(gaps)), max(gaps)], 'neckPx': int(neck.sum()),
                 'waist': g, 'sweaterMask': sw, 'trousersMask': trm, 'headLoop': R.unpm(head)}


def raise_for_press(fr, hk, off, limit=3.0):
    """The least raise (0.25 px steps) at which the scarf needs pressing by no more than limit."""
    col = R.scarf(fr)
    st = R.columns_top(col)
    front = int(np.nonzero(col)[1].max())
    ox, oy = off
    jx0 = int(np.ceil(R.K * R.JAW[0][0] + R.T7[0] + R.DX + ox))
    for r in np.arange(0, 14, 0.25):
        head = R.head_loop(hk, R.DX + ox, R9_TOUCH + L.UP + r - oy, fr.shape)
        jb = R.columns_bottom(head[..., 3] > 128)
        need = max(float((jb[x] + 1 + L.UP) - st[x]) for x in range(jx0, front + 1) if st[x] >= 0 and jb[x] >= 0)
        if need <= limit:
            return float(r)
    return 14.0


def stills_b():
    """Round 10b's stills: the placements sheet (P1, P2, P3), the frames P1-P3 f00, the waist sheet, the head checks."""
    hk, hinfo, Ds, pc, F = head_key4(MATTE)
    hcheck = head_checks(hk, Ds, pc, F)
    tr_ = L.track()
    fr0 = R.load(R.P('loops', L.SRC, 'frame-00.png'))
    r2 = raise_for_press(fr0, hk, tr_[0], 3.0)
    plc = {'P1': (0.0, 12.0), 'P2': (r2, 3.0), 'P3': (r2 / 2, 12.0)}
    res, outs = {}, {}
    for nm, (r, pmax) in plc.items():
        o, inf = compose10b(fr0, hk, tr_[0], r, pmax)
        Image.fromarray(o, 'RGBA').save(R.P('review', f'old-walk8b-key-{nm}-f00.png'))
        outs[nm] = o
        res[nm] = {q: inf[q] for q in ('raisePx', 'pressMaxPx', 'pressNeededPx', 'scarfFrontHeightPx', 'scarfFrontHeightBeforePx', 'gap', 'neckPx')}
    stand = R.load(R.P('loops', 'old-stand3', 'frame-00.png'))
    r6 = R.load(R.P('loops', 'old-walk4-3s', 'frame-00.png'))
    os_ = json.load(open(R.P('loops', 'old-stand3', 'build.json')))['originPx']
    o6 = json.load(open(R.P('loops', 'old-walk4-3s', 'build.json')))['originPx']
    o7 = json.load(open(R.P('loops', L.SRC, 'build.json')))['originPx']
    # head and shoulders at 3x: a 90 x 110 box round each figure's head (from its origin)
    def hs(a, o, box_rel=(-50, -600, 120, -420)):
        pad = 90
        big_ = Image.new('RGBA', (a.shape[1] + 2 * pad, a.shape[0] + 2 * pad), R.PAPER + (255,))
        big_.alpha_composite(Image.fromarray(a), (pad, pad))
        bx = (int(o[0] + box_rel[0]) + pad, int(o[1] + box_rel[1]) + pad, int(o[0] + box_rel[2]) + pad, int(o[1] + box_rel[3]) + pad)
        im = big_.convert('RGB').crop(bx)
        return im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
    top = [R.label_tile(hs(stand, os_), 'his stand f0'), R.label_tile(hs(r6, o6), 'round 6 f0')]
    top += [R.label_tile(hs(outs[nm], o7), f"{nm}: raise {res[nm]['raisePx']} px, press {res[nm]['pressMaxPx']} px") for nm in plc]
    kk = 200 / 585
    pages = []
    for bg in (R.PAPER, R.SKY):
        g_ = int(round(max(os_[1], o6[1], o7[1]) * kk)) + 8
        ims = [R.figure_on_ground(stand, os_, bg, kk, g_, 6), R.figure_on_ground(r6, o6, bg, kk, g_, 6)]
        ims += [R.figure_on_ground(outs[nm], o7, bg, kk, g_, 6) for nm in plc]
        pages.append(R.label_tile(R.row(ims, gap=0, bg=bg), 'page size: stand | round 6 | P1 | P2 | P3'))
    big = []
    for bg in (R.PAPER, R.SKY):
        g_ = int(round(max(os_[1], o6[1], o7[1]) * 1)) + 8
        ims = [R.figure_on_ground(stand, os_, bg, 1, g_, 6), R.figure_on_ground(r6, o6, bg, 1, g_, 6)]
        ims += [R.figure_on_ground(outs[nm], o7, bg, 1, g_, 6) for nm in plc]
        big.append(R.label_tile(R.row(ims, gap=0, bg=bg), '1x: stand | round 6 | P1 | P2 | P3'))
    R.col_([R.row(top, gap=8), R.row(pages, gap=16), big[0], big[1]], gap=14).save(R.P('review', 'old-walk8b-key-placements.jpg'), quality=90)
    # the waist: frames 0, 22, 45 at 3x beside his stand (the waist does not depend on the placement)
    box = (40, 290, 240, 400)
    wt = [R.label_tile(R.on(stand, R.PAPER).crop((15, 270, 215, 380)).resize((600, 330), Image.NEAREST), 'his stand f0')]
    for k in (0, 22, 45):
        fr = R.load(R.P('loops', L.SRC, f'frame-{k:02d}.png'))
        o, inf = compose10b(fr, hk, tr_[k], 0.0, 12.0)
        wt.append(R.label_tile(R.on(o, R.PAPER).crop(box).resize((600, 330), Image.NEAREST), f'new f{k}'))
        c = checks10(fr, o, {'headLoop': inf['headLoop'], 'drawnMask': np.zeros(fr.shape[:2], bool), 'waist': inf['waist'],
                             'sweaterMask': inf['sweaterMask'], 'trousersMask': inf['trousersMask']})
        res[f'waist f{k}'] = {q: c[q] for q in ('waistGreyLeftPx', 'waistFilledPx', 'waistTrousersPx', 'changedElsewherePx')}
        Image.fromarray(o, 'RGBA').save(R.P('review', f'old-walk8b-key-f{k:02d}.png'))
    R.col_([R.row(wt[:2]), R.row(wt[2:])], gap=12).save(R.P('review', 'old-walk8b-key-waist.jpg'), quality=92)
    out_ = {'head': hinfo, 'headChecks': hcheck, 'placements': res}
    json.dump(out_, open(R.P('review', 'old-walk8b-key.json'), 'w'), indent=1, default=float)
    print(json.dumps(out_, indent=1, default=float))


def jawpart():
    """Her face part (examples/.../old/face.png, the whole face outline with its jaw) fitted to the placed head by the
    front profile (rows 330-398 of round 8's layer frame: nose, lips, chin front): turn, scale, then shift. Draws the
    part's outline (blue) and her drawn area's (red) over the round 10 head, 5x: W/review/old-walk8-key-jawpart.jpg."""
    hk, _, Ds = R.head_key2(MATTE)
    face = R.load(os.path.join(workdir.REPO, 'examples', 'character-parts-lab', 'characters', 'old', 'face.png'))
    X0, Y0, X1, Y1 = 300, 200, 580, 480
    hm = (Ds > 0.5)[Y0:Y1, X0:X1]
    rows = np.arange(330 - Y0, 399 - Y0)
    rh = np.array([np.nonzero(hm[r])[0].max() if hm[r].any() else -1 for r in rows], float)
    fm = np.zeros(face.shape, np.float32)
    fm[..., 3] = (face[..., 3] > 128) * 255.0

    def warp(th, k, tx, ty):
        c, s_ = np.cos(np.radians(th)), np.sin(np.radians(th))
        M = np.array([[k * c, k * s_, tx], [-k * s_, k * c, ty]])
        return R.affine(fm, M, (Y1 - Y0, X1 - X0))[..., 3] > 128
    best = None
    for th in range(24, 46):
        for k in np.arange(0.56, 0.92, 0.02):
            m = warp(th, k, 0, 0)
            ys, xs = np.nonzero(m)
            if not len(ys):
                continue
            rp_all = np.full(m.shape[0], -1.0)
            for y in np.unique(ys):
                rp_all[y] = xs[ys == y].max()
            for dy in range(-160, 160, 2):
                idx = rows - dy
                ok = (idx >= 0) & (idx < m.shape[0])
                if ok.sum() < 60:
                    continue
                rp = rp_all[idx[ok]]
                good = (rp >= 0) & (rh[ok] >= 0)
                if good.sum() < 60:
                    continue
                dx = np.median(rh[ok][good] - rp[good])
                e = np.abs(rh[ok][good] - rp[good] - dx).mean()
                if best is None or e < best[0]:
                    best = (float(e), th, float(k), float(dx), dy)
    e, th, k, dx, dy = best
    m = warp(th, k, dx, dy)
    u = R.unpm(hk)[Y0:Y1, X0:X1]
    img = np.asarray(R.on(np.ascontiguousarray(u), R.PAPER)).copy()
    img[m & ~R.ero(m, 1)] = (0, 120, 255)
    img[hm & ~R.ero(hm, 1)] = (220, 0, 0)
    sm = m.copy()
    chin_part = int(np.nonzero(sm[:, 180:200].any(1))[0].max()) + Y0
    chin_head = int(np.nonzero(hm[:, 180:200].any(1))[0].max()) + Y0
    Image.fromarray(img).crop((80, 120, 230, 215)).resize((750, 475), Image.NEAREST).save(R.P('review', 'old-walk8-key-jawpart.jpg'), quality=92)
    out = {'profileErrorPx': round(e, 2), 'turnDeg': th, 'scale': round(k, 3), 'shift': [round(dx + X0, 1), dy + Y0],
           'chinBottomPartKeyPx': chin_part, 'chinBottomHeadKeyPx': chin_head}
    print(out)
    return out


if __name__ == '__main__':
    import workdir
    args = workdir.positional(__doc__, 2, 2)
    MATTE = args[1]
    {'stills': stills, 'stillsb': stills_b, 'crook': crook_still, 'jawpart': jawpart}[args[0]]()
