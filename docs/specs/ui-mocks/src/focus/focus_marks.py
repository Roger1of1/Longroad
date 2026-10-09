"""Focus and feeling: new marks for the Field Notebook system.

Same pen model as strokes.py (imported, not edited): every line is a filled
shape whose width swells after pen-down and thins as it lifts; at most one
solid dot per mark; no fills.

The protagonist (hat + backpack, no face) is built from a tiny skeleton so the
five rating figures, the Live Activity postures and the margin icons are all
the same person. Angles: torso from vertical (+ leans forward / right);
limbs from straight down (+ swings forward / right). The figure faces right,
up the hill, like the walker in the painting.
"""
import math, json, sys
import strokes as S
from strokes import stroke, line, arc, catmull, rrect, dot, resample

ICONS, FIGS, EXTRA = {}, {}, {}

# ---------------------------------------------------------------- skeleton
LT, HR, NECK = 10.0, 2.75, 0.9          # torso, head radius, neck gap
UA, FA, TH, SH, FOOT = 5.4, 5.0, 7.6, 7.4, 2.1


def _dir(deg):            # limb direction measured from straight down, + forward
    r = math.radians(deg)
    return (math.sin(r), math.cos(r))


def _add(p, d, k):
    return (p[0] + d[0] * k, p[1] + d[1] * k)


def skeleton(P):
    """Centerlines (in figure units, y down) for one pose."""
    t = math.radians(P['torso'])
    up = (math.sin(t), -math.cos(t))
    fw = (math.cos(t), math.sin(t))
    hip = (0.0, 0.0)
    neck = _add(hip, up, LT)
    h = math.radians(P['torso'] + P.get('head', 0))
    hup = (math.sin(h), -math.cos(h))
    hfw = (math.cos(h), math.sin(h))
    head = _add(neck, hup, HR + NECK)
    shoulder = _add(neck, up, -1.5)
    L = {}

    def local(o, a, b, u_, v_):          # o + a*u + b*v
        return (o[0] + a[0] * u_ + b[0] * v_, o[1] + a[1] * u_ + b[1] * v_)

    # head: the part of the skull below the hat brim (or the whole loop under a headband)
    if P.get('headband'):
        # bare head (whole loop) with a band across the top of the skull; its ends stream back into a line
        L['head'] = [local(head, hfw, hup, HR * math.cos(math.radians(a)), HR * math.sin(math.radians(a)))
                     for a in [70 + k * 375 / 46 for k in range(47)]]
        band_back = local(head, hfw, hup, -HR * 0.9, HR * 0.5)
        band_front = local(head, hfw, hup, HR * 0.55, HR * 0.86)
        L['band'] = line(band_back, band_front, -0.25, 10)
        tail = P['headband']
        L['tail'] = catmull([band_back, local(head, hfw, hup, -HR - 2.2, HR * 0.55 + tail),
                             local(head, hfw, hup, -HR - 5.0, HR * 0.3 + tail * 1.5)], 8)
    else:
        # the skull shows only below the brim; the crown is narrower than the brim and flat on top
        bv = HR * 0.22
        L['head'] = [local(head, hfw, hup, HR * math.cos(math.radians(a)), HR * math.sin(math.radians(a)))
                     for a in [173 + k * 194 / 36 for k in range(37)]]
        L['brim'] = line(local(head, hfw, hup, -5.1, bv - 0.25), local(head, hfw, hup, 5.8, bv + 0.05), 0.45, 14)
        crown = [(-2.35, bv + 0.1), (-2.2, bv + 1.6), (-1.5, bv + 2.4), (0.3, bv + 2.55), (1.85, bv + 2.3), (2.4, bv + 1.4), (2.5, bv + 0.15)]
        L['crown'] = [local(head, hfw, hup, u_, v_) for u_, v_ in catmull(crown, 6)]
    # backpack on the back, in the torso frame (u forward, v up from hip)
    pack = rrect(-4.7, LT - 9.0, -1.0, LT - 1.1, 1.6, 0.35, 0.07)
    L['pack'] = [local(hip, fw, up, x, (LT - 1.1) + (LT - 9.0) - y) for x, y in pack]
    L['flap'] = line(local(hip, fw, up, -1.4, LT - 3.9), local(hip, fw, up, -4.3, LT - 3.7), 0.1, 6)
    L['torso'] = line(neck, hip, P.get('bow', 0.25), 12)

    def limb(o, a1, l1, a2, l2, foot=None):
        j = _add(o, _dir(a1), l1)
        e = _add(j, _dir(a2), l2)
        pts = line(o, j, 0.0, 8) + line(j, e, 0.0, 8)[1:]
        if foot is not None:
            pts += line(e, _add(e, _dir(a2 + foot), FOOT), 0.0, 4)[1:]
        return pts
    L['legF'] = limb(hip, *P['legF'], foot=P.get('footF', 90))
    L['legN'] = limb(hip, *P['legN'], foot=P.get('footN', 90))
    L['armF'] = limb(shoulder, *P['armF'])
    L['armN'] = limb(shoulder, *P['armN'])
    for k, v in P.get('extra', {}).items():
        L[k] = v(locals())
    return L


