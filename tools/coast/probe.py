#!/usr/bin/env python3
"""The coast off the Mac: pictures of it as the app draws it, to look at (25 December 2026;
docs/plans/2026-12-25-coast-and-pages.md, section 3.6).

    python3 tools/coast/probe.py look --out DIR [SHEET ...]    # draws the sheets (all of them, or those named)
    python3 tools/coast/probe.py check                         # finds bare corners and visible joins; fails when there are any

What stands where comes from the app's own Swift: `tools/figure-rig/app-probe/run.sh export-coast` links SceneRendering's layout,
light and player and gives, for a list of cases (`sheets()` below), each layer's place, the sky's pieces, the pool under him, and tick by
tick which drawings show and how far the road has gone back. This file lays the art the app ships (`App/Coast`, `App/DrawnHome`) by those
numbers, layer over layer as `WatercolorCoast` and `WatercolorFigureLayer` do, three pixels to a point: the bay, the night falling over it
and the twilight's glow; the sky's piece; the dunes and the path; the pool and him; the grass. The words, the foot and the buttons are not
drawn (tools/coast/ink.py measures the words over the coast; `check` holds its copy of the places to the app's).

`check` lays the coast alone, on every phone, road and page's top, with the road where each layer's own join stands in the middle of the
picture: nothing may show behind the layers, and no join may show as a line.

A composition the tree does not have (the pages' headers, until their lane is merged) is left out. Python with numpy and Pillow; the
Swift toolchain of tools/linux-check/setup-swift.sh. `FIGURE_PROBE_DIR` as in run.sh.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
sys.path.insert(0, str(ROOT / "tools" / "drawn-home"))
import pack  # noqa: E402
import render_picture as rp  # noqa: E402
import render_sky_times as sky_times  # noqa: E402

K = rp.K                                                 # pixels to a point
COAST = ROOT / "App" / "Coast"
DRAWN = ROOT / "App" / "DrawnHome"
RUN = ROOT / "tools" / "figure-rig" / "app-probe" / "run.sh"
OVERLAP = 0.5                                            # WatercolorCoast.Row.overlap
POOL, POOL_STOPS = (0x48, 0x2E, 0x1C), ((0, 0.42), (0.55, 0.26), (1, 0))      # WatercolorArt.Shadow.path, .pathStops
# `SlopeTier`'s raw values, from Go to Recover, and what the app calls the road.
SLOPES = {"flat": "downhill", "gentle": "flat", "uphill": "uphill", "steep": "steep"}
WEATHERS = ("clear", "cloudy", "rain")
AGES = ("child", "middle", "old")
PHONES = {"375 x 667": ([375, 667], 0), "390 x 844": ([390, 844], 34), "402 x 874": ([402, 874], 34), "440 x 956": ([440, 956], 34)}
DAY, DUSK, FALLING, NIGHT = 630, 1080, 1125, 1320        # 10:30, 18:00, 18:45, 22:00
SCALES = {"headers": 0.5, "feet": 0.6}                   # how much of the three pixels a point a sheet keeps; 0.28 otherwise


# -- the cases -------------------------------------------------------------------------------------------------------------

def case(name: str, slope: str = "gentle", weather: str | None = "clear", minute: float = DAY, script=("walking:3",), **more) -> dict:
    return {"name": name, "slope": slope, "weather": weather, "minute": minute, "script": list(script), **more}


def header(name: str, composition: str, **more) -> dict:
    return case(name, composition=composition, size=[402, 196], bottomInset=0, **more)


def feet(name: str, slope: str, **more) -> dict:
    """The picture close round his ground point: left, top, right and bottom from it, in points."""
    return case(name, slope, close=[-95, -58, 95, 36], **more)


def sheets() -> dict[str, list[list[dict]]]:
    """Every sheet's rows of cases."""
    times = ((DAY, "10:30"), (DUSK, "18:00"), (FALLING, "18:45"), (NIGHT, "22:00"))
    return {
        "slopes": [[case(f"{age}, {road}", slope, age=age) for slope, road in SLOPES.items()] for age in AGES],
        "lights": [[case(f"{weather}, {clock}", "uphill" if weather == "rain" else "gentle", weather, minute) for minute, clock in times]
                   for weather in WEATHERS],
        "phones": [[case(f"{name}, {SLOPES[slope]}, at {at}", slope, size=size, bottomInset=inset, position=at)
                    for slope, at in (("flat", 0.05), ("gentle", 0.5), ("uphill", 0.95), ("steep", 0.62))]
                   for name, (size, inset) in PHONES.items()],
        "unknown": [
            [case(f"no recovery, {clock}", minute=minute, knowsRoad=False) for minute, clock in times],
            [case(f"no energy, {clock}", "uphill", None, minute) for minute, clock in times],
            [case(f"neither, {clock}", weather=None, minute=minute, knowsRoad=False, age="old") for minute, clock in times],
        ],
        "poses": [[case(f"{age}, {name}, {SLOPES[slope]}", slope, age=age, script=script) for name, script, slope in (
            ("seated", ("resting:0",), "gentle"), ("seated", ("resting:0",), "steep"), ("standing", ("standing:0",), "uphill"),
            ("running", ("running:1",), "gentle"))] for age in AGES],
        "feet": [
            [feet(f"{age}, {SLOPES[slope]}, {at}", slope, age=age, script=(f"walking:{seconds}",))
             for slope in ("gentle", "steep") for at, seconds in (("the heel down", 0.5), ("later", 0.66), ("later still", 0.82))]
            for age in AGES
        ] + [
            [feet(f"{age} {name}, {SLOPES[slope]}, {clock}", slope, age=age, script=script, minute=minute)
             for name, script, slope, minute, clock in (
                 ("seated", ("resting:0",), "gentle", DAY, "10:30"), ("seated", ("resting:0",), "steep", DAY, "10:30"),
                 ("standing", ("standing:0",), "uphill", DAY, "10:30"), ("seated", ("resting:0",), "gentle", NIGHT, "22:00"),
                 ("running", ("running:1.1",), "flat", DAY, "10:30"), ("walking", ("walking:0.5",), "flat", NIGHT, "22:00"))]
            for age in AGES
        ],
        "headers": [
            [header(f"the road, {road}", "closeRoad", slope=slope, tower=0.64) for slope, road in SLOPES.items()],
            [header(f"the road, {weather}, {clock}", "closeRoad", slope="uphill", weather=weather, minute=minute, tower=0.64)
             for weather, minute, clock in (("rain", DAY, "10:30"), ("clear", DUSK, "18:00"), ("cloudy", FALLING, "18:45"),
                                            ("clear", NIGHT, "22:00"))],
            [header(f"the road unknown, {clock}", "closeRoad", knowsRoad=False, minute=minute, tower=0.64) for minute, clock in times],
            [header("the child", "closeChild", slope="uphill", tower=0.87),
             header("the grown-up", "closeMiddle", age="middle", tower=0.87),
             header("the older man", "closeOld", slope="flat", age="old", tower=0.87),
             header("the older man seated", "closeSeated", age="old", script=("resting:0",), tower=0.87)],
            [header(f"the sky, {weather}, {clock}", "closeSky", weather=weather, minute=minute, age="none", tower=0.9)
             for weather, minute, clock in (("clear", DAY, "10:30"), ("cloudy", DAY, "10:30"), ("rain", DUSK, "18:00"),
                                            ("clear", NIGHT, "22:00"))],
        ],
    }


