#!/usr/bin/env python3
"""Make the rig v2 stand-ins from the illustrator's first PSD parts: art/standins/*.png and art/standins/parts.json.

    python3 examples/character-parts-lab/tools/make_standins.py            # write art/standins/ and evidence/standins.png
    python3 examples/character-parts-lab/tools/make_standins.py --check    # rebuild in memory; exit 1 if a committed image differs
    python3 examples/character-parts-lab/tools/make_standins.py --dir characters/test_elder   # a character's (tools/character.py)

The step 2 parts (docs/ui-artist/parts-v2-spec.md, section 4) give the rig new slots and attachments: the torso as `chest` over
`pelvis`, a shoulder cap `shoulder_near`, hands with several shapes, and eyes and mouths apart from the face. Until the illustrator
paints them, these stand-ins are cut from her own pixels so the rig, the clips and the tools can use the new slots now. They are
stand-ins, never final art: no AI and no new painting, only her paint moved, masked and feathered.

- chest, pelvis: the torso split at the rig's waist (0.47 of the way from the hip to the neck base, the same point as
  lab/rig.js's PELVIS) with a feathered overlap band of +-0.06 rig units (the rig's waist blend). The chest fades out across the
  band; the pelvis stays opaque under it and is extended down by a seat: the near thigh's own paint around the hip, behind the
  thigh's axis, so the trousers' seat stays covered when the thighs turn up to sit. (Round 6 checked the waist in the catalogue's
  deepest bends, 45 degrees forward and 30 back: the blend leaves no seam, so the spec's 70 px overlap is left to her chest and
  pelvis.)
- shoulder_near: a soft round cap (radius 60 px round the near shoulder) of the paint drawn there, the sleeve over the torso.
- hand_near.*, hand_far.*: relaxed is the drawn hand. The other shapes are derived from it by tools/art_fill.py (round 6, 31 October
  2026): her hand cut, bent, turned and laid over itself by warps, her outline carried along, the wrist end continued into the cuff
  (no painting, no generative model). A shape art_fill.py does not make, or one rated for the illustrator, stays a copy of the
  drawn hand.
- Joint fills (`fills` in parts.json): her limbs with their covered ends continued past the pivot to the spec's lengths and their
  outline there lifted (tools/art_fill.py). They are rig v2's images of those slots (the lab's art loader and gen_art.py read
  them over the first PSD's part of the same name for rig v2 only; the version 1 parts and the pose maker's contact masks keep
  her drawing).
- eye.*, mouth.*: the features layer split above and below row 90 (the brow stays with the eye). eye.open lays it over the eye
  white (eye_hi), as her PSD layers them (eye_hi 31 under features 32: the dark pupil, the lid and the brow on top; 14 November
  2026: until then the white was laid over the features and hid most of the pupil); eye.half and eye.closed move her upper-lid
  stroke down over the eye, as the action editor's in-page stand-ins do (makeEyeStandIns in lab/figure-gl.js), the half eye
  keeping her eye below the lowered lid; eye.up, eye.smile and mouth.yawn are derived by tools/art_fill.py; mouth.content is a
  copy.

A character (`--dir`, art in parts.json version 2 from tools/extract_psd.py) gets stand-ins only for the step 2 images its delivery
lacks: chest and pelvis from a `torso` layer (split at its `waist` landmark), the shoulder cap from its upper arm and chest, and the
missing hand, eye and mouth attachments as copies of the default (eye and mouth from the first PSD's `features` and `eye_hi` by the
method above when the delivery has those instead). They go to `<dir>/standins/`. Two more for a side view (the grown-up, 11
November 2026), each marked `interim` with its sources and method: a `torso` that reaches below the knees (a long coat) gives the
`skirt` slot, its part below the hip line (the pelvis then ends there, fading into it, without the seat); and a delivery without
the far arm gets the near arm's upper arm, forearm and hand copied to the far shoulder and shaded as the first PSD's far arm is.

Deterministic: the same parts give the same pixels. A real image in art/ (named as in the spec, art/<slot>.<attachment>.png) wins
over its stand-in when the pages and tools load the art. Needs Pillow and NumPy (build-time only).
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import art_fill  # noqa: E402  (the derived hands and the joint fills)

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"
OUT = ART / "standins"
PREVIEW = ROOT / "evidence" / "standins.png"

U = 240                 # rig unit, PSD px (lab/rig.js)
PELVIS_SHARE = 0.47     # lab/rig.js: PELVIS = 0.47 of hip -> neck base; the waist joint
Z_WAIST = 0.06          # lab/rig.js: the waist blend, +-0.06 units either side of the waist
CAP_R, CAP_SOFT = 74, 16
SKIRT_OVER = 0.1        # rig units of a long coat's paint the skirt keeps above the hip line, hidden under the pelvis
SKIRT_FADE = 0.05       # rig units over which the pelvis fades out above the hip line, into the skirt's same paint
SKIRT_METHOD = ("the delivery's torso (a long coat) cut across the pelvis's axis at the hip (the pelvis fading out over 0.05 units above it): below the line (and 0.1 units above "
                "it, under the pelvis) the skirt, whose part below the hip follows the thigh in front and the thigh behind "
                "(lab/rig.js skirtMesh); above it the pelvis and the chest, without the seat")
FAR_ARM_METHOD = ("the near arm's part (her paint) moved by the far shoulder's offset from the near one and its colour multiplied "
                  "by the first PSD's far-over-near ratio for that part, as her far arm is drawn darker")
EYE_SPLIT = 90          # features rows above: brow and eye; below: mouth
# The upper lid in the features layer, PSD px from its box (as makeEyeStandIns in lab/figure-gl.js)
LID = {"x0": 12, "x1": 56, "top": 30, "bottom": 77, "lid0": 31, "lid1": 45}
# The half-closed eye (makeEyeStandIns's make(13, 55), tools/watercolor-art/build_figure_parts.py's EYE_HALF): the lid dropped
# 13 px and her eye kept from row 55, where the lowered lid ends (31 + 13 + 0.8 x 14 = 55.2), so her pupil goes on right under
# the lid; kept from row 58 until 14 November 2026, which left a band of eye white across the pupil under the lid
EYE_HALF = {"drop": 13, "keep_from": 55}
EYE_CLOSED_DROP = 27

HANDS = {"hand_near": ["relaxed", "open", "fist", "scratch", "hold", "palm_up"], "hand_far": ["relaxed", "open", "fist"]}
# The reference figure's hands: the spec's list plus hand_far.scratch, which scratch_head_far_hand names (Roger's far-hand variant,
# 31 October 2026); art_fill.SHIP says which art_fill.py derives, the others stay copies of the drawn hand
HANDS_REF = {"hand_near": HANDS["hand_near"], "hand_far": HANDS["hand_far"] + ["scratch"]}
EYES = ["open", "half", "closed", "up", "smile"]
MOUTHS = ["smile", "yawn", "content"]


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


class Canvas:
    """The part of the PSD canvas round the figure, as premultiplied float RGBA, for compositing parts in place. Arrays are
    indexed [y - oy, x - ox]; grid() gives the PSD coordinates of pixel centres."""

    def __init__(self, meta, art=ART, key="parts"):
        boxes = [p["bbox"] for p in meta[key].values()]
        self.ox, self.oy = min(b[0] for b in boxes) - 16, min(b[1] for b in boxes) - 16
        self.w, self.h = max(b[2] for b in boxes) + 16 - self.ox, max(b[3] for b in boxes) + 16 - self.oy
        self.meta, self.art, self.key = meta, art, key

    def part(self, name):
        """A part on the canvas window."""
        a = np.zeros((self.h, self.w, 4), np.float64)
        x0, y0, x1, y1 = self.meta[self.key][name]["bbox"]
        im = np.asarray(Image.open(self.art / f"{name}.png").convert("RGBA"), np.float64) / 255.0
        im[..., :3] *= im[..., 3:4]
        a[y0 - self.oy:y1 - self.oy, x0 - self.ox:x1 - self.ox] = im
        return a

    def grid(self):
        ys, xs = np.mgrid[0:self.h, 0:self.w].astype(np.float64)
        return xs + self.ox + 0.5, ys + self.oy + 0.5


def over(top, bottom):
    """Premultiplied source-over."""
    return top + bottom * (1 - top[..., 3:4])


def masked(a, m):
    out = a.copy()
    out *= m[..., None]
    return out


def to_image(cv, a):
    """Premultiplied float canvas -> (straight RGBA image cropped to its content, bbox in PSD px) or (None, None) when empty."""
    alpha = a[..., 3]
    ys, xs = np.nonzero(alpha > 0.5 / 255)
    if not len(xs):
        return None, None
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    c = a[y0:y1, x0:x1].copy()
    al = c[..., 3:4]
    rgb = np.where(al > 0, c[..., :3] / np.maximum(al, 1e-12), 0)
    out = np.concatenate([rgb, al], axis=2)
    return Image.fromarray(np.round(np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA"), [x0 + cv.ox, y0 + cv.oy, x1 + cv.ox, y1 + cv.oy]


def torso_split(cv, L, scale=1.0, torso=None, seat=True):
    """chest and pelvis from the torso, with the seat from the near thigh's paint (a character: at its waist landmark, sizes by scale).
    torso: the torso's paint to split (default the `torso` image); seat=False leaves the seat out (a long coat: its skirt is the
    seat)."""
    torso = cv.part("torso") if torso is None else torso
    hip, neck = np.array(L["hip"], float), np.array(L["neckBase"], float)
    axis = (neck - hip) / art_fill.length(neck - hip)
    waist = np.array(L["waist"], float) if "waist" in L else hip + PELVIS_SHARE * (neck - hip)
    X, Y = cv.grid()
    d = (X - waist[0]) * axis[0] + (Y - waist[1]) * axis[1]          # px along the spine from the waist, + towards the neck
    band = Z_WAIST * U * scale
    chest = masked(torso, smoothstep((d + band) / (2 * band)))
    # The pelvis stays opaque under the whole band and a little past it, then ends softly under the chest
    top = 2 * band + 8
    pelvis_top = masked(torso, 1 - smoothstep((d - (top - 8)) / 8))
    if not seat:
        return chest, pelvis_top, waist
    # The seat: the near thigh's own paint round the hip, behind the thigh's axis (the buttock), under the torso
    knee = np.array(L["kneeN"], float)
    t = (knee - hip) / art_fill.length(knee - hip)
    back = np.array([-t[1], t[0]])
    if back[0] > 0:                                                    # the thigh's normal that points backwards (-x)
        back = -back
    s = (X - hip[0]) * back[0] + (Y - hip[1]) * back[1]              # px behind the thigh's axis
    r = np.hypot(X - hip[0], Y - hip[1])
    seat_mask = smoothstep((84 * scale - r) / 6) * smoothstep((s + 20 * scale) / (20 * scale)) * (d < 0)
    seat = masked(cv.part("thigh_near"), seat_mask)
    return chest, over(pelvis_top, seat), waist


def blur(a, sigma):
    """Separable Gaussian blur of a float array (H, W, C), zero outside."""
    r = int(3 * sigma)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    out = np.apply_along_axis(lambda v: np.convolve(v, k, mode="same"), 0, a)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="same"), 1, out)


def shoulder_cap(cv, L, body="torso", scale=1.0, faint=False):
    """A soft round cap of the paint at the near shoulder: the sleeve over the torso, as drawn, without the sleeve's contour (its
    dark line is filled from the paint round it), so turning it does not move a line across the chest. faint (the reference
    figure, round 6): also the line's faint antialiased fringe, any pixel darker than 0.85 of the paint round it and its
    neighbours, which otherwise showed as a dashed oval inside the cap when the arm is raised."""
    paint = over(cv.part("uarm_near"), cv.part(body))
    X, Y = cv.grid()
    sx, sy = L["shoulderN"]
    r = np.hypot(X - sx, Y - sy)
    R = CAP_R * scale
    win = (slice(max(0, int(sy - R - 20 - cv.oy)), int(sy + R + 20 - cv.oy)), slice(max(0, int(sx - R - 20 - cv.ox)), int(sx + R + 20 - cv.ox)))
    p = paint[win]
    al = p[..., 3:4]
    rgb = np.where(al > 0, p[..., :3] / np.maximum(al, 1e-12), 0)
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    light = ((lum > 0.55) & (al[..., 0] > 0.98)).astype(np.float64)[..., None]          # the paint, not the contour or the edge
    if faint:
        ref = blur(np.concatenate([lum[..., None] * light, light], axis=2), 6)
        ref_l = np.where(ref[..., 1] > 1e-3, ref[..., 0] / np.maximum(ref[..., 1], 1e-6), 1.0)
        line = (lum < 0.85 * ref_l) & (al[..., 0] > 0.98)
        line = line | np.roll(line, 1, 0) | np.roll(line, -1, 0) | np.roll(line, 1, 1) | np.roll(line, -1, 1)
        light = light * (~line)[..., None]
    fill = blur(np.concatenate([rgb * light, light], axis=2), 3)
    filled = np.where(fill[..., 3:4] > 1e-3, fill[..., :3] / np.maximum(fill[..., 3:4], 1e-6), rgb)
    rgb = np.where(light > 0, rgb, filled)
    clean = paint.copy()
    clean[win] = np.concatenate([rgb * al, al], axis=2)
    return masked(clean, smoothstep((R - r) / (CAP_SOFT * scale)))


def resample_rows(strip, height):
    """A strip of rows scaled vertically to a fractional height, placed with sub-pixel coverage (canvas drawImage, smoothed)."""
    k = 10
    h, w = strip.shape[:2]
    im = Image.frombytes("RGBa", (w, h), np.round(np.clip(strip, 0, 1) * 255).astype(np.uint8).tobytes())
    tall = np.asarray(im.resize((w, int(round(height * k))), Image.BILINEAR), np.float64) / 255.0
    return tall, k


def lid_eye(feat, drop, keep_from):
    """makeEyeStandIns's make(drop, keepFrom), on the features layer (premultiplied float): clear the eye from its top to
    keep_from, then draw the upper-lid stroke (rows lid0..lid1) at 0.8 of its height, drop px lower."""
    out = feat.copy()
    x0, x1 = LID["x0"], LID["x1"]
    out[LID["top"]:keep_from, x0:x1] = 0
    strip = feat[LID["lid0"]:LID["lid1"], x0:x1]
    tall, k = resample_rows(strip, (LID["lid1"] - LID["lid0"]) * 0.8)
    y = (LID["lid0"] + drop) * k
    H = feat.shape[0] * k
    layer = np.zeros((H, x1 - x0, 4))
    n = max(0, min(tall.shape[0], H - y))
    layer[y:y + n] = tall[:n]
    small = layer.reshape(feat.shape[0], k, x1 - x0, 4).mean(axis=1)    # area average back to pixels
    out[:, x0:x1] = small + out[:, x0:x1] * (1 - small[..., 3:4])
    return out


def face_parts(cv):
    """eye.* and mouth.* from the features layer and the eye white (eye_hi), in place on the canvas."""
    fb = cv.meta["parts"]["features"]["bbox"]
    eb = cv.meta["parts"]["eye_hi"]["bbox"]
    feat_c, eye_c = cv.part("features"), cv.part("eye_hi")
    box = (slice(fb[1] - cv.oy, fb[3] - cv.oy), slice(fb[0] - cv.ox, fb[2] - cv.ox))   # the features' box on the canvas window
    feat = feat_c[box]
    split = fb[1] - cv.oy + EYE_SPLIT

    def in_place(f_local, white, rows):
        """The features (one of the lid variants) back on the canvas over the eye white, in her PSD's order (eye_hi under
        features), only the given canvas rows."""
        a = np.zeros_like(feat_c)
        a[box] = f_local
        if white is not None:
            a = over(a, white)
        keep = np.zeros(cv.h, bool)
        keep[rows] = True
        a[~keep] = 0
        return a

    eye_rows, mouth_rows = slice(0, split), slice(split, None)
    # The eye white for the half-closed eye: its rows above the lowered lid are cleared (as makeEyeStandIns)
    white_half = eye_c.copy()
    white_half[: fb[1] - cv.oy + LID["top"] + EYE_HALF["drop"] + 6] = 0
    eyes = {
        "open": in_place(feat, eye_c, eye_rows),
        "half": in_place(lid_eye(feat, EYE_HALF["drop"], EYE_HALF["keep_from"]), white_half, eye_rows),
        "closed": in_place(lid_eye(feat, EYE_CLOSED_DROP, LID["bottom"]), None, eye_rows),
    }
    for name in EYES:
        eyes.setdefault(name, eyes["open"])
    mouth = in_place(feat, None, mouth_rows)
    return eyes, {name: mouth for name in MOUTHS}, eb


def build():
    meta = json.loads((ART / "parts.json").read_text())
    if meta.get("version") == 2:
        sys.exit("art/parts.json is version 2: the illustrator's step 2 parts are in; stand-ins are not needed")
    L = json.loads((ART / "landmarks.json").read_text())
    cv = Canvas(meta)
    images, notes = {}, {}
    chest, pelvis, waist = torso_split(cv, L)
    images["chest"], notes["chest"] = chest, "torso above the waist, fading out across the waist band"
    images["pelvis"], notes["pelvis"] = pelvis, "torso below the waist, opaque under the band, plus the seat from thigh_near's paint"
    images["shoulder_near"], notes["shoulder_near"] = shoulder_cap(cv, L, faint=True), "soft round cap of the paint at the near shoulder"
    Lnp = art_fill.landmarks()
    derived = art_fill.hand_pieces(meta, Lnp, {slot: [n for n in names if n in art_fill.SHIP.get(slot, ())] for slot, names in HANDS_REF.items()})
    for slot, names in HANDS_REF.items():
        hand = cv.part(slot)
        for n in names:
            if f"{slot}.{n}" not in derived:
                images[f"{slot}.{n}"], notes[f"{slot}.{n}"] = hand, f"copy of {slot}" + (" (the drawn hand)" if n == "relaxed" else "")
    eyes, mouths, _ = face_parts(cv)
    for n, a in eyes.items():
        images[f"eye.{n}"] = a
        notes[f"eye.{n}"] = {"open": "features above row 90 (brow, eye) over the eye white, as her PSD layers them",
                             "half": "the upper-lid stroke moved down halfway, her eye (the pupil over the white) kept below it",
                             "closed": "the upper-lid stroke at the bottom of the eye"}.get(n, "copy of eye.open")
    for n, a in mouths.items():
        images[f"mouth.{n}"], notes[f"mouth.{n}"] = a, "features below row 90" if n == "smile" else "copy of mouth.smile"
    out = {}
    for key, a in images.items():
        im, box = to_image(cv, a)
        out[key] = (im, box)
    # The derived pieces (tools/art_fill.py): each marked interim, with its sources, method and the step 2 layer that replaces it
    interim = {}
    for key, (layer, rec) in derived.items():
        out[key] = layer.image()
        notes[key] = "derived from " + key.split(".")[0] + " (tools/art_fill.py)"
        interim[key] = art_fill.interim_entry(key, [key.split(".")[0]], rec)
    face = art_fill.face_pieces(meta, {k: art_fill.layer_from(*out[k]) for k in ("eye.closed", "mouth.smile")})
    for key, (layer, rec) in face.items():
        out[key] = layer.image()
        notes[key] = "derived from her features (tools/art_fill.py)"
        interim[key] = art_fill.interim_entry(key, rec.pop("sources"), rec)
    fills = {}
    for part, (layer, recs) in art_fill.joint_ends(meta, Lnp).items():
        out[part] = layer.image()
        fills[part] = {"bbox": out[part][1], "from": f"{part} with its covered ends continued (tools/art_fill.py)",
                       "interim": art_fill.interim_entry(part, [part], {"method": art_fill.FILL_METHOD, "ends": recs})}
    entry = lambda k, box: dict({"bbox": box, "from": notes[k]}, **({"interim": interim[k]} if k in interim else {}))
    manifest = {
        "version": 2,
        "standIns": True,
        "note": "Stand-ins made by tools/make_standins.py from the first PSD's parts until the illustrator's step 2 parts arrive. "
                "Not final art. Entries with `interim` are derived by tools/art_fill.py; `fills` are rig v2's limbs with their "
                "joint ends filled.",
        "canvas": meta["canvas"],
        "waist": [round(float(waist[0]), 2), round(float(waist[1]), 2)],
        "images": {k: entry(k, box) for k, (im, box) in sorted(out.items()) if k not in fills},
        "fills": {k: fills[k] for k in sorted(fills)},
        "slots": {
            "hand_near": {"default": "relaxed", "attachments": HANDS_REF["hand_near"]},
            "hand_far": {"default": "relaxed", "attachments": HANDS_REF["hand_far"]},
            "eye": {"default": "open", "attachments": EYES},
            "mouth": {"default": "smile", "attachments": MOUTHS},
        },
    }
    return out, manifest, meta


def skirt_split(cv, L, scale):
    """A torso that reaches below the knees (a long coat, a dress) as (the torso above the hip line, the skirt): cut across the
    pelvis's axis (hip -> waist) at the hip, the upper part fading out over the SKIRT_FADE units above the line. The skirt keeps
    SKIRT_OVER units of paint above the line, under the pelvis and moving with it (lab/rig.js `skirtMesh` binds it to the pelvis
    there), so the cut never shows: the same paint blends into itself."""
    torso = cv.part("torso")
    hip, waist = np.array(L["hip"], float), np.array(L["waist"], float)
    up = (waist - hip) / art_fill.length(waist - hip)
    X, Y = cv.grid()
    depth = -((X - hip[0]) * up[0] + (Y - hip[1]) * up[1])            # px below the hip along the pelvis, + down
    fade = SKIRT_FADE * U * scale
    return (masked(torso, 1 - smoothstep((depth + fade) / fade)),
            masked(torso, (depth >= -SKIRT_OVER * U * scale).astype(np.float64)))


def long_garment(meta, L):
    """Whether the delivery's torso is a long coat or a dress: its paint reaches below both knees."""
    box = meta["images"].get("torso", {}).get("bbox")
    return bool(box) and "waist" in L and box[3] > max(L["kneeN"][1], L["kneeF"][1])


