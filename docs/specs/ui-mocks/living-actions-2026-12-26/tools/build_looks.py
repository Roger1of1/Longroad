#!/usr/bin/env python3
"""The looks at a finger and every action that begins on one: build_looks.py MATTES PACKS OUT [AGE...] [NAME...]
MATTES: one folder a clip (MATTES/child-wave-walk-1/matte ...). PACKS: the finished packs (tools/widget-bake/drawn-actions), whose own pictures the trick, the "enough" and the seated
laugh keep from the moment on in which the head has turned to us. Nothing here is a new drawing: the head that looks at us is the key F's (the wave clip's, its mouth closed in a smile;
make_faces.py), the laugh the start clip's, every body the walk's or a rest's own.
  face-walk        the walk with that head: one round, a loop           face-stand, face-seat   a rest with that head: one picture
  turn-back        face-walk's picture 0 -> the walk's, one round       seat-turn-back          face-seat -> the seated rest
  turn-to-us       the standing rest -> face-stand                      seat-turn-to-us         the seated rest -> face-seat
  look-wave-walk, look-wave-stand, look-seat-wave, look-seat-laugh, look-trick, look-enough, stand-laugh: begin on the look"""
import json, os, shutil, sys
import cv2, numpy as np
from PIL import Image
argv = sys.argv; sys.argv = [argv[0], argv[1], argv[3]]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, look, people, make_faces, build_heads as BH, build_acts as BA
sys.argv = argv; MAT, PACKS, OUT = argv[1:4]
F, H = 'F', 'H'                                          # the time of the look: the key F's head; and, for the grown-up, a head half turned away whose open mouth is closed the same way
HALF = dict(middle=dict(t=65, mouth=[(389, 161), (411, 162), (412, 170), (405, 178), (395, 178), (389, 170)], smile=[(393.5, 166), (397, 171.3), (404.5, 172), (408.5, 167)], w=1.6, ink=(92, 48, 38)))
# the head's way back from the look to the walk's own profile, as in the second round of `glance`
BACK = dict(child={0: F, 3: F, 4: 67, 5: 68.4, 6: 70.5, 7: 73, 8: 78, 10: 88}, middle={0: F, 3: F, 4: H, 5: 68, 6: 69.8, 7: 71.6, 8: 74.5, 10: 90}, old={0: F, 5: F, 6: 62, 7: 64, 8: 66, 9: 68, 10: 70, 11: 73, 15: 80})
# the wave's heads: the look until his arm leaves his side, then he laughs and waves as in build_heads.py: (last picture of the look, the times that take over from there)
FROM = dict(child=(2, {3: 22, 10: 29.3}), middle=(3, {4: 27.4, 7: 30.4}), old=(5, {}))
# at a rest he has looked at us long enough before: his arm goes up at once, and the pictures of the wave before this one are left out
AT_ONCE = {('child', 'S'): 2, ('middle', 'S'): 4, ('old', 'S'): 3, ('child', 'T'): 4, ('middle', 'T'): 5, ('old', 'T'): 6}
# he laughs, standing: the seated laugh's heads of the start's clip (build_acts.py), the shoulders going with them; then the wave clip's head turns away. A laugh is four pictures that
# come again: the bake keeps a picture once, however often it is played
L = lambda hs, up, shut=None: [dict(h=h, nod=(0, -2.5, -3.5, -1)[i % 4], dy=(0, -2, -3, -1)[i % 4], shrug=up * (0, .7, 1, .4)[i % 4], shut=shut if i > 1 else None) for i, h in enumerate(hs)]
LAUGH = dict(child=dict(lift=-8, frames=L((66, 64.5, 65.5, 65, 66, 64.5, 65.5, 65, 66), 4) + [dict(h=h) for h in (68.2, 70, 74, 82)], back=(F, 68, 70.4, 73, 77)),
             middle=dict(lift=-5, frames=L((64, 65, 66, 65) * 3, 4) + [dict(h=h) for h in (70.3, 72, 75)], back=(F, 68.6, 71, 74)),
             old=dict(lift=-6, frames=L((50, 49, 48, 49) * 3, 5, 68) + [dict(h=h) for h in (68, 69, 70)], back=(F, 62, 65, 68, 71)))
