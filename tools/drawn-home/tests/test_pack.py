#!/usr/bin/env python3
"""Tests for tools/drawn-home/pack.py on synthetic frames: a clip is cropped to the box round all its frames' ink and its origin
moves with the crop; its frames follow one another in one file and decode at the clip's size with the source's alpha; a rate
that does not divide the drawn count is refused; each clip's ground (2 December 2026) follows its action and its age's height,
and the walks and runs lean into the slope (6 December 2026), a clip that walks and stands frame by frame, never where a move
plays it; the check finds a missing file, a cut-short file, bytes left over and a ground that is not the packer's; and the table the
repository carries (App/DrawnHome/drawn-home.json) reads back clean against its files; the still rests and their blinks (16
December 2026) are lossless, and a blink changes only the eye.

    python3 -I tools/drawn-home/tests/test_pack.py
"""
from __future__ import annotations

import io
import json
import re
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import pack  # noqa: E402


def frame(size: tuple[int, int], box: tuple[int, int, int, int], colour: tuple[int, int, int]) -> Image.Image:
    """A transparent frame of `size` with an opaque rectangle `box` (left, top, right, bottom) in `colour`."""
    picture = Image.new("RGBA", size, (0, 0, 0, 0))
    picture.paste(Image.new("RGBA", (box[2] - box[0], box[3] - box[1]), colour + (255,)), box[:2])
    return picture


class PackClipTests(unittest.TestCase):
    def test_crops_to_every_frames_ink_and_moves_the_origin(self):
        frames = [frame((100, 120), (20, 30, 50, 110), (200, 40, 40)), frame((100, 120), (30, 10, 70, 100), (40, 40, 200))]
        blob, entry = pack.pack_clip(frames, origin=(40.0, 110.0))
        self.assertEqual(entry["size"], [50, 100])  # x 20..70, y 10..110
        self.assertEqual(entry["originPx"], [20.0, 100.0])
        self.assertEqual(len(entry["frames"]), 2)
        self.assertEqual(entry["frames"][0][0], 0)
        self.assertEqual(entry["frames"][1][0], entry["frames"][0][1])
        self.assertEqual(sum(length for _, length in entry["frames"]), len(blob))
        for (offset, length), source in zip(entry["frames"], frames):
            picture = Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA")
            self.assertEqual(picture.size, (50, 100))
            expected = source.crop((20, 10, 70, 110))
            self.assertEqual(picture.getchannel("A").tobytes(), expected.getchannel("A").tobytes())
            self.assertEqual(pack.compare("clip", 0, expected, picture), [])

    def test_refuses_frames_of_different_sizes(self):
        with self.assertRaises(ValueError):
            pack.pack_clip([frame((10, 10), (1, 1, 5, 5), (0, 0, 0)), frame((12, 10), (1, 1, 5, 5), (0, 0, 0))], (0.0, 0.0))

    def test_refuses_a_clip_without_ink(self):
        with self.assertRaises(ValueError):
            pack.pack_clip([Image.new("RGBA", (10, 10), (0, 0, 0, 0))], (0.0, 0.0))

    def test_takes_every_second_frame_only_when_the_count_divides(self):
        paths = [Path(f"frame-{i:02}.png") for i in range(30)]
        self.assertEqual(pack.every(paths, 2), paths[::2])
        self.assertEqual(len(pack.every(paths, 2)), 15)
        with self.assertRaises(ValueError):
            pack.every(paths[:29], 2)

    def test_a_loop_drawn_twice_is_packed_once(self):
        folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, folder)
        paths = []
        for index, data in enumerate((b"a", b"b", b"c", b"a", b"b", b"c")):
            path = folder / f"frame-{index:03}.png"
            path.write_bytes(data)
            paths.append(path)
        self.assertEqual(pack.once(paths), paths[:3])
        self.assertEqual(pack.once(paths[:3]), paths[:3])
        self.assertEqual(pack.once(paths[:5]), paths[:5])  # not whole times over

    def test_walks_and_runs_play_every_drawing_and_other_loops_every_second(self):
        """Since the road moves back under him (25 December 2026) a walk and a run play at the drawings' own 30 a second."""
        folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, folder)
        paths = []
        for index in range(30):
            path = folder / f"frame-{index:03}.png"
            path.write_bytes(bytes([index]))
            paths.append(path)
        for name, rate in (("child.walk", 30), ("old.walk", 30), ("middle.run", 30), ("child.knees", 15)):
            clip = pack.loop_clip(name, paths, 30, [3, 4], "drawn")
            self.assertEqual((clip.fps, len(clip.paths), clip.origin), (rate, rate, (3.0, 4.0)), name)
        table = pack.read_table(pack.OUT)["clips"]
        rates = {name: entry["fps"] for name, entry in table.items() if name.endswith((".walk", ".run"))}
        self.assertEqual(set(rates.values()), {30}, rates)

    def test_file_names(self):
        self.assertEqual(pack.file_name("middle.walk"), "drawn-home-middle-walk.frames")
        self.assertEqual(pack.file_name("child.walkStopStretch"), "drawn-home-child-walkStopStretch.frames")


