"""What the living actions' tools share: the packs an action begins and ends on, one stage for every picture, and moving a
picture by its own optical flow. All pictures here are premultiplied float RGBA on the stage, 0.48 px a figure unit, the
pack's origin (the ground under the standing hip) at ORIGIN; packs are only ever moved by whole pixels."""
import json, os
import cv2, numpy as np
from PIL import Image
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), *['..'] * 5))
TW = os.path.join(REPO, 'tools', 'widget-bake')
W, H, ORIGIN, PPU, FPS = 760, 800, (360, 770), 0.48, 10
A = lambda p: os.path.join(TW, 'drawn-ages', p)
D = lambda p: os.path.join(TW, 'drawn-frames', p)
AGES = {   # W and its loop, S, T; cycle: the walk's cycle in frames at 10 a second; loop: drawn frames (30 a second) in one cycle
    'child': dict(walk=D('walk'), S=(D('stand'), 'frame-00.png'), T=(D('seated'), 'frame-00.png'), cycle=10, loop=30, videoPx=0.72),
    'middle': dict(walk=A('middle-walk-v4'), S=(A('rest-middle-stand'), 'rest.png'), T=(A('rest-middle-seat'), 'rest.png'), cycle=10, loop=30, videoPx=0.62),
    'old': dict(walk=A('old-walk-v4b'), S=(A('rest-old-stand'), 'rest.png'), T=(A('rest-old-seat'), 'rest.png'), cycle=15, loop=45, videoPx=0.70)}

def raw(path, origin):
    """The picture's own bytes on the stage, moved by whole pixels."""
    m = np.asarray(Image.open(path).convert('RGBA')); o = np.zeros((H, W, 4), np.uint8)
    x, y = ORIGIN[0] - int(round(origin[0])), ORIGIN[1] - int(round(origin[1]))
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + m.shape[1]), min(H, y + m.shape[0])
    o[y0:y1, x0:x1] = m[y0 - y:y1 - y, x0 - x:x1 - x]; o[o[..., 3] == 0] = 0
    return o

def premul(u8):
    f = u8.astype(np.float32) / 255; f[..., :3] *= f[..., 3:]; return f

def straight(pm):
    a = np.clip(pm[..., 3:], 0, 1); rgb = np.where(a > 1e-4, pm[..., :3] / np.maximum(a, 1e-4), 0)
    o = np.clip(np.dstack([rgb, a]) * 255 + 0.5, 0, 255).astype(np.uint8); o[o[..., 3] == 0] = 0
    return o

def build(d): return json.load(open(os.path.join(d, 'build.json')))
def key(age, k):
    """W, S or T of an age: its bytes on the stage."""
    if k == 'W': return walk(age, 0)
    d, f = AGES[age][k]; return raw(os.path.join(d, f), build(d)['originPx'])
def walk(age, n):
    """The walk loop's drawn frame n (30 a second, going round its cycle)."""
    d = AGES[age]['walk']; return raw(os.path.join(d, f'frame-{n % AGES[age]["loop"]:02d}.png'), build(d)['originPx'])
def folder(d, prefix='frame-'):
    """Every picture of a pack folder, by number (never by name: frame-100 sorts before frame-11)."""
    fs = [f for f in os.listdir(d) if f.startswith(prefix) and f.rsplit('.', 1)[-1] in ('png', 'webp')]
    fs.sort(key=lambda f: int(f[len(prefix):].split('.')[0])); return [os.path.join(d, f) for f in fs]

def grey(p): return np.clip((p[..., :3].mean(2) + (1 - p[..., 3])) * 255, 0, 255).astype(np.uint8)
def flow(a, b, sigma=2.0, win=21):
    f = cv2.calcOpticalFlowFarneback(grey(a), grey(b), None, 0.5, 5, win, 3, 5, 1.2, 0)
    return cv2.GaussianBlur(f, (0, 0), sigma) if sigma else f
