#!/usr/bin/env python3
"""Tests for tools/drawn-home/road.py on shoes whose road is known: two patterned shoes that land, stand on a road moving at a given
speed and leave again, as a walk, a stop, a start and a run; and the repository's own walks, whose planted shoes keep their place
on the road the table gives (App/DrawnHome/drawn-home.json) to `MAX_SLIP` points; and what `slipping` finds in any other clip.

    python3 -I tools/drawn-home/tests/test_road.py
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import pack  # noqa: E402
import road  # noqa: E402

GROUND = 60
WIDE = 420


def shoe(seed: int) -> np.ndarray:
    """A shoe 80 by 24 pixels in soft patches of grey, so that one part of it is not like another."""
    grain = np.random.default_rng(seed).uniform(40, 170, (5, 14))
    rows = np.linspace(0, 4, 24)
    columns = np.linspace(0, 13, 80)
    near = np.array([np.interp(columns, np.arange(14), row) for row in grain])
    return np.array([np.interp(rows, np.arange(5), near[:, k]) for k in range(80)]).T


SHOES = [shoe(1), shoe(2)]


def drawing(places: list[tuple[int, float, float]]) -> np.ndarray:
    """A clear frame with each shoe (which, its left edge, how high over the ground), its edge placed to a part of a pixel."""
    frame = np.zeros((GROUND + 10, WIDE, 4), dtype=np.float32)
    for which, left, high in places:
        whole, part = int(np.floor(left)), left - np.floor(left)
        cover, tone = np.zeros((24, 82)), np.zeros((24, 82))
        for shift, share in ((0, 1 - part), (1, part)):
            cover[:, shift:shift + 80] += share
            tone[:, shift:shift + 80] += SHOES[which] * share
        bottom = GROUND + 1 - int(round(high))
        patch = frame[bottom - 24:bottom, whole:whole + 82]
        patch[..., 3] = np.maximum(patch[..., 3], 255 * cover)
        patch[..., :3] = np.where(cover[..., None] > 0, (tone / np.maximum(cover, 1e-6))[..., None], patch[..., :3])
    return frame


def steps(speeds: list[float], stance: int, loops: bool, flight: int = 0) -> list[np.ndarray]:
    """The drawings of two shoes on a road of `speeds` (pixels from each drawing to the next). Each stands for `stance` drawings,
    the next one lands two drawings before it leaves (or, with `flight`, that many after)."""
    count = len(speeds)
    every = stance + flight if flight else stance - 2
    turns = range(-1, count // every + 1)
    frames = []
    for k in range(count):
        places = []
        for turn in turns:
            for lap in (-1, 0, 1) if loops else (0,):
                begun = turn * every + lap * count
                since = k - begun
                if loops and (turn < 0 or turn >= count // every):
                    continue
                if 0 <= since < stance:
                    gone = sum(speeds[(begun + j) % count] for j in range(since))
                    places.append((turn % 2, 300 - gone, 0))
        frames.append(drawing(places))
    return frames


class RoadTests(unittest.TestCase):
    def test_a_walks_road_follows_the_planted_shoe(self):
        speeds = [12 + 3 * np.sin(2 * np.pi * k / 24) for k in range(24)]
        measured, stood = road.measure(steps(speeds, 14, loops=True), GROUND, road.Gait(near=8, pace=12))
        self.assertLess(max(abs(a - b) for a, b in zip(measured, speeds)), 0.35)
        self.assertEqual(len([s for s in stood if s.shoe]), 2)
        self.assertLess(max(s.slip() for s in stood), 0.5)

    def test_a_drawing_that_holds_holds_the_road(self):
        """The older man's loop repeats nearly the same drawing at its seam: the road waits with him."""
        speeds = [8.0] * 24
        speeds[23] = 2.0
        measured, _ = road.measure(steps(speeds, 14, loops=True), GROUND, road.Gait(near=8, pace=8))
        self.assertLess(abs(measured[23] - 2) * road.POINTS, 0.6)
        self.assertLess(max(abs(a - b) for a, b in zip(measured[2:21], speeds[2:21])) * road.POINTS, 0.2)

    def test_a_stop_ends_at_rest_and_a_start_leaves_it(self):
        speeds = [14.0] * 10 + [12.0, 10.0, 8.0, 6.0, 4.0, 2.0] + [0.0] * 8
        stop, _ = road.measure(steps(speeds, 14, loops=False), GROUND, road.Gait(near=8, pace=12, loops=False))
        self.assertLess(max(abs(a - b) for a, b in zip(stop, speeds)), 0.8)
        self.assertEqual(stop[-6:], [0.0] * 6)
        back = speeds[::-1]
        start, _ = road.measure(steps(back, 14, loops=False), GROUND, road.Gait(near=8, pace=12, loops=False))
        self.assertEqual(start[:6], [0.0] * 6)
        self.assertLess(max(abs(a - b) for a, b in zip(start, back)), 0.8)

    def test_a_run_goes_evenly_through_the_air(self):
        speeds = [20.0 + (4 if k < 15 else 0) for k in range(30)]
        gait = road.Gait(near=8, pace=22, spans=(1, 2, 3), flies=True)
        measured, _ = road.measure(steps(speeds, 9, loops=True, flight=6), GROUND, gait)
        self.assertTrue(all(abs(measured[k] - 24) < 0.6 for k in range(1, 7)), measured)
        self.assertTrue(all(abs(measured[k] - 20) < 0.6 for k in range(16, 22)), measured)
        air = measured[8:15]
        self.assertEqual(air, sorted(air, reverse=True))  # from the one step's speed to the next's, never past either
        self.assertTrue(all(19.4 < v < 24.6 for v in air), air)

    def test_a_shoe_that_slides_is_told(self):
        """The stances against a road two pixels a drawing too slow: the shoe runs off by a good part of it."""
        speeds = [12.0] * 24
        frames, gait = steps(speeds, 14, loops=True), road.Gait(near=8, pace=12)
        found = road.matches(frames, GROUND, gait)
        self.assertLess(max(s.slip() for s in road.stances(found, frames, GROUND, gait, np.array(speeds))), 0.5)
        self.assertGreater(min(s.slip() for s in road.stances(found, frames, GROUND, gait, np.array(speeds) - 2)), 5)

    def test_footprints_of_a_shoe_that_holds_stand_upright(self):
        speeds = [12.0] * 24
        frames = steps(speeds, 14, loops=True)
        sheet = np.asarray(road.footprints(frames, GROUND, 8, speeds, tall=1)).min(axis=2)
        left = [int(np.flatnonzero(row < 200)[0]) for row in sheet[2:12]]  # one shoe on the ground
        self.assertLessEqual(max(left) - min(left), 1)


