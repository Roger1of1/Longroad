#!/usr/bin/env python3
"""Cut the illustrator's layered art into the rig's parts, by layer name (docs/ui-artist/parts-v2-spec.md, sections 3, 7 and 8).

    /usr/bin/python3 examples/character-parts-lab/tools/extract_psd.py longroad-body.psd [longroad-hands.psd ...] [--out DIR] [--check]
    /usr/bin/python3 examples/character-parts-lab/tools/extract_psd.py --v1 first.psd     # the first PSD (unnamed layers, by index),
                                                                                          # into art/original/ (then tools/joint_lines.py)
    /usr/bin/python3 examples/character-parts-lab/tools/extract_psd.py figure.psd --map layers.json --landmarks landmarks.json --check

Inputs: one or more PSDs on the same canvas, or a folder of PNGs (one per layer, each the whole canvas, named `<layer>.png`; a
`landmarks.json` there may stand in for the `pivots` layer). Layers are matched by name, `slot` or `slot.attachment` in lowercase
ASCII (`hand_near.open`); a group named like a part is that part, its visible children composited; other groups are folders; hidden
layers count; other names (Procreate's "图层 3", sketches, references) are skipped and listed. The `pivots` layer's dots become the
skeleton's landmarks; the points the rig needs that are not dots (heel, toe, scarf tip, crown, eye, hair pivot, tuft roots) are
carried over from the first PSD by each part's box. `--check` validates (section 7) without writing.

A PSD whose layers are not named as parts (a Procreate export: "图层 86", "从选区", "新建组") takes a layer map instead (`--map`, format
`longroad-layer-map`; docs/handoffs/characters.md, "An unnamed Procreate export"): every pixel layer by its index in the file's
descendants order (groups counted, as `psd_read.py` lists them), with its name as a check, and what it is (`slot`,
`slot.attachment`, `torso`, `features`, `eye_hi`, `extra:<name>` for an image kept beside the parts, `skip`, or `group` for a
group; `split` lists several of these with clip boxes when one layer holds two parts). Layers mapped to
one key are composited back to front; a `clip` box [x0, y0, x1, y1] keeps only that part of a layer (one layer holding two parts).
Such a file has no `pivots` layer: `--landmarks` gives the skeleton's landmarks (a JSON object, canvas px; keys starting with `_`
are comments), as a folder's landmarks.json does.

Writes `<out>/<layer>.png` (cropped to its pixels), `<out>/parts.json` version 2 ({version, canvas, images: {key: {bbox}}, slots:
{slot: {default, attachments}}}) and `<out>/landmarks.json`. `tools/character.py add` runs this for a new body and then fills in
stand-ins (`tools/make_standins.py`). Reads PSDs with `tools/psd_read.py` (standard library and NumPy; no psd-tools). Build-time
only, never shipped.
"""
import argparse
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import psd_read  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"
CANVAS = (2571, 1668)
NAME = re.compile(r"^([a-z][a-z0-9_]*)(\.([a-z][a-z0-9_]*))?$")
U = 240

# The step 2 slots, back to front (lab/rig.js RIG_SLOTS; tools/test_character.py checks the two agree): attachments (default first),
# the delivery batch, and whether a body needs it to be animated at all. Slots the rig can stand in for (make_standins.py) are not
# required: chest and pelvis (from a `torso`), the shoulder cap, the hand, eye and mouth attachments (copies of the default). The
# far arm (`uarm_far`, `farm_far`, `hand_far`) may be left out when the near one is drawn: a side view hides it behind the body,
# and the stand-ins copy the near arm to the far side, darker. `skirt` (optional): the part of a long coat or a dress below the
# hips, which follows both thighs (lab/rig.js `skirtMesh`); the stand-ins cut it from a `torso` that reaches below the knees.
SLOTS = [
    ("hand_far", ["relaxed", "open", "fist"], "1B", True), ("farm_far", [], "1A", True), ("uarm_far", [], "1A", True),
    ("shin_far", [], "1A", True), ("thigh_far", [], "1A", True), ("shoe_far", [], "fix", True), ("toe_far", [], "1C", False),
    ("shin_near", [], "fix", True), ("thigh_near", [], "fix", True), ("shoe_near", [], "fix", True), ("toe_near", [], "1C", False),
    ("neck", [], "fix", True), ("skirt", [], "P3", False), ("pelvis", [], "1A", True), ("chest", [], "1A", True),
    ("cup", [], "P2", False), ("book", ["open", "closed"], "P2", False), ("cane", [], "P3", False),
    ("hand_near", ["relaxed", "open", "fist", "scratch", "hold", "palm_up"], "1B", True),
    ("uarm_near", [], "fix", True), ("shoulder_near", [], "1B", False), ("farm_near", [], "fix", True),
    ("face", [], "fix", True), ("eye", ["open", "half", "closed", "up", "smile"], "1B", True),
    ("mouth", ["smile", "yawn", "content"], "1B", True),
    ("hair_tuft_back", [], "P2", False), ("hair", [], "keep", True), ("hair_tuft_front", [], "P2", False),
    ("scarf_tail", ["blown", "hang"], "keep", False), ("scarf_collar", [], "keep", False),
]
SLOT = {s[0]: {"attachments": s[1], "batch": s[2], "required": s[3]} for s in SLOTS}
# The first PSD's layers, which a delivery may still use: the whole sweater (stand-ins split it into chest and pelvis), and the eye,
# brow and mouth in one layer with the eye white (stand-ins split them into eye.* and mouth.*)
V1_NAMES = {"torso": "chest and pelvis", "features": "eye and mouth", "eye_hi": "the eye white"}
# The far arm's slots and the near ones the stand-ins copy them from (a side view that hides the far arm)
FAR_ARM = {"uarm_far": "uarm_near", "farm_far": "farm_near", "hand_far": "hand_near"}
# Display P3 (D65, Procreate's default profile) to sRGB, on linear light: the P3 primaries to XYZ, then XYZ to the sRGB primaries;
# both spaces use the sRGB transfer curve. The first PSD's parts (art/) are sRGB, and the app draws the parts' PNGs as sRGB.
P3_TO_XYZ = np.array([[0.4865709, 0.2656677, 0.1982173], [0.2289746, 0.6917385, 0.0792869], [0.0, 0.0451134, 1.0439444]])
XYZ_TO_SRGB = np.array([[3.2404542, -1.5371385, -0.4985314], [-0.9692660, 1.8760108, 0.0415560], [0.0556434, -0.2040259, 1.0572252]])
P3_TO_SRGB = XYZ_TO_SRGB @ P3_TO_XYZ
# The pivot dots (spec section 3; numbered as in docs/ui-artist/parts-v2/00-pivots.jpg) and the landmarks they become. Optional:
# the toe split's balls and the hair tufts' roots.
PIVOTS = [("head_base", "headBase"), ("neck_base", "neckBase"), ("shoulder_near", "shoulderN"), ("elbow_near", "elbowN"),
          ("wrist_near", "wristN"), ("shoulder_far", "shoulderF"), ("elbow_far", "elbowF"), ("wrist_far", "wristF"),
          ("waist", "waist"), ("hip", "hip"), ("knee_near", "kneeN"), ("ankle_near", "ankleN"), ("knee_far", "kneeF"),
          ("ankle_far", "ankleF"), ("scarf_knot", "scarfKnot")]
