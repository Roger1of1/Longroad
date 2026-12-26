"""The specs of build_acts.py: which pictures of which clip are played, and when."""
G = 770
B = lambda *t, **kw: [dict(b=x, **kw) for x in t]
F = lambda *t: [dict(f=x) for x in t]
T = lambda *t: [dict(seat=x) for x in t]
LAUGH = lambda hs: [dict(laugh=h, nod=(0, -2.5, -3.5, -1)[i % 4], dy=(0, -2, -3, -1)[i % 4]) for i, h in enumerate(hs)]      # up and down, a little back
def child_neck(p):                                     # the scarf's wrap in a clip picture, from its red: its lower half, for laying another head on
    import numpy as np, head_and_arm as H
    m = H.wrap(p, 560); ys, xs = np.nonzero(m); y0, y1 = int(np.percentile(ys, 1)), int(np.percentile(ys, 99)); band = m[y0:y0 + 48]; xs = np.nonzero(band.sum(0) > 14)[0]; return int(xs.max() - 82), y0 + 22, int(xs.max()), y0 + 56
CHILD = dict(neck=child_neck, cut=lambda x0, y0, x1, y1: (x0, y0 + 2, x1, y0 + 6))
LEAN = lambda ts, ds: [dict(b=t, lean=d) for t, d in zip(ts, ds)]      # the whole upper body bent about the hips, by us: the clip holds such a moment quite still
DOZE = lambda *t: [dict(doze=a, nod=n) for a, n in t]
FAR = (.4, 1.2, 2.2, 3.1, 3.8, 4.2, 4.2, 3.8, 3.2, 2.5, 1.8, 1.1, .5)
ACTS = {
 # a hop in the middle of his step, a crouch as he lands, up again, a giggle behind the hand, a smile, he looks ahead
 'child-startle': dict(CHILD, clip='child-startle-1', ends='WS', frames=['key', dict(b=2.2, up=14, road=.5), dict(b=5.5, up=34, road=.35), dict(b=8.5, up=30, road=.2), dict(b=11.5, up=12, road=.1)]
   + B(14.5, 17.5, 21.5, 24.5, 26.5, 28.5, 30.5, 32.5, 34.5, fix=1) + [dict(b=38, fix=1, nod=1.5), dict(b=41, fix=1, nod=-1), dict(b=45, fix=1, nod=1.8), dict(b=49, fix=1, nod=-.8), dict(b=58, fix=1, nod=1), dict(b=60.5, fix=1)]
   + B(62.5, 64.5, 66.5, 69, 74, 82, 85, 86.5, 88, fix=1) + ['face'] + F(68.2, 70.4, 72.6, 75.5) + ['key']),
 'child-trick': dict(CHILD, clip='child-trick-1', ends='SS', frames=['key'] + F(73, 68) + ['face'] + B(2, 4.5, 6.8, 8.6, fix=1) + [dict(b=10.8, up=16), dict(b=13, up=50), dict(b=15.5, up=66), dict(b=18, up=62), dict(b=20.5, up=40), dict(b=12.5, up=10)]
   + B(9.4, 7.4, 8.8, fix=1) + [dict(b=10.8, up=16), dict(b=13.5, up=52), dict(b=16.5, up=70), dict(b=50, up=66), dict(b=54.5, up=42), dict(b=58.5, up=12)] + B(62, 64.5, 67, 69.5, fix=1) + [dict(b=72, h=80, fix=1), dict(b=75, h=80, fix=1), dict(b=80, fix=1)] + ['face'] + F(68, 73) + ['key']),
 'child-enough': dict(CHILD, fringe=(4, 5, 6, 7, 21, 22, 23, 24, 25), clip='child-enough-1', ends='SS', frames=['key'] + F(73, 68) + ['face'] + B(4, 6, 8, 10, 12, 14, fix=1) + [dict(b=16, h=30, fix=1), dict(b=20, h=33, fix=1), dict(b=26, h=36, fix=1), dict(b=33, h=39, fix=1), dict(b=36, h=43, fix=1), dict(b=38, h=46.5, fix=1), dict(b=39, h=49.5, fix=1), dict(b=40, h=52, fix=1), dict(b=41, h=55, fix=1, nod=-2),
   dict(b=42, h=57, fix=1, nod=-3), dict(b=43, h=58, fix=1, nod=-3), dict(b=44.5, h=58.5, fix=1, nod=-2)] + B(47, 49.5, 52, h=58.5, fix=1) + B(54.5, 57, 60, fix=1) + ['key']),
 # one last step, he stops short with a jerk of the shoulders, turns to us with a gasp, his hand on his chest, laughs, looks ahead
 'middle-startle': dict(CHILD, clip='middle-startle-1', ends='WS', notie=1, first=45, frames=['key'] + [dict(b=2.4, px=40), dict(b=5, px=13), dict(b=20.5, px=13)] + B(23, 25, 27) + [dict(b=28.5, h=27.5), dict(b=30, h=32, hand=1)] + B(32, 45, 47.5, 50, 57, 59) + [dict(b=61, nod=1), dict(b=63, nod=5), dict(b=65, nod=0), dict(b=67, nod=5), dict(b=68.5, nod=0)]
   + [dict(b=70, h=68.5, hand=1), dict(b=72, h=71.5, hand=1)] + B(73.5, 75, 80) + ['face'] + F(68.6, 71, 74) + ['key']),
 'middle-trick': dict(CHILD, clip='middle-trick-1', ends='SS', notie=1, frames=['key'] + F(71, 68.6) + ['face'] + B(2.4, 4.7, 7) + B(9, 12, hand=1) + B(14.8, 17, 19.5, 22, 24.5, 27, 29.5, 32, 34.5, 37, 39.5, 42, 44.5, 47, 49.5, 51) + B(52.2, 53.3, 57, hand=1) + B(59.5, 62.5) + ['face'] + F(68.6, 71, 74) + ['key']),
 # his flat hand, still, and a slow shake of the head: the hand is the wave clip's, the heads (closed smiles only) this clip's
 'middle-enough': dict(CHILD, clip='middle-enough-1', ends='SS', rest=((330, 195, 415, 261), (343, 186, 411, 208)), frames=['key'] + F(71) + [dict(f=68.6, arm=22), dict(f=42, h=1, arm=24.2), dict(f=42, h=1, arm=26.6), dict(f=42, h=2, arm=29), dict(f=42, h=3, arm=31.4)]
   + [dict(f=42, h=h, arm=36, deg=g, before=g) for h, g in ((61, -3), (62.5, -5), (62, -5), (60.5, -5), (4, -5), (8, -5), (11, -5), (13, -5), (10.5, -5), (7, -5), (2, -5), (61, -5), (62.5, -5), (61, -5), (2, -4), (7, -2))]
   + [dict(f=42, h=4, arm=60.6), dict(f=42, h=1, arm=62.6), dict(f=68.6, arm=64.8), dict(f=70, arm=66.8), dict(f=72, arm=68.6)] + F(75) + ['key']),
 # he stops short on his cane, eyebrows and shoulders up, straightens, and chuckles: the clip lets the cane change hands and the mouth talk, so his body is the
 # clip's only until he is upright again; then it is the standing rest, with the clip's laughing head and the shoulders going up and down
 'old-startle': dict(CHILD, clip='old-startle-1', ends='WS', first=16, frames=['key'] + [dict(b=5, px=14), dict(b=14.5, px=8), dict(b=17.5, px=0)] + B(19.5, 21.5, 23, 24.5, 26, 74.3)
   + [dict(f=36, h=h, shrug=u, at=(0, y), shut=e) for h, u, e, y in ((50, 0, None, -4), (48.5, 5, None, -4), (47.5, 0, 68, -4), (49, 5, 68, -4), (50, 0, 68, -4), (48.5, 5, 68, -4), (47.5, 1, 68, -4), (49, 4, 68, -4), (50, 0, 68, -4), (68, 2, None, 0), (68, 1, None, 0), (69, 0, None, 0), (68, 0, None, 0))] + ['face'] + F(62, 64, 66, 68, 70, 74) + ['key']),
 # a gallant bow, the cane planted: the free arm sweeps out, he bows low, comes up slowly, chin up
 'old-trick': dict(CHILD, clip='old-bow-1', ends='SS', plant=1, frames=['key'] + F(70, 66, 62) + ['face'] + [dict(b=4)] + B(7, 9.5, 12, 14.5, 17, 19.5, 22, 25, 28.5, 32, 35, 37.2, 39.4, 41.6) + [dict(b=43.8)] + B(46, 48.5, 51, 54) + [dict(b=57, nod=-3), dict(b=59, nod=-4), dict(b=61, nod=-4), dict(b=63, nod=-2)] + F(74) + ['key']),
 # a raised finger, wagged three times; the finger is the clip's, the wag ours, the smile the wave clip's
 'old-enough': dict(CHILD, clip='old-enough-1', ends='SS', frames=['key'] + F(70, 66) + [dict(f=62.5, arm=7, armclip='old-enough-1')] + [dict(f=36, arm=a, armclip='old-enough-1') for a in (9, 11, 13, 15)]
   + [dict(f=36, arm=20, armclip='old-enough-1', deg=d, wrist=w, nod=n) for d, w, n in ((3, 6, .5), (6, 13, 1.5), (3, 6, 1), (-3, -5, -.5), (-5, -10, -1.5), (-1, -3, 0), (5, 10, 1.5), (5, 12, 1.5), (-1, -2, 0), (-5, -10, -1.5), (-2, -5, -.5), (4, 9, 1), (5, 12, 1.5), (0, 0, 0), (-4, -7, -1), (-1, -2, 0))]
   + [dict(f=36, arm=52.5, armclip='old-enough-1'), dict(f=36, arm=54.6, armclip='old-enough-1'), dict(f=62.5, arm=56.6, armclip='old-enough-1'), dict(f=66, arm=58.4, armclip='old-enough-1')] + F(68, 70, 74) + ['key']),
 # seated and touched again: only his head laughs, bobbing; the body is the seated rest, as still as it is (no belly that shakes)
 'child-seat-laugh': dict(CHILD, clip='child-startle-1', ends='TT', rot=3, lift=-8, frames=['key'] + T(4, 11, 14.8) + LAUGH((66, 64.5, 65.5, 66, 64.5, 65.5, 66, 65, 66)) + [dict(laugh=h) for h in (68.2, 70, 74, 82)] + [dict(laugh=85.5, rot=9, lift=-4), dict(laugh=88, rot=16.5, lift=0)] + T(68.4, 70.5, 73, 77) + ['key']),
 'middle-seat-laugh': dict(CHILD, clip='middle-startle-1', ends='TT', lift=-10, frames=['key'] + T(72, 69.6, 68.6) + LAUGH((62, 63, 64, 65, 66, 67, 66, 65, 64, 66, 67, 68)) + [dict(laugh=h) for h in (70.3, 72, 75)] + T(68.6, 70, 72.5, 76) + ['key']),
 'old-seat-laugh': dict(CHILD, clip='old-startle-1', ends='TT', lift=-10, frames=['key'] + T(70, 66, 62.5) + [dict(s, shut=68 if i > 1 else None) for i, s in enumerate(LAUGH((50, 49, 48, 49, 50, 49, 48, 49, 50, 48, 49, 50)))] + [dict(laugh=h) for h in (68, 69, 70)] + [dict(seat=36)] * 2 + T(62.5, 65, 68, 71) + ['key']),
 # --- stage 3: what he does by himself ---
 # a hand behind him, the seat first, softly, then the legs forward; and up again over his hands, squat and knees
 'child-sit': dict(CHILD, clip='child-sit-1', ends='ST', pan=(0, -46), soles=(-.06, -.81), frames=['key'] + B(5, 8, 10.5, 13, 15.5, 18, 20.5, 23, 25.5, 28, 30.5, 33, 35.5, 38, 41, 44, 47, 50, 52.5, 55, 57.5, 60, 63, 67, 71, 75, 78, 81, 85, 89, 93) + ['key']),
 'child-rise': dict(CHILD, clip='child-rise-1', ends='TS', pan=(-46, 0), soles=(-.81, -.06), tone=(45, 'child-sit-1', 10), frames=['key'] + B(1, 3.5, 6, 8.5, 11, 13.5, 16, 18.5, 20.8, 23, 25, 27) + [dict(b=b, tone=t) for b, t in ((29, .1), (31, .2), (33, .3), (35, .4), (37.5, .55), (40, .7), (42.5, .85), (45, 1), (47, 1), (49, 1))] + [dict(b=b, c='child-sit-1') for b in (6.5, 4.5, 2.5)] + ['key']),
 # the flat hand over the brow, a little forward, from near to far, and down again
 'child-look-far': dict(CHILD, clip='child-look-far-1', ends='SS', plant=1, hip=(365, 520), frames=['key'] + B(2.5, 5, 7.5, 10, 12.5, 15, 17.5) + LEAN(range(20, 57, 3), FAR) + B(59.5, 62, 64.5, 67, 69.5, 72, 74.5) + ['key']),
 'middle-look-far': dict(CHILD, clip='middle-look-far-1', ends='SS', plant=1, hip=(365, 440), frames=['key'] + B(3, 5.5, 8, 10.5, 13, 15.5, 18) + LEAN(range(21, 58, 3), FAR) + B(60, 62, 64, 66, 68, 70.5, 73) + ['key']),
 # his free hand at the brow, beside the glasses, the cane planted; he leans a little on it as he looks
 'old-look-far': dict(CHILD, clip='old-look-far-1', ends='SS', plant=1, hip=(350, 420), frames=['key'] + B(3, 5.5, 8, 10.3, 12.6, 15, 17.5) + LEAN(range(20, 57, 3), [d * .8 for d in FAR]) + B(58.3, 60.6, 63, 65.4, 67.8, 70.2, 73) + ['key']),
 # a hand to the small of his back: he straightens slowly, chest forward, lets go; the clip left the cane alone meanwhile, so his far hand (old-startle's) holds it
 'old-back-stretch': dict(CHILD, clip='old-back-stretch-1', ends='SS', plant=1, crook=G - 262, grip=('old-startle-1', 46), frames=['key'] + [dict(b=2.5, grip=(-30, -6)), dict(b=5, grip=(-15, -3)), dict(b=7, grip=(-4, 0))] + B(9, 11, 13.5, 16.5, 20, 23, 25.5, 28, 30.5, 33, 36, grip=(0, 0))
   + [dict(b=b, lean=d, grip=(0, 0)) for b, d in ((40, -.6), (44, -1), (48, -1), (52, -.5))] + B(56, 58.5, 61, 63, 65, 67, grip=(0, 0)) + [dict(b=69, grip=(-6, 0)), dict(b=71, grip=(-18, -3)), dict(b=73.5, grip=(-32, -6))] + ['key']),
 # both arms out and up behind his head, long and tall, a little back, and loose again
 'middle-stretch': dict(CHILD, clip='middle-stretch-1', ends='SS', plant=1, hip=(365, 440), frames=['key'] + B(3, 5.5, 8, 10.5, 13, 15.5, 18, 20.5, 23) + LEAN(range(26, 53, 3), (-.5, -1.3, -2, -2.5, -2.7, -2.5, -2, -1.3, -.5)) + B(54, 56.3, 58.6, 61, 63.3, 65.6, 68, 70, 73) + ['key']),
 # the eyes close, the head sinks in two small steps, a start, up again; only the head is another drawing (his: the clip of 14 December, old-seat-v4a-c1.mp4, free)
 'old-nod-off': dict(CHILD, clip='old-seat-v4a', ends='TT', settle=False, frames=['key'] + DOZE((3, 0), (5, 1), (7, 2), (8, 4), (8.5, 4.5), (8.5, 4), (10, 5), (12, 7), (14, 9), (14.6, 10), (14.8, 10.7), (14.8, 11.5), (14.8, 12.2), (14.8, 11.5), (14.8, 12.2), (72, -1), (75, -2), (78, -2.5), (81, -1.5), (84, 0), (75, 0), (72.5, 0), (76, 0), (87, 0)) + ['key']),
 # the head back, eyes shut, a hand before the mouth; the shoulders rise and fall once (ours); the eyes open late
 'middle-yawn': dict(CHILD, clip='middle-yawn-1', ends='SS', plant=1, hip=(365, 440), frames=['key'] + B(2.5, 5, 7.5, 10, 12.5, 14.7, 17, 19.5) + [dict(b=b, shrug=u, lean=l) for b, u, l in ((22, 1.5, -.4), (24, 3.5, -.9), (26, 5.5, -1.4), (28, 7, -1.7), (30, 7.5, -1.8), (32, 6, -1.4), (34, 3.5, -.8), (36, 1.5, -.3))] + B(38.2, 40.4, 42.6, 45, 47.4, 50, 52.6, 55.2, 60, 68, 75) + ['key']),
 # the same, on his cane: the clip took the near hand for it, so his far hand holds the cane meanwhile
 'old-yawn': dict(CHILD, clip='old-yawn-1', ends='SS', plant=1, crook=G - 262, grip=('old-startle-1', 46), hip=(350, 420), frames=['key'] + [dict(b=3), dict(b=5.5, grip=(-30, -6)), dict(b=8, grip=(-15, -3)), dict(b=10.5, grip=(-4, 0))] + B(13, 15.4, 17.8, 20.2, 22.6, 25, 27.5, grip=(0, 0))
   + [dict(b=b, shrug=u, lean=l, grip=(0, 0)) for b, u, l in ((30.5, 2, -.4), (34, 4, -.8), (37, 5.5, -1.2), (40, 6, -1.4), (43, 5.5, -1.2), (47, 4, -.8), (52, 2, -.4))] + B(56, 58.3, 60.6, 63, 65.4, 67.8, 70, grip=(0, 0)) + [dict(b=71.8, grip=(-6, 0)), dict(b=74, grip=(-18, -3)), dict(b=77, grip=(-32, -6))] + ['key']),
 'child-nod-off': dict(CHILD, clip='child-nod-off-1', ends='TT', settle=False, still=(-46, 590), frames=['key'] + B(2, 4.5, 7, 10, 13, 15, 16, 17, 20, 23, 26, 29) + [dict(b=b, nod=n) for b, n in ((31, .5), (33, 1.5), (35, 2.2), (37, 1.6), (39, .8))] + B(43, 47, 51, 54, 57, 62, 70, 72.5, 75) + ['key']),
 'middle-nod-off': dict(CHILD, clip='middle-nod-off-1', ends='TT', settle=False, still=(0, 655), frames=['key'] + B(4, 7, 9.5, 12, 15, 17, 18, 19, 22, 25, 28, 31) + [dict(b=b, nod=n) for b, n in ((34, .5), (37, 1.5), (40, 2.2), (44, 1.6), (48, .8))] + B(54, 57.5, 61, 65, 68, 73, 79, 84, 6, 8, 2.5) + ['key']),
 # the far hand up to the hair, three short scratches (the clip's own), a small tilt
 'child-scratch-head': dict(CHILD, clip='child-scratch-head-1', ends='SS', plant=1, spark=205, hip=(365, 440), frames=['key'] + B(3, 5.5, 8, 10.5, 13, 15.5, 18) + LEAN((20.5, 23, 25.5, 28, 30, 32.5, 35, 37.5, 40, 43, 46, 49, 52, 55, 58), (.4, .9, 1.5, 2, 2.3, 2.5, 2.5, 2.4, 2.4, 2.3, 2, 1.6, 1.2, .8, .4)) + B(68, 70, 72, 74, 76.3, 79) + ['key']),
 # the far hand behind his head, three short scratches (ours: the sleeve up and down; the clip drew strokes in the air instead), a small tilt, puzzled
 'middle-scratch-head': dict(CHILD, clip='middle-scratch-head-2', ends='SS', plant=1, hip=(365, 440), hand=[(420, 60), (500, 60), (500, 260), (420, 260)], hand_low=300, frames=['key'] + B(3.5, 5.8, 8, 10.2, 12.4, 14.6, 16.6)
   + [dict(s, stroke=k) for s, k in zip(LEAN((18.5, 20, 21.5, 23, 24, 25, 26, 26.5, 26, 25, 24, 23, 22, 21), (.5, 1, 1.6, 2, 2.3, 2.5, 2.5, 2.5, 2.4, 2.2, 1.8, 1.4, .9, .4)), (-2, -6, 3, -5, 3, -6, 2, 0, -5, 3, -6, 3, -5, 0))] + B(61, 63, 65, 67, 69.2, 71.5, 74, 77) + ['key']),
 # chin between thumb and fingers, stroked three times (the fingers up and down are ours), thinking
 'old-stroke-chin': dict(CHILD, clip='old-stroke-chin-1', ends='SS', plant=1, hand=[(414, 172), (416, 150), (500, 150), (500, 420), (425, 420), (425, 250), (406, 236), (386, 216), (390, 206), (408, 212)], hand_low=400, hip=(350, 420), frames=['key'] + B(3, 5.3, 7.6, 10, 12.4, 14.8, 17) + [dict(s, stroke=k) for s, k in zip(LEAN((19.5, 21.5, 23.5, 25.5, 27.5, 29.5, 31.5, 33.5, 35.5, 37.5, 39.5, 41.5, 43.5, 45.5, 48), (-.3, -.6, -.9, -1.1, -1.2, -1.2, -1.2, -1.1, -1, -.9, -.8, -.6, -.4, -.2, 0)), (-3, 1, 6, 9, 4, -2, -3, 2, 7, 9, 4, -2, 2, 7, 3))]
   + B(52.5, 55, 57.5, 60, 62.5, 65, 67.6) + [dict(b=71)] + ['key']),
}
