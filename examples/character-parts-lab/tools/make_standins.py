#!/usr/bin/env python3
"""Make the rig v2 stand-ins from the illustrator's first PSD parts: art/standins/*.png and art/standins/parts.json.

    python3 examples/character-parts-lab/tools/make_standins.py            # write art/standins/ and evidence/standins.png
    python3 examples/character-parts-lab/tools/make_standins.py --check    # rebuild in memory; exit 1 if a committed image differs

The step 2 parts (docs/ui-artist/parts-v2-spec.md, section 4) give the rig new slots and attachments: the torso as `chest` over
`pelvis`, a shoulder cap `shoulder_near`, hands with several shapes, and eyes and mouths apart from the face. Until the illustrator
paints them, these stand-ins are cut from her own pixels so the rig, the clips and the tools can use the new slots now. They are
stand-ins, never final art: no AI and no new painting, only her paint moved, masked and feathered.

- chest, pelvis: the torso split at the rig's waist (0.47 of the way from the hip to the neck base, the same point as
  lab/rig.js's PELVIS) with a feathered overlap band of +-0.06 rig units (the rig's waist blend). The chest fades out across the
  band; the pelvis stays opaque under it and is extended down by a seat: the near thigh's own paint around the hip, behind the
  thigh's axis, so the trousers' seat stays covered when the thighs turn up to sit.
- shoulder_near: a soft round cap (radius 60 px round the near shoulder) of the paint drawn there, the sleeve over the torso.
- hand_near.*, hand_far.*: copies of the one hand per side (relaxed = the drawn hand).
- eye.*, mouth.*: the features layer split above and below row 90 (the brow stays with the eye). eye.open adds the eye white
  (eye_hi); eye.half and eye.closed move her upper-lid stroke down over the eye, as the action editor's in-page stand-ins do
  (makeEyeStandIns in lab/figure-gl.js); the other eyes and mouths are copies.

Deterministic: the same parts give the same pixels. A real image in art/ (named as in the spec, art/<slot>.<attachment>.png) wins
over its stand-in when the pages and tools load the art. Needs Pillow and NumPy (build-time only).
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"
OUT = ART / "standins"
PREVIEW = ROOT / "evidence" / "standins.png"

U = 240                 # rig unit, PSD px (lab/rig.js)
PELVIS_SHARE = 0.47     # lab/rig.js: PELVIS = 0.47 of hip -> neck base; the waist joint
Z_WAIST = 0.06          # lab/rig.js: the waist blend, +-0.06 units either side of the waist
CAP_R, CAP_SOFT = 74, 16
EYE_SPLIT = 90          # features rows above: brow and eye; below: mouth
# The upper lid in the features layer, PSD px from its box (as makeEyeStandIns in lab/figure-gl.js)
LID = {"x0": 12, "x1": 56, "top": 30, "bottom": 77, "lid0": 31, "lid1": 45}

HANDS = {"hand_near": ["relaxed", "open", "fist", "scratch", "hold", "palm_up"], "hand_far": ["relaxed", "open", "fist"]}
EYES = ["open", "half", "closed", "up", "smile"]
MOUTHS = ["smile", "yawn", "content"]


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


class Canvas:
    """The part of the PSD canvas round the figure, as premultiplied float RGBA, for compositing parts in place. Arrays are
    indexed [y - oy, x - ox]; grid() gives the PSD coordinates of pixel centres."""

    def __init__(self, meta):
        boxes = [p["bbox"] for p in meta["parts"].values()]
        self.ox, self.oy = min(b[0] for b in boxes) - 16, min(b[1] for b in boxes) - 16
        self.w, self.h = max(b[2] for b in boxes) + 16 - self.ox, max(b[3] for b in boxes) + 16 - self.oy
        self.meta = meta

    def part(self, name):
        """A part on the canvas window."""
        a = np.zeros((self.h, self.w, 4), np.float64)
        x0, y0, x1, y1 = self.meta["parts"][name]["bbox"]
        im = np.asarray(Image.open(ART / f"{name}.png").convert("RGBA"), np.float64) / 255.0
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


def torso_split(cv, L):
    """chest and pelvis from the torso, with the seat from the near thigh's paint."""
    torso = cv.part("torso")
    hip, neck = np.array(L["hip"], float), np.array(L["neckBase"], float)
    axis = (neck - hip) / np.linalg.norm(neck - hip)
    waist = hip + PELVIS_SHARE * (neck - hip)
    X, Y = cv.grid()
    d = (X - waist[0]) * axis[0] + (Y - waist[1]) * axis[1]          # px along the spine from the waist, + towards the neck
    band = Z_WAIST * U
    chest = masked(torso, smoothstep((d + band) / (2 * band)))
    # The pelvis stays opaque under the whole band and a little past it, then ends softly under the chest
    top = 2 * band + 8
    pelvis_top = masked(torso, 1 - smoothstep((d - (top - 8)) / 8))
    # The seat: the near thigh's own paint round the hip, behind the thigh's axis (the buttock), under the torso
    knee = np.array(L["kneeN"], float)
    t = (knee - hip) / np.linalg.norm(knee - hip)
    back = np.array([-t[1], t[0]])
    if back[0] > 0:                                                    # the thigh's normal that points backwards (-x)
        back = -back
    s = (X - hip[0]) * back[0] + (Y - hip[1]) * back[1]              # px behind the thigh's axis
    r = np.hypot(X - hip[0], Y - hip[1])
    seat_mask = smoothstep((84 - r) / 6) * smoothstep((s + 20) / 20) * (d < 0)
    seat = masked(cv.part("thigh_near"), seat_mask)
    return chest, over(pelvis_top, seat), waist


