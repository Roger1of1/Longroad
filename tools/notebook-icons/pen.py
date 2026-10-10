"""Field Notebook 的笔压模型（D-UI-9）：每一笔是一条中心线（折线 / Catmull-Rom / 圆弧），轻度平滑、等距重采样，
再按笔压沿法线外扩成一个闭合的填充轮廓——落笔后变粗、收笔时变细，带一点确定性的抖动，所以没有两笔是盖章的。

来源：docs/specs/ui-mocks/src/*/strokes.py 五份拷贝的共同核心（第 1–270 行逐字节相同），这里一字不改地搬了第 10–135 行的
几何与笔压函数，外加 store_marks.py 的 poly() 与 stadium()。唯一的改动是全局可变的 `SCALE[0]` 换成 `drawing(scale)` 上下文：
`stroke()` 里乘比例的两句与原来逐字相同（`w *= s; wmin *= min(1.0, s + 0.1)`），所以浮点结果逐位不变（`build.py --verify-mocks` 守着）。

导入本模块没有副作用：不读写文件、不改全局状态。只用标准库，兼容 Python 3.9（macOS Command Line Tools 的 python3）。
"""
import collections
import contextlib
import math

# 一个导出记号的登记（各 marks_*.py 列出，build.py 汇总）：
# name 资产名（= Swift `NotebookMark` 的 rawValue）；build 无参函数，返回笔压模型的原始路径（实心点仍是两段相对圆弧 `a`）；
# grid viewBox 的宽高；scale 笔压比例；group icon（32 格）/ figure（36×46 小人）/ mark（外框记号）；
# targets 用到它的 target（app、widget；资产目录两个 target 共用，这里只是记录）；origin 画法出自哪一份样稿。
Mark = collections.namedtuple('Mark', 'name build grid scale group targets origin')
APP = ('app',)
APP_WIDGET = ('app', 'widget')
WIDGET = ('widget',)

# 当前记号的笔压比例与种子记录（只在 drawing() 里改，出了上下文还原）。
# 32 格图标用 0.8，小人与外框记号用 1.0——与样稿脚本里 SCALE[0] 的取值一一对应。
_STATE = {'scale': 1.0, 'seeds': None}


@contextlib.contextmanager
def drawing(scale):
    """在 `scale` 的笔压比例下画一个记号；产出一个列表，按顺序收下这个记号每一笔的 seed（写进 registry.json 追溯来源）。"""
    saved = dict(_STATE)
    _STATE['scale'] = scale
    _STATE['seeds'] = []
    try:
        yield _STATE['seeds']
    finally:
        _STATE.clear()
        _STATE.update(saved)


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


def stroke(pts, w=2.2, wmin=0.55, seed=1, step=1.0, smooth=1, press=0.3, wobble=0.045):
    # 与样稿的 `w *= SCALE[0]; wmin *= min(1.0, SCALE[0] + 0.1)` 逐字同一运算顺序。
    s = _STATE['scale']
    w *= s; wmin *= min(1.0, s + 0.1)
    if _STATE['seeds'] is not None:
        _STATE['seeds'].append(seed)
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


# 以下两件出自 store_marks.py（onboarding/strokes.py 里另有一份相同的 poly()）。

def poly(*pts, n=10, bows=None):
    out = []
    for i in range(len(pts) - 1):
        b = bows[i] if bows else 0.0
        seg = line(pts[i], pts[i + 1], b, n)
        out += seg if i == 0 else seg[1:]
    return out


def stadium(cx, cy, half, r, ang_deg, start=0.15, overlap=0.08):
    # a rounded link, drawn as one loop that overshoots its start like the pen circles
    pts = line((-half, -r), (half, -r), 0.05, 10) + arc(half, 0, r, 270, 450, 14)[1:] + line((half, r), (-half, r), 0.05, 10)[1:] + arc(-half, 0, r, 90, 270, 14)[1:]
    n = len(pts)
    s = int(start * n)
    seq = pts[s:] + pts[1:s + int(overlap * n)]
    a = math.radians(ang_deg)
    return [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in seq]
