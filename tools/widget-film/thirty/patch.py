#!/usr/bin/env python3
"""Small faults of clips that are finished, mended in the clips themselves.

    V=<a python with OpenCV, numpy, Pillow>
    $V tools/widget-film/thirty/patch.py [CLIP ...]

- a part of him that a take has drawn otherwise for a picture or two is his neighbour's (`PATCHES`);
- where one of the child's shoes passes the other leg, a take smears it for a picture: there the leg that stands and the shoe are those of the pictures beside it, each laid as one
  thing, turned and moved to where it is then (`PASSES`);
- the end of the older man's scarf, which hangs down straight when he has got up, settles into the shape it has at the rest (`SETTLED`, tail.py);
- the ends of the grown-up's scarf, which made a hop where the take or the cut has them lie otherwise from one picture to the next, go the way in several (`SWUNG`);
- where a clip comes to a rest, or leaves one, its picture is softer than the drawing of the rest and here and there drawn a little otherwise, and for a moment all his lines changed at
  once. Now the last pictures, in which he is nearly still, take on step by step what the rest's drawing has and they have not (`EASED`), wherever he does not move in them.

The clips have been cut (cut.py) and brought to the walk's colours (the lane of the takes) before this. What a picture was before its mend is written into FOLDER/before, once, and every
mend begins from there: the tool may run as often as one likes.
"""
from __future__ import annotations

import json
import shutil
import sys
from dataclasses import dataclass
from pathlib import Path
from types import SimpleNamespace

import cv2
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.append("/tmp/longroad-widget-bake-venv/lib/python3.13/site-packages")  # what the score asks for and a python with OpenCV may not have
import cut  # noqa: E402
import raws  # noqa: E402
import scarf  # noqa: E402
import score30 as score  # noqa: E402
import tail  # noqa: E402

#: The hem of the grown-up's coat on the ground, when he has sat down: it bulges into the ground for three pictures.
HEM = ((-215, 62), (40, 62), (40, -30), (-215, -30))
#: His far upper arm in the drawing of the seat: it was cut away there, with its outline, and the last picture of his sitting down has it.
FAR_ARM = ((-14, 575), (20, 575), (112, 500), (112, 468), (40, 455), (8, 462), (-3, 492), (-8, 530))
#: Clip: for each picture that is mended, the neighbour (a picture of the same clip, or of another one), the polygon that is its (figure units: right, up), and how far the neighbour
#: is moved for it. The rests come first: the clips go towards them.
PATCHES = {"middle.seat": {0: (("middle.sit", 77), FAR_ARM, (0, 0))},
           "middle.sit": {56: (59, HEM, (8, 2)), 57: (59, HEM, (0, 0)), 58: (59, HEM, (0, 0))}}


Corners = tuple[tuple[float, float], ...]


@dataclass(frozen=True)
class Piece:
    """A part of another picture (of the same clip, or of another one), laid as one thing: the point `there` of that picture comes to `here`, and it is turned round it by `turned` degrees
    (to the left). `only`: what is cut out of the other picture. `place`: the part of this picture whose place it takes; without one it is laid over what is there."""
    of: int | tuple[str, int]
    there: tuple[float, float]
    here: tuple[float, float]
    turned: float
    only: Corners
    place: Corners | None = None


