"""Measure a matted clip: per-frame box, ground (lowest opaque row), coat centroid; the pairwise difference matrix; the
best cycle per length N. Writes W/work/CLIP/measure.json and a contact sheet W/work/CLIP/sheet.jpg (every frame, numbered).

    measure.py --work DIR CLIP [--nmin 16 --nmax 40] [--sheet-step 1]
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'lib'))
import workdir  # noqa: E402
import outfit  # noqa: E402
W = workdir.init('loops')


def load(base):
    fs = sorted(os.listdir(os.path.join(base, 'matte')))
    return fs, [np.asarray(Image.open(os.path.join(base, 'matte', f)).convert('RGBA')) for f in fs]


def coat_mask(a):
    """The outfit's anchor garment (the coat), from outfits/*.json `anchor`."""
    return outfit.anchor_mask(a[..., :3].astype(np.float32) / 255, a[..., 3] > 200)


def small(a, k=4):
    f = a.astype(np.float32) / 255
    pm = np.concatenate([f[..., :3] * f[..., 3:], f[..., 3:]], -1)
    h, w = pm.shape[0] // k * k, pm.shape[1] // k * k
    return pm[:h, :w].reshape(h // k, k, w // k, k, 4).mean((1, 3))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0], epilog=workdir.EPILOG); ap.add_argument('clip'); ap.add_argument('--nmin', type=int, default=16)
    ap.add_argument('--nmax', type=int, default=40); ap.add_argument('--sheet-step', type=int, default=1)
    a = ap.parse_args()
    base = workdir.need(os.path.join(W, 'work', a.clip), f'{a.clip} matte (run lib/extract.py first)')
    fs, frames = load(base)
    per = []
    for f, im in zip(fs, frames):
        al = im[..., 3]
        ys, xs = np.where(al > 128)
        cm = coat_mask(im)
        cy, cx = np.where(cm)
        per.append({'frame': f, 'box': [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1],
                    'ground': int(ys.max()) + 1, 'coat': [round(float(cx.mean()), 2), round(float(cy.mean()), 2)] if len(cx) else None,
                    'coatArea': int(cm.sum()), 'area': int((al > 128).sum())})
    sm = np.stack([small(im) for im in frames])
    n = len(sm)
    flat = sm.reshape(n, -1)
    D = np.zeros((n, n), np.float32)
    for i in range(n):
        D[i] = np.abs(flat - flat[i]).mean(1) * 255
    step = np.array([D[i, i + 1] for i in range(n - 1)])
    best = {}
    for N in range(a.nmin, min(a.nmax, n - 1) + 1):
        c = np.array([D[i, i + N] for i in range(n - N)])
        i = int(c.argmin())
        best[N] = {'i': i, 'seam': round(float(c[i]), 3), 'median': round(float(np.median(c)), 3)}
    out = {'frames': per, 'step': [round(float(s), 3) for s in step], 'medianStep': round(float(np.median(step)), 3), 'best': best}
    np.save(os.path.join(base, 'D.npy'), D)
    json.dump(out, open(os.path.join(base, 'measure.json'), 'w'), indent=1)
    print('median neighbour step', out['medianStep'])
    for N, b in best.items():
        print(N, b)
    print('ground per frame', [p['ground'] for p in per])
    print('coat x per frame', [p['coat'][0] if p['coat'] else None for p in per])
    # contact sheet
    sel = list(range(0, n, a.sheet_step))
    ux0 = min(p['box'][0] for p in per); uy0 = min(p['box'][1] for p in per)
    ux1 = max(p['box'][2] for p in per); uy1 = max(p['box'][3] for p in per)
    cw, ch = ux1 - ux0 + 20, uy1 - uy0 + 30
    sc = 0.35
    tw, th = int(cw * sc), int(ch * sc)
    cols = 12
    rows = (len(sel) + cols - 1) // cols
    sheet = Image.new('RGB', (cols * tw, rows * th), (235, 238, 242))
    dr = ImageDraw.Draw(sheet)
    for k, i in enumerate(sel):
        im = Image.fromarray(frames[i]).crop((ux0 - 10, uy0 - 10, ux1 + 10, uy1 + 20))
        bg = Image.new('RGBA', im.size, (235, 238, 242, 255)); bg.alpha_composite(im)
        t = bg.convert('RGB').resize((tw, th), Image.LANCZOS)
        x, y = (k % cols) * tw, (k // cols) * th
        sheet.paste(t, (x, y))
        gy = int((per[i]['ground'] - uy0 + 10) * sc)
        dr.line([(x, y + gy), (x + tw, y + gy)], fill=(200, 120, 120))
        dr.text((x + 3, y + 3), str(i), fill=(0, 0, 0))
    sheet.save(os.path.join(base, 'sheet.jpg'), quality=88)


if __name__ == '__main__':
    main()
