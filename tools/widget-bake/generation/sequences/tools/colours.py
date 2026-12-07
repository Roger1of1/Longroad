"""Compare a sequence's colours with the stills: colours.py --work DIR SEQ [STILL.png ...]
Per region (coat, scarf, trousers, skin; the first lane's HSV rules) the median hue (deg), saturation, value of opaque pixels
in drawn-standing.png and drawn-walking.png, and per segment of the sequence the mean of the per-frame medians and their
spread (std across the segment's frames). Writes W/preview/SEQ-colours.json. Exit codes: 0 done, 1 an input is missing or a check failed, 2 usage."""
import json, os, sys
import numpy as np
from PIL import Image
import importlib.util
LIB = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib')
sys.path.insert(0, LIB)
import workdir  # noqa: E402
W = workdir.init('sequences')
REPO = workdir.DRAWN
spec = importlib.util.spec_from_file_location('lib_colours', os.path.join(LIB, 'colours.py'))   # the loop lanes' rules
C = importlib.util.module_from_spec(spec); spec.loader.exec_module(C)
stats, REGIONS = C.stats, C.REGIONS
args = workdir.positional(__doc__, 1)
seq = args[0]
stills = args[1:] or ['drawn-standing.png', 'drawn-walking.png']
d = workdir.need(os.path.join(W, seq), f'sequence {seq}')
meta = json.load(open(workdir.need(os.path.join(d, 'build.json'), f'{seq}/build.json (run assemble.py)')))
fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
per = [stats(np.asarray(Image.open(os.path.join(d, f)).convert('RGBA'))) for f in fs]
r3 = lambda xs: [round(float(x), 3) for x in xs]
res = {'stills': {s: {k: (r3(v[:3]) if v else None) for k, v in stats(np.asarray(Image.open(os.path.join(REPO, s)).convert('RGBA'))).items()} for s in stills}}
for sg in meta['segments'] + [{'name': 'all', 'range': [0, len(fs) - 1]}]:
    a, b = sg['range']
    out = {}
    for k in REGIONS:
        vals = np.array([p[k][:3] for p in per[a:b + 1] if p[k]])
        if len(vals):
            vals[:, 0] = np.where(vals[:, 0] > 180, vals[:, 0] - 360, vals[:, 0])  # scarf hue round 0 deg
        out[k] = {'mean': r3(vals.mean(0)), 'spread': r3(vals.std(0))} if len(vals) else None
    res[sg['name']] = out
json.dump(res, open(os.path.join(W, 'preview', f'{seq}-colours.json'), 'w'), indent=1)
for k, v in res.items():
    print(k, json.dumps({r: (x['mean'] if isinstance(x, dict) and 'mean' in x else x) for r, x in v.items()}))
