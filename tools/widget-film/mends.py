#!/usr/bin/env python3
"""Small faults of the drawings there are, mended for the widget's film (1 January 2027; docs/handoffs/living-actions.md, "Small acts made from
the drawings"). The packs they are in stay as they are; each mended one has a name of its own:

- `drawn-actions/old-back-stretch-mended`: between his forearm and his vest the clip had left skin, in pictures 7 to 9 with the fingers of a
  third hand, in 11 to 20 a pale wedge. The air behind him is there instead, and the lines round it stay as they were drawn.
- `drawn-ages/old-walk-v4b-mended`: the walk's picture 30, in which a grey-violet rest of the trousers stood beside the cane above the shoe.
  It has the number, the canvas and the ground point of the picture it stands in for.

    python -I -B tools/widget-film/mends.py             # both, into tools/widget-bake
    python -I -B tools/widget-film/mends.py --check     # the files there are exactly these

Needs numpy and Pillow (the environment of tools/widget-bake/bake.sh); the same bytes every time.
"""
from __future__ import annotations

import argparse
import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import small_acts as sa  # noqa: E402

# MARK: - The third hand

#: The lines round what is taken away, picture by picture, in the pack's own pixels; each is followed in the picture to where it is darkest.
#: `vest`: the line of his back, `arm`: of his forearm, `scarf`: the edge of the scarf that hangs behind it. `open`: where there is no line, for
#: there is air already. `ink`: lines that are wanting once the skin is away: points, width.
ROUND = {
    7: dict(scarf=[(95, 270.6), (85.6, 286.7)], arm=[(85.6, 286.7), (85.2, 296.7), (84.8, 305.6), (84.1, 313.3), (83.7, 317.8)],
            vest=[(96.1, 270), (94.1, 278.9), (91.7, 294.4), (88.3, 306.7), (85.9, 315.6), (84.9, 320)]),
    8: dict(scarf=[(101.2, 262.2), (92.3, 277.2), (83.4, 290.6), (76.8, 297.8), (72.9, 302.2)], arm=[(72.9, 302.2), (71.2, 306.7), (69.6, 310)],
            tail=[(71.2, 311.7), (80.1, 322.2), (66.8, 326.9), (62.3, 327.6)], open=[(61, 334), (63, 346), (70, 357), (79, 359.5)],
            vest=[(101.8, 261), (99, 272.2), (96.2, 286.7), (92.9, 303.3), (90.1, 318.9), (86.8, 332.2), (83.4, 343.3), (81.2, 352.2), (80.1, 359.4)],
            ink=[([(71.4, 312), (80.1, 322.2), (67, 326.7)], 1.5)]),
    9: dict(scarf=[(100.8, 262.2), (94.1, 272.2), (88.6, 282.2)], arm=[(88, 284.4), (88, 296.7), (88.3, 303.3), (86.3, 310), (84.1, 314.4), (83.2, 320)],
            cuff=[(81, 325.5), (78.8, 329.4)], hand=[(77.4, 332.2), (74.7, 338.9)], open=[(74.2, 345), (73.6, 352), (78, 359)],
            vest=[(100.8, 263.3), (98, 275.6), (95.2, 292.2), (92.4, 304.4), (89.7, 318.9), (86.3, 333.3), (83.6, 342.2), (81.3, 350), (80.4, 357)],
            ink=[([(83.4, 319), (81.2, 325), (78.8, 329.2)], 1.3)]),
    11: dict(scarf=[(93.4, 262), (89.6, 273.1), (89.3, 275.9)], arm=[(89, 275.9), (92.3, 282.6)], vest=[(95, 261), (94, 272), (92.7, 282)]),
    12: dict(scarf=[(90.2, 260.9), (86.3, 269.8), (81.3, 280.3)], arm=[(81.3, 282), (84.1, 289.8), (87.4, 299.8)], vest=[(91.5, 260), (90.6, 274.2), (89.1, 287.6), (88, 298.7)]),
    13: dict(scarf=[(87, 262), (83.7, 269.8), (80.3, 277.6)], arm=[(80, 278.1), (83.7, 285.3), (87, 293.1)], vest=[(89, 261.2), (88.7, 274.2), (87.8, 286.4), (87.3, 293.7)]),
    14: dict(scarf=[(84.3, 262.6), (81, 268.7), (78.8, 274.8)], arm=[(78.6, 275.3), (82.1, 280.3), (85.7, 285.9)], vest=[(86.8, 262), (86.3, 274.2), (86.1, 285.9)]),
    15: dict(scarf=[(81.7, 263.8), (78.9, 269.9), (76.7, 277.1)], arm=[(76.3, 278.2), (81.1, 284.9), (85.3, 292.1)], vest=[(85.8, 262.7), (85.3, 273.8), (85.6, 286), (85.7, 292.7)]),
    16: dict(scarf=[(81.2, 264.3), (78.4, 272.1), (76.2, 277.7)], arm=[(76, 278.8), (80.7, 285.4), (85.3, 292.1)], vest=[(85.3, 263.2), (85.1, 273.8), (85.3, 286), (85.6, 292.1)]),
    17: dict(scarf=[(81.3, 264.9), (78.6, 271), (76.9, 276)], arm=[(76.9, 276.6), (80.8, 281.6), (85, 286.6)], vest=[(85.4, 263.8), (85.1, 273.8), (85.3, 286)]),
    18: dict(scarf=[(82, 264.3), (79.2, 271), (77.3, 276.2)], arm=[(77.1, 277.1), (80.9, 282.1), (85.1, 288)], vest=[(85.7, 263.2), (85.4, 274.9), (85.4, 287.1)]),
    19: dict(scarf=[(82.7, 264.9), (79.3, 272.7), (77.1, 279.3)], arm=[(76.8, 280.4), (81, 288.2), (85.2, 298.2)], vest=[(86.3, 263.8), (86.1, 278.2), (85.8, 291.6), (85.7, 299.3)]),
    20: dict(scarf=[(86.6, 282), (85.4, 287)], arm=[(84.2, 288.5), (83.1, 294.4), (84.8, 300), (87.6, 306.7)], vest=[(89.6, 280), (89.6, 291.1), (88.7, 300), (88.3, 305.6)]),
}
#: So far on either side of a line its ink reaches (px).
INK = 2.1


