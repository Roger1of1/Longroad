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
import psd_read  # noqa: E402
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

    def test_unnamed_psd_with_a_layer_map(self):
        """A Procreate export (layers named "图层 n"): the layer map names them by index, composites two layers of one part, splits
        one layer holding two parts by clip boxes, keeps an extra image, and the landmarks file stands in for the pivots layer."""
        layers = [l for l in layers_of(self.folder) if l["name"] != "pivots"]
        names = [l["name"] for l in layers]
        hand = layers[names.index("hand_near.relaxed")]
        a = hand["rgba"]
        top, bottom = a.copy(), a.copy()
        top[a.shape[0] // 2:] = 0
        bottom[:a.shape[0] // 2] = 0
        eye, mouth = layers[names.index("eye.open")], layers[names.index("mouth.smile")]
        both = np.zeros((mouth["top"] + mouth["rgba"].shape[0] - eye["top"], max(eye["left"] + eye["rgba"].shape[1], mouth["left"] + mouth["rgba"].shape[1]) - min(eye["left"], mouth["left"]), 4), np.uint8)
        x0 = min(eye["left"], mouth["left"])
        both[:eye["rgba"].shape[0], eye["left"] - x0:eye["left"] - x0 + eye["rgba"].shape[1]] = eye["rgba"]
        both[mouth["top"] - eye["top"]:, mouth["left"] - x0:mouth["left"] - x0 + mouth["rgba"].shape[1]] |= mouth["rgba"]
        split = mouth["top"]
        out, mapping = [], {}
        for l in layers:
            if l is hand:
                for part in (bottom, top):
                    mapping[str(len(out))] = {"name": f"图层 {len(out)}", "to": "hand_near.relaxed"}
                    out.append({**l, "rgba": part, "name": f"图层 {len(out)}"})
            elif l is eye:
                mapping[str(len(out))] = {"name": "从选区", "split": [{"to": "eye.open", "clip": [0, 0, 9999, split]}, {"to": "mouth.smile", "clip": [0, split, 9999, 9999]}]}
                out.append({"name": "从选区", "rgba": both, "left": x0, "top": eye["top"]})
            elif l is mouth:
                continue
            else:
                mapping[str(len(out))] = {"name": f"图层 {len(out)}", "to": l["name"]}
                out.append({**l, "name": f"图层 {len(out)}"})
        mapping[str(len(out))] = {"name": "puff", "to": "extra:breath"}
        out.append({"name": "puff", "rgba": np.full((6, 6, 4), 255, np.uint8), "left": 40, "top": 40})
        mapping[str(len(out))] = {"name": "sketch", "to": "skip"}
        out.append({"name": "sketch", "rgba": np.full((6, 6, 4), 90, np.uint8), "left": 60, "top": 60, "hidden": True})
        psd = self.dir / "unnamed.psd"
        write_psd(psd, *extract_psd.CANVAS, out)
        (self.dir / "map.json").write_text(json.dumps({"format": "longroad-layer-map", "version": 1, "layers": mapping}, ensure_ascii=False))
        _, f_lm, _ = self.extract([self.folder])
        (self.dir / "lm.json").write_text(json.dumps({k: f_lm[k] for k in [p[1] for p in extract_psd.PIVOTS]}))
        rep = extract_psd.Report()
        images, lm, _ = extract_psd.extract([str(psd)], rep, extract_psd.read_map(self.dir / "map.json"), self.dir / "lm.json")
        self.assertEqual(rep.errors, [])
        f_images, _, _ = self.extract([self.folder])
        self.assertEqual(set(images) - {"extra:breath"}, set(f_images))
        self.assertIn("extra:breath", images)
        for k in ("hand_near.relaxed", "eye.open", "mouth.smile", "shin_far"):
            self.assertEqual(images[k][1], f_images[k][1], k)
            self.assertLessEqual(int(np.abs(images[k][0][..., 3].astype(int) - f_images[k][0][..., 3].astype(int)).max()), 1, k)
        self.assertEqual(lm["hip"], f_lm["hip"])
        # A map for another file: a name that does not match, a layer left out
        bad = {**mapping, "0": {**mapping["0"], "name": "图层 99"}}
        del bad[str(len(out) - 1)]
        (self.dir / "bad-map.json").write_text(json.dumps({"format": "longroad-layer-map", "version": 1, "layers": bad}, ensure_ascii=False))
        rep = extract_psd.Report()
        extract_psd.extract([str(psd)], rep, extract_psd.read_map(self.dir / "bad-map.json"), self.dir / "lm.json")
        text = " ".join(rep.errors)
        self.assertIn("the map says '图层 99'", text)
        self.assertIn("is not in the layer map", text)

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

    def test_display_p3_and_a_hidden_far_arm(self):
        """A Procreate export carries a Display P3 profile: its name is read and the colours are converted to sRGB. A side view
        without the far arm imports, and the stand-ins copy the near arm to the far side, darker, marked interim."""
        # The conversion: P3's red is outside sRGB (clipped to sRGB's red), grey stays grey, an sRGB colour sent to P3 comes back
        px = np.array([[[255, 0, 0, 255], [128, 128, 128, 200], [0, 0, 0, 0]]], np.uint8)
        out = extract_psd.p3_to_srgb(px)
        self.assertEqual(out[0, 0].tolist(), [255, 0, 0, 255])
        self.assertEqual(out[0, 1].tolist(), [128, 128, 128, 200])
        dec = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
        enc = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)
        coat = np.array([229, 196, 126]) / 255.0   # the first PSD's sweater, sRGB
        p3 = np.round(enc(np.linalg.solve(extract_psd.P3_TO_SRGB, dec(coat))) * 255).astype(np.uint8)
        back = extract_psd.p3_to_srgb(np.array([[[*p3, 255]]], np.uint8))[0, 0, :3]
        self.assertLessEqual(int(np.abs(back.astype(int) - np.round(coat * 255).astype(int)).max()), 1)
        # A side view: the delivery's PSD without the far arm, its file carrying a Display P3 profile (image resource 1039)
        layers = [l for l in layers_of(self.folder) if not l["name"].startswith(("uarm_far", "farm_far", "hand_far"))]
        psd = self.dir / "side.psd"
        write_psd(psd, *extract_psd.CANVAS, layers)
        desc = b"desc" + bytes(4) + (len(b"Display P3") + 1).to_bytes(4, "big") + b"Display P3\0"
        icc = bytearray(128) + (1).to_bytes(4, "big") + b"desc" + (144).to_bytes(4, "big") + len(desc).to_bytes(4, "big") + desc
        block = b"8BIM" + (1039).to_bytes(2, "big") + b"\0\0" + len(icc).to_bytes(4, "big") + bytes(icc) + bytes(len(icc) % 2)
        data = psd.read_bytes()
        self.assertEqual(data[26:34], bytes(8))   # no colour mode data, no image resources
        psd.write_bytes(data[:30] + len(block).to_bytes(4, "big") + block + data[34:])
        self.assertEqual(psd_read.read_psd(psd).icc_name, "Display P3")
        rep = extract_psd.Report()
        images, lm, _ = extract_psd.extract([str(psd)], rep)
        self.assertEqual(rep.errors, [])
        self.assertTrue(any("Display P3" in n for n in rep.notes) and any("no far arm" in n for n in rep.notes), rep.notes)
        f_images, _, _ = self.extract([self.folder])
        a, b = images["thigh_near"][0], f_images["thigh_near"][0]
        self.assertTrue(np.array_equal(a[..., :3], extract_psd.p3_to_srgb(b)[..., :3]))
        out = self.dir / "side"
        extract_psd.write(out, images, lm, extract_psd.CANVAS)
        st, manifest = make_standins.build_character(out)
        for key, near in [("uarm_far", "uarm_near"), ("farm_far", "farm_near"), ("hand_far.relaxed", "hand_near.relaxed")]:
            self.assertIn(key, st)
            entry = manifest["images"][key]
            self.assertEqual(entry["interim"]["sources"], [near])
            self.assertTrue(entry["interim"]["interim"])
        self.assertEqual(manifest["slots"]["hand_far"]["attachments"], ["relaxed", "open", "fist"])
        # Darker, as the first PSD's far upper arm is drawn
        shade = make_standins.far_shade("uarm")
        self.assertTrue((shade < 1).all() and (shade > 0.7).all())
        far, near = np.asarray(st["uarm_far"][0], float), np.asarray(Image.open(out / "uarm_near.png").convert("RGBA"), float)
        self.assertLess(far[..., :3][far[..., 3] > 250].mean(), near[..., :3][near[..., 3] > 250].mean())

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
            # A body imported with a layer map and a landmarks file (the older man): its skeleton is that file's, and both are kept
            src = info.get("source", {})
            if src.get("landmarks"):
                self.assertTrue((ROOT / src["layerMap"]).exists(), c["id"])
                given = json.loads((ROOT / src["landmarks"]).read_text())
                lm = json.loads((d / "landmarks.json").read_text())
                for k, q in given.items():
                    if not k.startswith("_"):
                        self.assertEqual(lm[k], [float(q[0]), float(q[1])], f"{c['id']} {k}")


if __name__ == "__main__":
    unittest.main(verbosity=1)
