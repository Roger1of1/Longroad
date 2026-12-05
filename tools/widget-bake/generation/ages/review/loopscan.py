#!/usr/bin/python3 -I
"""Scan every frame of a loop for things that pop: the reviewer cannot watch it play, so this looks at each step.

Usage: loopscan.py <loop dir> <out dir> [--ref <other loop dir>]

Writes grids of every frame's head and waist (30 frames per picture, 10 per row, at twice the size) and prints, for
the head-and-scarf box and the waist box, the change from each frame to the next (mean absolute difference of the
figure's pixels over paper), with the steps that stand out from the rest, the seam (last frame to first) among them.
With --ref the same numbers are printed for another loop (the last one Roger watched), so a step that was already
there can be told from a new one.
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image

PAPER = (245, 241, 234, 255)
BOXES = {  # name: x0, x1, y0, y1 relative to the origin
    'head': (-40, 130, -612, -440),
    'waist': (-95, 95, -345, -215),
    'feet': (-150, 190, -90, 12),
}


def frames(loop):
    fs = sorted(glob.glob(os.path.join(loop, 'frame-*.png')))
    ox, oy = json.load(open(os.path.join(loop, 'build.json')))['originPx']
    return fs, ox, oy


def crop(path, ox, oy, box):
    x0, x1, y0, y1 = box
    im = Image.open(path).convert('RGBA')
    ax0, ay0 = int(round(ox + x0)), int(round(oy + y0))
    w, h = x1 - x0, y1 - y0
    c = Image.new('RGBA', (w, h), PAPER)
    layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    layer.paste(im, (-ax0, -ay0))
    c.alpha_composite(layer)
    return c.convert('RGB')


def steps(loop):
    fs, ox, oy = frames(loop)
    out = {}
    for name, box in BOXES.items():
        arrs = [np.asarray(crop(f, ox, oy, box)).astype(np.float32) for f in fs]
        d = [float(np.abs(arrs[(i + 1) % len(arrs)] - arrs[i]).mean()) for i in range(len(arrs))]
        out[name] = d
    return out, len(fs)


def report(loop, label):
    st, n = steps(loop)
    print(f'{label}: {n} frames')
    for name, d in st.items():
        a = np.array(d)
        med = float(np.median(a))
        mad = float(np.median(np.abs(a - med))) or 1e-6
        worst = np.argsort(a)[::-1][:5]
        flagged = [int(i) for i in range(len(a)) if (a[i] - med) / (1.4826 * mad) > 4]
        print(f'  {name:6s} step: median {med:.2f}, max {a.max():.2f} (frame {int(a.argmax())} -> {int((a.argmax() + 1) % n)}), '
              f'seam {a[-1]:.2f}; five largest: ' + ', '.join(f'{int(i)}:{a[i]:.2f}' for i in worst)
              + (f'; standing out: {flagged}' if flagged else '; none stands out'))
    return st


def grids(loop, out):
    fs, ox, oy = frames(loop)
    os.makedirs(out, exist_ok=True)
    for name in ('head', 'waist'):
        box = BOXES[name]
        cells = [crop(f, ox, oy, box) for f in fs]
        w, h = cells[0].size
        k = 2
        per = 30
        for part in range(0, len(cells), per):
            chunk = cells[part:part + per]
            rows = (len(chunk) + 9) // 10
            sheet = Image.new('RGB', (10 * (w * k + 4), rows * (h * k + 4)), (255, 255, 255))
            for j, c in enumerate(chunk):
                sheet.paste(c.resize((w * k, h * k), Image.LANCZOS), ((j % 10) * (w * k + 4), (j // 10) * (h * k + 4)))
            path = os.path.join(out, f'{name}-{part:02d}.png')
            sheet.save(path)
            print('wrote', path, sheet.size)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    ref = None
    if '--ref' in sys.argv:
        ref = sys.argv[sys.argv.index('--ref') + 1]
        args.remove(ref)
    loop, out = args[:2]
    grids(loop, out)
    report(loop, 'this loop')
    if ref:
        report(ref, 'reference loop')


if __name__ == '__main__':
    main()
