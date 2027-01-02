#!/usr/bin/env python3
"""One face and one set of colours for everything a person does: the stills of the widget and the clips that were cut elsewhere (the film's stops, starts and sits) brought to the walk.

    $P tools/widget-film/takes/mend.py stills                          # child.stand, child.seat, middle.seat ...: a folder each, with 000.webp
    $P tools/widget-film/takes/mend.py child.stop child.start ...      # finished folders of $TAKES_OUT, in place

- **Colours** (colour.like_walk): a factor a picture for each thing, slow in time, that brings its middle colour to the walk's; where a clip comes out of a still or goes into one, the factor
  the still is shown with.
- **The child's smile** (face.py): he walks with one, and the drawings and takes of his standing have none. The walk's own stroke lies on his head wherever it is, until he bows it to sit
  down; there it shrinks to the small flat line the seated child has.

A folder as it came is kept in $TAKES_WORK/came/, so that it can be mended again; a folder that is cut anew (no "mended" in its build.json) is taken as the new one."""
from __future__ import annotations

import json
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor

import cv2
import numpy as np
from PIL import Image

import colour
import face
import join
import stage as S

#: The smile, by clip: (picture, how much of it is the walk's stroke; the rest is the take's own), straight from one to the next.
SMILES = {
    "child.stop": [(21, 0), (25, 1)],
    "child.start": [(29, 1), (33, 0)],
    "child.sit": [(17, 1), (20, 0)],
    "child.enough": [(54, 0), (58, 1)],
}
#: And what it turns into, by clip: picture, its length, its height, and its place beside the walk's (px of the walk's head).
TURNS = {"child.sit": [(8, 1.0, 1.0, 0.0, 0.0), (17, 0.30, 0.16, 13.5, -4.5)]}


def came(name: str):
    """The folder as it came, kept aside the first time."""
    here, kept = S.OUT / name, S.WORK / "came" / name
    if "mended" not in json.loads((here / "build.json").read_text(encoding="utf-8")):
        shutil.rmtree(kept, ignore_errors=True)
        kept.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(here, kept, ignore=shutil.ignore_patterns("*.mp4", "*.png"))
    return kept


def whole(folder) -> tuple[list, dict, tuple[int, int]]:
    """The pictures on the canvas, none of their pixels moved, and where their corner lies."""
    info = json.loads((folder / "build.json").read_text(encoding="utf-8"))
    (wide, high), (ox, oy) = info["canvas"], info["originPx"]
    x0, y0 = round(S.ORIGIN[0] - ox), round(S.ORIGIN[1] - oy)
    made = []
    for path in sorted(folder.glob("[0-9]*.webp")):
        f = np.asarray(Image.open(path).convert("RGBA"), np.float32) / 255
        p = np.zeros((S.H, S.W, 4), np.float32)
        a, b = max(y0, 0), max(x0, 0)
        part = f[a - y0:min(S.H - y0, high), b - x0:min(S.W - x0, wide)]
        p[a:a + part.shape[0], b:b + part.shape[1]] = np.dstack([part[..., :3] * part[..., 3:], part[..., 3]])
        made.append(p)
    return made, info, (x0, y0)


def smiles(name: str, pictures: list) -> list:
    """The child's smile on a clip's pictures."""
    k = np.arange(len(pictures))
    points = SMILES[name]
    much = np.interp(k, [p[0] for p in points], [p[1] for p in points])
    need = np.nonzero(much > 0)[0]
    a, b = max(int(need[0]) - 3, 0), min(int(need[-1]) + 4, len(pictures))
    lie, left = face.lies(pictures[a:b])
    made = list(pictures)
    for i in need:
        m, one, size, flat, beside = lie[i - a], pictures[i], 1.0, 1.0, (0.0, 0.0)
        if name in TURNS:
            t = np.array(TURNS[name], float)
            w = float(join.smooth((i - t[0, 0]) / (t[-1, 0] - t[0, 0])))
            size, flat, dx, dy = t[0, 1:] * (1 - w) + t[-1, 1:] * w
            beside = (float(dx), float(dy))
        one = face.wiped(one, m, float(np.clip(2 * much[i] - 1, 0, 1)))               # first the walk's line comes over the take's, then the take's goes
        made[i] = face.smiling(one, m, float(np.clip(2 * much[i], 0, 1)), float(size), float(flat), beside)
    print(name, "smile on", int(need[0]), "to", int(need[-1]), "; heads fit to", np.round([min(left), max(left)], 3).tolist(), flush=True)
    return made


