#!/usr/bin/python3 -I
"""Is the head in a new frame her head, untouched?

Registers the reference head (by default his stand, frame 0) onto the head of a new frame by a rotation and a
translation, fitted on the upper head only (hair, brow, eye, nose: the parts no fix has a reason to touch), then
reports where the new frame differs inside her drawn head and draws her outline over the new head.

Usage: headmatch.py <ref frame.png> <new frame.png> <out prefix> [--scale 4]

Writes <out prefix>-overlay.png (new head with her outline in red, and the two heads side by side) and prints the
fitted angle, the fit's residual, and the count and place of differing pixels inside her head.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PAPER = (245, 241, 234)
BOX = 240  # the head's crop, px


def comp(im):
    bg = Image.new('RGBA', im.size, PAPER + (255,))
    bg.alpha_composite(im)
    return bg.convert('RGB')


def head_mask(rgba):
    """Her visible head in a crop: hair and skin, with the features inside filled in."""
    a = np.asarray(rgba).astype(np.int32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    hair = (al > 200) & (mx - mn < 26) & (mx > 95) & (mx < 222)
    skin = (al > 200) & (r > 222) & (g > 190) & (b > 150) & (r - b < 85) & (r >= g - 4)
    m = hair | skin
    im = Image.fromarray((m * 255).astype(np.uint8))
    # close small gaps, then keep the largest blob and fill its holes
    im = im.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(9))
    m = np.asarray(im) > 127
    lab = label(m)
    if lab.max() == 0:
        return m
    sizes = np.bincount(lab.ravel())
    sizes[0] = 0
    m = lab == sizes.argmax()
    # holes: flood the outside from the border
    inv = Image.fromarray(((~m) * 255).astype(np.uint8))
    pad = Image.new('L', (inv.width + 2, inv.height + 2), 255)
    pad.paste(inv, (1, 1))
    ImageDraw.floodfill(pad, (0, 0), 128)
    outside = np.asarray(pad)[1:-1, 1:-1] == 128
    return ~outside


def label(m):
    """4-connected components without scipy (the masks are small)."""
    h, w = m.shape
    lab = np.zeros((h, w), np.int32)
    cur = 0
    for y in range(h):
        for x in range(w):
            if m[y, x] and lab[y, x] == 0:
                cur += 1
                stack = [(y, x)]
                lab[y, x] = cur
                while stack:
                    cy, cx = stack.pop()
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h and 0 <= nx < w and m[ny, nx] and lab[ny, nx] == 0:
                            lab[ny, nx] = cur
                            stack.append((ny, nx))
    return lab


def find_head(rgba):
    """Centre of the grey hair's blob in the top part of a frame."""
    a = np.asarray(rgba).astype(np.int32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    hair = (al > 200) & (mx - mn < 26) & (mx > 95) & (mx < 222)
    top = int(np.nonzero(al.max(axis=1) > 200)[0].min())
    hair[top + 150:] = False
    ys, xs = np.nonzero(hair)
    return float(xs.mean()), float(ys.mean())


def crop_at(rgba, cx, cy):
    x0 = int(round(cx - BOX / 2))
    y0 = int(round(cy - BOX / 2 + 30))
    out = Image.new('RGBA', (BOX, BOX), (0, 0, 0, 0))
    out.alpha_composite(rgba, (-x0, -y0)) if x0 >= 0 and y0 >= 0 else out.paste(rgba, (-x0, -y0))
    return out, x0, y0


def gray(rgb):
    return np.asarray(rgb.convert('L')).astype(np.float64) / 255.0


def masked_ssd(R, M, N):
    """SSD(t) = sum_x M(x) (R(x) - N(x + t))^2 for every shift t, by FFT. Arrays share one size."""
    h, w = R.shape
    F = lambda z: np.fft.rfft2(z, s=(2 * h, 2 * w))
    corr = lambda p, q: np.fft.irfft2(np.conj(F(p)) * F(q), s=(2 * h, 2 * w))
    t1 = (M * R * R).sum()
    t2 = corr(M * R, N)
    t3 = corr(M, N * N)
    return t1 - 2 * t2 + t3


def rotate(im, deg, resample=Image.BICUBIC):
    return im.rotate(deg, resample=resample, center=(BOX / 2, BOX / 2))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    scale = 4
    if '--scale' in sys.argv:
        scale = int(sys.argv[sys.argv.index('--scale') + 1])
    ref_path, new_path, out = args[:3]
    ref = Image.open(ref_path).convert('RGBA')
    new = Image.open(new_path).convert('RGBA')
    rc, rx0, ry0 = crop_at(ref, *find_head(ref))
    nc, nx0, ny0 = crop_at(new, *find_head(new))
    Hm = head_mask(rc)
    # the fit's mask: her head above the mouth (the top 62% of the mask's height), eroded
    ys = np.nonzero(Hm.any(axis=1))[0]
    cut = int(ys.min() + 0.62 * (ys.max() - ys.min()))
    fit = Hm.copy()
    fit[cut:] = False
    fit_im = Image.fromarray((fit * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(5))
    Ng = gray(comp(nc))
    best = None
    rcc = comp(rc)

    def try_angle(deg):
        Rg = gray(rotate(rcc.convert('RGBA'), deg).convert('RGB'))
        # rotating an RGB crop fills the corners with black: use the paper there
        cover = np.asarray(rotate(Image.new('L', (BOX, BOX), 255), deg, Image.NEAREST)) > 0
        Rg = np.where(cover, Rg, gray(Image.new('RGB', (BOX, BOX), PAPER)))
        M = (np.asarray(rotate(fit_im, deg, Image.BILINEAR)) > 200).astype(np.float64)
        if M.sum() < 500:
            return None
        ssd = masked_ssd(Rg, M, Ng)
        h, w = Rg.shape
        # shifts within +-40 px
        cand = []
        for dy in range(-40, 41):
            for dx in range(-40, 41):
                cand.append((ssd[dy % (2 * h), dx % (2 * w)] / M.sum(), dx, dy))
        e, dx, dy = min(cand)
        return e, deg, dx, dy

    for deg in np.arange(-15, 50.01, 1.0):
        r = try_angle(float(deg))
        if r and (best is None or r[0] < best[0]):
            best = r
    for deg in np.arange(best[1] - 1, best[1] + 1.001, 0.1):
        r = try_angle(float(deg))
        if r and r[0] < best[0]:
            best = r
    e, deg, dx, dy = best
    # her head, warped into the new crop
    wr = rotate(rc, deg)
    wr = wr.transform((BOX, BOX), Image.AFFINE, (1, 0, -dx, 0, 1, -dy), resample=Image.BICUBIC)
    wm = rotate(Image.fromarray((Hm * 255).astype(np.uint8)), deg, Image.BILINEAR)
    wm = wm.transform((BOX, BOX), Image.AFFINE, (1, 0, -dx, 0, 1, -dy), resample=Image.BILINEAR)
    inner = np.asarray(wm.filter(ImageFilter.MinFilter(5))) > 250
    A = np.asarray(comp(wr)).astype(np.int32)
    B = np.asarray(comp(nc)).astype(np.int32)
    d = np.abs(A - B).max(axis=2)
    bad = inner & (d > 48)
    n_inner = int(inner.sum())
    n_bad = int(bad.sum())
    print(f'fit: angle {deg:.1f} deg (her head turned up by this much), shift ({dx}, {dy}), residual {e:.5f}')
    print(f'inside her head: {n_inner} px, differing by more than 48 levels: {n_bad} px ({100.0 * n_bad / max(n_inner, 1):.1f}%)')
    if n_bad:
        ys, xs = np.nonzero(bad)
        print(f'  differing pixels span x {xs.min() + nx0}..{xs.max() + nx0}, y {ys.min() + ny0}..{ys.max() + ny0} on the new frame')
        lab = label(bad)
        sizes = np.bincount(lab.ravel())
        sizes[0] = 0
        order = np.argsort(sizes)[::-1][:5]
        for k in order:
            if sizes[k] < 6:
                continue
            ys, xs = np.nonzero(lab == k)
            print(f'  blob of {sizes[k]} px at x {xs.min() + nx0}..{xs.max() + nx0}, y {ys.min() + ny0}..{ys.max() + ny0}')
    # the silhouettes: what of her head is missing in the new frame (cut), and what the new head has beyond hers (added)
    Hn = head_mask(nc)
    hers = np.asarray(wm) > 127
    hers_in = np.asarray(wm.filter(ImageFilter.MinFilter(3))) > 250
    new_out = np.asarray(Image.fromarray((Hn * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 127
    cut = hers_in & ~new_out
    hers_out = np.asarray(wm.filter(ImageFilter.MaxFilter(3))) > 127
    new_in = np.asarray(Image.fromarray((Hn * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))) > 127
    added = new_in & ~hers_out
    for name, m in (('cut from her head', cut), ('added beyond her head', added)):
        print(f'{name}: {int(m.sum())} px')
        if m.any():
            lab = label(m)
            sizes = np.bincount(lab.ravel())
            sizes[0] = 0
            for k in np.argsort(sizes)[::-1][:4]:
                if sizes[k] < 8:
                    continue
                ys, xs = np.nonzero(lab == k)
                print(f'  blob of {sizes[k]} px at x {xs.min() + nx0}..{xs.max() + nx0}, y {ys.min() + ny0}..{ys.max() + ny0}')
    # the picture: her head (turned) | the new head | the new head with her outline and the differing pixels
    edge = np.asarray(wm) > 127
    er = np.asarray(Image.fromarray((edge * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))) > 127
    line = edge & ~er
    ov = np.asarray(comp(nc)).copy()
    ov[bad] = (ov[bad] * 0.35 + np.array([40, 90, 255]) * 0.65).astype(np.uint8)
    ov[cut] = (ov[cut] * 0.3 + np.array([255, 0, 200]) * 0.7).astype(np.uint8)
    ov[added] = (ov[added] * 0.5 + np.array([0, 170, 60]) * 0.5).astype(np.uint8)
    ov[line] = (230, 30, 30)
    panels = [comp(wr), comp(nc), Image.fromarray(ov)]
    W = BOX * scale * 3 + 20
    sheet = Image.new('RGB', (W, BOX * scale), (255, 255, 255))
    for i, p in enumerate(panels):
        sheet.paste(p.resize((BOX * scale, BOX * scale), Image.LANCZOS if i < 2 else Image.NEAREST), (i * (BOX * scale + 10), 0))
    sheet.save(out + '-overlay.png')
    print('wrote', out + '-overlay.png', sheet.size)


if __name__ == '__main__':
    main()
