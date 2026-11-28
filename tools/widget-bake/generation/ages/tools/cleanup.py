"""Clean-ups on built loops that the lead's review of 27 November 2026 asked for (items 3 of its list).

    cleanup.py --work DIR fringe LOOP                 (W = DIR/ages)
    cleanup.py --work DIR replace LOOP A B
    cleanup.py --work DIR strays LOOP
    cleanup.py --work DIR boots LOOP FACTOR

fringe: the grey band Veo's motion blur leaves along the red scarf once the blue key is taken out (middle-run2, frames 14-23,
the tip's top edge). Sampled in frame 21: up to 8 rows of near-black pixels at 5 to 17 % alpha above the edge ((20, 11, 13)
at alpha 12-43: a haze that reads as a grey band over a light sky), then a dull half-opaque row ((78, 46, 55) at alpha 80-200)
before the scarf's red. Within 7 px of the scarf: the faint dark haze (alpha under 110, mean colour under 90) is made
transparent, and the dull edge pixels that stay (little red chroma, not fully opaque) take the nearest scarf colour and keep
their alpha, so the edge reads red; the alpha over the scarf's border is then softened (Gaussian, 0.8 px, only ever
lowered) and specks under 40 px not joined to the figure are dropped. Opaque pixels (the coat, the skin, the hair, the outline) are never
touched. Counts per frame are printed.

replace: frames strictly between A and B (circular, e.g. 0 4 for 1-3) are remade from the clean frames A and B by one
picture moved along the optical flow, never two laid together (sequences/tools/retime.py's rule): a frame at fraction t of
the way is A moved by t of the flow A -> B when t <= 1/2, else B moved by (1 - t) of the flow B -> A. For child-run 1-3, where
Veo's passing leg is a dark smear and the back foot has a white ghost.

strays: hair-thin streaks floating above the scarf's tip and ragged dark bits under it (middle-run2 frames 19-25, the lead's
round-4 review), which survive `fringe` because faint alpha joins them to the figure. Within 15 px of the scarf, only paint
joined to the figure's solid body (alpha over 64, its largest piece) and a 2 px border round it is kept; the rest is made
transparent. Elsewhere nothing changes.

boots: the grown-up's run boots read olive beside his other postures (saturation 0.273 against 0.155-0.172, round 4's
numbers); Roger took the proposed grade on 27 November 2026. In the bottom 6 % of the figure, pixels near grey and dark (the
boots: channels within 40-45 levels, red under 150) have their chroma scaled by FACTOR (0.60) round their own grey.

All write the frames back in place and record what they did in W/LOOP/build.json ("cleanup"). Exit codes: 0 done, 1 an
input is missing, 2 usage.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import build_loop as B  # noqa: E402

W = workdir.init('ages')


def frame_path(loop, k):
    return os.path.join(W, loop, f'frame-{k:02d}.png')


def count(loop):
    n = 0
    while os.path.exists(frame_path(loop, n)):
        n += 1
    if not n:
        workdir.fail(f'{loop}: no frames in {os.path.join(W, loop)}')
    return n


def record(loop, entry):
    bj = os.path.join(W, loop, 'build.json')
    info = json.load(open(bj))
    info.setdefault('cleanup', []).append(entry)
    json.dump(info, open(bj, 'w'), indent=1)


def fringe(loop):
    n, changed = count(loop), []
    for k in range(n):
        a = np.asarray(Image.open(frame_path(loop, k)).convert('RGBA')).astype(np.int16)
        r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
        red = (r > 120) & (r - g > 50) & (r - b > 40) & (al > 64)       # the scarf, its light salmon tip included
        near = cv2.dilate(red.astype(np.uint8), np.ones((15, 15), np.uint8)) > 0
        haze = near & ~red & (al > 0) & (al < 110) & (a[..., :3].mean(-1) < 90)
        a[..., 3][haze] = 0
        al = a[..., 3]
        dull = ((r - g) < 55) & ((r - b) < 55)
        fix = near & ~red & dull & (al > 0) & (al < 240)
        if fix.any():
            # the nearest scarf red: spread the red pixels' colour outwards a few pixels at a time
            col = np.where(red[..., None], a[..., :3], 0).astype(np.float32)
            wgt = red.astype(np.float32)
            for _ in range(6):
                col2 = cv2.dilate(col, np.ones((3, 3), np.uint8))
                w2 = cv2.dilate(wgt, np.ones((3, 3), np.uint8))
                take = (wgt == 0) & (w2 > 0)
                col[take] = col2[take]
                wgt = np.maximum(wgt, w2)
            ok = fix & (wgt > 0)
            a[..., :3][ok] = col[ok].astype(np.int16)
            fix = ok
        # the cut leaves a hard, stepped edge and a few specks of the haze's denser part: soften the alpha over the scarf's
        # border only (Gaussian, 0.8 px) and drop pieces under 40 px not joined to the figure
        band = near & ~(cv2.erode(red.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)
        soft = cv2.GaussianBlur(a[..., 3].astype(np.float32), (0, 0), 0.8)
        a[..., 3][band] = np.minimum(a[..., 3][band], soft[band].astype(np.int16))
        from scipy import ndimage
        lab, nlab = ndimage.label(a[..., 3] > 8)
        if nlab > 1:
            sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, nlab + 1))
            main_id = int(np.argmax(sizes)) + 1
            for i, sz in enumerate(sizes, start=1):
                if i != main_id and sz < 40:
                    a[..., 3][lab == i] = 0
        changed.append([int(haze.sum()), int(fix.sum())])
        Image.fromarray(a.astype(np.uint8), 'RGBA').save(frame_path(loop, k))
    record(loop, {'step': 'fringe', 'hazeRemovedAndEdgeRecolouredPerFrame': changed})
    print(loop, 'per frame [haze removed, edge recoloured]:', changed)


def replace(loop, a_idx, b_idx):
    n = count(loop)
    gap = (b_idx - a_idx) % n
    if gap < 2:
        workdir.usage_error('A and B must have at least one frame between them')
    A, Bf = B.load_pm(frame_path(loop, a_idx)), B.load_pm(frame_path(loop, b_idx))
    fab = B.flow(B.gray_for_flow(A), B.gray_for_flow(Bf))      # A(x) ~ B(x + fab)
    fba = B.flow(B.gray_for_flow(Bf), B.gray_for_flow(A))
    made = []
    for j in range(1, gap):
        t = j / gap
        k = (a_idx + j) % n
        if t <= 0.5:
            pm = B.warp(A, -t * fab)      # A's content carried t of the way towards B
            src = a_idx
        else:
            pm = B.warp(Bf, -(1 - t) * fba)
            src = b_idx
        pm = B.cleanup(np.clip(pm, 0, 1), 40)
        Image.fromarray(B.to_rgba8(pm), 'RGBA').save(frame_path(loop, k))
        made.append({'frame': k, 'from': src, 'fraction': round(t if src == a_idx else 1 - t, 3)})
    record(loop, {'step': 'replace', 'between': [a_idx, b_idx], 'frames': made})
    print(loop, 'replaced', made)


def strays(loop):
    from scipy import ndimage
    n, removed = count(loop), []
    for k in range(n):
        a = np.asarray(Image.open(frame_path(loop, k)).convert('RGBA')).astype(np.int16)
        r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
        red = (r > 120) & (r - g > 50) & (r - b > 40) & (al > 64)
        near = cv2.dilate(red.astype(np.uint8), np.ones((31, 31), np.uint8)) > 0
        lab, nlab = ndimage.label(al > 64)
        if nlab == 0:
            removed.append(0)
            continue
        sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, nlab + 1))
        body = lab == (int(np.argmax(sizes)) + 1)
        keep = cv2.dilate(body.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
        cut = near & ~keep & (al > 0)
        a[..., 3][cut] = 0
        removed.append(int(cut.sum()))
        Image.fromarray(a.astype(np.uint8), 'RGBA').save(frame_path(loop, k))
    record(loop, {'step': 'strays', 'pixelsRemovedPerFrame': removed})
    print(loop, 'stray pixels removed per frame:', removed)


def boots(loop, factor):
    n, changed = count(loop), []
    for k in range(n):
        a = np.asarray(Image.open(frame_path(loop, k)).convert('RGBA')).astype(np.float32)
        al = a[..., 3] > 40
        ys = np.nonzero(a[..., 3] > 200)[0]
        top, bot = ys.min(), ys.max()
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        Y = np.arange(a.shape[0])[:, None]
        m = al & (Y > bot - 0.06 * (bot - top)) & (np.abs(r - g) < 40) & (np.abs(g - b) < 45) & (r < 150)
        rgb = a[..., :3][m]
        grey = rgb.mean(1, keepdims=True)
        a[..., :3][m] = np.clip(grey + (rgb - grey) * factor, 0, 255)
        changed.append(int(m.sum()))
        Image.fromarray((a + 0.5).astype(np.uint8), 'RGBA').save(frame_path(loop, k))
    record(loop, {'step': 'boots', 'chromaFactor': factor, 'pixelsPerFrame': changed})
    print(loop, 'boots graded, pixels per frame:', changed[:5], '...')


def main():
    args = workdir.positional(__doc__, 2, 4)
    if args[0] == 'fringe' and len(args) == 2:
        fringe(args[1])
    elif args[0] == 'boots' and len(args) == 3:
        boots(args[1], float(args[2]))
    elif args[0] == 'strays' and len(args) == 2:
        strays(args[1])
    elif args[0] == 'replace' and len(args) == 4:
        replace(args[1], int(args[2]), int(args[3]))
    else:
        workdir.usage_error('fringe LOOP | strays LOOP | boots LOOP FACTOR | replace LOOP A B')


if __name__ == '__main__':
    main()
