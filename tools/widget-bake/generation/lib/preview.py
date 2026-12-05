"""Previews and checks for a built loop: preview.py --work DIR --lane LANE LOOP [--repeat 6] [--name NAME]

Writes W/preview/NAME.mp4 (the loop repeated, the widget's sky gradient on the left and white on the right, the figure at
2x of the frames' pixels, 30 fps, H.264), W/preview/NAME-sheet.png (all frames in a grid with the ground line and the origin's
vertical), and prints the loop's checks: the step between neighbouring frames (mean absolute difference of premultiplied RGBA,
0..255 levels, over the canvas), the seam step (frame 29 -> 0) against their median and maximum, the ground row per frame.
"""
import argparse, json, os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import workdir  # noqa: E402
W = workdir.init(None)
SKY_TOP, SKY_BOT = (202, 207, 227), (243, 216, 193)


def frames_of(loop):
    d = os.path.join(W, loop)
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-') and f.endswith('.png'))
    return [Image.open(os.path.join(d, f)).convert('RGBA') for f in fs]


def pm(im):
    a = np.asarray(im).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def checks(ims, origin):
    P = [pm(i) for i in ims]
    n = len(P)
    steps = [float(np.abs(P[(k + 1) % n] - P[k]).mean() * 255) for k in range(n)]
    ground = []
    for p in P:
        prof = p[..., 3].max(1); ys = np.where(prof >= 0.5)[0]; ground.append(int(ys[-1]) + 1)
    inner = steps[:-1]
    return {'steps': [round(s, 3) for s in steps], 'seamStep': round(steps[-1], 3), 'medianStep': round(float(np.median(inner)), 3),
            'maxStep': round(float(max(inner)), 3), 'seamOverMedian': round(steps[-1] / float(np.median(inner)), 3),
            'ground': ground, 'originY': origin[1]}


def sky(w, h):
    t = np.linspace(0, 1, h)[:, None, None]
    g = np.array(SKY_TOP)[None, None] * (1 - t) + np.array(SKY_BOT)[None, None] * t
    return Image.fromarray(np.repeat(g, w, 1).astype(np.uint8), 'RGB').convert('RGBA')


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('loop'); ap.add_argument('--repeat', type=int, default=6)
    ap.add_argument('--name'); ap.add_argument('--zoom', type=float, default=1.0)
    a = ap.parse_args()
    name = a.name or a.loop
    ims = frames_of(a.loop)
    meta = json.load(open(os.path.join(W, a.loop, 'build.json')))
    ox, oy = meta['originPx']
    out = os.path.join(W, 'preview'); os.makedirs(out, exist_ok=True)
    cw, ch = ims[0].size
    z = a.zoom
    fw, fh = int(cw * z), int(ch * z)
    m = 30
    panel_w, panel_h = fw + 2 * m, fh + 2 * m
    W2 = panel_w * 2; H2 = panel_h + 40
    W2 += W2 % 2; H2 += H2 % 2
    tmp = os.path.join(out, f'.{name}-frames'); os.makedirs(tmp, exist_ok=True)
    bg_sky = sky(panel_w, panel_h); bg_white = Image.new('RGBA', (panel_w, panel_h), (255, 255, 255, 255))
    for k, im in enumerate(ims):
        f = im.resize((fw, fh), Image.LANCZOS) if z != 1 else im
        canvas = Image.new('RGBA', (W2, H2), (250, 250, 250, 255))
        for j, bg in enumerate((bg_sky, bg_white)):
            p = bg.copy(); p.alpha_composite(f, (m, m))
            d = ImageDraw.Draw(p)
            gy = int(m + oy * z)
            d.line([(0, gy), (panel_w, gy)], fill=(150, 120, 90, 255), width=1)
            canvas.alpha_composite(p, (j * panel_w, 0))
        ImageDraw.Draw(canvas).text((8, H2 - 30), f'{name}  frame {k:02d}/{len(ims)}  30 fps  (sky | white)', fill=(60, 60, 60, 255))
        canvas.convert('RGB').save(os.path.join(tmp, f'{k:02d}.png'))
    lst = os.path.join(tmp, 'list.txt')
    with open(lst, 'w') as fh_:
        for r in range(a.repeat):
            for k in range(len(ims)):
                fh_.write(f"file '{os.path.join(tmp, f'{k:02d}.png')}'\nduration {1/30:.6f}\n")
    subprocess.check_call(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-r', '30', '-c:v', 'libx264',
                           '-pix_fmt', 'yuv420p', '-crf', '16', '-movflags', '+faststart', os.path.join(out, f'{name}.mp4')])
    # sheet
    cols = 10; rows = (len(ims) + cols - 1) // cols
    sheet = Image.new('RGBA', (cols * cw, rows * (ch + 18)), (255, 255, 255, 255))
    d = ImageDraw.Draw(sheet)
    for k, im in enumerate(ims):
        x, y = (k % cols) * cw, (k // cols) * (ch + 18)
        cell = sky(cw, ch); cell.alpha_composite(im)
        sheet.alpha_composite(cell, (x, y + 18))
        d.line([(x, y + 18 + oy), (x + cw, y + 18 + oy)], fill=(150, 90, 60, 255))
        d.line([(x + ox, y + 18), (x + ox, y + 18 + ch)], fill=(120, 120, 200, 160))
        d.text((x + 4, y + 3), f'{k:02d}', fill=(0, 0, 0, 255))
    sheet.save(os.path.join(out, f'{name}-sheet.png'), optimize=True)
    c = checks(ims, (ox, oy))
    json.dump(c, open(os.path.join(out, f'{name}-checks.json'), 'w'), indent=1)
    print(json.dumps({k: v for k, v in c.items() if k != 'steps'}))
    print('steps', c['steps'])


if __name__ == '__main__':
    main()
