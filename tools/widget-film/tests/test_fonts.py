#!/usr/bin/env python3
"""Tests for the film's fonts (tools/widget-film/fonts.py and what it stands on, phone.py): a font reads a whole timer, the strip's pieces make up every place of it,
channels share fonts as their weight asks, and a change of the person is put together as passage.py has it; a small bake of the child in one light is read back as the
film, and what is wrong in one is found; and a bake goes into a copy of the app. Needs numpy, Pillow, fontTools (the environment of tools/widget-bake/bake.sh) and
HarfBuzz; less than a minute.

    python -I -B tools/widget-film/tests/test_fonts.py
"""
from __future__ import annotations

import io
import json
import plistlib
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import channels as ch  # noqa: E402
import fonts  # noqa: E402
import footing  # noqa: E402
import letters  # noqa: E402
import phone  # noqa: E402
import pictures  # noqa: E402
import pieces  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

import clip_bake as cb  # noqa: E402
import ground_bake  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = HERE.parents[2]
SHAPES = ground_bake.Shaper.library() is not None


class InAFolder(unittest.TestCase):
    def setUp(self) -> None:
        self.folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder)


class Letters(InAFolder):
    def small(self, name: str) -> phone.Font:
        """Two lanes of two hours each: the one counts its seconds' last digits, the other shows `a` in its first half hour and then `b`."""
        reader = letters.Reader()
        reader.add(range(100, 102), ["abcdefghij"[second % 10] for second in range(3600)])
        reader.add(range(998, 1000), ["a" if second < 1800 else "b" for second in range(3600)])
        letters.build(self.folder / name, 100, 10, dict.fromkeys("abcdefghij", 80), reader.steps, reader.glyphs, squares={"a": (80, 100), "b": (8, 5)}, characters={"A": "c"})
        return phone.Font(self.folder / name)

    @unittest.skipUnless(SHAPES, "no HarfBuzz")
    def test_a_font_reads_hours_minutes_and_seconds(self) -> None:
        font = self.small("LRTry-Regular.ttf")
        shown = [font.read(f"100:00:0{digit}") for digit in range(10)]
        self.assertEqual(len({*shown}), 10)
        for second in range(3600):
            for hour in (100, 101):
                self.assertEqual(font.read(phone.clock(3600 * hour + second)), shown[second % 10])
            for hour in (998, 999):
                self.assertEqual(font.read(phone.clock(3600 * hour + second)), shown[0 if second < 1800 else 1])
        self.assertEqual(font.read("A"), shown[2])
        self.assertEqual([font.squares.get(line[-1]) for line in shown], [(0, 0, 80, 100), (0, 95, 8, 100)] + [None] * 8)
        self.assertEqual([line[-1] in font.full for line in shown], [True] + [False] * 9)
        # An hour that is nobody's shows nothing.
        self.assertFalse({*font.read("102:07:38")} & {glyph for line in shown for glyph in line})

    @unittest.skipUnless(SHAPES, "no HarfBuzz")
    def test_what_a_picture_has_under_a_shut_shutter_is_found(self) -> None:
        """A shutter that is shut leaves a speck open in the upper left corner (fonts.PIN): a picture has to be empty there."""
        png = io.BytesIO()
        Image.new("RGBA", (10, 20), (0, 0, 0, 255)).save(png, "PNG")
        reader = letters.Reader()
        reader.add(range(100, 101), ["a"] * 3600)
        for name, x, y, corner, top in (("LROne-Regular.ttf", 3, 7, 7, 7), ("LRTwo-Regular.ttf", 9, 1.5, 9, 1.5), ("LRThree-Regular.ttf", 0, 0, 0, 0)):
            letters.build(self.folder / name, 100, 10, {"a": 80}, reader.steps, reader.glyphs, {"a": letters.Picture(png.getvalue(), x, y, 10, 20)})
            font = phone.Font(self.folder / name)
            self.assertEqual((phone.clear_of_the_corner(font), phone.clear_of_the_top(font)), (corner, top))

    def test_the_same_film_gives_the_same_bytes(self) -> None:
        for name in ("one", "other"):
            (self.folder / name).mkdir()
            self.small(f"{name}/LRTry-Regular.ttf")
            fonts.shutters(self.folder / name)
        for path in (self.folder / "one").iterdir():
            self.assertEqual(path.read_bytes(), (self.folder / "other" / path.name).read_bytes(), path.name)


class Pieces(unittest.TestCase):
    def test_every_place_of_the_strip_is_a_line_of_pieces(self) -> None:
        for age in footing.AGES:
            at, wide = pieces.cuts(age), pieces.wide(age)
            self.assertEqual([at[0], at[-1]], [0, footing.read()[age].strip])
            self.assertTrue(all(one % 3 == 0 for one in at[:-1]), at)
            for place in range(at[-1]):
                line, blank = pieces.line(age, place)
                # The tile is the end of the line, so the line begins where its first piece does, at the widget's left edge or before it.
                x = wide - blank - sum(at[k + 1] - at[k] for k in line)
                self.assertEqual(x, at[line[0]] - place)
                self.assertLessEqual(x, 0)
                self.assertGreaterEqual(wide - blank, strip.SAME)
                self.assertGreater(blank, 0)
                self.assertEqual(line, [(line[0] + k) % (len(at) - 1) for k in range(len(line))])


