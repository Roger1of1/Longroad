"""Open a blinking eye in a clip's matted frames by laying a neighbouring open-eyed frame's head over the blink (child-run-v3
blinks at source frames 60-64 and 79-85; the 2 s loop of three cycles needs 6-76, so the blink at 60-64 is mended; Veo
blinks although the prompt says it must not).

    eye_open.py --work DIR CLIP DONOR FRAME [FRAME ...]     (W = DIR/ages; frames are 0-based source indices, files
                                                            W/work/CLIP/matte/NNNN.png with NNNN = index + 1)

Tried first and dropped: moving the eye alone (a box, then only its dark shape): the head bobs 20-30 px over these frames
and the closed eye could not be found reliably, so the eye landed beside it.
The donor's head: its figure pixels above the scarf's top row (child_measure.py's red, in the figure's top 40 %), within
150 px behind its front-most column. Per frame it is placed by normalised correlation of the head's grey picture within 40
px, then laid over the frame (alpha-composited, the bottom 8 rows blended into the frame's own neck and scarf). Records the
offsets and match scores in W/work/CLIP/eye_open.json. Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402

W = workdir.init('ages')


def head_box(a):
    op = a[..., 3] > 128
    ys = np.nonzero(op.any(1))[0]; t0 = ys[0]; H = ys[-1] - t0
    right = int(np.nonzero(op[t0:t0 + 200].any(0))[0].max())
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3].astype(np.uint8)), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    red = op & ((h < 7) | (h > 345)) & (s > 0.5) & (v > 0.45)
    red[:, :right - 150] = False
    ry = np.nonzero(red[t0:t0 + int(0.4 * H)].sum(1) > 8)[0]
    neck = t0 + int(ry[0])
    top = int(np.nonzero(op[:, right - 150:right + 1].any(1))[0][0])
    return top, neck, right - 150, right + 1


def main():
    args = workdir.positional(__doc__, 3, 40)
    clip, donor, frames = args[0], int(args[1]), [int(a) for a in args[2:]]
    d = os.path.join(W, 'work', clip, 'matte')
    path = lambda i: os.path.join(d, f'{i + 1:04d}.png')
    for i in [donor] + frames:
        if not os.path.exists(path(i)):
            print('missing', path(i)); sys.exit(1)
    dn = np.asarray(Image.open(path(donor)).convert('RGBA')).astype(np.float32)
    t, n, x0, x1 = head_box(dn)
    head = dn[t:n, x0:x1].copy()
    ramp = np.ones(head.shape[0], np.float32); ramp[-8:] = np.linspace(1, 0, 8)
    head[..., 3] *= ramp[:, None]
    tpl = cv2.cvtColor(np.ascontiguousarray(dn[t:n, x0:x1, :3].astype(np.uint8)), cv2.COLOR_RGB2GRAY)
    log = []
    for i in frames:
        a = np.asarray(Image.open(path(i)).convert('RGBA')).astype(np.float32)
        g = cv2.cvtColor(np.ascontiguousarray(a[..., :3].astype(np.uint8)), cv2.COLOR_RGB2GRAY)
        sy, sx = max(0, t - 40), max(0, x0 - 40)
        win = g[sy:n + 40, sx:x1 + 40]
        res = cv2.matchTemplate(win, tpl, cv2.TM_CCOEFF_NORMED)
        _, score, _, loc = cv2.minMaxLoc(res)
        ty, tx = sy + loc[1], sx + loc[0]
        dst = a[ty:ty + head.shape[0], tx:tx + head.shape[1]]
        al = head[..., 3:4] / 255
        da = dst[..., 3:4] / 255
        oa = al + da * (1 - al)
        rgb = (head[..., :3] * al + dst[..., :3] * da * (1 - al)) / np.maximum(oa, 1e-3)
        a[ty:ty + head.shape[0], tx:tx + head.shape[1]] = np.concatenate([rgb, oa * 255], 2)
        Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(path(i))
        log.append({'frame': i, 'dx': int(tx - x0), 'dy': int(ty - t), 'match': round(float(score), 3)})
    rec = {'donor': donor, 'headBox': [int(x0), int(t), int(x1), int(n)], 'frames': log}
    json.dump(rec, open(os.path.join(W, 'work', clip, 'eye_open.json'), 'a'), indent=1)
    print(json.dumps(rec))


if __name__ == '__main__':
    main()
