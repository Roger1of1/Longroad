"""Take out the jump a loop's scarf makes at its seam, when the body repeats but the scarf does not (middle-walk-v1 and -v2:
the scarf moves to its own rhythm, and no cut of either clip repeats it; Roger, 26 November 2026: "围巾有点卡顿").

    scarf_seam.py --work DIR LOOP NEXT          (W = DIR/ages)

LOOP: W/LOOP/frame-00..29.png, a built loop. NEXT: a build of the same clip, cut and canvas with --frames 31 and the length
scaled by 31/30 (build_walk.py), whose frame-30.png is the frame that would follow frame 29: where the scarf is at the seam.
Optical flow (DIS) from frame 0 to that frame gives the scarf's jump; frame k is moved by k/30 of it, only inside a feathered
mask of the scarf's red (in frame k, in frame 0 and in NEXT's frame 30), so the jump is spread evenly over the second and the
body is untouched. Writes the frames back in place and adds "scarfSeam" (the jump's size, the steps at the seam before and
after) to W/LOOP/build.json. Exit codes: 0 done, 1 an input is missing, 2 usage.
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
N = 30


def load(path):
    return np.asarray(Image.open(workdir.need(path, 'a loop frame')).convert('RGBA')).astype(np.float32)


def grey(a):
    pm = a[..., :3] * (a[..., 3:4] / 255.0) + 255.0 * (1 - a[..., 3:4] / 255.0)
    return cv2.cvtColor(pm.astype(np.uint8), cv2.COLOR_RGB2GRAY)


def red(a):
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    return (r > 140) & (g < 110) & (b < 110) & (r - g > 60) & (al > 64)


def step(a, b):
    return float(np.abs(a - b)[..., :3].mean())


def main():
    loop, nxt = workdir.positional(__doc__, 2, 2)
    frames = [load(os.path.join(W, loop, f'frame-{k:02d}.png')) for k in range(N)]
    raw = load(os.path.join(W, nxt, 'frame-30.png'))
    o_loop = json.load(open(os.path.join(W, loop, 'build.json')))['originPx']
    o_next = json.load(open(os.path.join(W, nxt, 'build.json')))['originPx']
    dx, dy = round(o_loop[0] - o_next[0]), round(o_loop[1] - o_next[1])
    if abs(o_loop[0] - o_next[0] - dx) > 0.01 or abs(o_loop[1] - o_next[1] - dy) > 0.01:
        workdir.fail(f'{nxt} is not on the loop\'s pixel grid (origins {o_next} and {o_loop}): build it from the same clip')
    after = np.zeros_like(frames[0])                       # NEXT's frame 30 placed on the loop's canvas by the origins
    h0, w0 = after.shape[:2]
    ys, xs = slice(max(0, dy), min(h0, dy + raw.shape[0])), slice(max(0, dx), min(w0, dx + raw.shape[1]))
    after[ys, xs] = raw[ys.start - dy:ys.stop - dy, xs.start - dx:xs.stop - dx]
    dis = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    flow = dis.calc(grey(frames[0]), grey(after), None)          # frame0(x) ~ after(x + flow(x))
    h, w = frames[0].shape[:2]
    gx, gy = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    base = red(frames[0]) | red(after)
    before = step(frames[N - 1], frames[0])
    out = []
    for k, f in enumerate(frames):
        t = k / N
        m = (base | red(f)).astype(np.uint8)
        m = cv2.dilate(m, np.ones((9, 9), np.uint8))
        m = cv2.GaussianBlur(m.astype(np.float32), (0, 0), 4)[..., None]
        moved = cv2.remap(f, gx + t * flow[..., 0], gy + t * flow[..., 1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
        out.append(m * moved + (1 - m) * f)
    # the seam now runs from (frame 29 moved by 29/30 of the jump) to frame 0
    after_step = step(out[N - 1], out[0])
    steps = [step(out[k], out[k + 1]) for k in range(N - 1)]
    for k, f in enumerate(out):
        Image.fromarray(np.clip(f + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(os.path.join(W, loop, f'frame-{k:02d}.png'))
    bj = os.path.join(W, loop, 'build.json')
    info = json.load(open(bj))
    jump = float(np.hypot(flow[..., 0], flow[..., 1])[base].mean()) if base.any() else 0.0
    info['scarfSeam'] = {'next': nxt, 'meanJumpPx': round(jump, 2), 'seamStepBefore': round(before, 3),
                         'seamStepAfter': round(after_step, 3), 'medianStep': round(float(np.median(steps)), 3)}
    json.dump(info, open(bj, 'w'), indent=1)
    print(json.dumps(info['scarfSeam']))


if __name__ == '__main__':
    main()
