"""首页一组（样稿 home/strokes.py 第 140–261 行，逐字搬来）：11 个 32 格图标（笔压比例 0.8）与外框记号
grabber、四档坡度 tier-*、铅笔圈 ring（比例 1.0）。场景占位的 hill、walker 与图表箭头 arrow 不导出（画面归画师，handoff 第 2 节）；body-age，
the backpack, not since 25 December 2026: body age wears the heart.
"""
import math

from pen import APP, APP_WIDGET, Mark, arc, catmull, dot, line, resample, stroke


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


def slope():
    ps = []
    ps.append(stroke(line((3.5, 25.6), (28.5, 25.3), 0.2), w=1.9, seed=11))
    ps.append(stroke(catmull([(4.5, 25.2), (12, 20.8), (20, 14.8), (27.6, 7.6)], 8), w=2.4, seed=12, press=0.25))
    ps.append(stroke(arc(4.6, 25.4, 7.6, 0, -33, 16), w=1.25, wmin=0.45, seed=13, smooth=0))
    ps.append(dot(19.6, 11.6, 1.7))
    return ps


def clear():
    ps = [stroke(arc(16, 16, 5.6, -100, -100+385, 50, 0.03), w=2.2, seed=21, press=0.2)]
    for i, a in enumerate(range(0, 360, 45)):
        r0, r1 = (8.9, 12.9) if i % 2 == 0 else (9.1, 11.7)
        ra = math.radians(a - 4)
        ps.append(stroke(line((16+r0*math.cos(ra), 16+r0*math.sin(ra)), (16+r1*math.cos(ra), 16+r1*math.sin(ra)), 0.0, 6),
                         w=1.7, wmin=0.6, seed=22+i, step=0.4, smooth=0))
    return ps


def cloud_parts(sx=1.0, sy=1.0, ox=0.0, oy=0.0, seed=31):
    T = lambda pts: [(ox + 16 + (x-16)*sx, oy + 16 + (y-16)*sy) for x, y in pts]
    ps = []
    ps.append(stroke(T(arc(10.4, 19.6, 3.8, 95, 300, 30, 0.02)), w=2.1, seed=seed, press=0.3))
    ps.append(stroke(T(arc(16.8, 15.8, 5.5, 172, 344, 34, 0.02)), w=2.3, seed=seed+1, press=0.35))
    ps.append(stroke(T(arc(22.5, 19.3, 4.0, 245, 452, 30, 0.02)), w=2.1, seed=seed+2, press=0.3))
    ps.append(stroke(T(line((23.4, 23.3), (9.6, 23.4), 0.15)), w=1.9, seed=seed+3, press=0.25))
    return ps


def cloudy():
    return cloud_parts(1.14, 1.14, 0.0, 0.6)


def rain():
    ps = cloud_parts(0.92, 0.92, 0.0, -3.4, seed=41)
    for i, x in enumerate((11.2, 16.4, 21.6)):
        ps.append(stroke(line((x, 23.6), (x-1.5, 28.0), 0.0, 6), w=1.9, wmin=0.6, seed=45+i, step=0.4, smooth=0, press=0.2))
    return ps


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


def steps():
    """Two shoe prints, the left one ahead: a sole and its heel for each foot. Details' Steps card since 25 December 2026 (D-UI-28); no
    mock-up holds it, so its origin is `notes`."""
    ps = []
    for side, (dx, dy), seed in ((1, (0.0, 0.0), 151), (-1, (32.0, 4.9), 153)):
        P = lambda x, y: (dx + side*x, dy + y)
        toe = [P(12.9, 15.7), P(13.7, 12.6), P(13.9, 9.4), P(12.6, 6.0), P(10.1, 4.8), P(7.5, 6.1), P(6.1, 9.6), P(6.5, 13.0), P(7.7, 16.4)]
        ps.append(stroke(catmull(toe, 10) + line(P(7.7, 16.4), P(13.2, 15.6), 0.0, 8)[1:], w=2.1, seed=seed, press=0.2, step=0.6))
        heel = [P(8.0, 19.1), P(8.5, 21.6), P(10.7, 22.8), P(12.6, 21.4), P(12.9, 18.4)]
        ps.append(stroke(catmull(heel, 8) + line(P(12.9, 18.4), P(7.8, 19.2), 0.0, 8)[1:], w=2.0, seed=seed + 1, press=0.25, step=0.5))
    return ps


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