def shifted(a, dx, dy):
    """A canvas window's array moved by whole px (dx right, dy down), zero where nothing moves in."""
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys, yd = (slice(0, h - dy), slice(dy, h)) if dy >= 0 else (slice(-dy, h), slice(0, h + dy))
    xs, xd = (slice(0, w - dx), slice(dx, w)) if dx >= 0 else (slice(-dx, w), slice(0, w + dx))
    out[yd, xd] = a[ys, xs]
    return out


def far_shade(slot):
    """How much darker the first PSD draws a far limb than the near one: the far part's mean colour over the near one's, per channel
    (her opaque pixels; art/). The far arm's stand-ins are the near arm's paint times this."""
    def mean(name):
        a = np.asarray(Image.open(ART / f"{name}.png").convert("RGBA"), np.float64)
        return a[..., :3][a[..., 3] > 250].mean(axis=0)
    return np.clip(mean(f"{slot}_far") / mean(f"{slot}_near"), 0.0, 1.0)


def far_arm(cv, L, near_key, slot):
    """The near arm's part copied to the far side: moved by the far shoulder's offset from the near one (the far arm's landmarks are
    the near arm's moved by it) and shaded as the first PSD's far arm is (far_shade)."""
    dx, dy = (int(round(L["shoulderF"][i] - L["shoulderN"][i])) for i in (0, 1))
    a = shifted(cv.part(near_key), dx, dy)
    a[..., :3] *= far_shade(slot)
    return a


