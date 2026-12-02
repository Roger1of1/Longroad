#!/usr/bin/env python3
"""Tests for tools/drawn-home/pack.py on synthetic frames: a clip is cropped to the box round all its frames' ink and its origin
moves with the crop; its frames follow one another in one file and decode at the clip's size with the source's alpha; a rate
that does not divide the drawn count is refused; each clip's ground (2 December 2026) follows its action and its age's height;
the check finds a missing file, a cut-short file, bytes left over and a ground that is not the packer's; and the table the
repository carries (App/DrawnHome/drawn-home.json) reads back clean against its files.

    python3 -I tools/drawn-home/tests/test_pack.py
"""
from __future__ import annotations

import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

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
                                         "part": 15.0, "contact": 6.0})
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

    def test_refuses_an_action_it_has_no_ground_for_and_an_age_without_a_stand(self):
        entries = self.entries()
        entries["kid.cartwheel"] = entries["kid.walk"]
        with self.assertRaises(ValueError):
            pack.grounds(entries)
        entries = self.entries()
        entries["old.walk"] = entries["kid.walk"]
        with self.assertRaises(ValueError):
            pack.grounds(entries)


class RepositoryTests(unittest.TestCase):
    def test_the_apps_table_reads_back_clean(self):
        """The packed frames in App/DrawnHome against their own files (the sources' check is `pack.py check`)."""
        self.assertEqual(pack.check_folder(pack.OUT, None), [])

    def test_the_apps_table_names_every_clip_the_sources_give(self):
        table = pack.read_table(pack.OUT)
        self.assertEqual(sorted(table["clips"]), sorted(c.name for c in pack.clips_from_sources()))
        self.assertEqual(table["pixelsPerUnit"], pack.PIXELS_PER_UNIT)


if __name__ == "__main__":
    unittest.main()