class RepositoryTests(unittest.TestCase):
    def test_the_walks_shoes_keep_their_place_on_the_road(self):
        """The plan of 25 December 2026, section 3.6: a planted shoe keeps its place on the road to 1 pt over its stance. The older
        man's cane is set down a little before his walk carries it, so its tip slides (5 pt over a third of a second); the shoes
        are what the road follows."""
        clips = pack.read_table(pack.OUT)["clips"]
        for name in ("child.walk", "middle.walk", "old.walk"):
            with self.subTest(walk=name):
                _, stood, frames, line = pack.measured(pack.OUT, clips, name)
                gait = pack.GAITS[name]
                held = road.stances(road.matches(frames, line, gait), frames, line, gait, np.array(clips[name]["road"]))
                shoes = [s for s in held if s.shoe]
                self.assertEqual(len(shoes), 2, "one stance for each shoe")
                self.assertGreaterEqual(min(len(s.slips) for s in shoes), 8)
                self.assertLessEqual(max(s.slip() for s in shoes) * road.POINTS, pack.MAX_SLIP[name])
                self.assertLessEqual(pack.MAX_SLIP[name], 1)
                self.assertEqual([s.first for s in shoes], [s.first for s in stood if s.shoe])
                self.assertGreater(min(clips[name]["road"]), 0, "a walk never stands")

    def test_a_shoe_that_slides_is_found_in_every_clip(self):
        """Until 26 December 2026 only the walks had a limit: a run, a stop or a start could slide as far as it liked."""
        self.assertEqual(set(pack.MAX_SLIP), set(pack.GAITS))
        for name, most in pack.MAX_SLIP.items():
            for share, problems in ((0.95, 0), (1.05, 1)):
                stood = [road.Stance(12, [60] * 5, [0, 0, 0, 0, most * share / road.POINTS])]
                self.assertEqual(len(pack.slipping(name, stood)), problems, f"{name} at {share} of its limit")
            # A cane's tip is set down before the road is there.
            self.assertEqual(pack.slipping(name, [road.Stance(12, [15] * 5, [0, 0, 0, 0, 40])]), [])

    def test_every_clip_that_walks_has_a_road_and_no_other(self):
        clips = pack.read_table(pack.OUT)["clips"]
        self.assertEqual({name for name, entry in clips.items() if "road" in entry}, set(pack.GAITS))
        self.assertEqual({name for name, entry in clips.items() if "lean" in entry["ground"]}, set(pack.GAITS))
        for name in ("middle.stop", "old.stop", "child.walkStopStretch"):
            still = 60 if name.startswith("child") else -1
            self.assertEqual(clips[name]["road"][still], 0, name)
        for name in ("middle.start", "old.start"):
            self.assertEqual(clips[name]["road"][0], 0, name)


if __name__ == "__main__":
    unittest.main()
