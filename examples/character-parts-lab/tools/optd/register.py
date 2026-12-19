"""Registers an edited image to the reference boy and judges whether the edit kept the pose, with NumPy and Pillow only.

    reg = register(ref_rgb, edit_rgb, exclude)        # ref_rgb (H, W, 3) and edit_rgb (h, w, 3) float in [0, 1]
    reg.accepted, reg.reasons, reg.metrics, reg.warped   # warped: the edit resampled into the reference's pixels, colour matched

The reference is the composite of her parts (reference.py); an edit may have been made from it or from another composite of the
same parts (another crop, another paper colour), so:

1. The paper: the reference is composited from her parts' layers on the edit's own paper colour (the median of its border), so
   a cream paper, or a white one, compares as paper; her parts are opaque, so their colours do not depend on it.
2. Initial guess from the figures' silhouettes (pixels away from the paper): the scale along x and along y from the spread of
   their pixels (Dreamina may stretch a 605 x 760 base into a 3:4 frame), the translation from their centroids, no rotation. The
   edit is then resized by those scales with Lanczos (antialiased), so the rest works at the reference's resolution.
3. Gauss-Newton (Levenberg-Marquardt damped) on a four-level pyramid: an affine map x' = A (x - c) + t (or a similarity), with a
   per-channel gain and bias for the colour drift fitted at every step, Cauchy weights on each pixel's residual (so unintended
   changes and the model's restyled texture weigh little) and the batch's own region excluded.
4. The verdict: the edit resampled (cubic) into the reference's pixels; the silhouettes' overlap outside the excluded region; how
   far the map is from a similarity (the two scales' ratio, the shear); and a grid of 48 px patches with texture in both
   directions, each re-aligned alone by a translation (Lucas-Kanade): how far, after the global map, her details sit from the
   edit's (PSD px), and whether the patch matches at all (normalised correlation). An edit that kept the pose has patches within
   a pixel or two; a new drawing (a back view, a mirrored redraw) does not.
"""
import numpy as np

import imops

LEVELS = 4                     # pyramid levels (1/8 .. 1)
FG_DIFF = 0.07                 # a pixel is figure when a channel differs from the paper by more than this
FG_STRONG = 0.2                # strong paint (sweater, trousers, hair, scarf, shoes, ink): the silhouettes compared; her skin is
                               # within 0.05-0.16 of a cream or a white paper, so it would count on one side and not the other
PATCH, STRIDE = 48, 40         # displacement patches (reference px)
PATCH_MIN_FG, PATCH_MIN_TEX = 0.2, 4e-4
# Acceptance (docs/research/2026-11-14-option-d-prototype.md, "How the parts are cut"): set on the synthetic edits (warp, JPEG,
# colour cast: about 0.1 px), Roger's four batch 1 edits (restyled by the model: 0.3-0.6 px) and the two real non-edits (16.jpg,
# 17.jpg: silhouettes 0.23-0.25, 2-5 % of the patches), with room for an edit's own small redrawing
ACCEPT = {"iou": 0.90, "consistent": 0.60, "median_px": 1.5, "p90_px": 4.0, "scale": (0.25, 4.0), "rotation_deg": 10.0,
          "anisotropy": 1.12, "shear_deg": 3.0}
NCC_OK, SHIFT_CAP = 0.7, 6.0
GRAY = np.array([0.299, 0.587, 0.114])
# The map's parameters q and the full affine p = [a11, a12, a21, a22, tx, ty] = BASIS[model] @ q
BASIS = {
    "affine": np.eye(6),
    "similarity": np.array([[1, 0, 0, 0], [0, -1, 0, 0], [0, 1, 0, 0], [1, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]], np.float64),
}


class Registration:
    pass


def paper_colour(img):
    """Median colour of a band round the image's border (3 % of each side)."""
    h, w = img.shape[:2]
    b = max(4, int(0.03 * min(h, w)))
    band = np.concatenate([img[:b].reshape(-1, 3), img[-b:].reshape(-1, 3), img[:, :b].reshape(-1, 3), img[:, -b:].reshape(-1, 3)])
    return np.median(band, axis=0)


def figure_mask(img, paper, extra=0.0):
    m = np.abs(img - paper).max(axis=-1) > FG_DIFF + extra
    return imops.dilate(imops.erode(m, 2), 2)


def moments(mask):
    ys, xs = np.nonzero(mask)
    if not len(xs):
        return 0.0, 0.0, 0.0, 1.0, 1.0
    return float(len(xs)), float(xs.mean()), float(ys.mean()), float(xs.std()), float(ys.std())


