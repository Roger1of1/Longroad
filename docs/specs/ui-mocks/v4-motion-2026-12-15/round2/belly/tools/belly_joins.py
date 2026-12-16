"""Carry the seated rest's belly change into the frames of a transition that are close to the rest, so nothing pops at the
join and the belly is not round just before or after it.
    belly_joins.py OLD_REST.png NEW_REST.png BAND.png REST_ORIGIN_X,Y SRC_DIR OUT_DIR end|start A-B
SRC_DIR: a transition (middle-sit ends on the rest: 'end'; middle-rise starts on it: 'start'). Frames A..B are changed:
- the coat's front edge is measured row by row on the old and the new rest (the first transparent pixel right of the
  coat, rows where only background lies beyond it); each frame is registered to the rest (phase correlation of alpha
  over head and torso) and its front edge is moved back by w * (old edge - new edge): one smooth horizontal displacement
  field (from 20 px inside the coat to the edge, smoothed across rows), so the edge moves and nothing fades; w eases (smoothstep) from 0 to 1 towards the rest;
- at the sit's end the last 8 frames then settle into the new rest by a flow morph (smoothstep weights) (they are within a few grey
  levels of it already; round 2's morph made the last step the largest); at the rise's start the 3 frames after the rest
  are morphed, inside the belly band only, out of the new rest. The frame at the join is the new rest exactly.
Inside the wedge the belly leaves (old rest opaque, new rest clear, +2 px) each pixel is in or out (a threshold that follows the morph's weight, 35 % to 65 %; nothing thinner than 3 px
kept), the edge antialiased by a 0.6 px blur:
the edge is a crisp line at its interpolated place and the vacated area fully transparent; nothing is half there.
Frames outside A..B are copied unchanged; canvas, origin and frame count are kept; build.json gains a 'belly' record."""
import sys, os, json, shutil, numpy as np, cv2
from PIL import Image
old_p, new_p, band_p, ro, src, out, mode, rng = sys.argv[1:9]
rox, roy = [float(v) for v in ro.split(',')]; A, B = [int(v) for v in rng.split('-')]
ld = lambda p: np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255
OLD, NEW = ld(old_p), ld(new_p); BAND = np.asarray(Image.open(band_p).convert('L')).astype(np.float32) / 255
Hr, Wr = OLD.shape[:2]
def edges(a):
    e = np.full(Hr, np.nan); gap = np.zeros(Hr)
    for y in range(160, 292):
        row = a[y, :, 3]; xs = np.where(row[190:300] < 0.5)[0]
        if len(xs) == 0: continue
        x = 190 + xs[0]; g = 0
        while x + 1 + g < Wr and g < 24 and a[y, x + 1 + g, 3] < 0.1: g += 1
        if g >= 3: e[y] = x; gap[y] = g                     # at least 3 px of background beyond the edge
    return e, gap
(eo, gap_o), (en, _) = edges(OLD), edges(NEW)
ok = ~np.isnan(eo) & ~np.isnan(en)
d = np.where(ok, eo - en, 0.0)
d = np.clip(cv2.GaussianBlur(d.reshape(-1, 1).astype(np.float32), (1, 0), 2.0).ravel(), 0, None)
eo_f = np.where(ok, eo, 0.0)
# one smooth displacement field in rest coordinates: output pixel x samples x + D; D ramps from 0 (20 px inside the coat)
# to d at the new edge, stays d past it (the old edge lands on the new one, beyond it is background), back to 0 by +24 px
D = np.zeros((Hr, Wr), np.float32); xs_ = np.arange(Wr, dtype=np.float32)
for yr in range(160, 292):
    if d[yr] < 0.05: continue
    Eo = eo_f[yr] if eo_f[yr] > 0 else np.nan
    if np.isnan(Eo): continue
    L = Eo - 20; En = Eo - d[yr]
    G = gap_o[yr]                                   # background beyond the old edge: the field is back to 0 before whatever lies past it
    ramp = np.clip((xs_ - L) / max(En - L, 1e-3), 0, 1) * np.clip((Eo + G - xs_) / max(G / 2, 1), 0, 1)
    D[yr] = d[yr] * ramp
D = cv2.GaussianBlur(D, (0, 0), 1.5)
WEDGE = cv2.dilate(((OLD[..., 3] > 200 / 255) & (NEW[..., 3] < 20 / 255)).astype(np.uint8), np.ones((5, 5), np.uint8)).astype(np.float32)
b = json.load(open(os.path.join(src, 'build.json'))); ox, oy = b['originPx']
fs = sorted(f for f in os.listdir(src) if f.startswith('frame-'))
os.makedirs(out, exist_ok=True)
for f in os.listdir(out):
    if f.startswith('frame-'): os.remove(os.path.join(out, f))
dx_t, dy_t = ox - rox, oy - roy                      # rest coords -> transition canvas coords
def to_canvas(a, H, W, sx=0.0, sy=0.0):
    return cv2.warpAffine(a, np.float32([[1, 0, dx_t + sx], [0, 1, dy_t + sy]]), (W, H), flags=cv2.INTER_LINEAR, borderValue=0)
def greyp(p): return np.clip((p[..., :3].mean(2) + (1 - p[..., 3])) * 255, 0, 255).astype(np.uint8)
def warpf(p, f, t):
    H_, W_ = p.shape[:2]; gx, gy = np.meshgrid(np.arange(W_, dtype=np.float32), np.arange(H_, dtype=np.float32))
    return cv2.remap(p, gx - t * f[..., 0], gy - t * f[..., 1], cv2.INTER_LINEAR, borderValue=0)
