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

json.dump({'icons': ICONS, 'extra': EXTRA}, open(sys.argv[1], 'w'))

# ---------------- nb-onboarding additions (same pen model, SCALE 0.8 like the shared icons) ----------------
SCALE[0] = 0.8
ONB = {}

def poly(*pts, n=10, bows=None):
    out = []
    for i in range(len(pts) - 1):
        b = bows[i] if bows else 0.0
        seg = line(pts[i], pts[i+1], b, n)
        out += seg if i == 0 else seg[1:]
    return out

ONB['back'] = [stroke(line((19.4, 8.6), (12.2, 16.0), -0.1, 10) + line((12.2, 16.0), (19.2, 23.4), -0.1, 10)[1:], w=2.1, seed=201, smooth=1, press=0.3)]

def heart():
    pts = []
    for k in range(0, 97):
        t = 0.16 + (2*math.pi + 0.30) * k / 96
        X = 16*math.sin(t)**3
        Y = -(13*math.cos(t) - 5*math.cos(2*t) - 2*math.cos(3*t) - math.cos(4*t))
        pts.append((16 + 0.6*X, 15.4 + 0.6*Y))
    return [stroke(pts, w=2.2, seed=211, press=0.18, smooth=1, step=0.8)]
ONB['heart'] = heart()

def walk():
    ps = [dot(17.6, 6.9, 2.05)]
    ps.append(stroke(catmull([(17.0, 10.6), (16.6, 14.2), (15.6, 18.6)], 8), w=2.3, seed=221, press=0.25))
    ps.append(stroke(catmull([(15.6, 18.8), (13.8, 22.4), (11.2, 26.6)], 8), w=2.1, seed=222, press=0.3))
    ps.append(stroke(catmull([(15.8, 18.8), (18.6, 22.2), (18.4, 26.8)], 8), w=2.1, seed=223, press=0.3))
    ps.append(stroke(catmull([(16.8, 12.2), (14.2, 14.8), (12.0, 17.8)], 8), w=1.8, wmin=0.5, seed=224, press=0.3))
    ps.append(stroke(catmull([(17.0, 12.4), (19.4, 14.6), (21.0, 17.4)], 8), w=1.8, wmin=0.5, seed=225, press=0.3))
    return ps
ONB['walk'] = walk()

def run():
    ps = [dot(21.0, 6.6, 2.05)]
    ps.append(stroke(catmull([(19.6, 10.2), (17.8, 13.6), (15.2, 17.6)], 8), w=2.3, seed=231, press=0.25))
    ps.append(stroke(catmull([(15.2, 17.8), (19.4, 20.0), (18.0, 24.0), (19.6, 27.0)], 8), w=2.1, seed=232, press=0.3))
    ps.append(stroke(catmull([(15.0, 17.8), (11.6, 21.2), (6.6, 21.6)], 8), w=2.1, seed=233, press=0.3))
    ps.append(stroke(catmull([(18.8, 11.6), (22.2, 13.8), (25.2, 11.6)], 8), w=1.8, wmin=0.5, seed=234, press=0.3))
    ps.append(stroke(catmull([(18.6, 11.8), (14.6, 11.4), (11.6, 14.6)], 8), w=1.8, wmin=0.5, seed=235, press=0.3))
    return ps
ONB['run'] = run()

def moon():
    rot = math.radians(-18)
    R = lambda p: (16 + (p[0]-16)*math.cos(rot) - (p[1]-16)*math.sin(rot), 16 + (p[0]-16)*math.sin(rot) + (p[1]-16)*math.cos(rot))
    outer = arc(16, 16, 10.0, 300, 60 - 360 + 360, 1) # placeholder
    outer = [ (16 + 10.0*math.cos(math.radians(a)), 16 + 10.0*math.sin(math.radians(a))) for a in [300 - k*240/48 for k in range(49)] ]
    cx, cy = 23.2, 16.0
    p0 = (16 + 10*math.cos(math.radians(60)), 16 + 10*math.sin(math.radians(60)))
    p1 = (16 + 10*math.cos(math.radians(300)), 16 + 10*math.sin(math.radians(300)))
    r = math.hypot(p0[0]-cx, p0[1]-cy)
    a0 = math.degrees(math.atan2(p0[1]-cy, p0[0]-cx))
    a1 = math.degrees(math.atan2(p1[1]-cy, p1[0]-cx)) + 360 if math.degrees(math.atan2(p1[1]-cy, p1[0]-cx)) < a0 else math.degrees(math.atan2(p1[1]-cy, p1[0]-cx))
    inner = [(cx + r*math.cos(math.radians(a)), cy + r*math.sin(math.radians(a))) for a in [a0 + k*(a1-a0)/36 for k in range(37)]]
    pts = [R(p) for p in outer + inner[1:] + outer[1:4]]
    return [stroke(pts, w=2.2, seed=241, press=0.2, smooth=1, step=0.8)]
