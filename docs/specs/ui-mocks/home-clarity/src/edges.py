"""Watercolor edge masks for the picture-join variants (P1, P2).

Generated once, as the app would (for example in tools/watercolor-art): two grayscale alpha images per variant,
`edge` (where the wash is: a ragged, slightly feathered edge with a faint bleed beyond it) and `rim` (the darker line
where the pigment pooled as the wash dried, just inside the edge). The app masks the live picture with `edge` and lays
a warm grey through `rim` with `.blendMode(.multiply)`; no per-frame filter is involved.
"""
import numpy as np
from PIL import Image


def smooth_noise(w, h, cell, seed):
    """Value noise in [-1, 1]: a coarse random grid resized with bicubic interpolation."""
    rng = np.random.default_rng(seed)
    gw, gh = max(2, int(w / cell) + 3), max(2, int(h / cell) + 3)
    g = rng.uniform(0, 255, (gh, gw)).astype(np.uint8)
    im = Image.fromarray(g, 'L').resize((gw * cell, gh * cell), Image.BICUBIC).crop((cell, cell, cell + w, cell + h))
    return np.asarray(im, dtype=np.float32) / 127.5 - 1.0


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def masks(w, h, edges='ltrb', inset=18.0, cells=(150, 40, 3), amp=(13.0, 3.0, 0.35), feather=1.2, corner=16.0,
          thin_w=26.0, thin_a=0.12, bleed=0.1, rim_w=7.0, rim_a=0.5, seed=1):
    """Pixel-sized masks. `edges` names the ragged sides; `inset` is the mean distance of the edge from the frame;
    `cells`/`amp` set the low (the edge's slow undulation), mid and grain noise; `corner` rounds the corners;
    `thin_*` lightens the wash just inside the edge, `rim_*` is the pooled line at the edge, `bleed` the faint
    feathering beyond it."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ds = []
    if 'l' in edges:
        ds.append(xx)
    if 'r' in edges:
        ds.append(w - 1 - xx)
    if 't' in edges:
        ds.append(yy)
    if 'b' in edges:
        ds.append(h - 1 - yy)
    D = np.stack(ds)
    m = D.min(0)
    d = m - corner * np.log(np.exp(-(D - m) / corner).sum(0))   # smooth minimum: rounded, uneven corners
    n = sum(a * smooth_noise(w, h, c, seed + i) for i, (a, c) in enumerate(zip(amp, cells)))
    s = d - inset + n                                             # > 0 inside the wash
    core = smoothstep(-feather, feather, s)
    vary = 0.5 + 0.5 * smooth_noise(w, h, 60, seed + 7)           # pooling is uneven along the edge
    thin = 1 - thin_a * np.exp(-np.maximum(s, 0) / thin_w) * (0.6 + 0.4 * vary)
    halo = bleed * np.exp(np.minimum(s, 0) / 6.0) * (0.5 + 0.5 * smooth_noise(w, h, 12, seed + 3)) * (s < 0)
    edge = np.clip(np.maximum(core * thin, halo), 0, 1)
    band = np.exp(-((s - rim_w * 0.5) / rim_w) ** 2)
    rim = np.clip(band * rim_a * (0.35 + 0.65 * vary), 0, 1) * core
    to = lambda a: Image.fromarray((a * 255).astype(np.uint8), 'L')
    return to(edge), to(rim)


def alpha_png(gray):
    """A white RGBA image whose alpha is `gray` (for CSS mask-image and for the app's mask asset)."""
    im = Image.new('RGBA', gray.size, (255, 255, 255, 0))
    im.putalpha(gray)
    return im
