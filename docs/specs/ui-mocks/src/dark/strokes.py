"""Field Notebook direction: hand-inked tapered-stroke SVG paths.

Each stroke is a centerline (polyline / Catmull-Rom / arc), lightly smoothed,
resampled, then offset into a closed filled outline whose width follows a
pen-pressure profile (heavier just after pen-down, lifting at the end) with a
small deterministic wobble so no two strokes look stamped.
"""
import math, json, sys

def catmull(pts, n=10):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i-1], P[i], P[i+1], P[i+2]
        for k in range(n):
            t = k / n
            t2, t3 = t*t, t*t*t
            x = 0.5*((2*p1[0]) + (-p0[0]+p2[0])*t + (2*p0[0]-5*p1[0]+4*p2[0]-p3[0])*t2 + (-p0[0]+3*p1[0]-3*p2[0]+p3[0])*t3)
            y = 0.5*((2*p1[1]) + (-p0[1]+p2[1])*t + (2*p0[1]-5*p1[1]+4*p2[1]-p3[1])*t2 + (-p0[1]+3*p1[1]-3*p2[1]+p3[1])*t3)
            out.append((x, y))
    out.append(pts[-1])
    return out

def arc(cx, cy, r, a0, a1, n=40, wob=0.0, ry=None):
    ry = r if ry is None else ry
    out = []
    for k in range(n+1):
        a = math.radians(a0 + (a1-a0)*k/n)
        rr = 1 + wob*math.sin(2*a + 0.7)
        out.append((cx + r*rr*math.cos(a), cy + ry*rr*math.sin(a)))
    return out

def line(p, q, bow=0.0, n=12):
    dx, dy = q[0]-p[0], q[1]-p[1]
    L = math.hypot(dx, dy) or 1
    nx, ny = -dy/L, dx/L
    out = []
    for k in range(n+1):
        t = k/n
        b = bow*math.sin(math.pi*t)
        out.append((p[0]+dx*t+nx*b, p[1]+dy*t+ny*b))
    return out

def chaikin(pts, it=2):
    for _ in range(it):
        new = [pts[0]]
        for i in range(len(pts)-1):
            p, q = pts[i], pts[i+1]
            new.append((0.75*p[0]+0.25*q[0], 0.75*p[1]+0.25*q[1]))
            new.append((0.25*p[0]+0.75*q[0], 0.25*p[1]+0.75*q[1]))
        new.append(pts[-1])
        pts = new
    return pts

def resample(pts, step):
    d = [0.0]
    for i in range(1, len(pts)):
        d.append(d[-1] + math.hypot(pts[i][0]-pts[i-1][0], pts[i][1]-pts[i-1][1]))
    total = d[-1]
    n = max(4, int(total/step))
    out = []
    j = 0
    for k in range(n+1):
        s = total*k/n
        while j < len(d)-2 and d[j+1] < s:
            j += 1
        seg = d[j+1]-d[j] or 1
        t = (s-d[j])/seg
        out.append((pts[j][0]+(pts[j+1][0]-pts[j][0])*t, pts[j][1]+(pts[j+1][1]-pts[j][1])*t))
    return out, total

SCALE = [1.0]

def stroke(pts, w=2.2, wmin=0.55, seed=1, step=1.0, smooth=1, press=0.3, wobble=0.045):
    w *= SCALE[0]; wmin *= min(1.0, SCALE[0] + 0.1)
    if smooth:
        pts = chaikin(pts, smooth)
    pts, total = resample(pts, step)
    n = len(pts)
    L, R = [], []
    for i, p in enumerate(pts):
        t = i/(n-1)
        a = pts[max(0, i-1)]; b = pts[min(n-1, i+1)]
        dx, dy = b[0]-a[0], b[1]-a[1]
        m = math.hypot(dx, dy) or 1
        nx, ny = -dy/m, dx/m
        if t < press:
            prof = math.sin((t/press)*math.pi/2)**0.8
        else:
            prof = math.cos(((t-press)/(1-press))*math.pi/2)**0.55
        ww = wmin + (w-wmin)*prof
        ww *= 1 + wobble*math.sin(t*total*0.9 + seed*1.7)
        jit = 0.06*math.sin(t*total*0.6 + seed)
        cx, cy = p[0]+nx*jit, p[1]+ny*jit
        L.append((cx+nx*ww/2, cy+ny*ww/2))
        R.append((cx-nx*ww/2, cy-ny*ww/2))
    def cap(c, a_pt, b_pt, steps=4):
        cx, cy = c
        r = math.hypot(a_pt[0]-cx, a_pt[1]-cy)
        a0 = math.atan2(a_pt[1]-cy, a_pt[0]-cx)
        a1 = math.atan2(b_pt[1]-cy, b_pt[0]-cx)
        da = a1 - a0
        while da <= 0: da += 2*math.pi
        if da > math.pi: da -= 2*math.pi
        return [(cx + r*math.cos(a0 + da*k/steps), cy + r*math.sin(a0 + da*k/steps)) for k in range(1, steps)]
    ring = L + cap(pts[-1], L[-1], R[-1]) + R[::-1] + cap(pts[0], R[0], L[0])
    return poly_to_path(ring)

