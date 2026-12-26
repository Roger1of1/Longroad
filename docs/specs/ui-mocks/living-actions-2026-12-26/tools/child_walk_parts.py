"""The child on his way: the legs are the walk loop's own drawings, the body, the head and the arms the clip's. The seam is the jacket's hem.
legs(k): the walk loop's drawn frame without the jacket and the near hand; what they hid of the trousers (a few pixels under the hem and under the hand) is
filled with the trousers' own colour.  upper(p): a clip picture without its legs.  hem(p): the hem's middle and height, for laying one on the other."""
import cv2, numpy as np, la
G = la.ORIGIN[1]
def colours(p):
    a = p[..., 3] > .35; c = np.where(p[..., 3:] > .1, p[..., :3] / np.maximum(p[..., 3:], .1), 0); r, g, b = c[..., 0], c[..., 1], c[..., 2]
    yel = a & (r > .78) & (g > .55) & (b < .72) & (r - b > .25) & (g - b > .1); skin = a & (r > .85) & (g > .70) & (b > .58) & ~yel
    yel[G - 150:] = False; skin[G - 130:] = False; return yel, skin
def cloth(p):
    """The jacket and the hands with their outline, soft at the edge."""
    y, s = colours(p); m = cv2.morphologyEx((y | s).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)); m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(m)
    for k in range(1, n):
        if st[k, 4] < 60: m[lab == k] = 0
    return m
def hem(p):
    y, _ = colours(p); y = cv2.morphologyEx(y.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)); y[:G - 300] = 0
    rows = y.sum(1); h = max(r for r in range(G - 300, G - 150) if rows[r] > 45)                     # the lowest row wide enough to be the hem, not a sleeve
    x = np.nonzero(y[h - 9:h - 1].sum(0) > 1)[0]; runs = np.split(x, np.nonzero(np.diff(x) > 4)[0] + 1); r = max(runs, key=len)
    return np.array([(r[0] + r[-1]) / 2, h], float)
CORNER = {12: np.array([[425, 546]]), 15: np.array([[323, 541]])}     # where the hand hides a corner of the trousers under the hem
_L = {}
def legs(age, k):
    if k in _L: return _L[k]
    p = la.premul(la.walk(age, k)); m = cv2.dilate(cloth(p), np.ones((5, 5), np.uint8)) > 0; _, h = hem(p); h = int(h)
    q = p.copy(); q[m] = 0; q[:h - 22] = 0
    n, lab, st, _ = cv2.connectedComponentsWithStats((q[..., 3] > .3).astype(np.uint8))
    for j in range(1, n):
        if st[j, 4] < 150: q[lab == j] = 0
    band = np.zeros(q.shape[:2], np.uint8); band[h - 22:h + 66] = (q[h - 22:h + 66, :, 3] > .6); n, lab, st, _ = cv2.connectedComponentsWithStats(band)
    pts = np.concatenate([np.argwhere(band)[:, ::-1], CORNER.get(k, np.zeros((0, 2)))])
    hull = np.zeros_like(band); cv2.fillConvexPoly(hull, cv2.convexHull(pts.astype(np.int32)), 1)
    top = int(pts[:, 1].min()); hull[:max(top, h - 20)] = 0
    blue = (q[..., 3] > .1) & (q[..., 2] > .92 * q[..., 0]); blue[h + 40:] = False; blue = cv2.dilate(cv2.morphologyEx(blue.astype(np.uint8), cv2.MORPH_OPEN, np.ones((4, 4), np.uint8)), np.ones((7, 7), np.uint8)) > 0
    q[blue] = 0; m = m | blue
    hole = (hull > 0) & (m | (q[..., 3] < .6)) & (np.arange(la.H)[:, None] < h + 66); hole &= cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    c = np.clip(np.where(q[..., 3:] > .1, q[..., :3] / np.maximum(q[..., 3:], .1), 0) * 255, 0, 255).astype(np.uint8); known = cv2.erode((q[..., 3] > .95).astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    known &= (q[..., 0] > .40 * q[..., 3]) | (k != 15); todo = ~known; y0, y1, x0, x1 = h - 40, h + 110, 180, 560
    f = np.zeros_like(c, np.float32); f[y0:y1, x0:x1] = cv2.inpaint(c[y0:y1, x0:x1], (todo[y0:y1, x0:x1] * 255).astype(np.uint8), 5, cv2.INPAINT_TELEA).astype(np.float32) / 255
    w = cv2.GaussianBlur(hole.astype(np.float32), (0, 0), .7); w = np.where(cv2.dilate(hole.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0, np.maximum(w, hole), 0)[..., None]
    q = q * (1 - w) + np.dstack([f, np.ones_like(f[..., :1])]) * w; keep = cv2.dilate((q[..., 3] > .5).astype(np.uint8), np.ones((5, 5), np.uint8)); q = q * keep[..., None]
    _L[k] = q; return q
def upper(p):
    m = cloth(p); _, h = hem(p); h = int(h); s = cv2.GaussianBlur(cv2.dilate(m, np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), .8); q = p.copy()
    q[h - 12:] *= s[h - 12:, :, None]; return q
def over(a, b): return a + b * (1 - a[..., 3:])
