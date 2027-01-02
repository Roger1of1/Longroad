#!/usr/bin/env python3
"""What a recording of the Home Screen says of the drawn widget's film (2 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, section 8;
docs/handoffs/widget-film-engine.md, "What the simulator's check looks at").

Forty screenshots a minute say that somebody moves. Whether they ever stand still for three tenths of a second out walking, whether the road goes back under
their steps, whether one sees an entry of the timeline take over from another, only a movie says. record.py makes it, read-recording.swift brings each
widget's different pictures down to one pixel a point, and this tool holds them to what ought to be there: the widget logs every entry it gives the system
(`DrawnFilmEntry.lines`: whose film, and since when it runs), the film's table says at which tenth somebody walks, rests or acts, so every tenth of a second
is known.

The movie's clock is not the Mac's to a tenth: simctl says when it begins, and the rest is found by sliding one over the other until the picture changes where
somebody walks and is still where they rest (`fit`).

What is judged (HOLD says which of it fails the check; the rest is said in the same words and fails nothing):
- WALKS: out walking the picture changes at every tenth. It stood still where it did not for more than STOOD tenths while the other widget went on; where
  nothing on the screen did, the Mac held its breath, which is said and no fault of the widget's. One or two short ones are said, more or longer are a fault.
- GROUND: between two pictures two tenths apart the strip has gone back as far as the table says (`shift`), to within a third.
- ENTRIES: in a rest, half a second before an entry changes and half a second after it, the picture is the same, and nothing flickers in between.
- DIGITS: a timer without its font would write its hours and minutes, large and black. No picture of the film has black in it.
- PEOPLE: one leaves and another comes, for each pair, and the heaviest in the medium size. Held against the road without anybody: never an empty road,
  never more than the two of them (every step of theirs is a picture under shutters of its own; were those not obeyed all would stand there at once), and
  nobody stands still on the way. Where the ground rests, the soft shadow goes with each of them.
- LETTERS, said and not judged: whether a picture is drawn in a letter whose colour is clear.
- RATES, said and not judged: how many different pictures a second each of the self-changing texts of the widget's `TextRates` shows (the pick `try.rates`).
How long the picture stands after a touch is said too: that is the system's.

    recording.py scenes TABLE FONTS                  what the UI test is to film (`LONGROAD_WIDGET_SCENES`)
    recording.py quiet TABLE                         for how many seconds the second touch is answered
    recording.py arguments RUN TABLE READ            what read-recording is asked for: READS, a word a line, the movie's name first
    recording.py judge RUN TABLE                     the lines of the report, and RUN/recording.json, recording-changes.png, recording-medium.png and
                                                     recording-entries.png; exit 3 on a fault that holds (HOLD), 0 without one, also where there
                                                     was nothing to judge
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from bisect import bisect_left, bisect_right
from pathlib import Path
from typing import NamedTuple

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from analyze import write_png  # noqa: E402

KINDS = "com.longroad.app.widget."
#: The tags of tools/widget-sim-check.sh, and the medium one its third UI test places, by the names the widgets' log has.
WIDGETS = {"prototype": KINDS + "drawn-prototype.small", "touch-test": KINDS + "words-test.small", "medium": KINDS + "drawn-prototype.medium"}
READS = ("minute", "touches", "scenes-small", "scenes-medium")
AGES = ("child", "middle", "old")
#: The pair with the most memory to draw (the plan, section 6), for the medium size.
HEAVIEST = "old.middle"

#: The faults that fail the check, and so keep the package on the Mac until a mend is pushed. The others are said and hold nothing, because the limits below
#: were guessed on Linux: when they were written this tool had never read a real movie. Three short stops in a minute may be a busy Mac; a sky that gets
#: darker between the picture of the empty road and the change of the person may look like a third one; a movie may have lost pictures. Nobody should wait an
#: hour for that. These two cannot be mistaken. After the first real run, its sheets looked at, this is to be tightened (the lead, 2 January 2027).
HOLD = ("digits", "stands")

SLIDES = 20.0           # the movie's clock is off by at most this (tenths of a second)
STOOD = 3.5             # longer than this without another picture, and somebody out walking stood still: three tenths and a picture of the screen
LONG = 10.0             # one stand of a second is a fault by itself
STANDS_STILL = 30.0     # one of three seconds in the minute's movie is not a stop but somebody who does not walk ("stands", which holds)
FEW = 2                 # so many shorter ones are said only: a simulator is no phone
GROUND = (0.67, 1.33)   # of the way the table says
ROUND = 4.5             # so many tenths before and after an entry's change nothing may be seen; the engine keeps 7 (`Rest.open`)
STRONG = 24             # a point of another colour (of 255) ...
SEEN = 0.003            # ... and a picture somebody would see change, as a share of its points
BLACK = 16              # every colour of a point at most this: no picture of the film has such a point, day or night
DIGITS = 60             # so many of them are ink: a digit in the place of a picture is a hundred points high
CORNER = 24             # points at a widget's corners that are the wallpaper's
STANDS = 0.78           # the rows above this share of the height show people over things that never move, on a level road
EMPTY = 0.35            # fewer points than this share of the smaller one standing there: nobody is there
CROWD = 2.0             # more than this share of both together: more than two are
SHADE = 0.45            # less than this share of the dark under one who stands: their shadows are not there
#: The lines of `TextRates` (Widget/DrawnFigure/TextRates.swift), from the top, and how many of a line's points another picture of it has at the least.
RATES = ("stopwatch in hundredths", "stopwatch in thirtieths", "stopwatch in tenths", "duration in hundredths", "stopwatch in squares", "duration in squares",
         "ten timers in squares", "a timer in squares")
CHANGED = 3
# What the engine has too (tests/test_names.py holds them together):
RESTS, QUIET = 8, 7     # the entry of a change begins and ends with a rest so long (`DrawnFilmChange.Crossing.rests`, `DrawnFilm.Part.quiet`)
LEAD, AFTER = 12.0, 4.0  # seconds from a tester's pick to the change (`DrawnFilmLife.playsAfter`), and the day's page after it


# ---- What ought to be there ------------------------------------------------------------------------------------------------

class Entry(NamedTuple):
    """One entry of a timeline, as the widget logged it; every time in tenths of a second since 1970."""
    at: int
    same: bool              # the picture round them is the one before's
    age: str
    shows: str              # film, still, change, nobody
    words: tuple[str, ...]


class Span(NamedTuple):
    start: int
    end: int
    kind: str               # walk, way, act, rest, people (one goes, another comes), still, nobody, unsure
    road: float             # pixels of the film that the ground goes back in a tenth
    entry: Entry


LINE = re.compile(r"\] entry (?P<widget>\S+) (?P<index>\d+) (?P<at>\d+) (?P<same>same|other) (?P<age>\w+) (?P<shows>film|still|change|nobody) (?P<words>.*)$")


def timelines(log: str) -> dict[str, list[list[Entry]]]:
    """Every timeline each widget gave the system, from its log."""
    found: dict[str, list[list[Entry]]] = {}
    for line in log.splitlines():
        match = LINE.search(line.rstrip())
        if not match:
            continue
        given = found.setdefault(match["widget"], [])
        if match["index"] == "0" or not given:
            given.append([])
        given[-1].append(Entry(int(match["at"]), match["same"] == "same", match["age"], match["shows"], tuple(match["words"].split())))
    return found


class Table:
    """The film's table (Widget/DrawnFigure/drawn-film.json)."""

    def __init__(self, table: dict):
        self.ages: dict = table["ages"]

    def channel(self, age: str, name: str) -> dict:
        return self.ages[age]["channels"][name]

    def part(self, age: str, name: str, tenth: int) -> tuple[dict, int]:
        """The part of a film in which its `tenth` lies, and how far into it."""
        channel = self.channel(age, name)
        at = tenth % (channel["minutes"] * 600)
        part = channel["parts"][bisect_right([one["at"] for one in channel["parts"]], at) - 1]
        return part, at - part["at"]

    def spans(self, entry: Entry, until: int) -> list[Span]:
        """What an entry shows, part by part."""
        if entry.shows == "change":
            first, last = int(entry.words[1]) + RESTS, until - QUIET
            return [span for span in (Span(entry.at, first, "rest", 0, entry), Span(max(first, entry.at), last, "people", 0, entry),
                                      Span(max(last, entry.at), until, "rest", 0, entry)) if span.start < span.end]
        if entry.shows != "film":
            return [Span(entry.at, until, entry.shows, 0, entry)]
        made, at, (name, origin) = [], entry.at, (entry.words[0], int(entry.words[1]))
        while at < until:
            part, into = self.part(entry.age, name, at - origin)
            end = min(at + part["for"] - into, until)
            made.append(Span(at, end, part["is"], part.get("road", 0) / part["for"], entry))
            at = end
        return made

    def of(self, given: list[list[Entry]], start: float, end: float) -> list[Span]:
        """What a widget that gave these timelines ought to show from `start` to `end`. A new timeline is on the screen a moment after it is made; where it
        is not the same film that goes on, nothing is said of its first two seconds."""
        made: list[Span] = []
        for number, entries in enumerate(given):
            until = given[number + 1][0].at if number + 1 < len(given) else int(end) + 1
            for entry, after in zip(entries, [*entries[1:], None]):
                last = min(after.at if after else until, until)
                if last <= start or entry.at >= end or last <= entry.at:
                    continue
                goes_on = number == 0 or entry is not entries[0] or (made and made[-1].entry.words == entry.words and made[-1].entry.age == entry.age)
                if not goes_on:
                    sure = min(entry.at + 20, last)
                    made.append(Span(entry.at, sure, "unsure", 0, entry))
                    entry = entry._replace(at=sure)
                made += self.spans(entry, last) if entry.at < last else []
        return [span for span in made if span.end > start and span.start < end]


