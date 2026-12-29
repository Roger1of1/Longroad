#!/usr/bin/env python3
"""Stage 0's free pieces, from drawings there are already:
    free_pieces.py ROUND2_DIR OUT_DIR [NAMES]
ROUND2_DIR holds middle-stop and middle-start as drawn on claude/v4-motion (30 a second, every frame).
middle-stop (W to S), middle-stand-blink (S to S, a second), middle-start (S to W), child-stretch (S to S, from sequence A)."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la
R, OUT = sys.argv[1:3]; WANT = sys.argv[3:] or ['middle-stop', 'middle-start', 'middle-stand-blink', 'child-stretch']
def pack(name, fr, ends, **info):
    fr = [f if f.dtype == np.uint8 else la.straight(f) for f in fr]; age = name.split('-')[0]
    fr[0], fr[-1] = la.key(age, ends[0]), la.key(age, ends[1])
    la.save_pack(os.path.join(OUT, name), fr, dict(action=name, age=age, **{'from': ends[0], 'to': ends[1]}, **info))
for name, ends in (('middle-stop', 'WS'), ('middle-start', 'SW')):
    if name not in WANT: continue
    d = f'{R}/{name}'; b = la.build(d); fs = la.folder(d); assert (len(fs) - 1) % 3 == 0
    road = b['roadPxPerFrameList']; ks = list(range(0, len(fs), 3))
    fr = [la.raw(fs[k], b['originPx']) for k in ks]
    if ends == 'WS': fr[1] = la.walk('middle', 3)      # drawn frame 3 mixes the walk with the clip (two trailing shoes); the walk's own frame stands there
    pack(name, fr, ends, source=f'claude/v4-motion round2/{name}, every third drawn frame, copied' + (' (frame 1: the walk loop, frame 03)' if ends == 'WS' else ''),
         sourceFrames=ks, footTravelPxPerFrame=[round(sum(road[k:k + 3]), 2) for k in ks[:-1]])
if 'middle-stand-blink' in WANT:
    d = la.A('rest-middle-stand'); b = la.build(d); S = la.key('middle', 'S'); bl = la.folder(d + '/blink')
    ks = [None] * 4 + [2, 4, 6] + [None] * 4
    pack('middle-stand-blink', [S if k is None else la.raw(bl[k], b['originPx']) for k in ks], 'SS',
         source='tools/widget-bake/drawn-ages/rest-middle-stand and its blink, copied', sourceFrames=ks, footTravelPxPerFrame=[0] * 10)
if 'child-stretch' in WANT:
    d = la.TW + '/drawn-sequences/walkStopStretch'; o = (162.0, 729.0); A0, A1 = 54, 88
    src = [la.premul(la.raw(f'{d}/frame-{k:03d}.png', o)) for k in range(A0, A1 + 1)]; S = la.premul(la.key('child', 'S'))
    ts = [0.0]                                      # 12 drawings a second; the hold overhead passes a little quicker
    while ts[-1] < A1 - A0: ts.append(ts[-1] + float(np.interp(ts[-1], [0, 12, 15, 20, 23], [1.2, 1.2, 3.0, 3.0, 1.2])))
    ts = [t * (A1 - A0) / ts[-1] for t in ts]; fr = [la.sample(src, t) for t in ts]; n = len(fr) - 1
    r = la.resid(fr[0], S), la.resid(fr[-1], S)
    la.hand_over(fr, S, 4); la.hand_over(fr, S, 4, end=True)
    pack('child-stretch', fr, 'SS', source='tools/widget-bake/drawn-sequences/walkStopStretch frames 54 to 88 (12 a second)', sourceTimes=[round(A0 + t, 2) for t in ts],
         joinResidual=[round(x, 2) for x in r], footTravelPxPerFrame=[0] * n)
