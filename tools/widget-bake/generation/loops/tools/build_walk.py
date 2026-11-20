"""Build a loop's frames from one cycle of a matted clip, with the feet on one ground line.

    build_walk.py LOOP CLIP --start S --length P [--frames 30] [--still walk] [--no-snap] [--keys i0,i1,... --times t0,t1,...]

Keys: by default every source frame S .. S+ceil(P) at its own time; with --keys (e.g. the distinct drawings of a clip that
holds frames) the given frames at the given times (the last key closes the cycle at time S+P).
Per key, before any in-between is made (all in the video's pixels):
- ground snap: the key is moved up or down so its lowest opaque row (alpha >= 0.5, sub-pixel) lies on the still's ground line
  (video frame 0 is the still on the key canvas, scaled), so a foot is always on the ground and a bob of the whole figure,
  feet included, is taken out; the body's own rise and fall over the legs stays;
- horizontal: the face's front edge (rightmost opaque pixel in the head band) has its drift over the cycle removed as a linear
  ramp, and the cycle's mean is put where the still's face front is relative to the still's hip (figure space's origin).
Output frame k samples time S + k*P/FRAMES; between two keys it is a bidirectional optical-flow in-between (build_loop.py).
Then each frame is scaled to 0.48 px a figure unit onto one canvas (the union of all frames plus 6 px), origin = the hip x on
the ground line. Writes W/LOOP/frame-NN.png and W/LOOP/build.json.
"""
import argparse, json, math, os
import numpy as np
import cv2
from PIL import Image
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_loop as B  # noqa: E402

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TARGET = 0.48


def ground_sub(pm):
    prof = pm[..., 3].max(1)
    ys = np.where(prof >= 0.5)[0]
    y = ys[-1]
    a0, a1 = prof[y], prof[y + 1] if y + 1 < len(prof) else 0.0
    # edge where the profile crosses 0.5 between row y (centre y+0.5) and y+1
    frac = (a0 - 0.5) / max(a0 - a1, 1e-6)
    return y + 0.5 + frac


def face_front(pm, band=0.12):
    al = pm[..., 3] > 0.5
    rows = np.where(al.any(1))[0]
    top, bot = rows[0], rows[-1]
    h = bot - top
    sub = al[top:top + int(h * band)]
    xs = np.where(sub.any(0))[0]
    return float(xs.max() + 1)


def shift(pm, dx, dy):
    M = np.array([[1, 0, dx], [0, 1, dy]], np.float32)
    return np.clip(cv2.warpAffine(pm, M, (pm.shape[1], pm.shape[0]), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT,
                                  borderValue=0), 0, 1)


