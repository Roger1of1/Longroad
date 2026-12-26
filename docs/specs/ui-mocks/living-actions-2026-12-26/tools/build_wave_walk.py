#!/usr/bin/env python3
"""middle-wave-walk and old-wave-walk (W to W): build_wave_walk.py AGE MATTE_DIR OUT_DIR
The walk loop runs on untouched under it all (legs, coat, near arm, cane, the scarf's tail); the turned head and the waving far arm come from the clip, each
with its own times (they are separate pieces of paint, so the head can keep a closed smile while the arm goes on). The forearm is waved about the elbow by bend.py."""
import os, sys
import cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, phase, bend, head_and_arm as H
AGE, MAT, OUT = sys.argv[1:4]
C = dict(
 middle=dict(clip='middle-wave-walk-1', n=30, box=(330, 196, 415, 262), cut=(343, 187, 411, 209), arm=(60, 505, 415, 250), side=(-34, -13), joint=(478, 290), wrist=(494, 212), axis=(.12, -1), neck=(378, 190),
   head={0: 0, 1: 13, 2: 16, 3: 18, 4: 21, 5: 24, 6: 26.4, 7: 28.8, 19: 58, 20: 60.4, 21: 62.6, 22: 65, 23: 67.4, 24: 69.8, 25: 72, 26: 74.4, 29: 82, 30: 90},
   armT={4: 22, 5: 24.2, 6: 26.6, 7: 29, 8: 31.4, 9: 34, 20: 58, 21: 60.6, 22: 63, 23: 65.4, 24: 67.8, 25: 70},
   wave={9: 5, 10: 13, 11: 15, 12: 6, 13: -7, 14: -10, 15: -2, 16: 10, 17: 15, 18: 8, 19: -4, 20: -2}, nod={11: 1.5, 12: 3.5, 13: 4, 14: 2.5, 15: .8},
   # the far hand that swings out in front, away while that arm is up: drawn frame of the loop -> rows and front line
   front={0: (386, 520, 427.5, 446), 21: (386, 520, 426, 444), 24: (386, 520, 425.5, 443), 27: (386, 520, 426.5, 445)}, up=(4, 25),
   back={9: [(325, 312), (327, 330), (330, 345), (332.5, 362), (333.4, 382), (326.4, 404.5), (320, 426), (316.4, 441)],
         12: [(327.5, 315), (332, 343), (334.7, 363.6), (334.7, 384), (325.6, 410), (318.4, 432), (313, 453)],
         15: [(329, 317), (334, 348), (336.7, 363), (336.7, 381), (329.5, 404.5), (323, 424.5), (320.4, 434.5)]}, out={24: [(426, 366), (441, 366), (441, 386), (426, 386)], 27: [(426.6, 366), (442, 366), (442, 386), (426.6, 386)], 0: [(428, 366), (442, 366), (442, 386), (429.5, 396), (431.3, 415), (434.3, 445), (445, 445), (445, 380), (428, 380)]}, armcut={25: [(425, 424), (435, 424), (436.5, 432), (443.5, 456), (452, 468), (475, 472), (475, 520), (425, 520)]}),
 old=dict(clip='old-wave-walk-2', n=30, box=(318, 215, 402, 275), cut=(322, 220, 398, 238), arm=(60, 482, 400, 280), side=(-30, -8), joint=(458, 312), wrist=(470, 236), axis=(.1, -1), neck=(362, 225),
   head={0: 0, 1: 2.2, 2: 4.6, 3: 6, 4: 8, 5: 36, 22: 36, 23: 62, 24: 64, 25: 66, 26: 68, 27: 70, 28: 73, 29: 76, 30: 80},
   armT={3: 12, 4: 14, 5: 16, 6: 18, 7: 20, 8: 22, 9: 24, 22: 58, 23: 60, 24: 62, 25: 64, 26: 66, 27: 67.6},
   wave={9: 3, 10: 9, 11: 13, 12: 10, 13: 1, 14: -7, 15: -8, 16: -2, 17: 7, 18: 13, 19: 10, 20: 2, 21: -4, 22: 0}, nod={9: 1, 10: 2.5, 11: 3.5, 12: 3, 13: 1.5, 14: .5}, front={}, up=(3, 27), back={},
   out={k: [(431.5, 451), (428, 461), (423.8, 470), (421, 478), (426, 483), (430, 488), (433.5, 495), (436, 511), (462, 511), (462, 446)] for k in (30, 33)}, armcut={27: [(425, 453), (440, 454), (448, 462), (460, 475), (470, 479), (470, 492), (425, 492)]}))[AGE]
