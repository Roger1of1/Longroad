#!/usr/bin/env python3
"""Tests for the movies of tools/widget-sim-check (2 January 2027): record.py with a stand-in for simctl; read-recording.swift compiled against a stand-in
for AVFoundation where there is a Swift compiler and no Mac; recording.py on made-up runs, drawn here point by point: a sky, a road that goes back,
somebody with legs and a shadow. Each run is judged as it should be, and then with one thing wrong in it.

    python3 -I tools/widget-sim-check/tests/test_recording.py
"""
from __future__ import annotations

import json
import os
import random
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import unittest
from contextlib import redirect_stdout
from datetime import datetime
from io import StringIO
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE.parent
sys.path.insert(0, str(TOOL))
import record  # noqa: E402
import recording  # noqa: E402

T0 = 17_988_000_000                 # when the made-up runs begin (tenths of a second since 1970)
SIDE = 170                          # a small widget's points
PARTS = (("rest", 30, 0), ("way", 10, 120), ("walk", 300, 7200), ("act", 30, 0), ("rest", 30, 0), ("walk", 170, 4080), ("rest", 30, 0))


def film() -> dict:
    """A film of a minute, the same for everybody: what recording.py reads of the real table."""
    parts, at = [], 0
    for kind, length, road in PARTS:
        parts.append({"at": at, "for": length, "is": kind, **({"road": road} if road else {})})
        at += length
    channel = {"file": "LRFilm.ttf", "minutes": 1, "parts": parts}
    passage = {"walkOut": {"for": 21}, "walkIn": {"for": 30}, "comeUp": {"for": 12}, "arrive": {"film": 10, "calm": 90}}
    answers = [{"from": "walk", "lead": 10, "calm": 330}, {"from": "seat", "lead": 15, "calm": 500}]
    return {"ages": {age: {"channels": {"walk": channel}, "passage": passage, "answers": answers} for age in recording.AGES}}


TABLE = recording.Table(film())


# ---- The made-up pictures --------------------------------------------------------------------------------------------------