SEAT_LAUGH = dict(frames=L((66, 64.5, 65.5, 65, 66, 64.5, 65.5, 65, 66), 0) + [dict(h=h) for h in (68.2, 70, 74, 82)] + [dict(h=85.5, rot=9, lift=-4, dx=11), dict(h=88, rot=16.5, lift=0, dx=0)], back=(68.4, 70.5, 73, 77))      # the child's

SEAT_PICKS = dict(middle=[4, 5, 6, 7] * 2 + [12, 13, 14, 15], old=[4, 5, 6, 7, 8, 9, 6, 7, 8, 9, 6, 7])      # of the older packs' twelve laughing pictures 4 to 15

def smile(o, d):
    """The picture o (bytes) with its open mouth painted over in his own skin and the closed smile of make_faces.py drawn there."""
    m = cv2.fillPoly(np.zeros((la.H, la.W), np.uint8), [np.int32(np.round(d['mouth']))], 255); s = cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), 1)[..., None]; c = o[..., :3].astype(np.float32)
    ok = (m == 0) & (o[..., 3] > 250) & (c[..., 0] > 240) & (c[..., 1] > 218) & (c[..., 2] > 175); ok = cv2.erode(ok.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)[..., None]
    soft = cv2.GaussianBlur(c * ok, (0, 0), 7) / np.maximum(cv2.GaussianBlur(ok, (0, 0), 7), 1e-3)[..., None]; rgb = c * (1 - s) + soft * s
    p = np.array(d['smile'], float); t = np.linspace(0, 1, 60)[:, None]; b = (1 - t) ** 3 * p[0] + 3 * (1 - t) ** 2 * t * p[1] + 3 * (1 - t) * t * t * p[2] + t ** 3 * p[3]
    l = cv2.polylines(np.zeros((la.H * 8, la.W * 8), np.uint8), [np.int32(b * 8 + 3.5)], False, 255, int(d['w'] * 8), cv2.LINE_AA); l = cv2.resize(l, (la.W, la.H), interpolation=cv2.INTER_AREA).astype(np.float32)[..., None] / 255
    return np.dstack([np.clip(rgb * (1 - l) + np.array(d['ink']) * l + .5, 0, 255).astype(np.uint8), o[..., 3]])
_P, _R = {}, {}
def person(age):
    """The wave clip's person; the look's head is one picture more at the clip's end (P.look)."""
    if age in _P: return _P[age]
    c = people.C[age]; P = _P[age] = people.Person(age, f"{MAT}/{c['clip']}/matte"); d = make_faces.F[age]; P.look = d['t']
    if 'smile' in d:                                     # the painted mouth lies in the standing rest's places: back into the clip's own
        S = la.premul(la.key(age, 'S')); _, ox, oy, turn = P.place(S); n0 = np.array(c['neck'], float); q = la.sample(P.clip, d['t'])
        x, y, _ = people.H.align(la.shift(people.H.spin(q, turn, n0), ox, oy), S, tuple(int(b) for b in np.array(c['box']) + np.tile((ox, oy), 2)))
        a = np.deg2rad(turn); R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]); o = np.array((ox + x, oy + y + (3 if c.get('pale') else 0))); own = lambda pts: [tuple(n0 + R.T @ (np.array(p, float) - o - n0)) for p in pts]
        P.clip = list(P.clip) + [la.premul(smile(la.straight(q), dict(d, mouth=own(d['mouth']), smile=own(d['smile']))))]; P.look = len(P.clip) - 1
    if age in HALF: P.clip = list(P.clip) + [la.premul(smile(la.straight(la.sample(P.clip, HALF[age]['t'])), HALF[age]))]; P.half = len(P.clip) - 1
    return P
def rest(age, end):
    if (age, end) not in _R: base = la.premul(la.key(age, end)); _R[age, end] = (base, person(age).place(base), people.seat_without_far_arm(age) if end == 'T' else base)
    return _R[age, end]
def picture(age, end, k, t, arm=None, up=False, **kw):
    """The walk's picture k, or the rest `end`, with the wave clip's head at time t and its arm at time `arm`; up: his own far arm is away."""
    P = person(age); t = P.look if t == F else P.half if t == H else t
    if end == 'W': lk = 3 * k % la.AGES[age]['loop']; base = la.premul(la.walk(age, lk)); return P.put(base, P.no_far_arm(base, lk) if up else base, t, arm, **kw)[0]
    base, (_, ox, oy, turn), bare = rest(age, end); kw['tint'] = (.95, 1.06, 2.2) if age == 'child' and end == 'T' else None
    return P.put(base, bare if up else base, t, arm, off=(ox, oy), turn=turn, cut=people.EDGE[age, 'T'] if end == 'T' else people.C[age].get('wrap', {}).get(end), **kw)[0]
