"""Take the colour swing out of the child's trousers in a loop, and bring the scarf's tail to the November red (the lead's
review of child-run4-2s, 27 November 2026, 22:45 Seattle: inside each step the shins carry olive-gold patches, frame 15's far
shin nearly the jumper's yellow, then plain dark brown again by 16-18: six times in two seconds, read as flicker).

    trouser_tone.py --work DIR LOOP [--pull 1.0] [--sat-cap 1.15] [--tail 0]     (W = DIR/ages)

- Trousers, per frame: figure pixels below the jumper's hem (the lowest row, in the top 68 % of the figure, with 15 or
  more jumper pixels: hue 35-60, saturation over 0.3, value over 0.8; a gold shin must not pass for the jumper), hue 0-70,
  saturation over 0.12, value over 0.12, not the pale socks (saturation under 0.3 and value over 0.75), above
  the shoes (the grey-olive pixels under saturation 0.25 in the bottom 12 % stay out, as do any with value under 0.12).
- The target: the median hue and saturation of those pixels over the whole loop (one brown for every frame). Each pixel's hue
  moves PULL of the way to it (1.0: all the way, on the circle) and its saturation is capped at SAT-CAP x the median;
  value is left alone, so the washes stay as light and dark.
- Tail (when --tail is not 0, e.g. 1.3): the scarf's red pixels (hue 330-20, saturation over 0.08) left of the head's back
  (the figure's left-most column in the rows above the scarf, found with child_measure.py's strict red) take saturation x TAIL + 0.08 (at most 0.80) and value x 0.92. The
  collar, by the neck, is not touched.
Writes the frames in place; prints and records per frame the trousers' mean hue and saturation before and after, and the
largest frame-to-frame jump, in W/LOOP/build.json ("trouserTone"). Exit codes: 0 done, 1 an input is missing, 2 usage.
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


def hsv_of(a):
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    return hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255


def trousers(a):
    h, s, v = hsv_of(a)
    fig = a[..., 3] > 128
    ys = np.nonzero(fig.any(1))[0]; top, bot = ys[0], ys[-1]
    jump = fig & (h >= 35) & (h <= 60) & (s > 0.3) & (v > 0.8)
    jump[top + int(0.68 * (bot - top)):] = False        # a gold shin is not the jumper
    rows = np.nonzero(jump.sum(1) >= 15)[0]
    hem = rows.max() if len(rows) else top + int(0.6 * (bot - top))
    socks = (s < 0.3) & (v > 0.75)
    m = fig & (h <= 70) & (s > 0.12) & (v > 0.12) & ~socks
    m[:hem + 1] = False
    shoe_zone = np.zeros_like(m); shoe_zone[bot - int(0.12 * (bot - top)):] = True
    m &= ~(shoe_zone & (s < 0.25))
    return m, (h, s, v)


def circ_mean(deg):
    r = np.radians(deg)
    return float(np.degrees(np.arctan2(np.sin(r).mean(), np.cos(r).mean())) % 360)


def main():
    pull, cap, tail = opt('--pull', 1.0), opt('--sat-cap', 1.15), opt('--tail', 0.0)
    (loop,) = workdir.positional(__doc__, 1, 1)
    d = os.path.join(W, loop)
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    fr = [np.asarray(Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA')).copy() for k in range(n)]
    allh, alls = [], []
    for a in fr:
        m, (h, s, v) = trousers(a)
        allh.append(h[m]); alls.append(s[m])
    H = np.concatenate(allh); Sx = np.concatenate(alls)
    th = circ_mean(H)   # the trousers' brown (the median of a hue cluster this tight equals its circular mean within a degree)
    th = float(np.median(((H - th + 180) % 360) - 180) + th) % 360
    ts = float(np.median(Sx))
    before, after = [], []
    for k, a in enumerate(fr):
        m, (h, s, v) = trousers(a)
        before.append((round(circ_mean(h[m]), 1), round(float(s[m].mean()), 3)))
        dh = ((th - h + 180) % 360) - 180
        h2 = np.where(m, (h + pull * dh) % 360, h)
        s2 = np.where(m, np.minimum(s, cap * ts), s)
        if tail:
            red = (a[..., 3] > 128) & ((h >= 330) | (h <= 20)) & (s > 0.08)    # the tail's pale pink washes too
            fig = a[..., 3] > 128
            ys = np.nonzero(fig.any(1))[0]; top = ys[0]
            scarf = fig & ((h < 7) | (h > 345)) & (s > 0.5) & (v > 0.45)       # strict: the red-brown hair stays out
            rr = np.nonzero(scarf[top:top + 300].sum(1) > 8)[0]
            neck = top + (rr[0] if len(rr) else 100)
            back = np.nonzero(fig[top:neck].any(0))[0].min()
            t = red.copy(); t[:, back:] = False
            s2 = np.where(t, np.minimum(s2 * tail + 0.08, 0.80), s2)
            v = np.where(t, v * 0.92, v)
        hsv = np.dstack([h2 * 256 / 360, s2 * 255, v * 255])
        hsv = np.clip(hsv + 0.5, 0, 255).astype(np.uint8)
        a[..., :3] = cv2.cvtColor(hsv, cv2.COLOR_HSV2RGB_FULL)
        m2, (hh, ss, _) = trousers(a)
        after.append((round(circ_mean(hh[m]), 1), round(float(ss[m].mean()), 3)))
        Image.fromarray(a, 'RGBA').save(os.path.join(d, f'frame-{k:02d}.png'))

    def jump(seq):
        j = [abs(((seq[(i + 1) % n][0] - seq[i][0] + 180) % 360) - 180) for i in range(n)]
        js = [abs(seq[(i + 1) % n][1] - seq[i][1]) for i in range(n)]
        return round(max(j), 1), int(np.argmax(j)), round(max(js), 3), int(np.argmax(js))
    rec = {'pull': pull, 'satCap': cap, 'tail': tail, 'targetHue': round(th, 1), 'targetSat': round(ts, 3),
           'before': before, 'after': after, 'largestJumpBefore': jump(before), 'largestJumpAfter': jump(after)}
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path)); info['trouserTone'] = rec
    json.dump(info, open(info_path, 'w'), indent=1)
    print(json.dumps({k: rec[k] for k in ('targetHue', 'targetSat', 'largestJumpBefore', 'largestJumpAfter')}))


if __name__ == '__main__':
    main()
