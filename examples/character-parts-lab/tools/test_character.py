#!/usr/bin/env python3
"""Tests for the character importer (tools/extract_psd.py, tools/character.py, tools/make_test_bodies.py) on deliveries the tests
write themselves: a test body as a folder of PNGs and as a PSD (tools/test_psd_read.py's writer), with a group, a skipped layer,
touching dots and missing pieces. No real PSD is needed and nothing in the repository is written.

    /usr/bin/python3 examples/character-parts-lab/tools/test_character.py
"""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extract_psd  # noqa: E402
import make_standins  # noqa: E402
import make_test_bodies  # noqa: E402
from test_psd_read import write_psd  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]


def layers_of(folder):
    """The delivery's PNGs as PSD layers (cropped, at their offsets)."""
    out = []
    for png in sorted(folder.glob("*.png")):
        a = np.asarray(Image.open(png).convert("RGBA"))
        rgba, box = extract_psd.crop(a, [0, 0, a.shape[1], a.shape[0]])
        out.append({"name": png.stem, "rgba": rgba, "left": box[0], "top": box[1]})
    return out


class CharacterImportTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.dir = Path(cls.tmp.name)
        cls.folder = make_test_bodies.delivery("test_elder", cls.dir / "elder")
        cls.lm = json.loads((ROOT / "art" / "landmarks.json").read_text())

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def extract(self, inputs):
        rep = extract_psd.Report()
        images, lm, _ = extract_psd.extract([str(p) for p in inputs], rep)
        return images, lm, rep

    def test_folder_finds_the_skeleton(self):
        images, lm, rep = self.extract([self.folder])
        self.assertEqual(rep.errors, [])
        exact = make_test_bodies.exact_landmarks(self.lm, make_test_bodies.BODIES["test_elder"])
        for k, q in exact.items():
            self.assertLess(np.hypot(lm[k][0] - q[0], lm[k][1] - q[1]), 0.6, k)
        for k in ("crown", "eye", "hairPivot", "tuftBack", "tuftFront"):
            self.assertIn(k, lm)
        self.assertIn("scarf_tail.blown", images, "a bare slot layer is its default attachment")

    def test_psd_matches_the_folder(self):
        layers = layers_of(self.folder)
        # One part as a group of two layers (line and colour), a skipped sketch, a hidden attachment
        hand = next(l for l in layers if l["name"] == "hand_near.relaxed")
        a = hand["rgba"]
        top, bottom = a.copy(), a.copy()
        top[a.shape[0] // 2:] = 0
        bottom[:a.shape[0] // 2] = 0
        layers.remove(hand)
        layers += [{"name": "hand_near.relaxed", "children": [{"name": "colour", "rgba": bottom, "left": hand["left"], "top": hand["top"]},
                                                              {"name": "line", "rgba": top, "left": hand["left"], "top": hand["top"]}]},
                   {"name": "图层 3", "rgba": np.full((8, 8, 4), 200, np.uint8), "left": 10, "top": 10, "hidden": True},
                   {"name": "hand_near.open", "rgba": a, "left": hand["left"], "top": hand["top"], "hidden": True}]
        psd = self.dir / "elder.psd"
        write_psd(psd, *extract_psd.CANVAS, layers)
        images, lm, rep = self.extract([psd])
        self.assertEqual(rep.errors, [])
        self.assertTrue(any("图层 3" in n for n in rep.notes), "the non-ASCII layer is listed as skipped")
        f_images, f_lm, _ = self.extract([self.folder])
        self.assertEqual(lm, f_lm)
        self.assertEqual(set(images) - {"hand_near.open"}, set(f_images))
        self.assertIn("hand_near.open", images, "hidden layers count")
        for k, (img, box) in f_images.items():
            self.assertEqual(images[k][1], box, k)
            d = np.abs(images[k][0].astype(int) - img.astype(int))
            self.assertLessEqual(int(d[..., 3].max()), 0, k)
            self.assertLessEqual(int(d[..., :3][img[..., 3] > 0].max(initial=0)), 1, k)

    def test_two_psds_on_one_canvas(self):
        layers = layers_of(self.folder)
        hands = [l for l in layers if l["name"].startswith("hand_")]
        body = [l for l in layers if not l["name"].startswith("hand_")]
        write_psd(self.dir / "body.psd", *extract_psd.CANVAS, body)
        write_psd(self.dir / "hands.psd", *extract_psd.CANVAS, hands)
        images, lm, rep = self.extract([self.dir / "body.psd", self.dir / "hands.psd"])
        self.assertEqual(rep.errors, [])
        self.assertIn("hand_far.relaxed", images)

    def test_errors(self):
        layers = layers_of(self.folder)
        # A missing dot, a missing required layer
        pivots = next(l for l in layers if l["name"] == "pivots")
        a = pivots["rgba"].copy()
        hip = np.array(make_test_bodies.exact_landmarks(self.lm, make_test_bodies.BODIES["test_elder"])["hip"]) - [pivots["left"], pivots["top"]]
        a[int(hip[1]) - 9:int(hip[1]) + 10, int(hip[0]) - 9:int(hip[0]) + 10] = 0
        bad = [l for l in layers if l["name"] not in ("pivots", "shin_far")] + [{**pivots, "rgba": a}]
        write_psd(self.dir / "bad.psd", *extract_psd.CANVAS, bad)
        _, _, rep = self.extract([self.dir / "bad.psd"])
        text = " ".join(rep.errors)
        self.assertIn("pivots missing", text)
        self.assertIn("missing layer 'shin_far'", text)
        # A flat drawing: no named layers
        write_psd(self.dir / "flat.psd", *extract_psd.CANVAS, [{"name": "图层 1", "rgba": np.full((40, 40, 4), 255, np.uint8), "left": 0, "top": 0}])
        _, _, rep = self.extract([self.dir / "flat.psd"])
        self.assertTrue(any("pose reference" in e for e in rep.errors), rep.errors)

    def test_touching_dots_split(self):
        """The spec puts the near and the far shoulder on one point: two dots that touch are one blob, split in two."""
        pts = [(100.0, 100.0), (108.0, 104.0), (300.0, 300.0), (500.0, 120.0)]
        layer = make_test_bodies.dots_layer(pts)
        rgba, box = extract_psd.crop(layer, [0, 0, layer.shape[1], layer.shape[0]])
        found = sorted(extract_psd.dots(rgba, box))
        self.assertEqual(len(found), 4)
        for p, q in zip(sorted(pts), found):
            self.assertLess(np.hypot(p[0] - q[0], p[1] - q[1]), 1.5)

    def test_hungarian(self):
        cost = np.array([[4, 1, 3], [2, 0, 5], [3, 2, 2]], float)
        self.assertEqual(extract_psd.hungarian(cost), [1, 0, 2])

    def test_slot_table_matches_the_rig(self):
        js = "const R=require('./lab/rig.js');console.log(JSON.stringify(R.RIG_SLOTS.map(s=>[s.slot,s.attachments||[]])))"
        rig = json.loads(subprocess.run(["node", "-e", js], cwd=ROOT, capture_output=True, text=True, check=True).stdout)
        self.assertEqual(rig, [[s[0], s[1]] for s in extract_psd.SLOTS])

    def test_committed_bodies_are_up_to_date(self):
        reg = json.loads((ROOT / "characters" / "index.json").read_text())
        for c in reg["characters"]:
            d = ROOT / c["dir"]
            info = json.loads((d / "character.json").read_text())
            if c["id"] == reg["default"]:
                self.assertEqual(info["art"], "../../art")
                continue
            st, manifest = make_standins.build_character(d)
            self.assertEqual(make_standins.check_standins(d / "standins", st, manifest), [], c["id"])
            if c["id"] in make_test_bodies.BODIES:
                self.assertTrue(info.get("testOnly"))
                exact = make_test_bodies.exact_landmarks(self.lm, make_test_bodies.BODIES[c["id"]])
                lm = json.loads((d / "landmarks.json").read_text())
                for k, q in exact.items():
                    self.assertLess(np.hypot(lm[k][0] - q[0], lm[k][1] - q[1]), 0.6, f"{c['id']} {k}")


if __name__ == "__main__":
    unittest.main(verbosity=1)
