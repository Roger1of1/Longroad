"""The specs of build_acts.py: which pictures of which clip are played, and when."""
B = lambda *t, **kw: [dict(b=x, **kw) for x in t]
F = lambda *t: [dict(f=x) for x in t]
def child_neck(clip, t):                                     # the scarf's wrap in a clip picture, from its red: its lower half, for laying another head on
    import numpy as np, cv2, la, head_and_arm as H
    p = la.sample(clip, t); m = H.wrap(p, 560); ys, xs = np.nonzero(m); y0, y1 = int(np.percentile(ys, 1)), int(np.percentile(ys, 99)); band = m[y0:y0 + 48]; xs = np.nonzero(band.sum(0) > 14)[0]; return int(xs.max() - 82), y0 + 22, int(xs.max()), y0 + 56
CHILD = dict(neck=child_neck, cut=lambda x0, y0, x1, y1: (x0, y0 + 2, x1, y0 + 6))
ACTS = {
 # a hop in the middle of his step, a crouch as he lands, up again, a giggle behind the hand, a smile, he looks ahead
 'child-startle': dict(CHILD, clip='child-startle-1', ends='WS', frames=['key', dict(b=2.2, up=14, road=.5), dict(b=5.5, up=34, road=.35), dict(b=8.5, up=30, road=.2), dict(b=11.5, up=12, road=.1)]
   + B(14.5, 17.5, 21.5, 24.5, 26.5, 28.5, 30.5, 32.5, 34.5, fix=1) + [dict(b=38, fix=1, nod=1.5), dict(b=41, fix=1, nod=-1), dict(b=45, fix=1, nod=1.8), dict(b=49, fix=1, nod=-.8), dict(b=58, fix=1, nod=1), dict(b=60.5, fix=1)]
   + B(62.5, 64.5, 66.5, 69, 74, 82, 85, 86.5, 88, fix=1) + ['face'] + F(68.2, 70.4, 72.6, 75.5) + ['key']),
 'child-trick': dict(CHILD, clip='child-trick-1', ends='SS', frames=['key'] + F(73, 68) + ['face'] + B(2, 4.5, 6.8, 8.6, fix=1) + [dict(b=10.8, up=16), dict(b=13, up=50), dict(b=15.5, up=66), dict(b=18, up=62), dict(b=20.5, up=40), dict(b=12.5, up=10)]
   + B(9.4, 7.4, 8.8, fix=1) + [dict(b=10.8, up=16), dict(b=13.5, up=52), dict(b=16.5, up=70), dict(b=50, up=66), dict(b=54.5, up=42), dict(b=58.5, up=12)] + B(62, 64.5, 67, 69.5, 72, 75, 80, fix=1) + ['face'] + F(68, 73) + ['key']),
 'child-enough': dict(CHILD, clip='child-enough-1', ends='SS', frames=['key'] + F(73, 68) + ['face'] + B(4, 6, 8, 10, 12, 14, fix=1) + [dict(b=16, h=30, fix=1), dict(b=20, h=33, fix=1), dict(b=26, h=36, fix=1), dict(b=33, h=39, fix=1), dict(b=36, h=43, fix=1), dict(b=38, h=46.5, fix=1), dict(b=39, h=49.5, fix=1), dict(b=40, h=52, fix=1), dict(b=41, h=55, fix=1, nod=-2),
   dict(b=42, h=57, fix=1, nod=-3), dict(b=43, h=58, fix=1, nod=-3), dict(b=44.5, h=58.5, fix=1, nod=-2)] + B(47, 49.5, 52, h=58.5, fix=1) + B(54.5, 57, 60, fix=1) + ['key']),
}