def dense(points, step: float = 0.5) -> np.ndarray:
    """The polyline with a point every `step` px."""
    line = np.array(points, np.float64)
    along = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    steps = np.linspace(0, along[-1], max(2, int(along[-1] / step) + 1))
    return np.stack([np.interp(steps, along, line[:, axis]) for axis in (0, 1)], axis=1)


def followed(green: np.ndarray, points, reach: float = 2.4) -> np.ndarray:
    """The line as it is drawn: every point of the polyline goes across it to where the picture is darkest, and the whole is made smooth."""
    line = dense(points)
    along = np.gradient(line, axis=0)
    across = np.stack([-along[:, 1], along[:, 0]], axis=1) / np.hypot(*along.T)[:, None]
    far = np.arange(-reach, reach + 0.01, 0.2)
    at = line[:, None] + across[:, None] * far[None, :, None]
    light = sa.at(green[..., None], at[..., 0], at[..., 1])[..., 0]
    ink = np.clip(light.max(axis=1, keepdims=True) - 25 - light, 0, None) ** 2 + 1e-3
    move = (ink * far).sum(axis=1) / ink.sum(axis=1)
    smooth = np.convolve(np.pad(move, 6, mode="edge"), np.hanning(15)[1:-1] / np.hanning(15)[1:-1].sum(), mode="valid")
    return line + across * smooth[:, None]


def filled(shape: tuple[int, int], points: np.ndarray, fine: int = 8) -> np.ndarray:
    """What the closed line holds, as coverage 0 ... 1."""
    x0, y0 = np.floor(points.min(axis=0)).astype(int) - 2
    x1, y1 = np.ceil(points.max(axis=0)).astype(int) + 3
    image = Image.new("L", ((x1 - x0) * fine, (y1 - y0) * fine), 0)
    ImageDraw.Draw(image).polygon([((x - x0 + 0.5) * fine, (y - y0 + 0.5) * fine) for x, y in points], fill=255)
    out = np.zeros(shape, np.float32)
    out[y0:y1, x0:x1] = np.asarray(image.resize((x1 - x0, y1 - y0), Image.BOX), np.float32) / 255
    return out


def taken_out(picture: np.ndarray, lines: dict) -> np.ndarray:
    """The picture (bytes) without what the lines go round. A line stays as it is drawn: inside, each pixel of it keeps as much of itself as it is
    darker than the skin, and the skin in it goes."""
    alpha = picture[..., 3:].astype(np.float64) / 255
    colour = picture[..., :3].astype(np.float64)
    green = (colour * alpha + 222 * (1 - alpha))[..., 1]
    kept = [followed(green, lines[name]) for name in ("scarf", "arm") if name in lines] + [dense(lines[name]) for name in ("tail", "cuff", "hand") if name in lines]
    back = followed(green, lines["vest"])
    hole = filled(green.shape, np.concatenate(kept + [np.array(lines.get("open", []), np.float64).reshape(-1, 2), back[::-1]]))
    rows, columns = np.where(hole > 0)
    border = np.concatenate(kept + [back])
    far = np.hypot(columns[:, None] - border[None, :, 0], rows[:, None] - border[None, :, 1]).min(axis=1)
    inside = (hole[rows, columns] > 0.99) & (alpha[rows, columns, 0] > 0.99)
    skin = np.percentile(np.stack([colour[rows, columns][inside, c] for c in range(3)], axis=1)[green[rows, columns][inside] > np.percentile(green[rows, columns][inside], 60)], 50, axis=0)
    out = picture.copy()
    for y, x, d in zip(rows, columns, far):
        keep = 0.0
        if d < INK:
            box = np.s_[y - 3:y + 4, x - 3:x + 4]
            dark = np.unravel_index(np.argmin(green[box]), (7, 7))
            ink = colour[box][dark]
            keep = float(np.clip((skin[1] - green[y, x]) / max(skin[1] - ink[1], 1) * 1.08 - 0.06, 0, 1)) * min(1.0, INK - d)
            pure = np.clip((colour[y, x] - (1 - keep) * skin) / max(keep, 0.15), 0, 255)
            out[y, x, :3] = np.rint(pure if keep > 0.5 else ink)
        share = hole[y, x]
        out[y, x, 3] = int(round(255 * (alpha[y, x, 0] * (1 - share) + alpha[y, x, 0] * keep * share)))
        if out[y, x, 3] == 0:
            out[y, x] = 0
    for points, width in lines.get("ink", ()):
        line = sa.stroke(green.shape, sa.curve(points) if len(points) == 3 and "cuff" in lines else dense(points), width, width * 0.7)
        out = sa.straight(sa.inked(sa.premultiplied(out), line, (52, 14, 16) if "tail" in lines else (96, 66, 44)))
    return out


