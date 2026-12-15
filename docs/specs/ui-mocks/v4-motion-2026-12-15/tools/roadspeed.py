"""The planted foot's travel per frame, for a walk loop: the road should move at this speed so the planted foot does not slide.

    roadspeed.py LOOP_DIR [--band 6]

Per frame k (to k+1, the last to the first): the horizontal optical flow (OpenCV Farneback on the alpha-weighted grey) of the
opaque pixels within BAND px above the loop's ground line (originPx y), where only what stands on the ground is drawn: the
planted foot, and the planted cane tip. The median of that flow, negated, is the frame's travel in canvas px (positive: the
foot moves backwards, to the left, so the road moves left at that speed under a figure facing right). Frames whose band has
fewer than 20 px are filled by interpolation round the loop. Writes roadPxPerFrame (the mean), roadPxPerFrameList and
roadMethod into the loop's build.json and prints them."""
import json, os, sys
import numpy as np, cv2
from PIL import Image

d = sys.argv[1]
band = int(sys.argv[sys.argv.index('--band') + 1]) if '--band' in sys.argv else 6
b = json.load(open(os.path.join(d, 'build.json')))
gy = int(round(b['originPx'][1]))
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
A = [np.asarray(Image.open(os.path.join(d, f)).convert('RGBA')).astype(np.float32) / 255 for f in fs]
n = len(A)
def grey(a):
    g = (a[..., :3].mean(2) * a[..., 3] + (1 - a[..., 3])) * 255
    return g.astype(np.uint8)
vals = []
for k in range(n):
    a, c = A[k], A[(k + 1) % n]
    fl = cv2.calcOpticalFlowFarneback(grey(a), grey(c), None, 0.5, 3, 15, 3, 5, 1.2, 0)
    m = np.zeros(a.shape[:2], bool)
    m[max(0, gy - band):gy + 1] = True
    m &= (a[..., 3] > 0.5) & (c[..., 3] > 0.5)
    vals.append(float(-np.median(fl[..., 0][m])) if m.sum() >= 20 else np.nan)
v = np.array(vals)
if np.isnan(v).any():
    idx = np.arange(n); ok = ~np.isnan(v)
    v[~ok] = np.interp(idx[~ok], np.concatenate([idx[ok] - n, idx[ok], idx[ok] + n]), np.tile(v[ok], 3))
raw = v.copy()
# double-support frames (both feet in the band) mix the pushing-off foot with the landing one and read low or negative:
# a five-frame circular median, then any value still under 0 filled from its neighbours round the loop
v = np.array([np.median(np.take(raw, range(k - 2, k + 3), mode='wrap')) for k in range(n)])
bad = v < 0
if bad.any():
    idx = np.arange(n); ok = ~bad
    v[bad] = np.interp(idx[bad], np.concatenate([idx[ok] - n, idx[ok], idx[ok] + n]), np.tile(v[ok], 3))
b['roadPxPerFrameRaw'] = [round(float(x), 3) for x in raw]
b['roadPxPerFrame'] = round(float(v.mean()), 3)
b['roadPxPerFrameList'] = [round(float(x), 3) for x in v]
b['roadMethod'] = (f'median horizontal optical flow (Farneback) of the opaque pixels within {band} px above the ground line '
                   f'(originPx y = {gy}), frame k to k+1 round the loop, negated (roadPxPerFrameRaw); then a five-frame circular median, '
                   f'negatives filled from neighbours (roadPxPerFrameList; roadPxPerFrame its mean); canvas px at {b["pxPerUnit"]} px a unit')
json.dump(b, open(os.path.join(d, 'build.json'), 'w'), indent=1)
print(json.dumps({'roadPxPerFrame': b['roadPxPerFrame'], 'min': round(float(v.min()), 2), 'max': round(float(v.max()), 2)}))
