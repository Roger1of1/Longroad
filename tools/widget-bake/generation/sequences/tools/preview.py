"""Previews and checks for an assembled sequence: preview.py --work DIR SEQ [--repeat 3]

W/preview/SEQ.mp4: the sequence repeated, 12 fps, four panels side by side: at phone size (the widget's 3x scale, 0.157 px a
figure unit, in a 170 pt = 510 px tile) on the widget's sky and on white, then enlarged (the frames' own 0.48 px a unit) on the
sky and on white. W/preview/SEQ-sheet.png: every frame on the sky with its number, the ground line and the origin's vertical,
segment boundaries marked. W/preview/SEQ-checks.json: per step (k -> k+1, the last one the loop seam) the mean absolute
difference of premultiplied RGBA over the canvas (0-255 levels), the joins against their neighbours, paint on the canvas edge,
the ground row per frame.
"""
import argparse, json, os, subprocess, shutil, sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
W = workdir.init('sequences')
SKY_TOP, SKY_BOT = (202, 207, 227), (243, 216, 193)
PHONE_PPU = 0.157
TILE = 510


def pm(im):
    a = np.asarray(im).astype(np.float32) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def sky(w, h):
    t = np.linspace(0, 1, h)[:, None, None]
    g = np.array(SKY_TOP)[None, None] * (1 - t) + np.array(SKY_BOT)[None, None] * t
    return Image.fromarray(np.repeat(g, w, 1).astype(np.uint8), 'RGB').convert('RGBA')


def scaled_pm(im, f):
    """Premultiplied area-average downscale (as the bake: BOX on premultiplied)."""
    p = pm(im)
    w, h = max(1, round(im.width * f)), max(1, round(im.height * f))
    planes = [Image.fromarray(p[..., c], 'F').resize((w, h), Image.BOX) for c in range(4)]
    return np.stack([np.asarray(x) for x in planes], -1)


