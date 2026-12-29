#!/usr/bin/env python3
"""Every action that is only the head and the far arm over a body that is drawn already: build_heads.py MATTES OUT NAME...
MATTES holds one folder a clip (MATTES/child-wave-walk-1/ ...). Waves and glances on the walk (W to W), waves standing (S to S) and seated (T to T)."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, look, people
from people import at
MAT, OUT = sys.argv[1:3]
R3 = lambda *kv: dict(kv)
WALK = dict(
 child=dict(n=30, head={0: 0, 10: 29.3, 20: 57.5, 30: 88}, arm={3: 8.8, 10: 29.3, 20: 57.5, 26: 75.8},
   wave={7: 2, 8: 12, 9: 21, 10: 15, 11: -1, 12: -8, 13: 0, 14: 15, 15: 22, 16: 15, 17: -1, 18: -8, 19: 0, 20: 14, 21: 18, 22: 9, 23: 0}, nod={}, up=(3, 26), cut={}),
 middle=dict(n=30, head={0: 0, 1: 13, 2: 16, 3: 18, 4: 21, 5: 24, 6: 26.4, 7: 28.8, 19: 58, 20: 60.4, 21: 62.6, 22: 65, 23: 67.4, 24: 69.8, 25: 72, 26: 74.4, 29: 82, 30: 90},
   arm={4: 22, 5: 24.2, 6: 26.6, 7: 29, 8: 31.4, 9: 34, 19: 58, 20: 60.6, 21: 62.6, 22: 64.8, 23: 66.8, 24: 68.6}, nod={11: 1.5, 12: 3.5, 13: 4, 14: 2.5, 15: .8},
   wave={9: 5, 10: 13, 11: 15, 12: 6, 13: -7, 14: -10, 15: -2, 16: 10, 17: 15, 18: 8, 19: -2}, up=(4, 24), cut={}),
 old=dict(n=30, head={0: 0, 1: 2.2, 2: 4.6, 3: 6, 4: 8, 5: 36, 22: 36, 23: 62, 24: 64, 25: 66, 26: 68, 27: 70, 28: 73, 29: 76, 30: 80},
   arm={3: 12, 4: 14, 5: 16, 6: 18, 7: 20, 8: 22, 9: 24, 22: 58, 23: 60, 24: 62, 25: 64, 26: 66, 27: 67.6}, nod={9: 1, 10: 2.5, 11: 3.5, 12: 3, 13: 1.5, 14: .5},
   wave={9: 3, 10: 9, 11: 13, 12: 10, 13: 1, 14: -7, 15: -8, 16: -2, 17: 7, 18: 13, 19: 10, 20: 2, 21: -4, 22: 0}, up=(3, 27),
   cut={27: [(425, 453), (440, 454), (448, 462), (460, 475), (470, 479), (470, 492), (425, 492)]}))
# a look and a smile on the way: the turn, a held look with a small nod, the turn back
GLANCE = dict(child=dict(n=20, head={0: 0, 1: 5, 2: 10, 3: 13, 4: 15.6, 5: 18, 6: 21, 13: 60, 14: 65.6, 15: 68, 16: 70.5, 17: 73, 18: 78, 20: 88}, nod={8: 1.5, 9: 3.5, 10: 4, 11: 2, 12: .5}),
 middle=dict(n=20, head={0: 0, 1: 14, 2: 17, 3: 20, 4: 23, 5: 26, 6: 29, 13: 60, 14: 63, 15: 65.6, 16: 68, 17: 70.4, 18: 74, 20: 90}, nod={8: 1.5, 9: 3.5, 10: 4, 11: 2.5, 12: .8}),
 old=dict(n=30, head={0: 0, 1: 1.5, 2: 3.5, 3: 5.2, 4: 7, 5: 8, 6: 36, 20: 36, 21: 62, 22: 64, 23: 66, 24: 68, 25: 70, 26: 73, 30: 80}, nod={10: 1, 11: 2.5, 12: 3.5, 13: 3.5, 14: 2, 15: .8}))
SEAT = dict(child=(5, 24), middle=(6, 21), old=(6, 24))          # the pictures in which a seated arm is in the air: before and after it lies on the knee
STAND_ARM = {2: (8.8, 45), 3: (8.8, 15), 4: (10.2, 0), 5: (13.6, 0), 6: (17.2, 0), 24: (69.4, 0), 25: (73.4, 0), 26: (75.8, 6), 27: (75.8, 38)}      # the child's far arm on its way up and down, standing: (time, lowered by degrees)
def head_t(d, k): return d[k] if k in d else at(d, k)
def build(name):
    age, kind = name.split('-', 1); d = (WALK if kind.startswith('wave') or kind.startswith('seat-wave') else GLANCE)[age]; P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte")
    N, cyc = d['n'], la.AGES[age]['cycle']; walk = kind in ('wave-walk', 'glance'); end = 'W' if walk else 'T' if 'seat' in kind else 'S'; key = la.key(age, end); info = []; frames = []; uncut = {}
    if not walk: base = la.premul(key); v, ox, oy, turn = P.place(base); print(name, 'neck', ox, oy, 'turn', turn, 'fit', round(v, 4))
    seat = end == 'T'; bare = people.seat_without_far_arm(age) if seat else None; first, last = SEAT[age] if seat else (0, N)
    for k in range(N + 1):
        if k in (0, N): frames.append(key); continue
        arm = d.get('arm'); a = at(arm, k) if arm and min(arm) <= k <= max(arm) else None; w = d.get('wave', {}); kw = dict(deg=w.get(k, 0), before=w.get(k - 1, 0) if k in w else 0, nod=d['nod'].get(k, 0), cutarm=d.get('cut', {}).get(k) if walk else None)
        if walk: lk = 3 * k % la.AGES[age]['loop']; base = la.premul(la.walk(age, lk)); up = d.get('up'); body = P.no_far_arm(base, lk) if up and up[0] <= k <= up[1] else base; f, i = P.put(base, body, head_t(d['head'], k), a, **kw)
        elif seat:
            if not first <= k <= last: a = None
            f, i = P.put(base, bare if first <= k <= last else base, head_t(d['head'], k), a, off=(ox, oy), turn=turn, tint=(.95, 1.06, 2.2) if age == 'child' else None, cut=(people.EDGE[age, 'T'] if end == 'T' else people.C[age].get('wrap', {}).get(end)), **kw)
        else:
            if age == 'child' and k in STAND_ARM: a, kw['swing'] = STAND_ARM[k]
            f, i = P.put(base, base, head_t(d['head'], k), a, off=(ox, oy), turn=turn, cut=(people.EDGE[age, 'T'] if end == 'T' else people.C[age].get('wrap', {}).get(end)), **kw)
        uncut[k] = people.LAST; frames.append(la.straight(f)); info.append((k, i['fit'], i['arm']))
    if not walk: frames = people.finish(frames, age, end * 2, uncut=uncut)
    print(name, max(i[1] for i in info), [i[0] for i in info if i[2]]); wt = look.walk_travel(age) if walk else [0]
    la.save_pack(f'{OUT}/{name}', frames, dict(action=name, age=age, **{'from': end, 'to': end}, **(dict(cycles=N // cyc) if walk else {}), source=f"clips/{people.C[age]['clip']}.mp4 (head{' and far arm' if d.get('arm') else ''}); everything else: " + ('the walk loop, every third drawn frame' if walk else 'the rest, as it is'),
        headTimes=[round(head_t(d['head'], k), 1) for k in range(N + 1)], forearmDeg=d.get('wave', {}), nodDeg=d['nod'], footTravelPxPerFrame=[wt[k % len(wt)] for k in range(N)]))
for n in sys.argv[3:]: build(n)
