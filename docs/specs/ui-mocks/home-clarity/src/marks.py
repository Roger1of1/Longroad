"""Hand-drawn marks for the notebook layer, as filled SVG paths.

Every mark is drawn with the Field Notebook pen (`docs/specs/ui-mocks/src/home/strokes.py`: a tapered, pressure-profiled
stroke with a small deterministic wobble), so underlines, rings, brackets, arrows and chart lines share the inked icons'
hand. The helpers are loaded from that file rather than copied, so the hand stays one definition.
"""
import math
import os
import random

_HERE = os.path.dirname(os.path.abspath(__file__))
_SRC = open(os.path.join(_HERE, '..', '..', 'src', 'home', 'strokes.py'), encoding='utf-8').read()
_NS = {}
exec(compile(_SRC.split('ICONS = {}')[0], 'strokes.py', 'exec'), _NS)
stroke, line, arc, catmull, resample, poly_to_path, dot = (_NS[k] for k in
    ('stroke', 'line', 'arc', 'catmull', 'resample', 'poly_to_path', 'dot'))
_NS['SCALE'][0] = 1.0


def f(v):
    return ('%.1f' % v).rstrip('0').rstrip('.')


def path(d, cls):
    return '<path class="%s" d="%s"/>' % (cls, d)


def svg(w, h, body, cls='', extra=''):
    hidden = '' if 'role="img"' in extra else ' aria-hidden="true"'
    return ('<svg class="mk %s" viewBox="0 0 %s %s" width="%s" height="%s"%s focusable="false"%s>%s</svg>'
            % (cls, f(w), f(h), f(w), f(h), hidden, extra, body))


def text(x, y, s, cls, anchor='start', rot=0, style=''):
    t = ' transform="rotate(%s %s %s)"' % (f(rot), f(x), f(y)) if rot else ''
    a = '' if anchor == 'start' else ' text-anchor="%s"' % anchor
    st = ' style="%s"' % style if style else ''
    return '<text class="%s" x="%s" y="%s"%s%s%s>%s</text>' % (cls, f(x), f(y), a, t, st, s)


def hline(x0, y0, x1, y1, bow=0.4, w=1.6, wmin=0.45, seed=1, press=0.3, wobble=0.05):
    return stroke(line((x0, y0), (x1, y1), bow, max(8, int(abs(x1 - x0) / 4))), w=w, wmin=wmin, seed=seed, press=press,
                  step=1.0, wobble=wobble)


def rule(x0, x1, y, seed=1):
    """A long pencil rule between entries: low bow, thin, lifting at the end."""
    pts = line((x0, y), (x1, y), 0.0, 40)
    pts = [(x, yy + 0.55 * math.sin(i * 0.37 + seed) + 0.35 * math.sin(i * 0.11 + seed * 2)) for i, (x, yy) in enumerate(pts)]
    return stroke(pts, w=1.15, wmin=0.35, seed=seed, press=0.12, step=2.0, wobble=0.12)


def ring(cx, cy, rx, ry, start=200, w=2.0, seed=141):
    return stroke(arc(cx, cy, rx, start, start + 392, 96, 0.035, ry=ry), w=w, wmin=0.5, seed=seed, press=0.15, step=1.2)


def hand_dot(cx, cy, r, seed=1):
    rng = random.Random(seed)
    pts = []
    n = 11
    for k in range(n):
        a = 2 * math.pi * k / n
        rr = r * (1 + 0.13 * math.sin(3 * a + seed) + rng.uniform(-0.06, 0.06))
        pts.append((cx + rr * math.cos(a), cy + rr * 0.92 * math.sin(a)))
    return poly_to_path(pts, 2)


def open_dot(cx, cy, r, seed=1, w=1.3):
    return stroke(arc(cx, cy, r, -80, -80 + 380, 30, 0.03), w=w, wmin=0.5, seed=seed, press=0.2, step=0.4, smooth=0)


def arrow(pts, w=1.5, head=6.0, seed=171, n=10):
    """A curved shaft through `pts` and two head strokes at the end."""
    sh = catmull(pts, n)
    out = [stroke(sh, w=w, wmin=0.45, seed=seed, press=0.3, step=0.8)]
    (ax, ay), (bx, by) = sh[-4], sh[-1]
    a = math.atan2(by - ay, bx - ax)
    for k, da in enumerate((2.6, -2.6)):
        hx, hy = bx + head * math.cos(a + da), by + head * math.sin(a + da)
        out.append(stroke(line((hx, hy), (bx, by), 0.0, 6), w=w * 0.95, wmin=0.45, seed=seed + 1 + k, step=0.3, smooth=0))
    return out