# ---- What was there --------------------------------------------------------------------------------------------------------

class Raw:
    """The pictures read-recording wrote, one after another in a file."""

    def __init__(self, path: Path, size: int):
        self.path, self.size = path, size

    def __getitem__(self, index: int) -> bytes:
        with self.path.open("rb") as file:
            file.seek(index * self.size)
            return file.read(self.size)


class Clip:
    """A widget's different pictures in a recording: when each came (tenths of a second since 1970, by the movie's clock) and its bytes; `end`: when the
    movie's last picture came, until when the last of these stood."""

    def __init__(self, times: list[float], pictures, wide: int, high: int, end: float):
        self.times, self.pictures, self.wide, self.high, self.end = times, pictures, wide, high, end

    def set_clock(self, off: float) -> None:
        self.times, self.end = [time + off for time in self.times], self.end + off

    def at(self, moment: float) -> int | None:
        """The number of the picture on the screen at `moment`."""
        return bisect_right(self.times, moment) - 1 if self.times and moment >= self.times[0] else None

    def between(self, first: float, last: float) -> list[int]:
        return list(range(bisect_right(self.times, first), bisect_left(self.times, last)))


def green(picture: bytes) -> bytes:
    """One colour of a picture tells it from another, in a third of the time."""
    return picture[1::3]


