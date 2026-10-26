"""Build docs/specs/ui-mocks/home-clarity/index.html from template.html.

    python3 build.py [--cache DIR]

Needs Pillow and fontTools (with brotli), and network access to fonts.googleapis.com for the two stand-in faces (Inter
for SF Pro, Noto Sans SC for PingFang SC); downloads are cached in DIR (default: a temp folder). Everything else comes
from the repository: the watercolor art (Sources/SceneRendering/Resources), the inked icons
(docs/specs/ui-mocks/src/home/nb-paths.json), the pen (docs/specs/ui-mocks/src/home/strokes.py) and the bundled faces
(Shared/Fonts). The output is one self-contained HTML file; fonts are subset to the characters used and inlined.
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

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', '..'))
sys.path.insert(0, HERE)
import edges  # noqa: E402
import marks as K  # noqa: E402
import picture  # noqa: E402

CACHE = os.path.join(tempfile.gettempdir(), 'longroad-home-clarity')
if '--cache' in sys.argv:
    CACHE = sys.argv[sys.argv.index('--cache') + 1]
os.makedirs(CACHE, exist_ok=True)

P = K.path
f = K.f

# ------------------------------------------------------------------ pictures


def jpeg_uri(img, q=88):
    b = io.BytesIO()
    img.save(b, 'JPEG', quality=q, optimize=True, progressive=True)
    return 'data:image/jpeg;base64,' + base64.b64encode(b.getvalue()).decode()


PIC_LIGHT = jpeg_uri(picture.compose(370, 416, dark=False))
PIC_DARK = jpeg_uri(picture.compose(370, 416, dark=True))


def png_uri(img):
    b = io.BytesIO()
    img.save(b, 'PNG', optimize=True)
    return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()


# Picture-join variants (no tape). P1: painted on the page; P2: full-bleed top; P3: clean inset.
PV = {
    'p1': dict(size=(386, 428), kw=dict(layout=(16, 22, 354, 390))),   # scene kept clear of the wash edge
    'p2': dict(size=(402, 540), kw=dict(layout=(0, 60, 402, 440))),    # sky runs up under the status bar
    'p3': dict(size=(314, 380), kw={}),
}
PV_PIC = {}
for k, v in PV.items():
    for theme in ('light', 'dark'):
        PV_PIC[(k, theme)] = jpeg_uri(picture.compose(*v['size'], dark=theme == 'dark', **v['kw']))
# Edge masks, generated once (in the app: by tools/watercolor-art, shipped as two alpha images per variant).
_e1, _r1 = edges.masks(772, 856, 'ltrb', inset=18, amp=(16.0, 4.0, 0.4), rim_a=0.6, seed=3)
_e2, _r2 = edges.masks(804, 1080, 'b', inset=34, amp=(20.0, 5.0, 0.4), feather=2.5, thin_w=60, thin_a=0.3,
                       bleed=0.14, rim_w=8, rim_a=0.32, seed=8)
# Reference copies of the P1 masks for the app (white with alpha, 2x of the 386 x 428 pt frame).
os.makedirs(os.path.join(HERE, '..', 'assets'), exist_ok=True)
edges.alpha_png(_e1).save(os.path.join(HERE, '..', 'assets', 'p1-wash-edge@2x.png'), optimize=True)
edges.alpha_png(_r1).save(os.path.join(HERE, '..', 'assets', 'p1-wash-rim@2x.png'), optimize=True)
MASKS = {'MASK_P1_EDGE': png_uri(edges.alpha_png(_e1)), 'MASK_P1_RIM': png_uri(edges.alpha_png(_r1)),
         'MASK_P2_EDGE': png_uri(edges.alpha_png(_e2)), 'MASK_P2_RIM': png_uri(edges.alpha_png(_r2))}


def shot_uri(name, width):
    im = Image.open(os.path.join(ROOT, 'docs', 'ui-screenshots', name)).convert('RGB')
    im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    return jpeg_uri(im, 82)


NOW_HOME = shot_uri('home_en_light_default.png', 400)
NOW_SLOPE = shot_uri('detail-slope_en_light_default.png', 400)

# ------------------------------------------------------------------ icons and shared SVG filters

NB = json.load(open(os.path.join(ROOT, 'docs', 'specs', 'ui-mocks', 'src', 'home', 'nb-paths.json')))
defs = ''.join('<g id="i-%s">%s</g>' % (k, ''.join('<path d="%s"/>' % p for p in v)) for k, v in NB['icons'].items())
defs += ''.join('<g id="x-%s">%s</g>' % (k, ''.join('<path d="%s"/>' % p for p in v))
                for k, v in NB['extra'].items() if k.startswith('tier-'))

# A watercolor wash (warped edge, paper grain, pooled rim) and pencil grain.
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


# ------------------------------------------------------------------ margin notes (language-aware)

def note(x, y, s, lang, anchor='middle', rot=-3, size=None):
    """A margin note: handwriting in English; printed in pen blue (PingFang SC) in Chinese, which has no handwriting face."""
    if lang == 'en':
        return K.text(x, y, H.escape(s), 't-hand', anchor, rot, 'font-size:%spx' % size if size else '')
    return K.text(x, y - 1, H.escape(s), 't-zhnote', anchor, 0)


# ------------------------------------------------------------------ D: sketches beside each value (164 x 56)

def sk_slope(lang):
    X = lambda v: 6 + (v - 35) / 27 * 150
    b = [K.wash(X(41), 25, X(55) - X(41), 14, 'w-band', seed=3)]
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
    b.append(K.text(xb, 53, '4:30 AM' if lang == 'en' else '上午 4:30', 't-mono', 'middle'))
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

# ------------------------------------------------------------------ E/F: number line, chart, diagram


def range_line(lang):
    X = lambda v: 14 + (v - 35) / 27 * 284
    b = [K.wash(X(41), 42, X(55) - X(41), 20, 'w-band', seed=41)]
    b.append(P(K.hline(4, 52.4, 310, 51.8, 0.4, w=1.2, wmin=0.35, seed=42), 'pc-l'))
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
    return K.svg(314, 86, ''.join(b), 'rangeline', ' role="img" aria-label="%s"' % lab)


def hrv_series():
    rng = random.Random(19)
    vals = [min(53.2, max(40.6, 46.6 + rng.gauss(0, 3.1))) for _ in range(35)]
    avg = [sum(vals[i - 6:i + 1]) / 7 for i in range(6, 35)]
    shift = 46.0 - avg[-1]
    return [v + shift for v in vals[7:]], [a + shift for a in avg[1:]]


def chart(lang):
    vals, avg = hrv_series()
    yv = lambda v: 196 - (v - 37) / 23 * 150
    xj = lambda j: 36 + j * (246 / 27)
    b = [K.wash(xj(0) - 4, yv(55), xj(27) - xj(0) + 8, yv(41) - yv(55), 'w-band', seed=61, wob=1.6)]
    b.append(P(K.hline(30, yv(37) + 1, 290, yv(37) + 0.4, 0.5, w=1.2, wmin=0.35, seed=62), 'pc-l'))
    for v, s in ((40, 63), (50, 64), (60, 65)):
        b.append(K.text(22, yv(v) + 3.5, str(v), 't-mono', 'end'))
        b.append(P(K.hline(25.5, yv(v), 30.5, yv(v) + 0.2, 0.0, w=1.1, wmin=0.4, seed=s), 'pc-l'))
    for j, v in enumerate(vals):
        b.append(P(K.hand_dot(xj(j), yv(v), 2.0, seed=70 + j), 'dotn'))
    b.append(P(K.wobbly([(xj(j), yv(a)) for j, a in enumerate(avg)], w=2.1, wmin=1.1, seed=99, jitter=0.4), 'ik'))
    b.append(P(K.hand_dot(xj(27), yv(46), 4.3, seed=100), 'pn'))
    b.append(K.text(xj(27) + 9, yv(46) + 4.5, '46', 't-endl', 'start'))
    for j, s in ((0, 'Sep 26' if lang == 'en' else '9月26日'), (14, 'Oct 10' if lang == 'en' else '10月10日'),
                 (27, 'Oct 23' if lang == 'en' else '10月23日')):
        b.append(K.text(xj(j), 216, s, 't-mono', 'middle'))
    if lang == 'en':
        b.append(note(150, 22, 'Within your usual', lang, rot=-2.5, size=24))
    else:
        b.append(note(208, 22, '在平常之内', lang, anchor='end'))
    b += [P(d, 'pn') for d in K.arrow([(214, 18), (236, 18), (252, 34), (256, 68)], w=1.4, head=5.5, seed=110)]
    lab = ('Nightly heart rate variability over the last 28 nights, with its 7-night average and your usual range' if lang == 'en'
           else '最近 28 晚每晚的心率变异性，带 7 晚均值与你的平常范围')
    return K.svg(314, 222, ''.join(b), 'chart', ' role="img" aria-label="%s"' % lab)


def diagram(lang):
    xi = lambda i: 12 + i * 10.6
    t1 = ('Your past 4 weeks', 'Usual 41–55') if lang == 'en' else ('你过去 4 周', '平常范围 41–55')
    t2 = ('Last 7 nights', 'Average 46') if lang == 'en' else ('最近 7 晚', '均值 46')
    b = [K.text(0, 14, t1[0], 't-lab', 'start'), K.text(314, 14, t1[1], 't-lab2', 'end')]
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
    return K.svg(314, 104, ''.join(b), 'diagram', ' role="img" aria-label="%s"' % lab)


RING = K.svg(94, 84, P(K.ring(47, 42, 42, 37.5), 'pn'), 'ring')
UNDER = K.svg(84, 12, P(K.hline(2, 3.4, 80, 2.6, 0.4, w=1.7, wmin=0.4, seed=401), 'pc')
              + P(K.hline(6, 8.6, 70, 8.2, 0.3, w=1.4, wmin=0.35, seed=402), 'pc'), 'under')
TALLY = K.svg(16, 14, ''.join(P(d, 'pn') for d in K.tally(3, h=13, gap=4.7)), 'tally')
CHECK = K.svg(16, 12, P(K.check(1.5, 1.2, 1.05), 'pn'), 'check')
GRAB = K.svg(40, 6, P(K.grabber(), 'grab-p'), 'grab')
LG_WASH = K.svg(18, 11, K.wash(1, 1.5, 16, 8, 'w-band', seed=91, wob=0.6), 'lg')
LG_LINE = K.svg(18, 11, P(K.wobbly([(1, 6), (6, 5.4), (11, 6.2), (17, 5.6)], w=2, wmin=1.2, seed=92, jitter=0.2), 'ik'), 'lg')
LG_DOT = K.svg(18, 11, P(K.hand_dot(9, 5.5, 2.1, seed=93), 'dotn'), 'lg')


def hrule(seed, cls):
    return K.svg(314, 6, P(K.rule(1, 313, 3, seed=seed), 'pc-l'), cls)


# ------------------------------------------------------------------ Home (public layer), both type variants

COPY = {
    'en': dict(date='Saturday, October 24', today='Today', verdict='A 25-min walk will do',
               summary=['Gentle slope', 'Clear', '62% of today’s road'], notes='Notes', start='Start focus',
               feel='How do you feel?', settings='Settings',
               alt='A walker on a gentle slope under a clear sky, about two thirds along today’s road'),
    'zh': dict(date='10月24日 周六', today='今天', verdict='走 25 分钟就好',
               summary=['缓坡', '晴', '今天的路走了 62%'], notes='笔记', start='开始专注',
               feel='感觉怎样？', settings='设置', alt='晴天，人走在缓坡上，今天的路走了大约三分之二'),
}

STATUS = ('<div class="status" aria-hidden="true"><span>9:41</span><svg width="74" height="13" viewBox="0 0 74 13">'
          '<rect x="0" y="8" width="3.2" height="4.5" rx="1"/><rect x="5" y="5.8" width="3.2" height="6.7" rx="1"/>'
          '<rect x="10" y="3.4" width="3.2" height="9.1" rx="1"/><rect x="15" y="1" width="3.2" height="11.5" rx="1"/>'
          '<path d="M31 3.6a10.6 10.6 0 0 1 14.2 0l-1.5 1.6a8.4 8.4 0 0 0-11.2 0z M33.8 6.6a6.5 6.5 0 0 1 8.6 0l-1.5 1.6a4.3 4.3 0 0 0-5.6 0z M36.6 9.6a2.4 2.4 0 0 1 3 0l-1.5 1.7z"/>'
          '<rect x="50.5" y="1" width="21" height="11" rx="3.4" fill="none" stroke="currentColor" stroke-opacity=".4"/>'
          '<rect x="52.5" y="3" width="17" height="7" rx="1.8"/><rect x="72.6" y="4.4" width="1.4" height="4.2" rx=".7" opacity=".45"/></svg></div>')


def foot(lang):
    c = COPY[lang]
    return ('<div class="foot"><button class="primary" type="button">%s%s</button>'
            '<button class="secondary" type="button">%s%s</button></div>' % (ic('focus'), c['start'], ic('check-in'), c['feel']))


def home(shot, lang, variant, theme):
    c = COPY[lang]
    cls = 'screen home' + (' book' if variant == 'book' else '') + (' dark' if theme == 'dark' else '')
    sep = '<span class="sep" aria-hidden="true">·</span>'
    summary = sep.join('<span class="seg">%s</span>' % s for s in c['summary'])
    return ('<div class="%s" lang="%s" data-shot="%s">'
            '<div class="island" aria-hidden="true"></div>%s'
            '<div class="hdr"><button class="iconbtn" type="button" aria-label="%s">%s</button><span class="date">%s</span></div>'
            '<figure class="pic"><span class="tape" aria-hidden="true"></span><img src="%s" alt="%s"></figure>'
            '<div class="lead"><div class="verdict"><span class="vlab">%s</span><p>%s</p></div>'
            '<p class="summary">%s</p>'
            '<button class="more" type="button" aria-expanded="false">%s%s</button></div>'
            '%s<div class="homebar" aria-hidden="true"></div></div>'
            % (cls, 'zh-Hans' if lang == 'zh' else 'en', shot, STATUS, c['settings'], ic('settings'), c['date'],
               '{{PIC_%s}}' % theme.upper(), c['alt'], c['today'], c['verdict'], summary, c['notes'], ic('chevron'), foot(lang)))


PV_GEOM = {  # frame on the screen (pt) and where the lead block starts
    'p1': dict(left=8, top=94, w=386, h=428, lead=546),
    'p2': dict(left=0, top=0, w=402, h=540, lead=552),
    'p3': dict(left=72, top=108, w=314, h=380, lead=516),
}


def home_pv(shot, lang, theme, variant):
    """The accepted Home (A2, summary 17 pt, date 18 pt) with picture-join variant `variant` and no tape."""
    c = COPY[lang]
    g = PV_GEOM[variant]
    cls = 'screen home book final pv-%s%s' % (variant, ' dark' if theme == 'dark' else '')
    sep = '<span class="sep" aria-hidden="true">·</span>'
    summary = sep.join('<span class="seg">%s</span>' % s for s in c['summary'])
    rim = '<span class="rim" aria-hidden="true"></span>' if variant in ('p1', 'p2') else ''
    return ('<div class="%s" lang="%s" data-shot="%s">'
            '<div class="island" aria-hidden="true"></div>%s'
            '<figure class="pv %s" style="left:%dpx;top:%dpx;width:%dpx;height:%dpx"><img src="%s" alt="%s">%s</figure>'
            '<div class="hdr"><button class="iconbtn" type="button" aria-label="%s">%s</button><span class="date">%s</span></div>'
            '<div class="lead" style="top:%dpx"><div class="verdict"><span class="vlab">%s</span><p>%s</p></div>'
            '<p class="summary">%s</p>'
            '<button class="more" type="button" aria-expanded="false">%s%s</button></div>'
            '%s<div class="homebar" aria-hidden="true"></div></div>'
            % (cls, 'zh-Hans' if lang == 'zh' else 'en', shot, STATUS, variant, g['left'], g['top'], g['w'], g['h'],
               PV_PIC[(variant, theme)], c['alt'], rim, c['settings'], ic('settings'), c['date'], g['lead'], c['today'],
               c['verdict'], summary, c['notes'], ic('chevron'), foot(lang)))


RECO = open(os.path.join(HERE, 'recommendation.txt'), encoding='utf-8').read().strip()
RECO_PIC = open(os.path.join(HERE, 'recommendation-picture.txt'), encoding='utf-8').read().strip()

# ------------------------------------------------------------------ assemble

T = open(os.path.join(HERE, 'template.html'), encoding='utf-8').read()
T = re.sub(r'\{\{HOME:([^|}]+)\|(\w+)\|(\w+)\|(\w+)\}\}', lambda m: home(*m.groups()), T)
T = re.sub(r'\{\{HOMEP:([^|}]+)\|(\w+)\|(\w+)\|(\w+)\}\}', lambda m: home_pv(*m.groups()), T)
tokens = {
    'SPRITE': SPRITE, 'PIC_LIGHT': PIC_LIGHT, 'PIC_DARK': PIC_DARK, 'NOW_HOME': NOW_HOME, 'NOW_SLOPE': NOW_SLOPE,
    'STATUS': STATUS, 'FOOT_EN': foot('en'), 'RECO': RECO, 'RECO_PIC': RECO_PIC, **MASKS,
    'SK_SLOPE_EN': sk_slope('en'), 'SK_WEATHER_EN': sk_weather('en'), 'SK_ROAD_EN': sk_road('en'), 'HATCH': HATCH,
    'RANGE_EN': range_line('en'), 'RANGE_ZH': range_line('zh'), 'CHART_EN': chart('en'), 'CHART_ZH': chart('zh'),
    'DIAGRAM_EN': diagram('en'), 'DIAGRAM_ZH': diagram('zh'), 'RING': RING, 'UNDER': UNDER, 'TALLY': TALLY,
    'CHECK': CHECK, 'GRAB': GRAB, 'LG_WASH': LG_WASH, 'LG_LINE': LG_LINE, 'LG_DOT': LG_DOT,
}
for n in range(1, 13):
    tokens['RULE%d' % n] = hrule(500 + n * 7, 'hrule')
    tokens['NBRULE%d' % n] = hrule(600 + n * 5, 'nbrule')
T = re.sub(r'\{\{IC:([a-z-]+)(?: ([a-z -]+))?\}\}', lambda m: ic(m.group(1), (m.group(2) or '').strip()), T)
T = re.sub(r'\{\{TIER:([a-z]+)\}\}',
           lambda m: '<svg class="tg" viewBox="0 0 40 24" aria-hidden="true" focusable="false"><use href="#x-tier-%s"></use></svg>' % m.group(1), T)
for _ in range(2):  # tokens may contain tokens (the pictures inside the Home frames)
    T = re.sub(r'\{\{([A-Z0-9_]+)\}\}', lambda m: tokens[m.group(1)], T)
assert '{{' not in T, re.findall(r'\{\{[^}]*\}\}', T)[:5]

# ------------------------------------------------------------------ fonts: subset to the page's characters, inline as woff2

from fontTools import subset as FS  # noqa: E402
from fontTools.ttLib import TTFont  # noqa: E402

visible = re.sub(r'<(script|style)[^>]*>.*?</\1>', ' ', T, flags=re.S)
visible = re.sub(r'data:[^"\')]+', ' ', visible)
visible = re.sub(r'<[^>]+>', ' ', visible) + ' ' + ' '.join(re.findall(r'(?:alt|aria-label)="([^"]*)"', T))
chars = set(H.unescape(visible)) | set(' 0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.,:;·–—’‘“”%~→›…()/+-?!&')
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

# Inter, standing in for SF Pro: the Google Fonts Latin variable file (opsz and wght axes).
css = fetch('https://fonts.googleapis.com/css2?family=Inter:opsz,wght@14..32,400..700&display=swap', os.path.join(CACHE, 'inter.css'))
src = re.search(r'/\* latin \*/.*?url\((https://[^)]+\.woff2)\)', open(css).read(), re.S).group(1)
inter = fetch(src, os.path.join(CACHE, 'inter-latin.woff2'))
faces.append('@font-face{font-family:"Inter";font-weight:400 700;font-style:normal;src:url(data:font/woff2;base64,%s) format("woff2")}'
             % subset_woff2(inter, latin))

# Noto Sans SC, standing in for PingFang SC: Google Fonts' text= subset of exactly the Chinese on the page.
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
