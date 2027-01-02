"""Fonts whose letters are pictures and which read a whole timer: "412:07:38" is one picture (docs/plans/2027-01-01-widget-film.md, 3.1 and 5). A module;
fonts.py fills them and phone.py reads them back.

**How a text becomes a picture**: by ligatures alone, the one rule of fonts that a phone has shown to work here, in five steps one after the other. Each
takes what the one before has made and the next digit:

    4 1 2 :   >  the lane that has this hour            (100 to 999, so that no minute is ever taken for an hour)
    lane 0    >  the lane in these ten minutes
    that 7 :  >  the lane at this minute of its film
    that 3    >  the lane in these ten seconds
    that 8    >  the picture

What reads the same from some digit on is the same glyph (`Reader`): two lanes in a rest, a walk that goes round, a film of ten minutes in its second round.
So a film costs about half the bytes it would with a rule for every second.

**The ground** needs several pictures side by side, a place of its strip: one step more puts them in the last glyph's stead (`spread`, a multiple
substitution at the very end). That one is new to the phone.

**A line** is one em high and the picture is its end. Everything before it is blank; what no rule has taken is a digit or a colon, `blank` wide.
"""
from __future__ import annotations

import base64
import os
import sys
from dataclasses import dataclass, field
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "widget-bake"))
import drawn_bake as db  # noqa: E402  (sets SOURCE_DATE_EPOCH before fontTools reads it: the same fonts from every run)

from fontTools.fontBuilder import FontBuilder  # noqa: E402
from fontTools.otlLib.builder import buildLigatureSubstSubtable, buildMultipleSubstSubtable  # noqa: E402
from fontTools.pens.ttGlyphPen import TTGlyphPen  # noqa: E402
from fontTools.ttLib import newTable  # noqa: E402
from fontTools.ttLib.tables import otTables as ot  # noqa: E402
from fontTools.ttLib.tables.S_V_G_ import table_S_V_G_  # noqa: E402

DIGITS = db.DIGIT_NAMES
#: A subtable's offsets have 16 bits: a new one begins before this many bytes.
ROOM = 60_000

Rule = tuple[tuple[str, ...], str]


@dataclass(frozen=True)
class Picture:
    """What a glyph shows: a PNG, and where it lies in the glyph's line, in units from its left end and from the line's upper edge."""
    png: bytes
    x: float
    y: float
    width: float
    height: float


@dataclass
class Reader:
    """The five steps of ligatures for some lanes, and the glyphs they go through."""
    steps: list[list[Rule]] = field(default_factory=lambda: [[] for _ in range(5)])
    glyphs: list[str] = field(default_factory=list)
    _rows: dict[tuple, str] = field(default_factory=dict)

    def add(self, hours: range, shows: list[str]) -> None:
        """A lane: in each of its hours it shows these 3,600 glyphs, one a second."""
        tens = [self._row(4, shows[at:at + 10]) for at in range(0, 3600, 10)]
        minutes = [self._row(3, tens[at:at + 6]) for at in range(0, 360, 6)]
        ten_minutes = [self._row(2, minutes[at:at + 10], "colon") for at in range(0, 60, 10)]
        lane = self._row(1, ten_minutes)
        self.steps[0] += [((*(DIGITS[int(digit)] for digit in str(hour)), "colon"), lane) for hour in hours]

    def _row(self, step: int, row: list[str], *after: str) -> str:
        """The glyph that the next digit (and `after`) turns into one of `row`. Equal rows are one glyph."""
        key = (step, *row)
        if key not in self._rows:
            glyph = self._rows[key] = f"row{len(self._rows)}"
            self.glyphs.append(glyph)
            self.steps[step] += [((glyph, DIGITS[digit], *after), to) for digit, to in enumerate(row)]
        return self._rows[key]


def weight(rules: list[Rule]) -> dict[str, int]:
    """The bytes some ligatures take in a font, by the glyph they begin with."""
    found: dict[str, int] = {}
    for glyphs, _ in rules:
        found[glyphs[0]] = found.get(glyphs[0], 8) + 4 + 2 * len(glyphs)
    return found


