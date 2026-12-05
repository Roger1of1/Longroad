"""Round 6 (Roger, 27 November 2026: when the older man walks, his head must not look at the ground: a normal walk, only a
little laboured). The rig cannot do it: his stoop and his downward look are drawn into the illustrator's parts (the rig's
trunk lean is 5 degrees, its head 3.5). So the key paintings start from round 5's painting itself, bent:

    headup_warp.py --work DIR NAME HEAD TRUNK [UP BACK]      (W = DIR/ages; reads W/prep/old-walk3-in.png, writes W/prep/NAME-in.png
                                                   and NAME-key.png on the blue key, and NAME-warp.json)

- HEAD degrees: the head (hair, face, ear: the figure inside the head box, not the collar) turned counter-clockwise (chin
  up) about the neck point, rigidly, then moved UP and BACK px (less of the forward-thrust head); the collar is laid back on top; the gaps the head leaves inside the figure (the
  alpha closed with a 21 px disc) are filled from the paint round them, for the repaint to make into his neck.
- TRUNK degrees: the upper body straightened by a smooth bend about the hip: rows above 690 turn the full TRUNK
  counter-clockwise about the hip, rows below 760 not at all, a cosine blend between (the stick bends a little there; the
  repaint is told it is straight). The head goes with the trunk.
The points (key px, measured on old-walk3-in.png): neck (402, 420), hip (352, 740), head box x 352-540, y 262-468.
Measures before and after (also in NAME-warp.json): the back's lean (hip -> the collar's top-front corner, degrees from upright, + forward)
and the face line (the forehead's front-most skin point to the chin's, degrees from upright; the grown-up's level face is
the reference, measured the same way).
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402

W = workdir.init('ages')
KEY = (8, 60, 250)
NECK, HIP = (402.0, 420.0), (352.0, 740.0)
BOX = (352, 262, 540, 468)


def parts(a):
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    op = a[..., 3] > 128
    red = op & ((h < 15) | (h > 340)) & (s > 0.45) & (v > 0.2) & (v < 0.8)
    # round 7: the collar's darker front (in shadow under the chin) too, searched only in the figure's top 45 %
    ys_ = np.nonzero(op.any(1))[0]
    if len(ys_):
        dark = op & ((h < 20) | (h > 330)) & (s > 0.35) & (v > 0.1) & (v < 0.8)
        dark[ys_[0] + int(0.45 * (ys_[-1] - ys_[0])):] = False
        red = red | (dark & (cv2.dilate(red.astype(np.uint8), np.ones((9, 9), np.uint8)) > 0))
    red = red.astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(red, connectivity=8)
    collar = lab == (1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA])))      # the collar is one big piece; mouth, blush, brow are not
    collar = cv2.morphologyEx(collar.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8)) > 0
    skin = op & (h > 5) & (h < 40) & (s > 0.06) & (s < 0.5) & (v > 0.8)
    return op, collar, skin


def measures(a):
    op, collar, skin = parts(a)
    cy, cx = np.nonzero(collar)
    # the back's lean: hip -> the collar's top-front corner, where the neck comes out (the stoop is a rounded back; the
    # collar's centroid sits almost over the hip and hides it)
    top = cy.min() + 0.25 * (cy.max() - cy.min())
    band = cy < top
    nx, ny = cx[band].max(), cy[band][np.argmax(cx[band])]
    lean = float(np.degrees(np.arctan2(nx - HIP[0], HIP[1] - ny)))
    sk = skin.copy(); sk[:, :int(cx.mean())] = False; sk[:200] = False; sk[520:] = False
    ys = np.nonzero(sk.any(1))[0]
    top, bot = ys[0], ys[-1]
    rows = lambda y0, y1: [(y, np.nonzero(sk[y])[0].max()) for y in range(y0, y1) if sk[y].any()]
    fore = max(rows(top, top + (bot - top) // 3), key=lambda p: p[1])
    chin = max(rows(bot - (bot - top) // 4, bot + 1), key=lambda p: p[0])
    face = float(np.degrees(np.arctan2(fore[1] - chin[1], chin[0] - fore[0])))
    return {'backLeanDeg': round(lean, 1), 'faceLineDeg': round(face, 1), 'forehead': [int(fore[1]), int(fore[0])],
            'chin': [int(chin[1]), int(chin[0])]}


def rotate(img, c, deg):
    M = cv2.getRotationMatrix2D(c, deg, 1.0)
    return cv2.warpAffine(img, M, (img.shape[1], img.shape[0]), flags=cv2.INTER_CUBIC, borderValue=0)


def main():
    args = workdir.positional(__doc__, 3, 5)
    name, hd, td = args[0], float(args[1]), float(args[2])
    up_, back_ = (float(args[3]), float(args[4])) if len(args) > 3 else (0.0, 0.0)
    src = np.asarray(Image.open(os.path.join(W, 'prep', 'old-walk3-in.png')).convert('RGBA')).copy()
    pm = src.astype(np.float32); pm[..., :3] *= pm[..., 3:] / 255
    before = measures(src)
    op, collar, skin = parts(src)
    head = np.zeros(op.shape, bool); head[BOX[1]:BOX[3], BOX[0]:BOX[2]] = True
    head &= (src[..., 3] > 0) & ~(cv2.dilate(collar.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0)   # its soft edge too
    # 1. the head, turned about the neck; the collar back on top
    out = pm.copy()
    out[head] = 0
    rh = rotate(pm * head[..., None], NECK, hd)
    rh = cv2.warpAffine(rh, np.float32([[1, 0, -back_], [0, 1, -up_]]), (rh.shape[1], rh.shape[0]), flags=cv2.INTER_CUBIC)
    a = rh[..., 3:] / 255
    out = rh + out * (1 - a)
    cm = (collar & (np.arange(op.shape[0])[:, None] < BOX[3] + 40))[..., None].astype(np.float32)
    out = pm * cm + out * (1 - cm)
    # 2. the trunk, bent about the hip
    H, Wd = op.shape
    yy, xx = np.mgrid[0:H, 0:Wd].astype(np.float32)
    w = np.clip((760 - yy) / 70, 0, 1); w = 0.5 - 0.5 * np.cos(np.pi * w)
    ang = np.radians(td) * w
    dx, dy = xx - HIP[0], yy - HIP[1]
    # inverse map: the output pixel samples the source turned back by the same angle (counter-clockwise on screen = +deg)
    sx = HIP[0] + dx * np.cos(ang) - dy * np.sin(ang)
    sy = HIP[1] + dx * np.sin(ang) + dy * np.cos(ang)
    out = cv2.remap(out.astype(np.float32), sx.astype(np.float32), sy.astype(np.float32), interpolation=cv2.INTER_CUBIC, borderValue=0)
    al = np.clip(out[..., 3:], 0, 255)
    rgb = np.where(al > 0, out[..., :3] * 255 / np.maximum(al, 1e-3), 0)
    res = np.clip(np.concatenate([rgb, al], 2) + 0.5, 0, 255).astype(np.uint8)
    # gaps the head left inside the figure (under the collar, at the neck): closed and filled from the paint round them
    solid = (res[..., 3] > 128).astype(np.uint8)
    closed = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (21, 21)))
    gap = ((closed > 0) & (solid == 0)).astype(np.uint8)
    if gap.any():
        res[..., :3] = cv2.inpaint(np.ascontiguousarray(res[..., :3]), gap, 5, cv2.INPAINT_TELEA)
        res[..., 3][gap > 0] = 255
    Image.fromarray(res, 'RGBA').save(os.path.join(W, 'prep', f'{name}-in.png'))
    key = Image.new('RGBA', (Wd, H), KEY + (255,)); key.alpha_composite(Image.fromarray(res, 'RGBA'))
    key.convert('RGB').save(os.path.join(W, 'prep', f'{name}-key.png'))
    after = measures(res)
    rec = {'head': hd, 'trunk': td, 'up': up_, 'back': back_, 'before': before, 'after': after}
    json.dump(rec, open(os.path.join(W, 'prep', f'{name}-warp.json'), 'w'), indent=1)
    print(json.dumps(rec))


if __name__ == '__main__':
    main()


def measure_any(rgb_or_rgba):
    """The same two numbers on any picture of him (a key painting on the blue key, or a matted frame): the hip is the
    centre of the trousers' top 12 rows (brown below the sweater's hem); the back's lean is hip -> the collar's top-front
    corner; the face line is the forehead's front-most skin point to the chin's, degrees from upright (smaller = more level);
    also the figure's height and the hip's height above the ground (to put pictures on one scale)."""
    a = np.asarray(rgb_or_rgba)
    if a.shape[2] == 4 and (a[..., 3] < 255).any():
        fig = a[..., 3] > 128
    else:
        r, g, b = [a[..., i].astype(int) for i in range(3)]
        fig = ~((b > 150) & (b - r > 90) & (b - g > 60))
        n, lab, st, _ = cv2.connectedComponentsWithStats(fig.astype(np.uint8), connectivity=8)
        fig = np.isin(lab, [c for c in range(1, n) if st[c, cv2.CC_STAT_AREA] > 3000])
    rgba = np.dstack([a[..., :3], (fig * 255).astype(np.uint8)])
    op, collar, skin = parts(rgba)
    hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
    h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
    ys = np.nonzero(fig.any(1))[0]; top, bot = ys[0], ys[-1]
    sweater = fig & (h >= 35) & (h <= 60) & (s > 0.2) & (v > 0.6)
    srow = np.nonzero(sweater.sum(1) > 10)[0]
    hem = srow[srow < top + 0.75 * (bot - top)].max()
    brown = fig & (h <= 40) & (s > 0.15) & (v < 0.75) & (v > 0.2)
    tr = np.zeros_like(brown); tr[hem + 2:hem + 14] = brown[hem + 2:hem + 14]
    ty, tx = np.nonzero(tr)
    hip = (float(tx.mean()), float(hem + 2))
    cy, cx = np.nonzero(collar)
    band = cy < cy.min() + 0.25 * (cy.max() - cy.min())
    nx, ny = cx[band].max(), cy[band][np.argmax(cx[band])]
    lean = float(np.degrees(np.arctan2(nx - hip[0], hip[1] - ny)))
    sk = skin.copy(); sk[:, :int(cx.mean())] = False; sk[:top] = False; sk[int(cy.max()):] = False
    rows = [y for y in range(sk.shape[0]) if sk[y].any()]
    t2, b2 = rows[0], rows[-1]
    fy = max(range(t2, t2 + (b2 - t2) // 3 + 1), key=lambda y: np.nonzero(sk[y])[0].max() if sk[y].any() else -1)
    fx = np.nonzero(sk[fy])[0].max()
    cyy = max(y for y in range(b2 - (b2 - t2) // 4, b2 + 1) if sk[y].any())
    cxx = np.nonzero(sk[cyy])[0].max()
    face = float(np.degrees(np.arctan2(fx - cxx, cyy - fy)))
    return {'backLeanDeg': round(lean, 1), 'faceLineDeg': round(face, 1), 'figureH': int(bot - top + 1),
            'hipAboveGround': int(bot - hip[1]), 'hip': [round(hip[0]), int(hip[1])], 'ground': int(bot)}


def turn_against(ref_rgba, img_rgba, part):
    """How far a part of him is turned in IMG against REF (degrees, + = counter-clockwise on screen: chin up for the head,
    the trunk straighter): both cropped to the part (head: hair and face, the rows above the collar's lowest row; trunk: the
    collar's top to the sweater's hem), scaled to the same height, and the turn found that best matches their silhouettes
    (intersection over union, -40 to 40 degrees in 0.5 degree steps). Silhouettes, because the paint differs between them."""
    def part_mask(a):
        op, collar, skin = parts(a)
        hsv = cv2.cvtColor(np.ascontiguousarray(a[..., :3]), cv2.COLOR_RGB2HSV_FULL).astype(np.float32)
        h, s, v = hsv[..., 0] * 360 / 256, hsv[..., 1] / 255, hsv[..., 2] / 255
        cy, cx = np.nonzero(collar)
        ys = np.nonzero(op.any(1))[0]; top, bot = ys[0], ys[-1]
        m = np.zeros_like(op)
        if part == 'head':
            hair = op & (s < 0.15) & (v > 0.45)
            m = (hair | skin) & op
            m[int(cy.max()):] = False
            m[:, :int(cx.min())] = False
            n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), connectivity=8)
            m = lab == (1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA])))
        else:
            sweater = op & (h >= 35) & (h <= 60) & (s > 0.2) & (v > 0.6)
            srow = np.nonzero(sweater.sum(1) > 10)[0]
            hem = srow[srow < top + 0.75 * (bot - top)].max()
            m = op.copy(); m[:int(cy.min())] = False; m[hem:] = False
        ys, xs = np.nonzero(m)
        c = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1].astype(np.uint8) * 255
        k = 200 / c.shape[0]
        c = cv2.resize(c, (max(1, int(c.shape[1] * k)), 200))
        pad = np.zeros((400, 400), np.uint8)
        y0, x0 = 200 - c.shape[0] // 2, 200 - c.shape[1] // 2
        pad[y0:y0 + c.shape[0], x0:x0 + c.shape[1]] = c[:, :min(c.shape[1], 400 - x0)]
        return pad > 127
    def rgba(x):
        x = np.asarray(x)
        if x.shape[2] == 4 and (x[..., 3] < 255).any():
            return x
        r, g, b = [x[..., i].astype(int) for i in range(3)]
        fig = ~((b > 150) & (b - r > 90) & (b - g > 60))
        n, lab, st, _ = cv2.connectedComponentsWithStats(fig.astype(np.uint8), connectivity=8)
        fig = np.isin(lab, [c for c in range(1, n) if st[c, cv2.CC_STAT_AREA] > 3000])
        return np.dstack([x[..., :3], (fig * 255).astype(np.uint8)])
    R, M = part_mask(rgba(ref_rgba)), part_mask(rgba(img_rgba))
    best = (-1, 0)
    for d in np.arange(-40, 40.5, 0.5):
        rot = cv2.warpAffine(M.astype(np.uint8), cv2.getRotationMatrix2D((200, 200), -d, 1.0), (400, 400)) > 0
        # moments-centred so a shift does not count as a turn
        yy, xx = np.nonzero(rot)
        if not len(yy):
            continue
        sh = np.roll(np.roll(rot, int(200 - yy.mean()), 0), int(200 - xx.mean()), 1)
        ry, rx = np.nonzero(R)
        Rc = np.roll(np.roll(R, int(200 - ry.mean()), 0), int(200 - rx.mean()), 1)
        iou = (sh & Rc).sum() / max(1, (sh | Rc).sum())
        if iou > best[0]:
            best = (iou, d)
    return round(float(best[1]), 1), round(float(best[0]), 3)
