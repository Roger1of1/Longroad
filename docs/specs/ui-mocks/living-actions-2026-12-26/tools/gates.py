#!/usr/bin/env python3
"""The countable gates of every pack: gates.py PACK_DIR... Ends byte for byte the walk's frame 00 or the rests; the lowest ink against the ground line; how far the
shoes wander while he stands (for packs from S to S, against the rest's own shoes); the highest point against his standing height; seconds; the longest stretch in which hardly
anything moves (steps under 0.6); the largest step at an end against its neighbours."""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, plant
G = la.ORIGIN[1]
for d in sys.argv[1:]:
    fr, b = la.load_pack(d); age = b['age']; e0, e1 = (fr[0] == la.key(age, b['from'])).all(), (fr[-1] == la.key(age, b['to'])).all(); pm = [la.premul(f) for f in fr]; st = [la.resid(pm[i], pm[i + 1]) for i in range(len(fr) - 1)]
    low = [round(la.bottom(p) - G, 1) for p in pm]; S = la.key(age, 'S'); stand = G - np.nonzero((S[..., 3] > 128).any(1))[0][0]; top = max(G - np.nonzero((f[..., 3] > 128).any(1))[0][0] for f in fr); run = best = 0
    for s in st: run = run + 1 if s < .6 else 0; best = max(best, run)
    r0 = st[0] / max(st[1:4]); r1 = st[-1] / max(st[-4:-1]); blue = max(int(f[f[..., 3] == 0].max(initial=0)) for f in fr)
    bad = {i: la.loose(f) for i, f in enumerate(fr) if la.loose(f)}
    cane = ''
    if age == 'old' and 'T' not in b['from'] + b['to']:       # wood (or the dark tip) in every row from under the hand to the ground, in every drawing
        def rows(p): u = plant.H.rgb(p); a = p[..., 3] > .5; w = a & (u[..., 0] - u[..., 2] > .15) & (u[..., 0] > .42) & (u[..., 0] - u[..., 1] < .34); w[:, :370] = False; return w[G - 250:G - (46 if b['from'] == 'W' else 34)].any(1).mean(), (1. if b['from'] == 'W' else a[G - 24:G - 3, 370:].any(1).mean())      # (in the walk he lifts it himself, as the walk's own drawings do)
        bad_ = [i for i, p in enumerate(pm) if min(rows(p)) < .97]; cane = f'  CANE BROKEN IN {bad_}' if bad_ else '  cane whole'
    print(f"{os.path.basename(d.rstrip('/')):20s} {b['from']}-{b['to']} ends {'exact' if e0 and e1 else 'NOT EXACT'}  {b['seconds']:.1f} s  lowest ink {min(low):+.1f}..{max(low):+.1f}  height {top / stand:.2f}  still {best / 10:.1f} s  end steps {r0:.2f} {r1:.2f}  paint under clear {blue}  loose {bad or 'none'}{cane}")
