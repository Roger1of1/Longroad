"""Round 10, the loop old-walk8-3s (the lead's go after the 10b stills, 28 November 2026): free composition from round
7's loop old-walk5-3s (clip old-walk-v7), numpy + Pillow only.

    round10_loop.py --work DIR build MATTE     (W = DIR/ages; MATTE is W/prep/old-walk3-matte.png: writes
                                               W/loops/old-walk8-3s/frame-NN.png + build.json and
                                               W/review/old-walk8-3s-smoothing.json)
    round10_loop.py --work DIR checks MATTE    (W/review/old-walk8-3s-checks.json; runs ages/review/headmatch.py per frame)
    round10_loop.py --work DIR sheets MATTE    (W/review/old-walk8-3s-{sheet,head,waist}.jpg, W/preview/old-walk8-vs-round9.webp)

Every frame:
- The waist (round10.waist_fix), with its geometry smoothed along the loop: pass 1 measures, per frame, the waistcoat's
  bottom edge (per column), where it runs in under the sleeve, and the hem's lower curve (per column); each is smoothed
  with a Gaussian of 1.5 frames wrapped round the seam (89 to 0); the hem curve is refitted per frame from the smoothed
  columns; pass 2 fixes the frame with the smoothed geometry. The front (where the hem meets the front piece or the
  sleeve) stays as measured: it changes when the forearm hides the front piece.
- The head (round10.head_key4: her painting plus her own face part's jaw), at round 9's place on round 7's track plus
  P2's 0.75 px; the scarf's top moved to lie 3 px under the jaw, pressed down by at most 3 px, computed per frame and per
  column (in columns that move with the head), smoothed along the loop (1.5 frames, wrapped) and over 5 columns, as round
  9 did; the neck (round 9's shadow ratio) in the gap from the hair's lowest point forward; specks dropped.
- Everything else is round 7's frame.
"""
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import round9_neck as R  # noqa: E402  (it reads --work)
import round9_loop as L  # noqa: E402
import round10 as T  # noqa: E402

SRC, LOOP, R9 = 'old-walk5-3s', 'old-walk8-3s', 'old-walk7-3s'
RAISE, PRESS_MAX, SIGMA_T = 0.75, 3.0, 1.5
REVIEW = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'review')


def wrap_smooth(vals, fill=False):
    """Gaussian along the loop (wrapped), weighting only frames that have a value (NaN elsewhere)."""
    v = np.asarray(vals, float)
    r = int(3 * SIGMA_T + 0.5)
    w = np.exp(-0.5 * (np.arange(-r, r + 1) / SIGMA_T) ** 2)
    ok = ~np.isnan(v)
    vv = np.nan_to_num(v)
    num = sum(w[i] * np.roll(vv, sh, 0) for i, sh in enumerate(range(-r, r + 1)))
    den = sum(w[i] * np.roll(ok.astype(float), sh, 0) for i, sh in enumerate(range(-r, r + 1)))
    out = np.where(den > 0.3, num / np.maximum(den, 1e-6), np.nan)
    return out if fill else np.where(ok, out, np.nan)


def frames_src():
    return [R.load(R.P('loops', SRC, f'frame-{k:02d}.png')) for k in range(90)]


