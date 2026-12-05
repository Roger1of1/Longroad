"""Round 9 (the outside session's own lane): the older man's head resting on his scarf, as in round 6 (old-walk4-3s), with
the illustrator's head. Pure numpy + Pillow (no OpenCV, no SciPy); nothing is generated or bought.

    round9_neck.py --work DIR stills        (W = DIR/ages: writes W/review/old-walk7-key-neck.jpg, -groundline.jpg, and
                                             W/review/old-walk7-key.json with every number used)
    round9_neck.py --work DIR trial         (frames 0, 11, 22, 33, 44 of old-walk5-3s with the chosen placement:
                                             W/review/old-walk7-frames-trial.jpg and -trial.json)

The head: round 8's head layer A (prep/old-walk6s1-headlayer.png: her head as drawn, cheek stroke at full strength,
turned 36 degrees, the hair's hidden back completed). Only its lower edge is redone: round 8's stray pieces (a yellow
triangle of sweater, a grey wisp) are dropped; below one smooth jaw curve (JAW, key px) nothing is kept (round 5's collar
shadow under the ear, round 8's dotted cut edge and its brown rim); between the curve and the mouth the face is her plain
lower-face wash; her own grey-brown face line is drawn once along the curve. The eye, brow, temple strokes, cheek stroke,
blush, mouth and hair are untouched.
The body: frame NN of old-walk5-3s (round 7: his size, graded clothes, approved below the scarf); its own head is taken
out (every head-coloured pixel above the scarf's top edge or in front of it).
The placement: her head scaled to the loop (0.6857) at round 7's place, moved DX px forward (round 6 carries his face
further forward than round 7) and lifted so that the jaw's underside touches the scarf's top edge (placement 0), or rides
3 or 6 loop px above it. The scarf's front is lifted with its own paint (its upper band stretched upwards, column by
column) until its top edge meets the jaw of the touching placement: the scarf rolls up under the chin as in round 6; the
same scarf is used for all three placements. Any gap left between the jaw (or the hair) and the scarf is the neck: her
skin wash in shadow (the ratio of round 6's neck strip to round 6's face). The head lies over everything (the hair's back
over the scarf's back point).
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402

W = workdir.init('ages')
K = 0.6857                                  # key (0.70 px a unit) to loop (0.48)
R6_SCALE = 1.064                            # round 6's pose A was 6 % small (area 138,213 against 156,353: sqrt 1.064)
PAPER, SKY = (251, 248, 239), (128, 156, 204)
# her jaw (key px on the round 8 head layer): from under the ear's lower edge forward and down to the chin, then up into
# her own profile line at the chin's front
JAW = [(404, 365), (420, 373), (440, 381), (460, 388), (478, 393), (489, 396), (495, 396.5), (498.5, 394), (500, 389)]
MOUTH = (476, 372, 500, 388)               # the mouth's box (key px): never repainted
LINE = (150, 126, 110)                     # her face line on the lower face (sampled along the chin's profile, darkened a step)
LINE_W = 1.7                               # key px (about 1.2 loop px, as her face line)
T7 = (-109.76, -146.79)                    # round 7's head place in old-walk5-3s frame 0 (loop = K * key + T7), by matching
NECK_RATIO = (0.70, 0.60, 0.56)            # round 6's neck strip (about 175, 140, 118) over its face (250, 233, 210)
DX = 7.0                                    # forward from round 7's place (loop px): round 6's mouth and chin are 6-7 px ahead


def P(*a):
    return os.path.join(W, *a)


def load(p):
    return np.asarray(Image.open(p).convert('RGBA'))


def hsv(a):
    h = np.asarray(Image.fromarray(np.ascontiguousarray(a[..., :3])).convert('HSV')).astype(np.float32)
    return h[..., 0] * 360 / 256, h[..., 1] / 255, h[..., 2] / 255


def dil(m, r):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * r + 1))) > 127


def ero(m, r):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(2 * r + 1))) > 127


def label(m):
    H, Wd = m.shape
    lab = np.zeros((H, Wd), np.int32)
    n = 0
    for y0, x0 in zip(*np.nonzero(m)):
        if lab[y0, x0]:
            continue
        n += 1
        st = [(y0, x0)]
        lab[y0, x0] = n
        while st:
            y, x = st.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < H and 0 <= xx < Wd and m[yy, xx] and not lab[yy, xx]:
                        lab[yy, xx] = n
                        st.append((yy, xx))
    return n, lab


def largest(m):
    n, lab = label(m)
    if n == 0:
        return m
    c = np.bincount(lab.ravel())
    c[0] = 0
    return lab == c.argmax()


def scarf(a):
    """The scarf: headup_warp.parts' collar (red wash, and its darker front in the figure's top 45 %), numpy only."""
    h, s, v = hsv(a)
    op = a[..., 3] > 128
    red = op & ((h < 15) | (h > 340)) & (s > 0.45) & (v > 0.2) & (v < 0.8)
    ys = np.nonzero(op.any(1))[0]
    dark = op & ((h < 20) | (h > 330)) & (s > 0.35) & (v > 0.1) & (v < 0.8)
    dark[ys[0] + int(0.45 * (ys[-1] - ys[0])):] = False
    red = red | (dark & dil(red, 4))
    return ero(dil(largest(red), 3), 3)


def gblur(x, sigma):
    """Separable Gaussian blur of a float array (numpy only)."""
    r = int(3 * sigma + 0.5)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    x = np.apply_along_axis(lambda c: np.convolve(np.pad(c, r, mode='edge'), k, 'valid'), 0, x.astype(np.float32))
    return np.apply_along_axis(lambda c: np.convolve(np.pad(c, r, mode='edge'), k, 'valid'), 1, x)


def pm(a):
    b = a.astype(np.float32)
    b[..., :3] *= b[..., 3:] / 255
    return b


def unpm(b):
    al = np.clip(b[..., 3:], 0, 255)
    rgb = np.where(al > 0, b[..., :3] * 255 / np.maximum(al, 1e-3), 0)
    return np.clip(np.concatenate([rgb, al], 2) + 0.5, 0, 255).astype(np.uint8)


def over(top, bot):
    return top + bot * (1 - top[..., 3:] / 255)


def affine(b, M, shape):
    """Premultiplied float RGBA b warped by the 2x3 matrix M (dst = M src) into shape, bicubic."""
    Mi = np.linalg.inv(np.vstack([M, [0, 0, 1]]))[:2]
    b = np.nan_to_num(b).astype(np.float32)
    out = [np.asarray(Image.fromarray(np.ascontiguousarray(b[..., c]), 'F').transform(
        (shape[1], shape[0]), Image.AFFINE, tuple(Mi.ravel()), resample=Image.BICUBIC)) for c in range(4)]
    o = np.stack(out, 2)
    o[..., 3] = np.clip(o[..., 3], 0, 255)
    o[..., :3] = np.clip(o[..., :3], 0, o[..., 3:])
    return o


def poly_mask(shape, pts, ss=4):
    """Anti-aliased polygon coverage (0..1) at shape, drawn at ss x."""
    im = Image.new('L', (shape[1] * ss, shape[0] * ss), 0)
    ImageDraw.Draw(im).polygon([(x * ss, y * ss) for x, y in pts], fill=255)
    return np.asarray(im.resize((shape[1], shape[0]), Image.BOX)).astype(np.float32) / 255


def line_mask(shape, pts, width, ss=4):
    im = Image.new('L', (shape[1] * ss, shape[0] * ss), 0)
    d = ImageDraw.Draw(im)
    q = [(x * ss, y * ss) for x, y in pts]
    d.line(q, fill=255, width=max(1, int(round(width * ss))), joint='curve')
    r = width * ss / 2
    for x, y in (q[0], q[-1]):
        d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return np.asarray(im.resize((shape[1], shape[0]), Image.BOX)).astype(np.float32) / 255


def smooth_curve(pts, n=8):
    """Catmull-Rom through the points (a smooth jaw)."""
    p = np.array(pts, float)
    p = np.vstack([p[0], p, p[-1]])
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, n, endpoint=False):
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(p[-2])
    return [tuple(q) for q in out]


def head_key():
    """Her head (key px, premultiplied) with the lower edge redone along JAW; see the module's header."""
    hl = load(P('prep', 'old-walk6s1-headlayer.png')).copy()
    keep = dil(largest(hl[..., 3] > 60), 1) & (hl[..., 3] > 0)        # drops round 8's yellow triangle and grey wisp
    hl[~keep] = 0
    shape = hl.shape[:2]
    h, s, v = hsv(hl)
    curve = smooth_curve(JAW)
    # below the jaw: nothing (but the grey hair behind the ear stays)
    # below the jaw: nothing; the hair's lower front edge cut clean from its lowest point up to the ear (round 8's hull
    # completion left a ragged tuft there); in front of the chin round 8's rim left a spur past her profile line
    below = poly_mask(shape, [(390, 386), (404.5, 365.5)] + curve + [(501, 389), (501, 381), (512, 381), (512, 470), (390, 470)])
    xx = np.arange(shape[1])[None, :].repeat(shape[0], 0)
    b = pm(hl)
    b *= (1 - below)[..., None]
    # between the mouth and the jaw: her lower-face wash (round 8's fill, its dotted cut edge, the collar's shadow)
    face = (hl[..., 3] > 200) & (h > 5) & (h < 40) & (s > 0.06) & (s < 0.3) & (v > 0.88)
    yy = np.arange(shape[0])[:, None].repeat(shape[1], 1)
    lower = face & (yy >= 376) & (yy <= 384) & (xx >= 445) & (xx <= 475)
    wash = np.median(hl[lower][:, :3].astype(np.float32), 0)
    top = [(404, 365), (415, 368), (440, 378), (470, 384), (476, 387.5), (499, 387.5), (500, 386)]
    zone = poly_mask(shape, smooth_curve(top) + curve[::-1][1:] + [(404, 365)])
    zone = np.maximum(zone, gblur(zone, 1.0) * (yy > 378))
    m0, m1 = MOUTH[1], MOUTH[3]
    mouth = np.zeros(shape, bool)
    mouth[m0:m1, MOUTH[0]:MOUTH[2]] = (s[m0:m1, MOUTH[0]:MOUTH[2]] > 0.2) & (v[m0:m1, MOUTH[0]:MOUTH[2]] < 0.92)
    zone[dil(mouth, 1)] = 0
    zone *= (1 - below)
    rng = np.random.default_rng(9)
    tex = 1 + gblur(rng.normal(0, 1, shape), 2.5) * 0.035 / 0.11
    fill = np.zeros_like(b)
    fill[..., :3] = wash[None, None] * tex[..., None]
    fill[..., 3] = 255
    b = fill * zone[..., None] + b * (1 - zone[..., None])
    # inside the jaw curve every pixel is solid (no pinholes along the old cut)
    inside = poly_mask(shape, smooth_curve(top) + curve[::-1][1:] + [(404, 365)]) > 0.5
    b[inside & (b[..., 3] < 255)] = fill[inside & (b[..., 3] < 255)]
    # her face line once along the jaw, fading out under the ear
    lm = line_mask(shape, curve, LINE_W)
    fade = np.clip((xx - 404) / 14.0, 0, 1)
    lm *= fade
    ln = np.zeros_like(b)
    ln[..., :3] = np.array(LINE, np.float32) * 255 / 255
    ln[..., 3] = 255
    lm = lm[..., None]
    b = ln * lm + b * (1 - lm)
    return b.astype(np.float32), {'wash': wash.round(1).tolist(), 'jaw': JAW}