#: The child's near shoe with its cuff, free on all sides.
SHOE = ((98, 218), (128, 186), (113, 171), (107, 158), (152, 108), (152, 78), (118, 78), (60, 123), (36, 133), (36, 160), (72, 200))
#: Clip: for a picture in which a shoe is smeared, the pieces that are laid on it, one after the other: first the leg behind, then the shoe.
PASSES = {
    "child.start": {36: (
        Piece(37, (-26, 108), (8, 105), 2.6, ((-80, 300), (105, 300), (86, 250), (72, 215), (55, 190), (29, 150), (6, 108), (6, 90), (-80, 90)),
              ((-60, 290), (20, 290), (74, 262), (64, 240), (56, 226), (70, 197), (78, 193), (110, 198), (110, 90), (31, 90), (29, 106), (-12, 107), (-60, 107))),
        Piece(37, (112.5, 200), (66.5, 215), -17, SHOE))},
    "child.stop": {22: (
        Piece(23, (8, 115), (20, 115), -0.5, ((-40, 300), (66, 300), (66, 110), (-40, 110)), ((-40, 250), (70, 250), (55, 225), (44, 203), (60, 180), (60, 130), (-40, 130))),
        Piece(21, (62, 107), (39, 108), -1.9, ((38, 192), (130, 215), (130, 50), (30, 50), (34, 85), (40, 100), (41, 115), (33, 130), (30, 165)),
              ((-40, 130), (30, 130), (60, 170), (79, 166), (110, 178), (110, 62), (62, 64), (46, 79), (12, 80), (-40, 80))),
        Piece(("child.start", 37), (112.5, 200), (62.5, 183), 3, SHOE))}}

#: Clip: over how many of its last pictures it comes to the drawing of its rest, and over how many of its first it leaves the one before it.
EASED = {"child.stop": (0, 8), "child.sit": (0, 8), "middle.stop": (0, 6), "middle.sit": (0, 8), "middle.rise": (0, 10), "old.stop": (0, 6), "old.sit": (0, 8), "old.rise": (0, 8)}
#: Clip: the first of its pictures in which the end of his scarf begins to settle; in the last it is nearly as at the rest.
SETTLED = {"old.rise": 108}

#: Clip: for some of its pictures where the tips of his scarf's two ends are, first the outer one, and how far each is moved (figure units, right and up). Between two of them both go evenly.
#: As he sets off the take's ends hang a little further forward for three pictures than at the rest before them; and from the eighth on they are laid anew (scarf.py), a little higher.
SWUNG = {"middle.start": {0: ((-153, 950), (-126, 867), (-18.1, -8.5), (-7.9, -13.2)), 1: ((-157, 948), (-128, 863), (-13.9, -7.6), (-5.7, -9.4)),
                          2: ((-164, 942), (-131, 859), (-7.2, -2.8), (-2.5, -4.7)), 3: ((-171, 938), (-133, 854), (0, 0), (0, 0)), 7: ((-175, 932), (-139, 848), (0, 0), (0, 0)),
                          8: ((-167, 944), (-139, 856), (-7.6, -11.0), (0, -5.2)), 9: ((-168, 943), (-140, 857), (-7.0, -10.2), (0, -4.8)),
                          10: ((-168, 946), (-144, 857), (-6.1, -8.9), (0, -4.2)), 11: ((-169, 950), (-147, 860), (-5.1, -7.4), (0, -3.4)), 12: ((-172, 952), (-150, 863), (-3.9, -5.7), (0, -2.6)),
                          13: ((-176, 952), (-154, 865), (-2.8, -4.0), (0, -1.8)), 14: ((-179, 955), (-156, 867), (-1.7, -2.5), (0, -1.1)), 15: ((-179, 958), (-159, 868), (-0.8, -1.2), (0, -0.5)),
                          16: ((-180, 958), (-164, 868), (0, 0), (0, 0))}}


def read(folder: Path, k: int) -> np.ndarray:
    """A picture as it was before this tool."""
    kept = folder / "before" / f"{k:03d}.webp"
    return raws.premultiplied(np.asarray(Image.open(kept if kept.is_file() else folder / f"{k:03d}.webp").convert("RGBA")))


def area(note: dict, size: tuple[int, int], corners, soft: float) -> np.ndarray:
    (x, y), px = note["originPx"], note["pxPerUnit"]
    sheet = np.zeros(size, np.uint8)
    cv2.fillPoly(sheet, [np.round(np.array([[x + r * px, y - u * px] for r, u in corners]) * 16).astype(np.int32)], 255, cv2.LINE_AA, 4)
    return cv2.GaussianBlur(sheet.astype(np.float32) / 255, (0, 0), soft)