# -- the app's numbers -----------------------------------------------------------------------------------------------------

def run(*arguments: str) -> str:
    done = subprocess.run([str(RUN), *arguments], cwd=ROOT, capture_output=True, text=True)
    if done.returncode != 0:
        raise SystemExit(f"probe: {arguments[0]} failed\n{done.stdout}{done.stderr}")
    return done.stdout


def exported(cases: list[dict], folder: Path) -> dict[str, dict]:
    """Each case's picture by its name, as the Swift lays it."""
    asked, given = folder / "cases.json", folder / "pictures.json"
    asked.write_text(json.dumps({"cases": cases}))
    said = run("export-coast", str(asked), str(given))
    for line in said.splitlines():
        if "left out" in line:
            print(line)
    return {picture["name"]: picture for picture in json.loads(given.read_text())["pictures"]}


class Drawings:
    """His packed drawings stood on their slope by the app's own code (`SceneFrameGround`)."""

    def __init__(self, folder: Path):
        self.folder, self.stood = folder, {}
        self.clips = json.loads((DRAWN / pack.TABLE).read_text())["clips"]
        self._decoded: dict[str, list[np.ndarray]] = {}

    def stand(self, wanted: set[tuple[str, int, int]]) -> None:
        """`wanted`: clip, number and slope (hundredths of a degree)."""
        order, entries = sorted(wanted - set(self.stood)), []
        for clip, index, slope in order:
            if clip not in self._decoded:
                self._decoded[clip] = pack.decoded(DRAWN, self.clips[clip])
            frame = self._decoded[clip][index].copy()
            frame[..., :3] *= frame[..., 3:] / 255
            source, stood = self.folder / f"{clip}-{index}-{slope}.rgba", self.folder / f"{clip}-{index}-{slope}.stood"
            source.write_bytes(np.round(frame).astype(np.uint8).tobytes())
            entries.append({"clip": clip, "index": index, "slope": slope, "source": str(source), "stood": str(stood)})
        if not entries:
            return
        (self.folder / "list.json").write_text(json.dumps(entries))
        lines = run("stand-frames", str(self.folder / "list.json")).splitlines()
        for key, entry, line in zip(order, entries, lines, strict=True):
            made = json.loads(line)
            size = (made["width"], made["height"])
            image = Image.frombytes("RGBa", size, Path(entry["stood"]).read_bytes()).convert("RGBA")
            self.stood[key] = (image, (made["originX"], made["originY"]))
            Path(entry["source"]).unlink()
            Path(entry["stood"]).unlink()


