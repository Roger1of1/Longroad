"""Residual of each source frame of a matted clip against a canonical pack picture, in the round-2 stage layout.
    r2_resid.py MATTE_DIR KEYS.json mid|old PNG OX OY LO HI"""
import sys, os, json, numpy as np, cv2
from PIL import Image
d, kj, fig, png, ox, oy, lo, hi = sys.argv[1:9]
keys = json.load(open(kj)); S0 = np.array(keys['middle-stand' if fig == 'mid' else 'old-stand']['videoOrigin'])
s = 0.48 / (0.62 if fig == 'mid' else 0.70); CW, CH = int(720 * s) + 40, int(1280 * s) + 40; O = S0 * s + 20
fs = sorted(os.listdir(d))
def pm(m): m = m.astype(np.float32) / 255; return np.dstack([m[..., :3] * m[..., 3:], m[..., 3]])
def grey(p): return np.clip((p[..., :3].mean(2) + (1 - p[..., 3])) * 255, 0, 255)
c = pm(np.asarray(Image.open(png).convert('RGBA')))
C = cv2.warpAffine(c, np.float32([[1, 0, O[0] - float(ox)], [0, 1, O[1] - float(oy)]]), (CW, CH))
for i in range(int(lo), int(hi) + 1):
    m = pm(np.asarray(Image.open(os.path.join(d, fs[i])).convert('RGBA')))
    x = cv2.warpAffine(m, np.float32([[s, 0, O[0] - S0[0] * s], [0, s, O[1] - S0[1] * s]]), (CW, CH), flags=cv2.INTER_AREA)
    u = (x[..., 3] > 0.05) | (C[..., 3] > 0.05)
    print(i, round(float(np.abs(grey(x) - grey(C))[u].mean()), 2), end='  ')
print()
