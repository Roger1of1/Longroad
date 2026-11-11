#!/usr/bin/env python3
"""Soften the lines where the figure's parts join (9 November 2026), from the illustrator's own paint.

    /usr/bin/python3 examples/character-parts-lab/tools/joint_lines.py            # art/original/<part>.png -> art/<part>.png
    /usr/bin/python3 examples/character-parts-lab/tools/joint_lines.py --check    # rebuild in memory; exit 1 if art/ differs or
                                                                                   # a promise breaks (`invariants`)
    /usr/bin/python3 examples/character-parts-lab/tools/joint_lines.py measure    # each end's outline ink and the share removed
    /usr/bin/python3 examples/character-parts-lab/tools/joint_lines.py weights OUT.png   # where each end is softened, as a picture
    /usr/bin/python3 examples/character-parts-lab/tools/joint_lines.py poses SPEC ...    # rewrite POSES from app-probe exports

Roger, 9 November 2026, on the one-take close-up of the figure: "可以减弱手脚关节连接的线使其更加真实" (weaken the lines where the
hands, feet and limb joints connect, so it looks more real). The figure is her first PSD's 20 parts, each with her pencil outline
all round, drawn over each other at the joints. Where a part's own outline runs across the limb at its joint end (the thigh's
rounded end over the shin at the knee, the forearm's over the upper arm at the elbow), the moving figure reads as a cut-out
puppet. This step fades those outline segments into the part's own paint and keeps every other line she drew
(docs/research/2026-11-09-joint-lines.md).

What it changes (ENDS; the roles follow the rig's draw order, FigureSkin.drawOrder and lab/rig.js PARTS, not the PSD's):
- an end on top of the part it joins (`top`): the thighs at the knees, the near forearm and the far upper arm at the elbows (the
  far upper arm's end has no outline of hers), the near upper arm at the shoulder. Its outline is faded most of the way
  (STRENGTH) where the moving figure lays it over the joined part's paint, and not where it runs along or past that paint's
  edge, so the limb's silhouette keeps her line;
- an end covered by the part it joins (`covered`): the shins under the thighs and under the shoes, the near upper arm and the far
  forearm at the elbows, the hands under the cuffs, the thighs under the sweater at the hip, the far upper arm under the sweater at
  the shoulder. It hardly shows; where a bend lets it peek out past its cover, it shows no cut line. Faded all the way under the
  cover, its sides kept where they come out from under it.

What it keeps: every silhouette, and her clothing edges, which lie on top and are not joint ends here: the sleeves' cuffs over the
hands, the shoes' tops over the socks, the trousers' hems painted across the shins, the sweater's hem over the thighs, and the
arms' outlines over the body away from the shoulder. The alpha of every pixel is kept exactly, so nothing that reads the parts'
shapes moves: the rig's paint masks (tools/figure-rig/gen_art.py), the strips and the pose digests, the seams, the pose maker's
contact masks.

How (`soften_part`; per end `soften_end`, in the bone's frame at the joint's pivot: t along the bone, positive past the pivot):
  1. her outline (`ink_and_paint`): within RIM px of the part's edge, each pixel's ink is how much darker it is than her paint just
     inside it: none up to INK_FROM of that paint's luminance darker, all of it from INK_FULL, so the wash's own grain stays;
  2. the paint just inside: each rim pixel's colour is her paint mirrored inwards across the rim (sampled at twice the rim's depth
     less its own, along the edge's inward normal), so the fill carries the wash's texture along the edge, not a flat colour;
  3. where the outline is a joint line (`cover`): each pixel of the end is carried into each of POSES by the part's own strip
     that holds it, and looked up in the joined part as that pose lays it out (`posed_cover`: none within SHORE px of its paint's
     edge, all of it FULL px further in). The mean over the poses is how often the pixel lies over (or under) the joined part;
     the fade comes in from OFTEN[0] of the poses to all of it at OFTEN[1]. The rig's skinning carries an end partly with the part
     it joins, so the overlap the moving figure keeps is not the one she drew; this measures it on the figure itself;
  4. along (`soften_end`): only the end, from REACH of its half-widths short of its tip (ramping in over BAND), so a line she
     painted across the limb elsewhere (the trousers' hems) is never touched;
  5. the pixel's colour moves towards the mirrored paint by STRENGTH x how often x along x ink; its alpha is untouched. A part
     with two softened ends takes the larger weight where they meet.

POSES (art/joint-poses.json): 22 of the moving figure's poses as Release draws them, each part's strips near the joints
(tools/figure-rig/app-probe, 9 November 2026): the drawn pose, the walk (young, Steady, 5°) every 4th frame of a cycle, standing
breathing, the run every 6th frame of a cycle, seated resting and reading on the ground, the stretch. Made by `poses` from:
    tools/figure-rig/app-probe/run.sh export walk.json 66              # walk.json:walking:rest walk.json:walking:4:0:32
    tools/figure-rig/app-probe/run.sh export-alive stand.json 1 6-40   # stand.json:standing:12
    tools/figure-rig/app-probe/run.sh export-run run.json --seconds 0.7 --fps 30          # run.json:running:6
    tools/figure-rig/app-probe/run.sh export-sit sit.json --fps 2 9-11 35-37             # sit.json:sitting:5
    tools/figure-rig/app-probe/run.sh export-actions stretch.json stretch 6              # stretch.json:stretch:45:30:120
A spec is `EXPORT.json:LABEL[:EVERY[:FIRST[:LAST]]]` (frame indices) or `EXPORT.json:LABEL:rest` (the drawn pose). The poses only
say where the parts lie, so new clips or a retuned rig leave the softened art valid; rewrite POSES when the parts or their
skinning change much.

Inputs: art/original/<part>.png (her 20 parts exactly as cut from the first PSD, tools/extract_psd.py --v1), art/parts.json,
art/landmarks.json and POSES. Output: art/<part>.png (the parts without joint ends are copies), which everything downstream
reads, so the lab and the app draw the same pixels: the stand-ins (tools/make_standins.py: the derived hands and the joint
fills), the app's part images and attachments (tools/watercolor-art/build_figure_parts.py: Home's strips, the Metal meshes, the
stills, the previews and the widget bake), the lab's pages and Node tools (lab/build.py, tools/load_art.js). After changing a
parameter run this script, then make_standins.py, then build_figure_parts.py (tools/figure-rig/intake.py --check checks all
three). Before and after on the moving figure, per joint: tools/watercolor-art/measure_joint_lines.py.

Deterministic (NumPy and Pillow only; no model of any kind and no new painting, only her paint moved: D-UI-2). Build-time only.
"""

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import art_fill  # noqa: E402  (the bone frame, the profile, blur, erosion, bilinear sampling, the hand tips)

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"
ORIGINAL = ART / "original"
POSES = ART / "joint-poses.json"

