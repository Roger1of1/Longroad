"""Colour test for the scarf's red paint (used for the zone and the master's matte seed only)."""
import numpy as np


def hsv(rgb):
    """rgb uint8 (...,3) -> hue degrees, saturation 0..1, value 0..1."""
    c = rgb.astype(np.float32) / 255.0
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mx = c.max(axis=-1)
    mn = c.min(axis=-1)
    d = mx - mn
    h = np.zeros_like(mx)
    nz = d > 1e-6
    rm = nz & (mx == r)
    gm = nz & (mx == g) & ~rm
    bm = nz & ~rm & ~gm
    h[rm] = (60 * ((g[rm] - b[rm]) / d[rm])) % 360
    h[gm] = 60 * ((b[gm] - r[gm]) / d[gm]) + 120
    h[bm] = 60 * ((r[bm] - g[bm]) / d[bm]) + 240
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h, s, mx


def red_paint(rgba, sat=0.30, val=0.22, hue_lo=335.0, hue_hi=16.0, alpha=96):
    """Pixels painted in the scarf's red (hue near 0, saturated)."""
    h, s, v = hsv(rgba[..., :3])
    hue_ok = (h >= hue_lo) | (h <= hue_hi)
    return hue_ok & (s >= sat) & (v >= val) & (rgba[..., 3] >= alpha)
