#!/usr/bin/env python3
"""The reference boy for option D (docs/research/2026-11-14-option-d-prototype.md): the image Roger edits in Dreamina.

    /usr/bin/python3 examples/character-parts-lab/tools/optd/reference.py [--out DIR]    # DIR/boy-reference.png and .json
    /usr/bin/python3 examples/character-parts-lab/tools/optd/reference.py --check FILE   # exit 1 unless FILE has the same pixels

The illustrator's 20 original parts (art/original/<part>.png, exactly as she painted them) are placed at their art/parts.json boxes
on a transparent canvas of the PSD's size, in ascending layerIndex (a higher layer on top), with Pillow's alpha compositing; the
canvas is cropped to the figure's bounds plus 120 px, padded to 3:4 about its centre (PSD box (349, 168, 1405, 1576)), and
flattened on white: 1056 x 1408 px. The json records the crop box in PSD px and the size. Deterministic: the same parts give the
same bytes. The default output folder is $SCRATCH/optd/ when SCRATCH is set, else the lab's build/optd/ (ignored by git); never
art/ or characters/.

The cutter (cut.py) rebuilds the same image in memory, with the parts as layers in the crop's window (Reference), so an edit can be
compared with what lies under and over each part.
"""
import argparse
import json
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image

LAB = Path(__file__).resolve().parents[2]
ART = LAB / "art"
ORIGINAL = ART / "original"
PAD = 120               # px of paper round the figure's bounds
ASPECT = (3, 4)         # width : height of the reference


def default_out():
    """$SCRATCH/optd when SCRATCH is set, else the lab's build/optd (ignored by git)."""
    s = os.environ.get("SCRATCH")
    return Path(s) / "optd" if s else LAB / "build" / "optd"


def safe_out(path):
    """Refuse an output folder inside art/ or characters/ (generated images never go there)."""
    p = Path(path).resolve()
    for bad in (ART.resolve(), (LAB / "characters").resolve()):
        if p == bad or bad in p.parents:
            sys.exit(f"refusing to write into {bad}: generated images and parts cut from them stay outside art/ and characters/")
    return p


def crop_box(parts):
    """The figure's bounds plus PAD, padded to ASPECT about the centre (PSD px, exclusive ends)."""
    x0 = min(p["bbox"][0] for p in parts.values()) - PAD
    y0 = min(p["bbox"][1] for p in parts.values()) - PAD
    x1 = max(p["bbox"][2] for p in parts.values()) + PAD
    y1 = max(p["bbox"][3] for p in parts.values()) + PAD
    w, h = x1 - x0, y1 - y0
    if w * ASPECT[1] < h * ASPECT[0]:
        pad = -(-h * ASPECT[0] // ASPECT[1]) - w
        x0, x1 = x0 - pad // 2, x1 + pad - pad // 2
    else:
        pad = -(-w * ASPECT[1] // ASPECT[0]) - h
        y0, y1 = y0 - pad // 2, y1 + pad - pad // 2
    return [x0, y0, x1, y1]


class Reference:
    """The reference's parts as layers in the crop's window. Arrays are indexed [y - oy, x - ox] in PSD px (ox, oy: the crop's
    top-left); layer(name) is premultiplied float RGBA; order is back to front."""

    def __init__(self, art=ORIGINAL, meta_path=ART / "parts.json"):
        meta = json.loads(Path(meta_path).read_text())
        self.art = Path(art)
        self.canvas = meta["canvas"]
        self.parts = meta["parts"]
        self.order = sorted(self.parts, key=lambda k: self.parts[k]["layerIndex"])
        self.box = crop_box(self.parts)
        self.ox, self.oy = self.box[0], self.box[1]
        self.w, self.h = self.box[2] - self.box[0], self.box[3] - self.box[1]
        self._layers = {}

    def image(self):
        """The reference as Roger uploads it (PIL RGB), composited exactly as the first one was made."""
        W, H = self.canvas
        cv = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for name in self.order:
            im = Image.open(self.art / f"{name}.png").convert("RGBA")
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            layer.paste(im, tuple(self.parts[name]["bbox"][:2]))
            cv = Image.alpha_composite(cv, layer)
        c = cv.crop(tuple(self.box))
        return Image.alpha_composite(Image.new("RGBA", c.size, (255, 255, 255, 255)), c).convert("RGB")

    def rgb(self):
        return np.asarray(self.image(), np.float64) / 255.0

    def layer(self, name):
        if name not in self._layers:
            a = np.zeros((self.h, self.w, 4), np.float64)
            x0, y0, x1, y1 = self.parts[name]["bbox"]
            im = np.asarray(Image.open(self.art / f"{name}.png").convert("RGBA"), np.float64) / 255.0
            im[..., :3] *= im[..., 3:4]
            a[y0 - self.oy:y1 - self.oy, x0 - self.ox:x1 - self.ox] = im
            self._layers[name] = a
        return self._layers[name]

    def composite(self, names):
        """The named layers in PSD order, premultiplied float RGBA (transparent where none is)."""
        out = np.zeros((self.h, self.w, 4), np.float64)
        for n in self.order:
            if n in names:
                L = self.layer(n)
                out = L + out * (1 - L[..., 3:4])
        return out

    def below(self, index):
        return [n for n in self.order if self.parts[n]["layerIndex"] < index]

    def above(self, index):
        return [n for n in self.order if self.parts[n]["layerIndex"] > index]

    def info(self):
        return {"crop_box_psd": self.box, "size": [self.w, self.h]}


def on_white(premult):
    """A premultiplied float RGBA composite flattened on white -> float RGB."""
    return premult[..., :3] + (1 - premult[..., 3:4])


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--out", help="output folder (default $SCRATCH/optd or build/optd)")
    ap.add_argument("--check", help="compare with this reference image; exit 1 if any pixel differs")
    a = ap.parse_args()
    ref = Reference()
    im = ref.image()
    if a.check:
        other = Image.open(a.check).convert("RGB")
        same = other.size == im.size and np.array_equal(np.asarray(other), np.asarray(im))
        print(f"{a.check}: {'same pixels' if same else 'DIFFERENT'} ({im.size[0]} x {im.size[1]}, crop {ref.box})")
        sys.exit(0 if same else 1)
    out = safe_out(a.out or default_out())
    out.mkdir(parents=True, exist_ok=True)
    im.save(out / "boy-reference.png")
    (out / "boy-reference.json").write_text(json.dumps(ref.info()))
    print(f"wrote {out / 'boy-reference.png'} ({im.size[0]} x {im.size[1]}) and boy-reference.json (crop {ref.box})")


if __name__ == "__main__":
    main()
