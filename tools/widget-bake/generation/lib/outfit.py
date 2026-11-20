"""The outfit configuration (tools/widget-bake/generation/outfits/*.json): what the scripts assume about the figure's colours.

November 2026's scripts had the yellow coat and the blue key written into them: the coat's hue range placed and measured the
frames, and the clean-up pulled every pixel's blue down to its red or green, because the figure had no blue and the key was
blue. A coat of another colour would not be found, and blue or purple paint would be greyed without a word. Those numbers
now live in one file per outfit, and the checks below stop a run whose outfit and key do not fit together.
"""
import json
import os

import numpy as np

import workdir

DEFAULT = os.path.join(workdir.GEN, 'outfits', 'child-yellow-coat.json')
KEYS = {'blue': 2, 'green': 1}   # the key's strongest channel; matte.py keys blue and green backgrounds only

_cache = {}


def load(path=None):
    path = path or workdir.outfit_path() or DEFAULT
    if path in _cache:
        return _cache[path]
    if not os.path.exists(path):
        workdir.fail(f'outfit configuration not found: {path}')
    try:
        cfg = json.load(open(path))
    except ValueError as e:
        workdir.fail(f'outfit configuration {path} is not valid JSON: {e}')
    for k in ('name', 'key', 'anchor', 'regions'):
        if k not in cfg:
            workdir.fail(f'outfit configuration {path} has no "{k}"')
    bg = cfg['key'].get('background')
    if bg not in KEYS:
        workdir.fail(f'outfit {cfg["name"]}: key background "{bg}" is not one matte.py can key (blue or green)')
    rgb = cfg['key'].get('rgb')
    if not (isinstance(rgb, list) and len(rgb) == 3 and int(np.argmax(rgb)) == KEYS[bg]):
        workdir.fail(f'outfit {cfg["name"]}: key rgb {rgb} is not a {bg} (its strongest channel must be the key channel)')
    cfg['_path'] = path
    _cache[path] = cfg
    return cfg


def key_rgb(cfg=None):
    return tuple(int(v) for v in (cfg or load())['key']['rgb'])


def key_background(cfg=None):
    return (cfg or load())['key']['background']


def hsv(rgb):
    """Hue (degrees), saturation and value of float RGB in 0..1."""
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    dd = np.maximum(d, 1e-6)
    h = np.where(mx == r, ((g - b) / dd) % 6, np.where(mx == g, (b - r) / dd + 2, (r - g) / dd + 4)) * 60
    s = d / np.maximum(mx, 1e-6)
    return h, s, mx


def anchor_mask(rgb, opaque, cfg=None):
    """Pixels of the anchor garment (the coat): `rgb` float 0..1 (straight, not premultiplied), `opaque` a boolean mask."""
    a = (cfg or load())['anchor']
    h, s, v = hsv(rgb)
    lo, hi = a['hue']
    return opaque & (h > lo) & (h < hi) & (s > a['minSaturation']) & (v > a['minValue'])


def anchor_centroid(pm, cfg=None, what='frame'):
    """Centroid (x, y) of the anchor garment in a premultiplied RGBA frame; exits 1 when too few pixels are found (the
    outfit's anchor hue range does not match the clip)."""
    cfg = cfg or load()
    al = pm[..., 3]
    rgb = np.where(al[..., None] > 1e-3, pm[..., :3] / np.maximum(al[..., None], 1e-3), 0)
    m = anchor_mask(rgb, al > 0.8, cfg)
    ys, xs = np.where(m)
    if len(xs) < cfg['anchor'].get('minPixels', 200):
        workdir.fail(f'{what}: only {len(xs)} pixels of the anchor garment (hue {cfg["anchor"]["hue"]}) found; the outfit '
                     f'"{cfg["name"]}" ({cfg["_path"]}) does not describe this clip')
    return np.array([xs.mean(), ys.mean()])


def _between(x, lo, hi, top):
    """lo < x < hi, a lower bound of 0 and an upper bound of `top` left open, as the November rules had them."""
    m = np.ones(x.shape, bool)
    if lo > 0:
        m &= x > lo
    if hi < top:
        m &= x < hi
    return m