LINE = 136                          # the strip begins at this row: nothing above it ever moves but somebody
SKY = [bytes((200 - row // 2, 210 - row // 3, 225)) * SIDE for row in range(LINE)]


def strip() -> list[bytes]:
    """The ground, longer than a run goes: blades and stones."""
    grow, rows = random.Random(5), []
    for _ in range(SIDE - LINE):
        row = bytearray()
        while len(row) < 3 * 4000:
            colour = (grow.randint(110, 200), grow.randint(110, 200), grow.randint(90, 130))
            row += bytes(colour) * grow.randint(3, 9)
        rows.append(bytes(row))
    return rows


STRIP = strip()
TALL = {"child": 66, "middle": 84, "old": 82}
COAT = {"child": (190, 120, 60), "middle": (180, 100, 50), "old": (170, 90, 80)}


def picture(everybody: list[tuple[str, float, int]], gone: float = 0, shadows: bool = True, black: bool = False) -> bytes:
    """Who stands where (the middle of them, points from the left) and with which step of ten; `gone`: how far the ground has gone back (points)."""
    first = round(gone) * 3
    rows = [bytearray(row) for row in SKY] + [bytearray(row[first:first + SIDE * 3]) for row in STRIP]

    def paint(row: int, left: float, right: float, colour: tuple[int, int, int]) -> None:
        start, end = max(round(left), 0), min(round(right), SIDE)
        if end > start:
            rows[row][start * 3:end * 3] = bytes(colour) * (end - start)

    for age, x, step in everybody:
        for row in range(142, 149) if shadows else ():
            paint(row, x - 15, x + 15, (100, 90, 70))
        for row in range(146 - TALL[age], 126):
            paint(row, x - 11, x + 11, COAT[age])
        for row in range(126, 147):
            apart = (abs(step % 10 - 5) * 2) * (row - 125) / 21
            for leg in (x - apart, x + apart):
                paint(row, leg - 3, leg + 3, (90, 60, 50))
    if black:
        for row in range(60, 75):
            paint(row, 60, 72, (0, 0, 0))
    return b"".join(rows)


def texts(steps: list[int]) -> bytes:
    """`TextRates` as it may look: in each line a square that goes ten points farther with each step of it."""
    rows = [b"\xff" * SIDE * 3] * SIDE
    for line, step in enumerate(steps):
        left = 16 + 10 * (step % 12)
        inked = b"\xff" * left * 3 + bytes((0, 51, 204)) * 8 + b"\xff" * (SIDE - left - 8) * 3
        top = SIDE * line // len(steps)
        rows[top + 6:top + 16] = [inked] * 10
    return b"".join(rows)


def in_film(age: str, tenth: int) -> bytes:
    """What the made-up film shows at this tenth: they stand at 0.36 of the width."""
    part, into = TABLE.part(age, "walk", tenth)
    gone = sum(one.get("road", 0) for one in TABLE.channel(age, "walk")["parts"] if one["at"] + one["for"] <= part["at"])
    gone += part.get("road", 0) * into / part["for"]
    step = {"rest": 5, "act": into, "walk": into, "way": into}[part["is"]]
    return picture([(age, 61, step)], gone / 3)


# ---- The made-up runs ------------------------------------------------------------------------------------------------------

class Made:
    """A run's folder, as the script leaves it before its step 4c."""

    def __init__(self, folder: Path, clock: float = 4.3):
        self.folder, self.clock = folder, clock
        self.log: list[str] = []
        (folder / "ui-test-steps.log").write_text("".join(f"12:00 [widget-sim] {line}\n" for line in (
            "SCREEN 402 874 3.0 1206 2622", "RECT touch-test 27 75 170 170", "RECT prototype 205 75 170 170")))

    def entry(self, tag: str, index: int, at: int, words: str, same: bool = True) -> None:
        stamp = datetime.fromtimestamp(at / 10).strftime("%Y-%m-%d %H:%M:%S.000")
        self.log.append(f"{stamp} Df LongroadWidget[1:2] [com.longroad.app.widget:drawn-film] entry {recording.WIDGETS[tag]} {index} {at} "
                        f"{'same' if same else 'other'} {words}")

    def read(self, name: str, shown: dict[str, list[tuple[int, bytes]]], began: int = T0) -> None:
        """What read-recording would leave of a movie in which each widget showed these pictures, each from its tenth on. The movie says that it began
        `clock` tenths before it did."""
        late, rects, every = random.Random(3), {}, set()
        for tag, pictures in shown.items():
            times, kept = [], []
            for tenth, one in pictures:
                if kept and one == kept[-1]:
                    continue
                times.append(round(((tenth + late.uniform(0.05, 0.6)) - began - self.clock) / 10, 3))
                kept.append(one)
            (self.folder / f"film-{name}-{tag}.rgb").write_bytes(b"".join(kept))
            rects[tag] = {"w": SIDE, "h": SIDE, "times": times}
            every |= set(times)
        (self.folder / f"film-{name}.json").write_text(json.dumps({"width": 1206, "height": 2622, "scale": 3.0, "frames": sorted(every), "rects": rects}))
        movie = self.folder / f"recording-{name.split('-')[0]}.mov"
        movie.write_bytes(b"a movie")
        movie.with_name(movie.name + ".json").write_text(json.dumps({"started": began / 10}))

    def judge(self) -> tuple[recording.Judge, list[str]]:
        (self.folder / "widget-log.txt").write_text("\n".join(self.log) + "\n")
        judge = recording.Judge(recording.Run(self.folder, TABLE))
        lines = judge.report()
        judge.sheets()
        return judge, lines


def a_minute(made: Made, wrong=lambda tag, shown: shown) -> None:
    """Both widgets for 24 seconds: the film of a child from its tenth 360, that of somebody old from 200. Each changes its entry in a rest (the child's is
    from 370 to 400, or 10 to 40 of the run). `wrong` changes what was seen."""
    shown = {}
    for tag, age, first, change in (("prototype", "child", 360, 20), ("touch-test", "old", 200, 185)):
        for index, at in enumerate((T0 - 100, T0 + change)):
            made.entry(tag, index, at, f"{age} film walk {T0 - first}")
        shown[tag] = wrong(tag, [(T0 + tenth, in_film(age, first + tenth)) for tenth in range(240)])
    made.read("minute", shown)


def without(*gaps: tuple[int, int], of: tuple[str, ...] = ("prototype",)):
    """These tenths never came on the screen of these widgets."""
    return lambda tag, shown: [one for one in shown if tag not in of or not any(first <= one[0] - T0 < last for first, last in gaps)]


class Judged(unittest.TestCase):

    def setUp(self):
        self.folder = Path(tempfile.mkdtemp(prefix="widget-sim-recording-"))
        self.addCleanup(shutil.rmtree, self.folder, True)

    def minute(self, wrong=lambda tag, shown: shown, clock: float = 4.3) -> tuple[recording.Judge, list[str]]:
        made = Made(self.folder, clock)
        a_minute(made, wrong)
        return made.judge()

    def test_a_minute_as_it_should_be(self):
        for clock in (4.3, -9.0):
            with self.subTest(clock=clock):
                judge, lines = self.minute(clock=clock)
                self.assertEqual(judge.faults, [])
                self.assertTrue(lines[0].startswith("FILM OK: prototype "), lines)
                self.assertIn("2 change(s) of an entry, none to be seen", lines[0])
                self.assertIn("no digits", lines[0])
                for tag, (off, _) in judge.found["reads"]["minute"]["clock"].items():
                    self.assertAlmostEqual(off, clock / 10, delta=0.15, msg=tag)
                for tag, walk in judge.found["reads"]["minute"]["walks"].items():
                    self.assertAlmostEqual(walk["ground"]["share"], 1, delta=0.1, msg=tag)
                    self.assertEqual((walk["alone"], walk["held"]), ([], []), tag)
        self.assertEqual((self.folder / "recording-entries.png").read_bytes()[:8], b"\x89PNG\r\n\x1a\n")

    def test_who_stands_still_out_walking(self):
        # The child walks from its tenth 400 to 570: 40 to 210 of the run. Three seconds in one piece fail the check, whatever is shorter is said.
        said, holds = "FILM NOT OK (said, holds nothing yet): prototype ", "FILM NOT OK: prototype "
        for gaps, stops, verdict in (
            (((60, 64),), 1, "FILM OK: "),
            (((60, 64), (90, 95)), 2, "FILM OK: "),
            (((60, 64), (90, 95), (150, 154)), 3, said),
            (((90, 103),), 1, said),
            (((90, 118), (130, 158)), 2, said),
            (((90, 123),), 1, holds),
            (((60, 62), (70, 72), (80, 82), (90, 92)), 0, "FILM OK: "),
        ):
            with self.subTest(gaps=gaps):
                judge, lines = self.minute(without(*gaps))
                found = judge.found["reads"]["minute"]["walks"]["prototype"]["alone"]
                self.assertEqual(len(found), stops, found)
                self.assertTrue(lines[0].startswith(verdict), lines[0])
                self.assertEqual((len(judge.faults), len(judge.holding)), {said: (1, 0), holds: (1, 1)}.get(verdict, (0, 0)), lines[0])

    def test_what_fails_the_check_comes_before_what_is_said(self):
        still, edge = picture([]), LINE * SIDE * 3

        def wrong(tag: str, shown: list) -> list:
            return [(t, one[:edge] + still[edge:]) for t, one in shown] if tag == "touch-test" else without((90, 123))(tag, shown)
        judge, lines = self.minute(wrong)
        self.assertEqual([line.split(": ")[0] for line in lines], ["FILM NOT OK", "FILM NOT OK (said, holds nothing yet)", "FILM, for the rest"])
        self.assertIn("prototype stands still out walking 1 time(s), 3.", lines[0])
        self.assertTrue(lines[1].endswith("under touch-test the ground goes back 0.00 of the way it should"), lines[1])
        self.assertEqual((len(judge.found["faults"]), len(judge.found["holding"])), (2, 1))

    def test_a_mac_that_holds_its_breath_is_no_fault(self):
        judge, lines = self.minute(without((60, 66), (90, 97), (150, 156), of=("prototype", "touch-test")))
        self.assertEqual(judge.faults, [])
        self.assertEqual(len(judge.found["reads"]["minute"]["walks"]["prototype"]["held"]), 3)
        self.assertTrue(any(line.startswith("SAID: nothing on the screen changed 3 times") for line in lines), lines)

    def test_a_ground_that_does_not_go_back(self):
        still = picture([])
        edge = LINE * SIDE * 3

        def wrong(tag: str, shown: list) -> list:
            return [(tenth, one[:edge] + still[edge:] if tag == "prototype" else one) for tenth, one in shown]
        judge, _ = self.minute(wrong)
        self.assertEqual((judge.faults, judge.holding), (["under prototype the ground goes back 0.00 of the way it should"], []))

    def test_a_widget_that_never_moves(self):
        judge, _ = self.minute(lambda tag, shown: shown[:1] if tag == "prototype" else shown)
        self.assertEqual((len(judge.faults), judge.holding), (1, judge.faults))
        self.assertTrue(judge.faults[0].startswith("prototype stands still out walking 1 time(s), 1"), judge.faults)

    def test_an_entry_one_sees(self):
        flash = picture([])
        for what, instead in (("a flash", {20: flash}), ("another picture", {tenth: picture([("child", 61, 2)], 1201) for tenth in range(20, 40)})):
            with self.subTest(what=what):
                judge, _ = self.minute(lambda tag, shown: [(t, instead.get(t - T0, one) if tag == "prototype" else one) for t, one in shown])
                self.assertEqual((len(judge.faults), judge.holding), (1, []), judge.faults)
                self.assertIn("prototype: one sees child film walk give way to child film walk", judge.faults[0])

    def test_a_digit(self):
        ink = picture([("child", 61, 3)], 300, black=True)
        judge, lines = self.minute(lambda tag, shown: [(t, ink if (tag, t) == ("prototype", T0 + 100) else one) for t, one in shown])
        self.assertEqual(judge.faults, ["black letters in a picture (180 points): a timer without its font writes digits"])
        self.assertEqual(judge.holding, judge.faults)
        self.assertTrue(lines[1].endswith("; digits"), lines[1])

    def test_nothing_to_judge(self):
        _, lines = Made(self.folder).judge()
        self.assertEqual(lines, ["FILM NOT JUDGED: no recording could be read"])

    # ---- One goes, another comes -------------------------------------------------------------------------------------------

    def people(self, wrong=lambda tenth, one: one, shown_as: str = "ok", clear: bool = True, rates: tuple[int, ...] = ()) -> tuple[recording.Judge, list[str]]:
        """A child who goes ahead and somebody old who follows, as the third UI test has them: the road alone, the change, the walk, clear letters."""
        made, shown, filmed = Made(self.folder), [], []
        road = picture([])
        made.entry("prototype", 0, T0, "child nobody 0", same=False)
        shown += [(T0 + tenth, road) for tenth in range(60)]
        filmed.append(("off.people", T0, T0 + 60, "ok"))
        # The film of the child from its tenth 340 (an act, then the rest from 370 on, 30 long), the change at 378, the other's film from the same rest.
        at = T0 + 100
        begins, ends = at + 38, at + 38 + 8 + 50 + 7
        made.entry("prototype", 0, at, f"child film walk {at - 340}", same=False)
        made.entry("prototype", 1, begins, f"old change child {begins} 184 327")
        made.entry("prototype", 2, ends, f"old film walk {ends - 378}")
        rest = in_film("child", 378)[LINE * SIDE * 3:]
        gone = 7320 / 3
        shown += [(at + tenth, in_film("child", 340 + tenth)) for tenth in range(38)]
        for tenth in range(ends - begins):
            step = tenth - 8
            if step < 0:
                both = [("child", 61, 5)]
            elif tenth >= ends - begins - 7:
                both = [("old", 61, 5)]
            else:
                both = [("child", 61 + 6 * step, step), ("old", min(4 * step - 60, 61), step)]
            shown.append((begins + tenth, wrong(tenth, picture(both, gone))))
        shown += [(ends + tenth, in_film("old", 378 + tenth)) for tenth in range(50)]
        filmed.append(("child.old", at + 20, ends + 50, shown_as))
        self.assertEqual(shown[60 + 30][1][LINE * SIDE * 3:][:30], rest[:30])
        walk = ends + 100
        for pick, drawn in (("child.walk", True), ("off.ink", clear)):
            made.entry("prototype", 0, walk, f"child film walk {walk - 100}", same=False)
            shown += [(walk + tenth, in_film("child", 100 + tenth) if drawn else road) for tenth in range(60)]
            filmed.append((pick, walk, walk + 60, "ok"))
            walk += 100
        if rates:
            # The texts in the place of the film: each line with another picture so many times a second.
            made.entry("prototype", 0, walk, f"child film walk {walk - 100}", same=False)
            shown += [(walk + third / 3, texts([third * rate // 30 for rate in rates])) for third in range(240)]
            filmed.append(("try.rates", walk, walk + 80, "ok"))
        (self.folder / "scenes.log").write_text("".join(f"[widget-sim] SCENE prototype {pick} {start * 100} {end * 100} {said}\n" for pick, start, end, said in filmed))
        made.read("scenes-small", {"prototype": shown}, began=T0 - 200)
        return made.judge()

    def test_one_goes_and_another_comes(self):
        judge, lines = self.people()
        self.assertEqual(judge.faults, [], lines)
        change = judge.found["changes"][0]
        self.assertEqual((change["change"], change["empty"], change["crowd"]), ("child.old", False, False))
        self.assertEqual(len(judge.found["entries"]), 2, "into the change, and out of it")
        self.assertTrue(any(line.startswith("PEOPLE: child.old ") for line in lines), lines)
        self.assertIn("SAID: letters of a clear colour show their pictures all the same", lines[-1])
        self.assertTrue((self.folder / "recording-changes.png").is_file())

    def test_what_can_go_wrong_when_one_goes_and_another_comes(self):
        road, crowd = picture([], 2440), picture([("child", 20 + 24 * x, x) for x in range(7)] + [("old", 10, 3)], 2440)
        for what, wrong, said in (
            ("an empty road", lambda tenth, one: road if 30 <= tenth < 34 else one, "child.old: the road is empty for a moment"),
            ("a third person", lambda tenth, one: crowd if tenth == 30 else one, "child.old: more than the two of them are there"),
        ):
            with self.subTest(what=what):
                judge, _ = self.people(wrong)
                self.assertTrue(any(one.startswith(said) for one in judge.faults), judge.faults)
                self.assertEqual(judge.holding, [])

    def test_a_change_the_widget_never_showed_is_said_and_not_judged(self):
        judge, lines = self.people(shown_as="NOT SHOWN: no pick")
        self.assertEqual((judge.faults, judge.found["changes"]), ([], []))
        self.assertIn("SAID: child.old not judged: the Home Screen came too late for it", lines)

    def test_clear_letters_without_pictures(self):
        _, lines = self.people(clear=False)
        self.assertIn("SAID: letters of a clear colour show nothing of their pictures", lines[-1])

    def test_texts_that_change_by_themselves(self):
        rates = (30, 25, 10, 15, 30, 0, 10, 1)
        judge, lines = self.people(rates=rates)
        self.assertEqual(judge.faults, [], "nothing fails by them")
        found = judge.found["rates"]
        self.assertEqual([one["line"] for one in found], list(recording.RATES))
        for one, rate in zip(found, rates):
            self.assertAlmostEqual(one["a second"], rate, delta=max(rate * 0.1, 0.3), msg=one["line"])
            self.assertLess(abs(one["longest"] - (1 / rate if rate else 4)), 0.12, one["line"])
        self.assertTrue(any(line.startswith("SAID: RATES ") and "duration in squares 0, 4.00 s" in line for line in lines), lines)
        self.assertTrue((self.folder / "recording-rates.png").is_file())
        # And without them nothing is said.
        self.assertNotIn("rates", self.people()[0].found)

    # ---- The command -------------------------------------------------------------------------------------------------------

    def run_tool(self, *words: str) -> subprocess.CompletedProcess:
        table = self.folder / "drawn-film.json"
        table.write_text(json.dumps(film()))
        words = [str(table) if word == "TABLE" else str(self.folder) if word == "RUN" else word for word in words]
        return subprocess.run([sys.executable, "-I", str(TOOL / "recording.py"), *words], capture_output=True, text=True, timeout=120)

    def test_what_the_script_asks_it(self):
        for gap, status, said in (((90, 103), 0, "FILM NOT OK (said, holds nothing yet): prototype stands still out walking 1 time(s), 1."),
                                  ((90, 123), 3, "FILM NOT OK: prototype stands still out walking 1 time(s), 3.")):
            with self.subTest(gap=gap):
                self.minute(without(gap))
                done = self.run_tool("judge", "RUN", "TABLE")
                self.assertEqual(done.returncode, status, done.stderr)
                self.assertTrue(done.stdout.startswith(said), done.stdout)
                found = json.loads((self.folder / "recording.json").read_text())
                self.assertEqual((len(found["faults"]), len(found["holding"])), (1, 1 if status else 0))
        self.minute()
        self.assertEqual(self.run_tool("judge", "RUN", "TABLE").returncode, 0)

        self.assertEqual(self.run_tool("arguments", "RUN", "TABLE", "minute").stdout.split(), [
            str(self.folder / "recording-minute.mov"), str(self.folder / "film-minute"), "402", "--rect", "prototype", "205", "75", "170", "170",
            "--rect", "touch-test", "27", "75", "170", "170"])
        self.assertEqual(self.run_tool("arguments", "RUN", "TABLE", "touches").stdout, "\n", "no such movie")
        # Somebody old, touched out walking, is busy for 32 s, and some seconds more are filmed.
        self.assertEqual(self.run_tool("quiet", "TABLE").stdout, "37\n")
        for age, size in (("child", 10), ("old", 30)):
            (self.folder / f"{age}.ttf").write_bytes(b"f" * size)
        self.assertEqual(self.run_tool("scenes", "TABLE", "RUN").stdout.split(), [
            "off.people:6", "child.middle:23", "child.old:23", "middle.child:27", "middle.old:23", "old.child:27", "old.middle:27", "off.ink:8",
            "try.rates:8", "/", "off.people:6", "old.middle:27"])

    def test_the_moments_read_of_a_movie_of_touches(self):
        made = Made(self.folder)
        made.read("touches", {"touch-test": [(T0, picture([]))]})
        (self.folder / "touches.log").write_text("".join(f"[widget-sim] {line}\n" for line in (
            f"TOUCH him {(T0 + 300) * 100}", "TOUCHED him ok: he answers after 480 ms", f"TOUCH again {(T0 + 500) * 100}", f"QUIET {(T0 + 520) * 100} {(T0 + 900) * 100}")))
        words = self.run_tool("arguments", "RUN", "TABLE", "touches").stdout.split()
        self.assertEqual(words[3:], ["--rect", "touch-test", "27", "75", "170", "170", "--pulse", "prototype", "205", "75", "170", "170",
                                     "--window", "26.00", "37.00", "--window", "46.00", "57.00", "--window", "49.00", "92.00"])


class Logged(unittest.TestCase):
    """The widgets' log, line by line (`DrawnFilmEntry.lines`)."""

    def test_timelines(self):
        head = "2027-01-02 12:00:00.000 Df LongroadWidget[1:2] [com.longroad.app.widget:drawn-film] entry com.longroad.app.widget.drawn-prototype.small "
        given = recording.timelines("\n".join([
            head + "0 100 other child film walk 0", head + "1 300 same child still seat", "something else", head + "0 400 other old change child 400 12 34",
            head + "1 900 same old nobody 950"]))
        self.assertEqual(list(given), ["com.longroad.app.widget.drawn-prototype.small"])
        first, second = given["com.longroad.app.widget.drawn-prototype.small"]
        self.assertEqual([(one.at, one.same, one.age, one.shows, one.words) for one in first],
                         [(100, False, "child", "film", ("walk", "0")), (300, True, "child", "still", ("seat",))])
        self.assertEqual([one.words for one in second], [("child", "400", "12", "34"), ("950",)])

    def test_a_new_timeline_takes_over(self):
        def film(at: int, origin: int, index: int = 0) -> recording.Entry:
            return recording.Entry(at, True, "child", "film", ("walk", str(origin)))
        goes_on = TABLE.of([[film(0, 0)], [film(200, 0)]], 0, 300)
        self.assertEqual([span.kind for span in goes_on], ["rest", "way", "walk", "walk"], "the same film goes on: nothing is unsure")
        other = TABLE.of([[film(0, 0)], [film(200, 90)]], 0, 300)
        self.assertEqual([(span.kind, span.end) for span in other][-2:], [("unsure", 220), ("walk", 301)])


# ---- The movie itself --------------------------------------------------------------------------------------------------------

SIMCTL = """#!{python}
import signal, sys, time
movie = sys.argv[-1]
if "fails" in movie:
    print("Unable to record", flush=True)
    sys.exit(4)
def end(*_):
    open(movie, "wb").write(b"a movie")
    print("Recording completed. Writing to disk.", flush=True)
    sys.exit(0)
signal.signal(signal.SIGINT, end)
if "silent" not in movie:
    print("Recording started", flush=True)
while True:
    time.sleep(0.02)
"""


class Recorded(unittest.TestCase):

    def setUp(self):
        self.folder = Path(tempfile.mkdtemp(prefix="widget-sim-record-"))
        self.addCleanup(shutil.rmtree, self.folder, True)
        self.xcrun = self.folder / "xcrun"
        self.xcrun.write_text(SIMCTL.format(python=sys.executable))
        self.xcrun.chmod(0o755)

    def test_so_many_seconds(self):
        for name, told in (("a.mov", True), ("silent.mov", False)):
            with self.subTest(name=name), redirect_stdout(StringIO()) as said:
                movie = self.folder / name
                found = record.record([str(self.xcrun), str(movie)], movie, 0.3, threading.Event(), starts_within=0.4)
                self.assertEqual((found["told"], found["stopped"], found["status"], found["bytes"]), (told, True, 0, 7))
                self.assertGreaterEqual(found["ended"] - found["started"], 0.3)
                self.assertTrue(said.getvalue().startswith("recording"))

    def start(self, movie: Path) -> subprocess.Popen:
        """As the script starts it: in the background of a shell, whose children ignore ^C."""
        command = [sys.executable, "-I", str(TOOL / "record.py"), "UDID", str(movie)]
        return subprocess.Popen(command, env=dict(os.environ, PATH=f"{self.folder}:{os.environ['PATH']}"), stdout=subprocess.PIPE, text=True,
                                preexec_fn=lambda: signal.signal(signal.SIGINT, signal.SIG_IGN))

    def test_until_it_is_told_to_stop(self):
        movie = self.folder / "b.mov"
        recorder = self.start(movie)
        self.assertEqual(recorder.stdout.readline(), "recording\n")
        recorder.terminate()
        rest, _ = recorder.communicate(timeout=20)
        self.assertEqual(recorder.returncode, 0, rest)
        self.assertEqual(movie.read_bytes(), b"a movie")
        self.assertTrue(json.loads((self.folder / "b.mov.json").read_text())["told"])

    def test_no_movie(self):
        recorder = self.start(self.folder / "fails.mov")
        said, _ = recorder.communicate(timeout=20)
        self.assertEqual(recorder.returncode, 1)
        self.assertIn("no movie (exit 4; Unable to record)", said)


@unittest.skipIf(sys.platform == "darwin" or not shutil.which("swiftc"), "a Mac compiles it against the real AVFoundation (tools/widget-sim-check.sh, 4c)")
class Read(unittest.TestCase):
    """read-recording.swift, with tests/stub/AVFoundation.swift for the Mac's: a screen of 40 x 30 points at 2x, and two widgets of 10 x 8 points on it."""

    @classmethod
    def setUpClass(cls):
        cls.folder = Path(tempfile.mkdtemp(prefix="widget-sim-read-"))
        cls.addClassCleanup(shutil.rmtree, cls.folder, True)
        for command in (["swiftc", "-parse-as-library", "-emit-module", "-emit-library", "-static", "-module-name", "AVFoundation",
                         str(HERE / "stub" / "AVFoundation.swift"), "-o", "libAVFoundation.a"],
                        ["swiftc", str(TOOL / "read-recording.swift"), "-I", ".", "-L", ".", "-lAVFoundation", "-o", "read-recording"]):
            made = subprocess.run(command, cwd=cls.folder, capture_output=True, text=True, timeout=300)
            if made.returncode or "warning:" in made.stderr:
                raise AssertionError(made.stderr)

    def movie(self, pictures: list[tuple[float, dict[tuple[int, int], tuple[int, int, int]]]]) -> Path:
        """Each a time and the points of the screen that are not grey (red, green, blue)."""
        path = self.folder / "movie"
        made = [f"80 60 {len(pictures)}\n".encode()]
        for time, points in pictures:
            pixels = bytearray(bytes((120, 120, 120, 255)) * (80 * 60))
            for (x, y), (red, green, blue) in points.items():
                for row in (2 * y, 2 * y + 1):
                    for column in (2 * x, 2 * x + 1):
                        pixels[(row * 80 + column) * 4:(row * 80 + column) * 4 + 3] = bytes((blue, green, red))
            made += [f"{time}\n".encode(), bytes(pixels)]
        path.write_bytes(b"".join(made))
        return path

    def read(self, path: Path, *words: str) -> tuple[subprocess.CompletedProcess, dict]:
        done = subprocess.run([str(self.folder / "read-recording"), str(path), str(self.folder / "out"), "40", *words], capture_output=True, text=True, timeout=60)
        said = self.folder / "out.json"
        return done, json.loads(said.read_text()) if done.returncode == 0 else {}

    def test_its_pictures(self):
        own = {(5 + x, 6): (200, 100 + x, 50) for x in range(4)}
        moved = {(7 + x, 6): (200, 100 + x, 50) for x in range(4)}
        faint = {point: (red + 9, green, blue) for point, (red, green, blue) in moved.items()}
        other = {(25, 6 + y): (0, 0, 0) for y in range(3)}
        path = self.movie([(0.0, {}), (0.1, own), (0.2, own), (0.3, moved), (0.4, faint), (0.5, {**faint, **other}), (0.6, moved)])
        widget, beside = ("--rect", "one", "5", "5", "10", "8"), ("--pulse", "other", "20", "5", "10", "8")
        done, found = self.read(path, *widget, *beside)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout, "7 pictures in 1 s; different ones: one 3, other 3\n")
        self.assertEqual((found["width"], found["height"], found["scale"], len(found["frames"])), (80, 60, 2, 7))
        self.assertEqual(found["rects"]["one"], {"w": 10, "h": 8, "times": [0, 0.1, 0.3]})
        self.assertEqual(found["rects"]["other"]["times"], [0, 0.5, 0.6])
        pictures = (self.folder / "out-one.rgb").read_bytes()
        self.assertEqual(len(pictures), 3 * 10 * 8 * 3)
        self.assertEqual(pictures[:240], bytes((120, 120, 120)) * 80)
        self.assertEqual(pictures[240 + 30:240 + 30 + 15], bytes((200, 100, 50, 200, 101, 50, 200, 102, 50, 200, 103, 50, 120, 120, 120)))
        self.assertFalse((self.folder / "out-other.rgb").exists())

        # Of a movie's windows alone: the first picture of each, whether it is another one or not.
        done, found = self.read(path, *widget, *beside, "--window", "0.15", "0.25", "--window", "0.35", "0.55")
        self.assertEqual((found["rects"]["one"]["times"], found["frames"]), ([0.2, 0.4], [0.2, 0.3, 0.4, 0.5]))
        self.assertEqual(found["rects"]["other"]["times"], [0.2, 0.5], "beside them everything counts")

    def test_what_it_cannot_do_it_says(self):
        empty = self.folder / "empty"
        empty.write_bytes(b"")
        for words, said in (((str(empty), "--rect", "one", "1", "1", "5", "5"), "has no pictures"), ((str(empty), "--rect", "one", "1"), "--rect takes TAG X Y W H"),
                            ((str(empty), "--what"), "what is --what?")):
            with self.subTest(said=said):
                done, _ = self.read(Path(words[0]), *words[1:])
                self.assertEqual(done.returncode, 1)
                self.assertIn(said, done.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=1)
