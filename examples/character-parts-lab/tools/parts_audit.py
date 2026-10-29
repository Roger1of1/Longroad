#!/usr/bin/env python3
"""Measure the illustrator's first parts for the step 2 parts brief, and draw the brief's evidence images.

    python3 examples/character-parts-lab/tools/parts_audit.py measure <work>      # <work>/parts-audit.json, <work>/tex-hidden/*.png
    node examples/character-parts-lab/tools/pose_extremes.js <work>/poses
    node examples/character-parts-lab/tools/pose_extremes.js <work>/poses-hidden --tex <work>/tex-hidden
    python3 examples/character-parts-lab/tools/parts_audit.py figures <work>      # docs/ui-artist/parts-v2/*.jpg

The brief is docs/ui-artist/step2-parts-v2.html (for the illustrator, in Chinese) and docs/ui-artist/parts-v2-spec.md (for the
team); both quote the numbers this prints. All measures are in PSD pixels of the first PSD (canvas 2571 x 1668, figure 1,168 px from
sole to crown), with the joints of art/landmarks.json and the rig's draw order (lab/rig.js, PARTS).

- Parts: size, opaque area, the share hidden under later parts in the drawn pose, and for limbs the extent along the bone (how far
  each end reaches past its joint) and the width at each joint.
- Joints: the limb's half width at the pivot; for each of the two parts, the radius of the largest disc around the pivot that lies
  inside it, the share of the joint disc (pivot, half width) it covers, and whether its end there has a dark contour; and a rigid
  sweep: the child part turned about the pivot against the parent, 1 degree at a time, until more than 3 % of the joint disc is
  left uncovered. That gives the range in which the drawing itself closes the joint, without mesh bending; compared with the range
  the first actions need (sit down and stand up, stretch, scratch the head).
- Hidden areas: copies of the part images with the pixels hidden in the drawn pose tinted, for pose_extremes.js --tex.

Build-time tool: Pillow and NumPy (never shipped).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
ART = ROOT / "art"
OUT = REPO / "docs" / "ui-artist" / "parts-v2"

# The rig's draw order (lab/rig.js, PARTS): back to front
ORDER = ["hand_far", "farm_far", "uarm_far", "shin_far", "thigh_far", "shoe_far", "shin_near", "thigh_near", "shoe_near", "neck",
         "torso", "hand_near", "uarm_near", "farm_near", "face", "eye_hi", "features", "hair", "scarf_tail", "scarf_collar"]
# Limb parts: the bone each one is drawn on (landmarks). The hand's bone continues the forearm by 0.4 units (96 px).
BONES = {
    "thigh_near": ("hip", "kneeN"), "shin_near": ("kneeN", "ankleN"), "thigh_far": ("hip", "kneeF"), "shin_far": ("kneeF", "ankleF"),
    "uarm_near": ("shoulderN", "elbowN"), "farm_near": ("elbowN", "wristN"), "hand_near": ("wristN", "handN"),
    "uarm_far": ("shoulderF", "elbowF"), "farm_far": ("elbowF", "wristF"), "hand_far": ("wristF", "handF"),
    "torso": ("hip", "neckBase"), "neck": ("neckBase", "headBase"), "shoe_near": ("heelN", "toeN"), "shoe_far": ("heelF", "toeF"),
}
# Joints: pivot, parent part, child part, the sign of flexion as a turn of the child (+ = counterclockwise on screen), the drawn
# anatomical angle (tools/pose_extremes.js, pose 'drawn'), and the range the first actions need (typical adult values: sitting and
# the sit-to-stand peak for hip, knee and ankle; overhead reach for the shoulder; a hand on the back of the head for the elbow).
JOINTS = [
    ("hip_near", "hip", "torso", "thigh_near", +1, 47.9, (-15, 110), "hip flexion: sitting 90, sit-to-stand peak about 105-110"),
    ("hip_far", "hip", "torso", "thigh_far", +1, 2.4, (-15, 110), "hip flexion"),
    ("knee_near", "kneeN", "thigh_near", "shin_near", -1, 3.0, (0, 110), "knee flexion: sitting 90, sit-to-stand about 100-105"),
    ("knee_far", "kneeF", "thigh_far", "shin_far", -1, 38.9, (0, 110), "knee flexion"),
    ("ankle_near", "ankleN", "shin_near", "shoe_near", +1, -13.5, (-30, 20), "ankle: toe-off -20 to -30, sit-to-stand +15 to +20"),
    ("ankle_far", "ankleF", "shin_far", "shoe_far", +1, -6.1, (-30, 20), "ankle"),
    ("shoulder_near", "shoulderN", "torso", "uarm_near", +1, -26.0, (-40, 180), "shoulder flexion: arms overhead 170-180"),
    ("shoulder_far", "shoulderF", "torso", "uarm_far", +1, 27.7, (-40, 180), "shoulder flexion"),
    ("elbow_near", "elbowN", "uarm_near", "farm_near", +1, 11.8, (0, 145), "elbow flexion: hand on the back of the head 140-150"),
    ("elbow_far", "elbowF", "uarm_far", "farm_far", +1, 27.2, (0, 145), "elbow flexion"),
    ("wrist_near", "wristN", "farm_near", "hand_near", +1, 0.0, (-50, 50), "wrist"),
    ("wrist_far", "wristF", "farm_far", "hand_far", +1, 0.0, (-50, 50), "wrist"),
    ("neck_base", "neckBase", "torso", "neck", -1, 0.0, (-30, 40), "neck: look up 25-30, bend forward and look down 30-40"),
]
GAP = 0.03            # a joint counts as closed while at most 3 % of its disc is uncovered
SWEEP = 180           # degrees either way
INK = (63, 71, 86)
MARK = (214, 52, 44)  # problem circles
MARK2 = (47, 90, 168) # joints


def load():
    meta = json.loads((ART / "parts.json").read_text())
    lm = {k: np.array(v, float) for k, v in json.loads((ART / "landmarks.json").read_text()).items()}
    for s in ("N", "F"):
        d = lm["wrist" + s] - lm["elbow" + s]
        lm["hand" + s] = lm["wrist" + s] + d / np.linalg.norm(d) * 96.0
    W, H = meta["canvas"]
    parts = {}
    for n in ORDER:
        x0, y0, x1, y1 = meta["parts"][n]["bbox"]
        rgba = np.array(Image.open(ART / f"{n}.png").convert("RGBA"))
        a = np.zeros((H, W), np.float32)
        a[y0:y1, x0:x1] = rgba[..., 3] / 255.0
        parts[n] = {"bbox": [x0, y0, x1, y1], "rgba": rgba, "alpha": a}
    return meta, lm, parts, (W, H)


def erode(mask, k):
    """Chessboard erosion of a boolean mask by k pixels (Pillow's min filter)."""
    im = Image.fromarray((mask * 255).astype(np.uint8))
    for _ in range(k):
        im = im.filter(ImageFilter.MinFilter(3))
    return np.array(im) > 127


def lum(rgba):
    return 0.299 * rgba[..., 0] + 0.587 * rgba[..., 1] + 0.114 * rgba[..., 2]


def chord(mask, p, d):
    """Distances from p to the mask's edge along +d and -d (0 if p is outside the mask)."""
    out = []
    for s in (1, -1):
        r = 0.0
        while True:
            q = p + s * d * (r + 1)
            x, y = int(round(q[0])), int(round(q[1]))
            if not (0 <= y < mask.shape[0] and 0 <= x < mask.shape[1]) or not mask[y, x]:
                break
            r += 1
        out.append(r)
    return out


def inscribed(mask, p, rmax=200):
    """Radius of the largest disc around p inside the mask."""
    x, y = int(round(p[0])), int(round(p[1]))
    if not mask[y, x]:
        return 0.0
    y0, y1, x0, x1 = max(0, y - rmax), y + rmax, max(0, x - rmax), x + rmax
    win = mask[y0:y1, x0:x1]
    ys, xs = np.nonzero(~win)
    if len(xs) == 0:
        return float(rmax)
    return float(np.sqrt(((xs + x0 - p[0]) ** 2 + (ys + y0 - p[1]) ** 2).min()))


def disc(shape, p, r):
    yy, xx = np.ogrid[:shape[0], :shape[1]]
    return (xx - p[0]) ** 2 + (yy - p[1]) ** 2 <= r * r


def measure(work):
    meta, lm, parts, (W, H) = load()
    work.mkdir(parents=True, exist_ok=True)
    report = {"canvas": [W, H], "figureHeight": 1456 - 288, "unit": 240, "parts": {}, "joints": {}, "limbs": {}}
    # Hidden in the drawn pose: under any part drawn later
    cover = np.zeros((H, W), np.float32)
    hidden = {}
    for n in reversed(ORDER):
        hidden[n] = (parts[n]["alpha"] > 0.5) & (cover > 0.5)
        cover = np.maximum(cover, parts[n]["alpha"])
    (work / "tex-hidden").mkdir(exist_ok=True)
    for n in ORDER:
        p = parts[n]
        x0, y0, x1, y1 = p["bbox"]
        op = p["alpha"] > 0.5
        h = hidden[n][y0:y1, x0:x1]
        t = p["rgba"].astype(np.float32)
        t[h, :3] = t[h, :3] * 0.4 + np.array([226, 30, 140]) * 0.6
        Image.fromarray(t.astype(np.uint8)).save(work / "tex-hidden" / f"{n}.png")
        e = {"size": [x1 - x0, y1 - y0], "bbox": [x0, y0, x1, y1], "area": int(op.sum()),
             "hiddenShare": round(float(hidden[n].sum() / max(1, op.sum())), 3)}
        if n in BONES:
            a, b = (lm[k] for k in BONES[n])
            L = float(np.linalg.norm(b - a))
            d = (b - a) / L
            nrm = np.array([-d[1], d[0]])
            ys, xs = np.nonzero(op)
            t_ = (xs - a[0]) * d[0] + (ys - a[1]) * d[1]
            w_ = (xs - a[0]) * nrm[0] + (ys - a[1]) * nrm[1]
            e.update({"bone": list(BONES[n]), "boneLength": round(L, 1), "pastStart": round(float(-t_.min()), 1),
                      "pastEnd": round(float(t_.max() - L), 1), "length": round(float(t_.max() - t_.min()), 1),
                      "width": round(float(w_.max() - w_.min()), 1),
                      "widthAtStart": [round(v, 1) for v in chord(op, a, nrm)], "widthAtEnd": [round(v, 1) for v in chord(op, b, nrm)]})
        report["parts"][n] = e
    # Near and far limbs: joint-to-joint lengths in the drawing
    dist = lambda a, b: round(float(np.linalg.norm(lm[a] - lm[b])), 1)
    report["limbs"] = {
        "thigh": [dist("hip", "kneeN"), dist("hip", "kneeF")], "shin": [dist("kneeN", "ankleN"), dist("kneeF", "ankleF")],
        "upperArm": [dist("shoulderN", "elbowN"), dist("shoulderF", "elbowF")], "forearm": [dist("elbowN", "wristN"), dist("elbowF", "wristF")],
        "shoulderOffset": [round(float(v), 1) for v in lm["shoulderF"] - lm["shoulderN"]],
        "rigThigh": 240.0, "rigShin": round((dist("kneeN", "ankleN") + dist("kneeF", "ankleF")) / 2, 1),
    }
    lb = report["limbs"]
    lb["leg"] = [round(lb["thigh"][0] + lb["shin"][0], 1), round(lb["thigh"][1] + lb["shin"][1], 1)]
    lb["farLegShorter"] = round(1 - lb["leg"][1] / lb["leg"][0], 3)
    lb["thighStretchInRig"] = [round(240.0 / lb["thigh"][0], 3), round(240.0 / lb["thigh"][1], 3)]
    # Joints
    head = np.maximum(parts["face"]["alpha"], parts["hair"]["alpha"])
    for name, piv, pa, ch, sign, drawn, need, note in JOINTS:
        p = lm[piv]
        A = parts[pa]["alpha"] > 0.5
        B = parts[ch]["alpha"] > 0.5
        bn = BONES[ch]
        d = lm[bn[1]] - lm[bn[0]]
        d /= np.linalg.norm(d)
        nrm = np.array([-d[1], d[0]])
        cw = chord(B, p, nrm)
        if min(cw) > 0:
            hw = min(cw)
        else:   # the pivot is outside the child: half its width one half width further along the bone
            ys, xs = np.nonzero(B)
            hw = float(np.ptp((xs - p[0]) * nrm[0] + (ys - p[1]) * nrm[1])) / 4
        if pa != "torso":
            pw = chord(A, p, nrm)
            hw = min(hw, min(pw)) if min(pw) > 0 else hw
        hw = float(hw)
        R = int(hw * 2.5) + 8
        x, y = int(round(p[0])), int(round(p[1]))
        win = (slice(y - R, y + R), slice(x - R, x + R))
        Aw, Bw = parts[pa]["alpha"][win], parts[ch]["alpha"][win]
        c = np.array([R + p[0] - x, R + p[1] - y])
        Dk = disc(Aw.shape, c, hw)
        Bim = Image.fromarray((Bw * 255).astype(np.uint8))
        gaps = {}
        for ang in range(-SWEEP, SWEEP + 1):
            rb = np.array(Bim.rotate(ang, resample=Image.BILINEAR, center=(c[0], c[1]))) / 255.0
            u = np.maximum(Aw, rb) > 0.5
            gaps[ang] = float((Dk & ~u).sum() / Dk.sum())
        lo = 0
        while lo > -SWEEP and gaps[lo - 1] <= GAP:
            lo -= 1
        hi = 0
        while hi < SWEEP and gaps[hi + 1] <= GAP:
            hi += 1
        rng = sorted([drawn + sign * lo, drawn + sign * hi])

        def end_info(mask, rgba, bbox):
            """The part's end at this joint: how much of the joint disc it covers, the largest disc around the pivot inside it,
            and whether its edge there is a dark contour (the outermost pixel ring against the paint 4-8 px inside)."""
            cov = float((mask & disc(mask.shape, p, hw)).sum() / disc(mask.shape, p, hw).sum())
            x0, y0, x1, y1 = bbox
            m = mask[y0:y1, x0:x1]
            near = disc(m.shape, p - np.array([x0, y0]), max(hw, 20) * 1.8)
            rim = m & ~erode(m, 1) & near
            inner = erode(m, 4) & ~erode(m, 8) & near
            L = lum(rgba.astype(np.float32))
            ratio = float(np.median(L[rim]) / max(1.0, np.median(L[inner]))) if rim.sum() > 12 and inner.sum() > 12 else None
            return {"inscribedRadius": round(inscribed(mask, p), 1), "discCover": round(cov, 3),
                    "contour": None if ratio is None else bool(ratio < 0.8), "rimDarkness": None if ratio is None else round(ratio, 2)}

        top = pa if ORDER.index(pa) > ORDER.index(ch) else ch
        pe = end_info(A, parts[pa]["rgba"], parts[pa]["bbox"])
        ce = end_info(B, parts[ch]["rgba"], parts[ch]["bbox"])
        report["joints"][name] = {
            "pivot": piv, "at": [round(float(v), 1) for v in p], "parent": pa, "child": ch, "onTop": top, "halfWidth": round(hw, 1),
            "pivotInsideChild": bool(B[int(round(p[1])), int(round(p[0]))]),
            "parentEnd": pe, "childEnd": ce,
            "drawnAngle": drawn, "rigidRange": [round(v, 1) for v in rng], "needed": list(need), "note": note,
            "covers": bool(rng[0] <= need[0] and rng[1] >= need[1]),
            "gapAt": {str(k): round(gaps[k], 3) for k in range(-SWEEP, SWEEP + 1, 15)},
        }
    (work / "parts-audit.json").write_text(json.dumps(report, indent=1) + "\n")
    return report


def summary(report):
    print("part          size       area   hidden  bone   past start/end  width  width at start | end")
    for n, e in report["parts"].items():
        s = f"{n:13s} {e['size'][0]:4d}x{e['size'][1]:<4d} {e['area']:7d}  {100 * e['hiddenShare']:5.1f}%"
        if "bone" in e:
            s += f"  {e['boneLength']:5.0f}  {e['pastStart']:6.0f} / {e['pastEnd']:<6.0f}  {e['width']:5.0f}  {e['widthAtStart']} | {e['widthAtEnd']}"
        print(s)
    print(json.dumps(report["limbs"]))
    print("joint          hw  on top     | parent: r_in cover rim  | child: r_in cover rim  | rigid range     needed     ok")
    for n, j in report["joints"].items():
        pe, ce = j["parentEnd"], j["childEnd"]
        f = lambda e: f"{e['inscribedRadius']:5.0f} {e['discCover']:5.2f} {str(e['rimDarkness']):4s}"
        print(f"{n:13s} {j['halfWidth']:4.0f}  {j['onTop']:10s} | {f(pe)} | {f(ce)} |"
              f" {str(j['rigidRange']):15s} {str(j['needed']):10s} {j['covers']}{'' if j['pivotInsideChild'] else '  pivot outside the child'}")


# ---------- Evidence images (docs/ui-artist/parts-v2/) ----------
PAPER = (247, 244, 238)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(size):
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default(size)


def on_paper(im):
    bg = Image.new("RGBA", im.size, PAPER + (255,))
    bg.alpha_composite(im)
    return bg


def badge(d, xy, n, color=MARK, r=19):
    x, y = xy
    d.ellipse([x - r, y - r, x + r, y + r], fill=color + (255,), outline=(255, 255, 255, 255), width=3)
    d.text((x, y + 1), str(n), fill=(255, 255, 255, 255), font=font(int(r * 1.2)), anchor="mm")


def ring(d, c, rx, ry, n=None, color=MARK, at=-45):
    x, y = c
    d.ellipse([x - rx, y - ry, x + rx, y + ry], outline=color + (255,), width=5)
    if n is not None:
        t = math.radians(at)
        badge(d, (x + rx * math.cos(t), y + ry * math.sin(t)), n, color)


def dashed_circle(d, c, r, color=MARK2, width=3, seg=9):
    n = max(12, int(2 * math.pi * r / seg)) // 2 * 2
    for k in range(0, n, 2):
        d.arc([c[0] - r, c[1] - r, c[0] + r, c[1] + r], 360 * k / n, 360 * (k + 1) / n, fill=color + (255,), width=width)


def letter(d, xy, s):
    d.text(xy, s, fill=INK + (255,), font=font(34), anchor="lt")


def row(panels, gap=30, pad=30):
    """Panels side by side, bottoms aligned, on paper."""
    W = sum(p.width for p in panels) + gap * (len(panels) - 1) + 2 * pad
    H = max(p.height for p in panels) + 2 * pad
    out = Image.new("RGBA", (W, H), PAPER + (255,))
    x = pad
    for p in panels:
        out.alpha_composite(p, (x, H - pad - p.height))
        x += p.width + gap
    return out


def save(im, name, width=None):
    OUT.mkdir(parents=True, exist_ok=True)
    if width and im.width > width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    im.convert("RGB").save(OUT / name, quality=84, optimize=True, progressive=True)
    print(f"{OUT / name}  {im.width}x{im.height}  {(OUT / name).stat().st_size // 1024} KB")


def pose_panel(work, sub, name, rings, scale=0.7, tag=None):
    """One pose from tools/pose_extremes.js on paper, with numbered rings: (joint or [x, y], dx, dy, rx, ry, number[, badge angle])."""
    P = json.loads((work / "poses" / "poses.json").read_text())["poses"][name]
    im = on_paper(Image.open(work / sub / f"{name}-mesh.png").convert("RGBA"))
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    for r in rings:
        j, dx, dy, rx, ry, n = r[:6]
        c = P["joints"][j] if isinstance(j, str) else j
        ring(d, ((c[0] + dx) * scale, (c[1] + dy) * scale), rx * scale, ry * scale, n, at=r[6] if len(r) > 6 else -45)
    if tag:
        letter(d, (12, 10), tag)
    return im


def straighten(out, parts, lm, chain, top, scale):
    """Draw a limb onto `out` with every bone turned to point straight down, joint on joint, from `top` (output px).
    chain: [(bone start, bone end, [parts that follow this bone, back to front])]. Returns the joints' output points."""
    q = np.array(top, float)
    pts = [tuple(q)]
    layers = {}
    for a, b, names in chain:
        A, B = lm[a], lm[b]
        dl = math.pi / 2 - math.atan2(B[1] - A[1], B[0] - A[0])
        cs, sn = math.cos(dl), math.sin(dl)
        for n in names:
            x0, y0, _, _ = parts[n]["bbox"]
            # output o -> input i = A + R(-dl) (o - q) / scale, less the part image's offset
            m = (cs / scale, sn / scale, A[0] - x0 - (cs * q[0] + sn * q[1]) / scale,
                 -sn / scale, cs / scale, A[1] - y0 - (-sn * q[0] + cs * q[1]) / scale)
            layers[n] = Image.fromarray(parts[n]["rgba"]).transform(out.size, Image.AFFINE, m, resample=Image.BILINEAR)
        q = q + np.array([0, float(np.linalg.norm(B - A)) * scale])
        pts.append(tuple(q))
    for n in ORDER:
        if n in layers:
            out.alpha_composite(layers[n])
    return pts


def pivots_v2(lm):
    """The pivots of the step 2 delivery, numbered as in the brief, at their first-PSD positions, and where the ones that move go:
    the far shoulder onto the rig's shared shoulder point, the far elbow, wrist, knee and ankle where the far limbs reach with the
    near limbs' lengths (same angles), and the new waist where the rig splits the torso (47 % of hip to neck base)."""
    unit = lambda v: v / np.linalg.norm(v)
    # lab/rig.js: far shoulder = near shoulder - 0.04 units along the chest frame's e2 = (-e1.y, e1.x), y up, e1 = the chest's
    # up direction; in PSD pixels (y down) that is (+9.6 e1.y, +9.6 e1.x)
    e1 = unit(lm["neckBase"] - lm["hip"]) * np.array([1, -1])
    sh = lm["shoulderN"] + 0.04 * 240 * np.array([e1[1], e1[0]])
    new = {"shoulderF": sh}
    L = lambda a, b: float(np.linalg.norm(lm[b] - lm[a]))
    new["elbowF"] = sh + unit(lm["elbowF"] - lm["shoulderF"]) * L("shoulderN", "elbowN")
    new["wristF"] = new["elbowF"] + unit(lm["wristF"] - lm["elbowF"]) * L("elbowN", "wristN")
    new["kneeF"] = lm["hip"] + unit(lm["kneeF"] - lm["hip"]) * L("hip", "kneeN")
    new["ankleF"] = new["kneeF"] + unit(lm["ankleF"] - lm["kneeF"]) * L("kneeN", "ankleN")
    waist = lm["hip"] + 0.47 * (lm["neckBase"] - lm["hip"])
    return [(1, "head_base", lm["headBase"], None), (2, "neck_base", lm["neckBase"], None), (3, "shoulder_near", lm["shoulderN"], None),
            (4, "elbow_near", lm["elbowN"], None), (5, "wrist_near", lm["wristN"], None), (6, "shoulder_far", lm["shoulderF"], new["shoulderF"]),
            (7, "elbow_far", lm["elbowF"], new["elbowF"]), (8, "wrist_far", lm["wristF"], new["wristF"]), (9, "waist", None, waist),
            (10, "hip", lm["hip"], None), (11, "knee_near", lm["kneeN"], None), (12, "ankle_near", lm["ankleN"], None),
            (13, "knee_far", lm["kneeF"], new["kneeF"]), (14, "ankle_far", lm["ankleF"], new["ankleF"]), (15, "scarf_knot", lm["scarfKnot"], None)]


def figures(work):
    meta, lm, parts, (W, H) = load()
    J = json.loads((work / "parts-audit.json").read_text())["joints"]

    # 0. The pivots to mark: blue as in the first PSD; red: moves (ring = now, dot = where it goes with the near limbs' lengths);
    # green: new (the waist)
    comp = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for n in ORDER:
        comp.alpha_composite(Image.fromarray(parts[n]["rgba"]), tuple(parts[n]["bbox"][:2]))
    x0, y0, x1, y1 = 470, 250, 1290, 1490
    S0 = 0.85
    im = on_paper(comp.crop((x0, y0, x1, y1)))
    im = im.resize((round(im.width * S0), round(im.height * S0)), Image.LANCZOS)
    veil = Image.new("RGBA", im.size, PAPER + (110,))
    im.alpha_composite(veil)
    d = ImageDraw.Draw(im)
    P = lambda q: ((q[0] - x0) * S0, (q[1] - y0) * S0)
    side = {1: (24, -22), 2: (-30, -6), 3: (-30, 20), 4: (-30, 0), 5: (-30, 0), 6: (32, -6), 7: (30, 0), 8: (30, 6), 9: (30, 0),
            10: (-30, 0), 11: (30, 0), 12: (30, -10), 13: (-30, 0), 14: (-26, -24), 15: (-34, -16)}
    for n, name, now, to in pivots_v2(lm):
        if now is not None and to is not None:
            a, b = P(now), P(to)
            d.ellipse([a[0] - 11, a[1] - 11, a[0] + 11, a[1] + 11], outline=MARK + (255,), width=4)
            d.line([a, b], fill=MARK + (255,), width=4)
            d.ellipse([b[0] - 8, b[1] - 8, b[0] + 8, b[1] + 8], fill=MARK + (255,))
            at, col = b, MARK
        elif now is None:
            at, col = P(to), (46, 140, 87)
            d.ellipse([at[0] - 9, at[1] - 9, at[0] + 9, at[1] + 9], fill=col + (255,))
        else:
            at, col = P(now), MARK2
            d.ellipse([at[0] - 8, at[1] - 8, at[0] + 8, at[1] + 8], fill=col + (255,))
        ox, oy = side[n]
        badge(d, (at[0] + ox, at[1] + oy), n, col, r=15)
    save(im, "00-pivots.jpg", 900)

    # 1. The limb parts one by one: where each turns (blue dot), the joint disc its round end should fill (dashed circle, the limb's
    # half width at that joint), ① the far thigh's top that does not reach round its pivot, ② covered ends drawn with a contour
    tiles = [("thigh_near", [("hip", "hip_near"), ("kneeN", "knee_near")]), ("shin_near", [("kneeN", "knee_near"), ("ankleN", "ankle_near")]),
             ("thigh_far", [("hip", "hip_far"), ("kneeF", "knee_far")]), ("shin_far", [("kneeF", "knee_far"), ("ankleF", "ankle_far")]),
             ("uarm_near", [("shoulderN", "shoulder_near"), ("elbowN", "elbow_near")]), ("farm_near", [("elbowN", "elbow_near"), ("wristN", "wrist_near")]),
             ("hand_near", [("wristN", "wrist_near")]), ("uarm_far", [("shoulderF", "shoulder_far"), ("elbowF", "elbow_far")]),
             ("farm_far", [("elbowF", "elbow_far"), ("wristF", "wrist_far")]), ("hand_far", [("wristF", "wrist_far")]),
             ("neck", [("neckBase", "neck_base")])]
    covered = {}
    for j in J.values():
        under = j["child"] if j["onTop"] == j["parent"] else j["parent"]
        end = j["childEnd"] if under == j["child"] else j["parentEnd"]
        if end["contour"]:
            covered.setdefault(under, set()).add(j["pivot"])
    S, pad = 0.8, 64
    cells = []
    for n, pivs in tiles:
        x0, y0, x1, y1 = parts[n]["bbox"]
        im = Image.new("RGBA", (round((x1 - x0) * S) + 2 * pad, round((y1 - y0) * S) + 2 * pad), PAPER + (255,))
        im.alpha_composite(Image.fromarray(parts[n]["rgba"]).resize((round((x1 - x0) * S), round((y1 - y0) * S)), Image.LANCZOS), (pad, pad))
        d = ImageDraw.Draw(im)
        for pv, jn in pivs:
            c = ((lm[pv][0] - x0) * S + pad, (lm[pv][1] - y0) * S + pad)
            dashed_circle(d, c, J[jn]["halfWidth"] * S)
            d.ellipse([c[0] - 6, c[1] - 6, c[0] + 6, c[1] + 6], fill=MARK2 + (255,))
            if n == "thigh_far" and pv == "hip":
                ring(d, c, 54, 42, 1, at=-150)
            elif pv in covered.get(n, ()):
                r_ = J[jn]["halfWidth"] * S + 12
                ring(d, c, r_, r_, 2, at=-140)
        d.text((im.width / 2, im.height - 14), n, fill=INK + (255,), font=font(20), anchor="mb")
        cells.append(im)
    lines, cur = [], []
    for c in cells:
        if cur and sum(x.width for x in cur) + c.width > 1500:
            lines.append(cur); cur = []
        cur.append(c)
    lines.append(cur)
    strips = [row(l, gap=0, pad=0) for l in lines]
    sheet = Image.new("RGBA", (max(s_.width for s_ in strips) + 40, sum(s_.height for s_ in strips) + 40), PAPER + (255,))
    y = 20
    for s_ in strips:
        sheet.alpha_composite(s_, (20, y)); y += s_.height
    save(sheet, "01-parts-pivots.jpg", 1400)

    # 2. Near and far limbs straightened side by side: A legs, B arms (near left, far right); joint-to-joint lengths in PSD px
    S2 = 0.8
    out = Image.new("RGBA", (1400, 660), PAPER + (255,))
    d = ImageDraw.Draw(out)
    limbs = [
        (220, [("hip", "kneeN", ["thigh_near"]), ("kneeN", "ankleN", ["shin_near", "shoe_near"])], False),
        (470, [("hip", "kneeF", ["thigh_far"]), ("kneeF", "ankleF", ["shin_far", "shoe_far"])], True),
        (850, [("shoulderN", "elbowN", ["uarm_near"]), ("elbowN", "wristN", ["farm_near", "hand_near"])], False),
        (1160, [("shoulderF", "elbowF", ["uarm_far"]), ("elbowF", "wristF", ["farm_far", "hand_far"])], True),
    ]
    for x, chain, far in limbs:
        pts = straighten(out, parts, lm, chain, (x, 70), S2)
        for px, py in pts:
            d.line([px - 100, py, px + 100, py], fill=MARK2 + (255,), width=2)
            d.ellipse([px - 7, py - 7, px + 7, py + 7], fill=MARK2 + (255,))
        lens = [float(np.linalg.norm(lm[b] - lm[a])) for a, b, _ in chain]
        for i, L in enumerate(lens):
            d.text((x + 108, (pts[i][1] + pts[i + 1][1]) / 2), f"{L:.0f}", fill=INK + (255,), font=font(26), anchor="lm")
        d.text((x, 645), f"{sum(lens):.0f} px", fill=(MARK if far else INK) + (255,), font=font(30), anchor="mb")
    letter(d, (30, 16), "A"); letter(d, (690, 16), "B")
    save(out, "02-near-far-lengths.jpg", 1400)

    # 3. Sitting and standing up
    a = pose_panel(work, "poses", "seated", [("hip", 95, -45, 90, 75, 1, -60), ("hip", -25, 45, 75, 70, 2, 200), ("knee0", 0, 0, 70, 70, 3, -30)], tag="A")
    b = pose_panel(work, "poses", "seatOff", [("spineMid", -10, 10, 175, 215, 4, -40), ("hip", 40, 50, 125, 70, 5, 160)], tag="B")
    save(row([a, b]), "03-sit-and-stand.jpg", 1400)

    # 4. Arms over the head; B: the same with the areas hidden in the drawing tinted
    a = pose_panel(work, "poses", "armsUp", [("shoulder0", 30, 60, 85, 95, 1, -20), ("hand0", 0, 0, 60, 70, 2, -40), ("hip", -10, 40, 150, 60, 3, -20),
                                                ("hand1", 10, 0, 55, 60, 5, 20)], tag="A")
    b = pose_panel(work, "poses-hidden", "armsUp", [("spineMid", -25, -60, 105, 230, 4, -60)], tag="B")
    save(row([a, b]), "04-arms-up.jpg", 1400)

    # 5. A hand on the head: A the near hand, B the far hand
    a = pose_panel(work, "poses", "scratch", [("elbow0", -50, 50, 110, 110, 1, -30), ("hand0", -10, -20, 70, 70, 2, 200)], tag="A")
    b = pose_panel(work, "poses", "scratchFar", [("hand1", 0, -20, 70, 75, 3, 200)], tag="B")
    save(row([a, b]), "05-hand-at-head.jpg", 1400)

    # 6. Bending forward and arching back
    a = pose_panel(work, "poses", "bendForward", [("spineMid", 30, -40, 190, 150, 1, -110), ("hip", -20, 30, 85, 80, 2, 200), ("neck", 30, 0, 90, 80, 3, -40)], tag="A")
    b = pose_panel(work, "poses", "archBack", [("spineMid", 30, 0, 140, 230, 4, -40)], tag="B")
    save(row([a, b]), "06-bend.jpg", 1400)

    # 7. What the drawing hides (tinted), and where the new poses show it
    ps = [pose_panel(work, "poses-hidden", n, [], tag=t) for n, t in (("drawn", "A"), ("seated", "B"), ("seatOff", "C"), ("scratch", "D"), ("bendForward", "E"))]
    save(row(ps, gap=10), "07-hidden-areas.jpg", 1400)

    # 8. The hand and face pieces there are today: one of each
    S8 = 1.6
    cells = [on_paper(Image.fromarray(parts[n]["rgba"]).resize((round(parts[n]["rgba"].shape[1] * S8), round(parts[n]["rgba"].shape[0] * S8)), Image.LANCZOS))
             for n in ("hand_near", "hand_far")]
    head = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for n in ("face", "eye_hi", "features", "hair"):
        head.alpha_composite(Image.fromarray(parts[n]["rgba"]), tuple(parts[n]["bbox"][:2]))
    head = head.crop((805, 275, 1085, 540))
    cells.append(on_paper(head.resize((round(head.width * S8 * 0.8), round(head.height * S8 * 0.8)), Image.LANCZOS)))
    save(row(cells, gap=40), "08-hands-face-now.jpg", 1100)


if __name__ == "__main__":
    cmd, work = sys.argv[1], Path(sys.argv[2])
    if cmd == "measure":
        summary(measure(work))
    elif cmd == "figures":
        figures(work)
    else:
        sys.exit(__doc__)
