"""Build a round-2 transition's frames (pack scale, 30 fps) from a matted first-and-last-frame Veo clip.

    r2_trans.py OUT_DIR CLIP_MATTE_DIR --fig mid|old --win A,B --first PNG,OX,OY --last PNG,OX,OY [--blend 4] [--road]
                [--keys KEYS.json]

Video to pack: every frame is scaled by the pack's scale (0.48 px a unit over the video's px a unit: 0.7742 grown-up,
0.6857 older man) about the stage origin (the stand's pack origin in the video, keys.json): the keys were laid out so that
every rest and walk pack's origin sits there, so a transition frame lands where the coastal layout draws the packs.
Source frames A..B (24 fps) are resampled to 30 fps: frame k shows source time A + k * 0.8; each is the nearer source frame
moved by its own optical flow (Farneback, smoothed) to that time, one picture per frame, never two blended.
Joins: the first BLEND frames are morphed (each picture moved along the optical flow towards the other, then mixed: no
double image) from the canonical first picture (frame 0 is that picture exactly) into the clip, and the last BLEND frames
from the clip into the canonical last picture (the last frame is it exactly); at a walk join the picture each frame is
morphed with is the walk loop's own frame at that moment (the loop going on), not one held picture; the
residual before blending (mean abs difference, 0-255, at the join) is recorded.
--road: the planted foot's travel per frame (median horizontal flow, negated, within 6 px above the ground line), a
five-frame median, floored at 0: roadPxPerFrameList (pack px a frame; the road moves left by it).
Writes OUT_DIR/frame-NNN.png and OUT_DIR/build.json (canvas, originPx, window, residuals, road)."""
import sys, os, json, argparse, numpy as np, cv2
from PIL import Image
ap = argparse.ArgumentParser()
ap.add_argument('out'); ap.add_argument('matte'); ap.add_argument('--fig', required=True); ap.add_argument('--win', required=True)
ap.add_argument('--first', required=True); ap.add_argument('--last', required=True); ap.add_argument('--blend', type=int, default=4)
ap.add_argument('--road', action='store_true'); ap.add_argument('--road-first', default=None); ap.add_argument('--road-last', default=None); ap.add_argument('--search-last', default=None, help='LO,HI: end the window at the source frame in LO..HI that best matches any frame of the --last loop (a directory)'); ap.add_argument('--keys', required=True); ap.add_argument('--ease', action='store_true', help='smoothstep weights in the join morphs (a still clip settles gently into the rest)'); ap.add_argument('--skip-hard', action='store_true', help='join the --skip with a plain cut (when the two frames differ by about one ordinary step)'); ap.add_argument('--road-from', type=float, default=None, help='road travel counted only from this source time (before: something else lies on the ground, the cane)'); ap.add_argument('--skip', default=None, help='I:J: source time jumps from I to J (a stretch cut out), joined by a morph over 2 frames each side'); ap.add_argument('--snap-ground', action='store_true', help='each source frame moved up or down so its lowest point is on the ground line (offsets smoothed over time)'); ap.add_argument('--shift-ramp', default=None, help='K0:K1:DX video px: source frames moved sideways, 0 at K0 easing to DX at K1, DX after'); ap.add_argument('--flow-sigma', type=float, default=3.0, help='Gaussian smoothing of the resampling flow (pack px)'); ap.add_argument('--blend-last', type=int, default=None, help='frames morphed at the end join (default --blend)'); ap.add_argument('--last-static', action='store_true', help='at the end join morph with the one last picture, not the loop going back'); ap.add_argument('--first-loop-dir', default=None, help='the first picture is a frame of this walk loop: blend with its following frames'); ap.add_argument('--rate-map', default=None, help='T:R,... source frames per output frame (0.8 = real time at 30 fps), linear in source time'); ap.add_argument('--search-first', default=None, help='LO,HI: start at the source frame in LO..HI that best matches any frame of the --first loop (a directory)')
a = ap.parse_args()
A_, B_ = [int(v) for v in a.win.split(',')]
if a.search_last: B_ = max(B_, int(a.search_last.split(',')[1]))
if a.search_first: A_ = min(A_, int(a.search_first.split(',')[0]))
keys = json.load(open(a.keys))
S0 = np.array(keys['middle-stand' if a.fig == 'mid' else 'old-stand']['videoOrigin'])
s = 0.48 / (0.62 if a.fig == 'mid' else 0.70)
fs = sorted(os.listdir(a.matte))
CW, CH = int(round(720 * s)) + 40, int(round(1280 * s)) + 40
O = np.round(S0 * s) + 20                           # the stage origin on the work canvas (whole px: canonical pictures move by whole px)
def load_raw(i):
    m = np.asarray(Image.open(os.path.join(a.matte, fs[i])).convert('RGBA')).astype(np.float32) / 255
    return np.dstack([m[..., :3] * m[..., 3:], m[..., 3]])          # premultiplied