# The joint ends: (part, pivot landmark, the bone's other end, role, joint, the part it joins). `handN` / `handF`: the hand's
# tip, the forearm's line continued past the wrist (art_fill.landmarks), so the hand's wrist end points back up the arm.
ENDS = [
    ("thigh_near", "kneeN", "hip", "top", "knee", "shin_near"),
    ("thigh_far", "kneeF", "hip", "top", "knee", "shin_far"),
    ("shin_near", "kneeN", "ankleN", "covered", "knee", "thigh_near"),
    ("shin_far", "kneeF", "ankleF", "covered", "knee", "thigh_far"),
    ("farm_near", "elbowN", "wristN", "top", "elbow", "uarm_near"),
    ("uarm_near", "elbowN", "shoulderN", "covered", "elbow", "farm_near"),
    ("uarm_far", "elbowF", "shoulderF", "top", "elbow", "farm_far"),
    ("farm_far", "elbowF", "wristF", "covered", "elbow", "uarm_far"),
    ("uarm_near", "shoulderN", "elbowN", "top", "shoulder", "torso"),
    ("uarm_far", "shoulderF", "elbowF", "covered", "shoulder", "torso"),
    ("hand_near", "wristN", "handN", "covered", "wrist", "farm_near"),
    ("hand_far", "wristF", "handF", "covered", "wrist", "farm_far"),
    ("shin_near", "ankleN", "kneeN", "covered", "ankle", "shoe_near"),
    ("shin_far", "ankleF", "kneeF", "covered", "ankle", "shoe_far"),
    ("thigh_near", "hip", "kneeN", "covered", "hip", "torso"),
    ("thigh_far", "hip", "kneeF", "covered", "hip", "torso"),
]
# Per role: how much of her outline goes deep in the joined part's paint (STRENGTH), and the falloff into that paint (SHORE: no
# fade within this many px of its edge; FULL: all of it this many px further in).
ROLES = {
    "top": {"strength": 0.85, "shore": 1.0, "full": 6.0},
    "covered": {"strength": 1.0, "shore": 0.0, "full": 4.0},
}
OFTEN = (0.1, 0.5)  # the fade from an outline over (or under) the joined part this share of POSES, all of it from this share
KEPT = 70.0     # --check: the cuffs, the forearms' pixels this near the wrist, stay exactly hers
TOP_REMOVED = 0.5   # --check: an end on top loses at least this share of the outline ink in its zone
KEEP = 90.0    # POSES keeps a part's strips within this many px of the joints its ends meet (nothing further reaches an end)
REACH = 1.4     # the end: from this many of its half-widths short of its tip ...
BAND = 0.5      # ... ramping in over this many
RIM = 4         # her outline lies within this many px of the part's edge
INK_FROM, INK_FULL = 0.08, 0.38   # a rim pixel's ink: its luminance short of the paint inside, as a share of that paint's