# Round 10 (Roger, 28 November 2026, 12:50 Seattle: the chin flattened, the head's shape wrong). Her head is laid with
# her drawn outline untouched: round 5's painting (prep/old-walk3-key.png, matted from its blue key with the repository's
# ingest/matte.py) turned 36 degrees about NECK and moved by MATTE_T onto round 8's head layer (fitted on the eye and
# brow: RMS 3.9 levels). Her drawn area: the head box of her painting, not the collar, its black edge or the collar's cast
# shadow under the ear. Only what the collar hid is completed: from the end of her chin's outline (key px CHIN_END, its
# direction left and level) a gentle curve up to the jaw's angle under the ear (JAW_ANGLE), filled with her skin wash,
# her outline's colour and weight on the new edge only.
NECK_PT = (402.0, 420.0)
MATTE_T = (43.75, -24.5)
CHIN_END = (484.0, 402.5)
JAW_ANGLE = (408.0, 368.0)


def matte_transform():
    c, sn = np.cos(np.radians(36)), np.sin(np.radians(36))
    cx, cy = NECK_PT
    return np.array([[c, sn, (1 - c) * cx - sn * cy + MATTE_T[0]], [-sn, c, sn * cx + (1 - c) * cy + MATTE_T[1]]])


def her_drawn(m):
    """Her drawn head area in her painting (bool): the head box, figure, not the collar (grown 1 px), not the collar's
    black edge (dark pixels within 3 px of it), not the collar's brown cast shadow (reddish-brown pixels, darker than her
    skin, within 10 px of the collar below the ear)."""
    col = scarf(m)
    h, s, v = hsv(m)
    yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]]
    box = (xx >= 352) & (xx < 540) & (yy >= 262) & (yy < 468)
    colline = dil(col, 3) & (v < 0.45)
    colline[425:446, 430:460] = False                     # her mouth's line lies near the collar: it is hers
    shadow = dil(col, 10) & (h < 32) & (s > 0.22) & (v < 0.86) & (yy > 405) & (xx < 440)
    # (the cut edge against the collar is not her line: 3 px of it go, and the completion lies under it)
    paper = dil(col, 8) & (v > 0.93) & (s < 0.08)         # the paper left white between her face and the collar
    D = box & (m[..., 3] > 0) & ~dil(col, 3) & ~colline & ~shadow & ~dil(paper, 1)
    return largest(D)


