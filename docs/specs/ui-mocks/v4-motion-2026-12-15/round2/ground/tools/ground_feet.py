"""Bring the seated grown-up's feet down onto the ground his coat rests on (a vertical warp of the shins and shoes).
    ground_feet.py OUT_DIR SRC [SRC ...]        (each SRC a PNG or a folder of frame-*.png with a build.json)
    ground_feet.py --like REST.png BLINK_DIR OUT_DIR   (the rest's own warp on each blink frame)
Per frame: the ground is the lowest ink (alpha >= 128: the coat's hem when seated, the shoes when standing); the feet are
the lowest ink in the right part of the figure (columns from its right end - 120 px), and their gap to the ground is
measured. Over a folder the gaps are smoothed over time (Gaussian, 1.5 frames). Each pixel moves down by
gap * s(y) * m(x): s rises smoothly from 0 at 150 px above the feet' bottom to 1 at 40 px above it (the shins stretch a
little, the shoes and ankles not at all), m from 0 to 1 over 20 px left of the feet (the coat is never moved). Gaps under 1 px are
noise of standing feet: no warp below 1 px, eased up to the full gap by 3 px; a frame with no warp is copied unchanged. Writes OUT_DIR (same names), and feet.json."""
import sys, os, json, shutil, numpy as np, cv2
from PIL import Image
def load(p): return np.asarray(Image.open(p).convert('RGBA')).astype(np.float32) / 255
def measure(a):
    al = a[..., 3] >= 0.5; rows = np.where(al.any(1))[0]; ground = rows.max()
    low = al[ground - 60:ground + 1]; cols = np.where(low.any(0))[0]; xr = cols.max()
    box = al[:, max(0, xr - 120):xr + 1]; fb = np.where(box.any(1))[0].max()
    feetcols = np.where(al[fb - 25:fb + 1, max(0, xr - 120):xr + 1].any(0))[0]; xl = max(0, xr - 120) + feetcols.min()
    return int(ground), int(fb), int(xl), int(xr)
def warp(a, gap, fb, xl):
    H, W = a.shape[:2]; yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    t = np.clip((yy - (fb - 150)) / 110.0, 0, 1); s = t * t * (3 - 2 * t)
    u = np.clip((xx - (xl - 60)) / 20.0, 0, 1); m = u * u * (3 - 2 * u)
    dy = gap * s * m
    pm = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    o = cv2.remap(pm, xx, yy - dy, cv2.INTER_LINEAR, borderValue=0)
    al = o[..., 3:]; rgb = np.where(al > 1e-4, o[..., :3] / np.maximum(al, 1e-4), 0)
    return np.clip(np.dstack([rgb, al]) * 255 + 0.5, 0, 255).astype(np.uint8)
def like(ref, src, od):
    """The warp measured on REF (a rest), applied unchanged to every frame-*.png of SRC (its blink): only the eye differs."""
    os.makedirs(od, exist_ok=True); g, fb, xl, xr = measure(load(ref)); gap = max(0.0, g - fb)
    for f in sorted(x for x in os.listdir(src) if x.startswith('frame-')):
        Image.fromarray(warp(load(os.path.join(src, f)), float(gap), fb, xl), 'RGBA').save(os.path.join(od, f))
if __name__ == '__main__':
    if sys.argv[1] == '--like':
        like(sys.argv[2], sys.argv[3], sys.argv[4]); sys.exit(0)
    out = sys.argv[1]; srcs = sys.argv[2:]; os.makedirs(out, exist_ok=True)
    report = {}
    for src in srcs:
        if os.path.isdir(src):
            fs = sorted(f for f in os.listdir(src) if f.startswith('frame-')); od = os.path.join(out, os.path.basename(src.rstrip('/'))); os.makedirs(od, exist_ok=True)
            ms = [measure(load(os.path.join(src, f))) for f in fs]
            gaps = np.array([max(0.0, g - fb) for g, fb, _, _ in ms], np.float32)
            k = np.exp(-0.5 * (np.arange(-4, 5) / 1.5) ** 2); k /= k.sum()
            sm = np.convolve(np.pad(gaps, 4, mode='edge'), k, 'valid')
            sm[0] = gaps[0]; sm[-1] = gaps[-1]                     # the end frames (the rests) take their own gap exactly
            sm = np.where(sm >= 3, sm, sm * np.clip((sm - 1) / 2, 0, 1))   # a 1 px dead zone (standing feet), eased in by 3 px
            rec = []
            for f, (g, fb, xl, xr), gs in zip(fs, ms, sm):
                if gs < 0.05: shutil.copy(os.path.join(src, f), os.path.join(od, f)); rec.append(0.0); continue
                Image.fromarray(warp(load(os.path.join(src, f)), float(gs), fb, xl), 'RGBA').save(os.path.join(od, f)); rec.append(round(float(gs), 2))
            for x in os.listdir(src):
                if not x.startswith('frame-') and x.endswith('.json'): shutil.copy(os.path.join(src, x), os.path.join(od, x))
            report[os.path.basename(src.rstrip('/'))] = dict(gapMeasured=[round(float(x), 1) for x in gaps], gapApplied=rec)
        else:
            a = load(src); g, fb, xl, xr = measure(a); gap = max(0.0, g - fb)
            Image.fromarray(warp(a, float(gap), fb, xl), 'RGBA').save(os.path.join(out, os.path.basename(src)))
            report[os.path.basename(src)] = dict(ground=g, feet=fb, feetLeft=xl, gap=gap)
    json.dump(report, open(os.path.join(out, 'feet.json'), 'w'), indent=0); print(json.dumps({k: (v if 'gap' in v else '...') for k, v in report.items()})[:600])
