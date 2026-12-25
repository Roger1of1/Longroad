"""主角小人（样稿 focus/focus_marks.py，骨架、姿势、笔重与落位逐字搬来）：
Live Activity 与灵动岛的四个姿势 figure-pose-*、32 格的 walk / run 图标（D-UI-10 第 19 条：walk / run 取专注样稿的主角，不用引导样稿的火柴人），
以及评分记号外的铅笔圈 ring-tall。

主角（帽子 + 背包、无脸）由一副小骨架搭成，所以 Live Activity 的姿势与页边图标是同一个人；面朝右、朝山上走。
同一组里的小人共用一个缩放与地面（place() 按整组最高的那个定比例），所以每个小人都按整组落位、只上墨自己那一个。
画师的人设出来后只换资产（A3），代码不画小人。

The five answers to "How do you feel?" (`figure-rate-*`: the check-in, the session's rating, the stretch's rating, the Live Activity) are
plain ink faces since 25 December 2026, from low to high: a round head, two eyes, one mouth. They were five hikers with the hat and the
pack until then; every first-time user took them for another person in another style, and the Live Activity shows them without a word
(docs/research/2026-12-24-first-time-user-test.md, "Third run"). Names, boxes and targets stayed, so nothing else had to change.
"""
import math

from pen import APP_WIDGET, WIDGET, APP, Mark, arc, catmull, dot, line, rrect, stroke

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
    # An easy walk (the walking posture and the walk icon)
    'okay': dict(torso=4, head=2,
                 legN=(20, TH, 6, SH), legF=(-17, TH, -30, SH), footF=104,
                 armN=(-17, UA, -6, FA), armF=(16, UA, 30, FA)),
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

# 姿势一组（seed 420 起，stand 定比例）。顺序就是样稿的顺序，不能改（种子随位置走）。
POSTURES = ['stand', 'read', 'okay', 'run']


def strip_figure(names, index, seed0, W=36, H=46, pad=1.4):
    """整组落位（共用缩放与地面），只给第 index 个上墨——与样稿 build_strip() 的第 index 个逐字相同。"""
    Ls = [skeleton(POSES[n]) for n in names]
    placed, s = place(Ls, W, H, pad=pad)
    return ink(placed[index], seed0 + 20 * index)


# ---------------------------------------------------------------- the five faces
# One round head in the 36 x 46 box, five answers. MOUTH: half the width, how far the middle hangs under the corners (a minus is a
# frown), and the corners' height under the head's middle. The seeds are the hikers' (300 on, 20 apart).
FACE_X, FACE_Y, FACE_R = 18.0, 23.0, 15.6
RATING = ['drag', 'tired', 'okay', 'good', 'full']
MOUTH = {'drag': (6.0, -4.0, 10.4), 'tired': (5.6, -1.7, 9.0), 'okay': (5.4, 0.15, 8.0), 'good': (6.4, 2.9, 6.2), 'full': (7.5, 5.6, 4.7)}


def face_eyes(answer, seed):
    if answer == 'full':     # a wide smile closes them
        return [stroke(arc(FACE_X + side * 5.7, FACE_Y - 1.2, 2.5, 200, 340, 16), w=1.75, wmin=0.7, seed=seed + k, step=0.45, smooth=0,
                       press=0.35, wobble=0.0) for k, side in enumerate((-1, 1))]
    y = FACE_Y - (2.0 if answer in ('drag', 'tired') else 2.9)
    return [dot(FACE_X + side * 5.6, y, 1.5) for side in (-1, 1)]


def face_mouth(answer, seed):
    half, hang, corners = MOUTH[answer]
    y = FACE_Y + corners
    points = [(FACE_X - half, y), (FACE_X - half / 2, y + hang * 0.78), (FACE_X, y + hang), (FACE_X + half / 2, y + hang * 0.78), (FACE_X + half, y)]
    return stroke(catmull(points, 8), w=1.95, wmin=0.65, seed=seed, step=0.5, press=0.3)


def face_brows(seed):        # only on the lowest answer, so that it does not read as the one beside it at 30 points
    return [stroke(line((FACE_X - 8.7, FACE_Y - 6.6), (FACE_X - 3.5, FACE_Y - 8.5), 0.25, 8), w=1.4, wmin=0.5, seed=seed, step=0.5),
            stroke(line((FACE_X + 3.5, FACE_Y - 8.5), (FACE_X + 8.7, FACE_Y - 6.6), 0.25, 8), w=1.4, wmin=0.5, seed=seed + 1, step=0.5)]


def face(index):
    answer = RATING[index]
    seed = 300 + 20 * index
    head = stroke(arc(FACE_X, FACE_Y, FACE_R, 250, 250 + 384, 70, 0.012), w=2.0, wmin=0.6, seed=seed, press=0.18, step=0.8)
    return [head] + face_eyes(answer, seed + 1) + [face_mouth(answer, seed + 3)] + (face_brows(seed + 5) if answer == 'drag' else [])


def rating(index):
    return lambda: face(index)


def posture(index):
    return lambda: strip_figure(POSTURES, index, 420)


def fig_icon(pose, seed, k=1.0):
    placed, _ = place([skeleton(POSES[pose])], 32, 32, pad=1.6)
    return ink(placed[0], seed, k)


def walk():
    return fig_icon('okay', 500, 1.12)


def run():
    return fig_icon('run', 520, 1.12)


def ring_tall():
    # a taller pencil ring for the rating figures (same pen, same overshoot as x-ring)
    return [stroke(arc(30, 46, 27.0, 210, 210 + 392, 90, 0.035, ry=42.5), w=2.0, wmin=0.5, seed=571, press=0.15, step=1.2)]


FIGURE = ((36, 46), 1.0, 'figure')
MARKS = [
    Mark('figure-rate-drag', rating(0), *FIGURE, APP_WIDGET, 'focus'),
    Mark('figure-rate-tired', rating(1), *FIGURE, APP_WIDGET, 'focus'),
    Mark('figure-rate-okay', rating(2), *FIGURE, APP_WIDGET, 'focus'),
    Mark('figure-rate-good', rating(3), *FIGURE, APP_WIDGET, 'focus'),
    Mark('figure-rate-full', rating(4), *FIGURE, APP_WIDGET, 'focus'),
    Mark('figure-pose-stand', posture(0), *FIGURE, WIDGET, 'focus'),
    Mark('figure-pose-read', posture(1), *FIGURE, WIDGET, 'focus'),
    Mark('figure-pose-walk', posture(2), *FIGURE, WIDGET, 'focus'),
    Mark('figure-pose-run', posture(3), *FIGURE, WIDGET, 'focus'),
    Mark('walk', walk, (32, 32), 0.8, 'icon', APP, 'focus'),
    Mark('run', run, (32, 32), 0.8, 'icon', APP, 'focus'),
    Mark('ring-tall', ring_tall, (60, 92), 1.0, 'mark', APP_WIDGET, 'focus'),
]
