#!/usr/bin/env python3
"""Tests for the table of his life (tools/widget-bake/drawn-minutes/life.json) and its reader (life.py): the table fits together with the
packs there are, a pack that is not there is left out with what plays it, one that arrives plays by itself, and each check of the reader
catches the fault it is for. Standard library only.

    python3 -I tools/widget-bake/tests/test_life.py
"""
from __future__ import annotations

import copy
import json
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import life  # noqa: E402

ROOT = HERE.parent
#: The packs of drawn-actions that are cuts of drawings the app has played since December, and that the grown-up cannot stop without.
OLD_DRAWINGS = ("middle-stop", "middle-start", "child-stretch")


class Table(unittest.TestCase):
    """The table as it is committed."""

    def setUp(self):
        self.life = life.read()

    def test_every_age_walks_stands_sits_and_answers(self):
        for age in life.AGES:
            for posture in ("walk", "stand", "seat"):
                self.assertIn(f"{age}.{posture}", self.life.clips)
                for touch in range(1, 7):
                    self.assertIsNotNone(self.life.answer(age, touch, posture), f"{age}, touch {touch} on {posture}")
            self.assertGreaterEqual(len([row for row in self.life.scenes(age) if row["on"] == "walk"]), 2, "never the same scene twice in a row")

    def test_an_act_begins_and_ends_on_the_pictures_of_its_postures(self):
        """By name where the table names them; that the packs' own first and last picture are the postures' is the baker's to see."""
        for name, clip in self.life.clips.items():
            if clip.kind != "act" or clip.pictures[0].pack == clip.pictures[-1].pack:
                continue
            for posture, picture in ((clip.start, clip.pictures[0]), (clip.end, clip.pictures[-1])):
                if picture.pack != self.life.clips[f"{clip.age}.{posture}"].pictures[0].pack:
                    self.assertTrue(picture.pack.startswith("drawn-ages/"), f"{name}: {picture} for {posture}")

    def test_the_names_of_the_moves_that_home_has_are_kept(self):
        moves = json.loads((ROOT.parent / "drawn-moves" / "moves.json").read_text(encoding="utf-8"))["moves"]
        for name in moves:
            self.assertIn(name, self.life.table["clips"], "the app's Home and the widget call one action by one name")

    def test_a_pack_that_walks_on_keeps_the_walks_road(self):
        for name, clip in self.life.clips.items():
            if clip.start in ("walk", "faceWalk") and clip.end in ("walk", "faceWalk"):
                walk = self.life.clips[f"{clip.age}.walk"]
                self.assertEqual(clip.road, walk.road * (clip.frames // walk.frames), name)

    def test_a_sequences_numbers_count_its_pictures_as_they_are_played(self):
        """Drawn at 12 a second, played at 10: picture 42 of the drawn ones is in the middle of a step, picture 42 of the played ones stands."""
        entry = json.loads((ROOT / "drawn-sequences/sequences.json").read_text(encoding="utf-8"))["sequences"]
        for name in ("child.stop", "child.start", "child.yawn"):
            own = [picture for picture in self.life.clips[name].pictures if picture.pack.startswith("drawn-sequences/")]
            self.assertGreater(len(own), 20, name)
            for picture in own:
                played = entry[picture.pack.split("/")[1]]["played"]["frames"]
                self.assertEqual(life.frame_file(ROOT / picture.pack, picture.frame), ROOT / "drawn-sequences" / played[picture.frame])
        self.assertIsNone(life.frame_file(ROOT / "drawn-sequences/walkStopStretch", 100), "a hundred are played, 0 to 99")

    def test_every_age_looks_at_a_finger_and_answers_from_there(self):
        for age in life.AGES:
            for posture, look in self.life.table["looks"].items():
                self.assertEqual(self.life.look(age, posture), look, f"{age} on {posture}")
                for touch in range(1, 7):
                    steps = self.life.answer(age, touch, look)
                    self.assertEqual(self.life.clips[f"{age}.{steps[0]}"].start, look, f"{age}, touch {touch} on {look}")
            for posture in ("run", "knees", "sleep"):
                self.assertIsNone(self.life.look(age, posture))

    def test_what_nothing_plays_is_not_baked(self):
        """The packs of the first answers stay where they are; the widget carries what a scene plays, or the answer that is given."""
        played = self.life.played()
        for age in life.AGES:
            for name in ("walk", "faceWalk", "stop", "blink", "startle", "lookTrick", "glance"):
                self.assertIn(f"{age}.{name}", played)
            for name in ("trick", "enough", "waveWalk", "seatLaugh"):
                self.assertIn(f"{age}.{name}", self.life.clips)
                self.assertNotIn(f"{age}.{name}", played)


class Packs(unittest.TestCase):
    """The table with other packs under it than the repository's."""

    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.root = Path(self.folder.name)
        for name in ("drawn-ages", "drawn-frames", "drawn-sequences", "drawn-minutes"):
            (self.root / name).symlink_to(ROOT / name)
        (self.root / life.ACTIONS).mkdir()
        for name in OLD_DRAWINGS:
            (self.root / life.ACTIONS / name).symlink_to(ROOT / life.ACTIONS / name)

    def tearDown(self):
        self.folder.cleanup()

    def pack(self, name: str, first: str, last: str, frames: int, pictures: int | None = None, **other):
        """`pictures`: as many as an act of `frames` has; a loop has one for every frame, a rest one."""
        folder = self.root / life.ACTIONS / name
        folder.mkdir()
        count = frames + 1 if pictures is None else pictures
        build = {"from": first, "to": last, "frames": count, "fps": 10, "pxPerUnit": 0.48, "footTravelPxPerFrame": [4.8] * frames}
        (folder / "build.json").write_text(json.dumps({**build, **other}), encoding="utf-8")
        for number in range(count):
            (folder / f"frame-{number:03d}.webp").write_bytes(b"")

    def test_it_is_whole_without_the_new_drawings(self):
        table = life.read(root=self.root)
        self.assertNotIn("child.waveWalk", table.clips)
        self.assertEqual(table.answer("child", 1, "walk")[0], "stop")
        self.assertNotIn("glance", [row["name"] for row in table.scenes("child")])

    def test_a_pack_that_arrives_plays_by_itself(self):
        self.pack("old-wave-walk", "W", "W", 30)
        self.pack("old-trick", "S", "S", 24)
        table = life.read(root=self.root)
        self.assertEqual(table.answer("old", 1, "walk"), ["waveWalk"])
        self.assertEqual(table.answer("old", 3, "walk"), ["stop", 4, "trick"])
        self.assertEqual(table.answer("old", 3, "stand"), ["trick"])
        self.assertEqual(table.clips["old.trick"].frames, 24)
        self.assertEqual(table.clips["old.trick"].road, (10.0,) * 24)
        self.assertEqual(len(table.clips["old.trick"].pictures), 25)

    def test_he_looks_at_a_finger_once_the_look_and_an_answer_from_it_are_drawn(self):
        self.pack("old-startle", "W", "S", 30)
        self.pack("old-face-walk", "faceWalk", "faceWalk", 15, pictures=15)
        table = life.read(root=self.root)
        self.assertEqual((table.clips["old.faceWalk"].kind, table.clips["old.faceWalk"].frames), ("loop", 15))
        self.assertIsNone(table.look("old", "walk"), "he would look and have nothing to say")
        self.assertEqual(table.answer("old", 1, "walk")[0], "stop", "nobody who has seen a finger come starts at it")
        self.pack("old-look-wave-walk", "faceWalk", "W", 30)
        self.pack("old-face-stand", "faceStand", "faceStand", 0, pictures=1)
        table = life.read(root=self.root)
        self.assertEqual((table.look("old", "walk"), table.look("old", "stand"), table.look("child", "walk")), ("faceWalk", None, None))
        self.assertEqual(table.answer("old", 1, "faceWalk"), ["lookWaveWalk"])
        self.assertEqual(table.answer("old", 1, "walk"), ["startle"])
        self.assertEqual(table.clips["old.lookWaveWalk"].road, table.clips["old.walk"].road * 2)

    def test_a_look_goes_on_where_its_posture_was(self):
        self.pack("old-face-walk", "faceWalk", "faceWalk", 10, pictures=10)
        with self.assertRaises(life.Fault) as caught:
            life.read(root=self.root)
        self.assertIn("old.faceWalk: a loop of 10 frames beside old.walk, a loop of 15", str(caught.exception))

    def test_it_is_whole_without_the_childs_lids(self):
        (self.root / "drawn-minutes").unlink()
        (self.root / "drawn-minutes").mkdir()
        table = life.read(root=self.root)
        for name in ("child.sleep", "child.blink", "child.seatBlink", "child.doze", "child.wake"):
            self.assertNotIn(name, table.clips)
        self.assertEqual(table.missing["child.doze"], "the folder drawn-minutes/child-seat-lids is not there")
        # He still answers wherever he is.
        self.assertEqual(table.answer("child", 1, "walk"), ["stop", 20, "start"])
        self.assertEqual(table.answer("child", 1, "stand"), ["yawn"])
        self.assertEqual(table.answer("child", 1, "seat"), ["seatYawn"])
        self.assertIsNotNone(table.answer("middle", 1, "seat"))

    def test_a_pack_that_does_not_fit_is_a_fault(self):
        for name, arguments, said in (
            ("child-trick", ("S", "W", 20), "goes from stand to walk"),
            ("middle-wave-walk", ("W", "W", 25), "not a whole number of the walk's 10"),
        ):
            self.pack(name, *arguments)
            with self.assertRaises(life.Fault) as caught:
                life.read(root=self.root)
            self.assertIn(said, str(caught.exception))
            for file in (self.root / life.ACTIONS / name).iterdir():
                file.unlink()
            (self.root / life.ACTIONS / name).rmdir()
        self.pack("child-trick", "S", "S", 20, fps=30)
        with self.assertRaises(life.Fault) as caught:
            life.read(root=self.root)
        self.assertIn("30 pictures a second", str(caught.exception))
        (self.root / life.ACTIONS / "child-trick" / "frame-007.webp").unlink()
        with self.assertRaises(life.Fault) as caught:
            life.read(root=self.root)
        self.assertIn("does not hold the pictures [7]", str(caught.exception))


class Faults(unittest.TestCase):
    """Each check finds the fault it is for, put into the committed table."""

    def setUp(self):
        self.table = json.loads(life.LIFE.read_text(encoding="utf-8"))

    def faults(self, change) -> str:
        table = copy.deepcopy(self.table)
        change(table)
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "life.json"
            path.write_text(json.dumps(table), encoding="utf-8")
            with self.assertRaises(life.Fault) as caught:
                life.read(path)
        return "\n".join(caught.exception.faults)

    def scene(self, table: dict, name: str) -> dict:
        return next(row for row in table["scenes"] if row["name"] == name)

    def test_another_format(self):
        self.assertIn("format", self.faults(lambda t: t.update(version=2)))

    def test_a_scene_that_leaves_him_where_he_did_not_begin(self):
        self.assertIn("scene look: begins in walk and leaves child in stand", self.faults(lambda t: self.scene(t, "look").update(steps=["stop"])))

    def test_a_clip_that_begins_where_he_is_not(self):
        self.assertIn(
            "scene look: start begins in stand, child is in walk", self.faults(lambda t: self.scene(t, "look").update(steps=["start"]))
        )

    def test_a_clip_that_no_age_has(self):
        self.assertIn("child has no clip dance", self.faults(lambda t: self.scene(t, "stretch").update(steps=["stop", 4, "dance", 4, "start"])))

    def test_a_stay_that_is_no_stay(self):
        for steps in (["stop", [9, 4], "start"], ["stop", 4, 4, "start"], [4, "stop", "start"], ["stop", 0, "start"]):
            self.assertIn("a stay of", self.faults(lambda t, s=steps: self.scene(t, "look").update(steps=s)), str(steps))
        self.assertIn("ends in a stay", self.faults(lambda t: self.scene(t, "look").update(steps=["stop", 4, "start", 4])))

    def test_a_loop_out_of_step_with_the_minute(self):
        def longer(table):
            table["clips"]["old.walk"].update(frames=16, road=[1.0] * 16, take=list(range(16)))
        self.assertIn("a loop of 16 frames does not go into a minute", self.faults(longer))

    def test_pictures_and_road_for_every_frame(self):
        self.assertIn("23 pictures for a act of 23 frames", self.faults(lambda t: t["clips"]["child.stop"]["take"].pop(3)))
        self.assertIn("22 pieces of road for 23 frames", self.faults(lambda t: t["clips"]["child.stop"]["road"].pop(3)))

    def test_a_picture_of_a_clip_that_is_not_there(self):
        def lost(table):
            table["clips"]["child.stop"]["take"][0] = "child.walks:0"
        self.assertIn("no picture child.walks:0", self.faults(lost))

    def test_what_comes_with_the_pack_is_not_said_twice(self):
        self.assertIn("frames come with the pack child-trick", self.faults(lambda t: t["clips"]["child.trick"].update(frames=20)))

    def test_a_touch_without_an_answer(self):
        def silent(table):
            table["answers"] = [row for row in table["answers"] if row["on"] != "seat"]
        self.assertIn("old: no answer to a touch on seat", self.faults(silent))

    def test_a_look_without_an_answer(self):
        def silent(table):
            table["answers"] = [row for row in table["answers"] if row["on"] != "faceWalk"]
        self.assertIn("child: no answer to a touch on faceWalk", self.faults(silent))

    def test_a_look_that_is_no_posture(self):
        self.assertIn("look wink out of walk: no such postures", self.faults(lambda t: t["looks"].update(walk="wink")))
        self.assertIn("no looks", self.faults(lambda t: t.pop("looks")))

    def test_an_answer_that_begins_before_it_can_be_seen(self):
        self.assertIn("touch: margin 0", self.faults(lambda t: t["touch"].update(margin=0)))
        self.assertIn("touch: margin None", self.faults(lambda t: t["touch"].pop("margin")))

    def test_a_greeting_that_is_the_same_twice_running(self):
        for orders, fault in (
            ([[1, 2], [2, 1], [1, 3]], "touch: orders [[1, 2], [2, 1], [1, 3]]: he would greet you the same way twice running"),
            ([[1, 5]], "touch: orders [[1, 5]]"), ([[1, 1]], "touch: orders [[1, 1]]"), ([[]], "touch: orders [[]]"), ([], "touch: orders []"),
        ):
            self.assertIn(fault, self.faults(lambda t, orders=orders: t["touch"].update(orders=orders)))
        self.assertIn("touch: orders []", self.faults(lambda t: t["touch"].pop("orders")))

    def test_a_picture_that_no_folder_holds(self):
        def lost(table):
            table["clips"]["old.stop"]["take"][5] = 999
        self.assertIn("old.stop: drawn-ages/trans-old-stop has no picture 999", self.faults(lost))

    def test_a_day_out_of_order(self):
        self.assertIn("day:", self.faults(lambda t: t["day"].update(evening=5)))


if __name__ == "__main__":
    unittest.main()
