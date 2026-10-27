"""Build docs/specs/ui-mocks/yellow-pad/index.html (v2) from template.html.

    python3 build.py [--cache DIR]

Needs Pillow, numpy and fontTools (with brotli), and network access to fonts.googleapis.com for the two stand-in faces
(Inter for SF Pro in the status bar, Noto Sans SC for PingFang SC); downloads are cached in DIR (default: a temp folder).
Everything else comes from the repository: the watercolor art (Sources/SceneRendering/Resources), the inked icons
(docs/specs/ui-mocks/src/home/nb-paths.json), the pen (docs/specs/ui-mocks/src/home/strokes.py), the bundled faces
(Shared/Fonts) and the v1 render kept in ../png/v1. The output is one self-contained HTML file.

Started from ../home-clarity/src (D-UI-14's mock-ups): the same picture compositor, wash masks, pen marks and type.
v2 (Roger, 27 October 2026: "it should look like a real yellow notebook ... the white pieces as the visual centre of
gravity; the picture sunk into the yellow paper with a shadow; the UI is still too fragmented"): a pale pad, fewer and
larger off-white pieces lifted by soft two-layer shadows (deckle.py, depth.py), the picture in a recessed well, no
highlighter, Start focus as the pen-outlined button.
"""
import base64
import hashlib
import html as H
import io
import json
import os
import random
import re
import sys
import tempfile
import urllib.parse
import urllib.request

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', '..'))
sys.path.insert(0, HERE)
import deckle  # noqa: E402
import depth  # noqa: E402
import edges  # noqa: E402
import marks as K  # noqa: E402
import picture  # noqa: E402

CACHE = os.path.join(tempfile.gettempdir(), 'longroad-yellow-pad')
if '--cache' in sys.argv:
    CACHE = sys.argv[sys.argv.index('--cache') + 1]
os.makedirs(CACHE, exist_ok=True)
ASSETS = os.path.join(HERE, '..', 'assets')
os.makedirs(ASSETS, exist_ok=True)

P = K.path
f = K.f

# ================================================================== tokens (one source: the CSS, the rules tab and the contrast table)

LIGHT = {
    'pad': '#FAF3D7',                         # pale warm cream-yellow: a real yellow notebook, not a highlighter
    'sheet': '#FBF5DE',                       # detail sheets: the pad one step lighter
    'piece': '#FFFDF8',                       # the white pieces (and the well's floor)
    'piece-fringe': '0.6',                    # the deckle's half-translucent fibre band
    'piece-contact-1': 'rgba(110,82,30,0.13)',  # contact shadow: the outline offset 0.6 pt down
    'piece-contact-2': 'rgba(110,82,30,0.06)',  # ... and 1.4 pt down
    'piece-ambient': 'rgba(125,95,40,0.17)',  # tint of the 9-slice ambient shadow (sigma 7 pt, 4 pt down, spread -2)
    'piece-lip': 'rgba(255,255,255,0)',       # dark only
    'well-floor': '#F3EFE4',                  # the well's floor: a shade below the pad, as a recess catches less light
    'well-shadow': 'rgba(96,70,28,0.5)',      # tint of the well's cast shadow mask (peak 0.77 -> 0.39)
    'well-lip': 'rgba(255,255,255,0.9)',      # tint of the lit lower-right lip
    'grid': 'rgba(111,127,166,0.085)',
    'ruled': 'rgba(105,130,178,0.2)',
    'margin': 'rgba(220,112,100,0.45)',
    'margin-sheet': 'rgba(220,112,100,0.32)',
    'ink': '#262C38', 'ink-2': '#525B6C', 'ink-3': '#646C7E', 'pen': '#34498A',
    'rule': '#E6E0CF', 'wash-band': '#E2E7F0', 'pencil': '#4C5466', 'pencil-l': 'rgba(82,91,108,0.5)',
    'pen-wash': 'rgba(52,73,138,0.07)', 'scrim': 'rgba(27,31,39,0.3)', 'rim': '#968A7E',
}
DARK = {
    'pad': '#28251D',                         # the night pad: warm dark olive-brown
    'sheet': '#2E2B22',
    'piece': '#36332A',                       # a little lighter than the pad
    'piece-fringe': '0.5',
    'piece-contact-1': 'rgba(0,0,0,0.34)',
    'piece-contact-2': 'rgba(0,0,0,0.16)',
    'piece-ambient': 'rgba(0,0,0,0.5)',       # sigma 10 pt, 6 pt down: darker and softer
    'piece-lip': 'rgba(255,240,210,0.08)',    # a faint lighter top edge instead of a highlight
    'well-floor': '#211E17',                  # below the night pad
    'well-shadow': 'rgba(0,0,0,0.72)',
    'well-lip': 'rgba(255,238,205,0.11)',
    'grid': 'rgba(240,222,160,0.05)',
    'ruled': 'rgba(240,222,160,0.08)',
    'margin': 'rgba(190,100,86,0.6)',
    'margin-sheet': 'rgba(190,100,86,0.45)',
    'ink': '#E7E6DF', 'ink-2': '#B2B0A6', 'ink-3': '#9A978C', 'pen': '#9FB0E2',
    'rule': '#4A463B', 'wash-band': '#4A4738', 'pencil': '#C9C5B8', 'pencil-l': 'rgba(201,197,184,0.45)',
    'pen-wash': 'rgba(159,176,226,0.12)', 'scrim': 'rgba(6,8,12,0.55)', 'rim': '#968A7E',
}
NOW = {'light': {'paper': '#F4F5F1', 'sheet': '#FAFAF7', 'ink-2': '#525B6C', 'ink-3': '#646C7E'},
       'dark': {'paper': '#1D222D', 'sheet': '#252B38', 'ink-2': '#A9AEB8', 'ink-3': '#9097A4'}}
V1 = {'pad': '#F5E8B2', 'patch': '#FAF9F4'}

# Geometry shared by the CSS and the rules (pt).
AMB = {'light': dict(dy=4.0, spread=-2.0), 'dark': dict(dy=6.0, spread=-2.0)}
CONTACT = ((0.6, 'piece-contact-1'), (1.4, 'piece-contact-2'))


def css_vars(t):
    return ';'.join('--%s:%s' % (k, v) for k, v in t.items())


# ================================================================== contrast (WCAG 2.x relative luminance)