def poly_to_path(ring, prec=1):
    f = lambda v: ('%.*f' % (prec, v)).rstrip('0').rstrip('.')
    n = len(ring)
    mids = [((ring[i][0]+ring[(i+1)%n][0])/2, (ring[i][1]+ring[(i+1)%n][1])/2) for i in range(n)]
    d = 'M%s %s' % (f(mids[-1][0]), f(mids[-1][1]))
    for i in range(n):
        d += 'Q%s %s %s %s' % (f(ring[i][0]), f(ring[i][1]), f(mids[i][0]), f(mids[i][1]))
    return d + 'Z'

def dot(cx, cy, r):
    f = lambda v: ('%.2f' % v).rstrip('0').rstrip('.')
    return 'M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0Z' % (f(cx-r), f(cy), f(r), f(r), f(2*r), f(r), f(r), f(-2*r))

def rrect(x0, y0, x1, y1, r, start=0.5, overlap=0.06):
    seq = []
    seq += line((x0+r, y0), (x1-r, y0), 0.12, 16)
    seq += arc(x1-r, y0+r, r, 270, 360, 8)
    seq += line((x1, y0+r), (x1, y1-r), -0.15, 16)
    seq += arc(x1-r, y1-r, r, 0, 90, 8)
    seq += line((x1-r, y1), (x0+r, y1), 0.1, 16)
    seq += arc(x0+r, y1-r, r, 90, 180, 8)
    seq += line((x0, y1-r), (x0, y0+r), -0.12, 16)
    seq += arc(x0+r, y0+r, r, 180, 270, 8)
    n = len(seq)
    s = int(start*16)
    extra = int(overlap*n)
    return seq[s:] + seq[:s+extra]

ICONS = {}
SCALE[0] = 0.8

def settings():
    ps = []
    ps.append(stroke(line((5.5, 9.5), (17.0, 9.7), 0.25), w=2.1, seed=1))
    ps.append(stroke(line((22.9, 9.8), (26.5, 9.6), 0.1), w=2.0, seed=2))
    ps.append(stroke(arc(20.0, 9.7, 2.9, 200, 200+380, 40, 0.03), w=1.9, seed=3, press=0.2))
    ps.append(stroke(line((5.5, 16.1), (8.1, 16.0), 0.1), w=2.0, seed=4))
    ps.append(stroke(line((14.0, 16.0), (26.5, 16.2), -0.25), w=2.1, seed=5))
    ps.append(stroke(arc(11.0, 16.0, 2.9, 20, 20+380, 40, 0.03), w=1.9, seed=6, press=0.2))
    ps.append(stroke(line((5.5, 22.4), (20.0, 22.6), 0.25), w=2.1, seed=7))
    ps.append(stroke(line((25.9, 22.6), (26.6, 22.6), 0.0, 4), w=1.8, wmin=1.0, seed=8))
    ps.append(stroke(arc(23.0, 22.5, 2.9, 250, 250+380, 40, 0.03), w=1.9, seed=9, press=0.2))
    return ps
ICONS['settings'] = settings()

def slope():
    ps = []
    ps.append(stroke(line((3.5, 25.6), (28.5, 25.3), 0.2), w=1.9, seed=11))
    ps.append(stroke(catmull([(4.5, 25.2), (12, 20.8), (20, 14.8), (27.6, 7.6)], 8), w=2.4, seed=12, press=0.25))
    ps.append(stroke(arc(4.6, 25.4, 7.6, 0, -33, 16), w=1.25, wmin=0.45, seed=13, smooth=0))
    ps.append(dot(19.6, 11.6, 1.7))
    return ps
ICONS['slope'] = slope()

def clear():
    ps = [stroke(arc(16, 16, 5.6, -100, -100+385, 50, 0.03), w=2.2, seed=21, press=0.2)]
    for i, a in enumerate(range(0, 360, 45)):
        r0, r1 = (8.9, 12.9) if i % 2 == 0 else (9.1, 11.7)
        ra = math.radians(a - 4)
        ps.append(stroke(line((16+r0*math.cos(ra), 16+r0*math.sin(ra)), (16+r1*math.cos(ra), 16+r1*math.sin(ra)), 0.0, 6),
                         w=1.7, wmin=0.6, seed=22+i, step=0.4, smooth=0))
    return ps