OPTIONAL_PIVOTS = [("ball_near", "ballN"), ("ball_far", "ballF"), ("tuft_back", "tuftBack"), ("tuft_front", "tuftFront")]
# Landmarks the rig needs that are not dots: carried over from the first PSD by the box of the layer they sit on (the same pose,
# so the same place in the part). eye: the pupil, in the eye layer (or features); crown: the hair's top.
# Each: the layers to read it from, (this body's key, the first PSD's key), the first that both have.
_SHOE = lambda s: [(f"shoe_{s}", f"shoe_{s}")]
CARRIED = {"heelN": _SHOE("near"), "toeN": _SHOE("near"), "heelF": _SHOE("far"), "toeF": _SHOE("far"),
           "scarfTip": [("scarf_tail.blown", "scarf_tail")], "hairPivot": [("hair", "hair")], "tuftBack": [("hair", "hair")],
           "tuftFront": [("hair", "hair")], "eye": [("eye.open", "eye.open"), ("features", "features")], "crown": [("hair", "hair")]}
REF_EXTRA = {"hairPivot": [940, 330], "tuftBack": [850, 372], "tuftFront": [1030, 330], "eye": [1000, 441]}   # lab/rig.js fallbacks
# Joint ends (spec section 3, "Joint ends"): a part's end reaching past a pivot, at least this far (PSD px on the first PSD's scale),
# measured along the bone away from the part: (part, pivot, the landmark the part runs towards, minimum)
JOINT_ENDS = [("thigh_near", "hip", "kneeN", 80), ("thigh_far", "hip", "kneeF", 80), ("uarm_near", "shoulderN", "elbowN", 60),
              ("uarm_far", "shoulderF", "elbowF", 60), ("chest", "waist", "neckBase", 70), ("pelvis", "waist", "hip", 70),
              ("uarm_near", "elbowN", "shoulderN", 55), ("farm_near", "elbowN", "wristN", 55), ("uarm_far", "elbowF", "shoulderF", 55),
              ("farm_far", "elbowF", "wristF", 55), ("thigh_near", "kneeN", "hip", 45), ("shin_near", "kneeN", "ankleN", 45),
              ("thigh_far", "kneeF", "hip", 45), ("shin_far", "kneeF", "ankleF", 45), ("hand_near", "wristN", "elbowN", 35),
              ("hand_far", "wristF", "elbowF", 35), ("neck", "neckBase", "headBase", 30), ("neck", "headBase", "neckBase", 30),
              ("shin_near", "ankleN", "kneeN", 25), ("shin_far", "ankleF", "kneeF", 25)]
# The first PSD's layer indices (descendants order) for --v1: its layers are unnamed ("图层 24" ...)
V1_INDEX = {15: "neck", 16: "shin_far", 17: "thigh_far", 18: "shin_near", 19: "thigh_near", 20: "shoe_near", 21: "shoe_far",
            22: "hand_near", 23: "hand_far", 24: "uarm_far", 25: "farm_far", 26: "torso", 27: "uarm_near", 28: "farm_near",
            30: "face", 31: "eye_hi", 32: "features", 33: "hair", 34: "scarf_tail", 35: "scarf_collar"}


class Report:
    """What an extraction found: errors stop it, warnings and notes are listed."""

    def __init__(self):
        self.errors, self.warnings, self.notes = [], [], []

    def lines(self):
        return [f"error: {e}" for e in self.errors] + [f"warning: {w}" for w in self.warnings] + [f"note: {n}" for n in self.notes]


# ---------- Reading a delivery ----------

