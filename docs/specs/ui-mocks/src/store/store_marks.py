"""nb-store: icons for Purchase, lock, settings and methods.

Same pen model as the approved Home set (strokes.py, copied unchanged apart from an import guard):
filled shapes on a 32-unit grid that swell to ~1.8 after the pen lands and thin to ~0.5 as it lifts,
at most one solid dot, no fills, SCALE 0.8 like the shared icons.

Part 1 re-inks marks the sibling mocks already use (first launch: back, person, band, phone, moon,
calendar, tag, pause, card, check; focus: bell) so one concept keeps one icon across the app.
Part 2 is new for this group: lock, link, archive, export, import, trash, page, minus, plus.

usage: python3 store_marks.py out.json
"""
import json, math, sys
import strokes as S
from strokes import stroke, line, arc, catmull, rrect, dot, ICONS, EXTRA

S.SCALE[0] = 0.8
NEW = {}


def poly(*pts, n=10, bows=None):
    out = []
    for i in range(len(pts) - 1):
        b = bows[i] if bows else 0.0
        seg = line(pts[i], pts[i + 1], b, n)
        out += seg if i == 0 else seg[1:]
    return out


# ---------------- part 1: shared with the sibling mocks (same geometry, same seeds) ----------------
NEW['back'] = [stroke(line((19.4, 8.6), (12.2, 16.0), -0.1, 10) + line((12.2, 16.0), (19.2, 23.4), -0.1, 10)[1:], w=2.1, seed=201, smooth=1, press=0.3)]


