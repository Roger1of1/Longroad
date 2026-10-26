"""引导与设置的一组（32 格，笔压比例 0.8；样稿 onboarding/strokes.py 第 272 行起，store/store_marks.py 第一部分是同一几何、同一种子的重画）。

walk / run 不在这里：D-UI-10 第 19 条取专注样稿的主角（marks_figures.py），引导样稿的火柴人只留在样稿里（地图 C2）。
moon() 去掉了样稿里一句没用的占位赋值（`outer = arc(...)  # placeholder`，下一句就覆盖了它；arc() 没有副作用，路径不变）。
"""
import math

from pen import APP, Mark, arc, dot, line, poly, rrect, stroke


def back():
    return [stroke(line((19.4, 8.6), (12.2, 16.0), -0.1, 10) + line((12.2, 16.0), (19.2, 23.4), -0.1, 10)[1:], w=2.1, seed=201, smooth=1, press=0.3)]


def heart():
    pts = []
    for k in range(0, 97):
        t = 0.16 + (2*math.pi + 0.30) * k / 96
        X = 16*math.sin(t)**3
        Y = -(13*math.cos(t) - 5*math.cos(2*t) - 2*math.cos(3*t) - math.cos(4*t))
        pts.append((16 + 0.6*X, 15.4 + 0.6*Y))
    return [stroke(pts, w=2.2, seed=211, press=0.18, smooth=1, step=0.8)]


def moon():
    rot = math.radians(-18)
    R = lambda p: (16 + (p[0]-16)*math.cos(rot) - (p[1]-16)*math.sin(rot), 16 + (p[0]-16)*math.sin(rot) + (p[1]-16)*math.cos(rot))
    outer = [(16 + 10.0*math.cos(math.radians(a)), 16 + 10.0*math.sin(math.radians(a))) for a in [300 - k*240/48 for k in range(49)]]
    cx, cy = 23.2, 16.0
    p0 = (16 + 10*math.cos(math.radians(60)), 16 + 10*math.sin(math.radians(60)))
    p1 = (16 + 10*math.cos(math.radians(300)), 16 + 10*math.sin(math.radians(300)))
    r = math.hypot(p0[0]-cx, p0[1]-cy)
    a0 = math.degrees(math.atan2(p0[1]-cy, p0[0]-cx))
    a1 = math.degrees(math.atan2(p1[1]-cy, p1[0]-cx)) + 360 if math.degrees(math.atan2(p1[1]-cy, p1[0]-cx)) < a0 else math.degrees(math.atan2(p1[1]-cy, p1[0]-cx))
    inner = [(cx + r*math.cos(math.radians(a)), cy + r*math.sin(math.radians(a))) for a in [a0 + k*(a1-a0)/36 for k in range(37)]]
    pts = [R(p) for p in outer + inner[1:] + outer[1:4]]
    return [stroke(pts, w=2.2, seed=241, press=0.2, smooth=1, step=0.8)]


def person():
    ps = [stroke(arc(16, 10.8, 4.5, 250, 250+385, 40, 0.03), w=2.1, seed=251, press=0.2)]
    ps.append(stroke(arc(16, 27.6, 9.0, 186, 354, 34, 0.0, ry=9.6), w=2.2, seed=252, press=0.3))
    return ps


