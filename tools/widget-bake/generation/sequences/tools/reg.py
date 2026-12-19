"""Register a clip's first and last frames on its two inputs: reg.py --work DIR CLIP FIRST_INPUT LAST_INPUT

Inputs are prep names (W/prep/<name>-in.png). ECC (translation) on alpha, then the height of the figure's box compared (a scale
check). Writes W/work/CLIP/reg.json: per end, shift (dx, dy) in video px that moves the clip frame onto the input, the box
heights, and the mean absolute difference (premultiplied RGBA, levels over the figure's box) before and after the shift.
Exit codes: 0 done, 1 an input is missing or a check failed, 2 usage.
"""
import json, os, sys
import numpy as np
import cv2
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402


def ecc(src, ref):
    """Shift (dx, dy) so that src shifted by it matches ref (alpha)."""
    warp = np.eye(2, 3, dtype=np.float32)
    a = cv2.GaussianBlur(src[..., 3], (0, 0), 1.5); b = cv2.GaussianBlur(ref[..., 3], (0, 0), 1.5)
    crit = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6)
    _, warp = cv2.findTransformECC(b, a, warp, cv2.MOTION_TRANSLATION, crit, None, 5)
    # warp maps ref coords -> src coords: src(x + w) ~ ref(x); so shift src by -w
    return -float(warp[0, 2]), -float(warp[1, 2])


def box(pm):
    ys, xs = np.where(pm[..., 3] > 0.5)
    return [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]


def main(clip, first, last):
    base = os.path.join(L.W, 'work', clip)
    files = sorted(os.listdir(os.path.join(base, 'matte')))
    out = {}
    for end, name, f in (('first', first, files[0]), ('last', last, files[-1])):
        ref = L.load_pm(os.path.join(L.W, 'prep', f'{name}-in.png'))
        src = L.load_pm(os.path.join(base, 'matte', f))
        dx, dy = ecc(src, ref)
        sh = L.affine(src, [[1, 0, dx], [0, 1, dy]], (src.shape[1], src.shape[0]))
        bb = box(ref)
        y0, y1, x0, x1 = bb[1] - 10, bb[3] + 10, bb[0] - 10, bb[2] + 10
        before = float(np.abs(src - ref)[y0:y1, x0:x1].mean() * 255)
        after = float(np.abs(sh - ref)[y0:y1, x0:x1].mean() * 255)
        out[end] = dict(input=name, frame=f, shift=[round(dx, 3), round(dy, 3)], inputBox=bb, clipBox=box(src),
                        madBefore=round(before, 3), madAfter=round(after, 3))
    json.dump(out, open(os.path.join(base, 'reg.json'), 'w'), indent=1)
    print(json.dumps(out))


if __name__ == '__main__':
    main(*L.workdir.positional(__doc__, 3, 3))