def morph(Ap, Bp, t):
    # t = 0: A, t = 1: B; each moved along the optical flow towards the other (the outline moves, it does not fade)
    F = cv2.calcOpticalFlowFarneback(greyp(Ap), greyp(Bp), None, 0.5, 4, 21, 3, 5, 1.2, 0); F = cv2.GaussianBlur(F, (0, 0), 2)
    return (1 - t) * warpf(Ap, F, t) + t * warpf(Bp, -F, 1 - t)
rec = []
N = len(fs); join = N - 1 if mode == 'end' else 0
for k, f in enumerate(fs):
    p = os.path.join(src, f)
    if not (A <= k <= B):
        shutil.copy(p, os.path.join(out, f)); continue
    a = ld(p); H, W = a.shape[:2]
    if k == join:
        o = to_canvas(NEW, H, W)
        Image.fromarray(np.clip(o * 255 + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(os.path.join(out, f)); rec.append(dict(frame=k, w=1.0, exact=True)); continue
    t = (k - A) / max(1, B - A) if mode == 'end' else (B - k) / max(1, B - A)
    w = t * t * (3 - 2 * t)
    # register the frame to the old rest (alpha, head and torso)
    ra = to_canvas(OLD, H, W)[..., 3]
    win = np.zeros((H, W), np.float32); y0, x0 = int(dy_t), int(dx_t); win[max(0, y0):y0 + 300, max(0, x0 + 60):x0 + 270] = 1
    (sx, sy), resp = cv2.phaseCorrelate(ra * win, a[..., 3] * win)
    if resp < 0.2 or abs(sx) > 6 or abs(sy) > 6: sx = sy = 0.0
    # the warp: the field moved into this frame (and by its registration), scaled by w
    pm = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    Df = cv2.warpAffine(D, np.float32([[1, 0, dx_t + sx], [0, 1, dy_t + sy]]), (W, H), flags=cv2.INTER_LINEAR, borderValue=0)
    mapx, mapy = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(H, dtype=np.float32))
    mapx = mapx + w * Df
    o = cv2.remap(pm, mapx, mapy, cv2.INTER_LINEAR, borderValue=0)
    o_warp = o.copy()
    dist = abs(k - join); tw = 0.0                                 # the morph's weight towards the new rest
    if mode == 'end' and dist <= 7:                                 # the sit's last 8 frames settle into the new rest (smoothstep)
        t = (8 - dist) / 8.0; sw = t * t * (3 - 2 * t)
        nn = to_canvas(NEW, H, W); nn = np.dstack([nn[..., :3] * nn[..., 3:], nn[..., 3]])
        o = morph(o, nn, sw); tw = sw
    elif dist <= 3:                                                   # the 3 frames next to the rest: into the new rest, band only
        bb = to_canvas(BAND, H, W)[..., None]
        nn = to_canvas(NEW, H, W); nn = np.dstack([nn[..., :3] * nn[..., 3:], nn[..., 3]])
        mo = morph(o, nn, (4 - dist) / 4.0); tw = (4 - dist) / 4.0
        o = o * (1 - bb) + mo * bb
    # the wedge the belly leaves: only the edge warp's own picture there (a crisp line at its interpolated place, the
    # vacated area background), never a mix of two pictures
    wz = cv2.warpAffine(WEDGE, np.float32([[1, 0, dx_t + sx], [0, 1, dy_t + sy]]), (W, H), flags=cv2.INTER_NEAREST, borderValue=0)[..., None] > 0.5
    # inside the wedge: the morph's shape (so the ledge along the forearm shrinks too), its alpha sharpened to a crisp
    # edge (about 1.5 px of antialiasing), so nothing is half there
    th = 0.35 + 0.3 * tw                                      # a half-and-half pixel follows the morph: kept early, gone late
    a0 = o[..., 3:]
    hard = cv2.morphologyEx((a0[..., 0] >= th).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))   # in or out; nothing thinner than 3 px
    soft = cv2.GaussianBlur(hard.astype(np.float32), (0, 0), 0.6)[..., None]                                # antialiased edge
    a1 = soft                                                 # solid inside, antialiased only at the edge
    crisp = np.dstack([o[..., :3] * (a1 / np.maximum(a0, 1e-4)), a1])
    o = np.where(wz, crisp, o)
    al = o[..., 3:]; rgb = np.where(al > 1e-4, o[..., :3] / np.maximum(al, 1e-4), 0)
    Image.fromarray(np.clip(np.dstack([rgb, al]) * 255 + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(os.path.join(out, f))
    rec.append(dict(frame=k, w=round(w, 3), register=[round(sx, 2), round(sy, 2)], response=round(float(resp), 3)))
b['belly'] = dict(note='the seated rest\'s flatter belly carried into the frames next to it (belly_joins.py): the coat front moved back by a smooth warp, eased; the 3 frames by the rest blended into it inside the belly band; the join frame is the new rest exactly',
                  mode=mode, frames=[A, B], newRest=os.path.basename(new_p), maxEdgeShiftPx=round(float(d.max()), 2), perFrame=rec)
json.dump(b, open(os.path.join(out, 'build.json'), 'w'), indent=1)
for x in ('contact.png', 'preview.gif'):
    if os.path.exists(os.path.join(src, x)): pass
print(out, 'edge moves up to', round(float(d.max()), 1), 'px; rows', int((d > 0.05).sum()), '; frames', A, B)
