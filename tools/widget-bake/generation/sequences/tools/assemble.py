"""Assemble a sequence's frames on one canvas from a plan: assemble.py --work DIR PLAN.json

PLAN: {"name", "fps": 12, "frames": [SRC, ...], "segments": [{"name", "range": [a, b], "source"}], "canvas"?: [w, h],
       "originPx"?: [x, y]}
SRC is one of
  {"walk": t}                          walk-v2 matte frame t (0-based); origin walk_origin(t)
  {"clip": NAME, "f": i}               W/work/NAME/matte frame i (0-based); origin from W/work/NAME/reg.json and the clip's
                                       inputs (prep.json): origin(first input) - shift(first) at i = 0, origin(last input) -
                                       shift(last) at the clip's last frame, linear in i between
  {"ext": PATH, "o": [x, y]}           any matte frame at 0.72 px a unit with its origin given (lane 1's stand-v2 clip)
  {"mix": [SRC_A, SRC_B], "w": x}      ("flow": false: a plain cross-fade of two near-equal pictures) optical-flow in-between of A and B at weight x (0 = A, 1 = B), both brought to the
                                       canvas origin first (bidirectional DIS flow, as the earlier lanes' build_loop.inbetween)
Every frame is moved so its origin lands on the canvas origin, scaled 0.48 / 0.72 (Gaussian pre-blur 0.25 px, cubic), and
cleaned (no colour bluer than max(red, green); detached specks under 40 px removed). The canvas (unless given) is the union of
every frame's paint plus 8 px, the origin on whole pixels. Writes W/NAME/frame-NNN.png and W/NAME/build.json.
"""
import json, math, os, sys
import numpy as np
import cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402
import build_loop as B  # noqa: E402   (lib/, on the path through seqlib)

ARGS = L.workdir.positional(__doc__, 1, 1)   # -h prints the usage before anything is read
PREP = json.load(open(L.workdir.need(os.path.join(L.W, 'prep', 'prep.json'), 'prep/prep.json (run prep.py)')))
CLIPS = {}
MODE = {}  # clip -> 'lerp' (default), 'first' (origin of the first input throughout), 'last'


def clip_info(name):
    if name not in CLIPS:
        base = os.path.join(L.W, 'work', name)
        reg = json.load(open(L.workdir.need(os.path.join(base, 'reg.json'), f'{name} registration (run reg.py)')))
        files = sorted(os.listdir(os.path.join(base, 'matte')))
        o0 = np.array(PREP[reg['first']['input']]['originPx']) - np.array(reg['first']['shift'])
        o1 = np.array(PREP[reg['last']['input']]['originPx']) - np.array(reg['last']['shift'])
        CLIPS[name] = dict(base=base, files=files, o0=o0, o1=o1)
    return CLIPS[name]


CACHE = {}


def video_frame(src):
    """(premultiplied frame at video scale, origin in it)."""
    key = json.dumps(src, sort_keys=True)
    if key in CACHE:
        return CACHE[key]
    if 'walk' in src:
        t = src['walk']
        r = (L.walk_matte(t), L.walk_origin(t))
    elif 'clip' in src:
        c = clip_info(src['clip'])
        i = src['f']
        n = len(c['files']) - 1
        mode = MODE.get(src['clip'], 'lerp')
        o = c['o0'] if mode == 'first' else c['o1'] if mode == 'last' else c['o0'] + (c['o1'] - c['o0']) * (i / n)
        r = (L.load_pm(os.path.join(c['base'], 'matte', c['files'][i])), o)
    elif 'ext' in src:
        r = (L.load_pm(L.workdir.need(L.resolve(src['ext']), 'a plan source')), np.array(src['o'], float))
    elif 'mix' in src:
        a, oa = video_frame(src['mix'][0])
        b, ob = video_frame(src['mix'][1])
        # bring b onto a's origin, then in-between
        d = oa - ob
        b2 = L.affine(b, [[1, 0, d[0]], [0, 1, d[1]]], (b.shape[1], b.shape[0]))
        w = float(src['w'])
        r = ((B.inbetween(a, b2, w) if src.get('flow', True) else np.clip((1 - w) * a + w * b2, 0, 1)), oa)
    else:
        raise ValueError(src)
    if len(CACHE) > 64:
        CACHE.clear()
    CACHE[key] = r
    return r


S = L.TARGET / L.PPU_V
SIG = max(0.0, 0.5 / S - 0.5)


def to_canvas(pm, o, O, size):
    M = [[S, 0, O[0] - o[0] * S], [0, S, O[1] - o[1] * S]]
    pmb = cv2.GaussianBlur(pm, (0, 0), SIG) if SIG > 0.05 else pm
    out = L.affine(pmb, M, size)
    return B.cleanup(out, 40)


def main(plan_path):
    plan = json.load(open(plan_path))
    global S, SIG
    S = L.TARGET / plan.get('videoPxPerUnit', L.PPU_V)   # every source of a plan at one video scale (C: 0.62)
    SIG = max(0.0, 0.5 / S - 0.5)
    name = plan['name']
    srcs = plan['frames']
    MODE.update(plan.get('origins', {}))
    # canvas: union of the frames' paint relative to the origin, at the output scale
    if 'canvas' in plan:
        cw, ch = plan['canvas']; O = np.array(plan['originPx'], float)
    else:
        boxes = []
        for s in srcs:
            pm, o = video_frame(s)
            ys, xs = np.where(pm[..., 3] > 1 / 255)
            boxes.append(((xs.min() - o[0]) * S, (ys.min() - o[1]) * S, (xs.max() + 1 - o[0]) * S, (ys.max() + 1 - o[1]) * S))
        boxes = np.array(boxes)
        pad = 8
        left = math.ceil(-boxes[:, 0].min() + pad); top = math.ceil(-boxes[:, 1].min() + pad)
        cw = int(math.ceil(left + boxes[:, 2].max() + pad)); ch = int(math.ceil(top + boxes[:, 3].max() + pad))
        O = np.array([float(left), float(top)])
    od = os.path.join(L.W, name)
    os.makedirs(od, exist_ok=True)
    for old in os.listdir(od):
        if old.startswith('frame-'):
            os.remove(os.path.join(od, old))
    for k, s in enumerate(srcs):
        pm, o = video_frame(s)
        out = to_canvas(pm, o, O, (cw, ch))
        L.save_pm(out, os.path.join(od, f'frame-{k:03d}.png'))
    meta = dict(name=name, frames=len(srcs), fps=plan.get('fps', 12), seconds=round(len(srcs) / plan.get('fps', 12), 3),
                canvas=[cw, ch], pxPerUnit=L.TARGET, originPx=[float(O[0]), float(O[1])], segments=plan.get('segments', []),
                cuts=plan.get('cuts', []),
                origins={k: dict(mode=MODE.get(k, 'lerp'), first=[round(float(v), 3) for v in clip_info(k)['o0']],
                                 last=[round(float(v), 3) for v in clip_info(k)['o1']]) for k in sorted(CLIPS)},
                sources=srcs)
    json.dump(meta, open(os.path.join(od, 'build.json'), 'w'), indent=1)
    print(json.dumps({k: v for k, v in meta.items() if k != 'sources'}))


if __name__ == '__main__':
    main(L.workdir.need(ARGS[0], 'the plan'))
