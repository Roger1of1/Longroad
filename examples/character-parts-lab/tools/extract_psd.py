#!/usr/bin/env python3
"""Cut the illustrator's PSD into the lab's parts (art/*.png and art/parts.json).

    python3 -m pip install psd-tools pillow numpy      # build-time tools only, never shipped
    python3 examples/character-parts-lab/tools/extract_psd.py <file.psd>

The October 2026 PSD has unnamed layers ("图层 24" …), so parts are picked by layer index in
PSDImage.descendants() order. Re-check the mapping (and art/landmarks.json, the joint positions measured
by hand on this PSD) whenever the illustrator delivers a new file; named layers per the animation plan §6
would remove this step. Reference images and sketches in the PSD are hidden layers and are not extracted.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from psd_tools import PSDImage

OUT = Path(__file__).resolve().parents[1] / "art"
# descendants() index -> part name. Near = towards the viewer; in this pose the near arm swings back.
PARTS = {15: "neck", 16: "shin_far", 17: "thigh_far", 18: "shin_near", 19: "thigh_near", 20: "shoe_near",
         21: "shoe_far", 22: "hand_near", 23: "hand_far", 24: "uarm_far", 25: "farm_far", 26: "torso",
         27: "uarm_near", 28: "farm_near", 30: "face", 31: "eye_hi", 32: "features", 33: "hair",
         34: "scarf_tail", 35: "scarf_collar"}


def main(psd_path):
    psd = PSDImage.open(psd_path)
    OUT.mkdir(exist_ok=True)
    meta = {}
    for i, layer in enumerate(psd.descendants()):
        name = PARTS.get(i)
        if not name:
            continue
        a = np.array(layer.topil().convert("RGBA"))
        if name == "torso":
            a[:, 1110:, 3] = 0  # a stray speck far right of the sweater
        ys, xs = np.nonzero(a[:, :, 3] > 8)
        x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
        Image.fromarray(a[y0:y1, x0:x1]).save(OUT / f"{name}.png")
        meta[name] = {"bbox": [x0, y0, x1, y1], "layerIndex": i}
    (OUT / "parts.json").write_text(json.dumps({"canvas": [psd.width, psd.height], "parts": meta}, indent=1) + "\n")
    print(f"{len(meta)} parts -> {OUT}")


if __name__ == "__main__":
    main(sys.argv[1])