def moon():
    rot = math.radians(-18)
    R = lambda p: (16 + (p[0] - 16) * math.cos(rot) - (p[1] - 16) * math.sin(rot), 16 + (p[0] - 16) * math.sin(rot) + (p[1] - 16) * math.cos(rot))
    outer = [(16 + 10.0 * math.cos(math.radians(a)), 16 + 10.0 * math.sin(math.radians(a))) for a in [300 - k * 240 / 48 for k in range(49)]]
    cx, cy = 23.2, 16.0
    p0 = (16 + 10 * math.cos(math.radians(60)), 16 + 10 * math.sin(math.radians(60)))
    p1 = (16 + 10 * math.cos(math.radians(300)), 16 + 10 * math.sin(math.radians(300)))
    r = math.hypot(p0[0] - cx, p0[1] - cy)
    a0 = math.degrees(math.atan2(p0[1] - cy, p0[0] - cx))
    a1r = math.degrees(math.atan2(p1[1] - cy, p1[0] - cx))
    a1 = a1r + 360 if a1r < a0 else a1r
    inner = [(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in [a0 + k * (a1 - a0) / 36 for k in range(37)]]
    pts = [R(p) for p in outer + inner[1:] + outer[1:4]]
    return [stroke(pts, w=2.2, seed=241, press=0.2, smooth=1, step=0.8)]
NEW['moon'] = moon()

NEW['person'] = [stroke(arc(16, 10.8, 4.5, 250, 250 + 385, 40, 0.03), w=2.1, seed=251, press=0.2),
                 stroke(arc(16, 27.6, 9.0, 186, 354, 34, 0.0, ry=9.6), w=2.2, seed=252, press=0.3)]


def band():
    left = line((11.4, 13.5), (5.6, 13.6), 0.05, 8) + arc(5.6, 16.3, 2.7, 270, 90, 16)[1:] + line((5.6, 19.0), (11.4, 19.1), 0.05, 8)[1:]
    right = line((20.6, 13.5), (26.4, 13.6), -0.05, 8) + arc(26.4, 16.3, 2.7, -90, 90, 16)[1:] + line((26.4, 19.0), (20.6, 19.1), -0.05, 8)[1:]
    return [stroke(left, w=1.9, seed=271, press=0.3, smooth=1, step=0.5),
            stroke(right, w=1.9, seed=272, press=0.3, smooth=1, step=0.5),
            stroke(rrect(11.6, 10.6, 20.4, 22.0, 2.8, 0.3, 0.07), w=2.2, seed=273, press=0.2, smooth=1)]
NEW['band'] = band()

NEW['phone'] = [stroke(rrect(10.2, 4.4, 21.8, 27.6, 3.6, 0.3, 0.07), w=2.2, seed=281, press=0.2, smooth=1),
                stroke(line((14.4, 7.8), (17.6, 7.8), 0.0, 6), w=1.6, wmin=0.7, seed=282, smooth=0, step=0.3)]

NEW['calendar'] = [stroke(rrect(5.6, 8.0, 26.4, 26.8, 2.8, 0.3, 0.07), w=2.2, seed=311, press=0.2, smooth=1),
                   stroke(line((6.0, 13.6), (26.0, 13.4), 0.15), w=1.5, wmin=0.5, seed=312),
                   stroke(line((11.2, 4.8), (11.2, 10.4), 0.0, 6), w=1.9, wmin=0.7, seed=313, smooth=0, step=0.35),
                   stroke(line((20.8, 4.8), (20.8, 10.4), 0.0, 6), w=1.9, wmin=0.7, seed=314, smooth=0, step=0.35),
                   dot(20.6, 20.6, 1.75)]

NEW['check'] = [stroke(poly((7.4, 16.6), (13.2, 22.8), (25.0, 9.2), n=12, bows=[0.2, -0.4]), w=2.4, seed=331, press=0.35, smooth=1, step=0.6)]


def tag():
    ang = math.radians(-40)
    T = lambda p: (17.4 + p[0] * math.cos(ang) - p[1] * math.sin(ang), 17.0 + p[0] * math.sin(ang) + p[1] * math.cos(ang))
    shape = poly((-11.0, 0.0), (-5.4, -5.6), (9.6, -5.6), (9.6, 5.6), (-5.4, 5.6), (-11.0, 0.0), (-8.6, -2.4), n=8)
    return [stroke([T(p) for p in shape], w=2.1, seed=341, press=0.2, smooth=1, step=0.6), dot(*T((-5.0, 0.0)), 1.6)]
NEW['tag'] = tag()

NEW['pause'] = [stroke(arc(16, 16, 10.4, -80, -80 + 384, 66, 0.02), w=2.1, seed=351, press=0.2),
                stroke(line((13.4, 11.4), (13.4, 20.8), 0.1), w=2.1, wmin=0.7, seed=352),
                stroke(line((18.6, 11.4), (18.6, 20.8), -0.1), w=2.1, wmin=0.7, seed=353)]

NEW['card'] = [stroke(rrect(4.4, 8.0, 27.6, 24.0, 2.8, 0.3, 0.07), w=2.2, seed=361, press=0.2, smooth=1),
               stroke(line((4.8, 13.0), (27.2, 12.8), 0.1), w=2.4, wmin=0.9, seed=362),
               stroke(line((8.4, 19.2), (14.6, 19.2), 0.05), w=1.5, wmin=0.5, seed=363)]


def bell():
    dome = catmull([(7.2, 22.6), (9.0, 19.6), (9.2, 13.6), (12.0, 9.4), (16.0, 8.4), (20.0, 9.4), (22.8, 13.6), (23.0, 19.6), (24.8, 22.6)], 8)
    return [stroke(dome, w=2.2, seed=531, press=0.22),
            stroke(line((5.6, 23.2), (26.4, 22.9), 0.2), w=2.0, seed=532),
            stroke(arc(16.0, 7.6, 1.5, 200, 200 + 380, 18, 0.02), w=1.3, wmin=0.45, seed=533, press=0.2),
            dot(16.1, 26.4, 1.7)]
NEW['bell'] = bell()


# ---------------- part 2: new for this group ----------------
def lock():
    # padlock: body drawn in one loop, shackle as one stroke that dips into the body, keyhole is the one dot
    ps = [stroke(rrect(7.6, 14.2, 24.4, 27.4, 3.0, 0.45, 0.07), w=2.2, seed=601, press=0.2, smooth=1)]
    shackle = line((11.4, 14.6), (11.4, 10.6), 0.05, 6) + arc(16.0, 10.6, 4.6, 180, 360, 24)[1:] + line((20.6, 10.6), (20.6, 14.6), 0.05, 6)[1:]
    ps.append(stroke(shackle, w=2.1, seed=602, press=0.25, smooth=1, step=0.5))
    ps.append(dot(16.0, 19.6, 1.55))
    ps.append(stroke(line((16.0, 20.8), (16.1, 23.8), 0.0, 5), w=1.6, wmin=0.6, seed=603, smooth=0, step=0.3, press=0.2))
    return ps
NEW['lock'] = lock()


def stadium(cx, cy, half, r, ang_deg, start=0.15, overlap=0.08):
    # a rounded link, drawn as one loop that overshoots its start like the pen circles
    pts = line((-half, -r), (half, -r), 0.05, 10) + arc(half, 0, r, 270, 450, 14)[1:] + line((half, r), (-half, r), 0.05, 10)[1:] + arc(-half, 0, r, 90, 270, 14)[1:]
    n = len(pts)
    s = int(start * n)
    seq = pts[s:] + pts[1:s + int(overlap * n)]
    a = math.radians(ang_deg)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in seq]


def link():
    return [stroke(stadium(11.9, 20.1, 3.1, 4.0, -45, 0.62), w=2.1, seed=611, press=0.2, smooth=1, step=0.6),
            stroke(stadium(20.1, 11.9, 3.1, 4.0, -45, 0.12), w=2.1, seed=612, press=0.2, smooth=1, step=0.6)]
NEW['link'] = link()


