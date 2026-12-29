"""What the wave clips give each age (their head, turned to us, and their far arm) and how it is laid on any picture of him whose body is drawn already: a
frame of the walk, the standing rest, the seated rest. All places are in the stage's pixels, on the walk's frame 00."""
import os, cv2, numpy as np, la, phase, bend, head_and_arm as H
C = dict(
 child=dict(clip='child-wave-walk-1', box=(354, 304, 430, 352), cut=(353, 311, 438, 325), arm=(60, 520, 415, 335), headx=495, bottom={8.8: 505, 12: 430, 14: 405, 18: 390, 66: 392, 70: 408, 72.8: 436, 74: 450, 76: 500}, root=14, pale=True, wrap={'S': [(297, 300), (297.5, 288), (299, 283.5), (302, 281), (307, 280.5), (312, 283), (325, 285.5), (340, 288.5), (355, 289.7), (378, 289.3), (385, 288.5), (390, 290), (393, 296)],
         'T': [(232, 496), (233, 483), (235, 476), (238, 473), (243, 473.3), (255, 479.5), (270, 486.5), (285, 492.4), (300, 497.4), (311, 499.4), (316, 497.4), (321, 501.5), (323, 507)]}, joint=(481, 312), wrist=(498, 232), axis=(.18, -1), side=(-34, -14), neck=(398, 318),
   front={}, out={}, back={}, line={15: [(432, 360), (420, 432), (417, 480), (419, 518), (419, 545)], 18: [(430, 370), (418, 410), (415, 460), (418, 520), (421, 570)], 21: [(431, 380), (427, 400), (421, 420), (419, 434), (416, 460), (415, 480), (418, 510), (421, 537), (424, 575)],
         24: [(432, 386), (428, 402), (424, 420), (421, 434), (418, 460), (417, 480), (419, 510), (422, 537), (424, 575)], 27: [(432, 370), (422, 410), (418, 470), (422, 540), (424, 575)]}),
 middle=dict(clip='middle-wave-walk-1', box=(330, 196, 415, 262), cut=(343, 187, 411, 209), arm=(60, 505, 415, 250), side=(-34, -13), joint=(478, 290), wrist=(494, 212), axis=(.12, -1), neck=(378, 190), line={},
   # the far hand that swings out in front, away while that arm is up: drawn frame of the loop -> rows and front line
   front={0: (386, 520, 427.5, 446), 21: (386, 520, 426, 444), 24: (386, 520, 425.5, 443), 27: (386, 520, 426.5, 445)},
   back={9: [(325, 312), (327, 330), (330, 345), (332.5, 362), (333.4, 382), (326.4, 404.5), (320, 426), (316.4, 441)],
         12: [(327.5, 315), (332, 343), (334.7, 363.6), (334.7, 384), (325.6, 410), (318.4, 432), (313, 453)],
         15: [(329, 317), (334, 348), (336.7, 363), (336.7, 381), (329.5, 404.5), (323, 424.5), (320.4, 434.5)]},
   out={24: [(426, 366), (441, 366), (441, 386), (426, 386)], 27: [(426.6, 366), (442, 366), (442, 386), (426.6, 386)], 0: [(428, 366), (442, 366), (442, 386), (429.5, 396), (431.3, 415), (434.3, 445), (445, 445), (445, 380), (428, 380)]}),
 old=dict(clip='old-wave-walk-2', box=(318, 215, 402, 275), cut=(322, 220, 398, 238), arm=(60, 482, 400, 280), side=(-30, -8), joint=(458, 312), wrist=(470, 236), axis=(.1, -1), neck=(362, 225), front={}, back={}, line={},
   out={k: [(431.5, 451), (428, 461), (423.8, 470), (421, 478), (426, 483), (430, 488), (433.5, 495), (436, 511), (462, 511), (462, 446)] for k in (30, 33)}))
