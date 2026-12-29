#!/usr/bin/env python3
"""The keys F: each age's standing rest, body and feet untouched, with the head turned to us, mouth closed in a smile, both eyes open:
    make_faces.py MATTES OUT_DIR    (writes <age>-face.webp, lossless, on the stage, and the key <age>-face.png as make_keys.py lays it out)
The head comes from the wave clips. The child and the grown-up laugh there: their mouth is painted over with their skin and a closed smile drawn, as wide and as strong as in their profile."""
import os, sys
import cv2, numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import la, people
MAT, OUT = sys.argv[1:3]
F = dict(child=dict(t=37.8, mouth=[(332, 266), (340, 262), (366, 260), (366, 278), (358, 288), (340, 290), (333, 280)], smile=[(337.5, 269.5), (343, 279.5), (355.5, 278.5), (362, 265)], w=2.5, ink=(38, 30, 24)),
         middle=dict(t=42, mouth=[(379, 157), (408, 160), (408, 171), (400, 181), (386, 179), (379, 168)], smile=[(383.5, 164.5), (388, 171), (398.5, 172.5), (404, 166.5)], w=1.6, ink=(92, 48, 38)), old=dict(t=36))
PX = dict(child=.72, middle=.62, old=.70)
def face(age, mouth=True):
    P = people.Person(age, f"{MAT}/{people.C[age]['clip']}/matte"); S = la.premul(la.key(age, 'S')); v, ox, oy, turn = P.place(S); f, _ = P.put(S, S, F[age]['t'], off=(ox, oy), turn=turn, cut=people.C[age].get('wrap', {}).get('S')); o = la.straight(f); d = F[age]
    if 'smile' in d and mouth:
        m = cv2.fillPoly(np.zeros((la.H, la.W), np.uint8), [np.int32(d['mouth'])], 255); s = cv2.GaussianBlur(m.astype(np.float32) / 255, (0, 0), 1)[..., None]; c = o[..., :3].astype(np.float32)
        ok = ((m == 0) & (o[..., 3] > 250) & (c[..., 0] > 240) & (c[..., 1] > 218) & (c[..., 2] > 175)); ok = cv2.erode(ok.astype(np.uint8), np.ones((3, 3), np.uint8)).astype(np.float32)[..., None]      # plain skin only: no line, no cheek
        soft = cv2.GaussianBlur(c * ok, (0, 0), 7) / np.maximum(cv2.GaussianBlur(ok, (0, 0), 7), 1e-3)[..., None]; rgb = c * (1 - s) + soft * s
        p = np.array(d['smile'], float); t = np.linspace(0, 1, 60)[:, None]; b = (1 - t) ** 3 * p[0] + 3 * (1 - t) ** 2 * t * p[1] + 3 * (1 - t) * t * t * p[2] + t ** 3 * p[3]
        L = cv2.polylines(np.zeros((la.H * 8, la.W * 8), np.uint8), [np.int32(b * 8 + 3.5)], False, 255, int(d['w'] * 8), cv2.LINE_AA); L = cv2.resize(L, (la.W, la.H), interpolation=cv2.INTER_AREA).astype(np.float32)[..., None] / 255
        o = np.dstack([np.clip(rgb * (1 - L) + np.array(d['ink']) * L + .5, 0, 255).astype(np.uint8), o[..., 3]])
    key = la.key(age, 'S'); same = (np.arange(la.H) > oy + people.C[age]['cut'][3] + 40); o[same] = key[same]; return o
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for age in F:
        o = face(age); Image.fromarray(o, 'RGBA').save(f'{OUT}/{age}-face.webp', lossless=True, quality=75, method=4)
        s = PX[age] / la.PPU; M = np.float32([[s, 0, 360 - la.ORIGIN[0] * s], [0, s, 1100.8 - la.ORIGIN[1] * s]]); q = np.clip(cv2.warpAffine(la.premul(o), M, (720, 1280), flags=cv2.INTER_LANCZOS4, borderValue=0), 0, 1); q[..., :3] = np.minimum(q[..., :3], q[..., 3:])
        Image.fromarray(np.clip(q[..., :3] * 255 + (1 - q[..., 3:]) * np.array((8, 60, 250), np.float32) + .5, 0, 255).astype(np.uint8)).save(f'{OUT}/{age}-face.png')
