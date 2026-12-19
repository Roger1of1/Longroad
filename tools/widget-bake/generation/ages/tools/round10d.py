"""Round 10d (28 November 2026): the one-master waist of round 10c with the master's finish redone and the sleeve as a
second rigid layer. numpy + Pillow only; it reuses round10c.py's registration (Md) and its warps.

The master's finish (master_clean2, on the 3x dirty master Md, once):
- the yellow of the strip, the join and the band's old top outline and pale rim: one smooth field taken from the band's
  own good pixels (blurred over them only, normalised by the mask, so it extends under the fill) plus the band's own
  grain (its high-pass, from its interior), no patches;
- the waistcoat's lower edge: one soft, slightly uneven edge along its measured line all the way, behind the sleeve and
  in front of it, and at the far back following the waistcoat's own edge, with the figure's back outline kept;
- the hem's new stretch: the band's own bottom outline (its cross-section measured and reused) on one smooth Hermite
  curve from the band's hem into the front piece's own outline;
- the trousers where the crease's tail was: a field from the trousers' own good pixels beside it plus their grain,
  shaped to the tail, soft at its edge.

The sleeve (sleeve_matte, build_frames2): through round 9 the forearm, elbow to cuff, is one rigid drawing too (the
lead's torsotrack.py, box -130..170 x -420..-200 about the origin, track-forearm). Its silhouette with its outline is
read once from the lead's seen.png at 3x (the region seen alike in every frame, grown through its outline to the
outline's outer side) and carried into each frame by the forearm's track. Inside it the frame's own pixels stay; outside
it, inside the master's support, the clean master shows, except on the hand and the stick (by colour).
"""
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import round9_neck as R  # noqa: E402  (it reads --work)
import round10c as C  # noqa: E402

SC = 3
ARM_BOX = (-130, 170, -420, -200)      # the forearm crop about the origin: frame x 20..320, y 173..393
ARM_C = (170.0, 283.0)
NEAR_SPRITE = 0                        # round 10e: see build_frames3
LIFT = 0.35                            # see master_clean2: the waistcoat's edge in front of the sleeve                 # the forearm track's centre, frame px


def normblur(rgb, mask, sg):
    m = mask.astype(np.float32)
    num = np.stack([R.gblur(rgb[..., c] * m, sg) for c in range(rgb.shape[2])], -1)
    den = R.gblur(m, sg)
    return num / np.maximum(den, 1e-4)[..., None], den


def field(rgb, mask):
    """A smooth wash from the masked pixels, extended under the unmasked ones (fine where near, coarse where far)."""
    f1, d1 = normblur(rgb, mask, 6.0)
    f2, d2 = normblur(rgb, mask, 22.0)
    f3, d3 = normblur(rgb, mask, 50.0)
    mean = rgb[mask].mean(0)
    w3 = np.clip(d3 / 0.05, 0, 1)[..., None]
    f3 = f3 * w3 + mean * (1 - w3)
    w2 = np.clip(d2 / 0.1, 0, 1)[..., None]
    f2 = f2 * w2 + f3 * (1 - w2)
    w = np.clip(d1 / 0.25, 0, 1)[..., None]
    return f1 * w + f2 * (1 - w)


def hermite(x0, y0, k0, x1, y1, k1, xs):
    t = (xs - x0) / float(x1 - x0)
    L = float(x1 - x0)
    h00, h10, h01, h11 = 2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t, -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2
    return h00 * y0 + h10 * L * k0 + h01 * y1 + h11 * L * k1