class CheckTests(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp())
        frames = [frame((40, 60), (5, 5, 30, 55), (120, 90, 60)), frame((40, 60), (8, 4, 32, 56), (120, 90, 60))]
        blob, entry = pack.pack_clip(frames, origin=(20.0, 55.0))
        (self.folder / "drawn-home-test-walk.frames").write_bytes(blob)
        (self.folder / "drawn-home-test-stand.frames").write_bytes(blob)
        clips = {name: dict(file=f"drawn-home-test-{name.split('.')[1]}.frames", fps=15, loops=True, source="test", **entry)
                 for name in ("test.walk", "test.stand")}
        for name, ground in pack.grounds(clips).items():
            clips[name]["ground"] = ground
        table = {"format": pack.FORMAT, "version": pack.VERSION, "pixelsPerUnit": pack.PIXELS_PER_UNIT, "clips": clips}
        (self.folder / pack.TABLE).write_text(json.dumps(table))
        self.blob = blob

    def tearDown(self):
        shutil.rmtree(self.folder)

    def test_a_whole_folder_is_clean(self):
        self.assertEqual(pack.check_folder(self.folder, None), [])

    def test_finds_a_missing_file(self):
        (self.folder / "drawn-home-test-walk.frames").unlink()
        self.assertTrue(any("missing" in p for p in pack.check_folder(self.folder, None)))

    def test_finds_a_file_cut_short(self):
        (self.folder / "drawn-home-test-walk.frames").write_bytes(self.blob[:-10])
        self.assertTrue(any("do not follow on" in p for p in pack.check_folder(self.folder, None)))

    def test_finds_bytes_after_the_last_frame(self):
        (self.folder / "drawn-home-test-walk.frames").write_bytes(self.blob + b"extra")
        self.assertTrue(any("after the last frame" in p for p in pack.check_folder(self.folder, None)))

    def test_finds_a_ground_that_is_not_the_packers(self):
        table = json.loads((self.folder / pack.TABLE).read_text())
        table["clips"]["test.walk"]["ground"]["contact"] = 9.0
        (self.folder / pack.TABLE).write_text(json.dumps(table))
        self.assertTrue(any("ground" in p for p in pack.check_folder(self.folder, None)))
        del table["clips"]["test.walk"]["ground"]
        (self.folder / pack.TABLE).write_text(json.dumps(table))
        self.assertTrue(any("ground None" in p for p in pack.check_folder(self.folder, None)))

    def test_finds_a_road_that_is_not_the_frames(self):
        """Each clip that walks has its road, one number a frame, and it is what its frames measure; no other clip has one."""
        clips = pack.read_table(pack.OUT)["clips"]
        self.assertEqual(pack.check_road(pack.OUT, clips, "middle.walk"), [])
        walk = clips["middle.walk"]
        good = list(walk["road"])
        walk["road"] = good[:4] + [good[4] + 1] + good[5:]
        found = pack.check_road(pack.OUT, clips, "middle.walk")
        self.assertEqual(len(found), 1)
        self.assertIn("the road at frames [4]", found[0])
        walk["road"] = good[:-1]
        self.assertIn("29 numbers of road for 30 frames", pack.check_road(pack.OUT, clips, "middle.walk")[0])
        del walk["road"]
        self.assertIn("0 numbers of road", pack.check_road(pack.OUT, clips, "middle.walk")[0])
        self.assertEqual(pack.check_road(pack.OUT, clips, "middle.stand"), [])
        clips["middle.stand"]["road"] = [0.0]
        self.assertIn("measures none", pack.check_road(pack.OUT, clips, "middle.stand")[0])

    def test_refuses_another_format(self):
        table = json.loads((self.folder / pack.TABLE).read_text())
        table["version"] = 99
        (self.folder / pack.TABLE).write_text(json.dumps(table))
        with self.assertRaises(ValueError):
            pack.check_folder(self.folder, None)


