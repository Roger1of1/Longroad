"""Spread a loop's join over its last N frames: frame k (of the last N) is warped a fraction of the way towards the loop's
first frame along the optical flow from the last frame to the first (lib/build_loop.py's flow and warp, the flow smoothed
as build_walk's --flow-sigma). Usage: seam_spread.py LOOP_DIR N SIGMA   (frames rewritten in place; prints the weights)"""
import os, sys, json
import numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.join(sys.argv[4], 'lib'))
import build_loop as B
d, N, sig = sys.argv[1], int(sys.argv[2]), float(sys.argv[3])
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-')); L = len(fs)
pm = lambda i: B.load_pm(os.path.join(d, fs[i]))
first, last = pm(0), pm(L - 1)
fl = B.flow(B.gray_for_flow(last), B.gray_for_flow(first))
wgt = cv2.GaussianBlur(last[..., 3], (0, 0), 1.5) + 1e-3
fl = (cv2.GaussianBlur(fl * wgt[..., None], (0, 0), sig) / cv2.GaussianBlur(wgt, (0, 0), sig)[..., None]).astype(np.float32)
rec = []
for j in range(N):
    k = L - N + j
    w = (j + 1) / (N + 1)          # the last frame goes N/(N+1) of the way; the step into frame 0 is the rest
    o = np.clip(B.warp(pm(k), -w * fl), 0, 1)
    Image.fromarray(B.to_rgba8(o), 'RGBA').save(os.path.join(d, fs[k]), optimize=True)
    rec.append({'frame': k, 'weight': round(w, 3)})
b = os.path.join(d, 'build.json'); m = json.load(open(b)); m['seamSpread'] = {'frames': rec, 'flowSigma': sig}
json.dump(m, open(b, 'w'), indent=1); print(rec)