def waist_plan(src):
    """Pass 1 and the smoothing: per frame the override for waist_fix, and the numbers before and after."""
    gs = [T.waist_fix(a)[3] for a in src]
    n = len(gs)
    # the measured edge only (where the back piece runs into the sleeve a frame has no measure: its neighbours' fill in)
    xs = sorted(set().union(*[set(g['E_measured']) for g in gs]))
    E = np.full((n, len(xs)), np.nan)
    for k, g in enumerate(gs):
        for j, x in enumerate(xs):
            if x in g['E_measured']:
                E[k, j] = g['E_measured'][x]
    Es = np.stack([wrap_smooth(E[:, j], fill=True) for j in range(len(xs))], 1)
    for k in range(n):                                    # and along the edge (9 columns), so no column steps alone
        row_ = Es[k].copy()
        ok_ = ~np.isnan(row_)
        for j in np.nonzero(ok_)[0]:
            seg = row_[max(0, j - 4):j + 5]
            Es[k, j] = np.nanmean(seg)
    xe = wrap_smooth([g['vestEdgeEnd'] for g in gs])
    hx = np.arange(120, 215)
    Hc = np.array([[np.polyval(g['hemCurve'], x) if x <= g['front'] else np.nan for x in hx] for g in gs])
    Hs = np.stack([wrap_smooth(Hc[:, j]) for j in range(len(hx))], 1)
    # the front: a median over 5 frames (wrapped), so one frame's early stop does not pop
    fr_ = np.array([g['front'] for g in gs])
    fr_med = np.array([int(np.median(np.take(fr_, range(k - 2, k + 3), mode='wrap'))) for k in range(n)])
    ovs, log = [], []
    for k, g in enumerate(gs):
        Ek = {x: float(Es[k, j]) for j, x in enumerate(xs) if not np.isnan(Es[k, j])}
        okh = ~np.isnan(Hs[k])
        cq = np.polyfit(hx[okh], Hs[k][okh], 2) if g['H2'] is not None else np.array([0.0] + list(np.polyfit(hx[okh], Hs[k][okh], 1)))
        ovs.append({'E': Ek, 'x_end': int(round(xe[k])), 'front': int(fr_med[k]), 'hem': cq.tolist()})
        dE = [abs(Ek[x] - g['E_measured'][x]) for x in g['E_measured'] if x in Ek]
        log.append({'frame': k, 'edgeShiftMaxPx': round(float(max(dE)), 2) if dE else 0.0, 'xEnd': [g['vestEdgeEnd'], int(round(xe[k]))],
                    'front': g['front'], 'frontPieceShows': g['H2'] is not None})
    return ovs, log


def lift_field(per, shape):
    """Raw and smoothed scarf moves per frame and head-relative column (as round9_loop.lifts, pressed at most 3 px)."""
    n, Wd = len(per), shape[1]
    raw = np.full((n, Wd), np.nan)
    for k, p in enumerate(per):
        st = R.columns_top(p['col'])
        for x in range(p['jx0'], p['front'] + 1):
            if st[x] >= 0 and p['jb'][x] >= 0:
                u = x - p['off'][0]
                if 0 <= u < Wd:
                    raw[k, u] = np.clip(st[x] - (p['jb'][x] + 1 + L.UP), -PRESS_MAX, 12)
    sm = np.stack([wrap_smooth(raw[:, u]) for u in range(Wd)], 1)
    out = np.full_like(sm, np.nan)
    for k in range(n):
        d = np.nonzero(~np.isnan(sm[k]))[0]
        for u in d:
            seg = sm[k, max(d[0], u - 2):min(d[-1], u + 2) + 1]
            out[k, u] = np.nanmean(seg)
    return raw, out


