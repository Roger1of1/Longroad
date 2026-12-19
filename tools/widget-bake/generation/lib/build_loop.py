"""Turn a chosen cycle of a matted clip into the loop's frames on one common canvas; and the frame helpers the other steps
import (premultiplied RGBA, optical flow, warps, the clean-up).

    build_loop.py --work DIR --lane LANE LOOP CLIP START LENGTH [--frames 30] [--still walk] [--canvas W H]
                  [--origin X Y] [--gain gain.json] [--no-drift]

(The first loops lane's first method; the delivered loops were built with loops/tools/build_walk.py and
loops2/tools/build2.py, which import this file's helpers.)

LOOP     output name (W/LOOP/frame-NN.png)
CLIP     the clip's work folder (W/work/CLIP/matte/NNNN.png, 0-based frame index = file number - 1)
START    first source frame of the cycle (0-based); LENGTH source frames span one cycle (frame START+LENGTH closes it)

Time: output frame k samples source time START + k * LENGTH / FRAMES; between two source frames it is made by
bidirectional optical flow (OpenCV DIS) on premultiplied RGBA, warping both neighbours to the in-between time and blending.
Space: the clip's frames are at the key canvas's scale times the video's size over the key canvas (prep.json), so they are
scaled to 0.48 px a figure unit; the horizontal drift over the cycle (coat centroid at START+LENGTH minus at START) is
removed as a linear ramp; then the cycle's mean coat centroid is put where the still's is relative to its origin, and the
ground (the clip's ground row at frame 0, which is the still's ground line) on the canvas's originPx y.
"""
import argparse, json, os, sys
import numpy as np
import cv2
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import workdir  # noqa: E402
import outfit  # noqa: E402

TARGET = 0.48


def load_pm(path):
    a = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def to_rgba8(pm):
    al = np.clip(pm[..., 3:], 0, 1)
    rgb = np.where(al > 1e-4, pm[..., :3] / np.maximum(al, 1e-4), 0)
    out = np.concatenate([np.clip(rgb, 0, 1), al], -1)
    return (out * 255 + 0.5).astype(np.uint8)


def gray_for_flow(pm):
    # composite on mid grey so the silhouette edge carries structure; 8-bit for DIS
    g = pm[..., :3] + (1 - pm[..., 3:]) * 0.5
    y = 0.299 * g[..., 0] + 0.587 * g[..., 1] + 0.114 * g[..., 2]
    return (np.clip(y, 0, 1) * 255).astype(np.uint8)


DIS = None


def flow(a, b):
    global DIS
    if DIS is None:
        DIS = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_ULTRAFAST + 2)  # MEDIUM
        DIS.setFinestScale(0)
        DIS.setPatchSize(8); DIS.setPatchStride(3)
        DIS.setGradientDescentIterations(25)
        DIS.setVariationalRefinementIterations(10)
    return DIS.calc(a, b, None)


def warp(img, fl):
    h, w = fl.shape[:2]
    gx, gy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    return cv2.remap(img, (gx + fl[..., 0]).astype(np.float32), (gy + fl[..., 1]).astype(np.float32), cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=0)


def inbetween(A, B, t, ga=None, gb=None):
    """Frame at time t in (0,1) between premultiplied A (t=0) and B (t=1)."""
    ga = gray_for_flow(A) if ga is None else ga
    gb = gray_for_flow(B) if gb is None else gb
    f01 = flow(ga, gb)   # A(x) ~ B(x + f01)
    f10 = flow(gb, ga)
    ft0 = -(1 - t) * t * f01 + t * t * f10
    ft1 = (1 - t) * (1 - t) * f01 - t * (1 - t) * f10
    wa, wb = warp(A, ft0), warp(B, ft1)
    return np.clip((1 - t) * wa + t * wb, 0, 1)


def coat_centroid(pm, what='frame'):
    """The anchor garment's centroid (the outfit's `anchor`: the yellow coat for the November child); exits 1 when the
    outfit's hue range finds too few pixels."""
    return outfit.anchor_centroid(pm, what=what)


def shift(pm, dx, dy):
    M = np.array([[1, 0, dx], [0, 1, dy]], np.float32)
    return np.clip(cv2.warpAffine(pm, M, (pm.shape[1], pm.shape[0]), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT,
                                  borderValue=0), 0, 1)


def cleanup(o, min_piece):
    """Premultiplied RGBA at the output scale: the key's cast taken out (outfit.despill: no colour carries more of the key's
    channel than the larger of the other two; the figure has no key-coloured paint, which outfit.check_palette() made sure
    of before generation), and pieces of alpha not joined to the figure and smaller than min_piece px (a speck a warp tore
    off) removed."""
    from scipy import ndimage
    o = outfit.despill(o)
    lab, n = ndimage.label(o[..., 3] > 0.03)
    if n > 1:
        sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
        main_id = int(np.argmax(sizes)) + 1
        for i, sz in enumerate(sizes, start=1):
            if i != main_id and sz < min_piece:
                o[lab == i] = 0
    return o


def pm_of(im):
    a = np.asarray(im.convert('RGBA')).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def ground_row(pm):
    ys = np.where((pm[..., 3] > 0.5).any(1))[0]
    return ys[-1] + 1.0


