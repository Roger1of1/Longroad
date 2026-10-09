import sys
def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def L(h):
    h = h.lstrip('#'); r, g, b = (int(h[i:i+2], 16) for i in (0, 2, 4))
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
def mix(a, b, t):
    a = a.lstrip('#'); b = b.lstrip('#')
    ca = [int(a[i:i+2], 16) for i in (0, 2, 4)]; cb = [int(b[i:i+2], 16) for i in (0, 2, 4)]
    return '#' + ''.join('%02X' % round(x + (y - x) * t) for x, y in zip(ca, cb))
def cr(a, b):
    la, lb = L(a), L(b); hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)
T = dict(paper='#1D222D', sheet='#252B38', ink='#E7E6DF', ink2='#A9AEB8', ink3='#9097A4', pen='#9FB0E2',
         rule='#3A4252', wclear='#5D4634', wcloud='#414868', wrain='#58648A', band='#2D3445', markband='#4D576E',
         margin='#9C6C56', desk='#14171E')
LT = dict(paper='#F4F5F1', sheet='#FAFAF7', ink='#262C38', ink2='#525B6C', ink3='#646C7E', pen='#34498A',
          wclear='#F2D6BE', wcloud='#C9CFE6', wrain='#8C9AC0')
for name, t in (('DARK', T), ('LIGHT', LT)):
    print(name)
    for fg in ('ink', 'ink2', 'ink3', 'pen'):
        print('  %-5s on paper %.2f  sheet %.2f' % (fg, cr(t[fg], t['paper']), cr(t[fg], t['sheet'])))
    for w in ('wclear', 'wcloud', 'wrain'):
        later = mix(t[w], t['sheet'], .5)
        print('  ink on %-6s %.2f  (faded %s %.2f)  wash vs sheet %.2f' % (w, cr(t['ink'], t[w]), later, cr(t['ink'], later), cr(t[w], t['sheet'])))
    print('  primary text (paper on ink) %.2f' % cr(t['paper'], t['ink']))
print('dark rule vs paper %.2f, markband vs paper %.2f, margin vs paper %.2f, pen vs wash-band %.2f' % (cr(T['rule'], T['paper']), cr(T['markband'], T['paper']), cr(T['margin'], T['paper']), cr(T['pen'], T['band'])))
print('dark ink3 on band %.2f; ink2 on dusk top #1F2538 %.2f' % (cr(T['ink3'], T['band']), cr(T['ink2'], '#1F2538')))
