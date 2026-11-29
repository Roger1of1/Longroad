"""Round 9, the loop (the lead's go after the +3 still, 28 November 2026): old-walk7-3s, built by composition from round 7's
loop old-walk5-3s (clip old-walk-v7), free, numpy + Pillow only.

    round9_loop.py --work DIR build      (W = DIR/ages: W/loops/old-walk7-3s/frame-NN.png + build.json, and
                                          W/review/old-walk7-3s-lift.json with the per-frame numbers before and after
                                          smoothing)
    round9_loop.py --work DIR checks     (W/review/old-walk7-3s-checks.json)
    round9_loop.py --work DIR sheets     (W/review/old-walk7-3s-{sheet,head,neck4x,pagesize,steps}.jpg and
                                          W/preview/old-walk7-vs-round6.webp)

Every frame: round 7's frame without its own head (round9_neck.strip_head); her head (round9_neck.head_key) on round 7's
own rigid head track (build.json headPlace of old-walk5-3s: whole-pixel offsets against frame 0) at the +3 placement of
the stills (7 px forward of round 7's place, 3.75 px up). The scarf's top edge under the jaw is moved (its upper 16 px
band stretched or, by at most 2 px, pressed) to lie 3 px under the jaw, so the neck strip is the same shape in every
frame and follows the head. The move is computed per frame and per column (in columns that move with the head), then
smoothed along the loop with a Gaussian of 1.5 frames wrapped round the seam (frame 89 to 0) and over 5 columns; what
the smoothing leaves of the frame-to-frame jitter of the video's scarf shows as up to a pixel in the gap. The neck is the
gap between the jaw and the moved scarf (her wash at round 6's neck ratio). The head lies over everything. Specks (pieces
of alpha over 0 under 30 px) are dropped. Everything below the scarf is round 7's frame, unchanged.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import round9_neck as R  # noqa: E402  (it reads --work)

SRC, LOOP = 'old-walk5-3s', 'old-walk7-3s'
UP = 3                                    # loop px over the touching placement
SIGMA_T, SPAN_X = 1.5, 5
PRESS = 2.0                               # at most this much the scarf's top is pressed down
DEPTH = 16


def frames_of(loop):
    d = R.P('loops', loop)
    return sorted(f for f in os.listdir(d) if f.startswith('frame-'))


def track():
    hp = json.load(open(R.P('loops', SRC, 'build.json')))['headPlace']['frames']
    x0, y0 = hp[0]['x'], hp[0]['y']
    return [(f['x'] - x0, f['y'] - y0) for f in hp]


def apply_lift(body, col, lift, depth=DEPTH):
    """Move the scarf's top edge up by lift[x] (down when negative), stretching its upper band; body premultiplied."""
    ct = R.columns_top(col)
    out = body.copy()
    H = body.shape[0]
    for x in range(body.shape[1]):
        L = float(lift[x])
        if abs(L) < 0.25 or ct[x] < 0:
            continue
        t = int(ct[x])
        tn = t - L
        if L < 0:
            out[t:int(np.ceil(tn)), x] = 0
        ys = np.arange(int(np.floor(tn)), t + depth)
        src = t + (ys - tn) * depth / (depth + L)
        valid = src >= t - 0.5
        s0 = np.clip(np.floor(src).astype(int), 0, H - 1)
        s1 = np.clip(s0 + 1, 0, H - 1)
        f = (src - np.floor(src))[:, None]
        px = body[s0, x] * (1 - f) + body[s1, x] * f
        px[~valid] = 0
        px *= np.clip(ys - tn + 1, 0, 1)[:, None]
        ok = (ys >= 0) & (ys < H)
        out[ys[ok], x] = px[ok]
    return out


def prepare():
    hk, _ = R.head_key()
    names = frames_of(SRC)
    fr0 = R.load(R.P('loops', SRC, names[0]))
    oy0, _ = R.touching(fr0, hk, R.DX)
    tr = track()
    per = []
    for k, nm in enumerate(names):
        a = R.load(R.P('loops', SRC, nm))
        col = R.scarf(a)
        body, gone = R.strip_head(a, col)
        ox, oy = tr[k]
        head = R.head_loop(hk, R.DX + ox, oy0 + UP - oy, a.shape)
        jb = R.columns_bottom(head[..., 3] > 128)
        jx0 = int(np.ceil(R.K * R.JAW[0][0] + R.T7[0] + R.DX + ox))
        cxs = np.nonzero(col)[1]
        per.append(dict(a=a, col=col, body=body, gone=gone, head=head, jb=jb, jx0=jx0, front=int(cxs.max()), off=(ox, oy)))
    return hk, oy0, tr, per