def bezier(p0, p1, p2, p3, n=40):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    q = (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t ** 2 * p2 + t ** 3 * p3
    return [tuple(r) for r in q]


def head_key2(matte_path):
    """The round 10 head (key px on round 8's head layer's frame, premultiplied) and its parts: her drawn area (0..1) and
    the completed jaw (bool)."""
    s1 = load(P('prep', 'old-walk6s1-headlayer.png')).copy()
    keep = dil(largest(s1[..., 3] > 60), 1) & (s1[..., 3] > 0)
    s1[~keep] = 0
    m = load(matte_path)
    D = her_drawn(m)
    M = matte_transform()
    shape = s1.shape[:2]
    her = affine(pm(m) * D[..., None], M, shape)
    Dm = np.zeros(m.shape, np.float32)
    Dm[..., 3] = D * 255.0
    Ds = np.clip(affine(Dm, M, shape)[..., 3] / 255, 0, 1)        # (bicubic rings at the mask's edge: clipped)
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    # round 5's earring (a white spot by the ear's lower edge, a generator's mark): round 8's fill shows there instead
    hu, su, vu = hsv(unpm(her))
    ear = (vu > 0.92) & (su < 0.12) & ((xx - 413) ** 2 + (yy - 369) ** 2 < 100) & (her[..., 3] > 0)
    ear = dil(ear, 1)
    Ds[ear] = 0
    her[ear] = 0
    h, s, v = hsv(s1)
    # round 8's layer keeps only the hair (its completed back) and the head above the face's lower part
    hair = (s < 0.16) & (v > 0.35) & (s1[..., 3] > 0)
    # (and round 8's fill of the old earring gap: the holes in her drawn area)
    holes = np.zeros(shape, bool)
    dm = Ds > 0.5
    y0_, y1_, x0_, x1_ = 220, 480, 330, 540                  # the head's box (a pure-Python labelling: kept small)
    n_, lab = label(~dm[y0_:y1_, x0_:x1_])
    for c_ in range(1, n_ + 1):
        piece = lab == c_
        if piece.sum() < 400 and not (piece[0].any() or piece[-1].any() or piece[:, 0].any() or piece[:, -1].any()):
            holes[y0_:y1_, x0_:x1_] |= piece
    base = pm(s1) * ((yy < 360) | hair | dil(holes, 1) | dil(ear, 2))[..., None]
    # the new jaw: her chin's outline continued left and level, curving up to the angle under the ear
    curve = bezier(CHIN_END, (CHIN_END[0] - 34, CHIN_END[1] + 0.5), (JAW_ANGLE[0] + 20, JAW_ANGLE[1] + 26), JAW_ANGLE)
    # what is below the curve (and below the hair's clean lower-front edge) goes, outside her drawn area
    below = poly_mask(shape, [(390, 386), (404.5, 365.5)] + curve[::-1] + [(CHIN_END[0], 470), (390, 470)])
    below = np.maximum(below, poly_mask(shape, curve + [(CHIN_END[0], 470)]) * 0)
    base *= (1 - below)[..., None]
    # the completed jaw: between the curve and her drawn face, above the curve
    fill_zone = poly_mask(shape, curve + [JAW_ANGLE, (412, 362), (430, 372), (445, 378), (CHIN_END[0], 380)])
    face = (Ds > 0.99) & (her[..., 3] > 250)
    hh, ss, vv = hsv(unpm(her))
    skin = face & (hh > 5) & (hh < 40) & (ss > 0.06) & (ss < 0.2) & (vv > 0.9) & (yy > 362) & (yy < 380) & (xx > 430) & (xx < 480)
    wash = np.median(unpm(her)[skin][:, :3].astype(np.float32), 0)
    tex = 1 + gblur(np.random.default_rng(9).normal(0, 1, shape), 2.5) * 0.035 / 0.11
    fill = np.zeros_like(base)
    fill[..., :3] = wash[None, None] * tex[..., None]
    fill[..., 3] = 255
    # what is left of that paper (near-white in every channel) next to the completed jaw: the wash shows there
    near = dil(fill_zone > 0.5, 3)
    paper2 = near & (unpm(her)[..., :3].min(2) >= 242) & (her[..., 3] > 0)
    paper2 = dil(paper2, 1) & near
    # and the chin's back edge, where the collar cut her painting (not her line): its half-covered pixels give way
    cut = (xx >= CHIN_END[0] - 4) & (xx <= CHIN_END[0] + 1) & (yy >= 383) & (yy <= CHIN_END[1] + 1) & (Ds < 0.99)
    cut |= paper2
    Ds = Ds * ~cut
    her = her * (~cut)[..., None]
    fz = fill_zone[..., None]
    out = fill * fz + base * (1 - fz)
    # her outline's colour on the new edge (sampled on her chin's bottom line), fading in from her line's end
    chin_line = (Ds > 0.9) & (yy >= 400) & (yy <= 404) & (xx >= 486) & (xx <= 496) & (vv < 0.6)
    line_rgb = np.median(unpm(her)[chin_line][:, :3].astype(np.float32), 0) if chin_line.any() else np.array([110, 72, 58], np.float32)
    lm = line_mask(shape, curve, 1.8) * np.clip((xx - JAW_ANGLE[0]) / 14.0, 0, 1)
    ln = np.zeros_like(out)
    ln[..., :3] = line_rgb
    ln[..., 3] = 255
    out = ln * lm[..., None] + out * (1 - lm[..., None])
    # her drawn area on top, as she drew it, except what lies below the new jaw behind her chin (round 5's collar
    # shadow under the ear, now neck)
    under = poly_mask(shape, curve[::-1] + [(CHIN_END[0] - 1, 470), (395, 470), (395, JAW_ANGLE[1])])
    Ds = Ds * (1 - under)
    her = her * (1 - under)[..., None]
    out = her + out * (1 - Ds[..., None])
    jaw = (fill_zone > 0.5) & (Ds < 0.5)
    return out.astype(np.float32), {'wash': wash.round(1).tolist(), 'line': line_rgb.round(1).tolist(), 'curve': [CHIN_END, JAW_ANGLE],
                                    'matteT': MATTE_T, 'drawnPx': int((Ds > 0.5).sum()), 'completedPx': int(jaw.sum())}, Ds


def head_loop(hk, dx, dy, shape):
    """Her head at the loop's scale, round 7's place + (dx forward, dy UP), loop px."""
    M = np.array([[K, 0, T7[0] + dx], [0, K, T7[1] - dy]], float)
    return affine(hk, M, shape)


def columns_top(m):
    return np.array([np.nonzero(m[:, x])[0].min() if m[:, x].any() else -1 for x in range(m.shape[1])])


def columns_bottom(m):
    return np.array([np.nonzero(m[:, x])[0].max() if m[:, x].any() else -1 for x in range(m.shape[1])])


def strip_head(a, col):
    """The body without its own head: head-coloured pixels (skin, grey hair, dark line, mouth pink) above the scarf's top
    edge in the scarf's columns, in front of the scarf's front down to 14 px under it, behind it above its back tip."""
    h, s, v = hsv(a)
    op = a[..., 3] > 0
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    ct = columns_top(col)
    cys, cxs = np.nonzero(col)
    front_x, front_y = cxs.max(), cys[np.argmax(cxs)]
    sweater = (h >= 35) & (h <= 62) & (s > 0.2) & (v > 0.55)
    above = (ct[None, :] >= 0) & (yy < ct[None, :])
    ahead = (xx > front_x) & (yy < front_y + 14)
    behind = (xx < cxs.min() + 30) & (yy < cys.min() + 25) & (s < 0.2)
    # nothing of the body lies above the scarf's top; in front of it the sweater only lies below the scarf's front tip
    gone = op & ~col & (above | behind | (ahead & (~sweater | (yy < front_y + 2))))
    out = pm(a)
    out[gone] = 0
    return out, int(gone.sum())


def lift_scarf(body, col, jaw_bot, x0, x1, depth=16):
    """Stretch the scarf's upper band upwards, column by column, so its top edge reaches jaw_bot+1 between x0 and x1
    (tapered); returns the new body premultiplied and the lift per column."""
    ct = columns_top(col)
    lift = np.zeros(body.shape[1], np.float32)
    for x in range(x0, x1 + 1):
        if ct[x] >= 0 and jaw_bot[x] >= 0:
            lift[x] = max(0.0, ct[x] - (jaw_bot[x] + 1))
    # the scarf's front face (columns past the jaw's reach) follows the last column; smooth, never more than the need
    sm = np.convolve(lift, np.ones(5) / 5, 'same')
    lift = np.minimum(np.maximum(sm, 0), np.maximum(lift, sm * 0))
    lift = np.convolve(lift, np.ones(3) / 3, 'same')
    out = body.copy()
    for x in range(body.shape[1]):
        L = lift[x]
        if L < 0.25 or ct[x] < 0:
            continue
        t = ct[x]
        ys = np.arange(int(np.floor(t - L)) - 1, t + depth)
        # destination row y takes source row t + (y - (t - L)) * depth / (depth + L) for y in [t-L, t+depth]
        src = t + (ys - (t - L)) * depth / (depth + L)
        valid = src >= t - 0.5
        s0 = np.clip(np.floor(src).astype(int), 0, body.shape[0] - 1)
        s1 = np.clip(s0 + 1, 0, body.shape[0] - 1)
        f = (src - np.floor(src))[:, None]
        colpx = body[s0, x] * (1 - f) + body[s1, x] * f
        colpx[~valid] = 0
        # the first destination row is fractional coverage of the new top edge
        cov = np.clip(ys - (t - L) + 1, 0, 1)[:, None]
        colpx = colpx * cov
        ok = (ys >= 0) & (ys < body.shape[0])
        out[ys[ok], x] = colpx[ok]
    return out, lift


def compose(frame, hk, dx, dy, lift_jaw=None, neck_ratio=NECK_RATIO):
    """One picture: body (frame without its head, scarf lifted to lift_jaw), neck in the gaps, her head on top."""
    a = frame
    col = scarf(a)
    body, gone = strip_head(a, col)
    head = head_loop(hk, dx, dy, a.shape)
    hm = head[..., 3] > 128
    jb = columns_bottom(hm)
    cys, cxs = np.nonzero(col)
    front_x = int(cxs.max())
    lift = np.zeros(a.shape[1])
    if lift_jaw is not None:
        x0 = int(np.nonzero(lift_jaw >= 0)[0].min())
        body, lift = lift_scarf(body, col, lift_jaw, x0, front_x)
    col2 = scarf(unpm(body))
    st = columns_top(col2)
    # the neck: every column from the hair's lowest point (key (390, 386)) to the scarf's front, between the head's lower
    # edge and the scarf's top (behind that point the hair lies on the scarf)
    neck = np.zeros(a.shape[:2], bool)
    for x in range(int(np.ceil(K * 390 + T7[0] + dx)), front_x):
        if jb[x] >= 0 and st[x] >= 0 and st[x] >= jb[x] - 3:     # also where they touch: no pinholes along the join
            neck[min(jb[x], st[x]) - 2:max(jb[x], st[x]) + 3, x] = True
    # her skin in shadow: round 6's neck strip against round 6's face, applied to her wash
    skin = np.array([248, 233, 211], np.float32)
    ratio = np.array(neck_ratio, np.float32)
    nk = np.zeros_like(body)
    tex = 1 + gblur(np.random.default_rng(11).normal(0, 1, a.shape[:2]), 1.5) * 0.04 / 0.19
    nk[..., :3] = skin * ratio * tex[..., None]
    nk[..., 3] = 255
    nk *= neck[..., None]
    pic = over(head, over(body, nk))
    # specks: pieces of under 30 px not joined to the figure
    n_, lab = label(pic[..., 3] > 0)
    cnt = np.bincount(lab.ravel())
    cnt[0] = 0
    big = cnt.argmax()
    for c in range(1, n_ + 1):
        if c != big and cnt[c] < 30:
            pic[lab == c] = 0
    # clearance: the scarf's top minus the jaw's underside, in the jaw's columns (from under the ear to the scarf's front)
    jx0 = int(np.ceil(K * JAW[0][0] + T7[0] + dx))
    cl = [int(st[x] - jb[x] - 1) for x in range(jx0, front_x + 1) if jb[x] >= 0 and st[x] >= 0]
    return pic, {'gonePx': gone, 'neckPx': int(neck.sum()), 'jawBottom': jb, 'scarfTop': st, 'lift': lift,
                 'clearanceMin': min(cl) if cl else None, 'frontX': front_x}


FRAMES = (0, 11, 22, 33, 44)
BEST = 3                                     # the placement shown whole and tried in frames (loop px over touching)


def font(n):
    from PIL import ImageFont
    return ImageFont.load_default(size=n)


def on(a, bg):
    im = Image.new('RGBA', (a.shape[1], a.shape[0]), bg + (255,))
    im.alpha_composite(Image.fromarray(np.ascontiguousarray(a)))
    return im.convert('RGB')


def shift(a, shape, dx, dy):
    o = np.zeros(tuple(shape[:2]) + a.shape[2:], a.dtype)
    H, Wd = shape[:2]
    y0, x0, y1, x1 = max(0, dy), max(0, dx), min(H, a.shape[0] + dy), min(Wd, a.shape[1] + dx)
    o[y0:y1, x0:x1] = a[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
    return o


def round6_ref(shape):
    """old-walk4-3s frame 0 at his size (R6_SCALE), moved so its scarf lies on round 7's (best mask overlap)."""
    r6 = load(P('loops', 'old-walk4-3s', 'frame-00.png'))
    r6 = np.asarray(Image.fromarray(r6).resize((round(r6.shape[1] * R6_SCALE), round(r6.shape[0] * R6_SCALE)), Image.LANCZOS))
    c6 = scarf(r6)
    c7 = scarf(load(P('loops', 'old-walk5-3s', 'frame-00.png')))
    best = max(((((shift(c6, c7.shape, dx, dy) & c7).sum() / (shift(c6, c7.shape, dx, dy) | c7).sum()), dx, dy)
                for dy in range(-8, 9) for dx in range(-10, 11)))
    return shift(r6, shape, best[1], best[2]), {'scale': R6_SCALE, 'shift': [best[1], best[2]], 'scarfIoU': round(float(best[0]), 3)}


def touching(fr, hk, dx, t_off=(0, 0)):
    """The smallest lift (loop px, 0.25 steps) at which the jaw clears the frame's own scarf everywhere."""
    col = scarf(fr)
    st = columns_top(col)
    front_x = int(np.nonzero(col)[1].max())
    jx0 = int(np.ceil(K * JAW[0][0] + T7[0] + dx + t_off[0]))
    for oy in np.arange(-8, 16, 0.25):
        h = head_loop(hk, dx + t_off[0], oy - t_off[1], fr.shape)
        jb = columns_bottom(h[..., 3] > 128)
        c = [st[x] - jb[x] - 1 for x in range(jx0, front_x + 1) if st[x] >= 0 and jb[x] >= 0]
        if min(c) >= 0:
            jb[:jx0] = -1
            return float(oy), jb
    raise SystemExit('no touching placement found')


def head_crop(pic, box=(100, 0, 270, 200)):
    return pic[box[1]:box[3], box[0]:box[2]]


def label_tile(im, text, w=None):
    w = w or im.width
    t = Image.new('RGB', (w, im.height + 30), 'white')
    t.paste(im, (0, 0))
    ImageDraw.Draw(t).text((6, im.height + 6), text, fill=(40, 40, 40), font=font(15))
    return t


def row(ims, gap=10, bg='white'):
    H = max(i.height for i in ims)
    out = Image.new('RGB', (sum(i.width for i in ims) + gap * (len(ims) - 1), H), bg)
    x = 0
    for i in ims:
        out.paste(i, (x, 0))
        x += i.width + gap
    return out


def col_(ims, gap=10, bg='white'):
    Wd = max(i.width for i in ims)
    out = Image.new('RGB', (Wd, sum(i.height for i in ims) + gap * (len(ims) - 1)), bg)
    y = 0
    for i in ims:
        out.paste(i, (0, y))
        y += i.height + gap
    return out


def silhouette(ref, pic, box=(100, 0, 270, 200), k=2):
    """The face covered: the figure's outline only, round 6 (blue) over the placement (red), the scarf shaded."""
    a6, a = ref[..., 3] > 128, pic[..., 3] > 128
    img = np.full(pic.shape[:2] + (3,), 255, np.uint8)
    img[a] = (222, 222, 222)
    img[scarf(pic)] = (226, 196, 196)
    img[a6 & ~ero(a6, 1)] = (0, 110, 255)
    img[a & ~ero(a, 1)] = (210, 0, 0)
    im = Image.fromarray(img).crop(box)
    return im.resize((im.width * k, im.height * k), Image.NEAREST)


def figure_on_ground(a, origin, bg, k, ground_row, left_pad=20):
    """The whole figure scaled by k, cut to its box, pasted so its originPx row lands on ground_row; returns (image, x of
    origin within it)."""
    im = on(a, bg).resize((round(a.shape[1] * k), round(a.shape[0] * k)), Image.LANCZOS)
    oy = origin[1] * k
    canvas = Image.new('RGB', (im.width + 2 * left_pad, ground_row + 20), bg)
    canvas.paste(im, (left_pad, int(round(ground_row - oy))))
    d = ImageDraw.Draw(canvas)
    d.line([(0, ground_row), (canvas.width, ground_row)], fill=(150, 140, 120), width=1)
    return canvas


def stills():
    hk, hinfo = head_key()
    fr = load(P('loops', 'old-walk5-3s', 'frame-00.png'))
    oy0, jaw0 = touching(fr, hk, DX)
    ref, rinfo = round6_ref(fr.shape)
    pics, infos = {}, {}
    for k in (0, 3, 6):
        pic, info = compose(fr, hk, DX, oy0 + k, lift_jaw=jaw0)
        pics[k] = unpm(pic)
        infos[k] = {'dxLoopPx': DX, 'liftLoopPx': round(oy0 + k, 2), 'headTranslateLoopPx': [round(T7[0] + DX, 2), round(T7[1] - oy0 - k, 2)],
                    'clearanceMinPx': info['clearanceMin'], 'scarfLiftMaxPx': round(float(info['lift'].max()), 2),
                    'scarfLiftColumns': [int(x) for x in np.nonzero(info['lift'] >= 0.25)[0][[0, -1]]] if (info['lift'] >= 0.25).any() else [],
                    'neckPx': info['neckPx'], 'oldHeadPxRemoved': info['gonePx']}
        Image.fromarray(pics[k], 'RGBA').save(P('review', f'old-walk7-key-p{k}.png'))
    names = {0: '2: her head, jaw touching the scarf', 3: '3: 3 px higher', 6: '4: 6 px higher'}
    tiles = [label_tile(on(head_crop(ref), PAPER).resize((340, 400), Image.LANCZOS), '1: round 6 (old-walk4-3s f0) x1.064')]
    tiles += [label_tile(on(head_crop(pics[k]), PAPER).resize((340, 400), Image.LANCZOS), names[k]) for k in (0, 3, 6)]
    sil = [label_tile(silhouette(ref, ref), 'face covered: round 6')]
    sil += [label_tile(silhouette(ref, pics[k]), f'red: placement {i + 2}, blue: round 6') for i, k in enumerate((0, 3, 6))]
    small = []
    for a_ in [ref] + [pics[k] for k in (0, 3, 6)]:
        kk = 200 / 585
        im = on(a_, PAPER).resize((round(a_.shape[1] * kk), round(a_.shape[0] * kk)), Image.LANCZOS)
        small.append(label_tile(im.resize((im.width * 2, im.height * 2), Image.NEAREST).crop((40, 0, 200, 120)), 'page size, shown 2x', 340))
    sheet = col_([row(tiles), row(sil), row(small)], gap=16)
    sheet.save(P('review', 'old-walk7-key-neck.jpg'), quality=92)
    # B: the best placement whole, beside round 6 and his stand, on one ground line
    b6 = json.load(open(P('loops', 'old-walk4-3s', 'build.json')))['originPx']
    b7 = json.load(open(P('loops', 'old-walk5-3s', 'build.json')))['originPx']
    st3 = load(P('loops', 'old-stand3', 'frame-00.png'))
    bs = json.load(open(P('loops', 'old-stand3', 'build.json')))['originPx']
    r6 = load(P('loops', 'old-walk4-3s', 'frame-00.png'))
    figs = [(r6, b6, 'round 6 (old-walk4-3s f0, as shipped size)'), (pics[BEST], b7, f'round 9, placement +{BEST} px'),
            (st3, bs, 'his stand (old-stand3 f0)')]
    blocks = []
    for k, name in ((2, '2x'), (200 / 585, 'page size')):
        for bg in (PAPER, SKY):
            g = int(round(max(o[1] for _, o, _ in figs) * k)) + 10
            ims = [figure_on_ground(a_, o, bg, k, g) for a_, o, _ in figs]
            r_ = row(ims, gap=0, bg=bg)
            txt = f'{name} on {"paper #FBF8EF" if bg == PAPER else "sky #809CCC"}'
            if k == 2:
                txt += ': ' + ' | '.join(t for _, _, t in figs)
            blocks.append(label_tile(r_, txt))
    big = col_(blocks[:2], gap=16)
    sm = row(blocks[2:], gap=16)
    col_([big, sm], gap=16).save(P('review', 'old-walk7-key-groundline.jpg'), quality=90)
    out = {'head': hinfo, 'K': K, 'T7': T7, 'touchingLiftLoopPx': oy0, 'round6Ref': rinfo, 'neckRatio': NECK_RATIO,
           'placements': infos, 'best': BEST}
    json.dump(out, open(P('review', 'old-walk7-key.json'), 'w'), indent=1)
    print(json.dumps(out, indent=1))


def trial():
    hk, _ = head_key()
    hp = {f['frame']: f for f in json.load(open(P('loops', 'old-walk5-3s', 'build.json')))['headPlace']['frames']}
    x0, y0 = hp[0]['x'], hp[0]['y']
    fr0 = load(P('loops', 'old-walk5-3s', 'frame-00.png'))
    oy0, _ = touching(fr0, hk, DX)
    log, pics = [], []
    for n in FRAMES:
        fr = load(P('loops', 'old-walk5-3s', f'frame-{n:02d}.png'))
        off = (hp[n]['x'] - x0, hp[n]['y'] - y0)               # round 7's own head track, rigid
        h = head_loop(hk, DX + off[0], oy0 - off[1], fr.shape)
        jaw = columns_bottom(h[..., 3] > 128)
        jaw[:int(np.ceil(K * JAW[0][0] + T7[0] + DX + off[0]))] = -1
        pic, info = compose(fr, hk, DX + off[0], oy0 + BEST - off[1], lift_jaw=jaw)
        pics.append(unpm(pic))
        own_oy, _ = touching(fr, hk, DX, off)
        log.append({'frame': n, 'headOffsetLoopPx': list(off), 'clearanceMinPx': info['clearanceMin'],
                    'scarfLiftMaxPx': round(float(info['lift'].max()), 2), 'neckPx': info['neckPx'],
                    'touchingInThisFrame': own_oy, 'oldHeadPxRemoved': info['gonePx']})
        Image.fromarray(pics[-1], 'RGBA').save(P('review', f'old-walk7-trial-f{n:02d}.png'))
    blocks = []
    for bg in (PAPER, SKY):
        blocks.append(row([label_tile(on(head_crop(p_), bg).resize((340, 400), Image.LANCZOS), f'frame {n}')
                           for p_, n in zip(pics, FRAMES)]))
    b7 = json.load(open(P('loops', 'old-walk5-3s', 'build.json')))['originPx']
    kk = 200 / 585
    for bg in (PAPER, SKY):
        g = int(round(b7[1] * kk)) + 10
        blocks.append(label_tile(row([figure_on_ground(p_, b7, bg, kk, g) for p_ in pics], gap=0, bg=bg),
                                 'page size: frames ' + ', '.join(map(str, FRAMES))))
    col_(blocks, gap=16).save(P('review', 'old-walk7-frames-trial.jpg'), quality=92)
    json.dump({'best': BEST, 'touchingLiftFrame0': oy0, 'frames': log}, open(P('review', 'old-walk7-frames-trial.json'), 'w'), indent=1)
    print(json.dumps(log, indent=1))


if __name__ == '__main__':
    args = workdir.positional(__doc__, 1, 1)
    {'stills': stills, 'trial': trial}[args[0]]()
