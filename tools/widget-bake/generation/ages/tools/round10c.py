"""Round 10c (the lead's method, 28 November 2026): the waist fixed once, in the torso's own coordinates, and carried to
every frame. numpy + Pillow only.

    round10c.py --work DIR master      (W = DIR/ages: W/review/old-walk9-Md.png, -Mc.png (3x masters, RGBA), -D.npy)
    round10c.py --work DIR build       (W/loops/old-walk9-3s/: frames + build.json)
    round10c.py --work DIR checks      (W/review/old-walk9-3s-checks.json)
    round10c.py --work DIR sheets      (W/review/old-walk9-master.png, -waist-NN.png, old-walk9-3s-sheet.jpg,
                                        W/preview/old-walk9-vs-round9.webp)

Through round 9's loop (old-walk7-3s) the torso at the waist is one rigid drawing: the lead's torsotrack.py fits, per
frame, a shift and a turn bringing it onto frame 0 (track: a point X of frame 0's crop lies in frame f at
R(turn) (X - C) + C + (dx, dy), C the crop's centre = frame (150, 338)). So:
1. Md, the dirty master: every round 9 frame's waist crop brought onto frame 0, at 3x, and the per-pixel median over the
   frames that agree with a first median (the sleeve, the hand and the stick pass over it and fall out).
2. Mc, the clean master: Md retouched once (the grey strip under the waistcoat becomes the band's own yellow; the
   waistcoat's lower edge a soft, slightly uneven curve where its paint ends; the Y crease out, the hem's outline carried
   through; the band joined to the small front piece). D = Mc - Md is zero elsewhere.
3. Per frame: D (and Md) brought into the frame by that frame's shift and turn, area-averaged down from 3x, and added
   only where the frame shows the torso: out = frame + w D, w a soft matte from the frame's agreement with Md, 0 under the
   sleeve, the hand and the stick (and their outlines). Outside D's support the frame's bytes do not change.
The head and scarf rows come from old-walk8-3s unchanged.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import round9_neck as R  # noqa: E402  (it reads --work)

SRC, HEADS, LOOP = 'old-walk7-3s', 'old-walk8-3s', 'old-walk9-3s'
ORIGIN = (150, 593)
BOX = (-110, 110, -340, -170)          # the waist crop about the origin (x0, x1, y0, y1): frame x 40..260, y 253..423
SC = 3
TRACK = None                           # set in main: the lead's track.json for round 9


def crop_xy():
    x0, x1, y0, y1 = BOX
    return ORIGIN[0] + x0, ORIGIN[1] + y0, x1 - x0, y1 - y0       # frame x, frame y of the crop's corner, w, h


def load_track(path):
    t = json.load(open(path))
    return {q['frame']: (q['dx'], q['dy'], q['turn']) for q in t}


def to_ref_matrix(p, sc_out=1, sc_in=1):
    """Coefficients for PIL AFFINE: output pixel (in reference crop coords x sc_out) -> input pixel (frame crop coords
    x sc_in). input = sc_in * (R (x/sc_out - c) + c + t)."""
    dx, dy, deg = p
    x0, y0, w, h = crop_xy()
    cx, cy = w / 2.0, h / 2.0
    t = np.deg2rad(deg)
    a, b, d, e = np.cos(t), -np.sin(t), np.sin(t), np.cos(t)
    c0 = cx - a * cx - b * cy + dx
    f0 = cy - d * cx - e * cy + dy
    k = sc_in / sc_out
    return (a * k, b * k, c0 * sc_in, d * k, e * k, f0 * sc_in)


def to_frame_matrix(p, sc_in=SC):
    """PIL AFFINE coefficients: output pixel (frame crop coords) -> input pixel (reference coords x sc_in): the inverse
    of the track's mapping: X = R^-1 (x - c - t) + c."""
    dx, dy, deg = p
    x0, y0, w, h = crop_xy()
    cx, cy = w / 2.0, h / 2.0
    t = np.deg2rad(deg)
    a, b, d, e = np.cos(t), np.sin(t), -np.sin(t), np.cos(t)        # R^-1
    # X = R^-1 (x - c - t) + c
    c0 = cx - a * (cx + dx) - b * (cy + dy)
    f0 = cy - d * (cx + dx) - e * (cy + dy)
    return (a * sc_in, b * sc_in, c0 * sc_in, d * sc_in, e * sc_in, f0 * sc_in)