def _down_mask(m, k):
    f = m.astype(np.float64)
    for _ in range(k):
        f = imops.downsample2(f)
    return f > 0.5


def _gn_level(R, E, Gx, Gy, base, k, c, p, gain, bias, model, paper, iters=60):
    """Gauss-Newton on one pyramid level. p: the full affine [a11, a12, a21, a22, tx, ty] in full-resolution coordinates (x
    centred on c); the step is taken in the model's parameters (BASIS). The colour: per channel a gain about the paper colour,
    R - paper = gain (E - paper) (bias = paper (1 - gain)), so the paper stays paper."""
    Bm = BASIS[model]
    s = 2.0 ** k
    ys, xs = np.nonzero(base)
    X = s * (xs + 0.5) - 0.5 - c[0]
    Y = s * (ys + 0.5) - 0.5 - c[1]
    Rv = R[ys, xs]
    w_rob = np.ones(len(xs))
    lam = 1e-3
    prev_cost = None
    n = Bm.shape[1]
    for _ in range(iters):
        a11, a12, a21, a22, tx, ty = p
        u = ((a11 * X + a12 * Y + tx) + 0.5) / s - 0.5
        v = ((a21 * X + a22 * Y + ty) + 0.5) / s - 0.5
        Ev, valid = imops.sample_bilinear(E, u, v)
        gx, _ = imops.sample_bilinear(Gx, u, v)
        gy, _ = imops.sample_bilinear(Gy, u, v)
        W = w_rob * valid
        # photometric: R - paper ~ gain (E - paper) per channel (weighted least squares)
        for ch in range(3):
            e, rr = Ev[:, ch] - paper[ch], Rv[:, ch] - paper[ch]
            see = (W * e * e).sum()
            if see > 1e-9:
                gain[ch] = (W * e * rr).sum() / see
                bias[ch] = paper[ch] * (1 - gain[ch])
        r = Ev * gain + bias - Rv
        en = np.sqrt((r ** 2).sum(axis=1))
        sig = max(1.4826 * np.median(en[valid]) if valid.any() else 1.0, 0.004)
        w_rob = 1.0 / (1.0 + (en / (2.385 * sig)) ** 2)
        W = w_rob * valid
        cost = float((W * en ** 2).sum() / max(W.sum(), 1e-9))
        H = np.zeros((n, n))
        g = np.zeros(n)
        for ch in range(3):
            gxc, gyc = gain[ch] * gx[:, ch] / s, gain[ch] * gy[:, ch] / s
            J = np.stack([gxc * X, gxc * Y, gyc * X, gyc * Y, gxc, gyc], axis=1) @ Bm
            JW = J * W[:, None]
            H += JW.T @ J
            g += JW.T @ r[:, ch]
        if prev_cost is not None:
            lam = lam * 0.5 if cost < prev_cost else min(lam * 4, 1e3)
        prev_cost = cost
        try:
            dq = -np.linalg.solve(H + lam * np.diag(np.diag(H)) + 1e-12 * np.eye(n), g)
        except np.linalg.LinAlgError:
            break
        dp = Bm @ dq
        p = p + dp
        if np.abs(dp[:4]).sum() * 800.0 + np.abs(dp[4:]).sum() < 0.005 * s:
            break
    return p, gain, bias


