#!/usr/bin/env python3
"""The film becomes fonts whose letters are pictures, and the table the widget plays it by (docs/plans/2027-01-01-widget-film.md, 3.1 and 5;
docs/handoffs/widget-film-fonts.md): out of the score's pages (score.py), the drawings (footing.py) and the strips of ground (strip.py).

    P=<bake.sh's python: fontTools, Pillow, numpy>
    $P -I -B tools/widget-film/fonts.py bake OUT                                    # all there are pages for; it says what is missing
    $P -I -B tools/widget-film/fonts.py bake OUT --age child --light clear --channel sleep,arrive,frames                  # a part of it, to try

OUT is a folder of its own; what the last bake left in it goes. In it then are `drawn-film.json` and the fonts it names:

- his, `LRFilm<Age><Channel>`: some for each age, named by the first of the channels in them (pictures.py cuts an age);
- the ground's, `LRGround<Age><Light>`: one for each age and light (pieces.py);
- the shutters, texts of a square or of nothing: `LRFilmShutter` over him, `LRFilmShutterSmall` and `LRFilmShutterWide` over the ground, `LRFilmOnce` over what is
  seen only once.

The same pages and drawings give the same bytes. phone.py proves what came out.
"""
from __future__ import annotations

import argparse
import io
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import reduce
from operator import or_
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import channels as ch  # noqa: E402
import letters  # noqa: E402
import pictures  # noqa: E402
import pieces  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

import clip_bake as cb  # noqa: E402
import life  # noqa: E402
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

FORMAT, VERSION, TABLE = "longroad-drawn-film", 1, "drawn-film.json"
#: The characters that are him standing still in a posture, in every font that has it, and the strip's.
STILLS = {"walk": "A", "stand": "B", "seat": "C", "sleep": "D", "run": "E"}
STRIPS = {"cut": "A", "full": "B"}
#: The ground's shutters by name: as wide as the small widget and as the widest (px).
SHUTTERS = {"LRFilmShutterSmall": 516, "LRFilmShutterWide": strip.SAME}
#: The shutter over what is seen once (section 5): full in the one second `second`, from the second `from` on, and no longer from `until` on. Whole hours.
ONCE = {"second": 360_000, "from": 720_000, "until": 1_440_000}
#: What happens in the owner's day, by the names the widget plays (section 5). It reads no other, and refuses a table that has one.
MOMENTS = ("up", "upShort", "workoutOver", "energyDrops", "saidGood", "saidTired")


def called(*words: str) -> str:
    """A font's name: LRFilmChildWalk, LRGroundOldPaleNight."""
    return "".join(part[0].upper() + part[1:] for word in words for part in word.split("-"))


def face(name: str) -> dict:
    return {"font": f"{name}-Regular", "file": f"{name}-Regular.ttf"}


# ---------------------------------------------------------------------------------------------------------------------------
# The fonts

def his_font(path: Path, font: pictures.Font, drawn: dict[tuple, cb.Drawn], stills: dict[str, ch.Look]) -> None:
    """A font of his: a unit is a pixel of his tile, and every letter is as wide as the tile."""
    tile, reader = font.tile, letters.Reader()
    names = {None: "nobody"} | {look: f"picture{n}" for n, look in enumerate(font.looks)}
    for channel in font.channels:
        for lane in channel.lanes():
            reader.add(channel.hours_of(lane), [names[look] for look in channel.read(channel.shows, lane)])
    shown = {}
    for look in font.looks:
        one = drawn[look.pack, look.frame]
        shown[names[look]] = letters.Picture(one.png, tile.x + look.x + one.x, tile.y + one.y, one.width, one.height)
    letters.build(path, tile.height, tile.width, dict.fromkeys(names.values(), tile.width), reader.steps, reader.glyphs, shown,
                  characters={STILLS[posture]: names[look] for posture, look in stills.items()})