def crop(rgba, box):
    """Crop an RGBA array placed at box to its pixels (alpha > 0); returns (rgba, box) or (None, None) when empty."""
    if rgba is None or not rgba.size:
        return None, None
    ys, xs = np.nonzero(rgba[..., 3] > 0)
    if not len(xs):
        return None, None
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    return rgba[y0:y1, x0:x1].copy(), [box[0] + x0, box[1] + y0, box[0] + x1, box[1] + y1]


def p3_to_srgb(rgba):
    """An image's colours from Display P3 numbers to sRGB numbers (alpha kept; colours outside sRGB clipped). The illustrator's
    Procreate exports carry a Display P3 profile, and read as sRGB their colours look a little duller than she painted them: the
    男生 group of her 11 November 2026 file, the first PSD's painting in P3, matches the parts in art/ to one level after this."""
    c = rgba[..., :3].astype(np.float64) / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    out = np.clip(lin @ P3_TO_SRGB.T, 0.0, 1.0)
    enc = np.where(out <= 0.0031308, out * 12.92, 1.055 * out ** (1 / 2.4) - 0.055)
    res = rgba.copy()
    res[..., :3] = np.round(enc * 255.0).astype(np.uint8)
    return res


def halve(rgba, box):
    """A layer from a canvas drawn at twice the size, at half size (2 x 2 premultiplied average)."""
    x0, y0 = box[0] // 2 * 2, box[1] // 2 * 2
    pad = np.zeros((rgba.shape[0] + 2, rgba.shape[1] + 2, 4), np.float64)
    oy, ox = box[1] - y0, box[0] - x0
    f = rgba.astype(np.float64) / 255.0
    f[..., :3] *= f[..., 3:4]
    pad[oy:oy + rgba.shape[0], ox:ox + rgba.shape[1]] = f
    h, w = pad.shape[0] // 2 * 2, pad.shape[1] // 2 * 2
    q = pad[:h, :w].reshape(h // 2, 2, w // 2, 2, 4).mean(axis=(1, 3))
    al = q[..., 3:4]
    rgb = np.where(al > 0, q[..., :3] / np.maximum(al, 1e-12), 0)
    out = np.round(np.clip(np.concatenate([rgb, al], axis=2), 0, 1) * 255).astype(np.uint8)
    return crop(out, [x0 // 2, y0 // 2, x0 // 2 + w // 2, y0 // 2 + h // 2])


MAP_KEYS = {"torso", "features", "eye_hi"}


def read_map(path):
    """A layer map (format longroad-layer-map): {index: {name, to, clip?, note?}}, the indices as ints."""
    m = json.loads(Path(path).read_text())
    if m.get("format") != "longroad-layer-map":
        raise SystemExit(f"{path}: not a layer map (format longroad-layer-map)")
    return {int(k): v for k, v in m["layers"].items()}


def mapped_layers(psd, p, layer_map, rep):
    """The layers of an unnamed PSD named by its layer map: [(key, rgba, box, hidden)], each key's layers composited back to front
    (hidden ones too: the map chose them)."""
    import copy
    by_key, listed = {}, set()
    for i, l in enumerate(psd.descendants()):
        e = layer_map.get(i)
        if e is None:
            if l.kind == "pixel":
                rep.errors.append(f"{p.name}: layer {i} '{l.path}' is not in the layer map (map it, or map it to 'skip')")
            continue
        listed.add(i)
        if e.get("name") is not None and e["name"] != l.name:
            rep.errors.append(f"{p.name}: layer {i} is '{l.name}', the map says '{e['name']}': another file or another layer order")
            continue
        for piece in e.get("split", [e]):   # `split`: one layer holding several parts, each kept by its clip box
            to = piece["to"]
            if to == "skip" or l.kind == "group" and to == "group":
                continue
            m = NAME.match(to)
            if not ((to.startswith("extra:") and NAME.match(to[6:])) or (m and (m.group(1) in SLOT or to in MAP_KEYS))):
                rep.errors.append(f"{p.name}: layer {i} maps to '{to}': not a slot, slot.attachment, torso, features, eye_hi, extra:<name> or skip")
                continue
            part = l
            if "clip" in piece:
                x0, y0, x1, y1 = piece["clip"]
                part = copy.copy(l)
                w, h = l.right - l.left, l.bottom - l.top
                al = l.channels.get(-1, np.full((h, w), 255, np.uint8)).copy()
                yy, xx = np.mgrid[l.top:l.bottom, l.left:l.right]
                al[~((xx >= x0) & (xx < x1) & (yy >= y0) & (yy < y1))] = 0
                part.channels = {**l.channels, -1: al}
            by_key.setdefault(to, []).append(part)
    for i in sorted(set(layer_map) - listed):
        rep.errors.append(f"{p.name}: the map lists layer {i}, which the file does not have")
    found = []
    for key, ls in by_key.items():
        rgba, box = psd_read.composite_layers(ls, include_hidden=True)
        found.append((key, rgba, list(box) if box is not None else [0, 0, 0, 0], False))
    return found


def read_inputs(paths, rep, layer_map=None):
    """The named layers of the inputs: {name: {rgba, box, hidden, source}}, the canvas size, and landmarks.json if a folder has one.
    With a layer map (an unnamed PSD) the PSD's layers are named by the map instead of their own names."""
    layers, canvas, given_landmarks = {}, None, None
    for p in map(Path, paths):
        found = []   # (name, rgba, box, hidden)
        p3 = False   # a PSD with a Display P3 profile: its colours are converted to sRGB (`pick`)
        if p.is_dir():
            for png in sorted(p.glob("*.png")):
                im = np.asarray(Image.open(png).convert("RGBA"))
                size = (im.shape[1], im.shape[0])
                canvas = canvas or size
                if size != canvas:
                    rep.errors.append(f"{png.name}: {size[0]} x {size[1]}, not the canvas {canvas[0]} x {canvas[1]}")
                    continue
                found.append((png.stem, im, [0, 0, size[0], size[1]], False))
            lm = p / "landmarks.json"
            if lm.exists():
                given_landmarks = json.loads(lm.read_text())
        else:
            psd = psd_read.read_psd(p)
            p3 = bool(psd.icc_name and "P3" in psd.icc_name)
            if p3:
                rep.notes.append(f"{p.name}: colour profile {psd.icc_name}: colours converted to sRGB (the first PSD's and the app's)")
            size = (psd.width, psd.height)
            canvas = canvas or size
            if size != canvas:
                rep.errors.append(f"{p.name}: canvas {size[0]} x {size[1]}, not {canvas[0]} x {canvas[1]} like the first file")
                continue

            def walk(group):
                for l in group:
                    m = NAME.match(l.name)
                    known = m and (m.group(1) in SLOT or m.group(1) in V1_NAMES or l.name == "pivots")
                    if l.kind == "group" and not known:
                        if not l.visible:
                            rep.notes.append(f"{p.name}: hidden folder '{l.path}' read as well (hidden layers count)")
                        walk(l.children)
                        continue
                    if l.kind == "group":
                        rgba, box = l.composite()
                    else:
                        rgba, box = l.rgba(), list(l.box)
                    for w in l.warnings:
                        rep.warnings.append(f"{p.name}: '{l.path}': {w}")
                    found.append((l.name, rgba, box, not l.visible))
            if layer_map is None:
                walk(psd.layers)
            else:
                found = mapped_layers(psd, p, layer_map, rep)
                rep.notes.append(f"{p.name}: layers named by the layer map ({len(found)} images)")
        for name, rgba, box, hidden in found:
            if name.startswith("extra:"):
                layers[name] = {"rgba": rgba, "box": box, "hidden": hidden, "source": p.name, "p3": p3}
                continue
            if not NAME.match(name):
                rep.notes.append(f"skipped '{name}' ({p.name}): not a lowercase ASCII layer name")
                continue
            m = NAME.match(name)
            if not (m.group(1) in SLOT or m.group(1) in V1_NAMES or name == "pivots"):
                rep.warnings.append(f"unknown layer '{name}' ({p.name}) skipped: not a slot of the parts spec")
                continue
            if m.group(3) and m.group(1) in SLOT and SLOT[m.group(1)]["attachments"] and m.group(3) not in SLOT[m.group(1)]["attachments"]:
                rep.notes.append(f"'{name}': a new attachment of {m.group(1)} (the rig shows it when a clip asks for it)")
            if name in layers:
                rep.errors.append(f"'{name}' twice ({layers[name]['source']} and {p.name})")
                continue
            layers[name] = {"rgba": rgba, "box": box, "hidden": hidden, "source": p.name, "p3": p3}
    return layers, canvas, given_landmarks


def pick(layers, canvas, rep):
    """Layers -> images by key (`slot`, `slot.attachment` or a first-PSD name), cropped, at the spec's canvas; plus the pivots layer."""
    scale2 = canvas == (CANVAS[0] * 2, CANVAS[1] * 2)
    if canvas != CANVAS and not scale2:
        rep.errors.append(f"canvas {canvas[0]} x {canvas[1]}: the spec's is {CANVAS[0]} x {CANVAS[1]} (or exactly twice that)")
    elif scale2:
        rep.notes.append("canvas at twice the size: halved")
    images, pivots = {}, None
    for name, L in layers.items():
        rgba, box = crop(L["rgba"], L["box"])
        if rgba is not None and scale2:
            rgba, box = halve(rgba, box)
        if rgba is not None and L.get("p3") and name != "pivots":
            rgba = p3_to_srgb(rgba)
        if name == "pivots":
            pivots = (rgba, box)
            continue
        if name.startswith("extra:") and rgba is not None:
            images[name] = (rgba, box)
            continue
        if rgba is None:
            rep.errors.append(f"'{name}' is empty")
            continue
        if rgba.shape[0] * rgba.shape[1] > 0.6 * CANVAS[0] * CANVAS[1] and (rgba[..., 3] > 0).mean() > 0.9:
            rep.errors.append(f"'{name}' fills the canvas: export with a transparent background")
            continue
        key = name
        m = NAME.match(name)
        slot, att = m.group(1), m.group(3)
        if slot in SLOT and SLOT[slot]["attachments"] and att is None:
            key = f"{slot}.{SLOT[slot]['attachments'][0]}"   # a bare slot layer is its default attachment
            if key in layers:
                rep.errors.append(f"both '{name}' and '{key}': one is the default")
                continue
        images[key] = (rgba, box)
    return images, pivots


# ---------- Pivots ----------

def components(mask):
    """Connected components (8-neighbour) of a boolean mask: a list of (ys, xs) arrays. Plain Python over the few dot pixels."""
    pts = set(zip(*np.nonzero(mask)))
    out = []
    while pts:
        seed = pts.pop()
        stack, comp = [seed], [seed]
        while stack:
            y, x = stack.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    q = (y + dy, x + dx)
                    if q in pts:
                        pts.remove(q)
                        stack.append(q)
                        comp.append(q)
        a = np.array(comp)
        out.append((a[:, 0], a[:, 1]))
    return out


def kmeans(points, weights, k):
    """Split a blob of touching dots into k centroids (deterministic: seeded at the blob's extremes along its long axis)."""
    c = np.average(points, axis=0, weights=weights)
    d = points - c
    axis = np.linalg.svd(d * np.sqrt(weights)[:, None], full_matrices=False)[2][0]
    proj = d @ axis
    cent = np.array([points[np.argmin(np.abs(proj - q))] for q in np.linspace(proj.min(), proj.max(), k)], float)
    for _ in range(30):
        lab = np.argmin(((points[:, None, :] - cent[None]) ** 2).sum(-1), axis=1)
        cent = np.array([np.average(points[lab == j], axis=0, weights=weights[lab == j]) if (lab == j).any() else cent[j] for j in range(k)])
    return cent


def dots(rgba, box):
    """The dots of the pivots layer: alpha-weighted centroids (canvas px). Touching dots (a blob much larger than the others: the
    near and the far shoulder share a point in the spec) are split."""
    al = rgba[..., 3].astype(np.float64) / 255.0
    comps = [c for c in components(al > 0.5) if len(c[0]) >= 4]
    if not comps:
        return []
    areas = np.array([len(c[0]) for c in comps], float)
    unit = float(np.median(areas))
    out = []
    for (ys, xs), area in zip(comps, areas):
        # the blob's own pixels and its soft edge
        y0, y1, x0, x1 = ys.min() - 2, ys.max() + 3, xs.min() - 2, xs.max() + 3
        yy, xx = np.mgrid[max(0, y0):min(al.shape[0], y1), max(0, x0):min(al.shape[1], x1)]
        w = al[yy, xx].ravel()
        P = np.stack([xx.ravel(), yy.ravel()], axis=1).astype(float) + 0.5
        k = max(1, int(round(area / unit))) if area > 1.6 * unit else 1
        cents = [np.average(P, axis=0, weights=w)] if k == 1 else list(kmeans(P[w > 0.5], w[w > 0.5], k))
        out += [(float(c[0]) + box[0], float(c[1]) + box[1]) for c in cents]
    return out


def hungarian(cost):
    """Minimum-cost assignment of rows to columns (rows <= columns): for each row, its column. O(n^3), Kuhn-Munkres with potentials."""
    n, m = cost.shape
    INF = float("inf")
    u, v, p, way = [0.0] * (n + 1), [0.0] * (m + 1), [0] * (m + 1), [0] * (m + 1)
    for i in range(1, n + 1):
        p[0], j0 = i, 0
        minv, used = [INF] * (m + 1), [False] * (m + 1)
        while True:
            used[j0] = True
            i0, delta, j1 = p[j0], INF, 0
            for j in range(1, m + 1):
                if not used[j]:
                    cur = cost[i0 - 1, j - 1] - u[i0] - v[j]
                    if cur < minv[j]:
                        minv[j], way[j] = cur, j0
                    if minv[j] < delta:
                        delta, j1 = minv[j], j
            for j in range(m + 1):
                if used[j]:
                    u[p[j]] += delta
                    v[j] -= delta
                else:
                    minv[j] -= delta
            j0 = j1
            if p[j0] == 0:
                break
        while True:
            j1 = way[j0]
            p[j0] = p[j1]
            j0 = j1
            if j0 == 0:
                break
    out = [None] * n
    for j in range(1, m + 1):
        if p[j]:
            out[p[j] - 1] = j - 1
    return out


def reference():
    """The first PSD's landmarks and parts' boxes (art/), with the rig's waist (0.47 of hip -> neck base) and the stand-ins' boxes."""
    lm = json.loads((ART / "landmarks.json").read_text())
    meta = json.loads((ART / "parts.json").read_text())
    boxes = {k: v["bbox"] for k, v in meta.get("parts", {}).items()}
    sp = ART / "standins" / "parts.json"
    if sp.exists():
        for k, v in json.loads(sp.read_text())["images"].items():
            boxes.setdefault(k, v["bbox"])
    hip, neck = np.array(lm["hip"], float), np.array(lm["neckBase"], float)
    lm = {**lm, **{k: v for k, v in REF_EXTRA.items() if k not in lm}}
    lm.setdefault("waist", list(hip + 0.47 * (neck - hip)))
    lm.setdefault("crown", [lm["headBase"][0], boxes["hair"][1]])
    return lm, boxes


PROPS = ("cup", "book", "cane")


def body_box(images):
    """The union of the body's images (everything but props and extras)."""
    bs = [b for k, (a, b) in images.items() if k.split(".")[0] not in PROPS and not k.startswith("extra:")]
    return [min(b[0] for b in bs), min(b[1] for b in bs), max(b[2] for b in bs), max(b[3] for b in bs)]


def expected_pivots(ref_lm, ref_box, box):
    """Where each pivot should be on this body: the first PSD's, mapped from its figure's box onto this one's (per axis)."""
    sx, sy = (box[2] - box[0]) / (ref_box[2] - ref_box[0]), (box[3] - box[1]) / (ref_box[3] - ref_box[1])
    mp = lambda q: (box[0] + (q[0] - ref_box[0]) * sx, box[3] + (q[1] - ref_box[3]) * sy)
    out = {}
    for _, key in PIVOTS + OPTIONAL_PIVOTS:
        if key in ref_lm:
            out[key] = mp(ref_lm[key])
    if "ballN" not in out:   # the rig's estimate: 0.75 of the foot from the heel
        for s in "NF":
            h, t = np.array(ref_lm[f"heel{s}"], float), np.array(ref_lm[f"toe{s}"], float)
            out[f"ball{s}"] = mp(h + 0.75 * (t - h))
    return out


def match_pivots(pts, expected, rep, scale):
    """Dots -> landmark names by the least total distance to the expected places; every required name needs a dot."""
    names = [k for _, k in PIVOTS] + [k for _, k in OPTIONAL_PIVOTS if k in expected]
    required = {k for _, k in PIVOTS}
    if not pts:
        rep.errors.append("the pivots layer has no dots")
        return {}
    if len(pts) > len(names):
        rep.errors.append(f"{len(pts)} dots in the pivots layer; at most {len(names)} pivots exist")
        return {}
    cost = np.array([[np.hypot(p[0] - expected[n][0], p[1] - expected[n][1]) for n in names] for p in pts])
    assign = hungarian(cost)
    out = {names[j]: [round(pts[i][0], 1), round(pts[i][1], 1)] for i, j in enumerate(assign)}
    missing = sorted(required - set(out))
    if missing:
        rep.errors.append(f"pivots missing: {', '.join(missing)} ({len(pts)} dots for {len(required)} pivots)")
    for n, q in out.items():
        d = np.hypot(q[0] - expected[n][0], q[1] - expected[n][1])
        if d > 120 * scale:
            rep.errors.append(f"pivot {n} is {d:.0f} px from where it is expected: a dot is missing or misplaced (see the check image)")
        elif d > 60 * scale:
            rep.notes.append(f"pivot {n} is {d:.0f} px from the first PSD's place (scaled to this body)")
    return out


def moments(alpha, box):
    """A part's place, turn and size from its alpha: centroid (canvas px), the principal axis's angle (degrees, None when the shape
    is too round to say), and the square root of its area."""
    ys, xs = np.nonzero(alpha > 0)
    w = alpha[ys, xs].astype(np.float64)
    cx, cy = np.average(xs, weights=w) + box[0] + 0.5, np.average(ys, weights=w) + box[1] + 0.5
    dx, dy = xs + box[0] + 0.5 - cx, ys + box[1] + 0.5 - cy
    cov = np.cov(np.stack([dx, dy]), aweights=w)
    ev, vec = np.linalg.eigh(cov)
    angle = float(np.degrees(np.arctan2(vec[1, 1], vec[0, 1]))) if ev[1] > 1.5 * ev[0] else None
    return np.array([cx, cy]), angle, float(np.sqrt(w.sum() / 255.0))


def ref_image(key):
    """A first-PSD image (art/<key>.png or a stand-in) as (rgba, box), for carrying landmarks over."""
    meta = json.loads((ART / "parts.json").read_text())
    if key in meta.get("parts", {}):
        return np.asarray(Image.open(ART / f"{key}.png").convert("RGBA")), meta["parts"][key]["bbox"]
    st = json.loads((ART / "standins" / "parts.json").read_text())["images"]
    return np.asarray(Image.open(ART / "standins" / f"{key}.png").convert("RGBA")), st[key]["bbox"]


def carried(name, ref_lm, ref_boxes, images):
    """A landmark carried over from the first PSD by the layer it sits on: the same place in the part, found by matching the two
    parts' centroids, principal axes and sizes (so a part drawn larger, smaller or turned carries its point along)."""
    pair = next(((k, r) for k, r in CARRIED[name] if k in images and r in ref_boxes), None)
    if pair is None:
        return None
    a, b = images[pair[0]]
    if name == "crown":
        return [round((b[0] + b[2]) / 2, 1), float(b[1])]
    c1, ang1, s1 = moments(a[..., 3], b)
    ra, rb = ref_image(pair[1])
    c0, ang0, s0 = moments(ra[..., 3], rb)
    turn = 0.0
    if ang0 is not None and ang1 is not None:
        turn = (ang1 - ang0 + 90) % 180 - 90       # the axis has no direction: the smaller turn
    t = np.radians(turn)
    R = np.array([[np.cos(t), -np.sin(t)], [np.sin(t), np.cos(t)]])
    q = c1 + (s1 / s0) * (R @ (np.array(ref_lm[name], float) - c0))
    return [round(float(q[0]), 1), round(float(q[1]), 1)]


def landmarks_of(images, pivots, given, rep):
    """The rig's landmarks: the pivots' dots (or a given landmarks.json), plus the carried points."""
    ref_lm, ref_boxes = reference()
    box = body_box(images) if images else None
    ref_box = body_box({k: (None, b) for k, b in ref_boxes.items()})
    scale = (box[3] - box[1]) / (ref_box[3] - ref_box[1]) if box else 1.0
    lm = {}
    if given:
        lm.update({k: [float(v[0]), float(v[1])] for k, v in given.items()})
        rep.notes.append("landmarks from the delivery's landmarks.json")
    elif pivots is None:
        rep.errors.append("no `pivots` layer (and no landmarks.json): the skeleton cannot be fitted")
        return {}, scale
    else:
        lm.update(match_pivots(dots(*pivots), expected_pivots(ref_lm, ref_box, box), rep, scale))
    for name in CARRIED:
        if name not in lm:
            q = carried(name, ref_lm, ref_boxes, images)
            if q is not None:
                lm[name] = q
    if "scarfKnot" not in lm and "neckBase" in lm:   # a body without a scarf: the rig's scarf bones hang from the neck, undrawn
        lm["scarfKnot"] = list(lm["neckBase"])
    if "scarfTip" not in lm and "scarfKnot" in lm:
        lm["scarfTip"] = [lm["scarfKnot"][0] - 60 * scale, lm["scarfKnot"][1] + 60 * scale]
    for k in ("heelN", "toeN", "heelF", "toeF"):
        if k not in lm:
            rep.errors.append(f"no {k}: the shoes are missing")
    return lm, scale


# ---------- Validation (spec section 7) ----------

def holes(alpha):
    """Transparent pixels the outside cannot reach (alpha < 0.5), in px."""
    t = alpha < 128
    reach = np.zeros_like(t)
    reach[0, :], reach[-1, :], reach[:, 0], reach[:, -1] = t[0, :], t[-1, :], t[:, 0], t[:, -1]
    while True:
        g = reach.copy()
        g[1:] |= reach[:-1]
        g[:-1] |= reach[1:]
        g[:, 1:] |= reach[:, :-1]
        g[:, :-1] |= reach[:, 1:]
        g &= t
        if (g == reach).all():
            break
        reach = g
    return int((t & ~reach).sum())


def past(images, lm, part, pivot, toward, scale):
    """How far a part's opaque pixels reach past a pivot, away from the landmark it runs towards (px), within the limb's strip."""
    if part not in images or pivot not in lm or toward not in lm:
        return None
    a, b = images[part]
    p, t = np.array(lm[pivot], float), np.array(lm[toward], float)
    d = (p - t) / np.linalg.norm(p - t)
    ys, xs = np.nonzero(a[..., 3] > 128)
    q = np.stack([xs + b[0] + 0.5, ys + b[1] + 0.5], axis=1) - p
    along, across = q @ d, np.abs(q @ np.array([-d[1], d[0]]))
    sel = along[across < 70 * scale]
    return float(sel.max()) if len(sel) else 0.0


def validate(images, lm, rep, scale):
    have = {k for k in images if not k.startswith("extra:")}
    slots = {k.split(".")[0] for k in have}
    # No far arm at all and the whole near arm: a side view that hides the far arm behind the body (make_standins.py copies it)
    hidden_far_arm = not slots & set(FAR_ARM) and set(FAR_ARM.values()) <= slots
    for slot, info in SLOT.items():
        if not info["required"] or slot in slots:
            continue
        if slot in ("chest", "pelvis") and "torso" in have:
            continue
        if slot in ("eye", "mouth") and "features" in have:
            continue
        if slot in FAR_ARM and hidden_far_arm:
            continue
        rep.errors.append(f"missing layer '{slot}' (batch {info['batch']})")
    if hidden_far_arm:
        rep.notes.append("no far arm (hidden behind the body): stand-ins copy the near arm to the far side, darker")
    for slot, info in SLOT.items():
        if info["attachments"] and slot in slots:
            miss = [a for a in info["attachments"] if f"{slot}.{a}" not in have]
            if miss:
                rep.notes.append(f"{slot}: no {', '.join(miss)} yet (stand-ins: copies of {slot}.{info['attachments'][0]})")
    for slot in ("shoulder_near",):
        if slot not in slots:
            rep.notes.append("no shoulder_near: a stand-in cap is cut from the upper arm and the chest")
    for k, (a, b) in sorted(images.items()):
        h = holes(a[..., 3])
        if h > 4:
            rep.warnings.append(f"'{k}' has {h} px of holes (transparent pixels inside the part)")
    if lm:
        L = lambda x, y: float(np.hypot(lm[x][0] - lm[y][0], lm[x][1] - lm[y][1]))
        for what, near, far in [("thigh", ("hip", "kneeN"), ("hip", "kneeF")), ("shin", ("kneeN", "ankleN"), ("kneeF", "ankleF")),
                                ("upper arm", ("shoulderN", "elbowN"), ("shoulderF", "elbowF")),
                                ("forearm", ("elbowN", "wristN"), ("elbowF", "wristF"))]:
            if all(k in lm for k in near + far):
                n, f = L(*near), L(*far)
                if abs(f - n) > 0.03 * n:
                    rep.warnings.append(f"far {what} {f:.0f} px against the near {n:.0f} px ({(f / n - 1) * 100:+.0f} %): the rig stretches it to match")
        short = []
        for part, pivot, toward, need in JOINT_ENDS:
            v = past(images, lm, part, pivot, toward, scale)
            if v is not None and v < need * scale:
                short.append(f"{part} past {pivot} {max(v, 0):.0f} px (wants {need * scale:.0f})")
        if short:
            rep.warnings.append(f"joint ends too short (they can show a gap or a cut edge when the joint bends): {'; '.join(short)}")
        for a_, b_ in [("eye", "face"), ("mouth", "face")]:
            ks = [k for k in images if k.split(".")[0] == a_]
            if ks and "face" in images:
                fb = images["face"][1]
                for k in ks:
                    bb = images[k][1]
                    if bb[0] < fb[0] - 6 or bb[2] > fb[2] + 6 or bb[1] < fb[1] - 40 or bb[3] > fb[3] + 6:
                        rep.warnings.append(f"'{k}' reaches outside the face")


# ---------- Writing ----------

def write(out, images, lm, canvas):
    out.mkdir(parents=True, exist_ok=True)
    for old in list(out.glob("*.png")) + list(out.glob("extras/*.png")):
        old.unlink()
    meta = {"version": 2, "canvas": list(CANVAS), "images": {}, "slots": {}}
    extras = {k[6:]: v for k, v in images.items() if k.startswith("extra:")}
    images = {k: v for k, v in images.items() if not k.startswith("extra:")}
    if extras:   # images of the character that are not parts of the rig (the breath's puffs): kept beside the parts, not drawn
        (out / "extras").mkdir(exist_ok=True)
        meta["extras"] = {}
        for k, (a, b) in sorted(extras.items()):
            Image.fromarray(a, "RGBA").save(out / "extras" / f"{k}.png", optimize=False, compress_level=9)
            meta["extras"][k] = {"bbox": [int(v) for v in b]}
    for k, (a, b) in sorted(images.items()):
        Image.fromarray(a, "RGBA").save(out / f"{k}.png", optimize=False, compress_level=9)
        meta["images"][k] = {"bbox": [int(v) for v in b]}
        slot = k.split(".")[0]
        if slot in SLOT and SLOT[slot]["attachments"]:
            s = meta["slots"].setdefault(slot, {"default": SLOT[slot]["attachments"][0], "attachments": []})
            s["attachments"].append(k.split(".", 1)[1])
    for s in meta["slots"].values():
        s["attachments"].sort(key=lambda a: (SLOT_ORDER.get(a, 99), a))
    (out / "parts.json").write_text(json.dumps(meta, indent=1) + "\n")
    (out / "landmarks.json").write_text(json.dumps(lm, separators=(",", ":")) + "\n")


SLOT_ORDER = {a: i for s in SLOTS for i, a in enumerate(s[1])}


def extract(paths, rep, layer_map=None, landmarks=None):
    """Read, pick, find the landmarks and validate: (images, landmarks, scale). layer_map: an unnamed PSD's layers by index
    (read_map); landmarks: a landmarks file in place of the pivots layer."""
    layers, canvas, given = read_inputs(paths, rep, layer_map)
    if landmarks:
        given = {k: v for k, v in json.loads(Path(landmarks).read_text()).items() if not k.startswith("_")}
    if canvas is None:
        rep.errors.append("no layers read")
        return {}, {}, 1.0
    images, pivots = pick(layers, canvas, rep)
    if not images:
        rep.errors.append("no layer is named like a part: name the layers as in docs/ui-artist/parts-v2-spec.md section 4 (a flat drawing "
                          "cannot be animated; it can only be a pose reference)")
        return images, {}, 1.0
    lm, scale = landmarks_of(images, pivots, given, rep)
    validate(images, lm, rep, scale)
    return images, lm, scale


def extract_v1(path):
    """The first PSD (unnamed layers): parts by index, each placed on the canvas by its offset. Her parts go to art/original/;
    tools/joint_lines.py makes art/<part>.png from them (the joint lines softened, 9 November 2026), which the rest reads."""
    psd = psd_read.read_psd(path)
    (ART / "original").mkdir(parents=True, exist_ok=True)
    meta = {}
    for i, layer in enumerate(psd.descendants()):
        name = V1_INDEX.get(i)
        if not name:
            continue
        a = np.zeros((psd.height, psd.width, 4), np.uint8)
        own = layer.rgba()
        x0, y0 = max(0, layer.left), max(0, layer.top)
        x1, y1 = min(psd.width, layer.right), min(psd.height, layer.bottom)
        a[y0:y1, x0:x1] = own[y0 - layer.top:y1 - layer.top, x0 - layer.left:x1 - layer.left]
        if name == "torso":
            a[:, 1110:, 3] = 0  # a stray speck far right of the sweater
        ys, xs = np.nonzero(a[:, :, 3] > 8)
        x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
        Image.fromarray(a[y0:y1, x0:x1]).save(ART / "original" / f"{name}.png")
        meta[name] = {"bbox": [x0, y0, x1, y1], "layerIndex": i}
    (ART / "parts.json").write_text(json.dumps({"canvas": [psd.width, psd.height], "parts": meta}, indent=1) + "\n")
    print(f"{len(meta)} parts -> {ART / 'original'}; next: tools/joint_lines.py, tools/make_standins.py, "
          "tools/watercolor-art/build_figure_parts.py")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("inputs", nargs="+", help="PSD files on one canvas, or a folder of PNGs named by layer")
    ap.add_argument("--out", type=Path, default=ART, help="where to write the parts (default: art/)")
    ap.add_argument("--check", action="store_true", help="validate only (spec section 7), write nothing")
    ap.add_argument("--v1", action="store_true", help="the first PSD: unnamed layers picked by index")
    ap.add_argument("--map", help="a layer map (longroad-layer-map) naming an unnamed PSD's layers by index")
    ap.add_argument("--landmarks", help="the skeleton's landmarks (JSON, canvas px) for a file without a pivots layer")
    a = ap.parse_args()
    if a.v1:
        return extract_v1(a.inputs[0])
    rep = Report()
    images, lm, _ = extract(a.inputs, rep, read_map(a.map) if a.map else None, a.landmarks)
    for line in rep.lines():
        print(line)
    if rep.errors:
        sys.exit(f"{len(rep.errors)} errors: nothing written")
    if a.check:
        print(f"ok: {len(images)} images, {len(lm)} landmarks")
        return
    write(a.out, images, lm, CANVAS)
    print(f"{len(images)} images and {len(lm)} landmarks -> {a.out}")


if __name__ == "__main__":
    main()