def lifts(per, shape):
    """Raw lift per frame and per head-relative column (NaN where undefined), and the smoothed one."""
    n, Wd = len(per), shape[1]
    raw = np.full((n, Wd), np.nan)
    for k, p in enumerate(per):
        st = R.columns_top(p['col'])
        for x in range(p['jx0'], p['front'] + 1):
            if st[x] >= 0 and p['jb'][x] >= 0:
                u = x - p['off'][0]
                if 0 <= u < Wd:
                    raw[k, u] = np.clip(st[x] - (p['jb'][x] + 1 + UP), -PRESS, 12)
    # along the loop, wrapped; only the defined values weigh
    r = int(3 * SIGMA_T + 0.5)
    w = np.exp(-0.5 * (np.arange(-r, r + 1) / SIGMA_T) ** 2)
    val = np.nan_to_num(raw)
    ok = (~np.isnan(raw)).astype(float)
    num = sum(w[i] * np.roll(val, s, 0) for i, s in enumerate(range(-r, r + 1)))
    den = sum(w[i] * np.roll(ok, s, 0) for i, s in enumerate(range(-r, r + 1)))
    sm = np.where(den > 0.3, num / np.maximum(den, 1e-6), np.nan)
    sm = np.where(np.isnan(raw), np.nan, sm)
    # over columns, within the defined span of each frame
    out = np.full_like(sm, np.nan)
    h = SPAN_X // 2
    for k in range(n):
        d = np.nonzero(~np.isnan(sm[k]))[0]
        if not len(d):
            continue
        for u in d:
            seg = sm[k, max(d[0], u - h):min(d[-1], u + h) + 1]
            out[k, u] = np.nanmean(seg)
    return raw, out


def build():
    hk, oy0, tr, per = prepare()
    shape = per[0]['a'].shape
    raw, sm = lifts(per, shape)
    d = R.P('loops', LOOP)
    os.makedirs(d, exist_ok=True)
    skin = np.array([248, 233, 211], np.float32)
    log = []
    tops = []
    for k, p in enumerate(per):
        ox = p['off'][0]
        lift = np.zeros(shape[1])
        for u in np.nonzero(~np.isnan(sm[k]))[0]:
            if 0 <= u + ox < shape[1]:
                lift[u + ox] = sm[k, u]
        body = apply_lift(p['body'], p['col'], lift)
        col2 = R.scarf(R.unpm(body))
        st = R.columns_top(col2)
        jb = p['jb']
        neck = np.zeros(shape[:2], bool)
        for x in range(int(np.ceil(R.K * 390 + R.T7[0] + R.DX + ox)), p['front']):
            if jb[x] >= 0 and st[x] >= 0 and st[x] >= jb[x] - 3:
                neck[min(jb[x], st[x]) - 2:max(jb[x], st[x]) + 3, x] = True
        nk = np.zeros_like(body)
        tex = 1 + R.gblur(np.random.default_rng(11).normal(0, 1, shape[:2]), 1.5) * 0.04 / 0.19
        nk[..., :3] = skin * np.array(R.NECK_RATIO, np.float32) * tex[..., None]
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
        # the scarf's front tip: thin bits (1-2 px of its dark rim) that a 3 x 3 opening removes, in a box round the tip,
        # never the head (as collar_peg.py did for round 7's peg)
        cys, cxs = np.nonzero(col2)
        tx, ty = int(cxs.max()), int(cys[np.argmax(cxs)])
        fig = pic[..., 3] > 40
        thin = fig & ~R.dil(R.ero(fig, 1), 1)
        box = np.zeros_like(fig)
        box[max(0, ty - 8):ty + 5, tx - 3:tx + 8] = True
        cut = thin & box & ~R.dil(p['head'][..., 3] > 20, 1)
        pic[R.dil(cut, 0) | (box & ~fig & (pic[..., 3] > 0) & R.dil(cut, 1))] = 0
        out = R.unpm(pic)
        Image.fromarray(out, 'RGBA').save(os.path.join(d, f'frame-{k:02d}.png'))
        rr = raw[k][~np.isnan(raw[k])]
        ss = sm[k][~np.isnan(sm[k])]
        log.append({'frame': k, 'headOffset': list(p['off']), 'liftRaw': [round(float(rr.min()), 2), round(float(np.median(rr)), 2), round(float(rr.max()), 2)],
                    'liftSmoothed': [round(float(ss.min()), 2), round(float(np.median(ss)), 2), round(float(ss.max()), 2)],
                    'neckPx': int(neck.sum()), 'specksDropped': specks, 'tipTrimmedPx': int(cut.sum()), 'oldHeadPxRemoved': p['gone']})
        print(k, log[-1]['liftRaw'], log[-1]['liftSmoothed'], log[-1]['neckPx'])
    info = json.load(open(R.P('loops', SRC, 'build.json')))
    info['loop'] = LOOP
    info['source'] = {'loop': SRC, 'what': 'round 7 frames, their head replaced by composition (round9_loop.py)'}
    info.pop('headPlace8', None)
    info['round9'] = {'head': 'prep/old-walk6s1-headlayer.png, lower edge redone (round9_neck.head_key)', 'K': R.K,
                      'T7': R.T7, 'dxLoopPx': R.DX, 'touchingLiftLoopPx': oy0, 'upLoopPx': UP,
                      'track': 'old-walk5-3s headPlace offsets against frame 0', 'smoothing': {'sigmaFrames': SIGMA_T, 'wrap': True, 'columns': SPAN_X},
                      'pressMaxPx': PRESS, 'bandPx': DEPTH, 'neckRatio': R.NECK_RATIO,
                      'frames': [{'frame': q['frame'], 'headOffset': q['headOffset']} for q in log]}
    json.dump(info, open(os.path.join(d, 'build.json'), 'w'), indent=1)
    json.dump({'note': 'lift = how far the scarf top moves up (negative: pressed down), per frame [min, median, max] over the jaw columns, loop px',
               'frames': log}, open(R.P('review', 'old-walk7-3s-lift.json'), 'w'), indent=1)