def ground_font(path: Path, age: str, light: str, channels: list[ch.Channel]) -> None:
    """The ground's font in one light, for the channels in which it moves: a unit is a pixel at three a point."""
    wide, at, reader = pieces.wide(age), pieces.cuts(age), letters.Reader()
    lies = {lie: f"place{n}" for n, lie in enumerate(pieces.lies(channels))}
    for channel in channels:
        for lane in channel.lanes():
            reader.add(channel.hours_of(lane), [lies[lie] for lie in channel.read(channel.lies, lane)])
    degrees = sorted({lie.over for lie in lies})
    made = pieces.pictures(age, light, degrees)
    shown, widths, spread = {"cut": made.cut, "full": made.full}, {"cut": wide, "full": wide}, {}
    for n, over in enumerate(degrees):
        for k, picture in enumerate(made.pieces[over]):
            shown[f"piece{n}.{k}"], widths[f"piece{n}.{k}"] = picture, at[k + 1] - at[k]
    for lie, name in lies.items():
        line, blank = pieces.line(age, lie.place)
        widths[f"blank{blank}"] = blank
        spread[name] = [*(f"piece{degrees.index(lie.over)}.{k}" for k in line), f"blank{blank}"]
    letters.build(path, strip.HEIGHT, strip.HEIGHT, widths, reader.steps, reader.glyphs, shown, spread=spread, characters={STRIPS[name]: name for name in STRIPS})


