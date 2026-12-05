"""Review pictures for one loop, before (the read-only frames) and after (the fixed ones).

Usage: review.py <loop> <after root> <review dir> [--box x0,x1,y0,y1] [--all]
Writes into <review dir>:
  <loop>-motion-before.png / -after.png  red where pixels move: per pixel the largest deviation of any frame from the
                                         loop's median (on the stage colour), 0 levels grey, 40 or more full red
  <loop>-crops.png                       the scarf region at 3x, before | after, frames 0, 3, ..., 27
  <loop>-before.gif / -after.gif         the loop at 30 fps on the stage colour (251, 248, 239)
  with --all: <loop>-all-NN.png          every frame after the fix at 3x, six to a sheet, for checking the edges
The box (about the origin) defaults to the zone's box from <after root>/zones/<loop>.json grown by 14 px.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import LOOPS, STAGE, frames_of, build_of, on_stage


def motion_map(fr):
    st = np.stack([on_stage(f).astype(np.float32) for f in fr])
    med = np.median(st, axis=0)
    dev = np.abs(st - med).max(axis=3).max(axis=0)
    base = on_stage(fr[0]).astype(np.float32)
    grey = base.mean(axis=2, keepdims=True) * 0.5 + 127
    m = np.clip(dev / 40.0, 0, 1)[..., None]
    out = grey * (1 - m) + np.array([230, 0, 0], np.float32) * m
    return np.clip(out, 0, 255).astype(np.uint8), dev


def crop(a, ox, oy, box):
    x0, x1, y0, y1 = box
    H, W = a.shape[:2]
    X0, Y0 = int(round(ox + x0)), int(round(oy + y0))
    out = np.zeros((y1 - y0, x1 - x0) + a.shape[2:], a.dtype)
    out[...] = np.array(STAGE, a.dtype) if a.ndim == 3 and a.shape[2] == 3 else 0
    sx0, sy0, sx1, sy1 = max(0, X0), max(0, Y0), min(W, X0 + x1 - x0), min(H, Y0 + y1 - y0)
    out[sy0 - Y0:sy1 - Y0, sx0 - X0:sx1 - X0] = a[sy0:sy1, sx0:sx1]
    return out


def gif(fr, path):
    """30 fps on the stage colour, one palette for the whole loop (so what does not change keeps its colour index and
    the GIF adds no flicker of its own)."""
    ims = [Image.fromarray(on_stage(f)) for f in fr]
    pick = ims[::5]
    mont = Image.new('RGB', (sum(i.width for i in pick), ims[0].height))
    x = 0
    for i in pick:
        mont.paste(i, (x, 0))
        x += i.width
    pal = mont.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    q = [im.quantize(palette=pal, dither=Image.Dither.NONE) for im in ims]
    # GIF timing is in hundredths of a second: 3, 3, 4 hundredths repeated is exactly 30 frames a second
    durations = [30, 30, 40] * (len(q) // 3) + [30] * (len(q) % 3)
    q[0].save(path, save_all=True, append_images=q[1:], duration=durations, loop=0, disposal=1, optimize=False)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    name, after_root, rd = args[0], args[1], args[2]
    os.makedirs(rd, exist_ok=True)
    before, _ = frames_of(LOOPS[name])
    after, _ = frames_of(os.path.join(after_root, name))
    ox, oy = build_of(LOOPS[name])['originPx']
    if '--box' in sys.argv:
        box = tuple(int(v) for v in sys.argv[sys.argv.index('--box') + 1].split(','))
    else:
        zb = json.load(open(os.path.join(after_root, 'zones', f'{name}.json')))['zoneBoxAboutOrigin']
        box = (zb[0] - 14, zb[1] + 14, zb[2] - 14, zb[3] + 14)
    for tag, fr in (('before', before), ('after', after)):
        mm, dev = motion_map(fr)
        Image.fromarray(mm).save(os.path.join(rd, f'{name}-motion-{tag}.png'))
        gif(fr, os.path.join(rd, f'{name}-{tag}.gif'))
    k = 3
    w, h = (box[1] - box[0]) * k, (box[3] - box[2]) * k
    rows = list(range(0, len(before), 3))
    sheet = Image.new('RGB', (2 * w + 30, len(rows) * (h + 22) + 4), (255, 255, 255))
    d = ImageDraw.Draw(sheet)
    for j, i in enumerate(rows):
        y = j * (h + 22) + 4
        for c, fr in enumerate((before, after)):
            im = Image.fromarray(crop(on_stage(fr[i]), ox, oy, box)).resize((w, h), Image.NEAREST)
            sheet.paste(im, (c * (w + 30), y + 18))
            d.text((c * (w + 30) + 3, y + 3), f'{name} frame {i:02d} {"before" if c == 0 else "after"}', fill=(0, 0, 0))
    sheet.save(os.path.join(rd, f'{name}-crops.png'))
    if '--all' in sys.argv:
        per = 6
        for part in range(0, len(after), per):
            idx = list(range(part, min(part + per, len(after))))
            sh = Image.new('RGB', (3 * (w + 8), 2 * (h + 20)), (255, 255, 255))
            dd = ImageDraw.Draw(sh)
            for j, i in enumerate(idx):
                im = Image.fromarray(crop(on_stage(after[i]), ox, oy, box)).resize((w, h), Image.NEAREST)
                x, y = (j % 3) * (w + 8), (j // 3) * (h + 20)
                sh.paste(im, (x, y + 18))
                dd.text((x + 3, y + 3), f'{name} after, frame {i:02d}', fill=(0, 0, 0))
            sh.save(os.path.join(rd, f'{name}-all-{part:02d}.png'))
    print('review written for', name, 'box', box)


if __name__ == '__main__':
    main()
