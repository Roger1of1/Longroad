#!/usr/bin/python3 -I
"""The whole figure against her drawing, region by region.

A review looks at every part of a new version beside the reference (his stand), not only at what the last verdict named.
For each region (head, neck and shoulders, chest, waist with the hands and the stick's top, thighs, shins and shoes) this
writes one picture: the reference on the left, each new frame to its right, on one ground line at one scale; and one
picture of the whole figures at the page's size on paper and on the scene's sky.

Usage: regions.py <out dir> <ref frame.png>@<ox>,<oy> <new frame.png>@<ox>,<oy> [more new frames ...] [--scale 3]

The origin is the frame's ground point (build.json's originPx). Read every picture; list what one figure has and the
other lacks.
"""
import os
import sys
from PIL import Image

PAPER = (245, 241, 234, 255)
SKY = (196, 216, 232, 255)
REGIONS = [  # name, x0, x1, y0, y1 relative to the origin, px at 0.48 px per unit
    ('1-head', -90, 150, -610, -420),
    ('2-neck-shoulders', -110, 140, -500, -360),
    ('3-chest', -130, 150, -420, -270),
    ('4-waist-hands-stick', -130, 170, -350, -210),
    ('5-thighs', -140, 180, -250, -110),
    ('6-shins-shoes', -150, 190, -130, 10),
]


def parse(arg):
    path, at = arg.rsplit('@', 1)
    ox, oy = (float(v) for v in at.split(','))
    return Image.open(path).convert('RGBA'), ox, oy


def cell(im, ox, oy, x0, x1, y0, y1, k, ground=PAPER):
    ax0, ay0 = int(round(ox + x0)), int(round(oy + y0))
    w, h = x1 - x0, y1 - y0
    c = Image.new('RGBA', (w, h), ground)
    layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    layer.paste(im, (-ax0, -ay0))
    c.alpha_composite(layer)
    return c.convert('RGB').resize((w * k, h * k), Image.LANCZOS)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    k = 3
    if '--scale' in sys.argv:
        k = int(sys.argv[sys.argv.index('--scale') + 1])
        args.remove(str(k)) if str(k) in args else None
    out = args[0]
    figs = [parse(a) for a in args[1:]]
    os.makedirs(out, exist_ok=True)
    for name, x0, x1, y0, y1 in REGIONS:
        cells = [cell(im, ox, oy, x0, x1, y0, y1, k) for im, ox, oy in figs]
        W = sum(c.width for c in cells) + 12 * (len(cells) - 1)
        sheet = Image.new('RGB', (W, cells[0].height), (255, 255, 255))
        x = 0
        for c in cells:
            sheet.paste(c, (x, 0))
            x += c.width + 12
        sheet.save(os.path.join(out, name + '.png'))
        print(name, sheet.size)
    # the whole figures at the page's size (about 200 px tall), on paper and on sky
    rows = []
    for ground in (PAPER, SKY):
        cells = []
        for im, ox, oy in figs:
            c = cell(im, ox, oy, -170, 200, -620, 20, 1, ground)
            cells.append(c.resize((int(c.width * 200 / 640), 200), Image.LANCZOS))
        W = sum(c.width for c in cells) + 8 * (len(cells) - 1)
        row = Image.new('RGB', (W, 200), ground[:3])
        x = 0
        for c in cells:
            row.paste(c, (x, 0))
            x += c.width + 8
        rows.append(row)
    sheet = Image.new('RGB', (rows[0].width, 408), (255, 255, 255))
    sheet.paste(rows[0], (0, 0))
    sheet.paste(rows[1], (0, 208))
    sheet.save(os.path.join(out, '0-whole-pagesize.png'))
    print('0-whole-pagesize', sheet.size)


if __name__ == '__main__':
    main()
