#!/usr/bin/python3 -I
"""Is the torso at the waist one rigid drawing through a loop, and where is it in each frame?

The walk's frames come from a video; if the waistcoat, the sweater's band and the hem keep one shape and only move
(with the sleeve, the hand and the stick passing over them), a fix at the waist is made once, in the torso's own
coordinates, and carried to every frame, instead of being measured again from colour in each frame.

Usage: torsotrack.py <loop dir> <out dir> [--ref 0] [--track track.json] [--sheets] [--compare <other loop dir>]
                     [--box x0,x1,y0,y1] [--fit x0,x1,y0,y1] [--look x0,x1,y0,y1]

--box, --fit and --look (relative to the origin) move the tool to another part that may keep one shape, the forearm
for one: the crop that is tracked, where the fit starts on the reference frame, and what the sheets show.

Fits, for every frame, the shift and the turn that bring its waist onto the reference frame's (a robust fit: pixels
that disagree, the sleeve passing over, are left out and the fit repeated). With --track the path is read from another
run instead (a fixed loop moves as its source did). Writes
  track.json        per frame: dx, dy (px), turn (degrees), the fit's mean error over the pixels kept, how many kept
  median.png        the waist in the reference frame's coordinates, per-pixel median over the loop (what is there when
                    nothing passes over it)
  seen.png          for each pixel, in how many frames it agrees with that median (white: always, black: never)
  spread.png        among the frames that agree, how much the pixel varies (black: nothing, white: 24 levels or more)
  stabilised-NN.png every tenth frame, brought onto the reference
  waist-NN.png      with --sheets: every frame's waist, brought onto the reference, twelve to a sheet at three times
                    the size, so a frame that pops shows against its neighbours
and prints the path of the torso and how rigid it is. With --compare, the other loop is brought onto the reference by
the same path, and for each frame the pixels that are normally seen but differ in this frame are counted in both loops:
a frame where the first loop has many more than the other has something new in it.

A point X of the reference frame lies in frame f at R(turn_f) (X - C) + C + (dx_f, dy_f), where C is the crop's centre
(the origin plus (0, -255)) and R = [[cos, -sin], [sin, cos]] in image coordinates.
"""
import glob
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

PAPER = (245, 241, 234, 255)
BOX = (-110, 110, -340, -170)  # the waist's crop, x0, x1, y0, y1 relative to the origin
FIT = (-80, -24, -288, -216)  # where the fit starts: the waistcoat's low back and the band's back half
LOOK = (-90, 80, -320, -205)  # what the sheets show and what --compare counts


def crop(path, ox, oy):
    x0, x1, y0, y1 = BOX
    im = Image.open(path).convert('RGBA')
    w, h = x1 - x0, y1 - y0
    c = Image.new('RGBA', (w, h), PAPER)
    layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    layer.paste(im, (-int(round(ox + x0)), -int(round(oy + y0))))
    c.alpha_composite(layer)
    return c.convert('RGB')


def crops_of(loop):
    fs = sorted(glob.glob(os.path.join(loop, 'frame-*.png')))
    ox, oy = json.load(open(os.path.join(loop, 'build.json')))['originPx']
    return [crop(f, ox, oy) for f in fs]


def warp(im, dx, dy, deg, resample=Image.BICUBIC):
    """The frame's crop brought onto the reference: out(x) = im(R(x - c) + c + t)."""
    w, h = im.size
    cx, cy = w / 2.0, h / 2.0
    t = np.deg2rad(deg)
    a, b = np.cos(t), -np.sin(t)
    d, e = np.sin(t), np.cos(t)
    c0 = cx - a * cx - b * cy + dx
    f0 = cy - d * cx - e * cy + dy
    return im.transform((w, h), Image.AFFINE, (a, b, c0, d, e, f0), resample=resample, fillcolor=PAPER[:3])


def cost(ref, im, mask, p):
    w = np.asarray(warp(im, *p)).astype(np.float32)
    d = np.abs(w - ref).max(axis=2)
    return float(np.minimum(d, 60)[mask].mean()), d


