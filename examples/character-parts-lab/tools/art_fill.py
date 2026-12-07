#!/usr/bin/env python3
"""Interim art for the joints and hands, derived from the illustrator's own paint (round 6, 31 October 2026).

    python3 examples/character-parts-lab/tools/make_standins.py          # writes these with the other stand-ins (art/standins/)
    python3 examples/character-parts-lab/tools/art_fill.py measure       # each joint end before and after, against the spec
    python3 examples/character-parts-lab/tools/art_fill.py attempts      # the hand shapes tried and not shipped, for the review page
    node examples/character-parts-lab/tools/art_fill_review.js           # the review page, docs/specs/ui-mocks/art-fill/

Roger: "有些画师没覆盖到的关节连接和手势你能按照风格自己生成补齐吗". Her first PSD's limbs end short of their joints, with a dark
contour on the ends the joint covers, and there is one hand per side. Until she paints the step 2 parts
(docs/ui-artist/parts-v2-spec.md, sections 3 and 4), this module derives the missing pieces from her pixels with deterministic image
processing only (NumPy and Pillow): no generative model of any kind, no new painting (D-UI-2, D-UI-13). Every piece is interim and
is listed in art/standins/parts.json with its sources, its method and the step 2 layer that replaces it.

Joint ends (`extend_end`, `joint_ends`). For each covered end of a limb (the end another part is drawn over at the joint), in the
bone's frame at the pivot (t along the bone, outwards past the pivot; s across it):
  1. her dark contour is lifted from the paint: rim pixels darker than the paint just inside are refilled with that paint (a
     normalised blur of the light paint), so nothing of the outline is carried along;
  2. past a cut line (half the end's width short of its tip, never past the pivot) the end becomes the convex hull of her part,
     the joint disc (the spec's half width round the pivot) and a cap disc whose far point is the spec's "past the pivot" length
     (section 3's table): round, centred on the pivot, filling the disc;
  3. its colour is her paint mirrored back and forth about the cut, at the same share across the limb (each column of the
     cross-section keeps its own light and shade, and the wash texture continues without a seam), with no contour;
  4. her original part fades into it over 12 px across the cut, so her side outlines stay where the part is seen.
Ends on top keep her drawing, except the far upper arm's elbow end, stretched along the bone to the spec's length (a warp of her
own end and outline). The pieces are rig v2's limbs (`fills` in art/standins/parts.json); the version 1 parts stay hers.

Hands (`RECIPES`, `gesture`): her two hands are mittens in one line and one wash. Each shape is her hand (or her other hand, read
into this hand's frame) through a few warps read off her drawing in the hand's frame (the notch between thumb and fingers, the
thumb's base, the knuckle line): the thumb turned about its base, the fingers shortened from the knuckle line (from the side,
curling fingers shorten), fanned or thickened, and for a hook the fingers bent round a cylinder at the knuckle line and laid over
the palm. The warps are composed and her pixels sampled once, so her outline keeps its weight. The wrist end stays as she drew
it. `SHIP` and `RATING` record which shapes ship and how they rate; `ATTEMPTS`, the ones tried and left for her.

Eyes and mouth (`face_pieces`): eye.up raises the black of her eye under her lid, over her eye white; eye.smile raises and bows
her closed-eye stroke; mouth.yawn is her mouth stroke as both lips of an open O, filled with a deep red from her scarf.

Deterministic: the same parts give the same pixels, whatever the CPU (5 December 2026; checked with OpenBLAS's AVX-512 and AVX2
kernels and numpy's own SIMD paths on and off). A length is taken in plain IEEE steps (`length`), not by np.linalg.norm: numpy
hands its sum of squares to BLAS, and OpenBLAS picks its kernel by the CPU (on an AVX-512 machine it rounds the sum once, a fused
multiply-add; on an AVX2 one, such as GitHub's AMD runners, twice), so the near hand's frame came out a last bit apart. And a fully
transparent pixel is written without colour (`Layer.image`): whether a sample at the paint's edge came to 0 or to a few ulps rests
on that last bit, and gave such pixels a colour on one machine and none on another. Build-time only (Pillow, NumPy).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"

# docs/ui-artist/parts-v2-spec.md, section 3: past the pivot, at least (PSD px)
SPEC_PAST = {"hip": 80, "shoulder": 60, "waist": 70, "elbow": 55, "knee": 45, "wrist": 35, "neck": 30, "ankle": 25}
HAND_BONE = 96.0   # the hand's bone continues the forearm by 0.4 units (lab/rig.js, tools/parts_audit.py)

# The covered ends of her limbs: (part, pivot landmark, the bone's other end, joint, what is drawn over it)
COVERED_ENDS = [
    # (part, pivot, other end of the bone, joint, drawn over it by, options: r = the joint's half width from the spec's joint
    # table, the radius of the disc the end must fill; cut, band: see extend_end)
    ("thigh_near", "hip", "kneeN", "hip", "the pelvis", {"r": 72}),
    ("thigh_far", "hip", "kneeF", "hip", "the pelvis and the near thigh", {"r": 44}),
    ("shin_near", "kneeN", "ankleN", "knee", "the near thigh", {"r": 34}),
    ("shin_near", "ankleN", "kneeN", "ankle", "the near shoe", {"r": 11, "cut": -2, "band": 10}),
    ("shin_far", "kneeF", "ankleF", "knee", "the far thigh", {"r": 29}),
    ("shin_far", "ankleF", "kneeF", "ankle", "the far shoe", {"r": 11, "cut": -2, "band": 10}),
    ("uarm_near", "shoulderN", "elbowN", "shoulder", "the shoulder cap", {"r": 41}),
    ("uarm_near", "elbowN", "shoulderN", "elbow", "the near forearm", {"r": 45}),
    ("uarm_far", "shoulderF", "elbowF", "shoulder", "the chest", {"r": 34}),
    ("farm_far", "elbowF", "wristF", "elbow", "the far upper arm", {"r": 36}),
    ("neck", "neckBase", "headBase", "neck", "the chest and the collar", {"r": 20, "band": 12}),
    ("neck", "headBase", "neckBase", "neck", "the face", {"r": 20, "band": 12}),
]
# Ends on top that are short of the spec: stretched along the bone with her outline (as COVERED_ENDS; r for the measure)
TOP_ENDS = [("uarm_far", "elbowF", "shoulderF", "elbow", None, {"r": 36})]
# The step 2 layer that replaces each derived limb (spec section 4)
LIMBS = ["thigh_near", "thigh_far", "shin_near", "shin_far", "uarm_near", "uarm_far", "farm_far", "neck"]


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def length(v):
    """A 2D vector's length, the same to the last bit on every machine (np.linalg.norm's goes through BLAS: see the module's
    docstring)."""
    x, y = float(v[0]), float(v[1])
    return math.sqrt(x * x + y * y)


def landmarks():
    L = {k: np.array(v, float) for k, v in json.loads((ART / "landmarks.json").read_text()).items()}
    for s in ("N", "F"):
        d = L["wrist" + s] - L["elbow" + s]
        L["hand" + s] = L["wrist" + s] + d / length(d) * HAND_BONE
    return L


class Layer:
    """A premultiplied float RGBA image placed on the PSD canvas: a[y - oy, x - ox]."""

    def __init__(self, a, ox, oy):
        self.a, self.ox, self.oy = a, int(ox), int(oy)

    @classmethod
    def load(cls, path, box, pad=0):
        im = np.asarray(Image.open(path).convert("RGBA"), np.float64) / 255.0
        im[..., :3] *= im[..., 3:4]
        x0, y0, x1, y1 = box
        a = np.zeros((y1 - y0 + 2 * pad, x1 - x0 + 2 * pad, 4))
        a[pad:pad + y1 - y0, pad:pad + x1 - x0] = im
        return cls(a, x0 - pad, y0 - pad)

    def padded(self, pad):
        h, w = self.a.shape[:2]
        a = np.zeros((h + 2 * pad, w + 2 * pad, 4))
        a[pad:pad + h, pad:pad + w] = self.a
        return Layer(a, self.ox - pad, self.oy - pad)

    def grid(self):
        h, w = self.a.shape[:2]
        ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
        return xs + self.ox + 0.5, ys + self.oy + 0.5

    def sample(self, X, Y, a=None):
        """Bilinear samples at PSD points (pixel centres at +0.5), zero outside."""
        a = self.a if a is None else a
        h, w = a.shape[:2]
        fx, fy = X - self.ox - 0.5, Y - self.oy - 0.5
        x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
        u, v = (fx - x0)[..., None], (fy - y0)[..., None]
        out = np.zeros(X.shape + (a.shape[2],))
        for dx, dy, wgt in ((0, 0, (1 - u) * (1 - v)), (1, 0, u * (1 - v)), (0, 1, (1 - u) * v), (1, 1, u * v)):
            xi, yi = x0 + dx, y0 + dy
            ok = (xi >= 0) & (xi < w) & (yi >= 0) & (yi < h)
            val = np.zeros(X.shape + (a.shape[2],))
            val[ok] = a[yi[ok], xi[ok]]
            out += val * wgt
        return out

    def image(self):
        """(straight RGBA image cropped to the paint, [x0, y0, x1, y1]) or (None, None)."""
        alpha = self.a[..., 3]
        ys, xs = np.nonzero(alpha > 0.5 / 255)
        if not len(xs):
            return None, None
        x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
        c = self.a[y0:y1, x0:x1]
        al = c[..., 3:4]
        rgb = np.where(al > 0, c[..., :3] / np.maximum(al, 1e-12), 0)
        out = np.round(np.clip(np.concatenate([rgb, al], axis=2), 0, 1) * 255).astype(np.uint8)
        # A pixel whose alpha rounds to 0 has no colour: its colour would be a sample's residue (a weight of exactly 0 or of a few
        # ulps, by the geometry's last bit), unseen and not the same on every machine (the module's docstring)
        out[out[..., 3] == 0] = 0
        return Image.fromarray(out, "RGBA"), [x0 + self.ox, y0 + self.oy, x1 + self.ox, y1 + self.oy]


def blur(a, sigma):
    """Separable Gaussian blur over the first two axes, zero outside."""
    r = max(1, int(3 * sigma))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    out = np.apply_along_axis(lambda v: np.convolve(v, k, mode="same"), 0, a)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="same"), 1, out)


def erode(mask, k):
    """Chessboard erosion of a boolean mask by k pixels."""
    m = mask.copy()
    for _ in range(k):
        p = np.pad(m, 1, constant_values=False)
        m = m & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:] & p[:-2, :-2] & p[:-2, 2:] & p[2:, :-2] & p[2:, 2:]
    return m


def straight_rgb(a):
    al = a[..., 3:4]
    return np.where(al > 1e-6, a[..., :3] / np.maximum(al, 1e-6), 0)


def lum(rgb):
    return rgb @ np.array([0.299, 0.587, 0.114])


def paint_field(a, rim=5, sigma=3.0):
    """Her paint without her outline, spread a few px past the edge: straight RGB everywhere near the part. Pixels within `rim` px
    of the edge that are darker than 0.8 of the paint just inside them (the contour, the dark antialiased edge) and every
    transparent pixel take a normalised blur of the light paint round them."""
    rgb = straight_rgb(a)
    m = a[..., 3] > 0.5
    inner = erode(m, rim)
    L = lum(rgb)
    ref = blur(np.concatenate([rgb * inner[..., None], inner[..., None].astype(float)], axis=2), 6.0)
    ref_l = lum(np.where(ref[..., 3:4] > 1e-3, ref[..., :3] / np.maximum(ref[..., 3:4], 1e-6), 0))
    dark = m & ~inner & (L < 0.8 * ref_l)
    good = (m & ~dark).astype(float)[..., None]
    out = rgb.copy()
    fill = None
    for s in (sigma, 2 * sigma, 4 * sigma, 8 * sigma):
        f = blur(np.concatenate([rgb * good, good], axis=2), s)
        f = np.where(f[..., 3:4] > 1e-3, f[..., :3] / np.maximum(f[..., 3:4], 1e-6), np.nan)
        fill = f if fill is None else np.where(np.isnan(fill), f, fill)
    fill = np.nan_to_num(fill, nan=0.0)
    out = np.where(good > 0, rgb, fill)
    return out, dark


def frame(pivot, other):
    """Unit vectors at a joint: u outwards past the pivot (away from the bone's other end), n across."""
    u = (pivot - other) / length(pivot - other)
    return u, np.array([-u[1], u[0]])


def profile(m, T, S, t_lo, t_hi):
    """The part's extent across the bone (s_lo, s_hi) per 1-px slice of t in [t_lo, t_hi), smoothed; NaN where empty."""
    n = int(np.ceil(t_hi - t_lo))
    lo, hi = np.full(n, np.nan), np.full(n, np.nan)
    k = np.floor(T[m] - t_lo).astype(int)
    s = S[m]
    ok = (k >= 0) & (k < n)
    for i in range(n):
        sel = s[ok & (k == i)]
        if len(sel):
            lo[i], hi[i] = sel.min(), sel.max()
    for arr in (lo, hi):
        good = ~np.isnan(arr)
        if good.sum() >= 3:
            sm = np.convolve(np.where(good, arr, 0), np.ones(5), "same") / np.maximum(np.convolve(good.astype(float), np.ones(5), "same"), 1e-9)
            arr[good] = sm[good]
    return lo, hi


def hull(points):
    """Convex hull of 2D points (Andrew's monotone chain), counter-clockwise."""
    pts = sorted(set(map(tuple, np.round(points, 2))))
    if len(pts) < 3:
        return pts
    cross = lambda o, a, b: (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def polygon_alpha(shape, ox, oy, poly, k=4):
    """A polygon (PSD px) rasterised on a layer's grid with k x k supersampling: coverage in [0, 1]."""
    h, w = shape
    im = Image.new("L", (w * k, h * k), 0)
    ImageDraw.Draw(im).polygon([((x - ox) * k, (y - oy) * k) for x, y in poly], fill=255)
    return np.asarray(im.resize((w, h), Image.BOX), np.float64) / 255.0


def extend_end(layer, pivot, other, want, r, fade=6.0, cut=None, band=None):
    """A covered end continued past the pivot (see the module's docstring). The new end is the convex hull of her part past the
    cut, the joint disc (radius r round the pivot) and a cap disc (radius r, or her own half width there if smaller) whose far
    point is `want` past the pivot: round, centred on the pivot, filling the joint disc. `cut`: the cut line (px past the pivot)
    instead of the default, half her end's width short of its tip; `band`: how far back from the cut her paint is mirrored
    (default 0.6 of the part behind the cut, at most 44 px), shorter where another colour lies behind (the sock above the shoe).
    Returns a new Layer and a record of the cut, widths and lengths."""
    L0 = layer.padded(int(want) + int(r) + 24)
    a = L0.a
    X, Y = L0.grid()
    u, n = frame(pivot, other)
    T = (X - pivot[0]) * u[0] + (Y - pivot[1]) * u[1]
    S = (X - pivot[0]) * n[0] + (Y - pivot[1]) * n[1]
    m = a[..., 3] > 0.5
    past = float(T[m].max())
    t_min = float(T[m].min())
    lo_p, hi_p = profile(m, T, S, t_min, past + 1)
    at = lambda t: int(np.clip(round(t - t_min), 0, len(lo_p) - 1))
    w_piv = hi_p[at(min(0.0, past - 1))] - lo_p[at(min(0.0, past - 1))]
    t0 = min(-4.0, past - 0.5 * w_piv - 4.0) if cut is None else float(cut)
    t0 = max(t0, t_min + 12.0)
    band = float(np.clip(0.6 * (t0 - t_min), 8.0, 44.0)) if band is None else float(band)
    s_lo0, s_hi0 = np.nanmean(lo_p[at(t0 - 4):at(t0) + 1]), np.nanmean(hi_p[at(t0 - 4):at(t0) + 1])
    r_cap = min(float(r), 0.5 * (s_hi0 - s_lo0))
    reach = max(float(want), past)
    # The end's outline: the hull of her part past the cut and the two discs
    to_xy = lambda t, s_: (pivot[0] + t * u[0] + s_ * n[0], pivot[1] + t * u[1] + s_ * n[1])
    ang = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    sel = m & (T >= t0 - 2)
    pts = [np.stack([X[sel], Y[sel]], axis=1)]
    for tc, rc in ((0.0, float(r)), (reach - r_cap, r_cap)):
        pts.append(np.stack(to_xy(tc + rc * np.cos(ang), rc * np.sin(ang)), axis=1))
    end_alpha = polygon_alpha(m.shape, L0.ox, L0.oy, hull(np.concatenate(pts))) * (T > t0 - fade - 2)
    alpha_new = np.maximum(end_alpha, a[..., 3] * (T > t0 - fade - 2))
    # Colour: her paint (outline lifted) mirrored about the cut, at the same share across the limb
    rgb, dark = paint_field(a)
    k_new = alpha_new > 0.02
    lo_u, hi_u = profile(k_new, T, S, t_min, reach + 2)
    kk = np.clip(np.round(T - t_min).astype(int), 0, len(lo_u) - 1)
    lo_here, hi_here = np.nan_to_num(lo_u[kk], nan=s_lo0), np.nan_to_num(hi_u[kk], nan=s_hi0)
    tri = np.mod(T - t0, 2 * band)
    t_src = t0 - np.where(tri <= band, tri, 2 * band - tri)
    k = np.clip(np.round(t_src - t_min).astype(int), 0, len(lo_p) - 1)
    lo_s, hi_s = np.nan_to_num(lo_p[k], nan=s_lo0), np.nan_to_num(hi_p[k], nan=s_hi0)
    f = np.clip((S - lo_here) / np.maximum(hi_here - lo_here, 1e-6), 0, 1)
    s_src = lo_s + 1.5 + f * np.maximum(hi_s - lo_s - 3.0, 1.0)
    Xs, Ys = to_xy(t_src, s_src)
    rgb_new = L0.sample(Xs, Ys, rgb)
    synth = np.concatenate([rgb_new * alpha_new[..., None], alpha_new[..., None]], axis=2)
    w = smoothstep((T - (t0 - fade)) / (2 * fade))[..., None]
    out = np.where((T < t0 - fade)[..., None], a, a * (1 - w) + synth * w)
    rec = {"pastBefore": round(past, 1), "pastAfter": round(reach, 1), "cut": round(float(t0), 1), "radius": round(float(r), 1),
           "capRadius": round(float(r_cap), 1), "mirrorBand": round(band, 1),
           "contourPixelsLifted": int((dark & (T > t0 - fade)).sum())}
    return Layer(out, L0.ox, L0.oy), rec


def stretch_end(layer, pivot, other, want, start=None):
    """An end on top stretched along the bone to reach `want` px past the pivot, outline and all (a warp of her own end)."""
    L0 = layer.padded(int(want) + 16)
    X, Y = L0.grid()
    u, n = frame(pivot, other)
    T = (X - pivot[0]) * u[0] + (Y - pivot[1]) * u[1]
    m = L0.a[..., 3] > 0.5
    past = float(T[m].max())
    if past >= want:
        return layer, {"pastBefore": round(past, 1), "pastAfter": round(past, 1)}
    ta = -12.0 if start is None else start
    k = (past - ta) / (want - ta)
    Tsrc = np.where(T > ta, ta + (T - ta) * k, T)
    Xs, Ys = X + (Tsrc - T) * u[0], Y + (Tsrc - T) * u[1]
    out = L0.sample(Xs, Ys)
    return Layer(out, L0.ox, L0.oy), {"pastBefore": round(past, 1), "pastAfter": round(float(want), 1), "warpFrom": ta}


def joint_ends(meta, L):
    """The limbs with their covered ends continued and the short ends on top stretched: {part: (Layer, [records])}."""
    out = {}
    for part in LIMBS:
        out[part] = (Layer.load(ART / f"{part}.png", meta["parts"][part]["bbox"]), [])
    for part, piv, oth, joint, under, opts in COVERED_ENDS:
        lay, recs = out[part]
        lay, rec = extend_end(lay, L[piv], L[oth], SPEC_PAST[joint], **opts)
        recs.append(dict(rec, end=f"{joint} ({piv})", covered=True, under=under, spec=SPEC_PAST[joint]))
        out[part] = (lay, recs)
    for part, piv, oth, joint, _, opts in TOP_ENDS:
        lay, recs = out[part]
        lay, rec = stretch_end(lay, L[piv], L[oth], SPEC_PAST[joint])
        recs.append(dict(rec, end=f"{joint} ({piv})", covered=False, spec=SPEC_PAST[joint]))
        out[part] = (lay, recs)
    return out


# ---------- Hands: her two hands re-posed by warps of her own strokes ----------
# The hand's frame: origin at the wrist pivot, a along the hand's bone (towards the fingertips), b across it (her thumb is at b < 0
# on both hands). Every warp is an inverse map: for each output pixel, where in the source to sample her paint (bilinear).

class HandFrame:
    def __init__(self, wrist, tip):
        self.w = np.asarray(wrist, float)
        self.ax = (np.asarray(tip, float) - self.w) / length(np.asarray(tip, float) - self.w)
        self.bx = np.array([-self.ax[1], self.ax[0]])

    def ab(self, X, Y):
        dx, dy = X - self.w[0], Y - self.w[1]
        return dx * self.ax[0] + dy * self.ax[1], dx * self.bx[0] + dy * self.bx[1]

    def xy(self, a, b):
        return self.w[0] + a * self.ax[0] + b * self.bx[0], self.w[1] + a * self.ax[1] + b * self.bx[1]


def warp(layer, F, inverse, pad=40):
    """Her hand warped: `inverse(a, b) -> (a_src, b_src)` in the hand frame F, sampled bilinearly from her pixels."""
    L0 = layer.padded(pad)
    X, Y = L0.grid()
    a, b = F.ab(X, Y)
    a_s, b_s = inverse(a, b)
    Xs, Ys = F.xy(a_s, b_s)
    return Layer(layer.sample(Xs, Ys), L0.ox, L0.oy)


def over_layers(top, bottom):
    """Premultiplied source-over of two layers on the union of their windows."""
    ox, oy = min(top.ox, bottom.ox), min(top.oy, bottom.oy)
    x1 = max(top.ox + top.a.shape[1], bottom.ox + bottom.a.shape[1])
    y1 = max(top.oy + top.a.shape[0], bottom.oy + bottom.a.shape[0])
    out = np.zeros((y1 - oy, x1 - ox, 4))

    def put(l):
        z = np.zeros_like(out)
        z[l.oy - oy:l.oy - oy + l.a.shape[0], l.ox - ox:l.ox - ox + l.a.shape[1]] = l.a
        return z
    t, bt = put(top), put(bottom)
    return Layer(t + bt * (1 - t[..., 3:4]), ox, oy)


def masked_layer(layer, F, keep):
    """The layer with alpha times keep(a, b) (a soft mask in the hand frame)."""
    X, Y = layer.grid()
    a, b = F.ab(X, Y)
    return Layer(layer.a * keep(a, b)[..., None], layer.ox, layer.oy)


def rot_about(a, b, ca, cb, deg):
    t = np.radians(deg)
    da, db = a - ca, b - cb
    return ca + da * np.cos(t) - db * np.sin(t), cb + da * np.sin(t) + db * np.cos(t)


def thumb_weight(a, b, H):
    """1 on her thumb (beyond the line from the notch to the thumb's base, on the thumb's side), 0 on the palm and fingers, a
    soft step of a few px across the line and round the base so the paint between stretches instead of tearing."""
    (na, nb), (ba, bb) = H["notch"], H["base"]
    da, db = na - ba, nb - bb
    ln = np.hypot(da, db)
    side = ((a - ba) * db - (b - bb) * da) / ln          # > 0 on the thumb's side of the base -> notch line
    side *= -1 if (H["thumb_side_probe"][0] - ba) * db - (H["thumb_side_probe"][1] - bb) * da < 0 else 1
    near_base = smoothstep(np.hypot(a - ba, b - bb) / 14.0)
    return smoothstep((side + 3.0) / 8.0) * near_base


def thumb_turn(deg, H):
    """Inverse warp: her thumb turned about its base by deg (+ towards the fingers, - away)."""
    ba, bb = H["base"]

    def inv(a, b):
        w = thumb_weight(a, b, H)
        return rot_about(a, b, ba, bb, -deg * w)
    return inv


def fingers_scale(k, H, a_from=None):
    """Inverse warp: the fingers shortened (k < 1) or lengthened from the knuckle line, the end kept round."""
    ak = H["knuckles"] if a_from is None else a_from

    def inv(a, b):
        return np.where(a > ak, ak + (a - ak) / k, a), b
    return inv


def thicken(k, H, a0=None):
    """Inverse warp: the hand made thicker across (k > 1) from a0 to the tip, about its middle line."""
    a0 = H["knuckles"] - 25 if a0 is None else a0
    c = H["mid"]

    def inv(a, b):
        s = 1 + (k - 1) * smoothstep((a - a0) / 25.0)
        return a, c + (b - c) / s
    return inv


def bend(ak, b0, R, side, total):
    """Inverse warp, for the bent part only: the hand past the knuckle line `ak` bent round a cylinder (centre at b0 + side * R)
    by `total` degrees towards `side` (+1: +b), its neutral line at b0; past the bend it goes on straight. Returns (inverse, inside)
    where inside(a, b) tells which output points the bent part covers (the rest is the unbent hand)."""
    cb = b0 + side * R
    th = np.radians(total)

    def polar(a, b):
        va, vb = a - ak, b - cb
        phi = np.arctan2(va, -side * vb)
        return va, vb, phi

    def inv(a, b):
        va, vb, phi = polar(a, b)
        rho = np.hypot(va, vb)
        on_arc = (phi >= 0) & (phi <= th)
        a_arc, b_arc = ak + R * phi, cb - side * rho
        # past the arc: back by the whole turn, then straight on
        ra, rb = rot_about(a, b, ak, cb, -side * np.degrees(th))
        a_str, b_str = ak + R * th + (ra - ak), rb
        a_s = np.where(on_arc, a_arc, np.where(phi > th, a_str, a))
        b_s = np.where(on_arc, b_arc, np.where(phi > th, b_str, b))
        return a_s, b_s

    def inside(a, b):
        va, vb, phi = polar(a, b)
        return (phi >= 0) | (a > ak)
    return inv, inside


def bent(layer, F, ak, b0, R, side, total, pad=50):
    """Her hand with the fingers bent at the knuckle line: the bent fingers drawn over the palm (they fold over it)."""
    inv, inside = bend(ak, b0, R, side, total)
    # (the two pieces overlap by 3 px across the knuckle line, so no light seam shows where they meet)
    palm = masked_layer(layer, F, lambda a, b: 1 - smoothstep((a - ak - 1.0) / 2.0))
    fingers = masked_layer(layer, F, lambda a, b: smoothstep((a - ak + 4.0) / 2.0))
    L0 = layer.padded(pad)
    X, Y = L0.grid()
    a, b = F.ab(X, Y)
    a_s, b_s = inv(a, b)
    Xs, Ys = F.xy(a_s, b_s)
    f = fingers.sample(Xs, Ys) * inside(a, b)[..., None]
    return over_layers(Layer(f, L0.ox, L0.oy), palm)


def ink_weight(layer, F, px=1):
    """Her outline's weight kept after a squash: each pixel takes the darkest of itself and its neighbours px along the hand's
    cross direction where one of them is outline ink (a grey erosion of her own strokes, across only)."""
    X, Y = layer.grid()
    best = layer.a.copy()
    lum_best = lum(straight_rgb(best)) + (1 - best[..., 3])
    for d in range(1, px + 1):
        for sgn in (-1, 1):
            s_ = layer.sample(X + sgn * d * F.bx[0], Y + sgn * d * F.bx[1])
            l_ = lum(straight_rgb(s_)) + (1 - s_[..., 3])
            take = (l_ < lum_best) & (l_ < 0.45) & (layer.a[..., 3] > 0.3)
            best = np.where(take[..., None], np.concatenate([straight_rgb(s_) * layer.a[..., 3:4], layer.a[..., 3:4]], axis=2), best)
            lum_best = np.where(take, l_, lum_best)
    return Layer(best, layer.ox, layer.oy)


def finger(layer, F, H, width):
    """One finger: her hand's whole fingers block (both outlines, the round tip) squashed across to `width` px along its thumb-side
    edge, its outline weight restored (ink_weight), starting a little inside the knuckle line so it comes out of the fist."""
    ak, edge, full = H["knuckles"], H["finger_edge"], H["finger_width"]
    k = width / full

    def inv(a, b):
        return a, edge + (b - edge) / k
    x = warp(layer, F, inv)
    x = masked_layer(x, F, lambda a, b: smoothstep((a - (ak - 10)) / 4.0) * smoothstep((b - edge + 2.0) / 2.0))
    return ink_weight(x, F, 1)


# Her hands, read off her drawing in the hand frame (tools: the frame plots in docs/specs/ui-mocks/art-fill/): the notch between
# the thumb and the fingers, the thumb's base, the knuckle line, the fingertips, the hand's middle line, the fingers' thumb-side edge
HANDS = {
    "hand_near": {"bone": ("wristN", "handN"), "notch": (68.0, -30.0), "base": (38.0, -31.0), "thumb_side_probe": (60.0, -45.0),
                  "knuckles": 62.0, "tip": 108.0, "mid": -2.0, "finger_edge": -30.0, "finger_width": 58.0, "r": 24},
    "hand_far": {"bone": ("wristF", "handF"), "notch": (50.0, -30.0), "base": (24.0, -30.0), "thumb_side_probe": (45.0, -45.0),
                 "knuckles": 52.0, "tip": 104.0, "mid": -1.0, "finger_edge": -30.0, "finger_width": 58.0, "r": 23},
}


# ---------- The pieces, as make_standins.py writes them ----------

def hand_frame(slot, L):
    H = HANDS[slot]
    return H, HandFrame(L[H["bone"][0]], L[H["bone"][1]])


# Each hand shape as steps on her hand: ("from", her other hand read into this hand's frame), ("thumb", degrees: + towards the
# fingers), ("scale", the fingers' length from the knuckle line), ("thicken", across from before the knuckles), ("bend", side,
# degrees at the knuckle line), ("mirror",) across the bone, ("point", finger width: the fist with one squashed finger)
RECIPES = {
    "hand_near": {
        "open": [("from", "hand_far"), ("thumb", -14)],
        "fist": [("from", "hand_far"), ("thumb", 14), ("scale", 0.40), ("thicken", 1.1)],
        "scratch": [("bend", +1, 75)],
        "hold": [("thumb", 22), ("scale", 0.68)],
        "palm_up": [("mirror",)],
        "point": [("point", 22.0)],
    },
    "hand_far": {
        "open": [("thumb", -10), ("scale", 1.06)],
        "fist": [("thumb", 14), ("scale", 0.40), ("thicken", 1.1)],
        "scratch": [("bend", +1, 75)],
    },
}
STEP_TEXT = {
    "thumb": lambda d: f"the thumb turned {abs(d)} degrees {'in' if d > 0 else 'out'} about its base",
    "scale": lambda k: f"the fingers {'shortened' if k < 1 else 'lengthened'} to {round(k * 100)} % from the knuckle line"
                       + (" (they curl away from the viewer)" if k < 0.6 else ""),
    "thicken": lambda k: f"the knuckles {round((k - 1) * 100)} % thicker",
    "bend": lambda side, d: f"the fingers bent {d} degrees at the knuckle line round a 34 px cylinder (an arc warp), drawn over the palm",
    "mirror": lambda: "mirrored across the hand's bone (the thumb on the other side)",
    "point": lambda w: f"the fist (as hand_near.fist) with one finger: her fingers block squashed across to {w:g} px along its "
                       "thumb-side edge, its outline weight kept by a grey erosion of her strokes across the finger",
    "from": lambda o: f"{o}'s drawing in this hand's frame (her other hand, whose thumb stands clear of the fingers)",
}


def gesture(slot, name, lay, F, H):
    """One hand shape from her hand, by its recipe. The warps are composed into one map and her pixels sampled once (each
    resampling softens her outline); a bend, drawn as two pieces, comes last."""
    steps = RECIPES[slot][name]
    if steps[0][0] == "point":
        return over_layers(finger(lay, F, H, steps[0][1]), gesture(slot, "fist", lay, F, H))
    src, Fs, k = lay, F, 1.0
    invs, bends = [], []
    for step in steps:
        op, args = step[0], step[1:]
        if op == "from":
            Ho, Fs = hand_frame(args[0], landmarks())
            src = Layer.load(ART / f"{args[0]}.png", json.loads((ART / "parts.json").read_text())["parts"][args[0]]["bbox"])
            k = Ho["tip"] / H["tip"]
        elif op == "thumb":
            invs.append(thumb_turn(args[0], H))
        elif op == "scale":
            invs.append(fingers_scale(args[0], H))
        elif op == "thicken":
            invs.append(thicken(args[0], H))
        elif op == "mirror":
            invs.append(lambda a, b: (a, 2 * H["mid"] - b))
        elif op == "bend":
            bends.append(args)
    L0 = lay.padded(40)
    X, Y = L0.grid()
    a, b = F.ab(X, Y)
    for inv in reversed(invs):
        a, b = inv(a, b)
    Xs, Ys = Fs.xy(a * k, b * k)
    x = Layer(src.sample(Xs, Ys), L0.ox, L0.oy)
    for side, deg in bends:
        x = bent(x, F, H["knuckles"] - 4, H["mid"], 34.0, side, deg)
    return x


def gesture_method(slot, name):
    return "her drawn hand: " + "; ".join(STEP_TEXT[s[0]](*s[1:]) for s in RECIPES[slot][name]) + \
        " (warps of her pixels, her outline carried along; her wrist end as drawn)"


def hand_pieces(meta, L, wanted):
    """{"<slot>.<name>": (Layer, record)} for the shapes in `wanted` ({slot: [names]}). The wrist end stays as she drew it: continued
    to the spec's 35 px it showed beside the cuff whenever the wrist bends (her cuffs end 9 and 19 px past the wrist)."""
    out = {}
    for slot, names in wanted.items():
        H, F = hand_frame(slot, L)
        lay = Layer.load(ART / f"{slot}.png", meta["parts"][slot]["bbox"])
        for name in names:
            out[f"{slot}.{name}"] = (gesture(slot, name, lay, F, H), {"method": gesture_method(slot, name)})
    return out


# ---------- Eyes and mouth ----------
# Her features layer: the eye (her upper-lid stroke and the black of the eye under it, laid over the eye white `eye_hi`, which her
# PSD puts under the features) and the mouth (one curved stroke). Rows and columns from the features box, as make_standins.LID.
EYE = {"x0": 12, "x1": 56, "lid1": 45, "bottom": 77}


def eye_up(feat, white, drop=5):
    """Looking up: the black of her eye below the lid moved up `drop` px under the lid, laid over her eye white as her PSD
    layers them (so the white shows under the raised black and the eye reads as turned up; until 14 November 2026 the white was
    laid over the black and hid most of it). feat, white: Layers of the features and eye_hi parts."""
    f = feat.a.copy()
    x0, x1, l1, bt = EYE["x0"], EYE["x1"], EYE["lid1"], EYE["bottom"]
    under = f[l1:bt + 1, x0:x1].copy()
    lid = f[:l1, x0:x1].copy()
    f[l1 - drop:bt + 1, x0:x1] = 0
    f[l1 - drop:bt + 1 - drop, x0:x1] = under
    # her lid stroke stays on top of the raised black
    top = f[:l1, x0:x1]
    f[:l1, x0:x1] = lid + top * (1 - lid[..., 3:4])
    eye = Layer(f, feat.ox, feat.oy)
    return over_layers(eye, white)


def layer_from(im, box):
    """A Layer from a straight RGBA image placed at box's corner."""
    a = np.asarray(im.convert("RGBA"), np.float64) / 255.0
    a[..., :3] *= a[..., 3:4]
    return Layer(a, box[0], box[1])


def mouth_yawn(mouth, scarf, width=0.62, height=22.0):
    """A yawn: her smile stroke narrowed to `width` of itself as the mouth's lower lip, dropped half of `height`, the same stroke
    turned over as its upper lip half of `height` above where it was (the mouth opens about its place), and the opening between
    them filled with a deep red of her scarf (her palette), behind the strokes."""
    X, Y = mouth.grid()
    m = mouth.a
    ys, xs = np.nonzero(m[..., 3] > 0.5)
    cx = mouth.ox + 0.5 + xs.mean()
    cy = mouth.oy + 0.5 + ys.mean()
    pad = int(height) + 6
    L0 = mouth.padded(pad)
    X, Y = L0.grid()
    lower = mouth.sample(cx + (X - cx) / width, Y - 0.5 * height)
    upper = mouth.sample(cx + (X - cx) / width, 2 * cy - (Y + 0.5 * height))
    # The opening: between the two strokes' middle lines, an ellipse, in her scarf's darkest paint
    rgb = straight_rgb(scarf.a)
    al = scarf.a[..., 3] > 0.9
    l_ = lum(rgb)
    dark = rgb[al & (l_ <= np.quantile(l_[al], 0.2))].mean(axis=0)
    rx = 0.5 * width * (xs.max() - xs.min()) - 1.0
    ry = 0.5 * height + 1.0
    e = ((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2
    fill_a = np.clip((1 - e) * min(rx, ry) / 1.5, 0, 1)[..., None]
    fill = np.concatenate([dark * fill_a, fill_a], axis=2)
    strokes = upper + lower * (1 - upper[..., 3:4])
    return Layer(strokes + fill * (1 - strokes[..., 3:4]), L0.ox, L0.oy), [round(float(v) * 255) for v in dark]


def face_pieces(meta, standin_layers):
    """eye.up, eye.smile and mouth.yawn: {key: (Layer, record)}. standin_layers: make_standins' eye.open, eye.closed and mouth.smile
    as Layers."""
    feat = Layer.load(ART / "features.png", meta["parts"]["features"]["bbox"])
    white = Layer.load(ART / "eye_hi.png", meta["parts"]["eye_hi"]["bbox"])
    scarf = Layer.load(ART / "scarf_tail.png", meta["parts"]["scarf_tail"]["bbox"])
    out = {}
    # (only the eye's rows: the brow above row 30 stays where it is)
    up = eye_up(feat, white)
    keep_rows = (np.arange(up.a.shape[0]) + up.oy) < meta["parts"]["features"]["bbox"][1] + 90
    up.a[~keep_rows] = 0
    out["eye.up"] = (up, {"method": "her eye with the black under the lid raised 5 px, over her eye white (a crop and move of her "
                                     "features layer)", "sources": ["features", "eye_hi"]})
    closed = standin_layers["eye.closed"]
    fb = meta["parts"]["features"]["bbox"]
    cx = fb[0] + 0.5 * (EYE["x0"] + EYE["x1"])
    sm = Layer(closed.a.copy(), closed.ox, closed.oy)
    X, Y = sm.grid()
    eye_rows = Y > fb[1] + 30
    lifted = sm.sample(X, Y + 4 + 0.012 * (X - cx) ** 2)
    sm = Layer(np.where(eye_rows[..., None], lifted, sm.a), sm.ox, sm.oy)
    out["eye.smile"] = (sm, {"method": "the closed eye (her lid stroke at the bottom of the eye) raised 4 px and bowed into a happier "
                                       "arch (a warp of her stroke)", "sources": ["features"]})
    yawn, dark = mouth_yawn(standin_layers["mouth.smile"], scarf)
    out["mouth.yawn"] = (yawn, {"method": "her smile stroke narrowed to 62 % as the lower lip, 11 px lower, and turned over as the upper "
                                          f"lip 11 px higher, the opening filled with a deep red of her scarf {dark}",
                                "sources": ["features", "scarf_tail"]})
    return out


# ---------- The manifest ----------
# The derived hands that ship (rated large and at Home's size in round 6, docs/specs/ui-mocks/art-fill/); a shape not listed stays
# a copy of her drawn hand and is left for the illustrator
SHIP = {"hand_near": ("open", "fist", "scratch", "hold"), "hand_far": ("fist", "scratch")}
# The honest rating of each derived piece (round 6): "fair" ships as an interim piece; the attempts below are not shipped
RATING = {
    "hand_near.open": "fair: reads as an open hand at Home's size; her far hand's outline is broken at the fingertips, as she drew it",
    "hand_near.fist": "fair: reads as a fist from the side; the knuckle end is a squashed fingertip, not drawn knuckles",
    "hand_near.scratch": "fair: the fingers hook onto the head; the bend shows a soft crease, not a drawn knuckle",
    "hand_near.hold": "fair: a shorter hand with the thumb closed, reads as holding something small",
    "hand_far.fist": "good: reads as a fist at both sizes",
    "hand_far.scratch": "fair: the fingers curl onto the head; her fingertip outline is broken there, as she drew it",
    "eye.up": "subtle: the black moves 5 px; invisible at Home's size, where the head's tilt carries the look",
    "eye.smile": "good: a happy closed eye from her own lid stroke",
    "mouth.yawn": "fair: an open O from her mouth stroke; the clip covers it with the hand",
}
# Tried and not shipped (the slot keeps a copy of her drawn hand; docs/specs/ui-mocks/art-fill/attempts.jpg shows them)
ATTEMPTS = {
    "hand_near.point": "the finger squashed from her fingers block has a broken outline and reads as a stick; no clip uses it yet",
    "hand_near.palm_up": "her hand mirrored does not read as a palm turned up: a side view needs a drawn, cupped hand",
    "hand_far.open": "her far hand is already a flat hand, which reads over the brow (shade_eyes, the icon's pose); opened, it reads as a claw",
}
FILL_METHOD = ("each covered end: her outline lifted from the paint near the end, the limb continued straight from a cut line inside "
               "the end's rounding to a round cap reaching the spec's length past the pivot (the hull of her end, the joint disc and "
               "the cap), coloured with her paint mirrored about the cut at the same share across the limb, faded into her part over "
               "12 px; the far upper arm's elbow end (on top) stretched along the bone with her outline")


def interim_entry(key, sources, rec):
    """A derived piece's manifest record: interim, what it is made from and how, and the step 2 layer that replaces it."""
    out = {"interim": True, "sources": sources, "method": rec["method"], "replacedBy": key}
    if key in RATING:
        out["rating"] = RATING[key]
    for k, v in rec.items():
        if k != "method":
            out[k] = v
    return out
# ---------- end of hands ----------


def measure_end(layer, pivot, other, r):
    """past the pivot, the share of the joint disc (radius r, the spec's half width) covered, rim darkness at the end."""
    X, Y = layer.grid()
    u, n = frame(pivot, other)
    T = (X - pivot[0]) * u[0] + (Y - pivot[1]) * u[1]
    S = (X - pivot[0]) * n[0] + (Y - pivot[1]) * n[1]
    m = layer.a[..., 3] > 0.5
    past = float(T[m].max()) if m.any() else 0.0
    hw = r
    d = np.hypot(X - pivot[0], Y - pivot[1]) <= hw
    cover = float((m & d).sum() / max(1, d.sum()))
    rgb = straight_rgb(layer.a)
    rim = m & ~erode(m, 1) & (T > 0.3 * past)
    inner = erode(m, 4) & ~erode(m, 8) & (T > 0.3 * past)
    ratio = float(np.median(lum(rgb[rim])) / max(1e-3, np.median(lum(rgb[inner])))) if rim.sum() > 8 and inner.sum() > 8 else None
    return {"past": round(past, 1), "discCover": round(cover, 3), "rimDarkness": None if ratio is None else round(ratio, 2)}


def attempts_sheet(meta, L, path):
    """The derived hands that were tried and not shipped (ATTEMPTS), each beside her drawn hand, at 3x and at Home's size."""
    tiles = []
    for key in ATTEMPTS:
        slot, name = key.split(".")
        H, F = hand_frame(slot, L)
        lay = Layer.load(ART / f"{slot}.png", meta["parts"][slot]["bbox"])
        row = []
        bx = meta["parts"][slot]["bbox"]
        cx, cy = (bx[0] + bx[2]) / 2, (bx[1] + bx[3]) / 2          # both drawn round her hand's middle
        for x in (lay, gesture(slot, name, lay, F, H)):
            im, box = x.image()
            cell = Image.new("RGBA", (170, 170), (248, 244, 234, 255))
            cell.alpha_composite(im, (int(round(85 - cx + box[0])), int(round(85 - cy + box[1]))))
            big = cell.resize((510, 510), Image.LANCZOS)
            small = cell.resize((51, 51), Image.LANCZOS)
            big.alpha_composite(small, (450, 450))
            row.append(big)
        tiles.append(row)
    sheet = Image.new("RGB", (2 * 510 + 30, len(tiles) * 520), (242, 235, 218))
    for r, row in enumerate(tiles):
        for c, t in enumerate(row):
            sheet.paste(t.convert("RGB"), (10 + c * 520, r * 520 + 5))
    sheet.save(path, quality=90, optimize=True)


def main():
    cmds = {"measure", "attempts"}
    if len(sys.argv) < 2 or sys.argv[1] not in cmds:
        sys.exit(__doc__.split("\n\n")[1])
    meta = json.loads((ART / "parts.json").read_text())
    L = landmarks()
    if sys.argv[1] == "attempts":
        out = Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT.parents[1] / "docs" / "specs" / "ui-mocks" / "art-fill" / "attempts.jpg"
        out.parent.mkdir(parents=True, exist_ok=True)
        attempts_sheet(meta, L, out)
        print(f"{len(ATTEMPTS)} attempts -> {out}")
        return
    ends = joint_ends(meta, L)
    print(f"{'end':34s} {'spec':>5s}  {'past':>12s}  {'disc cover':>12s}  {'rim darkness':>14s}")
    for part, piv, oth, joint, _, opts in COVERED_ENDS + TOP_ENDS:
        before = measure_end(Layer.load(ART / f"{part}.png", meta["parts"][part]["bbox"]), L[piv], L[oth], opts["r"])
        after = measure_end(ends[part][0], L[piv], L[oth], opts["r"])
        print(f"{part + ' at the ' + joint + ' (' + piv + ')':34s} {SPEC_PAST[joint]:5d}  {before['past']:5.0f} -> {after['past']:<4.0f}"
              f"  {before['discCover']:5.2f} -> {after['discCover']:<4.2f}  {str(before['rimDarkness']):>5s} -> {str(after['rimDarkness']):5s}")


if __name__ == "__main__":
    main()
