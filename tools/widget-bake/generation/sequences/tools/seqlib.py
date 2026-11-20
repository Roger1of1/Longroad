"""Shared constants and helpers for the sequences lane (W = the folder above tools/).

Coordinates: every Veo input and output here is 720 x 1280 (9:16) at 0.72 px a figure unit, like walk-v2 (the clip the
delivered walk loop came from). The walk loop maps a raw walk-v2 frame at source time t to its canvas by
    canvas = (raw + (dx(t), dy)) * 2/3 + (158 - 316.2 * 2/3, 590 - 1100.96 * 2/3)
with dy = -24.54 and dx(t) = -1.889 - 0.0741 (t - 8) (tools/widget-bake/drawn-frames/walk/build.json, recomputed in
NOTES.md). So figure space's origin (the ground point under the hip) lies in raw walk-v2 frame t at
    (318.089 + 0.0741 (t - 8), 1125.5).
Each clip made here records, for its first and last input, where the origin is in its own 720 x 1280 frame (prep.json).
"""
import json, os
import numpy as np
import cv2
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
KEY = (8, 60, 250)
VW, VH = 720, 1280
PPU_V = 0.72
TARGET = 0.48
WALK_CLIP = os.path.join(SCR, 'loops', 'work', 'walk-v2')
DRIFT = 1.0 / 13.5  # 2 px over 27 frames = 0.0741 px a frame
GROUND_V = 1125.5


def walk_origin(t):
    """Origin of figure space in raw walk-v2 frame t (t in source frames, any real number inside the cycle 8..35)."""
    return np.array([318.0889 + DRIFT * (t - 8), GROUND_V])


def load_pm(path):
    a = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def to_rgba8(pm):
    al = np.clip(pm[..., 3:], 0, 1)
    rgb = np.where(al > 1e-4, pm[..., :3] / np.maximum(al, 1e-4), 0)
    out = np.concatenate([np.clip(rgb, 0, 1), al], -1)
    return (out * 255 + 0.5).astype(np.uint8)


def save_pm(pm, path):
    Image.fromarray(to_rgba8(pm), 'RGBA').save(path, optimize=True)


def walk_matte(t):
    """Premultiplied matte of walk-v2 source frame t (0-based)."""
    return load_pm(os.path.join(WALK_CLIP, 'matte', f'{int(t) + 1:04d}.png'))


def affine(pm, M, size):
    return np.clip(cv2.warpAffine(pm, np.asarray(M, np.float32), size, flags=cv2.INTER_CUBIC,
                                  borderMode=cv2.BORDER_CONSTANT, borderValue=0), 0, 1)


def stand_hi():
    """The standing still's 2K matte (0.9375 px a unit) and its origin (x 1020.8, ground = below the lowest row)."""
    pm = load_pm(os.path.join(SCR, 'bake', 'matte', 'standing.png'))
    rows = np.where((pm[..., 3] > 8 / 255).any(1))[0]
    return pm, 0.9375, np.array([1020.8, rows[-1] + 1.0])


def place(pm, ppu, origin, target_origin, scale_to=PPU_V, size=(VW, VH)):
    s = scale_to / ppu
    if s < 1:
        pm = cv2.GaussianBlur(pm, (0, 0), max(0.01, 0.5 / s - 0.5))
    M = [[s, 0, target_origin[0] - origin[0] * s], [0, s, target_origin[1] - origin[1] * s]]
    return affine(pm, M, size)


def on_key(pm):
    key = np.array(KEY, np.float32) / 255
    rgb = pm[..., :3] + (1 - pm[..., 3:]) * key
    return Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')


def mad(a, b):
    """Mean absolute difference of premultiplied RGBA, 0-255 levels (the earlier lanes' step measure)."""
    return float(np.abs(a - b).mean() * 255)