def depth(m, k):
    """Chessboard depth of each pixel inside the mask, counted to k: 0 on its edge row, k deep inside."""
    d = np.zeros(m.shape, np.int32)
    cur = m.copy()
    for _ in range(k):
        cur = art_fill.erode(cur, 1)
        d += cur
    return d


def premultiplied(image, pad=0):
    """A straight RGBA image as premultiplied float RGBA with `pad` transparent px all round."""
    im = np.asarray(image, np.float64) / 255.0
    a = np.zeros((im.shape[0] + 2 * pad, im.shape[1] + 2 * pad, 4))
    a[pad:pad + im.shape[0], pad:pad + im.shape[1]] = im
    a[..., :3] *= a[..., 3:4]
    return a


def posed_cover(image, strips, role):
    """A part posed by its strips (figure space at 1 px per PSD px, as tools/figure-rig/app-probe exports them): how deep each
    pixel lies in its paint (0 within SHORE px of its edge, 1 from SHORE + FULL px in), and the raster's origin in figure
    space."""
    p = ROLES[role]
    margin = int(p["shore"] + p["full"]) + 4
    quads = []
    for sx, sy, sw, sh, a, b, c, d, tx, ty in strips:
        corners = [(sx - 1, sy - 1), (sx + sw + 1, sy - 1), (sx + sw + 1, sy + sh + 1), (sx - 1, sy + sh + 1)]
        quads.append([(a * x + c * y + tx, b * x + d * y + ty) for x, y in corners])
    fx0 = int(np.floor(min(x for q in quads for x, _ in q))) - margin
    fy0 = int(np.floor(min(y for q in quads for _, y in q))) - margin
    size = (int(np.ceil(max(x for q in quads for x, _ in q))) + margin - fx0, int(np.ceil(max(y for q in quads for _, y in q))) + margin - fy0)
    alpha = image.getchannel("A")
    canvas = Image.new("L", size, 0)
    for (sx, sy, sw, sh, a, b, c, d, tx, ty), quad in zip(strips, quads):
        det = a * d - b * c
        if abs(det) < 1e-9:
            continue
        # canvas (u, v) -> figure (u + fx0, v + fy0) -> part space, the image's own pixels
        ex, ey = fx0 - tx, fy0 - ty
        data = (d / det, -c / det, (d * ex - c * ey) / det, -b / det, a / det, (-b * ex + a * ey) / det)
        warped = alpha.transform(size, Image.AFFINE, data, resample=Image.BILINEAR)
        clip = Image.new("L", size, 0)
        ImageDraw.Draw(clip).polygon([(x - fx0, y - fy0) for x, y in quad], fill=255)
        canvas = ImageChops.lighter(canvas, ImageChops.multiply(warped, clip))
    d = depth(np.asarray(canvas) > 127, margin).astype(np.float64)
    return art_fill.smoothstep((d - p["shore"]) / p["full"]), fx0, fy0