def build():
    hk, hinfo, Ds, pc, F = T.head_key4(T.MATTE)
    src = frames_src()
    ovs, wlog = waist_plan(src)
    tr = L.track()
    shape = src[0].shape
    per = []
    for k, a in enumerate(src):
        fixed, sw, trm, g = T.waist_fix(a, ov=ovs[k])
        col = R.scarf(fixed)
        body, gone = R.strip_head(fixed, col)
        ox, oy = tr[k]
        head = R.head_loop(hk, R.DX + ox, T.R9_TOUCH + L.UP + RAISE - oy, shape)
        jb = R.columns_bottom(head[..., 3] > 128)
        jx0 = int(np.ceil(R.K * R.JAW[0][0] + R.T7[0] + R.DX + ox))
        per.append(dict(fixed=fixed, sw=sw, trm=trm, g=g, col=col, body=body, gone=gone, head=head, jb=jb, jx0=jx0,
                        front=int(np.nonzero(col)[1].max()), off=(ox, oy)))
    raw, sm = lift_field(per, shape)
    d = R.P('loops', LOOP)
    os.makedirs(d, exist_ok=True)
    log = []
    for k, p in enumerate(per):
        ox = p['off'][0]
        lift = np.zeros(shape[1])
        for u in np.nonzero(~np.isnan(sm[k]))[0]:
            if 0 <= u + ox < shape[1]:
                lift[u + ox] = sm[k, u]
        body = L.apply_lift(p['body'], p['col'], lift)
        col2 = R.scarf(R.unpm(body))
        st2 = R.columns_top(col2)
        jb = p['jb']
        neck = np.zeros(shape[:2], bool)
        for x in range(int(np.ceil(R.K * 390 + R.T7[0] + R.DX + ox)), p['front']):
            if jb[x] >= 0 and st2[x] >= 0 and st2[x] >= jb[x] - 3:
                neck[min(jb[x], st2[x]) - 2:max(jb[x], st2[x]) + 3, x] = True
        nk = np.zeros_like(body)
        tex = 1 + R.gblur(np.random.default_rng(11).normal(0, 1, shape[:2]), 1.5) * 0.04 / 0.19
        nk[..., :3] = np.array([248, 233, 211], np.float32) * np.array(R.NECK_RATIO, np.float32) * tex[..., None]
        nk[..., 3] = 255
        nk *= neck[..., None]
        pic = R.over(p['head'], R.over(body, nk))
        n_, lab = R.label(pic[..., 3] > 0)
        cnt = np.bincount(lab.ravel())
        cnt[0] = 0
        big = cnt.argmax()
        specks = 0
        for c in range(1, n_ + 1):
            if c != big and cnt[c] < 30:
                pic[lab == c] = 0
                specks += 1
        out = R.unpm(pic)
        n2, lab2 = R.label(out[..., 3] > 40)                # and pieces over alpha 40 not joined to the figure
        cnt2 = np.bincount(lab2.ravel())
        cnt2[0] = 0
        big2 = cnt2.argmax()
        for c in range(1, n2 + 1):
            if c != big2 and cnt2[c] < 30:
                out[lab2 == c] = 0
                specks += 1
        Image.fromarray(out, 'RGBA').save(os.path.join(d, f'frame-{k:02d}.png'))
        rr, ss = raw[k][~np.isnan(raw[k])], sm[k][~np.isnan(sm[k])]
        log.append({'frame': k, 'headOffset': list(p['off']), 'liftRaw': [round(float(rr.min()), 2), round(float(np.median(rr)), 2), round(float(rr.max()), 2)],
                    'liftSmoothed': [round(float(ss.min()), 2), round(float(np.median(ss)), 2), round(float(ss.max()), 2)],
                    'neckPx': int(neck.sum()), 'specksDropped': specks, 'waistSweaterPx': int(p['sw'].sum()), 'waistTrousersPx': int(p['trm'].sum()),
                    'waist': wlog[k]})
        print(k, log[-1]['liftSmoothed'], log[-1]['waistSweaterPx'], log[-1]['waistTrousersPx'], flush=True)
    info = json.load(open(R.P('loops', SRC, 'build.json')))
    info['loop'] = LOOP
    info['source'] = {'loop': SRC, 'what': 'round 7 frames; the head, the scarf top and the waist composed (round10_loop.py)'}
    info.pop('headPlace8', None)
    info['round10'] = {'roger': '28 November 2026, 12:50 Seattle: the chin flattened; a strip under the waistcoat on the sweater',
                       'head': {'what': 'her painting (prep/old-walk3-matte.png, turned 36 deg) plus her own face part (old/face.png) for the jaw the collar hid', **hinfo},
                       'placement': {'name': 'P2', 'raiseOverRound9Px': RAISE, 'pressMaxPx': PRESS_MAX, 'gapUnderJawPx': L.UP,
                                     'track': 'old-walk5-3s headPlace offsets against frame 0'},
                       'smoothing': {'sigmaFrames': SIGMA_T, 'wrap': True},
                       'waist': 'round10.waist_fix: the grey band and the Y wedge become sweater; the waistcoat edge and the hem line smoothed along the loop',
                       'frames': [{'frame': q['frame'], 'headOffset': q['headOffset']} for q in log]}
    json.dump(info, open(os.path.join(d, 'build.json'), 'w'), indent=1, default=float)
    json.dump({'note': 'lift: how far the scarf top moves up (negative: pressed down), [min, median, max] over the jaw columns, loop px; '
                       'waist.edgeShiftMaxPx: how far the smoothing moved the waistcoat edge', 'frames': log},
              open(R.P('review', f'{LOOP}-smoothing.json'), 'w'), indent=1, default=float)