def differs(one: bytes, other: bytes, over: int = STRONG) -> int:
    """How many points of two pictures are of another colour."""
    a, b = green(one), green(other)
    return sum(1 for x, y in zip(a, b) if x - y > over or y - x > over) if a != b else 0


def fit(clip: Clip, spans: list[Span], windows: list[tuple[float, float]], step: float = 0.25) -> tuple[float, float]:
    """What to add to the movie's clock, and how far it could be off either way, in tenths: where the picture changes at every tenth of a walk and at none of a
    rest. (On a way or in an act two drawings can be the same; where somebody gets up or sits down few are.)"""
    wanted = [(tenth, 1.0 if span.kind == "walk" else 0.4) for span in spans if span.kind in ("walk", "way", "people") for tenth in range(span.start, span.end)]
    rests = [(span.start + 1.5, span.end - 0.3) for span in spans if span.kind == "rest" and span.end - span.start > 2]
    times = clip.times
    firsts = {min((time for time in times if first <= time <= last), default=None) for first, last in windows}
    times = [time for time in times if time not in firsts]                  # (A window's first picture is there whether it is another one or not.)

    def cost(off: float) -> float:
        missed = 0.0
        for tenth, weight in wanted:
            due = tenth - off
            if any(first + 1.5 < due < last - 1.5 for first, last in windows):
                near = bisect_left(times, due - 0.3)
                if near == len(times) or times[near] >= due + 1.3:
                    missed += weight
        return missed + sum(bisect_left(times, end - off) - bisect_right(times, start - off) for start, end in rests if end > start)

    count = int(SLIDES / step)
    costs = [cost(number * step) for number in range(-count, count + 1)]
    best = min(costs)
    runs, first = [], None
    for index, value in enumerate([*costs, best + 9]):
        if value <= best + 0.5:
            first = index if first is None else first
        elif first is not None:
            runs.append((first, index - 1))
            first = None
    start, end = max(runs, key=lambda run: (run[1] - run[0], -abs(run[0] + run[1] - 2 * count)))
    return ((start + end) / 2 - count) * step, (end - start) / 2 * step


# ---- The judgements --------------------------------------------------------------------------------------------------------

def stands(clip: Clip, spans: list[Span], others: list[float], kinds: tuple[str, ...] = ("walk",), longest: float = STOOD) -> dict:
    """Where the picture stood still though somebody was on their way: for how long each time (tenths), apart from those in which nothing else on the
    screen changed either."""
    alone, held = [], []
    joined: list[list[float]] = []
    for span in spans:
        if span.kind in kinds:
            if joined and joined[-1][1] == span.start:
                joined[-1][1] = span.end
            else:
                joined.append([span.start, span.end])
    for first, last in joined:
        for one, after in zip(clip.times, [*clip.times[1:], clip.end]):
            still = min(after, last) - max(one, first + 1)
            if still > longest:
                went_on = bisect_left(others, after) - bisect_right(others, one)
                (alone if went_on * 3 > after - one else held).append((round(still, 1), round(one, 1)))
    return {"alone": sorted(alone, reverse=True), "held": sorted(held, reverse=True)}


