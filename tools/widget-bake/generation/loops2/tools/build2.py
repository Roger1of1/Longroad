"""Build a gentle out-and-back loop from the first moments of a matted Veo clip whose first frame is the still.

    build2.py LOOP CLIP --length L [--frames 30] [--flow-sigma 6] [--start 0]

Time: output frame k shows source time START + L * (1 - cos(2 pi k / FRAMES)) / 2: frame 0 is the clip's first frame (the
still), the motion peaks at the middle frame and slows to rest at both turns, so the loop closes on the drawing.
Each output frame is the nearer source frame moved to its time by its own optical flow (OpenCV DIS), the flow smoothed with an
alpha-weighted Gaussian (FLOW_SIGMA video px); no blending of two pictures.
Space: the video canvas is the key canvas (prep/prep.json, 0.72 px a unit); the clip's frame 0 is registered to the key
still's alpha (ECC, translation) and that one shift applied to every frame; then each frame is scaled to 0.48 px a unit onto one
canvas (the union of every frame's paint plus 6 px) whose origin pixel has the same fractional part as the shipped still's, so
the still lies on the canvas at a whole-pixel offset. Key spill (blue above max(red, green)) and detached specks under 40 px
are removed. Writes W/LOOP/frame-NN.png and W/LOOP/build.json (sampling, shift, frame 0 against the shipped still).
"""
import argparse, json, math, os, sys
import numpy as np
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_loop as B  # noqa: E402

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = '/home/user/Longroad/Widget/DrawnFigure'
TARGET = 0.48
STILL_KEY = {'standYawn': 'standingYawn', 'seated': 'seated', 'seatedYawn': 'seatedYawn', 'knees': 'knees'}


def shift(pm, dx, dy):
    M = np.array([[1, 0, dx], [0, 1, dy]], np.float32)
    return np.clip(cv2.warpAffine(pm, M, (pm.shape[1], pm.shape[0]), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT,
                                  borderValue=0), 0, 1)


def cleanup(o, min_piece):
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


def register(still_a, frame_a):
    """Translation (dx, dy) that moves frame_a onto still_a (ECC on blurred alpha)."""
    a = cv2.GaussianBlur(still_a.astype(np.float32), (0, 0), 1.0)
    b = cv2.GaussianBlur(frame_a.astype(np.float32), (0, 0), 1.0)
    warp = np.eye(2, 3, dtype=np.float32)
    _, warp = cv2.findTransformECC(a, b, warp, cv2.MOTION_TRANSLATION,
                                   (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6), None, 5)
    # ECC: b(x + w) ~ a(x); so frame moved by -w lands on the still
    return -float(warp[0, 2]), -float(warp[1, 2])


def smooth_flow(fl, alpha, sigma):
    if sigma <= 0:
        return fl
    wgt = cv2.GaussianBlur(alpha, (0, 0), 1.5) + 1e-3
    num = cv2.GaussianBlur(fl * wgt[..., None], (0, 0), sigma)
    den = cv2.GaussianBlur(wgt, (0, 0), sigma)
    return (num / den[..., None]).astype(np.float32)