def blur(a, sigma):
    """Separable Gaussian blur of a float array (H, W, C), zero outside."""
    r = int(3 * sigma)
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    out = np.apply_along_axis(lambda v: np.convolve(v, k, mode="same"), 0, a)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="same"), 1, out)


def shoulder_cap(cv, L):
    """A soft round cap of the paint at the near shoulder: the sleeve over the torso, as drawn, without the sleeve's contour (its
    dark line is filled from the paint round it), so turning it does not move a line across the chest."""
    paint = over(cv.part("uarm_near"), cv.part("torso"))
    X, Y = cv.grid()
    sx, sy = L["shoulderN"]
    r = np.hypot(X - sx, Y - sy)
    win = (slice(int(sy - CAP_R - 20 - cv.oy), int(sy + CAP_R + 20 - cv.oy)), slice(int(sx - CAP_R - 20 - cv.ox), int(sx + CAP_R + 20 - cv.ox)))
    p = paint[win]
    al = p[..., 3:4]
    rgb = np.where(al > 0, p[..., :3] / np.maximum(al, 1e-12), 0)
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    light = ((lum > 0.55) & (al[..., 0] > 0.98)).astype(np.float64)[..., None]          # the paint, not the contour or the edge
    fill = blur(np.concatenate([rgb * light, light], axis=2), 3)
    filled = np.where(fill[..., 3:4] > 1e-3, fill[..., :3] / np.maximum(fill[..., 3:4], 1e-6), rgb)
    rgb = np.where(light > 0, rgb, filled)
    clean = paint.copy()
    clean[win] = np.concatenate([rgb * al, al], axis=2)
    return masked(clean, smoothstep((CAP_R - r) / CAP_SOFT))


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
        """The features (one of the lid variants) back on the canvas, the eye white over them, only the given canvas rows."""
        a = np.zeros_like(feat_c)
        a[box] = f_local
        if white is not None:
            a = over(white, a)
        keep = np.zeros(cv.h, bool)
        keep[rows] = True
        a[~keep] = 0
        return a

    eye_rows, mouth_rows = slice(0, split), slice(split, None)
    # The eye white for the half-closed eye: its rows above the lowered lid are cleared (as makeEyeStandIns)
    white_half = eye_c.copy()
    white_half[: fb[1] - cv.oy + LID["top"] + 13 + 6] = 0
    eyes = {
        "open": in_place(feat, eye_c, eye_rows),
        "half": in_place(lid_eye(feat, 13, 58), white_half, eye_rows),
        "closed": in_place(lid_eye(feat, 27, LID["bottom"]), None, eye_rows),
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
    images["shoulder_near"], notes["shoulder_near"] = shoulder_cap(cv, L), "soft round cap of the paint at the near shoulder"
    for slot, names in HANDS.items():
        hand = cv.part(slot)
        for n in names:
            images[f"{slot}.{n}"], notes[f"{slot}.{n}"] = hand, f"copy of {slot}" + (" (the drawn hand)" if n == "relaxed" else "")
    eyes, mouths, _ = face_parts(cv)
    for n, a in eyes.items():
        images[f"eye.{n}"] = a
        notes[f"eye.{n}"] = {"open": "features above row 90 (brow, eye) with the eye white",
                             "half": "the upper-lid stroke moved down halfway, the lower half of the eye white kept",
                             "closed": "the upper-lid stroke at the bottom of the eye"}.get(n, "copy of eye.open")
    for n, a in mouths.items():
        images[f"mouth.{n}"], notes[f"mouth.{n}"] = a, "features below row 90" if n == "smile" else "copy of mouth.smile"
    out = {}
    for key, a in images.items():
        im, box = to_image(cv, a)
        out[key] = (im, box)
    manifest = {
        "version": 2,
        "standIns": True,
        "note": "Stand-ins made by tools/make_standins.py from the first PSD's parts until the illustrator's step 2 parts arrive. "
                "Not final art.",
        "canvas": meta["canvas"],
        "waist": [round(float(waist[0]), 2), round(float(waist[1]), 2)],
        "images": {k: {"bbox": box, "from": notes[k]} for k, (im, box) in sorted(out.items())},
        "slots": {
            "hand_near": {"default": "relaxed", "attachments": HANDS["hand_near"]},
            "hand_far": {"default": "relaxed", "attachments": HANDS["hand_far"]},
            "eye": {"default": "open", "attachments": EYES},
            "mouth": {"default": "smile", "attachments": MOUTHS},
        },
    }
    return out, manifest, meta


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
    a = ap.parse_args()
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