def checks():
    hk, hinfo, Ds, pc, F = T.head_key4(T.MATTE)
    src = frames_src()
    tr = L.track()
    d = R.P('loops', LOOP)
    fr = [R.load(os.path.join(d, f'frame-{k:02d}.png')) for k in range(90)]
    r9 = [R.load(R.P('loops', R9, f'frame-{k:02d}.png')) for k in range(90)]
    rows = []
    tmp = os.path.join(os.path.dirname(R.W.rstrip('/')), 'headmatch-tmp')
    os.makedirs(tmp, exist_ok=True)
    for k in range(90):
        a = fr[k]
        ox, oy = tr[k]
        head = R.head_loop(hk, R.DX + ox, T.R9_TOUCH + L.UP + RAISE - oy, a.shape)
        hm, ha = head[..., 3] > 128, head[..., 3] > 20
        h, s, v = R.hsv(a)
        op = a[..., 3] > 40
        col = R.scarf(a)
        st = R.columns_top(col)
        jb = R.columns_bottom(hm)
        front = int(np.nonzero(col)[1].max())
        jx0 = int(np.ceil(R.K * R.JAW[0][0] + R.T7[0] + R.DX + ox))
        # the video's own head outside hers (skin or grey hair in a 4 px ring and in the jaw-to-scarf band)
        skin = (h > 5) & (h < 40) & (s > 0.06) & (s < 0.35) & (v > 0.85)
        grey = (s < 0.12) & (v > 0.5)
        ring = R.dil(ha, 4) & ~ha
        band = np.zeros_like(ring)
        for x in range(jx0, front + 1):
            if jb[x] >= 0 and st[x] > jb[x]:
                band[jb[x] + 1:st[x], x] = True
        old = int((op & (skin | grey) & (ring | band) & ~ha).sum())
        gaps = [int(st[x] - jb[x] - 1) for x in range(jx0, front - 1) if st[x] >= 0 and jb[x] >= 0]
        hu = R.unpm(head)
        solid = head[..., 3] > 250
        over_hair = int((solid & (np.abs(a[..., :3].astype(int) - hu[..., :3].astype(int)).max(2) > 12)).sum())
        n_, lab = R.label(op)
        cnt = np.bincount(lab.ravel())
        cnt[0] = 0
        specks = int((cnt[1:] > 0).sum() - 1)
        # paper-bright pixels inside the head's silhouette (below the eye: the eye's white is hers)
        # paper-bright: near-white and unsaturated (not her pale skin), away from the eye (its white is hers)
        eye = R.dil(hm & (v < 0.3), 4)
        paper = int((hm & (s < 0.06) & (v > 0.95) & ~eye).sum())
        # the waist
        fixed, sw, trm, g = T.waist_fix(src[k])           # (the masks and the geometry of this frame, unsmoothed)
        yel, stop, trc, greyc = T.waist_classes(a)
        hem = g['hem']
        wband = np.zeros(a.shape[:2], bool)
        cq = g['hemCurve']
        for x in range(g['H1']['x0'], g['front'] + 1):
            yh = int(round(np.polyval(cq, x))) if x > g['H1']['x1'] - 25 else hem.get(x)
            if yh is not None:
                wband[yh - 16:yh, x] = True
        grey_left = int((wband & greyc & (s < 0.3) & ~yel).sum())
        # the hem's lower edge: in each column from the back piece to the front, the lowest yellow pixel above the
        # trousers; connected when neighbouring columns differ by 2 px or less
        # (the hem's lower edge: in each column the lowest yellow within 6 px of the hem curve)
        lows = []
        for x in range(g['H1']['x0'] + 4, g['front'] + 1):
            yc = int(round(np.polyval(cq, x))) if x > g['H1']['x1'] - 25 else hem.get(x)
            if yc is None:
                lows.append(None)
                continue
            ys_ = np.nonzero(yel[yc - 6:yc + 4, x])[0]
            lows.append(yc - 6 + int(ys_.max()) if len(ys_) else None)
        jumps = [abs(lows[i] - lows[i - 1]) for i in range(1, len(lows)) if lows[i] is not None and lows[i - 1] is not None]
        connected = bool(jumps) and max(jumps) <= 2 and all(q is not None for q in lows)
        near_white_fill = int((sw & (a[..., :3].min(2) >= 232)).sum())
        # pixels changed against round 9's frame outside the head-and-scarf rows and the waist band
        ch = np.abs(R.pm(a) - R.pm(r9[k])).max(2) > 2
        allowed = np.zeros_like(ch)
        cys = np.nonzero(col)[0]
        allowed[:int(cys.max()) + 3] = True
        allowed[290:400, 40:240] = True
        outside = int((ch & ~allowed).sum())
        # headmatch against his stand
        out_prefix = os.path.join(tmp, f'f{k:02d}')
        res = subprocess.run([sys.executable, '-I', os.path.join(REVIEW, 'headmatch.py'), R.P('loops', 'old-stand3', 'frame-00.png'),
                              os.path.join(d, f'frame-{k:02d}.png'), out_prefix], capture_output=True, text=True)
        txt = res.stdout
        cut = int(txt.split('cut from her head:')[1].split('px')[0]) if 'cut from her head:' in txt else None
        added = int(txt.split('added beyond her head:')[1].split('px')[0]) if 'added beyond her head:' in txt else None
        ang = float(txt.split('angle')[1].split('deg')[0]) if 'angle' in txt else None
        shift_ = [int(q) for q in txt.split('shift (')[1].split(')')[0].split(',')] if 'shift (' in txt else None
        ys_, xs_ = np.nonzero(hm)
        e_ = g['E_curve']
        rows.append({'frame': k, 'headmatchCut': cut, 'headmatchAdded': added, 'turnDeg': ang, 'headmatchShift': shift_,
                     'headCentre': [round(float(xs_.mean()), 2), round(float(ys_.mean()), 2)],
                     'gap': [min(gaps), int(np.median(gaps)), max(gaps)], 'scarfTopUnderJaw': int(st[205 + ox]),
                     'oldHeadPx': old, 'overHairPx': over_hair, 'specks': specks, 'paperBrightInHeadPx': paper,
                     'waistGreyLeftPx': grey_left, 'hemLineConnected': connected, 'hemLineMaxJumpPx': max(jumps) if jumps else None,
                     'waistSweaterPx': int(sw.sum()), 'waistTrousersPx': int(trm.sum()), 'nearWhiteInFillPx': near_white_fill,
                     'waistEdgeAt120': round(float(e_.get(120, np.nan)), 2), 'changedOutsidePx': outside})
        print(k, cut, ang, rows[-1]['gap'], grey_left, connected, outside, flush=True)
    n = len(rows)
    for k in range(n):
        q, p_ = rows[k], rows[k - 1]
        q['turnStep'] = round(q['turnDeg'] - p_['turnDeg'], 2) if q['turnDeg'] is not None and p_['turnDeg'] is not None else None
        q['headStep'] = [round(q['headCentre'][0] - p_['headCentre'][0], 2), round(q['headCentre'][1] - p_['headCentre'][1], 2)]
        q['gapMedianStep'] = q['gap'][1] - p_['gap'][1]
        q['scarfTopStep'] = q['scarfTopUnderJaw'] - p_['scarfTopUnderJaw']
        q['waistEdgeStep'] = round(q['waistEdgeAt120'] - p_['waistEdgeAt120'], 2)
        q['sweaterStep'] = q['waistSweaterPx'] - p_['waistSweaterPx']
        q['trousersStep'] = q['waistTrousersPx'] - p_['waistTrousersPx']

    def worst(key, f=lambda z: z):
        vals = [(f(r[key]), r['frame']) for r in rows if r[key] is not None]
        return max(vals) if vals else None
    seam = rows[0]
    others = rows[1:]
    summary = {
        'headmatchCutMax': worst('headmatchCut'), 'turnRange': [min(r['turnDeg'] for r in rows), max(r['turnDeg'] for r in rows)],
        'turnStepMax': worst('turnStep', abs), 'headStepMax': [worst('headStep', lambda z: abs(z[0])), worst('headStep', lambda z: abs(z[1]))],
        'paperBrightMax': worst('paperBrightInHeadPx'), 'gapMin': min(r['gap'][0] for r in rows),
        'gapMedianRange': [min(r['gap'][1] for r in rows), max(r['gap'][1] for r in rows)], 'gapMax': worst('gap', lambda z: z[2]),
        'gapMedianStepMax': worst('gapMedianStep', abs), 'oldHeadPxMax': worst('oldHeadPx'), 'overHairPxMax': worst('overHairPx'),
        'specksMax': worst('specks'), 'waistGreyLeftMax': worst('waistGreyLeftPx'),
        'hemLineConnected': [r['frame'] for r in rows if not r['hemLineConnected']] or 'all 90',
        'waistSweaterPx': [min(r['waistSweaterPx'] for r in rows), max(r['waistSweaterPx'] for r in rows)],
        'waistTrousersPx': [min(r['waistTrousersPx'] for r in rows), max(r['waistTrousersPx'] for r in rows)],
        'sweaterStepMax': worst('sweaterStep', abs), 'trousersStepMax': worst('trousersStep', abs),
        'nearWhiteInFillMax': worst('nearWhiteInFillPx'), 'changedOutsideMax': worst('changedOutsidePx'),
        'seam89to0': {'headStep': seam['headStep'], 'turnStep': seam['turnStep'], 'scarfTopStep': seam['scarfTopStep'], 'waistEdgeStep': seam['waistEdgeStep']},
        'otherStepsMax': {'headStep': [max(abs(r['headStep'][0]) for r in others), max(abs(r['headStep'][1]) for r in others)],
                          'scarfTopStep': max(abs(r['scarfTopStep']) for r in others), 'waistEdgeStep': max(abs(r['waistEdgeStep']) for r in others)},
    }
    json.dump({'note': 'worst values are [value, frame]', 'summary': summary, 'frames': rows},
              open(R.P('review', f'{LOOP}-checks.json'), 'w'), indent=1, default=float)
    print(json.dumps(summary, indent=1, default=float))


