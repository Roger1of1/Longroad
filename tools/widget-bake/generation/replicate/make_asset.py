"""Crop a matted still, scale it to the widget's resolution and record where figure space's origin falls.

make_asset.py IN.png OUT.png --px-per-unit P --origin-x X [--ground-y Y]   (X, Y in IN's pixels; Y default: lowest opaque row)
Prints a JSON fragment: {"file", "pxPerUnit", "originPx"} for OUT. Paths, no work folder.
The 17 November stills lane's last step, copied from its scratch folder (bake/tools/): the shipped stills were made with it
from the 2K mattes (bake/matte/: standing.png, knees.png, seated-v2.png, seated-yawn-v2.png, standing-yawn-v2.png at
--px-per-unit 0.9375 --origin-x 1020.8). With Pillow 13.0.0 (requirements.txt) it gives the shipped origins exactly, but
not the same bytes: the stills were made with Pillow 12.3.0 (PROVENANCE.md), whose Lanczos differs at the edges.
Exit codes: 0 done, 1 the input has no opaque pixel, 2 usage (argparse).
"""
import argparse, json, sys
from PIL import Image
TARGET = 0.48  # pixels per figure unit in the shipped PNGs (the standing child about 600 px tall)
ap = argparse.ArgumentParser(); ap.add_argument('inp'); ap.add_argument('out'); ap.add_argument('--px-per-unit', type=float, required=True)
ap.add_argument('--origin-x', type=float, required=True); ap.add_argument('--ground-y', type=float); ap.add_argument('--margin', type=int, default=6)
a = ap.parse_args()
im = Image.open(a.inp).convert('RGBA'); alpha = im.getchannel('A')
bbox = alpha.point(lambda v: 255 if v > 8 else 0).getbbox()
if bbox is None:
    print(f'make_asset.py: {a.inp} has no opaque pixel', file=sys.stderr); raise SystemExit(1)
x0, y0, x1, y1 = bbox
gy = a.ground_y if a.ground_y is not None else y1
m = a.margin
box = (max(0, x0 - m), max(0, y0 - m), min(im.width, x1 + m), min(im.height, y1 + m))
crop = im.crop(box)
s = TARGET / a.px_per_unit
out = crop.resize((max(1, round(crop.width * s)), max(1, round(crop.height * s))), Image.LANCZOS)
out.save(a.out, optimize=True)
print(json.dumps({'file': a.out.split('/')[-1], 'pxPerUnit': TARGET,
                  'originPx': [round((a.origin_x - box[0]) * s, 2), round((gy - box[1]) * s, 2)], 'size': out.size}))
