"""会话与状态一组（32 格，笔压比例 0.8）：通知落点卡的 bell 与「End focus」的 end（样稿 focus/focus_marks.py）、
打勾 check（样稿 onboarding/strokes.py = store/store_marks.py 的 seed 331 那一版）、「还没有」的 pending（样稿 dark/strokes.py）；the timer on
the focus button (`timer`, 25 December 2026, D-UI-25), which no mock-up has.

check 在样稿里有三版：引导 / 设置（seed 331）、专注（seed 551）、深色（seed 181）。D-UI-10 第 19 条取 seed 331——store_marks.py 说它
重新上墨共享记号「so one concept keeps one icon across the app」，两份样稿已经在用它（地图 C1、批评 C12）。另两版只留在样稿里，
`build.py --verify-mocks` 把它们列为已裁定的不同。
"""
from pen import APP, APP_WIDGET, Mark, arc, catmull, dot, line, poly, poly_to_path, rrect, stroke


def bell():
    ps = []
    dome = catmull([(7.2, 22.6), (9.0, 19.6), (9.2, 13.6), (12.0, 9.4), (16.0, 8.4), (20.0, 9.4), (22.8, 13.6), (23.0, 19.6), (24.8, 22.6)], 8)
    ps.append(stroke(dome, w=2.2, seed=531, press=0.22))
    ps.append(stroke(line((5.6, 23.2), (26.4, 22.9), 0.2), w=2.0, seed=532))
    ps.append(stroke(arc(16.0, 7.6, 1.5, 200, 200 + 380, 18, 0.02), w=1.3, wmin=0.45, seed=533, press=0.2))
    ps.append(dot(16.1, 26.4, 1.7))
    return ps


def end():
    # A stop square, filled since 25 December 2026 (D-UI-25): the outline alone was taken for a tick box. The pen's line stays round
    # it, so its edge is as uneven as every other mark's.
    square = (10.0, 10.0, 22.0, 22.0, 2.4)
    return [stroke(rrect(*square, 0.45, 0.08), w=2.1, seed=541, press=0.2), poly_to_path(rrect(*square, 0.45, 0.0))]


def timer():
    # A stopwatch: the ring, its button on a short stem, the knob at the shoulder, and one hand from the middle. It stands on the focus button
    # in place of the open book, which people took for reading or for Do Not Disturb.
    ps = [stroke(arc(16.0, 18.4, 9.5, -78, -78 + 382, 72, 0.02), w=2.15, seed=561, press=0.2, step=0.7)]
    ps.append(stroke(line((16.0, 8.9), (16.05, 5.0), 0.0, 6), w=2.3, wmin=1.2, seed=562, step=0.4, smooth=0))
    ps.append(stroke(line((12.6, 4.6), (19.5, 4.4), 0.1, 8), w=2.3, wmin=1.0, seed=563, step=0.5))
    ps.append(stroke(line((23.0, 10.9), (25.2, 8.7), 0.0, 6), w=2.2, wmin=1.0, seed=564, step=0.4, smooth=0))
    ps.append(stroke(line((15.9, 18.6), (20.8, 13.4), 0.1, 8), w=2.1, wmin=0.8, seed=565, press=0.25, step=0.5))
    ps.append(dot(15.9, 18.6, 1.3))
    return ps


def check():
    return [stroke(poly((7.4, 16.6), (13.2, 22.8), (25.0, 9.2), n=12, bows=[0.2, -0.4]), w=2.4, seed=331, press=0.35, smooth=1, step=0.6)]


def pending():
    # an open ring inked as four short dashes: "not drawn yet"
    ps = []
    for i, a in enumerate((-84, 6, 96, 186)):
        ps.append(stroke(arc(16, 16, 8.4, a, a + 50, 14, 0.02), w=2.0, wmin=0.55, seed=191 + i, press=0.3, smooth=0, step=0.4))
    return ps


ICON = ((32, 32), 0.8, 'icon')
MARKS = [
    Mark('bell', bell, *ICON, APP, 'focus'),
    Mark('end', end, *ICON, APP_WIDGET, 'focus'),
    # The focus button's, in the app and on the still Home Screen widget, as `end` is during a session; drawn for D-UI-25, no mock-up.
    Mark('timer', timer, *ICON, APP_WIDGET, 'notes'),
    # 灵动岛「已结束」也用它。
    Mark('check', check, *ICON, APP_WIDGET, 'onboarding'),
    Mark('pending', pending, *ICON, APP, 'night'),
]