def swung(picture: np.ndarray, note: dict, tips: tuple, moves: tuple) -> np.ndarray:
    """A picture with the two ends of his scarf moved: at the tips as far as `moves` says, at the knot and along his coat not at all."""
    (ox, oy), px = note["originPx"], note["pxPerUnit"]
    laid = SimpleNamespace(px=px, origin=(ox, oy))
    rows, back = scarf._back(picture, laid)
    line = np.full(picture.shape[0], -1e3, np.float32)
    line[rows.start:rows.stop] = back
    x, y = raws.grid(*picture.shape[:2])
    knot = complex(ox + scarf.KNOT[0] * px, oy - scarf.KNOT[1] * px)
    w = x + 1j * y - knot
    outer, inner = (complex(ox + right * px, oy - up * px) - knot for right, up in tips)
    over = np.clip(np.angle(w / inner) / np.angle(outer / inner), 0, 1)
    way = sum(share * complex(right, -up) * px for share, (right, up) in zip((over, 1 - over), moves))
    reach = np.abs(w) / (over * abs(outer) + (1 - over) * abs(inner))
    way = way * np.clip(reach, 0, 1.2) ** 1.5 * np.clip((line[:, None] - 1 - x) / (30 * px), 0, 1)
    made = np.clip(cv2.remap(picture, np.float32(x - way.real), np.float32(y - way.imag), cv2.INTER_CUBIC, borderValue=0), 0, 1)
    made[..., :3] = np.minimum(made[..., :3], made[..., 3:])
    return np.where((np.abs(way) > 0.02)[..., None], made, picture)


def passes(folder: Path, k: int, note: dict, pieces: tuple[Piece, ...]) -> np.ndarray:
    """A picture with the leg that stands and the shoe that passes it laid anew."""
    made = read(folder, k)
    for one in pieces:
        from_, at = one.of if isinstance(one.of, tuple) else (folder.name, one.of)
        theirs, turn = json.loads((cut.CLIPS / from_ / "build.json").read_text(encoding="utf-8")), np.radians(one.turned)
        there = read(cut.CLIPS / from_, at)
        there = there * area(theirs, there.shape[:2], one.only, 0.7)[..., None]
        m = np.array([[np.cos(turn), np.sin(turn)], [-np.sin(turn), np.cos(turn)]]) * note["pxPerUnit"] / theirs["pxPerUnit"]
        was, comes = (np.array([b["originPx"][0] + right * b["pxPerUnit"], b["originPx"][1] - up * b["pxPerUnit"]]) for b, (right, up) in ((theirs, one.there), (note, one.here)))
        laid = np.clip(cv2.warpAffine(there, np.float32(np.hstack([m, (comes - m @ was)[:, None]])), made.shape[1::-1], flags=cv2.INTER_CUBIC), 0, 1)
        laid[..., :3] = np.minimum(laid[..., :3], laid[..., 3:])
        if one.place is None:
            made = laid + made * (1 - laid[..., 3:])
        else:
            much = area(note, made.shape[:2], one.place, 1.0)[..., None]
            made = made * (1 - much) + laid * much
    return np.clip(made, 0, 1)


def rest(word: str, side: str, note: dict, size: tuple[int, int]) -> np.ndarray:
    """The drawing of the rest a clip begins or ends in, laid as the clip's pictures are."""
    age, name = word.split(".")
    shelf = score.library(age)
    clip, drawn = shelf.clip(name), shelf.rest(note[side])
    picture = raws.premultiplied(np.asarray(Image.open(drawn.drawing.file).convert("RGBA")))
    z, beside = note["pxPerUnit"] / drawn.drawing.px, drawn.offset - clip.shots[0 if side == "from" else -1].offset
    (x, y), at = note["originPx"], drawn.drawing
    into = np.float32([[z, 0, x - z * at.x + beside * note["pxPerUnit"] / score.WIDGET], [0, z, y - z * at.y]])
    made = cv2.warpAffine(picture, into, size[::-1], flags=cv2.INTER_AREA if z < 1 else cv2.INTER_CUBIC)
    return np.clip(made, 0, 1)


