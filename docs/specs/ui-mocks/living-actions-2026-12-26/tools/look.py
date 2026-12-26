#!/usr/bin/env python3
"""Look at actions where they will stand, between two seconds of walk before and after:
    look.py OUT_PREFIX PACK_DIR [PACK_DIR ...]         (packs of one age, in the order they play; ends must fit)
OUT_PREFIX-true.mp4   the widget's true size (the grown-up 102 pt tall at 3 px a point; the others at the same scale), 10 fps
OUT_PREFIX-large.mp4  the same three times as large
OUT_PREFIX-sheet.jpg  every frame of the actions; OUT_PREFIX-head.jpg  a crop that follows the head, twice the pack's size
OUT_PREFIX-gates.json the numbers. Under him runs a thin ground with marks that go back as fast as the walk's planted foot (the action's own
footTravelPxPerFrame where it has one): a shoe that slides leaves its mark. One key frame a video."""
import json, os, subprocess, sys
import cv2, numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la
TRUE = 306 / 698.0; BG = (222, 230, 226); OX, OY = la.ORIGIN

def shoes(p, gap=3.0):
    """The shoes that stand on the ground: (x0, x1) of each piece of ink in the lowest 14 px that reaches the ground line."""
    b = la.bottom(p); y = int(round(b)); col = (p[y - 14:y + 1, :, 3] > .5).any(0); out = []; x = np.nonzero(col)[0]
    for seg in np.split(x, np.nonzero(np.diff(x) > 3)[0] + 1):
        if len(seg) < 14: continue
        low = np.nonzero((p[:, seg[0]:seg[-1] + 1, 3] > .5).any(1))[0][-1]
        if b - low <= gap: out.append((int(seg[0]), int(seg[-1])))
    return out, b
def match(a, b, x0, x1, y0, y1, dx=(-90, 45), dy=(-5, 5)):
    """Where a's box went in b: (dx, dy, difference 0-1), to a tenth of a pixel."""
    M = lambda p: np.dstack([p[..., :3].mean(2) + (1 - p[..., 3]), p[..., 3]]).astype(np.float32)
    x0, x1 = max(x0 - 3, 0), min(x1 + 4, la.W); y1 = min(y1, la.H)
    t = M(a)[y0:y1, x0:x1]; sx0, sx1 = max(0, x0 + dx[0]), min(la.W, x1 + dx[1]); sy0, sy1 = max(0, y0 + dy[0]), min(la.H, y1 + dy[1])
    r = cv2.matchTemplate(M(b)[sy0:sy1, sx0:sx1], t, cv2.TM_SQDIFF) / t.size
    _, _, (mx, my), _ = cv2.minMaxLoc(r); v = r[my, mx]
    def sub(q, i): 
        if 0 < i < len(q) - 1: d = q[i - 1] - 2 * q[i] + q[i + 1]; return i + (0.5 * (q[i - 1] - q[i + 1]) / d if d > 1e-9 else 0)
        return i
    return float(sx0 + sub(r[my], mx) - x0), float(sy0 + sub(r[:, mx], my) - y0), float(np.sqrt(v))
def travel(a, b):
    """How far back the planted shoe goes from a to b (px), the best matched shoe that stays on the ground; None if none does."""
    best = None; s, g = shoes(a)
    for x0, x1 in s:
        dx, dy, e = match(a, b, x0, x1, int(g) - 24, int(g) + 2)
        if abs(dy) < 3 and e < 0.16 and (best is None or e < best[1]): best = (-dx, e)
    return None if best is None else round(best[0], 2)
_WT = {}
def walk_travel(age):
    """The walk's own travel a frame at 10 a second, from its record, else measured at 30 a second."""
    if age in _WT: return _WT[age]
    A = la.AGES[age]; b = la.build(A['walk'])
    if 'roadPxPerFrameList' in b: v = b['roadPxPerFrameList'][:A['loop']]
    else:
        f = [la.premul(la.walk(age, k)) for k in range(A['loop'])]; v = [travel(f[k], f[(k + 1) % len(f)]) for k in range(len(f))]
        ok = [i for i, x in enumerate(v) if x is not None and x > 0]; med = float(np.median([v[i] for i in ok])); v = [med] * len(v)
    _WT[age] = [round(sum(v[k:k + 3]), 2) for k in range(0, A['loop'], 3)]; return _WT[age]