def archive():
    ps = [stroke(rrect(4.8, 7.0, 27.2, 12.6, 1.6, 0.4, 0.06), w=2.1, seed=621, press=0.2, smooth=1)]
    body = line((7.0, 13.0), (7.2, 23.6), -0.1, 10) + arc(9.6, 23.6, 2.4, 180, 90, 8)[1:] + line((9.6, 26.0), (22.4, 26.1), 0.12, 12)[1:] + arc(22.4, 23.6, 2.4, 90, 0, 8)[1:] + line((24.8, 23.6), (25.0, 13.0), -0.1, 10)[1:]
    ps.append(stroke(body, w=2.2, seed=622, press=0.25, smooth=1, step=0.6))
    ps.append(stroke(line((12.6, 17.2), (19.4, 17.1), 0.1), w=1.7, wmin=0.55, seed=623))
    return ps
NEW['archive'] = archive()


def tray(seed):
    pts = line((5.8, 17.4), (5.9, 24.2), -0.08, 8) + arc(8.2, 24.2, 2.3, 180, 90, 8)[1:] + line((8.2, 26.5), (23.8, 26.6), 0.12, 12)[1:] + arc(23.8, 24.2, 2.3, 90, 0, 8)[1:] + line((26.1, 24.2), (26.2, 17.4), -0.08, 8)[1:]
    return stroke(pts, w=2.1, seed=seed, press=0.25, smooth=1, step=0.6)


def arrow(up, seed):
    if up:
        shaft = line((16.0, 20.6), (16.1, 5.4), 0.15)
        head = poly((11.2, 10.0), (16.1, 5.2), (21.0, 10.0), n=8)
    else:
        shaft = line((16.1, 4.6), (16.0, 19.8), -0.15)
        head = poly((11.2, 15.2), (16.0, 20.0), (20.9, 15.2), n=8)
    return [stroke(shaft, w=2.0, wmin=0.55, seed=seed, press=0.25), stroke(head, w=2.0, wmin=0.5, seed=seed + 1, press=0.4, smooth=1, step=0.5)]


NEW['export'] = [tray(631)] + arrow(True, 632)
NEW['import'] = [tray(641)] + arrow(False, 642)


def trash():
    ps = [stroke(line((5.6, 9.6), (26.4, 9.3), 0.2), w=2.1, seed=651, press=0.25)]
    ps.append(stroke(poly((12.6, 9.2), (13.2, 5.8), (18.8, 5.8), (19.4, 9.2), n=6), w=1.6, wmin=0.5, seed=652, press=0.3, smooth=1, step=0.5))
    can = line((8.4, 10.2), (9.8, 24.6), 0.1, 10) + arc(12.0, 24.6, 2.2, 180, 90, 8)[1:] + line((12.0, 26.8), (20.0, 26.8), 0.1, 8)[1:] + arc(20.0, 24.6, 2.2, 90, 0, 8)[1:] + line((22.2, 24.6), (23.6, 10.2), 0.1, 10)[1:]
    ps.append(stroke(can, w=2.2, seed=653, press=0.22, smooth=1, step=0.6))
    ps.append(stroke(line((13.6, 13.8), (14.0, 22.6), 0.0, 8), w=1.3, wmin=0.45, seed=654))
    ps.append(stroke(line((18.4, 13.8), (18.0, 22.6), 0.0, 8), w=1.3, wmin=0.45, seed=655))
    return ps
NEW['trash'] = trash()


def page():
    sheet = poly((19.0, 4.8), (8.8, 4.9), (8.6, 27.2), (23.6, 27.1), (23.6, 9.6), (19.0, 4.8), (19.0, 9.8), (23.2, 9.8), n=10, bows=[0.1, -0.1, 0.1, -0.1, 0, 0, 0])
    ps = [stroke(sheet, w=2.0, seed=661, press=0.18, smooth=1, step=0.5)]
    for i, (y, x1) in enumerate(((15.0, 20.2), (19.0, 20.2), (23.0, 16.8))):
        ps.append(stroke(line((12.2, y), (x1, y - 0.1), 0.08, 8), w=1.25, wmin=0.45, seed=662 + i))
    return ps
NEW['page'] = page()

NEW['minus'] = [stroke(line((9.0, 16.2), (23.0, 15.9), 0.2), w=2.1, wmin=0.6, seed=671, press=0.3)]
NEW['plus'] = [stroke(line((9.0, 16.2), (23.0, 15.9), 0.2), w=2.1, wmin=0.6, seed=672, press=0.3),
               stroke(line((16.1, 9.0), (15.9, 23.0), -0.2), w=2.1, wmin=0.6, seed=673, press=0.3)]

S.SCALE[0] = 1.0

if __name__ == '__main__':
    base = {k: ICONS[k] for k in ('settings', 'slope', 'weather-clear', 'weather-cloudy', 'weather-rain', 'body-age', 'todays-road', 'focus', 'check-in', 'info', 'close', 'chevron')}
    base.update(NEW)
    extra = {k: EXTRA[k] for k in ('grabber', 'tier-flat', 'tier-gentle', 'tier-uphill', 'tier-steep', 'ring', 'hill', 'walker')}
    json.dump({'icons': base, 'extra': extra, 'new': list(NEW)}, open(sys.argv[1], 'w'))
    print(len(base), 'icons;', sum(len(''.join(v)) for v in NEW.values()), 'new chars')