ICONS['weather-clear'] = clear()

def cloud_parts(sx=1.0, sy=1.0, ox=0.0, oy=0.0, seed=31):
    T = lambda pts: [(ox + 16 + (x-16)*sx, oy + 16 + (y-16)*sy) for x, y in pts]
    ps = []
    ps.append(stroke(T(arc(10.4, 19.6, 3.8, 95, 300, 30, 0.02)), w=2.1, seed=seed, press=0.3))
    ps.append(stroke(T(arc(16.8, 15.8, 5.5, 172, 344, 34, 0.02)), w=2.3, seed=seed+1, press=0.35))
    ps.append(stroke(T(arc(22.5, 19.3, 4.0, 245, 452, 30, 0.02)), w=2.1, seed=seed+2, press=0.3))
    ps.append(stroke(T(line((23.4, 23.3), (9.6, 23.4), 0.15)), w=1.9, seed=seed+3, press=0.25))
    return ps
ICONS['weather-cloudy'] = cloud_parts(1.14, 1.14, 0.0, 0.6)

def rain():
    ps = cloud_parts(0.92, 0.92, 0.0, -3.4, seed=41)
    for i, x in enumerate((11.2, 16.4, 21.6)):
        ps.append(stroke(line((x, 23.6), (x-1.5, 28.0), 0.0, 6), w=1.9, wmin=0.6, seed=45+i, step=0.4, smooth=0, press=0.2))
    return ps
ICONS['weather-rain'] = rain()

def backpack():
    ps = []
    ps.append(stroke(rrect(8.6, 10.2, 23.4, 28.2, 4.4, 0.4, 0.07), w=2.2, seed=51, press=0.2, smooth=1))
    ps.append(stroke(arc(16, 10.4, 3.1, 175, 365, 20, 0.02), w=1.9, seed=52, press=0.3))
    ps.append(stroke(rrect(11.6, 18.6, 20.4, 25.0, 1.8, 0.2, 0.05), w=1.6, wmin=0.5, seed=53, press=0.25))
    ps.append(stroke(line((11.4, 15.0), (20.6, 15.1), 0.15), w=1.25, wmin=0.45, seed=54))
    return ps
ICONS['body-age'] = backpack()

def road():
    ps = []
    ps.append(stroke(catmull([(4.6, 27.6), (8.6, 24.0), (13.0, 22.8), (16.4, 20.6)], 10), w=2.3, seed=61, press=0.3))
    ps.append(dot(18.4, 19.0, 1.95))
    ahead = catmull([(18.4, 19.0), (21.6, 15.6), (23.0, 11.4), (25.0, 7.8), (27.6, 4.8)], 12)
    ahead, tot = resample(ahead, 0.25)
    n = len(ahead)
    for i, (a, b) in enumerate(((0.16, 0.34), (0.48, 0.64), (0.78, 0.9))):
        seg = ahead[int(a*n):int(b*n)]
        ps.append(stroke(seg, w=1.75 - 0.25*i, wmin=0.6, seed=62+i, step=0.35, smooth=0, press=0.4))
    return ps
ICONS['todays-road'] = road()

def book():
    ps = []
    ps.append(stroke(line((16.0, 9.6), (16.0, 26.0), 0.2), w=1.8, seed=71))
    left = catmull([(15.6, 10.2), (11.6, 8.2), (7.4, 8.0), (4.6, 9.0)], 8) + line((4.6, 9.0), (4.6, 23.6), -0.2, 10)[1:] + catmull([(4.6, 23.6), (8.0, 22.6), (12.0, 23.0), (15.6, 25.4)], 8)[1:]
    right = catmull([(16.4, 10.2), (20.4, 8.2), (24.6, 8.0), (27.4, 9.0)], 8) + line((27.4, 9.0), (27.4, 23.6), 0.2, 10)[1:] + catmull([(27.4, 23.6), (24.0, 22.6), (20.0, 23.0), (16.4, 25.4)], 8)[1:]
    ps.append(stroke(left, w=2.15, seed=72, press=0.22, smooth=1))
    ps.append(stroke(right, w=2.15, seed=73, press=0.22, smooth=1))
    ps.append(stroke(line((19.2, 13.4), (24.6, 12.7), 0.15), w=1.15, wmin=0.4, seed=74))
    ps.append(stroke(line((19.2, 17.0), (23.4, 16.6), 0.1), w=1.15, wmin=0.4, seed=75))
    return ps