# stroke weights in target units (32-grid icon weights), far limbs lighter
WEIGHT = {'head': (2.0, 0.6), 'brim': (2.05, 0.55), 'crown': (1.8, 0.5), 'band': (1.5, 0.5), 'tail': (1.45, 0.4),
          'pack': (1.85, 0.55), 'flap': (1.05, 0.4), 'torso': (2.3, 0.7),
          'legF': (1.45, 0.45), 'legN': (2.1, 0.55), 'armF': (1.3, 0.4), 'armN': (1.85, 0.5),
          'book': (1.35, 0.45), 'book2': (1.35, 0.45), 'rock': (1.35, 0.4), 'ground': (1.2, 0.35), 'scuff': (1.0, 0.35)}
ORDER = ['legF', 'armF', 'pack', 'flap', 'torso', 'legN', 'head', 'crown', 'brim', 'band', 'tail', 'armN',
         'book', 'book2', 'rock', 'ground', 'scuff']


def place(Ls, W, H, pad=1.2, ground=None, scale=None):
    """Fit a set of skeletons into one W x H box with a shared scale and floor."""
    allp = [p for L in Ls for v in L.values() for p in v]
    if scale is None:
        hs = []
        for L in Ls:
            ys = [p[1] for v in L.values() for p in v]
            hs.append(max(ys) - min(ys))
        scale = (H - 2 * pad) / max(hs)
    out = []
    for L in Ls:
        xs = [p[0] for v in L.values() for p in v]
        ys = [p[1] for v in L.values() for p in v]
        cx = (min(xs) + max(xs)) / 2
        by = max(ys) if ground is None else ground
        out.append({k: [(W / 2 + (x - cx) * scale, (H - pad) + (y - by) * scale) for x, y in v] for k, v in L.items()})
    return out, scale


def ink(L, seed, k=1.0):
    ps = []
    for i, name in enumerate(ORDER):
        if name not in L:
            continue
        w, wmin = WEIGHT[name]
        ps.append(stroke(L[name], w=w * k, wmin=wmin, seed=seed + i, step=0.5, smooth=1, press=0.28))
    return ps


