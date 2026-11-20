"""Anchor a built loop on the shipped still: anchor.py --work DIR LOOP [--sigma 3] [--tol 0.12]

Frame 0 of a Veo loop is Veo's re-encoding of the still (a little softer, its outline a little heavier, matted from the key).
The correction C = still - frame 0 (premultiplied RGBA, on the loop canvas with the still at stillOffsetPx) is carried into
every frame k along the motion: C is warped by the optical flow from frame k to frame 0 (DIS, alpha-weighted Gaussian smoothing
SIGMA px) and added to frame k, weighted by a confidence that falls to 0 where frame 0 warped the same way does not match frame
k (photometric error above TOL), so a mis-tracked edge gets no correction rather than a misplaced one. Frame 0 becomes the
still exactly; the still's line and colour travel with the motion in every frame.
The un-anchored frames are kept in work/built/LOOP/. build.json gains 'anchor' with the numbers.
"""
import argparse, json, os, shutil, sys
import numpy as np
import cv2
from PIL import Image
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import build_loop as B  # noqa: E402
W = workdir.init('loops2')
REPO = workdir.REPO


def pm_of(im):
    a = np.asarray(im.convert('RGBA')).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0], epilog=workdir.EPILOG); ap.add_argument('loop')
    ap.add_argument('--sigma', type=float, default=3.0); ap.add_argument('--tol', type=float, default=0.12)
    a = ap.parse_args()
    d = workdir.need(os.path.join(W, a.loop), f'loop {a.loop} (run build2.py first)')
    keep = os.path.join(W, 'work', 'built', a.loop)
    if not os.path.isdir(keep):
        shutil.copytree(d, keep)
    b = json.load(open(os.path.join(keep, 'build.json')))
    names = sorted(f for f in os.listdir(keep) if f.startswith('frame-'))
    F = [pm_of(Image.open(os.path.join(keep, f))) for f in names]
    still = Image.open(os.path.join(REPO, b['still'])).convert('RGBA')
    laid = Image.new('RGBA', Image.open(os.path.join(keep, names[0])).size, (0, 0, 0, 0))
    laid.alpha_composite(still, tuple(b['stillOffsetPx']))
    S = pm_of(laid)
    C = S - F[0]
    g0 = B.gray_for_flow(F[0])
    confs = []
    for k, Fk in enumerate(F):
        if k == 0:
            out = S
            confs.append(1.0)
        else:
            fl = B.flow(B.gray_for_flow(Fk), g0)          # Fk(x) ~ F0(x + fl(x))
            wgt = cv2.GaussianBlur(np.maximum(Fk[..., 3], F[0][..., 3]), (0, 0), 1.0) + 1e-3
            fl = (cv2.GaussianBlur(fl * wgt[..., None], (0, 0), a.sigma) / cv2.GaussianBlur(wgt, (0, 0), a.sigma)[..., None]).astype(np.float32)
            F0w = B.warp(F[0], fl)
            err = cv2.GaussianBlur(np.abs(F0w - Fk).max(-1), (0, 0), 1.0)
            conf = np.clip(1 - err / a.tol, 0, 1)
            conf = cv2.GaussianBlur(conf, (0, 0), 1.0)[..., None]
            Cw = B.warp(C, fl)
            out = np.clip(Fk + conf * Cw, 0, 1)
            out[..., :3] = np.minimum(out[..., :3], out[..., 3:])     # premultiplied: colour never above alpha
            confs.append(float(conf[(Fk[..., 3] > 0.5)].mean()))
        rgba = B.to_rgba8(out)
        Image.fromarray(rgba, 'RGBA').save(os.path.join(d, names[k]), optimize=True)
    f0 = pm_of(Image.open(os.path.join(d, names[0])))
    b['anchor'] = {'sigma': a.sigma, 'tol': a.tol, 'meanConfidenceOnPaint': [round(c, 3) for c in confs],
                   'frame0VsStillAfter': round(float(np.abs(f0 - S).max()) * 255, 3)}
    json.dump(b, open(os.path.join(d, 'build.json'), 'w'), indent=1)
    print(a.loop, 'anchored; frame 0 vs still max', b['anchor']['frame0VsStillAfter'], 'levels; mean confidence',
          round(float(np.mean(confs[1:])), 3), 'min', round(min(confs[1:]), 3))


if __name__ == '__main__':
    main()
