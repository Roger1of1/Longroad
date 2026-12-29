"""The walk loop goes on, picture for picture; from the clip come only the turned head and the far arm that waves.
  align(c, l): how far to move clip picture c so that its neck (the scarf's wrap and the collar) lies on the loop picture l's.
  join(c, l, ...): the head over the loop's scarf, cut through the middle of the wrap (the same drawing in both, laid on each other), the arm
  behind the loop's body.  front(l): the coat without the far hand that swings beyond it (when that arm is up, it cannot be down too)."""
import cv2, numpy as np, la
def rgb(p): return np.where(p[..., 3:] > .1, p[..., :3] / np.maximum(p[..., 3:], .1), 0)
def wrap(p, y1=330):
    """The scarf round the neck: its box, and the straight middle line through it (y = a + b x)."""
    c = rgb(p); m = (p[..., 3] > .6) & (c[..., 0] > .45) & (c[..., 1] < .42) & (c[..., 2] < .45) & (c[..., 0] - c[..., 1] > .25); m[y1:] = False
    hair = (p[..., 3] > .6); top = int(np.nonzero(hair.any(1))[0][0]); m[:top + 70] = False
    m = cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)); n, lab, st, _ = cv2.connectedComponentsWithStats(m)
    return lab == 1 + int(np.argmax(st[1:, 4]))
def spin(p, deg, about):
    """p turned as a whole (degrees, clockwise) about a point."""
    return p if abs(deg) < .05 else np.clip(cv2.warpAffine(p, cv2.getRotationMatrix2D(tuple(map(float, about)), -deg, 1), (la.W, la.H), flags=cv2.INTER_CUBIC, borderValue=0), 0, 1)
def align(c, l, box):
    """box: x0, y0, x1, y1 round the wrap's lower half and the collar in the loop's picture; searched 26 px each way, to a tenth of a pixel."""
    x0, y0, x1, y1 = box; R = 26; g = lambda p: np.dstack([p[..., :3] + (1 - p[..., 3:]) * np.array([.2, .4, .9]), p[..., 3]]).astype(np.float32)
    r = cv2.matchTemplate(g(c)[y0 - R:y1 + R, x0 - R:x1 + R], g(l)[y0:y1, x0:x1], cv2.TM_SQDIFF); _, _, (mx, my), _ = cv2.minMaxLoc(r)
    s = lambda q, i: 0. if not 0 < i < len(q) - 1 else .5 * (q[i - 1] - q[i + 1]) / (q[i - 1] - 2 * q[i] + q[i + 1])
    return R - mx - float(s(r[my], mx)), R - my - float(s(r[:, mx], my)), float(np.sqrt(r[my, mx] / ((y1 - y0) * (x1 - x0) * 4)))
def front(l, y0, y1, xa, xb):
    """Take away what stands beyond the coat's own front line between rows y0 and y1; the line runs near xa (at y0) to xb (at y1) and is the darkest stroke there."""
    o = l.copy(); lum = l[..., :3].mean(2) + (1 - l[..., 3]); ys = np.arange(y0, y1); xs = []
    for y in ys:
        x = xa + (xb - xa) * (y - y0) / (y1 - y0); a = int(round(x)) - 5; xs.append(a + int(np.argmin(lum[y, a:a + 11] + .012 * np.abs(np.arange(11) - 5))))
    xs = np.convolve(np.pad(np.median(np.lib.stride_tricks.sliding_window_view(np.pad(np.array(xs, float), 7, mode='edge'), 15), 1), 4, mode='edge'), np.ones(9) / 9, 'valid')
    for y, x in zip(ys, xs): o[y] *= np.clip(x + 1.6 - np.arange(la.W), 0, 1)[:, None]
    return o