class GroundTests(unittest.TestCase):
    """How each clip meets ground that is not level (the app's SceneFrameGround): seats turn by shares of their own height, any
    other clip shears from its age's hip, runs leave the ground, and the snap's reach and catch follow the action."""

    def entries(self) -> dict:
        def entry(height):
            return {"originPx": [50.0, height], "size": [100, int(height) + 2], "frames": [[0, 1]]}
        return {"kid.stand": entry(600.0), "kid.walk": entry(583.0), "kid.seat": entry(400.0), "kid.run": entry(600.0),
                "big.stand": entry(700.0), "big.seatYawn": entry(430.0)}

    def test_seats_turn_and_the_rest_shear_from_the_hip(self):
        g = pack.grounds(self.entries())
        self.assertEqual(g["kid.seat"], {"bend": "turn", "from": 80.0, "to": 300.0, "body": pack.SEAT_BODY, "drop": "each",
                                         "part": 15.0, "contact": 6.0})
        self.assertEqual(g["big.seatYawn"]["bend"], "turn")
        self.assertEqual(g["big.seatYawn"]["to"], round(0.75 * 430.0, 1))
        self.assertEqual(g["kid.walk"], {"bend": "shear", "from": 0.0, "to": 282.0, "body": 0.0, "drop": "never",
                                         "part": 15.0, "contact": 6.0, "lean": {"uphill": 0.3, "downhill": 0.3}})
        self.assertEqual(g["big.stand"]["to"], 329.0)
        self.assertEqual((g["kid.run"]["drop"], g["kid.run"]["contact"]), ("raise", 0.0))
        self.assertEqual((g["kid.stand"]["drop"], g["kid.stand"]["contact"]), ("each", 6.0))

    def test_the_catch_is_small_for_every_pose_and_walks_are_never_dropped(self):
        entries = {name: {"originPx": [50.0, 600.0], "size": [100, 602], "frames": [[0, 1]]}
                   for name in ("child.stand", "child.walk", "child.seat", "middle.stand", "middle.walk", "old.stand", "old.walk")}
        g = pack.grounds(entries)
        self.assertEqual({g[n]["contact"] for n in g}, {6.0})
        self.assertEqual({g[n]["part"] for n in g}, {15.0})
        self.assertTrue(all(g[n]["drop"] == "never" for n in ("child.walk", "middle.walk", "old.walk")))

    def test_walks_and_runs_lean_and_the_rest_stand_plumb(self):
        g = pack.grounds(self.entries())
        self.assertEqual(pack.LEAN, {"uphill": 0.3, "downhill": 0.3})  # Roger's A, 6 December 2026
        for name in ("kid.walk", "kid.run"):
            self.assertEqual(g[name]["lean"], pack.LEAN, name)
        for name in ("kid.stand", "kid.seat", "big.stand", "big.seatYawn"):
            self.assertNotIn("lean", g[name], name)

    def test_a_walk_that_stops_leans_frame_by_frame(self):
        entries = self.entries()
        entries["kid.walkStopStretch"] = {"originPx": [50.0, 583.0], "size": [100, 585], "frames": [[0, 1]] * 100}
        weights = pack.grounds(entries)["kid.walkStopStretch"]["lean"]["weights"]
        self.assertEqual(len(weights), 100)
        self.assertEqual(set(weights[:38]) | set(weights[81:]), {1.0})  # walking: the whole lean
        self.assertEqual(set(weights[43:77]), {0.0})  # from his last step to his first: plumb
        self.assertEqual(weights[37:44], sorted(weights[37:44], reverse=True))  # easing out
        self.assertEqual(weights[76:82], sorted(weights[76:82]))  # and back in
        self.assertEqual(weights[40], 0.5)
        self.assertEqual(pack.lean_weights(10, ((2, 4), (6, 9))), [1.0, 1.0, 1.0, 0.5, 0.0, 0.0, 0.0, 0.259, 0.741, 1.0])
        for spans in (((2, 4), (3, 9)), ((2, 2), (6, 9)), ((2, 4), (6, 11))):
            with self.subTest(spans), self.assertRaises(ValueError):
                pack.lean_weights(10, spans)

    def test_a_move_never_plays_a_leaning_frame(self):
        lean = {"uphill": 0.3, "downhill": 0.3, "weights": [1.0] * 4 + [0.0] * 4 + [1.0] * 2}
        clips = {"kid.walkStopStretch": {"frames": [[0, 1]] * 10, "ground": {"lean": lean}},
                 "kid.walk": {"frames": [[0, 1]] * 10, "ground": {"lean": {"uphill": 0.3, "downhill": 0.3}}},
                 "kid.stand": {"frames": [[0, 1]] * 10, "ground": {}}}
        def moves(clip, frames):
            return {"moves": {"kid.move": {"clip": clip, "frames": frames}}}
        self.assertEqual(pack.leaning_moves(clips, moves("kid.walkStopStretch", [4, 7])), [])
        self.assertEqual(pack.leaning_moves(clips, moves("kid.stand", [0, 9])), [])
        found = pack.leaning_moves(clips, moves("kid.walkStopStretch", [3, 8]))
        self.assertEqual(len(found), 1)
        self.assertIn("frames 3-8", found[0])
        self.assertEqual(len(pack.leaning_moves(clips, moves("kid.walk", [2, 3]))), 1)

    def test_refuses_an_action_it_has_no_ground_for_and_an_age_without_a_stand(self):
        entries = self.entries()
        entries["kid.cartwheel"] = entries["kid.walk"]
        with self.assertRaises(ValueError):
            pack.grounds(entries)
        entries = self.entries()
        entries["old.walk"] = entries["kid.walk"]
        with self.assertRaises(ValueError):
            pack.grounds(entries)