def shutters(out: Path) -> None:
    """The shutters: full in every even second of a timer, and the one over what is seen once."""
    for name, wide, high in (("LRFilmShutter", 1000, 1000), *((name, wide, strip.HEIGHT) for name, wide in SHUTTERS.items())):
        steps, through = letters.last_pair({second: "empty" if second % 2 else "full" for second in range(60)})
        letters.build(out / face(name)["file"], high, high, {"full": wide, "empty": wide}, steps, through, squares=("full",))
    once, hour = letters.Reader(), 3600
    once.add(range(ONCE["second"] // hour, ONCE["second"] // hour + 1), ["full"] + ["empty"] * (hour - 1))
    once.add(range(ONCE["from"] // hour, ONCE["until"] // hour), ["full"] * hour)
    letters.build(out / face("LRFilmOnce")["file"], 1000, 1000, {"full": 1000, "empty": 1000}, once.steps, once.glyphs, squares=("full",))


# ---------------------------------------------------------------------------------------------------------------------------
# The table

def postures(channel: ch.Channel) -> list[str]:
    """The postures he is in, in which a picture of him may have to stand still: the one he is in most of the time first."""
    time: dict[str, int] = {}
    for part in channel.parts:
        posture = ("run" if part.name == "run" else "walk") if part.kind == "walk" or part.walks else part.name if part.kind == "rest" else None
        if posture:
            time[posture] = time.get(posture, 0) + part.long
    return sorted(time, key=lambda posture: (-time[posture], posture))


def still(age: str, posture: str) -> ch.Look:
    """Him standing still: a rest is its one picture, the walk and the run their first."""
    return ch.Look.of(score.library(age).clip("run").shots[0] if posture == "run" else score.library(age).rest(posture))


def tops(age: str, channel: ch.Channel, drawn: dict[tuple, cb.Drawn]) -> dict:
    """How high he comes over the place he stands at: walking and standing where he walks, seated where he sits, and in the day's moments in all his rests."""
    found = postures(channel) if channel.parts else ["walk"]
    seen = [posture for posture in found if posture in ("stand", "seat", "sleep")] if channel.name == "moments" else found[:1]
    if found[0] in ("walk", "run") and channel.name != "moments":
        seen.append("stand")
    looks = []
    for posture in seen:
        looks += [ch.Look.of(shot) for shot in score.library(age).clip(posture).shots] if posture in ("walk", "run") else [still(age, posture)]
    tile = pictures.tile_of(reduce(or_, (pictures.box(look, drawn) for look in looks)))
    ink = np.zeros((tile.height, tile.width), bool)
    for look in looks:
        one = drawn[look.pack, look.frame]
        x, y = tile.x + look.x + one.x, tile.y + one.y
        ink[y:y + one.height, x:x + one.width] |= np.asarray(Image.open(io.BytesIO(one.png))) > 0
    return cb.tops(ink, tile)


def told(age: str, part: score.Part) -> dict:
    """A part as the table has it. What a reader takes to be 0 or false is left out."""
    row: dict = {"at": part.at, "for": part.long, "is": part.kind}
    if part.name != part.kind:
        row["name"] = part.name
    if part.kind == "walk" or part.walks:
        if part.walks:
            row["walks"] = True
        row["round"] = len(score.library(age).clip(part.name if part.kind == "walk" else "walk").shots)
        if part.first:
            row["first"] = part.first
        row |= {"place": part.place, "road": part.road}
    elif part.kind == "rest" and part.place:
        row["place"] = part.place
    return row


def channel_table(age: str, channel: ch.Channel, name: str, tile: cb.Tile, drawn: dict[tuple, cb.Drawn]) -> dict:
    row = face(name)
    if channel.parts:
        row["stills"] = {posture: STILLS[posture] for posture in postures(channel)}
    row |= {"hour": channel.hour, "hours": channel.hours, "minutes": channel.minutes, "widthPx": tile.width, "heightPx": tile.height, "originPx": [tile.x, tile.y],
            "tops": tops(age, channel, drawn)}
    if channel.parts:
        row |= {"moves": bool(channel.lies), "parts": [told(age, part) for part in channel.parts]}
    return row


def stretches(channels: list[ch.Channel]) -> dict:
    """The answers to a finger and the moments of the day, and where each of them lies in its film."""
    answers, moments = [], []
    for channel in channels:
        for one in channel.stretches:
            if one.order:
                answers.append({"name": one.name, "order": one.order, "from": one.posture, "channel": channel.name, "lead": one.at, "act": one.act, "calm": one.calm})
            elif one.name in MOMENTS:
                ends = next(part.name for part in channel.parts if part.at == one.calm)
                moments.append({"name": one.name, "from": one.posture, "channel": channel.name, "begin": one.at, "calm": one.calm, "to": ends})
    return {"answers": answers, "moments": moments}


def ground_table(age: str, lights: list[str]) -> dict:
    return {
        "strip": score.library(age).foot.strip, "widthPx": pieces.wide(age), "heightPx": strip.HEIGHT, "originPx": [0, round(strip.LINE)], "scale": strip.SOFT_SCALE,
        "stills": STRIPS, "shutters": [{**face(name), "widthPx": wide} for name, wide in SHUTTERS.items()],
        "fonts": {light: face(called("LRGround", age, light))["font"] for light in lights},
        "below": {light: [[strip.ground_bake.AWAY[0] + strip.ground_bake.STOP * n, "#%02x%02x%02x" % colour] for n, colour in enumerate(strip.below(light))]
                  for light in lights},
    }


def dump(value, deep: int = 0) -> str:
    """JSON with a line for each part, answer and number of a channel, and nothing longer."""
    if isinstance(value, dict) and (deep < 5 or "parts" in value) and any(isinstance(one, (dict, list)) for one in value.values()):
        rows = [f"{json.dumps(key)}: {dump(one, deep + 1)}" for key, one in value.items()]
        return "{\n" + ",\n".join(" " * (deep + 1) + row for row in rows) + "\n" + " " * deep + "}"
    if isinstance(value, list) and value and isinstance(value[0], dict):
        return "[\n" + ",\n".join(" " * (deep + 1) + json.dumps(row) for row in value) + "\n" + " " * deep + "]"
    return json.dumps(value)


# ---------------------------------------------------------------------------------------------------------------------------
# The bake

def bake_age(out: Path, age: str, lights: list[str], only: list[str] | None) -> dict:
    """The fonts of an age, and its part of the table."""
    found, passage = ch.channels(age)
    mine = [channel for name, channel in found.items() if only is None or name in only]
    wanted = {posture: still(age, posture) for channel in mine for posture in ("walk", "stand", *postures(channel))}
    drawn = pictures.drawn([look for channel in mine for look in channel.shows if look] + [*wanted.values()] + [ch.Look.of(shot) for shot in score.library(age).clip("walk").shots])
    table = {}
    for font in pictures.cut(mine, drawn):
        name = called("LRFilm", age, font.channels[0].name)
        here = {posture: wanted[posture] for channel in font.channels for posture in postures(channel)}
        his_font(out / face(name)["file"], font, drawn, here)
        table |= {channel.name: channel_table(age, channel, name, font.tile, drawn) for channel in font.channels}
    moving = [channel for channel in mine if channel.lies]
    for light in lights if moving else []:
        ground_font(out / face(called("LRGround", age, light))["file"], age, light, moving)
    stand = wanted["stand"]
    row = {"tall": round(-drawn[stand.pack, stand.frame].y / cb.PX_PER_UNIT, 1), "channels": {channel.name: table[channel.name] for channel in mine}, **stretches(mine)}
    if moving and lights:
        row["ground"] = ground_table(age, lights)
    if {"arrive", "frames"} <= {channel.name for channel in mine}:
        row["passage"] = passage
    return row


def bake(out: Path, ages: list[str], lights: list[str], only: list[str] | None = None, jobs: int = 1) -> dict:
    """All of it into `out`; the table."""
    for old in [*out.glob("LR*-Regular.ttf"), *out.glob(TABLE)]:
        old.unlink()
    out.mkdir(parents=True, exist_ok=True)
    shutters(out)
    with ProcessPoolExecutor(jobs) as pool:
        made = [pool.submit(bake_age, out, age, lights, only) for age in ages]
        rows = {age: one.result() for age, one in zip(ages, made)}
    day = life.read().table
    table = {
        "format": FORMAT, "version": VERSION, "note": "Written by tools/widget-film/fonts.py from tools/widget-film/score and the drawings: change those and bake again.",
        "fps": score.FPS, "pxPerUnit": cb.PX_PER_UNIT, "scale": cb.SCALE, "shutter": face("LRFilmShutter"), "once": {**face("LRFilmOnce"), **ONCE},
        "day": day["day"], "touch": day["touch"], "ages": rows,
    }
    (out / TABLE).write_text(dump(table) + "\n", encoding="utf-8")
    return table


def cmd_bake(args) -> int:
    lights = args.light.split(",") if args.light else list(strip.LIGHTS)
    ages = args.age.split(",") if args.age else list(score.AGES)
    bake(args.out, ages, lights, args.channel.split(",") if args.channel else None, args.jobs)
    for age in ages:
        unread = [one.name for one in score.read(age, "moments").stretches if one.name not in MOMENTS] if "moments" in score.channels(age) else []
        for what, names in (("has no page yet for", ch.missing(age)), ("has moments the widget has no name for, left out of the table:", unread)):
            if names:
                print(f"{age} {what} {', '.join(names)}")
    files = sorted(args.out.glob("*.ttf"))
    print(f"{len(files)} fonts, {sum(one.stat().st_size for one in files) / 1e6:.1f} MB, the largest {max(one.stat().st_size for one in files) / 1e6:.2f} MB")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    one = commands.add_parser("bake", help="the fonts and the table")
    one.add_argument("out", type=Path)
    one.add_argument("--age", help="child, middle, old; several with commas")
    one.add_argument("--light", help=", ".join(strip.LIGHTS))
    one.add_argument("--channel", help=", ".join(ch.HOURS))
    one.add_argument("--jobs", type=int, default=2, help="how many ages at once")
    one.set_defaults(run=cmd_bake)
    args = parser.parse_args(argv)
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
