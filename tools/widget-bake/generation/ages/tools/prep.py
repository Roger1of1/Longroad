"""The ages lane's inputs: each key pose on the flat blue key, at the lane's scale, on a canvas exactly Veo's output size.

    prep.py --work DIR RENDER.png NAME [--ppu P] [--aspect 9:16|16:9]

RENDER.png: a pose drawn by keyposes.js (transparent, 1.5 px a figure unit, the ground at row 2300) or a still matted from a
generated image (then pass --src-ppu and --src-ground). The pose is scaled to P px a figure unit (default 0.62 for the
grown-up, 0.70 for the older man: about 900 and 850 px tall on a 1280 px canvas), its paint box centred horizontally, its
ground row put at 86 % of the canvas height (as the November loops), on the key (8, 60, 250). Writes W/prep/NAME-key.png
(and NAME-in.png, the figure alone on transparency, which the loop builders read) and records the placement in W/prep/prep.json, with
originPx: figure space's origin (the hip, from keyposes.js's RENDER.json, over the ground row). Exit codes: 0 done, 1 an input is missing, 2 usage.
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402

KEY = (8, 60, 250)
W = workdir.init('ages')
PPU = {'middle': 0.62, 'old': 0.70}


def flag(name, default):
    v = workdir._take(name)
    return type(default)(v) if v is not None else default


def main():
    ppu_arg = flag('--ppu', 0.0)
    aspect = flag('--aspect', '9:16')
    src_ppu = flag('--src-ppu', 1.5)
    src_ground = flag('--src-ground', 2300.0)
    src, name = workdir.positional(__doc__, 2, 2)
    side = os.path.splitext(src)[0] + '.json'
    hip = json.load(open(side)).get('hipPx') if os.path.exists(side) else None
    workdir.need(src, 'the pose image')
    ppu = ppu_arg or PPU.get(name.split('-')[0], 0.62)
    cw, ch = (720, 1280) if aspect == '9:16' else (1280, 720)
    ground = round(ch * 0.86)
    im = Image.open(src).convert('RGBA')
    box = im.getbbox()
    k = ppu / src_ppu
    fig = im.crop(box)
    fig = fig.resize((max(1, round(fig.width * k)), max(1, round(fig.height * k))), Image.LANCZOS)
    x = round((cw - fig.width) / 2)
    y = round(ground - (src_ground - box[1]) * k)
    if y < 8 or x < 8 or x + fig.width > cw - 8:
        workdir.fail(f'{name}: at {ppu} px a unit the pose does not fit the {cw} x {ch} canvas (top {y}, left {x}); lower --ppu')
    canvas = Image.new('RGBA', (cw, ch), KEY + (255,))
    canvas.alpha_composite(fig, (x, y))
    os.makedirs(os.path.join(W, 'prep'), exist_ok=True)
    out = os.path.join(W, 'prep', f'{name}-key.png')
    canvas.convert('RGB').save(out)
    still = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
    still.alpha_composite(fig, (x, y))
    still.save(os.path.join(W, 'prep', f'{name}-in.png'))   # the figure alone, transparent: what the loop builders read
    rec_path = os.path.join(W, 'prep', 'prep.json')
    rec = json.load(open(rec_path)) if os.path.exists(rec_path) else {}
    rec[name] = {'source': os.path.basename(src), 'pxPerUnit': ppu, 'canvas': [cw, ch], 'groundRow': ground,
                 'paintBox': [x, y, x + fig.width, y + fig.height],
                 'originPx': [round(x + ((hip if hip is not None else (box[0] + box[2]) / 2) - box[0]) * k, 2), ground],
                 'originFrom': 'the rig hip' if hip is not None else 'the paint box centre'}
    json.dump(rec, open(rec_path, 'w'), indent=1)
    print(name, out, f'{fig.width} x {fig.height} px at ({x}, {y}), ground row {ground}')


if __name__ == '__main__':
    main()
