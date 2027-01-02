#!/usr/bin/env python3
"""Small faults of the drawings there are, mended for the widget's film (1 January 2027; docs/handoffs/living-actions.md, "Small acts made from
the drawings"). The packs they are in stay as they are; each mended one has a name of its own:

- `drawn-actions/old-back-stretch-mended`: between his forearm and his vest the clip had left skin, in pictures 7 to 9 with the fingers of a
  third hand, in 11 to 20 a pale wedge. The air behind him is there instead, and the lines round it stay as they were drawn.
- `drawn-actions/middle-stretch-mended`: while both the grown-up's hands lay behind his head a bit of his far sleeve stood out between his forelock, his brow and
  his nose, as if something stuck to his face. In pictures 10 to 18 there is air; before and after them his elbow goes past his face as it was drawn.
- `drawn-actions/middle-seat-wave-mended`: in the grown-up's seated wave the hair at his nape ended in a straight column with a corner wherever he looks ahead, and
  his collar was duller there. It is round, and its own red, as where he sits (nape.py).
- `drawn-actions/child-wave-walk-mended`, `child-wave-stand-`, `child-seat-wave-`, `middle-wave-walk-`, `middle-wave-stand-` and `middle-seat-wave-mended`: while they
  laughed at us their eyes stood wide open for a second and a half. They blink once, for two tenths, with the shut eyes of their own trick (blink.py).
- `drawn-ages/old-walk-v4b-mended`: the walk's picture 30, in which a grey-violet rest of the trousers stood beside the cane above the shoe.
  It has the number, the canvas and the ground point of the picture it stands in for.
- `drawn-actions/child-nod-off-mended`: where he nods off, the clip's head and shoulders were laid on the still body along a row, which cut off the
  tip of his scarf and broke the lines of his coat. The tips are the clip's own (child_scarf_tips.webp), and below the row his coat leans with him.
- `drawn-actions/old-nod-off-mended`: there the front edge of his scarf and a piece of his vest's outline were missing beside his chin, and a wedge
  of the rest's hair stood out behind his nape.
- `drawn-ages/trans-middle-sit-mended`: picture 3 of the grown-up's sitting-down had his open eye and his shut one over each other; it is shut. It
  has the number, the canvas and the ground point of the picture it stands in for.
- `drawn-ages/trans-old-rise-mended`: while the older man gets up his cane grew to half as long again, over his head, and sank back through his
  hand. In the pictures here it keeps the length it has on the ground and under his hand (cane.py); they too have the number, the canvas and the
  ground point of those they stand in for. From the moment he draws his foot in until he half stands a dark blotch lay on his trouser leg below the
  knee: there is the brown of his trousers now, and the folds stay (knee.py).
- `drawn-sequences/walkStopStretch-mended`: the child's smile was gone from one picture of his stop to the next, in the middle of a step, and there again in
  one picture of his setting-off. It stays till he blinks, goes behind his lids, and grows as he sets off (mouths.py). The pictures are numbered as they are
  played (life.py, `frame_file`).
- `drawn-actions/child-trick-mended`, `-wave-stand-`, `-stand-laugh-`, `-seat-wave-` and `-look-seat-laugh-mended`: after a jump for joy, a wave and a laugh his face
  was blank within a tenth of a second. Here are the pictures in which he smiles on, as he stands or sits, and blinks; they have the numbers behind the pack's own.
  small_acts.py (`TAKEN`) shows them.

    python -I -B tools/widget-film/mends.py             # all, into tools/widget-bake
    python -I -B tools/widget-film/mends.py --check     # the files there are exactly these
    python -B tools/widget-film/mends.py --tips MATTE   # child_scarf_tips.webp again; needs OpenCV and the pictures of the record's clip
                                                        # child-nod-off-1.mp4, cut out with its matte_clip.py (CLIP WORK 0.2)

Needs numpy and Pillow (the environment of tools/widget-bake/bake.sh); the same bytes every time.
"""
from __future__ import annotations

import argparse
import io
import json
import sys
from functools import partial
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import blink  # noqa: E402
import cane  # noqa: E402
import hands  # noqa: E402
import knee  # noqa: E402
import mouths  # noqa: E402
import nape as seated_nape  # noqa: E402
import run_arms  # noqa: E402
import small_acts as sa  # noqa: E402
from drawing import dense, followed  # noqa: E402

