#!/usr/bin/env python3
"""The actions whose whole figure comes from a clip (startle, trick, enough): build_acts.py MATTES OUT NAME...
A spec lists the played pictures, ten a second. One picture: b = the clip's time for the body; h = another time for the head (cut in the scarf, laid on
by the scarf's own drawing); up = how far his soles are above the ground (px; 0: every picture's lowest ink is put on the ground line, so nothing floats and
nothing sinks); dx = moved sideways (px); f = instead of a clip picture, the standing rest with the wave clip's head at that time (the free turn between F and S).
road = the ground's travel under him from this picture to the next, as a share of the walk's own at that phase."""
import os, sys
import cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, phase, look, people, bend, plant, head_and_arm as H
MAT, OUT = sys.argv[1:3]; G = la.ORIGIN[1]
from acts import ACTS, child_neck
_W, _P = {}, {}
def turn_head(age, t, nod=0, arm=None, deg=0, before=0, clip=None):
    if clip:                                                # the arm of another clip (its body stands in the rest already), then the head as always
        base = turn_head(age, t, nod); plain = la.premul(la.key(age, 'S')); q = turn_head_of(age, clip, plain, arm, deg, before); d = (np.abs(q - plain).max(2) > .02)[..., None]; return base + q * d * (1 - base[..., 3:])
    if age not in _P: P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte"); S = la.premul(la.key(age, 'S')); _P[age] = (P, S, P.place(S))
    P, S, (v, ox, oy, turn) = _P[age]; return P.put(S, S, t, off=(ox, oy), turn=turn, cut=people.C[age].get('wrap', {}).get('S'), nod=nod, arm=arm, deg=deg, before=before)[0]
def turn_head_of(age, clip, S, arm, deg, before):
    if (age, clip) not in _P: _P[age, clip] = people.Person(age, f'{MAT}/{clip}/matte')
    P = _P[age, clip]; q = P.put(S, S, 0, arm, off=turn_offset(age), deg=deg, before=before)[0]; q[:, :395] = S[:, :395]; q[:240, :455] = S[:240, :455]; return q
def turn_offset(age): v, ox, oy, turn = _P[age][2]; return ox, oy
TOP_T = dict(middle=[(270, 410), (272, 403), (277, 398.5), (279, 388), (283, 384), (290, 382.6), (296, 384.2), (308, 388.7), (330, 398.2), (344, 405.2), (352, 409.2), (358, 415), (361, 422)],
             old=[(240, 472), (243, 464), (247, 458), (247.5, 448), (250, 443), (255, 440.3), (262, 441.8), (280, 447), (300, 453.5), (320, 460.9), (329, 465), (333, 472)])
