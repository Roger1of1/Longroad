"""Bend a limb that stands free against the background: the layer right of (or left of) a line is turned about a joint, nothing below the joint moves and
the turn grows smoothly over the first pixels beyond it, so sleeve and outline stay whole."""
import cv2, numpy as np, la
def turn(p, joint, axis, deg, ramp, side=None, across=(1., 0.)):
    """p turned by deg (clockwise on the screen) about joint, for the points further than ramp[0] px along axis; full from ramp[1] on.
    side: (x0, x1) from the joint: left of x0 nothing moves (the upper arm's root, which is as high as the forearm)."""
    if abs(deg) < .05: return p
    a = np.array(axis, float); a /= np.linalg.norm(a); th = np.deg2rad(deg); tx, ty = la.GX - joint[0], la.GY - joint[1]; x, y = tx.copy(), ty.copy()
    for _ in range(12):
        w = np.clip((x * a[0] + y * a[1] - ramp[0]) / (ramp[1] - ramp[0]), 0, 1); v = 1 if side is None else np.clip((x * across[0] + y * across[1] - side[0]) / (side[1] - side[0]), 0, 1); v = np.maximum(v, np.clip((x * a[0] + y * a[1] - 45) / 20, 0, 1)); w = np.minimum(w, v); w = w * w * (3 - 2 * w) * th; c, s = np.cos(w), np.sin(w)
        x, y = .5 * x + .5 * (c * tx + s * ty), .5 * y + .5 * (-s * tx + c * ty)
    return cv2.remap(p, (x + joint[0]).astype(np.float32), (y + joint[1]).astype(np.float32), cv2.INTER_CUBIC, borderValue=0).clip(0, 1)