class MovesTests(unittest.TestCase):
    """The moves table (tools/drawn-moves/moves.json, 2 December 2026) against the clips: every drawn move plays frames its
    clip holds, its hold one of them; every composed name is drawn or planned, of the composition's own age; every key is an
    age and an idle state, resting on a drawn clip."""

    def clips(self) -> dict:
        return {"kid.stand": {"frames": [[0, 1]] * 15, "fps": 15}, "kid.stretch": {"frames": [[0, 1]] * 30, "fps": 10},
                "big.stand": {"frames": [[0, 1]] * 15, "fps": 15}}

    def moves(self) -> dict:
        return {
            "format": pack.MOVES_FORMAT, "version": pack.MOVES_VERSION,
            "moves": {"kid.stretch": {"clip": "kid.stretch", "frames": [4, 24], "hold": {"frame": 14, "seconds": [0, 0.5]},
                                      "cooldown": [10, 20]}},
            "planned": ["kid.shiftWeight"],
            "idles": {"kid.standing": {"rest": "kid.stand", "first": [1, 3], "every": [3, 8],
                                       "moves": {"kid.stretch": 0.5, "kid.shiftWeight": 2}}},
        }

    def problems(self, change) -> list[str]:
        moves = self.moves()
        change(moves)
        return pack.check_moves(moves, self.clips())

    def test_a_clean_table(self):
        pack.AGES_NAMED = ("kid", "big")
        try:
            self.assertEqual(pack.check_moves(self.moves(), self.clips()), [])
        finally:
            pack.AGES_NAMED = ("child", "middle", "old")

    def test_finds_each_kind_of_mistake(self):
        pack.AGES_NAMED = ("kid", "big")
        try:
            cases = {
                "neither drawn nor planned": lambda m: m["idles"]["kid.standing"]["moves"].update({"kid.strech": 1}),
                "not two in order": lambda m: m["moves"]["kid.stretch"].update(frames=[4, 30]),
                "hold": lambda m: m["moves"]["kid.stretch"].update(hold={"frame": 2, "seconds": [0, 1]}),
                "cooldown": lambda m: m["moves"]["kid.stretch"].update(cooldown=[20, 10]),
                "drawn and planned": lambda m: m["planned"].append("kid.stretch"),
                "does not hold": lambda m: m["moves"]["kid.stretch"].update(clip="kid.flip"),
                "rests on": lambda m: m["idles"]["kid.standing"].update(rest="kid.sit"),
                "not <age>.<idle state>": lambda m: m["idles"].update({"kid.walking": m["idles"]["kid.standing"]}),
                "another age's clip": lambda m: m["idles"].update({"big.standing": dict(m["idles"]["kid.standing"],
                                                                                         rest="big.stand")}),
                "every": lambda m: m["idles"]["kid.standing"].update(every=[3]),
                "weighs": lambda m: m["idles"]["kid.standing"]["moves"].update({"kid.stretch": -1}),
                "times": lambda m: m["moves"]["kid.stretch"].update(times=0),
            }
            for words, change in cases.items():
                with self.subTest(words):
                    found = self.problems(change)
                    self.assertTrue(any(words in p for p in found), found)
            self.assertEqual(pack.check_moves(dict(self.moves(), version=2), self.clips()),
                             [f"moves: not {pack.MOVES_FORMAT} version {pack.MOVES_VERSION}"])
        finally:
            pack.AGES_NAMED = ("child", "middle", "old")