def pm_of(im):
    a = np.asarray(im.convert('RGBA')).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('loop'); ap.add_argument('clip')
    ap.add_argument('--length', type=float, required=True); ap.add_argument('--start', type=int, default=0)
    ap.add_argument('--frames', type=int, default=30); ap.add_argument('--flow-sigma', type=float, default=6.0)
    ap.add_argument('--min-piece', type=int, default=40)
    ap.add_argument('--out', default=None, help='output folder name (default LOOP)')
    ap.add_argument('--pin', type=float, default=0.0,
                    help='the lowest PIN fraction of frame 0\'s paint height is frame 0 in every frame (feet, seat), feathered '
                         'over --feather px above it')
    ap.add_argument('--feather', type=float, default=10.0)
    ap.add_argument('--blend', action='store_true',
                    help='in-betweens by bidirectional flow, both neighbours warped to the time and blended (smoother for small '
                         'motion) instead of the nearer one warped')
    ap.add_argument('--step', type=int, default=1, help='key every STEP source frames (2 for a clip drawn on twos)')
    a = ap.parse_args()
    base = os.path.join(W, 'work', a.clip)
    info = json.load(open(os.path.join(base, 'info.json')))
    prep = json.load(open(os.path.join(W, 'prep', 'prep.json')))[a.loop]
    if list(info['size']) != list(prep['canvas']):
        raise SystemExit(f"video {info['size']} is not the key canvas {prep['canvas']}")
    files = sorted(os.listdir(os.path.join(base, 'matte')))
    n = int(math.ceil(a.start + a.length))
    keys = list(range(a.start, n + 1, a.step))
    if keys[-1] < a.start + a.length:
        keys.append(keys[-1] + a.step)
    pms = {k: B.load_pm(os.path.join(base, 'matte', files[k])) for k in keys}
    still_in = B.load_pm(os.path.join(W, 'prep', f'{a.loop}-in.png'))
    dx, dy = register(still_in[..., 3], pms[keys[0]][..., 3])
    for k in keys:
        pms[k] = shift(pms[k], dx, dy)
    # flow from each key to its neighbours, smoothed
    gray = {k: B.gray_for_flow(pms[k]) for k in keys}
    flows = {}
    def fl(i, j):
        if (i, j) not in flows:
            flows[(i, j)] = smooth_flow(B.flow(gray[i], gray[j]), pms[i][..., 3], a.flow_sigma)
        return flows[(i, j)]
    sample_t = [a.start + a.length * (1 - math.cos(2 * math.pi * k / a.frames)) / 2 for k in range(a.frames)]
    outs = []
    for tk in sample_t:
        i = min(int(math.floor((tk - keys[0]) / a.step)), len(keys) - 2)
        j, j1 = keys[i], keys[i + 1]
        fr = (tk - j) / a.step
        if fr < 1e-4:
            pm = pms[j]; nn, d = j, 0.0
        elif fr > 1 - 1e-4:
            pm = pms[j1]; nn, d = j1, 0.0
        elif a.blend:
            f01, f10 = fl(j, j1), fl(j1, j)
            ft0 = -(1 - fr) * fr * f01 + fr * fr * f10
            ft1 = (1 - fr) * (1 - fr) * f01 - fr * (1 - fr) * f10
            pm = np.clip((1 - fr) * B.warp(pms[j], ft0) + fr * B.warp(pms[j1], ft1), 0, 1)
            nn, d = j, fr
        else:
            if fr <= 0.5:
                nn, o, d = j, j1, fr
            else:
                nn, o, d = j1, j, 1 - fr
            pm = B.warp(pms[nn], -d * fl(nn, o))
        outs.append((pm, tk, nn, d))
    # scale to the still's 0.48 px a unit on one canvas
    ppu_v = prep['pxPerUnit']
    s = TARGET / ppu_v
    ox, oy = prep['originPx']
    fig = json.load(open(os.path.join(REPO, 'drawn-figure.json')))['drawings'][STILL_KEY[a.loop]]
    sox, soy = fig['originPx']
    fx, fy = sox - math.floor(sox), soy - math.floor(soy)
    boxes = []
    for pm, *_ in outs:
        ys, xs = np.where(pm[..., 3] > 1 / 255)
        boxes.append(((xs.min() - ox) * s, (ys.min() - oy) * s, (xs.max() + 1 - ox) * s, (ys.max() + 1 - oy) * s))
    boxes = np.array(boxes)
    still_im = Image.open(os.path.join(REPO, fig['file'])).convert('RGBA')
    pad = 6
    # the canvas must also hold the still where frame 0 is (its own box, same origin)
    left = math.ceil(max(-boxes[:, 0].min(), sox) + pad - fx) + fx
    top = math.ceil(max(-boxes[:, 1].min(), soy) + pad - fy) + fy
    cw = int(math.ceil(left + max(boxes[:, 2].max(), still_im.width - sox) + pad))
    ch = int(math.ceil(top + max(boxes[:, 3].max(), still_im.height - soy) + pad))
    od = os.path.join(W, a.out or a.loop)
    os.makedirs(od, exist_ok=True)
    for old in os.listdir(od):
        if old.startswith('frame-'):
            os.remove(os.path.join(od, old))
    sig = max(0.0, 0.5 / s - 0.5)
    frames = []
    first = None
    pin_w = None
    for k, (pm, tk, nn, d) in enumerate(outs):
        M = np.array([[s, 0, left - ox * s], [0, s, top - oy * s]], np.float32)
        pmb = cv2.GaussianBlur(pm, (0, 0), sig) if sig > 0.05 else pm
        o = np.clip(cv2.warpAffine(pmb, M, (cw, ch), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT, borderValue=0), 0, 1)
        o = cleanup(o, a.min_piece)
        if first is None:
            first = o
            if a.pin > 0:
                ys = np.where(o[..., 3].max(1) > 0.5)[0]
                pin_y = ys[-1] - a.pin * (ys[-1] - ys[0])
                yy = np.arange(ch, dtype=np.float32)
                pin_w = np.clip((yy - (pin_y - a.feather)) / a.feather, 0, 1)[:, None, None]   # 1 below pin_y
        elif pin_w is not None:
            o = pin_w * first + (1 - pin_w) * o
        rgba = B.to_rgba8(o)
        Image.fromarray(rgba, 'RGBA').save(os.path.join(od, f'frame-{k:02d}.png'), optimize=True)
        frames.append(rgba)
    # frame 0 against the shipped still laid at its whole-pixel offset
    offx, offy = int(round(left - sox)), int(round(top - soy))
    laid = Image.new('RGBA', (cw, ch), (0, 0, 0, 0)); laid.alpha_composite(still_im, (offx, offy))
    P0 = pm_of(Image.fromarray(frames[0], 'RGBA')); PS = pm_of(laid)
    d0 = float(np.abs(P0 - PS).mean() * 255)
    ia = (P0[..., 3] > 0.5) | (PS[..., 3] > 0.5)
    d0_in = float(np.abs(P0 - PS)[ia].mean() * 255)
    alpha_iou = float(((P0[..., 3] > 0.5) & (PS[..., 3] > 0.5)).sum() / max(1, ia.sum()))
    meta = {'loop': a.loop, 'clip': a.clip, 'start': a.start, 'length': a.length, 'keys': keys, 'step': a.step, 'frames': a.frames, 'fps': 30,
            'canvas': [cw, ch], 'pxPerUnit': TARGET, 'originPx': [round(left, 4), round(top, 4)], 'videoPxPerUnit': ppu_v,
            'scale': round(s, 4), 'blend': a.blend, 'pin': a.pin, 'feather': a.feather, 'registerShiftVideoPx': [round(dx, 3), round(dy, 3)], 'flowSigma': a.flow_sigma,
            'still': f"Widget/DrawnFigure/{fig['file']}", 'stillOffsetPx': [offx, offy],
            'frame0VsStill': {'meanAbsLevelsCanvas': round(d0, 3), 'meanAbsLevelsOnPaint': round(d0_in, 3),
                              'alphaIoU': round(alpha_iou, 4)},
            'samples': [{'k': k, 't': round(tk, 3), 'src': int(nn), 'warp': round(d, 3)} for k, (pm, tk, nn, d) in enumerate(outs)]}
    json.dump(meta, open(os.path.join(od, 'build.json'), 'w'), indent=1)
    print(json.dumps({k: v for k, v in meta.items() if k != 'samples'}))


if __name__ == '__main__':
    main()