def cover(name, joined, joined_image, shape, pad, role, poses):
    """How often each pixel of a part (its padded grid: `pad` px round its box) lies deep in the joined part's paint on the
    moving figure: the mean over POSES of `posed_cover` at the pixel's place in that pose (each pixel carried by the part's strip
    that holds it). The overlap zone, where an end's outline is a joint line rather than the limb's silhouette."""
    total, count = np.zeros(shape), np.zeros(shape)
    rows, cols = np.mgrid[0:shape[0], 0:shape[1]]
    x, y = cols - pad + 0.5, rows - pad + 0.5            # part space (PSD px from the box's corner), pixel centres
    for pose in poses:
        own, other = pose["parts"].get(name), pose["parts"].get(joined)
        if not own or not other:
            continue
        deep, fx0, fy0 = posed_cover(joined_image, other, role)
        placed = np.zeros(shape, bool)
        for sx, sy, sw, sh, a, b, c, d, tx, ty in own:
            inside = ~placed & (x >= sx) & (x < sx + sw) & (y >= sy) & (y < sy + sh)
            u = np.round(a * x[inside] + c * y[inside] + tx - fx0 - 0.5).astype(int)
            v = np.round(b * x[inside] + d * y[inside] + ty - fy0 - 0.5).astype(int)
            ok = (u >= 0) & (u < deep.shape[1]) & (v >= 0) & (v < deep.shape[0])
            values = np.zeros(len(u))
            values[ok] = deep[v[ok], u[ok]]
            total[inside] += values
            count[inside] += 1
            placed |= inside
    return np.where(count > 0, total / np.maximum(count, 1), 0.0)


def soften_end(a, ox, oy, pivot, other, role, overlap):
    """The fade's weight (0..1) at each pixel of a part (premultiplied float RGBA `a` placed at ox, oy on the canvas) for one end,
    given how often each pixel lies over or under the part it joins (`cover`), and the end's measures."""
    X, Y = art_fill.Layer(a, ox, oy).grid()
    u, n = art_fill.frame(np.asarray(pivot, float), np.asarray(other, float))
    T = (X - pivot[0]) * u[0] + (Y - pivot[1]) * u[1]
    S = (X - pivot[0]) * n[0] + (Y - pivot[1]) * n[1]
    m = a[..., 3] > 0.5
    tip = float(T[m].max())
    lo, hi = art_fill.profile(m, T, S, tip - 160.0, tip + 1.0)
    # The limb's half-width near the end: its widest slice within 100 px of the tip (before the end rounds off).
    half = 0.5 * float(np.nanmax((hi - lo)[-100:]))
    along = art_fill.smoothstep((T - (tip - REACH * half)) / (BAND * half))
    often = art_fill.smoothstep((overlap - OFTEN[0]) / (OFTEN[1] - OFTEN[0]))
    weight = ROLES[role]["strength"] * along * often
    return weight, {"tipPastPivot": round(tip, 1), "halfWidth": round(half, 1)}


