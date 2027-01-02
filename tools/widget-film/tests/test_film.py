#!/usr/bin/env python3
"""Tests for the one film (tools/widget-film/score.py, check.py, passage.py): a cut is found where there was one, the pages keep the rules, the ground
runs evenly, no picture is doubled at a seam, and nobody slides over the ground when the person changes. Needs numpy and Pillow (the environment of
tools/widget-bake/bake.sh).

    python -I -B tools/widget-film/tests/test_film.py
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import chapters  # noqa: E402
import check  # noqa: E402
import passage  # noqa: E402
import score  # noqa: E402
import strip  # noqa: E402

#: The older man's stop as it was until 1 January 2027, around its cut: drawing 33 and 36 are two sources apart, the cane fell from before him to his side
#: and the far hand came out of nothing. Nobody had seen it in the sum of the picture. By drawing: the offset.
FORMER_STOP = {24: 2, 27: 2, 30: 2, 33: 3, 36: 3, 39: 2, 42: 3, 45: 4, 48: 5}


def steps(found: list[check.Jump]) -> set[tuple[str, str]]:
    return {(jump.one, jump.other) for jump in found}


class Seams(unittest.TestCase):
    def test_the_older_mans_former_cut_is_found(self) -> None:
        foot = score.library("old").foot
        shots = []
        for number, offset in FORMER_STOP.items():
            picture = foot.picture(f"stop.{number:03d}")
            shots.append(score.Shot(f"stop.{number:03d}", picture.pack, picture.frame, offset))
        self.assertEqual(steps(check.jumps("old", shots)), {("stop.033", "stop.036")})

    def test_drawings_left_out_are_found(self) -> None:
        for age, word, left, out in (("old", "stop", 8, 2), ("old", "sit", 10, 3), ("middle", "stop", 6, 2), ("middle", "sit", 6, 3), ("child", "stop", 4, 2)):
            with self.subTest(age=age, word=word):
                clip = score.library(age).clip(word)
                shots = [*clip.shots[:left], *clip.shots[left + out:], clip.last]
                self.assertIn((shots[left - 1].name, shots[left].name), steps(check.jumps(age, shots)))

    def test_every_walk_stop_and_setting_off_has_been_looked_at(self) -> None:
        for age in score.AGES:
            self.assertEqual(check.seams(age, ["walk", "stop", "start"]), [], age)


class Films(unittest.TestCase):
    def test_every_page_keeps_the_rules(self) -> None:
        for age in score.AGES:
            for channel in score.channels(age):
                self.assertEqual(score.faults(score.read(age, channel)), [], f"{age}.{channel}")

    def test_the_ground_runs_evenly(self) -> None:
        for age in score.AGES:
            for made in check.films(age):
                self.assertEqual(check.uneven(made), [], f"{age}.{made.channel}")

    def test_no_picture_is_doubled_or_left_out_at_a_seam(self) -> None:
        for age in score.AGES:
            walk = [shot.name for shot in score.library(age).clip("walk").shots]
            for made in check.films(age):
                for part, other in zip(made.parts, [*made.parts[1:], made.parts[0]]):
                    last, first = made.shots[part.at + part.long - 1], made.shots[other.at]
                    if "rest" not in (part.kind, other.kind):
                        self.assertNotEqual(last.name, first.name, f"{age}.{made.channel}, {part.name} > {other.name}")
                    if part.kind == other.kind == "walk" or part.kind == "walk" and other.walks:
                        self.assertEqual(walk[(walk.index(last.name) + 1) % len(walk)], first.name, f"{age}.{made.channel}, {part.name} > {other.name}")

    def test_words_that_do_not_fit_are_refused(self) -> None:
        for words in ("10, start, walk 3, stop", "10, lookUpWalk", "10, start, walk 5, steps 3, lookUpWalk, steps 7, stop", "10, start, walk 2, 10, stop", "10, flies"):
            with self.subTest(words=words), self.assertRaises((ValueError, KeyError)):
                score.film("middle", "words", score.phrases(words))


class Dashes(unittest.TestCase):
    def test_the_dashes_of_a_road_not_known_join_and_are_the_same_for_all(self) -> None:
        """One length of dash and one gap in every widget at a rest, whoever stands there, and no gap or dash of another kind where the strip begins again."""
        rows = {age: strip.dashes(score.library(age).foot.strip)[int(strip.LINE)] > 0.5 for age in score.AGES}
        for age, row in rows.items():
            self.assertTrue((row[:strip.SAME] == rows["child"][:strip.SAME]).all(), age)
            ends = [n for n in range(len(row)) if row[n] != row[n - 1]]
            long = sorted({(b - a) % len(row) for a, b in zip(ends[::2], ends[1::2])} | {(b - a) % len(row) for a, b in zip(ends[1::2], [*ends[2::2], ends[0]])})
            self.assertTrue(all(5 <= one <= 25 for one in long), f"{age}: {long}")

    def test_dashes_melt_where_the_eye_would_see_them_go_the_wrong_way(self) -> None:
        for age in score.AGES:
            pace = score.library(age).foot.pace
            self.assertEqual(strip.melts(age, pace / 2), pace > strip.EVERY / 2, age)
            self.assertFalse(strip.melts(age, 0), age)


class Passages(unittest.TestCase):
    def test_nobody_slides_when_the_person_changes(self) -> None:
        """Who is in the picture goes along it by his own step less what the ground goes back, and who stands goes back with the ground: to the pixel."""
        edges = (270, 400)
        for made in (passage.passes("old", "child", edges), passage.follows("child", "old", edges), passage.passes("old", "middle", edges), passage.follows("middle", "old", edges)):
            for one, other in zip(made, made[1:]):
                after = {age: (shot, x) for age, shot, x in other.people}
                for age, shot, x in one.people:
                    if age not in after:
                        continue
                    clips = [score.library(age).clip(word) for word in ("walk", "start")]
                    own = {road for clip in clips for step, road in zip(clip.shots, clip.ground) if step == shot}
                    strides = {0} if shot.name == after[age][0].name else own
                    self.assertIn(after[age][1] - x + one.speed, strides, f"{age} in {shot.name}")

    def test_the_ground_gathers_speed_without_a_jerk(self) -> None:
        for age in score.AGES:
            speeds = [speed for speed in passage.coming(age, 300).speeds if speed] + [score.library(age).foot.pace]
            self.assertEqual(speeds, sorted(speeds), age)
            self.assertLessEqual(max(b - a for a, b in zip(speeds, speeds[1:])), 4, f"{age}: {speeds}")


if __name__ == "__main__":
    unittest.main()