# -- the layers ------------------------------------------------------------------------------------------------------------

@lru_cache(maxsize=1)
def table() -> dict:
    return json.loads((COAST / "coast.json").read_text())


@lru_cache(maxsize=40)
def art(layer: str, light: str) -> tuple[Image.Image, np.ndarray]:
    """A layer's baked picture in one light, and the colours that run on under it."""
    entry = table()["layers"][layer]["lights"][light]
    deep = [[int(text[i:i + 2], 16) for i in (1, 3, 5)] for text in entry.get("deep", [])]
    return Image.open(COAST / entry["file"]).convert("RGBA"), np.array(deep, np.float32).reshape(-1, 3)


def row(size: tuple[int, int], place: dict, corner: list[float], layer: str, light: str) -> Image.Image:
    """One layer where the road has brought it (`WatercolorCoast.Row`), `size` pixels."""
    picture, deep = art(layer, light)
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    length, depth, fall = place["length"], place["depth"], place["fall"]
    for copy in range(place["copies"]):
        left = corner[0] + copy * length
        if left * K >= size[0] or (left + length + OVERLAP) * K <= 0:
            continue
        top = corner[1] + fall * (left - corner[0])
        across, down = picture.width / (length + OVERLAP), picture.height / depth
        if place["deep"] > 0 and len(deep):
            out.alpha_composite(under(size, left, top, place, deep))
        # A pixel's place in the art: across from the copy's left end (mirrored, from its right end), down from its leaning top.
        mirrored = place["mirrors"] and copy % 2 == 1
        a, c = (-across / K, (left + length + OVERLAP) * across) if mirrored else (across / K, -left * across)
        lean = (a, 0, c, -fall * down / K, down / K, -(top - fall * left) * down)
        out.alpha_composite(picture.transform(size, Image.AFFINE, lean, Image.BICUBIC))
    return out


