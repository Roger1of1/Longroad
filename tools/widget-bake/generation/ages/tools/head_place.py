"""Round 7, Roger's word on the face (28 November 2026, about 00:05 Seattle: "表情有点过于沧桑了，可能嘴角的皱纹稍微减少一点，
不要让用户看得难受"): his head from round 5's painting, with the one stroke across his cheek painted out, laid rigidly into
every frame of a loop.

    head_place.py --work DIR LOOP KEY_IN TURN SCALE      (W = DIR/ages; KEY_IN in W/prep, e.g. old-walk3-in.png; TURN 36,
                                                          SCALE the loop's, 0.6857)
    head_place.py --work DIR --layer LOOP HEADLAYER SCALE  (round 8: a composed head layer, see place_layer)

- The cheek stroke: in round 5's painting one tan stroke runs across his cheek under the eye (key px x 422-465, y
  402-422). Her face is drawn tilted down, so it lies flat there; turned level it slants towards the mouth and reads as a
  fold beside the mouth. It is painted out from the skin round it (pixels in that box darker than the skin by 12 levels or
  more, grown by 1 px, OpenCV Telea inpainting). Nothing is added: the temple strokes, the eye, the brow, the blush and
  the small, barely open mouth are hers as drawn.
- The head (own_head_key.head_layer: hair, face, ear; the collar shadow under the chin left out) is turned TURN degrees,
  scaled to the loop, and in every frame placed where the unedited head matches best (normalised correlation of the grey
  picture, searched round the frame's own head: its top 220 rows, from 220 px behind its front-most point; a masked
  correlation over the whole top half was tried first and found a second place beside the head), then alpha-composited over the frame with its lowest 6 rows blended, and the frame's
  collar laid back on top. Each frame's offset and score are recorded in build.json ("headPlace").
Writes the frames in place. Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import headup_warp as HW  # noqa: E402
import own_head_key as K  # noqa: E402

W = workdir.init('ages')
STROKE = (422, 402, 466, 423)


def soften(hk):
    hk = hk.copy()
    x0, y0, x1, y1 = STROKE
    box = hk[y0:y1, x0:x1, :3].astype(int)
    lum = box.mean(2)
    skin = np.median(lum[lum > np.percentile(lum, 50)])
    m = np.zeros(hk.shape[:2], np.uint8)
    m[y0:y1, x0:x1] = (lum < skin - 12) & (hk[y0:y1, x0:x1, 3] > 200)
    m = cv2.dilate(m, np.ones((3, 3), np.uint8))
    m[:y0] = 0; m[y1 + 1:] = 0
    hk[..., :3] = cv2.inpaint(np.ascontiguousarray(hk[..., :3]), m, 4, cv2.INPAINT_TELEA)
    return hk, int(m.sum())


def main():
    loop, key, turn, scale = workdir.positional(__doc__, 4, 4)
    turn, scale = float(turn), float(scale)
    d = os.path.join(W, loop)
    hk = np.asarray(Image.open(os.path.join(W, 'prep', key)).convert('RGBA'))
    soft, npx = soften(hk)
    _, col0, _ = HW.parts(hk)
    corner = K.corner(col0)
    lay = [K.unpm(K.head_layer(x, turn, corner, hk.shape)) for x in (hk, soft)]
    small = []
    for x in lay:
        im = Image.fromarray(x, 'RGBA').resize((round(x.shape[1] * scale), round(x.shape[0] * scale)), Image.LANCZOS)
        small.append(np.asarray(im).astype(np.float32))
    ys, xs = np.nonzero(small[0][..., 3] > 20)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    tpl = cv2.cvtColor(np.ascontiguousarray(np.clip(small[0][y0:y1, x0:x1, :3], 0, 255).astype(np.uint8)), cv2.COLOR_RGB2GRAY)
    tmask = (small[0][y0:y1, x0:x1, 3] > 128).astype(np.uint8)
    head = small[1][y0:y1, x0:x1].copy()
    ramp = np.ones(y1 - y0, np.float32); ramp[-6:] = np.linspace(1, 0, 6); head[..., 3] *= ramp[:, None]
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    log = []
    for k in range(n):
        p = os.path.join(d, f'frame-{k:02d}.png')
        a = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)
        g = cv2.cvtColor(np.ascontiguousarray(a[..., :3].astype(np.uint8)), cv2.COLOR_RGB2GRAY)
        # search round his own head: the figure's top 200 rows, from 200 px behind its front-most point there
        op = a[..., 3] > 128
        fy = np.nonzero(op.any(1))[0][0]
        fx = np.nonzero(op[fy:fy + 120].any(0))[0].max()
        sy0, sx0 = max(0, fy - 20), max(0, fx - 220)
        win = g[sy0:fy + 220, sx0:min(g.shape[1], fx + 30)]
        res = cv2.matchTemplate(win, tpl, cv2.TM_CCOEFF_NORMED)
        _, score, _, loc = cv2.minMaxLoc(res)
        tx, ty = sx0 + loc[0], sy0 + loc[1]
        hh, ww = head.shape[:2]
        dst = a[ty:ty + hh, tx:tx + ww]
        al = head[..., 3:4] / 255; da = dst[..., 3:4] / 255
        oa = al + da * (1 - al)
        rgb = (head[..., :3] * al + dst[..., :3] * da * (1 - al)) / np.maximum(oa, 1e-3)
        _, col, _ = HW.parts(a.astype(np.uint8))
        out = a.copy()
        out[ty:ty + hh, tx:tx + ww] = np.concatenate([rgb, oa * 255], 2)
        out[col] = a[col]
        Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(p)
        log.append({'frame': k, 'x': int(tx), 'y': int(ty), 'match': round(float(score), 3)})
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path))
    info['headPlace'] = {'key': key, 'turn': turn, 'scale': scale, 'strokePaintedOutPx': npx, 'frames': log}
    json.dump(info, open(info_path, 'w'), indent=1)
    sc = [x['match'] for x in log]
    print(json.dumps({'strokePx': npx, 'match': [min(sc), max(sc)]}))


def place_layer(loop, layer, scale, over_collar=True):
    """Round 8: lay a composed head (own_head_key.py compose8's OUT-headlayer.png: her head as drawn, raised, the hair's
    back and the hidden lower face completed) into every frame of LOOP, rigidly, where it matches best (as above), over
    the collar; the video's neck under it stays. Records "headPlace8" in build.json."""
    d = os.path.join(W, loop)
    x = np.asarray(Image.open(os.path.join(W, 'prep', layer)).convert('RGBA'))
    im = np.asarray(Image.fromarray(x, 'RGBA').resize((round(x.shape[1] * scale), round(x.shape[0] * scale)), Image.LANCZOS)).astype(np.float32)
    ys, xs = np.nonzero(im[..., 3] > 20)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    head = im[y0:y1, x0:x1].copy()
    tpl = cv2.cvtColor(np.ascontiguousarray(np.clip(head[..., :3], 0, 255).astype(np.uint8)), cv2.COLOR_RGB2GRAY)
    n = len([f for f in os.listdir(d) if f.startswith('frame-')])
    log = []
    for k in range(n):
        p = os.path.join(d, f'frame-{k:02d}.png')
        a = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)
        g = cv2.cvtColor(np.ascontiguousarray(a[..., :3].astype(np.uint8)), cv2.COLOR_RGB2GRAY)
        op = a[..., 3] > 128
        fy = np.nonzero(op.any(1))[0][0]
        fx = np.nonzero(op[fy:fy + 120].any(0))[0].max()
        sy0, sx0 = max(0, fy - 20), max(0, fx - 220)
        win = g[sy0:fy + 220, sx0:min(g.shape[1], fx + 30)]
        res = cv2.matchTemplate(win, tpl, cv2.TM_CCOEFF_NORMED)
        _, score, _, loc = cv2.minMaxLoc(res)
        tx, ty = sx0 + loc[0], sy0 + loc[1]
        hh, ww = head.shape[:2]
        # the video's own head may reach past the laid one (its face further forward, its hair wider): every pixel above
        # the laid head's lower edge in its columns, and in 14 columns in front of its face above its chin, that the laid
        # head does not cover goes; below that edge are the neck and the collar, which stay
        hm_ = head[..., 3] > 20
        lowest = np.array([np.nonzero(hm_[:, c])[0].max() if hm_[:, c].any() else -1 for c in range(ww)])
        clear = np.zeros(a.shape[:2], bool)
        for c in range(ww):
            if lowest[c] >= 0 and 0 <= tx + c < a.shape[1]:
                clear[max(0, ty - 6):ty + lowest[c] + 1, tx + c] = True
        chin_row = ty + int(lowest[-int(ww * 0.25):].max())
        clear[max(0, ty - 6):chin_row, tx + ww:min(a.shape[1], tx + ww + 14)] = True
        cov = np.zeros(a.shape[:2], bool); cov[ty:ty + hh, tx:tx + ww] = hm_
        a[clear & ~cov] = 0
        dst = a[ty:ty + hh, tx:tx + ww]
        al = head[..., 3:4] / 255; da = dst[..., 3:4] / 255
        oa = al + da * (1 - al)
        rgb = (head[..., :3] * al + dst[..., :3] * da * (1 - al)) / np.maximum(oa, 1e-3)
        a[ty:ty + hh, tx:tx + ww] = np.concatenate([rgb, oa * 255], 2)
        Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), 'RGBA').save(p)
        log.append({'frame': k, 'x': int(tx), 'y': int(ty), 'match': round(float(score), 3)})
    info_path = os.path.join(d, 'build.json')
    info = json.load(open(info_path)); info['headPlace8'] = {'layer': layer, 'scale': scale, 'frames': log}
    json.dump(info, open(info_path, 'w'), indent=1)
    sc = [q['match'] for q in log]
    print(json.dumps({'match': [min(sc), max(sc)]}))


if __name__ == '__main__':
    if len(sys.argv) > 1 and '--layer' in sys.argv:
        sys.argv.remove('--layer')
        loop_, layer_, scale_ = workdir.positional(__doc__, 3, 3)
        place_layer(loop_, layer_, float(scale_))
    else:
        main()