#: The older man's getting-up.
RISES = "drawn-ages/trans-old-rise"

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


# MARK: - An arm behind his head

#: The grown-up's stretch: the pictures in which both his hands lie behind his head, and how far to the left his head is there of where it is in the first of them (px).
HANDS_BEHIND = {10: 0, 11: 4.6, 12: 8.5, 13: 11.4, 14: 12.7, 15: 11.5, 16: 8.5, 17: 4.6, 18: 0}
#: The lines round the bit of his far sleeve that stood before his brow there, in that first picture and from his ground point, named as above: `arm` goes from the
#: tip of his forelock over the brow to his nose, `vest` from that tip up the forelock, and `open` through the air round the bit.
BEFORE_HIS_BROW = dict(arm=[(21.7, -665.5), (22.3, -663.4), (23.5, -660.7), (25.3, -657.7), (27.7, -654.5), (30.7, -652.3), (34.3, -651.1), (35.3, -651.0)],
                       open=[(36, -652.2), (39.5, -651.9), (42.5, -653), (41, -664), (36, -673), (27, -678)],
                       vest=[(21.7, -665.5), (22.1, -667.3), (23.1, -670.9), (23.9, -675.5)])

#: The darkest colours the forelock's edge and the line over his brow have: what is left of them where the yellow goes is no lighter.
FORELOCK, BROW = np.array((92, 36, 26), np.uint8), np.array((84, 62, 36), np.uint8)