def cleanup(o, min_piece):
    """Premultiplied RGBA at the output scale: no colour may be bluer than the larger of its red and green (the figure has no
    blue; a blue cast is the key showing through a motion-blurred edge), and pieces of alpha not joined to the figure and
    smaller than min_piece px (a speck a warp tore off) are removed."""
    from scipy import ndimage
    o = o.copy()
    o[..., 2] = np.minimum(o[..., 2], np.maximum(o[..., 0], o[..., 1]))
    lab, n = ndimage.label(o[..., 3] > 0.03)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
        main_id = int(np.argmax(sizes)) + 1
        for i, sz in enumerate(sizes, start=1):
            if i != main_id and sz < min_piece:
                o[lab == i] = 0
    return o


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('loop'); ap.add_argument('clip')
    ap.add_argument('--start', type=int, required=True); ap.add_argument('--length', type=float, required=True)
    ap.add_argument('--frames', type=int, default=30); ap.add_argument('--still', default='walk')
    ap.add_argument('--no-snap', action='store_true'); ap.add_argument('--keys'); ap.add_argument('--times')
    ap.add_argument('--hold-x', action='store_true', help='pin the face front to its mean in every frame (no sway)')
    ap.add_argument('--smooth-y', type=float, default=0.0, help='circular Gaussian sigma (keys) on the ground snap offsets')
    ap.add_argument('--ground-src', type=float, default=None,
                    help="with --no-snap: the source row of the near foot's ground (default: the lowest row at START)")
    ap.add_argument('--insert', type=int, default=None,
                    help='instead of uniform resampling: keep every source frame of the cycle and insert this many '
                         'in-betweens (at t+0.5) at the gaps where the two warped neighbours agree best, spread apart')
    ap.add_argument('--insert-gaps', default=None, help='explicit gaps (source frame j: in-between at j+0.5)')
    ap.add_argument('--min-spacing', type=int, default=7)
    ap.add_argument('--min-piece', type=int, default=40, help='output px: smaller detached pieces are removed')
    ap.add_argument('--pingpong', action='store_true',
                    help='eased back-and-forth: frame k shows time START + LENGTH * (1 - cos(2 pi k / FRAMES)) / 2 '
                         '(START at k = 0, START+LENGTH at the middle, velocity zero at both ends); no drift removal')
    ap.add_argument('--flow-sigma', type=float, default=0.0,
                    help='smooth the flow (alpha-weighted Gaussian, video px) before warping: no tearing where legs cross')
    ap.add_argument('--warp-nearest', action='store_true',
                    help='uniform resampling, each frame the nearest source frame warped by its own flow to the sample time '
                         '(one picture per frame, no blending of two)')
    a = ap.parse_args()
    base = os.path.join(W, 'work', a.clip)
    info = json.load(open(os.path.join(base, 'info.json')))
    prep = json.load(open(os.path.join(W, 'prep', 'prep.json')))[a.still]
    files = sorted(os.listdir(os.path.join(base, 'matte')))
    vw, vh = info['size']
    # key canvas -> video: the model may crop or letterbox a different aspect; fit by height and centre
    kc = prep['canvas']
    kx = vh / kc[1]
    offx = (vw - kc[0] * kx) / 2
    ppu_v = prep['pxPerUnit'] * kx
    origin_v = np.array([prep['originPx'][0] * kx + offx, prep['originPx'][1] * kx])
    still_pm = B.load_pm(os.path.join(W, 'prep', f'{a.still}-in.png'))
    still_pm = cv2.resize(still_pm, (int(round(kc[0] * kx)), int(round(kc[1] * kx))), interpolation=cv2.INTER_AREA)
    still_face = face_front(still_pm) + offx
    hip_from_face = origin_v[0] - still_face
    ground_v = origin_v[1]

    if a.keys:
        keys = [int(v) for v in a.keys.split(',')]
        times = [float(v) for v in a.times.split(',')] if a.times else [float(k) for k in keys]
    else:
        n = int(math.ceil(a.length))
        keys = list(range(a.start, a.start + n + 1))
        times = [float(k) for k in keys]
    pms = [B.load_pm(os.path.join(base, 'matte', files[k])) for k in keys]
    g = np.array([ground_sub(p) for p in pms])
    f = np.array([face_front(p) for p in pms])
    t = np.array(times)
    T0, T1 = a.start, a.start + a.length
    # values at the cycle's end: interpolate if the last key is past T1
    def at(vals, tt):
        return float(np.interp(tt, t, vals))
    drift = 0.0 if a.pingpong else (at(f, T1) - at(f, T0)) / a.length
    inside = (t >= T0) & ((t <= T1) if a.pingpong else (t < T1))
    fd = f - drift * (t - T0)
    mean_face = float(fd[inside].mean())
    gsrc = a.ground_src if a.ground_src is not None else at(g, T0)
    dy = (ground_v - g) if not a.no_snap else np.full(len(g), ground_v - gsrc)
    if a.smooth_y > 0:
        # smooth the snap offsets around the cycle (keys inside one cycle, circular)
        idx = np.where(inside)[0]
        v = dy[idx]; m = len(v)
        ker = np.exp(-0.5 * (np.arange(-m // 2, m // 2 + 1) / a.smooth_y) ** 2); ker /= ker.sum()
        sm = np.array([sum(ker[j] * v[(i + j - m // 2) % m] for j in range(len(ker))) for i in range(m)])
        dy[idx] = sm
        dy[~inside] = sm[0]
    target_face = still_face  # keep the face front where the still has it (the hip then lands on the origin)
    if a.hold_x:
        dx = target_face - f
    else:
        dx = target_face - mean_face - drift * (t - T0)
    sh = [shift(p, dx[i], dy[i]) for i, p in enumerate(pms)]
    sample_t = [T0 + k * a.length / a.frames for k in range(a.frames)]
    if a.pingpong:
        sample_t = [T0 + a.length * (1 - math.cos(2 * math.pi * k / a.frames)) / 2 for k in range(a.frames)]
    gap_scores = None
    if a.insert is not None or a.insert_gaps:
        n_src = int(round(a.length))
        if a.insert_gaps:
            chosen = [int(v) for v in a.insert_gaps.split(',')]
        else:
            # score each gap j -> j+1 by the disagreement of the two warped neighbours at the midpoint (alpha and colour)
            gap_scores = {}
            for j in range(T0, T0 + n_src):
                ia, ib = keys.index(j), keys.index(j + 1)
                A, Bm = sh[ia], sh[ib]
                ga, gb = B.gray_for_flow(A), B.gray_for_flow(Bm)
                f01 = B.flow(ga, gb); f10 = B.flow(gb, ga)
                ft0 = -0.25 * f01 + 0.25 * f10; ft1 = 0.25 * f01 - 0.25 * f10
                wa, wb = B.warp(A, ft0), B.warp(Bm, ft1)
                gap_scores[j] = float(np.abs(wa - wb).mean() * 255)
            order = sorted(gap_scores, key=gap_scores.get)
            chosen = []
            for j in order:
                if all(min(abs(j - c), n_src - abs(j - c)) >= a.min_spacing for c in chosen):
                    chosen.append(j)
                if len(chosen) == a.insert:
                    break
        sample_t = sorted([float(j) for j in range(T0, T0 + n_src)] + [j + 0.5 for j in chosen])
        if len(sample_t) != a.frames:
            raise SystemExit(f'{len(sample_t)} samples for {a.frames} frames: cycle {n_src} + {len(chosen)} in-betweens')
        print('in-betweens at gaps', sorted(chosen), 'scores', {k: round(v, 2) for k, v in (gap_scores or {}).items()})
    outs = []
    for k, tk in enumerate(sample_t):
        j = int(np.searchsorted(t, tk, side='right') - 1)
        fr = (tk - t[j]) / (t[j + 1] - t[j]) if j + 1 < len(t) else 0.0
        if fr < 1e-4:
            pm = sh[j]
        elif fr > 1 - 1e-4:
            pm = sh[j + 1]
        elif a.warp_nearest:
            # nearest key n, offset d in key steps (|d| <= 0.5); backward warp n along its flow towards the other neighbour
            if fr <= 0.5:
                n, o, d = j, j + 1, fr
            else:
                n, o, d = j + 1, j, 1 - fr
            fl = B.flow(B.gray_for_flow(sh[n]), B.gray_for_flow(sh[o]))
            if a.flow_sigma > 0:
                wgt = cv2.GaussianBlur(sh[n][..., 3], (0, 0), 1.5) + 1e-3
                num = cv2.GaussianBlur(fl * wgt[..., None], (0, 0), a.flow_sigma)
                den = cv2.GaussianBlur(wgt, (0, 0), a.flow_sigma)
                fl = (num / den[..., None]).astype(np.float32)
            pm = B.warp(sh[n], -d * fl)
        else:
            pm = B.inbetween(sh[j], sh[j + 1], fr)
        outs.append((pm, tk, j, fr))
    s = TARGET / ppu_v
    ox, oy = origin_v
    boxes = []
    for pm, *_ in outs:
        ys, xs = np.where(pm[..., 3] > 1 / 255)
        boxes.append(((xs.min() - ox) * s, (ys.min() - oy) * s, (xs.max() + 1 - ox) * s, (ys.max() + 1 - oy) * s))
    boxes = np.array(boxes)
    pad = 6
    left = math.ceil(-boxes[:, 0].min() + pad); top = math.ceil(-boxes[:, 1].min() + pad)
    cw = int(math.ceil(left + boxes[:, 2].max() + pad)); ch = int(math.ceil(top + boxes[:, 3].max() + pad))
    # keep the origin on a pixel corner offset like the stills (fractional origin is fine; use exact values)
    od = os.path.join(W, a.loop)
    os.makedirs(od, exist_ok=True)
    for old in os.listdir(od):
        if old.startswith('frame-'):
            os.remove(os.path.join(od, old))
    sig = max(0.0, 0.5 / s - 0.5)
    for k, (pm, tk, j, fr) in enumerate(outs):
        M = np.array([[s, 0, left - ox * s], [0, s, top - oy * s]], np.float32)
        pmb = cv2.GaussianBlur(pm, (0, 0), sig) if sig > 0.05 else pm
        o = np.clip(cv2.warpAffine(pmb, M, (cw, ch), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=0), 0, 1)
        o = cleanup(o, a.min_piece)
        Image.fromarray(B.to_rgba8(o), 'RGBA').save(os.path.join(od, f'frame-{k:02d}.png'), optimize=True)
    meta = {'loop': a.loop, 'clip': a.clip, 'start': a.start, 'length': a.length, 'frames': a.frames, 'fps': 30,
            'canvas': [cw, ch], 'pxPerUnit': TARGET, 'originPx': [float(left), float(top)], 'videoPxPerUnit': round(ppu_v, 4),
            'scale': round(s, 4), 'keys': keys, 'times': [round(x, 3) for x in times],
            'groundSnapPx': [round(float(v), 2) for v in dy], 'faceDriftPxPerFrame': round(drift, 3),
            'faceFront': [round(float(v), 2) for v in f], 'still': a.still, 'gapScores': gap_scores,
            'samples': [{'k': k, 't': round(tk, 3), 'key': int(j), 'frac': round(fr, 3)} for k, (pm, tk, j, fr) in enumerate(outs)]}
    json.dump(meta, open(os.path.join(od, 'build.json'), 'w'), indent=1)
    print(json.dumps({k: v for k, v in meta.items() if k not in ('samples',)}))


if __name__ == '__main__':
    main()
