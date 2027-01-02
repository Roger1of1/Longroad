#!/usr/bin/env python3
"""The older man's answers to a finger, with a face that lives (1 January 2027; docs/plans/2027-01-01-widget-film.md, section 3.6;
docs/handoffs/living-actions.md, "Small acts made from the drawings").

In the packs of 26 December one and the same picture of his face looks at us for 1.8 s while he waves. The clip it was taken from has the same
head with the smile growing and going, and his turn back to the road with the lids shut. Here those pictures are played: he turns with his
lids shut, smiles a little, the smile grows, his eyes shut for joy where it is widest, it goes again, he turns back with his lids shut.
Nothing is drawn anew but the two lids of that one moment (`lids_shut`): a lens grown over with what is round the eye, and a stroke of ink.
Arm, body, scarf and ground are those of the December packs, made by the same tools; with December's face (`--december`) this file makes the
December packs, bit for bit.

The wave of his walk is there three times, begun at the walk's pictures 0, 5 and 10, for the three places the ground can have (plan, 3.4). Where he
stands and where he sits it is there once each; there his head is back on the road before his hand is down.

    R=docs/specs/ui-mocks/living-actions-2026-12-26                   # the record; its clips are on the branch claude/living-actions
    python -B $R/tools/matte_clip.py old-wave-walk-2.mp4 WORK/old-wave-walk-2 0.2
    python -B tools/widget-film/old_answers.py WORK                   # every pack into tools/widget-bake/drawn-actions/
    python -B tools/widget-film/old_answers.py WORK --only old-wave-walk-5 --out DIR

Made with OpenCV 5.1.0, numpy 2.5.5, Pillow 13.0.0 and ffmpeg 6.1.1 (the bake's own Python has no OpenCV: it only reads the packs).
"""
from __future__ import annotations

import argparse
import contextlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
RECORD = HERE.parents[1] / "docs/specs/ui-mocks/living-actions-2026-12-26/tools"
sys.path.insert(0, str(HERE))
import small_acts as sa  # noqa: E402

CLIP = "old-wave-walk-2"

#: The clip's pictures in which he looks at us, from a closed smile to the widest he may have here (42; the clip has wider ones). "42=": the
#: same with his lids shut. And those in which his head is turning, his lids down.
LOOKS, LIDS_DOWN = (36, 45, 53, 52, 42, "42="), (62, 63, 64, 65, 66, 67, 68)
#: The head of each picture: a time in the clip (24 pictures a second).
FACE = {1: 2.2, 2: 4.6, 3: 67, 4: 65, 5: 63,
        6: 36, 7: 36, 8: 45, 9: 53, 10: 52, 11: 42, 12: "42=", 13: "42=", 14: 42, 15: 52, 16: 53, 17: 45, 18: 36, 19: 36, 20: 36, 21: 36, 22: 36,
        23: 62, 24: 64, 25: 66, 26: 68, 27: 70, 28: 73, 29: 76}
#: Where he stands or sits he turns back to the road two tenths of a second sooner, before his hand is down.
FACE_AT_REST = {**{k: time for k, time in FACE.items() if k < 21}, 21: 62, 22: 64, 23: 66, 24: 68, 25: 70, 26: 72, 27: 74, 28: 76, 29: 78}
#: How large the clip is laid on him, and how far below the place of its neck (px): the seated man's head is drawn larger, and deeper in the scarf.
LAID = {"S": (1.0, 0.0), "T": (1.04, 7.0)}
#: His head bows a little with the smile (degrees).
NOD = {9: 1, 10: 2.5, 11: 3.5, 12: 3.5, 13: 3, 14: 1.8, 15: 0.8}
#: The walk's pictures under which the clip's own near hand shows below the hand that comes down (picture 27): cut away there.
CUT = {27: (7, 12)}


