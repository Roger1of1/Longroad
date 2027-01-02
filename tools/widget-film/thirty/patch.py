#!/usr/bin/env python3
"""Small faults of clips that are finished, mended in the clips themselves: a part of him that a take has drawn otherwise for a picture or two is his neighbour's.

    V=<a python with OpenCV, numpy, Pillow>
    $V tools/widget-film/thirty/patch.py [CLIP ...]

The clips have been cut (cut.py) and brought to the walk's colours (the lane of the takes) before this. What a picture was before its mend is written into FOLDER/before, once, and every
mend begins from there: the tool may run as often as one likes.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cut  # noqa: E402
import raws  # noqa: E402

#: The hem of the grown-up's coat on the ground, when he has sat down: it bulges into the ground for three pictures.
HEM = ((-215, 62), (40, 62), (40, -30), (-215, -30))
#: Clip: for each picture that is mended, the neighbour, the polygon that is its (figure units: right, up), and how far the neighbour is moved for it.
PATCHES = {"middle.sit": {56: (59, HEM, (8, 2)), 57: (59, HEM, (0, 0)), 58: (59, HEM, (0, 0))}}


def read(folder: Path, k: int) -> np.ndarray:
    """A picture as it was before this tool."""
    kept = folder / "before" / f"{k:03d}.webp"
    return raws.premultiplied(np.asarray(Image.open(kept if kept.is_file() else folder / f"{k:03d}.webp").convert("RGBA")))


def area(note: dict, size: tuple[int, int], corners, soft: float) -> np.ndarray:
    (x, y), px = note["originPx"], note["pxPerUnit"]
    sheet = np.zeros(size, np.uint8)
    cv2.fillPoly(sheet, [np.round(np.array([[x + r * px, y - u * px] for r, u in corners]) * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
    return cv2.GaussianBlur(sheet.astype(np.float32) / 255, (0, 0), soft)


def main(words: list[str]) -> int:
    for word in words or list(PATCHES):
        folder = cut.CLIPS / word
        note = json.loads((folder / "build.json").read_text(encoding="utf-8"))
        made = {}
        for k, (other, corners, (right, up)) in PATCHES[word].items():
            here, there = read(folder, k), read(folder, other)
            there = cv2.warpAffine(there, np.float32([[1, 0, right * note["pxPerUnit"]], [0, 1, -up * note["pxPerUnit"]]]), here.shape[1::-1], flags=cv2.INTER_LINEAR)
            much = area(note, here.shape[:2], corners, 2.0)[..., None]
            made[k] = here * (1 - much) + there * much
        (folder / "before").mkdir(exist_ok=True)
        for k, picture in made.items():
            kept = folder / "before" / f"{k:03d}.webp"
            if not kept.is_file():
                shutil.copyfile(folder / f"{k:03d}.webp", kept)
            Image.fromarray(raws.straight(picture), "RGBA").save(folder / f"{k:03d}.webp", quality=95, alpha_quality=100, method=4)
        note["patched"] = f"patch.py: pictures {sorted(made)}"
        (folder / "build.json").write_text(json.dumps(note, indent=1), encoding="utf-8")
        print(word, "mended:", sorted(made), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