def head(p):
    """Hair top, scarf top and hair box, from the colours (arms above the head do not count)."""
    a = p[..., 3] > .6; c = np.where(p[..., 3:] > .1, p[..., :3] / np.maximum(p[..., 3:], .1), 0); r, g, b = c[..., 0], c[..., 1], c[..., 2]
    top = np.nonzero(a.any(1))[0][-1] - (430 if HAIR != 'old' else 480)       # the head's part of the figure
    hair = a & (((r < .72) & (r - b > .08) & (g < .5)) if HAIR != 'old' else ((abs(r - b) < .16) & (r > .45) & (r < .93) & (g > .42))); hair[top:] = False
    n, lab, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx(hair.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)))
    if n < 2: return None
    k = 1 + int(np.argmax(st[1:, 4])); x0, x1, y0 = int(st[k, 0]), int(st[k, 0] + st[k, 2]), int(st[k, 1]); mid = (x0 + x1) // 2
    red = a & (r > .5) & (g < .38) & (b < .42) & (r - g > .28); red[:y0 + 60] = False
    row = np.nonzero(red[:, mid - 5:mid + 40].sum(1) > 20)[0]
    return dict(top=y0, scarf=int(row[0]) if len(row) else y0 + 130, x0=x0, x1=x1)
HAIR = 'child'

def scene(p, back, s, scale):
    """p over the pale colour with a ground whose marks have gone back by `back` pack px. s: px a pack px."""
    w, h = int(round(460 * TRUE)) * 2 * scale // 2 * 2, 190 * 2 * scale        # a little higher than the widget, for an arm in the air
    w = int(w) // 2 * 2; gx, gy = w * 0.5, h - 22 * scale
    im = Image.new('RGB', (w, h), BG); d = ImageDraw.Draw(im); d.line([(0, gy), (w, gy)], fill=(176, 186, 176), width=max(1, scale))
    for k in range(-20, 21):
        x = gx + (k * 60 - back % 60 + 0) * s
        d.line([(x, gy + 1), (x, gy + (8 if k % 1 == 0 else 5) * scale)], fill=(150, 160, 150), width=max(1, scale))
    M = np.float32([[s, 0, gx - OX * s], [0, s, gy - OY * s]]); q = p
    if s < 1: q = cv2.GaussianBlur(p, (0, 0), 0.35 / s)                  # what a picture made smaller looks like, no aliasing
    q = cv2.warpAffine(q, M, (w, h), flags=cv2.INTER_LINEAR if s < 1 else cv2.INTER_CUBIC, borderValue=0); q = np.clip(q, 0, 1)
    return (np.asarray(im).astype(np.float32) * (1 - q[..., 3:]) + q[..., :3] * 255).clip(0, 255).astype(np.uint8)