def finish(frames, age, end, uncut):
    """As people.finish, for an action that begins on the look, whose picture stays as it is: the rest's hair (the walk's, walking) in all its pictures; at a rest the head settles in the rest's own."""
    n, first = len(frames) - 1, frames[0]; frames, h = la.hair_like([f.copy() for f in frames], age, end, n - 1, [1.] * n + [0.])
    if end != 'W': frames, m = la.settle_heads(frames, age, end, people.EDGE[age, end], first=False, uncut=uncut); la.soft_ends(frames, first=False); print('  settled', m)
    frames[0] = first; print('  hair', h); return frames
def no_threads(f, base):
    """f (bytes) without the threads of the clip beside his scarf: what is under his head, thinner than 7 px and not the base's."""
    a = f[..., 3] > 127; top = int(np.nonzero(a.sum(1) > 12)[0][0]); thick = cv2.dilate(cv2.morphologyEx(a.astype(np.uint8), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (7, 7))), np.ones((3, 3), np.uint8)) > 0
    f = f.copy(); f[(f[..., 3] > 0) & ~thick & (cv2.dilate((base[..., 3] > 12).astype(np.uint8), np.ones((3, 3), np.uint8)) == 0) & (la.GY > top + 85) & (la.GY < top + 175)] = 0; return f
def own_body(f, base):
    """f with the base's own bytes wherever it shows the base, and everywhere under his scarf."""
    top = int(np.nonzero((f[..., 3] > 127).sum(1) > 12)[0][0]); f = la.one_drawing(no_threads(f, base)); d = np.abs(la.premul(f) - la.premul(base)).max(2) < 1.6 / 255; d[top + 165:] = True; f = f.copy(); f[d] = base[d]; return f