def brace_h(x0, x1, y, h=9.0, up=True, w=1.5, seed=181):
    """A curly brace along x0..x1 with its ends at y; the tip points up (to a label above) when `up`, else down."""
    s = -1 if up else 1
    xm = (x0 + x1) / 2
    r = min(7.0, (x1 - x0) / 6)
    pts = [(x0, y - s * h * 0.05), (x0 + 1.2, y + s * h * 0.45), (x0 + r, y + s * h * 0.55), (xm - r, y + s * h * 0.55),
           (xm - 1.4, y + s * h * 0.72), (xm, y + s * h * 1.05), (xm + 1.4, y + s * h * 0.72), (xm + r, y + s * h * 0.55),
           (x1 - r, y + s * h * 0.55), (x1 - 1.2, y + s * h * 0.45), (x1, y - s * h * 0.05)]
    return stroke(catmull(pts, 6), w=w, wmin=0.5, seed=seed, press=0.5, step=0.6, wobble=0.04)


def sq_bracket(x, y0, y1, left=True, foot=4.0, w=1.5, seed=191):
    d = foot if left else -foot
    pts = (line((x + d, y0), (x, y0 + 0.6), 0.0, 4) + line((x, y0 + 0.6), (x, y1 - 0.6), 0.15, 10)[1:]
           + line((x, y1 - 0.6), (x + d, y1), 0.0, 4)[1:])
    return stroke(pts, w=w, wmin=0.55, seed=seed, press=0.35, step=0.5, smooth=1)


def tick(x, y0, y1, w=1.3, seed=1):
    return stroke(line((x, y0), (x + 0.4, y1), 0.0, 5), w=w, wmin=0.45, seed=seed, step=0.3, smooth=0, press=0.25)


def check(x, y, s=1.0, w=1.9, seed=201):
    pts = [(x, y + 5.5 * s), (x + 4.2 * s, y + 9.5 * s), (x + 12 * s, y)]
    return stroke(catmull(pts, 5), w=w, wmin=0.5, seed=seed, press=0.35, step=0.4, smooth=1)


def wobbly(points, w=2.0, wmin=1.0, seed=211, jitter=0.35):
    rng = random.Random(seed)
    pts = [(x, y + rng.uniform(-jitter, jitter)) for x, y in points]
    return stroke(catmull(pts, 6), w=w, wmin=wmin, seed=seed, press=0.08, step=0.9, wobble=0.1)


def hatch_box(w, h, seed=221):
    out = [stroke(line((1.2, 1.4), (w - 0.6, 1.0), 0.2, 12), w=1.1, wmin=0.4, seed=seed, step=0.8),
           stroke(line((w - 1.0, 0.4), (w - 1.3, h - 0.8), -0.15, 8), w=1.1, wmin=0.4, seed=seed + 1, step=0.8),
           stroke(line((w - 0.4, h - 1.2), (0.8, h - 1.0), 0.2, 12), w=1.1, wmin=0.4, seed=seed + 2, step=0.8),
           stroke(line((1.3, h - 0.4), (1.0, 0.6), -0.1, 8), w=1.1, wmin=0.4, seed=seed + 3, step=0.8)]
    k = 0
    x = -h + 4
    while x < w - 2:
        x0, y0 = max(x, 2.5), h - 2.5 - max(0, 2.5 - x)
        x1 = min(x + h - 5, w - 2.5)
        y1 = h - 2.5 - (x1 - x)
        if x1 - x0 > 2:
            out.append(stroke(line((x0, y0), (x1, max(y1, 2.5)), 0.05, 6), w=1.0, wmin=0.35, seed=seed + 10 + k, step=0.5, smooth=0))
        x += 5.2
        k += 1
    return out


def tally(n=3, h=12.0, gap=4.6, w=1.7, seed=231):
    return [stroke(line((1.5 + i * gap, h - 0.8), (2.4 + i * gap, 0.9), 0.1, 6), w=w, wmin=0.6, seed=seed + i, step=0.3, smooth=0)
            for i in range(n)]


def grabber(seed=121):
    return stroke(line((2, 3.2), (38, 2.8), 0.3, 20), w=3.0, wmin=1.2, seed=seed, press=0.3)


def wash(x, y, w, h, cls, seed=1, wob=1.2):
    """A wash shape with slightly uneven edges (the #wc filter adds the bleed, the grain and the pooled rim)."""
    rng = random.Random(seed)
    pts = []
    n = max(6, int(w / 9))
    m = max(3, int(h / 9))
    for i in range(n + 1):
        pts.append((x + w * i / n, y + rng.uniform(-wob, wob)))
    for i in range(1, m):
        pts.append((x + w + rng.uniform(-wob, wob), y + h * i / m))
    for i in range(n, -1, -1):
        pts.append((x + w * i / n, y + h + rng.uniform(-wob, wob)))
    for i in range(m - 1, 0, -1):
        pts.append((x + rng.uniform(-wob, wob), y + h * i / m))
    return '<path class="%s" filter="url(#wc)" d="%s"/>' % (cls, poly_to_path(pts, 1))
