#!/usr/bin/env python3
"""The table of his life (drawn-minutes/life.json): what the drawn person in the Home Screen widget does. This file reads it, completes the
rows whose pictures are a pack of their own (`needs`, tools/widget-bake/drawn-actions/<age>-<name>/build.json), leaves out what is not drawn
yet, and checks that everything fits together: every scene and every answer is a chain in which each clip begins in the posture the one
before it ended in. The table's own `note` says what each field means. Standard library only: the baker (clip_bake.py), the film (film.py) and
the tests share it.

    python3 tools/widget-bake/life.py            # the faults (exit 1), or what is drawn and what is still missing
"""
from __future__ import annotations

import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
LIFE = HERE / "drawn-minutes" / "life.json"
ACTIONS = "drawn-actions"

FORMAT, VERSION, FPS = "longroad-drawn-life", 1, 10
AGES = ("child", "middle", "old")
KINDS = ("loop", "rest", "act")
DAYS = ("fine", "tired")
#: A minute: every font repeats after it, so no clip is longer and every loop goes into it a whole number of times.
MINUTE = 600
#: The drawn packs' scale (px a figure unit) and what their build.json calls the three postures.
PACK_PX_PER_UNIT = 0.48
LETTERS = {"W": "walk", "S": "stand", "T": "seat"}
#: The clips by which he goes from one posture to another by himself (`DrawnFigureProgramme.links`).
WAYS = ("stop", "sit", "doze", "wake", "rise", "start")


class Fault(Exception):
    """The table cannot be used; `faults` says why, one line each."""

    def __init__(self, faults: list[str]):
        super().__init__("; ".join(faults))
        self.faults = faults


@dataclass(frozen=True)
class Picture:
    """One drawn picture: `frame` of the folder `pack` (under tools/widget-bake), a frame's number or the name of a file."""

    pack: str
    frame: int | str


@dataclass(frozen=True)
class Clip:
    """One clip, complete: its pictures 0 to N (a loop's 0 to N - 1, a rest's one) and the road's way in each of its N frames."""

    name: str
    kind: str
    start: str
    end: str
    frames: int
    road: tuple[float, ...]
    pictures: tuple[Picture, ...]
    what: str

    @property
    def age(self) -> str:
        return self.name.split(".")[0]

    @property
    def action(self) -> str:
        return self.name.split(".")[1]


@dataclass
class Life:
    """The table and what of it is drawn: `clips` by name, `missing` with the reason for each clip left out."""

    table: dict
    clips: dict[str, Clip] = field(default_factory=dict)
    missing: dict[str, str] = field(default_factory=dict)

    def plays(self, age: str, steps: list) -> bool:
        """Whether every clip of `steps` is drawn for `age`."""
        return all(f"{age}.{step}" in self.clips for step in steps if isinstance(step, str))

    def look(self, age: str, posture: str) -> str | None:
        """The posture in which `age` looks at us out of `posture`; None where that is not drawn, or where he would look and have no answer
        (`DrawnFigureClips.look`)."""
        look = self.table["looks"].get(posture)
        drawn = f"{age}.{posture}" in self.clips and f"{age}.{look}" in self.clips
        return look if drawn and self.answer(age, 1, look) is not None else None

    def answers(self, row: dict, age: str) -> bool:
        """Whether the answer `row` is one of `age`'s with what is drawn."""
        return age in row["ages"] and self.plays(age, row["steps"]) and not (row.get("looks") and self.look(age, row["on"]) is None)

    def played(self) -> set[str]:
        """The clips he needs: the loops and the rests, the blinks, the ways from one posture to another, the scenes, and of the answers to
        one touch in one posture the first that is drawn (no other is ever given)."""
        names = {name for name, clip in self.clips.items() if clip.kind != "act" or clip.action in WAYS}
        for age in AGES:
            rows = [row["steps"] for row in self.scenes(age)] + [[rest["blink"]] for rest in self.table["rests"].values()]
            for touch, on in dict.fromkeys((row["touch"], row["on"]) for row in self.table["answers"]):
                rows += [row["steps"] for row in self.table["answers"] if (row["touch"], row["on"]) == (touch, on) and self.answers(row, age)][:1]
            names |= {f"{age}.{step}" for steps in rows for step in steps if isinstance(step, str)}
        return names & set(self.clips)

    def scenes(self, age: str) -> list[dict]:
        """The scenes `age` can play."""
        return [row for row in self.table["scenes"] if age in row["ages"] and self.plays(age, row["steps"])]

    def answer(self, age: str, touch: int, on: str) -> list | None:
        """The steps of the answer to touch `touch` (1 the first in a row) of `age` in the posture `on`: the first row that is drawn, and
        for a touch the table has no row of, the last touch's before it. None: he has no answer there."""
        for count in range(touch, 0, -1):
            for row in self.table["answers"]:
                if row["touch"] == count and row["on"] == on and self.answers(row, age):
                    return row["steps"]
        return None