class Tools:
    """The record's tools, which read their folders from the command line as they are imported."""

    def __init__(self, work: Path):
        argv, sys.argv = sys.argv, ["old_answers", str(work), "-"]
        sys.path.insert(0, str(RECORD))
        import build_heads
        import head_and_arm
        import la
        import look
        import people
        sys.argv = argv
        self.la, self.look, self.people, self.heads, self.join = la, look, people, build_heads, head_and_arm
        self.him = people.Person("old", str(work / CLIP / "matte"))
        self.wave = build_heads.WALK["old"]
        self.times: dict[str, int] = {}
        #: The walk's pictures as mends.py has mended them; December's packs have them as they were.
        self.mended = True

    def time(self, t) -> float:
        """A time of the clip as the record's tools take it; a picture with shut lids is put behind the clip's own."""
        if not isinstance(t, str):
            return t
        if t not in self.times:
            self.him.clip.append(self.lids_shut(self.him.clip[int(t.rstrip("="))]))
            self.times[t] = len(self.him.clip) - 1
        return self.times[t]

    def eyes(self, head: np.ndarray) -> list[tuple[float, float]]:
        """The middles of his two eyes in a picture that looks at us: the two dark ovals behind the glasses."""
        import cv2
        colour = np.where(head[..., 3:] > 0.5, head[..., :3] / np.maximum(head[..., 3:], 0.5), 1).mean(2)
        top = int(np.nonzero((head[..., 3] > 0.5)[:, 250:480].sum(1) > 12)[0][0])
        dark = (colour < 0.34) & (head[..., 3] > 0.9)
        dark[:top + 45] = dark[top + 95:] = False
        count, _, box, _ = cv2.connectedComponentsWithStats(dark.astype(np.uint8))
        found = [box[j] for j in range(1, count) if box[j][4] > 50 and 5 <= box[j][2] <= 12 and 9 <= box[j][3] <= 20]
        assert len(found) == 2, f"{len(found)} eyes"
        return sorted((x + w / 2 - 0.5, y + h / 2 - 0.5) for x, y, w, h, _ in found)

    def lids_shut(self, head: np.ndarray) -> np.ndarray:
        """The picture with both eyes shut: each grown over with what is round it in its lens, and a stroke of the drawing's ink for the lid."""
        out = head.copy()
        for x, y in self.eyes(head):
            box = np.s_[int(y) - 14:int(y) + 15, int(x) - 12:int(x) + 13]
            far = np.sqrt(((self.la.GX[box] - x) / 6.4) ** 2 + ((self.la.GY[box] - y) / 10.0) ** 2)
            hole, lens = far <= 1, out[box][..., :3].copy()
            lens[hole] = lens[~hole & (far < 1.25)].mean(0)
            for _ in range(1500):
                lens[hole] = ((np.roll(lens, 1, 0) + np.roll(lens, -1, 0) + np.roll(lens, 1, 1) + np.roll(lens, -1, 1)) / 4)[hole]
            lid = stroke(box, ((x - 5.8, y + 2.0), (x, y + 3.6), (x + 5.8, y + 1.6)), 2.1, 1.2)[..., None]
            out[box][..., :3] = lens * (1 - lid) + np.array([0.10, 0.07, 0.05], np.float32) * lid
        return out

    def under(self, k: int, step: int, base: np.ndarray, arm: float):
        """What is cut away from the arm of picture k, with the walk's picture `step` under it: December's cut, which was drawn for step 12."""
        if step not in CUT.get(k, ()):
            return None
        place = lambda b: np.array(self.join.align(self.la.sample(self.him.clip, arm), b, self.him.c["box"])[:2])
        move = place(base) - place(self.la.premul(self.walking(12)))
        return [tuple(np.array(p) + move) for p in self.wave["cut"][27]]

    def walking(self, step: int) -> np.ndarray:
        """The walk's picture (bytes) on the record's stage, mended where it is mended."""
        if not self.mended:
            return self.la.walk("old", 3 * step)
        walk = sa.posture("old", "walk")
        return self.la.raw(str(walk.files[step % len(walk)]), sa.ground(walk.source)["originPx"])


def stroke(box, points, width: float, ends: float, fine: int = 8) -> np.ndarray:
    """The curve through three points as coverage 0 ... 1 in the box, `width` in the middle and `ends` at its ends."""
    top, left = box[0].start, box[1].start
    size = box[1].stop - left, box[0].stop - top
    a, m, b = (np.array(p, float) for p in points)
    t = np.linspace(0, 1, 160)[:, None]
    line = (1 - t) ** 2 * a + 2 * t * (1 - t) * (2 * m - (a + b) / 2) + t ** 2 * b
    image = Image.new("L", (size[0] * fine, size[1] * fine), 0)
    draw = ImageDraw.Draw(image)
    for i, (x, y) in enumerate(line):
        r = (ends + (width - ends) * np.sin(np.pi * i / 159) ** 0.6) / 2 * fine
        cx, cy = (x - left + 0.5) * fine, (y - top + 0.5) * fine
        draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return np.asarray(image.resize(size, Image.BOX), np.float32) / 255


