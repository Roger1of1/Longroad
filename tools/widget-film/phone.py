#!/usr/bin/env python3
"""What a phone reads out of the film's fonts is the film: the proof of what fonts.py has baked (docs/handoffs/widget-film-fonts.md, "Checks").

    P=<bake.sh's python: fontTools, Pillow, numpy; and HarfBuzz>
    $P -I -B tools/widget-film/phone.py OUT [--moments 300] [--pictures DIR]      # exit 1 on a fault; DIR: what to look at, the worst moments and the changes of the person

Everything is read from OUT: a text goes through the font's own rules as HarfBuzz runs them (CoreText's stand-in off the Mac), and what stands at the line's end is
the PNG in that letter's SVG document. Then:

1. **Texts** (`texts`). At every tenth of an hour, in every channel, the two lanes that are open then show the score's picture, and the ground its place.
2. **Pictures** (`pictures_of`, `strips_of`). Every picture is the drawing it stands for, pixel for pixel in its shape and in the nearest of the age's colours; and
   the running strip covers the cut one under it at every place.
3. **The table** (`numbers`, `touched`, `room`, `steps`). The ground lies where it says, and a finger finds him where he is; whatever he does is whole in the picture of
   every widget and clear of the sky's piece; who comes, goes and stays behind stands where passage.py has them.
4. **The widget** (`Player`, `compare`, `compare_change`): what the widget's views do, done here out of the fonts and the table: the dates of a hundred and twenty
   timers, their texts at a moment, the shutters, the tile's place on the road and the strip's. Its picture is held against the film lane's own of the same tenth
   (film.py).
5. **Shutters and budgets** (`shutters`, `budgets`).
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import math
import random
import re
import sys
from bisect import bisect_right
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, replace
from functools import cached_property, lru_cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import channels as ch  # noqa: E402
import film  # noqa: E402
import fonts  # noqa: E402
import footing  # noqa: E402
import letters  # noqa: E402
import passage  # noqa: E402
import pictures  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

import ground_bake  # noqa: E402
import numpy as np  # noqa: E402
from fontTools.ttLib import TTFont  # noqa: E402
from PIL import Image, ImageChops, ImageOps  # noqa: E402

#: Tenths of a second in an hour.
HOUR = 36_000
#: Section 6: all the fonts (bytes), their files, one file; the layers of an entry on the small widget and on the medium one (bytes); and while one goes and another
#: comes the timers and the layers.
WHOLE, FILES, FILE, LAYERS, PASSING = 45_000_000, 45, 5 * 1024 * 1024, {"systemSmall": 30e6, "systemMedium": 35e6}, (260, 40e6)
#: The lights of a scene by the strip's name: the weather, the night, whether the road is known.
LIGHTS = {"clear": ("clear", False, True), "cloudy": ("cloudy", False, True), "rain": ("rain", False, True), "night": ("clear", True, True),
          "pale": ("clear", False, False), "pale-night": ("clear", True, False)}
#: The scenes the moments are seen in: every road, both sizes, one light each.
SCENES = (("systemSmall", "steady", "clear"), ("systemMedium", "go", "cloudy"), ("systemSmall", "recover", "rain"), ("systemMedium", "care", "night"),
          ("systemSmall", "go", "pale"), ("systemMedium", "recover", "pale-night"))
#: So much his pictures rise and sink in the walk at the most (px).
BOB = 12
#: The Home Screen widget's sizes on the iPhones there are (points; HomeScreenWidgets.sizes), the least air between him and the sky's piece on one 170 high, and how far
#: the sun has sunk when it is half gone at dusk (in sizes of the sky's piece).
SIZES = {"systemSmall": [(side, side) for side in (170, 169, 159, 158, 155, 148, 141)],
         "systemMedium": [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]}
AIR, SUNK = 2, 0.175
#: A change of the person fills the medium widget the most: where in it somebody stands, how wide it is (px), and how far from the place somebody is out of it,
#: behind it and before it.
STANDS, WIDE = film.STANDS["systemMedium"], 3 * film.living.sp.REFERENCE_SIZE["systemMedium"][0]
EDGES = passage.room(STANDS, WIDE / 3)
#: Two pictures are held against each other as an eye sees them at arm's length: in squares of so many pixels at three a point, in levels of 255.
SQUARE = 6
#: So far a square may be off: his outline has a binary alpha in the fonts and a smooth one in the film lane's pictures, and the widget puts him and the ground on
#: whole pixels.
FAR = 60
#: The moments farthest off, whose pictures are kept to be looked at.
KEPT = 12


def clock(second: int) -> str:
    """What `Text(date, style: .timer)` writes."""
    return f"{second // 3600}:{second // 60 % 60:02d}:{second % 60:02d}"


# ---------------------------------------------------------------------------------------------------------------------------
# A bake, read

class Font:
    """A font as a phone reads it."""

    def __init__(self, path: Path):
        font = TTFont(path)
        order, line, other = font.getGlyphOrder(), font["hhea"], font["OS/2"]
        self.name, self.em = font["name"].getDebugName(6), font["head"].unitsPerEm
        self.widths = [font["hmtx"].metrics[name][0] for name in order]
        self.line = (line.ascent, line.descent, line.lineGap, other.sTypoAscender, other.sTypoDescender, other.sTypoLineGap)
        #: What makes a text's letters: where these tables are the same, so are the lines.
        self.rules = tuple(font.getTableData(tag) for tag in ("GSUB", "cmap", "hmtx"))
        outlines = {number: font["glyf"][name] for number, name in enumerate(order)}
        self.squares = {number: (one.xMin, one.yMin, one.xMax, one.yMax) for number, one in outlines.items() if one.numberOfContours}
        #: The letters that are a square from edge to edge.
        self.full = {number for number, box in self.squares.items() if box == (0, 0, self.widths[number], self.em)}
        self.pictures = {document.startGlyphID: self._picture(document.data) for document in font["SVG "].docList} if "SVG " in font else {}
        self._shaper = ground_bake.Shaper(path, ground_bake.Shaper.library())

    @staticmethod
    def _picture(document: str) -> letters.Picture:
        found = re.search(r'<image x="([^"]+)" y="([^"]+)" width="([^"]+)" height="([^"]+)" xlink:href="data:image/png;base64,([^"]+)"', document).groups()
        return letters.Picture(base64.b64decode(found[4]), *map(float, found[:4]))

    def read(self, text: str) -> tuple[int, ...]:
        """The letters a text becomes."""
        return tuple(glyph for glyph, _, _ in self._shaper.shape(text))

    def lay(self, line: tuple[int, ...], width: int) -> list[tuple[int, int]]:
        """A line's letters and where each begins, in units from the left edge of a tile `width` wide, whose right edge is the line's end."""
        found, x = [], width - sum(self.widths[glyph] for glyph in line)
        for glyph in line:
            found.append((glyph, x))
            x += self.widths[glyph]
        return found

    @lru_cache(None)
    def image(self, glyph: int) -> Image.Image:
        return Image.open(io.BytesIO(self.pictures[glyph].png)).convert("RGBA")


class Bake:
    """A folder of fonts.py's."""

    def __init__(self, folder: Path):
        self.folder, self.table = folder, json.loads((folder / fonts.TABLE).read_text(encoding="utf-8"))

    @cached_property
    def ages(self) -> dict:
        return self.table["ages"]

    @lru_cache(None)
    def font(self, name: str) -> Font:
        return Font(self.folder / f"{name}.ttf")