def build_character(art):
    """Stand-ins for what a character's delivery (parts.json version 2) lacks; see the module's docstring."""
    meta = json.loads((art / "parts.json").read_text())
    L = json.loads((art / "landmarks.json").read_text())
    ref = json.loads((ART / "landmarks.json").read_text())
    span = lambda M: float(np.hypot(M["shoulderN"][0] - M["elbowN"][0], M["shoulderN"][1] - M["elbowN"][1]))
    scale = span(L) / span(ref)          # the upper arm against the first PSD's: sizes the cap and the waist band
    have = set(meta["images"])
    cv = Canvas(meta, art, "images")
    images, notes, interim = {}, {}, {}
    if not {"chest", "pelvis"} <= have and "torso" in have:
        if "skirt" not in have and long_garment(meta, L):
            # A long coat or a dress: the part below the hip line is the skirt, which follows both thighs; the pelvis ends at the
            # hip without a seat (the skirt covers it)
            upper, skirt = skirt_split(cv, L, scale)
            chest, pelvis, waist = torso_split(cv, L, scale, torso=upper, seat=False)
            images["skirt"], notes["skirt"] = skirt, "torso below the hip line (a long coat or a dress), from 0.1 units above it"
            interim["skirt"] = {"interim": True, "sources": ["torso"], "method": SKIRT_METHOD, "replacedBy": "skirt"}
            images["chest"], notes["chest"] = chest, "torso above the waist, fading out across the waist band"
            images["pelvis"], notes["pelvis"] = pelvis, "torso from the hip line to the waist (no seat: the skirt covers it)"
        else:
            chest, pelvis, waist = torso_split(cv, L, scale)
            images["chest"], notes["chest"] = chest, "torso above the waist, fading out across the waist band"
            images["pelvis"], notes["pelvis"] = pelvis, "torso below the waist, plus the seat from thigh_near's paint"
    if "shoulder_near" not in have and "uarm_near" in have:
        body = "chest" if "chest" in have else "torso"
        if body in have:
            images["shoulder_near"] = shoulder_cap(cv, L, body, scale)
            notes["shoulder_near"] = f"soft round cap of the paint at the near shoulder (uarm_near over {body})"
    # A side view that hides the far arm behind the body (extract_psd.py FAR_ARM): the near arm copied to the far side, darker
    slots_have = {k.split(".")[0] for k in have}
    if not slots_have & {"uarm_far", "farm_far", "hand_far"} and {"uarm_near", "farm_near", "hand_near"} <= slots_have:
        for far, near, slot in [("uarm_far", "uarm_near", "uarm"), ("farm_far", "farm_near", "farm"),
                                ("hand_far.relaxed", "hand_near.relaxed", "hand")]:
            images[far] = far_arm(cv, L, near, slot)
            notes[far] = f"copy of {near}, moved to the far shoulder and shaded as the first PSD's far {slot}"
            interim[far] = {"interim": True, "sources": [near], "method": FAR_ARM_METHOD, "replacedBy": far}
    slots = {}
    for slot, names in {**HANDS, "eye": EYES, "mouth": MOUTHS}.items():
        default = f"{slot}.{names[0]}"
        if default not in have and default not in images:
            continue
        slots[slot] = {"default": names[0], "attachments": names}
        for n in names[1:]:
            k = f"{slot}.{n}"
            if k not in have:
                images[k], notes[k] = (cv.part(default) if default in have else images[default]), f"copy of {default}"
    if "features" in have and "eye_hi" in have and not any(k.startswith(("eye.", "mouth.")) for k in have):
        eyes, mouths, _ = face_parts(cv)
        for n, a in eyes.items():
            images[f"eye.{n}"], notes[f"eye.{n}"] = a, "from the features layer (the first PSD's method)"
        for n, a in mouths.items():
            images[f"mouth.{n}"], notes[f"mouth.{n}"] = a, "features below row 90"
        slots["eye"] = {"default": "open", "attachments": EYES}
        slots["mouth"] = {"default": "smile", "attachments": MOUTHS}
    out = {}
    for key, a in images.items():
        im, box = to_image(cv, a)
        if im is not None:
            out[key] = (im, box)
    manifest = {
        "version": 2,
        "standIns": True,
        "note": "Stand-ins made by tools/make_standins.py from this character's own parts for what its delivery lacks. Not final art.",
        "canvas": meta["canvas"],
        "images": {k: dict({"bbox": box, "from": notes[k]}, **({"interim": interim[k]} if k in interim else {}))
                   for k, (im, box) in sorted(out.items())},
        "slots": slots,
    }
    return out, manifest