def fit(ref, im, mask, start):
    p = list(start)
    best, _ = cost(ref, im, mask, p)
    for step_xy, step_deg in ((2, 1.0), (1, 0.5), (0.5, 0.25), (0.25, 0.125), (0.125, 0.0625)):
        moved = True
        while moved:
            moved = False
            for i, s in ((0, step_xy), (1, step_xy), (2, step_deg)):
                for sign in (-1, 1):
                    q = list(p)
                    q[i] += sign * s
                    c, _ = cost(ref, im, mask, q)
                    if c < best - 1e-6:
                        best, p, moved = c, q, True
    return p, best


def fit_track(crops, ref_i):
    ref = np.asarray(crops[ref_i]).astype(np.float32)
    h, w = ref.shape[:2]
    x0, x1, y0, y1 = BOX
    fx0, fx1, fy0, fy1 = FIT
    base = np.zeros((h, w), bool)
    base[fy0 - y0:fy1 - y0, fx0 - x0:fx1 - x0] = True
    base &= np.abs(ref - np.array(PAPER[:3], np.float32)).max(axis=2) > 12
    track = []
    p = [0.0, 0.0, 0.0]
    params = {}
    for i in list(range(ref_i, len(crops))) + list(range(ref_i - 1, -1, -1)):
        if i == ref_i - 1:
            p = list(params[ref_i])
        mask = base.copy()
        for _ in range(3):
            p, c = fit(ref, crops[i], mask, p)
            _, d = cost(ref, crops[i], base, p)
            mask = base & (d < 40)
            if mask.sum() < 0.4 * base.sum():
                mask = base.copy()
                break
        params[i] = list(p)
        track.append({'frame': i, 'dx': round(p[0], 3), 'dy': round(p[1], 3), 'turn': round(p[2], 3),
                      'error': round(c, 3), 'kept': int(mask.sum()), 'of': int(base.sum())})
    track.sort(key=lambda t: t['frame'])
    return track


def stack_of(crops, track):
    return np.stack([np.asarray(warp(crops[t['frame']], t['dx'], t['dy'], t['turn'])).astype(np.float32) for t in track])


def look_slice():
    x0, x1, y0, y1 = BOX
    lx0, lx1, ly0, ly1 = LOOK
    return slice(ly0 - y0, ly1 - y0), slice(lx0 - x0, lx1 - x0)


def rare(stack):
    """Per frame, the pixels of the look box that most frames show alike but this frame shows differently."""
    ys, xs = look_slice()
    s = stack[:, ys, xs]
    med = np.median(s, axis=0)
    off = np.abs(s - med).max(axis=3) > 28
    usual = off.mean(axis=0) < 0.2
    return (off & usual).sum(axis=(1, 2)), off & usual


