#!/usr/bin/env python3
"""The actions whose whole figure comes from a clip (startle, trick, enough): build_acts.py MATTES OUT NAME...
A spec lists the played pictures, ten a second. One picture: b = the clip's time for the body; h = another time for the head (cut in the scarf, laid on
by the scarf's own drawing); up = how far his soles are above the ground (px; 0: every picture's lowest ink is put on the ground line, so nothing floats and
nothing sinks); dx = moved sideways (px); f = instead of a clip picture, the standing rest with the wave clip's head at that time (the free turn between F and S).
road = the ground's travel under him from this picture to the next, as a share of the walk's own at that phase."""
import os, sys
import cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, phase, look, people, bend, head_and_arm as H
MAT, OUT = sys.argv[1:3]; G = la.ORIGIN[1]
from acts import ACTS
_W, _P = {}, {}
def turn_head(age, t, nod=0, arm=None, deg=0, before=0, clip=None):
    if clip:                                                # the arm of another clip (its body stands in the rest already), then the head as always
        base = turn_head(age, t, nod); plain = la.premul(la.key(age, 'S')); q = turn_head_of(age, clip, plain, arm, deg, before); d = (np.abs(q - plain).max(2) > .02)[..., None]; return base + q * d * (1 - base[..., 3:])
    if age not in _P: P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte"); S = la.premul(la.key(age, 'S')); _P[age] = (P, S, P.place(S))
    P, S, (v, ox, oy, turn) = _P[age]; return P.put(S, S, t, off=(ox, oy), turn=turn, cut=people.C[age].get('wrap', {}).get('S'), nod=nod, arm=arm, deg=deg, before=before)[0]
def turn_head_of(age, clip, S, arm, deg, before):
    if (age, clip) not in _P: _P[age, clip] = people.Person(age, f'{MAT}/{clip}/matte')
    P = _P[age, clip]; q = P.put(S, S, 0, arm, off=turn_offset(age), deg=deg, before=before)[0]; q[:, :430] = S[:, :430]; q[:240, :455] = S[:240, :455]; return q
def turn_offset(age): v, ox, oy, turn = _P[age][2]; return ox, oy
TOP_T = dict(middle=[(270, 410), (272, 403), (277, 398.5), (279, 388), (283, 384), (290, 382.6), (296, 384.2), (308, 388.7), (330, 398.2), (344, 405.2), (352, 409.2), (358, 415), (361, 422)],
             old=[(240, 472), (243, 464), (247, 458), (247.5, 448), (250, 443), (255, 440.3), (262, 441.8), (280, 447), (300, 453.5), (320, 460.9), (329, 465), (333, 472)])