class RestTests(unittest.TestCase):
    """The still rests and their blinks (Three Ages v4, 16 December 2026; tools/widget-bake/drawn-ages/ages.json's `rests`)."""

    def test_a_blink_keeps_every_second_frame_and_ends_on_the_rest(self):
        self.assertEqual(pack.moves_table.blink_frames(9, 2), [0, 2, 4, 6, 8])
        self.assertEqual(pack.moves_table.blink_frames(8, 2), [0, 2, 4, 6, 7])
        self.assertEqual(pack.moves_table.blink_frames(7, 2), [0, 2, 4, 6])
        self.assertEqual(pack.moves_table.blink_frames(1, 2), [0])

    def test_lossless_frames_decode_exactly(self):
        picture = frame((60, 80), (10, 10, 50, 70), (180, 120, 60))
        picture.putpixel((20, 20), (17, 99, 201, 128))
        blob, entry = pack.pack_clip([picture], origin=(30.0, 70.0), lossless=True)
        offset, length = entry["frames"][0]
        decoded = Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA")
        self.assertEqual(pack.compare("x", 0, picture.crop((10, 10, 50, 70)), decoded, exact=True), [])
        self.assertEqual(decoded.getpixel((10, 10)), (17, 99, 201, 128))

    def test_the_repositorys_rests_are_still_and_their_blinks_change_only_the_eye(self):
        """Each rest is one lossless picture; its blink starts and ends on it, decodes the same outside the eye (a box of
        30 by 30 px at most), and meets the ground as the rest does."""
        table = pack.read_table(pack.OUT)
        rests = pack.moves_table.rest_clips(pack.AGES)
        self.assertEqual(sorted(n for n, r in rests.items() if r["kind"] == "still"),
                         ["middle.seat", "middle.stand", "old.seat", "old.stand"])

        def decoded(name: str) -> list:
            entry = table["clips"][name]
            blob = (pack.OUT / entry["file"]).read_bytes()
            return [np.asarray(Image.open(io.BytesIO(blob[o:o + n])).convert("RGBA")).astype(int) for o, n in entry["frames"]]

        for blink, source in rests.items():
            if source["kind"] != "blink":
                continue
            rest = source["rest"]
            with self.subTest(blink=blink):
                self.assertEqual(len(table["clips"][rest]["frames"]), 1)
                self.assertTrue(table["clips"][rest].get("lossless") and table["clips"][blink].get("lossless"))
                self.assertEqual(table["clips"][blink]["size"], table["clips"][rest]["size"])
                self.assertEqual(table["clips"][blink]["originPx"], table["clips"][rest]["originPx"])
                self.assertEqual(table["clips"][blink]["ground"], table["clips"][rest]["ground"])
                still = decoded(rest)[0]
                frames = decoded(blink)
                self.assertTrue(np.array_equal(frames[0], still) and np.array_equal(frames[-1], still))
                changed = [np.nonzero((np.abs(f - still).max(axis=2) > 0) & (still[..., 3] > 0)) for f in frames[1:-1]]
                self.assertTrue(all(len(ys) for ys, _ in changed), "a blink frame equals the rest")
                for ys, xs in changed:
                    self.assertLessEqual(xs.max() - xs.min(), 30)
                    self.assertLessEqual(ys.max() - ys.min(), 30)

    def test_every_drawn_blink_is_a_move_its_compositions_play(self):
        """The blinks are the grown-up's and the older man's moves in every idle state (the moves table), each led in by the
        rest held 0.4 s so the move's 0.3 s dissolve in ends before the eye moves."""
        moves = pack.load_json(pack.MOVES)
        blinks = {name: move for name, move in moves["moves"].items() if move["clip"].endswith("Blink")}
        self.assertEqual(sorted(blinks), ["middle.blink", "middle.seatBlink", "old.blink", "old.seatBlink"])
        for name, move in blinks.items():
            self.assertEqual(move["hold"]["frame"], 0)
            self.assertGreaterEqual(move["hold"]["seconds"][0], 0.4)
        for age in ("middle", "old"):
            for state in ("standing", "standingTired", "recovering", "seated", "seatedTired"):
                idle = moves["idles"][f"{age}.{state}"]
                blink = f"{age}.seatBlink" if state.startswith("seated") else f"{age}.blink"
                self.assertIn(blink, idle["moves"], f"{age}.{state}")
                self.assertEqual(moves["moves"][blink]["clip"].replace("standBlink", "stand").replace("seatBlink", "seat"),
                                 idle["rest"])


