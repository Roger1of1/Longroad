#!/usr/bin/env python3
"""TEST-ONLY bodies for the character pipeline, made by deterministic transforms of the illustrator's first PSD parts: never
shipped, never shown as final art, and no AI imagery (her own pixels, scaled, turned and moved).

    /usr/bin/python3 examples/character-parts-lab/tools/make_test_bodies.py            # characters/test_elder/, characters/test_child/
    /usr/bin/python3 examples/character-parts-lab/tools/make_test_bodies.py --delivery DIR   # also keep the layered deliveries there

No second illustration exists yet, so these prove the platform: each body is written as a delivery (one PNG per layer on the
spec's canvas, named as the delivery contract says, with a `pivots` layer of dots) and imported with the same one command a real
delivery uses (tools/character.py add), stand-ins and all. The transforms work on the drawn pose about the joints: the legs scale
about the hip, the pelvis and the chest about the waist (the chest also turned forward for a stoop), the arms about their
shoulders, the head about the head base (kept upright, so a stooped body still looks ahead); then the figure stands on the first
PSD's ground line under the same hip. The step 2 images come from her stand-ins (chest, pelvis, eyes, mouth); the shoulder cap and
the extra hand, eye and mouth attachments are left out, so the importer makes them.

- test_elder: legs 0.95, torso 1.05, arms 0.97, the chest turned 14° forward at the waist (a stoop at rest, kept by the rig's drawn
  lean), knees a little bent when standing; age old (the `older` walk, clips at tempo 1.15).
- test_child: legs 0.64, torso 0.70, arms 0.66, head 0.88 (a larger head for the body, about 4.5 heads tall against her 5.6);
  age child (the `child` walk).
"""
import argparse
import json
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extract_psd  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "art"
W, H = extract_psd.CANVAS
SOLE = 1456                     # the first PSD's ground line under the near heel (PSD px)

BODIES = {
    "test_elder": {"title": "测试：老人", "age": "old", "leg": 0.95, "torso": 1.05, "arm": 0.97, "head": 1.0, "stoop": 14.0,
                   "stand": {"hipHeight": 0.955},
                   "note": "TEST-ONLY body made by tools/make_test_bodies.py from the first PSD's parts (scaled, the chest turned 14° "
                           "forward at the waist). Proves the character pipeline; never shipped, not art."},
    "test_child": {"title": "测试：儿童", "age": "child", "leg": 0.64, "torso": 0.70, "arm": 0.66, "head": 0.88, "stoop": 0.0,
                   "stand": {},
                   "note": "TEST-ONLY body made by tools/make_test_bodies.py from the first PSD's parts (scaled: shorter limbs and "
                           "torso, a larger head for the body). Proves the character pipeline; never shipped, not art."},
}
# Layer -> the transform group it follows; the source image (her v1 part, or a stand-in for a step 2 image)
LAYERS = {
    "hand_far.relaxed": ("arm1", "hand_far"), "farm_far": ("arm1", "farm_far"), "uarm_far": ("arm1", "uarm_far"),
    "shin_far": ("leg", "shin_far"), "thigh_far": ("leg", "thigh_far"), "shoe_far": ("leg", "shoe_far"),
    "shin_near": ("leg", "shin_near"), "thigh_near": ("leg", "thigh_near"), "shoe_near": ("leg", "shoe_near"),
    "neck": ("chest", "neck"), "pelvis": ("pelvis", "standins/pelvis"), "chest": ("chest", "standins/chest"),
    "hand_near.relaxed": ("arm0", "hand_near"), "uarm_near": ("arm0", "uarm_near"), "farm_near": ("arm0", "farm_near"),
    "face": ("head", "face"), "eye.open": ("head", "standins/eye.open"), "eye.half": ("head", "standins/eye.half"),
    "eye.closed": ("head", "standins/eye.closed"), "mouth.smile": ("head", "standins/mouth.smile"), "hair": ("head", "hair"),
    "scarf_tail": ("chest", "scarf_tail"), "scarf_collar": ("chest", "scarf_collar"),
}