def video(path, pics, crf=14):
    pics = iter(pics); one = next(pics); h, w = one.shape[:2]
    p = subprocess.Popen(['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}', '-r', '10', '-i', '-', '-c:v', 'libx264',
                          '-preset', 'slow', '-crf', str(crf), '-g', '9999', '-keyint_min', '9999', '-sc_threshold', '0', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', path], stdin=subprocess.PIPE)
    p.stdin.write(one.tobytes())
    for x in pics: p.stdin.write(x.tobytes())
    p.stdin.close(); assert p.wait() == 0
def sheet(path, tiles, cols):
    w, h = tiles[0].size; S = Image.new('RGB', (cols * (w + 4), -(-len(tiles) // cols) * (h + 4)), 'white')
    for k, t in enumerate(tiles): S.paste(t, ((k % cols) * (w + 4), (k // cols) * (h + 4)))
    S.save(path, quality=88)
def over(p): return Image.fromarray(((np.array(BG, np.float32) * (1 - p[..., 3:]) + p[..., :3] * 255).clip(0, 255)).astype(np.uint8))

def main(pre, packs):
    global HAIR
    P = [la.load_pack(d) for d in packs]; age = P[0][1]['age']; HAIR = age; A = la.AGES[age]; wt = walk_travel(age); W0 = [la.premul(la.walk(age, 3 * k)) for k in range(A['cycle'])]
    n0 = int(np.ceil(20 / A['cycle'])) * A['cycle']; seq = [(W0[k % A['cycle']], wt[k % A['cycle']], 'walk', k) for k in range(n0)]
    walking = P[0][1]['from'] == 'W'
    if not walking: seq = [(la.premul(la.key(age, P[0][1]['from'])), 0, 'rest', k) for k in range(12)]
    for fr, b in P:
        t = b.get('footTravelPxPerFrame') or [0] * (len(fr) - 1)
        for k, f in enumerate(fr[:-1]): seq.append((la.premul(f), t[k], b['action'], k))
    if P[-1][1]['to'] == 'W': seq += [(W0[k % A['cycle']], wt[k % A['cycle']], 'walk', k) for k in range(n0)]
    else: seq += [(la.premul(P[-1][0][-1]), 0, 'rest', k) for k in range(12)]
    back = np.concatenate([[0], np.cumsum([s[1] for s in seq])])
    video(pre + '-true.mp4', (scene(s[0], back[k], TRUE, 1) for k, s in enumerate(seq)))
    if '--large' in sys.argv: video(pre + '-large.mp4', (scene(s[0], back[k], TRUE * 3, 3) for k, s in enumerate(seq)), 21)
    acts = [(k, s) for k, s in enumerate(seq) if s[2] not in ('walk', 'rest')]; ys, xs = np.nonzero(np.max([s[0][..., 3] for _, s in acts], 0) > 0)
    box = (xs.min() - 8, ys.min() - 8, xs.max() + 8, ys.max() + 8); tiles = []; Z = 0.62 if len(acts) < 70 else 0.4
    for k, s in acts:
        t = over(s[0]).crop(box); t = t.resize((int(t.width * Z), int(t.height * Z)), Image.LANCZOS); ImageDraw.Draw(t).text((3, 3), f'{s[3]}' if s[3] else s[2], fill=(90, 90, 90)); tiles.append(t)
    sheet(pre + '-sheet.jpg', tiles, 15 if Z < .5 else 8 if tiles[0].width > 200 else 10)
    hd = [head(s[0]) for s in seq]; tiles = []; last = next(h for h in hd if h)
    for k, s in acts:
        h = hd[k] or last; last = h; cx, cy = (h['x0'] + h['x1']) // 2 + 10, h['top'] + 85
        t = over(s[0]).crop((cx - 105, cy - 95, cx + 105, cy + 95)).resize((420, 380), Image.LANCZOS); ImageDraw.Draw(t).text((4, 4), f'{s[3]}', fill=(90, 90, 90)); tiles.append(t)
    if '--large' in sys.argv: sheet(pre + '-head.jpg', tiles, 6)
    step = [la.resid(seq[k][0], seq[k + 1][0]) for k in range(len(seq) - 1)]
    tv = [travel(seq[k][0], seq[k + 1][0]) for k in range(len(seq) - 1)]
    drift = [None if v is None else round(float(v - seq[k][1]), 2) for k, v in enumerate(tv)]
    f0, f1 = acts[0][0], acts[-1][0]; hh = [None if h is None else h['scarf'] - h['top'] for h in hd]
    size = [None if h is None else [h['x1'] - h['x0'], h['scarf'] - h['top']] for h in hd]
    r = lambda k: round(step[k] / max(max(step[max(0, k - 3):k] + step[k + 1:k + 4]), 1e-6), 2)
    g = dict(packs=[os.path.basename(d.rstrip('/')) for d in packs], frames=len(acts), walkTravelPxPerFrame=wt, stepSizes=[round(x, 1) for x in step[f0 - 4:f1 + 6]],
             joinStepOverNeighbours=dict(first=[r(f0 - 1), r(f0)], last=[r(f1), r(min(f1 + 1, len(step) - 1))]),
             groundLinePx=[round(la.bottom(s[0]) - OY, 1) for _, s in acts], plantedShoeAgainstGroundPx=drift[f0:f1 + 1], hairTopPx=[None if hd[k] is None else OY - hd[k]['top'] for k, _ in acts],
             headWidthHeightPx=[size[k] for k, _ in acts])
    json.dump(g, open(pre + '-gates.json', 'w'), indent=None); print(json.dumps(g))
if __name__ == '__main__': main(sys.argv[1], [x for x in sys.argv[2:] if x != '--large'])