def under(size: tuple[int, int], left: float, top: float, place: dict, deep: np.ndarray) -> Image.Image:
    """The lowest colours of a copy, run on down from its lower edge."""
    x = (np.arange(size[0], dtype=np.float32) + 0.5) / K
    y = (np.arange(size[1], dtype=np.float32) + 0.5) / K
    along = (x - left) / (place["length"] + OVERLAP)
    join = (deep[0] + deep[-1]) / 2
    stops = np.concatenate([[0], (np.arange(len(deep)) + 0.5) / len(deep), [1]])
    colours = np.concatenate([[join], deep, [join]])
    line = np.stack([np.interp(along, stops, colours[:, c]) for c in range(3)], axis=-1)
    edge = top + place["fall"] * (x - left) + place["depth"] - 2 * OVERLAP
    inside = (along >= 0) & (along <= 1)
    alpha = (y[:, None] >= edge) & (y[:, None] <= edge + place["deep"] + 2 * OVERLAP) & inside
    out = np.zeros((size[1], size[0], 4), np.uint8)
    out[..., :3] = np.round(line)[None]
    out[..., 3] = alpha * 255
    return Image.fromarray(out, "RGBA")


def fallen(down: np.ndarray, twilight: dict, stops: list) -> np.ndarray:
    """How much of the night shows at `down` (0 the picture's top, 1 its foot): `WatercolorNightFall`."""
    return np.interp(np.clip(down / twilight["nightTo"], 0, 1), [stop[0] for stop in stops], [stop[1] for stop in stops])


def evening(down: np.ndarray, twilight: dict, dawn: bool) -> np.ndarray:
    """The colour of the twilight's glow at `down`: `WatercolorSkyGlow` over a sea."""
    top, middle, low = ((sky_times.DAWN_GLOW_TOP, sky_times.DAWN_GLOW_MIDDLE, sky_times.DAWN_GLOW_HORIZON) if dawn
                        else (sky_times.GLOW_TOP, sky_times.GLOW_MIDDLE, sky_times.GLOW_HORIZON))
    horizon = twilight["horizon"]
    stops = [(0, top), (sky_times.GLOW_MIDDLE_AT * horizon, middle), (horizon, low), (twilight["rose"], middle), (twilight["violet"], top)]
    return np.stack([np.interp(down, [stop[0] for stop in stops], [stop[1][c] for stop in stops]) for c in range(3)], axis=-1)