def checks():
    hk, oy0, tr, per = prepare()
    d = R.P('loops', LOOP)
    rows = []
    centres = []
    for k, p in enumerate(per):
        a = R.load(os.path.join(d, f'frame-{k:02d}.png'))
        src = p['a']
        hm = p['head'][..., 3] > 128
        ha = p['head'][..., 3] > 20
        h, s, v = R.hsv(a)
        op = a[..., 3] > 40
        col = R.scarf(a)
        st = R.columns_top(col)
        jb = p['jb']
        # old head: skin or grey-hair coloured pixels outside the placed head, in a 4 px ring round it and in the band
        # between the jaw and the scarf (the neck fill is her wash in shadow, darker than the skin class)
        skin = (h > 5) & (h < 40) & (s > 0.06) & (s < 0.35) & (v > 0.85)
        grey = (s < 0.12) & (v > 0.5)
        ring = R.dil(ha, 4) & ~ha
        band = np.zeros_like(ring)
        for x in range(p['jx0'], p['front'] + 1):
            if jb[x] >= 0 and st[x] > jb[x]:
                band[jb[x] + 1:st[x], x] = True
        old = op & (skin | grey) & (ring | band) & ~ha
        # gap along the jaw
        # (the scarf's last 2 columns are its rounded front tip, reported apart)
        gaps = [int(st[x] - jb[x] - 1) for x in range(p['jx0'], p['front'] - 1) if st[x] >= 0 and jb[x] >= 0]
        tipgap = [int(st[x] - jb[x] - 1) for x in range(p['front'] - 1, p['front'] + 1) if st[x] >= 0 and jb[x] >= 0]
        # the neck: her shadowed wash between the jaw and the scarf
        nc = np.array(R.NECK_RATIO) * np.array([248, 233, 211])
        nmask = op & ~hm & ~col & (np.abs(a[..., :3].astype(float) - nc).max(2) < 30)
        nmask &= R.dil(hm, 7)
        # scarf's top edge under the chin: the column 4 px behind the scarf's front (moves with the head's x)
        xc = 205 + p['off'][0]                       # a column that moves with the head, under the jaw's front
        ys_, xs_ = np.nonzero(hm)
        centres.append((float(xs_.mean()), float(ys_.mean())))
        # anything over the hair: head pixels whose colour is not the head's
        hu = R.unpm(p['head'])
        solid = p['head'][..., 3] > 250
        over_hair = int((solid & (np.abs(a[..., :3].astype(int) - hu[..., :3].astype(int)).max(2) > 12)).sum())
        # the scarf's front tip: thin bits a 2 px opening removes, near the tip, not the head
        fig = a[..., 3] > 128
        opened = R.dil(R.ero(fig, 1), 1)            # bits 1-2 px thin (a 3 x 3 opening)
        cys, cxs = np.nonzero(col)
        tx, ty = int(cxs.max()), int(cys[np.argmax(cxs)])
        box = np.zeros_like(fig)
        box[max(0, ty - 8):ty + 5, tx - 3:tx + 8] = True
        tip = int((fig & ~opened & box & ~R.dil(ha, 1)).sum())
        n_, lab = R.label(op)
        cnt = np.bincount(lab.ravel())
        cnt[0] = 0
        specks = int((cnt[1:] > 0).sum() - 1)
        # below the scarf (and the back hand) the frame is round 7's, untouched
        lowest = int(cys.max()) + 3
        pa, ps = R.pm(a[lowest:]), R.pm(src[lowest:])
        below_diff = int((np.abs(pa - ps).max(2) > 2).sum())       # visible colour (premultiplied), not alpha-0 rounding
        rows.append({'frame': k, 'oldHeadPx': int(old.sum()), 'gap': [min(gaps), int(np.median(gaps)), max(gaps)],
                     'tipGap': tipgap, 'neckBandPx': int(sum(gaps)), 'neckColourPx': int(nmask.sum()), 'scarfTopUnderChin': int(st[xc]), 'scarfFrontX': int(p['front']),
                     'headCentre': [round(centres[-1][0], 2), round(centres[-1][1], 2)], 'overHairPx': over_hair,
                     'tipProtrusionPx': tip, 'specks': specks, 'pixelsChangedBelowScarf': below_diff, 'rowsBelow': lowest})
    n = len(rows)
    for k in range(n):
        q, p_ = rows[k], rows[k - 1]
        q['headStep'] = [round(q['headCentre'][0] - p_['headCentre'][0], 2), round(q['headCentre'][1] - p_['headCentre'][1], 2)]
        q['scarfTopStep'] = q['scarfTopUnderChin'] - p_['scarfTopUnderChin']
        q['scarfTopStepMinusHead'] = round(q['scarfTopStep'] - q['headStep'][1], 2)
    # the seam and every step: mean absolute difference of the frames (alpha-weighted RGBA), against the median step
    fr = [R.load(os.path.join(d, f'frame-{k:02d}.png')).astype(np.float32) for k in range(n)]
    steps = [float(np.abs(fr[k] - fr[k - 1]).mean()) for k in range(n)]
    med = float(np.median(steps))
    summary = {
        'oldHeadPx': [min(r['oldHeadPx'] for r in rows), max(r['oldHeadPx'] for r in rows)],
        'gapMin': min(r['gap'][0] for r in rows), 'gapMedianRange': [min(r['gap'][1] for r in rows), max(r['gap'][1] for r in rows)],
        'gapMax': max(r['gap'][2] for r in rows),
        'neckBandPx': [min(r['neckBandPx'] for r in rows), int(np.median([r['neckBandPx'] for r in rows])), max(r['neckBandPx'] for r in rows)],
        'tipGapMax': max(max(r['tipGap']) for r in rows if r['tipGap']),
        'scarfTopStepMinusHeadAbsMax': max(abs(r['scarfTopStepMinusHead']) for r in rows),
        'headStepMax': [max(abs(r['headStep'][0]) for r in rows), max(abs(r['headStep'][1]) for r in rows)],
        'overHairPx': max(r['overHairPx'] for r in rows), 'tipProtrusionPx': [min(r['tipProtrusionPx'] for r in rows), max(r['tipProtrusionPx'] for r in rows)],
        'specks': max(r['specks'] for r in rows), 'pixelsChangedBelowScarf': max(r['pixelsChangedBelowScarf'] for r in rows),
        'seam': {'stepsOverMedian': {f'{(k - 1) % n}->{k}': round(steps[k] / med, 2) for k in (86, 87, 88, 89, 0, 1, 2)},
                 'maxStepOverMedian': round(max(steps) / med, 2), 'at': int(np.argmax(steps))},
    }
    json.dump({'summary': summary, 'frames': rows}, open(R.P('review', f'{LOOP}-checks.json'), 'w'), indent=1)
    print(json.dumps(summary, indent=1))