def bottom(pm):
    prof = pm[..., 3].max(1); ys = np.where(prof >= 0.5)[0]; y = ys[-1]
    a0, a1 = prof[y], prof[y + 1] if y + 1 < len(prof) else 0.0
    return y + 0.5 + (a0 - 0.5) / max(a0 - a1, 1e-6)
RAW = {i: load_raw(i) for i in range(A_, B_ + 1)}
DY = {i: 0.0 for i in RAW}; DXS = {i: 0.0 for i in RAW}
if a.snap_ground:
    ks = sorted(RAW); off = np.array([S0[1] - bottom(RAW[k]) for k in ks])
    off = np.convolve(np.pad(off, 3, mode='edge'), np.exp(-0.5 * (np.arange(-3, 4) / 1.5) ** 2) / np.exp(-0.5 * (np.arange(-3, 4) / 1.5) ** 2).sum(), 'valid')
    DY = {k: float(v) for k, v in zip(ks, off)}
if a.shift_ramp:
    k0, k1, dxr = [float(v) for v in a.shift_ramp.split(':')]
    for k in RAW:
        t = min(1.0, max(0.0, (k - k0) / (k1 - k0))); DXS[k] = dxr * (3 * t * t - 2 * t ** 3)
def load(i):
    pm = RAW[i]
    M = np.float32([[s, 0, O[0] - S0[0] * s + DXS[i] * s], [0, s, O[1] - S0[1] * s + DY[i] * s]])
    return cv2.warpAffine(pm, M, (CW, CH), flags=cv2.INTER_AREA, borderValue=0)
src = {i: load(i) for i in range(A_, B_ + 1)}
def grey(p): return np.clip((p[..., :3].mean(2) + (1 - p[..., 3])) * 255, 0, 255).astype(np.uint8)
def flow(i, j):
    f = cv2.calcOpticalFlowFarneback(grey(src[i]), grey(src[j]), None, 0.5, 4, 21, 3, 5, 1.2, 0)
    return cv2.GaussianBlur(f, (0, 0), a.flow_sigma) if a.flow_sigma > 0 else f
def warp(p, f, t):                                   # move p by t * f (backward-mapped with the flow at the target)
    gx, gy = np.meshgrid(np.arange(CW, dtype=np.float32), np.arange(CH, dtype=np.float32))
    return cv2.remap(p, gx - t * f[..., 0], gy - t * f[..., 1], cv2.INTER_LINEAR, borderValue=0)
RM = [tuple(float(x) for x in kv.split(':')) for kv in a.rate_map.split(',')] if a.rate_map else [(0.0, 0.8)]
def rate(t): return float(np.interp(t, [x[0] for x in RM], [x[1] for x in RM]))
SK = [float(v) for v in a.skip.split(':')] if a.skip else None
def times(A, B):
    ts = [float(A)]
    while ts[-1] + rate(ts[-1]) < B - 1e-6:
        t = ts[-1] + rate(ts[-1])
        if SK and ts[-1] < SK[0] <= t: t = SK[1] + (t - SK[0])
        ts.append(t)
    if B - ts[-1] > 0.25 * rate(ts[-1]): ts.append(float(B))
    else: ts[-1] = float(B)
    return ts
