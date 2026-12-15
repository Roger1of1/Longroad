"""Open the older man's eye in transition frames where his clip closes it for too long (slowed to his walking pace, a blink
lasts most of a second): an eye-only patch from an open frame of the same transition.
    eye_patch.py DIR DONOR EX,EY FROM-TO [FROM-TO ...] [--rx 6 --ry 10]
The donor's eye area (the glasses' rim, brow and nose round EX,EY, 72 x 72 px) is found in each frame by normalised
correlation within 24 px; a frame is patched if its eye (dark pixels inside the rim) has less than 0.85 of the donor's. The
patch is the donor's inside-the-rim ellipse (RX x RY, soft edge), with the colour difference round it added back (low-pass),
so only the eye changes. Records the frames, offsets and scores in DIR/build.json ("eyePatch")."""
import sys, os, json, numpy as np, cv2
from PIL import Image
d, donor = sys.argv[1], int(sys.argv[2]); ex, ey = [float(v) for v in sys.argv[3].split(',')]
args = [x for x in sys.argv[4:] if not x.startswith('--')]
rx = float(sys.argv[sys.argv.index('--rx') + 1]) if '--rx' in sys.argv else 6; ry = float(sys.argv[sys.argv.index('--ry') + 1]) if '--ry' in sys.argv else 10
args = [x for x in args if "-" in x]
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
def load(k): return np.asarray(Image.open(os.path.join(d, fs[k])).convert('RGBA')).astype(np.float32)
def onw(a): return a[..., :3] * a[..., 3:] / 255 + 255 * (1 - a[..., 3:] / 255)
def grey(a): return onw(a).mean(2).astype(np.float32)
D = load(donor); Dg = grey(D); T = int(sys.argv[sys.argv.index("--t") + 1]) if "--t" in sys.argv else 36
tpl = Dg[int(ey) - T:int(ey) + T, int(ex) - T:int(ex) + T]
def eye_dark(g, cx, cy):
    m = np.zeros_like(g, np.uint8); cv2.ellipse(m, (int(round(cx)), int(round(cy))), (int(rx), int(ry)), 0, 0, 360, 1, -1)
    return int(((g < 90) & (m > 0)).sum())
dd = eye_dark(Dg, ex, ey)
rec = []
for rg in args:
    a, b = [int(v) for v in rg.split('-')]
    for k in range(a, b + 1):
        F = load(k); g = grey(F); S = 24
        y0, x0 = int(ey) - T - S, int(ex) - T - S
        win = g[y0:y0 + 2 * (T + S), x0:x0 + 2 * (T + S)]
        r = cv2.matchTemplate(win, tpl, cv2.TM_CCOEFF_NORMED); _, sc, _, (mx, my) = cv2.minMaxLoc(r)
        dx, dy = mx - S, my - S
        if eye_dark(g, ex + dx, ey + dy) >= 0.85 * dd: continue
        M = np.float32([[1, 0, dx], [0, 1, dy]]); H, W = g.shape
        Dw = cv2.warpAffine(onw(D), M, (W, H), borderMode=cv2.BORDER_REPLICATE)
        m = np.zeros((H, W), np.float32); cv2.ellipse(m, (int(round(ex + dx)), int(round(ey + dy))), (int(rx), int(ry)), 0, 0, 360, 1, -1)
        m = cv2.GaussianBlur(m, (0, 0), 1.0)[..., None]
        corr = cv2.GaussianBlur(onw(F) - Dw, (0, 0), 5)
        rgb = onw(F) * (1 - m) + np.clip(Dw + corr, 0, 255) * m
        al = F[..., 3:]; out = np.where(al > 0, (rgb - 255 * (1 - al / 255)) / np.maximum(al / 255, 1e-3), 0)
        Image.fromarray(np.clip(np.dstack([out, al]) + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(os.path.join(d, fs[k]))
        rec.append(dict(frame=k, dx=int(dx), dy=int(dy), match=round(float(sc), 3)))
b = json.load(open(os.path.join(d, 'build.json')))
b.setdefault('eyePatch', []).append(dict(donor=donor, eye=[ex, ey], ellipse=[rx, ry], ranges=args, frames=rec,
    note='the eye opened (eye-only patch from an open frame): slowed to his pace, the clip closes it for most of a second'))
json.dump(b, open(os.path.join(d, 'build.json'), 'w'), indent=1)
print(d, 'patched', [r['frame'] for r in rec], 'min match', min([r['match'] for r in rec]) if rec else None)
