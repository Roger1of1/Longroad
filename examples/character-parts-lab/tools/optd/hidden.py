#!/usr/bin/env python3
"""Fills the hidden areas of her parts from an edit that removed what covers them (option D batch 3, "hidden areas"): the edit
"without the arms" paints the sweater where the arms were; the areas of the chest and the pelvis that her near arm covers take
that paint, everything she painted that shows stays hers.

    /usr/bin/python3 -I examples/character-parts-lab/tools/optd/hidden.py EDIT.jpg [--name no_arms] [--out DIR]

1. Registration as cut.py's (register.py: affine, on the edit's own paper, the removed parts and the regions next to them left out),
   refused the same way when the edit is not her figure.
2. The images rig v2 draws for the torso: the stand-ins chest and pelvis (art/standins/, tools/make_standins.py: her torso split
   at the waist, the pelvis with a seat from her near thigh). Their covered area: where the removed parts (her near upper arm and
   forearm; the shoulder cap's stand-in, a copy of their paint, with them) lie over them in her drawing, 2 px grown, less what
   the scarf covers there too.
3. In the covered area, where the edit shows paint at least 4 px inside its own silhouette (its outline is not fill), the edit's
   colour, matched to her sweater (per channel a gain about the paper fitted on the visible sweater round it) and feathered over
   2 px into hers; her alpha everywhere (the outline she drew is the part's outline).
4. Written to DIR/<name>/ (default $SCRATCH/optd/parts; never art/ or characters/): chest.png and pelvis.png (straight RGBA, at
   the stand-ins' boxes), hidden.json (the registration, the areas filled, the palette difference of the new paint to her visible
   sweater) and check.png (her stand-in | the filled one, each over a flat grey so the covered area shows).
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cut  # noqa: E402
import imops  # noqa: E402
import reference  # noqa: E402
import register  # noqa: E402

LAB = reference.LAB
STANDINS = LAB / "art" / "standins"
REMOVED = ["uarm_near", "farm_near", "hand_near", "uarm_far", "farm_far", "hand_far"]   # what the edit left out
COVERING = ["uarm_near", "farm_near"]                                                   # what lies over the torso in her drawing
TARGETS = ["chest", "pelvis"]


def standin(ref, key):
    meta = json.loads((STANDINS / "parts.json").read_text())["images"][key]
    a = np.zeros((ref.h, ref.w, 4))
    x0, y0, x1, y1 = meta["bbox"]
    im = np.asarray(Image.open(STANDINS / f"{key}.png").convert("RGBA"), np.float64) / 255
    im[..., :3] *= im[..., 3:4]
    a[y0 - ref.oy:y1 - ref.oy, x0 - ref.ox:x1 - ref.ox] = im
    return a, meta["bbox"]


def run(edit, name="no_arms", out=None, log=print, write=True, ref=None):
    ref = ref or reference.Reference()
    E = imops.load_rgb(edit) if isinstance(edit, (str, Path)) else np.asarray(edit, np.float64)
    src = {"file": Path(edit).name, "sha256": hashlib.sha256(Path(edit).read_bytes()).hexdigest()} if isinstance(edit, (str, Path)) else {"file": None}
    src["size"] = [int(E.shape[1]), int(E.shape[0])]
    allc = ref.composite(ref.order)
    removed = np.zeros((ref.h, ref.w), bool)
    for n in REMOVED:
        removed |= ref.layer(n)[..., 3] > 0.02
    reg = register.register(allc, E, imops.dilate(removed, 16))
    res = {"format": "longroad-optd-hidden", "version": 1, "name": name, "source": src,
           "registration": {"accepted": reg.accepted, "reasons": reg.reasons, **reg.metrics}, "images": {}, "warnings": []}
    out_dir = reference.safe_out(Path(out) if out else cut.default_parts_dir()) / name
    if write:
        out_dir.mkdir(parents=True, exist_ok=True)
    if not reg.accepted:
        log(f"refused: {'; '.join(reg.reasons)}")
        if write:
            (out_dir / "refused.json").write_text(json.dumps(res, indent=1))
        return res
    m = reg.metrics
    log(f"registered ({m['model']}): scale {m['scale_x']:.4f} x {m['scale_y']:.4f}; residual {m['residual_median_px']} px median over "
        f"{m['patches']} patches ({m['patches_consistent']:.0%} consistent); silhouette IoU {m['silhouette_iou']:.3f}")
    paper = reg.paper_edit
    C, R = reg.warped, reg.ref
    cover = np.zeros_like(removed)
    for n in COVERING:
        cover |= ref.layer(n)[..., 3] > 0.02
    cover = imops.dilate(cover, 2)
    # what else lies over the torso in her drawing (the scarf) stays hers: the edit draws it there too, and it covers it anyway
    for n in ("scarf_tail", "scarf_collar"):
        cover &= ~(ref.layer(n)[..., 3] > 0.02)
    # the edit's paint 4 px inside its own silhouette: its outline, where it draws the torso narrower than hers, is not fill
    paint = imops.erode(~cut.paper_region(C, paper), 4)
    tiles, cut_layers = [], {}
    for key in TARGETS:
        S, box = standin(ref, key)
        sa = S[..., 3]
        visible = (sa > 0.5) & ~cover
        sample = visible & imops.erode(sa > 0.5, 4) & reg.inside
        Cm, info, _ = cut.colour_match(C, R, sample, paper)
        fill = cover & (sa > 0.02) & paint & reg.inside
        w = np.clip(imops.blur(fill.astype(np.float64), 1.0) * 1.3, 0, 1) * (sa > 0.02)
        her = cut.straight(S)
        rgb = w[..., None] * Cm + (1 - w[..., None]) * her
        A = np.concatenate([rgb * sa[..., None], sa[..., None]], -1)
        A[sa <= 0] = 0
        cut_layers[key] = A
        new = (w > 0.5) & (sa > 0.9)
        pal = cut.palette_de(Cm[new], her[visible & (sa > 0.9)])
        x0, y0, x1, y1 = box
        crop = A[y0 - ref.oy:y1 - ref.oy, x0 - ref.ox:x1 - ref.ox]
        im = Image.fromarray(imops.to_uint8(np.concatenate([cut.straight(crop), crop[..., 3:4]], -1)), "RGBA")
        covered = int(((sa > 0.5) & cover).sum())
        filled = int(((sa > 0.5) & fill).sum())
        res["images"][key] = {"bbox": box, "file": f"{key}.png", "covered_px": covered, "filled_px": filled, "colour": info,
                              "palette_delta_e": pal,
                              "from": f"her stand-in {key} (tools/make_standins.py) with the area her near arm covers ({filled} of {covered} px) "
                                      f"painted from {src['file'] or 'an array'}, colour-matched"}
        if covered and filled < 0.6 * covered:
            res["warnings"].append(f"{key}: only {filled} of the {covered} covered px show paint in the edit; the rest stays hers")
        if write:
            im.save(out_dir / f"{key}.png")
        log(f"  {key}: bbox {box}, {filled} of {covered} covered px filled" + (f"; palette delta E {pal['mean']} mean / {pal['p95']} p95 against her visible sweater" if pal else ""))
        grey = Image.new("RGBA", im.size, (150, 150, 150, 255))
        before = Image.open(STANDINS / f"{key}.png").convert("RGBA")
        b2 = grey.copy()
        b2.alpha_composite(before)
        a2 = grey.copy()
        a2.alpha_composite(im)
        tiles += [b2, a2]
    for wmsg in res["warnings"]:
        log(f"warning: {wmsg}")
    if write:
        H = max(t.height for t in tiles)
        sheet = Image.new("RGBA", (sum(t.width + 10 for t in tiles), H), (248, 244, 234, 255))
        x = 0
        for t in tiles:
            sheet.alpha_composite(t, (x, 0))
            x += t.width + 10
        sheet.save(out_dir / "check.png")
        (out_dir / "hidden.json").write_text(json.dumps(res, indent=1))
        log(f"wrote {out_dir}")
    res["cut_layers"] = cut_layers
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("edit")
    ap.add_argument("--name", default="no_arms")
    ap.add_argument("--out")
    a = ap.parse_args()
    res = run(a.edit, a.name, a.out)
    if not res["registration"]["accepted"]:
        sys.exit("refused: the edit does not register to the reference boy, nothing cut. " + " ".join(r + "." for r in res["registration"]["reasons"]))


if __name__ == "__main__":
    main()
