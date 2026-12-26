#!/usr/bin/env python3
"""The child's lids (26 December 2026, docs/handoffs/living-widget.md): the child's two rests have open eyes only, and a child who lives in
the widget blinks and sleeps. This paints the eye half shut and shut on the two rest pictures, nothing else of them changes: the skin and the
blush round the eye grow over it, and one falling stroke of the drawing's own ink is the lid, as the child's shut eye is drawn where they wave
(drawn-actions/child-wave-walk, picture 5). The grown-up and the older man have blinks of their own (drawn-ages/rest-*/blink).

    python -I tools/widget-bake/child_lids.py            # writes drawn-minutes/child-stand-lids and drawn-minutes/child-seat-lids
    python -I tools/widget-bake/child_lids.py --check    # the folders hold exactly what this draws

Needs numpy and Pillow (bake.sh's environment).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent

#: The two rests: the picture, its geometry (drawn-frames/loops.json), the eye with its outline (x0, y0, x1, y1 in the picture's pixels),
#: and the lid's stroke, from its left end through its middle to its right end: shut it hangs, half shut it still arches as an open lid does
#: (a straight one looks cross).
RESTS = {
    "child-stand-lids": {
        "loop": "stand", "eye": (168, 64, 193, 95),
        "closed": ((169.5, 84.5), (180.0, 91.5), (190.0, 84.0)), "half": ((169.5, 84.0), (180.5, 77.0), (190.5, 82.5)),
    },
    "child-seat-lids": {
        "loop": "seated", "eye": (258, 65, 283, 95),
        "closed": ((259.5, 84.0), (270.0, 91.0), (280.0, 83.5)), "half": ((259.5, 83.5), (270.5, 76.5), (280.5, 82.0)),
    },
}
#: The ink of the child's shut eye where they wave, and the stroke's width in the middle and at its ends (px of the drawn picture, 0.48 a unit).
INK = (38, 26, 24)
WIDTH, ENDS = 3.4, 1.6
SUPER = 8


def curve(points, steps: int = 64) -> np.ndarray:
    """The quadratic curve through the three points."""
    a, m, b = (np.array(p, dtype=np.float64) for p in points)
    control = 2 * m - (a + b) / 2
    t = np.linspace(0, 1, steps)[:, None]
    return (1 - t) ** 2 * a + 2 * t * (1 - t) * control + t ** 2 * b


def stroke(size, points) -> np.ndarray:
    """The lid's stroke as coverage 0 ... 1, thinner toward its ends."""
    line = curve(points)
    image = Image.new("L", (size[0] * SUPER, size[1] * SUPER), 0)
    draw = ImageDraw.Draw(image)
    for index, (x, y) in enumerate(line):
        t = index / (len(line) - 1)
        radius = (ENDS + (WIDTH - ENDS) * float(np.sin(np.pi * t)) ** 0.6) / 2 * SUPER
        cx, cy = (x + 0.5) * SUPER, (y + 0.5) * SUPER
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=255)
    return np.asarray(image.resize(size, Image.BOX), dtype=np.float64) / 255


def skin(picture: np.ndarray, eye) -> np.ndarray:
    """The picture with the eye grown over by the skin round it: each colour inside is the mean of its neighbours, the rim stays."""
    x0, y0, x1, y1 = eye
    ys, xs = np.mgrid[y0:y1, x0:x1]
    cx, cy, rx, ry = (x0 + x1 - 1) / 2, (y0 + y1 - 1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
    inside = np.zeros(picture.shape[:2], dtype=bool)
    inside[y0:y1, x0:x1] = ((xs - cx) / rx) ** 2 + ((ys - cy) / ry) ** 2 <= 1
    grown = picture.copy()
    box = np.s_[y0 - 1:y1 + 1, x0 - 1:x1 + 1]
    part, open_eye = grown[box], inside[box]
    part[open_eye] = part[~open_eye].mean(axis=0)
    for _ in range(4000):
        around = (np.roll(part, 1, 0) + np.roll(part, -1, 0) + np.roll(part, 1, 1) + np.roll(part, -1, 1)) / 4
        part[open_eye] = around[open_eye]
    return grown


def lids(name: str) -> dict[str, Image.Image]:
    rest = RESTS[name]
    source = np.asarray(Image.open(HERE / "drawn-frames" / rest["loop"] / "frame-00.png").convert("RGBA"), dtype=np.float64)
    colour, alpha = source[..., :3], source[..., 3:]
    height, width = alpha.shape[:2]
    shut = skin(colour, rest["eye"])
    drawn = {}
    for lid in ("half", "closed"):
        line = curve(rest[lid])
        over = np.interp(np.arange(width), line[:, 0], line[:, 1], left=line[0, 1], right=line[-1, 1])
        above = np.clip(over[None, :] - np.arange(height)[:, None] + 0.5, 0, 1)[..., None] if lid == "half" else 1.0
        face = shut * above + colour * (1 - above)
        ink = stroke((width, height), rest[lid])[..., None]
        out = np.concatenate([face * (1 - ink) + np.array(INK) * ink, alpha], axis=2)
        drawn[lid] = Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8), "RGBA")
    return drawn


def build(name: str) -> dict:
    loop = json.loads((HERE / "drawn-frames" / "loops.json").read_text(encoding="utf-8"))["loops"][RESTS[name]["loop"]]
    return {
        "note": "Painted by tools/widget-bake/child_lids.py on drawn-frames/%s/frame-00.png: the eye half shut and shut." % RESTS[name]["loop"],
        "pxPerUnit": loop["pxPerUnit"], "canvas": loop["canvas"], "originPx": loop["originPx"],
    }


def main(arguments: list[str]) -> int:
    check, wrong = "--check" in arguments, []
    for name in RESTS:
        folder = HERE / "drawn-minutes" / name
        text = json.dumps(build(name), indent=1) + "\n"
        if not check:
            folder.mkdir(parents=True, exist_ok=True)
            (folder / "build.json").write_text(text, encoding="utf-8")
        elif not (folder / "build.json").is_file() or (folder / "build.json").read_text(encoding="utf-8") != text:
            wrong.append(f"{name}/build.json")
        for lid, image in lids(name).items():
            path = folder / f"{lid}.png"
            if not check:
                image.save(path, optimize=True)
            elif not path.is_file() or not np.array_equal(np.asarray(Image.open(path)), np.asarray(image)):
                wrong.append(f"{name}/{lid}.png")
    print("child_lids: " + ("not what this draws: " + ", ".join(wrong) if wrong else "4 pictures"))
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