def played_files(folder: Path) -> list[Path] | None:
    """The pictures of a sequence (drawn-sequences/<name>) in the order and at the rate they are played, from sequences.json; None for any
    other pack. Until 1 January 2027 the table's numbers, which count these, were looked up among the drawn ones: the child's stop ended in
    the middle of a step, and his setting off began with his arms over his head."""
    listing = folder.parent / "sequences.json"
    if not listing.is_file():
        return None
    entry = json.loads(listing.read_text(encoding="utf-8"))["sequences"].get(folder.name, {})
    return [folder.parent / name for name in entry["played"]["frames"]] if "played" in entry else None


def frame_file(folder: Path, frame: int | str) -> Path | None:
    """The file of `frame` in `folder` or in its folder `odd` (the frames between the ones a transition keeps for the app): frame-<n> with
    two or three digits, png or webp, or <word>; None where there is none. A sequence of the child's is drawn at 12 pictures a second and
    played at 10, so there a number counts the pictures as they are played, as Home counts them."""
    as_played = played_files(folder)
    if as_played is not None and isinstance(frame, int):
        return as_played[frame] if frame < len(as_played) and as_played[frame].is_file() else None
    names = [frame] if isinstance(frame, str) else [f"frame-{frame:02d}", f"frame-{frame:03d}"]
    for place in (folder, folder / "odd"):
        for name in names:
            for suffix in (".png", ".webp"):
                path = place / (name + suffix)
                if path.is_file():
                    return path
    return None


def read(path: Path = LIFE, root: Path = HERE) -> Life:
    """The table at `path`, with the packs under `root`. Raises `Fault` for a table that does not fit together."""
    table = json.loads(Path(path).read_text(encoding="utf-8"))
    faults = check_head(table)
    if faults:
        raise Fault(faults)
    life = Life(table)
    for name, row in table["clips"].items():
        faults += check_row(name, row, table)
    if faults:
        raise Fault(faults)
    for name, row in table["clips"].items():
        if "needs" in row:
            faults += complete(life, name, row, Path(root))
        elif not (Path(root) / row["pack"]).is_dir():
            life.missing[name] = f"the folder {row['pack']} is not there"
        else:
            life.clips[name] = Clip(name, row["kind"], row["from"], row["to"], row["frames"], tuple(row["road"]), (), row["what"])
    if not faults:
        faults += resolve(life)
    faults += check_chains(table)
    faults += check_looks(life)
    faults += check_drawn(life, Path(root))
    if faults:
        raise Fault(faults)
    return life


# MARK: - The rows

def check_head(table: dict) -> list[str]:
    faults = []
    if (table.get("format"), table.get("version"), table.get("fps")) != (FORMAT, VERSION, FPS):
        faults.append(f"format {table.get('format')} {table.get('version')} at {table.get('fps')} a second, not {FORMAT} {VERSION} at {FPS}")
    for key in ("postures", "rests", "looks", "day", "touch", "clips", "scenes", "answers"):
        if key not in table:
            faults.append(f"no {key}")
    if faults:
        return faults
    day, touch = table["day"], table["touch"]
    if not (0 <= day["morning"] < day["evening"] < day["night"] <= 24):
        faults.append(f"day: {day}")
    if not (touch["soonest"] >= 1 and touch["wait"] >= 0 and touch["peace"] >= 1):
        faults.append(f"touch: {touch}")
    if not touch.get("margin", 0) >= 1:
        faults.append(f"touch: margin {touch.get('margin')}: the answer would begin before the phone can have drawn it")
    orders = touch.get("orders") or []
    if not orders or any(sorted(set(order)) != sorted(order) or not order or not set(order) <= {1, 2, 3, 4} for order in orders):
        faults.append(f"touch: orders {orders}")
    elif len(orders) > 1 and any(order[0] == orders[index - 1][0] for index, order in enumerate(orders)):
        faults.append(f"touch: orders {orders}: he would greet you the same way twice running")
    for posture, look in table["looks"].items():
        if posture not in table["postures"] or look not in table["postures"] or look in table["looks"]:
            faults.append(f"look {look} out of {posture}: no such postures")
    return faults


