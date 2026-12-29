#!/usr/bin/env python3
"""Where in the walk's cycle the clip's legs are: phase.py AGE MATTE_DIR OUT.json [HEM]
Each clip picture's part below the hem (HEM px above the ground at the pack's scale) against every drawn frame of the walk loop, the best sideways move
within 12 px found by correlation; then one steady path through the clip (dynamic programming: the phase only goes forward, 0 to 3 drawn frames a clip frame)."""
import json, os, sys
import cv2, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la
def load_clip(age, d, origin=(360.0, 1100.8)):
    s = la.PPU / la.AGES[age]['videoPx']; M = np.float32([[s, 0, la.ORIGIN[0] - origin[0] * s], [0, s, la.ORIGIN[1] - origin[1] * s]]); out = []
    for f in sorted(os.listdir(d)):
        p = la.premul(np.asarray(la.Image.open(f'{d}/{f}').convert('RGBA'))); p = cv2.GaussianBlur(p, (0, 0), 0.28 / s)
        out.append(cv2.warpAffine(p, M, (la.W, la.H), flags=cv2.INTER_LINEAR, borderValue=0))
    return out
if __name__ == '__main__':
    age, d, out = sys.argv[1:4]; hem = int(sys.argv[4]) if len(sys.argv) > 4 else 200
    clip = load_clip(age, d); L = la.AGES[age]['loop']; y0 = la.ORIGIN[1] - hem; box = (slice(y0, la.ORIGIN[1] + 8), slice(150, 600))
    g = lambda p: cv2.resize(np.dstack([p[..., :3].mean(2) + (1 - p[..., 3]), p[..., 3]])[box], None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA).astype(np.float32)
    loop = [g(la.premul(la.walk(age, k))) for k in range(L)]; C = np.zeros((len(clip), L)); X = np.zeros((len(clip), L))
    for i, c in enumerate(clip):
        q = cv2.copyMakeBorder(g(c), 0, 0, 6, 6, cv2.BORDER_REPLICATE)
        for k, l in enumerate(loop):
            r = cv2.matchTemplate(q, l, cv2.TM_SQDIFF)[0]; j = int(np.argmin(r)); C[i, k] = r[j] / l.size; X[i, k] = (j - 6) * 2
    n = len(clip); D = np.full((n, L), 1e9); B = np.zeros((n, L), int); D[0] = C[0]
    for i in range(1, n):
        for k in range(L):
            c = [D[i - 1, (k - s) % L] + (0.0004 if s in (0, 3) else 0) for s in range(4)]; s = int(np.argmin(c)); D[i, k] = c[s] + C[i, k]; B[i, k] = s
    k = int(np.argmin(D[-1])); ph = [k]
    for i in range(n - 1, 0, -1): s = B[i, k]; k = (k - s) % L; ph.append(ph[-1] - s)
    ph = ph[::-1]; o = ph[0] - (ph[0] % L if ph[0] % L < L / 2 else ph[0] % L - L); ph = [int(p - o) for p in ph]
    rec = dict(phase=ph, cost=[round(float(C[i, p % L]), 4) for i, p in enumerate(ph)], shiftPx=[int(X[i, p % L]) for i, p in enumerate(ph)], groundPx=[round(la.bottom(c) - la.ORIGIN[1], 1) for c in clip])
    json.dump(rec, open(out, 'w')); print(rec)