def ink_and_paint(a):
    """Her outline's ink at each pixel of a part (0..1), the paint just inside it and the part's own colour (both straight RGB),
    from the premultiplied float RGBA `a` (the module's docstring, steps 1 and 2)."""
    alpha = a[..., 3]
    rgb = art_fill.straight_rgb(a)
    d = depth(alpha > 0.5, RIM + 1)
    rim = (alpha > 0) & (d < RIM)
    # The inward normal: up the blurred alpha
    gy, gx = np.gradient(art_fill.blur(alpha, 1.5))
    g = np.maximum(np.hypot(gx, gy), 1e-6)
    h, w = alpha.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
    reach = 2.0 * (RIM - d) + 0.5
    # Bilinear samples of her paint deeper than the rim only, so the outline is never sampled into the fill
    deep = (d >= RIM).astype(np.float64)[..., None]
    src = np.concatenate([rgb * deep, deep], axis=2)
    sampled = art_fill.Layer(src, 0, 0).sample(xs + gx / g * reach + 0.5, ys + gy / g * reach + 0.5)
    paint = np.where(sampled[..., 3:4] > 0.25, sampled[..., :3] / np.maximum(sampled[..., 3:4], 1e-6), np.nan)
    # Where the mirror falls outside that paint (a thin tip), the nearest of it, by a widening normalised blur
    for sigma in (2.0, 4.0, 8.0, 16.0):
        f = art_fill.blur(src, sigma)
        f = np.where(f[..., 3:4] > 1e-3, f[..., :3] / np.maximum(f[..., 3:4], 1e-6), np.nan)
        paint = np.where(np.isnan(paint), f, paint)
    paint = np.nan_to_num(paint, nan=0.0)
    lp = art_fill.lum(paint)
    short = (lp - art_fill.lum(rgb)) / np.maximum(lp, 1e-3)
    ink = np.clip((short - INK_FROM) / (INK_FULL - INK_FROM), 0.0, 1.0) * rim
    return ink, paint, rgb


def weights(name, image, box, L, parts, poses, pad):
    """[(end, its weight over the part's padded grid, its record)] for a part's ends."""
    a = premultiplied(image, pad)
    out = []
    for end in [e for e in ENDS if e[0] == name]:
        _, pivot, other, role, _, joined = end
        overlap = cover(name, joined, parts[joined][0], a.shape[:2], pad, role, poses)
        w, rec = soften_end(a, box[0] - pad, box[1] - pad, L[pivot], L[other], role, overlap)
        out.append((end, w, rec))
    return out


def soften_part(name, image, box, L, parts, poses):
    """A part (straight RGBA image at its PSD box) with its joint ends softened: (image, [records]). `parts`: {name: (image, box)}
    as drawn, for the parts its ends join; `poses`: POSES' poses."""
    if not any(e[0] == name for e in ENDS):
        return image, []
    pad = 2 * RIM + 4
    a = premultiplied(image, pad)
    ink, paint, rgb = ink_and_paint(a)
    weight = np.zeros(a.shape[:2])
    records = []
    for (_, pivot, _, role, joint, joined), w, rec in weights(name, image, box, L, parts, poses, pad):
        weight = np.maximum(weight, w)
        records.append(dict(rec, end=f"{joint} ({pivot})", role=role, joins=joined,
                            ink=round(float(ink[w > 0].sum()), 1), inkRemoved=round(float((ink * w).sum()), 1)))
    out = (rgb + (paint - rgb) * (weight * ink)[..., None])[pad:-pad, pad:-pad]
    original = np.asarray(image, np.uint8)
    rgb8 = np.where(original[..., 3:4] > 0, np.round(np.clip(out, 0, 1) * 255).astype(np.uint8), original[..., :3])
    return Image.fromarray(np.concatenate([rgb8, original[..., 3:4]], axis=2), "RGBA"), records


def load_original():
    meta = json.loads((ART / "parts.json").read_text())
    parts = {name: (Image.open(ORIGINAL / f"{name}.png").convert("RGBA"), entry["bbox"]) for name, entry in meta["parts"].items()}
    return meta, parts


def build():
    """({part: (softened image, records)} for the parts with joint ends, the parts table), from art/original/ and POSES."""
    meta, parts = load_original()
    L = art_fill.landmarks()
    poses = json.loads(POSES.read_text())["poses"]
    out = {name: soften_part(name, *parts[name], L, parts, poses) for name in sorted({e[0] for e in ENDS})}
    return out, meta