def sheets():
    d = R.P('loops', LOOP)
    n = len(frames_of(LOOP))
    fr = [R.load(os.path.join(d, f'frame-{k:02d}.png')) for k in range(n)]
    r6 = [R.load(R.P('loops', 'old-walk4-3s', f'frame-{k:02d}.png')) for k in range(n)]
    o7 = json.load(open(os.path.join(d, 'build.json')))['originPx']
    o6 = json.load(open(R.P('loops', 'old-walk4-3s', 'build.json')))['originPx']
    font = R.font(13)
    # contact sheet on sky
    th = []
    for k, a in enumerate(fr):
        im = R.on(a, R.SKY).resize((round(a.shape[1] * 0.3), round(a.shape[0] * 0.3)), Image.LANCZOS)
        ImageDraw.Draw(im).text((3, 2), str(k), fill=(255, 255, 255), font=font)
        th.append(im)
    rows_ = [R.row(th[i:i + 15], gap=2, bg=R.SKY) for i in range(0, n, 15)]
    R.col_(rows_, gap=2, bg=R.SKY).save(R.P('review', f'{LOOP}-sheet.jpg'), quality=88)
    # head at 2x every fifth frame
    blocks = []
    for bg in (R.PAPER, R.SKY):
        tiles = [R.label_tile(R.on(R.head_crop(fr[k], (120, 0, 260, 170)), bg).resize((280, 340), Image.LANCZOS), f'frame {k}')
                 for k in range(0, n, 5)]
        blocks += [R.row(tiles[i:i + 9]) for i in range(0, len(tiles), 9)]
    R.col_(blocks, gap=12).save(R.P('review', f'{LOOP}-head.jpg'), quality=90)
    # jaw, neck, scarf front at 4x on sky
    tiles = []
    for k in (0, 11, 22, 33, 44, 55, 66, 77, 88):
        a = fr[k]
        col = R.scarf(a)
        cys, cxs = np.nonzero(col)
        fx, fy = int(cxs.max()), int(cys[np.argmax(cxs)])
        box = (fx - 45, fy - 40, fx + 25, fy + 12)
        tiles.append(R.label_tile(R.on(a, R.SKY).crop(box).resize((280, 208), Image.NEAREST), f'frame {k}'))
    R.col_([R.row(tiles[:5]), R.row(tiles[5:])], gap=12).save(R.P('review', f'{LOOP}-neck4x.jpg'), quality=92)
    # page size beside round 6
    kk = 200 / 585
    g = int(round(max(o7[1], o6[1]) * kk)) + 8
    blocks = []
    for bg in (R.PAPER, R.SKY):
        pairs = []
        for k in range(0, n, 5):
            pairs.append(R.label_tile(R.row([R.figure_on_ground(r6[k], o6, bg, kk, g, 4), R.figure_on_ground(fr[k], o7, bg, kk, g, 4)], gap=0, bg=bg), f'{k}: r6 | r9'))
        blocks += [R.row(pairs[i:i + 6], gap=6) for i in range(0, len(pairs), 6)]
    R.col_(blocks, gap=10).save(R.P('review', f'{LOOP}-pagesize.jpg'), quality=90)
    # consecutive frames for flicker: 18-26 and 40-48 at 2x, head and scarf
    strips = []
    for a0 in (18, 40, 85):
        ks = [(a0 + i) % n for i in range(9)]
        strips.append(R.row([R.label_tile(R.on(R.head_crop(fr[k], (150, 40, 250, 150)), R.SKY).resize((200, 220), Image.LANCZOS), f'{k}') for k in ks], gap=4))
    R.col_(strips, gap=10).save(R.P('review', f'{LOOP}-steps.jpg'), quality=92)
    # animated preview: round 6 | round 9 at about 200 px tall on paper, 30 fps
    out = []
    for k in range(n):
        im = R.row([R.figure_on_ground(r6[k], o6, R.PAPER, kk, g, 10), R.figure_on_ground(fr[k], o7, R.PAPER, kk, g, 10)], gap=0, bg=R.PAPER)
        out.append(im)
    os.makedirs(R.P('preview'), exist_ok=True)
    out[0].save(R.P('preview', 'old-walk7-vs-round6.webp'), save_all=True, append_images=out[1:], duration=33, loop=0, lossless=False, quality=90)
    print('sheets written')


if __name__ == '__main__':
    import workdir
    args = workdir.positional(__doc__, 1, 1)
    {'build': build, 'checks': checks, 'sheets': sheets}[args[0]]()
