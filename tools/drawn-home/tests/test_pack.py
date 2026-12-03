#!/usr/bin/env python3
"""Tests for tools/drawn-home/pack.py on synthetic frames: a clip is cropped to the box round all its frames' ink and its origin
moves with the crop; its frames follow one another in one file and decode at the clip's size with the source's alpha; a rate
that does not divide the drawn count is refused; the check finds a missing file, a cut-short file and bytes left over; the
table the repository carries (App/DrawnHome/drawn-home.json) reads back clean against its files; and every clip carries the
ground its sources give (3 December 2026: how the scene Home stands it on a slope, tools/widget-bake/ground_contact.py).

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
        table = {"format": pack.FORMAT, "version": pack.VERSION, "pixelsPerUnit": pack.PIXELS_PER_UNIT,
                 "clips": {"test.walk": dict(file="drawn-home-test-walk.frames", fps=15, loops=True, source="test", **entry)}}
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

    def test_compares_the_ground(self):
        ground = {"rule": "walk", "height": 1200.0, "anchorX": 0.0, "ramp": [360.0, 31.25], "rampLinear": False, "legs": None,
                  "leanPerDegree": 0.3, "padding": {"top": 4.0, "bottom": 50.0, "behind": 20.0, "ahead": 30.0},
                  "maxSampleOffset": 120.0, "slopes": [-6.0, 18.0]}
        self.assertEqual(pack.compare_ground("test.walk", ground, dict(ground)), [])
        rounded = dict(ground, padding=dict(ground["padding"], bottom=51.0), maxSampleOffset=119.0)
        self.assertEqual(pack.compare_ground("test.walk", rounded, ground), [])
        self.assertTrue(pack.compare_ground("test.walk", None, ground))
        self.assertTrue(pack.compare_ground("test.walk", dict(ground, leanPerDegree=0.0), ground))
        self.assertTrue(pack.compare_ground("test.walk", dict(ground, padding=dict(ground["padding"], top=6.0)), ground))

    def test_refuses_another_format(self):
        table = json.loads((self.folder / pack.TABLE).read_text())
        table["version"] = 99
        (self.folder / pack.TABLE).write_text(json.dumps(table))
        with self.assertRaises(ValueError):
            pack.check_folder(self.folder, None)


class RepositoryTests(unittest.TestCase):
    def test_the_apps_table_reads_back_clean(self):
        """The packed frames in App/DrawnHome against their own files (the sources' check is `pack.py check`)."""
        self.assertEqual(pack.check_folder(pack.OUT, None), [])

    def test_the_apps_table_names_every_clip_the_sources_give(self):
        table = pack.read_table(pack.OUT)
        self.assertEqual(sorted(table["clips"]), sorted(c.name for c in pack.clips_from_sources()))
        self.assertEqual(table["pixelsPerUnit"], pack.PIXELS_PER_UNIT)

    def test_every_clip_carries_the_ground_its_sources_give(self):
        table = pack.read_table(pack.OUT)
        for clip in pack.clips_from_sources():
            frames = [Image.open(p).convert("RGBA") for p in clip.paths]
            self.assertEqual(pack.compare_ground(clip.name, table["clips"][clip.name].get("ground"), pack.ground_of(clip, frames)),
                             [], clip.name)


if __name__ == "__main__":
    unittest.main()
