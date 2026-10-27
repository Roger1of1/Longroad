"""Torn-paper edges and highlighter strokes for the yellow-pad mock-ups, generated once from fixed seeds.

The white patches have different sizes on every screen (and grow with Dynamic Type), so they cannot be one stretched
image like the picture's wash masks. Instead this script writes small 1-D profile tables, and the patch outline is built
from them at layout time: walk the rounded rectangle's perimeter, and at arc length s push the edge in or out by
`edge[s]`. The fibre fringe beyond the edge is `fringe[s]` wide. The same tables drive the mock (a few lines of JS in
template.html) and would drive the app (a SwiftUI `Shape` reading `tear-profiles.json`), so both draw the same outlines.

Everything is in points, sampled every 1 pt, and periodic (the last sample joins the first), so a perimeter of any
length up to `LENGTH` closes without a seam. Deterministic: the same seed gives the same table on every machine
(numpy's PCG64 with a fixed seed). The arrays are stored as base64 of signed bytes in steps of `QUANT` pt
(`value = byte * QUANT`), which keeps the file small enough to ship and to inline.

    python3 tears.py            # writes ../assets/tear-profiles.json and prints a summary
"""
import base64
import json
import os

import numpy as np

LENGTH = 2048                 # samples per profile (1 pt each): enough for a 340 x 680 pt patch
PATCH_SEEDS = 12              # profiles for patches (a screen uses each seed once)
MARK_SEEDS = 8                # profiles for highlighter strokes
MARK_LENGTH = 512             # samples per highlighter edge (1 pt each)
QUANT = 0.05                  # pt per stored step (int8: up to ±6.35 pt)

# Torn edge, in points. Positive pushes the edge outward from the nominal rectangle.
TEAR = dict(
    low=(1.3, 64.0),          # (amplitude, wavelength): the slow wander of the tear
    mid=(0.75, 13.0),         # the tear's lumps
    jag=(0.5, (1.6, 4.2)),    # (amplitude, random spacing range): straight fibre-to-fibre steps, piecewise linear
    fringe=(0.55, 1.9, 9.0),  # (min, max, wavelength): the thin, half-translucent fibre band outside the edge
)
CORNER = (2.5, 7.0)           # random corner radius range, pt (each corner its own)


def periodic_smooth(n, wavelength, rng):
    """Periodic value noise in [-1, 1]: random values on a circular grid, Catmull-Rom interpolated."""
    k = max(3, int(round(n / wavelength)))
    g = rng.uniform(-1, 1, k)
    t = np.arange(n) * k / n
    i = np.floor(t).astype(int)
    f = t - i
    p0, p1, p2, p3 = g[(i - 1) % k], g[i % k], g[(i + 1) % k], g[(i + 2) % k]
    v = 0.5 * (2 * p1 + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (-p0 + 3 * p1 - 3 * p2 + p3) * f ** 3)
    return v / max(1e-6, np.abs(v).max())


def periodic_jag(n, spacing, rng):
    """Periodic piecewise-linear noise in [-1, 1] with random knot spacing: the torn fibres' straight little steps."""
    knots = [0.0]
    while knots[-1] < n - spacing[1]:
        knots.append(knots[-1] + rng.uniform(*spacing))
    knots = np.array(knots)
    vals = rng.uniform(-1, 1, len(knots))
    xs = np.concatenate([knots, [n]])
    ys = np.concatenate([vals, [vals[0]]])
    return np.interp(np.arange(n), xs, ys)


def q(a):
    """Signed bytes in steps of QUANT, base64."""
    b = np.clip(np.round(np.asarray(a) / QUANT), -127, 127).astype(np.int8)
    return base64.b64encode(b.tobytes()).decode()


def dq(s):
    return np.frombuffer(base64.b64decode(s), dtype=np.int8).astype(np.float32) * QUANT


def patch_profile(seed):
    rng = np.random.default_rng(1000 + seed)
    (a_low, w_low), (a_mid, w_mid), (a_jag, sp) = TEAR['low'], TEAR['mid'], TEAR['jag']
    edge = (a_low * periodic_smooth(LENGTH, w_low, rng) + a_mid * periodic_smooth(LENGTH, w_mid, rng)
            + a_jag * periodic_jag(LENGTH, sp, rng))
    fmin, fmax, fw = TEAR['fringe']
    fringe = fmin + (fmax - fmin) * (0.5 + 0.5 * periodic_smooth(LENGTH, fw, rng)) ** 1.6
    corners = rng.uniform(*CORNER, 4)
    phase = int(rng.integers(0, LENGTH))   # where on the table the perimeter starts
    return dict(seed=seed, phase=phase, corners=[round(float(c), 2) for c in corners],
                edge=q(edge), fringe=q(fringe))


def mark_profile(seed):
    """A chisel-tip highlighter stroke: wobble of its top and bottom edges (pt), the slant of each end (pt of x across the
    stroke's height), how far it reaches past the words (pt), its lean (degrees) and where its ink pooled (pt from each end)."""
    rng = np.random.default_rng(5000 + seed)
    top = 0.55 * periodic_smooth(MARK_LENGTH, 38.0, rng) + 0.18 * periodic_smooth(MARK_LENGTH, 7.0, rng)
    bot = 0.55 * periodic_smooth(MARK_LENGTH, 41.0, rng) + 0.18 * periodic_smooth(MARK_LENGTH, 6.0, rng)
    return dict(seed=seed,
                top=q(top), bottom=q(bot),
                slant_start=round(float(rng.uniform(1.5, 3.5)), 2), slant_end=round(float(rng.uniform(-1.0, 2.5)), 2),
                reach_start=round(float(rng.uniform(3.0, 5.0)), 2), reach_end=round(float(rng.uniform(3.5, 6.5)), 2),
                lean=round(float(rng.uniform(-0.9, 0.2)), 2),
                pool_start=round(float(rng.uniform(3.0, 5.5)), 2), pool_end=round(float(rng.uniform(2.0, 4.0)), 2))


def tables():
    return dict(
        about='Torn-patch and highlighter profiles for Longroad (yellow-pad mock, 27 October 2026). Points, 1 pt per sample, '
              'periodic. Generated by docs/specs/ui-mocks/yellow-pad/src/tears.py; do not edit by hand.',
        step=1.0, length=LENGTH, quant=QUANT, mark_length=MARK_LENGTH, tear=dict(TEAR, corner=CORNER),
        patches=[patch_profile(s) for s in range(PATCH_SEEDS)],
        marks=[mark_profile(s) for s in range(MARK_SEEDS)],
    )


def write(path):
    t = tables()
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(t, f, separators=(',', ':'))
    return t


if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, '..', 'assets', 'tear-profiles.json')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    t = write(out)
    e = np.array([dq(p['edge']) for p in t['patches']])
    fr = np.array([dq(p['fringe']) for p in t['patches']])
    print('wrote', os.path.relpath(out), os.path.getsize(out) // 1024, 'KB')
    print('edge offset: mean %.2f, |max| %.2f pt; 90%% within ±%.2f pt' % (e.mean(), np.abs(e).max(), np.percentile(np.abs(e), 90)))
    print('fringe width: %.2f–%.2f pt, mean %.2f' % (fr.min(), fr.max(), fr.mean()))