def last_pair(shows: dict[int, str]) -> tuple[list[list[Rule]], list[str]]:
    """Two steps that read nothing but the seconds, whatever the hours: a pair before a colon is blank, and what pair is left shows `shows`. And the
    glyph they go through."""
    pairs = {value: (DIGITS[value // 10], DIGITS[value % 10]) for value in range(100)}
    return [[((*pair, "colon"), ".passed") for pair in pairs.values()], [(pairs[value], glyph) for value, glyph in shows.items()]], [".passed"]


def build(path: Path, em: int, blank: int, widths: dict[str, int], steps: list[list[Rule]], through: list[str], pictures: dict[str, Picture] | None = None,
          squares: dict[str, tuple[int, int]] | None = None, spread: dict[str, list[str]] | None = None, characters: dict[str, str] | None = None) -> int:
    """Writes a font and returns its bytes. Its name is the file's. `em`: the units in the line's height; `widths`: the glyphs that end a line, with their
    widths, in their order; `through`: those the steps go through; `pictures`, and `squares`, so wide and so high from the upper left corner on: what of them is seen; `spread`: the
    glyphs that stand for several; `characters`: what a character shows by itself."""
    order = [*db.BASE_GLYPHS, *through, *(spread or ()), *widths]
    builder = FontBuilder(em, isTTF=True)
    builder.setupGlyphOrder(order)
    shown = {0x20: "space", 0xA0: "space", 0x3A: "colon", **{0x30 + n: name for n, name in enumerate(DIGITS)}}
    builder.setupCharacterMap(shown | {ord(character): glyph for character, glyph in (characters or {}).items()})
    builder.setupGlyf({name: _outline(*squares[name], em) if squares and name in squares else TTGlyphPen(None).glyph() for name in order})
    builder.setupHorizontalMetrics({name: (widths.get(name, blank), 0) for name in order})
    builder.setupHorizontalHeader(ascent=em, descent=0, lineGap=0)
    name = path.name.removesuffix("-Regular.ttf")
    builder.setupNameTable({"familyName": name, "styleName": "Regular", "psName": f"{name}-Regular", "fullName": f"{name} Regular", "version": "1.0"})
    builder.setupOS2(sTypoAscender=em, sTypoDescender=0, sTypoLineGap=0, usWinAscent=em, usWinDescent=0)
    builder.setupPost(keepGlyphNames=False, isFixedPitch=int({*widths.values()} == {blank}))
    _substitute(builder.font, steps, spread or {})
    if pictures:
        table = builder.font["SVG "] = table_S_V_G_()
        table.docList = [(_document(number, widths[name], em, pictures[name]), number, number) for number, name in enumerate(order) if name in pictures]
    builder.save(path)
    return os.path.getsize(path)


def _outline(width: int, height: int, em: int):
    pen = TTGlyphPen(None)
    pen.moveTo((0, em - height))
    for corner in ((width, em - height), (width, em), (0, em)):
        pen.lineTo(corner)
    pen.closePath()
    return pen.glyph()


def _document(glyph: int, width: int, em: int, picture: Picture) -> str:
    """A glyph's picture, in the words that the phone has shown to work (drawn_bake.build_sequence_font): a PNG in an SVG document, lifted by an em,
    because there y goes down from the base line."""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="{width}" height="{em}" id="glyph{glyph}">'
            f'<g transform="translate(0 -{em})"><image x="{picture.x:g}" y="{picture.y:g}" width="{picture.width:g}" height="{picture.height:g}" '
            f'xlink:href="data:image/png;base64,{base64.b64encode(picture.png).decode("ascii")}"/></g></svg>')


# ---------------------------------------------------------------------------------------------------------------------------
# The table of the rules

def _substitute(font, steps: list[list[Rule]], spread: dict[str, list[str]]) -> None:
    """The font's rules, one lookup a step, all in `liga`, which is always on. Made of fontTools' own objects: written as a feature's text the same rules
    take minutes."""
    numbers = font.getReverseGlyphMap()
    lookups = []
    for rules in steps:
        sets: dict[str, dict] = {}
        for glyphs, to in rules:
            sets.setdefault(glyphs[0], {})[glyphs] = to
        lookups.append(_lookup(4, [buildLigatureSubstSubtable({rule: to for head in part for rule, to in sets[head].items()})
                                   for part in _parts(sorted(sets, key=numbers.__getitem__), weight(rules))]))
    if spread:
        lookups.append(_lookup(2, [buildMultipleSubstSubtable({glyph: spread[glyph] for glyph in part})
                                   for part in _parts(sorted(spread, key=numbers.__getitem__), {glyph: 6 + 2 * len(to) for glyph, to in spread.items()})]))
    table = ot.GSUB()
    table.Version = 0x00010000
    table.ScriptList, table.FeatureList, table.LookupList = ot.ScriptList(), ot.FeatureList(), ot.LookupList()
    table.ScriptList.ScriptRecord = [_script(tag) for tag in ("DFLT", "latn")]
    feature = ot.FeatureRecord()
    feature.FeatureTag, feature.Feature = "liga", ot.Feature()
    feature.Feature.FeatureParams, feature.Feature.LookupListIndex = None, list(range(len(lookups)))
    table.FeatureList.FeatureRecord = [feature]
    table.LookupList.Lookup = lookups
    font["GSUB"] = newTable("GSUB")
    font["GSUB"].table = table


def _parts(glyphs: list[str], weights: dict[str, int]) -> list[list[str]]:
    """The glyphs in parts of at most `ROOM` bytes of rules."""
    parts, room = [], 0
    for glyph in glyphs:
        if weights[glyph] > room:
            parts.append([])
            room = ROOM
        parts[-1].append(glyph)
        room -= weights[glyph]
    return parts


def _lookup(kind: int, subtables: list) -> ot.Lookup:
    """A lookup whose subtables lie behind 32-bit offsets, wherever they come in the file."""
    lookup = ot.Lookup()
    lookup.LookupType, lookup.LookupFlag, lookup.SubTable = 7, 0, []
    for subtable in subtables:
        far = ot.ExtensionSubst()
        far.Format, far.ExtensionLookupType, far.ExtSubTable = 1, kind, subtable
        lookup.SubTable.append(far)
    return lookup


def _script(tag: str) -> ot.ScriptRecord:
    record = ot.ScriptRecord()
    record.ScriptTag, record.Script = tag, ot.Script()
    language = record.Script.DefaultLangSys = ot.DefaultLangSys()
    language.LookupOrder, language.ReqFeatureIndex, language.FeatureIndex = None, 0xFFFF, [0]
    record.Script.LangSysRecord = []
    return record
