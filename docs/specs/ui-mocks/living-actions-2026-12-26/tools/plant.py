"""What stands comes from the rest, not from the clip: the shoes and, for the older man, the cane."""
import cv2, numpy as np, la, head_and_arm as H
G = la.ORIGIN[1]
def cane(q, y0=G - 325, x0=425, x1=495):
    """The wood below the hand and the cane's dark tip."""
    u = H.rgb(q); a = q[..., 3] > .3; m = a & (u[..., 0] - u[..., 2] > .2) & (u[..., 0] > .42) & (u[..., 0] < .9) & (u[..., 0] - u[..., 1] < .32); m[:y0] = False; m[:, :x0] = False; m[:, x1:] = False
    cols = np.nonzero(m[G - 230:G - 60].sum(0) > 60)[0]
    if not len(cols): return m * 0.
    m[:, :cols[0] - 4] = False; m[:, cols[-1] + 5:] = False; m[G - 32:, cols[0] - 3:cols[-1] + 4] |= a[G - 32:, cols[0] - 3:cols[-1] + 4]; return cv2.dilate(m.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)
def far_hand(clip, t, deg=-19, about=(462, 482)):
    """The far sleeve and hand that hold the crook in another clip of him, on their own: laid behind the vest they hold the cane while the near hand is busy."""
    q = la.sample(clip, t); u = H.rgb(q); pale = (q[..., 3] > .5) & (u[..., 2] > .5) & (u[..., 0] > .78) & (la.GX > 430) & (la.GY > 285) & (la.GY < 520); n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(pale.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)))
    big = np.isin(lab, [j for j in range(1, n) if st[j, 4] > 150]).astype(np.uint8); big = cv2.morphologyEx(big, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8)); ring = cv2.dilate(big, np.ones((5, 5), np.uint8)); wood = (u[..., 0] - u[..., 2] > .25) & (u.mean(2) > .3)
    m = ((big > 0) | ((ring > 0) & ~wood)).astype(np.float32); a = q * cv2.GaussianBlur(m, (0, 0), .5)[..., None]; a[..., :3] *= np.array([.955, .93, 1.0], np.float32); a[..., :3] = np.minimum(a[..., :3], a[..., 3:]); return H.spin(a, deg, about)
def hold(p, arm, dx=0, dy=0):
    """arm behind him, but before the crook of the cane."""
    a = la.shift(arm, dx, dy); u = H.rgb(p); w = (p[..., 3] > .3) & (u[..., 0] - u[..., 2] > .2) & (u[..., 0] > .35) & (u[..., 0] < .85) & (la.GX > 424) & (la.GX < 484) & (la.GY > G - 296) & (la.GY < G - 225) & ~((u[..., 1] > .6)); w = cv2.dilate(cv2.morphologyEx(w.astype(np.uint8), cv2.MORPH_OPEN, np.ones((2, 2), np.uint8)), np.ones((3, 3), np.uint8)).astype(np.float32)[..., None]; back = p * w; o = p * (1 - w); under = a + back * (1 - a[..., 3:]); return o + under * (1 - o[..., 3:])
def own_hand(o, p, S):
    """The near hand stays on the cane: from its knuckles down everything right of the leg is the rest's own drawing (hand, crook, cane), before what the clip has further out."""
    z = np.clip((la.GY - (G - 293)) / 2, 0, 1) * np.clip((la.GX - 405) / 2, 0, 1); z = z[..., None]; u = H.rgb(p); far = p * ((la.GX > 446) & (u[..., 1] > .55) & (u[..., 2] > .4))[..., None]; far = far * cv2.dilate(cv2.morphologyEx((far[..., 3] > .5).astype(np.uint8), cv2.MORPH_OPEN, np.ones((4, 4), np.uint8)), np.ones((3, 3), np.uint8))[..., None]
    S = S * ((la.GX > 410) | (la.GY < G - 279))[..., None]; q = H.rgb(o); rest_ = ((la.GX > 392) & (la.GX < 410) & (la.GY > G - 284) & (la.GY < G - 230) & (q[..., 0] > .6) & (q[..., 2] > .42)).astype(np.uint8); o = o * (1 - cv2.dilate(rest_, np.ones((3, 5), np.uint8)))[..., None]      # and what the other hand leaves beside the leg
    return o * (1 - z) + (S + far * (1 - S[..., 3:])) * z
def plant(p, S, sole=46, knee=230, crook=G - 292, own=True):
    """p moved so that its shoes lie on the rest's; from the ankles down the rest's own drawing; the way that is left between ankle and hip is given out over the leg.
    With a cane (S has one): the rest's cane is laid in place of the clip's, from the hand down."""
    # a hand on the cane stays whole
    skin = lambda q: (lambda u: cv2.erode(((u[..., 1] > .70) & (u[..., 0] > .8)).astype(np.uint8), np.ones((2, 2), np.uint8)))(H.rgb(q)); bare = lambda q: q * (1 - (cv2.dilate(cane(q, crook), np.ones((3, 9), np.uint8)) * (1 - skin(q)))[..., None]); wood = cane(S, crook); has = wood.sum() > 900; s0 = bare(S) if has else S; q = p
    b = s0[G - sole:G + 1, :, 3] > .5; xs = np.nonzero(b.any(0))[0]; box = (xs[0] - 4, G - sole - 14, xs[-1] + 5, G - 1)
    c0 = bare(p) if has else p; dx, dy, e = H.align(c0, s0, box)
    w = np.clip((la.GY - (G - knee)) / (knee - sole), 0, 1); w = w * w * (3 - 2 * w); c0 = cv2.remap(c0, (la.GX - dx * w).astype(np.float32), (la.GY - dy * w).astype(np.float32), cv2.INTER_CUBIC, borderValue=0).clip(0, 1); c0[..., :3] = np.minimum(c0[..., :3], c0[..., 3:])
    f = np.clip((la.GY - (G - sole)) / 5, 0, 1)[..., None]; o = c0 * (1 - f) + s0 * f
    if has: c = S * cv2.dilate(wood, np.ones((5, 9), np.uint8))[..., None]; o = c + o * (1 - c[..., 3:])
    if has and own: o = own_hand(o, p, S)
    return o, (round(dx, 1), round(dy, 1), round(e, 3))
def sit_still(p, T, dx, y):
    """Seated: the clip's picture dx px over; from the row y down (arms, seat, legs) the rest's own drawing."""
    q = la.shift(p, dx, 0); a, b, e = H.align(q, T, (380, 600, 520, 764) if dx else (400, 560, 560, 764)); q = la.shift(q, 0, round(b)); f = np.clip((la.GY - y) / 14 + .5, 0, 1); f = (f * f * (3 - 2 * f))[..., None]; return q * (1 - f) + T * f, (round(a, 1), round(b, 1), round(e, 3))