class Cut(unittest.TestCase):
    def cut(self, most: int, **shows: str) -> list[list[str]]:
        """Channels that show some of the drawings a to z, each of 100,000 bytes in a font, cut into fonts of at most `most` bytes."""
        drawn = {("", letter): cb.Drawn(bytes(3 * (100_000 - pictures.WORDS) // 4), -50, -100, 100, 100, "", "", 0) for letter in "abcdefghijklmnopqrstuvwxyz"}
        channels = [ch.Channel(name, [ch.Look("", letter, 0) for letter in letters], {}) for name, letters in shows.items()]
        before, pictures.MOST = pictures.MOST, most
        try:
            return [[channel.name for channel in font.channels] for font in pictures.cut(channels, drawn)]
        finally:
            pictures.MOST = before

    def test_channels_with_the_same_pictures_share_a_font(self) -> None:
        self.assertEqual(self.cut(5_000_000, walk="abcdef", seat="abcdeg"), [["walk", "seat"]])
        self.assertEqual(self.cut(650_000, walk="abcdef", seat="abcdeg"), [["walk"], ["seat"]])

    def test_of_ways_that_weigh_the_same_the_one_with_the_smaller_largest_font(self) -> None:
        self.assertEqual(self.cut(5_000_000, walk="abcdef", seat="abcdeg", run="uvw"), [["walk", "seat"], ["run"]])

    def test_who_comes_and_goes_has_fonts_for_that_alone(self) -> None:
        self.assertEqual(self.cut(5_000_000, walk="abcdef", arrive="abcd", frames="abc"), [["walk"], ["arrive"], ["frames"]])

    def test_a_channel_too_heavy_for_a_file_is_told(self) -> None:
        with self.assertRaises(ValueError):
            self.cut(500_000, walk="abcdef")


class Tops(unittest.TestCase):
    def test_a_finger_finds_him_walking_in_the_answers_to_a_walk(self) -> None:
        """Though he may sit longer there: each answer ends on the seat."""
        stills = {posture: ch.still("child", posture) for posture in ("seat", "walk", "stand")}
        drawn = pictures.drawn([*stills.values(), *(ch.Look.of(shot) for shot in score.library("child").clip("walk").shots)])
        high = {name: max(fonts.tops("child", ch.Channel(name, [], stills), drawn)["heights"]) for name in ("walk", "walkAnswers", "seat", "seatAnswers", "moments")}
        self.assertEqual([high["walkAnswers"], high["seatAnswers"]], [high["walk"], high["seat"]])
        self.assertGreater(high["walk"], high["seat"] + 60)
        self.assertAlmostEqual(high["moments"], high["walk"], delta=phone.BOB)


class Tall(unittest.TestCase):
    def test_the_drawings_off_the_mac_bend_him_as_the_widget_does(self) -> None:
        self.assertEqual({age: fonts.tall(age) for age in score.AGES}, footing.living.TALL)


class Table(unittest.TestCase):
    def holds_the_score(self, age: str, row: dict) -> None:
        """What a table says of an age's films is what the score has now."""
        found, passage = ch.channels(age)
        found = {name: channel for name, channel in found.items() if name in row["channels"]}
        self.assertEqual({name: one.get("parts", []) for name, one in row["channels"].items()}, {name: fonts.parts(age, channel) for name, channel in found.items()})
        self.assertEqual({key: row[key] for key in ("answers", "moments")}, fonts.stretches(list(found.values())))
        self.assertEqual(row["passage"], passage)
        self.assertEqual(row["tall"], footing.living.TALL[age])


class Changes(unittest.TestCase):
    def test_who_goes_and_who_comes_are_where_passage_has_them(self) -> None:
        bake = SimpleNamespace(ages={age: {"passage": ch.channels(age)[1]} for age in score.AGES})
        every = [(one.goes, one.comes) for age in score.AGES for one in phone.changes(bake, age)]
        self.assertEqual(sorted(every), sorted((one, other) for one in score.AGES for other in score.AGES if one != other))
        for age in score.AGES:
            self.assertEqual([phone.steps(change) for change in phone.changes(bake, age)], [[], []])
        bake.ages["child"]["passage"]["comeUp"]["x"][-1] += 1
        self.assertEqual([len(phone.steps(change)) for change in phone.changes(bake, "child")], [1, 1])


@unittest.skipUnless(SHAPES, "no HarfBuzz")
class Bake(Table):
    """The child asleep, and the one who comes, in one light."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.folder = Path(tempfile.mkdtemp())
        cls.addClassCleanup(shutil.rmtree, cls.folder)
        cls.table = fonts.bake(cls.folder, ["child"], ["clear"], ["sleepAnswers", "arrive", "frames"])

    def test_what_a_phone_reads_is_the_film(self) -> None:
        self.assertEqual(phone.check(self.folder, 8), [])

    def test_the_table_is_the_contracts(self) -> None:
        self.assertEqual(self.table, json.loads((self.folder / fonts.TABLE).read_text(encoding="utf-8")))
        child = self.table["ages"]["child"]
        hours = [(row["hour"], row["hour"] + row["hours"] * (20 if row.get("parts") else 1)) for row in child["channels"].values()]
        self.assertTrue(all(before[1] <= then[0] for before, then in zip(hours, hours[1:])), hours)
        self.assertTrue(all(100 <= begins < ends <= 1000 for begins, ends in hours), hours)
        for name, row in child["channels"].items():
            self.assertLessEqual(row["widthPx"], row["heightPx"], name)
        wakes = score.read("child", "sleepAnswers").stretches[0]
        self.assertEqual(child["answers"], [{"name": "wakes", "order": 1, "from": "sleep", "channel": "sleepAnswers", "lead": 0, "act": wakes.act, "calm": wakes.calm}])
        self.holds_the_score("child", child)
        self.assertFalse(fonts.is_whole(self.table))

    def test_what_is_wrong_is_found(self) -> None:
        bake = phone.Bake(self.folder)
        said, found = phone.texts(bake, "child")
        self.assertEqual(said, [])
        arrive = bake.ages["child"]["channels"]["arrive"]
        with self.subTest("the hours of another channel"):
            arrive["hour"] += 1
            self.assertEqual(len(phone.texts(bake, "child")[0]), 2)               # his font, and the ground's
            arrive["hour"] -= 1
        with self.subTest("a tile that lies elsewhere"):
            arrive["originPx"][0] += 1
            self.assertTrue(phone.pictures_of(bake, "child", found)[0])
            arrive["originPx"][0] -= 1
        with self.subTest("a ground that lies elsewhere"):
            arrive["parts"][2]["place"] += 1
            self.assertEqual(len(phone.numbers(bake, "child")), 1)
            arrive["parts"][2]["place"] -= 1
        with self.subTest("a finger that looks for him where he is not"):
            tops = bake.ages["child"]["channels"]["sleepAnswers"]["tops"]
            before, tops["heights"] = tops["heights"], [0, 263, 0]
            self.assertEqual(len(phone.touched(bake, "child")), 1)
            tops["heights"] = before
        with self.subTest("somebody cut off at the picture's edge, or up in the sky's piece"):
            asleep = bake.ages["child"]["channels"]["sleepAnswers"]["originPx"]
            self.assertEqual(phone.room(bake, "child", found)[0], [])
            asleep[0] -= 400
            self.assertGreaterEqual(len(phone.room(bake, "child", found)[0]), 4 * 7)           # every road of every small widget
            asleep[0] += 400
        with self.subTest("a tile beside the place he stands at, on the screen"):
            arrive["originPx"][0] += phone.SQUARE
            self.assertTrue(phone.compare(bake, "child", found, 8)[0])
            arrive["originPx"][0] -= phone.SQUARE
        with self.subTest("a shutter of another second"):
            bake.table["once"]["second"] += 1
            self.assertEqual(len(phone.shutters(bake)), 1)


class Install(InAFolder):
    def test_a_bake_takes_the_place_of_the_fonts_there_were(self) -> None:
        out, folder = self.folder / "out", self.folder / "app" / fonts.FOLDER
        out.mkdir()
        folder.mkdir(parents=True)
        for name in fonts.PLISTS:
            (self.folder / "app" / name).parent.mkdir(exist_ok=True)
            shutil.copyfile(ROOT / name, self.folder / "app" / name)
        for name in ("drawn-clips.json", "LRDrawnLifeChildBlink0-Regular.ttf", "LRFilmChildSeat-Regular.ttf", "DrawnFilmView.swift"):
            (folder / name).write_text("former")
        (out / fonts.TABLE).write_text("{}")
        fonts.shutters(out)
        (out / "LRGroundChildClear-Regular.ttf").write_bytes(b"ground")
        mine = sorted(one.name for one in out.iterdir())
        for _ in range(2):                                              # a second time changes nothing
            fonts.install(out, self.folder / "app")
            self.assertEqual(sorted(one.name for one in folder.iterdir()), sorted([*mine, "DrawnFilmView.swift"]))
            for name in fonts.PLISTS:
                before, now = (plistlib.loads((root / name).read_bytes()) for root in (ROOT, self.folder / "app"))
                others = [one for one in before["UIAppFonts"] if not one.startswith(fonts.PREFIXES)]
                self.assertEqual(now.pop("UIAppFonts"), others + [one for one in mine if one.endswith(".ttf")])
                before.pop("UIAppFonts")
                self.assertEqual(now, before)


class Installed(Table):
    def test_the_apps_table_is_todays_score(self) -> None:
        """A change of the score reaches the widget by a new bake: this says when it was forgotten."""
        path = ROOT / fonts.FOLDER / fonts.TABLE
        if not path.is_file():
            self.skipTest("the film is not in the app yet")
        table = json.loads(path.read_text(encoding="utf-8"))
        self.assertTrue(fonts.is_whole(table))
        for age, row in table["ages"].items():
            self.holds_the_score(age, row)


if __name__ == "__main__":
    unittest.main()