def info():
    ps = [stroke(arc(16, 16, 10.2, -70, -70+382, 66, 0.02), w=2.0, seed=91, press=0.2)]
    ps.append(dot(16.1, 11.0, 1.5))
    ps.append(stroke(line((15.9, 14.8), (16.1, 21.8), 0.12), w=2.1, wmin=0.8, seed=92, press=0.15))
    return ps


def close():
    return [stroke(line((9.5, 9.8), (22.4, 22.2), 0.3), w=2.2, seed=101), stroke(line((22.2, 9.6), (9.8, 22.4), -0.2), w=2.1, seed=102)]


def chevron():
    return [stroke(line((12.6, 8.6), (19.8, 16.0), 0.1, 10) + line((19.8, 16.0), (12.8, 23.4), 0.1, 10)[1:], w=2.1, seed=111, smooth=1, press=0.3)]


def grabber():
    return [stroke(line((2, 3.2), (38, 2.8), 0.3, 20), w=3.0, wmin=1.2, seed=121, press=0.3)]


def tier(rise):
    """坡度四档的小坡：同一条地平线（seed 130），坡线按档位抬高（seed 131 + 抬高的整数部分）。A negative rise is a downhill (Go's since
    2 December 2026, D-UI-24): the line starts high at the left and comes down to the horizon at the right, as Home's road falls the
    way the figure walks. A rise of 0 lies on the horizon (Steady's flat ground). The rising marks are drawn exactly as before."""
    def build():
        left, right = (20.8, 20.8 - rise) if rise >= 0 else (20.8 + rise, 20.8)
        return [stroke(line((2.5, 21.2), (37.5, 21.0), 0.15, 14), w=1.7, seed=130),
                stroke(catmull([(3.5, left), (20, 20.8 - abs(rise)*0.5), (36.5, right)], 10), w=2.2, seed=131 + int(abs(rise)), press=0.25)]
    return build


def ring():
    return [stroke(arc(48, 30.5, 43.5, 200, 200+392, 90, 0.035, ry=26.5), w=2.1, wmin=0.5, seed=141, press=0.15, step=1.2)]


ICON = ((32, 32), 0.8, 'icon')
MARKS = [
    Mark('settings', settings, *ICON, APP, 'home'),
    Mark('slope', slope, *ICON, APP, 'home'),
    Mark('weather-clear', clear, *ICON, APP_WIDGET, 'home'),
    Mark('weather-cloudy', cloudy, *ICON, APP_WIDGET, 'home'),
    Mark('weather-rain', rain, *ICON, APP_WIDGET, 'home'),
    Mark('todays-road', road, *ICON, APP, 'home'),
    Mark('steps', steps, *ICON, APP, 'notes'),
    Mark('focus', book, *ICON, APP, 'home'),
    Mark('check-in', checkin, *ICON, APP, 'home'),
    Mark('info', info, *ICON, APP, 'home'),
    Mark('close', close, *ICON, APP, 'home'),
    Mark('chevron', chevron, *ICON, APP, 'home'),
    Mark('grabber', grabber, (40, 6), 1.0, 'mark', APP, 'home'),
    # The four kinds of slope (D-UI-24): Go's downhill, Steady's flat ground, Care's uphill, Recover's very steep slope. Until
    # 2 December 2026: tier-flat (a rise of 3.2, Go), tier-gentle (8.0, Steady), tier-uphill, tier-steep.
    Mark('tier-downhill', tier(-9.0), (40, 24), 1.0, 'mark', APP, 'home'),
    Mark('tier-flat', tier(0.0), (40, 24), 1.0, 'mark', APP, 'home'),
    Mark('tier-uphill', tier(13.5), (40, 24), 1.0, 'mark', APP, 'home'),
    Mark('tier-steep', tier(19.0), (40, 24), 1.0, 'mark', APP, 'home'),
    # 样稿里横向拉伸着用（preserveAspectRatio="none"）：MarkImage 的 stretches 参数。
    Mark('ring', ring, (96, 60), 1.0, 'mark', APP, 'home'),
]
