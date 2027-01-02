#!/usr/bin/env python3
"""Tests for the one film (tools/widget-film/score.py, rules.py, check.py, passage.py): a cut is found where there was one, the pages keep the rules and the
rules find what breaks them, the ground runs evenly, no picture is doubled at a seam, and nobody slides over the ground when the person changes. Needs
numpy and Pillow (the environment of tools/widget-bake/bake.sh).

    python -I -B tools/widget-film/tests/test_film.py
"""
from __future__ import annotations

import sys
import unittest
from dataclasses import replace
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import chapters  # noqa: E402
import check  # noqa: E402
import film  # noqa: E402
import passage  # noqa: E402
import rules  # noqa: E402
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
                self.assertEqual(rules.faults(score.read(age, channel)), [], f"{age}.{channel}")

    def test_the_ground_runs_evenly(self) -> None:
        for age in score.AGES:
            for made in check.films(age):
                self.assertEqual(check.uneven(made), [], f"{age}.{made.channel}")

    def test_no_picture_is_doubled_or_left_out_at_a_seam(self) -> None:
        for age in score.AGES:
            walk = [shot.name for shot in score.library(age).clip("walk").shots]
            for made in check.films(age):
                for part, other in zip(made.parts, [*made.parts[1:], made.parts[0]]):
                    if part.at + part.long - 1 in made.ends:
                        continue
                    last, first = made.shots[part.at + part.long - 1], made.shots[other.at]
                    if "rest" not in (part.kind, other.kind) and first != score.NOBODY:
                        self.assertNotEqual(last.name, first.name, f"{age}.{made.channel}, {part.name} > {other.name}")
                    if part.kind == other.kind == "walk" or part.kind == "walk" and other.walks:
                        self.assertEqual(walk[(walk.index(last.name) + 1) % len(walk)], first.name, f"{age}.{made.channel}, {part.name} > {other.name}")

    def test_words_that_do_not_fit_are_refused(self) -> None:
        for words in ("10, start, walk 3, stop", "10, lookUpWalk", "10, start, walk 5, steps 3, lookUpWalk, steps 7, stop", "10, start, walk 2, 10, stop", "10, flies"):
            with self.subTest(words=words), self.assertRaises((ValueError, KeyError)):
                score.film("middle", "words", score.phrases(words))