def watch():
    ps = [stroke(rrect(9.8, 9.4, 22.2, 22.6, 3.8, 0.3, 0.07), w=2.2, seed=261, press=0.2, smooth=1)]
    ps.append(stroke(poly((12.4, 9.0), (13.2, 4.4), (18.8, 4.4), (19.6, 9.0), n=6), w=1.8, wmin=0.5, seed=262, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(poly((12.4, 23.0), (13.2, 27.6), (18.8, 27.6), (19.6, 23.0), n=6), w=1.8, wmin=0.5, seed=263, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(line((22.6, 13.6), (24.4, 13.6), 0.0, 4), w=1.9, wmin=1.0, seed=264, smooth=0, step=0.3))
    return ps


def band():
    ps = []
    left = line((11.4, 13.5), (5.6, 13.6), 0.05, 8) + arc(5.6, 16.3, 2.7, 270, 90, 16)[1:] + line((5.6, 19.0), (11.4, 19.1), 0.05, 8)[1:]
    right = line((20.6, 13.5), (26.4, 13.6), -0.05, 8) + arc(26.4, 16.3, 2.7, -90, 90, 16)[1:] + line((26.4, 19.0), (20.6, 19.1), -0.05, 8)[1:]
    ps.append(stroke(left, w=1.9, seed=271, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(right, w=1.9, seed=272, press=0.3, smooth=1, step=0.5))
    ps.append(stroke(rrect(11.6, 10.6, 20.4, 22.0, 2.8, 0.3, 0.07), w=2.2, seed=273, press=0.2, smooth=1))
    return ps


def phone():
    ps = [stroke(rrect(10.2, 4.4, 21.8, 27.6, 3.6, 0.3, 0.07), w=2.2, seed=281, press=0.2, smooth=1)]
    ps.append(stroke(line((14.4, 7.8), (17.6, 7.8), 0.0, 6), w=1.6, wmin=0.7, seed=282, smooth=0, step=0.3))
    return ps


def globe():
    ps = [stroke(arc(16, 16, 10.4, -80, -80+384, 66, 0.02), w=2.1, seed=291, press=0.2)]
    ps.append(stroke(arc(16, 16, 4.6, -96, -96+372, 44, 0.02, ry=10.2), w=1.4, wmin=0.45, seed=292, press=0.25))
    ps.append(stroke(line((6.2, 16.2), (25.8, 15.8), 0.15), w=1.4, wmin=0.45, seed=293))
    return ps


def calendar():
    ps = [stroke(rrect(5.6, 8.0, 26.4, 26.8, 2.8, 0.3, 0.07), w=2.2, seed=311, press=0.2, smooth=1)]
    ps.append(stroke(line((6.0, 13.6), (26.0, 13.4), 0.15), w=1.5, wmin=0.5, seed=312))
    ps.append(stroke(line((11.2, 4.8), (11.2, 10.4), 0.0, 6), w=1.9, wmin=0.7, seed=313, smooth=0, step=0.35))
    ps.append(stroke(line((20.8, 4.8), (20.8, 10.4), 0.0, 6), w=1.9, wmin=0.7, seed=314, smooth=0, step=0.35))
    ps.append(dot(20.6, 20.6, 1.75))
    return ps


def pulse():
    return [stroke(poly((3.6, 17.2), (10.0, 17.0), (12.4, 11.0), (16.2, 24.6), (19.6, 7.6), (22.2, 17.4), (28.4, 17.2), n=8), w=2.2, seed=321, press=0.2, smooth=1, step=0.5)]


def tag():
    ang = math.radians(-40)

    def T(p):
        x, y = p
        return (17.4 + x*math.cos(ang) - y*math.sin(ang), 17.0 + x*math.sin(ang) + y*math.cos(ang))
    shape = poly((-11.0, 0.0), (-5.4, -5.6), (9.6, -5.6), (9.6, 5.6), (-5.4, 5.6), (-11.0, 0.0), (-8.6, -2.4), n=8)
    ps = [stroke([T(p) for p in shape], w=2.1, seed=341, press=0.2, smooth=1, step=0.6)]
    ps.append(dot(*T((-5.0, 0.0)), 1.6))
    return ps


def pause():
    ps = [stroke(arc(16, 16, 10.4, -80, -80+384, 66, 0.02), w=2.1, seed=351, press=0.2)]
    ps.append(stroke(line((13.4, 11.4), (13.4, 20.8), 0.1), w=2.1, wmin=0.7, seed=352))
    ps.append(stroke(line((18.6, 11.4), (18.6, 20.8), -0.1), w=2.1, wmin=0.7, seed=353))
    return ps


def card():
    ps = [stroke(rrect(4.4, 8.0, 27.6, 24.0, 2.8, 0.3, 0.07), w=2.2, seed=361, press=0.2, smooth=1)]
    ps.append(stroke(line((4.8, 13.0), (27.2, 12.8), 0.1), w=2.4, wmin=0.9, seed=362))
    ps.append(stroke(line((8.4, 19.2), (14.6, 19.2), 0.05), w=1.5, wmin=0.5, seed=363))
    return ps


ICON = ((32, 32), 0.8, 'icon')
MARKS = [
    Mark('back', back, *ICON, APP, 'onboarding'),
    Mark('heart', heart, *ICON, APP, 'onboarding'),
    Mark('moon', moon, *ICON, APP, 'onboarding'),
    Mark('person', person, *ICON, APP, 'onboarding'),
    Mark('watch', watch, *ICON, APP, 'onboarding'),
    # WHOOP：平放的表带、中间是表芯（A7：不放 WHOOP 标志，「Data by WHOOP」一行可配它）。
    Mark('band', band, *ICON, APP, 'onboarding'),
    Mark('phone', phone, *ICON, APP, 'onboarding'),
    Mark('globe', globe, *ICON, APP, 'onboarding'),
    Mark('calendar', calendar, *ICON, APP, 'onboarding'),
    Mark('pulse', pulse, *ICON, APP, 'onboarding'),
    Mark('tag', tag, *ICON, APP, 'onboarding'),
    Mark('pause', pause, *ICON, APP, 'onboarding'),
    Mark('card', card, *ICON, APP, 'onboarding'),
]