def _patch_shifts(R, C, fg, exclude):
    """Per-patch residual translations (reference px) and correlations after the global map."""
    h, w = R.shape[:2]
    gray, Cg = R @ GRAY, C @ GRAY
    gx, gy = imops.gradients(gray)
    cgx, cgy = imops.gradients(Cg)
    half = PATCH // 2
    out = []
    for cy in range(half, h - half, STRIDE):
        for cx in range(half, w - half, STRIDE):
            sl = (slice(cy - half, cy + half), slice(cx - half, cx + half))
            if fg[sl].mean() < PATCH_MIN_FG or exclude[sl].mean() > 0.1:
                continue
            Ixx, Iyy, Ixy = (gx[sl] ** 2).mean(), (gy[sl] ** 2).mean(), (gx[sl] * gy[sl]).mean()
            lam_min = 0.5 * (Ixx + Iyy - np.sqrt((Ixx - Iyy) ** 2 + 4 * Ixy ** 2))
            if lam_min < PATCH_MIN_TEX:
                continue
            ys, xs = np.mgrid[sl[0], sl[1]]
            ys, xs = ys.ravel().astype(np.float64), xs.ravel().astype(np.float64)
            T = gray[sl].ravel()
            d = np.zeros(2)
            for _ in range(20):
                Iv, _ = imops.sample_bilinear(Cg, xs + d[0], ys + d[1])
                jx, _ = imops.sample_bilinear(cgx, xs + d[0], ys + d[1])
                jy, _ = imops.sample_bilinear(cgy, xs + d[0], ys + d[1])
                # the patch's own brightness offset removed, so a local colour drift does not move it
                r = (Iv - Iv.mean()) - (T - T.mean())
                Hm = np.array([[(jx * jx).sum(), (jx * jy).sum()], [(jx * jy).sum(), (jy * jy).sum()]])
                try:
                    step = -np.linalg.solve(Hm + 1e-9 * np.eye(2), np.array([(jx * r).sum(), (jy * r).sum()]))
                except np.linalg.LinAlgError:
                    break
                d = np.clip(d + step, -SHIFT_CAP - 2, SHIFT_CAP + 2)
                if np.hypot(*step) < 0.01:
                    break
            Iv, _ = imops.sample_bilinear(Cg, xs + d[0], ys + d[1])
            a, b = Iv - Iv.mean(), T - T.mean()
            ncc = float((a * b).sum() / max(np.sqrt((a * a).sum() * (b * b).sum()), 1e-12))
            out.append((cx, cy, float(d[0]), float(d[1]), ncc))
    return out


def refine_local(reg, focus, blend, window, levels=(2, 1, 0)):
    """A local similarity on top of the global map, fitted on `focus` (the unchanging paint round the edited region: for a face,
    the hair), blended into the global map by `blend` (0..1, reference px) over `window` (slices). The model sometimes redraws
    the edited region a few px larger or off its place (Roger's sad and happy faces: the head). Returns (u1, v1) sample
    coordinates in the pre-resized edit for the window's pixels, and metrics."""
    R, E1, paper = reg.ref, reg.E1, reg.paper_edit
    Rs, Es, Fs = [R], [E1], [focus]
    for k in range(1, max(levels) + 1):
        Rs.append(imops.downsample2(Rs[-1]))
        Es.append(imops.downsample2(Es[-1]))
        Fs.append(_down_mask(focus, k))
    p, gain, bias = reg.p.copy(), reg.gain.copy(), reg.bias.copy()
    for k in levels:
        Gx, Gy = imops.gradients(Es[k])
        p, gain, bias = _gn_level(Rs[k], Es[k], Gx, Gy, Fs[k], k, reg.c, p, gain, bias, "similarity", paper)
    c = reg.c
    ys, xs = np.mgrid[window[0], window[1]].astype(np.float64)
    X, Y = xs - c[0], ys - c[1]
    g = reg.p
    ug, vg = g[0] * X + g[1] * Y + g[4], g[2] * X + g[3] * Y + g[5]
    ul, vl = p[0] * X + p[1] * Y + p[4], p[2] * X + p[3] * Y + p[5]
    w = blend[window]
    u1, v1 = ug + w * (ul - ug), vg + w * (vl - vg)
    # how far the local map moves the focus's centre, back in reference px, and its scale and turn against the global map
    fy, fx = np.nonzero(focus)
    Xc, Yc = fx.mean() - c[0], fy.mean() - c[1]
    A = np.array([[g[0], g[1]], [g[2], g[3]]])
    d = np.linalg.solve(A, np.array([p[0] * Xc + p[1] * Yc + p[4] - (g[0] * Xc + g[1] * Yc + g[4]),
                                     p[2] * Xc + p[3] * Yc + p[5] - (g[2] * Xc + g[3] * Yc + g[5])]))
    rel = np.linalg.solve(A, np.array([[p[0], p[1]], [p[2], p[3]]]))
    geo = decompose(rel)
    return u1, v1, {"shift_px": [round(float(d[0]), 2), round(float(d[1]), 2)], "scale": round(geo["scale"], 4),
                    "rotation_deg": round(geo["rotation_deg"], 3)}


def decompose(M):
    """A 2 x 2 map -> scale (sqrt det), rotation (deg), anisotropy (larger over smaller singular value), shear (deg), scale x, y."""
    sv = np.linalg.svd(M, compute_uv=False)
    c0, c1 = M[:, 0], M[:, 1]
    cosang = float(c0 @ c1 / (np.linalg.norm(c0) * np.linalg.norm(c1)))
    return {"scale": float(np.sqrt(abs(np.linalg.det(M)))),
            "rotation_deg": float(np.degrees(np.arctan2(M[1, 0] - M[0, 1], M[0, 0] + M[1, 1]))),
            "anisotropy": float(sv[0] / sv[1]), "shear_deg": float(np.degrees(np.arcsin(np.clip(cosang, -1, 1)))),
            "scale_x": float(np.linalg.norm(c0)), "scale_y": float(np.linalg.norm(c1)), "mirrored": bool(np.linalg.det(M) < 0)}