# ---------------------------------------------------------------- poses
POSES = {
    # 1 Dragging: bent forward, head low, arms hanging, back foot dragging its toe
    # (head tipped back against the bend so the brim stays near level: at 40 deg the hat read as a slashed circle)
    'drag': dict(torso=30, head=-9, bow=0.6,
                 legN=(10, TH, 0, SH), legF=(-20, TH, -34, SH), footF=118,
                 armN=(-8, UA, -2, FA), armF=(2, UA, 6, FA)),
    # 2 A bit tired: standing, shoulders and head a little low
    'tired': dict(torso=9, head=14, bow=0.4,
                  legN=(5, TH, 1, SH), legF=(-4, TH, -3, SH),
                  armN=(1, UA, 5, FA), armF=(-6, UA, -2, FA)),
    # 3 Okay: an easy walk
    'okay': dict(torso=4, head=2,
                 legN=(20, TH, 6, SH), legF=(-17, TH, -30, SH), footF=104,
                 armN=(-17, UA, -6, FA), armF=(16, UA, 30, FA)),
    # 4 Good: a brisk stride, head up, arms bent and swinging
    'good': dict(torso=9, head=-8,
                 legN=(31, TH, 10, SH), legF=(-24, TH, -48, SH), footF=112,
                 armN=(-34, UA, 36, FA), armF=(38, UA, 104, FA)),
    # 5 Full of energy: a skip, both arms up and open, looking up
    'full': dict(torso=-3, head=-18,
                 legN=(62, TH, -6, SH), legF=(-3, TH, -1, SH), footN=98,
                 armN=(128, UA, 146, FA), armF=(-116, UA, -132, FA)),
    # Live Activity postures
    'stand': dict(torso=2, head=-2,
                  legN=(4, TH, 1, SH), legF=(-4, TH, -2, SH),
                  armN=(2, UA, 6, FA), armF=(-5, UA, -1, FA)),
    'read': dict(torso=6, head=24,
                 legN=(88, TH, 4, SH), legF=(80, TH, -4, SH),
                 armN=(30, UA, 92, FA), armF=(40, UA, 98, FA),
                 extra={
                     'book': lambda d: catmull([_add(d['L']['armN'][-1], (-1.5, -2.3), 1.0), _add(d['L']['armN'][-1], (0.2, 0.25), 1.0),
                                                _add(d['L']['armN'][-1], (2.7, -1.5), 1.0)], 6),
                     'rock': lambda d: catmull([(-7.2, 8.6), (-6.6, 5.0), (-5.0, 2.2), (-1.6, 0.9), (2.2, 0.9), (4.4, 2.6), (5.3, 5.6), (5.9, 8.6)], 8),
                 }),
    'run': dict(torso=15, head=-6, headband=0.6,
                legN=(52, TH, 2, SH), legF=(-36, TH, -88, SH), footF=96,
                armN=(-42, UA, 40, FA), armF=(46, UA, 120, FA)),
}


def build_strip(names, W, H, seed0, pad=1.4):
    Ls = [skeleton(POSES[n]) for n in names]
    placed, s = place(Ls, W, H, pad=pad)
    return [ink(L, seed0 + 20 * i) for i, L in enumerate(placed)]


S.SCALE[0] = 1.0
RATING = ['drag', 'tired', 'okay', 'good', 'full']
for name, ps in zip(RATING, build_strip(RATING, 36, 46, 300)):
    FIGS['rate-' + name] = ps

# Live Activity / Dynamic Island postures, one shared scale (stand sets it)
for name, ps in zip(['stand', 'read', 'okay', 'run'], build_strip(['stand', 'read', 'okay', 'run'], 36, 46, 420)):
    FIGS['pose-' + ('walk' if name == 'okay' else name)] = ps

# ---------------------------------------------------------------- 32-grid icons (same weights as the set)
S.SCALE[0] = 0.8


def fig_icon(pose, seed, k=1.0):
    placed, _ = place([skeleton(POSES[pose])], 32, 32, pad=1.6)
    return ink(placed[0], seed, k)


ICONS['walk'] = fig_icon('okay', 500, 1.12)
ICONS['run'] = fig_icon('run', 520, 1.12)


def bell():
    ps = []
    dome = catmull([(7.2, 22.6), (9.0, 19.6), (9.2, 13.6), (12.0, 9.4), (16.0, 8.4), (20.0, 9.4), (22.8, 13.6), (23.0, 19.6), (24.8, 22.6)], 8)
    ps.append(stroke(dome, w=2.2, seed=531, press=0.22))
    ps.append(stroke(line((5.6, 23.2), (26.4, 22.9), 0.2), w=2.0, seed=532))
    ps.append(stroke(arc(16.0, 7.6, 1.5, 200, 200 + 380, 18, 0.02), w=1.3, wmin=0.45, seed=533, press=0.2))
    ps.append(dot(16.1, 26.4, 1.7))
    return ps
ICONS['bell'] = bell()

ICONS['end'] = [stroke(rrect(9.4, 9.4, 22.6, 22.6, 2.6, 0.45, 0.08), w=2.1, seed=541, press=0.2)]
ICONS['check'] = [stroke(line((7.6, 16.8), (13.2, 22.6), 0.2, 10) + line((13.2, 22.6), (25.2, 8.8), -0.6, 16)[1:],
                         w=2.4, wmin=0.5, seed=551, press=0.18, smooth=1)]

