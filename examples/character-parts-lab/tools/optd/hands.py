#!/usr/bin/env python3
"""Cuts hand attachments from a sheet of generated hands (option D batch 2; not an edit of the reference: each hand is a new
drawing on white paper), placed, scaled and coloured as rig v2's hand_near (and hand_far) attachments.

    /usr/bin/python3 -I examples/character-parts-lab/tools/optd/hands.py SHEET.jpg [--names fist,hold,palm_up,scratch,point,open]
        [--flip 0,0,0,0,0,0] [--far fist,open,scratch] [--out DIR]

1. The hands: the sheet's connected pieces of paint (pixels away from the paper colour, enclosed holes filled so a white cup in a
   hand counts), the largest ones in reading order (row by row, left to right), named by --names.
2. Each hand's wrist: the part of its outline with no drawn line (the cut where the arm would go on), found as the boundary pixels
   with no dark ink within 3 px; its centre, its width (the spread of those pixels along the cut) and the direction into the hand.
3. Placed as her hand is: the wrist cut 8 px back under the cuff from her wrist (art/landmarks.json wristN; her own hand reaches
   18 px under it), centred where her hand is on that line, the direction into the hand along her forearm (elbowN -> wristN),
   scaled so the cut is as wide as her hand on that line (47 px, art/original/hand_near.png), mirrored across that axis with
   --flip 1.
4. Coloured to her paint: per channel a curve through three anchors, the paper to white, the sheet's skin (its median) to her
   hand's skin, the sheet's ink (its darkest 5 % of the hand) to her outline's; downscaled with an antialiasing blur; the alpha
   from the paint, unmixed from the paper at the edge.
5. Written as hand_near.<name>.png (and hand_far.<name>.png for --far: the same hand on her far wrist and forearm, her far hand's
   colour) with hands.json (boxes in PSD px, scale, the hand's length against hers, the palette difference to her hand's paint)
   and check.png, into DIR/hands/ (default $SCRATCH/optd/parts; never art/ or characters/).

NumPy and Pillow only. The sheet is only read (run Python with -I).
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cut  # noqa: E402  (palette_de, line_width, default_parts_dir)
import imops  # noqa: E402
import reference  # noqa: E402

LAB = reference.LAB
NAMES = ["fist", "hold", "palm_up", "scratch", "point", "open"]
FLIP = [0, 0, 0, 0, 0, 0]
BACK = 8                     # px the sheet's wrist cut goes back under the cuff past the wrist landmark (hers reaches 18)
INK_L = 75                   # L* under which a pixel of the sheet is drawn line
HANDS = {"near": ("hand_near", "wristN", "elbowN"), "far": ("hand_far", "wristF", "elbowF")}


def her_hand(side):
    """Her hand's frame and paint: wrist point, unit direction into the hand, the wrist's width, skin and outline colours."""
    part, w, e = HANDS[side]
    meta = json.loads((LAB / "art" / "parts.json").read_text())["parts"][part]
    L = json.loads((LAB / "art" / "landmarks.json").read_text())
    a = np.asarray(Image.open(LAB / "art" / "original" / f"{part}.png").convert("RGBA"), np.float64) / 255
    W, E = np.array(L[w], float), np.array(L[e], float)
    d = (W - E) / np.linalg.norm(W - E)
    t = np.array([-d[1], d[0]])
    us = []
    for u in np.arange(-90, 90, 0.5):   # across the forearm on the line where the sheet's wrist cut goes
        x, y = W - BACK * d + u * t - np.array(meta["bbox"][:2])
        xi, yi = int(round(x)), int(round(y))
        if 0 <= yi < a.shape[0] and 0 <= xi < a.shape[1] and a[yi, xi, 3] > 0.5:
            us.append(u)
    ys, xs = np.nonzero(a[..., 3] > 0.5)
    along = (np.stack([xs + meta["bbox"][0], ys + meta["bbox"][1]], 1) - W) @ d
    op = a[..., 3] > 0.9
    rgb = a[..., :3][op]
    Lum = imops.srgb_to_lab(rgb)[:, 0]
    edge = (a[..., 3] > 0.5) & ~imops.erode(a[..., 3] > 0.5, 2)
    ink = a[..., :3][edge]
    ink = ink[np.argsort(imops.srgb_to_lab(ink)[:, 0])[: max(4, len(ink) // 10)]]
    return {"wrist": W, "d": d, "t": t, "width": 0.5 * len(us), "centre": 0.5 * (min(us) + max(us)), "length": float(along.max()),
            "skin": np.median(rgb[Lum > 80], axis=0), "ink": np.median(ink, axis=0), "rgb": rgb, "bbox": meta["bbox"]}


def pieces(img, paper, n):
    """The n largest pieces of paint, in reading order: list of boolean masks."""
    m = np.abs(img - paper).max(-1) > 0.05
    m = imops.dilate(imops.erode(m, 1), 1)
    lab, k = imops.label(m)
    areas = np.bincount(lab.ravel(), minlength=k + 1)
    areas[0] = 0
    keep = np.argsort(areas)[::-1][:n]
    masks = [imops.fill_holes(lab == i, 10 ** 6) for i in keep if areas[i] > 500]
    h = img.shape[0]
    rows = max(1, int(round(len(masks) / 2)))
    key = lambda mk: (int(np.mean(np.nonzero(mk)[0]) / (h / rows)), np.mean(np.nonzero(mk)[1]))
    return sorted(masks, key=key)


def wrist(img, M):
    """The wrist cut of a hand: (centre, unit direction into the hand, width, the cut's pixels)."""
    Lum = imops.srgb_to_lab(img)[..., 0]
    ink = imops.dilate((Lum < INK_L) & imops.dilate(M, 2), 3)
    b = M & ~imops.erode(M, 1)
    cutpx = b & ~ink
    lab, k = imops.label(imops.dilate(cutpx, 1) & b)
    if k == 0:
        raise SystemExit("no wrist found: every part of the hand's outline is drawn")
    sizes = np.bincount(lab.ravel(), minlength=k + 1)
    sizes[0] = 0
    sel = lab == int(np.argmax(sizes))
    ys, xs = np.nonzero(sel)
    P = np.stack([xs, ys], 1).astype(float)
    c = P.mean(0)
    _, _, vt = np.linalg.svd(P - c, full_matrices=False)
    tt = vt[0]
    proj = (P - c) @ tt
    width = float(proj.max() - proj.min())
    c = c + 0.5 * (proj.max() + proj.min()) * tt
    n = np.array([-tt[1], tt[0]])
    my, mx = np.nonzero(M)
    if (np.array([mx.mean(), my.mean()]) - c) @ n < 0:
        n = -n
    return c, n, width, sel


def colour_curve(img, src_anchors, dst_anchors):
    """Per channel a piecewise-linear map through (0 -> 0) and the anchors (sorted per channel)."""
    out = np.empty_like(img)
    for ch in range(3):
        xs = np.concatenate([[0.0], src_anchors[:, ch]])
        ys = np.concatenate([[0.0], dst_anchors[:, ch]])
        o = np.argsort(xs)
        out[..., ch] = np.interp(img[..., ch], xs[o], ys[o])
    return np.clip(out, 0, 1)


def place(img, M, paper, her, flip, info):
    """The hand transformed into her hand's frame: premultiplied RGBA on a PSD-px box, and the box."""
    c, n, width, _ = info
    s = her["width"] / width
    # the sheet's hand frame: n into the hand, tt across; hers: d, t (her wrist's centre is `centre` px along t)
    tt = np.array([n[1], -n[0]])
    origin = her["wrist"] - BACK * her["d"] + her["centre"] * her["t"]
    # tt = n turned clockwise and t = d turned anticlockwise, so tt -> -t is the rotation and tt -> t the mirror
    sign = 1.0 if flip else -1.0
    # soft alpha: the paint, unmixed from the paper at the edge
    diff = np.abs(img - paper).max(-1)
    alpha = np.where(imops.erode(M, 2), 1.0, np.clip(diff / 0.15, 0, 1) * imops.dilate(M, 1))
    rgb = np.clip(paper + (img - paper) / np.maximum(alpha, 0.05)[..., None], 0, 1)
    pre = np.concatenate([rgb * alpha[..., None], alpha[..., None]], -1)
    pre = imops.blur(pre, max(0.0, 0.45 / s))
    ys, xs = np.nonzero(M)
    corners = np.stack([xs, ys], 1).astype(float) - c
    a_n, a_t = corners @ n, corners @ tt
    P = origin + np.outer(a_n * s, her["d"]) + np.outer(sign * a_t * s, her["t"])
    x0, y0 = np.floor(P.min(0)).astype(int) - 2
    x1, y1 = np.ceil(P.max(0)).astype(int) + 3
    gy, gx = np.mgrid[y0:y1, x0:x1].astype(float)
    q = np.stack([gx, gy], -1) - origin
    un, ut = (q @ her["d"]) / s, sign * (q @ her["t"]) / s
    sx = c[0] + un * n[0] + ut * tt[0]
    sy = c[1] + un * n[1] + ut * tt[1]
    out = imops.sample_cubic(pre, sx, sy, fill=np.zeros(4))
    out = np.clip(out, 0, 1)
    out[..., :3] = np.minimum(out[..., :3], out[..., 3:4])
    length = float(a_n.max() * s - BACK)
    return out, [int(x0), int(y0), int(x1), int(y1)], s, length


def run(sheet, names=NAMES, flips=FLIP, far=("fist", "open", "scratch"), out=None, log=print, write=True):
    img = imops.load_rgb(sheet)
    paper = np.median(np.concatenate([img[:20].reshape(-1, 3), img[-20:].reshape(-1, 3)]), 0)
    masks = pieces(img, paper, len(names))
    if len(masks) < len(names):
        raise SystemExit(f"found {len(masks)} hands on the sheet, expected {len(names)}")
    out_dir = reference.safe_out(Path(out) if out else cut.default_parts_dir()) / "hands"
    if write:
        out_dir.mkdir(parents=True, exist_ok=True)
        for f in out_dir.glob("*.png"):
            f.unlink()
    near, farh = her_hand("near"), her_hand("far")
    res = {"format": "longroad-optd-hands", "version": 1, "source": {"file": Path(sheet).name, "sha256": hashlib.sha256(Path(sheet).read_bytes()).hexdigest(),
           "size": [img.shape[1], img.shape[0]]}, "paper": [round(float(v) * 255, 1) for v in paper],
           "hers": {"wrist_width_px": near["width"], "length_px": round(near["length"], 1)}, "attachments": {}, "images": {},
           "slots": {"hand_near": {"attachments": []}, "hand_far": {"attachments": []}}, "warnings": []}
    tiles = []
    for i, (name, M) in enumerate(zip(names, masks)):
        info = wrist(img, M)
        Lum = imops.srgb_to_lab(img)[..., 0]
        inner = imops.erode(M, 3)
        skin = np.median(img[inner & (Lum > INK_L + 5)], 0)
        inkpx = img[M & (Lum < INK_L)]
        ink = np.median(inkpx[np.argsort(imops.srgb_to_lab(inkpx)[:, 0])[: max(4, len(inkpx) // 2)]], 0) if len(inkpx) > 8 else skin * 0.4
        for side in ["near"] + (["far"] if name in far else []):
            her = near if side == "near" else farh
            coloured = colour_curve(img, np.stack([ink, skin, paper]), np.stack([her["ink"], her["skin"], np.ones(3)]))
            A, box, s, length = place(coloured, M, paper, her, flips[i] if side == "near" else 1 - flips[i], info)
            slot = HANDS[side][0]
            key = f"{slot}.{name}"
            st = A[..., :3] / np.maximum(A[..., 3:4], 1e-6)
            solid = A[..., 3] > 0.9
            pal = cut.palette_de(st[solid & (imops.srgb_to_lab(np.clip(st, 0, 1))[..., 0] > 60)], her["rgb"])
            im = Image.fromarray(imops.to_uint8(np.concatenate([st, A[..., 3:4]], -1)), "RGBA")
            entry = {"slot": slot, "attachment": name, "file": f"{key}.png", "bbox": box, "scale": round(s, 4),
                     "sheet_wrist_px": round(info[2], 1), "length_px": round(length, 1), "length_vs_hers": round(length / her["length"], 3),
                     "palette_delta_e": pal, "flipped": bool(flips[i] if side == "near" else 1 - flips[i]),
                     "from": f"hand {i + 1} of {Path(sheet).name}: scaled {s:.3f} to her wrist, turned onto her forearm, coloured to her skin and outline"}
            res["attachments"][key] = entry
            res["images"][key] = {"bbox": box, "from": entry["from"]}
            res["slots"][slot]["attachments"].append(name)
            if write:
                im.save(out_dir / f"{key}.png")
            if side == "near":
                tiles.append(im)
            log(f"  {key}: wrist {info[2]:.0f} px on the sheet -> scale {s:.3f}; length {length:.0f} px ({length / her['length']:.2f} x hers)"
                + (f"; skin delta E {pal['mean']} mean / {pal['p95']} p95 against her hand" if pal else ""))
    if write:
        hn = Image.open(LAB / "art" / "original" / "hand_near.png").convert("RGBA")
        row = [hn] + tiles
        H = max(t.height for t in row) + 8
        sheet_im = Image.new("RGBA", (sum(t.width + 8 for t in row), H), (248, 244, 234, 255))
        x = 0
        for t in row:
            sheet_im.alpha_composite(t, (x, H - t.height - 4))
            x += t.width + 8
        sheet_im = sheet_im.resize((sheet_im.width * 2, sheet_im.height * 2), Image.LANCZOS)
        sheet_im.save(out_dir / "check.png")
        (out_dir / "hands.json").write_text(json.dumps(res, indent=1))
        log(f"wrote {out_dir}")
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("sheet")
    ap.add_argument("--names", default=",".join(NAMES))
    ap.add_argument("--flip", default=",".join(map(str, FLIP)), help="1 mirrors that hand across its axis (thumb to the other side)")
    ap.add_argument("--far", default="fist,open,scratch", help="hands also placed on her far wrist (scratch_head scratches with the far hand)")
    ap.add_argument("--out")
    a = ap.parse_args()
    names = a.names.split(",")
    flips = [int(v) for v in a.flip.split(",")]
    run(a.sheet, names, flips + [0] * (len(names) - len(flips)), tuple(x for x in a.far.split(",") if x), a.out)


if __name__ == "__main__":
    main()
