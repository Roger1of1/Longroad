#!/usr/bin/env python3
"""Characters: another body (another age, another build) for the same rig, clips and poses. One command per step:

    /usr/bin/python3 examples/character-parts-lab/tools/character.py add longroad-old.psd --name old --title 老人 --age old
    /usr/bin/python3 examples/character-parts-lab/tools/character.py add delivery-folder/ --name old ...   # PNGs named by layer
    /usr/bin/python3 examples/character-parts-lab/tools/character.py add figure.psd --map deliveries/old/layers.json \
        --landmarks deliveries/old/landmarks.json --name old --title 老人 --age old       # an unnamed Procreate export
    /usr/bin/python3 examples/character-parts-lab/tools/character.py check old      # the report and characters/old/check.png
    /usr/bin/python3 examples/character-parts-lab/tools/character.py list

`add` reads the layers by name as the delivery contract says (docs/ui-artist/parts-v2-spec.md, sections 3-8; several PSDs on one
canvas allowed), composites groups, turns the `pivots` dots into the skeleton's landmarks, cuts the parts with their boxes,
validates (spec section 7: missing slots, joint ends too short, pivots missing, holes, far limbs shorter than near ones), makes
stand-ins for the step 2 images the delivery lacks (tools/make_standins.py), and writes characters/<id>/: the parts (<key>.png,
parts.json), landmarks.json, standins/, and character.json (title, age, its walk and default style, the proportions the rig
measures). Then it registers the body in characters/index.json. Nothing is written when the delivery has errors.

`check` validates the stored art again, measures the body against the reference, plays every clip in clips/ and every pose in
clips/poses.json on it with the motion lints (planted feet, the ground and the seat), and draws one contact image: the parts
reassembled at rest with the pivots and the skeleton, and the body in a few key poses beside the reference figure
(characters/<id>/check.jpg).

The reference figure (`young`, the first PSD's art in art/, which many tools read) is registered like the others; the clips and
walk-variants.json are written in its units, and the rig retargets them to every other body (clips/FORMAT.md, "Characters and
retargeting"). The full flow, what to deliver and what a flat drawing can do: docs/handoffs/characters.md. Needs Pillow and NumPy
(and Node with Playwright and Chromium for `check`'s lints and image). Build-time only, never shipped.
"""
import argparse
import datetime
import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extract_psd  # noqa: E402
import make_standins  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / "characters"
INDEX = CHARS / "index.json"
AGES = ["child", "young", "middle", "old"]
AGE_TITLE = {"child": "儿童", "young": "年轻", "middle": "中年", "old": "老年"}
# The default style per age: the spirit the figure walks with (lab/rig.js SPIRIT: 0 Go, 1 Steady, 2 Care, 3 Recover) and the
# clips' tempo (1 plays them as written; 1.15 takes 15 % longer). character.json may change both.
STYLE = {"child": {"spirit": 1, "tempo": 0.95}, "young": {"spirit": 1, "tempo": 1}, "middle": {"spirit": 1, "tempo": 1.05},
         "old": {"spirit": 1, "tempo": 1.15}}


def registry():
    return json.loads(INDEX.read_text()) if INDEX.exists() else {"format": "longroad-characters", "version": 1, "default": "young", "characters": []}


def save_registry(reg):
    reg["characters"].sort(key=lambda c: (c["id"] != reg["default"], c.get("testOnly", False), c["id"]))
    INDEX.write_text(json.dumps(reg, indent=1, ensure_ascii=False) + "\n")


def walks():
    return json.loads((ROOT / "walk-variants.json").read_text())


def node(*args):
    """Runs tools/character_check.js; returns its stdout, or None when Node (or Playwright) is not there."""
    try:
        r = subprocess.run(["node", str(ROOT / "tools" / "character_check.js"), *args], capture_output=True, text=True, cwd=ROOT)
    except FileNotFoundError:
        return None
    if r.returncode not in (0, 1):
        sys.stderr.write(r.stderr)
        return None
    return r.stdout


def measure(cid):
    out = node("measure", cid)
    return json.loads(out) if out else None


def describe(m):
    """The measures in one plain line."""
    r = m["ratios"]
    lean = m.get("restLeanDeg")
    stoop = f"; drawn lean against the reference: pelvis {lean[0]:+.0f}°, chest {lean[1]:+.0f}°, neck {lean[2]:+.0f}°" if lean else ""
    return (f"{m['heightPx']:.0f} px tall ({r['height']:.2f} of the reference), {m['headsTall']:.1f} heads tall; legs {r['leg']:.2f}, "
            f"torso {r['torso']:.2f}, arms {r['arm']:.2f}, head {r['head']:.2f} of the reference's{stoop}")