def rot(deg):
    """Turning forward (the top towards +x) on the canvas, whose y points down."""
    a = np.radians(deg)
    return np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])


def body_maps(lm, b):
    """The affine map of each transform group: (A, c, c2) with p' = A (p - c) + c2, before the shift onto the ground line."""
    P = {k: np.array(v, float) for k, v in lm.items()}
    hip = P["hip"]
    waist0 = hip + 0.47 * (P["neckBase"] - hip)
    waist = hip + (waist0 - hip) * b["torso"]
    A_chest = b["torso"] * rot(b["stoop"])
    chest = lambda q: A_chest @ (q - waist0) + waist
    maps = {"leg": (b["leg"] * np.eye(2), hip, hip), "pelvis": (b["torso"] * np.eye(2), hip, hip), "chest": (A_chest, waist0, waist)}
    for i, s in ((0, "N"), (1, "F")):
        maps[f"arm{i}"] = (b["arm"] * np.eye(2), P[f"shoulder{s}"], chest(P[f"shoulder{s}"]))
    maps["head"] = (b["head"] * np.eye(2), P["headBase"], chest(P["headBase"]))
    # The ground line: the lowest point of the shoes (the near heel) back on the first PSD's
    sole = max((maps["leg"][0] @ (P[k] - hip) + hip)[1] for k in ("heelN", "toeN", "heelF", "toeF"))
    shift = np.array([0.0, SOLE - sole])
    return {k: (A, c, c2 + shift) for k, (A, c, c2) in maps.items()}, waist0


def apply(m, q):
    A, c, c2 = m
    return A @ (np.array(q, float) - c) + c2


def exact_landmarks(lm, b):
    """Where every landmark of the first PSD lands on the body (the importer finds the pivots from dots; tests compare)."""
    maps, waist0 = body_maps(lm, b)
    group = {"hip": "leg", "kneeN": "leg", "ankleN": "leg", "heelN": "leg", "toeN": "leg", "kneeF": "leg", "ankleF": "leg", "heelF": "leg",
             "toeF": "leg", "neckBase": "chest", "headBase": "chest", "shoulderN": "chest", "shoulderF": "chest", "scarfKnot": "chest",
             "scarfTip": "chest", "elbowN": "arm0", "wristN": "arm0", "elbowF": "arm1", "wristF": "arm1"}
    out = {k: apply(maps[g], lm[k]) for k, g in group.items()}
    out["waist"] = apply(maps["chest"], waist0)
    return {k: [round(float(v[0]), 1), round(float(v[1]), 1)] for k, v in out.items()}


def warp(rgba, box, m):
    """An image placed at box, through the map m, resampled (bilinear, premultiplied): (rgba, box) on the canvas."""
    A, c, c2 = m
    x0, y0, x1, y1 = box
    corners = np.array([[x0, y0], [x1, y0], [x0, y1], [x1, y1]], float)
    q = (A @ (corners - c).T).T + c2
    X0, Y0 = int(np.floor(q[:, 0].min())) - 1, int(np.floor(q[:, 1].min())) - 1
    X1, Y1 = int(np.ceil(q[:, 0].max())) + 1, int(np.ceil(q[:, 1].max())) + 1
    ys, xs = np.mgrid[Y0:Y1, X0:X1].astype(float)
    P = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], axis=1)
    S = (np.linalg.inv(A) @ (P - c2).T).T + c
    u, v = S[:, 0] - x0 - 0.5, S[:, 1] - y0 - 0.5
    f = rgba.astype(np.float64) / 255.0
    f[..., :3] *= f[..., 3:4]
    h, w = f.shape[:2]
    pad = np.zeros((h + 2, w + 2, 4))
    pad[1:-1, 1:-1] = f
    u, v = np.clip(u + 1, 0, w + 0.999), np.clip(v + 1, 0, h + 0.999)
    i0, j0 = np.floor(v).astype(int), np.floor(u).astype(int)
    i1, j1 = np.minimum(i0 + 1, h + 1), np.minimum(j0 + 1, w + 1)
    fy, fx = (v - i0)[:, None], (u - j0)[:, None]
    out = (pad[i0, j0] * (1 - fx) * (1 - fy) + pad[i0, j1] * fx * (1 - fy) + pad[i1, j0] * (1 - fx) * fy + pad[i1, j1] * fx * fy)
    out = out.reshape(Y1 - Y0, X1 - X0, 4)
    al = out[..., 3:4]
    rgb = np.where(al > 0, out[..., :3] / np.maximum(al, 1e-12), 0)
    img = np.round(np.clip(np.concatenate([rgb, al], axis=2), 0, 1) * 255).astype(np.uint8)
    return extract_psd.crop(img, [X0, Y0, X1, Y1])