GX, GY = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(H, dtype=np.float32))
def warp(p, f, t): t = float(t); return cv2.remap(p, GX - t * f[..., 0], GY - t * f[..., 1], cv2.INTER_LINEAR, borderValue=0)
def shift(p, dx, dy): return cv2.warpAffine(p, np.float32([[1, 0, dx], [0, 1, dy]]), (W, H), flags=cv2.INTER_LINEAR, borderValue=0)
def morph(a, b, t):
    """t = 0 is a, t = 1 is b, each moved along the flow towards the other (for joins, whose two pictures are nearly one)."""
    if t <= 0: return a.copy()
    if t >= 1: return b.copy()
    f = flow(a, b); return (1 - t) * warp(a, f, t) + t * warp(b, -f, 1 - t)
def sample(src, t):
    """The nearer source picture moved by its own flow to time t: one picture, never two mixed."""
    i = int(np.floor(t)); fr = t - i
    if fr < 0.02 or i + 1 >= len(src): return src[min(i, len(src) - 1)].copy()
    if fr > 0.98: return src[i + 1].copy()
    return warp(src[i], flow(src[i], src[i + 1]), fr) if fr <= 0.5 else warp(src[i + 1], flow(src[i + 1], src[i]), 1 - fr)
def hand_over(frames, key, n, end=False):
    """Join without mixing: the clip's own end picture is nearly the key; the small way from it to the key (its flow) is given to
    the n pictures next to it, less and less, and the end picture is the key itself. One picture a frame, never two."""
    idx = list(range(len(frames))); idx = idx[::-1] if end else idx; f = flow(frames[idx[0]], key, 4.0, 31)
    for j in range(1, n): w = 1 - j / n; frames[idx[j]] = warp(frames[idx[j]], f, w * w * (3 - 2 * w))
    frames[idx[0]] = key.copy(); return frames
def soft_ends(frames, first=True, last=True, n=4):
    """The small way between a rest and the first picture beside it (another drawing of the same pose) given to the n - 1 pictures next to it, less and less: no step at
    the join, never two pictures mixed. frames: straight bytes."""
    for on, idx in ((first, list(range(len(frames)))), (last, list(range(len(frames)))[::-1])):
        if not on: continue
        f = flow(premul(frames[idx[1]]), premul(frames[idx[0]]), 5.0, 41)
        for j in range(1, n): frames[idx[j]] = straight(warp(premul(frames[idx[j]]), f, .8 * (1 - (j - 1) / (n - 1)) ** 1.2))
    return frames
def resid(a, b):
    m = (a[..., 3] > .05) | (b[..., 3] > .05); return float(np.abs(grey(a).astype(np.float32) - grey(b))[m].mean())
def bottom(p):
    prof = p[..., 3].max(1); y = np.nonzero(prof >= 0.5)[0][-1]; n = prof[y + 1] if y + 1 < H else 0.0
    return y + 0.5 + (prof[y] - 0.5) / max(prof[y] - n, 1e-6)

def one_drawing(f):
    """One connected drawing: whatever is loose at alpha 40 (and the faint dust round it) goes."""
    n, lab, st, _ = cv2.connectedComponentsWithStats((f[..., 3] >= 40).astype(np.uint8), connectivity=8)
    if n < 2: return f
    k = 1 + int(np.argmax(st[1:, 4])); keep = cv2.dilate((lab == k).astype(np.uint8), np.ones((5, 5), np.uint8)); keep[(lab > 0) & (lab != k)] = 0; o = f.copy(); o[keep == 0] = 0; return o
def loose(f):
    """How many pixels at alpha 40 or more hang loose, in parts of 3 px or more."""
    n, lab, st, _ = cv2.connectedComponentsWithStats((f[..., 3] >= 40).astype(np.uint8), connectivity=8); a = sorted(st[1:, 4])[:-1]; return int(sum(x for x in a if x >= 3))
def hair(f, age):
    """The hair's pixels in a picture (bytes), the largest patch of its colour in the head's part."""
    a = f[..., 3] > 200; c = f[..., :3].astype(np.float32) / 255; r, g, b = c[..., 0], c[..., 1], c[..., 2]; t = int(np.nonzero(a[:, 230:500].sum(1) > 14)[0][0])
    m = a & ((r < .86) & (r - b > .1) & (g < .64) if age != 'old' else (abs(r - b) < .16) & (r > .42) & (r < .95) & (g > .40)); m[t + 125:] = False; n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)))
    j = 1 + int(np.argmax(st[1:, 4])); return lab == j, st[j]