clip = phase.load_clip(AGE, MAT); L, cyc, N = la.AGES[AGE]['loop'], la.AGES[AGE]['cycle'], C['n']
at = lambda t, k: float(np.interp(k, sorted(t), [t[x] for x in sorted(t)]))
def seg_head(k):                                       # the old man's 9 to 36 and 36 to 62 are cuts between pictures, never in between
    return C['head'][k] if k in C['head'] else at(C['head'], k)
frames, rec = [], []
for k in range(N + 1):
    if k in (0, N): frames.append(la.key(AGE, 'W')); continue
    lk = 3 * k % L; l = la.premul(la.walk(AGE, lk)); hc = la.sample(clip, seg_head(k)); dx, dy, e = H.align(hc, l, C['box']); hc = la.shift(hc, dx, dy)
    body = l; arm = None; a0 = None
    if C['up'][0] <= k <= C['up'][1] and lk in C['front']: body = H.front(l, *C['front'][lk])
    if C['up'][0] <= k <= C['up'][1] and lk in C['back']: body = H.back(body, C['back'][lk])
    if C['up'][0] <= k <= C['up'][1] and lk in C['out']: body = H.cut_out(body, C['out'][lk])
    if min(C['armT']) <= k <= max(C['armT']):
        ac = la.sample(clip, at(C['armT'], k)); ax, ay, _ = H.align(ac, l, C['box']); ac = la.shift(ac, ax, ay); arm = H.far_arm(ac, body, *C['arm'])
        if arm is not None and k in C['armcut']: arm = H.cut_out(arm, C['armcut'][k])      # a corner of the clip's own near hand
        if arm is not None and k in C['wave']:
            d = C['wave'][k]; lag = -.5 * (d - C['wave'].get(k - 1, 0)); off = np.array([ax, ay])
            arm = bend.turn(arm, np.array(C['wrist']) + off, C['axis'], lag, (-8, 12)); arm = bend.turn(arm, np.array(C['joint']) + off, C['axis'], d, (4, 50), C['side'])
    h = H.far_arm(hc, body, *C['arm'])                  # the head's own picture without its arm
    if h is not None: hc = hc * (1 - np.clip(cv2.dilate(h[..., 3], np.ones((3, 3))) * 4, 0, 1))[..., None]
    hc[:, C['arm'][2] + 45:] = 0
    if k in C['nod']: hc = bend.turn(hc, C['neck'], (0, -1), C['nod'][k], (-4, 14))
    frames.append(la.straight(H.join(hc, body, C['cut'], arm))); rec.append((k, lk, round(seg_head(k), 1), round(dx, 1), round(dy, 1), round(e, 3), arm is not None))
print(rec); import look; wt = look.walk_travel(AGE)
la.save_pack(OUT, frames, dict(action=f'{AGE}-wave-walk', age=AGE, **{'from': 'W', 'to': 'W'}, cycles=N // cyc, source=f"clips/{C['clip']}.mp4 (head and far arm); everything else: the walk loop, every third drawn frame",
    headTimes=[round(seg_head(k), 1) for k in range(N + 1)], armTimes={k: round(at(C['armT'], k), 1) for k in range(min(C['armT']), max(C['armT']) + 1)}, forearmDeg=C['wave'], nodDeg=C['nod'], footTravelPxPerFrame=[wt[k % cyc] for k in range(N)]))
