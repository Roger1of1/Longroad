#!/usr/bin/env python3
"""child-wave-walk (W to W, three cycles of the walk): build_child_wave_walk.py MATTE_DIR OUT_DIR
Legs: the walk loop's own drawings, frame for frame, so his step, his pace and his ground are the walk's. Body, head and arms: clip child-wave-walk-1, its
picture 88 (where Veo met the key again; what follows is another step). The clip lifts the hand but hardly waves it: the forearm is waved here, about the elbow."""
import os, sys
import cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, phase, bend, child_walk_parts as P
MAT, OUT = sys.argv[1:3]; N = 30; END = 88
clip = phase.load_clip('child', MAT); s3 = lambda v, n: np.convolve(np.pad(v, n, mode='edge'), np.ones(2 * n + 1) / (2 * n + 1), 'valid')
T = np.interp(np.arange(N + 1), [0, 10, 20, 30], [0, 29.3, 57.5, END])
hx = s3(np.median(np.lib.stride_tricks.sliding_window_view(np.pad([P.hem(c)[0] for c in clip[:END + 1]], 4, mode='edge'), 9), 1), 3)
WAVE = {7: 2, 8: 12, 9: 21, 10: 15, 11: -1, 12: -8, 13: 0, 14: 15, 15: 22, 16: 15, 17: -1, 18: -8, 19: 0, 20: 14, 21: 18, 22: 9, 23: 0}
frames, rec = [], []
for k in range(N + 1):
    if k in (0, N): frames.append(la.key('child', 'W')); continue
    p = la.sample(clip, T[k]); d = WAVE.get(k, 0); lag = -0.45 * (d - WAVE.get(k - 1, 0))
    if k in WAVE:
        hand = p[:330, 462:, 3] > .5; dy = float(np.nonzero(hand.any(1))[0][0]) - 178; e = np.array([481., 312. + dy]); ax = (.18, -1)
        arm = p.copy(); arm[:, :447] = 0; arm[int(e[1]) + 32:] = 0
        _, lab, st, _ = cv2.connectedComponentsWithStats((arm[..., 3] > .02).astype(np.uint8)); arm[lab != 1 + int(np.argmax(st[1:, 4]))] = 0; rest = p - arm    # the arm alone, no hair
        arm = bend.turn(arm, e + np.array([17., -80.]), ax, lag, (-6, 14)); arm = bend.turn(arm, e, ax, d, (4, 52)); p = rest + arm
    h1 = P.hem(la.premul(la.walk('child', 3 * k))); h0 = P.hem(p); w = min(1, k / 3, (N - k) / 3)
    dx = (361.5 - np.interp(T[k], np.arange(END + 1), hx)) * w; dyh = (h1[1] - h0[1]) * w
    u = la.shift(P.upper(p), dx, dyh); lk = 3 * k % 30; L_ = P.legs('child', lk); f = P.over(u, P.fit(L_, u, lk, {29: (417., 537.)}.get(k))); frames.append(la.straight(f)); rec.append((k, float(round(dx, 1)), float(round(dyh, 1))))
print(rec); import look; wt = look.walk_travel('child')
la.save_pack(OUT, frames, dict(action='child-wave-walk', age='child', **{'from': 'W', 'to': 'W'}, cycles=3, source='clips/child-wave-walk-1.mp4, pictures 0 to 88; legs: drawn-frames/walk, every third frame',
    sourceTimes=[round(float(t), 2) for t in T], forearmDeg=WAVE, footTravelPxPerFrame=[wt[k % 10] for k in range(N)]))