def rel(path):
    """A path as recorded in character.json: relative to the lab when it is inside it."""
    p = Path(path).resolve()
    try:
        return str(p.relative_to(ROOT))
    except ValueError:
        return p.name


def add(a):
    if a.age not in AGES:
        sys.exit(f"--age is one of {', '.join(AGES)}")
    if not extract_psd.NAME.match(a.name):
        sys.exit("--name is lower_snake_case (it names the folder and the registry entry)")
    reg = registry()
    if a.name == reg["default"]:
        sys.exit(f"'{a.name}' is the reference figure (art/); give the new body another name")
    out = CHARS / a.name
    if out.exists() and not a.replace:
        sys.exit(f"{out} exists: pass --replace to import over it")
    # --replace keeps what was set on the body after its import (the prop it holds, its stand) unless the delivery changes it
    a.keep = json.loads((out / "character.json").read_text()) if a.replace and (out / "character.json").exists() else None
    rep = extract_psd.Report()
    images, lm, scale = extract_psd.extract(a.inputs, rep, extract_psd.read_map(a.map) if a.map else None, a.landmarks)
    print(f"Read {', '.join(Path(p).name for p in a.inputs)}: {len(images)} images, {len(lm)} landmarks.")
    for line in rep.lines():
        print(f"  {line}")
    if rep.errors:
        sys.exit(f"Not added: {len(rep.errors)} errors (above). Fix the delivery and run add again.")
    if out.exists():
        shutil.rmtree(out)
    extract_psd.write(out, images, lm, extract_psd.CANVAS)
    st, manifest = make_standins.build_character(out)
    make_standins.write_standins(out / "standins", st, manifest)
    W = walks()
    walk = a.walk or W.get("byAge", {}).get(a.age) or W.get("chosen")
    if walk not in W["variants"]:
        sys.exit(f"walk '{walk}' is not in walk-variants.json ({', '.join(W['variants'])})")
    info = {
        "format": "longroad-character", "version": 1, "id": a.name, "title": a.title or a.name, "age": a.age,
        **({"testOnly": True} if a.test_only else {}),
        "note": a.note or "",
        **({"family": a.family} if a.family else {}),
        "art": ".",
        "walk": walk,
        "style": dict(STYLE[a.age]),
        "stand": {},
        "source": {"files": [Path(p).name for p in a.inputs], "imported": datetime.date.today().isoformat(),
                   **({"layerMap": rel(a.map)} if a.map else {}), **({"landmarks": rel(a.landmarks)} if a.landmarks else {}),
                   "warnings": len(rep.warnings), "standIns": sorted(st)},
    }
    if a.keep:   # keys an earlier import (or a person) set that the delivery does not give: `holds`, `stand`, `style`, `note`
        old = a.keep
        for k in ("holds", "stand", "style", "note", "family", "walk"):
            if k in old and (k not in info or k in ("holds", "stand") or (k == "note" and not a.note)):
                info[k] = old[k]
    (out / "character.json").write_text(json.dumps(info, indent=1, ensure_ascii=False) + "\n")
    reg["characters"] = [c for c in reg["characters"] if c["id"] != a.name]
    reg["characters"].append({"id": a.name, "title": info["title"], "age": a.age, "dir": f"characters/{a.name}", **({"testOnly": True} if a.test_only else {})})
    save_registry(reg)
    m = measure(a.name)
    if m:
        info["measured"] = m
        (out / "character.json").write_text(json.dumps(info, indent=1, ensure_ascii=False) + "\n")
    print(f"Added {a.name} ({info['title']}, {AGE_TITLE[a.age]}) in {out.relative_to(ROOT)}: {len(images)} images from the delivery, "
          f"{len(st)} stand-ins for what it lacks ({', '.join(sorted(st)) or 'none'}).")
    if m:
        print(f"  Measured: {describe(m)}.")
    print(f"  Walk: {walk} ({W['variants'][walk].get('caption', '')}); style: spirit {info['style']['spirit']}, clips at tempo {info['style']['tempo']}.")
    print(f"  Next: /usr/bin/python3 examples/character-parts-lab/tools/character.py check {a.name}")


def update(cid, patch):
    """Merges patch into characters/<id>/character.json (top-level keys) and measures the body again."""
    f = CHARS / cid / "character.json"
    info = {**json.loads(f.read_text()), **patch}
    f.write_text(json.dumps(info, indent=1, ensure_ascii=False) + "\n")
    m = measure(cid)
    if m:
        info["measured"] = m
        f.write_text(json.dumps(info, indent=1, ensure_ascii=False) + "\n")
    return info