def check_row(name: str, row: dict, table: dict) -> list[str]:
    """What is wrong with one clip's row as it stands in the table."""
    faults = []
    if not re.fullmatch(r"(child|middle|old)\.[a-z][A-Za-z0-9]*", name):
        faults.append(f"{name}: a clip is <age>.<name>")
    for key in ("kind", "from", "to", "what"):
        if key not in row:
            return faults + [f"{name}: no {key}"]
    if row["kind"] not in KINDS:
        faults.append(f"{name}: kind {row['kind']}")
    for key in ("from", "to"):
        if row[key] not in table["postures"]:
            faults.append(f"{name}: no posture {row[key]}")
    if row["kind"] != "act" and not row["from"] == row["to"] == name.split(".")[-1]:
        faults.append(f"{name}: a {row['kind']} shows the posture it is named after")
    if "needs" in row:
        extra = {"frames", "road", "pack", "take"} & set(row)
        if extra:
            faults.append(f"{name}: {', '.join(sorted(extra))} come with the pack {row['needs']}")
        if not re.fullmatch(name.split(".")[0] + r"(-[a-z0-9]+)+", row["needs"]):
            faults.append(f"{name}: the pack {row['needs']} is not <age>-<name>")
        return faults
    for key in ("frames", "road", "pack", "take"):
        if key not in row:
            return faults + [f"{name}: no {key}"]
    count = {"loop": row["frames"], "rest": 1, "act": row["frames"] + 1}.get(row["kind"], -1)
    if len(row["take"]) != count:
        faults.append(f"{name}: {len(row['take'])} pictures for a {row['kind']} of {row['frames']} frames")
    if len(row["road"]) != row["frames"]:
        faults.append(f"{name}: {len(row['road'])} pieces of road for {row['frames']} frames")
    return faults + check_length(name, row["kind"], row["frames"])


def check_length(name: str, kind: str, frames: int) -> list[str]:
    if kind == "rest" and frames != 0:
        return [f"{name}: a rest has no frames"]
    if kind == "loop" and (frames <= 0 or MINUTE % frames):
        return [f"{name}: a loop of {frames} frames does not go into a minute"]
    if kind == "act" and not 0 < frames < MINUTE:
        return [f"{name}: {frames} frames"]
    return []


