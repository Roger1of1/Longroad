"""The drawn figure's moves table (moves.json beside this file, 2 December 2026) for every tool that plays it.

Roger asked for the idle figure to change every few seconds, composed from packs of moves that can be reused rather than forced
("我希望你不是硬把它弄成灵活，而是把那些动作的组件包去把它组合起来，因为我要可持续发展、可利用复用"). One table holds the packs
and how each idle state composes them, and one reader serves both players, so a pack drawn later plays in both:

- the app's packer (tools/drawn-home/pack.py) embeds the table in the app's frames' table, checked against its clips (`check`);
  the app's SceneMoves and SceneIdleTimeline play it;
- the widget's bake (tools/widget-bake/drawn_bake.py) composes the widget's idle cycles from it (`--cycles`, an entry
  `{"moves": "<age>.<state>"}` in tools/widget-bake/drawn-cycles/cycles.json), drawing its moves with `Random`, seeded by
  `seed`, as the app's timeline draws them.

The names: a clip is named as the app names it, `<age>.<name>`; the child's drawn loops and sequences under the names
`CHILD_LOOPS` and `CHILD_SEQUENCES` give them (the drawn ages' packs, tools/widget-bake/drawn-ages/ages.json, are named
`<age>.<action>` already).
"""
from __future__ import annotations

import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
TABLE = HERE / "moves.json"
FORMAT = "longroad-drawn-moves"
VERSION = 1
# The ages (FigureAgeLevel's raw values) and the idle states (the app's SceneFrameState) a composition is keyed by.
AGES = ("child", "middle", "old")
IDLE_STATES = ("seated", "seatedTired", "standing", "standingTired", "recovering")

# The child's loops (tools/widget-bake/drawn-frames/loops.json) and sequences (tools/widget-bake/drawn-sequences/sequences.json)
# under the app's clip names.
CHILD_LOOPS = {
    "walk": "child.walk",
    "stand": "child.stand",
    "standYawn": "child.standYawn",
    "seated": "child.seat",
    "seatedYawn": "child.seatYawn",
    "knees": "child.knees",
}
CHILD_SEQUENCES = {
    "walkStopStretch": "child.walkStopStretch",
    "tiredYawn": "child.tiredYawn",
}


def rest_clips(ages_folder: Path) -> dict:
    """The still rests of the drawn ages (ages_folder/ages.json's `rests`, Three Ages v4, 16 December 2026), as clips under the
    app's names: for each `<age>.<pose>` its rest, one picture held (`rest.png`, kind "still"), and its blink under the name
    the entry gives (`blink/frame-NN.png` at build.json's fps, kind "blink"; first and last frame the rest itself). Each:
    `paths`, `fps` (the rate drawn), `pxPerUnit`, `originPx` (build.json's), `folder`. Empty when the table has no rests."""
    table_path = ages_folder / "ages.json"
    if not table_path.is_file():
        return {}
    with table_path.open() as f:
        rests = json.load(f).get("rests", {})
    clips: dict = {}
    for name, entry in sorted(rests.items()):
        folder = ages_folder / entry["folder"]
        with (folder / "build.json").open() as f:
            build = json.load(f)
        shared = {"fps": int(build["fps"]), "pxPerUnit": build["pxPerUnit"], "originPx": build["originPx"],
                  "folder": entry["folder"]}
        clips[name] = dict(shared, kind="still", paths=[folder / "rest.png"])
        blink = sorted((folder / "blink").glob("frame-*.png"))
        if not blink:
            raise FileNotFoundError(f"{folder}: no blink/frame-*.png")
        clips[entry["blink"]] = dict(shared, kind="blink", paths=blink, rest=name)
    return clips


def blink_frames(count: int, step: int) -> list[int]:
    """The frames of a blink of `count` drawn frames played at 1/`step` of its rate: every `step`-th from the first, and the
    last (the rest) always, so the blink ends on the rest picture."""
    picked = list(range(0, count, step))
    if picked[-1] != count - 1:
        picked.append(count - 1)
    return picked


def load(path: Path = TABLE) -> dict:
    with path.open() as f:
        return json.load(f)


def is_range(pair) -> bool:
    """Two finite numbers from 0 up, in order."""
    return (isinstance(pair, list) and len(pair) == 2 and all(isinstance(x, (int, float)) and not isinstance(x, bool)
            for x in pair) and all(x == x and abs(x) != float("inf") for x in pair) and 0 <= pair[0] <= pair[1])


