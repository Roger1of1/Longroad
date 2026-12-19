#!/usr/bin/python3 -I
"""Holes in a loop's alpha: pixels inside the figure's outline that are not opaque, so the sky would show through them.

Usage: holes.py <loop dir> [--alpha 250] [--min 1]

For each frame: the opaque mask (alpha >= ALPHA), its holes filled from the border (anything the outside cannot reach is
inside), and the pixels inside but not opaque, grouped into blobs. Prints per frame the blobs (size, box, least alpha) and a
summary; a hole the widget's dithered binary alpha turns into a see-through spot is what this finds.
"""
import glob, json, os, sys
import numpy as np
from PIL import Image, ImageDraw

def label(m):
    h, w = m.shape; lab = np.zeros((h, w), np.int32); cur = 0
    for y, x in zip(*np.nonzero(m)):
        if lab[y, x]: continue
        cur += 1; st = [(y, x)]; lab[y, x] = cur
        while st:
            cy, cx = st.pop()
            for ny, nx in ((cy-1,cx),(cy+1,cx),(cy,cx-1),(cy,cx+1)):
                if 0 <= ny < h and 0 <= nx < w and m[ny, nx] and not lab[ny, nx]:
                    lab[ny, nx] = cur; st.append((ny, nx))
    return lab, cur

def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    A = int(sys.argv[sys.argv.index('--alpha') + 1]) if '--alpha' in sys.argv else 250
    MIN = int(sys.argv[sys.argv.index('--min') + 1]) if '--min' in sys.argv else 1
    loop = args[0]
    fs = sorted(glob.glob(os.path.join(loop, 'frame-*.png')))
    ox, oy = json.load(open(os.path.join(loop, 'build.json')))['originPx']
    total = 0; frames_with = 0; places = {}
    for f in fs:
        a = np.asarray(Image.open(f).convert('RGBA'))[..., 3]
        opaque = a >= A
        inv = Image.fromarray(((~opaque) * 255).astype(np.uint8))
        pad = Image.new('L', (inv.width + 2, inv.height + 2), 255); pad.paste(inv, (1, 1))
        ImageDraw.floodfill(pad, (0, 0), 128)
        outside = np.asarray(pad)[1:-1, 1:-1] == 128
        hole = ~opaque & ~outside
        if not hole.any(): continue
        lab, n = label(hole)
        blobs = []
        for k in range(1, n + 1):
            ys, xs = np.nonzero(lab == k)
            if len(ys) < MIN: continue
            blobs.append((len(ys), int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max()), int(a[ys, xs].min())))
        if not blobs: continue
        frames_with += 1; total += sum(b[0] for b in blobs)
        for b in blobs:
            key = (round((b[1] + b[2]) / 2 - ox) // 6 * 6, round((b[3] + b[4]) / 2 - oy) // 6 * 6)
            places.setdefault(key, []).append((os.path.basename(f)[6:8], b))
    print(f'{loop.rstrip("/").split("/")[-1]}: {len(fs)} frames, {frames_with} with holes, {total} hole px in all')
    for key, items in sorted(places.items(), key=lambda kv: -len(kv[1])):
        sizes = [b[0] for _, b in items]; mina = min(b[5] for _, b in items)
        ex = items[0][1]
        print(f'  near ({key[0]:+d}, {key[1]:+d}) about the origin: in {len(items)} frames, {min(sizes)}..{max(sizes)} px, '
              f'least alpha {mina}; e.g. frame {items[0][0]} x {ex[1]}..{ex[2]}, y {ex[3]}..{ex[4]}')

if __name__ == '__main__':
    main()
