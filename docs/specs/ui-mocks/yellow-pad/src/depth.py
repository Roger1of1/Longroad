"""Static depth layers for the yellow-pad mock-ups, made once, like the wash masks. All are alpha masks (white with
alpha), tinted by a colour token at draw time; no blur runs in the app, every blur happens here.

* `piece-ambient` (light and dark): the wide, soft shadow under a white piece. A rounded rectangle (the pieces' 16-pt
  corners) blurred once and shipped as a 9-slice image: corners stay put, edges and middle stretch, so one small image
  fits a piece of any size (SwiftUI `Image(...).resizable(capInsets:)`; the mock uses CSS `border-image`). The piece's
  tight contact shadow is not an image: it is the piece's own outline drawn twice, offset down, with no blur.
* `wash-recess-shadow` and `wash-recess-lip` (light and dark), v3: the picture's recess follows the painting's own ragged
  wash edge, read from the app's mask `App/Assets.xcassets/wash-edge.imageset/wash-edge@2x.png`, as if the paper had been
  dug out along it. With light from the top left, the shadow falls inside the shape along its top and left, and a lit
  lip sits just outside its lower and right edges. Both are the frame's size (386 x 428 pt), so they stretch with the
  wash masks to every iPhone. (v2's rectangular well, `well-shadow` / `well-lip`, is gone.)

    python3 depth.py            # writes ../assets/*.png at 2x and prints the parameters
"""
import os

import numpy as np
from PIL import Image

S = 2                                     # pixels per point (@2x)
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', '..'))
WASH_EDGE = os.path.join(ROOT, 'App', 'Assets.xcassets', 'wash-edge.imageset', 'wash-edge@2x.png')

# The piece's ambient shadow (9-slice). sigma is the Gaussian standard deviation, pt; radius the pieces' corner.
AMBIENT = {
    'light': dict(sigma=7.0, core=24.0, radius=16.0),
    'dark': dict(sigma=10.0, core=24.0, radius=16.0),
}
# The recess along the wash edge. cast/edge: (dx, dy, sigma, weight) in pt; lip: width and softness in pt.
RECESS = {
    'light': dict(cast=(2.0, 3.0, 4.5, 0.85), edge=(0.5, 0.8, 0.8, 0.6), lip=1.3, lip_soft=0.4),
    'dark': dict(cast=(2.2, 3.4, 6.0, 0.85), edge=(0.5, 0.8, 1.0, 0.6), lip=1.1, lip_soft=0.5),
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


def directional(outside, inside, dx, dy, sigma):
    """Shadow cast into `inside` by walls facing away from a light at the top left: the blurred outside shifted toward
    the light's direction minus the blurred outside in place. It is positive only where the outside lies up and to the
    left of the edge, so the lit lower and right edges stay clear on any shape (a plain inset shadow darkens them too).
    Normalised to 1 at its strongest."""
    d = blur(shift(outside, dx * S, dy * S, 1.0), sigma * S) - blur(outside, sigma * S)
    d = np.clip(d, 0, None) * inside
    return d / max(1e-6, float(d.max()))


def recess(theme):
    p = RECESS[theme]
    a = np.asarray(Image.open(WASH_EDGE).convert('RGBA'))[:, :, 3].astype(np.float32) / 255
    t = np.clip((a - 0.35) / 0.3, 0, 1)
    inside = t * t * (3 - 2 * t)          # the wash's edge without its faint bleed halo
    outside = 1 - inside
    dx, dy, sg, k = p['cast']
    cast = directional(outside, inside, dx, dy, sg) * k
    dx, dy, sg, k2 = p['edge']
    edge = directional(outside, inside, dx, dy, sg) * k2
    shadow = 1 - (1 - cast) * (1 - edge)
    lip = np.clip(shift(inside, p['lip'] * S, p['lip'] * S, 0.0) - inside, 0, 1)
    lip = blur(lip, p['lip_soft'] * S)
    lip = lip / max(1e-6, float(lip.max()))
    return alpha_png(shadow), alpha_png(lip), p


def write_all(dest):
    os.makedirs(dest, exist_ok=True)
    meta = {}
    for theme in ('light', 'dark'):
        im, info = ambient(theme)
        im.save(os.path.join(dest, 'piece-ambient-%s@2x.png' % theme), optimize=True)
        meta['ambient-' + theme] = info
        sh, lip, p = recess(theme)
        sh.save(os.path.join(dest, 'wash-recess-shadow-%s@2x.png' % theme), optimize=True)
        lip.save(os.path.join(dest, 'wash-recess-lip-%s@2x.png' % theme), optimize=True)
        meta['recess-' + theme] = p
    return meta


if __name__ == '__main__':
    meta = write_all(os.path.join(HERE, '..', 'assets'))
    for k, v in meta.items():
        print(k, v)