def wave_walk(tools: Tools, start: int, face: dict, nod: dict) -> list[np.ndarray]:
    """The wave in the walk, begun at the walk's picture `start`: build_heads.py's, but for the face."""
    la, wave = tools.la, tools.wave
    frames = [tools.walking(start)]
    for k in range(1, wave["n"]):
        step = (k + start) % la.AGES["old"]["cycle"]
        base = la.premul(tools.walking(step))
        arm = tools.people.at(wave["arm"], k) if min(wave["arm"]) <= k <= max(wave["arm"]) else None
        away = wave["up"][0] <= k <= wave["up"][1]
        turn = wave["wave"]
        picture, _ = tools.him.put(base, tools.him.no_far_arm(base, 3 * step) if away else base, tools.time(face[k]), arm,
                                   deg=turn.get(k, 0), before=turn.get(k - 1, 0) if k in turn else 0, nod=nod.get(k, 0),
                                   cutarm=tools.under(k, step, base, arm) if arm is not None else None)
        frames.append(la.straight(picture))
    return frames + [frames[0]]


def wave_at_rest(tools: Tools, end: str, face: dict, nod: dict, size: float = 1.0, lower: float = 0.0) -> list[np.ndarray]:
    """The wave where he stands ("S") or sits ("T"): build_heads.py's, but for the face, and for how large and how low the clip is laid (`laid`)."""
    la, people, wave = tools.la, tools.people, tools.wave
    own = la.key("old", end)
    base = la.premul(own)
    _, right, down, turn = tools.him.place(base)
    without = people.seat_without_far_arm("old") if end == "T" else base
    first, last = tools.heads.SEAT["old"] if end == "T" else (min(wave["arm"]), max(wave["arm"]))
    frames, heads = [own], {}
    for k in range(1, wave["n"]):
        up, turns = first <= k <= last, wave["wave"]
        arm = people.at(wave["arm"], k) if up and min(wave["arm"]) <= k <= max(wave["arm"]) else None
        with laid(tools, size, lower):
            picture, _ = tools.him.put(base, without if up else base, tools.time(face[k]), arm, deg=turns.get(k, 0), before=turns.get(k - 1, 0) if k in turns else 0,
                                       nod=nod.get(k, 0), off=(right, down), turn=turn, cut=people.EDGE["old", "T"] if end == "T" else None)
        heads[k] = people.LAST
        frames.append(la.straight(picture))
    frames = people.finish(frames + [own], "old", end * 2, uncut=heads)
    return [own if k in (0, wave["n"]) else kept(la, frame, own) for k, frame in enumerate(frames)] if tools.mended else frames


@contextlib.contextmanager
def laid(tools: Tools, size: float, lower: float):
    """While this holds, the record's tools take the clip's pictures so many times as large, and lay them `lower` px below the place where their neck fits his."""
    import cv2
    la, join, neck = tools.la, tools.join, tools.him.c["neck"]
    sample, align = la.sample, join.align
    about = cv2.getRotationMatrix2D(tuple(map(float, neck)), 0, size)
    if size != 1:
        la.sample = lambda clip, t: np.clip(cv2.warpAffine(sample(clip, t), about, (la.W, la.H), flags=cv2.INTER_CUBIC, borderValue=0), 0, 1)
    join.align = lambda clip, his, box: (lambda x, y, error: (x, y + lower, error))(*align(clip, his, box))
    try:
        yield
    finally:
        la.sample, join.align = sample, align


def kept(la, frame: np.ndarray, own: np.ndarray) -> np.ndarray:
    """The picture with the rest's own bytes wherever it shows the rest: what does not move must not simmer."""
    frame = la.one_drawing(frame).copy()
    same = np.abs(la.premul(frame) - la.premul(own)).max(axis=2) < 1.6 / 255
    frame[same] = own[same]
    return frame


