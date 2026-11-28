"""Round 10 (Roger, 28 November 2026, 12:50 Seattle, on old-walk7-3s): her chin was flattened (the head's shape wrong),
and a strip under the waistcoat clips through onto the yellow sweater; the walk's posture and the hands are right.
Free composition, numpy + Pillow only.

    round10.py --work DIR stills         (W = DIR/ages: W/review/old-walk8-key-{chin,waist,whole,crook}.jpg and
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
    cs.sort(key=lambda c: -c['y1'])
    H1 = cs[0]
    H2 = None
    for c in cs[1:]:
        if c['x0'] > H1['x1'] - 4 and c['y1'] > H1['y0'] - 6 and c['area'] < 1500 and c['y0'] > H1['y0'] - 20:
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


def waist_fix(a, g=None):
    """Returns the fixed frame (uint8 RGBA), the sweater-fill mask, the trousers-fill mask and the geometry.
    The waistcoat's bottom edge: measured above the back hem piece (its first dark or saturated pixel above the hem's own
    top line), fitted with one smooth curve (quadratic) and carried on with its slope across the wedge. Everything
    between that curve and the hem's lower line becomes sweater (the hem's own yellow below its old top line stays; a
    hand, the stick and the transparent are never touched); the waistcoat's edge is drawn once along the curve in its own
    dark; the wedge's tail below the hem line becomes the trousers' paint from 12 px behind."""
    g = g or waist_geometry(a)
    yel, stop, tr, grey = waist_classes(a)
    H1 = g['H1']
    hem = g['hem']
    h_, s_, v_ = R.hsv(a)
    vest = (a[..., 3] > 200) & (((s_ > 0.45) & (v_ < 0.62)) | (v_ < 0.36)) & ~yel
    xx_ = np.arange(a.shape[1])[None, :]
    # (the stick only lies in front of the hem's front; a hand only by the wedge: elsewhere such colours are band paint)
    skin = (h_ < 33) & (s_ < 0.35) & (v_ > 0.75) & (xx_ > H1['x1'] + 2)
    stick = (h_ >= 22) & (h_ < 40) & (v_ > 0.62) & ~yel & (xx_ > g['front'])
    top, edge = {}, {}
    for x in range(H1['x0'], H1['x1'] + 1):
        ys = np.nonzero(yel[H1['y0']:H1['y1'] + 1, x])[0]
        if not len(ys):
            continue
        t = H1['y0'] + int(ys.min())
        top[x] = t
        for y in range(t - 3, t - 22, -1):
            if vest[y, x]:
                edge[x] = y
                break
    xe = np.array(sorted(edge))
    ye = np.array([edge[x] for x in xe], float)
    med = np.array([np.median(ye[max(0, i - 4):i + 5]) for i in range(len(ye))])
    cq = np.polyfit(xe, med, 2)
    xr = xe[-1]
    slope = 2 * cq[0] * xr + cq[1]
    efit = lambda x: float(np.polyval(cq, min(x, xr)) + slope * max(0, x - xr))
    x_back = H1['x0'] - 6
    sweater = np.zeros(a.shape[:2], bool)
    cover = np.zeros(a.shape[:2], np.float32)                # fill coverage (anti-aliased top row)
    for x in range(x_back, g['front'] + 1):
        e = efit(x)
        yh = hem.get(x, int(round(e + 12)))
        t = top.get(x, -1)
        for y in range(int(np.floor(e)), yh + 1):
            if skin[y, x] or stick[y, x] or a[y, x, 3] < 200:
                continue
            if yel[y, x] and y > t + 2 and t >= 0:
                continue
            if yel[y, x] and t < 0 and y > e + 2:
                continue
            c = float(np.clip(y + 1 - e, 0, 1))
            if c <= 0:
                continue
            sweater[y, x] = True
            cover[y, x] = c
    # the wedge, by its shape (as before): band's front end, the front piece's top-back corner, down to the hem line
    xw = H1['x1'] - 10
    if g['H2'] is not None:
        tx2, ty2 = g['H2']['x0'], g['H2']['y0']
    else:
        tx2 = g['front']
        ty2 = efit(tx2)
    quad = [(xw, efit(xw) + 1), (tx2, ty2), (tx2, hem.get(tx2, hem[max(hem)])), (H1['x1'], hem[H1['x1']]), (xw, hem.get(xw, efit(xw) + 12))]
    im = Image.fromarray(np.zeros(a.shape[:2], np.uint8))
    ImageDraw.Draw(im).polygon(quad, fill=1)
    qm = (np.asarray(im) > 0) & (a[..., 3] > 200) & ~skin & ~stick & ~yel
    sweater |= qm
    cover[qm] = 1
    g['wedge'] = [[round(float(p_[0]), 1), round(float(p_[1]), 1)] for p_ in quad]
    g['vestEdgeFit'] = [float(q) for q in cq]
    out = a.copy()
    ys, xs = np.nonzero(sweater)
    for y, x in zip(ys, xs):
        xx = x if x >= H1['x0'] + 6 else 2 * (H1['x0'] + 6) - x
        xx = int(np.clip(xx, H1['x0'] + 6, H1['x1'] - 12))
        while xx not in top:
            xx -= 1
        t = top[xx]
        yy = int(np.clip(t + (t - y) + 4, t + 3, hem.get(xx, t + 10) - 3))
        while not yel[yy, xx] and yy < hem.get(xx, yy):
            yy += 1
        c = cover[y, x]
        out[y, x, :3] = np.clip(a[yy, xx, :3] * c + a[y, x, :3] * (1 - c) + 0.5, 0, 255).astype(np.uint8)
        out[y, x, 3] = 255
    # the waistcoat's edge, once, along the curve, in its own dark (the median of its dark pixels just above the edge)
    dark = vest & (v_ < 0.4)
    near = np.zeros_like(dark)
    for x in range(H1['x0'], H1['x1']):
        e = int(round(efit(x)))
        near[e - 3:e + 1, x] = True
    line_rgb = np.median(a[dark & near][:, :3].astype(np.float32), 0) if (dark & near).any() else np.array([70, 48, 34], np.float32)
    lm = R.line_mask(a.shape[:2], [(x, efit(x)) for x in np.arange(x_back, xw + 1, 1.0)], 1.3)
    lm[skin | stick] = 0
    o = out.astype(np.float32)
    o[..., :3] = o[..., :3] * (1 - lm[..., None]) + line_rgb * lm[..., None]
    out = np.clip(o + 0.5, 0, 255).astype(np.uint8)
    # the wedge's tail below the hem line: the trousers' paint from 12 px behind (16 if that is not trousers)
    trousers = np.zeros_like(sweater)
    for x in range(H1['x1'] - 6, g['front'] + 5):
        yh = hem.get(x, hem[max(hem)])
        for y in range(yh + 1, yh + 23):
            if a[y, x, 3] < 200 or skin[y, x] or stick[y, x] or yel[y, x]:
                continue
            for dx in (-12, -16, -20):
                q = (y, x + dx)
                if a[q][3] > 200 and not yel[q] and not skin[q] and not stick[q] and q[1] < H1['x1'] - 6:
                    out[y, x] = a[q]
                    trousers[y, x] = True
                    break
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
    {'stills': stills, 'crook': crook_still, 'jawpart': jawpart}[args[0]]()