def write_standins(out_dir, out, manifest):
    out_dir.mkdir(parents=True, exist_ok=True)
    for old in out_dir.glob("*.png"):
        old.unlink()
    for key, (im, box) in out.items():
        im.save(out_dir / f"{key}.png", optimize=False, compress_level=9)
    (out_dir / "parts.json").write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")


def check_standins(out_dir, out, manifest):
    """The committed stand-ins against a rebuild: the names of what differs."""
    bad = []
    old = json.loads((out_dir / "parts.json").read_text()) if (out_dir / "parts.json").exists() else None
    if old != manifest:
        bad.append("parts.json")
    for key, (im, box) in out.items():
        p = out_dir / f"{key}.png"
        if not p.exists() or np.any(np.asarray(Image.open(p).convert("RGBA")) != np.asarray(im)):
            bad.append(p.name)
    return bad


def preview(out, meta):
    """A contact sheet: the drawn figure, then each new slot, each on the paper colour, at half size."""
    order = ["chest", "pelvis", "shoulder_near", "hand_near.relaxed", "hand_far.relaxed", "eye.open", "eye.half", "eye.closed",
             "mouth.smile"]
    tiles = []
    for k in order:
        im, box = out[k]
        bg = Image.new("RGBA", (im.width + 16, im.height + 16), (248, 244, 234, 255))
        bg.alpha_composite(im, (8, 8))
        tiles.append(bg)
    h = max(t.height for t in tiles)
    sheet = Image.new("RGBA", (sum(t.width for t in tiles) + 8 * (len(tiles) + 1), h + 16), (242, 235, 218, 255))
    x = 8
    for t in tiles:
        sheet.alpha_composite(t, (x, 8))
        x += t.width + 8
    return sheet.convert("RGB")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="compare with the committed stand-ins instead of writing them")
    ap.add_argument("--dir", type=Path, help="a character's folder (characters/<id>/) instead of the first PSD's art/")
    a = ap.parse_args()
    if a.dir:
        out, manifest = build_character(a.dir)
        if a.check:
            bad = check_standins(a.dir / "standins", out, manifest)
            print("stand-ins up to date" if not bad else "stand-ins differ: " + ", ".join(bad))
            sys.exit(1 if bad else 0)
        write_standins(a.dir / "standins", out, manifest)
        print(f"{len(out)} stand-ins -> {a.dir / 'standins'}")
        return
    out, manifest, meta = build()
    if a.check:
        bad = []
        old = json.loads((OUT / "parts.json").read_text()) if (OUT / "parts.json").exists() else None
        if old != manifest:
            bad.append("parts.json")
        for key, (im, box) in out.items():
            p = OUT / f"{key}.png"
            if not p.exists() or np.any(np.asarray(Image.open(p).convert("RGBA")) != np.asarray(im)):
                bad.append(p.name)
        print("stand-ins up to date" if not bad else "stand-ins differ: " + ", ".join(bad))
        sys.exit(1 if bad else 0)
    OUT.mkdir(parents=True, exist_ok=True)
    for key, (im, box) in out.items():
        im.save(OUT / f"{key}.png", optimize=False, compress_level=9)
    (OUT / "parts.json").write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")
    PREVIEW.parent.mkdir(exist_ok=True)
    preview(out, meta).save(PREVIEW, optimize=True)
    print(f"{len(out)} stand-ins -> {OUT}; preview {PREVIEW}")


if __name__ == "__main__":
    main()
