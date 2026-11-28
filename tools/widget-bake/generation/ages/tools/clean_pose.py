"""Clean a rig render of the older man before Seedream repaints it (Roger, 27 November 2026: "大腿的关节什么太明显了", the
thighs and knees read as a puppet's; the lead's round 5, A.1). Seedream keeps whatever contours its input has, so they are
taken out of the input instead of asked away in the prompt.

    clean_pose.py IN.png OUT.png [--keep-hands]   (IN: a keyposes.js render, RGBA, 1.5 px a figure unit)
--keep-hands: leave the hands alone (the child's run, where both hands are in front).

- The trousers become one garment: every trouser-brown pixel of the lower body, and the dark joint lines inside them, are
  filled with one flat brown; the outer silhouette is smoothed (the mask blurred 9 px and cut at half), which rounds off the
  thigh's lobe; nothing is drawn inside. The stick (light tan) and the shoes (grey) are kept as they are and drawn on top.
- The far hand that hangs behind the hip (of the skin pieces below the shirt's top third, the one furthest back) is painted out with
  the shirt's yellow, so that Seedream is free to put the hand on the small of his back as the prompt asks.
Prints what it changed. Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import sys

import cv2
import numpy as np
from PIL import Image


def main():
    keep_hands = '--keep-hands' in sys.argv
    if keep_hands:
        sys.argv.remove('--keep-hands')
    if len(sys.argv) != 3 or sys.argv[1] in ('-h', '--help'):
        print(__doc__.strip())
        raise SystemExit(2 if len(sys.argv) != 2 else 0)
    try:
        a = np.asarray(Image.open(sys.argv[1]).convert('RGBA')).astype(np.int16)
    except OSError as e:
        print(f'clean_pose.py: {e}', file=sys.stderr)
        raise SystemExit(1)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    solid = al > 128
    ys, xs = np.nonzero(solid)
    top, bot = ys.min(), ys.max()
    H = bot - top
    Y = np.arange(a.shape[0])[:, None]
    X = np.arange(a.shape[1])[None, :]
    lower = Y > top + 0.55 * H
    brown = solid & (r > 70) & (r < 150) & (g < 115) & (r - b > 5) & (r - b < 65) & (r >= g)
    stick = solid & (r > 135) & (g > 105) & (b > 75) & (r - b > 35) & (r - b < 90)
    shoe = solid & (np.abs(r - g) < 22) & (np.abs(g - b) < 25) & (r < 120) & (Y > bot - 0.09 * H)
    dark = solid & (r < 90) & ~shoe
    trousers = lower & brown
    # fill the joint lines and the gaps between the pieces, then round the silhouette
    k = np.ones((15, 15), np.uint8)
    filled = cv2.morphologyEx(trousers.astype(np.uint8), cv2.MORPH_CLOSE, k) > 0
    filled |= lower & dark & (cv2.dilate(trousers.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0)
    smooth = cv2.GaussianBlur(filled.astype(np.float32), (0, 0), 9) > 0.5
    smooth &= lower & ~shoe
    colour = np.median(a[..., :3][trousers], axis=0)
    out = a.copy()
    out[..., :3][smooth] = colour
    out[..., 3][smooth] = 255
    # put back what lies on top of the trousers: the stick and the shoes
    for m in (stick & lower, shoe):
        out[m] = a[m]
    # paint out the far hand hanging behind the hip: of the skin pieces below the shirt's top third, the one furthest back
    # (left); the hand on the stick and the face are other pieces
    from scipy import ndimage
    skin = solid & (r > 200) & (g > 150) & (g < 215) & (b > 120) & (b < 200) & (r - b > 30) & (Y > top + 0.33 * H)
    lab, n = ndimage.label(skin)
    far_hand = np.zeros_like(skin)
    if n:
        sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
        cents = ndimage.center_of_mass(skin, lab, index=np.arange(1, n + 1))
        big = [i for i in range(n) if sizes[i] > 2000]
        if len(big) >= 2 and not keep_hands:
            back = min(big, key=lambda i: cents[i][1])
            far_hand = lab == back + 1
    shirt = solid & (r > 200) & (g > 170) & (b < 140)
    if far_hand.any():
        grow = cv2.dilate(far_hand.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
        out[..., :3][grow] = np.median(a[..., :3][shirt], axis=0)
    Image.fromarray(out.astype(np.uint8), 'RGBA').save(sys.argv[2])
    print(f'trousers: {int(trousers.sum())} px merged into one shape of {int(smooth.sum())} px, colour {colour.tolist()}; '
          f'far hand painted out: {int(far_hand.sum())} px')


if __name__ == '__main__':
    main()