def over(bg, p, x, y):
    """Composite premultiplied p onto RGBA image bg at (x, y) (integer), returning a new image."""
    b = np.asarray(bg.convert('RGB')).astype(np.float32) / 255
    h, w = p.shape[:2]
    reg = b[y:y + h, x:x + w]
    reg[:] = p[..., :3] + (1 - p[..., 3:]) * reg
    return Image.fromarray((np.clip(b, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0], epilog=workdir.EPILOG); ap.add_argument('seq'); ap.add_argument('--repeat', type=int, default=3)
    a = ap.parse_args()
    d = workdir.need(os.path.join(W, a.seq), f'sequence {a.seq} (run assemble.py)')
    meta = json.load(open(os.path.join(d, 'build.json')))
    fs = sorted(f for f in os.listdir(d) if f.startswith('frame-'))
    ims = [Image.open(os.path.join(d, f)).convert('RGBA') for f in fs]
    P = [pm(i) for i in ims]
    n = len(P)
    ox, oy = meta['originPx']
    cw, ch = ims[0].size
    # checks
    steps = [float(np.abs(P[(k + 1) % n] - P[k]).mean() * 255) for k in range(n)]
    joins = []
    for s in meta.get('segments', [])[1:]:
        k = s['range'][0] - 1  # step from the previous segment's last frame into this one
        joins.append(k)
    joins.append(n - 1)
    jrep = []
    for k in joins:
        near = [steps[(k + j) % n] for j in (-3, -2, -1, 1, 2, 3)]
        jrep.append({'step': f'{k % n}->{(k + 1) % n}', 'diff': round(steps[k % n], 3), 'neighbours': [round(v, 3) for v in near],
                     'neighbourMedian': round(float(np.median(near)), 3), 'neighbourMax': round(float(max(near)), 3)})
    crep = []
    for cu in meta.get('cuts', []):
        k = cu['step'][0]
        near = [steps[(k + j) % n] for j in (-3, -2, -1, 1, 2, 3)]
        crep.append({'step': f'{k}->{k + 1}', 'what': cu['what'], 'diff': round(steps[k], 3), 'neighbours': [round(v, 3) for v in near],
                     'neighbourMedian': round(float(np.median(near)), 3)})
    ground = []
    edge = 0.0
    for p in P:
        prof = p[..., 3].max(1); ys = np.where(prof >= 0.5)[0]; ground.append(int(ys[-1]) + 1)
        edge = max(edge, float(p[0, :, 3].max()), float(p[-1, :, 3].max()), float(p[:, 0, 3].max()), float(p[:, -1, 3].max()))
    checks = {'frames': n, 'steps': [round(s, 3) for s in steps], 'medianStep': round(float(np.median(steps)), 3),
              'maxStep': round(float(max(steps)), 3), 'seam': jrep[-1], 'joins': jrep[:-1], 'cuts': crep, 'groundRow': ground,
              'originY': oy, 'edgeAlphaMax': round(edge, 4)}
    out = os.path.join(W, 'preview'); os.makedirs(out, exist_ok=True)
    json.dump(checks, open(os.path.join(out, f'{a.seq}-checks.json'), 'w'), indent=1)
    # video frames
    f = PHONE_PPU / meta['pxPerUnit']
    m = 24
    big_w, big_h = cw + 2 * m, ch + 2 * m
    H = max(TILE, big_h) + 40
    Wd = 2 * TILE + 2 * big_w + 3 * m
    Wd += Wd % 2; H += H % 2
    tmp = os.path.join(out, f'_{a.seq}_frames'); shutil.rmtree(tmp, ignore_errors=True); os.makedirs(tmp)
    sky_tile = sky(TILE, TILE)
    sky_big = sky(big_w, big_h)
    for k, im in enumerate(ims):
        sp = scaled_pm(im, f)
        # phone tile: origin at the tile's centre horizontally, ground at 80 % of its height
        x = int(round(TILE / 2 - ox * f)); y = int(round(TILE * 0.8 - oy * f))
        t1 = over(sky_tile, sp, x, y); t2 = over(Image.new('RGBA', (TILE, TILE), (255, 255, 255, 255)), sp, x, y)
        b1 = over(sky_big, P[k], m, m); b2 = over(Image.new('RGBA', (big_w, big_h), (255, 255, 255, 255)), P[k], m, m)
        fr = Image.new('RGB', (Wd, H), (236, 236, 236)); dr = ImageDraw.Draw(fr)
        fr.paste(t1, (0, 40)); fr.paste(t2, (TILE + m, 40)); fr.paste(b1, (2 * TILE + 2 * m, 40)); fr.paste(b2, (2 * TILE + 3 * m + big_w, 40))
        seg = next((s['name'] for s in meta.get('segments', []) if s['range'][0] <= k <= s['range'][1]), '')
        dr.text((6, 6), f'{a.seq}  frame {k:03d}  t={k / 12:5.2f}s  {seg}   |  phone size (170 pt widget at 3x)  |  enlarged (0.48 px a unit)',
                fill=(40, 40, 40))
        fr.save(os.path.join(tmp, f'{k:04d}.png'))
    listing = os.path.join(tmp, 'list.txt')
    with open(listing, 'w') as fh:
        for r in range(a.repeat):
            for k in range(n):
                fh.write(f"file '{k:04d}.png'\nduration {1 / 12:.6f}\n")
        fh.write(f"file '{n - 1:04d}.png'\n")
    subprocess.check_call(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', listing, '-vf', 'fps=12',
                           '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '18', os.path.join(out, f'{a.seq}.mp4')])
    shutil.rmtree(tmp)
    # sheet
    cols = 12
    sc = 0.4
    tw, th = round(cw * sc), round(ch * sc)
    rows = (n + cols - 1) // cols
    sheet = Image.new('RGB', (cols * (tw + 4), rows * (th + 18)), (255, 255, 255))
    dr = ImageDraw.Draw(sheet)
    starts = {s['range'][0]: s['name'] for s in meta.get('segments', [])}
    sk = sky(tw, th)
    for k, im in enumerate(ims):
        sp = scaled_pm(im, sc)
        t = over(sk, sp, 0, 0)
        td = ImageDraw.Draw(t)
        td.line([(0, oy * sc), (tw, oy * sc)], fill=(90, 90, 90)); td.line([(ox * sc, 0), (ox * sc, th)], fill=(150, 150, 150))
        x0, y0 = (k % cols) * (tw + 4), (k // cols) * (th + 18)
        sheet.paste(t, (x0, y0 + 16))
        lab = f'{k}' + (f' {starts[k]}' if k in starts else '')
        dr.text((x0 + 2, y0 + 2), lab, fill=(200, 0, 0) if k in starts else (0, 0, 0))
    sheet.save(os.path.join(out, f'{a.seq}-sheet.png'), optimize=True)
    print(json.dumps({k: v for k, v in checks.items() if k not in ('steps', 'groundRow')}))


if __name__ == '__main__':
    main()