def back_stretch() -> dict[str, bytes]:
    """The files of old-back-stretch-mended: a picture that needs no mending is the same file."""
    source = sa.PACKS / "old-back-stretch"
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    files = {path.name: path.read_bytes() for path in sorted(source.glob("frame-*.webp"))}
    for k, lines in ROUND.items():
        name = f"frame-{k:03d}.webp"
        files[name] = sa.encoded(taken_out(np.asarray(Image.open(source / name).convert("RGBA")), lines), exactly=False)
    build |= {"action": "old-back-stretch-mended", "made": "tools/widget-film/mends.py", "mended": list(ROUND), "take": list(range(build["frames"])),
              "source": "drawn-actions/old-back-stretch, without the skin between his forearm and his vest"}
    files["build.json"] = written(build)
    return files


# MARK: - The rest beside the cane

#: The walk's picture 30: the cane's right edge (row, column), the rows in which the rest stands, and the row from which on the shoe is drawn.
CANE, ROWS, SHOE = ((570, 226.0), (600, 226.5), (628, 226.7)), (572, 628), 630


def walk_picture() -> dict[str, bytes]:
    """The files of old-walk-v4b-mended: the picture 30, the cane's edge where the rest stood."""
    source = sa.BAKE / sa.WALKS["old"]
    picture = np.asarray(Image.open(source / "frame-30.png").convert("RGBA")).copy()
    rows, columns = np.arange(ROWS[0], SHOE), np.arange(225, 242)
    edge = np.interp(rows, *np.array(CANE).T)
    share = np.clip(edge[:, None] - columns[None] + 0.5, 0, 1)
    into = np.clip((rows - ROWS[1] + 1) / 3, 0, 1)[:, None]                            # the shoe's own first rows come in softly
    box = np.s_[ROWS[0]:SHOE, 225:242]
    picture[box][..., 3] = np.rint(picture[box][..., 3] * np.maximum(share, into))
    picture[box][picture[box][..., 3] == 0] = 0
    out = io.BytesIO()
    Image.fromarray(picture, "RGBA").save(out, "PNG", optimize=True)
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    note = {"action": "old-walk-v4b-mended", "made": "tools/widget-film/mends.py", "mended": [30],
            "source": f"{sa.WALKS['old']}, picture 30 without the grey rest beside the cane above the shoe",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx")}}
    return {"frame-30.png": out.getvalue(), "build.json": written(note)}


def written(build: dict) -> bytes:
    return ("{\n" + ",\n".join(f" {json.dumps(key)}: {json.dumps(value)}" for key, value in build.items()) + "\n}\n").encode()


MENDED = {"drawn-actions/old-back-stretch-mended": back_stretch, "drawn-ages/old-walk-v4b-mended": walk_picture}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="write nothing: say which files differ from what this script makes")
    options = parser.parse_args()
    other = []
    for name, made in MENDED.items():
        folder, files = sa.BAKE / name, made()
        there = {path.name for path in folder.iterdir()} if folder.is_dir() else set()
        if options.check:
            other += [f"{name}/{file}" for file, data in files.items() if file not in there or (folder / file).read_bytes() != data]
            other += [f"{name}/{file}" for file in sorted(there - set(files))]
            continue
        folder.mkdir(parents=True, exist_ok=True)
        for file, data in files.items():
            (folder / file).write_bytes(data)
        print(f"{name}: {len(files) - 1} pictures, {sum(map(len, files.values())) // 1024} KB")
    if options.check:
        print("\n".join(other) if other else "every file is what this script makes")
    return 1 if other else 0


if __name__ == "__main__":
    raise SystemExit(main())