def tint_like(u, h, vis):
    """The hidden part of a head (u, uncut) with the shift of colour its visible part was given (h)."""
    m = vis[..., 0] & (u[..., 3] > .9) & (h[..., 3] > .9) & (u[..., :3].mean(2) < .6); d = (h[..., :3][m] - u[..., :3][m]).mean(0) if m.sum() > 50 else 0; dark = np.clip((.8 - u[..., :1]) / .2, 0, 1) * u[..., 3:]; o = u.copy(); o[..., :3] = np.clip(u[..., :3] + d * dark, 0, 1); return o
def head_fit(h, Kp, above, yt):
    """Size and place at which the head h (its middle and top kept as the centre) lies best on the rest's own head: the whole head above the scarf is compared, not one colour in it."""
    ys, xs = np.nonzero(h[..., 3] > .5); cx, ty = float(np.median(xs)), float(ys.min()); ink = lambda p: np.dstack([p[..., :3] + (1 - p[..., 3:]) * np.array([.2, .4, .9]), 2 * p[..., 3]]).astype(np.float32)
    k = Kp * above[..., None]; b = np.nonzero((k[..., 3] > .5) & (abs(GX - cx) < 90)); top = int(b[0].min()); low = int(yt[:, int(cx) - 40:int(cx) + 40].min()); best = None
    x0, x1, y0, y1 = int(cx) - 85, int(cx) + 85, top - 6, low - 4; target = ink(k)[y0:y1, x0:x1]
    for z in np.arange(.94, 1.101, .01):
        dy0 = top - ty; R = 22; M = np.float32([[z, 0, cx - z * cx + R - x0], [0, z, ty - z * ty + dy0 + R - y0]])
        t = cv2.warpAffine(h, M, (x1 - x0 + 2 * R, y1 - y0 + 2 * R), flags=cv2.INTER_LINEAR, borderValue=0)
        v, _, (mx, my), _ = cv2.minMaxLoc(cv2.matchTemplate(ink(t), target, cv2.TM_SQDIFF)); q = (v, R - mx, dy0 + R - my, float(z))
        if best is None or q[0] < best[0]: best = q
    return cx, ty, best[1], best[2], best[3]
def settle_heads(frames, age, base, line, first=True, last=True, uncut=None):
    """At a join with a rest (base 'S' or 'T') the clip's head takes the place, the size and the hair of the rest's own head and moves to its own over three pictures.
    line: the upper edge of the scarf in that rest; what is under it is not touched. uncut: the heads as they were before the scarf cut them, by picture."""
    Kp = premul(key(age, base)); L = np.array(line, float); yt = np.interp(GX, L[:, 0], L[:, 1]); above = np.clip(yt - GY - .5, 0, 1).astype(np.float32); N = len(frames) - 1; note = {}
    for on, idx in ((first, list(range(N + 1))), (last, list(range(N, -1, -1)))):
        if not on: continue
        fit = None
        for j, w in ((1, 1.), (2, .66), (3, .33)):
            p = premul(frames[idx[j]]); m, s = hair(frames[idx[j]], age); mid = s[0] + s[2] / 2; q = p * above[..., None]; q[:, :max(0, int(mid) - 95)] = 0; q[:, int(mid) + 95:] = 0
            n, lab, st, _ = cv2.connectedComponentsWithStats((q[..., 3] > .02).astype(np.uint8)); h = q * (lab == np.bincount(lab[m]).argmax())[..., None]; rest = p - h; un = (uncut or {}).get(idx[j])
            if un is not None: h = np.where(h[..., 3:] > .5, h, tint_like(un, h, h[..., 3:] > .5))
            if fit is None: fit = head_fit(h, Kp, above, yt); note[idx[0]] = tuple(round(float(v), 2) for v in fit[2:])
            cx, ty, dx, dy, sc = fit; z = 1 + (sc - 1) * w; M = np.float32([[z, 0, cx - z * cx + dx * w], [0, z, ty - z * ty + dy * w]]); h = np.clip(cv2.warpAffine(h, M, (W, H), flags=cv2.INTER_CUBIC, borderValue=0), 0, 1); h[..., :3] = np.minimum(h[..., :3], h[..., 3:]); h = h * above[..., None]
            near = (h[..., 3] > .5) & (GY > yt - 34) & (GY < yt - 6); xs = np.nonzero(near.sum(0) > 6)[0]; o = rest + h * (1 - rest[..., 3:])
            if len(xs): low = Kp * above[..., None] * ((GY > yt - 26) & (GX > xs[0] + 3) & (GX < np.minimum(xs[-1] - 3, L[-1, 0] - 11 - np.clip(yt - GY, 0, 9))))[..., None]; o = o + low * (1 - o[..., 3:])      # his own neck in the scarf, only under the head
            frames[idx[j]] = straight(o)
    return frames, note
