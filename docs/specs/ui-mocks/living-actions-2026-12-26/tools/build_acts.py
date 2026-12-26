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
def turn_head(age, t, nod=0):
    if age not in _P: P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte"); S = la.premul(la.key(age, 'S')); _P[age] = (P, S, P.place(S))
    P, S, (v, ox, oy, turn) = _P[age]; return P.put(S, S, t, off=(ox, oy), turn=turn, cut=people.C[age].get('wrap', {}).get('S'), nod=nod)[0]
def feet(p):
    """The middle of what stands on the ground (the shoes; a cane's thin tip does not count)."""
    b = int(round(la.bottom(p))); col = (p[b - 16:b + 1, :, 3] > .5).sum(0) > 0; x = np.nonzero(col)[0]; runs = [r for r in np.split(x, np.nonzero(np.diff(x) > 3)[0] + 1) if len(r) > 16]; return (runs[0][0] + runs[-1][-1]) / 2 if runs else None
def build(name):
    age = name.split('-')[0]; A = ACTS[name]; clip = phase.load_clip(age, f'{MAT}/{A["clip"]}/matte'); fr, foot, info = [], [], []; wt = look.walk_travel(age); ends = A['ends']; last_ref = None
    for k, s in enumerate(A['frames']):
        if s in ('key', 'face'): fr.append(la.key(age, ends[0 if k == 0 else 1]) if s == 'key' else np.asarray(la.Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'keys', f'{age}-face.webp')).convert('RGBA'))); foot.append(.8 * wt[0] if k == 0 and ends[0] == 'W' else 0); continue
        if 'walk' in s: p = la.premul(la.walk(age, s['walk']))
        elif 'f' in s: p = turn_head(age, s['f'], s.get('nod', 0))
        else:
            p = la.sample(clip, s['b'])
            if 'h' in s:
                hd = la.sample(clip, s['h']); x0, y0, x1, y1 = A['neck'](clip, s['b']); dx, dy, e = H.align(hd, p, (x0, y0, x1, y1)); hd = la.shift(hd, dx, dy); xa, ya, xb, yb = A['cut'](x0, y0, x1, y1)
                p = H.join(hd, p, (xa, ya, xb, yb)); info.append((k, 'neck', round(e, 3)))
            if s.get('nod'): x0, y0, x1, y1 = A['neck'](clip, s['b']); p = bend.turn(p, ((x0 + x1) / 2, y0), (0, -1), s['nod'], (0, 18))
            g = la.bottom(p); up = s.get('up', 0); shift_x = s.get('dx', 0)
            if s.get('fix'):                                 # the planted shoes stay on one spot
                fx = feet(p); last_ref = last_ref if last_ref is not None and s['fix'] != 'new' else (A.get('spot') or fx); shift_x += last_ref - fx
            p = la.shift(p, shift_x, G + A.get('sole', .5) - up - g)
        fr.append(p); foot.append(s.get('road', 0) * wt[k % len(wt)])
    N = len(fr) - 1
    for a, b, n in A.get('join', []):                        # a cut between two times of the clip, or clip and rest: the small way between the two pictures is given out over n pictures
        f = la.flow(la.premul(fr[a]) if fr[a].dtype == np.uint8 else fr[a], la.premul(fr[b]) if fr[b].dtype == np.uint8 else fr[b], 4.0, 31)
        for j in range(n): w = 1 - (j + 1) / (n + 1); i = a - j; fr[i] = la.warp(fr[i], f, w * w * (3 - 2 * w))
    fr = [f if f.dtype == np.uint8 else la.straight(f) for f in fr]; fr[0], fr[-1] = la.key(age, ends[0]), la.key(age, ends[1])
    st = [round(la.resid(la.premul(fr[i]), la.premul(fr[i + 1])), 1) for i in range(N)]
    top = G - min(int(np.nonzero((f[..., 3] > 128).any(1))[0][0]) for f in fr); stand = G - int(np.nonzero((la.key(age, 'S')[..., 3] > 128).any(1))[0][0])
    print(name, 'steps', st, 'height', round(top / stand, 2), info[:4])
    la.save_pack(f'{OUT}/{name}', fr, dict(action=name, age=age, **{'from': ends[0], 'to': ends[1]}, source=f'clips/{A["clip"]}.mp4', pictures=[({k: v for k, v in s.items()} if isinstance(s, dict) else s) for s in A['frames']], footTravelPxPerFrame=[round(x, 2) for x in foot[:-1]]))
if __name__ == '__main__':
    for n in sys.argv[3:]: build(n)