LAST = None                                                  # the head put() laid on last, before it was cut at the scarf
def bare_head(p):
    """The head alone (no scarf, no hand beside it), the middle of its hair and its top."""
    q = H.rgb(p); a = p[..., 3] > .5; t = int(np.nonzero(a[:, 250:480].sum(1) > 12)[0][0]); xs = np.nonzero(a[t + 25:t + 45, 250:480].sum(0) > 10)[0] + 250; runs = np.split(xs, np.nonzero(np.diff(xs) > 6)[0] + 1); r = max(runs, key=len); cx = (r[0] + r[-1]) / 2
    red = (p[..., 3] > .2) & (q[..., 0] > .35) & (q[..., 1] < .45) & (q[..., 2] < .47) & (q[..., 0] - q[..., 1] > .2) & (q[..., 2] > q[..., 1] - .05) & (la.GY > t + 98); n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(red.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)))
    big = [j for j in range(1, n) if st[j, 4] > 250 and st[j, 1] + st[j, 3] > t + 140]; o = p * ~(cv2.dilate(np.isin(lab, big).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0)[..., None]; o[:, :max(0, int(cx) - 72)] = 0; o[:, int(cx) + 72:] = 0; o[t + 135:] = 0
    n, lab, st, _ = cv2.connectedComponentsWithStats((o[..., 3] > .02).astype(np.uint8)); return o * (lab == 1 + int(np.argmax(st[1:, 4])))[..., None], cx, t
EDGE = {('child', 'S'): C['child']['wrap']['S'], ('child', 'T'): C['child']['wrap']['T'],      # the upper edge of the scarf in every rest
        ('middle', 'S'): [(337, 198), (341, 186), (344, 176), (346, 171.5), (350, 169.6), (356, 169.8), (363, 172), (380, 178.7), (398, 185.2), (409, 189.7), (413, 195), (415, 203)],
        ('old', 'S'): [(322, 228), (325, 208), (328, 203.5), (332, 202), (338, 202.6), (350, 205.8), (370, 209.6), (389, 213), (399, 214.6), (403, 219), (406, 226)],
        ('middle', 'T'): [(270, 410), (272, 403), (277, 398.5), (279, 388), (283, 384), (290, 382.6), (296, 384.2), (308, 388.7), (330, 398.2), (344, 405.2), (352, 409.2), (358, 415), (361, 422)],
        ('old', 'T'): [(240, 472), (243, 464), (247, 458), (247.5, 448), (250, 443), (255, 440.3), (262, 441.8), (280, 447), (300, 453.5), (320, 460.9), (329, 465), (333, 472)]}
def finish(frames, age, ends, w_first=6, uncut=None, settle=True):
    """Every pack that begins or ends on a rest: the rest's hair in all its pictures (from W: growing over the last ones), the head at the joins, the rest of the small way."""
    frames = [f.copy() for f in frames]; n = len(frames) - 1; b = ends[1]; w = [0.] + [1.] * (n - 1) + [0.]
    if ends[0] == 'W': w = [min(1., max(0., (i - w_first) / 8)) for i in range(n)] + [0.]
    if ends[0] != 'W' and ends[0] != b:                      # from one rest to another: each half has its own rest's hair, and its own head at the join
        a = ends[0]; r = np.clip((np.arange(n + 1) / n - .3) / .4, 0, 1); r = r * r * (3 - 2 * r); r[0], r[-1] = 0, 0; q = 1 - np.clip((np.arange(n + 1) / n - .3) / .4, 0, 1); q[0] = 0
        frames, h0 = la.hair_like(frames, age, a, 1, q.tolist()); frames, h = la.hair_like(frames, age, b, n - 1, r.tolist()); la.soft_ends(frames, first=a == 'S', last=b == 'S'); print('  hair', h0, h); return frames
    if not settle: frames, h = la.hair_like(frames, age, b, n - 1, w); la.soft_ends(frames); print('  hair', h); return frames
    frames, h = la.hair_like(frames, age, b, n - 1, w); frames, m = la.settle_heads(frames, age, b, EDGE[age, b], first=ends[0] != 'W', uncut=uncut); la.soft_ends(frames, first=ends[0] != 'W'); print('  hair', h, 'head at the joins (x, y, size)', m); return frames
at = lambda t, k: float(np.interp(k, sorted(t), [t[x] for x in sorted(t)]))
class Person:
    def __init__(self, age, matte): self.age, self.c = age, C[age]; self.clip = phase.load_clip(age, matte)
    def no_far_arm(self, l, lk):
        """The walk's frame lk without its own far arm."""
        c, b = self.c, l
        if lk in c['front']: b = H.front(l, *c['front'][lk])
        if lk in c['back']: b = H.back(b, c['back'][lk])
        if lk in c['out']: b = H.cut_out(b, c['out'][lk])
        if lk in c['line']: b = H.front_line(l, c['line'][lk], True)
        if self.age == 'child' and lk == 15:             # there the hand hid the front of his thigh
            import child_walk_parts as P; b = P.over(b, P.fit(P.legs('child', 15), None, 15, (417., 533.)))
        return b
    def place(self, base):
        """Where the neck stands in another picture of him: the whole pixels from the walk's frame 00, and the turn that fits best."""
        w = la.premul(la.walk(self.age, 0)); x0, y0, x1, y1 = self.c['box']; x0 += 0; best = None; g = lambda p: np.dstack([p[..., :3] + (1 - p[..., 3:]) * np.array([.2, .4, .9]), p[..., 3]]).astype(np.float32)
        for deg in np.arange(-24, 24.1, 1.5):
            t = g(H.spin(w, deg, self.c['neck']))[y0:y1, x0:x1]; r = cv2.matchTemplate(g(base)[60:620, 150:640], t, cv2.TM_SQDIFF_NORMED); v, _, (mx, my), _ = cv2.minMaxLoc(r)
            if best is None or v < best[0]: best = (v, mx + 150 - x0, my + 60 - y0, float(deg))
        return best
    def put(self, base, body, head, arm=None, deg=0, before=0, nod=0, off=(0, 0), turn=0, cutarm=None, tint=None, cut=None, swing=0):
        """body (base without what must go) with the clip's head at time `head` and its arm at time `arm`; deg: the forearm's wave, before: the frame before's."""
        c = self.c; o = np.array(off, float); box = tuple(int(v) for v in np.array(c['box']) + np.tile(o, 2)); n0 = np.array(c['neck'], float); info = {}
        def lay(t): q = la.sample(self.clip, t); q = H.spin(q, turn, n0); q = la.shift(q, *o); x, y, e = H.align(q, base, box); return la.shift(q, x, y), np.array([x, y]) + o, e
        rot = lambda p: n0 + np.array([[np.cos(np.deg2rad(turn)), -np.sin(np.deg2rad(turn))], [np.sin(np.deg2rad(turn)), np.cos(np.deg2rad(turn))]]) @ (np.array(p, float) - n0)
        def own(shift_):                                     # the stage's points in the clip's own places
            t_ = np.deg2rad(turn); dx, dy = la.GX - n0[0] - shift_[0], la.GY - n0[1] - shift_[1]; return n0[0] + np.cos(t_) * dx + np.sin(t_) * dy, n0[1] - np.sin(t_) * dx + np.cos(t_) * dy
        hc, s, e = lay(head); info['fit'] = round(e, 3); zone = (c['arm'][0], int(c['arm'][1] + o[1]), int(c['arm'][2] + o[0]), int(c['arm'][3] + o[1])); a = None
        if arm is not None:
            ac, sa, _ = lay(arm)
            if c.get('pale'):                                # the child's jacket front stands further out in the clip than in his walk: paler than the far sleeve, close to the body, it is no arm; nor is his hair
                q = H.rgb(ac); X_, Y_ = own(sa); near = X_ < 452; y_ = (ac[..., 3] > .1) & (q[..., 0] > .75) & (q[..., 1] > .70) & (q[..., 2] > .33) & (q[..., 0] - q[..., 2] > .34) & near & (Y_ > c['joint'][1] + 8)
                y_ = cv2.dilate(cv2.morphologyEx(y_.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)), np.ones((5, 5), np.uint8)) > 0; ac = ac * ~(y_ | (near & (Y_ > at(c['bottom'], arm))) | ((X_ < 455) & (Y_ < 300)))[..., None]
            if c.get('root'):                                # its root drawn on towards the body, which stands further back in the walk
                X_, Y_ = own(sa); ac = cv2.remap(ac, (la.GX + c['root'] * np.clip((505 - X_) / 62, 0, 1)).astype(np.float32), la.GY, cv2.INTER_LINEAR, borderValue=0)
            xa, ya, xb, yb = c['cut']; (xa, ya), (xb, yb) = rot((xa, ya)) + o, rot((xb, yb)) + o; trunk = body * (la.GY > ya + (yb - ya) * (la.GX - xa) / (xb - xa) - 2)[..., None]      # his head there is not in the way of the arm
            a = H.far_arm(ac, trunk, *zone)
            if a is not None and swing: a = H.spin(a, swing, rot((432, 352)) + sa) * 1.0      # the whole arm lower, about the shoulder
            if a is not None and tint is not None: q = H.rgb(a); m = np.clip((.62 - q[..., 2:]) / .15, 0, 1) * np.clip((q[..., :1] - .55) / .2, 0, 1); a = np.dstack([a[..., :3] * (1 + (np.array(tint) - 1) * m), a[..., 3]]); a[..., :3] = np.minimum(a[..., :3], a[..., 3:])
            if a is not None and cutarm: a = H.cut_out(a, cutarm)
            if a is not None and (deg or before):
                ax = rot(n0 + np.array(c['axis'])) - n0; a = bend.turn(a, rot(c['wrist']) + sa, ax, -.5 * (deg - before), (-8, 12)); a = bend.turn(a, rot(c['joint']) + sa, ax, deg, (4, 50), c['side'], rot(n0 + np.array([1., 0.])) - n0)
        if c.get('pale'):
            q = H.rgb(hc); hc = hc * ~((own(s)[0] > 428) & (own(s)[1] > 285) & (q[..., 0] > .7) & (q[..., 1] > .5) & (q[..., 2] < .5) & (q[..., 1] - q[..., 2] > .2))[..., None]; hc = hc * (own(s)[0] < (453 if 16.2 < head < 67.6 else 495))[..., None] * ~((own(s)[0] > 441) & (own(s)[1] > 301) & (16.2 < head < 67.6))[..., None]
        else:
            h = H.far_arm(hc, body, *zone)
            if h is not None: hc = hc * (1 - np.clip(cv2.dilate(h[..., 3], np.ones((3, 3))) * 4, 0, 1))[..., None]
            hc[:, zone[2] + 45:] = 0
        n, lab, st, _ = cv2.connectedComponentsWithStats((hc[..., 3] > .02).astype(np.uint8)); hc = hc * (lab == 1 + int(np.argmax(st[1:, 4])))[..., None]      # nothing but the head
        if nod: hc = bend.turn(hc, n0 + s, (0, -1), nod, (-4, 14))
        global LAST; LAST = la.shift(bare_head(hc)[0], 0, 3 if cut and c.get('pale') else 0)
        if cut and not c.get('pale'):                        # seated, the grown-up and the older man: the rest's scarf whole, the head alone above its edge, the rest's own neck where the head leaves it open
            top = np.array(cut, float); yt = np.interp(la.GX, top[:, 0], top[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; h_ = LAST; t_ = int(np.nonzero((h_[..., 3] > .5).any(1))[0][0]); th = cv2.dilate(cv2.morphologyEx((h_[..., 3] > .5).astype(np.uint8), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (13, 13))), np.ones((3, 3), np.uint8)); th[:t_ + 100] = 1
            if self.age == 'old': fl_ = cv2.dilate(cv2.morphologyEx(((h_[..., 3] > .5) & (H.rgb(h_).mean(2) > .6)).astype(np.uint8), cv2.MORPH_OPEN, np.ones((7, 7), np.uint8)), np.ones((5, 5), np.uint8)); fl_[:t_ + 106] = 1; th = th * fl_      # threads of the clip's scarf under his chin
            h_ = h_ * th[..., None]; LAST = h_; info['arm'] = a is not None; r_ = body * below; o_ = h_ * (1 - below) * (1 - r_[..., 3:]) + r_
            ys_ = (h_[..., 3] > .5) & (la.GY > yt - 34) & (la.GY < yt - 6); xs_ = np.nonzero(ys_.sum(0) > 6)[0]
            if len(xs_): o_ = o_ + body * (1 - below) * ((la.GY > yt - 26) & (la.GX > xs_[0] + 3) & (la.GX < np.minimum(xs_[-1] - 3, top[-1, 0] - 11 - np.clip(yt - la.GY, 0, 9))))[..., None] * (1 - o_[..., 3:])
            return (o_ if a is None else o_ + a * (1 - o_[..., 3:])), info
        if cut and c.get('pale'):                            # a rest's own scarf stays whole: its wrap over the clip's, his face before both
            red = lambda p: (lambda q: (p[..., 3] > .3) & (q[..., 0] > .42) & (q[..., 1] < .47) & (q[..., 2] < .48) & (q[..., 0] - q[..., 1] > .24) & (q[..., 2] > q[..., 1] - .03))(H.rgb(p))
            hc = la.shift(hc, 0, 3); X_, Y_ = own(s + np.array([0, 3])); reds = red(hc) & (Y_ > 284) & (Y_ < 350) & (X_ > 330) & (X_ < 450); n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(reds.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)))
            low = [j for j in range(1, n) if (lab[Y_ > 306] == j).any()]; hc = hc * ~(cv2.dilate(np.isin(lab, low).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0)[..., None]
            top = np.array(cut, float); yt = np.interp(la.GX, top[:, 0], top[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]
            info['arm'] = a is not None; rest_ = body * below; o_ = hc * (1 - rest_[..., 3:]) * (1 - below) + rest_
            return (o_ if a is None else o_ + a * (1 - o_[..., 3:])), info
        xa, ya, xb, yb = c['cut']; A_, B_ = rot((xa, ya)) + o, rot((xb, yb)) + o; info['arm'] = a is not None
        return H.join(hc, body, (*A_, *B_), a), info

def seat_without_far_arm(age):
    """The seated rest without the far arm that lies on the knee (when it waves, it cannot lie there too)."""
    b = la.premul(la.key(age, 'T')); poly = lambda pts, v=1.0: cv2.GaussianBlur(cv2.fillPoly(np.zeros((la.H * 4, la.W * 4), np.uint8), [np.int32(np.array(pts, float) * 4)], 255), (0, 0), 1.5)[2::4, 2::4].astype(np.float32) / 255
    def line(p, pts, w, col):
        m = cv2.polylines(np.zeros((la.H * 4, la.W * 4), np.uint8), [np.int32(np.array(pts, float) * 4 + 1.5)], False, 255, int(w * 4), cv2.LINE_AA); m = cv2.resize(m, (la.W, la.H), interpolation=cv2.INTER_AREA).astype(np.float32)[..., None] / 255; return p * (1 - m) + np.dstack([np.ones((la.H, la.W, 1), np.float32) * np.array(col, np.float32), np.ones((la.H, la.W, 1), np.float32)]) * m
    if age == 'child':
        thigh = [(347, 643), (361, 629), (380, 611.5), (395, 601), (406, 597.5), (418, 599), (430, 604.5), (440, 613.5), (446, 625), (448.5, 637)]
        far = [(436, 610), (445, 608), (453, 612), (459.5, 620.5)]
        q = b * (1 - poly([(318.5, 533), (321.5, 548), (325, 575), (330, 605), (333.5, 629), (342, 634.5), (346.8, 639)] + thigh[:7] + [(440, 640), (453, 632), (462, 621), (466, 600), (440, 570), (380, 560), (340, 520)]))[..., None]
        c = (np.clip(H.rgb(b), 0, 1) * 255).astype(np.uint8); known = (b[..., 3] > .95) & (c[..., 0] < 185) & (c[..., 0] > 95) & (la.GY > 604); f = np.zeros_like(c, np.float32); known = cv2.erode(known.astype(np.uint8), np.ones((3, 3), np.uint8))
        f[580:680, 380:480] = cv2.inpaint(c[580:680, 380:480], 1 - known[580:680, 380:480], 5, cv2.INPAINT_TELEA).astype(np.float32) / 255; f = np.dstack([cv2.GaussianBlur(f, (0, 0), 1.5), np.ones(f.shape[:2], np.float32)])
        for pts in (far + [(462, 640), (446, 640)], thigh + [(447, 645), (400, 660)]): m = poly(pts)[..., None] * poly([(404, 590), (470, 590), (470, 632), (450, 642), (436, 634), (404, 606)])[..., None]; q = q * (1 - m) + f * m
        return line(line(q, far, 1.4, (.24, .1, .1)), thigh[4:], 1.6, (.2, .07, .09))
    if age == 'middle': return b * (1 - poly([(361.8, 533), (362.5, 541), (367.5, 548.5), (371, 554.5), (388, 557), (394, 551.5), (407, 542.2), (415, 536.5), (415, 530), (362, 530)]))[..., None]
    if age == 'old': return b * (1 - poly([(345.6, 588), (358, 583.5), (371, 579.3), (380, 580), (389, 576.3), (400, 573), (415, 572.4), (428, 575), (438, 580.5), (446, 588.5), (449.5, 592), (460, 590), (460, 560), (347, 560)]))[..., None]
    return b