class TransitionTests(unittest.TestCase):
    """The transitions of posture (Three Ages v4 round 2, 16 December 2026; ages.json's `transitions`)."""

    def test_the_lean_eases_from_the_walk_to_plumb_and_back(self):
        stop = pack.transition_lean_weights("stop", [10, 9, 6, 8, 3, 0.5, 0.2, 0.1])
        self.assertEqual((stop[0], stop[-1]), (1.0, 0.0))
        self.assertTrue(all(a >= b for a, b in zip(stop, stop[1:])), stop)
        start = pack.transition_lean_weights("start", [0, 0, 0.5, 3, 2, 6, 9, 10])
        self.assertEqual((start[0], start[-1]), (0.0, 1.0))
        self.assertTrue(all(a <= b for a, b in zip(start, start[1:])), start)
        with self.assertRaises(ValueError):
            pack.transition_lean_weights("stop", [0, 1, 2])

    def test_the_repositorys_transitions_join_their_clips_exactly(self):
        """Each transition's first and last frame decode as the clip it joins there (a rest exactly; the walk's frame 0, both
        lossy, within the packer's colour error), placed by their origins; its kept frames are build.json's; a stop and a start
        lean from the walk's whole lean to plumb, a sit and a rise not at all."""
        table = pack.read_table(pack.OUT)
        sources = pack.transition_sources()
        self.assertEqual(sorted(sources), ["middle.rise", "middle.sit", "middle.start", "middle.stop", "old.rise", "old.sit",
                                           "old.start", "old.stop"])

        def decoded(name: str, index: int):
            entry = table["clips"][name]
            offset, length = entry["frames"][index]
            blob = (pack.OUT / entry["file"]).read_bytes()
            return np.asarray(Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA")).astype(int), entry

        for name, source in sources.items():
            with self.subTest(transition=name):
                entry = table["clips"][name]
                self.assertEqual(len(entry["frames"]), len(source["paths"]))
                for index, joined in ((0, source["startsOn"]), (len(entry["frames"]) - 1, source["endsOn"])):
                    frame, mine = decoded(name, index)
                    picture, theirs = decoded(joined, 0)
                    dx = mine["originPx"][0] - theirs["originPx"][0]
                    dy = mine["originPx"][1] - theirs["originPx"][1]
                    self.assertEqual((dx, dy), (int(dx), int(dy)), "the origins are a whole pixel apart")
                    # Both on one canvas, their origins on one point.
                    ox = max(mine["originPx"][0], theirs["originPx"][0])
                    oy = max(mine["originPx"][1], theirs["originPx"][1])
                    places = [(int(ox - e["originPx"][0]), int(oy - e["originPx"][1])) for e in (mine, theirs)]
                    height = max(y + a.shape[0] for (_, y), a in zip(places, (frame, picture)))
                    width = max(x + a.shape[1] for (x, _), a in zip(places, (frame, picture)))
                    mine_laid = np.zeros((height, width, 4), int)
                    theirs_laid = np.zeros((height, width, 4), int)
                    (x, y), (u, v) = places
                    mine_laid[y:y + frame.shape[0], x:x + frame.shape[1]] = frame
                    theirs_laid[v:v + picture.shape[0], u:u + picture.shape[1]] = picture
                    self.assertTrue(np.array_equal(mine_laid[..., 3], theirs_laid[..., 3]), f"{joined}: the alpha differs")
                    visible = theirs_laid[..., 3] > 0
                    if index in source["restFrames"]:
                        self.assertTrue(np.array_equal(mine_laid[visible], theirs_laid[visible]), f"{joined}: not the rest exactly")
                    else:
                        error = np.abs(mine_laid[..., :3] - theirs_laid[..., :3])[theirs_laid[..., 3] == 255].mean()
                        self.assertLessEqual(error, 2 * pack.MAX_MEAN_ERROR, f"{joined}: colour off by {error:.2f}")
                action = name.split(".")[1]
                lean = entry["ground"].get("lean")
                if action in ("stop", "start"):
                    weights = lean["weights"]
                    self.assertEqual((weights[0], weights[-1]), (1.0, 0.0) if action == "stop" else (0.0, 1.0))
                    self.assertLessEqual(max(abs(a - b) for a, b in zip(weights, weights[1:])), 0.1)
                else:
                    self.assertIsNone(lean)
                    self.assertEqual(entry["ground"]["drop"], "each")


class RepositoryTests(unittest.TestCase):
    def test_the_apps_table_reads_back_clean(self):
        """The packed frames in App/DrawnHome against their own files (the sources' check is `pack.py check`)."""
        self.assertEqual(pack.check_folder(pack.OUT, None), [])

    def test_the_apps_table_carries_the_moves_as_they_are(self):
        self.assertEqual(pack.check_moves_copy(pack.OUT), [])
        table = pack.read_table(pack.OUT)
        self.assertEqual(pack.check_moves(table["moves"], table["clips"]), [])

    def test_the_apps_table_names_every_clip_the_sources_give(self):
        table = pack.read_table(pack.OUT)
        self.assertEqual(sorted(table["clips"]), sorted(c.name for c in pack.clips_from_sources()))
        self.assertEqual(table["pixelsPerUnit"], pack.PIXELS_PER_UNIT)


class HeadTests(unittest.TestCase):
    """The square round his head that Details shows of the walk's one still (`SceneStepStill.head`), against the drawings themselves."""

    def test_the_square_holds_the_head_and_is_filled_by_it(self):
        swift = (pack.ROOT / "Sources" / "SceneRendering" / "SceneStepStill.swift").read_text()
        table = pack.load_json(pack.ROOT / "App" / "DrawnHome" / pack.TABLE)["clips"]
        shares = {"child": 0.2, "middle": 2 / 3, "old": 24 / 45}
        for age, share in shares.items():
            left, side = map(float, re.search(rf"case \.{age}: Head\(left: ([\d.]+), side: ([\d.]+)\)", swift).groups())
            entry = table[f"{age}.walk"]
            count = len(entry["frames"])
            offset, length = entry["frames"][min(int(share * count + 0.5), count - 1)]
            blob = (pack.ROOT / "App" / "DrawnHome" / entry["file"]).read_bytes()
            ink = np.asarray(Image.open(io.BytesIO(blob[offset:offset + length])).convert("RGBA"))[..., 3] > 40
            height, width = ink.shape
            self.assertGreaterEqual(left, 0, age)
            self.assertLessEqual((left + side) * height, width, age)
            # His head, without the scarf: the upper three fifths of the square.
            columns = np.where(ink[:int(0.6 * side * height)].any(axis=0))[0] / height
            self.assertGreater(columns.min(), left, age)
            self.assertLess(columns.max(), left + side, age)
            self.assertGreater(columns.max() - columns.min(), 0.75 * side, age)


if __name__ == "__main__":
    unittest.main()