def save(tools: Tools, folder: Path, frames: list[np.ndarray], info: dict, start: int = 0) -> None:
    """A pack in the form of the small acts' (small_acts.py): each picture once, the first and the last the neighbour's own bytes."""
    la = tools.la
    last = len(frames) - 1
    frames = [frame if k in (0, last) else la.one_drawing(frame) for k, frame in enumerate(frames)]
    each = list(dict.fromkeys(frame.tobytes() for frame in frames))
    take = [each.index(frame.tobytes()) for frame in frames]
    x0, y0, x1, y1 = Image.fromarray(np.max([frame[..., 3] for frame in frames], axis=0)).getbbox()
    assert min(x0, y0) > 0 and x1 < la.W and y1 < la.H, "cut off at the stage"
    box = (x0 - sa.MARGIN, y0 - sa.MARGIN, x1 + sa.MARGIN, min(la.H, y1 + sa.MARGIN))
    walks = info["from"] == info["to"] == "W"
    road = sa.table().clips["old.walk"].road if walks else (0.0,)
    build = {"action": folder.name, "age": "old", **info, **({"first": start} if start else {}), "made": "tools/widget-film/old_answers.py",
             "frames": last + 1, "fps": sa.FPS, "seconds": last / sa.FPS, "take": take,
             "footTravelPxPerFrame": [round(road[(k + start) % len(road)] * la.PPU, 2) for k in range(last)], "pxPerUnit": la.PPU,
             "canvas": [box[2] - box[0], box[3] - box[1]], "originPx": [la.ORIGIN[0] - box[0], la.ORIGIN[1] - box[1]],
             "play": "each picture is there once: show them in the order of take; the first is the picture the neighbour shows next, the last the "
                     "neighbour's first: play all but the last, then go on"}
    folder.mkdir(parents=True, exist_ok=True)
    for path in folder.iterdir():
        path.unlink()
    for i in range(len(each)):
        k = take.index(i)
        data = sa.encoded(frames[k][box[1]:box[3], box[0]:box[2]], exactly=not walks or k in (0, last))
        (folder / f"frame-{i:03d}.webp").write_bytes(data)
    lines = ",\n".join(f" {json.dumps(key)}: {json.dumps(value)}" for key, value in build.items())
    (folder / "build.json").write_text("{\n" + lines + "\n}\n", encoding="utf-8")
    print(f"{folder.name}: {last / sa.FPS} s, {len(each)} pictures, {sum(path.stat().st_size for path in folder.iterdir()) // 1024} KB")


def waves(tools: Tools, out: Path, name: str) -> None:
    start = int(name.rpartition("-")[2])
    info = {"from": "W", "to": "W", "source": f"clips/{CLIP}.mp4 (head and far arm); everything else: the walk, every third drawn frame",
            "headTimes": [0, *FACE.values(), 80], "forearmDeg": tools.wave["wave"], "nodDeg": NOD}
    save(tools, out / name, wave_walk(tools, start, FACE, NOD), info, start)


def waves_at_rest(tools: Tools, out: Path, name: str) -> None:
    end = "T" if "seat" in name else "S"
    info = {"from": end, "to": end, "source": f"clips/{CLIP}.mp4 (head and far arm); everything else: the rest, as it is",
            "headTimes": [0, *FACE_AT_REST.values(), 80], "forearmDeg": tools.wave["wave"], "nodDeg": NOD}
    save(tools, out / name, wave_at_rest(tools, end, FACE_AT_REST, NOD, *LAID[end]), info)


PLANS = {**{f"old-wave-walk-{start}": waves for start in (0, 5, 10)},
         **{f"old-{place}-living": waves_at_rest for place in ("wave-stand", "seat-wave")}}


def december(tools: Tools, out: Path) -> None:
    """The waves with December's one face, saved as the record saves: its packs old-wave-walk, old-wave-stand and old-seat-wave, bit for bit."""
    tools.mended = False
    wave = tools.wave
    times = [tools.heads.head_t(wave["head"], k) for k in range(wave["n"] + 1)]
    road = tools.look.walk_travel("old")
    for name, end in (("old-wave-walk", "W"), ("old-wave-stand", "S"), ("old-seat-wave", "T")):
        face = dict(enumerate(times))
        frames = wave_walk(tools, 0, face, wave["nod"]) if end == "W" else wave_at_rest(tools, end, face, wave["nod"])
        over = "the walk loop, every third drawn frame" if end == "W" else "the rest, as it is"
        tools.la.save_pack(str(out / name), frames, {
            "action": name, "age": "old", "from": end, "to": end, **({"cycles": 2} if end == "W" else {}),
            "source": f"clips/{CLIP}.mp4 (head and far arm); everything else: {over}",
            "headTimes": [round(t, 1) for t in times], "forearmDeg": wave["wave"], "nodDeg": wave["nod"],
            "footTravelPxPerFrame": [road[k % len(road)] if end == "W" else 0 for k in range(wave["n"])]})


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("work", type=Path, help="the cut-out clips, a folder each")
    parser.add_argument("--only", help="the packs to make, by name, with commas")
    parser.add_argument("--out", type=Path, default=sa.PACKS, help="where the packs go")
    parser.add_argument("--december", action="store_true", help="the December wave instead, to compare with its pack (give --out)")
    options = parser.parse_args()
    wanted = options.only.split(",") if options.only else list(PLANS)
    if set(wanted) - set(PLANS):
        raise SystemExit(f"no such pack: {', '.join(sorted(set(wanted) - set(PLANS)))}")
    tools = Tools(options.work.resolve())
    if options.december:
        december(tools, options.out)
        return 0
    for name in wanted:
        PLANS[name](tools, options.out, name)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