def ease(age, end, dx, dy, nod):
    """The look with its head a little on its way already: the picture between it and the first laugh."""
    picture(age, end, 0, F); base, (_, ox, oy, _), _ = rest(age, end); q = people.H.spin(la.shift(people.LAST, dx, dy), nod, np.array(people.C[age]['neck'], float) + (ox, oy)); E = np.array(people.EDGE[age, end], float)
    yt = np.interp(la.GX, E[:, 0], E[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; r = base * below; return no_threads(la.straight(q * (1 - below) * (1 - r[..., 3:]) + r), la.key(age, end))
def put_info(out, **kw): json.dump(dict(la.build(out), **kw), open(f'{out}/build.json', 'w'), indent=1, ensure_ascii=False)
def named(age, name):
    """The pack's folder: what begins on the look beside an action of that name that turns to us first is `look-<name>`; the older pack stays where it is."""
    return f"{age}-{'look-' if name in ('wave-walk', 'wave-stand', 'seat-wave', 'seat-laugh', 'trick', 'enough') else ''}{name}"
def info(age, name, frm, to, source, **kw): return dict(action=named(age, name), age=age, **{'from': frm, 'to': to}, source=source, **kw)
def save(age, name, frames, frm, to, source, road=None, lossless=False, **kw):
    out = f'{OUT}/{named(age, name)}'; b = la.save_pack(out, frames, info(age, name, frm, to, source, footTravelPxPerFrame=road or [0.] * (len(frames) - 1), **kw)); x, y = la.ORIGIN[0] - b['originPx'][0], la.ORIGIN[1] - b['originPx'][1]; w, h = b['canvas']
    if lossless:                                         # a look: every picture's own bytes, no end that belongs to a neighbour
        for k, f in enumerate(frames): Image.fromarray(f[y:y + h, x:x + w], 'RGBA').save(f'{out}/frame-{k:03d}.webp', lossless=True, quality=75, method=4)
        put_info(out, play='one round of the walk: picture (tenth % frames) by the clock' if len(frames) > 1 else 'one picture, held', **(dict(footTravelPxPerFrame=road) if road else {}))
def keep(age, name, old, picks, new, frm, to, source, after=False):
    """The pictures `picks` of the finished pack `old`, byte for byte, behind the pictures `new` (before them with `after`), on its canvas."""
    src, out = f'{PACKS}/{age}-{old}', f'{OUT}/{named(age, name)}'; b = la.build(src); files = [la.folder(src)[k] for k in picks]; x, y = la.ORIGIN[0] - b['originPx'][0], la.ORIGIN[1] - b['originPx'][1]; w, h = b['canvas']; shutil.rmtree(out, ignore_errors=True); os.makedirs(out); at = 0 if after else len(new)
    for k, p in enumerate(files): shutil.copyfile(p, f'{out}/frame-{at + k:03d}.webp')
    for k, f in enumerate(new):
        c = f[y:y + h, x:x + w]; assert (c[..., 3] > 0).sum() == (f[..., 3] > 0).sum(), 'cut off at the canvas'; Image.fromarray(c, 'RGBA').save(f'{out}/frame-{(len(files) if after else 0) + k:03d}.webp', **(dict(lossless=True, quality=75, method=4) if (k == 0) != after or (after and k == len(new) - 1) else dict(quality=95, alpha_quality=100, method=4)))
    n = len(files) + len(new); json.dump(dict(info(age, name, frm, to, source, footTravelPxPerFrame=[0.] * (n - 1)), frames=n, fps=la.FPS, seconds=round((n - 1) / la.FPS, 2), pxPerUnit=la.PPU, canvas=b['canvas'], originPx=b['originPx'], play=b['play']), open(f'{out}/build.json', 'w'), indent=1, ensure_ascii=False); print(named(age, name), n, 'pictures,', len(files), f'of {old}')
SAVE, KEEP = save, keep
def looks(age):
    """The three looks, their hair in the shade of the picture whose place they take."""
    n = la.AGES[age]['cycle']; fr, h = la.hair_like([la.straight(picture(age, 'W', k, F)) for k in range(n)] + [la.straight(picture(age, 'W', n, 78))], age, 'W', n, [1.] * n + [0.]); print(age, 'hair walking', h)
    out = {'W': [own_body(f, la.walk(age, 3 * k)) for k, f in enumerate(fr[:n])]}
    for end in 'ST': fr, h = la.hair_like([la.straight(picture(age, end, 0, F)), la.straight(picture(age, end, 0, 74))], age, end, 1, [1., 0.]); out[end] = own_body(fr[0], la.key(age, end)); print(age, 'hair', end, h)
    return out
def wave(age, end, look_):
    """The wave of build_heads.py from the look on."""
    d = BH.WALK[age]; N = d['n']; last, take = FROM[age]; head = {k: v for k, v in d['head'].items() if k > max([last] + list(take))}; head.update(take); fr, uncut = [look_], {}; first = AT_ONCE.get((age, end), 1)
    for k in range(first, N):
        t = F if k <= last else BH.head_t(head, k); arm = d['arm']; a = people.at(arm, k) if min(arm) <= k <= max(arm) else None; w = d['wave']; kw = dict(deg=w.get(k, 0), before=w.get(k - 1, 0) if k in w else 0, nod=d['nod'].get(k, 0), cutarm=d['cut'].get(k) if end == 'W' else None)
        if end == 'W': up = d['up'][0] <= k <= d['up'][1]
        elif end == 'T': up = BH.SEAT[age][0] <= k <= BH.SEAT[age][1]; a = a if up else None
        else:
            up = False
            if age == 'child' and k in BH.STAND_ARM: a, kw['swing'] = BH.STAND_ARM[k]
        f = la.straight(picture(age, end, k, t, a, up, **kw)); fr.append(no_threads(f, la.walk(age, 3 * k) if end == 'W' else la.key(age, end)) if a is None else f); uncut[len(fr) - 1] = people.LAST
    return finish(fr + [la.key(age, end)], age, end, uncut)
def stand_laugh(age, look_):
    """The standing rest with the start clip's laughing head where F's head is, its chin in his own scarf; then he looks ahead again."""
    s, S = LAUGH[age], la.premul(la.key(age, 'S')); clip = BA.phase_clip(age, f'{age}-startle-1'); _, gx, gt = people.bare_head(la.premul(np.asarray(Image.open(os.path.join(BA.HERE, '..', 'keys', f'{age}-face.webp')).convert('RGBA')))); _, (_, ox, oy, _), _ = rest(age, 'S'); fr, uncut = [look_], {}
    E = np.array(people.EDGE[age, 'S'], float); yt = np.interp(la.GX, E[:, 0], E[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; r = S * below
    for f in s['frames']:
        q, cx, t = BA.head_of(age, clip, f['h'], f.get('shut')); q = la.shift(q, gx - cx + f.get('dx', 0), gt - t + s['lift'] + f.get('dy', 0)); q = people.H.spin(q, f.get('nod', 0), np.array(people.C[age]['neck'], float) + (ox, oy)); fr.append(la.straight(BA.shrug(q * (1 - below) * (1 - r[..., 3:]) + r, f.get('shrug', 0))))
    for t in s['back']: fr.append(no_threads(la.straight(picture(age, 'S', 0, t)), la.key(age, 'S'))); uncut[len(fr) - 1] = people.LAST
    return finish(fr + [la.key(age, 'S')], age, 'S', uncut)
def seat_laugh(age, look_):
    """The child's seated laugh once more: his laughing head sat 25 px behind the look's. Moved forward it stays where he looked at us from."""
    clip = BA.phase_clip(age, f'{age}-startle-1'); _, gx, gt = people.bare_head(la.premul(np.asarray(Image.open(os.path.join(BA.HERE, '..', 'keys', f'{age}-face.webp')).convert('RGBA')))); _, (_, sx, sy, _), _ = rest(age, 'S'); T, (_, ox, oy, _), _ = rest(age, 'T'); fr, uncut = [look_, ease(age, 'T', -2, -2.5, -2)], {}
    E = np.array(people.EDGE[age, 'T'], float); yt = np.interp(la.GX, E[:, 0], E[:, 1]); below = cv2.GaussianBlur(np.clip(la.GY - yt + .5, 0, 1).astype(np.float32), (0, 0), .4)[..., None]; r = T * below
    for f in SEAT_LAUGH['frames']:
        q, cx, t = BA.head_of(age, clip, f['h']); q = la.shift(q, gx - cx, gt - t + f.get('lift', -8)); q = people.H.spin(q, f.get('rot', 3) + f.get('nod', 0), np.array(people.C[age]['neck'], float) + (sx, sy)); q = la.shift(q, ox - sx + f.get('dx', 21), oy - sy + f.get('dy', 0)); fr.append(la.straight(q * (1 - below) * (1 - r[..., 3:]) + r))
    for t in SEAT_LAUGH['back']: fr.append(no_threads(la.straight(picture(age, 'T', 0, t)), la.key(age, 'T'))); uncut[len(fr) - 1] = people.LAST
    return finish(fr + [la.key(age, 'T')], age, 'T', uncut)
def back(age, look_):
    """He looks ahead again: the second round of `glance` from the look on."""
    n, t = la.AGES[age]['cycle'], BACK[age]; held = max(k for k, v in t.items() if v == F); turn = {k: v for k, v in t.items() if v not in (F, H)}
    return finish([look_] + [no_threads(la.straight(picture(age, 'W', k, F if k <= held else t[k] if k in t else people.at(turn, k))), la.walk(age, 3 * k)) for k in range(1, n)] + [la.key(age, 'W')], age, 'W', {})
def build(age, only=()):
    global save, keep; s_, k_ = save, keep; save = lambda a, n, f, *r, **k: s_(a, n, f() if callable(f) else f, *r, **k) if not only or n in only else None; keep = lambda a, n, *r, **k: k_(a, n, *r, **k) if not only or n in only else None
    X = looks(age); wt = look.walk_travel(age); n = la.AGES[age]['cycle']; walk = lambda N: [wt[k % len(wt)] for k in range(N)]; clip = f"clips/{people.C[age]['clip']}.mp4"; head = f'the head of the key F ({clip}, its mouth closed: keys/{age}-face.webp)'
    save(age, 'face-walk', X['W'], 'faceWalk', 'faceWalk', f'the walk loop, every third drawn frame, with {head}', walk(n), True); save(age, 'face-stand', [X['S']], 'faceStand', 'faceStand', f'the standing rest with {head}', lossless=True); save(age, 'face-seat', [X['T']], 'faceSeat', 'faceSeat', f'the seated rest with {head}', lossless=True)
    save(age, 'turn-back', lambda: back(age, X['W'][0]), 'faceWalk', 'W', f'the walk loop; the head from {clip}, as in glance', walk(n))
    save(age, 'wave-walk', lambda: wave(age, 'W', X['W'][0]), 'faceWalk', 'W', f'{clip} (head and far arm); everything else: the walk loop, every third drawn frame', walk(30)); save(age, 'wave-stand', lambda: wave(age, 'S', X['S']), 'faceStand', 'S', f'{clip} (head and far arm); everything else: the rest, as it is'); save(age, 'seat-wave', lambda: wave(age, 'T', X['T']), 'faceSeat', 'T', f'{clip} (head and far arm); everything else: the rest, as it is')
    save(age, 'stand-laugh', lambda: stand_laugh(age, X['S']), 'faceStand', 'S', f'clips/{age}-startle-1.mp4 (the laughing head) and {clip} (the head that turns away) on the standing rest')
    size = lambda p: la.build(f'{PACKS}/{age}-{p}')['frames']; turned = 4 if age == 'old' else 3
    half = lambda end: [la.hair_like([la.straight(picture(age, end, 0, H)), la.straight(picture(age, end, 0, 74))], age, end, 1, [1., 0.])[0][0]] if age in HALF else []
    keep(age, 'turn-to-us', 'trick', range(turned), half('S') + [X['S']], 'S', 'faceStand', f'the first pictures of the trick as it was: the head from {clip}', after=True)
    keep(age, 'trick', 'trick', range(turned + 1, size('trick')), [X['S']], 'faceStand', 'S', la.build(f'{PACKS}/{age}-trick')['source'] + ', without the pictures in which he turned to us')
    more = [] if age == 'child' else [la.straight(picture(age, 'S', 0, F, 22))] if age == 'middle' else [arm_of(age, 'enough', 3, X['S'])]
    if age == 'middle': more = [la.hair_like([more[0], la.straight(picture(age, 'S', 0, 74))], age, 'S', 1, [1., 0.])[0][0]]
    keep(age, 'enough', 'enough', range(dict(child=4, middle=3, old=4)[age], size('enough')), [X['S']] + more, 'faceStand', 'S', la.build(f'{PACKS}/{age}-enough')['source'] + ', without the pictures in which he turned to us')
    if age == 'child': save(age, 'seat-laugh', lambda: seat_laugh(age, X['T']), 'faceSeat', 'T', f'clips/{age}-startle-1.mp4 (the laughing head) and {clip} (the head that turns away) on the seated rest')
    else: keep(age, 'seat-laugh', 'seat-laugh', SEAT_PICKS[age] + list(range(16, size('seat-laugh'))), [X['T']] + ([la.hair_like([ease(age, 'T', 0, -5, -2), la.straight(picture(age, 'T', 0, 74))], age, 'T', 1, [1., 0.])[0][0]] if age == 'middle' else []), 'faceSeat', 'T', la.build(f'{PACKS}/{age}-seat-laugh')['source'] + ', without the pictures in which he turned to us')
    keep(age, 'seat-turn-back', 'seat-laugh', range(size('seat-laugh') - 5, size('seat-laugh')), [X['T']] + half('T'), 'faceSeat', 'T', f'the last pictures of the seated laugh: the head from {clip}')
    keep(age, 'seat-turn-to-us', 'seat-laugh', range(4), half('T') + [X['T']], 'T', 'faceSeat', f'the first pictures of the seated laugh as it was: the head from {clip}', after=True)
def arm_of(age, pack, k, look_):
    """The look with the arm of the finished pack's picture k, whose body is the standing rest (its head there has not turned to us yet)."""
    fr, _ = la.load_pack(f'{PACKS}/{age}-{pack}'); p, S = la.premul(fr[k]), la.premul(la.key(age, 'S')); m = (np.abs(p - S).max(2) > .04) & (la.GY > 260); a = p * cv2.GaussianBlur(cv2.morphologyEx(m.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)).astype(np.float32), (0, 0), .5)[..., None]; b = la.premul(look_); return la.straight(b + a * (1 - b[..., 3:]))
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    ages = [a for a in argv[4:] if a in la.AGES]; only = [a for a in argv[4:] if a not in la.AGES]
    for a in ages or list(la.AGES): build(a, only); save, keep = SAVE, KEEP