# ---------------------------------------------------------------- extras (scale 1.0, like the set's extras)
S.SCALE[0] = 1.0
# a taller pencil ring for the rating figures (same pen, same overshoot as x-ring)
EXTRA['ring-tall'] = [stroke(arc(30, 46, 27.0, 210, 210 + 392, 90, 0.035, ry=42.5), w=2.0, wmin=0.5, seed=571, press=0.15, step=1.2)]
# placeholder scene props, drawn like the approved x-walker (thin, quick)
EXTRA['rock'] = [stroke(catmull([(177.4, 167.6), (178.2, 158.6), (182.0, 151.4), (188.6, 146.6), (196.4, 145.0), (202.6, 145.8), (206.6, 146.4)], 10),
                        w=1.9, wmin=0.45, seed=581, press=0.3, step=0.8, wobble=0.1),
                 stroke(catmull([(190.6, 147.6), (189.2, 152.2), (190.4, 156.8)], 6), w=1.2, wmin=0.35, seed=582, press=0.35, step=0.5, wobble=0.05),
                 stroke(line((172.2, 171.4), (176.2, 168.8), 0.2, 6), w=1.1, wmin=0.35, seed=583, press=0.3, step=0.5)]
EXTRA['sitter'] = [stroke(line((-0.6, -7.8), (0.2, -3.4), 0.1, 6), w=1.7, wmin=0.9, seed=591, step=0.3, smooth=0),
                   stroke(line((0.2, -3.4), (3.0, -3.1), 0.0, 5) + line((3.0, -3.1), (3.4, 0.6), 0.0, 5)[1:], w=1.3, wmin=0.6, seed=592, step=0.3, smooth=0),
                   stroke(line((-0.2, -6.6), (2.6, -5.2), 0.0, 5), w=1.1, wmin=0.5, seed=593, step=0.3, smooth=0),
                   stroke(line((2.0, -6.2), (3.4, -5.0), 0.0, 4) + line((3.4, -5.0), (4.6, -6.4), 0.0, 4)[1:], w=1.0, wmin=0.5, seed=594, step=0.25, smooth=0),
                   stroke(line((-1.9, -7.4), (-1.6, -4.6), 0.0, 5), w=2.2, wmin=1.6, seed=595, step=0.3, smooth=0)]
EXTRA['runner'] = [stroke(line((1.4, -8.0), (-0.2, -3.6), 0.1, 6), w=1.7, wmin=0.9, seed=601, step=0.3, smooth=0),
                   stroke(line((-0.2, -3.6), (2.4, -2.2), 0.0, 4) + line((2.4, -2.2), (3.0, 0.2), 0.0, 4)[1:], w=1.3, wmin=0.6, seed=602, step=0.3, smooth=0),
                   stroke(line((-0.2, -3.6), (-2.0, -1.6), 0.0, 4) + line((-2.0, -1.6), (-4.0, -2.4), 0.0, 4)[1:], w=1.3, wmin=0.6, seed=603, step=0.3, smooth=0),
                   stroke(line((1.0, -7.0), (2.8, -5.8), 0.0, 4) + line((2.8, -5.8), (3.8, -7.0), 0.0, 3)[1:], w=1.1, wmin=0.5, seed=604, step=0.25, smooth=0),
                   stroke(line((0.2, -10.4), (-3.2, -10.9), -0.3, 6), w=0.9, wmin=0.35, seed=605, step=0.25, smooth=0),
                   stroke(line((-0.6, -7.4), (-1.8, -4.8), 0.0, 5), w=2.1, wmin=1.5, seed=606, step=0.3, smooth=0)]

# hill centerline for placing the placeholder figure (same control points as x-hill)
HILL = [(round(x, 2), round(y, 2)) for x, y in catmull([(-6, 254), (60, 234), (130, 200), (190, 156), (250, 118), (310, 92), (364, 80)], 14)]

if __name__ == '__main__':
    json.dump({'icons': ICONS, 'figs': FIGS, 'extra': EXTRA, 'hill': HILL}, open(sys.argv[1], 'w'))
    print({k: len(''.join(v)) for k, v in {**ICONS, **FIGS}.items()})
