"""Paint out the small light-blue dot on the older man's ear in a loop (the lead's review of round 5, item 3: not in the
illustrator's painting, ages/out/prep/old-ref-upper.png, where no earring is drawn).

    ear_dot.py --work DIR LOOP [--ref 0 --x 178 --y 80]     (W = DIR/ages)

The dot is a hole in the matte, not paint (old-walk3-3s frame 0, x 176-180, y 77-83: alpha down to 2 inside opaque skin,
so the sky shows through as a pale blue-grey spot; most likely a light earring the generator drew, keyed out with the blue).
It is found in each frame by matching the 25 x 25 px round it in frame REF (grey, normalised correlation, within 15 px of the
last place). Within 4.5 px of the match, the pixels under alpha 250, grown by 1 px, are made opaque and their colour filled from
the skin round them (OpenCV Telea inpainting, radius 3 px).
Prints and records per frame the pixels filled in W/LOOP/build.json ("earDot"). Writes the frames in place.
Exit codes: 0 done, 1 an input is missing, 2 usage.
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


def opt(name, default):
    v = workdir._take(name)
    return type(default)(v) if v is not None else default


def main():
    ref, x, y = opt('--ref', 0), opt('--x', 178), opt('--y', 80)
    (loop,) = workdir.positional(__doc__, 1, 1)
    d = os.path.join(W, loop)
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    load = lambda k: np.asarray(Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA')).copy()
    grey = lambda a: cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2GRAY)
    tpl = grey(load(ref))[y - 12:y + 13, x - 12:x + 13]
    filled, where = [], []
    cx, cy = x, y
    for k in list(range(ref, n)) + list(range(0, ref)):
        p = os.path.join(d, f'frame-{k:02d}.png')
        a = load(k)
        g = grey(a)
        win = g[cy - 27:cy + 28, cx - 27:cx + 28]
        res = cv2.matchTemplate(win, tpl, cv2.TM_CCOEFF_NORMED)
        _, score, _, loc = cv2.minMaxLoc(res)
        nx, ny = cx - 27 + loc[0] + 12, cy - 27 + loc[1] + 12
        if score > 0.5:
            cx, cy = nx, ny
        yy, xx = np.mgrid[0:g.shape[0], 0:g.shape[1]]
        disc = (xx - cx) ** 2 + (yy - cy) ** 2 <= 4.5 ** 2
        m = (disc & (a[..., 3] < 250)).astype(np.uint8)
        m = cv2.dilate(m, np.ones((3, 3), np.uint8)) & disc.astype(np.uint8)
        if m.any():
            rgb = np.ascontiguousarray(a[..., :3])
            out = cv2.inpaint(cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR), m, 3, cv2.INPAINT_TELEA)
            a[..., :3] = cv2.cvtColor(out, cv2.COLOR_BGR2RGB)
            a[..., 3][m > 0] = 255
            Image.fromarray(a, 'RGBA').save(p)
        filled.append((k, int(m.sum()), round(float(score), 2), cx, cy))
    filled.sort()
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path))
    info['earDot'] = {'ref': ref, 'at': [x, y], 'perFrame': [{'frame': k, 'filledPx': v, 'match': s_, 'x': fx, 'y': fy}
                                                             for k, v, s_, fx, fy in filled]}
    json.dump(info, open(info_path, 'w'), indent=1)
    px = [v for _, v, _, _, _ in filled]; sc = [s_ for _, _, s_, _, _ in filled]
    print(f'{loop}: ear dot filled in {sum(1 for v in px if v)} of {n} frames, {min(px)}-{max(px)} px; match {min(sc)}-{max(sc)}')


if __name__ == '__main__':
    main()
