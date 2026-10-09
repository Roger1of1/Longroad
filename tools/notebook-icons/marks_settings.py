"""付费墙、锁定与设置的一组（32 格，笔压比例 0.8；样稿 store/store_marks.py 第二部分，逐字搬来）。
trash 只在「删除全部数据」上用锈红（A5）；颜色归令牌，记号本身是模板图。
"""
from pen import APP, Mark, arc, dot, line, poly, rrect, stadium, stroke


def lock():
    # padlock: body drawn in one loop, shackle as one stroke that dips into the body, keyhole is the one dot
    ps = [stroke(rrect(7.6, 14.2, 24.4, 27.4, 3.0, 0.45, 0.07), w=2.2, seed=601, press=0.2, smooth=1)]
    shackle = line((11.4, 14.6), (11.4, 10.6), 0.05, 6) + arc(16.0, 10.6, 4.6, 180, 360, 24)[1:] + line((20.6, 10.6), (20.6, 14.6), 0.05, 6)[1:]
    ps.append(stroke(shackle, w=2.1, seed=602, press=0.25, smooth=1, step=0.5))
    ps.append(dot(16.0, 19.6, 1.55))
    ps.append(stroke(line((16.0, 20.8), (16.1, 23.8), 0.0, 5), w=1.6, wmin=0.6, seed=603, smooth=0, step=0.3, press=0.2))
    return ps


def link():
    return [stroke(stadium(11.9, 20.1, 3.1, 4.0, -45, 0.62), w=2.1, seed=611, press=0.2, smooth=1, step=0.6),
            stroke(stadium(20.1, 11.9, 3.1, 4.0, -45, 0.12), w=2.1, seed=612, press=0.2, smooth=1, step=0.6)]


def archive():
    ps = [stroke(rrect(4.8, 7.0, 27.2, 12.6, 1.6, 0.4, 0.06), w=2.1, seed=621, press=0.2, smooth=1)]
    body = line((7.0, 13.0), (7.2, 23.6), -0.1, 10) + arc(9.6, 23.6, 2.4, 180, 90, 8)[1:] + line((9.6, 26.0), (22.4, 26.1), 0.12, 12)[1:] + arc(22.4, 23.6, 2.4, 90, 0, 8)[1:] + line((24.8, 23.6), (25.0, 13.0), -0.1, 10)[1:]
    ps.append(stroke(body, w=2.2, seed=622, press=0.25, smooth=1, step=0.6))
    ps.append(stroke(line((12.6, 17.2), (19.4, 17.1), 0.1), w=1.7, wmin=0.55, seed=623))
    return ps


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


def export():
    return [tray(631)] + arrow(True, 632)


def import_():
    return [tray(641)] + arrow(False, 642)


def trash():
    ps = [stroke(line((5.6, 9.6), (26.4, 9.3), 0.2), w=2.1, seed=651, press=0.25)]
    ps.append(stroke(poly((12.6, 9.2), (13.2, 5.8), (18.8, 5.8), (19.4, 9.2), n=6), w=1.6, wmin=0.5, seed=652, press=0.3, smooth=1, step=0.5))
    can = line((8.4, 10.2), (9.8, 24.6), 0.1, 10) + arc(12.0, 24.6, 2.2, 180, 90, 8)[1:] + line((12.0, 26.8), (20.0, 26.8), 0.1, 8)[1:] + arc(20.0, 24.6, 2.2, 90, 0, 8)[1:] + line((22.2, 24.6), (23.6, 10.2), 0.1, 10)[1:]
    ps.append(stroke(can, w=2.2, seed=653, press=0.22, smooth=1, step=0.6))
    ps.append(stroke(line((13.6, 13.8), (14.0, 22.6), 0.0, 8), w=1.3, wmin=0.45, seed=654))
    ps.append(stroke(line((18.4, 13.8), (18.0, 22.6), 0.0, 8), w=1.3, wmin=0.45, seed=655))
    return ps


def page():
    sheet = poly((19.0, 4.8), (8.8, 4.9), (8.6, 27.2), (23.6, 27.1), (23.6, 9.6), (19.0, 4.8), (19.0, 9.8), (23.2, 9.8), n=10, bows=[0.1, -0.1, 0.1, -0.1, 0, 0, 0])
    ps = [stroke(sheet, w=2.0, seed=661, press=0.18, smooth=1, step=0.5)]
    for i, (y, x1) in enumerate(((15.0, 20.2), (19.0, 20.2), (23.0, 16.8))):
        ps.append(stroke(line((12.2, y), (x1, y - 0.1), 0.08, 8), w=1.25, wmin=0.45, seed=662 + i))
    return ps


def minus():
    return [stroke(line((9.0, 16.2), (23.0, 15.9), 0.2), w=2.1, wmin=0.6, seed=671, press=0.3)]


def plus():
    return [stroke(line((9.0, 16.2), (23.0, 15.9), 0.2), w=2.1, wmin=0.6, seed=672, press=0.3),
            stroke(line((16.1, 9.0), (15.9, 23.0), -0.2), w=2.1, wmin=0.6, seed=673, press=0.3)]


ICON = ((32, 32), 0.8, 'icon')
MARKS = [
    Mark('lock', lock, *ICON, APP, 'store'),
    Mark('link', link, *ICON, APP, 'store'),
    Mark('archive', archive, *ICON, APP, 'store'),
    Mark('export', export, *ICON, APP, 'store'),
    Mark('import', import_, *ICON, APP, 'store'),
    Mark('trash', trash, *ICON, APP, 'store'),
    Mark('page', page, *ICON, APP, 'store'),
    Mark('minus', minus, *ICON, APP, 'store'),
    Mark('plus', plus, *ICON, APP, 'store'),
]
