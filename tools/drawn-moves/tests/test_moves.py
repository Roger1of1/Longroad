"""Tests for tools/drawn-moves/moves.py, the moves table's one reader (2 December 2026): its seeded draws are the app's (the
numbers SceneMovesTests pins for SceneIdleTimeline and SceneSeededRandom), its check accepts the repository's table and refuses
what the app's table refuses, and its clip names are the app's. Standard library only.

    python3 -I -B -m unittest discover -s tools/drawn-moves/tests -p 'test_*.py'
"""
from __future__ import annotations

import copy
import json
import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import moves  # noqa: E402

ROOT = HERE.parents[2]
APP_TABLE = ROOT / "App" / "DrawnHome" / "drawn-home.json"


class SeededDraws(unittest.TestCase):
    """mulberry32 and the composition's seed, as the app's timeline has them, so the widget's cycles draw the app's moves."""

    def test_mulberry32_is_the_apps(self):
        random = moves.Random(1)
        self.assertEqual([round(random.next(), 9) for _ in range(3)], [0.627073941, 0.002735721, 0.52744704])
        random = moves.Random(12345)
        self.assertEqual([random.next() for _ in range(3)], [0.9797282677609473, 0.3067522644996643, 0.484205421525985])
        random = moves.Random(895_756_429)
        self.assertEqual([round(random.next(), 9) for _ in range(3)], [0.425542801, 0.505427507, 0.393520957])
        random = moves.Random(7)
        values = [random.uniform([2, 5]) for _ in range(1000)]
        self.assertTrue(all(2 <= v < 5 for v in values))

    def test_the_seed_is_the_apps(self):
        self.assertEqual(moves.seed("child.seatedTired"), 895_756_429)
        self.assertEqual(moves.seed("child.standing", 1.5), 1_392_455_901)
        self.assertEqual(moves.seed("child.standing", float("nan")), moves.seed("child.standing"))
        self.assertNotEqual(moves.seed("child.standing", 0.001), moves.seed("child.standing"))


class TheTable(unittest.TestCase):
    """The repository's moves table against the app's clips, and each fault the check refuses."""

    @classmethod
    def setUpClass(cls):
        cls.table = moves.load()
        cls.clips = json.loads(APP_TABLE.read_text())["clips"]

    def test_the_repositorys_table_checks(self):
        self.assertEqual(moves.check(self.table, self.clips), [])
        self.assertEqual((self.table["format"], self.table["version"]), (moves.FORMAT, moves.VERSION))
        for key in self.table["idles"]:
            age, _, state = key.partition(".")
            self.assertIn(age, moves.AGES)
            self.assertIn(state, moves.IDLE_STATES)

    def test_the_childs_clip_names_are_the_apps(self):
        for name in list(moves.CHILD_LOOPS.values()) + list(moves.CHILD_SEQUENCES.values()):
            self.assertIn(name, self.clips)

    def test_faults_are_refused(self):
        def problems(change) -> list[str]:
            table = copy.deepcopy(self.table)
            change(table)
            return moves.check(table, self.clips)

        self.assertEqual(problems(lambda t: t.update(version=2)), [f"moves: not {moves.FORMAT} version {moves.VERSION}"])
        self.assertTrue(problems(lambda t: t["idles"]["child.standing"]["moves"].update({"child.typo": 1})))
        self.assertTrue(problems(lambda t: t["planned"].append("child.stretch")))
        self.assertTrue(problems(lambda t: t["moves"]["child.stretch"].update(frames=[74, 44])))
        self.assertTrue(problems(lambda t: t["moves"]["child.stretch"].update(cooldown=[20, 10])))
        self.assertTrue(problems(lambda t: t["idles"]["middle.standing"]["moves"].update({"child.stretch": 1})))
        self.assertTrue(problems(lambda t: t["idles"].update({"teen.standing": t["idles"]["child.standing"]})))
        # The ages are the caller's to give (the app's packer names its own).
        self.assertTrue(moves.check(self.table, self.clips, ages=("child", "middle")))


if __name__ == "__main__":
    unittest.main(verbosity=1)
