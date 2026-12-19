#!/usr/bin/env python3
"""Lays the option D cuts out as one lab-only art override in the stand-ins' format, which tools/load_art.js lays over the art
with { override: dir } or LONGROAD_ART_OVERRIDE=dir (tools/optd/preview.js uses it for the "after" renders).

    /usr/bin/python3 -I examples/character-parts-lab/tools/optd/assemble.py [--parts DIR] [--out DIR] [--use yawn=features,...]

Reads DIR (default $SCRATCH/optd/parts): each face cut DIR/<name>/cut.json (cut.py), DIR/hands/hands.json (hands.py) and
DIR/<name>/hidden.json (hidden.py). From each face cut it takes the recommended set (cut.json `recommended`; --use name=features
or name=head overrides it); a head set brings face.<name>, shown with the eye, mouth (and for a whole head the hair) hidden. Writes
OUT (default DIR/override): <key>.png, and parts.json { version 2, override: true, images { key: { bbox, from } }, slots { slot: {
default?, attachments } }, sets { name: { swaps, set, metrics } } } where sets lists, per cut, the swaps that show it and its
registration residual and palette difference, for the previews. Never art/ or characters/.
"""
import argparse
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cut  # noqa: E402
import reference  # noqa: E402


def assemble(parts, out=None, use=None, log=print):
    parts = Path(parts)
    out = reference.safe_out(Path(out) if out else parts / "override")
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    images, slots, sets = {}, {}, {}

    def add(key, src, entry, slot, att):
        shutil.copyfile(src, out / f"{key}.png")
        images[key] = {"bbox": entry["bbox"], "from": entry["from"]}
        if att is not None:
            s = slots.setdefault(slot, {"attachments": []})
            if att not in s["attachments"]:
                s["attachments"].append(att)

    for cj in sorted(parts.glob("*/cut.json")):
        C = json.loads(cj.read_text())
        name = C["name"]
        which = (use or {}).get(name, C["recommended"])
        S = C["sets"].get(which) or C["sets"]["features"]
        for key, e in S["attachments"].items():
            slot, att = key.split(".", 1)
            if slot == "face":
                slots.setdefault("face", {"default": "base", "attachments": ["base"]})
            add(key, cj.parent / e["file"], e, slot, att)
        reg = C["registration"]
        sets[name] = {"set": which, "swaps": S["swaps"], "source": C["source"].get("file"),
                      "residual_median_px": reg.get("residual_median_px"), "residual_p90_px": reg.get("residual_p90_px"),
                      "local": {k: reg.get("local", {}).get(k) for k in ("shift_px", "scale", "rotation_deg", "used")},
                      "palette_delta_e": {k: e["palette_delta_e"]["part"] for k, e in S["attachments"].items()},
                      "why": S.get("why") or ("the change stays inside her face's outline" if which == "features" else "")}
        log(f"{name}: {which} set ({', '.join(S['attachments'])}), swaps {S['swaps']}")
    hj = parts / "hands" / "hands.json"
    if hj.exists():
        H = json.loads(hj.read_text())
        for key, e in H["attachments"].items():
            slot, att = key.split(".", 1)
            add(key, hj.parent / e["file"], e, slot, att)
            sets[key] = {"set": "hands", "swaps": {slot: att}, "source": H["source"]["file"], "palette_delta_e": {key: e["palette_delta_e"]},
                         "scale": e["scale"], "length_vs_hers": e["length_vs_hers"]}
        log(f"hands: {', '.join(H['attachments'])}")
    for hj in sorted(parts.glob("*/hidden.json")):
        Hd = json.loads(hj.read_text())
        for key, e in Hd["images"].items():
            add(key, hj.parent / e["file"], e, key, None)
        reg = Hd["registration"]
        sets[Hd["name"]] = {"set": "hidden", "swaps": {}, "source": Hd["source"]["file"], "residual_median_px": reg.get("residual_median_px"),
                            "palette_delta_e": {k: e["palette_delta_e"] for k, e in Hd["images"].items()}}
        log(f"{Hd['name']}: {', '.join(Hd['images'])} (hidden areas filled)")
    meta = {"version": 2, "override": True,
            "note": "Lab-only override of generated parts (option D, docs/research/2026-11-14-option-d-prototype.md): never art/, never "
                    "shipped; tools/load_art.js lays it over the art with { override: dir } or LONGROAD_ART_OVERRIDE.",
            "images": images, "slots": slots, "sets": sets}
    (out / "parts.json").write_text(json.dumps(meta, indent=1))
    log(f"wrote {out} ({len(images)} images)")
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--parts", default=str(cut.default_parts_dir()))
    ap.add_argument("--out")
    ap.add_argument("--use", help="name=features|head, comma separated")
    a = ap.parse_args()
    assemble(a.parts, a.out, cut.parse_as(a.use))


if __name__ == "__main__":
    main()