def complete(life: Life, name: str, row: dict, root: Path) -> list[str]:
    """The clip of a row that `needs` a pack, from the pack's build.json; left out while the folder is not there."""
    folder = root / ACTIONS / row["needs"]
    if not (folder / "build.json").is_file():
        life.missing[name] = f"{ACTIONS}/{row['needs']} is still to be drawn"
        return []
    build = json.loads((folder / "build.json").read_text(encoding="utf-8"))
    faults = []
    ends = tuple(LETTERS.get(build.get(key), build.get(key)) for key in ("from", "to"))
    if ends != (row["from"], row["to"]):
        faults.append(f"{name}: the pack {row['needs']} goes from {ends[0]} to {ends[1]}, the table says {row['from']} to {row['to']}")
    if build.get("fps") != FPS or build.get("pxPerUnit") != PACK_PX_PER_UNIT:
        faults.append(f"{name}: the pack {row['needs']} has {build.get('fps')} pictures a second at {build.get('pxPerUnit')} px a unit")
    count = int(build["frames"])
    frames = {"loop": count, "rest": 0}.get(row["kind"], count - 1)
    road = tuple(round(px / PACK_PX_PER_UNIT, 1) for px in build["footTravelPxPerFrame"])
    if len(road) != frames:
        faults.append(f"{name}: the pack {row['needs']} has {len(road)} pieces of road for {frames} frames")
    faults += check_length(name, row["kind"], frames)
    if {row["from"], row["to"]} <= {"walk", life.table["looks"].get("walk")}:
        # He walks on: the legs are the walk's own, in the clock's step, so the road under them is the walk's.
        cycle = life.table["clips"][f"{name.split('.')[0]}.walk"]
        if frames % cycle["frames"]:
            faults.append(f"{name}: the pack {row['needs']} lasts {frames} frames, not a whole number of the walk's {cycle['frames']}")
        road = tuple(cycle["road"] * (frames // cycle["frames"]))
    pack = f"{ACTIONS}/{row['needs']}"
    absent = [n for n in range(count) if frame_file(folder, n) is None]
    if absent:
        faults.append(f"{name}: {pack} does not hold the pictures {absent}")
    pictures = tuple(Picture(pack, n) for n in range(count))
    life.clips[name] = Clip(name, row["kind"], row["from"], row["to"], frames, road, pictures, row["what"])
    return faults


def resolve(life: Life) -> list[str]:
    """Says of every clip which drawn pictures it shows; one that shows another clip's pictures needs that clip."""
    faults = []
    rows = life.table["clips"]

    def picture(name: str, entry, seen: tuple[str, ...]) -> Picture | None:
        if isinstance(entry, str) and entry.split(".")[0] in AGES and "." in entry:
            match = re.fullmatch(r"([a-z]+\.[A-Za-z0-9]+)(?::(\d+)|@(\d+))", entry)
            other = match and rows.get(match.group(1))
            if not other or match.group(1) in seen:
                faults.append(f"{name}: no picture {entry}")
                return None
            if match.group(1) not in life.clips:
                return None
            if match.group(3) is not None:
                return Picture(other["pack"], int(match.group(3)))
            index = int(match.group(2))
            if "needs" in other:
                return life.clips[match.group(1)].pictures[index]
            if index >= len(other["take"]):
                faults.append(f"{name}: no picture {entry}")
                return None
            return picture(match.group(1), other["take"][index], seen + (match.group(1),))
        return Picture(rows[name]["pack"], entry)

    for name in [name for name in life.clips if "needs" not in rows[name]]:
        shown = [picture(name, entry, (name,)) for entry in rows[name]["take"]]
        if any(p is None for p in shown):
            life.missing[name] = "a clip whose pictures it shows is not drawn"
            continue
        old = life.clips[name]
        life.clips[name] = Clip(name, old.kind, old.start, old.end, old.frames, old.road, tuple(shown), old.what)
    for name in [name for name in life.missing if name in life.clips]:
        del life.clips[name]
    return faults


# MARK: - The scenes and the answers

def check_steps(what: str, steps: list, age: str, on: str, table: dict) -> tuple[list[str], str]:
    """The faults of a chain of steps that begins in the posture `on`, and the posture it ends in."""
    faults, posture, before = [], on, None
    for step in steps:
        if isinstance(step, str):
            row = table["clips"].get(f"{age}.{step}")
            if row is None:
                faults.append(f"{what}: {age} has no clip {step}")
                return faults, posture
            if row["kind"] != "act":
                faults.append(f"{what}: {step} is a {row['kind']}; a number says how long he stays")
            if row["from"] != posture:
                faults.append(f"{what}: {step} begins in {row['from']}, {age} is in {posture}")
            posture = row["to"]
        else:
            least, most = step if isinstance(step, list) else (step, step)
            if not 0 < least <= most or not isinstance(before, str):
                faults.append(f"{what}: a stay of {step}")
        before = step
    if not isinstance(before, str):
        faults.append(f"{what}: ends in a stay")
    return faults, posture


def check_chains(table: dict) -> list[str]:
    """Every scene comes back to the posture it began in, every answer begins in its own, whether its clips are drawn yet or not."""
    faults, names = [], set()
    for row in table["scenes"]:
        what = f"scene {row['name']}"
        if row["name"] in names:
            faults.append(f"{what}: twice")
        names.add(row["name"])
        if not set(row["ages"]) <= set(AGES) or not row["ages"] or not set(row["days"]) <= set(DAYS) or not row["days"]:
            faults.append(f"{what}: {row['ages']} {row['days']}")
        if not 0 <= row["hours"][0] < row["hours"][1] <= 24 or row["weight"] <= 0 or row["cooldown"] < 0:
            faults.append(f"{what}: hours {row['hours']}, weight {row['weight']}, cooldown {row['cooldown']}")
        for age in row["ages"]:
            found, end = check_steps(what, row["steps"], age, row["on"], table)
            faults += found
            if not found and end != row["on"]:
                faults.append(f"{what}: begins in {row['on']} and leaves {age} in {end}")
    for row in table["answers"]:
        what = f"answer {row['touch']} on {row['on']}"
        if row["touch"] not in (1, 2, 3, 4) or not set(row["ages"]) <= set(AGES):
            faults.append(f"{what}: {row['ages']}")
        for age in row["ages"]:
            faults += check_steps(what, row["steps"], age, row["on"], table)[0]
    for on in ("walk", "stand", "seat", "sleep", *table["looks"].values()):
        for age in AGES:
            if not any(row["touch"] == 1 and row["on"] == on and age in row["ages"] for row in table["answers"]):
                faults.append(f"{age}: no answer to a touch on {on}")
    for posture, rest in table["rests"].items():
        least, most = rest["every"]
        if not 10 <= least <= most:
            faults.append(f"rest {posture}: a blink every {rest['every']}")
        for age in AGES:
            row = table["clips"].get(f"{age}.{rest['blink']}")
            if row is None or (row["kind"], row["from"], row["to"]) != ("act", posture, posture):
                faults.append(f"rest {posture}: {age} has no blink {rest['blink']}")
    return faults


def check_looks(life: Life) -> list[str]:
    """A look goes on where its posture was, picture by picture: it is the same kind of clip and as long, over the same road."""
    faults = []
    for age in AGES:
        for posture, look in life.table["looks"].items():
            own, other = (life.clips.get(f"{age}.{name}") for name in (posture, look))
            if own and other and (own.kind, own.frames, own.road) != (other.kind, other.frames, other.road):
                faults.append(f"{other.name}: a {other.kind} of {other.frames} frames beside {own.name}, a {own.kind} of {own.frames}")
    return faults


def check_drawn(life: Life, root: Path) -> list[str]:
    """What must be drawn whatever is still missing: each age walks, stands and sits, and every picture of every clip is there. (Without a
    drawn sleep an age sits at night, without a drawn blink its eyes stay open, and a touch whose answers are all still to be drawn is
    answered by the strokes alone.)"""
    faults = []
    for age in AGES:
        for posture in ("walk", "stand", "seat"):
            if f"{age}.{posture}" not in life.clips:
                faults.append(f"{age}.{posture} is not drawn: {life.missing.get(f'{age}.{posture}', 'no such clip')}")
    for clip in life.clips.values():
        for picture in dict.fromkeys(clip.pictures):
            if frame_file(root / picture.pack, picture.frame) is None:
                faults.append(f"{clip.name}: {picture.pack} has no picture {picture.frame}")
    return faults


def main() -> int:
    try:
        life = read()
    except Fault as fault:
        print("\n".join(fault.faults))
        return 1
    for name, clip in life.clips.items():
        print(f"{name}: {clip.kind}, {clip.start} to {clip.end}, {clip.frames / FPS:g} s, {sum(clip.road):.0f} units of road")
    for name, why in life.missing.items():
        print(f"{name}: not played, {why}")
    played = life.played()
    for name in life.clips:
        if name not in played:
            print(f"{name}: drawn, and not baked: nothing plays it")
    for age in AGES:
        print(f"{age} plays the scenes " + ", ".join(row["name"] for row in life.scenes(age)))
        print(f"{age} looks at a finger out of " + (", ".join(on for on in life.table["looks"] if life.look(age, on)) or "nothing"))
        silent = [f"{on} {touch}" for on in ("walk", "stand", "seat", "sleep") for touch in (1, 2, 3, 4)
                  if f"{age}.{on}" in life.clips and life.answer(age, touch, on) is None]
        if silent:
            print(f"{age} answers these touches with the strokes alone: " + ", ".join(silent))
    return 0


if __name__ == "__main__":
    sys.exit(main())
