"""Veo input for sequence C (seated): the seated still's 2K matte (bake/matte/seated-v2.png, 0.9375 px a unit, origin
(1020.81, 1585.0), loops2/prep/stills.json) at 0.62 px a figure unit on the flat blue key, 1280 x 720 (16:9), origin at
(660, 700): smaller than the other inputs (0.72) to leave head room for arms raised over the head while sitting.
Writes W/prep/seated-low-key.jpg/.png, -in.png and adds 'seated-low' to W/prep/prep.json.

    prep_c.py --work DIR        (after prep.py)
Exit codes: 0 done, 1 an input is missing or a check failed, 2 usage."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import seqlib as L  # noqa: E402
L.workdir.positional(__doc__, 0, 0)
pm = L.load_pm(L.workdir.need(os.path.join(L.STILLS, 'matte', 'seated-v2.png'), "the seated still's 2K matte"))
L.outfit.check_palette(L.to_rgba8(pm), 'the seated still')
o = np.array([660.0, 700.0])
out = L.place(pm, 0.9375, np.array([1020.81, 1585.0]), o, scale_to=0.62, size=(1280, 720))
P = lambda n: os.path.join(L.W, 'prep', n)
im = L.on_key(out); im.save(P('seated-low-key.jpg'), quality=95); im.save(P('seated-low-key.png')); L.save_pm(out, P('seated-low-in.png'))
info = json.load(open(L.workdir.need(P('prep.json'), 'prep/prep.json (run prep.py first)')))
ys, xs = np.where(out[..., 3] > 0.03)
info['seated-low'] = dict(originPx=[660.0, 700.0], pxPerUnit=0.62, box=[int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1],
                          source='bake/matte/seated-v2.png at 0.62 (head room), 1280 x 720')
json.dump(info, open(P('prep.json'), 'w'), indent=1)
print(info['seated-low'])
