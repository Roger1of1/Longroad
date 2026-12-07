"""Reproduce each shipped still from its 2K matte with bake/tools/make_asset.py's maths; report the match and the matte's origin.

    verify_stills.py --work DIR      (reads DIR/bake/matte/, writes DIR/loops2/prep/stills.json)
Exit codes: 0 done, 1 an input is missing, 2 usage."""
import json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('loops2')
STILLS = workdir.lane_dir('stills')
REPO = workdir.DRAWN
workdir.positional(__doc__, 0, 0)
fig = json.load(open(os.path.join(REPO, 'drawn-figure.json')))['drawings']
MAP = {'standYawn': ('standingYawn', 'standing-yawn-v2.png'), 'seated': ('seated', 'seated-v2.png'),
       'seatedYawn': ('seatedYawn', 'seated-yawn-v2.png'), 'knees': ('knees', 'knees.png')}
out = {}
for loop, (key, matte) in MAP.items():
    im = Image.open(workdir.need(os.path.join(STILLS, 'matte', matte), 'a 2K matte')).convert('RGBA')
    al = im.getchannel('A')
    x0, y0, x1, y1 = al.point(lambda v: 255 if v > 8 else 0).getbbox()
    m = 6; box = (max(0, x0 - m), max(0, y0 - m), min(im.width, x1 + m), min(im.height, y1 + m))
    ship = Image.open(os.path.join(REPO, fig[key]['file'])).convert('RGBA')
    best = None
    for ppu in (0.9375,):
        s = 0.48 / ppu
        crop = im.crop(box)
        r = crop.resize((max(1, round(crop.width * s)), max(1, round(crop.height * s))), Image.LANCZOS)
        same = r.size == ship.size
        diff = float(np.abs(np.asarray(r, np.int16) - np.asarray(ship, np.int16)).mean()) if same else None
        ox = fig[key]['originPx'][0] / s + box[0]; oy = fig[key]['originPx'][1] / s + box[1]
        best = {'matte': matte, 'size2k': im.size, 'box': box, 'resized': r.size, 'ship': ship.size, 'meanAbsDiff': diff,
                'originMatte': [round(ox, 2), round(oy, 2)], 'y1': y1}
    out[loop] = best
    print(loop, best)
os.makedirs(os.path.join(W, 'prep'), exist_ok=True)
json.dump(out, open(os.path.join(W, 'prep', 'stills.json'), 'w'), indent=1)
