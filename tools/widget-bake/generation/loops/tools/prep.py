"""Build the video models' input stills: each drawing at high resolution on the flat blue key, on a 3:4 canvas.

walk: the illustrator's 20 original parts composed at 1 px a figure unit (PSD pixels), in her layer order, colour brought
      to the shipped drawn-walking.png with bake/tools/brighten_walk.py's transform (same maths, imported).
stand: bake/matte/standing.png (the Seedream 2K matte, 0.9375 px a unit) which drawn-standing.png was scaled from.
seated: bake/matte/seated-v2.png (same framing).
Writes W/prep/<name>-in.png (RGBA, the figure at S px/unit on its own) and W/prep/<name>-key.jpg (on blue, 960x1280) and
W/prep/prep.json (scale and where figure space's origin lands on the key canvas).
"""
import json, os, sys
import numpy as np
from PIL import Image

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCR = os.path.dirname(W)
REPO = '/home/user/Longroad'
ART = os.path.join(REPO, 'examples/character-parts-lab/art')
KEY = (8, 60, 250)
CW, CH = 960, 1280
S = 0.72  # px a figure unit on the key canvas


def brighten(im):
    a = np.asarray(im.convert('RGBA')).astype(np.float64) / 255
    rgb = a[..., :3]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    v = mx
    s = np.where(mx > 0, d / np.maximum(mx, 1e-9), 0)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    m = d > 1e-9
    dd = np.where(m, d, 1)
    h = np.where(mx == r, ((g - b) / dd) % 6, np.where(mx == g, (b - r) / dd + 2, (r - g) / dd + 4))
    h = np.where(m, h * 60.0, 0.0)
    yellow = (h >= 25) & (h <= 60)
    h2 = np.where(yellow, np.minimum(h + 4, 60), h)
    s2 = np.clip(s * np.where(yellow, 1.12, 1.25), 0, 1)
    v2 = np.clip(v * 1.05, 0, 1)
    hh = (h2 / 60.0) % 6
    i = np.floor(hh).astype(int) % 6
    f = hh - np.floor(hh)
    p, q, t = v2 * (1 - s2), v2 * (1 - f * s2), v2 * (1 - (1 - f) * s2)
    R = np.choose(i, [v2, q, p, p, t, v2]); G = np.choose(i, [t, v2, v2, q, p, p]); B = np.choose(i, [p, p, t, v2, v2, q])
    out = np.dstack([R, G, B, a[..., 3]])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA')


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
    full = Image.new('RGBA', (CW, CH), (0, 0, 0, 0)); full.alpha_composite(sm, (left, top))
    full.save(os.path.join(W, 'prep', f'{name}-in.png'))
    return {'pxPerUnit': S, 'originPx': [round(left + ox, 2), round(top + oy, 2)], 'box': [left, top, left + sm.width, top + sm.height],
            'canvas': [CW, CH]}


if __name__ == '__main__':
    info = {}
    im, ppu, org = walk_hi()
    info['walk'] = place('walk', im, ppu, org)
    im, ppu, org = from_matte(os.path.join(SCR, 'bake/matte/standing.png'), 1020.8)
    info['stand'] = place('stand', im, ppu, org)
    im, ppu, org = from_matte(os.path.join(SCR, 'bake/matte/seated-v2.png'), 1020.8)
    info['seated'] = place('seated', im, ppu, org)
    json.dump(info, open(os.path.join(W, 'prep', 'prep.json'), 'w'), indent=1)
    print(json.dumps(info, indent=1))
