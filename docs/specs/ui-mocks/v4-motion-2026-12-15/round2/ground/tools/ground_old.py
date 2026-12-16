"""The older man seated (seat A): the cane lying in front of him lifted to his ground, then every frame re-stood on his
body, so he never rises as the cane lands.
    ground_old.py OUT_DIR SRC [SRC ...]     (each SRC a PNG, or a folder of frame-*.png with build.json)
Per frame:
- the free cane: the ink not connected to his body (8-connected, alpha > 0.08), lying below him; the body's bottom: the
  lowest ink (alpha >= 0.5) of his trousers and shoes (his seat and feet), away from wood and skin (a cane in his hand);
- the cane on the floor (lying free, or still in his hand) is lifted by exactly the frame's move down below, so it
  stays on the ground line, drawn in front of him; off the floor it is not lifted (the lift smoothed over 1.5 frames);
- the frame is moved down so the body's bottom is on the ground line (originPx y - 1), the moves smoothed over time
  (Gaussian, 3 frames); nothing is kept more than 2 px under the ground line (while his hand holds the cane on
  the floor his arm reaches below his seat: how far is recorded per frame, inkBelowGroundPx).
Writes OUT_DIR (same names) and ground.json."""
import sys, os, json, shutil, numpy as np, cv2
from PIL import Image
def load(p): return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255
def analyse(a):
    al = a[..., 3]; ink = al >= 0.5
    n, lab, st, _ = cv2.connectedComponentsWithStats((al > 0.08).astype(np.uint8), connectivity=8)
    main = 1 + np.argmax(st[1:, 4]); body = lab == main
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    wood = (r > 140 / 255) & (g - b > 30 / 255) & (r - b > 60 / 255) & (r < 215 / 255)
    skin = (r > 220 / 255) & (g > 180 / 255) & (b > 140 / 255)
    excl = cv2.dilate((wood | skin).astype(np.uint8), np.ones((15, 15), np.uint8)) > 0   # the cane with its outline, a hand
    dark = ((r + g + b) < 400 / 255) & (g - b < 28 / 255)                          # trousers and shoes: his seat and feet
    woodwide = cv2.dilate(wood.astype(np.uint8), np.ones((9, 41), np.uint8)) > 0     # the whole cane, its grey tip included
    bm = ink & body & dark & ~excl & ~woodwide
    bb = float(np.where(bm.any(1))[0].max()) if bm.any() else float(np.where(ink.any(1))[0].max())
    others = [k for k in range(1, n) if k != main and st[k, 4] > 30]
    cane = np.isin(lab, others) & (al > 0.0)
    free = False; cb = None
    if cane.any():
        ys, xs = np.where(cane & ink)
        if len(ys) and xs.max() - xs.min() > 100: cb = float(ys.max()); free = cb > bb + 3
    # the cane while it is held: only in the band it lies in on the floor (30 px above its lowest wood), its wood
    # widened by 2 px (the outline) and its grey tip just left of the wood; never the hand
    wy0 = np.where((wood & ink).any(1))[0]; held = np.zeros_like(wood)
    if len(wy0):
        band = np.zeros_like(wood); band[max(0, wy0.max() - 30):wy0.max() + 3] = True
        wb = wood & band; held = (cv2.dilate(wb.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0) & band & (al > 0)
        xs = np.where(wb.any(0))[0]
        if len(xs):
            grey = (np.max(a[..., :3], 2) - np.min(a[..., :3], 2) < 25 / 255) & ((r + g + b) < 450 / 255) & (al > 0)
            tip = np.zeros_like(wood); tip[:, max(0, xs.min() - 22):xs.min() + 2] = True
            held |= cv2.dilate((grey & tip & band).astype(np.uint8), np.ones((3, 3), np.uint8)).astype(bool) & band & (al > 0)
        held &= ~(cv2.dilate(skin.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0)
    wy = np.where((wood & ink).any(1))[0]
    woodBottom = float(wy.max()) if len(wy) else None
    return dict(bodyBottom=bb, caneBottom=cb, free=bool(free), cane=cane if free else held, woodBottom=woodBottom)
def lift(a, cane, c):
    pm = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]]); H, W = a.shape[:2]
    m = cv2.dilate(cane.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)[..., None]
    cl = cv2.warpAffine(pm * m, np.float32([[1, 0, 0], [0, 1, -c]]), (W, H), flags=cv2.INTER_LINEAR, borderValue=0)
    rest = pm * (1 - m)
    return cl + rest * (1 - cl[..., 3:])
def shift(pm, dy):
    H, W = pm.shape[:2]
    return cv2.warpAffine(pm, np.float32([[1, 0, 0], [0, 1, dy]]), (W, H), flags=cv2.INTER_LINEAR, borderValue=0)