def main():
    W = workdir.init(None)
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0], epilog=workdir.EPILOG)
    ap.add_argument('loop'); ap.add_argument('clip'); ap.add_argument('start', type=int); ap.add_argument('length', type=float)
    ap.add_argument('--frames', type=int, default=30); ap.add_argument('--still', default=None)
    ap.add_argument('--canvas', type=int, nargs=2); ap.add_argument('--origin', type=float, nargs=2)
    ap.add_argument('--no-drift', action='store_true'); ap.add_argument('--gain', default=None)
    ap.add_argument('--ground', type=float, default=None, help='source ground row (default: frame 0 of the clip)')
    a = ap.parse_args()
    still = a.still or a.loop
    base = os.path.join(W, 'work', a.clip)
    info = json.load(open(workdir.need(os.path.join(base, 'info.json'), f'{a.clip} matte (run lib/extract.py first)')))
    prep = json.load(open(workdir.need(os.path.join(W, 'prep', 'prep.json'), 'prep/prep.json (run the prep step)')))[still]
    vw, vh = info['size']
    kx = vw / prep['canvas'][0]
    ppu_v = prep['pxPerUnit'] * kx
    origin_v = np.array(prep['originPx']) * kx          # where figure space's origin is in the video (frame 0 = the still)
    files = sorted(os.listdir(os.path.join(base, 'matte')))
    pm0 = load_pm(os.path.join(base, 'matte', files[0]))
    coat0 = coat_centroid(pm0)
    gsrc = a.ground if a.ground is not None else ground_row(pm0)
    # source frames needed
    import math
    last = a.start + int(math.ceil(a.length))
    cache = {}

    def src(i):
        if i not in cache:
            cache[i] = load_pm(os.path.join(base, 'matte', files[i]))
        return cache[i]

    c_start = coat_centroid(src(a.start)); c_end = coat_centroid(src(a.start + int(round(a.length))))
    drift = 0.0 if a.no_drift else (c_end[0] - c_start[0]) / a.length    # px per source frame
    # mean coat x over the cycle (drift removed), integer frames
    cx = np.mean([coat_centroid(src(a.start + j))[0] - drift * j for j in range(int(a.length))])
    # still's coat offset from origin, in video px: coat0 - origin_v ; keep it
    target_coat_dx = coat0[0] - origin_v[0]
    s = TARGET / ppu_v
    gain = json.load(open(a.gain)) if a.gain else None
    outs = []
    for k in range(a.frames):
        t = a.start + k * a.length / a.frames
        i0 = int(math.floor(t + 1e-9)); f = t - i0
        if f < 1e-4:
            pm = src(i0)
        elif f > 1 - 1e-4:
            pm = src(i0 + 1)
        else:
            pm = inbetween(src(i0), src(i0 + 1), f)
        # horizontal: source x of origin for this frame
        ox = cx + drift * (t - a.start) - target_coat_dx
        outs.append((pm, ox, t))
    # canvas: scaled frames' union box with the origin at a fixed point
    ws = []
    for pm, ox, t in outs:
        ys, xs = np.where(pm[..., 3] > 1 / 255)
        ws.append(((xs.min() - ox) * s, (ys.min() - gsrc) * s, (xs.max() + 1 - ox) * s, (ys.max() + 1 - gsrc) * s))
    ws = np.array(ws)
    pad = 6
    left = -ws[:, 0].min() + pad; top = -ws[:, 1].min() + pad
    cw = int(math.ceil(left + ws[:, 2].max() + pad)); ch = int(math.ceil(top + ws[:, 3].max() + pad))
    if a.canvas:
        cw, ch = a.canvas
    if a.origin:
        left, top = a.origin
    origin_out = (round(left, 2), round(top, 2))
    od = os.path.join(W, a.loop)
    os.makedirs(od, exist_ok=True)
    for k, (pm, ox, t) in enumerate(outs):
        # affine: out = (src - (ox, gsrc)) * s + (left, top)
        M = np.array([[s, 0, left - ox * s], [0, s, top - gsrc * s]], np.float32)
        # downscale with area filter: prefilter by Gaussian then sample (cv2.warpAffine has no area mode)
        sig = max(0.0, 0.5 / s - 0.5)
        pmb = cv2.GaussianBlur(pm, (0, 0), sig) if sig > 0.05 else pm
        o = cv2.warpAffine(pmb, M, (cw, ch), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
        o = np.clip(o, 0, 1)
        if gain:
            o[..., :3] = np.clip(o[..., :3] * np.array(gain['mul'], np.float32), 0, o[..., 3:])
        Image.fromarray(to_rgba8(o), 'RGBA').save(os.path.join(od, f'frame-{k:02d}.png'), optimize=True)
    meta = {'loop': a.loop, 'clip': a.clip, 'start': a.start, 'length': a.length, 'frames': a.frames, 'fps': 30,
            'canvas': [cw, ch], 'pxPerUnit': TARGET, 'originPx': list(origin_out), 'videoPxPerUnit': round(ppu_v, 4),
            'scale': round(s, 4), 'driftPxPerSourceFrame': round(drift, 3), 'sourceGroundRow': gsrc, 'still': still}
    json.dump(meta, open(os.path.join(od, 'build.json'), 'w'), indent=1)
    print(json.dumps(meta))


if __name__ == '__main__':
    main()