ONB['moon'] = moon()

def person():
    ps = [stroke(arc(16, 10.8, 4.5, 250, 250+385, 40, 0.03), w=2.1, seed=251, press=0.2)]
    ps.append(stroke(arc(16, 27.6, 9.0, 186, 354, 34, 0.0, ry=9.6), w=2.2, seed=252, press=0.3))
    return ps
ONB['person'] = person()

def watch():
    ps = [stroke(rrect(9.8, 9.4, 22.2, 22.6, 3.8, 0.3, 0.07), w=2.2, seed=261, press=0.2, smooth=1)]
    ps.append(stroke(poly((12.4, 9.0), (13.2, 4.4), (18.8, 4.4), (19.6, 9.0), n=6), w=1.8, wmin=0.5, seed=262, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(poly((12.4, 23.0), (13.2, 27.6), (18.8, 27.6), (19.6, 23.0), n=6), w=1.8, wmin=0.5, seed=263, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(line((22.6, 13.6), (24.4, 13.6), 0.0, 4), w=1.9, wmin=1.0, seed=264, smooth=0, step=0.3))
    return ps
ONB['watch'] = watch()

def band():
    ps = []
    left = line((11.4, 13.5), (5.6, 13.6), 0.05, 8) + arc(5.6, 16.3, 2.7, 270, 90, 16)[1:] + line((5.6, 19.0), (11.4, 19.1), 0.05, 8)[1:]
    right = line((20.6, 13.5), (26.4, 13.6), -0.05, 8) + arc(26.4, 16.3, 2.7, -90, 90, 16)[1:] + line((26.4, 19.0), (20.6, 19.1), -0.05, 8)[1:]
    ps.append(stroke(left, w=1.9, seed=271, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(right, w=1.9, seed=272, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(rrect(11.6, 10.6, 20.4, 22.0, 2.8, 0.3, 0.07), w=2.2, seed=273, press=0.2, smooth=1))
    return ps
ONB['band'] = band()

def phone():
    ps = [stroke(rrect(10.2, 4.4, 21.8, 27.6, 3.6, 0.3, 0.07), w=2.2, seed=281, press=0.2, smooth=1)]
    ps.append(stroke(line((14.4, 7.8), (17.6, 7.8), 0.0, 6), w=1.6, wmin=0.7, seed=282, smooth=0, step=0.3))
    return ps
ONB['phone'] = phone()

def globe():
    ps = [stroke(arc(16, 16, 10.4, -80, -80+384, 66, 0.02), w=2.1, seed=291, press=0.2)]
    ps.append(stroke(arc(16, 16, 4.6, -96, -96+372, 44, 0.02, ry=10.2), w=1.4, wmin=0.45, seed=292, press=0.25))
    ps.append(stroke(line((6.2, 16.2), (25.8, 15.8), 0.15), w=1.4, wmin=0.45, seed=293))
    return ps
ONB['globe'] = globe()



def calendar():
    ps = [stroke(rrect(5.6, 8.0, 26.4, 26.8, 2.8, 0.3, 0.07), w=2.2, seed=311, press=0.2, smooth=1)]
    ps.append(stroke(line((6.0, 13.6), (26.0, 13.4), 0.15), w=1.5, wmin=0.5, seed=312))
    ps.append(stroke(line((11.2, 4.8), (11.2, 10.4), 0.0, 6), w=1.9, wmin=0.7, seed=313, smooth=0, step=0.35))
    ps.append(stroke(line((20.8, 4.8), (20.8, 10.4), 0.0, 6), w=1.9, wmin=0.7, seed=314, smooth=0, step=0.35))
    ps.append(dot(20.6, 20.6, 1.75))
    return ps
ONB['calendar'] = calendar()

ONB['pulse'] = [stroke(poly((3.6, 17.2), (10.0, 17.0), (12.4, 11.0), (16.2, 24.6), (19.6, 7.6), (22.2, 17.4), (28.4, 17.2), n=8), w=2.2, seed=321, press=0.2, smooth=1, step=0.5)]

ONB['check'] = [stroke(poly((7.4, 16.6), (13.2, 22.8), (25.0, 9.2), n=12, bows=[0.2, -0.4]), w=2.4, seed=331, press=0.35, smooth=1, step=0.6)]

def tag():
    ang = math.radians(-40)
    def T(p):
        x, y = p
        return (17.4 + x*math.cos(ang) - y*math.sin(ang), 17.0 + x*math.sin(ang) + y*math.cos(ang))
    shape = poly((-11.0, 0.0), (-5.4, -5.6), (9.6, -5.6), (9.6, 5.6), (-5.4, 5.6), (-11.0, 0.0), (-8.6, -2.4), n=8)
    ps = [stroke([T(p) for p in shape], w=2.1, seed=341, press=0.2, smooth=1, step=0.6)]
    ps.append(dot(*T((-5.0, 0.0)), 1.6))
    return ps
ONB['tag'] = tag()

def pause():
    ps = [stroke(arc(16, 16, 10.4, -80, -80+384, 66, 0.02), w=2.1, seed=351, press=0.2)]
    ps.append(stroke(line((13.4, 11.4), (13.4, 20.8), 0.1), w=2.1, wmin=0.7, seed=352))
    ps.append(stroke(line((18.6, 11.4), (18.6, 20.8), -0.1), w=2.1, wmin=0.7, seed=353))
    return ps
ONB['pause'] = pause()

def card():
    ps = [stroke(rrect(4.4, 8.0, 27.6, 24.0, 2.8, 0.3, 0.07), w=2.2, seed=361, press=0.2, smooth=1)]
    ps.append(stroke(line((4.8, 13.0), (27.2, 12.8), 0.1), w=2.4, wmin=0.9, seed=362))
    ps.append(stroke(line((8.4, 19.2), (14.6, 19.2), 0.05), w=1.5, wmin=0.5, seed=363))
    return ps
ONB['card'] = card()

SCALE[0] = 1.0
ONBX = {}
# pencil arrows for the tour annotations, in the scene's 358 x 288 space
def pencil_arrow(pts, head_len=6.5, seed=401):
    body = catmull(pts, 10)
    s = [stroke(body, w=1.5, wmin=0.45, seed=seed, press=0.3, step=0.8)]
    (x1, y1), (x0, y0) = body[-1], body[-4]
    a = math.atan2(y1 - y0, x1 - x0)
    for k, da in enumerate((2.55, -2.55)):
        hx, hy = x1 + head_len*math.cos(a + da), y1 + head_len*math.sin(a + da)
        s.append(stroke(line((hx, hy), (x1, y1), 0.0, 6), w=1.4, wmin=0.45, seed=seed+1+k, step=0.3, smooth=0))
    return s
ONBX['arrow-slope'] = pencil_arrow([(114, 150), (128, 157), (136, 170), (138, 186)], seed=401)
ONBX['arrow-sky'] = pencil_arrow([(220, 98), (240, 93), (262, 85), (279, 72)], seed=411)
ONBX['arrow-tap'] = pencil_arrow([(226, 92), (219, 108), (206, 125), (191, 140)], seed=421)
json.dump({'icons': ONB, 'extra': ONBX}, open(sys.argv[2], 'w'))

print(sum(len(''.join(v)) for v in ICONS.values()), 'icon chars;', sum(len(''.join(v)) for v in EXTRA.values()), 'extra chars')