def render(ts):
    o = []
    for t in ts:
        i = int(np.floor(t)); fr = t - i
        if fr < 1e-6 or i >= B_: o.append(src[min(i, B_)].copy())
        elif fr <= 0.5: o.append(warp(src[i], flow(i, i + 1), fr))
        else: o.append(warp(src[i + 1], flow(i + 1, i), 1 - fr))
    return o
def canon(spec):
    p, ox, oy = spec.split(','); m = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255
    pm = np.dstack([m[..., :3] * m[..., 3:], m[..., 3]])
    M = np.float32([[1, 0, O[0] - float(ox)], [0, 1, O[1] - float(oy)]])
    return cv2.warpAffine(pm, M, (CW, CH), flags=cv2.INTER_LINEAR, borderValue=0)
resid = lambda x, y: float(np.abs(grey(x).astype(np.float32) - grey(y))[(x[..., 3] > 0.05) | (y[..., 3] > 0.05)].mean())
start_join = None
a.search_last_dir = ''
if a.search_first:
    lo, hi = [int(v) for v in a.search_first.split(',')]
    d, ox, oy = a.first.split(',')
    lf0 = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
    best = None
    for kk, f in enumerate(lf0):
        Ck = canon(f'{d}/{f},{ox},{oy}')
        for j in range(lo, hi + 1):
            r = resid(src[j], Ck)
            if best is None or r < best[0]: best = (r, j, kk)
    r, j, kk = best; start_join = dict(sourceFrame=j, loopFrame=kk, residual=round(r, 2)); print('search first', start_join)
    A_ = j; a.first = f'{d}/{lf0[kk]},{ox},{oy}'
walk_join = None
if a.search_last:
    lo, hi = [int(v) for v in a.search_last.split(',')]
    d, ox, oy = a.last.split(','); a.search_last_dir = d
    if os.path.isfile(d): d, lf = os.path.dirname(d), [os.path.basename(d)]
    else: lf = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
    def resid0(x, y): return float(np.abs(grey(x).astype(np.float32) - grey(y))[(x[..., 3] > 0.05) | (y[..., 3] > 0.05)].mean())
    best = None
    for kk, f in enumerate(lf):
        Ck = canon(f'{d}/{f},{ox},{oy}')
        for j in range(lo, hi + 1):
            r = resid0(src[j], Ck)
            if best is None or r < best[0]: best = (r, j, kk)
    r, j, kk = best
    walk_join = dict(sourceFrame=j, loopFrame=kk, residual=round(r, 2))
    print('search', walk_join)
    B_ = j
    a.last = f'{d}/{lf[kk]},{ox},{oy}'
def morph(A, B, t):
    """t = 0: A, t = 1: B; each moved along the optical flow towards the other (no double image)."""
    F = cv2.calcOpticalFlowFarneback(grey(A), grey(B), None, 0.5, 4, 21, 3, 5, 1.2, 0); F = cv2.GaussianBlur(F, (0, 0), 2)
    return (1 - t) * warp(A, F, t) + t * warp(B, -F, 1 - t)
TS = times(A_, B_); out = render(TS)
if SK and not a.skip_hard:
    gap = SK[1] - SK[0]; m = next(k for k in range(1, len(TS)) if TS[k] - TS[k - 1] > gap * 0.5)
    for k, w in ((m - 2, 0.2), (m - 1, 0.4)):
        out[k] = morph(out[k], render([TS[k] + gap])[0], w)
    for k, w in ((m, 0.6), (m + 1, 0.8)):
        out[k] = morph(render([TS[k] - gap])[0], out[k], w)
def loop_of(spec):
    p, ox, oy = spec.split(','); d = os.path.dirname(p); f = os.path.basename(p)
    if a.first_loop_dir is None and a.last_loop_dir is None: return None
    return d, f, ox, oy
