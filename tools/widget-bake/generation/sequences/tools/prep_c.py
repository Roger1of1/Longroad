"""Veo input for sequence C (seated): the seated still's 2K matte (bake/matte/seated-v2.png, 0.9375 px a unit, origin
(1020.81, 1585.0), loops2/prep/stills.json) at 0.62 px a figure unit on the flat blue key, 1280 x 720 (16:9), origin at
(660, 700): smaller than the other inputs (0.72) to leave head room for arms raised over the head while sitting.
Writes W/prep/seated-low-key.jpg/.png, -in.png and adds 'seated-low' to W/prep/prep.json."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402
pm = L.load_pm(os.path.join(L.SCR, 'bake', 'matte', 'seated-v2.png'))
o = np.array([660.0, 700.0])
out = L.place(pm, 0.9375, np.array([1020.81, 1585.0]), o, scale_to=0.62, size=(1280, 720))
P = lambda n: os.path.join(L.W, 'prep', n)
im = L.on_key(out); im.save(P('seated-low-key.jpg'), quality=95); im.save(P('seated-low-key.png')); L.save_pm(out, P('seated-low-in.png'))
info = json.load(open(P('prep.json')))
ys, xs = np.where(out[..., 3] > 0.03)
info['seated-low'] = dict(originPx=[660.0, 700.0], pxPerUnit=0.62, box=[int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1],
                          source='bake/matte/seated-v2.png at 0.62 (head room), 1280 x 720')
json.dump(info, open(P('prep.json'), 'w'), indent=1)
print(info['seated-low'])