def eased(word: str, folder: Path, note: dict, made: dict[int, np.ndarray]) -> None:
    """Gives a clip's first and last pictures what the rest beside them has more than the one next to it, the less the further off they are, and only where he hardly moves."""
    for side, many in zip(("from", "to"), EASED.get(word, (0, 0))):
        last = 0 if side == "from" else note["frames"] - 1

        def now(k: int) -> np.ndarray:
            return made[k] if k in made else read(folder, k)

        nearest = now(last)
        more = rest(word, side, note, nearest.shape[:2]) - nearest if many else None
        for n in range(many):
            k = last + n if side == "from" else last - n
            here = now(k)
            # what the rest has more lies where his lines lie in this picture: it goes the small way with them
            way = raws.flow(here, nearest, 4.0, half=False) if k != last else np.zeros((*here.shape[:2], 2), np.float32)
            x, y = raws.grid(*here.shape[:2])
            x, y = np.float32(x + way[..., 0]), np.float32(y + way[..., 1])
            left = cv2.GaussianBlur(np.abs(here - cv2.remap(nearest, x, y, cv2.INTER_LINEAR)).max(2), (0, 0), 2.5)
            fits = np.clip(2 - left / 0.06, 0, 1) * np.clip(2 - np.hypot(way[..., 0], way[..., 1]) / 5, 0, 1)
            share = (many - n) / (many + 1)
            new = np.clip(here + share * fits[..., None] * cv2.remap(more, x, y, cv2.INTER_LINEAR), 0, 1)
            new[..., :3] = np.minimum(new[..., :3], new[..., 3:])
            made[k] = new


def main(words: list[str]) -> int:
    for word in words or list(dict.fromkeys([*PATCHES, *PASSES, *SWUNG, *SETTLED, *EASED])):
        folder = cut.CLIPS / word
        note = json.loads((folder / "build.json").read_text(encoding="utf-8"))
        made = {}
        for k, (other, corners, (right, up)) in PATCHES.get(word, {}).items():
            here, (from_, at) = read(folder, k), other if isinstance(other, tuple) else (word, other)
            theirs = json.loads((cut.CLIPS / from_ / "build.json").read_text(encoding="utf-8"))
            z = note["pxPerUnit"] / theirs["pxPerUnit"]
            moves = [note["originPx"][c] - z * theirs["originPx"][c] + way * note["pxPerUnit"] for c, way in ((0, right), (1, -up))]
            there = cv2.warpAffine(read(cut.CLIPS / from_, at), np.float32([[z, 0, moves[0]], [0, z, moves[1]]]), here.shape[1::-1], flags=cv2.INTER_LINEAR)
            much = area(note, here.shape[:2], corners, 2.0)[..., None]
            made[k] = here * (1 - much) + there * much
        made.update({k: passes(folder, k, note, pieces) for k, pieces in PASSES.get(word, {}).items()})
        known = SWUNG.get(word, {})
        for k in range(max(known, default=-1) + 1):
            tips, moves = ([tuple(np.interp(k, sorted(known), [known[n][c][a] for n in sorted(known)]) for a in (0, 1)) for c in pair] for pair in ((0, 1), (2, 3)))
            if np.abs(moves).max() > 0:
                made[k] = swung(made[k] if k in made else read(folder, k), note, tips, moves)
        if word in SETTLED:
            hangs = {k: read(folder, k) for k in range(SETTLED[word], note["frames"])}
            made.update(tail.settled(hangs, rest(word, "to", note, hangs[SETTLED[word]].shape[:2]), note["originPx"], note["pxPerUnit"]))
        eased(word, folder, note, made)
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