def frame_crop(a):
    x0, y0, w, h = crop_xy()
    return a[y0:y0 + h, x0:x0 + w]


def warp_planes(pm_img, coeffs, size, resample=Image.BICUBIC):
    out = [np.asarray(Image.fromarray(np.ascontiguousarray(pm_img[..., c].astype(np.float32)), 'F').transform(
        size, Image.AFFINE, coeffs, resample=resample)) for c in range(pm_img.shape[2])]
    o = np.stack(out, 2)
    o[..., 3] = np.clip(o[..., 3], 0, 255)
    o[..., :3] = np.clip(o[..., :3], 0, o[..., 3:])
    return o


def registered(k, a):
    """Frame k's waist crop brought onto frame 0, at SC x (premultiplied float RGBA)."""
    x0, y0, w, h = crop_xy()
    c = R.pm(frame_crop(a))
    return warp_planes(c, to_ref_matrix(TRACK[k], SC, 1), (w * SC, h * SC))


def master_dirty(frames):
    stack = np.stack([registered(k, a) for k, a in enumerate(frames)])        # (90, H, W, 4) premultiplied
    med = np.median(stack, axis=0)
    agree = np.abs(stack - med).max(axis=3) < 28
    md = np.zeros_like(med)
    for c in range(4):
        v = np.where(agree, stack[..., c], np.nan)
        md[..., c] = np.nanmedian(v, axis=0)
    md = np.where(np.isnan(md), med, md)
    seen = agree.mean(axis=0)
    return md.astype(np.float32), seen.astype(np.float32)


# the hem's lower edge through the crease and on into the front piece's own outline (3x master px), read off the master
HEM = [(240, 337), (280, 327), (320, 311), (357, 292), (400, 268), (440, 250), (462, 238)]
HEM_FROM, HEM_TO = 284, 446           # where the hem's outline is drawn anew (the rest is the band's and the piece's own)


def spline(pts, n=12):
    p = np.array(pts, float)
    P = np.vstack([p[0], p, p[-1]])
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(P[-2])
    return np.array(out)


def curve_y(pts, xs):
    q = spline(pts)
    return np.interp(xs, q[:, 0], q[:, 1])


def classes(u):
    h, s, v = R.hsv(u)
    op = u[..., 3] > 200
    yel = op & (h >= 33) & (h <= 62) & (s > 0.15) & (v > 0.6)
    vest = op & ~yel & (((s > 0.45) & (v < 0.62)) | (v < 0.36))
    return h, s, v, op, yel, vest


