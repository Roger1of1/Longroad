#!/usr/bin/env python3
"""The film becomes fonts whose letters are pictures, and the table the widget plays it by (docs/plans/2027-01-01-widget-film.md, 3.1 and 5;
docs/handoffs/widget-film-fonts.md): out of the score's pages (score.py), the drawings (footing.py) and the strips of ground (strip.py).

    P=<bake.sh's python: fontTools, Pillow, numpy>
    $P -I -B tools/widget-film/fonts.py bake OUT                                    # all there are pages for; it says what is missing
    $P -I -B tools/widget-film/fonts.py bake OUT --age child --light clear --channel arrive,frames                        # a part of it, to try
    $P -I -B tools/widget-film/fonts.py install OUT                                 # into the app; only a whole bake

OUT is a folder of its own; what the last bake left in it goes. In it then are `drawn-film.json` and the fonts it names:

- his, `LRFilm<Age><Channel>`: some for each age, named by the first of the channels in them (pictures.py cuts an age);
- the ground's, `LRGround<Age><Light>`: one for each age and light (pieces.py);
- the shutters, texts of a square or of a speck in its corner (`PIN`): `LRFilmShutter` over him, `LRFilmShutterSmall` and `LRFilmShutterWide` over the ground,
  `LRFilmOnce` over what is seen only once.

The same pages and drawings give the same bytes. phone.py proves what came out.
"""
from __future__ import annotations

import argparse
import io
import json
import re
import shutil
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
STILLS = {"walk": "A", "stand": "B", "seat": "C", "sleep": "D"}
STRIPS = {"cut": "A", "full": "B"}
#: The ground's shutters by name: as wide as the small widget and as the widest (px).
SHUTTERS = {"LRFilmShutterSmall": 516, "LRFilmShutterWide": strip.SAME}
#: The shutter over what is seen once (section 5): full in the one second `second`, from the second `from` on, and no longer from `until` on. Whole hours.
ONCE = {"second": 360_000, "from": 720_000, "until": 1_440_000}
#: What a shutter that is shut still leaves open, in its units: a speck in the upper left corner, over him and over what is seen once 1.6 % of its height either way, over
#: the ground a pixel high (at three a point). Every picture is empty there, so nothing of it is seen. But no lane is ever covered up whole: the only build whose lanes took
#: other pictures while they were shut flickered badly on a phone (1975.2, November 2026), and the explanation written down then is that a timer that is covered up is not
#: drawn again, and opens on the picture of two seconds before (docs/handoffs/widget-film-engine.md, "A lane that is shut").
PIN, GROUND_PIN = (16, 16), (4, 1)
#: What happens in the owner's day, by the names the widget plays (section 5). It reads no other, and refuses a table that has one.
MOMENTS = ("up", "upShort", "asleep", "workoutOver", "energyDrops", "saidGood", "saidTired")
#: Where the app has them, and who registers the fonts. What they replace: the clips' table and fonts of 26 December 2026, and a former bake.
FOLDER, PLISTS = "Widget/DrawnFigure", ("App/Info.plist", "Widget/Info.plist")
FORMER, PREFIXES = "drawn-clips.json", ("LRFilm", "LRGround", "LRDrawn")
FONTS_KEY = re.compile(r"(?m)^(?P<indent>[ \t]*)<key>UIAppFonts</key>\n(?P=indent)<array>\n(?P<fonts>(?:.*\n)*?)(?P=indent)</array>$")


def called(*words: str) -> str:
    """A font's name: LRFilmChildWalk, LRGroundOldPaleNight."""
    return "".join(part[0].upper() + part[1:] for word in words for part in word.split("-"))


def face(name: str) -> dict:
    return {"font": f"{name}-Regular", "file": f"{name}-Regular.ttf"}


# ---------------------------------------------------------------------------------------------------------------------------
# The fonts

