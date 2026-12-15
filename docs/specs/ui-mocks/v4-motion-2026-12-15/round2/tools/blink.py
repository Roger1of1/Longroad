"""A blink on a rest picture: only the eye changes, taken from a donor clip's own blink.
    blink.py REST.png DONOR_MATTE_DIR SCALE OPEN_IDX i1,i2,... OUT_DIR HEAD_PX
SCALE: pack px a donor video px. HEAD_PX: the figure's head height in pack px (finds the face).
The eye (the dark compact blob in the face, surrounded by skin) is found in the rest picture and in the donor's open frame
(a frame next to the blink). Each donor blink frame, moved so its open eye sits on the rest's eye, replaces the rest picture
inside a soft ellipse just round the eye (inside the glasses' rim), with the colour difference between the rest and the
donor's open frame added back (low-pass), so the skin round the eye stays the rest's. Outside the ellipse the frame is the
rest picture unchanged; alpha is the rest's. Writes OUT_DIR/frame-NN.png: frame 00 and the last frame are the rest itself."""
import sys, os, json, numpy as np, cv2
from PIL import Image
rest_p, ddir, scale, open_i, seq, out, headpx = sys.argv[1:8]
EYES = [float(v) for v in sys.argv[8].split(',')] if len(sys.argv) > 8 else None   # rest x,y,donor x,y,rx,ry (by eye, pack px)
scale = float(scale); open_i = int(open_i); seq = [int(v) for v in seq.split(',')]; HP = float(headpx)
os.makedirs(out, exist_ok=True)
fs = sorted(os.listdir(ddir))
def onwhite(a): return a[..., :3] * (a[..., 3:] / 255.0) + 255 * (1 - a[..., 3:] / 255.0)
def donor(i):
    a = np.asarray(Image.open(os.path.join(ddir, fs[i])).convert('RGBA')).astype(np.float32)
    return cv2.resize(a, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
def eye(a):
    al = a[..., 3] > 128; ys, xs = np.where(al); top = ys.min()
    band = al[top:top + int(HP)]; front = np.where(band.any(0))[0].max()
    y0, y1 = top + int(0.30 * HP), top + int(0.80 * HP); x0, x1 = front - int(0.55 * HP), front
    rgb = onwhite(a); lum = rgb.mean(2)
    sub = cv2.morphologyEx(((lum < 95) & al)[y0:y1, x0:x1].astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))   # no thin lines (rims, brows' edges)
    n, lab, st, cen = cv2.connectedComponentsWithStats(sub)
    best = None
    for k in range(1, n):
        x, y, w, h, area = st[k]
        if area < 0.0015 * HP * HP or area > 0.03 * HP * HP or h < w * 0.9: continue   # an upright oval
        if best is None or area > best[4]: best = st[k]
    x, y, w, h, area = best
    return np.array([x0 + x + w / 2, y0 + y + h / 2]), (w, h)
rest = np.asarray(Image.open(rest_p).convert('RGBA')).astype(np.float32)
D0 = donor(open_i); Ds = [donor(i) for i in seq]
if EYES:
    re, de = np.array(EYES[0:2]), np.array(EYES[2:4]); rw, rh, dw, dh = 2 * EYES[4], 2 * EYES[5], 2 * EYES[4], 2 * EYES[5]
else:
    (re, (rw, rh)), (de, (dw, dh)) = eye(rest), eye(D0)
d = re - de
# sub-pixel refinement on the eye's window (the open eye against the rest's eye)
T = 14
g = lambda a: cv2.cvtColor(np.clip(a, 0, 255).astype(np.uint8), cv2.COLOR_RGB2GRAY).astype(np.float32)
Rg = g(onwhite(np.asarray(Image.open(rest_p).convert('RGBA')).astype(np.float32)))
Dg = g(onwhite(D0))
ri, di = np.round(re).astype(int), np.round(de).astype(int)
(sx, sy), resp = cv2.phaseCorrelate(Dg[di[1]-T:di[1]+T, di[0]-T:di[0]+T], Rg[ri[1]-T:ri[1]+T, ri[0]-T:ri[0]+T], cv2.createHanningWindow((2*T, 2*T), cv2.CV_32F))
if resp > 0.2 and abs(sx) < 3 and abs(sy) < 3: d = (ri - di).astype(float) + np.array([sx, sy])
print('refine', round(sx, 2), round(sy, 2), round(resp, 2))
H, W_ = rest.shape[:2]
M = np.float32([[1, 0, d[0]], [0, 1, d[1]]])
warp = lambda a: onwhite(cv2.warpAffine(a, M, (W_, H), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE))
m = np.zeros((H, W_), np.float32)
rx, ry = (int(EYES[4]), int(EYES[5])) if EYES else (int(max(rw, dw) / 2 + 0.06 * HP), int(max(rh, dh) / 2 + 0.05 * HP))
cv2.ellipse(m, (int(round(re[0])), int(round(re[1]))), (rx, ry), 0, 0, 360, 1, -1)
m = cv2.GaussianBlur(m, (0, 0), 1.2)[..., None]
R = onwhite(rest); W0 = warp(D0)
corr = cv2.GaussianBlur(R - W0, (0, 0), 0.06 * HP)
frames = [rest]
for a in Ds:
    rgb = np.clip(R * (1 - m) + (warp(a) + corr) * m, 0, 255)
    frames.append(np.dstack([rgb, rest[..., 3]]))
frames.append(rest)
for k, f in enumerate(frames):
    Image.fromarray(f.round().astype(np.uint8), 'RGBA').save(os.path.join(out, f'frame-{k:02d}.png'))
info = dict(donorOpen=open_i, donorFrames=seq, eyeInRest=re.round(2).tolist(), eyeInDonor=de.round(2).tolist(),
            eyeSize=[int(rw), int(rh)], ellipse=[rx, ry], frames=len(frames))
print(json.dumps(info)); json.dump(info, open(os.path.join(out, 'blink.json'), 'w'))