def smooth_series(xs, ys, m=15, a=21):
    med = np.array([np.median(ys[max(0, i - m // 2):i + m // 2 + 1]) for i in range(len(ys))])
    return np.array([med[max(0, i - a // 2):i + a // 2 + 1].mean() for i in range(len(med))])


def master_clean2(md):
    u = R.unpm(md)
    h, s, v, op, yel, vest = C.classes(u)
    H, Wd = u.shape[:2]
    yy, xx = np.mgrid[0:H, 0:Wd]
    rgb = u[..., :3].astype(np.float32)
    yb, ybot = {}, {}
    for x in range(80, 380):
        ys_ = np.nonzero(yel[236:300, x])[0]
        if len(ys_) and x < 352:
            yb[x] = 236 + int(ys_.min())
        ysb = np.nonzero(yel[250:365, x])[0]
        if len(ysb):
            ybot[x] = 250 + int(ysb.max())
    fb = {}
    for x in range(390, 466):
        ys_ = np.nonzero(yel[222:300, x])[0]
        if len(ys_):
            fb[x] = 222 + int(ys_.max())

    # --- the hem: the band's own bottom to x 330, the front piece's own bottom from x 398, one Hermite curve between
    XA, XB = 330, 412
    ax = np.array([x for x in range(290, XA + 1) if x in ybot])
    ka, ca = np.polyfit(ax, [ybot[x] for x in ax], 1)
    bx = np.array([x for x in range(400, 440) if x in fb])
    kb, cb = np.polyfit(bx, [fb[x] for x in bx], 1)
    hemc = np.zeros(Wd)
    for x in range(Wd):
        if x <= XA:
            hemc[x] = ybot.get(x, ka * x + ca)
        elif x >= XB:
            hemc[x] = fb.get(x, kb * x + cb)
        else:
            hemc[x] = hermite(XA, ka * XA + ca, ka, XB, kb * XB + cb, kb, float(x))

    # --- the waistcoat's lower edge (the top of the strip and the crease), measured once, smoothed, soft everywhere
    def top_at(x):
        start = (yb[x] - 6) if x in yb else int(hemc[x]) - 3
        y = start
        while y > 186:
            if yel[y, x] and y < start - 1:
                return y + 1
            if s[y, x] > 0.42 and v[y, x] < 0.62 and s[y - 1, x] > 0.42 and v[y - 1, x] < 0.62:
                return y + 1
            y -= 1
        return None
    tops = {}
    for x in range(80, 396):
        t = top_at(x)
        if t is not None and u[t, x, 3] > 120:
            tops[x] = t
    for x in range(350, 396):
        if tops.get(x, 999) > 270 or x > 370:             # (the crease's columns; past 370 the front piece's own
            tops.pop(x, None)                              # outline would stop the scan: the edge is held level)
    xs_t = np.array(sorted(tops))
    ys_t = np.array([tops[x] for x in xs_t], float)
    sm = smooth_series(xs_t, ys_t)
    T = {x: float(np.interp(x, xs_t, sm)) for x in range(80, 401)}
    # in front of the sleeve the master's own tops sit low (the sleeve's ghost leaves teeth of waistcoat under the cuff):
    # the edge is drawn a third of the way from them toward the line continued from behind the sleeve
    lx = np.arange(250, 301)
    kl, cl = np.polyfit(lx, [T[x] for x in lx], 1)
    for x in range(301, 401):
        wl = LIFT * float(np.clip((x - 300) / 25.0, 0, 1))
        T[x] = float((1 - wl) * T[x] + wl * (kl * x + cl))
    rng = np.random.default_rng(21)
    nz = np.convolve(rng.normal(0, 1, Wd + 40), np.ones(15) / 15, 'same')[20:20 + Wd]
    nz *= 1.2 / max(1e-6, nz.std())

    # --- where the yellow is laid anew
    outside = u[..., 3] < 120
    back_line = R.dil(outside, 4) & (v < 0.5) & ~outside         # the figure's back outline: kept as it is
    keep = R.gblur(R.dil(back_line, 1).astype(np.float32), 0.8)
    P = np.zeros((H, Wd), np.float32)
    for x in range(80, 421):
        top = T[min(x, 400)]
        bottom = (yb[x] + 18) if (x in yb and x < 300) else hemc[x] - 2
        for y in range(int(np.floor(top)) - 4, int(np.ceil(bottom)) + 1):
            if outside[y, x]:
                continue
            c = float(np.clip((y - (top + nz[x])) / 4.5 + 0.5, 0, 1))
            if x in yb and x < 300:
                c *= float(np.clip((yb[x] + 18 - y) / 6.0, 0, 1))      # into the band's own yellow below
            c *= float(np.clip((420 - x) / 12.0, 0, 1))                # into the front piece's own paint
            P[y, x] = c
    P *= (1 - np.clip(keep * 1.3, 0, 1))

    # the yellow: the band's wash as a field, the band's grain on it
    G = np.zeros((H, Wd), bool)
    for x in range(100, 341):
        if x in yb and x in ybot:
            G[yb[x] + 20:ybot[x] - 8, x] = True
    G &= R.ero(yel, 3)
    F = field(rgb, G)
    base3, _ = normblur(rgb, G, 3.0)
    hp = (rgb - base3) * G[..., None]
    cols = sorted(x for x in range(100, 341) if G[:, x].sum() > 20)
    lo_, hi_ = cols[0], cols[-1]
    span = hi_ - lo_
    grain = np.zeros_like(rgb)
    for y, x in zip(*np.nonzero(P > 0)):
        q = (x - lo_) % (2 * span)
        xs_ = lo_ + (q if q <= span else 2 * span - q)
        gy = np.nonzero(G[:, xs_])[0]
        if not len(gy):
            continue
        d = int(round(y - T[min(x, 400)])) % (2 * len(gy))
        ys_ = gy[d if d < len(gy) else 2 * len(gy) - 1 - d]
        grain[y, x] = hp[ys_, xs_]
    Y = np.clip(F + grain, 0, 255)
    mc = md.copy()
    Pm = P[..., None]
    mc[..., :3] = md[..., :3] * (1 - Pm) + Y * Pm
    mc[..., 3] = md[..., 3] * (1 - P) + 255 * P
    mc[..., :3] = np.clip(mc[..., :3], 0, mc[..., 3:])

    # --- the trousers where the crease's tail was: shaped to the tail, the trousers' wash and grain
    below = yy > hemc[None, :] + 5
    tail = op & below & (xx >= 328) & (xx <= 412) & (yy < 372) & ((v < 0.47) | yel | (v > 0.72) | (s > 0.44))
    tail = R.dil(tail, 6) & op & below
    Ts = np.clip(R.gblur(tail.astype(np.float32), 1.6) * 1.4, 0, 1) * (yy > hemc[None, :] + 3)
    K = op & below & ~R.dil(tail, 3) & (xx >= 270) & (xx <= 450) & (v > 0.3) & (v < 0.75) & ~yel & (yy < 420) & (s < 0.44)
    TF = field(rgb, K)
    tb3, _ = normblur(rgb, K, 3.0)
    thp = (rgb - tb3) * K[..., None]
    tgrain = np.zeros_like(rgb)
    for y, x in zip(*np.nonzero(Ts > 0)):
        for dxs in (-48, 48, -72, 72, -96):
            xs_ = x + dxs
            if 0 <= xs_ < Wd and K[y, xs_]:
                tgrain[y, x] = thp[y, xs_]
                break
    TY = np.clip(TF + tgrain, 0, 255)
    Tm = Ts[..., None]
    mc[..., :3] = mc[..., :3] * (1 - Tm) + TY * Tm * (mc[..., 3:] / 255.0)
    mc[..., :3] = np.clip(mc[..., :3], 0, mc[..., 3:])

    # --- the hem's new stretch: the band's own bottom outline, its cross-section reused along the curve
    prof = []
    offs = np.arange(-4, 10)
    for o in offs:
        prof.append(np.median([rgb[ybot[x] + o, x] for x in range(200, 300) if x in ybot], 0))
    prof = np.array(prof, np.float32)
    for x in range(XA - 8, XB + 17):
        wx = float(np.clip(min((x - (XA - 8)) / 8.0, ((XB + 16) - x) / 16.0), 0, 1))
        for y in range(int(hemc[x]) - 5, int(hemc[x]) + 11):
            o = y - hemc[x]
            if o < offs[0] or o > offs[-1]:
                continue
            col = np.array([np.interp(o, offs, prof[:, c]) for c in range(3)])
            wo = float(np.clip(min(o - offs[0], offs[-1] - o) / 2.0, 0, 1))
            w_ = wx * wo
            a_ = mc[y, x, 3] / 255.0
            mc[y, x, :3] = mc[y, x, :3] * (1 - w_) + col * a_ * w_
    mc = mc.astype(np.float32)
    parts = {'hem': {'XA': XA, 'XB': XB, 'bandSlope': float(ka), 'pieceSlope': float(kb)},
             'hemProfile': prof.round(1).tolist(), 'yellowPx': int((P > 0.02).sum()), 'trousersPx': int((Ts > 0.02).sum()),
             'edge': {int(x): round(y, 2) for x, y in T.items()}}
    master_clean2.P, master_clean2.Ts = P, Ts
    return mc, parts


# ------------------------------------------------------------------ the sleeve
def sleeve_matte(seen_png, seed=(300, 291), thr=0.95, grow=0.5, steps=6, ylim=470):
    """The sleeve's silhouette with its outline, in the forearm's coordinates at 3x, soft over about one loop pixel."""
    seen = np.asarray(Image.open(seen_png)).astype(np.float32) / 255
    m = R.ero(seen > thr, 1)
    H, W = m.shape
    lab = np.zeros_like(m)
    q = deque([seed])
    lab[seed] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            y2, x2 = y + dy, x + dx
            if 0 <= y2 < H and 0 <= x2 < W and m[y2, x2] and not lab[y2, x2] and y2 < ylim:
                lab[y2, x2] = True
                q.append((y2, x2))
    lab = R.dil(lab, 1)
    bg = np.zeros_like(lab)
    q = deque([(0, 0)])
    bg[0, 0] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            y2, x2 = y + dy, x + dx
            if 0 <= y2 < H and 0 <= x2 < W and not lab[y2, x2] and not bg[y2, x2]:
                bg[y2, x2] = True
                q.append((y2, x2))
    m = ~bg
    for _ in range(steps):
        ring = R.dil(m, 1) & ~m
        m = m | (ring & (seen > grow))
    m = R.ero(R.dil(m, 2), 2)
    soft = np.clip((R.gblur(m.astype(np.float32), 1.5) - 0.5) * 1.6 + 0.5, 0, 1)
    return m, soft


def arm_to_frame3(p):
    """PIL AFFINE: output pixel of the waist crop at 3x -> input pixel of the forearm reference at 3x."""
    dx, dy, deg = p
    wx0, wy0, _, _ = C.crop_xy()
    fx0, fy0 = 150 + ARM_BOX[0], 593 + ARM_BOX[2]
    cx, cy = ARM_C
    t = np.deg2rad(deg)
    a, b, d, e = np.cos(t), np.sin(t), -np.sin(t), np.cos(t)
    ox, oy = wx0 - cx - dx, wy0 - cy - dy
    c0 = SC * (a * ox + b * oy + cx - fx0)
    f0 = SC * (d * ox + e * oy + cy - fy0)
    return (a, b, c0, d, e, f0)


def hand_stick(fc, mdk, mck, sl):
    """Outside the sleeve: the hand (skin) and the stick (wood) by colour where the frame disagrees with the master,
    with their own dark outlines (within 2 px, darker than v 138); never the old crease or the sleeve's outline."""
    d = C.shift_min_diff(fc, mdk, 1)
    db = R.gblur(d.astype(np.float32), 0.8)
    clear = R.dil(R.ero(db > 34, 1), 1)
    uf = R.unpm(fc)
    a = uf[..., :3].astype(np.float32) / 255
    mx, mn = a.max(2), a.min(2)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    r_, g_, b_ = a[..., 0], a[..., 1], a[..., 2]
    hue = np.degrees(np.arctan2(np.sqrt(3) * (g_ - b_), 2 * r_ - g_ - b_)) % 360
    light_warm = (mx > 0.55) & (sat < 0.6) & ((hue < 34) | (hue > 330))
    hs = clear & light_warm & (sl < 0.5)
    near = R.dil(hs, 2) & ~hs
    vf = uf[..., :3].astype(np.float32).max(2)
    vm = R.unpm(mck)[..., :3].astype(np.float32).max(2)
    rim = near & (vf < np.minimum(vm - 14, 138)) & (sl < 0.5)
    occ = hs | rim
    return np.clip(R.gblur(occ.astype(np.float32), 0.6) * 1.4, 0, 1) * R.dil(occ, 1), hs, rim


def build_frames2(md, mc, track, arm_track, sleeve_soft3, frames7, frames8):
    x0, y0, w, h = C.crop_xy()
    D = mc - md
    sup3 = (np.abs(D).max(2) > 0.75).astype(np.float32)
    sl3 = np.repeat((sleeve_soft3 * 255)[..., None], 4, 2).astype(np.float32)
    outs, log = [], []
    for k in range(len(frames7)):
        a7, a8 = frames7[k], frames8[k]
        out = a7.copy()
        hr = C.head_rows(a8, a7)
        out[:hr] = a8[:hr]
        p = track[k]
        M = C.to_frame3(p)
        mdk = C.down3(C.warp_planes(md, M, (w * SC, h * SC)))
        mck = C.down3(C.warp_planes(mc, M, (w * SC, h * SC)))
        supk = C.down3(C.warp_planes(sup3[..., None].repeat(4, 2) * 255, M, (w * SC, h * SC)))[..., 0] / 255.0
        slk = C.down3(C.warp_planes(sl3, arm_to_frame3(arm_track[k]), (w * SC, h * SC)))[..., 0] / 255.0
        supm = np.clip(supk * 1.5, 0, 1)
        fc = R.pm(a7[y0:y0 + h, x0:x0 + w])
        occ, hs, rim = hand_stick(fc, mdk, mck, slk)
        cover = np.maximum(slk, occ)
        cover[slk > 0.99] = 1.0                                # (inside the sleeve: its own bytes, exactly)
        wgt = supm * (1 - cover)
        new = fc + wgt[..., None] * (mck - fc)
        crop_new = np.clip(np.round(R.unpm(np.clip(new, 0, 255))), 0, 255).astype(np.uint8)
        sel = (supk > 0.004) & (wgt > 0.004)
        sel[:max(0, hr - y0)] = False
        region = out[y0:y0 + h, x0:x0 + w]
        region[sel] = crop_new[sel]
        uncov = (supk > 0.5) & (wgt > 0.99)
        fo = R.pm(out[y0:y0 + h, x0:x0 + w]).astype(np.float32)
        dm = np.abs(fo - mck).max(2)
        uo = out[y0:y0 + h, x0:x0 + w]
        _, ss, vv = C.hsv3(uo)
        orig = a7[y0:y0 + h, x0:x0 + w]
        inside = slk > 0.99
        outs.append(out)
        log.append({'frame': k, 'track': [float(q) for q in p], 'armTrack': [float(q) for q in arm_track[k]],
                    'headRows': hr, 'supportPx': int((supk > 0.004).sum()), 'writtenPx': int(sel.sum()),
                    'sleevePx': int(((supk > 0.004) & (slk > 0.5)).sum()),
                    'handStickPx': int(((supk > 0.004) & (occ > 0.5)).sum()), 'rimPx': int((rim & (supk > 0.004)).sum()),
                    'over28': int((uncov & (dm > 28)).sum()),
                    'maxDiffUncovered': round(float(dm[uncov].max()) if uncov.any() else 0.0, 1),
                    'greyLeft': int((uncov & (ss < 0.22) & (vv < 0.7) & (uo[..., 3] > 200)).sum()),
                    'changedInsideSleeve': int((inside & (uo != orig).any(2)).sum())})
    return outs, log


# ------------------------------------------------------------------ round 10e: the fist joins the sprite
def _flood(mask, seed, keep=None):
    H, W = mask.shape
    lab = np.zeros_like(mask)
    if not mask[seed]:
        return lab
    q = deque([seed])
    lab[seed] = True
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            y2, x2 = y + dy, x + dx
            if 0 <= y2 < H and 0 <= x2 < W and mask[y2, x2] and not lab[y2, x2] and (keep is None or keep[y2, x2]):
                lab[y2, x2] = True
                q.append((y2, x2))
    return lab


def sprite_matte(seen_png, median_png, fist_seed=(400, 540), fist_box=(430, 690, 320, 490), fist_thr=0.55,
                 grow=0.5, steps=6):
    """Sleeve and fist, in the forearm's coordinates at 3x: the sleeve as in sleeve_matte; the fist the region seen
    alike in at least 55% of the frames (the fingers vary a little), flooded from the palm next to the cuff inside a box round the fist (its
    lower edge, and a short stretch of the stick's top under it); holes filled; grown by the sleeve's rule (6 px
    through pixels seen in half the frames, never onto the paper); softened over about one loop pixel."""
    seen = np.asarray(Image.open(seen_png)).astype(np.float32) / 255
    med = np.asarray(Image.open(median_png).convert('RGB')).astype(np.float32)
    fig = np.abs(med - med[5, -10]).max(2) > 10
    H, W = seen.shape
    sleeve, _ = sleeve_matte(seen_png, steps=0)
    x0, x1, y0, y1 = fist_box
    box = np.zeros((H, W), bool)
    box[y0:y1, x0:x1] = True
    fist = _flood(R.ero((seen > fist_thr) & fig, 1), fist_seed, keep=box)
    fist = R.dil(fist, 1) & box
    m = sleeve | fist
    bg = _flood(~m, (0, 0))
    m = ~bg
    for _ in range(steps):
        ring = R.dil(m, 1) & ~m
        m = m | (ring & (seen > grow) & fig)
    for _ in range(4):                                       # (the fist's own outline varies more: 4 px further
        ring = R.dil(m, 1) & ~m & box                        # through pixels seen in 30% of the frames)
        m = m | (ring & (seen > 0.3) & fig)
    m = R.ero(R.dil(m, 2), 2) & fig
    soft = np.clip((R.gblur(m.astype(np.float32), 1.5) - 0.5) * 1.6 + 0.5, 0, 1)
    return m, soft, fist


def build_frames3(md, mc, track, arm_track, sprite_soft3, arm_median_rgb, frames7, frames8, edge_tol=28):
    """build_frames2 with the sleeve-and-fist sprite. In the sprite's soft edge only (0 < matte < 0.99), a frame pixel
    that disagrees with the sprite's own median carried into the frame (by more than edge_tol, both on the median's
    paper) is old paint behind the sprite: the master shows there."""
    x0, y0, w, h = C.crop_xy()
    D = mc - md
    sup3 = (np.abs(D).max(2) > 0.75).astype(np.float32)
    sl3 = np.repeat((sprite_soft3 * 255)[..., None], 4, 2).astype(np.float32)
    paper = arm_median_rgb[5, -10].astype(np.float32)
    med4 = np.concatenate([arm_median_rgb.astype(np.float32), np.full(arm_median_rgb.shape[:2] + (1,), 255, np.float32)], 2)
    outs, log = [], []
    for k in range(len(frames7)):
        a7, a8 = frames7[k], frames8[k]
        out = a7.copy()
        hr = C.head_rows(a8, a7)
        out[:hr] = a8[:hr]
        p = track[k]
        M = C.to_frame3(p)
        Ma = arm_to_frame3(arm_track[k])
        mdk = C.down3(C.warp_planes(md, M, (w * SC, h * SC)))
        mck = C.down3(C.warp_planes(mc, M, (w * SC, h * SC)))
        supk = C.down3(C.warp_planes(sup3[..., None].repeat(4, 2) * 255, M, (w * SC, h * SC)))[..., 0] / 255.0
        slk = C.down3(C.warp_planes(sl3, Ma, (w * SC, h * SC)))[..., 0] / 255.0
        medk = C.down3(C.warp_planes(med4, Ma, (w * SC, h * SC)))[..., :3]
        orig = a7[y0:y0 + h, x0:x0 + w]
        al = orig[..., 3:].astype(np.float32) / 255
        onp_ = orig[..., :3].astype(np.float32) * al + paper * (1 - al)
        dis = np.abs(onp_ - medk).max(2) > edge_tol
        edge = (slk > 0.0) & (slk < 0.99)
        slk = np.where(edge & dis, 0.0, slk)
        # (tried: letting the layer reach past D's support up to the sprite; it wrote the master over the fist's lower
        # edge wherever the fist's pose differs from its median (frames 6-10, 53-55), so it is off: NEAR_SPRITE = 0)
        near = R.dil(slk > 0.02, 4) & R.dil(supk > 0.5, 6) & (slk < 0.99) & (NEAR_SPRITE > 0)
        supk = np.maximum(supk, near.astype(np.float32))
        supm = np.clip(supk * 1.5, 0, 1)
        fc = R.pm(orig)
        occ, hs, rim = stick_only(fc, mdk, mck, slk)
        cover = np.maximum(slk, occ)
        cover[slk > 0.99] = 1.0
        wgt = supm * (1 - cover)
        new = fc + wgt[..., None] * (mck - fc)
        crop_new = np.clip(np.round(R.unpm(np.clip(new, 0, 255))), 0, 255).astype(np.uint8)
        sel = (supk > 0.004) & (wgt > 0.004)
        sel[:max(0, hr - y0)] = False
        region = out[y0:y0 + h, x0:x0 + w]
        region[sel] = crop_new[sel]
        uncov = (supk > 0.5) & (wgt > 0.99)
        fo = R.pm(out[y0:y0 + h, x0:x0 + w]).astype(np.float32)
        dm = np.abs(fo - mck).max(2)
        uo = out[y0:y0 + h, x0:x0 + w]
        _, ss, vv = C.hsv3(uo)
        inside = slk > 0.99
        outs.append(out)
        log.append({'frame': k, 'track': [float(q) for q in p], 'armTrack': [float(q) for q in arm_track[k]],
                    'headRows': hr, 'supportPx': int((supk > 0.004).sum()), 'writtenPx': int(sel.sum()),
                    'spritePx': int(((supk > 0.004) & (slk > 0.5)).sum()), 'nearSpritePx': int(near.sum()), 'edgeDroppedPx': int((edge & dis & (supk > 0.004)).sum()),
                    'stickPx': int(((supk > 0.004) & (occ > 0.5)).sum()), 'rimPx': int((rim & (supk > 0.004)).sum()),
                    'over28': int((uncov & (dm > 28)).sum()),
                    'maxDiffUncovered': round(float(dm[uncov].max()) if uncov.any() else 0.0, 1),
                    'greyLeft': int((uncov & (ss < 0.22) & (vv < 0.7) & (uo[..., 3] > 200)).sum()),
                    'changedInsideSprite': int((inside & (uo != orig).any(2)).sum())})
    return outs, log


def stick_only(fc, mdk, mck, sl):
    """Round 10e: with the fist in the sprite, only the stick's shaft is still found by colour: wood (warm hue,
    saturation 0.3 to 0.65, value over 0.45) where the frame disagrees with the master, outside the sprite, with its own
    dark outline within 2 px."""
    d = C.shift_min_diff(fc, mdk, 1)
    clear = R.dil(R.ero(R.gblur(d.astype(np.float32), 0.8) > 34, 1), 1)
    uf = R.unpm(fc)
    a = uf[..., :3].astype(np.float32) / 255
    mx, mn = a.max(2), a.min(2)
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    r_, g_, b_ = a[..., 0], a[..., 1], a[..., 2]
    hue = np.degrees(np.arctan2(np.sqrt(3) * (g_ - b_), 2 * r_ - g_ - b_)) % 360
    wood = (mx > 0.45) & (sat > 0.3) & (sat < 0.65) & (hue > 15) & (hue < 36)
    st = clear & wood & (sl < 0.5)
    st = R.dil(R.ero(st, 1), 1)                               # a shaft, not a crumb
    near = R.dil(st, 2) & ~st
    vf = uf[..., :3].astype(np.float32).max(2)
    vm = R.unpm(mck)[..., :3].astype(np.float32).max(2)
    rim = near & (vf < np.minimum(vm - 14, 138)) & (sl < 0.5)
    occ = st | rim
    return np.clip(R.gblur(occ.astype(np.float32), 0.6) * 1.4, 0, 1) * R.dil(occ, 1), st, rim


# ------------------------------------------------------------------ round 10f: the waistcoat under the wrist
def master_wrist(mc, md, edge, x0=300, x1=412, height=21, seed=23):
    """Under the cuff and the wrist (3x x 300..412) the master held the sleeve's ghost above the edge and a ragged
    brown sliver below it, so the frames showed round 9's own ragged wedge there. Here, once, in Mc:
    - below the edge (to 12 px under it) any dark sliver becomes the band's yellow, taken 12 px further down;
    - above it, `height` px of waistcoat: a smooth wash from Md's waistcoat behind the sleeve (x 240..300, within 18 px
      above the edge, normalised by that mask) plus that waistcoat's own grain (its high-pass, ping-pong columns,
      aligned on the edge), with the same soft, slightly uneven edge as behind the sleeve; faded in over x 300..312."""
    H, W = mc.shape[:2]
    T = {int(k): float(v) for k, v in edge.items()}
    for x in range(401, x1 + 1):
        T[x] = T[400] + (T[400] - T[399]) * (x - 400)
    rng = np.random.default_rng(seed)
    nz = np.convolve(rng.normal(0, 1, W + 40), np.ones(15) / 15, 'same')[20:20 + W]
    nz *= 1.2 / max(1e-6, nz.std())
    out = mc.copy()
    u = R.unpm(md)
    rgb = u[..., :3].astype(np.float32)
    h_, s_, v_, op_, yel_, vest_ = C.classes(u)
    K = np.zeros((H, W), bool)
    for x in range(240, 301):
        K[int(T[x]) - 18:int(T[x]) - 2, x] = True
    K &= vest_ | ((s_ > 0.35) & (v_ < 0.66))
    wash = np.median(rgb[K], 0)
    base3, _ = normblur(rgb, K, 3.0)
    hp = np.clip((rgb - base3) * R.ero(K, 2)[..., None], -10, 10)
    lo_, hi_ = 244, 298
    span = hi_ - lo_
    uo = R.unpm(out)
    a = np.zeros((H, W), np.float32)
    for x in range(x0, x1 + 1):
        top = T[x]
        fx = float(np.clip((x - x0) / 12.0, 0, 1))
        for y in range(int(top) - 2, int(top) + 11):              # the sliver (and its pale rim) under the edge
            out[y, x] = out[y, x] * (1 - fx) + mc[min(y + 14, H - 1), x] * fx
        q = (x - lo_) % (2 * span)
        xs_ = lo_ + (q if q <= span else 2 * span - q)
        for y in range(int(top) - height, int(top) + 4):
            c = float(np.clip(((top + nz[x]) - y) / 4.5 + 0.5, 0, 1)) * fx
            if c <= 0:
                continue
            ys_ = int(round(T[xs_] - (top - y))) - 4
            g = hp[min(max(ys_, 0), H - 1), xs_]
            col = np.clip(wash + g, 0, 255)
            src = np.array([col[0], col[1], col[2], 255.0], np.float32)
            out[y, x] = out[y, x] * (1 - c) + src * c
            a[y, x] = c
    master_wrist.a = a
    return out.astype(np.float32)