JAW = dict(old=(104, 131), middle=(98, 125))                 # rows under the hair's top: where the cheeks are still whole, where the chin ends
def head_of(age, clip, h, shut=None):
    """A laughing head of the clip, whole: the scarf had hidden the jaw, so its line is drawn on from cheek to cheek; no thread beside it. shut: the eyes of another picture behind the glasses."""
    q, cx, t = bare_head(la.sample(clip, h))
    if shut is not None:
        e, ex, et = bare_head(la.sample(clip, shut)); e = la.shift(e, cx - ex, t - et); b = (int(cx) - 48, t + 48, int(cx) + 28, t + 90); dx, dy, _ = H.align(e, q, b); e = la.shift(e, dx, dy); g = q[..., :3].mean(2); m = np.zeros(g.shape, np.float32)
        dark = ((g < .22) & (q[..., 3] > .9)).astype(np.uint8); dark[:t + 50] = 0; dark[t + 90:] = 0; n, lab, st, c = cv2.connectedComponentsWithStats(cv2.morphologyEx(dark, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)))
        for j in sorted(range(1, n), key=lambda j: -st[j, 4])[:2]: cv2.ellipse(m, tuple(int(round(v)) for v in c[j]), (9, 12), 0, 0, 360, 1., -1, cv2.LINE_AA)
        m = cv2.GaussianBlur(m, (0, 0), 1.0)[..., None]; q = q * (1 - m) + e * m
    a = (q[..., 3] > .5).astype(np.uint8); thick = cv2.dilate(cv2.morphologyEx(a, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13))), np.ones((3, 3), np.uint8)); thick[:t + 95] = 1; q = q * thick[..., None]
    if age in JAW:
        y0, yb = t + JAW[age][0], t + JAW[age][1]; e = [np.nonzero(q[y, :, 3] > .5)[0] for y in (y0 - 10, y0)]; L0, L1, R0, R1 = [np.array(v, float) for v in ((e[0][0], y0 - 10), (e[1][0], y0), (e[0][-1], y0 - 10), (e[1][-1], y0))]
        tl, tr = L1 - L0, R1 - R0; tl[0] = np.clip(tl[0], 1, 7); tr[0] = np.clip(tr[0], -7, -1); k = (yb - y0) / 7.5; P = [L1, L1 + tl * k, R1 + tr * k, R1]; u = np.linspace(0, 1, 60)[:, None]; C = (1 - u) ** 3 * P[0] + 3 * u * (1 - u) ** 2 * P[1] + 3 * u * u * (1 - u) * P[2] + u ** 3 * P[3]
        big = np.zeros((la.H * 4, la.W * 4), np.uint8); cv2.fillPoly(big, [np.int32(np.vstack([C, [R1 - (0, 6)], [L1 - (0, 6)]]) * 4 + 2)], 255, cv2.LINE_AA); fill = cv2.resize(big, (la.W, la.H), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
        ln = np.zeros_like(big); cv2.polylines(ln, [np.int32(C * 4 + 2)], False, 255, 6, cv2.LINE_AA); ln = cv2.resize(ln, (la.W, la.H), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
        c = H.rgb(q); skin = np.median(c[y0 - 14:y0 - 4, int(cx) - 45:int(cx) + 30][(q[y0 - 14:y0 - 4, int(cx) - 45:int(cx) + 30, 3] > .95) & (c[y0 - 14:y0 - 4, int(cx) - 45:int(cx) + 30].min(2) > .5)], 0)
        low = la.GY > y0; inner = cv2.erode(fill, np.ones((5, 5), np.uint8)); good = (q[..., 3] > .9) & ((c[..., 0] - c[..., 2] > .3) | (c.mean(2) > .5)) ; keep = np.where(low, inner * good, 1.)[..., None]; q = q * keep; f = np.dstack([np.ones(fill.shape + (3,), np.float32) * skin.astype(np.float32), np.ones(fill.shape, np.float32)]) * fill[..., None]
        q = q + f * (1 - q[..., 3:]); q = q * (1 - ln[..., None]) + np.array([.45, .26, .2, 1], np.float32) * ln[..., None]
    return q, cx, t
def seated(age, t=None, h=None, clip=None, shut=None, nod=0, dy=0, lift=0, rot=None):
    """The seated rest with a head: the wave clip's at time t, or the head of a clip's picture h where F's head would be, turned as his neck is turned there."""
    if (age, 'T') not in _P: P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte"); T = la.premul(la.key(age, 'T')); _P[age, 'T'] = (P, T, P.place(T))
    P, T, (v, ox, oy, turn) = _P[age, 'T']
    if h is None: return P.put(T, T, t, off=(ox, oy), turn=turn, cut=people.EDGE[age, 'T'], nod=nod)[0]
    turn_head(age, 36); sx, sy = turn_offset(age); st = _P[age][2][3]; n = np.array(people.C[age]['neck'], float)
    q, fx, ft = head_of(age, clip, h, shut); u, gx, gt = bare_head(np.asarray(la.premul(np.asarray(la.Image.open(os.path.join(HERE, '..', 'keys', f'{age}-face.webp')).convert('RGBA')))))
    q = la.shift(q, gx - fx, gt - ft + lift); q = H.spin(q, (turn - st if rot is None else rot) + nod, n + (sx, sy)); q = la.shift(q, ox - sx, oy - sy + dy)
    L = np.array(people.C[age]['wrap']['T'] if age == 'child' else TOP_T[age], float)
    yt = np.interp(la.GX, L[:, 0], L[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; r = T * below; return q * (1 - below) * (1 - r[..., 3:]) + r
bare_head = people.bare_head
def doze(age, name, t, nod=0):
    """The seated rest, still, with the profile head of a clip in which he nods off: one move and one size for the whole clip, taken from its first picture."""
    T = la.premul(la.key(age, 'T')); clip = phase_clip(age, name); L = np.array(people.EDGE[age, 'T'], float); yt = np.interp(la.GX, L[:, 0], L[:, 1]); above = np.clip(yt - la.GY - .5, 0, 1).astype(np.float32); yt = np.where(la.GX > L[-1, 0] - 2, yt + 70, yt)      # beyond the scarf's front edge nothing is before his chin
    def head(t):
        q, cx, top = bare_head(la.sample(clip, t)); a = (q[..., 3] > .5).astype(np.uint8); th = cv2.dilate(cv2.morphologyEx(a, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13))), np.ones((3, 3), np.uint8)); th[:top + 100] = 1; return q * th[..., None], cx, top
    if (age, name, 'fit') not in _P:
        q, cx, top = head(0); _, kx, kt = bare_head(T); q = la.shift(q, round(kx - cx), kt - top); _P[age, name, 'fit'] = (round(kx - cx), kt - top, la.head_fit(q * above[..., None], T, above, yt)); print('  head of', name, _P[age, name, 'fit'])
    sx, sy, (cx, ty, dx, dy, z) = _P[age, name, 'fit']; q, hx, _ = head(t); hx0 = _P.setdefault((age, name, 'x'), head(0)[1]); q = la.shift(q, sx - .85 * (hx - hx0), sy); M = np.float32([[z, 0, cx - z * cx + dx], [0, z, ty - z * ty + dy]]); q = np.clip(cv2.warpAffine(q, M, (la.W, la.H), flags=cv2.INTER_CUBIC, borderValue=0), 0, 1); q[..., :3] = np.minimum(q[..., :3], q[..., 3:])
    if nod: q = H.spin(q, nod, (L[:, 0].mean() - 10, L[:, 1].min() + 26))
    below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; r = T * below; o = q * (1 - below) * (1 - r[..., 3:]) + r; near = (q[..., 3] > .5) & (la.GY > yt - 34) & (la.GY < yt - 6); xs = np.nonzero(near.sum(0) > 6)[0]
    return o + T * (1 - below) * ((la.GY > yt - 26) & (la.GX > xs[0] + 3) & (la.GX < np.minimum(xs[-1] - 3, L[-1, 0] - 11 - np.clip(yt - la.GY, 0, 9))))[..., None] * (1 - o[..., 3:])
def cloth(p):
    """Soft masks of the yellow, the red and the brown in a picture."""
    q = H.rgb(p); r, g, b = q[..., 0], q[..., 1], q[..., 2]; a = p[..., 3] > .9; t = int(np.nonzero((p[..., 3] > .5).sum(1) > 14)[0][0]); a = a & (la.GY > t + 112); yel = a & (r > .62) & (g > .45) & (r - b > .3) & (g - b > .2); red = a & (r > .45) & (g < .45) & (r - g > .25) & (b > g - .08) & (r - b > .2); return dict(yellow=yel, red=red)
def recolour(p, A, B, w):
    """The cloth of p from the clip's shade (as in picture A) towards the rest's (as in picture B): one table a channel for the yellow and one for the red, as strongly as w."""
    if w <= 0: return p
    q = H.rgb(p); o = q.copy(); ma, mb, mp = cloth(A), cloth(B), cloth(p)
    for k in ma:
        a, b = H.rgb(A)[ma[k]], H.rgb(B)[mb[k]]; g = np.clip(b.std(0) / np.maximum(a.std(0), .01), .7, 1.4); t = np.clip((q - a.mean(0)) * g + b.mean(0), 0, 1); m = cv2.GaussianBlur(mp[k].astype(np.float32), (0, 0), .8)[..., None] * w; o = o * (1 - m) + t * m
    return np.dstack([o * p[..., 3:], p[..., 3:]]).astype(np.float32)
def feet(p):
    """The middle of what stands on the ground (the shoes; a cane's thin tip does not count)."""
    b = int(round(la.bottom(p))); col = (p[b - 16:b + 1, :, 3] > .5).sum(0) > 0; x = np.nonzero(col)[0]; runs = [r for r in np.split(x, np.nonzero(np.diff(x) > 3)[0] + 1) if len(r) > 16]; return (runs[0][0] + runs[-1][-1]) / 2 if runs else None
HERE = os.path.dirname(os.path.abspath(__file__))
TOP = dict(middle=[(337, 198), (341, 186), (344, 176), (346, 171.5), (350, 169.6), (356, 169.8), (363, 172), (380, 178.7), (398, 185.2), (409, 189.7), (413, 195), (415, 203)],    # the upper edge of the scarf in the standing rest
           old=[(322, 228), (325, 208), (328, 203.5), (332, 202), (338, 202.6), (350, 205.8), (370, 209.6), (389, 213), (399, 214.6), (403, 219), (406, 226)])
def clean_sleeve(p):
    """While his arms move fast the matte leaves a bright yellow edge on the far sleeve and a yellow tint on the hand: the sleeve's own shade, and skin, instead."""
    q = H.rgb(p); a = p[..., 3:]; rim = cv2.distanceTransform((p[..., 3] > .5).astype(np.uint8), cv2.DIST_L2, 5) < 9; side = (la.GX > 425) & (la.GY > 330) & (la.GY < 630); f = side & rim & (p[..., 3] > .05) & (q[..., 0] > .8) & (q[..., 1] > .73) & (q[..., 2] < .36); t = side & (p[..., 3] > .05) & (q[..., 0] > .88) & (q[..., 1] > .82) & (q[..., 2] >= .36) & (q[..., 2] < .76)
    f, t = [cv2.GaussianBlur(m.astype(np.float32), (0, 0), .7)[..., None] for m in (f, t)]; q = q * (1 - f) + np.array([.93, .70, .27], np.float32) * f; q = q * (1 - t) + np.array([.99, .90, .79], np.float32) * t; return np.dstack([q * a, a])
def stand_down(p, info=None):
    """Beside a planted cane the clip lets both his feet leave the ground by a few pixels: the trousers and the shoes are drawn down to the line (nothing at the
    hip, all at the ankle), the cane stays as it is, before them."""
    q = H.rgb(p); a = p[..., 3] > .5; wood = a & (q[..., 0] - q[..., 2] > .22) & (q[..., 0] < .87); x = np.nonzero(wood[G - 165:G - 35, 440:480].sum(0) > 55)[0] + 440; c0, c1 = x.min() - 3, x.max() + 4
    b = a.copy(); b[:, c0:c1] = False; gap = G - .5 - (np.nonzero(b[:, 250:470].sum(1) > 8)[0][-1] + .5)
    if gap < .8: return p
    hip, ank = G - 275, G - 60; w = np.clip((la.GY - hip) / (ank - hip), 0, 1); my = la.GY - gap * w; o = cv2.remap(p, la.GX, my.astype(np.float32), cv2.INTER_LINEAR, borderValue=0); o[G + 1:] = 0
    m = np.zeros(a.shape, np.float32); m[hip:, c0:c1] = 1; m *= cv2.dilate((wood | (a & (q.max(2) < .4) & (la.GY > G - 26))).astype(np.uint8), np.ones((3, 3), np.uint8)); m[:hip] = 0; m = m[..., None]; return p * m + o * (1 - m * p[..., 3:])
def shrug(p, up):
    """The shoulders and the head lifted a little; the hands, the cane and the hips stay."""
    if not up: return p
    w = np.clip((la.GY - (G - 470)) / 130, 0, 1); d = up * (1 - w * w * (3 - 2 * w)); return cv2.remap(p, la.GX, (la.GY + d).astype(np.float32), cv2.INTER_LINEAR, borderValue=0)
def other_head(A, clip, p, t, info, k, plain=None, age=None, at=(0, 0), shut=None):
    """p with the head of the clip's picture at time t, cut through the scarf and laid on by it. plain: p without a raised arm, which must not be cut."""
    hd = la.sample(clip, t); ref = p if plain is None else plain
    if plain is not None:                                    # over the standing rest: his own scarf stays whole, the head sits where F's head sits, its chin in the scarf
        q, fx, ft = head_of(age, clip, t, shut) if age == 'old' else bare_head(hd); u, gx, gt = bare_head(np.asarray(la.premul(np.asarray(la.Image.open(os.path.join(HERE, '..', 'keys', f'{age}-face.webp')).convert('RGBA')))))
        q = la.shift(q, gx - fx + at[0], gt - ft + at[1]); L = np.array(TOP[age], float); yt = np.interp(la.GX, L[:, 0], L[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]
        arm = p * ~((np.abs(p - plain).max(2) < .02))[..., None]; r = plain * below; o = q * (1 - below) * (1 - r[..., 3:]) + r; return o + arm * (1 - o[..., 3:])
    x0, y0, x1, y1 = A['neck'](ref); u0, v0, u1, v1 = A['neck'](hd); hd = la.shift(hd, x1 - u1, y0 - v0); dx, dy, e = H.align(hd, ref, (x0, y0, x1, y1)); hd = la.shift(hd, dx, dy); info.append((k, 'neck', round(e, 3)))
    if plain is not None: hd[:, x1 + 32:] = 0; arm = p * ~((np.abs(p - plain).max(2) < .02))[..., None]; o = H.join(hd, plain, A['cut'](x0, y0, x1, y1)); return o + arm * (1 - o[..., 3:])
    return H.join(hd, p, A['cut'](x0, y0, x1, y1))
_C = {}
def phase_clip(age, n):
    if n not in _C: _C[n] = phase.load_clip(age, f'{MAT}/{n}/matte')
    return _C[n]
def build(name):
    age = name.split('-')[0]; A = ACTS[name]; clip = phase.load_clip(age, f'{MAT}/{A["clip"]}/matte'); fr, foot, info = [], [], []; wt = look.walk_travel(age); ends = A['ends']; last_ref = None
    uncut = {}
    for k, s in enumerate(A['frames']):
        people.LAST = None
        if s in ('key', 'face'): fr.append(la.key(age, ends[0 if k == 0 else 1]) if s == 'key' else np.asarray(la.Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'keys', f'{age}-face.webp')).convert('RGBA'))); foot.append(A.get('first', .8 * wt[0]) if k == 0 and ends[0] == 'W' else 0); continue
        if 'seat' in s: fr.append(seated(age, s['seat'])); uncut[k] = people.LAST; foot.append(0); continue
        if 'laugh' in s: fr.append(seated(age, h=s['laugh'], clip=clip, shut=s.get('shut'), nod=s.get('nod', 0), dy=s.get('dy', 0), lift=s.get('lift', A.get('lift', 0)), rot=s.get('rot', A.get('rot')))); foot.append(0); continue
        if 'doze' in s: fr.append(doze(age, A['clip'], s['doze'], s.get('nod', 0))); foot.append(0); continue
        if 'walk' in s: p = la.premul(la.walk(age, s['walk']))
        elif 'f' in s: 
            p = turn_head(age, s['f'], s.get('nod', 0) if 'h' not in s else 0, s.get('arm'), s.get('deg', 0), s['deg'] + 2 * s['wrist'] if 'wrist' in s else s.get('before', 0), s.get('armclip'))
            if 'h' in s: p = other_head(A, clip, p, s['h'], info, k, turn_head(age, s['f']), age, s.get('at', (0, 0)), s.get('shut'))
            if 'h' in s and s.get('nod'): x0, y0, x1, y1 = A['neck'](p); p = bend.turn(p, ((x0 + x1) / 2, y0), (0, -1), s['nod'], (0, 18))
        else:
            p = la.sample(clip if 'c' not in s else phase_clip(age, s['c']), s['b'])
            if s.get('tone'): p = recolour(p, la.sample(clip, A['tone'][0]), la.sample(phase_clip(age, A['tone'][1]), A['tone'][2]), s['tone'])
            if 'h' in s: p = other_head(A, clip, p, s['h'], info, k)
            if s.get('nod'): x0, y0, x1, y1 = A['neck'](p); p = bend.turn(p, ((x0 + x1) / 2, y0), (0, -1), s['nod'], (0, 18))
            if A.get('notie'):                               # the model gave him a shirt and a tie under the coat; nobody drew them: the coat's own shade there
                q = H.rgb(p); _, xm, y0 = bare_head(p); y0 += 142; xm += 8; z = (la.GY > y0) & (la.GY < y0 + 100) & (abs(la.GX - xm) < 58) & (p[..., 3] > .9); skin = (q[..., 0] > .9) & (q[..., 1] > .78) & (q[..., 2] > .62); skin = cv2.dilate(cv2.morphologyEx(skin.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)), np.ones((9, 9), np.uint8)) > 0
                m = z & ~skin & (q[..., 2] > q[..., 0] * .8) & (q[..., 0] < .8) & ~((q[..., 0] > q[..., 1] + .2) & (q[..., 0] > .35)); m = cv2.morphologyEx(cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)); n, lab, st, _ = cv2.connectedComponentsWithStats(m); m = np.isin(lab, [j for j in range(1, n) if st[j, 4] > 12]).astype(np.uint8)
                m = cv2.GaussianBlur(cv2.dilate(m, np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), .7)[..., None] * ~skin[..., None]; p = p * (1 - m) + np.array([.62, .42, .17, 1], np.float32) * m
            if s.get('hand'):                                # while a hand moves fast the clip leaves lilac and grey in it: the same drawing in skin and brown line
                q = H.rgb(p); skin = (q[..., 0] > .85) & (q[..., 1] > .74) & (q[..., 2] > .58) & (la.GY > G - 520) & (p[..., 3] > .5); n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(skin.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))); near = cv2.dilate(np.isin(lab, [j for j in range(1, n) if st[j, 4] > 60]).astype(np.uint8), np.ones((15, 15), np.uint8)) > 0
                cold = near & (p[..., 3] > .02) & (q[..., 2] > q[..., 0] * .74); m = cv2.GaussianBlur(cold.astype(np.float32), (0, 0), .7)[..., None]; l = np.clip((q.mean(2) - .3) / .5, 0, 1)[..., None]; c = np.array([.50, .28, .18]) * (1 - l) + np.array([.99, .92, .80]) * l; p = np.dstack([p[..., :3] * (1 - m) + c * p[..., 3:] * m, p[..., 3]]).astype(np.float32)
            if A.get('spark'):                               # small strokes the clip draws round the scratching fingers
                m = cv2.morphologyEx((p[..., 3] > .4).astype(np.uint8), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13))); m = cv2.dilate(m, np.ones((2, 2), np.uint8)); m[A['spark']:] = 1; p = p * m[..., None]
                q = H.rgb(p); pale = ((p[..., 3] > .5) & (q.min(2) > .45) & (la.GY < A['spark'] + 30)).astype(np.uint8); fat = cv2.dilate(cv2.morphologyEx(pale, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))), np.ones((5, 5), np.uint8)); hair = cv2.dilate(cv2.morphologyEx(((p[..., 3] > .5) & (q[..., 0] < .72) & (q[..., 0] - q[..., 2] > .12) & (q[..., 1] < .5)).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)), np.ones((9, 9), np.uint8))
                n, lab, st, _ = cv2.connectedComponentsWithStats(pale); alone = np.isin(lab, [j for j in range(1, n) if st[j, 4] < 260 and st[j, 1] + st[j, 3] < A['spark'] + 24]).astype(np.uint8); fat = fat * (1 - alone)
                spot = cv2.dilate(pale * (1 - fat) * hair, np.ones((5, 5), np.uint8)) * (1 - fat); u8 = cv2.inpaint((np.clip(q, 0, 1) * 255).astype(np.uint8), spot, 4, cv2.INPAINT_TELEA).astype(np.float32) / 255; w = spot[..., None] * (p[..., 3:] > .5); p = np.where(w > 0, np.dstack([u8 * p[..., 3:], p[..., 3:]]), p).astype(np.float32)
            if s.get('stroke'):                              # the hand and the sleeve below it up and down along the chin; the face beside them hardly
                m = np.zeros((la.H, la.W), np.float32); cv2.fillPoly(m, [np.int32(A['hand'])], 1.); m = cv2.GaussianBlur(m, (0, 0), 3.5) * np.clip((A['hand_low'] - la.GY) / 90, 0, 1); p = cv2.remap(p, (la.GX + .35 * s['stroke'] * m).astype(np.float32), (la.GY - s['stroke'] * m).astype(np.float32), cv2.INTER_CUBIC, borderValue=0).clip(0, 1); p[..., :3] = np.minimum(p[..., :3], p[..., 3:])
            if s.get('lean'): hx = A.get('hip', (365, G - 330)); p = bend.turn(p, hx, (0, -1), s['lean'], (0, 150))
            if A.get('fringe') and k in A['fringe']: p = clean_sleeve(p)
            g = la.bottom(p); up = s.get('up', 0); shift_x = s.get('dx', 0)
            if s.get('fix'):                                 # the planted shoes stay on one spot
                fx = feet(p); last_ref = last_ref if last_ref is not None and s['fix'] != 'new' else (A.get('spot') or fx); shift_x += last_ref - fx
            if A.get('still'): p, d = plant.sit_still(p, la.premul(la.key(age, 'T')), *A['still']); info.append((k, *d))
            elif A.get('plant'): p, d = plant.plant(p, la.premul(la.key(age, 'S')), crook=A['crook'] if 'grip' in s else G - 292, own='grip' not in s); info.append((k, *d)); p = plant.hold(p, plant.far_hand(phase_clip(age, A['grip'][0]), *A['grip'][1:]), *s['grip']) if 'grip' in s else p
            else:
                if 'pan' in A:                               # the two rests stand on other places of the clip: the picture moves slowly to them, whole pixels, and the ground with it (footTravelPxPerFrame), so nothing slides
                    n_ = len(A['frames']) - 1; e_ = lambda j: (lambda u: A['pan'][0] + (A['pan'][1] - A['pan'][0]) * u * u * (3 - 2 * u))(j / n_); shift_x += round(e_(k)); A['sole'] = A['soles'][0] + (A['soles'][1] - A['soles'][0]) * k / n_
                p = la.shift(p, shift_x, G + A.get('sole', .5) - up - g); p = stand_down(p) if A.get('cane') and not A.get('plant') else p
        p = shrug(p, s.get('shrug', 0)); uncut[k] = people.LAST if 'f' in s and 'h' not in s else None; fr.append(p); foot.append(s['px'] if 'px' in s else s.get('road', 0) * wt[k % len(wt)])
    N = len(fr) - 1
    if 'pan' in A: d_ = [round(e_(j)) for j in range(N + 1)]; foot = [d_[j] - d_[j + 1] for j in range(N)] + [0]
    for a, b, n in A.get('join', []):                        # a cut between two times of the clip, or clip and rest: the small way between the two pictures is given out over n pictures
        f = la.flow(la.premul(fr[a]) if fr[a].dtype == np.uint8 else fr[a], la.premul(fr[b]) if fr[b].dtype == np.uint8 else fr[b], 4.0, 31)
        for j in range(n): w = 1 - (j + 1) / (n + 1); i = a - j; fr[i] = la.warp(fr[i], f, w * w * (3 - 2 * w))
    fr = [f if f.dtype == np.uint8 else la.straight(f) for f in fr]; fr[0], fr[-1] = la.key(age, ends[0]), la.key(age, ends[1])
    fr = people.finish(fr, age, ends, uncut=uncut, settle=A.get('settle', True))
    if ends[0] == 'W': print(name, 'planted shoe goes back', [look.travel(la.premul(fr[i]), la.premul(fr[i + 1])) for i in range(9)], 'walk', wt[:4])
    st = [round(la.resid(la.premul(fr[i]), la.premul(fr[i + 1])), 1) for i in range(N)]
    top = G - min(int(np.nonzero((f[..., 3] > 128).any(1))[0][0]) for f in fr); stand = G - int(np.nonzero((la.key(age, 'T' if ends == 'TT' else 'S')[..., 3] > 128).any(1))[0][0])
    print(name, 'steps', st, 'height', round(top / stand, 2), info if A.get('plant') else info[:4])
    la.save_pack(f'{OUT}/{name}', fr, dict(action=name, age=age, **{'from': ends[0], 'to': ends[1]}, source=f'clips/{A["clip"]}.mp4', pictures=[({k: v for k, v in s.items()} if isinstance(s, dict) else s) for s in A['frames']], footTravelPxPerFrame=[round(x, 2) for x in foot[:-1]]))
if __name__ == '__main__':
    for n in sys.argv[3:]: build(n)
