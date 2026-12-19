"""Build the video models' input stills: each drawing at high resolution on the flat blue key, on a 3:4 canvas.

    prep.py --work DIR

walk: the illustrator's 20 original parts composed at 1 px a figure unit (PSD pixels), in her layer order, colour brought
      to the shipped drawn-walking.png with the outfit's walkColourMatch (17 November: bake/tools/brighten_walk.py's maths).
stand: bake/matte/standing.png (the Seedream 2K matte, 0.9375 px a unit) which drawn-standing.png was scaled from.
seated: bake/matte/seated-v2.png (same framing).
Writes W/prep/<name>-in.png (RGBA, the figure at S px/unit on its own) and W/prep/<name>-key.jpg (on blue, 960x1280) and
W/prep/prep.json (scale and where figure space's origin lands on the key canvas), and for walk and stand the Veo inputs
W/prep/<name>-key916.jpg (the key's centre 720 x 1280). The key colour is the outfit's; each still
is checked for key-coloured paint first (outfit.check_palette). Exit codes: 0 done, 1 an input is missing or a still has
key-coloured paint, 2 usage.
"""
import json, os, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import outfit  # noqa: E402

W = workdir.init('loops')
STILLS = workdir.lane_dir('stills')     # the stills lane's 2K mattes: bake/matte/
ART = workdir.ART
KEY = outfit.key_rgb()
CW, CH = 960, 1280
S = 0.72  # px a figure unit on the key canvas
VEO_916 = ('walk', 'stand')   # the inputs Veo 3.1 was given (walk-v2, stand-v2)


brighten = outfit.colour_match   # the outfit's walkColourMatch (17 November: bake/tools/brighten_walk.py)


def walk_hi():
    table = json.load(open(os.path.join(ART, 'parts.json')))
    names = sorted(table['parts'], key=lambda n: table['parts'][n]['layerIndex'])
    layer = Image.new('RGBA', tuple(table['canvas']), (0, 0, 0, 0))
    for n in names:
        box = table['parts'][n]['bbox']
        layer.alpha_composite(Image.open(os.path.join(ART, 'original', n + '.png')).convert('RGBA'), (box[0], box[1]))
    hip = json.load(open(os.path.join(ART, 'landmarks.json')))['hip']
    # figure space origin: hip x, ground y = 1456 (bottom of the lowest opaque row), 1 px a unit
    return brighten(layer), 1.0, (hip[0], 1456.0)


def from_matte(path, origin_x):
    im = Image.open(path).convert('RGBA')
    al = np.asarray(im.getchannel('A'))
    rows = np.where((al > 8).any(1))[0]
    return im, 0.9375, (origin_x, rows[-1] + 1.0)


def place(name, im, ppu, origin, cx_frac=0.5, ground_frac=0.86):
    outfit.check_palette(np.asarray(im.convert('RGBA')), f'the {name} still')
    s = S / ppu
    bb = im.getbbox()
    crop = im.crop(bb)
    sm = crop.resize((round(crop.width * s), round(crop.height * s)), Image.LANCZOS)
    ox, oy = (origin[0] - bb[0]) * s, (origin[1] - bb[1]) * s  # origin within sm
    # horizontal: centre the ink box; vertical: ground at ground_frac
    left = round(CW * cx_frac - sm.width / 2)
    top = round(CH * ground_frac - oy)
    canvas = Image.new('RGBA', (CW, CH), KEY + (255,))
    canvas.alpha_composite(sm, (left, top))
    os.makedirs(os.path.join(W, 'prep'), exist_ok=True)
    canvas.convert('RGB').save(os.path.join(W, 'prep', f'{name}-key.jpg'), quality=95)
    canvas.convert('RGB').save(os.path.join(W, 'prep', f'{name}-key.png'))
    if name in VEO_916:
        # Veo takes 9:16 only: the 3:4 key's centre 720 x 1280 (done by hand on 18 November; these lines give the same bytes)
        k916 = canvas.convert('RGB').crop(((CW - 720) // 2, 0, (CW + 720) // 2, CH))
        k916.save(os.path.join(W, 'prep', f'{name}-key916.jpg'), quality=95)
        k916.save(os.path.join(W, 'prep', f'{name}-key916.png'))
    full = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); full.alpha_composite(sm, (left, top))
    full.save(os.path.join(W, 'prep', f'{name}-in.png'))
    return {'pxPerUnit': S, 'originPx': [round(left + ox, 2), round(top + oy, 2)], 'box': [left, top, left + sm.width, top + sm.height],
            'canvas': [CW, CH]}


if __name__ == '__main__':
    workdir.positional(__doc__, 0, 0)
    for p in (os.path.join(STILLS, 'matte', 'standing.png'), os.path.join(STILLS, 'matte', 'seated-v2.png'),
              os.path.join(ART, 'parts.json')):
        workdir.need(p, 'a prep input')
    info = {}
    im, ppu, org = walk_hi()
    info['walk'] = place('walk', im, ppu, org)
    im, ppu, org = from_matte(os.path.join(STILLS, 'matte', 'standing.png'), 1020.8)
    info['stand'] = place('stand', im, ppu, org)
    im, ppu, org = from_matte(os.path.join(STILLS, 'matte', 'seated-v2.png'), 1020.8)
    info['seated'] = place('seated', im, ppu, org)
    json.dump(info, open(os.path.join(W, 'prep', 'prep.json'), 'w'), indent=1)
    print(json.dumps(info, indent=1))