def shift(one: bytes, after: bytes, wide: int, high: int, reach: int) -> tuple[int, int, float]:
    """How far the ground before the person has gone back from one picture to the next, and down a road that goes up (points), and how much of what is
    different that explains. Only points that changed count: the strip's, for nothing else moves there."""
    a, b = green(one), green(after)
    left, right = int(wide * 0.55), int(wide * 0.97)
    points = [(row * wide + column) for row in range(int(high * 0.68), int(high * 0.97)) for column in range(left, right - reach)
              if abs(a[row * wide + column] - b[row * wide + column]) > 12]
    if len(points) < 40:
        return 0, 0, 0
    points = points[:: len(points) // 500 + 1]
    here = [b[point] for point in points]
    stood = sum(abs(a[point] - value) for point, value in zip(points, here))
    found = (stood, 0, 0)
    for back in range(1, reach + 1):
        for up in range(-1, back // 4 + 2):
            off = back - up * wide                  # where the point was: farther on along the road, and higher where the road goes up
            if points[0] + off < 0 or points[-1] + off >= len(a):
                continue
            left_over = sum(abs(a[point + off] - value) for point, value in zip(points, here))
            if left_over < found[0]:
                found = (left_over, back, up)
    return found[1], found[2], 1 - found[0] / stood


def ground(clip: Clip, spans: list[Span], apart: int = 2, most: int = 24) -> dict:
    """How far the ground goes back, as a share of what the table says: the middle of up to `most` pairs of pictures `apart` tenths from each other."""
    per_point = 510 / clip.high                     # pixels of the film for a point of the widget, whose picture is 170 points high (pxPerUnit)
    pairs = []
    for span in spans:
        if span.kind != "walk" or span.road <= 0:
            continue
        for tenth in range(span.start + 2, span.end - apart - 1, 3):
            one, after = clip.at(tenth + 0.5), clip.at(tenth + 0.5 + apart)
            if one is not None and after is not None and abs(clip.times[after] - clip.times[one] - apart) < 0.35:
                pairs.append((one, after, span.road * apart / per_point))
    pairs = pairs[:: len(pairs) // most + 1]
    shares = []
    for one, after, road in pairs:
        back, _, explains = shift(clip.pictures[one], clip.pictures[after], clip.wide, clip.high, int(road * 1.5) + 2)
        shares.append(back / road if explains > 0.3 else 0.0)
    shares.sort()
    return {"pairs": len(shares), "share": round(shares[len(shares) // 2], 2) if shares else None}


def entries(clip: Clip, spans: list[Span], windows: list[tuple[float, float]]) -> list[dict]:
    """Each change from one entry to the next in a rest, the picture round them the same: what is different half a second later, and what was seen in
    between."""
    found = []
    for before, after in zip(spans, spans[1:]):
        if before.entry == after.entry or not after.entry.same or before.kind != "rest" or after.kind != "rest" or before.end != after.start:
            continue
        at = after.start
        if before.entry.at > at - ROUND or not any(first < at - ROUND and at + ROUND < last for first, last in windows):
            continue
        shown, later = clip.at(at - ROUND), clip.at(at + ROUND)
        if shown is None or later is None:
            continue
        first = clip.pictures[shown]
        other = [differs(first, clip.pictures[number]) for number in range(shown + 1, later + 1)]
        found.append({"at": at, "from": " ".join(before.entry[2:4] + before.entry.words[:1]), "to": " ".join(after.entry[2:4] + after.entry.words[:1]),
                      "after": other[-1] if other else 0, "most": max(other, default=0), "pictures": len(other),
                      "faint": differs(first, clip.pictures[later], 12),
                      "seen": max(other, default=0) > SEEN * clip.wide * clip.high, "shown": shown})
    return found


def black(picture: bytes, wide: int, high: int) -> int:
    """The black points of a picture, its corners left out."""
    if min(green(picture)) > BLACK:
        return 0
    found = 0
    for row in range(high):
        inset = CORNER if row < CORNER or row >= high - CORNER else 0
        line = picture[(row * wide + inset) * 3:((row + 1) * wide - inset) * 3]
        found += sum(1 for red, one, blue in zip(line[0::3], line[1::3], line[2::3]) if red <= BLACK and one <= BLACK and blue <= BLACK)
    return found


def people(picture: bytes, road: bytes, wide: int, high: int) -> int:
    """How many points of somebody stand over the road without anybody, above the line they walk on."""
    rows = int(high * STANDS) * wide * 3
    return differs(picture[:rows], road[:rows])


def crossing(clip: Clip, spans: list[Span], road: bytes, others: list[float]) -> dict | None:
    """One goes and another comes, held against the road without anybody."""
    own = next((span for span in spans if span.kind == "people"), None)
    if own is None:
        return None
    before, after = clip.at(own.start - 2), clip.at(own.end + 3)
    if before is None or after is None:
        return None

    def count(number: int) -> int:
        return people(clip.pictures[number], road, clip.wide, clip.high)

    one, other = count(before), count(after)
    seen = {number: count(number) for number in range(before, after + 1)}
    least, most = min(seen.values()), max(seen.values())
    still = stands(clip, [own], others, ("people",), 5.0)
    return {"change": own.entry.words[0] + "." + own.entry.age, "seconds": round((own.end - own.start) / 10, 1), "pictures": len(seen), "before": one,
            "after": other, "least": least, "most": most, "empty": least < EMPTY * min(one, other), "crowd": most > CROWD * (one + other),
            "stood": [length for length, _ in still["alone"]], "held": [length for length, _ in still["held"]],
            "shades": shades(clip, road, list(seen)) if AGES.index(own.entry.age) > AGES.index(own.entry.words[0]) else None}


def shades(clip: Clip, road: bytes, numbers: list[int]) -> tuple[float, float]:
    """Where the ground rests while one goes ahead and another follows: how much of the road at their feet is darker than without them, in the middle one of
    these pictures as a share of what it is where the one or the other stands there, and in the one with the most as a share of both."""
    first, last = int(clip.high * 0.83) * clip.wide, int(clip.high * 0.89) * clip.wide
    bare = green(road)[first:last]
    dark = [sum(1 for one, light in zip(green(clip.pictures[number])[first:last], bare) if light - one > 6) for number in numbers]
    return round(sorted(dark)[len(dark) // 2] / max(min(dark[0], dark[-1]), 1), 2), round(max(dark) / max(dark[0] + dark[-1], 1), 2)


# ---- What is filmed ----------------------------------------------------------------------------------------------------------

def rates(clip: Clip, first: float, last: float) -> list[dict]:
    """For each line of `TextRates`, between two moments: how many different pictures a second it showed, and the longest time without another one (s)."""
    numbers, found = clip.between(first, last), []
    for line in range(len(RATES)):
        top, end = (clip.high * at // len(RATES) * clip.wide * 3 for at in (line, line + 1))
        changed = [clip.times[after] for one, after in zip(numbers, numbers[1:])
                   if differs(clip.pictures[one][top:end], clip.pictures[after][top:end]) >= CHANGED]
        edges = [first, *changed, last]
        found.append({"line": RATES[line], "a second": round(len(changed) / (last - first) * 10, 1),
                      "longest": round(max(b - a for a, b in zip(edges, edges[1:])) / 10, 2)})
    return found


def scenes(table: Table, fonts: Path) -> str:
    """What the UI test has the small widget show, one after another, and for how many seconds each; after the stroke the medium one. Everybody who goes for
    everybody who comes; the road without anybody, which they are held against; whoever is in the largest font, by three digits of hours; clear letters; and the texts that change by themselves."""
    def changes(pairs: list[tuple[str, str]]) -> list[str]:
        made = []
        for one, other in pairs:
            goes, comes = table.ages[one]["passage"], table.ages[other]["passage"]
            if AGES.index(other) > AGES.index(one):
                tenths = RESTS + QUIET + goes["walkOut"]["for"] + comes["walkIn"]["for"]
            else:
                tenths = RESTS + QUIET + comes["comeUp"]["for"] + comes["arrive"]["calm"] - comes["arrive"]["film"]
            made.append(f"{one}.{other}:{LEAD + tenths / 10 + AFTER:.0f}")
        return made

    there = [age for age in AGES if table.ages.get(age, {}).get("passage")]
    size = {(age, name): (fonts / channel["file"]).stat().st_size for age in there for name, channel in table.ages[age]["channels"].items()
            if name in ("walk", "walkTired", "seat", "seatTired", "sleep", "run") and (fonts / channel["file"]).is_file()}
    largest = [".".join(max(size, key=lambda one: size[one])) + ":8"] if size else []
    pairs = [(one, other) for one in there for other in there if one != other]
    heavy = [pair for pair in pairs if ".".join(pair) == HEAVIEST]
    small = ["off.people:6", *changes(pairs), *largest, "off.ink:8", "try.rates:8"]
    return " ".join([*small, *(["/", "off.people:6", *changes(heavy)] if heavy else [])])


def quiet(table: Table) -> int:
    """For how many seconds somebody old who was touched out walking is busy with it, and half a second of the day that follows."""
    rows = [row["calm"] - row["lead"] for row in table.ages["old"]["answers"] if row["from"] == "walk"]
    return round(max(rows, default=300) / 10) + 5


def steps(path: Path) -> list[list[str]]:
    """The lines a UI test logged, each as its words."""
    if not path.is_file():
        return []
    return [line.split("[widget-sim]", 1)[1].split() for line in path.read_text(errors="replace").splitlines() if "[widget-sim]" in line]


class Scene(NamedTuple):
    pick: str
    start: float            # when the Home Screen was there, and until when it was left alone (tenths of a second since 1970)
    end: float
    shown: bool


class Run:
    """A run's folder: what was recorded, what the widgets logged and what the UI tests did."""

    def __init__(self, folder: Path, table: Table):
        self.folder, self.table = folder, table
        log = folder / "widget-log.txt"
        self.given = timelines(log.read_text(errors="replace")) if log.is_file() else {}
        placed, filmed = steps(folder / "ui-test-steps.log"), steps(folder / "scenes.log")
        self.screen = next((words[1] for words in placed if words[0] == "SCREEN"), "402")
        #: Where the widgets are, and where once the medium one has taken its place among them (points).
        self.rects, self.later = ({words[1]: words[2:6] for words in lines if words[0] == "RECT" and len(words) == 6} for lines in (placed, filmed))
        self.touches = [(words[1], int(words[2]) / 100) for words in steps(folder / "touches.log") if words[0] == "TOUCH" and len(words) == 3]
        self.quiet = [(int(words[1]) / 100, int(words[2]) / 100) for words in steps(folder / "touches.log") if words[0] == "QUIET"]
        self.scenes: dict[str, list[Scene]] = {"prototype": [], "medium": []}
        for words in filmed:
            if words[0] == "SCENE" and words[1] in self.scenes:
                self.scenes[words[1]].append(Scene(words[2], int(words[3]) / 100, int(words[4]) / 100, words[5] == "ok"))

    def movie(self, read: str) -> tuple[Path, float] | None:
        """The movie a `read` is taken from, and when it began (tenths of a second since 1970); nil where there is none."""
        path = self.folder / f"recording-{read.split('-')[0]}.mov"
        said = path.with_name(path.name + ".json")
        return (path, json.loads(said.read_text())["started"] * 10) if path.is_file() and said.is_file() else None

    def changes(self, tag: str) -> list[tuple[Scene, Entry, int]]:
        """The scenes in which one goes and another comes: the entry, and when the day took over."""
        found = []
        for scene in self.scenes[tag]:
            for entries in self.given.get(WIDGETS[tag], []):
                for entry, after in zip(entries, entries[1:]):
                    if entry.shows == "change" and entry.words[0] + "." + entry.age == scene.pick and scene.start - 150 < entry.at < scene.end:
                        found.append((scene, entry, after.at))
        return found

    def windows(self, read: str) -> list[tuple[float, float]]:
        """What is kept of a movie (tenths of a second since 1970); none: all of it."""
        if read == "touches":
            return [(at - 30, at + 60) for _, at in self.touches] + [(at, until + 10) for _, until in self.quiet for _, at in self.touches[-1:]]
        if read == "minute":
            return []
        tag = "medium" if read.endswith("medium") else "prototype"
        still = [(scene.end - 50, scene.end) for scene in self.scenes[tag] if scene.pick.split(".")[1] not in AGES]
        return sorted([(entry.at - 25, until + 40) for _, entry, until in self.changes(tag)] + still)


def arguments(run: Run, read: str) -> list[str]:
    """What read-recording is asked for; nothing where there is nothing to read."""
    movie, windows = run.movie(read), run.windows(read)
    rects = run.later if read.endswith("medium") else run.rects
    own = {"minute": ["prototype", "touch-test"], "touches": ["touch-test"], "scenes-small": ["prototype"], "scenes-medium": ["medium"]}[read]
    if movie is None or not all(tag in rects for tag in own) or (read != "minute" and not windows):
        return []
    path, started = movie
    words = [str(path), str(run.folder / f"film-{read}"), run.screen]
    for tag in own:
        words += ["--rect", tag, *rects[tag]]
    for tag in ("prototype", "touch-test"):
        if tag not in own and tag in rects:
            words += ["--pulse", tag, *rects[tag]]
    for first, last in windows:
        words += ["--window", f"{max((first - started) / 10 - 1, 0):.2f}", f"{max((last - started) / 10 + 1, 0):.2f}"]
    return words


# ---- The report ------------------------------------------------------------------------------------------------------------

class Judge:
    """Holds what was read of a run's recordings to what ought to be there."""

    def __init__(self, run: Run):
        self.run = run
        self.found: dict = {"reads": {}, "entries": [], "changes": [], "notes": []}
        #: What is wrong, in words, and which of it fails the check.
        self.faults: list[str] = []
        self.holding: list[str] = []
        #: What the sheets show: a row of pictures, and how large they are.
        self.tiles: dict[str, list[tuple[int, int, list[bytes]]]] = {"entries": [], "changes": [], "medium": [], "rates": []}
        self.walked: list[str] = []
        self.black = 0
        self.looked = False

    def fault(self, kind: str, words: str) -> None:
        self.faults.append(words)
        if kind in HOLD:
            self.holding.append(words)

    def read(self, name: str) -> tuple[dict[str, Clip], dict[str, list[float]]] | None:
        """What was read of a movie: each widget's pictures, and when the others changed."""
        path, movie = self.run.folder / f"film-{name}.json", self.run.movie(name)
        if not path.is_file() or movie is None:
            return None
        told, clips, pulses = json.loads(path.read_text()), {}, {}
        for tag, rect in told["rects"].items():
            times = [movie[1] + time * 10 for time in rect["times"]]
            raw = self.run.folder / f"film-{name}-{tag}.rgb"
            if raw.is_file() and times:
                clips[tag] = Clip(times, Raw(raw, rect["w"] * rect["h"] * 3), rect["w"], rect["h"], movie[1] + told["frames"][-1] * 10)
            pulses[tag] = times
        frames = told["frames"]
        self.found["reads"][name] = {"pictures": len(frames), "longest": round(max((b - a for a, b in zip(frames, frames[1:])), default=0), 2)}
        return clips, pulses

    def timed(self, name: str, tag: str, clip: Clip, windows: list[tuple[float, float]]) -> tuple[list[Span], list[tuple[float, float]]]:
        """What a widget ought to show in a clip, whose clock is set by it in these windows (all of it where there are none)."""
        spans = self.run.table.of(self.run.given.get(WIDGETS[tag], []), clip.times[0] - SLIDES, clip.end + SLIDES)
        windows = [(first, last) for first, last in windows or [(clip.times[0], clip.end)] if first <= clip.end and last >= clip.times[0]]
        off, loose = fit(clip, spans, windows)
        clip.set_clock(off)
        self.found["reads"][name].setdefault("clock", {})[tag] = [round(off / 10, 2), round(loose / 10, 2)]
        return spans, [(first + off, last + off) for first, last in windows]

    def look(self, clip: Clip) -> None:
        """For black letters, in every picture."""
        self.looked = True
        self.black = max([self.black, *(black(clip.pictures[number], clip.wide, clip.high) for number in range(len(clip.times)))])

    def takes_over(self, where: str, clip: Clip, spans: list[Span], windows: list[tuple[float, float]]) -> None:
        for one in entries(clip, spans, windows):
            self.found["entries"].append({key: value for key, value in one.items() if key != "shown"} | {"where": where})
            self.tiles["entries"].append((clip.wide, clip.high, [clip.pictures[clip.at(one["at"] + step) or 0] for step in (-4, -2, 0.5, 2, 4)]))
            if one["seen"]:
                self.fault("entry", f"{where}: one sees {one['from']} give way to {one['to']} ({one['most']} points change, {one['pictures']} picture(s))")

    def minute(self) -> None:
        seen = self.read("minute")
        if seen is None:
            return
        clips, _ = seen
        set_clocks = {tag: self.timed("minute", tag, clip, []) for tag, clip in clips.items()}
        for tag, clip in clips.items():
            spans, windows = set_clocks[tag]
            others = sorted(time for other, one in clips.items() if other != tag for time in one.times)
            still, goes = stands(clip, spans, others), ground(clip, spans)
            walks = sum(max(min(span.end, clip.end) - max(span.start, clip.times[0]), 0) for span in spans if span.kind == "walk") / 10
            self.found["reads"]["minute"].setdefault("walks", {})[tag] = {"seconds": round(walks), "pictures": len(clip.times), "ground": goes, **still}
            lengths = [length for length, _ in still["alone"]]
            self.walked.append(f"{tag} {len(clip.times)} pictures, {len(lengths)} stop(s) in {walks:.0f} s of walking"
                               + (f", the ground goes back {goes['share']:.2f} of its way" if goes["share"] is not None else ""))
            if len(lengths) > FEW or (lengths and lengths[0] > LONG):
                self.fault("stands" if lengths[0] >= STANDS_STILL else "stops",
                           f"{tag} stands still out walking {len(lengths)} time(s), {lengths[0] / 10:.1f} s at the longest")
            if goes["share"] is not None and goes["pairs"] >= 6 and not GROUND[0] <= goes["share"] <= GROUND[1]:
                self.fault("ground", f"under {tag} the ground goes back {goes['share']:.2f} of the way it should")
            if len(still["held"]) > FEW:
                self.found["notes"].append(f"nothing on the screen changed {len(still['held'])} times while {tag} was walking: the Mac was busy")
            self.takes_over(tag, clip, spans, windows)
            self.look(clip)

    def touches(self) -> None:
        seen = self.read("touches")
        if seen is None or "touch-test" not in seen[0]:
            return
        clip = seen[0]["touch-test"]
        spans, windows = self.timed("touches", "touch-test", clip, self.run.windows("touches"))
        off = self.found["reads"]["touches"]["clock"]["touch-test"][0] * 10
        holds = []
        for what, at in self.run.touches:
            # (Its clock is the Mac's: the movie's was set by the film.)
            moments = [at, *(clip.times[number] for number in clip.between(at, at + 40))]
            gaps = [after - one for one, after in zip(moments, moments[1:])]
            if gaps:
                holds.append(f"{max(gaps) / 10:.1f} s after the touch on \"{what}\"")
        if holds:
            self.found["notes"].append("the picture stood for at most " + ", ".join(holds) + " (the system's, not judged)")
        self.found["reads"]["touches"]["holds"] = holds
        self.found["reads"]["touches"]["offset"] = off
        self.takes_over("touch-test", clip, spans, windows)
        self.look(clip)

    def scenes(self, name: str, tag: str) -> None:
        seen = self.read(name)
        if seen is None or tag not in seen[0]:
            return
        clips, pulses = seen
        clip, filmed, tiles = clips[tag], self.run.scenes[tag], self.tiles["medium" if tag == "medium" else "changes"]
        changes = self.run.changes(tag)
        spans, _ = self.timed(name, tag, clip, [(entry.at - 25, until + 40) for _, entry, until in changes])
        off = self.found["reads"][name]["clock"][tag][0] * 10
        others = [time + off for other, times in pulses.items() if other != tag for time in times]

        def last(pick: str) -> bytes | None:
            scene = next((one for one in filmed if one.pick == pick and one.shown), None)
            number = clip.at(scene.end - 5) if scene else None
            return clip.pictures[number] if number is not None and clip.times[number] > scene.start - 20 else None

        road = last("off.people")
        for scene, entry, until in changes:
            own = [span for span in spans if entry.at - 20 <= span.start and span.end <= until + 40 or span.entry == entry]
            where = f"{scene.pick}{' (medium)' if tag == 'medium' else ''}"
            if road is None or scene.start > entry.at - 5 or not scene.shown:
                self.found["notes"].append(f"{where} not judged: " + ("no picture of the road alone" if road is None else "the Home Screen came too late for it"))
                continue
            one = crossing(clip, own, road, others)
            if one is None:
                self.found["notes"].append(f"{where} not judged: it is not in the movie")
                continue
            self.found["changes"].append({"where": where, **one})
            numbers = [clip.at(moment) for moment in range(entry.at - 4, until + 10, 6)]
            tiles.append((clip.wide, clip.high, [clip.pictures[number] for number in numbers if number is not None]))
            if one["empty"]:
                self.fault("empty", f"{where}: the road is empty for a moment ({one['least']} points of somebody, {min(one['before'], one['after'])} stand there)")
            if one["crowd"]:
                self.fault("crowd", f"{where}: more than the two of them are there ({one['most']} points, {one['before'] + one['after']} together)")
            if one["stood"] and (len(one["stood"]) > FEW or one["stood"][0] > LONG):
                self.fault("stops", f"{where}: they stand still on the way for {one['stood'][0] / 10:.1f} s")
            if one["shades"] and not (SHADE < one["shades"][0] < CROWD and one["shades"][1] < CROWD):
                self.fault("shadows", f"{where}: the road at their feet is {one['shades'][0]:.2f} times as dark as where one of them stands: a shadow goes with each")
            self.takes_over(where, clip, own, [(entry.at - 20, until + 35)])
        self.look(clip)
        self.letters(last("off.ink"), next((last(one.pick) for one in filmed if "." in one.pick and one.pick.split(".")[1] not in (*AGES, "people", "ink", "rates")), None),
                     road, clip)
        self.texts(next((scene for scene in filmed if scene.pick == "try.rates" and scene.shown), None), clip)

    def letters(self, clear: bytes | None, dark: bytes | None, road: bytes | None, clip: Clip) -> None:
        """Whether the pictures are there in letters of a clear colour."""
        if clear is None or dark is None or road is None:
            return
        drawn, usual = people(clear, road, clip.wide, clip.high), people(dark, road, clip.wide, clip.high)
        self.found["clear"] = {"drawn": drawn, "usual": usual}
        self.found["notes"].append("letters of a clear colour " + (
            "show their pictures all the same" if drawn > 0.6 * usual else "show nothing of their pictures" if drawn < 0.1 * usual
            else "show a part of their pictures") + f" ({drawn} points of somebody, {usual} in the usual ones)")

    def texts(self, scene: Scene | None, clip: Clip) -> None:
        """How often the texts that change by themselves were drawn, in the last seconds of their scene."""
        if scene is None or scene.end - 45 < clip.times[0] or scene.end - 5 > clip.end:
            return
        first, last = scene.end - 45, scene.end - 5
        self.found["rates"] = found = rates(clip, first, last)
        self.found["notes"].append("RATES (pictures a second, and the longest time with one of them): "
                                   + "; ".join(f"{one['line']} {one['a second']:g}, {one['longest']:.2f} s" for one in found))
        self.tiles["rates"].append((clip.wide, clip.high, [clip.pictures[number] for number in clip.between(first, last)[:24]]))

    def report(self) -> list[str]:
        """The lines of the report: the verdict first, then what is said and not judged."""
        self.minute()
        self.touches()
        self.scenes("scenes-small", "prototype")
        self.scenes("scenes-medium", "medium")
        if self.black >= DIGITS:
            self.fault("digits", f"black letters in a picture ({self.black} points): a timer without its font writes digits")
        self.found["black"], self.found["faults"], self.found["holding"] = self.black, self.faults, self.holding
        lines = []
        if not self.found["reads"]:
            return ["FILM NOT JUDGED: no recording could be read"]
        seen = [one for one in self.found["entries"] if one["seen"]]
        changes = self.found["changes"]
        said = [*self.walked, f"{len(self.found['entries'])} change(s) of an entry, {len(seen) or 'none'} to be seen",
                f"{len(changes)} change(s) of the person", "no digits" if self.looked and self.black < DIGITS else "digits"]
        for head, some in (("FILM NOT OK", self.holding), ("FILM NOT OK (said, holds nothing yet)", [one for one in self.faults if one not in self.holding])):
            if some:
                lines.append(f"{head}: " + "; ".join(some[:6]) + (f"; and {len(some) - 6} more" if len(some) > 6 else ""))
        lines.append(("FILM, for the rest: " if lines else "FILM OK: ") + "; ".join(said))
        if changes:
            lines.append("PEOPLE: " + "; ".join(
                f"{one['where']} {one['seconds']:.1f} s, {one['least'] / max(min(one['before'], one['after']), 1):.2f} of one of them at the least and "
                f"{one['most'] / max(one['before'] + one['after'], 1):.2f} of both at the most" for one in changes))
        return [*lines, *("SAID: " + note for note in self.found["notes"])]

    def sheets(self) -> None:
        """The pictures to look at: each change of the person every 0.6 s, what stood there round each change of an entry, and two dozen pictures in a row of the
        texts that change by themselves."""
        for name, per_row in (("changes", 12), ("medium", 6), ("entries", 5), ("rates", 8)):
            if self.tiles[name]:
                sheet(self.run.folder / f"recording-{name}.png", self.tiles[name], per_row)


def sheet(path: Path, rows: list[tuple[int, int, list[bytes]]], per_row: int, gap: int = 4) -> None:
    """Pictures in order, each list from a new line on."""
    lines = [(wide, high, pictures[first:first + per_row]) for wide, high, pictures in rows for first in range(0, len(pictures), per_row)]
    width = max(len(pictures) * (wide + gap) for wide, _, pictures in lines) + gap
    grey, canvas = b"\x80\x80\x80", []
    for wide, high, pictures in lines:
        canvas += [grey * width] * gap
        for row in range(high):
            line = b"".join(grey * gap + picture[row * wide * 3:(row + 1) * wide * 3] for picture in pictures)
            canvas.append(line + grey * (width - len(line) // 3))
    write_png(path, width, len(canvas) + gap, [*canvas, *[grey * width] * gap])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="command", required=True)
    for name, others in (("scenes", ["table", "fonts"]), ("quiet", ["table"]), ("arguments", ["run", "table", "read"]), ("judge", ["run", "table"])):
        command = commands.add_parser(name)
        for other in others:
            command.add_argument(other, type=str if other == "read" else Path, **({"choices": READS} if other == "read" else {}))
    given = parser.parse_args()
    table = Table(json.loads(given.table.read_text()))
    if given.command == "scenes":
        print(scenes(table, given.fonts))
    elif given.command == "quiet":
        print(quiet(table))
    elif given.command == "arguments":
        print("\n".join(arguments(Run(given.run, table), given.read)))
    else:
        judge = Judge(Run(given.run, table))
        print("\n".join(judge.report()))
        judge.sheets()
        (given.run / "recording.json").write_text(json.dumps(judge.found, indent=1) + "\n")
        return 3 if judge.holding else 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
