"""Grade a child key painting to the November child's hues (the lead's review of 27 November 2026, 19:45 Seattle: the
jumper must be her warm, saturated yellow, the scarf a full red, the trousers a darker brown).

    child_grade.py --work DIR IN OUT [REF]      (W = DIR/ages; IN, OUT in W/clips or paths, RGB on the blue key or matted RGBA; REF default prep/child-run-key.jpg)

Per pixel, in HSV: the jumper's pixels (child_measure.py's yellow, above 62 % of the figure's height) have saturation and value scaled by REF's mean over IN's;
the scarf's (its red) likewise; the shoes in the bottom quarter that lean purple (hue 230-345) keep 35 % of their saturation, so they read
grey as hers do; the trousers (brown, hue 5-35, saturation over 0.25, value under 0.8, in the lower half of
the figure) value x 0.85. Nothing above the scarf (the head) is touched. Hue is left alone (both within 2 degrees). The brushwork is kept: only gains, no flat fill.
Prints the measurements of IN, OUT and REF.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import child_measure as CM  # noqa: E402
from child_compose import figure_mask  # noqa: E402

W = workdir.init('ages')


def main():
    args = workdir.positional(__doc__, 2, 3)
    res = lambda p: p if os.path.exists(p) else os.path.join(W, 'clips', p)
    src, out = res(args[0]), args[1] if os.path.isabs(args[1]) else os.path.join(W, 'clips', args[1])
    ref = args[2] if len(args) > 2 else os.path.join(W, 'prep', 'child-run-key.jpg')
    mi, mr = CM.measure(src), CM.measure(ref)
    im = Image.open(src)
    alpha = np.asarray(im.convert('RGBA'))[..., 3] if im.mode == 'RGBA' else None
    rgb = np.asarray(im.convert('RGB'))
    fig = alpha > 128 if alpha is not None else figure_mask(rgb)
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    ys = np.nonzero(fig.any(1))[0]; top, bot = ys[0], ys[-1]
    yel = fig & (h >= 35) & (h <= 60) & (s > 0.15) & (v > 0.5)
    red = fig & ((h < 7) | (h > 345)) & (s > 0.4) & (v > 0.35)
    brown = fig & (h >= 5) & (h <= 35) & (s > 0.25) & (v < 0.8) & ~yel & ~red
    brown[:top + (bot - top) // 2] = False
    yel[:top + mi['headH']] = False; red[:top + mi['headH']] = False      # never the hair or the face
    yel[top + int(0.62 * (bot - top)):] = False      # the jumper ends above 62 % of the height; the trousers' olive highlights stay
    shoes = fig & (h >= 230) & (h <= 345) & (s > 0.06)      # the far shoe goes mauve when it lifts (child-run3-2s frames 0, 10)
    shoes[:top + int(0.75 * (bot - top))] = False
    for m, ks, kv in ((shoes, 0.35, 1.0), (yel, mr['jumper']['sat'] / mi['jumper']['sat'], mr['jumper']['val'] / mi['jumper']['val']),
                      (red, mr['scarf']['sat'] / mi['scarf']['sat'], mr['scarf']['val'] / mi['scarf']['val']),
                      (brown, 1.0, 0.85)):
        hsv[..., 1][m] = np.clip(hsv[..., 1][m] * ks, 0, 255)
        hsv[..., 2][m] = np.clip(hsv[..., 2][m] * kv, 0, 255)
    graded = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB_FULL)
    if alpha is not None:
        Image.fromarray(np.dstack([graded, alpha]), 'RGBA').save(out)    # a matted frame keeps its alpha
    else:
        Image.fromarray(graded).save(out)
    for p in (src, out, ref):
        print(json.dumps(CM.measure(p)))


if __name__ == '__main__':
    main()