ICONS['focus'] = book()

def checkin():
    ps = []
    d = (1/math.sqrt(2), -1/math.sqrt(2))
    nrm = (1/math.sqrt(2), 1/math.sqrt(2))
    T = (12.6, 20.4)
    P = lambda s, o: (T[0]+d[0]*s+nrm[0]*o, T[1]+d[1]*s+nrm[1]*o)
    hw = 2.35
    body = [P(0, 0), P(4.4, hw), P(16.0, hw), P(16.0, -hw), P(4.4, -hw), P(0, 0)]
    pts = []
    for i in range(len(body)-1):
        seg = line(body[i], body[i+1], 0.05, 10)
        pts += seg if i == 0 else seg[1:]
    pts += line(P(0, 0), P(1.4, hw*0.32), 0, 3)[1:]
    ps.append(stroke(pts, w=1.95, seed=81, press=0.2, smooth=1, step=0.5))
    ps.append(stroke(line(P(4.4, hw), P(4.4, -hw), 0.0, 6), w=1.2, wmin=0.5, seed=82, smooth=0, step=0.35))
    ps.append(stroke(line(P(13.4, hw), P(13.4, -hw), 0.0, 6), w=1.2, wmin=0.5, seed=83, smooth=0, step=0.35))
    wave = catmull([(3.4, 27.0), (5.6, 24.8), (8.0, 27.2), (10.4, 25.0), (12.4, 26.6), (14.6, 25.4)], 10)
    ps.append(stroke(wave, w=1.85, seed=84, press=0.3, step=0.5))
    return ps
ICONS['check-in'] = checkin()

def info():
    ps = [stroke(arc(16, 16, 10.2, -70, -70+382, 66, 0.02), w=2.0, seed=91, press=0.2)]
    ps.append(dot(16.1, 11.0, 1.5))
    ps.append(stroke(line((15.9, 14.8), (16.1, 21.8), 0.12), w=2.1, wmin=0.8, seed=92, press=0.15))
    return ps
ICONS['info'] = info()

ICONS['close'] = [stroke(line((9.5, 9.8), (22.4, 22.2), 0.3), w=2.2, seed=101), stroke(line((22.2, 9.6), (9.8, 22.4), -0.2), w=2.1, seed=102)]
ICONS['chevron'] = [stroke(line((12.6, 8.6), (19.8, 16.0), 0.1, 10) + line((19.8, 16.0), (12.8, 23.4), 0.1, 10)[1:], w=2.1, seed=111, smooth=1, press=0.3)]

SCALE[0] = 1.0
EXTRA = {}
EXTRA['grabber'] = [stroke(line((2, 3.2), (38, 2.8), 0.3, 20), w=3.0, wmin=1.2, seed=121, press=0.3)]
for name, rise in (('flat', 3.2), ('gentle', 8.0), ('uphill', 13.5), ('steep', 19.0)):
    EXTRA['tier-'+name] = [stroke(line((2.5, 21.2), (37.5, 21.0), 0.15, 14), w=1.7, seed=130),
                           stroke(catmull([(3.5, 20.8), (20, 20.8 - rise*0.5), (36.5, 20.8 - rise)], 10), w=2.2, seed=131 + int(rise), press=0.25)]
EXTRA['ring'] = [stroke(arc(48, 30.5, 43.5, 200, 200+392, 90, 0.035, ry=26.5), w=2.1, wmin=0.5, seed=141, press=0.15, step=1.2)]
EXTRA['hill'] = [stroke(catmull([(-6, 254), (60, 234), (130, 200), (190, 156), (250, 118), (310, 92), (364, 80)], 14), w=1.9, wmin=0.4, seed=151, press=0.35, step=2.0, wobble=0.12)]
EXTRA['walker'] = [stroke(line((0.2, -8.0), (0.9, -3.6), 0.1, 6), w=1.7, wmin=0.9, seed=161, step=0.3, smooth=0),
                   stroke(line((0.9, -3.6), (-1.4, 0.2), 0.1, 5), w=1.3, wmin=0.6, seed=162, step=0.3, smooth=0),
                   stroke(line((0.9, -3.6), (2.6, -0.2), -0.1, 5), w=1.3, wmin=0.6, seed=163, step=0.3, smooth=0),
                   stroke(line((-1.0, -7.4), (-1.2, -4.6), 0.0, 5), w=2.2, wmin=1.6, seed=164, step=0.3, smooth=0)]