def sheets(stack, out, k=3, per_row=4, rows=3):
    ys, xs = look_slice()
    n = len(stack)
    per = per_row * rows
    for part in range(0, n, per):
        chunk = list(range(part, min(part + per, n)))
        ch, cw = ys.stop - ys.start, xs.stop - xs.start
        sheet = Image.new('RGB', (per_row * (cw * k + 6), ((len(chunk) + per_row - 1) // per_row) * (ch * k + 20)), (255, 255, 255))
        d = ImageDraw.Draw(sheet)
        for j, i in enumerate(chunk):
            c = Image.fromarray(stack[i, ys, xs].astype(np.uint8)).resize((cw * k, ch * k), Image.LANCZOS)
            x, y = (j % per_row) * (cw * k + 6), (j // per_row) * (ch * k + 20)
            sheet.paste(c, (x, y + 18))
            d.text((x + 4, y + 3), f'frame {i}', fill=(0, 0, 0))
        path = os.path.join(out, f'waist-{part:02d}.png')
        sheet.save(path)
        print('wrote', path, sheet.size)


def main():
    argv = sys.argv[1:]
    opts = {}
    for name in ('--ref', '--track', '--compare', '--box', '--fit', '--look'):
        if name in argv:
            i = argv.index(name)
            opts[name] = argv[i + 1]
            del argv[i:i + 2]
    do_sheets = '--sheets' in argv
    argv = [a for a in argv if not a.startswith('--')]
    loop, out = argv[:2]
    global BOX, FIT, LOOK
    for name in ('--box', '--fit', '--look'):
        if name in opts:
            v = tuple(int(float(t)) for t in opts[name].split(','))
            if name == '--box':
                BOX = v
            elif name == '--fit':
                FIT = v
            else:
                LOOK = v
    if '--box' in opts and '--look' not in opts:
        LOOK = BOX
    ref_i = int(opts.get('--ref', 0))
    os.makedirs(out, exist_ok=True)
    crops = crops_of(loop)
    if '--track' in opts:
        track = json.load(open(opts['--track']))
        print('path read from', opts['--track'])
    else:
        track = fit_track(crops, ref_i)
        json.dump(track, open(os.path.join(out, 'track.json'), 'w'), indent=1)
    stack = stack_of(crops, track)
    h, w = stack.shape[1:3]
    med = np.median(stack, axis=0)
    agree = np.abs(stack - med).max(axis=3) < 28
    seen = agree.mean(axis=0)
    dev = np.where(agree[..., None], np.abs(stack - med), 0).sum(axis=0).max(axis=2) / np.maximum(agree.sum(axis=0), 1)
    k = 3
    big = lambda a: Image.fromarray(a).resize((w * k, h * k), Image.LANCZOS)
    big(med.astype(np.uint8)).save(os.path.join(out, 'median.png'))
    big((seen * 255).astype(np.uint8)).save(os.path.join(out, 'seen.png'))
    big(np.clip(dev / 24 * 255, 0, 255).astype(np.uint8)).save(os.path.join(out, 'spread.png'))
    for i in range(0, len(crops), 10):
        big(stack[i].astype(np.uint8)).save(os.path.join(out, f'stabilised-{i:02d}.png'))
    if do_sheets:
        sheets(stack, out)
    dx = np.array([t['dx'] for t in track])
    dy = np.array([t['dy'] for t in track])
    tn = np.array([t['turn'] for t in track])
    er = np.array([t['error'] for t in track])
    print(f'{len(crops)} frames, reference frame {ref_i}')
    print(f'  shift x {dx.min():+.2f}..{dx.max():+.2f} px, y {dy.min():+.2f}..{dy.max():+.2f} px, turn {tn.min():+.2f}..{tn.max():+.2f} deg')
    step = np.hypot(np.diff(np.append(dx, dx[0])), np.diff(np.append(dy, dy[0])))
    tstep = np.abs(np.diff(np.append(tn, tn[0])))
    print(f'  largest step between frames: {step.max():.2f} px (frame {int(step.argmax())}), {tstep.max():.2f} deg (frame {int(tstep.argmax())}); '
          f'seam {step[-1]:.2f} px, {tstep[-1]:.2f} deg')
    if '--track' not in opts:
        print(f'  fit error (mean abs difference of the pixels kept, 0..255): median {np.median(er):.2f}, worst {er.max():.2f} (frame {int(er.argmax())})')
        kept = np.array([t['kept'] / t['of'] for t in track])
        print(f'  pixels kept in the fit: least {100 * kept.min():.0f}% (frame {int(kept.argmin())})')
    fig = np.abs(med - np.array(PAPER[:3], np.float32)).max(axis=2) > 12
    print(f'  of the figure\'s pixels in the crop: seen in every frame {100 * (seen[fig] > 0.999).mean():.0f}%, '
          f'in nine of ten {100 * (seen[fig] > 0.9).mean():.0f}%, in half {100 * (seen[fig] > 0.5).mean():.0f}%')
    print(f'  where seen in half the frames or more, the pixel varies by {np.median(dev[fig & (seen > 0.5)]):.1f} levels (median), '
          f'{np.percentile(dev[fig & (seen > 0.5)], 95):.1f} (95th)')
    if '--compare' in opts:
        other = stack_of(crops_of(opts['--compare']), track)
        mine, mine_mask = rare(stack)
        theirs, _ = rare(other)
        diff = mine.astype(int) - theirs.astype(int)
        order = np.argsort(diff)[::-1]
        print(f'  pixels normally alike but different in one frame, in the look box: this loop median {int(np.median(mine))}, '
              f'the other {int(np.median(theirs))}')
        print('  frames where this loop has the most beyond the other: '
              + ', '.join(f'{int(i)}: {int(mine[i])} against {int(theirs[i])}' for i in order[:8]))
        heat = mine_mask.mean(axis=0)
        ys, xs = look_slice()
        Image.fromarray(np.clip(heat * 255 * 4, 0, 255).astype(np.uint8)).resize(
            ((xs.stop - xs.start) * 4, (ys.stop - ys.start) * 4), Image.NEAREST).save(os.path.join(out, 'rare-heat.png'))
    print('wrote', out)


if __name__ == '__main__':
    main()