def his_font(path: Path, font: pictures.Font, drawn: dict[tuple, cb.Drawn]) -> None:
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
                  characters={STILLS[posture]: names[look] for channel in font.channels for posture, look in channel.stills.items()})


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
    """The shutters: full in every even second of a timer, and the one over what is seen once. Shut, a speck in the corner."""
    for name, wide, high, pin in (("LRFilmShutter", 1000, 1000, PIN), *((name, wide, strip.HEIGHT, GROUND_PIN) for name, wide in SHUTTERS.items())):
        steps, through = letters.last_pair({second: "empty" if second % 2 else "full" for second in range(60)})
        letters.build(out / face(name)["file"], high, high, {"full": wide, "empty": wide}, steps, through, squares={"full": (wide, high), "empty": pin})
    once, hour = letters.Reader(), 3600
    once.add(range(ONCE["second"] // hour, ONCE["second"] // hour + 1), ["full"] + ["empty"] * (hour - 1))
    once.add(range(ONCE["from"] // hour, ONCE["until"] // hour), ["full"] * hour)
    # (Shut, with its speck, in the hour before each of them and the hour after. An entry in which something is seen once lasts for a minute or two.)
    for shut in (ONCE["second"] // hour - 1, ONCE["second"] // hour + 1, ONCE["from"] // hour - 1, ONCE["until"] // hour):
        once.add(range(shut, shut + 1), ["empty"] * hour)
    letters.build(out / face("LRFilmOnce")["file"], 1000, 1000, {"full": 1000, "empty": 1000}, once.steps, once.glyphs, squares={"full": (1000, 1000), "empty": PIN})


# ---------------------------------------------------------------------------------------------------------------------------
# The table

def tops(age: str, channel: ch.Channel, drawn: dict[tuple, cb.Drawn]) -> dict:
    """How high he comes over the place he stands at, as a finger finds him: walking and standing in the films of the walk (and in its answers, though he sits longer
    there), seated in those of the seat, and in the day's moments in all his rests."""
    if channel.name == "moments":
        seen = [posture for posture in channel.stills if posture != "walk"]
    else:
        seen = next(([posture] for posture in ("seat", "sleep") if channel.name.startswith(posture)), ["walk", "stand"])
    walk = [ch.Look.of(shot) for shot in score.library(age).clip("walk").shots]
    looks = [look for posture in seen for look in (walk if posture == "walk" else [ch.still(age, posture)])]
    tile = pictures.tile_of(reduce(or_, (pictures.box(look, drawn) for look in looks)))
    ink = np.zeros((tile.height, tile.width), bool)
    for look in looks:
        one = drawn[look.pack, look.frame]
        x, y = tile.x + look.x + one.x, tile.y + one.y
        ink[y:y + one.height, x:x + one.width] |= np.asarray(Image.open(io.BytesIO(one.png))) > 0
    return cb.tops(ink, tile)


def told(age: str, part: score.Part, then: score.Part) -> dict:
    """A part as the table has it, `then` comes after it. What a reader takes to be 0 or false is left out."""
    row: dict = {"at": part.at, "for": part.long, "is": part.kind}
    if part.name != part.kind:
        row["name"] = part.name
    if part.kind == "walk" or part.walks:
        if part.walks:
            row["walks"] = True
        row["round"] = len(score.library(age).clip("walk").shots)
        if (part.first + part.long) % row["round"] != then.first:           # A run has shorter rounds than the walk, which takes over after the last of them:
            row["round"] = part.long                                        # to the walk all of it is one round.
        if part.first:
            row["first"] = part.first
        row |= {"place": part.place, "road": part.road}
    elif part.kind == "rest" and part.place:
        row["place"] = part.place
    return row


def parts(age: str, channel: ch.Channel) -> list[dict]:
    return [told(age, part, then) for part, then in zip(channel.parts, channel.parts[1:] + channel.parts[:1])]


def channel_table(age: str, channel: ch.Channel, name: str, tile: cb.Tile, drawn: dict[tuple, cb.Drawn]) -> dict:
    row = {**face(name), "stills": {posture: STILLS[posture] for posture in channel.stills}, "hour": channel.hour, "hours": channel.hours, "minutes": channel.minutes,
           "widthPx": tile.width, "heightPx": tile.height, "originPx": [tile.x, tile.y], "tops": tops(age, channel, drawn)}
    if channel.parts:
        row |= {"moves": bool(channel.lies), "parts": parts(age, channel)}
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
# The bake, and into the app

def tall(age: str) -> float:
    """How high he stands over his ground point (figure units)."""
    stand = ch.still(age, "stand")
    return round(-pictures.drawn([stand])[stand.pack, stand.frame].y / cb.PX_PER_UNIT, 1)


def bake_age(out: Path, age: str, lights: list[str], only: list[str] | None) -> dict:
    """The fonts of an age, and its part of the table."""
    found, passage = ch.channels(age)
    mine = [channel for name, channel in found.items() if only is None or name in only]
    drawn = pictures.drawn([look for channel in mine for look in channel.looks()] + [ch.Look.of(shot) for shot in score.library(age).clip("walk").shots])
    table = {}
    for font in pictures.cut(mine, drawn):
        name = called("LRFilm", age, font.channels[0].name)
        his_font(out / face(name)["file"], font, drawn)
        table |= {channel.name: channel_table(age, channel, name, font.tile, drawn) for channel in font.channels}
    moving = [channel for channel in mine if channel.lies]
    for light in lights if moving else []:
        ground_font(out / face(called("LRGround", age, light))["file"], age, light, moving)
    row = {"tall": tall(age), "channels": {channel.name: table[channel.name] for channel in mine}, **stretches(mine)}
    if moving and lights:
        row["ground"] = ground_table(age, lights)
    if {*pictures.ALONE} - {*ch.NEVER.get(age, ())} <= {channel.name for channel in mine}:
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


def is_whole(table: dict) -> bool:
    """Whether every age is in it with all its channels and lights, so that the app can play by it."""
    return all(age in table["ages"] and {*ch.HOURS} - {*ch.NEVER.get(age, ())} == {*table["ages"][age]["channels"]} and "passage" in table["ages"][age]
               and [*table["ages"][age]["ground"]["fonts"]] == [*strip.LIGHTS] for age in score.AGES)


def install(out: Path, root: Path) -> list[str]:
    """Puts a bake into the checkout `root`: the table and its fonts into `FOLDER` in the place of the widget's former ones, and their names last into `UIAppFonts` of both
    Info.plists. Returns the files that went."""
    folder, files = root / FOLDER, sorted(one.name for one in out.glob("LR*.ttf"))
    former = sorted(one.name for one in folder.iterdir() if one.name in (TABLE, FORMER) or one.suffix == ".ttf" and one.name.startswith(PREFIXES))
    for name in former:
        (folder / name).unlink()
    for name in (TABLE, *files):
        shutil.copyfile(out / name, folder / name)
    for plist in (root / name for name in PLISTS):
        plist.write_text(registered(plist.read_text(encoding="utf-8"), files), encoding="utf-8")
    return [name for name in former if name not in (TABLE, *files)]


def registered(text: str, files: list[str]) -> str:
    """An Info.plist's `text` with `files` as the widget's fonts, last in UIAppFonts; the rest stays as it is written."""
    found = FONTS_KEY.search(text)
    others = [line for line in found["fonts"].splitlines(keepends=True) if not line.strip().removeprefix("<string>").startswith(PREFIXES)]
    ours = [f"{found['indent']}\t<string>{name}</string>\n" for name in files]
    return text[:found.start("fonts")] + "".join(others + ours) + text[found.end("fonts"):]


def cmd_install(args) -> int:
    if not is_whole(json.loads((args.out / TABLE).read_text(encoding="utf-8"))):
        print("this bake lacks an age, a light or a channel", file=sys.stderr)
        return 1
    gone = install(args.out, args.root)
    print(f"{FOLDER} and {' and '.join(PLISTS)} have the film. Gone: {len(gone)} files.")
    return 0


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
    one = commands.add_parser("install", help="a whole bake into the app")
    one.add_argument("out", type=Path)
    one.add_argument("--root", type=Path, default=HERE.parents[1], help="the checkout")
    one.set_defaults(run=cmd_install)
    args = parser.parse_args(argv)
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