class Coast:
    """One picture, as the app's numbers lay it."""

    def __init__(self, given: dict, drawings: Drawings | None = None):
        self.given, self.drawings = given, drawings
        self.points = given["size"]
        self.size = (round(self.points[0] * K), round(self.points[1] * K))
        self.light = sky_times.daylight(given["minute"])
        self.night = given["night"]
        weather = given.get("weather")
        self.glow = given["glow"] * (sky_times.GLOW_SHARE[weather] if weather else 1)
        self.slope = round(given["slopeDegrees"] * 100)

    # The coast

    def layer(self, name: str, light: str, tick: dict) -> Image.Image:
        return row(self.size, self.given["rows"][name], tick["corners"][name], name, light)

    def bay(self, tick: dict) -> Image.Image:
        (day, night), twilight = self.given["lights"]["bay"], self.given["twilight"]
        sky = self.layer("bay", night if self.night >= 1 else day, tick)
        down = (np.arange(self.size[1], dtype=np.float32) + 0.5) / self.size[1]
        if 0 < self.night < 1:
            shares = np.round(fallen(down, twilight, twilight["nightStops"]) * 255).astype(np.uint8)
            mask = Image.fromarray(np.repeat(shares[:, None], self.size[0], axis=1), "L")
            sky = Image.composite(self.layer("bay", night, tick), sky, mask)
        return sky_times.multiply(sky, evening(down, twilight, self.given["isDawn"])[:, None, :], self.glow)

    def strip(self, name: str, tick: dict) -> Image.Image:
        if not self.given["rows"][name]["isInSight"]:
            return Image.new("RGBA", self.size, (0, 0, 0, 0))
        day, night = self.given["lights"]["strips"]
        if 0 < self.night < 1:
            one, other = (np.asarray(self.layer(name, light, tick).convert("RGBa"), np.float32) for light in (day, night))
            both = np.clip(np.round(one * (1 - self.night) + other * self.night), 0, 255).astype(np.uint8)
            made = Image.frombytes("RGBa", self.size, both.tobytes()).convert("RGBA")
        else:
            made = self.layer(name, night if self.night >= 1 else day, tick)
        return sky_times.tint(made, sky_times.HILL_GLOW, self.glow * sky_times.HILL_GLOW_SHARE)

    def piece(self) -> Image.Image:
        """The sun or the moon, the cloud, the rain (`render_picture.Picture.sky_still`, at the places the app gives)."""
        sheet, light = Image.new("RGBA", self.size, (0, 0, 0, 0)), self.light
        for name, rect in self.given.get("pieces", []):
            if name == "sun" and light["sun"] > 0:
                drop = sky_times.SUN_DROP * self.given["weatherSize"] * (1 - light["sun"])
                sun = rp.piece_layer(self.size, "sun", (rect[0], rect[1] + drop, rect[2], rect[3]), crossfades=False)
                sun = sky_times.tint(sun, sky_times.SUNRISE_SUN if light["dawn"] else sky_times.SUN_GLOW, light["glow"])
                sheet.alpha_composite(sky_times.fade(sun, light["sun"]))
            elif name == "moon" and light["moon"] > 0:
                sheet.alpha_composite(sky_times.fade(rp.piece_layer(self.size, "moon", rect, crossfades=False), light["moon"]))
            elif name not in ("sun", "moon"):
                sheet.alpha_composite(rp.piece_layer(self.size, name, rect, light["night"]))
        return sheet

    def dashes(self, tick: dict) -> Image.Image:
        """The dashes along the line he walks on, where the road is not known."""
        sheet, line = Image.new("RGBA", self.size, (0, 0, 0, 0)), self.given.get("dashes")
        if not line:
            return sheet
        draw = ImageDraw.Draw(sheet)
        fill = *(line["ink"] >> shift & 0xFF for shift in (16, 8, 0)), round(255 * line["strength"])
        on, off = rp.DASHED_GROUND["dash"]
        fall, x = self.given["rows"]["path"]["fall"], -(tick["gone"] % (on + off))
        while x < self.points[0]:
            ends = [(v * K, (self.given["line"] + fall * v) * K) for v in (x, x + on)]
            draw.line(ends, fill=fill, width=round(rp.DASHED_GROUND["width"] * K))
            x += on + off
        return sheet

    # Him

    def pool(self) -> Image.Image:
        """The soft pool round his shoes (`WatercolorPathShadow`)."""
        pool = self.given.get("pool")
        if not pool:
            return Image.new("RGBA", self.size, (0, 0, 0, 0))
        x = ((np.arange(self.size[0], dtype=np.float32) + 0.5) / K - pool["middle"][0])[None, :]
        y = ((np.arange(self.size[1], dtype=np.float32) + 0.5) / K - pool["middle"][1])[:, None]
        out = np.hypot(x / (pool["length"] / 2), (y - self.given["shear"] * x) / (pool["depth"] / 2))
        alpha = np.interp(out, [stop[0] for stop in POOL_STOPS], [stop[1] for stop in POOL_STOPS]) * pool["strength"]
        sheet = np.zeros((self.size[1], self.size[0], 4), np.uint8)
        sheet[..., :3] = POOL
        sheet[..., 3] = np.round(alpha * 255)
        return Image.fromarray(sheet, "RGBA")

    def him(self, tick: dict) -> Image.Image:
        """The drawings on screen, the one before dissolving into the one now."""
        sheet = Image.new("RGBA", self.size, (0, 0, 0, 0))
        for frame, share in ((tick.get("previous"), 1 - tick["mix"]), (tick["current"], tick["mix"])):
            if not frame or share <= 0:
                continue
            drawing, origin = self.drawings.stood[(frame[0], frame[1], self.slope)]
            scale = self.given["pointsPerUnit"] / self.given["pixelsPerUnit"]          # points to one of the clip's pixels
            left, top = (self.given["origin"][i] - origin[i] * scale for i in (0, 1))
            place = (1 / (scale * K), 0, -left / scale, 0, 1 / (scale * K), -top / scale)
            sheet.alpha_composite(sky_times.fade(drawing.transform(self.size, Image.AFFINE, place, Image.BICUBIC), share))
        sheet = sky_times.tint(sheet, sky_times.FIGURE_NIGHT, self.night)
        return sky_times.tint(sheet, sky_times.FIGURE_GLOW, self.glow)

    def drawings_wanted(self) -> set[tuple[str, int, int]]:
        return {(frame[0], frame[1], self.slope) for tick in self.given["ticks"]
                for frame in (tick.get("current"), tick.get("previous")) if frame}

    # The picture

    def cut(self, picture: Image.Image, close: list[float] | None) -> Image.Image:
        """The part of the picture a close-up shows."""
        if not close:
            return picture
        x, y = self.given["ground"]
        return picture.crop(tuple(round((at + by) * K) for at, by in zip((x, y, x, y), close, strict=True)))

    def compose(self, at: int = 0, person: bool = True) -> Image.Image:
        tick = self.given["ticks"][at]
        picture = self.bay(tick)
        for layer in (self.piece(), self.strip("dunes", tick), self.strip("path", tick), self.dashes(tick)):
            picture.alpha_composite(layer)
        if person and "current" in tick:
            picture.alpha_composite(self.pool())
            picture.alpha_composite(self.him(tick))
        picture.alpha_composite(self.strip("bank", tick))
        return picture


