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
PARTING = {0: [(401, 520), (405, 545), (409, 565), (415, 596)], 12: [(410, 525), (414, 548), (419, 584), (420, 600)]}
BACK = {15: [(324, 541), (329, 550), (341.5, 571), (351.5, 590)], 27: [(339, 548), (344, 560), (350, 575)]}
FREE = {0: 0, 3: 568, 6: 546, 9: 552, 12: 588, 15: 550}      # below this row no hand of the walk hides the front of his trousers
_L, _F = {}, {}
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
    blue = (q[..., 3] > .1) & ((q[..., 2] > .92 * q[..., 0]) | (q[..., 0] > .68 * q[..., 3])); blue[h + 40:] = False; blue = cv2.dilate(cv2.morphologyEx(blue.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)), np.ones((5, 5), np.uint8)) > 0
    q[blue] = 0; m = m | blue
    hole = (hull > 0) & (m | (q[..., 3] < .6)) & (np.arange(la.H)[:, None] < h + 66); hole &= cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    c = np.clip(np.where(q[..., 3:] > .1, q[..., :3] / np.maximum(q[..., 3:], .1), 0) * 255, 0, 255).astype(np.uint8); known = cv2.erode((q[..., 3] > .95).astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    known = cv2.erode(known.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0; y0, y1, x0, x1 = h - 40, h + 110, 180, 560; bright = q[..., 0] > .42 * q[..., 3]
    def paint(ok): f = np.zeros_like(c, np.float32); t = ~(known & ok); f[y0:y1, x0:x1] = cv2.inpaint(c[y0:y1, x0:x1], (t[y0:y1, x0:x1] * 255).astype(np.uint8), 5, cv2.INPAINT_TELEA).astype(np.float32) / 255; return cv2.GaussianBlur(f, (0, 0), 2)
    if k in PARTING:                                    # two legs under the hole: each in its own colour, the line between them drawn on
        px = np.interp(np.arange(la.H), [y for _, y in PARTING[k]], [x for x, _ in PARTING[k]])[:, None]; s_ = np.clip(la.GX - px + .5, 0, 1)[..., None]
        f = paint(bright) * (1 - s_) + paint(~bright) * s_; f *= 1 - .35 * np.exp(-((la.GX - px) / 1.1) ** 2)[..., None]
    else: f = paint(bright | (k != 15))
    _F[k] = f
    w = cv2.GaussianBlur(hole.astype(np.float32), (0, 0), .7); w = np.where(cv2.dilate(hole.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0, np.maximum(w, hole), 0)[..., None]
    q = q * (1 - w) + np.dstack([f, np.ones_like(f[..., :1])]) * w; keep = cv2.dilate((q[..., 3] > .5).astype(np.uint8), np.ones((5, 5), np.uint8)); q = q * keep[..., None]
    _L[k] = q; return q
def corner(u):
    """The front corner of the jacket's hem in an upper body laid on its place."""
    y, _ = colours(u); h = int(hem(u)[1]); r = y[h - 26:h - 6]; r = r[:, :440]; xs = [np.nonzero(v)[0].max() for v in r if v.any()]
    return float(np.median(xs[8:12])) + 1.5, h - 17.
def fit(q, u, k, front=None):
    """The legs under this very hem: from the jacket's front corner a line runs into the walk's own front edge of the trousers; nothing stands before it, and what
    the walk's hand had hidden behind it is filled. Behind, the two steps where the walk's hand had been are rounded."""
    xc, yc = front or corner(u); q = q.copy(); edge = lambda y: float(np.nonzero(q[y, 330:480, 3] > .5)[0].max() + 330.5)
    yp = int(max(FREE.get(k, 0), yc + 10)); xp = edge(yp); f = np.dstack([_F[k], np.ones(q.shape[:2], np.float32)]); Y = la.GY
    if k == 15: q[534:550, 419:440] = 0                  # specks of the walk's far hand
    if xp >= xc:
        x = np.interp(np.arange(la.H), [yc - 4, yp], [xc - 2, xp]); t = np.clip((np.arange(la.H) - yc) / (yp - yc), 0, 1); x = (x + 3.0 * t * (1 - t) * min(1, (yp - yc) / 40))[:, None]
        rows = (Y >= yc - 4) & (Y <= yp); inside = np.clip(x - la.GX + .5, 0, 1); add = np.where(rows & (la.GX > x - 45), inside, 0)[..., None]
        q = np.where(rows[..., None], q * inside[..., None], q); q = q + f * np.clip(add - q[..., 3:], 0, 1)
        q[:int(yc) - 4, int(xc) - 3:] = 0
    else: q[:int(yc) + 1, int(xc) - 3:] = 0
    q[:int(yc) + 4, :360] = 0
    if k in BACK:
        ys = [y for _, y in BACK[k]]; x = np.interp(np.arange(la.H), ys, [x for x, _ in BACK[k]])[:, None]; rows = (Y >= ys[0]) & (Y <= ys[-1]); inside = np.clip(la.GX - x + .5, 0, 1)
        q = np.where((rows & (la.GX < x + 45))[..., None], q * inside[..., None], q); add = np.where(rows & (la.GX < x + 45), inside, 0)[..., None]; q = q + f * np.clip(add - q[..., 3:], 0, 1)
        q[:ys[0], :int(x[ys[0], 0])] = 0
    return q
def upper(p):
    m = cloth(p); _, h = hem(p); h = int(h); s = cv2.GaussianBlur(cv2.dilate(m, np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), .8); q = p.copy()
    q[h - 42:] *= s[h - 42:, :, None]; return q                      # the clip's own trousers beside the hem go too
def over(a, b): return a + b * (1 - a[..., 3:])