def arms_behind_his_head() -> dict[str, bytes]:
    """The files of middle-stretch-mended: the pictures in which his hands are behind his head, without the bit of sleeve before his brow."""
    source, files = sa.BAKE / hands.STRETCHES, {}
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    ground = np.array(build["originPx"], np.float64) - 0.5
    for k, left in HANDS_BEHIND.items():
        picture = np.asarray(Image.open(sa.life.frame_file(source, k)).convert("RGBA"))
        lines = {name: [tuple(ground + (x - left, y)) for x, y in points] for name, points in BEFORE_HIS_BROW.items()}
        out = taken_out(picture, lines)
        new = (out != picture).any(axis=2) & (out[..., 3] > 0)                                   # the line over his brow, and the forelock's edge
        hair = np.arange(len(out))[:, None] < lines["vest"][0][1]
        out[new, :3] = np.minimum(out[..., :3], np.where(hair[..., None], FORELOCK, BROW))[new]
        files[f"frame-{k:03d}.webp"] = sa.encoded(out, exactly=True)
    note = {"action": "middle-stretch-mended", "made": "tools/widget-film/mends.py", "mended": list(HANDS_BEHIND),
            "source": f"{hands.STRETCHES}, pictures {min(HANDS_BEHIND)} to {max(HANDS_BEHIND)} without the bit of his far sleeve before his brow",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx") if key in build}}
    return files | {"build.json": written(note)}


# MARK: - The waves

SEAT_WAVE = "drawn-actions/middle-seat-wave"


def blinking(name: str) -> tuple[dict[str, bytes], dict]:
    """The tenths of a wave in which they blink, and what is said of them."""
    source, how, files = sa.BAKE / "drawn-actions" / name, blink.SHUT[name.split("-")[0]], {}
    ground = lambda folder: json.loads((folder / "build.json").read_text(encoding="utf-8"))["originPx"]
    read = lambda folder, k: np.asarray(Image.open(sa.life.frame_file(folder, k)).convert("RGBA"))
    drawn = sa.BAKE / how.pack
    for k, eyes in blink.OPEN[name].items():
        picture = blink.shut(read(source, k), ground(source), eyes, read(drawn, how.picture), ground(drawn), how)
        files[f"frame-{k:03d}.webp"] = sa.encoded(picture, exactly=True)
    return files, {"mended": sorted(blink.OPEN[name]), "blink": f"the shut eyes of {how.pack}, picture {how.picture} (blink.py)"}


def blinks(name: str) -> dict[str, bytes]:
    """The files of <name>-mended, where they only blink."""
    build = json.loads((sa.BAKE / "drawn-actions" / name / "build.json").read_text(encoding="utf-8"))
    files, said = blinking(name)
    note = {"action": f"{name}-mended", "made": "tools/widget-film/mends.py", **said, "source": f"drawn-actions/{name}",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx")}}
    return files | {"build.json": written(note)}


def seated_wave() -> dict[str, bytes]:
    """The files of middle-seat-wave-mended: the pictures in which his hair ended in a corner, and the two in which he blinks."""
    source = sa.BAKE / SEAT_WAVE
    files, said = blinking("middle-seat-wave")
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    read = lambda k: np.asarray(Image.open(sa.life.frame_file(source, k)).convert("RGBA"))
    for k in seated_nape.NAPE:
        files[f"frame-{k:03d}.webp"] = sa.encoded(seated_nape.rounded(read(k), read(0), k, build["originPx"]), exactly=True)
    note = {"action": "middle-seat-wave-mended", "made": "tools/widget-film/mends.py", "mended": sorted([*seated_nape.NAPE, *said["mended"]]), "blink": said["blink"],
            "source": f"{SEAT_WAVE}, his nape round and his collar as red as where he sits (nape.py)",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx")}}
    return files | {"build.json": written(note)}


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


# MARK: - Two eyes in one

def sitting_eye() -> dict[str, bytes]:
    """The files of trans-middle-sit-mended: picture 3, as it is where he stands bent (hands.py)."""
    source = sa.BAKE / hands.MIDDLE_BENDS
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    k = hands.MIDDLE[0][0]
    picture = hands.grown_up_bends(0, lambda i: sa.read(sa.life.frame_file(source, i)), 0)[sa.ROOM:-sa.ROOM, sa.ROOM:-sa.ROOM]
    out = io.BytesIO()
    Image.fromarray(picture, "RGBA").save(out, "PNG", optimize=True)
    note = {"action": "trans-middle-sit-mended", "made": "tools/widget-film/mends.py", "mended": [k],
            "source": f"{hands.MIDDLE_BENDS}, picture {k} with his eye shut (the open eye and the shut one were over each other)",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx") if key in build}}
    return {f"frame-{k:03d}.png": out.getvalue(), "build.json": written(note)}


# MARK: - A cane of one length, and a knee without a blotch

def getting_up() -> dict[str, bytes]:
    """The files of trans-old-rise-mended: the pictures in which the cane was longer (cane.py), and those with the blotch on his knee (knee.py)."""
    source, files = sa.BAKE / RISES, {}
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    ground = tuple(v + sa.ROOM for v in build["originPx"])
    mended = sorted({*cane.HELD, *knee.KNEE})

    def drawn(k: int) -> np.ndarray:
        return sa.read(sa.life.frame_file(source, k))
    for k in mended:
        picture = cane.of_one_length(k, drawn, ground) if k in cane.HELD else drawn(k)
        if k in knee.KNEE:
            picture = knee.without_the_blotch(picture, k, ground)
        out = io.BytesIO()
        Image.fromarray(picture[sa.ROOM:-sa.ROOM, sa.ROOM:-sa.ROOM], "RGBA").save(out, "PNG", optimize=True)
        files[f"frame-{k:03d}.png"] = out.getvalue()
    note = {"action": "trans-old-rise-mended", "made": "tools/widget-film/mends.py", "mended": mended, "canePx": cane.LONG,
            "source": f"{RISES}, pictures {min(cane.HELD)} to {max(cane.HELD)} with the cane no longer than on the ground and under his hand, "
                      f"{min(knee.KNEE)} to {max(knee.KNEE)} without the blotch on his knee",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx") if key in build}}
    return files | {"build.json": written(note)}


# MARK: - A smile that grows and goes

#: The child's stop and setting-off: the pictures in which his drawings had no smile, how much of it there is now (mouths.py), and how the head he stands with lies
#: in each: turned by so many degrees, moved by so many px to the right and down.
STOPS = "drawn-sequences/walkStopStretch"
SMILES = {30: (3, 9.0, 57.7, 11.5), 31: (3, 8.7, 56.0, 7.4), 32: (3, 8.3, 52.7, 7.8), 33: (3, 7.4, 52.1, 12.3), 34: (3, 7.1, 55.2, 15.7), 35: (3, 7.5, 58.4, 13.7),
          36: (3, 7.9, 57.2, 9.2), 37: (3, 7.9, 52.9, 4.6), 38: (2, 6.2, 42.9, 1.8), 39: (1, 4.0, 27.8, 1.0),
          76: (1, 0.0, 0.0, -0.5), 77: (2, 0.3, 0.0, 1.8), 78: (3, 0.6, 1.5, 4.0), 79: (3, 1.0, 4.3, 5.4), 80: (3, 1.2, 9.1, 8.6), 81: (3, 1.8, 15.2, 13.8),
          82: (3, 2.5, 22.6, 17.2), 83: (3, 3.5, 29.2, 14.2), 84: (3, 4.1, 34.2, 9.3), 85: (3, 4.6, 37.9, 5.2), 86: (3, 5.5, 40.1, 7.9), 87: (3, 5.8, 43.0, 14.4),
          88: (3, 6.1, 46.9, 19.6), 89: (3, 5.5, 51.1, 16.7), 90: (3, 4.7, 53.2, 10.9)}
#: The acts after which he smiles on, by their packs, and where he does; and the pictures of it: how much of the smile, and his lids.
JOYS = {"child-trick": "stand", "child-wave-stand": "stand", "child-stand-laugh": "stand", "child-seat-wave": "seat", "child-look-seat-laugh": "seat"}
AFTER = ((3, "open"), (2, "shut"), (1, "shut"))
#: Where he sits, his head is another drawing: so the one he stands with lies in it. It has a small straight mouth; there the skin grows (px from his ground point).
SEATED, SMALL_MOUTH = (2.0, -63.7, 202.3), ((-20.5, -296.2), (-20.5, -299.6), (-14.5, -303), (-11.8, -302.2), (-11.9, -299.2), (-16.5, -296))


def stays_till_he_stands() -> dict[str, bytes]:
    """The files of walkStopStretch-mended."""
    source, files = sa.BAKE / STOPS, {}
    build = json.loads((source / "build.json").read_text(encoding="utf-8"))
    ground = tuple(v + sa.ROOM for v in build["originPx"])
    for k, (much, *lies) in SMILES.items():
        picture = mouths.smiling(sa.read(sa.life.frame_file(source, k)), much, ground, lies)
        files[f"frame-{k:03d}.webp"] = sa.encoded(picture[sa.ROOM:-sa.ROOM, sa.ROOM:-sa.ROOM], exactly=True)
    note = {"action": "walkStopStretch-mended", "made": "tools/widget-film/mends.py", "mended": list(SMILES), "smile": {k: much for k, (much, *_) in SMILES.items()},
            "source": f"{STOPS}, numbered as it is played: his smile stays till he blinks, and grows as he sets off",
            **{key: build[key] for key in ("canvas", "pxPerUnit", "originPx")}}
    return files | {"build.json": written(note)}


def smiles_on(name: str) -> dict[str, bytes]:
    """The files of <name>-mended: him at rest as the act leaves him, with his smile, then his lids shut and the smile going; numbered on from the pack's own."""
    build, where = pack(name)[1], sa.posture("child", JOYS[name])
    rest, lies, files = where.own(0), (0, 0, 0), {}
    if JOYS[name] == "seat":
        lies, mouth = SEATED, run_arms.filled(rest.shape[:2], [(x + where.origin[0], y + where.origin[1]) for x, y in SMALL_MOUTH]) > 0.02
        skin = hands.filled_in(sa.premultiplied(rest), mouth, hands.SKIN)
        rest = np.where(mouth[..., None], sa.straight(skin), rest)
    (x, y), (wide, high) = (int(round(v)) for v in np.subtract(where.origin, build["originPx"])), build["canvas"]
    for k, (much, lid) in enumerate(AFTER, build["frames"]):
        picture = mouths.smiling(where.lidded(0, lid, rest) if lid != "open" else rest, much, where.origin, lies)
        files[f"frame-{k:03d}.webp"] = sa.encoded(sa.cut(picture, (x, y, x + wide, y + high)), exactly=True)
    shut, said = blinking(name) if name in blink.OPEN else ({}, {})
    files |= shut
    note = {"action": f"{name}-mended", "made": "tools/widget-film/mends.py", **said, "more": [build["frames"] + i for i in range(len(AFTER))],
            "source": f"{where.source}, as he is at the end of {name}, with his smile (mouths.py); the numbers go on from that pack's",
            **{key: build[key] for key in ("fps", "canvas", "pxPerUnit", "originPx")}}
    return files | {"build.json": written(note)}


# MARK: - Where he nods off

#: The child: the pictures with a broken line, and the row from which on the still body is drawn (for the far arm, right of `FAR`, higher up).
NODS, SEAM, FAR, FAR_SEAM = range(3, 23), 213, 262, 203
#: The lines of the still body that the clip's shoulders go on in, [(x, row), ...] from the row on down: the back of the sleeve, its front, the front of
#: the coat, the far arm. So far down the coat leans with the shoulders, less and less.
LINES = ([(143.6, 204), (139.4, 216), (129.5, 250), (117, 290)], [(203.1, 204), (200, 216), (190, 250), (177, 290)],
         [(244, 204), (245.8, 216), (250, 245), (256, 290)], [(259, 204), (266, 214), (278, 228), (282, 290)])
LEANS_TO = 292
#: The tips of his scarf: their place in the pictures, side by side in one file.
TIPS, TIP_BOX = HERE / "child_scarf_tips.webp", (2, 205, 114, 257)
#: The picture that is the child's sleeping one, and the older man's: without loss, for they stand still for hours.
ASLEEP = {"child": 11, "old": 13}


def beside(picture: np.ndarray, rest: np.ndarray, line) -> float:
    """How far right of the rest's own line (px) the line is in the picture, just above the seam."""
    def dark(of):
        return 1 - (of[..., :3] + (1 - of[..., 3:]) * 0.92).mean(axis=2)

    def found(shade, row, x, reach):
        columns = np.arange(round(x) - reach, round(x) + reach + 1)
        ink = np.clip(shade[row - 1:row + 2, columns].mean(axis=0), 0, None)
        best = int(ink.argmax())
        part = np.s_[max(best - 2, 0):best + 3]
        weight = np.clip(ink[part] - ink.max() / 2, 0, None)
        return float((weight * columns[part]).sum() / weight.sum())
    there, here, apart = dark(rest), dark(picture), []
    for row in range(SEAM - 9, SEAM + 2):
        x = found(there, row, np.interp(row, [p[1] for p in line], [p[0] for p in line]), 3)
        near = min((found(here, row, x + step, 3) for step in range(-1, 7)), key=lambda at_: (-here[row - 1:row + 2, round(at_)].mean(), at_))
        apart.append(near - x)
    return float(np.median(apart))


def nodding(picture: np.ndarray, rest: np.ndarray, tip: np.ndarray) -> np.ndarray:
    """The picture (bytes) with its scarf whole and the still body of `rest` leaning up to it."""
    upper, body = sa.premultiplied(picture), sa.premultiplied(rest)
    height, width = body.shape[:2]
    gx, gy = np.meshgrid(np.arange(width, dtype=np.float32), np.arange(height, dtype=np.float32))
    apart = [beside(upper, body, line) for line in LINES]
    down = np.clip((gy[:, 0] - SEAM) / (LEANS_TO - SEAM), 0, 1)
    down = 1 - (3 - 2 * down) * down * down
    lines = np.array([np.interp(gy[:, 0], [p[1] for p in line], [p[0] for p in line]) for line in LINES])
    lean = np.zeros((height, width), np.float32)
    for y in range(height):
        xs = lines[:, y] + np.array(apart) * down[y]
        lean[y] = np.interp(gx[0], [*xs, xs[-1] + 16], [*apart, 0]) * down[y]
    leaning = sa.tidy(sa.at(body, gx - lean, gy))
    # The clip's picture above the seam; the seam is soft, for the lines on both sides of it are one.
    seam = np.interp(gx[0], [FAR, FAR + 10], [SEAM, FAR_SEAM])[None]
    above = np.clip((seam - gy) / 6 + 0.5, 0, 1)
    above = ((3 - 2 * above) * above * above)[..., None]
    out = upper * above + leaning * (1 - above)
    # Left of his sleeve there is only the scarf: down to the seam the one of the picture, below it its tip.
    whole = np.zeros_like(upper)
    x0, y0, x1, y1 = TIP_BOX
    whole[y0:y1, x0:x1] = sa.premultiplied(tip)
    above = np.clip((SEAM + 2 - gy) / 3 + 0.5, 0, 1)[..., None]
    left = (np.clip(lines[0] + apart[0] * down - 4, 0, width)[:, None] > gx) & (gy < y1)
    return sa.straight(np.where(left[..., None], upper * above + whole * (1 - above), out))


def child_nod_off() -> dict[str, bytes]:
    """The files of child-nod-off-mended: a picture that needs no mending is the same file."""
    files, build, pictures = pack("child-nod-off")
    strip = np.asarray(Image.open(TIPS).convert("RGBA"))
    wide = TIP_BOX[2] - TIP_BOX[0]
    for i, k in enumerate(NODS):
        mended = nodding(pictures[k], pictures[0], strip[:, i * wide:(i + 1) * wide])
        files[f"frame-{k:03d}.webp"] = sa.encoded(mended, exactly=k == ASLEEP["child"])
    # The first picture is the seated child's own, and now lies where that one lies, to the hundredth of a pixel.
    seat = sa.posture("child", "seat")
    x, y, own_x, own_y = (int(np.flatnonzero(picture[..., 3].any(axis=axis))[0]) for picture in (pictures[0], seat.own(0)) for axis in (0, 1))
    build |= {"originPx": [round(seat.origin[0] - own_x + x, 2), round(seat.origin[1] - own_y + y, 2)],
              "action": "child-nod-off-mended", "made": "tools/widget-film/mends.py", "mended": list(NODS), "take": list(range(build["frames"])),
              "source": "drawn-actions/child-nod-off, the scarf's tip from its clip, the coat's lines whole"}
    files["build.json"] = written(build)
    return files


#: The older man: where the front edge of his scarf and of his vest stand, which his chin is behind (x0, y0, x1, y1).
FRONT = (158, 135, 184, 222)
#: So far left his chin is drawn; behind the scarf it goes on to there. The scarf's own edge hides it above this row.
CHIN, BEHIND, HIDDEN_TO = 168, 158, 151
#: The scarf's upper edge where his throat meets it at rest: his cheek lies there, and the specks of the throat's line are gone.
TOP_EDGE, TOP_INK = ((149, 132.1), (161, 136.6)), (102, 40, 20)

#: The line of his nape, which goes forward with his head, picture by picture: three points down to the scarf. Behind it the hair of the rest had
#: stayed as a wedge. SCARF: the scarf's upper edge there.
NAPE = {
    1: ((78, 96.8), (88.8, 108), (97.4, 113.8)), 2: ((78.3, 92.9), (86.8, 102.3), (97.4, 113.8)), 3: ((79, 89.8), (87.1, 102.2), (97.9, 113.8)),
    4: ((81.2, 86), (87.8, 100.6), (99.1, 113.8)), 5: ((81.5, 86.6), (87.6, 99.7), (99.1, 113.8)), 6: ((81.3, 84.5), (86.9, 99), (98.8, 113.8)),
    7: ((82.5, 86.6), (87.9, 98.9), (98.9, 113.8)), 8: ((85.2, 86.6), (89.4, 98.9), (98.9, 113.8)), 9: ((87.8, 86.6), (91.2, 98.9), (99, 113.8)),
    10: ((88.9, 83.3), (91.6, 96.9), (99.5, 114)), 11: ((89.2, 86.5), (92.6, 99.5), (99.8, 114)), 12: ((89.8, 86.5), (93.7, 100.3), (100.4, 114)),
    13: ((90.8, 83.3), (93.9, 100.5), (99.9, 114.2)), 14: ((89.4, 86.5), (93.6, 100.3), (100.4, 114)), 15: ((90.1, 86.5), (93.9, 100.3), (100.7, 114)),
    16: ((78, 90.9), (87.2, 106.3), (97.2, 113.8)), 17: ((78.3, 94.8), (87.5, 105.5), (97, 113.6)), 21: ((78, 90.5), (87.8, 104), (98.4, 113.6)),
    22: ((78, 89.8), (87.8, 105.2), (98.2, 113.6)), 23: ((78, 92.8), (87.2, 105), (98.2, 113.6))}
SCARF, NAPE_INK = ((80, 122), (85, 116.4), (87.5, 114.6), (90.5, 113.5), (93.5, 113.5), (97, 114.9), (102, 116.4)), (126, 114, 112)


def nape(picture: np.ndarray, line) -> np.ndarray:
    """The picture (premultiplied) with nothing behind the line of his nape."""
    gx, gy = np.meshgrid(np.arange(picture.shape[1], dtype=np.float32), np.arange(picture.shape[0], dtype=np.float32))
    line = sa.curve(line)
    edge = np.interp(gy, line[:, 1], line[:, 0])
    # It begins a little outside the line as it is drawn higher up, so that there is no step.
    start = line[len(line) // 2, 1] - 5
    outside = 0.8 + 3.2 * np.clip(1 - (gy - start) / 7, 0, 1)
    behind = np.clip(edge - outside - gx + 0.5, 0, 1) * (gy > start) * np.clip(np.interp(gx, *zip(*SCARF)) - 1 - gy + 0.5, 0, 1) * (gx > SCARF[0][0])
    out = picture * (1 - behind)[..., None]
    drawn = line[line[:, 1] > line[len(line) // 2, 1] - 2]
    return sa.inked(out, sa.stroke(gx.shape, drawn, 1.5) * 0.85 * (gy < np.interp(gx, *zip(*SCARF))), NAPE_INK)


def chin_behind(picture: np.ndarray) -> np.ndarray:
    """What the clip had cut off of his chin beside the scarf (premultiplied), for below the picture: the skin and the chin's line go on."""
    out = np.zeros_like(picture)
    rows = np.arange(140, 190)
    low = [float(rows[picture[rows, x, 3] > 0.5].max(initial=0)) for x in (CHIN, CHIN + 5)]
    if low[0] < HIDDEN_TO:
        return out
    fall = (low[0] - low[1]) / 5
    line = [(CHIN + 5, low[1] - 0.6), (CHIN, low[0] - 0.6), (BEHIND, low[0] - 0.6 + fall * (CHIN - BEHIND))]
    skin = np.median(picture[int(low[0]) - 7:int(low[0]) - 3, CHIN:CHIN + 3, :3], axis=(0, 1))
    near = picture[int(low[0]) - 3:int(low[0]) + 1, CHIN + 1:CHIN + 4].reshape(-1, 4)
    near = near[near[:, 3] > 0.7]
    ink = min((near[:, :3] / near[:, 3:]).tolist(), key=sum)
    out[...] = filled(out.shape[:2], np.array(line + [(BEHIND, 140), (CHIN + 5, 140)], np.float64))[..., None] * np.append(skin, 1).astype(np.float32)
    return sa.inked(out, sa.stroke(out.shape[:2], line, 1.5), np.array(ink) * 255)


def old_nod_off() -> dict[str, bytes]:
    """The files of old-nod-off-mended: in every picture between the two rests his scarf and his vest have their own front edge again, his chin
    goes on behind it, and nothing stands out behind his nape."""
    files, build, pictures = pack("old-nod-off")
    x0, y0, x1, y1 = FRONT
    edge = sa.premultiplied(pictures[0])[y0:y1, x0:x1]
    soft = np.clip((np.arange(y0, y1) - y0 + 0.5) / 3, 0, 1)[:, None, None] * np.clip((np.arange(x0, x1) - x0 + 0.5) / 3, 0, 1)[None, :, None]
    gx, gy = np.meshgrid(np.arange(pictures[0].shape[1]), np.arange(pictures[0].shape[0]))
    above = np.interp(gx, *zip(*TOP_EDGE)) - gy
    specks = (gx > TOP_EDGE[0][0] + 1) & (gx < TOP_EDGE[1][0] - 1) & (above > 0.4) & (above < 4)
    for k in range(1, build["frames"] - 1):
        picture = sa.premultiplied(pictures[k])
        picture = nape(picture, NAPE[k]) if k in NAPE else picture
        picture = sa.over(picture, chin_behind(picture))
        skin = picture[127:130, 150:162, :3].reshape(-1, 3)
        if skin.min() > 0.55:
            picture[specks] = np.append(np.median(skin, axis=0), 1)
            picture = sa.inked(picture, sa.stroke(gx.shape, TOP_EDGE, 1.7), TOP_INK)
        picture[y0:y1, x0:x1] = sa.over(edge * soft, picture[y0:y1, x0:x1])
        files[f"frame-{k:03d}.webp"] = sa.encoded(sa.straight(picture), exactly=k == ASLEEP["old"])
    build |= {"action": "old-nod-off-mended", "made": "tools/widget-film/mends.py", "mended": list(range(1, build["frames"] - 1)),
              "take": list(range(build["frames"])), "source": "drawn-actions/old-nod-off, the front edge of his scarf and his vest before his chin"}
    files["build.json"] = written(build)
    return files


def pack(name: str) -> tuple[dict[str, bytes], dict, list[np.ndarray]]:
    """A pack's files, its build.json and its pictures (bytes, nothing under clear pixels)."""
    folder = sa.PACKS / name
    files = {path.name: path.read_bytes() for path in sorted(folder.glob("frame-*.webp"))}
    pictures = [np.asarray(Image.open(io.BytesIO(data)).convert("RGBA")).copy() for data in files.values()]
    for picture in pictures:
        picture[picture[..., 3] == 0] = 0
    return files, json.loads((folder / "build.json").read_text(encoding="utf-8")), pictures


def tips_again(matte: Path) -> bytes:
    """child_scarf_tips.webp: the clip's pictures, moved and laid as the record's build_acts.py does it, and of each the tip of the scarf."""
    sys.path.insert(0, str(HERE.parents[1] / "docs/specs/ui-mocks/living-actions-2026-12-26/tools"))
    import cv2
    import head_and_arm
    import la
    from acts import ACTS
    action, scale = ACTS["child-nod-off"], la.PPU / la.AGES["child"]["videoPx"]
    build = json.loads((sa.PACKS / "child-nod-off" / "build.json").read_text(encoding="utf-8"))
    move = np.float32([[scale, 0, la.ORIGIN[0] - 360 * scale], [0, scale, la.ORIGIN[1] - 1100.8 * scale]])
    left, top = (la.ORIGIN[i] - build["originPx"][i] for i in (0, 1))
    rest, tiles, (x0, y0, x1, y1) = la.premul(la.key("child", "T")), [], TIP_BOX
    for k in NODS:
        picture = la.premul(np.asarray(Image.open(matte / f"{int(action['frames'][k]['b']) + 1:04d}.png").convert("RGBA")))
        picture = cv2.warpAffine(cv2.GaussianBlur(picture, (0, 0), 0.28 / scale), move, (la.W, la.H), flags=cv2.INTER_LINEAR, borderValue=0)
        picture = la.shift(picture, action["still"][0], 0)
        picture = la.shift(picture, 0, round(head_and_arm.align(picture, rest, (380, 600, 520, 764))[1]))
        tile = la.straight(picture)[top + y0:top + y1, left + x0:left + x1].copy()
        tile[tile[..., 3] < 4] = 0
        tiles.append(tile)
    return sa.encoded(np.concatenate(tiles, axis=1), exactly=True)


def written(build: dict) -> bytes:
    return ("{\n" + ",\n".join(f" {json.dumps(key)}: {json.dumps(value)}" for key, value in build.items()) + "\n}\n").encode()


MENDED = {"drawn-actions/old-back-stretch-mended": back_stretch, f"{hands.STRETCHES}-mended": arms_behind_his_head, f"{SEAT_WAVE}-mended": seated_wave,
          "drawn-ages/old-walk-v4b-mended": walk_picture,
          "drawn-actions/child-nod-off-mended": child_nod_off, "drawn-actions/old-nod-off-mended": old_nod_off,
          f"{hands.MIDDLE_BENDS}-mended": sitting_eye, f"{RISES}-mended": getting_up, f"{STOPS}-mended": stays_till_he_stands,
          **{f"drawn-actions/{name}-mended": partial(smiles_on, name) for name in JOYS},
          **{f"drawn-actions/{name}-mended": partial(blinks, name) for name in ("child-wave-walk", "middle-wave-walk", "middle-wave-stand")}}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="write nothing: say which files differ from what this script makes")
    parser.add_argument("--tips", type=Path, metavar="MATTE", help="write child_scarf_tips.webp from the clip's cut-out pictures")
    options = parser.parse_args()
    if options.tips:
        TIPS.write_bytes(tips_again(options.tips))
        print(f"{TIPS.name}: {TIPS.stat().st_size // 1024} KB")
        return 0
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