def sheets():
    d = R.P('loops', LOOP)
    fr = [R.load(os.path.join(d, f'frame-{k:02d}.png')) for k in range(90)]
    r9 = [R.load(R.P('loops', R9, f'frame-{k:02d}.png')) for k in range(90)]
    o = json.load(open(os.path.join(d, 'build.json')))['originPx']
    kk = 200 / 585
    blocks = []
    for bg in (R.PAPER, R.SKY):
        g_ = int(round(o[1] * kk)) + 8
        ims = [R.label_tile(R.figure_on_ground(fr[k], o, bg, kk, g_, 4), str(k), None) for k in range(0, 90, 5)]
        blocks += [R.row(ims[i:i + 9], gap=2, bg=bg) for i in range(0, len(ims), 9)]
    R.col_(blocks, gap=8).save(R.P('review', f'{LOOP}-sheet.jpg'), quality=90)

    def crop3(a, box):
        im = R.on(a, R.PAPER).crop(box)
        return im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
    heads = [R.label_tile(crop3(fr[k], (110, 0, 260, 170)), f'frame {k}') for k in range(0, 90, 10)]
    R.col_([R.row(heads[i:i + 5]) for i in range(0, len(heads), 5)], gap=10).save(R.P('review', f'{LOOP}-head.jpg'), quality=90)
    waists = [R.label_tile(crop3(fr[k], (40, 290, 240, 400)), f'frame {k}') for k in range(0, 90, 10)]
    R.col_([R.row(waists[i:i + 3]) for i in range(0, len(waists), 3)], gap=10).save(R.P('review', f'{LOOP}-waist.jpg'), quality=90)
    out = []
    for k in range(90):
        a = Image.new('RGB', (fr[k].shape[1] * 2 + 10, fr[k].shape[0]), R.PAPER)
        a.paste(R.on(r9[k], R.PAPER), (0, 0))
        a.paste(R.on(fr[k], R.PAPER), (fr[k].shape[1] + 10, 0))
        ImageDraw.Draw(a).line([(0, int(o[1])), (a.width, int(o[1]))], fill=(150, 140, 120))
        out.append(a)
    os.makedirs(R.P('preview'), exist_ok=True)
    out[0].save(R.P('preview', 'old-walk8-vs-round9.webp'), save_all=True, append_images=out[1:], duration=33, loop=0, quality=90)
    print('sheets written')


if __name__ == '__main__':
    import workdir
    args = workdir.positional(__doc__, 2, 2)
    T.MATTE = args[1]
    {'build': build, 'checks': checks, 'sheets': sheets}[args[0]]()
