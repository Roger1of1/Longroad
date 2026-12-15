"""Re-place the older man's head over a walk loop's mended frames along a smooth path (round 2, item 4).
    head_path.py SRC_LOOP OUT_LOOP A B      (frames A+1..B-1 are moved; A and B are the untouched frames either side)
The head's position per frame is measured by matching frame A's head (normalised correlation, sub-pixel). Between A and B
the target horizontal path is a cubic Hermite curve through the measured positions at A and B, with the velocities measured round them
(central differences). Each moved frame's head region (above the collar, a soft-edged box) is shifted by target - measured,
colour and alpha alike; the rest of the frame is unchanged. Writes all frames to OUT_LOOP and a note in its build.json."""
import sys, os, json, shutil, numpy as np, cv2
from PIL import Image
src, dst, A, B = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
os.makedirs(dst, exist_ok=True)
fs = sorted(f for f in os.listdir(src) if f.startswith('frame-'))
def rgba(k): return np.asarray(Image.open(os.path.join(src, fs[k])).convert('RGBA')).astype(np.float32)
def g(a): return (a[..., :3].mean(2) * a[..., 3] / 255 + 255 - a[..., 3]).astype(np.float32)
ref = g(rgba(A)); TY, TX = (20, 125), (100, 215); tpl = ref[TY[0]:TY[1], TX[0]:TX[1]]
def pos(k):
    r = cv2.matchTemplate(g(rgba(k))[0:160, 70:250], tpl, cv2.TM_CCOEFF_NORMED); _, sc, _, (x, y) = cv2.minMaxLoc(r)
    sp = lambda a, b, c: 0.0 if a - 2 * b + c == 0 else 0.5 * (a - c) / (a - 2 * b + c)
    return np.array([x + sp(r[y, x - 1], r[y, x], r[y, x + 1]) + 70 - TX[0], y + sp(r[y - 1, x], r[y, x], r[y + 1, x]) - TY[0]]), sc
P = {k: pos(k)[0] for k in range(A - 2, B + 3)}
p0, p1 = P[A], P[B]; v0, v1 = (P[A + 1 if False else A] - P[A - 2]) / 2, (P[B + 2] - P[B]) / 2
n = B - A; rec = []
for f in fs: shutil.copy(os.path.join(src, f), os.path.join(dst, f))
for k in range(A + 1, B):
    t = (k - A) / n; h00, h10, h01, h11 = 2*t**3 - 3*t**2 + 1, t**3 - 2*t**2 + t, -2*t**3 + 3*t**2, t**3 - t**2
    target = h00 * p0 + h10 * n * v0 + h01 * p1 + h11 * n * v1
    target[1] = P[k][1]                       # only the horizontal path is smoothed (the step was sideways); the bob stays
    d = target - P[k]
    a = rgba(k); H, W = a.shape[:2]
    pm = np.dstack([a[..., :3] * a[..., 3:] / 255, a[..., 3]])
    moved = cv2.warpAffine(pm, np.float32([[1, 0, d[0]], [0, 1, d[1]]]), (W, H), flags=cv2.INTER_LINEAR, borderValue=0)
    m = np.zeros((H, W), np.float32); m[0:128, 80:240] = 1; m = cv2.GaussianBlur(m, (0, 0), 4)[..., None]
    o = pm * (1 - m) + moved * m; al = o[..., 3:]
    rgb = np.where(al > 0.5, o[..., :3] * 255 / np.maximum(al, 1e-3), 0)
    Image.fromarray(np.clip(np.dstack([rgb, al]) + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(os.path.join(dst, fs[k]))
    rec.append(dict(frame=k, measured=P[k].round(2).tolist(), target=target.round(2).tolist(), shift=d.round(2).tolist()))
b = json.load(open(os.path.join(src, 'build.json')))
b['loop'] = os.path.basename(dst.rstrip('/'))
b['headPath'] = dict(note='round 2: the head of the mended frames re-placed on a smooth path (head_path.py)', between=[A, B], frames=rec)
json.dump(b, open(os.path.join(dst, 'build.json'), 'w'), indent=1)
for r in rec: print(r)