def save(pm, p):
    al = pm[..., 3:]; rgb = np.where(al > 1e-4, pm[..., :3] / np.maximum(al, 1e-4), 0)
    Image.fromarray(np.clip(np.dstack([rgb, al]) * 255 + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(p)
def one(a, gy, c=None, dy=None):
    A = analyse(a); gap = (A['caneBottom'] - A['bodyBottom']) if A['free'] else 0.0
    c = gap if c is None else c
    pm = lift(a, A['cane'], c) if c > 0 else np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    dy = (gy - A['bodyBottom']) if dy is None else dy
    return shift(pm, dy) if abs(dy) > 1e-6 else pm, A, gap, dy
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); rep = {}
    for src in sys.argv[2:]:
        if not os.path.isdir(src):
            oy = 489.0                                                       # the rest's origin (round2/rest-old-seat)
            a = load(src); A = analyse(a); gap = A['caneBottom'] - A['bodyBottom'] if A['free'] else 0.0
            dy = float(round(oy - 1 - A['bodyBottom']))                      # a whole pixel: the rest moves exactly
            pm, A, gap, dy = one(a, oy - 1, c=gap, dy=dy); save(pm, os.path.join(out, os.path.basename(src)))
            rep[os.path.basename(src)] = dict(bodyBottom=A['bodyBottom'], caneBottom=A['caneBottom'], lift=gap, moveDown=dy); continue
        b = json.load(open(os.path.join(src, 'build.json'))); gy = b['originPx'][1] - 1
        fs = sorted(f for f in os.listdir(src) if f.startswith('frame-')); od = os.path.join(out, os.path.basename(src.rstrip('/'))); os.makedirs(od, exist_ok=True)
        As = [analyse(load(os.path.join(src, f))) for f in fs]; N = len(fs)
        free = np.array([A['free'] for A in As]); gaps = np.array([(A['caneBottom'] - A['bodyBottom']) if A['free'] else 0.0 for A in As])
        bbs = np.array([A['bodyBottom'] for A in As])
        dys = gy - bbs
        k3 = np.exp(-0.5 * (np.arange(-8, 9) / 3.0) ** 2); k3 /= k3.sum()
        dys = np.convolve(np.pad(dys, 8, mode='edge'), k3, 'valid')         # his landing spread over a few frames
        dys[0] = gy - bbs[0]; dys[-1] = gy - bbs[-1]
        kk = np.exp(-0.5 * (np.arange(-4, 5) / 1.5) ** 2); kk /= kk.sum()
        dys[np.abs(dys) < 0.5] = 0.0
        # the cane on the floor (its wood reaching the frame's ground row) is lifted by the frame's own move down, so it
        # stays on the ground line whether it lies free or is still in his hand; off the floor it is not lifted
        onfloor = np.array([(A['woodBottom'] is not None and A['woodBottom'] >= gy - 4) for A in As], np.float32)
        lifts = np.convolve(np.pad(onfloor * dys, 4, mode='edge'), kk, 'valid')
        lifts[0] = onfloor[0] * dys[0]; lifts[-1] = onfloor[-1] * dys[-1]
        free = onfloor
        recs = []
        for f, A, c, dy in zip(fs, As, lifts, dys):
            a = load(os.path.join(src, f))
            if c < 0.05 and dy == 0: shutil.copy(os.path.join(src, f), os.path.join(od, f)); recs.append((0.0, 0.0, 0.0)); continue
            pm = lift(a, A['cane'], float(c)) if c >= 0.05 else np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
            o = shift(pm, float(dy)) if dy else pm
            below = np.where((o[int(gy) + 3:, :, 3] > 0.5).any(1))[0]
            depth = float(below.max() + 3) if len(below) else 0.0        # how far ink reached under the ground line
            o[int(gy) + 3:] = 0                                          # nothing under the ground (2 px of antialiasing kept)
            save(o, os.path.join(od, f)); recs.append((round(float(c), 2), round(float(dy), 2), depth))
        for x in os.listdir(src):
            if x.endswith('.json'): shutil.copy(os.path.join(src, x), os.path.join(od, x))
        rep[os.path.basename(src.rstrip('/'))] = dict(free=[int(x) for x in free], lift=[r[0] for r in recs], moveDown=[r[1] for r in recs], inkBelowGroundPx=[r[2] for r in recs],
                                                       bodyBottom=[round(float(x), 1) for x in bbs])
    json.dump(rep, open(os.path.join(out, 'ground.json'), 'w')); print(json.dumps({k: {kk: (vv if not isinstance(vv, list) else '...') for kk, vv in v.items()} for k, v in rep.items()}))