EXTRA['arrow'] = [stroke(catmull([(285, 30), (296, 33.5), (302.6, 46), (305.4, 64), (306, 83)], 10), w=1.5, wmin=0.45, seed=171, press=0.3, step=0.8),
                  stroke(line((308.9, 77.4), (306.1, 83.6), 0.0, 6), w=1.4, wmin=0.45, seed=172, step=0.3, smooth=0),
                  stroke(line((302.6, 77.8), (305.9, 83.6), 0.0, 6), w=1.4, wmin=0.45, seed=173, step=0.3, smooth=0)]


# ---------- nb-dark additions: same pen model, same grid ----------
SCALE[0] = 0.8
def check():
    pts = line((7.2, 16.4), (12.9, 22.6), 0.15, 10) + line((12.9, 22.6), (25.2, 8.6), -0.35, 16)[1:]
    return [stroke(pts, w=2.15, seed=181, smooth=1, press=0.22)]
ICONS['check'] = check()

def pending():
    # an open ring inked as four short dashes: "not drawn yet"
    ps = []
    for i, a in enumerate((-84, 6, 96, 186)):
        ps.append(stroke(arc(16, 16, 8.4, a, a + 50, 14, 0.02), w=2.0, wmin=0.55, seed=191 + i, press=0.3, smooth=0, step=0.4))
    return ps
ICONS['pending'] = pending()
SCALE[0] = 1.0

HILL_PTS = [(-6, 254), (60, 234), (130, 200), (190, 156), (250, 118), (310, 92), (364, 80)]
STEEP_PTS = [(-6, 280), (50, 266), (106, 234), (160, 184), (214, 126), (276, 70), (364, 22)]

def centerline(pts):
    c = chaikin(catmull(pts, 14), 1)
    r, tot = resample(c, 1.0)
    return r

def dashed(pts, dash=11, gap=7, seed=200):
    c = centerline(pts)
    out, i, k = [], 0, 0
    while i < len(c) - 4:
        seg = c[i:i + dash + 1]
        if len(seg) >= 5:
            out.append(stroke(seg, w=1.7, wmin=0.5, seed=seed + k, press=0.3, smooth=0, step=0.8, wobble=0.08))
        i += dash + gap; k += 1
    return out

def ground(pts):
    c = centerline(pts)
    ring = c + [(372, 320), (-14, 320)]
    return 'M' + 'L'.join('%.1f %.1f' % p for p in ring) + 'Z'

def samples(pts):
    c = centerline(pts)
    out = []
    for x in range(-6, 366, 2):
        best = min(range(len(c) - 1), key=lambda j: abs((c[j][0] + c[j + 1][0]) / 2 - x))
        a, b = c[best], c[best + 1]
        t = 0 if b[0] == a[0] else (x - a[0]) / (b[0] - a[0])
        out.append([x, round(a[1] + (b[1] - a[1]) * t, 1)])
    return out

def arrow_to(pts, seed):
    body = catmull(pts, 10)
    ps = [stroke(body, w=1.5, wmin=0.45, seed=seed, press=0.3, step=0.8)]
    ex, ey = pts[-1]; px, py = pts[-2]
    L = math.hypot(ex - px, ey - py); dx, dy = (ex - px) / L, (ey - py) / L
    nx, ny = -dy, dx
    for s, sd in ((1, 1), (-1, 2)):
        st = (ex - 6.2 * dx + s * 3.1 * nx, ey - 6.2 * dy + s * 3.1 * ny)
        ps.append(stroke(line(st, (ex, ey), 0.0, 6), w=1.4, wmin=0.45, seed=seed + sd, step=0.3, smooth=0))
    return ps

EXTRA['hill-dash'] = dashed(HILL_PTS)
EXTRA['hill-steep'] = [stroke(catmull(STEEP_PTS, 14), w=1.9, wmin=0.4, seed=152, press=0.35, step=2.0, wobble=0.12)]
EXTRA['hill-ground'] = [ground(HILL_PTS)]
EXTRA['head-ring'] = [stroke(arc(0, 0, 1.75, -100, -100 + 390, 30, 0.02), w=0.75, wmin=0.35, seed=211, press=0.2, step=0.2, smooth=0)]
# steep slope chart: note sits low-left, arrow runs up-right to the end dot
EXTRA['arrow-low'] = arrow_to([(293, 139.5), (302.5, 137.5), (308, 130.5), (309.8, 123), (310.2, 116.4)], 221)
LINES = {'gentle': samples(HILL_PTS), 'steep': samples(STEEP_PTS)}

json.dump({'icons': ICONS, 'extra': EXTRA, 'lines': LINES}, open(sys.argv[1], 'w'))
print(sum(len(''.join(v)) for v in ICONS.values()), 'icon chars;', sum(len(''.join(v)) for v in EXTRA.values()), 'extra chars')