@lru_cache(None)
def films(age: str) -> dict[str, ch.Channel]:
    return ch.channels(age)[0]


# ---------------------------------------------------------------------------------------------------------------------------
# 1. Texts

class Meaning:
    """What a font's texts have turned out to show: for each thing that is to be seen its line of letters, one for each and none for two."""

    def __init__(self):
        self.lines: dict = {}
        self.texts = self.wrong = 0

    def hold(self, thing, line: tuple[int, ...]) -> None:
        self.texts += 1
        self.wrong += self.lines.setdefault(thing, line) != line

    @property
    def is_right(self) -> bool:
        return not self.wrong and len(set(self.lines.values())) == len(self.lines)


def open_lanes(tenth: int) -> list[tuple[int, int]]:
    """The two lanes that are open in a tenth of a film, and the seconds their timers show then, from the start of their hours: the one whose picture is due, and
    the one whose next is due a tenth later (section 3.2). In the film's first tenth the second one has not begun."""
    found = []
    for due in (tenth, tenth + 1):
        second, begins = divmod(due, 10)
        found.append((begins + 10 * (second % 2), (tenth - begins) // 10))
    return [one for one in found if one[1] >= 0]


def read_lanes(font: Font, row: dict, seen: list, meaning: Meaning) -> None:
    """Every second of all lanes of a channel in which one of them is open or a tenth from it: both open lanes have to show what `seen` has at that tenth. In the
    first of a lane's hours every second, in the others every 61st."""
    for tenth in range(HOUR):
        for lane, second in open_lanes(tenth):
            first = row["hour"] + row["hours"] * lane
            for hour in range(first, first + (row["hours"] if second % 61 == 0 else 1)):
                meaning.hold(seen[tenth % len(seen)], font.read(clock(3600 * hour + second)))


def texts(bake: Bake, age: str) -> tuple[list[str], dict[str, Meaning]]:
    """The first proof, and what it has found the lines of each font to show."""
    said, found, table = [], {}, bake.ages[age]
    for name, row in table["channels"].items():
        font, meaning, channel = bake.font(row["font"]), found.setdefault(row["font"], Meaning()), films(age)[name]
        if channel.parts:
            read_lanes(font, row, channel.shows, meaning)
        else:
            for second, look in enumerate(channel.shows):
                meaning.hold(look, font.read(clock(3600 * row["hour"] + second)))
        for posture, character in row["stills"].items():
            meaning.hold(channel.stills[posture], font.read(character))
    if "ground" in table:
        names = list(table["ground"]["fonts"].values())
        one, meaning = bake.font(names[0]), Meaning()
        for name, row in table["channels"].items():
            if row.get("moves"):
                read_lanes(one, row, films(age)[name].lies, meaning)
        said += [f"{name} has other rules than {names[0]}" for name in names if bake.font(name).rules != one.rules]
        found |= dict.fromkeys(names, meaning)
    wrong = [name for name, meaning in found.items() if not meaning.is_right]
    return said + [f"{name}: {found[name].wrong} of {found[name].texts} texts show another picture, or two share one" for name in wrong], found


# ---------------------------------------------------------------------------------------------------------------------------
# 2. Pictures

def is_line(font: Font, name: str, high: int) -> bool:
    """Whether the font is called so and its line is as high as the tile, and nothing more."""
    return font.name == name and (font.em, *font.line) == (high, high, 0, 0, high, 0, 0)


def pictures_of(bake: Bake, age: str, found: dict[str, Meaning]) -> tuple[list[str], float]:
    """His pictures, as they came out of the fonts; and how far their colours are from the drawn ones (the largest mean of a picture, in levels of 255)."""
    said, error = [], 0.0
    paint = lru_cache(None)(pictures.paint)
    for name, row in {row["font"]: row for row in bake.ages[age]["channels"].values()}.items():
        font, wide, high = bake.font(name), row["widthPx"], row["heightPx"]
        if not is_line(font, name, high):
            said.append(f"{name}: its line is not as high as the tile")
        for look, line in found[name].lines.items():
            if [x for _, x in font.lay(line, wide)] != [0]:
                said.append(f"{name}: {look} is no single letter as wide as the tile")
                continue
            if look is None:
                said += [f"{name}: somebody is there where nobody is"] * (line[0] in font.pictures)
                continue
            colour, ink, tile = paint((look.pack, look.frame))
            picture, pixels = font.pictures[line[0]], np.asarray(font.image(line[0]))
            left, top = round(picture.x) - row["originPx"][0] - look.x + tile.x, round(picture.y) - row["originPx"][1] + tile.y
            here = np.zeros((*ink.shape, 4), np.uint8)
            place = here[max(top, 0):top + len(pixels), max(left, 0):left + pixels.shape[1]]
            is_in = 0 <= picture.x <= wide - picture.width and 0 <= picture.y <= high - picture.height
            if not is_in or not place.shape == pixels.shape == (picture.height, picture.width, 4):
                said.append(f"{name}: {look} lies out of its tile")
                continue
            place[:] = pixels
            if ((here[..., 3] > 0) != ink).any():
                said.append(f"{name}: {look} has another shape than its drawing")
            error = max(error, float(np.sqrt(((here[..., :3][ink].astype(float) - colour[ink]) ** 2).mean())))
    return said, error


def strips_of(bake: Bake, age: str, found: dict[str, Meaning]) -> list[str]:
    """The ground's pictures: each line reaches from the widget's left edge to the right one of the widest without a gap, and covers the cut strip wherever it lies."""
    said, ground = [], bake.ages[age]["ground"]
    wide, high, seen = ground["widthPx"], ground["heightPx"], ground["shutters"][-1]["widthPx"]
    for name in ground["fonts"].values():
        font = bake.font(name)
        (cut,), (full,) = (font.read(ground["stills"][one]) for one in ("cut", "full"))
        low, whole = (np.asarray(font.image(one)) for one in (cut, full))
        rows = np.flatnonzero((low[..., 3] > 0).any(axis=1))
        if not is_line(font, name, high) or (low[rows] != whole[rows]).any() or (low[rows][..., 3] == 0).any():
            said.append(f"{name}: the cut strip is not the whole one from a row on")
        solid = {}
        for glyph in {glyph for line in found[name].lines.values() for glyph in line if glyph in font.pictures}:
            alpha = np.asarray(font.image(glyph))[..., 3] > 0
            scale = len(alpha) / font.pictures[glyph].height
            # (A row more above and below: what is drawn larger goes over into its neighbours.)
            solid[glyph] = alpha[int(rows[0] * scale) - 1:int(np.ceil((rows[-1] + 1) * scale)) + 1].all()
        for lie, line in found[name].lines.items():
            reach, is_solid = 0.0, True
            for glyph, x in font.lay(line, wide):
                if glyph in font.pictures and x <= reach:
                    reach, is_solid = max(reach, x + font.pictures[glyph].width), is_solid and solid[glyph]
            if reach < seen or not is_solid:
                said.append(f"{name}: at {lie} the strip has a gap, or the one under it shows through")
    return said


# ---------------------------------------------------------------------------------------------------------------------------
# 3. The table

def numbers(bake: Bake, age: str) -> list[str]:
    """Where the table says the ground lies (section 5, "The ground's place"), against the score."""
    said, table = [], bake.ages[age]
    for name, row in table["channels"].items():
        lies = films(age)[name].lies
        for part in row.get("parts", []) if lies else []:
            if part["is"] == "walk":
                # (Where it begins in the middle of a round, the steps between its first tenth and its end are the round's own.)
                tenths = range(1 if part.get("first") else part["for"])
                places = [(part["place"] + (2 * part["road"] * n + part["for"]) // (2 * part["for"])) % table["ground"]["strip"] for n in tenths]
            else:                                                    # (Nobody asks where it lies on the ways and in the acts.)
                places = [part.get("place", 0)] * (part["for"] if part["is"] in ("rest", "nobody") else 1 if part.get("walks") else 0)
            if [lie.place for lie in lies[part["at"]:part["at"] + len(places)]] != places:
                said.append(f"{name}: in the part at {part['at']} the ground does not lie where the table says")
    return said


def due(row: dict, at: int) -> str:
    """The text that shows picture `at` of a channel: of the lane whose picture it is, or of the one timer of the single pictures."""
    lane, second = open_lanes(at)[0] if row.get("parts") else (0, at)
    return clock(3600 * (row["hour"] + row["hours"] * lane) + second)


def touched(bake: Bake, age: str) -> list[str]:
    """Where a finger finds him (`tops`): as an answer begins, he is as high as the table says."""
    said, table = {}, bake.ages[age]
    for one in table["answers"]:
        row = table["channels"][one["channel"]]
        font, says = bake.font(row["font"]), max(row["tops"]["heights"])
        high = row["originPx"][1] - font.pictures[font.read(due(row, one["lead"]))[-1]].y
        if abs(says - high) > BOB:
            said[one["channel"]] = f"{one['channel']}: a finger finds him {high:.0f} px high, and `tops` has {says}"
    return list(said.values())


def outline(bake: Bake, age: str, name: str, found: dict[str, Meaning]) -> np.ndarray:
    """How high he comes over his ground point in a channel, whatever he does there (px), column by column of its tile."""
    row = bake.ages[age]["channels"][name]
    font, high = bake.font(row["font"]), np.zeros(row["widthPx"])
    for look in films(age)[name].looks():
        glyph = found[row["font"]].lines[look][0]
        picture, ink = font.pictures[glyph], np.asarray(font.image(glyph))[..., 3] > 0
        part = high[round(picture.x):][:ink.shape[1]]
        part[:] = np.maximum(part, (row["originPx"][1] - picture.y - ink.argmax(axis=0)) * ink.any(axis=0))
    return high


def room(bake: Bake, age: str, found: dict[str, Meaning]) -> tuple[list[str], float]:
    """Whatever he does at his place is whole in the picture and clear of the sky's piece, on every road and every size of widget, and his soles come down to sand and
    not to the tips of the grass. And the least air there is between him and the sky's piece (points of a widget 170 high)."""
    said, least, table, plan = [], math.inf, bake.ages[age], film.living.sp
    blades = strip.closed("bank", "clear", footing.read()[age].strip, 1)[..., 3] >= 0.5
    for name, row in table["channels"].items():
        if blades[:row["heightPx"] - row["originPx"][1] - round(ground_bake.GRASS)].any():
            said.append(f"{name}: his soles stand on the tips of the grass")
        if name in pictures.ALONE:                                   # (Who comes and goes crosses the picture's edges.)
            continue
        high = outline(bake, age, name, found)
        columns = np.flatnonzero(high)
        for family, size, slope in ((family, size, slope) for family, sizes in SIZES.items() for size in sizes for slope in plan.TIER_SLOPE):
            layout, pixel = plan.Layout(size, family, plan.slope_degrees(slope), composition="living"), size[1] / 170 / bake.table["scale"]
            begins, ends = layout.ground_point(0)[0], layout.ground_point(1)[0]
            stands = (film.STANDS[family] * size[0] - begins) / (ends - begins)
            foot, ground = layout.ground_point(stands)
            # Each column from its top down to the ground, where the bend puts it.
            x = (columns[:, None] + [0, 1] - row["originPx"][0]) * pixel
            across, top = plan.bent(x, -high[columns, None] * pixel, layout.figure_shear, table["tall"] * bake.table["pxPerUnit"] * pixel)
            left, right, top = foot + across[:, 0], foot + across[:, 1], ground + top.min(axis=1)
            ((middle, line), side), unit, air = layout.weather_place(stands), layout.weather_size, math.inf
            for n, (inward, outward, down, corner, _) in enumerate(plan.LIVING_ROOMS):       # (The first is the light's, and only the light sinks.)
                before, behind = (inward, outward)[::side]
                beside = np.maximum(np.maximum(middle - (before - corner) * unit - right, left - middle - (behind - corner) * unit), 0)
                under = np.maximum(top - line - (down + SUNK * (n == 0) - corner) * unit, 0)
                air = min(air, float((np.hypot(beside, under) - corner * unit).min()) * 170 / size[1])
            least = min(least, air)
            if air < AIR or min(left.min(), size[0] - right.max(), top.min()) < 0:
                said.append(f"{name}: too little room for him on the road {slope} of a {family} of {size[0]} by {size[1]} points")
    return said, least


@dataclass(frozen=True)
class There:
    """Somebody in a change of the person, as the widget puts him there: whose picture, out of which channel, which of its row (None: the one that stands still), and
    how far from the place its tile stands (px along the road)."""
    age: str
    channel: str
    at: int | None
    x: int = 0

    def look(self) -> ch.Look:
        """What is to be seen, and where."""
        channel = films(self.age)[self.channel]
        one = channel.stills["stand"] if self.at is None else channel.shows[self.at]
        return replace(one, x=one.x + self.x)

    def text(self, bake: Bake) -> str:
        """What shows it."""
        row = bake.ages[self.age]["channels"][self.channel]
        return row["stills"]["stand"] if self.at is None else due(row, self.at)


@dataclass
class Change:
    """A change of the person: who goes, or stays behind, and who comes. `made`: tenth by tenth as passage.py has it. `told`: as the widget puts it together out of the
    table, for each tenth in which whoever moves has a picture of its own: its number in `made`, who is there, and the tenth of the film `arrive` by which the ground
    goes (None: it rests)."""
    goes: str
    comes: str
    made: list[passage.Moment]
    told: list[tuple[int, list[There], int | None]]


def single(age: str, way: dict, tenth: int) -> list[There]:
    """Who is to be seen out of a way of the table, `tenth` tenths after its first picture; nobody who is out of the widget. Of a picture's two seconds it is the
    second that counts."""
    if not 0 <= tenth < way["for"]:
        return []
    n = bisect_right(way.get("at", range(way["for"])), tenth) - 1
    return [There(age, "frames", way["first"] + 2 * n + 1, way["x"][n])] * (-EDGES[0] <= way["x"][n] <= EDGES[1])


def goes_ahead(bake: Bake, goes: str, comes: str) -> Change:
    """The younger one goes ahead: from his first picture on (a tenth or two before it, in which he has hardly moved, have none)."""
    made, out, into = passage.follows(goes, comes, EDGES, rest=0), bake.ages[goes]["passage"]["walkOut"], bake.ages[comes]["passage"]["walkIn"]
    begins, comes_in = next(n for n, one in enumerate(made) if one.people[0][2] == out["x"][0]), len(made) - passage.waits(comes) - into["for"]
    between = {*range(into["for"])} - {*into.get("at", range(into["for"]))}
    told = [(n, single(goes, out, n - begins) + (single(comes, into, n - comes_in) if n - comes_in < into["for"] else [There(comes, "frames", None)]), None)
            for n in range(begins, len(made)) if n - comes_in not in between]
    return Change(goes, comes, made, told)


def comes_up(bake: Bake, stays: str, comes: str) -> Change:
    """Somebody younger comes up from behind: the last of his single pictures is the one with which the film begins to show him."""
    made, up, behind = passage.passes(stays, comes, EDGES, rest=0), bake.ages[comes]["passage"]["comeUp"], bake.ages[stays]["passage"]["behind"][comes]
    arrive, shows, told = bake.ages[comes]["passage"]["arrive"], films(comes)["arrive"].shows, []
    sets_off = next(n for n, one in enumerate(made) if one.speed)
    for n in range(len(made)):
        tenth = n - sets_off + arrive["comes"]
        there = [There(stays, "frames", None)] if n <= sets_off else single(stays, behind, n - sets_off - 1)
        told.append((n, there + single(comes, up, tenth - arrive["film"] + up["for"] - 1) + [There(comes, "arrive", tenth)] * (shows[tenth] is not None), tenth))
    return Change(stays, comes, made, told)


def changes(bake: Bake, age: str) -> list[Change]:
    """Those in which `age` comes: whoever is younger goes ahead, whoever is older stays behind."""
    others = [one for one in bake.ages if one != age and "passage" in bake.ages[one] and "passage" in bake.ages[age]]
    return [(goes_ahead if score.AGES.index(one) < score.AGES.index(age) else comes_up)(bake, one, age) for one in others]


def steps(change: Change) -> list[str]:
    """At every tenth whoever is there has the picture and the place that passage.py gives him, and the ground lies as it does there."""
    for n, there, tenth in change.told:
        one, place = change.made[n], 0 if tenth is None else films(change.comes)["arrive"].lies[tenth].place
        if {who.look() for who in there} != {ch.Look.of(shot, x) for _, shot, x in one.people if -EDGES[0] <= x <= EDGES[1]} or place != one.place:
            return [f"{change.goes}, then {change.comes}: after {n} tenths somebody, or the ground, is not where passage.py has them"]
    return []


# ---------------------------------------------------------------------------------------------------------------------------
# 4. The widget

@dataclass(frozen=True)
class Lane:
    """What the three timers of a lane count from (tenths): his picture, and the two shutters (`DrawnFilm.Channel.lanes`)."""
    picture: int
    opens: int
    closes: int


def lanes(row: dict, origin: int) -> list[Lane]:
    """The twenty lanes of a channel whose film's first picture is due at `origin`."""
    found = []
    for number in range(ch.LANES):
        opens = origin + number // 10 * 10 + number % 10 - 1 - HOUR
        found.append(Lane(origin + number % 10 - HOUR * (row["hour"] + row["hours"] * number), opens, opens - 8))
    return found


class Player:
    """The widget, out of the fonts and the table: one age in one scene. What does not move, the sky, the sea and the ground's colours under the strip, is the film lane's."""

    def __init__(self, bake: Bake, age: str, family: str, slope: str, light: str):
        weather, night, known = LIGHTS[light]
        self.bake, self.table = bake, bake.ages[age]
        self.stage = film.Stage(family, slope, weather, night, age, fine=1, known=known)
        self.pixel = self.stage.unit / bake.table["pxPerUnit"]       # a tile's pixel on the screen
        self.ground = bake.font(self.table["ground"]["fonts"][light])
        wide = self.stage.size[0] / self.pixel
        self.shutter = bake.font(bake.table["shutter"]["font"])
        self.wide_shutter = bake.font(next(one["font"] for one in self.table["ground"]["shutters"] if one["widthPx"] >= wide - 1))

    def seen(self, font: Font, shutter: Font, row: dict, origin: int, moment: float, late=lambda: 0.0) -> list[tuple[int, ...]]:
        """The lines that are seen at a moment (tenths) of twenty lanes: those whose shutters are both full. `late`: by how much a timer lags."""
        def line(reader: Font, date: int) -> tuple[int, ...]:
            return reader.read(clock(int((moment - late() - date) // 10)))

        return [line(font, lane.picture) for lane in lanes(row, origin) if all(line(shutter, date)[-1] in shutter.full for date in (lane.opens, lane.closes))]

    def picture(self, people: list[tuple[str, str, tuple[int, ...], int]], ground: list[tuple[int, ...]]) -> Image.Image:
        """The widget with these lines in it, of every lane that is open: the ground's (none: the strip stands still, whole), and the people's, the last in front: whose,
        of which channel, the line, and how far from the place its tile stands (px along the road)."""
        made, strip_of = self.stage.still.copy(), self.table["ground"]
        for line in [self.ground.read(strip_of["stills"]["cut" if ground else "full"]), *ground]:
            made.alpha_composite(self._ground(line, strip_of))
        for one in people:
            made.alpha_composite(self._person(*one))
        return made

    def _ground(self, line: tuple[int, ...], tile: dict) -> Image.Image:
        """SceneGroundPlace: laid out at two thirds of its size, its line on a whole pixel under him, then leaned and enlarged in one transform."""
        growth, (across, down), fall = self.bake.table["scale"] / tile["scale"], self.stage.foot, self.stage.fall
        small, size = self.pixel / growth, self.stage.size
        layer = _text(self.ground, line, tile, (int(np.ceil(min(tile["widthPx"] * self.pixel, size[0]) / growth)), round(tile["heightPx"] * small)), small)
        top = round(down - tile["originPx"][1] * self.pixel) - fall * across
        return layer.transform(size, Image.AFFINE, (1 / growth, 0, 0, -fall / growth, 1 / growth, -top / growth), Image.BILINEAR).convert("RGBA")

    def _person(self, age: str, channel: str, line: tuple[int, ...], x: int) -> Image.Image:
        """SceneDrawnLightView: the tile's corner on a whole pixel, then bent to the road about the point its `originPx` stands on."""
        table, (across, down), fall = self.bake.ages[age], self.stage.foot, self.stage.fall
        row, foot = table["channels"][channel], (across + x, down + x * fall)
        layer = _text(self.bake.font(row["font"]), line, row, (round(row["widthPx"] * self.pixel), round(row["heightPx"] * self.pixel)), self.pixel)
        corner = [round(at - origin * self.pixel) for at, origin in zip(foot, row["originPx"])]
        back = film.living.bend(fall, table["tall"] * self.stage.unit, foot, 1, (foot[0] - corner[0], foot[1] - corner[1]))
        return layer.transform(self.stage.size, Image.PERSPECTIVE, back, Image.BILINEAR).convert("RGBA")


def _text(font: Font, line: tuple[int, ...], tile: dict, size: tuple[int, int], scale: float) -> Image.Image:
    """A text's layer: the tile of a line, `scale` pixels to a unit, its left edge at 0."""
    layer = np.zeros((size[1], size[0], 4), np.float32)
    for glyph, x in font.lay(line, tile["widthPx"]):
        if glyph in font.pictures:
            picture, image = font.pictures[glyph], font.image(glyph).convert("RGBa")
            across, down = image.width / (picture.width * scale), image.height / (picture.height * scale)
            back = (across, 0, -(x + picture.x) * scale * across, 0, down, -picture.y * scale * down)
            over = np.asarray(image.transform(size, Image.AFFINE, back, Image.BILINEAR), np.float32)
            layer = over + layer * (1 - over[..., 3:] / 255)
    return Image.fromarray(np.rint(layer).astype(np.uint8), "RGBa")


def apart(one: Image.Image, other: Image.Image) -> float:
    """How far two pictures are apart where they are the most: the largest difference in a square's mean colour."""
    off = np.subtract(*(np.asarray(picture.convert("RGB"), np.float32) for picture in (one, other)))
    high, wide = (side // SQUARE for side in off.shape[:2])
    return float(np.abs(off[:high * SQUARE, :wide * SQUARE].reshape(high, SQUARE, wide, SQUARE, 3).mean(axis=(1, 3))).max())


@dataclass
class Moment:
    """A tenth of a film, or of a change of the person, seen: how far the fonts' picture is from the film lane's of that tenth (`apart`), and both pictures."""
    what: str
    tenth: int
    scene: tuple[str, str, str]
    apart: float
    pictures: tuple[Image.Image, Image.Image] | None

    def __str__(self) -> str:
        return f"{self.what} at {self.tenth} ({', '.join(self.scene)})"


def keep(seen: list[Moment]) -> None:
    """Of the pictures only the worst are kept."""
    for one in sorted(seen, key=lambda one: -one.apart)[KEPT:]:
        one.pictures = None


def far(seen: list[Moment]) -> list[str]:
    return [f"{one} is another picture: {one.apart:.0f} levels off" for one in seen if one.apart > FAR]


def lit(bake: Bake, age: str) -> list[tuple[str, str, str]]:
    """The scenes in whose light the bake has the ground."""
    return [scene for scene in SCENES if scene[2] in bake.ages[age]["ground"]["fonts"]]


def tenths(channel: ch.Channel, count: int, choose: random.Random) -> list[int]:
    """Tenths of a film: for two thirds of them the first or last ones of its parts, of as many kinds of parts as there are, the others anywhere."""
    kinds: dict[tuple, list[int]] = {}
    for part in channel.parts:
        kinds.setdefault((part.kind, part.name), []).extend((part.at, part.at + part.long - 1))
    seams = choose.sample(list(kinds.values()), min(len(kinds), 2 * count // 3))
    return [choose.choice(one) for one in seams] + [choose.randrange(len(channel.shows)) for _ in range(count - len(seams))]


def compare(bake: Bake, age: str, found: dict[str, Meaning], count: int, seed: int = 1) -> tuple[list[str], list[Moment]]:
    """The fourth proof, for about `count` moments of an age, over all its channels and every scene."""
    said, made, choose, table = [], [], random.Random(f"{age}{seed}"), bake.ages[age]
    names = [name for name, row in table["channels"].items() if row.get("parts")]
    wanted = [(name, tenth) for name in names for tenth in tenths(films(age)[name], max(round(count / len(names)), 1), choose)]
    choose.shuffle(wanted)
    scenes = lit(bake, age)
    for n, scene in enumerate(scenes):
        player = Player(bake, age, *scene)
        for name, tenth in wanted[n::len(scenes)]:
            row, origin, moment = table["channels"][name], *_entry(table["channels"][name], tenth, choose)
            lines = {"his": (player.bake.font(row["font"]), player.shutter, films(age)[name].shows)}
            if row["moves"]:
                lines["ground"] = (player.ground, player.wide_shutter, films(age)[name].lies)
            seen = {}
            for what, (font, shutter, film_of) in lines.items():
                # In the middle of a tenth, every timer on time: two lanes, and both show its picture. Each timer up to a tenth late, at any moment: that one or the one
                # before, never none.
                before, right = (found[font.name].lines[film_of[at % len(film_of)]] for at in (moment - 1 - origin, moment - origin))
                now = player.seen(font, shutter, row, origin, moment + 0.5)
                late = [player.seen(font, shutter, row, origin, moment + choose.random(), choose.random) for _ in range(3)]
                if now != [right, right] or not all(one and {*one} <= {before, right} for one in late):
                    said.append(f"{name} at {tenth}: the lanes show nothing, or something else")
                seen[what] = now
            picture = player.picture([(age, name, line, 0) for line in seen["his"]], seen.get("ground", []))
            page = score.read(age, name)
            theirs = player.stage.picture(page.places[tenth], page.speeds[tenth], [(age, page.shots[tenth], 0)])
            made.append(Moment(f"{age}.{name}", tenth, scene, apart(theirs, picture), (theirs, picture)))
            keep(made)
    return said + far(made), made


def compare_change(bake: Bake, change: Change, scene: tuple[str, str, str], count: int = 6) -> list[Moment]:
    """The same for `count` tenths of a change of the person, from the first to the last."""
    player, made = Player(bake, change.comes, *scene), []
    for n, there, tenth in (change.told[round(k * (len(change.told) - 1) / (count - 1))] for k in range(count)):
        people = [(one.age, one.channel, bake.font(bake.ages[one.age]["channels"][one.channel]["font"]).read(one.text(bake)), one.x) for one in there]
        picture = player.picture(people, [] if tenth is None else [player.ground.read(due(bake.ages[change.comes]["channels"]["arrive"], tenth))])
        theirs = player.stage.picture(change.made[n].place, change.made[n].speed, change.made[n].people)
        made.append(Moment(f"{change.goes}, then {change.comes},", n, scene, apart(theirs, picture), (theirs, picture)))
    return made


def _entry(row: dict, tenth: int, choose: random.Random) -> tuple[int, int]:
    """An entry in which the film is at `tenth`: when its first picture was due, and now (tenths since 1970). It is at least a second into the film, and may be hours old."""
    long = row["minutes"] * 600
    passed = tenth + long * choose.randrange(1 if tenth < 10 else 0, row["hours"] * HOUR // long - 1)
    now = 17_990_000_000 + choose.randrange(10_000_000)
    return now - passed, now


def sheet(seen: list[Moment]) -> Image.Image:
    """Moments under each other: the film lane's picture, the fonts', and what is between them, four times as strong."""
    def between(one: Image.Image, other: Image.Image) -> Image.Image:
        return ImageOps.invert(ImageChops.difference(one.convert("RGB"), other.convert("RGB")).point(lambda level: 4 * level))

    gap, rows = 12, [(*one.pictures, between(*one.pictures)) for one in seen]
    made = Image.new("RGB", (max(sum(one.width + gap for one in row) for row in rows), sum(row[0].height + gap for row in rows)), "white")
    top = 0
    for row in rows:
        left = 0
        for one in row:
            made.paste(one.convert("RGB"), (left, top))
            left += one.width + gap
        top += row[0].height + gap
    return made


# ---------------------------------------------------------------------------------------------------------------------------
# 5. Shutters and budgets

def shutters(bake: Bake) -> list[str]:
    """Full in every even second, whatever the hours are; and the one over what is seen once, full in its second and between its two hours. Shut, each is the speck that
    keeps a lane from being covered up whole (fonts.PIN), and no picture has anything there."""
    said, once = [], bake.table["once"]

    def shut(em: int, pin: tuple[int, int]) -> tuple[int, int, int, int]:
        return 0, em - pin[1], pin[0], em

    wide = {bake.table["shutter"]["font"]: None}
    wide |= {one["font"]: one["widthPx"] for age in bake.ages.values() for one in age.get("ground", {"shutters": ()})["shutters"]}
    for name, width in wide.items():
        font = bake.font(name)
        width = width or font.em
        for second in [*range(3600, 3 * 3600), *range(3 * 3600 + 7, 400 * 3600, 997)]:
            line = font.read(clock(second))
            (last, x), before = font.lay(line, width)[-1], line[:-1]
            is_blank = not set(before) & set(font.squares) and sum(font.widths[glyph] for glyph in before) <= 9 * font.em
            pin = fonts.GROUND_PIN if name.removesuffix("-Regular") in fonts.SHUTTERS else fonts.PIN
            if font.squares.get(last) != ((0, 0, width, font.em) if second % 2 == 0 else shut(font.em, pin)) or x or not is_blank:
                said.append(f"{name} is wrong at {clock(second)}")
                break
    font = bake.font(once["font"])
    near = {value + n for value in (once["second"], once["from"], once["until"]) for n in range(-4000, 4000)}
    for second in sorted(near | {*range(3600, once["until"] + 50 * 3600, 991)}):
        is_full = second == once["second"] or once["from"] <= second < once["until"]
        # (In hours far from any of its own it may show nothing at all.)
        is_near = any(at - 3600 <= second < at + 3600 for at in (once["second"], once["from"], once["until"]))
        box = font.squares.get(font.read(clock(second))[-1])
        if box != ((0, 0, font.em, font.em) if is_full else shut(font.em, fonts.PIN)) and (is_full or is_near or box):
            said.append(f"{font.name} is wrong at {clock(second)}")
            break
    for age in bake.ages.values():
        # (Over somebody who passes the shutter is as high as the picture and the pool of shadow together: so twice the speck.)
        said += [f"{name} has a picture where a shut shutter is open" for name in sorted({row["font"] for row in age["channels"].values()})
                 if clear_of_the_corner(bake.font(name)) < 2 * fonts.PIN[0] / 1000 * bake.font(name).em]
        said += [f"{name} has ground where a shut shutter is open" for name in age.get("ground", {"fonts": {}})["fonts"].values()
                 if clear_of_the_top(bake.font(name)) < fonts.GROUND_PIN[1]]
    return said


def clear_of_the_corner(font: Font) -> float:
    """How large a square in the upper left corner of the tile is empty in every one of a font's pictures, in its units."""
    def one(glyph: int, picture: letters.Picture) -> float:
        drawn = np.asarray(font.image(glyph))[..., 3] > 0
        ys, xs = np.nonzero(drawn)
        return float(np.maximum(picture.x + xs * picture.width / drawn.shape[1], picture.y + ys * picture.height / drawn.shape[0]).min()) if len(xs) else font.em

    return min(one(glyph, picture) for glyph, picture in font.pictures.items())


def clear_of_the_top(font: Font) -> float:
    """How many rows at the upper edge are empty in every one of a font's pictures, in its units."""
    def one(glyph: int, picture: letters.Picture) -> float:
        drawn = np.flatnonzero((np.asarray(font.image(glyph))[..., 3] > 0).any(axis=1))
        return float(picture.y + drawn[0] * picture.height / font.image(glyph).height) if len(drawn) else font.em

    return min(one(glyph, picture) for glyph, picture in font.pictures.items())


def budgets(bake: Bake) -> tuple[list[str], list[str]]:
    """Section 6: what is too much, and the numbers in words."""
    sizes = {one.name: one.stat().st_size for one in bake.folder.glob("*.ttf")}
    named, layers, weights = {bake.table["shutter"]["file"], bake.table["once"]["file"]}, dict.fromkeys(LAYERS, (0.0, "")), dict.fromkeys(LAYERS, (0, ""))
    for who, age in bake.ages.items():
        named |= {row["file"] for row in age["channels"].values()} | {row["file"] for row in age.get("ground", {"shutters": ()})["shutters"]} | {*grounds(age)}
        for name, row in age["channels"].items():
            for n, family in enumerate(LAYERS) if name not in pictures.ALONE else ():
                # An entry plays from his channel's font, and where the ground goes from the ground's in one light; and it has the shutters'.
                size, mine = film_layers(row), {bake.table["shutter"]["file"], row["file"], *heaviest(grounds(age), sizes)}
                if row["moves"]:
                    size += ground_layers(bake, age, n, age["ground"]["scale"])
                    mine.add(age["ground"]["shutters"][n]["file"])
                layers[family] = max(layers[family], (size, f"{who}.{name}"))
                weights[family] = max(weights[family], (sum(map(sizes.get, mine)), f"{who}.{name}"))
    largest = max(sizes, key=sizes.get)
    said = [f"{family}: {size / 1e6:.1f} MB of layers in {where}" for family, (size, where) in layers.items() if size > LAYERS[family]]
    if sum(sizes.values()) > WHOLE or len(sizes) > FILES or sizes[largest] >= FILE:
        said.append("the fonts are too many or too heavy")
    if named != set(sizes):
        said.append(f"the table names other fonts than there are: {', '.join(sorted(named ^ set(sizes)))}")
    lines = [f"{len(sizes)} fonts, {sum(sizes.values()) / 1e6:.2f} MB, the largest {largest} {sizes[largest] / 1e6:.2f} MB",
             *(f"{family}: an entry has layers of {layers[family][0] / 1e6:.1f} MB at the most ({layers[family][1]}) and plays from fonts of {weights[family][0] / 1e6:.2f} MB "
               f"at the most ({weights[family][1]})" for family in LAYERS)]
    for goes, comes in ((one, other) for one in bake.ages for other in bake.ages if one != other and {"passage"} <= {*bake.ages[one]} & {*bake.ages[other]}):
        timers, size, mine = passing(bake, goes, comes, sizes)
        lines.append(f"{goes} goes, {comes} comes: {timers} timers, {size / 1e6:.1f} MB of layers on the medium widget, out of fonts of "
                     f"{sum(map(sizes.get, mine)) / 1e6:.2f} MB")
        if timers > PASSING[0] or size > PASSING[1]:
            said.append(f"{goes} goes, {comes} comes: too much for an entry")
    return said, lines


def film_layers(row: dict) -> int:
    """The layers of a film's sixty texts (bytes)."""
    return pictures.TEXTS * 4 * row["widthPx"] * row["heightPx"]


def ground_layers(bake: Bake, age: dict, family: int, scale: float) -> float:
    """Those of the ground's, drawn with `scale` pixels a point."""
    ground = age["ground"]
    return pictures.TEXTS * 4 * ground["heightPx"] * ground["shutters"][family]["widthPx"] * (scale / bake.table["scale"]) ** 2


def grounds(age: dict) -> list[str]:
    return [f"{name}.ttf" for name in age["ground"]["fonts"].values()] if "ground" in age else []


def heaviest(files: list[str], sizes: dict[str, int]) -> list[str]:
    return [max(files, key=sizes.get)] if files else []


def passing(bake: Bake, goes: str, comes: str, sizes: dict[str, int]) -> tuple[int, float, set[str]]:
    """An entry in which one goes, or stays behind, and another one comes, on the medium widget (sections 3.5 and 6): its timers, its layers and its fonts."""
    there, here = bake.ages[goes], bake.ages[comes]
    timers, size = 0, 0.0
    files = {bake.table["once"]["file"], *(age["channels"]["frames"]["file"] for age in (there, here)), *heaviest(grounds(here), sizes)}
    if is_ahead := score.AGES.index(goes) < score.AGES.index(comes):
        lists = [(there, there["passage"]["walkOut"]), (here, here["passage"]["walkIn"])]
    else:
        lists, film_of = [(there, there["passage"]["behind"][comes]), (here, here["passage"]["comeUp"])], here["channels"]["arrive"]
        timers, size = 2 * pictures.TEXTS, film_layers(film_of) + ground_layers(bake, here, 1, 1.5)
        files |= {film_of["file"], bake.table["shutter"]["file"], here["ground"]["shutters"][1]["file"]}
    for age, row in lists:
        tile = age["channels"]["frames"]
        left, right = tile["tops"]["from"], tile["tops"]["from"] + tile["tops"]["column"] * len(tile["tops"]["heights"])
        texts = 3 * sum(x + right > -STANDS * WIDE and x + left < (1 - STANDS) * WIDE for x in row["x"])
        timers, size = timers + texts, size + texts * 4 * tile["widthPx"] * tile["heightPx"] * (2 / bake.table["scale"]) ** 2
    return timers + is_ahead, size, files                            # (One timer more: his shadow comes as he does.)


# ---------------------------------------------------------------------------------------------------------------------------

def check_age(folder: Path, age: str, count: int, shows: Path | None) -> tuple[list[str], str, list[Moment]]:
    """All that is to be proved of an age: what is wrong, the numbers in a line, and the moments seen. Into `shows` go the changes of the person in which this one
    comes."""
    bake, seen, error, air = Bake(folder), [], 0.0, 0.0
    said, found = texts(bake, age)
    if not said:                                                     # (Otherwise no letter stands for anything.)
        said, error = pictures_of(bake, age, found)
        wrong, air = room(bake, age, found)
        said += touched(bake, age) + wrong
        if "ground" in bake.ages[age]:
            said += strips_of(bake, age, found) + numbers(bake, age)
            wrong, seen = compare(bake, age, found, count)
            said += wrong
        for n, change in enumerate(changes(bake, age)):
            said += steps(change)
            if "ground" in bake.ages[age]:
                scenes = sorted(lit(bake, age), key=lambda scene: scene[0] != "systemMedium")
                made = compare_change(bake, change, scenes[n % len(scenes)])
                said, seen = said + far(made), seen + made
                if shows:
                    sheet(made).save(shows / f"{change.goes}-{change.comes}.png")
        keep(seen)
    each = {id(one): one for one in found.values()}.values()
    return [f"{age}: {one}" for one in said], (
        f"{age}: {sum(one.texts for one in each):,} texts, {sum(one.wrong for one in each)} wrong; {sum(len(one.lines) for one in each):,} pictures and places of the ground; "
        f"colours {error:.1f} levels off at the most; {air:.0f} points of air between him and the sky's piece"), seen


def check(folder: Path, count: int, shows: Path | None = None, jobs: int = 1) -> list[str]:
    """Every proof; what is wrong, in words. The numbers are printed."""
    bake = Bake(folder)
    said, lines = budgets(bake)
    print(*lines, sep="\n", flush=True)
    said, seen = said + shutters(bake), []
    if shows:
        shows.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(jobs) as pool:
        for wrong, line, moments in pool.map(check_age, *zip(*((folder, age, count // len(bake.ages), shows) for age in bake.ages))):
            print(line, flush=True)
            said, seen = said + wrong, seen + moments
    seen.sort(key=lambda one: -one.apart)
    if seen:
        print(f"{len(seen)} moments: in the worst one, {seen[0]}, a square of {SQUARE} px is {seen[0].apart:.1f} levels off, "
              f"in the middle one {seen[len(seen) // 2].apart:.1f}")
    if shows:
        for n in range(0, min(KEPT, len(seen)), 3):
            sheet(seen[n:n + 3]).save(shows / f"worst-{n // 3 + 1}.png")
        (shows / "moments.txt").write_text("".join(f"{one.apart:5.1f}  {one}\n" for one in seen), encoding="utf-8")
    return said


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("out", type=Path)
    parser.add_argument("--moments", type=int, default=300)
    parser.add_argument("--pictures", type=Path)
    parser.add_argument("--jobs", type=int, default=2, help="how many ages at once")
    args = parser.parse_args(argv)
    if ground_bake.Shaper.library() is None:
        parser.error("this machine has no HarfBuzz to read the fonts with")
    said = check(args.out, args.moments, args.pictures, args.jobs)
    print("\n".join(said) or "all is as it should be")
    return 1 if said else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