def mend(name: str) -> None:
    folder = came(name)
    pictures, info, (x0, y0) = whole(folder)
    age = name.split(".")[0]
    begin, end = (colour.AS_IT_IS if p in ("walk", "run") else colour.still_factors(age, p) for p in (info["from"], info["to"]))
    was = [colour.middles(p, age) for p in pictures[::6]]
    pictures = colour.like_walk(pictures, age, begin=begin, end=end)
    if name in SMILES:
        pictures = smiles(name, pictures)
    new = S.WORK / f"{name}.new"
    shutil.rmtree(new, ignore_errors=True)
    shutil.copytree(S.OUT / name, new, ignore=shutil.ignore_patterns("*.webp"))
    wide, high = info["canvas"]
    a, b = max(y0, 0), max(x0, 0)

    def save(one):
        k, p = one
        f = np.zeros((high, wide, 4), np.uint8)
        part = S.straight(p[a:min(S.H, y0 + high), b:min(S.W, x0 + wide)])
        f[a - y0:a - y0 + part.shape[0], b - x0:b - x0 + part.shape[1]] = part
        Image.fromarray(f, "RGBA").save(new / f"{k:03d}.webp", lossless=True, quality=50, method=3)
    with ThreadPoolExecutor(2) as pool:
        list(pool.map(save, enumerate(pictures)))
    info["mended"] = "takes/mend.py: his things in the walk's colours" + (", the walk's smile" if name in SMILES else "")
    (new / "build.json").write_text(json.dumps(info, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    old = S.WORK / f"{name}.old"
    shutil.rmtree(old, ignore_errors=True)
    (S.OUT / name).rename(old)
    new.rename(S.OUT / name)
    shutil.rmtree(old)
    goal = colour.walks(age)
    far = lambda rows: {n: round(float(np.nanmax([np.abs(rgb(n, r[n]) - rgb(n, goal[n])).max() for r in rows]))) for n in goal}
    print(name, len(pictures), "pictures; farthest from the walk's colours (levels), before", far(was), "after", far([colour.middles(p, age) for p in pictures[::6]]), flush=True)


def rgb(name: str, v) -> np.ndarray:
    if name == "skin":
        return np.asarray(v, float) * 255
    h, s, b = v
    return cv2.cvtColor(np.float32([[[h % 360, min(s, 1), min(b, 1)]]]), cv2.COLOR_HSV2RGB)[0, 0].astype(float) * 255 if not np.isnan(h) else np.full(3, np.nan)


def stills() -> None:
    """The stills in the walk's colours, as large as the takes: $TAKES_OUT/<age>.stand and <age>.seat."""
    for age in S.STAND:
        for posture, (folder, frame) in (("stand", S.STAND[age]), ("seat", S.SEAT[age])):
            p = S.drawing(age, folder, frame)
            p = colour.toned(p, age, colour.still_factors(age, posture))
            if age == "child" and posture == "stand":
                (m,), _ = face.lies([p])
                p = face.smiling(face.wiped(p, m), m)
            ys, xs = np.nonzero(p[..., 3] > 0.004)
            x0, y0, x1, y1 = int(xs.min()) - 3, int(ys.min()) - 3, int(xs.max()) + 4, min(int(ys.max()) + 4, S.H)
            made = S.OUT / f"{age}.{posture}"
            made.mkdir(parents=True, exist_ok=True)
            Image.fromarray(S.straight(p[y0:y1, x0:x1]), "RGBA").save(made / "000.webp", lossless=True, quality=50, method=4)
            (made / "build.json").write_text(json.dumps({"clip": f"{age}.{posture}", "fps": 30, "frames": 1, "canvas": [x1 - x0, y1 - y0], "pxPerUnit": S.PX[age],
                                                         "originPx": [round(S.ORIGIN[0] - x0, 2), round(S.ORIGIN[1] - y0, 2)], "from": posture, "to": posture, "source": f"{folder} {frame}"}, indent=1) + "\n", encoding="utf-8")
            print(made.name, [x1 - x0, y1 - y0], flush=True)


if __name__ == "__main__":
    cv2.setNumThreads(2)
    for name in sys.argv[1:]:
        stills() if name == "stills" else mend(name)