class Stretches(unittest.TestCase):
    """The answers to a finger and the moments of the day."""
    WAVES = "\n".join(f"# answer: wave {order}\nwalk 3, waveWalk, walk *, stop, 4, sit, 150\n" for order in (1, 2, 3))

    def test_an_answer_out_of_the_walk_comes_once_over_every_place_of_the_ground(self) -> None:
        for age in score.AGES:
            waves = self.WAVES.replace("stop, 4, sit", "stopShort, 3, sit") if age == "old" else self.WAVES       # (he always stops short)
            foot, made = score.library(age).foot, score.apart(age, "walkAnswers", waves)
            self.assertEqual(len({(one.order, one.place) for one in made.stretches}), 3 * foot.strip // foot.round, age)
            self.assertEqual(rules.faults(made), [], age)
            for one in made.stretches:
                self.assertEqual((made.places[one.calm], made.shots[one.calm].name, made.shots[one.act].name, one.act - one.at),
                                 (0, "seat", "walk.00", 3 * len(foot.takes["walk"])), f"{age}, from {one.place}")
            self.assertIn(len(made) / 600, score.ROUND, age)
            self.assertEqual(len(made.ends), len(made.stretches), age)

    def test_what_is_wrong_with_an_answer_is_found(self) -> None:
        for order, words, told in ((1, "walk 2, waveWalk, walk *, stop, 4, sit, 150", "a lead-in of 2.0 s"), (1, "walk 3, waveWalk, walk *, stop, 4, sit, 45", "ends with seat for 4.5 s"),
                                   (1, "walk 3, waveWalk, walk *, stop, 150", "ends with stand"), (1, "walk 3, stop, 7, start, walk *, stop, 4, sit, 150", "a bare stop"),
                                   (1, "walk 3, stop, trick, 7, start, walk *, stop, 4, sit, 150", "trick at 0:05.3 comes too late after the finger"),
                                   (1, "walk 3, stopShort, 1, trick, 7, start, walk *, stop, 4, sit, 150", "comes too late after the finger"),
                                   (5, "walk 3, waveWalk, walk *, stop, 4, sit, 150", "touch 4 is answered over 0 places")):
            # (The last rest goes on to the end of a minute: so the others stand behind it.)
            with self.subTest(words=words):
                self.assertIn(told, "\n".join(rules.faults(score.apart("child", "walkAnswers", f"# answer: wave {order}\n{words}\n{self.WAVES}"))))

    def test_the_moments_have_the_names_the_widget_reads(self) -> None:
        """Section 5 of the plan names them, and the widget reads no other; each can begin on the seat, where alone the day finds him while he walks."""
        names = {"up", "upShort", "workoutOver", "energyDrops", "saidGood", "saidTired", "asleep"}
        for age in score.AGES:
            found = score.read(age, "moments").stretches
            self.assertLessEqual({one.name for one in found}, names, age)
            for name in {one.name for one in found}:
                self.assertIn("sleep" if name.startswith("up") else "seat", {one.posture for one in found if one.name == name}, f"{age}, {name}")

    def test_who_runs_longer_runs_the_dashs_own_steps(self) -> None:
        shelf = score.library("child")
        dash, steps = shelf.clip("dashWalk"), len(shelf.clip("walk").shots)
        for word in ("dashLongWalk", "runWalk", "runs"):
            clip = shelf.clip(word)
            self.assertEqual({shot.name for shot in clip.shots}, {shot.name for shot in dash.shots}, word)
            self.assertEqual((len(clip.shots) - len(dash.shots)) % 7, 0, word)
            self.assertEqual(sum(clip.ground) % shelf.foot.round, 0, f"{word}: the ground lies elsewhere in the walk after it")
            self.assertEqual(len(clip.shots), len(clip.ground), word)
            self.assertEqual(steps, 10)
            self.assertEqual(check.standing("child", [word]), [], word)

    def test_who_has_run_brakes_at_once_and_his_shoes_stand(self) -> None:
        """A short stop with places and a ground of its own: always slower, for the child a whole round less than the other stop, and no shoe slides in it or at the join before it."""
        for age, rounds in (("child", 1), ("middle", 0)):
            shelf = score.library(age)
            stop, whole = shelf.clip("stopShort"), shelf.clip("stop")
            self.assertEqual(sum(whole.ground) - sum(stop.ground), rounds * shelf.foot.round, age)
            self.assertEqual(list(stop.ground), sorted(stop.ground, reverse=True), age)
            self.assertLessEqual(len(stop.shots), 10, age)
            self.assertEqual(check.braking(age), [], age)
            beside = tuple(replace(shot, offset=shot.offset + 4 * (n == 4)) for n, shot in enumerate(stop.shots))
            self.assertIn("the shoe slides", "\n".join(check.braking(age, replace(stop, shots=beside))), age)


class Rules(unittest.TestCase):
    def found(self, words: str, channel: str = "walk", age: str = "child") -> str:
        """What the rules say of a made-up page (but for its length)."""
        return "\n".join(one for one in rules.faults(score.film(age, channel, score.phrases(words))) if "minutes" not in one)

    def test_a_scene_is_read_with_its_cause(self) -> None:
        made = score.film("child", "walk", score.phrases("4, sit, 120, rise, 4, stretch, 5, start, walk 8, dashWalk, walk 2, dashWalk, walk 13, dashLongWalk, walk 8, stop\n"
                                                         "5, yawn, 4, start, walk 4, dashWalk, stopShort\n3, kneesRestUp, 5, start, walk 8, stop"))
        found = rules.scenes(made)
        self.assertEqual([scene.does for scene in found], ["dashWalk dashWalk", "dashLongWalk", "yawn", "dashWalk kneesRestUp", "sit stretch"])
        self.assertEqual([scene.before for scene in found], [80, 130, 80, 40, 80])
        self.assertEqual([scene.long - scene.stopped for scene in found], [80, 51, 0, 30, 0])
        self.assertEqual(rules.seats(made), [(4 + 32, 120)])

    def test_what_a_run_has_brought_comes_at_once(self) -> None:
        for words, told in (("3, kneesRestUp, 5, start, walk 10, dashWalk, stopShort", ""), ("3, sit, 120, rise, 5, start, walk 10, dashWalk, stopShort", ""),
                            ("2, kneesRestUp, 5, start, walk 10, dashWalk, stopShort", "he stands for 0.2 s after the stop, and no finger finds him there"),
                            ("kneesRestUp, 5, start, walk 10, dashWalk, stopShort", "he stands for 0.0 s after the stop, and no finger finds him there"),
                            ("4, kneesRestUp, 5, start, walk 10, dashWalk, stopShort", "kneesRestUp at 0:00.4 comes too long after the run"),
                            ("3, kneesRestUp, 5, start, walk 9, dashWalk, stop", "kneesRestUp at 0:00.3 comes too long after the run"),
                            ("3, kneesRestUp, 5, start, walk 8, dashWalk, walk, stop", "kneesRestUp at 0:00.3, and he has not just run"),
                            ("4, sit, 120, rise, 5, start, walk 10, dashWalk, stopShort", "sit at 0:00.4 comes too long after the run"),
                            ("5, start, walk 9, dashWalk, stop", "a bare stop")):
            with self.subTest(words=words):
                found = [one for one in self.found(words).splitlines() if "run" in one or "stop at" in one or "finger" in one]
                self.assertIn(told, "\n".join(found))
                self.assertEqual(bool(told), bool(found), found)

    def test_no_run_is_like_the_last_one(self) -> None:
        short, long, twice = "dashWalk", "dashLongWalk", "dashWalk dashWalk"
        self.assertTrue(rules.alike([short, "sit", short + " kneesRestUp"], 3))
        self.assertFalse(rules.alike([short, "sit", long + " kneesRestUp", twice], 3))
        self.assertFalse(rules.alike([short, short], 2))
        self.assertTrue(rules.alike([short, short, "sit", short], 2))
        self.assertFalse(rules.alike([short] * 9, 1))

    def test_every_page_is_full_and_has_no_pulse(self) -> None:
        """Two scenes a minute and more on a fine day, and three in two minutes on a tired one and with the older man; three looks of ten seconds in four with something in
        them; and no length of a run in more than two scenes of five."""
        for age in score.AGES:
            for channel in set(rules.ROTA) & set(score.channels(age)):
                made = score.read(age, channel)
                found = rules.scenes(made)
                with self.subTest(page=f"{age}.{channel}"):
                    self.assertGreaterEqual(len(found) * 600 / len(made), 1.5 if channel == "walkTired" or age == "old" else 2)
                    self.assertGreater(rules.glances(made), 0.75)
                    runs = [" ".join(rules.acts(scene.does)[0]) for scene in found]
                    self.assertLess(max((runs.count(run) for run in set(runs) if run), default=0) / len(found), 0.4)

    def test_the_hand_at_his_waist_comes_out_of_the_knees(self) -> None:
        """He straightens up, and the hand is there; by itself, after a run or after a rest it is a shop dummy's. Once he has got up from the seat he may, too."""
        for words, told in (("3, kneesRest, waist, 3, start, walk 7, jogWalk, stopShort", ""), ("4, sit, 160, rise, 4, waist, 3, start, walk 12, stop", ""),
                            ("3, kneesRest, 3, waist, 3, start, walk 7, jogWalk, stopShort", "waits after kneesRest"),
                            ("3, waist, 3, start, walk 7, jogWalk, stopShort", "waist at 0:00.3, and nothing has made him"),
                            ("3, waist, 3, start, walk 12, stop", "waist at 0:00.3, and nothing has made him"),
                            ("3, kneesRest, stretch, 3, start, walk 7, jogWalk, stopShort", "stretch follows kneesRest at once")):
            with self.subTest(words=words):
                found = [one for one in self.found(words, age="middle").splitlines() if "nothing has made" in one or "waits" in one or "at once" in one]
                self.assertIn(told, "\n".join(found))
                self.assertEqual(bool(told), bool(found), found)

    def test_the_older_man_stops_short_and_a_finger_finds_him(self) -> None:
        """He leans on his cane and sits down three tenths after he stands, and sets off three tenths after it: no longer, and no sooner."""
        for words, told in (("3, caneRest, 3, start, walk 6, stopShort", ""), ("3, sit, 100, rise, 3, start, walk 6, stopShort", ""),
                            ("3, caneRest, 3, start, walk 6, stop", "nothing moves"), ("caneRest, 3, start, walk 6, stopShort", "no finger finds him"),
                            ("5, caneRest, 3, start, walk 6, stopShort", "he stands for 0.5 s"),
                            ("3, caneRest, 7, start, walk 6, stopShort", "he stands for 0.7 s at"), ("3, sit, 100, rise, 1, start, walk 6, stopShort", "he stands for 0.1 s")):
            with self.subTest(words=words):
                found = [one for one in self.found(words, age="old").splitlines() if "nothing moves" in one or "he stands" in one]
                self.assertIn(told, "\n".join(found))
                self.assertEqual(bool(told), bool(found), found)

    def test_a_picture_that_seems_to_have_stuck_is_found(self) -> None:
        """The rest between two things, with the still pictures beside it."""
        for age, words, long in (("middle", "5, sit, 100, rise, 3, stretch, 5, start, walk 12, stop", None), ("middle", "8, sit, 100, rise, 3, stretch, 5, start, walk 12, stop", "1.1"),
                                 ("old", "3, caneRest, 3, start, walk 6, stopShort", None), ("old", "3, caneRest, 8, start, walk 6, stop", "1.1"),
                                 ("old", "3, deepBreath, 3, start, walk 6, stopShort", None), ("old", "3, deepBreath, 8, start, walk 6, stop", "0.9")):
            with self.subTest(words=words):
                found = check.hushed(score.film(age, "walk", score.phrases(words)))
                self.assertEqual([one.split(" for ")[1].split(" s at ")[0] for one in found], [long] if long else [], found)
        breath = score.library("old").clip("deepBreath").shots
        steps = [sum(check.changed("old", one, other)) for one, other in zip(breath, breath[1:])]
        self.assertLess(max(steps[1:11]), check.SEEN, "he breathes in so slowly that no tenth of it shows")

    def test_nobody_stands_like_a_post_after_a_run(self) -> None:
        """The last pictures of the stop, the rest, and the first pictures of what he does, in which he looks as he does when he stands."""
        for age, words, long in (("child", "3, kneesRestUp, 3, start, walk 10, dashWalk, stopShort", None), ("child", "6, kneesRestUp, 3, start, walk 10, dashWalk, stopShort", "0.7"),
                                 ("middle", "3, kneesRest, 3, start, walk 7, jogWalk, stopShort", None), ("middle", "5, kneesRest, 3, start, walk 7, jogWalk, stopShort", "0.6"),
                                 ("old", "3, caneRest, 3, start, walk 6, stopShort", None), ("old", "5, caneRest, 3, start, walk 6, stopShort", "0.7")):
            with self.subTest(words=words):
                found = check.posted(score.film(age, "walk", score.phrases(words)))
                self.assertEqual([one.split(" for ")[1].split(" s at ")[0] for one in found], [long] if long else [], found)
        whole = score.library("middle").clip("stop")
        self.assertGreater(sum(sum(check.changed("middle", whole.last, shot)) < check.ALIKE for shot in whole.shots), 2, "the whole stop ends in pictures like the stand")

    def test_an_answer_out_of_a_rest_shows_within_half_a_second(self) -> None:
        for age in score.AGES:
            for made in (score.read(age, channel) for channel in ("walkAnswers", "seatAnswers", "sleepAnswers")):
                self.assertEqual(check.late(made), [], f"{age}.{made.channel}")
                one = next(one for one in made.stretches if one.posture != "walk")
                shots = list(made.shots)
                shots[one.act:one.act] = [shots[one.act - 1]] * check.POST                                          # (for half a second more nothing stirs)
                found = check.late(replace(made, shots=[*shots[:one.calm], *shots[one.calm + check.POST:]]))
                self.assertEqual(["nothing stirs for" in line for line in found], [True], f"{age}.{made.channel}")

    def test_what_has_no_cause_is_found(self) -> None:
        for words, told in (("6, start, walk 8, stop", "a bare stop"), ("5, yawn, 4, start, walk 8, stop", "yawn at"),
                            ("5, stretch, 4, start, walk 8, stop", "stretch at"), ("4, lookFar, 4, start, walk 8, stop", "lookFar at")):
            with self.subTest(words=words):
                self.assertRegex(self.found(words), f"{told}.* is not on the list")

    def test_what_is_too_long_or_too_soon_is_found(self) -> None:
        for words, told in (("4, sit, 120, rise, 5, start, walk 32, stop", "32.0 s of plain walk"), ("4, sit, 130, rise, 5, start, walk 8, stop", "he sits for 13.0 s"),
                            ("4, sit, 120, rise, 30, start, walk 8, stop", "he stands for 3.0 s"), ("4, sit, 120, rise, 5, start, walk 8, stop", "sit at 0:00.4, and again after"),
                            ("4, sit, 120, rise, 5, start, walk 2, stop", "2.0 s of plain walk"), ("4, sit, 120, rise, 5, start, walk 3, dashWalk, walk 9, dashWalk, walk 4, stop", "and dashWalk after"),
                            ("4, sit, 120, rise, 5, start, walk 3, dashWalk, walk 9, dashWalk, walk 4, stop", "as the last time he ran"),
                            ("4, sit, 120, rise, 5, start, walk 2, stop", "he is stopped for")):
            with self.subTest(words=words):
                self.assertIn(told, self.found(words))

    def test_what_he_does_on_the_seat_is_read_and_judged(self) -> None:
        words = "250, rise, 3, stretch, 15, sit\n200, seatBlink, 20, rise, 5, start, walk 2, stop, 4, sit\n290, rise, 3, stretch, 15, sit"
        made = score.film("child", "seat", score.phrases(words))
        self.assertEqual([does for _, _, does in rules.things(made)], ["stretch", "walk", "stretch"])
        self.assertEqual(self.found(words, "seat"), "")
        for other, told in ((words.replace("290", "320"), "32.0 s on the seat"), (words.replace("250", "285").replace("200, seatBlink, 20", "288"), "a beat"),
                            (words.replace("3, stretch, 15", "15"), "getting up for nothing"), (words.replace("stretch, 15", "stretch, 5"), "nobody can come")):
            with self.subTest(told=told):
                self.assertIn(told, self.found(other, "seat"))

    def test_going_to_and_fro_between_two_things_is_found(self) -> None:
        self.assertTrue(rules.to_and_fro(["dashWalk kneesRest", "sit stretch"] * 4))
        self.assertTrue(rules.to_and_fro(["dashWalk kneesRest", "dashWalk", "sit stretch", "dashWalk"] * 4))
        self.assertFalse(rules.to_and_fro(["dashWalk kneesRest", "sit stretch"] * 3))
        self.assertFalse(rules.to_and_fro(["dashWalk kneesRest", "sit stretch", "dashWalk kneesRest", "sit stretch", "sit"] * 3))

    def test_no_scene_comes_twice_running(self) -> None:
        twice = "3, yawn, 3, start, walk 6, stop\n3, yawn, 3, start, walk 6, stop\n4, sit, 200, rise, 4, start, walk 6, stop"
        self.assertIn("and the same again at the next stop", self.found(twice, age="old"))

    def test_the_same_act_too_soon_is_found_whatever_else_he_does_there(self) -> None:
        """He draws a breath, sits down at the next stop, gets up and draws another one, 38 s after the first: that is too soon for a breath, though not for a seat."""
        words = "3, sit, 100, rise, 3, deepBreath, 3, start, walk {}, stopShort\n3, sit, 110, rise, 3, start, walk 15, stopShort\n3, deepBreath, 3, start, walk {}, stopShort"
        self.assertRegex(self.found(words.format(15, 6), age="old"), r"deepBreath at \S+, and again after 38\.")
        self.assertNotIn("and again after", self.found(words.format(6, 15), age="old"))

    def test_looks_at_the_film_are_counted(self) -> None:
        """One look of ten seconds at a minute of plain walking with four seconds of something in it sees it in a fifth of all cases, and a little more."""
        made = score.Film("child", "walk", shots=[score.library("child").rest("stand")] * 600, parts=[score.Part(0, 560, "walk", "walk"), score.Part(560, 40, "act", "yawn")])
        self.assertAlmostEqual(rules.glances(made), (100 + 40 - 2 * 10 + 1) / 600)
        made.parts[1] = score.Part(560, 40, "act", "blinkWalk", walks=True)
        self.assertEqual(rules.glances(made), 0)

    def test_how_long_nothing_moves_but_his_lids_is_measured(self) -> None:
        made = score.film("child", "walk", score.phrases("4, sit, 50, seatBlink, 60, rise, 5, start, walk 8, blinkWalk, walk 5, stop"))
        self.assertEqual(rules.still(made), 110 + len(score.library("child").clip("seatBlink").shots))
        for age, most in (("child", 120), ("middle", 150), ("old", 120)):
            self.assertLessEqual(rules.still(score.read(age, "walk")), most, age)

    def test_asleep_only_his_head_comes_up(self) -> None:
        self.assertEqual(self.found("700, stir, 900, stir, 800, stir", "sleep"), "")
        self.assertIn("in a rhythm", self.found("700, stir, 710, stir, 900, stir", "sleep"))
        self.assertIn("and he sleeps", self.found("700, wakeUp, 20, fallAsleep, 800, stir, 900, stir", "sleep"))


class Dashes(unittest.TestCase):
    def test_the_dashes_of_a_road_not_known_join_and_are_the_same_for_all(self) -> None:
        """One length of dash and one gap in every widget at a rest, whoever stands there, and no gap or dash of another kind where the strip begins again."""
        rows = {age: strip.dashes(score.library(age).foot.strip)[int(strip.LINE)] > 0.5 for age in score.AGES}
        for age, row in rows.items():
            self.assertTrue((row[:strip.SAME] == rows["child"][:strip.SAME]).all(), age)
            ends = [n for n in range(len(row)) if row[n] != row[n - 1]]
            long = sorted({(b - a) % len(row) for a, b in zip(ends[::2], ends[1::2])} | {(b - a) % len(row) for a, b in zip(ends[1::2], [*ends[2::2], ends[0]])})
            self.assertTrue(all(15 <= one <= 55 for one in long), f"{age}: {long}")

    def test_dashes_melt_where_the_eye_would_see_them_go_the_wrong_way(self) -> None:
        """They are dashes in every walk, and one line where he runs."""
        for age in score.AGES:
            pace = score.library(age).foot.pace
            self.assertFalse(strip.melts(strip.reach(age, round(pace))), age)
            self.assertLess(pace, strip.EVERY / 2, age)
        for speed in set(score.library("child").clip("dashWalk").ground):
            self.assertEqual(strip.melts(strip.reach("child", speed)), speed > strip.EVERY / 2, speed)


class Passages(unittest.TestCase):
    def test_nobody_slides_when_the_person_changes(self) -> None:
        """Who is in the picture goes along it by his own step less what the ground goes back, and who stands goes back with the ground: to the pixel."""
        edges = (270, 400)
        for made in (passage.passes("old", "child", edges), passage.follows("child", "old", edges), passage.passes("old", "middle", edges), passage.follows("middle", "old", edges),
                     passage.goes_on("old", "sit, 30, rise, 3, start, walk")):
            for one, other in zip(made, made[1:]):
                after = {age: (shot, x) for age, shot, x in other.people}
                for age, shot, x in one.people:
                    if age not in after:
                        continue
                    if shot.name.startswith(("sit", "rise", "seat")) or after[age][0].name.startswith(("sit", "rise", "seat")):
                        self.assertEqual(one.speed, 0)
                        continue
                    clips = [score.library(age).clip(word) for word in ("walk", "start", "stop")]
                    own = {road for clip in clips for step, road in zip(clip.shots, clip.ground) if step == shot}
                    strides = {0} if shot.name == after[age][0].name else own
                    self.assertIn(after[age][1] - x + one.speed, strides, f"{age} in {shot.name}")

    def test_the_road_is_never_empty_when_one_goes_ahead(self) -> None:
        """In the small and in the medium widget one sees the last of the one and the first of the other at the same time, for about seven tenths; no ground moves."""
        for family, wide in (("systemSmall", 170), ("systemMedium", 364)):
            left, right = -film.STANDS[family] * wide * 3, (1 - film.STANDS[family]) * wide * 3
            for goes, comes in (("child", "old"), ("child", "middle"), ("middle", "old")):
                made = passage.follows(goes, comes, passage.room(film.STANDS[family], wide), passage.waits(goes))
                seen = [{age for age, shot, x in one.people if x + passage.reach(shot)[1] > left and x + passage.reach(shot)[0] < right} for one in made]
                with self.subTest(family=family, goes=goes, comes=comes):
                    self.assertTrue(all(seen))
                    self.assertIn(sum(len(one) == 2 for one in seen), (6, 7, 8))
                    self.assertEqual({one.speed for one in made}, {0})
                    self.assertEqual(made[-1].people, ((comes, score.library(comes).rest("stand"), 0),))

    def test_the_table_and_the_film_in_which_somebody_comes_up_are_the_passage(self) -> None:
        """Pictures opened once until somebody is near the place, and from that very picture on the film of his own: together the pictures, places and speeds of the preview."""
        for age in score.AGES[:-1]:
            made, told, up = score.read(age, "arrive"), passage.arrives(age), passage.table(age)["comeUp"]
            come = passage.coming(age, passage.AWAY[0])
            first = next(n for n, speed in enumerate(come.speeds) if speed)
            whole = [*zip(come.shots, come.x, come.places, come.speeds), *((shot, 0, place, speed) for shot, place, speed in passage.walking_on(come, 3))]
            self.assertEqual([*zip(made.places, made.speeds)][told["comes"]:][:len(whole) - first], [(place, speed) for _, _, place, speed in whole[first:]], age)
            self.assertEqual([*zip(up.shots, up.x)], [(shot, x) for shot, x, _, _ in whole[:up.long]], age)
            seen = [(shot.pack, shot.frame, shot.offset + x) for shot, x, _, _ in whole[up.long - 1:]]
            self.assertEqual([(shot.pack, shot.frame, shot.offset) for shot in made.shots[told["film"]:][:len(seen)]], seen, age)
            self.assertEqual(told["film"] - told["comes"], up.long - 1 - first, age)
            self.assertEqual(set(made.shots[:told["film"]]), {score.NOBODY}, age)
            self.assertNotIn(score.NOBODY, made.shots[told["film"]:], age)
            self.assertTrue(20 <= -up.x[-1] <= 30 and up.x[0] <= -460, age)

    def test_the_ways_of_the_table_are_those_of_the_preview(self) -> None:
        """Who walks out, in, or is left behind stands at every tenth where the preview has him, in the same picture, or, where pictures are spared, the one before."""
        wide = (passage.AWAY[0] + 40, passage.AWAY[1] + 40)
        for goes, comes in (("child", "middle"), ("child", "old"), ("middle", "old")):
            made, out, way = passage.follows(goes, comes, wide, rest=0), passage.table(goes)["walkOut"], passage.table(comes)["walkIn"]
            went = [(shot, x) for one in made for age, shot, x in one.people if age == goes]
            self.assertEqual([*zip(out.shots, out.x)], went[2:2 + out.long], goes)
            self.assertGreaterEqual(out.x[-1], passage.AWAY[1])
            came = [(shot, x) for one in made for age, shot, x in one.people if age == comes and shot != score.library(comes).rest("stand")]
            self.assertEqual([*zip(way.shots, way.x)], [came[len(came) - way.long + at] for at in way.at], comes)
            self.assertEqual((way.x[-1], max(b - a for a, b in zip(way.at, way.at[1:]))), (0, 2 if comes == "old" else 1))
        for stays, comes in (("middle", "child"), ("old", "child"), ("old", "middle")):
            made, way = passage.passes(stays, comes, wide, rest=0), passage.table(stays)["behind"][comes]
            sets_off = next(n for n, one in enumerate(made) if one.speed)
            behind = [next(x for age, _, x in one.people if age == stays) for one in made[sets_off + 1:sets_off + 1 + way.long]]
            self.assertEqual([*way.x], behind, f"{stays}, {comes}")
            self.assertEqual({*way.shots}, {score.library(stays).rest("stand")})

    def test_the_ground_gathers_speed_without_a_jerk(self) -> None:
        for age in score.AGES:
            speeds = [speed for speed in passage.coming(age, 300).speeds if speed] + [score.library(age).foot.pace]
            self.assertEqual(speeds, sorted(speeds), age)
            self.assertLessEqual(max(b - a for a, b in zip(speeds, speeds[1:])), 4, f"{age}: {speeds}")


if __name__ == "__main__":
    unittest.main()
