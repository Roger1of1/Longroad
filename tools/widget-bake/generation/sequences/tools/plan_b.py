"""Write W/plans/tiredYawn.json (sequence B): yawn-v2 frames 0..102 every 2nd, then a slow scarf sway from lane 1's stand-v2
clip (its source frames 0..9 and back, the gentle part the delivered stand loop was made from), joined by cross-fades.
    plan_b.py --work DIR      (after reg.py yawn-v2 stand stand). The stand-v2 frames are recorded relative to the work folder.
Exit codes: 0 done, 1 an input is missing or a check failed, 2 usage."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402
import reg as R  # noqa: E402
W = L.W
L.workdir.positional(__doc__, 0, 0)
SV = L.workdir.need(os.path.join(L.LOOPS, 'work', 'stand-v2', 'matte'), 'the stand-v2 matte (loops lane)')
sv = sorted(os.listdir(SV))
# stand-v2's origin: register its frame 0 on yawn-v2 frame 0 (both Veo's rendering of the standing still)
yreg = json.load(open(L.workdir.need(os.path.join(W, 'work', 'yawn-v2', 'reg.json'), 'the yawn-v2 registration (run reg.py)')))
prep = json.load(open(os.path.join(W, 'prep', 'prep.json')))
o_y = np.array(prep['stand']['originPx']) - np.array(yreg['first']['shift'])
dx, dy = R.ecc(L.load_pm(os.path.join(SV, sv[0])), L.load_pm(os.path.join(W, 'work', 'yawn-v2', 'matte', '0001.png')))
o_s = [round(float(o_y[0] - dx), 3), round(float(o_y[1] - dy), 3)]
st = lambda k: {'ext': os.path.relpath(os.path.join(SV, sv[k]), L.workdir.root()), 'o': o_s}
F, segs = [], []


def seg(name, srcs, source):
    a = len(F); F.extend(srcs); segs.append(dict(name=name, range=[a, len(F) - 1], source=source))


Y = lambda i: {'clip': 'yawn-v2', 'f': i}
seg('yawn', [Y(i) for i in range(0, 101, 2)],
    'yawn-v2 frames 0..100 every 2nd (Veo 3.1, first = last = standing still): hand up to the mouth, head back, eyes shut, '
    'mouth wide; held; hand down; stands')
sway = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0, 0]
srcs = [{'mix': [Y(102), st(0)], 'w': 0.5, 'flow': False}] + [st(k) for k in sway[1:-1]] + [{'mix': [st(0), Y(0)], 'w': 0.5, 'flow': False}]
seg('breath-sway', srcs, 'lane 1 stand-v2 (loops/clips/stand-v2.mp4, Veo 3.1) source frames 0..9 and back, one source frame '
    'per output frame (held twice at the turn): the scarf\'s hanging end drifts out and back; cross-fades (0.5) from yawn-v2 '
    'frame 102 in and into yawn-v2 frame 0 out (the loop seam)')
plan = dict(name='tiredYawn', fps=12, frames=F, segments=segs, origins={'yawn-v2': 'first'},
            standV2Origin=o_s, standV2OnYawn0Shift=[round(dx, 3), round(dy, 3)])
json.dump(plan, open(os.path.join(W, 'plans', 'tiredYawn.json'), 'w'), indent=1)
print(len(F), [(s['name'], s['range']) for s in segs], o_s)
