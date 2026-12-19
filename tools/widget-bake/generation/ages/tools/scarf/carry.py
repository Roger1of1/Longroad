"""Carry the master by a rigid shift + turn (premultiplied RGBA, cubic), the convention of torsotrack.py.

A point X of the master lies in frame f at R(turn)(X - C) + C + (dx, dy), R = [[cos, -sin], [sin, cos]] in image
coordinates (x right, y down), C the turn's centre in canvas pixel-index coordinates.
"""
import cv2
import numpy as np


def premultiply(rgba_u8):
    a = rgba_u8[..., 3:4].astype(np.float32) / 255.0
    return np.concatenate([rgba_u8[..., :3].astype(np.float32) * a, rgba_u8[..., 3:4].astype(np.float32)], axis=2)


def unpremultiply(p):
    """float premultiplied (0..255) -> uint8 straight RGBA."""
    a = np.clip(p[..., 3], 0, 255)
    rgb = np.where(a[..., None] > 1e-3, p[..., :3] * 255.0 / np.maximum(a[..., None], 1e-3), 0)
    out = np.concatenate([np.clip(rgb, 0, 255), a[..., None]], axis=2)
    return np.round(out).astype(np.uint8)


def inverse_matrix(dx, dy, turn_deg, centre):
    """Matrix for cv2.warpAffine(..., WARP_INVERSE_MAP): output pixel Y samples master at R^-1 (Y - C - t) + C."""
    t = np.deg2rad(turn_deg)
    c, s = np.cos(t), np.sin(t)
    Ri = np.array([[c, s], [-s, c]], np.float64)
    C = np.asarray(centre, np.float64)
    off = C - Ri @ (C + np.array([dx, dy], np.float64))
    return np.array([[Ri[0, 0], Ri[0, 1], off[0]], [Ri[1, 0], Ri[1, 1], off[1]]], np.float64)


def is_identity(dx, dy, turn_deg, eps=1e-9):
    return abs(dx) < eps and abs(dy) < eps and abs(turn_deg) < eps


def carry_prem(master_prem, dx, dy, turn_deg, centre, interp=cv2.INTER_CUBIC):
    """master_prem float32 (H, W, 4) premultiplied -> carried, same size; outside the canvas is transparent."""
    if is_identity(dx, dy, turn_deg):
        return master_prem.copy()
    h, w = master_prem.shape[:2]
    M = inverse_matrix(dx, dy, turn_deg, centre)
    out = cv2.warpAffine(master_prem, M, (w, h), flags=interp | cv2.WARP_INVERSE_MAP,
                         borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    # cubic overshoot: keep premultiplied colour within 0..alpha
    out[..., 3] = np.clip(out[..., 3], 0, 255)
    out[..., :3] = np.clip(out[..., :3], 0, out[..., 3:4])
    return out


def carry_mask(mask_f32, dx, dy, turn_deg, centre):
    if is_identity(dx, dy, turn_deg):
        return mask_f32.copy()
    h, w = mask_f32.shape[:2]
    M = inverse_matrix(dx, dy, turn_deg, centre)
    return cv2.warpAffine(mask_f32, M, (w, h), flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP,
                          borderMode=cv2.BORDER_CONSTANT, borderValue=0)


def field_maps(shape, dx, dy, turn_deg, centre, alpha=None, shift=None):
    """Backward maps (map_x, map_y, float32) for cv2.remap: the rigid carry's inverse, blended where alpha > 0 with a
    plain shift's inverse (y - shift): B(y) = (1 - alpha) R^-1 (y - C - t) + C  +  alpha (y - shift)."""
    h, w = shape
    M = inverse_matrix(dx, dy, turn_deg, centre)
    xs, ys = np.meshgrid(np.arange(w, dtype=np.float64), np.arange(h, dtype=np.float64))
    bx = M[0, 0] * xs + M[0, 1] * ys + M[0, 2]
    by = M[1, 0] * xs + M[1, 1] * ys + M[1, 2]
    if alpha is not None and shift is not None:
        a = alpha.astype(np.float64)
        bx = (1 - a) * bx + a * (xs - shift[0])
        by = (1 - a) * by + a * (ys - shift[1])
    return bx.astype(np.float32), by.astype(np.float32)


def carry_prem_field(master_prem, maps, interp=cv2.INTER_CUBIC):
    out = cv2.remap(master_prem, maps[0], maps[1], interp, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    out[..., 3] = np.clip(out[..., 3], 0, 255)
    out[..., :3] = np.clip(out[..., :3], 0, out[..., 3:4])
    return out


def carry_mask_field(mask_f32, maps):
    return cv2.remap(mask_f32, maps[0], maps[1], cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=0)
