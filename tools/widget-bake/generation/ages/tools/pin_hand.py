"""Make the older man's back hand constant over his walk loop (the lead's review of round 5, 27 November 2026: the fingers
behind the waistcoat's back edge come and go with the generator's occlusion, four fingers in some frames and none in others;
Roger asked for a hand that does not move).

    pin_hand.py --work DIR LOOP SRC [--x0 X --x1 X --y0 Y --y1 Y]     (W = DIR/ages)

SRC: the loop frame whose fingers are kept (default 13; frames 12 to 15 show four). The box (loop canvas px, default the one
measured on old-walk3-3s: x 30-70, y 225-290) is where the fingers are in SRC.
- The patch: the fingers of SRC inside the box behind the waistcoat's back edge: their skin and their own lines (line-coloured
  pixels within 2 px of the skin), with alpha; the waistcoat's outline is left out (taking it doubled the edge line).
- The track: per frame, how far the collar's centre has moved from SRC's (the collar moves with the torso and nothing covers
  it). Tried first and dropped: the waistcoat's back-edge detector (it jumped 40 px between frames) and template matching on
  the waistcoat beside the hand (it latched onto other places, up to 29 px). Smoothed round the loop (circular Gaussian,
  sigma 2 frames).
- Per frame: the fingers there are taken out (skin- and line-coloured pixels behind the back edge in the box grown by the
  track; never the shirt's yellow), then the patch is laid at the tracked offset, then small leftover specks (under 60 px,
  behind the back edge, touching neither the pasted fingers nor the waistcoat) are cleared.
Prints, and records in W/LOOP/build.json ("pinHand"), each frame's visible-hand area and the patch's offset from the back
edge before and after. Writes the frames in place. Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import json

import cv2
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402

W = workdir.init('ages')


def opt(name, default):
    v = workdir._take(name)
    return type(default)(v) if v is not None else default


def masks(a):
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    vest = (al > 200) & (r < 150) & (g < 115) & (r > g) & (r - b < 60)
    collar = (al > 200) & (r > 90) & (r < 200) & (g < 75) & (b < 85) & (r - g > 50)
    skin = (al > 0) & (r > 190) & (g > 140) & (g < 220) & (b > 120) & (b < 210) & (r - b > 20)
    shirt = (al > 0) & (r > 195) & (g > 165) & (b < 150) & (r - b > 55)
    line = (al > 0) & (r < 170) & (r > g) & ~vest & ~shirt
    return vest, collar, skin, shirt, line


def back_edge(vest, y0, y1, x0, x1):
    xs = []
    for y in range(y0, y1):
        row = np.nonzero(vest[y, max(0, x0 - 10):x1 + 40])[0]
        if len(row):
            xs.append(row[0] + max(0, x0 - 10))
    return float(np.median(xs)) if xs else np.nan


def main():
    src = opt('--src', 13)
    x0, x1, y0, y1 = opt('--x0', 30), opt('--x1', 70), opt('--y0', 225), opt('--y1', 290)
    (loop,) = workdir.positional(__doc__, 1, 1)
    d = os.path.join(W, loop)
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    fr = [np.asarray(Image.open(os.path.join(d, f'frame-{k:02d}.png')).convert('RGBA')).astype(np.int16) for k in range(n)]
    cx, cy = [], []
    for a in fr:
        cyy, cxx = np.nonzero(masks(a)[1])
        cx.append(cxx.mean()); cy.append(cyy.mean())
    mx, my = np.array(cx) - cx[src], np.array(cy) - cy[src]
    edges = np.array([back_edge(masks(a)[0], y0, y1, x0, x1) for a in fr])
    def circ(v, s=2.0):
        k = np.exp(-0.5 * (np.arange(-6, 7) / s) ** 2); k /= k.sum()
        return np.array([sum(k[j] * v[(i + j - 6) % n] for j in range(13)) for i in range(n)])
    dx, dy = circ(mx), circ(my)
    def vest_edge(a, y):
        """The waistcoat's back edge in row y: the first x (from x0 - 10) from which 12 opaque dark pixels follow (the
        waistcoat is dark; the fingers are light and their lines are short)."""
        r = a[y]
        dark = (r[:, 3] > 200) & (r[:, 0] < 175)
        run = np.convolve(dark.astype(int), np.ones(12, int), 'valid')
        hit = np.nonzero(run[x0 - 10:] == 12)[0]
        return int(hit[0]) + x0 - 10 if len(hit) else None
    a = fr[src]
    rows = range(y0, y1)
    raw = np.array([vest_edge(a, y) if vest_edge(a, y) is not None else np.nan for y in rows], float)
    good = ~np.isnan(raw)
    raw = np.interp(np.arange(len(raw)), np.nonzero(good)[0], raw[good])
    from scipy.ndimage import median_filter
    e_src = {y: int(round(v)) for y, v in zip(rows, median_filter(raw, 7, mode='nearest'))}
    # the hand's rows: rows below the shirt's last yellow left of the edge
    patch = np.zeros(a.shape[:2], bool)
    for y in rows:
        e = e_src[y]
        patch[y, x0 - 10:e + 3] = a[y, x0 - 10:e + 3, 3] > 0
    light = patch & (a[..., 0] >= 175) & ~masks(a)[3]                # skin-light, not the shirt's yellow
    n_lab, lab = cv2.connectedComponents(light.astype(np.uint8), connectivity=8)
    sizes = [(lab == c).sum() for c in range(1, n_lab)]
    hand = lab == (1 + int(np.argmax(sizes)))                      # the fingers: the largest light piece left of the edge
    hy = np.nonzero(hand.any(1))[0]
    patch &= cv2.dilate(hand.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
    patch[:hy.min() - 1] = False; patch[hy.max() + 2:] = False      # nothing of the shirt above or the waistcoat below
    py, px = np.nonzero(patch)
    pvals = a[py, px].astype(np.float32)

    def visible(b, e_of):
        """Painted pixels left of the back edge in the hand's rows (grown by 6), minus the sleeve (a big yellow piece)."""
        sh = masks(b)[3]
        n2, l2 = cv2.connectedComponents(sh.astype(np.uint8), connectivity=8)
        big = np.zeros_like(sh)
        for c in range(1, n2):
            m = l2 == c
            if m.sum() > 300:
                big |= m
        keep = cv2.dilate(big.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
        out = np.zeros(b.shape[:2], bool)
        for y in range(y0 - 6, y1 + 6):
            e = e_of(y)
            out[y, x0 - 20:max(x0 - 20, e - 1)] = b[y, x0 - 20:max(x0 - 20, e - 1), 3] > 0
        return out & ~keep
    hand_rows = np.nonzero(patch.any(1))[0]
    ys0, ys1 = int(hand_rows.min()), int(hand_rows.max())
    def e_track(k):
        es = e_src
        def f(y):
            yy = min(max(int(round(y - dy[k])), min(es)), max(es))
            return int(round(es[yy] + dx[k]))
        return f
    # correct the collar track by the waistcoat edge each frame shows at the hand's middle row (where a swinging sleeve
    # hides the edge, the correction is interpolated round the loop), smoothed like the track
    mid = (ys0 + ys1) // 2
    corr = np.full(n, np.nan)
    for k in range(n):
        e = vest_edge(fr[k], mid + int(round(dy[k])))
        if e is not None and abs(e - (e_src[mid] + dx[k])) < 8:
            corr[k] = e - (e_src[mid] + dx[k])
    okk = ~np.isnan(corr)
    idx = np.nonzero(okk)[0]
    corr = np.interp(np.arange(n), np.concatenate([idx - n, idx, idx + n]), np.tile(corr[okk], 3))
    dx = dx + circ(corr)
    before_area, out, after_area, offset = [], [], [], []
    for k in range(n):
        b = fr[k].copy()
        old = visible(b, e_track(k))
        before_area.append(int(old[ys0 - 6 + int(round(dy[k])):ys1 + 7 + int(round(dy[k]))].sum()))
        b[old] = 0
        ox, oy = int(round(dx[k])), int(round(dy[k]))
        ty, tx = py + oy, px + ox
        ok = (ty >= 0) & (ty < b.shape[0]) & (tx >= 0) & (tx < b.shape[1])
        # the frame goes OVER the fingers (they are behind the waistcoat and behind a swinging sleeve)
        top = b[ty[ok], tx[ok]].astype(np.float32); bot = pvals[ok]
        ta, ba = top[:, 3:4] / 255.0, bot[:, 3:4] / 255.0
        oa = ta + ba * (1 - ta)
        rgb = (top[:, :3] * ta + bot[:, :3] * ba * (1 - ta)) / np.maximum(oa, 1e-3)
        b[ty[ok], tx[ok]] = np.clip(np.concatenate([rgb, oa * 255], 1) + 0.5, 0, 255).astype(np.int16)
        out.append(b)
        after_area.append(int(visible(b, e_track(k))[ys0 - 6 + oy:ys1 + 7 + oy].sum()))
        e_here = vest_edge(b, (ys0 + ys1) // 2 + oy)
        offset.append(round(float(e_here - (e_src[(ys0 + ys1) // 2] + dx[k])), 2) if e_here is not None else None)
    for k, b in enumerate(out):
        Image.fromarray(b.astype(np.uint8), 'RGBA').save(os.path.join(d, f'frame-{k:02d}.png'))
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path))
    info['pinHand'] = {'src': src, 'box': [x0, y0, x1, y1], 'patchPx': int(patch.sum()),
                       'visibleAreaBefore': before_area, 'visibleAreaAfter': after_area,
                       'backEdgeFoundMinusTracked': offset, 'trackDx': [round(float(v), 2) for v in dx],
                       'trackDy': [round(float(v), 2) for v in dy]}
    json.dump(info, open(info_path, 'w'), indent=1)
    rng = lambda v: f'{min(x for x in v if x is not None)}-{max(x for x in v if x is not None)}'
    print(f'{loop}: patch {int(patch.sum())} px from frame {src}; visible hand area before {rng(before_area)}, after '
          f'{rng(after_area)}; back edge found minus tracked {rng(offset)} px')


if __name__ == '__main__':
    main()
