#!/usr/bin/python3 -I
"""What did a fix change, frame by frame, and did it change anything it was not meant to?

Usage: loopdiff.py <new loop dir> <old loop dir> <out dir> [--allow x0,x1,y0,y1 ...]

Compares the two loops frame by frame, byte for byte (RGBA). Each --allow names a box, relative to the origin, where
change is expected (the head and scarf rows, the waist). Prints, per box and outside all boxes, how many pixels changed
(median and worst frame), and the bounding box of all change outside the allowed boxes; writes `changed.png`, a map of
how often each pixel changed through the loop (white: in every frame), with the allowed boxes drawn, at twice the size.
A fix that was meant to touch one place leaves every other byte alone; this shows whether it did.
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw


def load(loop):
    fs = sorted(glob.glob(os.path.join(loop, 'frame-*.png')))
    b = json.load(open(os.path.join(loop, 'build.json')))
    return fs, b['originPx'], b['canvas']


def main():
    argv = sys.argv[1:]
    boxes = []
    while '--allow' in argv:
        i = argv.index('--allow')
        boxes.append(tuple(int(v) for v in argv[i + 1].split(',')))
        del argv[i:i + 2]
    new, old, out = argv[:3]
    os.makedirs(out, exist_ok=True)
    nf, (ox, oy), canvas = load(new)
    of, (ox2, oy2), canvas2 = load(old)
    if len(nf) != len(of) or canvas != canvas2 or (ox, oy) != (ox2, oy2):
        print(f'the loops do not line up: {len(nf)} frames {canvas} {ox, oy} against {len(of)} frames {canvas2} {ox2, oy2}')
        return
    w, h = canvas
    often = np.zeros((h, w), np.float32)
    inside = [np.zeros((h, w), bool) for _ in boxes]
    for m, (x0, x1, y0, y1) in zip(inside, boxes):
        m[max(0, int(oy + y0)):max(0, int(oy + y1)), max(0, int(ox + x0)):max(0, int(ox + x1))] = True
    allowed = np.zeros((h, w), bool)
    for m in inside:
        allowed |= m
    counts = [[] for _ in boxes]
    outside = []
    union_out = np.zeros((h, w), bool)
    for a, b in zip(nf, of):
        A = np.asarray(Image.open(a).convert('RGBA')).astype(np.int16)
        B = np.asarray(Image.open(b).convert('RGBA')).astype(np.int16)
        ch = (A != B).any(axis=2)
        often += ch
        for c, m in zip(counts, inside):
            c.append(int((ch & m).sum()))
        o = ch & ~allowed
        outside.append(int(o.sum()))
        union_out |= o
    n = len(nf)
    print(f'{n} frames, canvas {w} x {h}, origin ({ox}, {oy})')
    for box, c in zip(boxes, counts):
        c = np.array(c)
        print(f'  in the box {box}: changed pixels per frame median {int(np.median(c))}, least {c.min()} (frame {int(c.argmin())}), '
              f'most {c.max()} (frame {int(c.argmax())})')
    o = np.array(outside)
    print(f'  outside the boxes: changed pixels per frame median {int(np.median(o))}, most {o.max()} (frame {int(o.argmax())}); '
          f'frames with any: {int((o > 0).sum())}')
    if union_out.any():
        ys, xs = np.nonzero(union_out)
        print(f'    all of it lies in x {xs.min() - ox:+.0f}..{xs.max() - ox:+.0f}, y {ys.min() - oy:+.0f}..{ys.max() - oy:+.0f} about the origin '
              f'({int(union_out.sum())} different places through the loop)')
    ys, xs = np.nonzero(often > 0)
    if len(ys):
        print(f'  all change lies in x {xs.min() - ox:+.0f}..{xs.max() - ox:+.0f}, y {ys.min() - oy:+.0f}..{ys.max() - oy:+.0f} about the origin')
    im = Image.fromarray(np.clip(often / n * 255, 0, 255).astype(np.uint8)).convert('RGB').resize((w * 2, h * 2), Image.NEAREST)
    d = ImageDraw.Draw(im)
    for x0, x1, y0, y1 in boxes:
        d.rectangle([2 * (ox + x0), 2 * (oy + y0), 2 * (ox + x1), 2 * (oy + y1)], outline=(255, 80, 80))
    im.save(os.path.join(out, 'changed.png'))
    print('wrote', os.path.join(out, 'changed.png'))


if __name__ == '__main__':
    main()
