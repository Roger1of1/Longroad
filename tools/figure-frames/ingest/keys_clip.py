#!/usr/bin/env python3
"""Key drawings played pose to pose: each generated key still, registered on its own, held from its time to the next key's.

    python3 -I tools/figure-frames/ingest/keys_clip.py --kit KIT_DIR --keys KEYS_DIR --out OUT_DIR [--background blue]

KEYS_DIR holds the generated keys as `KNN-<name>.<jpeg|jpg|png>` (NN the kit's key index in `keys.json`; a file whose name
says FAILED or rejected is skipped, and so is a key with no file). Each key is ingested on its own (ingest.py --stills on a
folder holding just that file, `--source-start` its time in the export), since each is a separate generation drawn at its
own size in its frame: one scale to the blocking's height at that moment, the feet or the seat on the blocking's ground,
and measured by rulers.py against the blocking's frame at that moment. Nothing is blended, morphed or drawn in between.

Writes OUT_DIR/KNN/ (each key's ingest and rulers), OUT_DIR/keys.json (format longroad-figure-keys/1: every key's time,
name, cell box in the atlas, registration and rulers; and the jumps between neighbours: how much a key's head size and
foot position change against the blocking's own change), OUT_DIR/atlas-0.png, and OUT_DIR/pairs/KNN.jpg (the drawing
cut out on paper beside the kit's mannequin pose, both at the same height, for looking at large).
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402
import ingest  # noqa: E402
import matte as matting  # noqa: E402

PY = [sys.executable, "-I"]
PAPER = (247, 243, 236)
FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"
PAIR_HEIGHT = 900


def clip_for(kit: dict, t: float) -> str:
    """The kit's 12 fps sequence holding the export second `t` (the rest before the up, the down before the rest)."""
    for name in ("down", "rest", "up"):
        c = kit["clips"].get(name)
        if c and c["start"] - 1e-6 <= t < c["end"]:
            return name
    return min(kit["clips"], key=lambda n: abs(kit["clips"][n]["start"] - t))


def head_and_feet(alpha: np.ndarray, standing_px: float):
    """The head's width (the top fifth of the standing height; px) and the lowest band's middle x (px) of a silhouette."""
    solid = alpha > 0.5
    ys = np.nonzero(solid.any(axis=1))[0]
    if not len(ys):
        return None, None
    top, bottom = ys[0], ys[-1]
    head = solid[top:int(top + 0.2 * standing_px)]
    xs = np.nonzero(head.any(axis=0))[0]
    low = solid[int(bottom - 0.06 * standing_px):bottom + 1]
    fx = np.nonzero(low)[1]
    return float(xs.max() - xs.min() + 1), float(fx.mean())


def figure_crop(rgba: Image.Image, margin: float = 0.04) -> Image.Image:
    box = rgba.getchannel("A").point(lambda v: 255 if v > 64 else 0).getbbox()
    m = int(margin * (box[3] - box[1]))
    return rgba.crop((box[0] - m, box[1] - m, box[2] + m, box[3] + m))


def mannequin_crop(path: Path, ground_y: float) -> Image.Image:
    rgb = np.asarray(Image.open(path).convert("RGB"))
    above = rgb[:int(ground_y) - 3]
    ink = (above < 245).any(axis=2)
    ys, xs = np.nonzero(ink)
    h = ys.max() - ys.min()
    m = int(0.04 * h)
    return Image.fromarray(rgb).crop((xs.min() - m, ys.min() - m, xs.max() + m, ys.max() + m))