def sources():
    meta = json.loads((ART / "parts.json").read_text())
    st = json.loads((ART / "standins" / "parts.json").read_text())
    def load(src):
        if src.startswith("standins/"):
            k = src.split("/", 1)[1]
            return np.asarray(Image.open(ART / "standins" / f"{k}.png").convert("RGBA")), st["images"][k]["bbox"]
        return np.asarray(Image.open(ART / f"{src}.png").convert("RGBA")), meta["parts"][src]["bbox"]
    return load


def dots_layer(points, r=6.0):
    """The pivots layer: an anti-aliased disc of radius r at each point, in one colour, on the canvas."""
    a = np.zeros((H, W, 4), np.uint8)
    for x, y in points:
        X0, Y0 = int(x - r - 2), int(y - r - 2)
        ys, xs = np.mgrid[Y0:Y0 + int(2 * r + 5), X0:X0 + int(2 * r + 5)]
        cov = np.clip(r + 0.5 - np.hypot(xs + 0.5 - x, ys + 0.5 - y), 0, 1)
        sub = a[Y0:Y0 + cov.shape[0], X0:X0 + cov.shape[1]]
        sub[..., 0], sub[..., 1], sub[..., 2] = 214, 38, 30
        sub[..., 3] = np.maximum(sub[..., 3], np.round(cov * 255).astype(np.uint8))
    return a


def delivery(name, out):
    """Writes the body's layered delivery: one canvas PNG per layer and the pivots layer."""
    b = BODIES[name]
    lm = json.loads((ART / "landmarks.json").read_text())
    maps, _ = body_maps(lm, b)
    load = sources()
    out.mkdir(parents=True, exist_ok=True)
    for layer, (group, src) in LAYERS.items():
        rgba, box = warp(*load(src), maps[group])
        canvas = np.zeros((H, W, 4), np.uint8)
        canvas[box[1]:box[3], box[0]:box[2]] = rgba
        Image.fromarray(canvas, "RGBA").save(out / f"{layer}.png", compress_level=1)
    pts = exact_landmarks(lm, b)
    pivots = [pts[k] for _, k in extract_psd.PIVOTS]
    Image.fromarray(dots_layer(pivots), "RGBA").save(out / "pivots.png", compress_level=1)
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--delivery", type=Path, help="keep the layered deliveries in this folder (default: a temporary one)")
    ap.add_argument("bodies", nargs="*", default=list(BODIES))
    a = ap.parse_args()
    import character
    with tempfile.TemporaryDirectory() as tmp:
        base = a.delivery or Path(tmp)
        for name in a.bodies:
            b = BODIES[name]
            d = delivery(name, base / name)
            print(f"{name}: delivery written to {d}")
            # Every option character.py add reads (it gained --family, --map and --landmarks after this tool was written)
            ns = argparse.Namespace(inputs=[str(d)], name=name, title=b["title"], age=b["age"], walk=None, note=b["note"], family=None,
                                    map=None, landmarks=None, test_only=True, replace=True)
            character.add(ns)
            character.update(name, {"stand": b["stand"]})


if __name__ == "__main__":
    main()