def master_clean(md):
    """Mc from Md (3x, premultiplied): see the module's header. Returns Mc and the parts (for the record).
    Measured on the master (one image, once): per column the band's top and bottom (yellow), the front piece's bottom,
    and the top of the strip and the crease (from 6 px above the band's top, or from the hem, up through their paint to
    two waistcoat pixels, s > 0.42 and v < 0.62, or to the sleeve's yellow)."""
    u = R.unpm(md)
    h, s, v, op, yel, vest = classes(u)
    H, Wd = u.shape[:2]
    yy, xx = np.mgrid[0:H, 0:Wd]
    yb, ybot = {}, {}
    for x in range(88, 380):
        ys_ = np.nonzero(yel[236:300, x])[0]
        if len(ys_) and x < 352:
            yb[x] = 236 + int(ys_.min())
        ysb = np.nonzero(yel[250:365, x])[0]
        if len(ysb):
            ybot[x] = 250 + int(ysb.max())
    # the hem: the band's bottom (x 240-350) and the front piece's bottom (x 396-462), one smooth fit across the crease
    fb = {}
    for x in range(390, 466):
        ys_ = np.nonzero(yel[222:300, x])[0]
        if len(ys_):
            fb[x] = 222 + int(ys_.max())
    hx = [x for x in range(240, 351) if x in ybot] + [x for x in range(396, 463) if x in fb]
    hy = [ybot[x] if x < 380 else fb[x] for x in hx]
    cq = np.polyfit(hx, hy, 3)
    hemc = np.polyval(cq, np.arange(Wd))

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
    for x in range(88, 376):
        t = top_at(x)
        if t is not None:
            tops[x] = t
    for x in range(350, 376):                                # the crease's own columns: carried across
        if tops.get(x, 999) > 270:
            tops.pop(x, None)
    xs_t = np.array(sorted(tops))
    ys_t = np.array([tops[x] for x in xs_t], float)
    wv = (xs_t <= 300) & (xs_t >= 128)
    xw, yw = xs_t[wv], ys_t[wv]
    med = np.array([np.median(yw[max(0, i - 7):i + 8]) for i in range(len(yw))])
    sm = np.array([med[max(0, i - 10):i + 11].mean() for i in range(len(med))])
    kb, bb = np.polyfit(xw[:20], sm[:20], 1)
    T = {}
    for x in range(88, 128):                                 # (held level at the back: no climb over its corner)
        T[x] = float(sm[0])
    for x, y in zip(xw, sm):
        T[int(x)] = float(y)
    for x in range(128, 301):                                # (any column the scan missed)
        if x not in T:
            T[x] = float(np.interp(x, xw, sm))
    xr = np.concatenate([[300], xs_t[xs_t > 300]])
    yr = np.concatenate([[T[300]], ys_t[xs_t > 300]])
    for x in range(301, 396):                                # (the highest top measured within 15 columns: under the
        T[x] = float(np.interp(x, xr, yr))                   # sleeve, never stopped short by the crease's own dark)
    lowT = {x: min(T[q] for q in range(max(301, x - 15), min(395, x + 15) + 1)) for x in range(301, 396)}
    for x in range(301, 396):
        T[x] = float(np.mean([lowT[q] for q in range(max(301, x - 4), min(395, x + 4) + 1)]))
    for x in range(296, 306):                                # (joined smoothly to the waistcoat's edge)
        w_ = (x - 296) / 10.0
        T[x] = float((1 - w_) * T[296] + w_ * T[306]) if 306 in T else T[x]
    soft_to = 300
    rng = np.random.default_rng(21)
    nz = np.convolve(rng.normal(0, 1, Wd + 40), np.ones(15) / 15, 'same')[20:20 + Wd]
    nz *= 1.2 / max(1e-6, nz.std())
    front_piece = R.ero(yel & (xx >= 372) & (yy >= 222), 1)
    band_inside = R.ero(yel, 3)
    yel_in1 = R.ero(yel, 1)
    paint = np.zeros((H, Wd), np.float32)
    for x in range(88, 396):
        top = T[x]
        soft = x <= soft_to
        bottom = (yb[x] + 6) if (x in yb and x < 280) else hemc[x] - 2
        for y in range(int(np.floor(top)) - 3, int(np.ceil(bottom)) + 1):
            if u[y, x, 3] < 120 or front_piece[y, x]:
                continue
            if soft:
                c = float(np.clip((y - (top + nz[x])) / 4.5 + 0.5, 0, 1))
            else:
                c = float(np.clip(y - top + 1, 0, 1))
            if yel[y, x] and x in yb and x < 280 and y > yb[x] + 6:
                c = 0.0
            if x >= 280 and band_inside[y, x] and y < hemc[x] - 6:
                c = 0.0                                      # the band's own inside
            elif x >= 280 and y < hemc[x] - 6 and yel_in1[y, x]:
                c = min(c, 0.5)                              # (a ramp at its edge, not a seam)
            paint[y, x] = max(paint[y, x], c)
    src = np.zeros((H, Wd, 4), np.float32)
    band_cols = sorted(x for x in yb if 130 <= x < 280 and x in ybot and not (212 <= x <= 248))   # (not the step)
    for y, x in zip(*np.nonzero(paint > 0)):
        # (the band's own columns, mirrored back and forth past its ends: continuous, no seam)
        lo_, hi_ = band_cols[0], band_cols[-1]
        span = hi_ - lo_
        q = (x - lo_) % (2 * span)
        xs_ = lo_ + (q if q <= span else 2 * span - q)
        xs_ = int(np.clip(xs_, lo_, hi_))
        while xs_ not in yb or xs_ not in ybot or 212 <= xs_ <= 248:
            xs_ += 1
        t0 = yb[xs_]
        ys_ = int(np.clip(t0 + (t0 - y) + 12, t0 + 9, ybot[xs_] - 9))
        src[y, x] = md[ys_, xs_]
    mc = md * (1 - paint[..., None]) + src * paint[..., None]
    dark = op & (v < 0.5)
    samp = np.zeros_like(dark)
    for x, yb_ in ybot.items():
        if 170 <= x <= 270:
            samp[yb_ + 1:yb_ + 6, x] = True
    line_rgb = np.median(u[dark & samp][:, :3].astype(np.float32), 0)
    lm = R.line_mask((H, Wd), [(x, float(hemc[x]) + 1.5) for x in range(HEM_FROM, HEM_TO + 1)], 4.0)
    ln = np.zeros_like(mc)
    ln[..., :3] = line_rgb
    ln[..., 3] = 255
    mc = ln * lm[..., None] + mc * (1 - lm[..., None])
    # below the hem in the crease's columns: the trousers from 70 px behind where that lies below the band's bottom,
    # else from 50 px in front
    trous = np.zeros((H, Wd), np.float32)
    for x in range(330, 404):
        trous[int(hemc[x]) + 4:345, x] = 1.0
    trous = np.clip(R.gblur(trous, 1.5) * 1.2, 0, 1) * (yy > hemc[None, :] + 3)
    # (the trousers' own tone carried in from round the area, then their grain at its own strength)
    region = trous > 0.02
    ys_r, xs_r = np.nonzero(region)
    y0r, y1r, x0r, x1r = ys_r.min() - 6, ys_r.max() + 7, xs_r.min() - 6, xs_r.max() + 7
    V = R.unpm(md)[y0r:y1r, x0r:x1r, :3].astype(np.float32)
    Tm = region[y0r:y1r, x0r:x1r]
    sub_y = np.arange(y0r, y1r)[:, None]
    known = (~Tm) & op[y0r:y1r, x0r:x1r] & ~R.dil(yel, 3)[y0r:y1r, x0r:x1r] & (sub_y > hemc[None, x0r:x1r] + 4)
    V[Tm] = np.median(V[known], 0)
    kk_ = known | Tm
    for _ in range(500):
        acc = np.zeros_like(V)
        cnt = np.zeros(V.shape[:2], np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            acc += np.roll(np.roll(V * kk_[..., None], dy, 0), dx, 1)
            cnt += np.roll(np.roll(kk_, dy, 0), dx, 1)
        V[Tm] = (acc / np.maximum(cnt, 1)[..., None])[Tm]
    lum = R.unpm(md)[y0r:y1r, x0r:x1r, :3].astype(np.float32).mean(2)
    hp = lum - R.gblur(lum, 2.0 * SC / 3)
    gs = float(1.4826 * np.median(np.abs(hp[known] - np.median(hp[known]))))
    nzz = R.gblur(np.random.default_rng(13).normal(0, 1, V.shape[:2]), 1.2)
    nzz *= gs / max(1e-6, float(nzz.std()))
    V += (nzz * Tm)[..., None]
    tsrc = np.zeros_like(md)
    tsrc[y0r:y1r, x0r:x1r, :3] = np.clip(V, 0, 255) * 1.0
    tsrc[y0r:y1r, x0r:x1r, 3] = 255
    mc = tsrc * trous[..., None] + mc * (1 - trous[..., None])
    master_clean.paint = paint
    # the joined yellow, x 150-400 from the new top to 4 px above the hem: the band's old pale rim lines and the patch
    # seams go. Each pixel is held to its 13 px separable median -10..+4 levels (grain stays, thin pale lines do not), then the
    # tone at 6 px is evened toward the tone at 18 px (no blocks), all masked to the yellow.
    u2 = R.unpm(mc)
    h2, s2, v2, op2, yel2, _ = classes(u2)
    zone = np.zeros((H, Wd), bool)
    for x in range(150, 401):
        top = T.get(x, T[375] if x > 375 else None)
        if top is None:
            continue
        zone[int(top) + 2:int(hemc[x]) - 3, x] = True
    zone &= (u2[..., 3] > 250) & (h2 > 28) & (h2 < 66) & (v2 > 0.55)
    zone = R.ero(zone, 1)
    rgb = mc[..., :3].copy()
    r_ = 6
    ph = np.pad(rgb, ((0, 0), (r_, r_), (0, 0)), mode='edge')
    mh = np.median(np.stack([ph[:, d:d + Wd] for d in range(2 * r_ + 1)], 0), 0)
    pv = np.pad(mh, ((r_, r_), (0, 0), (0, 0)), mode='edge')
    med7 = np.median(np.stack([pv[d:d + H] for d in range(2 * r_ + 1)], 0), 0)
    clamp = np.clip(rgb, med7 - 10, med7 + 4)               # pale lines are pulled down hardest
    zf = zone.astype(np.float32)
    def mblur(a, sg):
        num = np.stack([R.gblur(a[..., c] * zf, sg) for c in range(3)], -1)
        den = R.gblur(zf, sg)[..., None]
        return num / np.maximum(den, 1e-3)
    even = clamp + (mblur(clamp, 18) - mblur(clamp, 6))
    zs = np.clip(R.gblur(zf, 1.0) * 1.5, 0, 1) * zf
    mc[..., :3] = mc[..., :3] * (1 - zs[..., None]) + even * zs[..., None]
    mc[..., :3] = np.clip(mc[..., :3], 0, mc[..., 3:])
    parts = {'edge': {int(x): round(float(y), 2) for x, y in T.items()}, 'hemFit': [float(q) for q in cq],
             'lineRGB': line_rgb.round(1).tolist(), 'paintPx': int((paint > 0.02).sum()), 'trousersPx': int((trous > 0.02).sum()), 'evenedPx': int(zone.sum())}
    return mc.astype(np.float32), parts


def to_frame3(p):
    """PIL AFFINE coefficients: output pixel of the frame's crop at SC x -> input pixel of the master (SC x)."""
    dx, dy, deg = p
    x0, y0, w, h = crop_xy()
    cx, cy = w / 2.0, h / 2.0
    t = np.deg2rad(deg)
    a, b, d, e = np.cos(t), np.sin(t), -np.sin(t), np.cos(t)        # R^-1
    c0 = cx - a * (cx + dx) - b * (cy + dy)
    f0 = cy - d * (cx + dx) - e * (cy + dy)
    return (a, b, c0 * SC, d, e, f0 * SC)


def down3(img):
    H3, W3 = img.shape[:2]
    return img.reshape(H3 // SC, SC, W3 // SC, SC, -1).mean((1, 3))


def into_frame(master3, p):
    x0, y0, w, h = crop_xy()
    big = warp_planes(master3, to_frame3(p), (w * SC, h * SC)) if master3.shape[2] == 4 else None
    return down3(big)


def head_rows(a8, a7):
    """The rows the head and the scarf took in old-walk8-3s (where it differs from round 9 above row 200), +1."""
    d = (np.abs(a8.astype(int) - a7.astype(int)).max(2) > 0)[:200]
    rows = np.nonzero(d.any(1))[0]
    return int(rows.max()) + 1 if len(rows) else 0


def shift_min_diff(fc, ref, r=1):
    """Per pixel, the smallest colour distance from the frame to the reference moved by up to r px: a 1 px slip of an
    outline is agreement, not an occluder."""
    best = None
    H, W = fc.shape[:2]
    pad = np.pad(ref, ((r, r), (r, r), (0, 0)), mode='edge')
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            d = np.abs(fc - pad[r + dy:r + dy + H, r + dx:r + dx + W]).max(2)
            best = d if best is None else np.minimum(best, d)
    return best


def occluder_matte(fc, mdk, mck):
    """1 on the sleeve, the hand and the stick (what the frame has and the master has not), 0 on the waist.
    Clear occluders: blurred disagreement over 34 levels, opened so thin slips drop out. Their dark outlines: within
    2 px of a clear occluder, any pixel darker than the master's own fill and darker than v 138 counts too. Softened over 1 px."""
    d = shift_min_diff(fc, mdk, 1)
    db = R.gblur(d.astype(np.float32), 0.8)
    clear = R.dil(R.ero(db > 34, 1), 1)
    near = R.dil(clear, 2) & ~clear
    vf = R.unpm(fc)[..., :3].astype(np.float32).max(2)
    vm = R.unpm(mck)[..., :3].astype(np.float32).max(2)
    rim = near & (vf < np.minimum(vm - 14, 138))           # an outline (v < 138), not the old grey strip (v 145-160)
    occ = clear | rim
    return np.clip(R.gblur(occ.astype(np.float32), 0.6) * 1.4, 0, 1) * (R.dil(occ, 1)), clear, rim


def hsv3(rgba):
    a = rgba[..., :3].astype(np.float32) / 255.0
    mx, mn = a.max(2), a.min(2)
    return None, (mx - mn) / np.maximum(mx, 1e-6), mx


def build_frames(md, mc, track, frames7, frames8):
    """Each frame: round 9's pixels; the head and scarf rows of old-walk8-3s; inside D's support, where the frame shows
    the waist, the clean master brought into the frame (out = frame + w*(Mc_k - frame), which is frame + w*D where the
    frame agrees with Md_k and also drops the frame's own 1 px slips of the old outlines)."""
    x0, y0, w, h = crop_xy()
    D = mc - md
    sup3 = (np.abs(D).max(2) > 0.75).astype(np.float32)
    outs, log = [], []
    for k in range(len(frames7)):
        a7, a8 = frames7[k], frames8[k]
        out = a7.copy()
        hr = head_rows(a8, a7)
        out[:hr] = a8[:hr]
        p = track[k]
        M = to_frame3(p)
        mdk = down3(warp_planes(md, M, (w * SC, h * SC)))
        mck = down3(warp_planes(mc, M, (w * SC, h * SC)))
        supk = down3(warp_planes(sup3[..., None].repeat(4, 2) * 255, M, (w * SC, h * SC)))[..., 0] / 255.0
        supm = np.clip(supk * 1.5, 0, 1)
        fc = R.pm(a7[y0:y0 + h, x0:x0 + w])
        occ, clear, rim = occluder_matte(fc, mdk, mck)
        wgt = supm * (1 - occ)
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
        hh, ss, vv = hsv3(uo)
        grey = uncov & (ss < 0.22) & (vv < 0.7) & (uo[..., 3] > 200)
        crease = uncov & (vv < 0.42) & (uo[..., 3] > 200)
        stats = {'over28': int((uncov & (dm > 28)).sum()), 'maxDiffUncovered': round(float(dm[uncov].max()) if uncov.any() else 0.0, 1),
                 'greyLeft': int(grey.sum()), 'creaseDarkLeft': int(crease.sum())}
        outs.append(out)
        log.append({**stats, 'frame': k, 'track': [float(q) for q in p], 'headRows': hr, 'supportPx': int((supk > 0.004).sum()),
                    'writtenPx': int(sel.sum()), 'coveredPx': int(((supk > 0.5) & (occ > 0.5)).sum()),
                    'rimPx': int((rim & (supk > 0.004)).sum())})
    return outs, log