def hair_like(frames, age, base, ref, weights):
    """One table a channel, from the hair of the picture ref (mean and spread) to the rest's hair, on the hair of every picture, as strongly as weights says."""
    K = key(age, base); a = K[..., :3][hair(K, age)[0]].astype(np.float32); b = frames[ref][..., :3][hair(frames[ref], age)[0]].astype(np.float32); g = np.clip(a.std(0) / np.maximum(b.std(0), 1), .75, 1.3)
    for i, w in enumerate(weights):
        if not w: continue
        m = cv2.GaussianBlur(cv2.dilate(hair(frames[i], age)[0].astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32), (0, 0), .8)[..., None] * w; c = frames[i][..., :3].astype(np.float32); t = (c - b.mean(0)) * g + a.mean(0); frames[i][..., :3] = np.clip(c + (t - c) * m + .5, 0, 255).astype(np.uint8)
    return frames, (b.mean(0).round().tolist(), a.mean(0).round().tolist())
def save_pack(out, frames, info):
    """frames: uint8 straight RGBA on the stage. frame-NNN.webp: lossy colour quality 95 with lossless alpha; the first and the
    last picture lossless, so that they are the neighbour's own bytes. One canvas for all; nothing under transparent pixels."""
    frames = [f if k in (0, len(frames) - 1) else one_drawing(f) for k, f in enumerate(frames)]; al = np.max([f[..., 3] for f in frames], 0) > 0; ys, xs = np.nonzero(al)
    x0, y0, x1, y1 = max(0, xs.min() - 6), max(0, ys.min() - 6), min(W, xs.max() + 7), min(H, ys.max() + 7)
    assert xs.min() > 0 and ys.min() > 0 and xs.max() < W - 1, 'cut off at the stage'
    os.makedirs(out, exist_ok=True)
    for f in folder(out): os.remove(f)
    for k, f in enumerate(frames):
        im = Image.fromarray(f[y0:y1, x0:x1], 'RGBA'); p = os.path.join(out, f'frame-{k:03d}.webp')
        if k in (0, len(frames) - 1): im.save(p, lossless=True, quality=75, method=4)
        else: im.save(p, quality=95, alpha_quality=100, method=4)
    b = dict(info, frames=len(frames), fps=FPS, seconds=round((len(frames) - 1) / FPS, 2), pxPerUnit=PPU, canvas=[int(x1 - x0), int(y1 - y0)],
             originPx=[int(ORIGIN[0] - x0), int(ORIGIN[1] - y0)],
             play='frame 0 is the picture the neighbour shows next, the last frame is the neighbour\'s first: play frames 0 to N-2, then go on')
    json.dump(b, open(os.path.join(out, 'build.json'), 'w'), indent=1, ensure_ascii=False)
    n = sum(os.path.getsize(f) for f in folder(out)); print(os.path.basename(out), len(frames), 'frames', b['canvas'], n // 1024, 'KB'); return b
def load_pack(d):
    b = build(d); return [raw(f, b['originPx']) for f in folder(d)], b