first_loop = last_loop = None
if a.first_loop_dir:
    p, ox, oy = a.first.split(','); lf_ = sorted(f for f in os.listdir(a.first_loop_dir) if f.startswith('frame-'))
    first_loop = (a.first_loop_dir, lf_, lf_.index(os.path.basename(p)), ox, oy)
if a.search_last and os.path.isdir(a.search_last_dir) and not a.last_static:
    p, ox, oy = a.last.split(','); lf_ = sorted(f for f in os.listdir(a.search_last_dir) if f.startswith('frame-'))
    last_loop = (a.search_last_dir, lf_, lf_.index(os.path.basename(p)), ox, oy)
C0, C1 = canon(a.first), canon(a.last)
r0, r1 = resid(out[0], C0), resid(out[-1], C1)
N = a.blend
def first_pic(k):          # what the clip's frame k is blended with at the first join
    if not first_loop: return C0
    return canon(f'{first_loop[0]}/{first_loop[1][(first_loop[2] + k) % len(first_loop[1])]},{first_loop[3]},{first_loop[4]}')
def last_pic(k):           # k frames before the end
    if not last_loop: return C1
    return canon(f'{last_loop[0]}/{last_loop[1][(last_loop[2] - k) % len(last_loop[1])]},{last_loop[3]},{last_loop[4]}')
NL = a.blend_last or N
heads = [first_pic(k) for k in range(N)]; tails = [last_pic(k) for k in range(NL)]
ez = (lambda t: t * t * (3 - 2 * t)) if a.ease else (lambda t: t)
for k in range(N):
    w = ez(k / N)                                   # 0 at the first frame: the canonical picture exactly
    out[k] = heads[k] if k == 0 else morph(heads[k], out[k], w)
for k in range(NL):
    w = ez(k / NL)
    j = len(out) - 1 - k
    out[j] = tails[k] if k == 0 else morph(tails[k], out[j], w)
road = None
if a.road:
    vals = []
    for k in range(len(out) - 1):
        f = cv2.calcOpticalFlowFarneback(grey(out[k]), grey(out[k + 1]), None, 0.5, 3, 15, 3, 5, 1.2, 0)
        both = (out[k][..., 3] > 0.5) & (out[k + 1][..., 3] > 0.5)
        rows = np.where(both.any(1))[0]; gy = rows.max()                  # the lowest row both frames stand on
        m = np.zeros((CH, CW), bool); m[gy - 6:gy + 1] = True; m &= both
        vals.append(float(np.percentile(-f[..., 0][m], 75)) if m.sum() >= 20 else np.nan)   # the foot moving back (planted), not the one landing
    vals.append(vals[-1])
    raw = np.array(vals); v = raw.copy()
    ok = ~np.isnan(v); v[~ok] = np.interp(np.where(~ok)[0], np.where(ok)[0], v[ok])
    v = np.array([np.median(v[max(0, k - 1):k + 2]) for k in range(len(v))]); v = np.maximum(v, 0)
    # a dip inside a walk (double support: the band holds the landing foot too) is filled from the good neighbours,
    # only where the walk goes on at both sides within 6 frames (a real stop or start is left as measured)
    good = np.ones(len(v), bool)
    for k in range(len(v)):
        m = v[max(0, k - 6):k + 7].max()
        if m > 3 and v[k] < 0.35 * m:
            left = any(v[j] >= 0.35 * m for j in range(max(0, k - 6), k)); right = any(v[j] >= 0.35 * m for j in range(k + 1, min(len(v), k + 7)))
            if left and right: good[k] = False
    if (~good).any(): v[~good] = np.interp(np.where(~good)[0], np.where(good)[0], v[good])
    filled = [int(k) for k in np.where(~good)[0]]
    # the blended frames at a walk join: the walk loop's own speed there, eased into the clip's measured speed
    e0 = float(a.road_first) if a.road_first is not None else None; e1 = float(a.road_last) if a.road_last is not None else None
    E = N + 2
    if e0 is not None:
        for k in range(E): v[k] = e0 + (v[E] - e0) * k / E
    if e1 is not None:
        L = len(v) - 1
        for k in range(E): v[L - k] = e1 + (v[L - E] - e1) * k / E
    if a.road_from is not None: v[np.array(TS[:len(v)]) < a.road_from] = 0.0
    road = dict(raw=[None if np.isnan(x) else round(float(x), 3) for x in raw], smooth=[round(float(x), 3) for x in v], filled=filled)