def register(ref_layers, edit, exclude, accept=None, model="affine"):
    """Registration of `edit` (float RGB) onto the reference's composite `ref_layers` (premultiplied float RGBA, reference px),
    ignoring `exclude` (bool, reference px). Returns a Registration with to_edit(x, y) (reference px -> edit px), ref (the
    reference on the edit's paper), the warped edit with its colour corrected, metrics and the verdict."""
    acc = dict(ACCEPT, **(accept or {}))
    out = Registration()
    out.reasons = []
    hr, wr = ref_layers.shape[:2]
    he, we = edit.shape[:2]
    paper_e = paper_colour(edit)
    out.paper_edit = paper_e
    ref = ref_layers[..., :3] + (1 - ref_layers[..., 3:4]) * paper_e
    out.ref = ref
    alpha_r = ref_layers[..., 3] > 0.5
    strong_r = figure_mask(ref, paper_e, extra=FG_STRONG - FG_DIFF)
    strong_e = figure_mask(edit, paper_e, extra=FG_STRONG - FG_DIFF)
    area_r, cxr, cyr, sxr, syr = moments(strong_r)
    area_e, cxe, cye, sxe, sye = moments(strong_e)
    if area_e < 0.01 * he * we:
        out.accepted = False
        out.reasons.append("no figure found in the edit (almost all of it is paper)")
        out.metrics = {"figure_area_edit_px": area_e}
        return out
    sx0, sy0 = sxe / sxr, sye / syr
    w1, h1 = max(8, int(round(we / sx0))), max(8, int(round(he / sy0)))
    E1 = imops.resize(edit, (w1, h1))
    fx, fy = we / w1, he / h1
    c = np.array([cxr, cyr])
    p = np.array([1.0, 0.0, 0.0, 1.0, (cxe + 0.5) / fx - 0.5, (cye + 0.5) / fy - 0.5])
    gain, bias = np.ones(3), np.zeros(3)
    focus = imops.dilate(alpha_r, 12) & ~exclude
    Rs, Es, Bs = [ref], [E1], [focus]
    for k in range(1, LEVELS):
        Rs.append(imops.downsample2(Rs[-1]))
        Es.append(imops.downsample2(Es[-1]))
        Bs.append(_down_mask(focus, k))
    gref = np.sqrt(sum(g ** 2 for g in imops.gradients(ref @ GRAY)))
    for k in range(LEVELS - 1, -1, -1):
        base = Bs[k]
        if k == 0:   # the finest level: the pixels with texture, plus every 8th of the rest (they hold the colour fit)
            yy, xx = np.mgrid[0:hr, 0:wr]
            base = base & ((gref > 0.004) | ((yy % 4 == 0) & (xx % 2 == 0)))
        Gx, Gy = imops.gradients(Es[k])
        # the coarsest level as a similarity first, so the affine terms start from a settled position
        if k == LEVELS - 1 and model == "affine":
            p, gain, bias = _gn_level(Rs[k], Es[k], Gx, Gy, base, k, c, p, gain, bias, "similarity", paper_e)
        p, gain, bias = _gn_level(Rs[k], Es[k], Gx, Gy, base, k, c, p, gain, bias, model, paper_e)
    a11, a12, a21, a22, tx, ty = p
    out.c, out.p, out.gain, out.bias, out.fx, out.fy, out.E1, out.model = c, p, gain, bias, fx, fy, E1, model

    def to_e1(x, y):
        X, Y = x - c[0], y - c[1]
        return a11 * X + a12 * Y + tx, a21 * X + a22 * Y + ty

    def to_edit(x, y):
        u1, v1 = to_e1(np.asarray(x, np.float64), np.asarray(y, np.float64))
        return fx * (u1 + 0.5) - 0.5, fy * (v1 + 0.5) - 0.5

    out.to_e1, out.to_edit = to_e1, to_edit
    yy, xx = np.mgrid[0:hr, 0:wr].astype(np.float64)
    u1, v1 = to_e1(xx, yy)
    out.inside = (u1 >= -0.5) & (u1 <= w1 - 0.5) & (v1 >= -0.5) & (v1 <= h1 - 0.5)
    warped = imops.sample_cubic(E1, u1, v1, fill=paper_e)
    out.warped_raw = warped
    out.warped = np.clip(warped * gain + bias, 0, 1)
    # the verdict
    M = np.diag([fx, fy]) @ np.array([[a11, a12], [a21, a22]])
    geo = decompose(M)
    fg_w = figure_mask(warped, paper_e, extra=FG_STRONG - FG_DIFF)
    keep = ~imops.dilate(exclude, 6) & out.inside
    inter = (fg_w & strong_r & keep).sum()
    union = ((fg_w | strong_r) & keep).sum()
    iou = float(inter / max(union, 1))
    de = imops.delta_e(imops.srgb_to_lab(ref), imops.srgb_to_lab(out.warped))[alpha_r & keep]
    shifts = _patch_shifts(ref, out.warped, alpha_r, imops.dilate(exclude, 6) | ~out.inside)
    mags = np.array([np.hypot(s[2], s[3]) for s in shifts]) if shifts else np.array([np.inf])
    ok = np.array([s[4] >= NCC_OK and np.hypot(s[2], s[3]) < SHIFT_CAP for s in shifts]) if shifts else np.array([False])
    good = mags[ok] if ok.any() else np.array([np.inf])
    out.patches = shifts
    out.metrics = {
        "model": model, "edit_size": [we, he], "paper_edit": [round(float(v) * 255, 1) for v in paper_e],
        "scale": round(geo["scale"], 5), "scale_x": round(geo["scale_x"], 5), "scale_y": round(geo["scale_y"], 5),
        "rotation_deg": round(geo["rotation_deg"], 4), "anisotropy": round(geo["anisotropy"], 4), "shear_deg": round(geo["shear_deg"], 3),
        "translation_edit_px": [round(float(v), 3) for v in to_edit(0.0, 0.0)],
        "colour_gain": [round(float(v), 4) for v in gain], "colour_bias": [round(float(v) * 255, 2) for v in bias],
        "silhouette_iou": round(iou, 4),
        "delta_e_median": round(float(np.median(de)), 2), "delta_e_p90": round(float(np.percentile(de, 90)), 2),
        "patches": len(shifts), "patches_consistent": round(float(ok.mean()), 3),
        "residual_median_px": round(float(np.median(good)), 3) if np.isfinite(good).all() else None,
        "residual_p90_px": round(float(np.percentile(good, 90)), 3) if np.isfinite(good).all() else None,
        "residual_all_median_px": round(float(np.median(np.minimum(mags, SHIFT_CAP + 2))), 3),
    }
    m = out.metrics
    if geo["mirrored"]:
        out.reasons.append("the map mirrors the figure")
    if not acc["scale"][0] <= geo["scale"] <= acc["scale"][1]:
        out.reasons.append(f"scale {geo['scale']:.3f} outside {acc['scale']}")
    if abs(geo["rotation_deg"]) > acc["rotation_deg"]:
        out.reasons.append(f"rotation {geo['rotation_deg']:.1f} deg beyond {acc['rotation_deg']} deg")
    if geo["anisotropy"] > acc["anisotropy"] or abs(geo["shear_deg"]) > acc["shear_deg"]:
        out.reasons.append(f"the map stretches one way {geo['anisotropy']:.3f} x and shears {geo['shear_deg']:.1f} deg (limits "
                           f"{acc['anisotropy']}, {acc['shear_deg']} deg): not a resized copy of the reference")
    if iou < acc["iou"]:
        out.reasons.append(f"the silhouettes overlap {iou:.2f} (IoU) outside the edited region, under {acc['iou']}: the pose or the "
                           "drawing changed")
    if m["patches_consistent"] < acc["consistent"]:
        out.reasons.append(f"only {m['patches_consistent']:.0%} of {len(shifts)} detail patches match her drawing after alignment "
                           f"(need {acc['consistent']:.0%}): this is a new drawing, not an edit of the reference")
    if m["residual_median_px"] is None or m["residual_median_px"] > acc["median_px"]:
        out.reasons.append(f"details sit {m['residual_median_px']} px (median) from hers after alignment, over {acc['median_px']} px")
    elif m["residual_p90_px"] > acc["p90_px"]:
        out.reasons.append(f"details sit up to {m['residual_p90_px']} px (90th percentile) from hers, over {acc['p90_px']} px")
    out.accepted = not out.reasons
    return out