def rgb(c):
    if c.startswith('#'):
        return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5)), 1.0
    v = [float(x) for x in re.findall(r'[\d.]+', c)]
    return tuple(int(x) for x in v[:3]), v[3]


def over(top, base):
    (r, g, b), a = rgb(top) if isinstance(top, str) else top
    (R, G, B), _ = rgb(base) if isinstance(base, str) else base
    return ((r * a + R * (1 - a), g * a + G * (1 - a), b * a + B * (1 - a)), 1.0)


def scale_alpha(c, k):
    (r, g, b), a = rgb(c)
    return ((r, g, b), a * k)


def lum(c):
    (r, g, b), _ = rgb(c) if isinstance(c, str) else c

    def ch(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def ratio(a, b):
    la, lb = lum(a), lum(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def contrast_rows():
    rows = []
    for theme, t in (('light', LIGHT), ('dark', DARK)):
        grid_line = over(t['grid'], t['pad'])
        # Text that can sit in a piece's ambient shadow on the pad (the margin's "Today", Notes icons): the shadow's
        # strongest visible value just outside a piece edge is about half its tint.
        shaded_pad = over(scale_alpha(t['piece-ambient'], 0.5), t['pad'])
        cases = [
            ('Date, “Today”, stamps (ink-2) on the pad', 'ink-2', t['pad'], 4.5),
            ('ink-2 where a grid line crosses', 'ink-2', grid_line, 4.5),
            ('ink-2 in a piece’s shadow on the pad', 'ink-2', shaded_pad, 4.5),
            ('Headings (ink) on the pad', 'ink', t['pad'], 4.5),
            ('Pen blue on the pad (links)', 'pen', t['pad'], 4.5),
            ('ink-2 on the sheet', 'ink-2', t['sheet'], 4.5),
            ('Verdict, titles, values (ink) on a piece', 'ink', t['piece'], 4.5),
            ('Summary, captions, labels (ink-2) on a piece', 'ink-2', t['piece'], 4.5),
            ('Notes ›, Start focus, links (pen) on a piece', 'pen', t['piece'], 4.5),
            ('ink-3 on a piece (drawn marks only, not text)', 'ink-3', t['piece'], 3.0),
            ('Start focus outline (pen) on its piece (non-text)', 'pen', t['piece'], 3.0),
            ('A piece against the pad (colour alone)', 'piece', t['pad'], None),
        ]
        for label, fg, bg, need in cases:
            rows.append((theme, label, ratio(t[fg], bg), need))
    return rows


CONTRAST = contrast_rows()


def contrast_html():
    out = ['<table class="ct"><thead><tr><th>Pair</th><th>Light</th><th>Dark</th></tr></thead><tbody>']
    by = {}
    for theme, label, r, need in CONTRAST:
        by.setdefault(label, {})[theme] = (r, need)
    for label, d in by.items():
        cells = []
        for theme in ('light', 'dark'):
            r, need = d[theme]
            if need is None:
                cells.append('<td>%.2f:1 <small>depth, not colour</small></td>' % r)
            else:
                ok = r >= need
                cells.append('<td class="%s">%.1f:1 <small>%s</small></td>' % ('ok' if ok else 'no', r,
                             ('passes %g' % need) if ok else ('below %g' % need)))
        out.append('<tr><th scope="row">%s</th>%s</tr>' % (H.escape(label), ''.join(cells)))
    out.append('</tbody></table>')
    return ''.join(out)


# ================================================================== pictures, masks and depth layers


def jpeg_uri(img, q=88):
    b = io.BytesIO()
    img.save(b, 'JPEG', quality=q, optimize=True, progressive=True)
    return 'data:image/jpeg;base64,' + base64.b64encode(b.getvalue()).decode()


def png_uri(img):
    b = io.BytesIO()
    img.save(b, 'PNG', optimize=True)
    return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()


# The well is the app's picture frame, 386 x 428 pt, with the scene laid out 22 pt from the top and 16 pt from the
# other sides (HomePicture.sceneInsets). The painting keeps its wash edge and rim (the P1 masks) inside it.
WELL_BOX = (8, 100, 386, 428)
PICS = {theme: jpeg_uri(picture.compose(386, 428, dark=theme == 'dark', layout=(16, 22, 354, 390)), 86)
        for theme in ('light', 'dark')}
_edge, _rim = edges.masks(772, 856, 'ltrb', inset=18, amp=(16.0, 4.0, 0.4), rim_a=0.6, seed=3)
MASK_EDGE = png_uri(edges.alpha_png(_edge))
MASK_RIM = png_uri(edges.alpha_png(_rim))

# Deckle tables and depth layers, also written to ../assets for the app.
DECKLE = deckle.write(os.path.join(ASSETS, 'deckle-profiles.json'))
DECKLE_JSON = json.dumps(DECKLE, separators=(',', ':'))
DEPTH = depth.write_all(ASSETS)


def asset(name):
    return Image.open(os.path.join(ASSETS, name)).convert('RGBA')


def tinted(name, colour):
    """An alpha mask from ../assets tinted with a token colour (the app does this with .renderingMode(.template))."""
    a = np.asarray(asset(name))[:, :, 3].astype(np.float32) / 255
    (r, g, b), k = rgb(colour)
    im = Image.new('RGBA', (a.shape[1], a.shape[0]), (r, g, b, 0))
    im.putalpha(Image.fromarray((a * k * 255).round().astype(np.uint8), 'L'))
    return png_uri(im)


AMB_URI = {t: tinted('piece-ambient-%s@2x.png' % t, (LIGHT if t == 'light' else DARK)['piece-ambient']) for t in ('light', 'dark')}
WELL_MASKS = {(k, t): png_uri(asset('well-%s-%s@2x.png' % (k, t))) for k in ('shadow', 'lip') for t in ('light', 'dark')}


def ambient_css(theme):
    """The 9-slice ambient shadow as CSS border-image: the same slices the app's resizable(capInsets:) would use."""
    d = DEPTH['ambient-' + theme]
    a = AMB[theme]
    m, cap = d['margin_pt'], d['cap_pt']
    inset = -a['spread'] - m                       # the element is the piece's box, shrunk by the spread, grown by the blur
    sel = '.screen.%s .amb' % theme if theme == 'dark' else '.screen .amb'
    return ('%s{left:%gpx;right:%gpx;top:%gpx;bottom:%gpx;border-width:%gpx;border-style:solid;border-color:transparent;'
            'border-image:url(%s) %d fill / %gpx stretch}'
            % (sel, inset, inset, inset + a['dy'], inset - a['dy'], cap, AMB_URI[theme], round(cap * 2), cap))


WELL_CSS = ''.join(
    '%s .well .sh{-webkit-mask-image:url(%s);mask-image:url(%s)}%s .well .lp{-webkit-mask-image:url(%s);mask-image:url(%s)}'
    % ('.screen.%s' % t, WELL_MASKS[('shadow', t)], WELL_MASKS[('shadow', t)], '.screen.%s' % t, WELL_MASKS[('lip', t)],
       WELL_MASKS[('lip', t)]) for t in ('light', 'dark'))
TOKENS_CSS = ('.screen{%s}\n.screen.dark{%s}\n%s\n%s\n%s'
              % (css_vars(LIGHT), css_vars(DARK), ambient_css('light'), ambient_css('dark'), WELL_CSS))


def file_uri(path, width, q=82):
    im = Image.open(path).convert('RGB')
    if width and im.width > width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    return jpeg_uri(im, q)


NOW_HOME = file_uri(os.path.join(ROOT, 'docs', 'ui-screenshots', 'home_en_light_default.png'), 400)
NOW_SLOPE = file_uri(os.path.join(ROOT, 'docs', 'ui-screenshots', 'detail-slope_en_light_default.png'), 400)
SKETCH_HOME = file_uri(os.path.join(HERE, '..', 'roger-sketch', 'home.jpg'), 0, 86)
SKETCH_SLOPE = file_uri(os.path.join(HERE, '..', 'roger-sketch', 'slope-detail.jpg'), 0, 86)
V1_HOME = file_uri(os.path.join(HERE, '..', 'png', 'v1', 'home-en-light.png'), 0, 90)

# ================================================================== icons, shared SVG filters

NB = json.load(open(os.path.join(ROOT, 'docs', 'specs', 'ui-mocks', 'src', 'home', 'nb-paths.json')))
defs = ''.join('<g id="i-%s">%s</g>' % (k, ''.join('<path d="%s"/>' % p for p in v)) for k, v in NB['icons'].items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, ''.join('<path d="%s"/>' % p for p in v))
                for k, v in NB['extra'].items() if k.startswith('tier-'))
FILTERS = '''<filter id="wc" x="-8%" y="-30%" width="116%" height="160%" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency="0.045" numOctaves="2" seed="7" result="warp"/>
<feDisplacementMap in="SourceGraphic" in2="warp" scale="5" xChannelSelector="R" yChannelSelector="G" result="shape"/>
<feTurbulence type="fractalNoise" baseFrequency="0.55" numOctaves="3" seed="3" result="grain"/>
<feColorMatrix in="grain" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -0.7 1.12" result="grainA"/>
<feComposite in="shape" in2="grainA" operator="in" result="body"/>
<feMorphology in="shape" operator="erode" radius="1.3" result="inner"/>
<feComposite in="shape" in2="inner" operator="out" result="rim"/>
<feGaussianBlur in="rim" stdDeviation="0.5" result="rimS"/>
<feMerge><feMergeNode in="body"/><feMergeNode in="rimS"/><feMergeNode in="rimS"/></feMerge>
</filter>
<filter id="pencil" x="-2%" y="-20%" width="104%" height="140%">
<feTurbulence type="fractalNoise" baseFrequency="1.1" numOctaves="1" seed="4" result="n"/>
<feColorMatrix in="n" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 -1.25 1.45" result="a"/>
<feComposite in="SourceGraphic" in2="a" operator="in"/>
</filter>'''
SPRITE = ('<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>%s%s</defs></svg>'
          % (defs, FILTERS))


def ic(name, cls=''):
    return '<svg class="ic %s" viewBox="0 0 32 32" aria-hidden="true" focusable="false"><use href="#i-%s"></use></svg>' % (cls, name)


def tier(name):
    return '<svg class="tg" viewBox="0 0 40 24" aria-hidden="true" focusable="false"><use href="#x-tier-%s"></use></svg>' % name


def note(x, y, s, lang, anchor='middle', rot=-3, size=None):
    """A margin note: handwriting in English; printed in pen blue (PingFang SC) in Chinese, which has no handwriting face."""
    if lang == 'en':
        return K.text(x, y, H.escape(s), 't-hand', anchor, rot, 'font-size:%spx' % size if size else '')
    return K.text(x, y - 1, H.escape(s), 't-zhnote', anchor, 0)


def band(x, y, w, h):
    """The usual-range band as built: a flat wash-band rectangle."""
    return '<rect class="band" x="%s" y="%s" width="%s" height="%s" rx="1.5"/>' % (f(x), f(y), f(w), f(h))


# ------------------------------------------------------------------ Notes sketches (164 x 56), as in D-UI-14 mock D

def sk_slope(lang):
    X = lambda v: 6 + (v - 35) / 27 * 150
    b = [band(X(41), 26, X(55) - X(41), 12)]
    b.append(P(K.hline(2, 32.4, 161, 31.6, 0.3, w=1.1, wmin=0.35, seed=5), 'pc-l'))
    b.append(P(K.sq_bracket(X(41), 22.5, 41.5, True, seed=6), 'pc'))
    b.append(P(K.sq_bracket(X(55), 22.5, 41.5, False, seed=7), 'pc'))
    b.append(P(K.hand_dot(X(46), 32, 3.9, seed=8), 'pn'))
    b.append(K.text(X(41), 53, '41', 't-mono', 'middle'))
    b.append(K.text(X(55), 53, '55', 't-mono', 'middle'))
    b.append(note(X(48.2), 16, 'Your usual' if lang == 'en' else '你的平常', lang, rot=-3))
    return K.svg(164, 56, ''.join(b), 'sk')


def sk_weather(lang):
    xb = 4 + 152 * 0.51
    b = [K.wash(4, 26, xb - 4, 11, 'w-clear', seed=11), K.wash(xb, 26, 158 - xb, 11, 'w-cloud', seed=12)]
    b.append(P(K.tick(4.6, 21, 42, w=1.5, seed=13), 'ik'))
    b.append(P(K.tick(xb, 23.5, 39.5, w=1.0, seed=14), 'pc'))
    b.append(K.text(3, 53, 'Now' if lang == 'en' else '此刻', 't-mono', 'start'))
    b.append(K.text(xb, 53, '12:55 PM' if lang == 'en' else '下午 12:55', 't-mono', 'middle'))
    b.append(note(124, 17, 'Then cloudy' if lang == 'en' else '之后转多云', lang, rot=-2))
    return K.svg(164, 56, ''.join(b), 'sk')


def sk_road(lang):
    xu, xp = 4 + 152 * 0.62, 4 + 152 * 0.86
    yat = lambda x: 37 - (x - 4) * 0.075
    pts = [(4 + i * (xu - 4) / 10, yat(4 + i * (xu - 4) / 10)) for i in range(11)]
    b = [P(K.wobbly(pts, w=2.1, wmin=1.0, seed=21, jitter=0.25), 'ik')]
    x, k = xu + 6, 0
    while x + 4 < xp - 3:
        b.append(P(K.hline(x, yat(x), x + 4.2, yat(x + 4.2), 0.0, w=1.3, wmin=0.5, seed=22 + k), 'pc'))
        x += 7.4
        k += 1
    b.append(P(K.open_dot(xp + 1, yat(xp + 1), 3.0, seed=30), 'pc'))
    b.append(P(K.hand_dot(xu, yat(xu), 3.9, seed=31), 'pn'))
    b.append(K.text(3, 54, 'Slept 7 h 20 min' if lang == 'en' else '睡了 7 小时 20 分', 't-ctx', 'start'))
    return K.svg(164, 56, ''.join(b), 'sk')


HATCH = K.svg(58, 28, ''.join(P(d, 'pc') for d in K.hatch_box(58, 28)), 'veil')

# ------------------------------------------------------------------ detail drawings (306 pt wide: a piece's text column)

DW = 306


def range_line(lang):
    X = lambda v: 10 + (v - 35) / 27 * (DW - 24)
    b = [band(X(41), 43, X(55) - X(41), 18)]
    b.append(P(K.hline(4, 52.4, DW - 4, 51.8, 0.4, w=1.2, wmin=0.35, seed=42), 'pc-l'))
    for i, v in enumerate(range(35, 63, 5)):
        b.append(P(K.tick(X(v), 48, 56, w=1.0, seed=43 + i), 'pc-l'))
    b.append(P(K.brace_h(X(41), X(55), 37, h=12, up=True, seed=50), 'pc'))
    b.append(P(K.hand_dot(X(46), 52, 4.6, seed=51), 'pn'))
    b.append(K.text(X(41), 79, '41', 't-mono', 'middle'))
    b.append(K.text(X(55), 79, '55', 't-mono', 'middle'))
    b.append(K.text(X(46), 79, '46', 't-mono-pen', 'middle'))
    b.append(note(X(48), 17, 'Your usual' if lang == 'en' else '你的平常范围', lang, rot=-2))
    lab = ('Your usual range is 41 to 55 milliseconds; the 7-night average, 46, is inside it' if lang == 'en'
           else '你的平常范围是 41 到 55 毫秒；7 晚均值 46 在范围内')
    return K.svg(DW, 86, ''.join(b), 'rangeline', ' role="img" aria-label="%s"' % lab)


def hrv_series():
    rng = random.Random(19)
    vals = [min(53.2, max(40.6, 46.6 + rng.gauss(0, 3.1))) for _ in range(35)]
    avg = [sum(vals[i - 6:i + 1]) / 7 for i in range(6, 35)]
    shift = 46.0 - avg[-1]
    return [v + shift for v in vals[7:]], [a + shift for a in avg[1:]]


def chart(lang):
    vals, avg = hrv_series()
    yv = lambda v: 196 - (v - 37) / 23 * 150
    xj = lambda j: 34 + j * ((DW - 66) / 27)
    b = [band(xj(0) - 4, yv(55), xj(27) - xj(0) + 8, yv(41) - yv(55))]
    b.append(P(K.hline(28, yv(37) + 1, DW - 20, yv(37) + 0.4, 0.5, w=1.2, wmin=0.35, seed=62), 'pc-l'))
    for v, s in ((40, 63), (50, 64), (60, 65)):
        b.append(K.text(20, yv(v) + 3.5, str(v), 't-mono', 'end'))
        b.append(P(K.hline(23.5, yv(v), 28.5, yv(v) + 0.2, 0.0, w=1.1, wmin=0.4, seed=s), 'pc-l'))
    for j, v in enumerate(vals):
        b.append(P(K.hand_dot(xj(j), yv(v), 2.0, seed=70 + j), 'dotn'))
    b.append(P(K.wobbly([(xj(j), yv(a)) for j, a in enumerate(avg)], w=2.1, wmin=1.1, seed=99, jitter=0.4), 'ik'))
    b.append(P(K.hand_dot(xj(27), yv(46), 4.3, seed=100), 'pn'))
    b.append(K.text(xj(27) + 9, yv(46) + 4.5, '46', 't-endl', 'start'))
    for j, s in ((0, 'Sep 28' if lang == 'en' else '9月28日'), (14, 'Oct 12' if lang == 'en' else '10月12日'),
                 (27, 'Oct 25' if lang == 'en' else '10月25日')):
        b.append(K.text(xj(j), 216, s, 't-mono', 'middle'))
    if lang == 'en':
        b.append(note(146, 22, 'Within your usual', lang, rot=-2.5, size=24))
    else:
        b.append(note(204, 22, '在平常之内', lang, anchor='end'))
    b += [P(d, 'pn') for d in K.arrow([(210, 18), (232, 18), (248, 34), (252, 68)], w=1.4, head=5.5, seed=110)]
    lab = ('Nightly heart rate variability over the last 28 nights, with its 7-night average and your usual range' if lang == 'en'
           else '最近 28 晚每晚的心率变异性，带 7 晚均值与你的平常范围')
    return K.svg(DW, 222, ''.join(b), 'chart', ' role="img" aria-label="%s"' % lab)


def diagram(lang):
    xi = lambda i: 12 + i * 10.3
    t1 = ('Your past 4 weeks', 'Usual 41–55') if lang == 'en' else ('你过去 4 周', '平常范围 41–55')
    t2 = ('Last 7 nights', 'Average 46') if lang == 'en' else ('最近 7 晚', '均值 46')
    b = [K.text(0, 14, t1[0], 't-lab', 'start'), K.text(DW, 14, t1[1], 't-lab2', 'end')]
    jr = random.Random(5)
    for i in range(28):
        y0 = 26 + jr.uniform(-1.2, 1.0)
        b.append(P(K.tick(xi(i) + jr.uniform(-0.6, 0.6), y0, 41 + jr.uniform(-0.8, 0.8), w=1.45, seed=300 + i), 'pc' if i < 21 else 'ik'))
    b.append(P(K.sq_bracket(4, 22, 45, True, seed=330), 'pc'))
    b.append(P(K.sq_bracket(xi(27) + 8, 22, 45, False, seed=331), 'pc'))
    for i in range(21, 28):
        b.append('<line class="guide" x1="%s" y1="47" x2="%s" y2="74"/>' % (f(xi(i) + 0.2), f(xi(i) + 0.2)))
        b.append(P(K.tick(xi(i) + jr.uniform(-0.5, 0.5), 77 + jr.uniform(-1, 0.8), 92 + jr.uniform(-0.8, 0.8), w=1.6, seed=340 + i), 'pn'))
    b.append(P(K.sq_bracket(xi(21) - 7, 73, 96, True, seed=350), 'pn'))
    b.append(P(K.sq_bracket(xi(27) + 8, 73, 96, False, seed=351), 'pn'))
    b.append(K.text(xi(21) - 13, 84, t2[0], 't-lab-pen', 'end'))
    b.append(K.text(xi(21) - 13, 100, t2[1], 't-lab2', 'end'))
    b.append(note(70, 66, 'The newest week' if lang == 'en' else '最新的一周', lang, rot=-3, size=22 if lang == 'en' else None))
    lab = ('Drawing: the last 7 nights are the newest week of your past 4 weeks; their average is compared with your usual range'
           if lang == 'en' else '示意：最近 7 晚是过去 4 周里最新的一周，拿它们的均值和平常范围比')
    return K.svg(DW, 104, ''.join(b), 'diagram', ' role="img" aria-label="%s"' % lab)


RING = K.svg(94, 84, P(K.ring(47, 42, 42, 37.5), 'pn'), 'ring')
UNDER = K.svg(84, 12, P(K.hline(2, 3.4, 80, 2.6, 0.4, w=1.7, wmin=0.4, seed=401), 'pc')
              + P(K.hline(6, 8.6, 70, 8.2, 0.3, w=1.4, wmin=0.35, seed=402), 'pc'), 'under')
TALLY = K.svg(16, 14, ''.join(P(d, 'pn') for d in K.tally(3, h=13, gap=4.7)), 'tally')
CHECK = K.svg(16, 12, P(K.check(1.5, 1.2, 1.05), 'pn'), 'check')
GRAB = K.svg(40, 6, P(K.grabber(), 'grab-p'), 'grab')
LG_BAND = K.svg(18, 11, band(1, 2, 16, 7), 'lg')
LG_LINE = K.svg(18, 11, P(K.wobbly([(1, 6), (6, 5.4), (11, 6.2), (17, 5.6)], w=2, wmin=1.2, seed=92, jitter=0.2), 'ik'), 'lg')
LG_DOT = K.svg(18, 11, P(K.hand_dot(9, 5.5, 2.1, seed=93), 'dotn'), 'lg')

# ================================================================== screens

COPY = {
    'en': dict(date='Monday, October 26', today='Today', verdict='A 25-min walk will do',
               summary=['Gentle slope', 'Clear', '62% of today’s road'], notes='Notes', start='Start focus',
               feel='How do you feel?', settings='Settings',
               alt='A walker on a gentle slope under a clear sky, about two thirds along today’s road'),
    'zh': dict(date='10月26日 星期一', today='今天', verdict='走 25 分钟就好',
               summary=['缓坡', '晴', '今天的路走了 62%'], notes='笔记', start='开始专注',
               feel='感觉怎样？', settings='设置', alt='晴天，人走在缓坡上，今天的路走了大约三分之二'),
}

STATUS = ('<div class="status" aria-hidden="true"><span>9:41</span><svg width="74" height="13" viewBox="0 0 74 13">'
          '<rect x="0" y="8" width="3.2" height="4.5" rx="1"/><rect x="5" y="5.8" width="3.2" height="6.7" rx="1"/>'
          '<rect x="10" y="3.4" width="3.2" height="9.1" rx="1"/><rect x="15" y="1" width="3.2" height="11.5" rx="1"/>'
          '<path d="M31 3.6a10.6 10.6 0 0 1 14.2 0l-1.5 1.6a8.4 8.4 0 0 0-11.2 0z M33.8 6.6a6.5 6.5 0 0 1 8.6 0l-1.5 1.6a4.3 4.3 0 0 0-5.6 0z M36.6 9.6a2.4 2.4 0 0 1 3 0l-1.5 1.7z"/>'
          '<rect x="50.5" y="1" width="21" height="11" rx="3.4" fill="none" stroke="currentColor" stroke-opacity=".4"/>'
          '<rect x="52.5" y="3" width="17" height="7" rx="1.8"/><rect x="72.6" y="4.4" width="1.4" height="4.2" rx=".7" opacity=".45"/></svg></div>')
CHROME = '<div class="island" aria-hidden="true"></div>' + STATUS


def piece(seed):
    """A white piece behind a block: the ambient 9-slice shadow and the deckled outline (contact shadow, lip, fringe,
    body), drawn by the page's script from deckle-profiles.json with seed `seed`."""
    return '<div class="piece" data-piece="%d" aria-hidden="true"></div>' % seed


def foot(lang):
    c = COPY[lang]
    return ('<div class="foot"><div class="actions">%s<button class="primary" type="button">%s<span>%s</span></button>'
            '<button class="secondary" type="button">%s<span>%s</span></button></div></div>'
            % (piece(4), ic('focus'), c['start'], ic('check-in'), c['feel']))


LEAD_TOP = WELL_BOX[1] + WELL_BOX[3] + 14     # the verdict piece starts 14 pt under the well (542)


def well_html(theme, lang):
    x, y, w, h = WELL_BOX
    return ('<figure class="well" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx"><span class="floor" aria-hidden="true"></span>'
            '<div class="pv"><div class="art pic-%s" role="img" aria-label="%s"></div><span class="rim" aria-hidden="true"></span></div>'
            '<span class="sh" aria-hidden="true"></span><span class="lp" aria-hidden="true"></span></figure>'
            % (x, y, w, h, theme, H.escape(COPY[lang]['alt'])))


def header_html(lang):
    c = COPY[lang]
    return ('<div class="hdr"><button class="iconbtn" type="button" aria-label="%s">%s</button><span class="date">%s</span></div>'
            % (c['settings'], ic('settings'), c['date']))


def notes_rows(lang):
    e = lambda en, zh: en if lang == 'en' else zh
    rows = [
        ('slope', e('Slope', '坡度'), e('Since Wed, Oct 21', '10月21日 周三 起'), True, e('Gentle slope · Steady', '缓坡 · 稳着来'),
         '46<small>ms</small>', sk_slope(lang)),
        ('weather-clear', e('Weather', '天气'), e('8:40 AM', '上午 8:40'), False, e('Clear until 12:55 PM', '晴到下午 12:55'),
         '4<small>h</small><span>10</span><small>m</small>', sk_weather(lang)),
        ('todays-road', e('Today’s road', '今天的路'), e('8:40 AM', '上午 8:40'), False, e('62% of today’s road', '今天的路走了 62%'),
         '6,240<small>%s</small>' % e('steps', '步'), sk_road(lang)),
    ]
    out = []
    for icon, lab, stamp, tally, ttl, val, sk in rows:
        out.append('<li class="nb"><span class="mi">%s</span><div class="tx"><div class="eb"><span class="lab">%s</span>'
                   '<span class="stamp">%s</span>%s</div><div class="ttl">%s</div><div class="ms"><span class="val">%s</span>%s</div></div>%s</li>'
                   % (ic(icon), lab, stamp, TALLY if tally else '', ttl, val, sk, ic('chevron', 'chev')))
    out.append('<li class="nb"><span class="mi">%s</span><div class="tx"><div class="eb"><span class="lab">%s</span>'
               '<span class="stamp">%s</span></div><div class="ttl">%s</div><div class="veilrow"><button class="reveal" type="button">%s%s</button>'
               '<span class="ctx">%s</span></div></div>%s</li>'
               % (ic('body-age'), e('Body age', '身体年龄'), e('Mon, Oct 26', '10月26日 周一'), e('Hidden for privacy', '为隐私已隐藏'),
                  HATCH, e('Tap to show', '点按显示'), e('Updates Mondays', '每周一更新'), ic('chevron', 'chev')))
    return '<ol class="notes" aria-label="%s">%s</ol>' % (COPY[lang]['notes'], ''.join(out))


def lead_html(lang, open_=False):
    """One piece: the verdict, the summary and the Notes toggle; open, the four entries unfold on the same piece."""
    c = COPY[lang]
    sep = '<span class="sep" aria-hidden="true">·</span>'
    summary = sep.join('<span class="seg">%s</span>' % s for s in c['summary'])
    return ('<div class="lead" style="top:%dpx"><div class="lead-in">%s<div class="verdict"><span class="vlab">%s</span><p>%s</p></div>'
            '<p class="summary">%s</p><button class="more%s" type="button" aria-expanded="%s">%s%s</button>%s</div></div>'
            % (LEAD_TOP, piece(1), c['today'], c['verdict'], summary, ' open' if open_ else '', 'true' if open_ else 'false',
               c['notes'], ic('chevron'), notes_rows(lang) if open_ else ''))


def screen_cls(theme, ruled, extra=''):
    return 'screen home %s%s%s' % (theme, ' ruled' if ruled else '', (' ' + extra) if extra else '')


def home(shot, lang, theme, ruled=False):
    attrs = ' data-shot="%s"' % shot if shot else ''
    return ('<div class="%s" lang="%s"%s>%s%s%s%s%s<div class="homebar" aria-hidden="true"></div></div>'
            % (screen_cls(theme, ruled), 'zh-Hans' if lang == 'zh' else 'en', attrs, CHROME, header_html(lang),
               well_html(theme, lang), lead_html(lang), foot(lang)))


def home_notes(shot, lang, theme):
    return ('<div class="%s" lang="%s" data-shot="%s">%s<div class="topfade" aria-hidden="true"></div>'
            '<div class="scroll">%s%s%s</div>%s<div class="homebar" aria-hidden="true"></div></div>'
            % (screen_cls(theme, False), 'zh-Hans' if lang == 'zh' else 'en', shot, CHROME, header_html(lang),
               well_html(theme, lang), lead_html(lang, open_=True), foot(lang)))


DETAIL = {
    'en': dict(label='Slope', stamp='Since Wed, Oct 21', close='Close', title='Gentle slope · Steady',
               tiers=[('flat', 'Flat', 'Go'), ('gentle', 'Gentle', 'Steady'), ('uphill', 'Uphill', 'Care'), ('steep', 'Steep', 'Recover')],
               tiers_label='Slope tiers; today is Gentle', unit='ms', cap='Heart rate variability, 7-night average',
               conf='High confidence', usual='Your usual range', within='Within range', shr='Sleeping heart rate', bpm='bpm',
               last='Last night', nights='Last 28 nights', span='Sep 28 – Oct 25',
               legend=('Usual range', '7-night average', 'Each night'), how_h='How it’s figured',
               concl='46 sits inside 41–55: no clear shift, so the slope stays gentle.',
               how='We compare your last 7 nights of HRV with your own past 4 weeks. The slope only changes after a clear, lasting shift, so it won’t flip day to day.',
               src_h='Data source', src_b='Apple Watch · Health app', src_s='Overnight HRV and heart rate', src_l='Open Health'),
    'zh': dict(label='坡度', stamp='10月21日 周三 起', close='关闭', title='缓坡 · 稳着来',
               tiers=[('flat', '平地', '放开走'), ('gentle', '缓坡', '稳着来'), ('uphill', '上坡', '悠着点'), ('steep', '陡坡', '歇一歇')],
               tiers_label='坡度四档；今天是缓坡', unit='ms', cap='心率变异性，7 晚均值', conf='把握大', usual='你的平常范围',
               within='在范围内', shr='睡眠心率', bpm='次/分', last='昨晚', nights='最近 28 晚', span='9月28日 – 10月25日',
               legend=('平常范围', '7 晚均值', '每一晚'), how_h='怎么算的',
               concl='46 落在 41–55 之内，没有明显而持续的变化，坡度保持缓坡。',
               how='把你最近 7 晚的心率变异性和你自己过去 4 周比。只有明显而持续的变化才会改坡度，不会一天一变。',
               src_h='数据来源', src_b='Apple Watch、健康 app', src_s='夜间心率变异性与心率', src_l='去健康看'),
}


def detail(shot, lang, theme):
    """Three pieces: the headline (title, tiers, value); the facts (usual range, sleeping heart rate); the chart with
    how it's figured. The data source sits on the sheet below them."""
    d = DETAIL[lang]
    tiers = ''.join('<li class="tier%s">%s%s<b>%s</b><span>%s</span></li>'
                    % (' cur' if k == 'gentle' else '', RING if k == 'gentle' else '', tier(k), b_, s) for k, b_, s in d['tiers'])
    L = lang.upper()
    groups = [
        ('<h2 class="s-title">%s</h2><ol class="tiers" aria-label="%s">%s</ol>'
         '<div class="fig"><div class="big">46<small>%s</small></div>%s<p class="fig-cap">%s</p>'
         '<p class="conf">%s<span>%s</span></p></div>' % (d['title'], d['tiers_label'], tiers, d['unit'], UNDER, d['cap'], TALLY, d['conf'])),
        ('<section><h3 class="blkh"><span>%s</span><span class="ok">%s%s</span></h3>{{RANGE_%s}}</section><hr class="rl">'
         '<section><div class="lab">%s</div><div class="fv">54<small>%s</small></div><div class="sub">%s</div></section>'
         % (d['usual'], CHECK, d['within'], L, d['shr'], d['bpm'], d['last'])),
        ('<section><h3 class="blkh"><span>%s</span><span class="h3n">%s</span></h3>{{CHART_%s}}'
         '<div class="legend"><span>{{LG_BAND}}%s</span><span>{{LG_LINE}}%s</span><span>{{LG_DOT}}%s</span></div></section><hr class="rl">'
         '<section><h3 class="blkh"><span>%s</span></h3>{{DIAGRAM_%s}}<p class="concl">%s<span>%s</span></p><p class="how">%s</p></section>'
         % (d['nights'], d['span'], L, *d['legend'], d['how_h'], L, CHECK, d['concl'], d['how'])),
    ]
    body = ''.join('<div class="grp">%s%s</div>' % (piece(s), g) for s, g in zip((3, 6, 8), groups))
    body += ('<section class="srcpad"><h3 class="blkh"><span>%s</span></h3><div class="src"><div><b>%s</b><span>%s</span></div>'
             '<button class="link" type="button">%s%s</button></div></section>' % (d['src_h'], d['src_b'], d['src_s'], d['src_l'], ic('chevron')))
    return ('<div class="screen long detail %s" lang="%s" data-shot="%s">%s<div class="dim" aria-hidden="true"></div>'
            '<div class="sheet" role="dialog" aria-label="%s">%s'
            '<div class="sh-top"><span class="mi">%s</span><div class="eb"><span class="lab">%s</span><span class="stamp">%s</span></div>'
            '<button class="close" type="button" aria-label="%s">%s</button></div>'
            '<div class="sh-body">%s</div></div></div>'
            % (theme, 'zh-Hans' if lang == 'zh' else 'en', shot, CHROME, d['label'], GRAB, ic('slope'), d['label'], d['stamp'],
               d['close'], ic('close'), body))


def crop(inner, top, height, label, sub=''):
    return ('<figure class="cell"><figcaption><b>%s</b>%s</figcaption><div class="crop" style="height:%dpx">'
            '<div class="crop-in" style="top:-%dpx">%s</div></div></figure>' % (label, sub, height, top, inner))


def strip_v1v2():
    v1 = '<img class="v1img" src="%s" width="402" height="874" alt="Version 1 of Home: saturated yellow pad and torn white scraps">' % V1_HOME
    a = crop(v1, 0, 874, 'v1 · 27 October, morning', '<span>Saturated pad, torn scraps, the picture on its own scrap, four pieces.</span>')
    b = crop(home(None, 'en', 'light'), 0, 874, 'v2 · this revision',
             '<span>Pale pad; the picture recessed into it; two white pieces lifted by soft shadows.</span>')
    return '<div class="strip" data-shot="compare-v1-v2">%s%s</div>' % (a, b)


def strip_pad():
    a = crop(home(None, 'en', 'light'), 40, 640, 'Grid (recommended)', '<span>The 15-pt grid, as today.</span>')
    b = crop(home(None, 'en', 'light', ruled=True), 40, 640, 'Ruled, legal-pad style',
             '<span>Faint blue lines every 24 pt; text does not sit on them.</span>')
    return '<div class="strip" data-shot="compare-pad-grid-ruled">%s%s</div>' % (a, b)


# ================================================================== assemble

T = open(os.path.join(HERE, 'template.html'), encoding='utf-8').read()
T = re.sub(r'\{\{HOME:([^|}]+)\|(\w+)\|(\w+)\}\}', lambda m: home(m.group(1), m.group(2), m.group(3)), T)
T = re.sub(r'\{\{NOTES:([^|}]+)\|(\w+)\|(\w+)\}\}', lambda m: home_notes(*m.groups()), T)
T = re.sub(r'\{\{DETAIL:([^|}]+)\|(\w+)\|(\w+)\}\}', lambda m: detail(*m.groups()), T)
pic_css = ''.join('.pic-%s{background-image:url(%s)}' % (t, uri) for t, uri in PICS.items())
tokens = {
    'SPRITE': SPRITE, 'TOKENS_CSS': TOKENS_CSS, 'PIC_CSS': pic_css, 'MASK_EDGE': MASK_EDGE, 'MASK_RIM': MASK_RIM,
    'DECKLE_JSON': DECKLE_JSON, 'STRIP_V1V2': strip_v1v2(), 'STRIP_PAD': strip_pad(), 'CONTRAST': contrast_html(),
    'NOW_HOME': NOW_HOME, 'NOW_SLOPE': NOW_SLOPE, 'SKETCH_HOME': SKETCH_HOME, 'SKETCH_SLOPE': SKETCH_SLOPE,
    'RANGE_EN': range_line('en'), 'RANGE_ZH': range_line('zh'), 'CHART_EN': chart('en'), 'CHART_ZH': chart('zh'),
    'DIAGRAM_EN': diagram('en'), 'DIAGRAM_ZH': diagram('zh'), 'LG_BAND': LG_BAND, 'LG_LINE': LG_LINE, 'LG_DOT': LG_DOT,
    'RECO': open(os.path.join(HERE, 'recommendation.txt'), encoding='utf-8').read().strip(),
    'V1_PAD': V1['pad'],
}
for k, v in list(LIGHT.items()) + [('dark-' + k, v) for k, v in DARK.items()]:
    tokens['T_' + k.upper().replace('-', '_')] = v
for k, v in NOW['light'].items():
    tokens['NOW_' + k.upper().replace('-', '_')] = v
for k, v in NOW['dark'].items():
    tokens['NOW_DARK_' + k.upper().replace('-', '_')] = v
T = re.sub(r'\{\{IC:([a-z-]+)(?: ([a-z -]+))?\}\}', lambda m: ic(m.group(1), (m.group(2) or '').strip()), T)
for _ in range(3):  # tokens may contain tokens (the drawings inside the detail screens)
    T = re.sub(r'\{\{([A-Z0-9_]+)\}\}', lambda m: tokens[m.group(1)], T)
assert '{{' not in T, re.findall(r'\{\{[^}]*\}\}', T)[:5]

# ------------------------------------------------------------------ fonts: subset to the page's characters, inline as woff2

from fontTools import subset as FS  # noqa: E402
from fontTools.ttLib import TTFont  # noqa: E402

visible = re.sub(r'<(script|style)[^>]*>.*?</\1>', ' ', T, flags=re.S)
visible = re.sub(r'data:[^"\')]+', ' ', visible)
visible = re.sub(r'<[^>]+>', ' ', visible) + ' ' + ' '.join(re.findall(r'(?:alt|aria-label)="([^"]*)"', T))
chars = set(H.unescape(visible)) | set(' 0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.,:;·–—’‘“”%~→›…()/+-?!&×')
cjk = ''.join(sorted(c for c in chars if ord(c) > 0x2E7F))
latin = sorted(ord(c) for c in chars if ord(c) < 0x2E80)


def subset_woff2(src_path, unicodes):
    opts = FS.Options()
    opts.flavor = 'woff2'
    opts.layout_features = ['*']
    opts.name_IDs = ['*']
    opts.notdef_outline = True
    font = TTFont(src_path)
    cmap = font.getBestCmap()
    sub = FS.Subsetter(opts)
    sub.populate(unicodes=[u for u in unicodes if u in cmap])
    sub.subset(font)
    font.flavor = 'woff2'
    b = io.BytesIO()
    font.save(b)
    return base64.b64encode(b.getvalue()).decode()


UA = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'


def fetch(url, dest):
    if not os.path.exists(dest):
        req = urllib.request.Request(url, headers={'User-Agent': UA})
        with urllib.request.urlopen(req, timeout=60) as r, open(dest, 'wb') as o:
            o.write(r.read())
    return dest


faces = []
FONTS = os.path.join(ROOT, 'Shared', 'Fonts')
for fam, file, wt in (('Alegreya Sans', 'AlegreyaSans-Regular.ttf', 400), ('Alegreya Sans', 'AlegreyaSans-Medium.ttf', 500),
                      ('Alegreya Sans SC', 'AlegreyaSansSC-Medium.ttf', 500), ('Reddit Mono', 'RedditMono-Light.ttf', 300),
                      ('Reddit Mono', 'RedditMono-Regular.ttf', 400), ('Reddit Mono', 'RedditMono-Medium.ttf', 500),
                      ('Reenie Beanie', 'ReenieBeanie.ttf', 400)):
    faces.append('@font-face{font-family:"%s";font-weight:%d;font-style:normal;src:url(data:font/woff2;base64,%s) format("woff2")}'
                 % (fam, wt, subset_woff2(os.path.join(FONTS, file), latin)))

css = fetch('https://fonts.googleapis.com/css2?family=Inter:opsz,wght@14..32,400..700&display=swap', os.path.join(CACHE, 'inter.css'))
src = re.search(r'/\* latin \*/.*?url\((https://[^)]+\.woff2)\)', open(css).read(), re.S).group(1)
inter = fetch(src, os.path.join(CACHE, 'inter-latin.woff2'))
faces.append('@font-face{font-family:"Inter";font-weight:400 700;font-style:normal;src:url(data:font/woff2;base64,%s) format("woff2")}'
             % subset_woff2(inter, latin))

if cjk:
    q = urllib.parse.quote(cjk + '，。：、？！（）「」')
    key = hashlib.sha1(cjk.encode()).hexdigest()[:10]
    for wt in (400, 500, 600):
        css = fetch('https://fonts.googleapis.com/css2?family=Noto+Sans+SC:wght@%d&text=%s' % (wt, q),
                    os.path.join(CACHE, 'noto-%d-%s.css' % (wt, key)))
        url = re.search(r'url\((https://[^)]+)\)', open(css).read()).group(1)
        data = open(fetch(url, os.path.join(CACHE, 'noto-%d-%s.font' % (wt, key))), 'rb').read()
        woff2 = data[:4] == b'wOF2'
        faces.append('@font-face{font-family:"Noto Sans SC";font-weight:%d;src:url(data:font/%s;base64,%s) format("%s")}'
                     % (wt, 'woff2' if woff2 else 'ttf', base64.b64encode(data).decode(), 'woff2' if woff2 else 'truetype'))

T = T.replace('/*FONTS*/', '\n'.join(faces))
out = os.path.join(HERE, '..', 'index.html')
open(out, 'w', encoding='utf-8').write(T)
print('wrote', os.path.relpath(os.path.abspath(out), ROOT), len(T) // 1024, 'KB;', len(cjk), 'CJK characters')
for theme, label, r, need in CONTRAST:
    print('  %-5s %-52s %5.2f:1 %s' % (theme, label, r, '' if need is None else ('ok' if r >= need else 'BELOW %g' % need)))