def check(a):
    reg = registry()
    entry = next((c for c in reg["characters"] if c["id"] == a.id), None)
    if not entry:
        sys.exit(f"no character '{a.id}' (list: {', '.join(c['id'] for c in reg['characters'])})")
    d = ROOT / entry["dir"]
    info = json.loads((d / "character.json").read_text())
    art = (d / info.get("art", ".")).resolve()
    print(f"{a.id}: {info['title']} ({AGE_TITLE.get(info['age'], info['age'])}){' — TEST-ONLY' if info.get('testOnly') else ''}; art in {art.relative_to(ROOT)}")
    # The art as stored: its images (and stand-ins) and landmarks, validated again
    meta = json.loads((art / "parts.json").read_text())
    import numpy as np
    from PIL import Image
    boxes = meta.get("images") or meta.get("parts")
    images = {k: (np.asarray(Image.open(art / f"{k}.png").convert("RGBA")), v["bbox"]) for k, v in boxes.items()}
    lm = json.loads((art / "landmarks.json").read_text())
    rep = extract_psd.Report()
    scale = (max(lm["heelN"][1], lm["toeN"][1]) - lm.get("crown", [0, 288])[1]) / 1168
    extract_psd.validate(images, lm, rep, scale)
    sp = art / "standins" / "parts.json"
    if sp.exists() and art != ROOT / "art":
        st, manifest = make_standins.build_character(art)
        bad = make_standins.check_standins(art / "standins", st, manifest)
        (rep.warnings if bad else rep.notes).append("stand-ins differ from a rebuild: run make_standins.py --dir" if bad else f"{len(st)} stand-ins up to date")
    print(f"  Art: {len(images)} images, {len(lm)} landmarks; {len(rep.errors)} errors, {len(rep.warnings)} warnings.")
    for line in rep.lines():
        print(f"    {line}")
    m = measure(a.id)
    if m:
        print(f"  Measured: {describe(m)}.")
        print(f"  Walk: {info.get('walk')}; the clips at tempo {info.get('style', {}).get('tempo', 1)}.")
    lint = node("lint", a.id, *(["--quiet"] if a.quiet else []))
    if lint is None:
        print("  Lints: skipped (no Node)")
    else:
        print("  " + lint.rstrip().replace("\n", "\n  "))
    img = node("image", a.id, str(d / "check.jpg"))
    if img:
        print("  " + img.strip())
    bad = bool(rep.errors) or (lint is not None and "FAIL" in lint)
    sys.exit(1 if bad else 0)


def list_(a):
    reg = registry()
    W = walks()
    print(f"{len(reg['characters'])} characters (characters/index.json; the reference: {reg['default']})")
    for c in reg["characters"]:
        info = json.loads((ROOT / c["dir"] / "character.json").read_text())
        walk = info.get("walk")
        print(f"  {c['id']:<12} {info['title']:<10} {AGE_TITLE.get(info['age'], info['age']):<4} walk {walk} ({W['variants'].get(walk, {}).get('caption', '?')})"
              f"{'  TEST-ONLY' if info.get('testOnly') else ''}{'  reference' if c['id'] == reg['default'] else ''}  {c['dir']}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("add", help="import a body from a PSD (or several) or a folder of PNGs named by layer")
    p.add_argument("inputs", nargs="+")
    p.add_argument("--name", required=True, help="the id: lower_snake_case")
    p.add_argument("--title", help="a Chinese title for people (default: the id)")
    p.add_argument("--age", default="young", help="child, young, middle or old: picks the default walk and style")
    p.add_argument("--walk", help="a walk-variants.json variant instead of the age's")
    p.add_argument("--note", help="a note kept in character.json")
    p.add_argument("--family", help="the figure this body is an age of (default first: the reference's family)")
    p.add_argument("--map", help="a layer map (longroad-layer-map) for a PSD whose layers are not named as parts")
    p.add_argument("--landmarks", help="the skeleton's landmarks (JSON, canvas px) for a delivery without a pivots layer")
    p.add_argument("--test-only", action="store_true", help="mark it TEST-ONLY (never shipped)")
    p.add_argument("--replace", action="store_true", help="import over an existing character of that name")
    p.set_defaults(fn=add)
    p = sub.add_parser("check", help="validate, measure, lint every clip and pose on the body, draw the contact image")
    p.add_argument("id")
    p.add_argument("--quiet", action="store_true", help="list lint errors only")
    p.set_defaults(fn=check)
    p = sub.add_parser("list", help="the registered characters")
    p.set_defaults(fn=list_)
    a = ap.parse_args()
    a.fn(a)


if __name__ == "__main__":
    main()