def pair_image(drawing: Image.Image, mannequin: Image.Image, title: str) -> Image.Image:
    font = ImageFont.truetype(FONT, 30)
    h = PAIR_HEIGHT
    d = drawing.resize((max(1, round(drawing.width * h / drawing.height)), h), Image.LANCZOS)
    mq = mannequin.resize((max(1, round(mannequin.width * h / mannequin.height)), h), Image.LANCZOS)
    out = Image.new("RGB", (d.width + mq.width + 60, h + 70), PAPER)
    paper = Image.new("RGBA", d.size, PAPER + (255,))
    paper.alpha_composite(d)
    out.paste(paper.convert("RGB"), (20, 60))
    out.paste(mq, (d.width + 40, 60))
    draw = ImageDraw.Draw(out)
    draw.text((20, 14), title, fill=(60, 45, 35), font=font)
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--kit", type=Path, required=True)
    parser.add_argument("--keys", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--background", default="blue", choices=["white", "blue", "green"])
    args = parser.parse_args()
    kit = fflib.load_kit(args.kit)
    kit_keys = json.loads((args.kit / "keys.json").read_text())
    kit_keys = kit_keys["keys"] if isinstance(kit_keys, dict) else kit_keys
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    files = {}
    for f in sorted(args.keys.iterdir()):
        m = re.match(r"K(\d+)-", f.name)
        if m and f.suffix.lower() in (".jpeg", ".jpg", ".png") and not re.search(r"FAILED|rejected", f.name, re.I):
            files.setdefault(int(m.group(1)), f)
    standing_px = ingest.FIGURE_PT * ingest.PAGE_PX_PER_PT
    keys, cells, skipped = [], [], []
    for k in kit_keys:
        index, name, t = int(k["index"]), k["name"], float(k["t"])
        tag = f"K{index:02d}"
        f = files.get(index)
        if f is None:
            skipped.append(dict(index=index, name=name, t=t, why="no usable drawing"))
            print(f"keys: {tag} {name}: no usable drawing, skipped")
            continue
        clip = clip_for(kit, t)
        work = out / tag
        still = out / "in" / tag
        if still.exists():
            shutil.rmtree(still)
        still.mkdir(parents=True)
        shutil.copyfile(f, still / f.name)
        subprocess.run([*PY, str(HERE / "ingest.py"), "--kit", str(args.kit), "--clip", clip, "--stills", str(still),
                        "--background", args.background, "--source-start", str(t), "--out", str(work)],
                       check=True, capture_output=True)
        subprocess.run([*PY, str(HERE / "rulers.py"), str(work), "--kit", str(args.kit), "--sheet", "--offsets", "0"],
                       check=True, capture_output=True)
        c = json.loads((work / "clip.json").read_text())
        r = json.loads((work / "rulers.json").read_text())
        frame = Image.open(work / "frames" / "0000.png").convert("RGBA")
        alpha = np.asarray(frame.getchannel("A"), np.float32) / 255
        block = ingest.blocking_cell(kit, clip, c["blocking"]["firstBlockingFrame"])
        head, feet = head_and_feet(alpha, standing_px)
        bhead, bfeet = head_and_feet(block[..., 3], standing_px) if block is not None else (None, None)
        box = frame.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
        cells.append(frame.crop(box))
        f0 = r["frames"][0]
        keys.append(dict(index=index, tag=tag, name=name, t=t, clip=clip, source=f.name, sha256=fflib.sha256(f),
                         box=list(box), scale=c["registration"]["scale"], mode=c["registration"]["mode"],
                         headPx=head, blockingHeadPx=bhead, feetX=feet, blockingFeetX=bfeet,
                         rulers=dict(iou=f0.get("iou"), colourWorst=f0.get("colourWorst"),
                                     colourWorstGarment=f0.get("colourWorstGarment"), garmentsLost=f0.get("garmentsLost"),
                                     colour={g: v["vsBlocking"] for g, v in (f0.get("colour") or {}).items()},
                                     faceDeviation=f0.get("faceDeviation"), contactPt=f0.get("contactVsBlockingPt"),
                                     edgeWidth=f0.get("edgeWidth"), missing=f0.get("missing"), extra=f0.get("extra"),
                                     flags=f0.get("flags"))))
        # the pair for looking at large: the drawing cut out at its full resolution beside the mannequin
        rgb = np.asarray(Image.open(f).convert("RGB"))
        cut, _ = matting.matte(rgb, background=args.background)
        drawing = figure_crop(fflib.to_image(cut))
        mk = next((args.kit / "mannequin").glob(f"key-{index:02d}-*.png"), None)
        mq = mannequin_crop(mk, kit["ground_y"]) if mk else Image.new("RGB", (10, 10), PAPER)
        (out / "pairs").mkdir(exist_ok=True)
        pair_image(drawing, mq, f"{tag} {name}  {t:.2f} s").save(out / "pairs" / f"{tag}.jpg", quality=88)
        print(f"keys: {tag} {name} at {t:.2f} s ({clip}): scale {c['registration']['scale']:.4f}, IoU {f0.get('iou')}")

    # jumps between neighbours: the change of head size and foot position from one key to the next, against the
    # blocking's own change over the same step (what the drawing adds); in points on the phone
    for a, b in zip(keys, keys[1:]):
        jump = {}
        if a["headPx"] and b["headPx"] and a["blockingHeadPx"] and b["blockingHeadPx"]:
            jump["headSize"] = round((b["headPx"] / a["headPx"]) / (b["blockingHeadPx"] / a["blockingHeadPx"]) - 1, 4)
        if None not in (a["feetX"], b["feetX"], a["blockingFeetX"], b["blockingFeetX"]):
            jump["feetPt"] = round(((b["feetX"] - a["feetX"]) - (b["blockingFeetX"] - a["blockingFeetX"]))
                                   / ingest.PAGE_PX_PER_PT, 2)
        b["jumpFromPrevious"] = jump
    places, size = ingest.pack([c.size for c in cells])
    atlas = Image.new("RGBA", size, (0, 0, 0, 0))
    for c, p, k in zip(cells, places, keys):
        atlas.paste(c, p)
        k["atlas"] = [0, p[0], p[1], c.size[0], c.size[1], k["box"][0], k["box"][1]]
    fflib.save_png(atlas, out / "atlas-0.png")
    first = json.loads((out / keys[0]["tag"] / "clip.json").read_text())
    doc = dict(format="longroad-figure-keys/1", kind="keys", background=args.background,
               note="Generated key drawings held pose to pose at their times in the export (kit keys.json); nothing in "
                    "between. Each key registered on its own (its own scale to the blocking's height at its moment).",
               pxPerPoint=first["pxPerPoint"], cell=first["cell"], anchor=first["anchor"], sheets=["atlas-0.png"],
               keys=keys, skipped=skipped)
    fflib.write_json(doc, out / "keys.json")
    print(f"keys: {len(keys)} drawings, {len(skipped)} skipped -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