def region_masks(rgba8, cfg=None):
    """Per configured region, the mask of opaque (alpha > 240) pixels in it, for the colour checks. A region's hue is a list
    of ranges (the scarf's red wraps round 0 degrees)."""
    cfg = cfg or load()
    h, s, v = hsv(rgba8[..., :3].astype(np.float32) / 255)
    opaque = rgba8[..., 3] > 240
    out = {}
    for name, r in cfg['regions'].items():
        hm = np.zeros(h.shape, bool)
        for lo, hi in r['hue']:
            hm |= _between(h, lo, hi, 360)
        out[name] = opaque & hm & _between(s, *r['saturation'], 1) & _between(v, *r['value'], 1)
    return out


def despill(pm, cfg=None):
    """Premultiplied RGBA: no colour may carry more of the key's channel than the larger of the other two (a key-coloured
    cast is the key showing through a motion-blurred edge). Right only when the outfit has no key-coloured paint, which
    check_palette() makes sure of before anything is sent to a model."""
    c = KEYS[key_background(cfg)]
    others = [i for i in range(3) if i != c]
    pm = pm.copy()
    pm[..., c] = np.minimum(pm[..., c], np.maximum(pm[..., others[0]], pm[..., others[1]]))
    return pm


def check_palette(rgba8, what, cfg=None):
    """Exit 1 when more than key.maxKeyColouredShare of the figure's opaque paint is key-coloured (its key channel above
    both others by more than 8 levels): despill() would grey that paint, and the matte would cut it. Use the other key."""
    cfg = cfg or load()
    c = KEYS[key_background(cfg)]
    others = [i for i in range(3) if i != c]
    px = rgba8[rgba8[..., 3] > 200].astype(np.int16)
    if len(px) == 0:
        workdir.fail(f'{what}: no opaque paint')
    keyish = px[:, c] > np.maximum(px[:, others[0]], px[:, others[1]]) + 8
    share = float(keyish.mean())
    limit = cfg['key'].get('maxKeyColouredShare', 0.005)
    if share > limit:
        other = 'green' if key_background(cfg) == 'blue' else 'blue'
        workdir.fail(f'{what}: {share:.1%} of the paint is {key_background(cfg)} (limit {limit:.1%}); on a '
                     f'{key_background(cfg)} key it would be cut or greyed. Use a {other} key for this outfit '
                     f'(key.background and key.rgb in {cfg["_path"]})')
    return share


def phrase(text, cfg=None):
    """A prompt written for the yellow-coat child, adapted to the outfit: each promptPhrases entry (the November wording ->
    this outfit's) replaced. Exits 1 when the prompt still names a key colour that is not this outfit's key."""
    cfg = cfg or load()
    for old, new in (cfg.get('promptPhrases') or {}).items():
        text = text.replace(old, new)
    word = cfg['key'].get('word', key_background(cfg))
    for other in KEYS:
        if other != key_background(cfg) and f'flat {other} background' in text:
            workdir.fail(f'prompt names a flat {other} background but the outfit keys on {word}: add a promptPhrases entry')
    return text


def colour_match(im, cfg=None):
    """The outfit's walkColourMatch applied to a PIL image (none: the picture unchanged). For the November child: Roger's
    choice of 17 November 2026 for her walking painting (value x1.05; yellows turned 4 degrees towards yellow, saturation
    x1.12; every other hue saturation x1.25)."""
    from PIL import Image
    cm = (cfg or load()).get('walkColourMatch')
    if not cm:
        return im.convert('RGBA')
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
    lo, hi = cm['yellowHue']
    yellow = (h >= lo) & (h <= hi)
    h2 = np.where(yellow, np.minimum(h + cm['yellowTurn'], hi), h)
    s2 = np.clip(s * np.where(yellow, cm['yellowSaturationGain'], cm['otherSaturationGain']), 0, 1)
    v2 = np.clip(v * cm['valueGain'], 0, 1)
    hh = (h2 / 60.0) % 6
    i = np.floor(hh).astype(int) % 6
    f = hh - np.floor(hh)
    p, q, t = v2 * (1 - s2), v2 * (1 - f * s2), v2 * (1 - (1 - f) * s2)
    R = np.choose(i, [v2, q, p, p, t, v2]); G = np.choose(i, [t, v2, v2, q, p, p]); B = np.choose(i, [p, p, t, v2, v2, q])
    out = np.dstack([R, G, B, a[..., 3]])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA')
