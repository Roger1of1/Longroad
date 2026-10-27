"""The pad's paper grain (v3), made once: a seamless tile of very faint mottling, fine grain and a few fibres, laid over
the pad colour so it reads as aged paper rather than a flat fill.

Each pixel carries its own colour: where the paper is darker the tile is a warm brown, where it is lighter a warm white,
both at a few percent alpha. Light and dark tiles. Periodic by construction (the noise is filtered in the Fourier domain,
the fibres are drawn wrapped), so it tiles without seams; the app tiles it with
`Image("paper-grain").resizable(resizingMode: .tile)` over the pad, drawn once, with no per-frame work.

    python3 paper.py            # writes ../assets/paper-grain-{light,dark}@2x.png
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

S = 2
TILE = 240                                 # pt
GRAIN = {
    # (darker colour, lighter colour, mottle alpha, grain alpha, fibre alpha)
    'light': ((112, 86, 48), (255, 250, 236), 0.035, 0.025, 0.05),
    'dark': ((0, 0, 0), (255, 232, 196), 0.06, 0.035, 0.05),
}


def periodic_noise(n, feature_px, rng):
    """Seamless noise in [-1, 1] with features around `feature_px`: white noise low-passed in the Fourier domain."""
    w = rng.standard_normal((n, n))
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    f = np.hypot(fx, fy)
    g = np.exp(-0.5 * (f * feature_px) ** 2)
    v = np.real(np.fft.ifft2(np.fft.fft2(w) * g))
    return v / max(1e-6, np.abs(v).max())


def fibres(n, count, rng):
    """Short, thin, gently curved fibres, drawn on a 3 x 3 canvas and folded back so the tile wraps."""
    big = Image.new('F', (3 * n, 3 * n), 0.0)
    d = ImageDraw.Draw(big)
    for _ in range(count):
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        L = rng.uniform(6, 22) * S
        a = rng.uniform(0, math.pi)
        bend = rng.uniform(-0.04, 0.04)
        sign = 1.0 if rng.random() < 0.6 else -1.0          # most fibres darker, some lighter
        pts = []
        for i in range(12):
            t = i / 11
            ang = a + bend * (t - 0.5) * 12
            pts.append((n + x + math.cos(ang) * L * (t - 0.5), n + y + math.sin(ang) * L * (t - 0.5)))
        d.line(pts, fill=sign, width=1)
    a = np.asarray(big, dtype=np.float32)
    out = np.zeros((n, n), np.float32)
    for j in range(3):
        for i in range(3):
            out += a[j * n:(j + 1) * n, i * n:(i + 1) * n]
    return np.clip(out, -1, 1)


def tile(theme, seed=17):
    dark_c, light_c, a_m, a_g, a_f = GRAIN[theme]
    n = TILE * S
    rng = np.random.default_rng(seed)
    v = (a_m * (0.6 * periodic_noise(n, 70 * S, rng) + 0.4 * periodic_noise(n, 22 * S, rng))
         + a_g * periodic_noise(n, 0.9 * S, rng) + a_f * fibres(n, 70, rng))
    rgba = np.zeros((n, n, 4), np.float32)
    pos = v >= 0
    rgba[pos, :3] = dark_c
    rgba[~pos, :3] = light_c
    rgba[:, :, 3] = np.abs(v)
    rgba[:, :, 3] = np.clip(rgba[:, :, 3], 0, 1) * 255
    return Image.fromarray(rgba.round().astype(np.uint8), 'RGBA')


def write_all(dest):
    os.makedirs(dest, exist_ok=True)
    for theme in ('light', 'dark'):
        tile(theme).save(os.path.join(dest, 'paper-grain-%s@2x.png' % theme), optimize=True)
    return dict(tile_pt=TILE, **{k: v for k, v in GRAIN.items()})


if __name__ == '__main__':
    print(write_all(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')))