def front_line(l, line, keep_dark):
    """As front(), along a bent line [(x, y), ...]; keep_dark: the trousers beyond the line stay, only sleeve, hand and their outline go."""
    lum = l[..., :3].mean(2) + (1 - l[..., 3]); P_ = np.array(line, float); ys = np.arange(int(P_[0, 1]), int(P_[-1, 1])); xs = []
    for y in ys: a = int(round(np.interp(y, P_[:, 1], P_[:, 0]))) - 4; xs.append(a + int(np.argmin(lum[y, a:a + 9] + .015 * np.abs(np.arange(9) - 4))))
    xs = np.convolve(np.pad(np.median(np.lib.stride_tricks.sliding_window_view(np.pad(np.array(xs, float), 7, mode='edge'), 15), 1), 4, mode='edge'), np.ones(9) / 9, 'valid')
    side = np.zeros(l.shape[:2], np.float32)
    for y, x in zip(ys, xs): side[y] = np.clip(np.arange(la.W) - x - .6, 0, 1); side[y, int(x) + 130:] = 0
    if keep_dark:
        c = rgb(l); dark = (l[..., 3] > .4) & (c[..., 0] < .62) & (c[..., 0] - c[..., 2] > .06) & (c[..., 1] < .4); n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(dark.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)))
        side[cv2.dilate((lab == 1 + int(np.argmax(st[1:, 4]))).astype(np.uint8), np.ones((3, 3), np.uint8)) > 0] = 0
        o = l * (1 - side)[..., None]; n, lab, st, _ = cv2.connectedComponentsWithStats((o[..., 3] > .1).astype(np.uint8)); o[(lab != 1 + int(np.argmax(st[1:, 4])))] = 0; return o
    return l * (1 - side)[..., None]
def back(l, line):
    """Take away the far sleeve that swings out behind the coat: orange paint left of the coat's own back line [(x, y), ...]; the scarf before it stays."""
    pts = np.array(line, float); y = np.arange(int(pts[0, 1]), int(pts[-1, 1]) + 1); x = np.interp(y, pts[:, 1], pts[:, 0]); c = rgb(l); o = l.copy()
    side = np.zeros(l.shape[:2], np.float32)
    for yy, xx in zip(y, x): side[yy] = np.clip(xx - 1.2 - np.arange(la.W), 0, 1); side[yy, :int(xx) - 34] = 0
    red = (l[..., 3] > .3) & (c[..., 0] - c[..., 1] > .3) & (c[..., 1] < .45); red = cv2.dilate(red.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0; red &= la.GY < 362
    return o * (1 - side * ~red)[..., None]
def cut_out(l, poly):
    m = np.zeros(l.shape[:2], np.uint8); cv2.fillPoly(m, [np.int32(np.array(poly) * 16)], 1, lineType=cv2.LINE_8, shift=4); return l * (1 - cv2.GaussianBlur(m.astype(np.float32), (0, 0), .5) * (m > 0))[..., None]
def join(c, l, cut, arm=None, feather=3.0):
    """cut: (xa, ya, xb, yb), the line through the wrap in the loop's picture; above it the clip, below it the loop. arm: the arm's own picture (on the loop's place)."""
    xa, ya, xb, yb = cut; d = la.GY - (ya + (yb - ya) * (la.GX - xa) / (xb - xa)); w = np.clip(.5 - d / (2 * feather), 0, 1)[..., None]
    body = l * (1 - w); head = c * w; o = body + head                            # one line, two pictures that agree along it
    return o if arm is None else o + arm * (1 - o[..., 3:])
def far_arm(c, body, y0, y1, xmin, yneck):
    """The clip's far arm: what stands beyond the loop's body (rows y0 to y1, right of xmin), one piece, with a few pixels of its root under the body."""
    a = c.copy(); a[:y0] = 0; a[y1:] = 0; out = (a[..., 3] > .02) & ~(cv2.dilate((body[..., 3] > .3).astype(np.uint8), np.ones((7, 7), np.uint8)) > 0); out[:, :xmin] = False
    n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(out.astype(np.uint8), cv2.MORPH_OPEN, np.ones((4, 4), np.uint8)))
    ok = [j for j in range(1, n) if st[j, 4] >= 60 and st[j, 1] + st[j, 3] > yneck]     # a nose or a chin that reaches further than the loop's is no arm
    if not ok: return None
    k = max(ok, key=lambda j: st[j, 4]); keep = cv2.dilate((lab == k).astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17))); keep[:, :xmin] = 0
    keep[cv2.dilate(((lab > 0) & (lab != k)).astype(np.uint8), np.ones((7, 7), np.uint8)) > 0] = 0            # the clip's own coat, cane or near hand beside it
    return a * cv2.GaussianBlur(keep.astype(np.float32), (0, 0), .6)[..., None]
