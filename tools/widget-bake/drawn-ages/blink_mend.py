#!/usr/bin/env python3
"""Mends a rest's blink frames so that only the eye changes (v4 integration, 16 December 2026).

The round-2 blinks of the grown-up (claude/v4-motion, docs/specs/ui-mocks/v4-motion-2026-12-15/round2/rest-middle-*/blink/,
made by that lane's tools/blink.py) change the eye as Roger saw it, but they also carry another colour under every
semi-transparent pixel of the outline: about 5,600 pixels of each frame, up to 60 levels once premultiplied, all round the
figure. Played over the still rest, the whole outline would flicker for each blink. The alpha is identical everywhere and every
opaque pixel outside the eye is identical, so the mend is mechanical: each blink frame becomes the rest picture, with the
blink's own pixels only where the rest is opaque inside the eye's box (`build.json`'s `blink.eyeInRest` and `eyeSize`, the box
twice the eye's size round its centre, which holds every opaque pixel the blink changes). Frames that equal the rest stay equal.
The older man's blinks (painted on the eye only, `lid_blink.py`) need nothing: `check` finds them clean.

    python3 -I tools/widget-bake/drawn-ages/blink_mend.py mend tools/widget-bake/drawn-ages/rest-middle-stand
    python3 -I tools/widget-bake/drawn-ages/blink_mend.py check tools/widget-bake/drawn-ages/rest-*

`mend` rewrites blink/frame-*.png in place (PNG, RGBA) and records `blink.mended` in build.json; `check` fails when any blink
frame differs from the rest outside the eye's box, or anywhere in alpha.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def load(path: Path) -> np.ndarray:
    with Image.open(path) as image:
        return np.asarray(image.convert("RGBA")).copy()


def eye_box(build: dict, shape: tuple[int, int]) -> tuple[slice, slice]:
    """The eye's box: twice its size round its centre in the rest (rows, columns), clipped to the picture."""
    blink = build["blink"]
    if "eyeInRest" in blink:
        x, y = blink["eyeInRest"]
        width, height = blink["eyeSize"]
        top, bottom, left, right = int(y - height), int(y + height), int(x - width), int(x + width)
    else:  # the older man's painted lid: its own box (left, top, right, bottom), a margin of 4
        left, top, right, bottom = blink["eyeBox"]
        left, top, right, bottom = left - 4, top - 4, right + 4, bottom + 4
        # His seat redone (round 2b, 16 December 2026): the body moved down onto the line by `seat2.bodyShiftPx`, the eye box
        # recorded before the move.
        shift = int(build.get("seat2", {}).get("bodyShiftPx", 0))
        top, bottom = top + shift, bottom + shift
    return slice(max(top, 0), min(bottom, shape[0])), slice(max(left, 0), min(right, shape[1]))


def outside_eye(folder: Path) -> list[str]:
    """Every blink frame that differs from the rest outside the eye's box, or in alpha anywhere."""
    build = json.loads((folder / "build.json").read_text())
    rest = load(folder / "rest.png")
    rows, cols = eye_box(build, rest.shape[:2])
    outside = np.ones(rest.shape[:2], bool)
    outside[rows, cols] = False
    problems = []
    for path in sorted((folder / "blink").glob("frame-*.png")):
        frame = load(path)
        if frame.shape != rest.shape:
            problems.append(f"{path}: {frame.shape}, the rest {rest.shape}")
            continue
        if not np.array_equal(frame[..., 3], rest[..., 3]):
            problems.append(f"{path}: the alpha differs from the rest")
        changed = (np.abs(frame.astype(int) - rest.astype(int)).max(axis=2) > 0) & outside & (rest[..., 3] > 0)
        if changed.any():
            problems.append(f"{path}: {int(changed.sum())} visible pixels differ from the rest outside the eye")
    return problems


def mend(folder: Path) -> None:
    build = json.loads((folder / "build.json").read_text())
    rest = load(folder / "rest.png")
    rows, cols = eye_box(build, rest.shape[:2])
    counts = []
    for path in sorted((folder / "blink").glob("frame-*.png")):
        frame = load(path)
        mended = rest.copy()
        opaque = rest[rows, cols, 3] == 255
        region = mended[rows, cols]
        region[opaque] = frame[rows, cols][opaque]
        mended[rows, cols] = region
        counts.append(int((np.abs(mended.astype(int) - frame.astype(int)).max(axis=2) > 0).sum()))
        Image.fromarray(mended, "RGBA").save(path)
    build["blink"]["mended"] = {
        "what": "only the eye changes: each frame is rest.png, with the blink's pixels only where the rest is opaque inside "
                "the eye's box (tools/widget-bake/drawn-ages/blink_mend.py, 16 December 2026); the outline's semi-transparent "
                "pixels had carried another colour",
        "box": [cols.start, rows.start, cols.stop, rows.stop],
        "pixelsRestoredPerFrame": counts,
    }
    (folder / "build.json").write_text(json.dumps(build, indent=1) + "\n")
    print(f"blink-mend: {folder.name}: {len(counts)} frames, restored {counts}")


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[0] not in ("mend", "check"):
        print(__doc__)
        return 2
    status = 0
    for name in argv[1:]:
        folder = Path(name)
        if argv[0] == "mend":
            mend(folder)
        problems = outside_eye(folder)
        for problem in problems:
            print(f"blink-mend: FAIL {problem}")
        if problems:
            status = 1
        else:
            print(f"blink-mend: {folder.name}: only the eye changes")
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
