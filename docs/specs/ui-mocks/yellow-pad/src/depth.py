"""Static depth layers for the yellow-pad mock-ups (v2), made once, like the wash masks.

Two kinds of image, all alpha masks (white with alpha), tinted by a colour token at draw time:

* `piece-ambient` (light and dark): the wide, soft shadow under a white piece. A rounded rectangle blurred once and
  shipped as a 9-slice image: its corners stay put and its edges and middle stretch, so one small image fits a piece of
  any size (SwiftUI `Image(...).resizable(capInsets:)`; the mock uses CSS `border-image`). The piece's tight contact
  shadow is not an image: it is the piece's own outline drawn twice, offset down, with no blur (see template.html).
* `well-shadow` and `well-lip` (light and dark): the picture's recess. Drawn once over the animated picture: the
  shadow the well's top and left walls cast onto its floor (light from the top left), and the lit lower-right lip.
  The well has a fixed aspect (386 : 428, the app's picture frame), so one pair stretches to every iPhone, as the
  wash masks do. Each image is `OUT` pt larger than the well on every side, so the lip can sit on the pad just outside.

No blur runs in the app: every blur here happens in this script.

    python3 depth.py            # writes ../assets/*.png at 2x and prints the parameters
"""
import os

import numpy as np
from PIL import Image

S = 2                                     # pixels per point (@2x)

# The piece's ambient shadow (9-slice). sigma is the Gaussian standard deviation, pt.
AMBIENT = {
    'light': dict(sigma=7.0, core=24.0, radius=6.0),
    'dark': dict(sigma=10.0, core=24.0, radius=6.0),
}
# The picture's well: 386 x 428 pt, corner radius 7. Cast shadow = the outside of the well, shifted down-right by
# `offset` and blurred by `sigma`, kept inside the well; plus a tight edge shadow; the lip is a band `lip` pt wide
# just outside the lower-right edges.
WELL = dict(w=386.0, h=428.0, radius=7.0, out=4.0)
WELL_SHADE = {
    'light': dict(cast=(2.0, 3.2, 5.0, 1.0), edge=(0.4, 0.7, 0.7, 1.0), lip=1.3, lip_soft=0.35),
    'dark': dict(cast=(2.0, 3.2, 6.5, 1.0), edge=(0.4, 0.8, 1.0, 1.0), lip=1.1, lip_soft=0.5),
}


def rrect_inside(w_px, h_px, x0, y0, x1, y1, r):
    """Anti-aliased coverage of a rounded rectangle (pixels), 1 inside."""
    yy, xx = np.mgrid[0:h_px, 0:w_px].astype(np.float32) + 0.5
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    qx, qy = np.abs(xx - cx) - hx, np.abs(yy - cy) - hy
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    return np.clip(0.5 - d, 0, 1)


def blur(a, sigma_px):
    """Separable Gaussian blur (standard deviation in pixels), edges padded with their nearest value."""
    if sigma_px <= 0:
        return a
    r = int(np.ceil(3.5 * sigma_px))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma_px) ** 2)
    k /= k.sum()
    p = np.pad(a, ((r, r), (0, 0)), mode='edge')
    a = sum(k[i] * p[i:i + a.shape[0], :] for i in range(2 * r + 1))
    p = np.pad(a, ((0, 0), (r, r)), mode='edge')
    return sum(k[i] * p[:, i:i + a.shape[1]] for i in range(2 * r + 1))


def shift(a, dx_px, dy_px, fill):
    """Shift by whole pixels (dx, dy may be fractional: rounded), padding with `fill`."""
    dx, dy = int(round(dx_px)), int(round(dy_px))
    out = np.full_like(a, fill)
    h, w = a.shape
    xs, xd = (0, dx) if dx >= 0 else (-dx, 0)
    ys, yd = (0, dy) if dy >= 0 else (-dy, 0)
    out[yd:h - ys if ys else h, xd:w - xs if xs else w] = a[ys:h - yd if yd else h, xs:w - xd if xd else w]
    return out


def alpha_png(a):
    im = Image.new('RGBA', (a.shape[1], a.shape[0]), (255, 255, 255, 0))
    im.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8), 'L'))
    return im


def ambient(theme):
    p = AMBIENT[theme]
    m = 3 * p['sigma']                    # blur margin
    side = 2 * (m + p['core']) + 2        # 2 pt of uniform middle to stretch
    n = int(round(side * S))
    a = rrect_inside(n, n, m * S, m * S, n - m * S, n - m * S, p['radius'] * S)
    a = blur(a, p['sigma'] * S)
    cap = m + p['core']                   # the 9-slice cap on every side, pt
    return alpha_png(a), dict(size_pt=side, cap_pt=cap, margin_pt=m, **p)


def well(theme):
    p = WELL_SHADE[theme]
    W, Hh, R, O = WELL['w'], WELL['h'], WELL['radius'], WELL['out']
    wp, hp = int(round((W + 2 * O) * S)), int(round((Hh + 2 * O) * S))
    inside = rrect_inside(wp, hp, O * S, O * S, (O + W) * S, (O + Hh) * S, R * S)
    # Only the top and left walls cast (light from the top left): the outside above the top edge and left of the left
    # edge. The lower and right walls are lit, so the outside there does not count (a plain inset shadow would leave a
    # faint shadow along them too).
    yy, xx = np.mgrid[0:hp, 0:wp].astype(np.float32) + 0.5
    walls = ((yy < (O + R) * S) | (xx < (O + R) * S)).astype(np.float32)
    outside = (1 - inside) * walls
    dx, dy, sg, k = p['cast']
    cast = blur(shift(outside, dx * S, dy * S, 0.0), sg * S) * inside * k
    dx, dy, sg, k = p['edge']
    edge = blur(shift(outside, dx * S, dy * S, 0.0), sg * S) * inside * k
    shadow = 1 - (1 - cast) * (1 - edge)
    # The lip: the strip of pad just outside the lower and right edges (the well shifted down-right, minus the well).
    lip = np.clip(shift(inside, p['lip'] * S, p['lip'] * S, 0.0) - inside, 0, 1)
    lip = blur(lip, p['lip_soft'] * S)
    return alpha_png(shadow), alpha_png(lip), p


def write_all(dest):
    os.makedirs(dest, exist_ok=True)
    meta = {}
    for theme in ('light', 'dark'):
        im, info = ambient(theme)
        im.save(os.path.join(dest, 'piece-ambient-%s@2x.png' % theme), optimize=True)
        meta['ambient-' + theme] = info
        sh, lip, p = well(theme)
        sh.save(os.path.join(dest, 'well-shadow-%s@2x.png' % theme), optimize=True)
        lip.save(os.path.join(dest, 'well-lip-%s@2x.png' % theme), optimize=True)
        meta['well-' + theme] = p
    return meta


if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__))
    meta = write_all(os.path.join(here, '..', 'assets'))
    for k, v in meta.items():
        print(k, v)