def weights_sheet(path):
    """Each part with joint ends on paper, the fade's weight over it in red (a picture for review)."""
    meta, parts = load_original()
    L = art_fill.landmarks()
    poses = json.loads(POSES.read_text())["poses"]
    tiles = []
    for name in sorted({e[0] for e in ENDS}):
        image, box = parts[name]
        a = premultiplied(image)
        w = np.zeros(a.shape[:2])
        for _, ws, _ in weights(name, image, box, L, parts, poses, 0):
            w = np.maximum(w, ws)
        ground = Image.new("RGBA", image.size, (246, 240, 228, 255))
        ground.alpha_composite(image)
        red = Image.new("RGBA", image.size, (220, 30, 30, 255))
        red.putalpha(Image.fromarray(np.round(w * 0.6 * 255 * (a[..., 3] > 0)).astype(np.uint8), "L"))
        ground.alpha_composite(red)
        tiles.append(ground)
    h = max(t.height for t in tiles)
    sheet = Image.new("RGB", (sum(t.width for t in tiles) + 10 * (len(tiles) + 1), h + 20), (255, 255, 255))
    x = 10
    for t in tiles:
        sheet.paste(t.convert("RGB"), (x, 10))
        x += t.width + 10
    sheet.save(path)


def invariants(out, meta):
    """What the step promises, checked on a rebuild: every alpha as she drew it, the cuffs (the forearms' wrist ends within KEPT
    px of the wrist) untouched, and on every end on top at least TOP_REMOVED of her outline ink in its zone gone. The problems."""
    _, parts = load_original()
    L = art_fill.landmarks()
    problems = []
    for name, (image, records) in out.items():
        before, after = np.asarray(parts[name][0]), np.asarray(image)
        if np.any(before[..., 3] != after[..., 3]):
            problems.append(f"{name}: the alpha changed")
        for r in records:
            if r["role"] == "top" and r["ink"] > 50 and r["inkRemoved"] < TOP_REMOVED * r["ink"]:
                problems.append(f"{name} at the {r['end']}: only {r['inkRemoved'] / r['ink']:.0%} of the outline removed")
    for name, wrist in (("farm_near", "wristN"), ("farm_far", "wristF")):
        box = meta["parts"][name]["bbox"]
        before, after = np.asarray(parts[name][0]), np.asarray(out[name][0])
        ys, xs = np.mgrid[0:before.shape[0], 0:before.shape[1]]
        near = np.hypot(xs + box[0] - L[wrist][0], ys + box[1] - L[wrist][1]) <= KEPT
        if np.any(before[near] != after[near]):
            problems.append(f"{name}: the cuff changed")
    return problems