# -- commands --------------------------------------------------------------------------------------------------------------

def cmd_look(args) -> int:
    every = sheets()
    strange = [name for name in args.sheets if name not in every]
    if strange:
        print(f"probe: no sheet {', '.join(strange)}; there are {', '.join(every)}")
        return 2
    chosen = {name: every[name] for name in (args.sheets or every)}
    with tempfile.TemporaryDirectory() as scratch:
        given = exported([one for rows in chosen.values() for cells in rows for one in cells], Path(scratch))
        drawings = Drawings(Path(scratch))
        coasts = {name: Coast(picture, drawings) for name, picture in given.items()}
        drawings.stand({key for coast in coasts.values() for key in coast.drawings_wanted()})
        for name, rows in chosen.items():
            made = []
            for cells in rows:
                shown = [one for one in cells if one["name"] in coasts]
                made.append([(coasts[one["name"]].cut(coasts[one["name"]].compose(), one.get("close")).convert("RGB"), one["name"])
                             for one in shown])
            if any(made):
                rp.sheet([cells for cells in made if cells], args.out / f"{name}.jpg", args.scale or SCALES.get(name, 0.28), quality=90)
    return 0


def checked() -> list[dict]:
    """The pictures `check` lays: the scene Home on every phone and the top of every page, on the four roads, and a road not known."""
    phones = {"320 x 568": ([320, 568], 0)} | PHONES
    home = [case(f"{name}, {road}", slope, size=size, bottomInset=inset, age="none")
            for name, (size, inset) in phones.items() for slope, road in SLOPES.items()]
    tops = [header(f"{composition}, {road}", composition, slope=slope, tower=0.87, age="none")
            for composition in ("closeRoad", "closeChild", "closeMiddle", "closeOld", "closeSeated", "closeSky")
            for slope, road in SLOPES.items()]
    return home + tops + [case("the road unknown", size=[402, 874], bottomInset=34, knowsRoad=False, age="none")]