def check(moves: dict, clips: dict, ages=AGES) -> list[str]:
    """Every problem with the moves table against the app's clips (name -> entry with `frames`, a list, and `fps`): its format,
    each move's clip, frames, times, hold and cooldown, and each composition's key, rest, ranges and moves (drawn or planned,
    of the composition's own age)."""
    problems: list[str] = []
    if moves.get("format") != FORMAT or moves.get("version") != VERSION:
        return [f"moves: not {FORMAT} version {VERSION}"]
    drawn = moves.get("moves", {})
    planned = set(moves.get("planned", []))
    for name in sorted(planned & set(drawn)):
        problems.append(f"moves: {name} is drawn and planned")
    for name, move in sorted(drawn.items()):
        clip = clips.get(move.get("clip"))
        if clip is None:
            problems.append(f"moves: {name} plays {move.get('clip')!r}, which the table does not hold")
            continue
        count = len(clip["frames"])
        frames = move.get("frames", [0, count - 1])
        if not (isinstance(frames, list) and len(frames) == 2 and all(isinstance(x, int) for x in frames)
                and 0 <= frames[0] <= frames[1] < count):
            problems.append(f"moves: {name} frames {frames}, not two in order within its clip's {count}")
            continue
        times = move.get("times", 1)
        if not isinstance(times, int) or times < 1:
            problems.append(f"moves: {name} plays {times} times")
        hold = move.get("hold")
        if hold is not None and not (isinstance(hold.get("frame"), int) and frames[0] <= hold["frame"] <= frames[1]
                                     and is_range(hold.get("seconds"))):
            problems.append(f"moves: {name} hold {hold}, not one of its frames for a range of seconds")
        if not is_range(move.get("cooldown")):
            problems.append(f"moves: {name} cooldown {move.get('cooldown')}")
    for key, idle in sorted(moves.get("idles", {}).items()):
        age, _, state = key.partition(".")
        if age not in ages or state not in IDLE_STATES:
            problems.append(f"moves: {key} is not <age>.<idle state>")
        if idle.get("rest") not in clips:
            problems.append(f"moves: {key} rests on {idle.get('rest')!r}, which the table does not hold")
        for what in ("first", "every"):
            if not is_range(idle.get(what)):
                problems.append(f"moves: {key} {what} {idle.get(what)}")
        for name, weight in sorted(idle.get("moves", {}).items()):
            if name not in drawn and name not in planned:
                problems.append(f"moves: {key} names {name}, neither drawn nor planned")
            if not isinstance(weight, (int, float)) or isinstance(weight, bool) or not 0 <= weight < float("inf"):
                problems.append(f"moves: {key} weighs {name} {weight}")
            if name in drawn and drawn[name].get("clip", "").split(".")[0] != age:
                problems.append(f"moves: {key} names {name}, another age's clip {drawn[name].get('clip')}")
    return problems


class Random:
    """The idle moves' seeded random source: mulberry32, uniform in [0, 1), the same numbers as the app's
    (SceneRendering's `SceneSeededRandom`) and the rig's (`Mulberry32` in FigureRig)."""

    def __init__(self, seed: int) -> None:
        self.state = seed & 0xFFFFFFFF

    def next(self) -> float:
        self.state = (self.state + 0x6D2B79F5) & 0xFFFFFFFF
        t = ((self.state ^ (self.state >> 15)) * (self.state | 1)) & 0xFFFFFFFF
        t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF
        return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4_294_967_296

    def uniform(self, pair) -> float:
        """Uniform in [lower, upper)."""
        return pair[0] + (pair[1] - pair[0]) * self.next()


def seed(key: str, anchor: float = 0.0) -> int:
    """A composition's seed (the app's `SceneIdleTimeline.seed(key:anchor:)`): the FNV-1a hash of its key, XOR the millisecond
    it started (the widget's cycles start at 0)."""
    value = 2_166_136_261
    for byte in key.encode():
        value = ((value ^ byte) * 16_777_619) & 0xFFFFFFFF
    millisecond = int(anchor * 1000 // 1) if anchor == anchor and abs(anchor) != float("inf") else 0
    return value ^ (millisecond & 0xFFFFFFFF)