def write_poses(specs):
    """POSES from app-probe exports: each spec `EXPORT.json:LABEL[:EVERY[:FIRST[:LAST]]]` takes every EVERY-th pose of the
    export's frames from FIRST to LAST (frame indices, LAST included; an export-alive frame without a pose is skipped), and
    `EXPORT.json:LABEL:rest` its drawn pose. Only the parts the joint ends name are kept, and of each only its strips within
    KEEP px of the joints it meets."""
    meta = json.loads((ART / "parts.json").read_text())
    L = art_fill.landmarks()
    near = {}     # each part's joints (the pivots of its ends and of the ends that join it), in part space
    for part, pivot, _, _, _, joined in ENDS:
        for name in (part, joined):
            box = meta["parts"][name]["bbox"]
            near.setdefault(name, []).append((L[pivot][0] - box[0], L[pivot][1] - box[1]))

    def kept(name, strip):
        sx, sy, sw, sh = strip[:4]
        return any(np.hypot(max(sx - x, 0, x - sx - sw), max(sy - y, 0, y - sy - sh)) <= KEEP for x, y in near[name])

    poses = []
    for spec in specs:
        path, label, *rest = spec.split(":")
        document = json.loads(Path(path).read_text())
        if rest == ["rest"]:
            picked = [("drawn pose", document["rest"])]
        else:
            every, first, last = (int(v) for v in (rest + ["1", "0", "-1"][len(rest):]))
            frames = [(i, f["pose"] if isinstance(f, dict) else f) for i, f in enumerate(document["frames"])
                      if not isinstance(f, dict) or "pose" in f]
            last = last if last >= 0 else len(document["frames"]) - 1
            picked = [(f"frame {i}", pose) for i, pose in frames if first <= i <= last][::every]
        for where, pose in picked:
            # The maps to 0.001 and the offsets to 0.01 PSD px: far finer than the overlap needs, and a third smaller
            parts = {p["part"]: [[*s[:4], *(round(v, 3) for v in s[4:8]), round(s[8], 2), round(s[9], 2)]
                                 for s in p["strips"] if kept(p["part"], s)]
                     for p in pose if p["part"] in near and p.get("attachment") != "none"}
            poses.append({"label": f"{label}, {where}", "parts": parts})
    POSES.write_text(json.dumps({
        "comment": "The moving figure's poses joint_lines.py reads to find where each joint end lies over or under the part it "
                   "joins: each part's strips as tools/figure-rig/app-probe exports them ([sx, sy, sw, sh, a, b, c, d, tx, ty]: a "
                   "source rectangle in part space, PSD px from the part's box, mapped into figure space). Made with "
                   "`joint_lines.py poses` (its docstring has the commands).",
        "poses": poses}, separators=(",", ":")) + "\n")
    return len(poses)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("command", nargs="?", choices=["write", "measure", "weights", "poses"], default="write")
    ap.add_argument("args", nargs="*", help="weights: the picture to write; poses: the export specs")
    ap.add_argument("--check", action="store_true", help="compare art/<part>.png with a rebuild instead of writing")
    a = ap.parse_args()
    if a.command == "weights":
        weights_sheet(Path(a.args[0]))
        print(f"joint_lines weights -> {a.args[0]}")
        return 0
    if a.command == "poses":
        print(f"joint_lines poses: {write_poses(a.args)} poses -> {POSES}")
        return 0
    out, meta = build()
    if a.command == "measure":
        print(f"{'end':38s} {'role':8s} {'joins':11s} {'half-width':>10s} {'outline ink':>12s} {'removed':>8s}")
        for name, (_, records) in out.items():
            for r in records:
                share = r["inkRemoved"] / r["ink"] if r["ink"] else 0.0
                print(f"{name + ' at the ' + r['end']:38s} {r['role']:8s} {r['joins']:11s} {r['halfWidth']:10.1f} {r['ink']:12.1f} "
                      f"{share:7.0%}")
        return 0
    copies = [name for name in meta["parts"] if name not in out]
    if a.check:
        bad = [f"{name}.png" for name, (image, _) in out.items()
               if not (ART / f"{name}.png").exists()
               or np.any(np.asarray(Image.open(ART / f"{name}.png").convert("RGBA")) != np.asarray(image))]
        bad += [f"{name}.png (not a copy of original/{name}.png)" for name in copies
                if not (ART / f"{name}.png").exists() or (ART / f"{name}.png").read_bytes() != (ORIGINAL / f"{name}.png").read_bytes()]
        broken = invariants(out, meta)
        print("joint_lines --check: art/ is art/original/ with the joint lines softened" if not bad
              else "joint_lines --check: differs: " + ", ".join(bad) + "; run examples/character-parts-lab/tools/joint_lines.py")
        for problem in broken:
            print("joint_lines --check: " + problem)
        return 1 if bad or broken else 0
    for name, (image, _) in out.items():
        image.save(ART / f"{name}.png", optimize=False, compress_level=9)
    for name in copies:
        (ART / f"{name}.png").write_bytes((ORIGINAL / f"{name}.png").read_bytes())
    print(f"joint_lines: {len(out)} parts softened at {len(ENDS)} joint ends, {len(copies)} copied -> {ART}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