def with_joins(one: dict, picture: dict) -> list[dict]:
    """`one` once for each of its layers, the road gone back until the layer's first join stands in the middle of the picture."""
    cases = []
    for name, layer in table()["layers"].items():
        place = picture["rows"][name]
        if place["isInSight"]:
            ahead = picture["ticks"][0]["corners"][name][0] + place["length"] - picture["size"][0] / 2
            cases.append(one | {"name": f"{one['name']}, {name}", "gone": ahead % place["period"] / layer["speed"]})
    return cases


def behind(coast: Coast) -> float:
    """The greatest share of what lies behind the picture that shows anywhere in it."""
    lights, rows, shows = coast.given["lights"], coast.given["rows"], np.ones(coast.size[::-1], np.float32)
    for name in ("bay", "dunes", "path", "bank"):
        if rows[name]["isInSight"]:
            layer = coast.layer(name, lights["bay" if name == "bay" else "strips"][0], coast.given["ticks"][0])
            shows *= 1 - np.asarray(layer.getchannel("A"), np.float32) / 255
    return float(shows.max())


def join(coast: Coast, name: str) -> float:
    """How a layer changes across the join in the middle of the picture: the greatest change from one column to the next within a point of
    it, as a share of the greatest anywhere else in the picture."""
    layer = coast.layer(name, coast.given["lights"]["bay" if name == "bay" else "strips"][0], coast.given["ticks"][0])
    change = np.abs(np.diff(np.asarray(layer.convert("RGBa"), np.float32), axis=1)).mean((0, 2))
    near = np.abs(np.arange(len(change)) - coast.size[0] / 2) <= K
    return float(change[near].max() / max(change[~near].max(), 0.01))         # a layer may show at the picture's foot alone


def cmd_check(args) -> int:
    import ink                                           # it reads this file, so it cannot stand at the top
    faults, most = [], {"behind": (0.0, ""), "join": (0.0, "")}
    with tempfile.TemporaryDirectory() as scratch:
        asked = checked()
        given = exported(asked, Path(scratch))
        moved = exported([moved for one in asked for moved in with_joins(one, given[one["name"]])], Path(scratch))
    for one in asked:
        picture = given[one["name"]]
        layout = ink.scene_picture.Layout(one["size"], "appScreen", ink.scene_picture.SLOPE_DEGREES[one["slope"]], (0, 0, 0, 0),
                                          composition=one.get("composition", "fullScreen"), bottom_inset=one["bottomInset"])
        top, twilight = ink.laid(layout)
        ours = [top, *(twilight[key] for key in ("horizon", "rose", "violet", "nightTo"))]
        theirs = [picture["rows"]["bay"]["top"], *(picture["twilight"][key] for key in ("horizon", "rose", "violet", "nightTo"))]
        if not np.allclose(ours, theirs, rtol=0, atol=1e-3):
            faults.append(f"{one['name']}: ink.py has the bay's top and its light at {ours}, the app at {theirs}")
    for name, picture in moved.items():
        coast = Coast(picture)
        for key, found, limit in (("behind", behind(coast), 0.01), ("join", join(coast, name.rsplit(", ", 1)[1]), 1.0)):
            most[key] = max(most[key], (found, name))
            if found > limit:
                faults.append(f"{name}: " + (f"{found:.0%} of what lies behind it shows" if key == "behind"
                                             else f"the join changes {found:.2f} times what the art does elsewhere"))
    print("\n".join([*faults, f"probe: {len(moved)} pictures of the coast, {len(faults)} faults; at most {most['behind'][0]:.1%} of what "
                     f"lies behind shows ({most['behind'][1]}), and a join changes at most {most['join'][0]:.2f} times what the art does "
                     f"elsewhere ({most['join'][1]})"]))
    return 1 if faults else 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    look = commands.add_parser("look", help="draw the sheets")
    look.add_argument("sheets", nargs="*", metavar="SHEET")
    look.add_argument("--out", type=Path, required=True)
    look.add_argument("--scale", type=float, help="how much of the three pixels a point is kept")
    look.set_defaults(run=cmd_look)
    commands.add_parser("check", help="find bare corners and visible joins").set_defaults(run=cmd_check)
    args = parser.parse_args(argv)
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