def seated(age, t=None, h=None, clip=None, nod=0, dy=0, lift=0, rot=None):
    """The seated rest with a head: the wave clip's at time t, or the head of a clip's picture h where F's head would be, turned as his neck is turned there."""
    if (age, 'T') not in _P: P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte"); T = la.premul(la.key(age, 'T')); _P[age, 'T'] = (P, T, P.place(T))
    P, T, (v, ox, oy, turn) = _P[age, 'T']
    if h is None: return P.put(T, T, t, off=(ox, oy), turn=turn, cut=people.C[age].get('wrap', {}).get('T'), nod=nod)[0]
    turn_head(age, 36); sx, sy = turn_offset(age); st = _P[age][2][3]; n = np.array(people.C[age]['neck'], float)
    q, fx, ft = bare_head(la.sample(clip, h)); u, gx, gt = bare_head(np.asarray(la.premul(np.asarray(la.Image.open(os.path.join(HERE, '..', 'keys', f'{age}-face.webp')).convert('RGBA')))))
    q = la.shift(q, gx - fx, gt - ft + lift); q = H.spin(q, (turn - st if rot is None else rot) + nod, n + (sx, sy)); q = la.shift(q, ox - sx, oy - sy + dy)
    L = np.array(people.C[age]['wrap']['T'] if age == 'child' else TOP_T[age], float)
    yt = np.interp(la.GX, L[:, 0], L[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; r = T * below; return q * (1 - below) * (1 - r[..., 3:]) + r
def feet(p):
    """The middle of what stands on the ground (the shoes; a cane's thin tip does not count)."""
    b = int(round(la.bottom(p))); col = (p[b - 16:b + 1, :, 3] > .5).sum(0) > 0; x = np.nonzero(col)[0]; runs = [r for r in np.split(x, np.nonzero(np.diff(x) > 3)[0] + 1) if len(r) > 16]; return (runs[0][0] + runs[-1][-1]) / 2 if runs else None
HERE = os.path.dirname(os.path.abspath(__file__))
TOP = dict(middle=[(337, 198), (341, 186), (344, 176), (346, 171.5), (350, 169.6), (356, 169.8), (363, 172), (380, 178.7), (398, 185.2), (409, 189.7), (413, 195), (415, 203)],    # the upper edge of the scarf in the standing rest
           old=[(322, 228), (325, 208), (328, 203.5), (332, 202), (338, 202.6), (350, 205.8), (370, 209.6), (389, 213), (399, 214.6), (403, 219), (406, 226)])
def bare_head(p):
    """The head alone (no scarf, no hand beside it), the middle of its hair and its top."""
    q = H.rgb(p); a = p[..., 3] > .5; t = int(np.nonzero(a[:, 250:480].sum(1) > 12)[0][0]); xs = np.nonzero(a[t + 25:t + 45, 250:480].sum(0) > 10)[0] + 250; runs = np.split(xs, np.nonzero(np.diff(xs) > 6)[0] + 1); r = max(runs, key=len); cx = (r[0] + r[-1]) / 2
    red = (p[..., 3] > .2) & (q[..., 0] > .35) & (q[..., 1] < .45) & (q[..., 2] < .47) & (q[..., 0] - q[..., 1] > .2) & (q[..., 2] > q[..., 1] - .05) & (la.GY > t + 98); n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(red.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)))
    big = [j for j in range(1, n) if st[j, 4] > 250 and st[j, 1] + st[j, 3] > t + 140]; o = p * ~(cv2.dilate(np.isin(lab, big).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0)[..., None]; o[:, :max(0, int(cx) - 72)] = 0; o[:, int(cx) + 72:] = 0; o[t + 135:] = 0
    n, lab, st, _ = cv2.connectedComponentsWithStats((o[..., 3] > .02).astype(np.uint8)); return o * (lab == 1 + int(np.argmax(st[1:, 4])))[..., None], cx, t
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
def other_head(A, clip, p, t, info, k, plain=None, age=None, at=(0, 0)):
    """p with the head of the clip's picture at time t, cut through the scarf and laid on by it. plain: p without a raised arm, which must not be cut."""
    hd = la.sample(clip, t); ref = p if plain is None else plain
    if plain is not None:                                    # over the standing rest: his own scarf stays whole, the head sits where F's head sits, its chin in the scarf
        q, fx, ft = bare_head(hd); u, gx, gt = bare_head(np.asarray(la.premul(np.asarray(la.Image.open(os.path.join(HERE, '..', 'keys', f'{age}-face.webp')).convert('RGBA')))))
        q = la.shift(q, gx - fx + at[0], gt - ft + at[1]); L = np.array(TOP[age], float); yt = np.interp(la.GX, L[:, 0], L[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]
        arm = p * ~((np.abs(p - plain).max(2) < .02))[..., None]; r = plain * below; o = q * (1 - below) * (1 - r[..., 3:]) + r; return o + arm * (1 - o[..., 3:])
    x0, y0, x1, y1 = A['neck'](ref); u0, v0, u1, v1 = A['neck'](hd); hd = la.shift(hd, x1 - u1, y0 - v0); dx, dy, e = H.align(hd, ref, (x0, y0, x1, y1)); hd = la.shift(hd, dx, dy); info.append((k, 'neck', round(e, 3)))
    if plain is not None: hd[:, x1 + 32:] = 0; arm = p * ~((np.abs(p - plain).max(2) < .02))[..., None]; o = H.join(hd, plain, A['cut'](x0, y0, x1, y1)); return o + arm * (1 - o[..., 3:])
    return H.join(hd, p, A['cut'](x0, y0, x1, y1))
def build(name):
    age = name.split('-')[0]; A = ACTS[name]; clip = phase.load_clip(age, f'{MAT}/{A["clip"]}/matte'); fr, foot, info = [], [], []; wt = look.walk_travel(age); ends = A['ends']; last_ref = None
    for k, s in enumerate(A['frames']):
        if s in ('key', 'face'): fr.append(la.key(age, ends[0 if k == 0 else 1]) if s == 'key' else np.asarray(la.Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'keys', f'{age}-face.webp')).convert('RGBA'))); foot.append(A.get('first', .8 * wt[0]) if k == 0 and ends[0] == 'W' else 0); continue
        if 'seat' in s: fr.append(seated(age, s['seat'])); foot.append(0); continue
        if 'laugh' in s: fr.append(seated(age, h=s['laugh'], clip=clip, nod=s.get('nod', 0), dy=s.get('dy', 0), lift=s.get('lift', A.get('lift', 0)), rot=s.get('rot', A.get('rot')))); foot.append(0); continue
        if 'walk' in s: p = la.premul(la.walk(age, s['walk']))
        elif 'f' in s: 
            p = turn_head(age, s['f'], s.get('nod', 0) if 'h' not in s else 0, s.get('arm'), s.get('deg', 0), s['deg'] + 2 * s['wrist'] if 'wrist' in s else s.get('before', 0), s.get('armclip'))
            if 'h' in s: p = other_head(A, clip, p, s['h'], info, k, turn_head(age, s['f']), age, s.get('at', (0, 0)))
            if 'h' in s and s.get('nod'): x0, y0, x1, y1 = A['neck'](p); p = bend.turn(p, ((x0 + x1) / 2, y0), (0, -1), s['nod'], (0, 18))
        else:
            p = la.sample(clip, s['b'])
            if 'h' in s: p = other_head(A, clip, p, s['h'], info, k)
            if s.get('nod'): x0, y0, x1, y1 = A['neck'](p); p = bend.turn(p, ((x0 + x1) / 2, y0), (0, -1), s['nod'], (0, 18))
            if A.get('notie'):                               # the model gave him a shirt and a tie under the coat; nobody drew them: the coat's own shade there
                q = H.rgb(p); m = (cv2.erode((p[..., 3] > .9).astype(np.uint8), np.ones((9, 9), np.uint8)) > 0) & (q[..., 2] > q[..., 0] * .86) & (la.GY < G - 440) & (la.GY > G - 590); m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)); wr = np.nonzero(H.wrap(p, 560))[0]; m[:int(np.percentile(wr, 60))] = 0
                m = cv2.GaussianBlur(cv2.dilate(m, np.ones((3, 3), np.uint8)).astype(np.float32), (0, 0), .7)[..., None]; p = p * (1 - m) + np.array([.85, .63, .24, 1], np.float32) * m
            g = la.bottom(p); up = s.get('up', 0); shift_x = s.get('dx', 0)
            if s.get('fix'):                                 # the planted shoes stay on one spot
                fx = feet(p); last_ref = last_ref if last_ref is not None and s['fix'] != 'new' else (A.get('spot') or fx); shift_x += last_ref - fx
            p = la.shift(p, shift_x, G + A.get('sole', .5) - up - g); p = stand_down(p) if A.get('cane') else p
        p = shrug(p, s.get('shrug', 0)); fr.append(p); foot.append(s['px'] if 'px' in s else s.get('road', 0) * wt[k % len(wt)])
    N = len(fr) - 1
    for a, b, n in A.get('join', []):                        # a cut between two times of the clip, or clip and rest: the small way between the two pictures is given out over n pictures
        f = la.flow(la.premul(fr[a]) if fr[a].dtype == np.uint8 else fr[a], la.premul(fr[b]) if fr[b].dtype == np.uint8 else fr[b], 4.0, 31)
        for j in range(n): w = 1 - (j + 1) / (n + 1); i = a - j; fr[i] = la.warp(fr[i], f, w * w * (3 - 2 * w))
    fr = [f if f.dtype == np.uint8 else la.straight(f) for f in fr]; fr[0], fr[-1] = la.key(age, ends[0]), la.key(age, ends[1])
    la.soft_ends(fr, first=ends[0] != 'W')
    if ends[0] == 'W': print(name, 'planted shoe goes back', [look.travel(la.premul(fr[i]), la.premul(fr[i + 1])) for i in range(9)], 'walk', wt[:4])
    st = [round(la.resid(la.premul(fr[i]), la.premul(fr[i + 1])), 1) for i in range(N)]
    top = G - min(int(np.nonzero((f[..., 3] > 128).any(1))[0][0]) for f in fr); stand = G - int(np.nonzero((la.key(age, 'T' if ends == 'TT' else 'S')[..., 3] > 128).any(1))[0][0])
    print(name, 'steps', st, 'height', round(top / stand, 2), info[:4])
    la.save_pack(f'{OUT}/{name}', fr, dict(action=name, age=age, **{'from': ends[0], 'to': ends[1]}, source=f'clips/{A["clip"]}.mp4', pictures=[({k: v for k, v in s.items()} if isinstance(s, dict) else s) for s in A['frames']], footTravelPxPerFrame=[round(x, 2) for x in foot[:-1]]))
if __name__ == '__main__':
    for n in sys.argv[3:]: build(n)