# crop to the union of the frames
al = np.max([o[..., 3] for o in out], 0) > 0.01
ys, xs = np.where(al); x0, y0 = max(0, xs.min() - 6), max(0, ys.min() - 6); x1, y1 = min(CW, xs.max() + 7), min(CH, ys.max() + 7)
os.makedirs(a.out, exist_ok=True)
for f in os.listdir(a.out):
    if f.startswith('frame-') and f.endswith('.png'): os.remove(os.path.join(a.out, f))   # a rebuild leaves no old frames
for k, o in enumerate(out):
    o = o[y0:y1, x0:x1]; al_ = o[..., 3:]
    rgb = np.where(al_ > 1e-4, o[..., :3] / np.maximum(al_, 1e-4), 0)
    Image.fromarray(np.clip(np.dstack([rgb, al_]) * 255 + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(os.path.join(a.out, f'frame-{k:03d}.png'))
b = dict(clip=os.path.basename(os.path.dirname(a.matte.rstrip('/'))), sourceWindow=[A_, B_], sourceFps=24, fps=30, frames=len(out),
         seconds=round(len(out) / 30, 2), pxPerUnit=0.48, scale=round(s, 4), canvas=[int(x1 - x0), int(y1 - y0)],
         originPx=[round(float(O[0] - x0), 2), round(float(O[1] - y0), 2)], resample='each frame the nearer source frame moved by its own optical flow to the sample time',
         first=os.path.basename(a.first.split(',')[0]), last=os.path.basename(a.last.split(',')[0]),
         joinResidual=dict(first=round(r0, 2), last=round(r1, 2), unit='mean abs grey difference 0-255 over the figure, before blending'),
         blendFrames=N, blendFramesLast=(a.blend_last or N), blendEase='smoothstep' if a.ease else 'linear')
if start_join: b['startsFromLoopAt'] = start_join; b['first'] = os.path.basename(os.path.dirname(a.first.split(',')[0])) + '/' + os.path.basename(a.first.split(',')[0])
if a.snap_ground: b['groundSnapVideoPx'] = {str(k): round(v, 2) for k, v in DY.items() if k % 8 == 0}
if a.shift_ramp: b['shiftRamp'] = a.shift_ramp
if SK: b['skip'] = dict(sourceFrames=a.skip, join='plain cut' if a.skip_hard else 'morph over 2 frames each side', note='a stretch cut out (morph over 2 frames each side): the clip pauses mid-stride and his hand leaves the cane')
if a.rate_map: b['rateMap'] = a.rate_map; b['rateNote'] = 'source frames per output frame by source time (0.8 = real time); the walking part at the walk loop\'s own pace'
b['sourceTimes'] = [round(t, 3) for t in TS]
if walk_join and len(lf) == 1: b['endSearch'] = walk_join
elif walk_join: b['joinsLoopAt'] = walk_join; b['last'] = os.path.basename(os.path.dirname(a.last.split(',')[0])) + '/' + b['last']
if road:
    b['roadPxPerFrameRaw'] = road['raw']; b['roadPxPerFrameList'] = road['smooth']
    b['roadDipsFilled'] = road['filled']
    b['roadPxTotal'] = round(float(sum(road['smooth'])), 2)
    b['roadMethod'] = ('75th percentile of the backward horizontal optical flow (Farneback) in the lowest 6 px both frames stand on (the planted foot), frame k to k+1, '
                       'negated; three-frame median, floored at 0; at a walk join the blended frames take the walk loop speed there, eased into '
                       'the measured one; pack px')
json.dump(b, open(os.path.join(a.out, 'build.json'), 'w'), indent=1)
print(json.dumps({k: v for k, v in b.items() if not isinstance(v, list) or len(v) < 4}))
