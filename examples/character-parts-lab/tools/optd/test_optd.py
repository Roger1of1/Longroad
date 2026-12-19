#!/usr/bin/env python3
"""Tests for the option D tools (tools/optd/): the reference, the registration and its refusals, the change mask and the cut, the
hands sheet and the hidden-area fill, on synthetic inputs the tests make from her own parts. Nothing in the repository is written;
the cuts go to a temporary folder.

    /usr/bin/python3 -I examples/character-parts-lab/tools/optd/test_optd.py
    OPTD_NEGATIVES=/path/16.jpg:/path/17.jpg OPTD_BATCH1=/path/batch1 /usr/bin/python3 -I examples/character-parts-lab/tools/optd/test_optd.py

A synthetic edit: the reference with a known face change (her own closed-eye and yawn stand-ins from art/standins/, or a lid curve
and an open mouth painted here), warped by a known similarity (and once a 6 % stretch on cream paper, as Dreamina did to Roger's
605 x 760 base) onto a 2K-like canvas, with a colour cast, a little noise and JPEG compression. Checked: the registration error
(< 1 PSD px), the change mask against the known changed region (IoU >= 0.8), the attachment names and boxes, and that images which
are not edits of the reference are refused: the reference mirrored, the boy with his limbs moved, and (with OPTD_NEGATIVES) the two
real generated images that are new drawings (the back view and the mirrored side view, 14 November 2026). With OPTD_BATCH1 (a
folder with Roger's eye-half.jpg, yawn.jpg, sad.jpg, happy.jpg), his edits register and are cut into the sets expected. Generated
images are never committed.
"""
import io
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cut  # noqa: E402
import hands  # noqa: E402
import hidden  # noqa: E402
import imops  # noqa: E402
import reference  # noqa: E402

LAB = Path(__file__).resolve().parents[2]
STANDINS = LAB / "art" / "standins"
PAPER = np.array([250, 249, 245]) / 255.0


def standin(key, ref):
    """A stand-in image (art/standins/<key>.png) as a premultiplied layer on the reference's window."""
    meta = json.loads((STANDINS / "parts.json").read_text())["images"][key]
    a = np.zeros((ref.h, ref.w, 4))
    x0, y0, x1, y1 = meta["bbox"]
    im = np.asarray(Image.open(STANDINS / f"{key}.png").convert("RGBA"), np.float64) / 255.0
    im[..., :3] *= im[..., 3:4]
    a[y0 - ref.oy:y1 - ref.oy, x0 - ref.ox:x1 - ref.ox] = im
    return a


def painted_face(ref):
    """A closed-lid curve and an open mouth painted here (4x supersampled), as premultiplied layers (eye, mouth)."""
    k = 4
    fb = ref.parts["features"]["bbox"]
    layers = []
    for kind in ("eye", "mouth"):
        im = Image.new("RGBA", (ref.w * k, ref.h * k), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if kind == "eye":
            # a downward arc where her eye's lower lid is, her ink colour
            cx, cy = (fb[0] + 32 - ref.ox) * k, (fb[1] + 62 - ref.oy) * k
            d.arc([cx - 20 * k, cy - 12 * k, cx + 18 * k, cy + 10 * k], 20, 160, fill=(46, 46, 46, 255), width=int(4.5 * k))
        else:
            cx, cy = (fb[0] + 46 - ref.ox) * k, (fb[1] + 108 - ref.oy) * k
            d.ellipse([cx - 11 * k, cy - 14 * k, cx + 11 * k, cy + 14 * k], fill=(132, 50, 54, 255), outline=(46, 46, 46, 255), width=3 * k)
        a = np.asarray(im.resize((ref.w, ref.h), Image.BOX), np.float64) / 255.0
        a[..., :3] *= a[..., 3:4]
        layers.append(a)
    return layers


def edited_reference(ref, eye, mouth, extra=None, paper=None):
    """The reference with the eye and mouth (features, eye_hi) replaced by the given layers, flattened on white (or `paper`;
    float RGB), and the layer order kept: face and below, the new eye and mouth, hair and above."""
    out = ref.composite(ref.below(31))
    for L in (eye, mouth):
        out = L + out * (1 - L[..., 3:4])
    above = ref.composite(ref.above(32))
    out = above + out * (1 - above[..., 3:4])
    rgb = reference.on_white(out) if paper is None else cut.on_paper(out, paper)
    if extra is not None:
        rgb = extra(rgb)
    return rgb


def true_map(s, deg, stretch=1.0):
    """The 2 x 2 map reference -> edit: s R(deg), then x stretched by `stretch`."""
    th = np.radians(deg)
    return np.diag([stretch, 1.0]) @ (s * np.array([[np.cos(th), -np.sin(th)], [np.sin(th), np.cos(th)]]))


def warp_to(img, s, deg, t, size, paper=PAPER, stretch=1.0, fill=None):
    """img (reference px) -> an edit canvas (size = (w, h)) by u = M x + t (true_map), the white paper turned into `paper`
    (multiplied), outside the reference `fill` (default white)."""
    w, h = size
    Mi = np.linalg.inv(true_map(s, deg, stretch))
    vv, uu = np.mgrid[0:h, 0:w].astype(np.float64)
    du, dv = uu - t[0], vv - t[1]
    x, y = Mi[0, 0] * du + Mi[0, 1] * dv, Mi[1, 0] * du + Mi[1, 1] * dv
    return np.clip(imops.sample_cubic(img, x, y, fill=np.ones(3) if fill is None else fill) * paper, 0, 1)


def degrade(img, gain=(1.03, 0.99, 0.96), bias=(3, 0, -4), noise=1.2, quality=85, seed=1):
    rng = np.random.default_rng(seed)
    a = img * np.array(gain) + np.array(bias) / 255.0 + rng.normal(0, noise / 255.0, img.shape)
    buf = io.BytesIO()
    Image.fromarray(imops.to_uint8(a)).save(buf, "JPEG", quality=quality)
    buf.seek(0)
    return np.asarray(Image.open(buf).convert("RGB"), np.float64) / 255.0


def registration_error(reg, s, deg, t, ref, pts=None, stretch=1.0):
    """Largest distance (PSD px) between where the true and the estimated transforms send reference points (the face's box and
    the figure's box corners), measured back in the reference."""
    Mi = np.linalg.inv(true_map(s, deg, stretch))
    if pts is None:
        x0, y0, x1, y1 = ref.parts["face"]["bbox"]
        face = [(x - ref.ox, y - ref.oy) for x in (x0, x1) for y in (y0, y1)]
        figure = [(x, y) for x in (120, ref.w - 120) for y in (120, ref.h - 120)]
        pts = np.array(face + figure, np.float64)
    eu, ev = reg.to_edit(pts[:, 0], pts[:, 1])
    du, dv = eu - t[0], ev - t[1]
    x, y = Mi[0, 0] * du + Mi[0, 1] * dv, Mi[1, 0] * du + Mi[1, 1] * dv
    return float(np.hypot(x - pts[:, 0], y - pts[:, 1]).max())


def iou(a, b):
    return float((a & b).sum() / max((a | b).sum(), 1))


def roundtrip(img, s, deg, t, size, stretch=1.0):
    """img warped onto the edit's canvas and sampled back into the reference's pixels (cubic both ways, nothing else): what the
    edit's resolution and the two resamplings leave of it. A 4 px stroke comes back about a pixel wider and softer."""
    E = warp_to(img, s, deg, t, size, paper=np.ones(3), stretch=stretch)
    M = true_map(s, deg, stretch)
    ys, xs = np.mgrid[0:img.shape[0], 0:img.shape[1]].astype(np.float64)
    return imops.sample_cubic(E, M[0, 0] * xs + M[0, 1] * ys + t[0], M[1, 0] * xs + M[1, 1] * ys + t[1], fill=np.ones(3))


def truth(ref, E0, R, warp=None):
    """The known changed region: where the synthetic edit differs visibly from the reference (delta E > 8, specks dropped), both
    taken through the same round trip to the edit's canvas when `warp` (s, deg, t, size[, stretch]) is given, so the region is
    measured at the resolution the cutter sees (noise, colour cast and JPEG are still the cutter's to handle)."""
    if warp is not None:
        E0, R = roundtrip(E0, *warp), roundtrip(R, *warp)
    d = imops.delta_e(imops.srgb_to_lab(np.clip(E0, 0, 1)), imops.srgb_to_lab(np.clip(R, 0, 1)))
    return imops.remove_small(d > 8, cut.MIN_SPECK)


class OptdTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.out = Path(cls.tmp.name)
        cls.ref = reference.Reference()
        cls.R = cls.ref.rgb()
        cls.quiet = lambda *a, **k: None

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def cut(self, E, name, **kw):
        return cut.run(E, "faces", name, out=self.out, ref=self.ref, log=self.quiet, **kw)

    def test_reference_is_reproduced(self):
        ref = self.ref
        self.assertEqual(ref.box, [349, 168, 1405, 1576])
        self.assertEqual((ref.w, ref.h), (1056, 1408))
        # the float layers composite to Pillow's image within rounding
        flat = reference.on_white(ref.composite(ref.order))
        self.assertLess(np.abs(flat - self.R).max(), 1.5 / 255)
        given = os.environ.get("OPTD_REFERENCE")
        if given and Path(given).exists():
            self.assertTrue(np.array_equal(np.asarray(Image.open(given).convert("RGB")), np.asarray(ref.image())))

    def check_edit(self, E0, name, s, deg, t, size, expect, extra_check=None, **degrade_kw):
        E = degrade(warp_to(E0, s, deg, t, size), **degrade_kw)
        res = self.cut(E, name)
        reg = res["registration_object"]
        self.assertTrue(reg.accepted, reg.reasons)
        err = registration_error(reg, s, deg, t, self.ref)
        T = truth(self.ref, E0, self.R, (s, deg, t, size))
        got = res["masks"]["changed"]
        score = iou(got, T)
        self.assertLess(err, 1.0, f"registration error {err:.3f} PSD px")
        self.assertGreaterEqual(score, 0.8, f"change mask IoU {score:.3f}")
        atts = res["sets"]["features"]["attachments"]
        self.assertEqual(sorted(atts), sorted(expect))
        self.assertTrue(res["sets"]["features"]["complete"])
        self.assertEqual(res["recommended"], "features")
        for key, e in atts.items():
            self.assertTrue((self.out / name / e["file"]).exists())
            x0, y0, x1, y1 = e["bbox"]
            fb = self.ref.parts["face"]["bbox"]
            self.assertTrue(fb[0] - 6 <= x0 and x1 <= fb[2] + 6 and fb[1] - 40 <= y0 and y1 <= fb[3] + 6, (key, e["bbox"]))
        print(f"\n  {name}: registration error {err:.3f} PSD px (residual {reg.metrics['residual_median_px']} px median), "
              f"change mask IoU {score:.3f} ({int(got.sum())} px found, {int(T.sum())} px known), "
              + ", ".join(f"{k} dE {v['palette_delta_e']['part']['mean']}/{v['palette_delta_e']['part']['p95']}" for k, v in atts.items()
                          if v["palette_delta_e"]["part"]), file=sys.stderr)
        if extra_check:
            extra_check(res, E0)
        return res, err, score

    def test_yawn_from_her_standins(self):
        ref = self.ref
        eye, mouth = standin("eye.closed", ref), standin("mouth.yawn", ref)
        E0 = edited_reference(ref, eye, mouth)

        def same_as_standins(res, _):
            # the cut eye and mouth are her stand-ins again: their alpha overlaps and their colours match
            for key, L in (("eye.closed", eye), ("mouth.yawn", mouth)):
                A = res["cut_layers"]["features"][key.split(".")[0]]
                Lw = L[cut.Regions(ref, cut.BATCHES["faces"]).win]
                a, b = A[..., 3] > 0.5, Lw[..., 3] > 0.5
                self.assertGreaterEqual(iou(a, b), 0.7, key)
        self.check_edit(E0, "yawn", 1.4545, 0.8, (13.3, -7.6), (1536, 2048), ["eye.closed", "mouth.yawn"], same_as_standins)

    def test_painted_closed_eye_and_open_mouth(self):
        eye, mouth = painted_face(self.ref)
        E0 = edited_reference(self.ref, eye, mouth)
        self.check_edit(E0, "painted", 1.7, -1.3, (-60.0, 35.0), (1792, 2400), ["eye.painted", "mouth.painted"],
                        gain=(0.97, 1.02, 1.05), bias=(-5, 2, 4))

    def test_stretched_on_cream_paper(self):
        """Roger's batch 1 case: a base on cream paper stretched 6 % across into a 3:4 frame, the model's colour drift."""
        eye, mouth = standin("eye.closed", self.ref), standin("mouth.yawn", self.ref)
        E0 = edited_reference(self.ref, eye, mouth)
        cream = np.array([246, 240, 228]) / 255.0
        Ec = edited_reference(self.ref, eye, mouth, paper=cream)
        E = degrade(warp_to(Ec, 1.55, 0.0, (-270.0, -140.0), (1500, 2000), paper=np.ones(3), stretch=1.0 / 1.053, fill=cream),
                    gain=(0.95, 0.97, 1.02), bias=(4, 2, -3))
        res = self.cut(E, "yawn")
        reg = res["registration_object"]
        self.assertTrue(reg.accepted, reg.reasons)
        err = registration_error(reg, 1.55, 0.0, (-270.0, -140.0), self.ref, stretch=1.0 / 1.053)
        score = iou(res["masks"]["changed"], truth(self.ref, E0, self.R, (1.55, 0.0, (-270.0, -140.0), (1500, 2000), 1.0 / 1.053)))
        print(f"\n  stretched on cream: registration error {err:.3f} PSD px, anisotropy {reg.metrics['anisotropy']}, change mask IoU "
              f"{score:.3f}", file=sys.stderr)
        self.assertLess(err, 1.0)
        self.assertGreaterEqual(score, 0.8)
        self.assertEqual(sorted(res["sets"]["features"]["attachments"]), ["eye.closed", "mouth.yawn"])

    def test_other_aspect_and_a_change_elsewhere(self):
        """Ratio not Auto (a square canvas, the figure smaller) and an unintended blot on the sweater: registered, the blot
        reported and not cut."""
        ref = self.ref
        ys, xs = np.mgrid[0:ref.h, 0:ref.w]
        spot = np.hypot(xs - 480.0, ys - 640.0) < 14          # on the sweater, far from the face (reference px)

        def blot(rgb):
            return np.where(spot[..., None], np.array([0.55, 0.35, 0.2]), rgb)
        E0 = edited_reference(ref, standin("eye.half", ref), standin("mouth.smile", ref), extra=blot)
        R_blot = blot(self.R)

        def blot_reported(res, _):
            self.assertGreater(res["changes"]["outside_px"], 300)
            self.assertTrue(any("outside" in w for w in res["warnings"]))
        E = degrade(warp_to(E0, 1.25, 0.4, (370.0, 150.0), (2048, 2048)))
        res = self.cut(E, "half")
        reg = res["registration_object"]
        self.assertTrue(reg.accepted, reg.reasons)
        self.assertLess(registration_error(reg, 1.25, 0.4, (370.0, 150.0), ref), 1.0)
        T = truth(ref, E0, R_blot, (1.25, 0.4, (370.0, 150.0), (2048, 2048))) & cut.Regions(ref, cut.BATCHES["faces"]).allowed
        self.assertGreaterEqual(iou(res["masks"]["changed"], T), 0.8)
        self.assertEqual(sorted(res["sets"]["features"]["attachments"]), ["eye.half"])
        blot_reported(res, E0)

    def test_hands_sheet_from_her_hand(self):
        """A sheet of two hands made from her own near hand's shape (cut across her forearm where hands.py puts a sheet's wrist,
        filled with her skin, an outline drawn round all but the cut, 3x larger, turned 40 and -70 degrees): cut back onto her
        wrist, it covers her hand again at her scale."""
        her = Image.open(LAB / "art" / "original" / "hand_near.png").convert("RGBA")
        a = np.asarray(her, np.float64) / 255
        H = hands.her_hand("near")
        ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]].astype(np.float64)
        s_along = (np.stack([xs + H["bbox"][0], ys + H["bbox"][1]], -1) - H["wrist"]) @ H["d"]
        shape = (a[..., 3] > 0.5) & (s_along >= -hands.BACK)
        sheet = Image.new("RGB", (1200, 800), (252, 252, 250))
        for i, deg in enumerate((40, -70)):
            k = 3
            big = np.repeat(np.repeat(shape, k, 0), k, 1)
            big_s = np.repeat(np.repeat(s_along, k, 0), k, 1)
            ring = imops.dilate(big, 4) & ~big & (big_s >= -hands.BACK + 0.5)
            rgba = np.zeros(big.shape + (4,))
            rgba[big] = [254, 232, 214, 255]
            rgba[ring] = [70, 45, 40, 255]
            piece = Image.fromarray(rgba.astype(np.uint8), "RGBA").rotate(deg, expand=True, resample=Image.BICUBIC)
            sheet.paste(piece, (80 + i * 560, 120), piece)
        f = self.out / "hands-sheet.png"
        sheet.save(f)
        res = hands.run(str(f), ["one", "two"], [0, 0], far=(), out=self.out, log=lambda *x: None)
        meta = json.loads((LAB / "art" / "parts.json").read_text())["parts"]["hand_near"]["bbox"]
        for key in ("hand_near.one", "hand_near.two"):
            e = res["attachments"][key]
            got = np.asarray(Image.open(self.out / "hands" / e["file"]), np.float64)[..., 3] / 255 > 0.5
            canvas_a, canvas_b = np.zeros((1700, 2600), bool), np.zeros((1700, 2600), bool)
            x0, y0, x1, y1 = e["bbox"]
            canvas_a[y0:y1, x0:x1] = got
            canvas_b[meta[1]:meta[3], meta[0]:meta[2]] = shape
            score = iou(canvas_a, canvas_b)
            print(f"\n  hands: {key} covers her hand with IoU {score:.3f} (scale {e['scale']}, length {e['length_vs_hers']} x hers)", file=sys.stderr)
            self.assertGreaterEqual(score, 0.8, key)
            self.assertLess(abs(e["scale"] - 1 / 3), 0.03, key)

    def test_hidden_fill(self):
        """The boy without his arms, his torso as she painted it under them: registered with the arms left out, the chest and
        pelvis filled where the near arm covered them, in her sweater's colours."""
        ref = self.ref
        keep = [n for n in ref.order if n not in hidden.REMOVED]
        E0 = reference.on_white(ref.composite(keep))
        E = degrade(warp_to(E0, 1.5, 0.3, (20.0, -30.0), (1584, 2112)))
        res = hidden.run(E, "no_arms_test", out=self.out, log=lambda *x: None, ref=ref)
        self.assertTrue(res["registration"]["accepted"], res["registration"]["reasons"])
        for key in hidden.TARGETS:
            e = res["images"][key]
            self.assertGreater(e["filled_px"], 0.8 * e["covered_px"], key)
            self.assertLess(e["palette_delta_e"]["mean"], 6, key)
            self.assertTrue((self.out / "no_arms_test" / f"{key}.png").exists())
        print("\n  hidden: " + ", ".join(f"{k} {e['filled_px']} px filled, dE {e['palette_delta_e']['mean']}/{e['palette_delta_e']['p95']}"
                                      for k, e in res["images"].items()), file=sys.stderr)

    def test_real_batch1(self):
        d = os.environ.get("OPTD_BATCH1")
        if not d or not Path(d).is_dir():
            self.skipTest("set OPTD_BATCH1 to the folder with Roger's eye-half.jpg, yawn.jpg, sad.jpg, happy.jpg (never committed)")
        expect = {"half": ("eye-half.jpg", "features"), "yawn": ("yawn.jpg", "head"), "sad": ("sad.jpg", "head"), "happy": ("happy.jpg", "head")}
        for name, (f, which) in expect.items():
            with self.subTest(edit=f):
                res = self.cut(str(Path(d) / f), name)
                reg = res["registration"]
                self.assertTrue(reg["accepted"], reg["reasons"])
                self.assertLess(reg["residual_median_px"], 1.0)
                self.assertEqual(res["recommended"], which)
                print(f"\n  {f}: residual {reg['residual_median_px']} px median, IoU {reg['silhouette_iou']}, local "
                      f"{reg['local']['shift_px']} px {reg['local']['rotation_deg']} deg, {res['changes']['inside_px']} px changed, "
                      f"recommended {which}", file=sys.stderr)

    def test_mirrored_reference_is_refused(self):
        E = degrade(warp_to(self.R[:, ::-1], 1.45, 0.0, (10.0, 5.0), (1536, 2048)))
        res = self.cut(E, "yawn")
        self.assertFalse(res["registration"]["accepted"])
        self.assertTrue((self.out / "yawn" / "refused.json").exists())
        self.assertFalse(list((self.out / "yawn").glob("eye.*.png")))

    def test_moved_limbs_are_refused(self):
        """The boy redrawn in another pose: his arms, legs and scarf turned about their joints."""
        ref = self.ref
        L = json.loads((LAB / "art" / "landmarks.json").read_text())
        turns = {"uarm_near": ("shoulderN", 35), "farm_near": ("shoulderN", 35), "hand_near": ("shoulderN", 35),
                 "thigh_near": ("hip", -30), "shin_near": ("hip", -30), "shoe_near": ("hip", -30),
                 "thigh_far": ("hip", 25), "shin_far": ("hip", 25), "shoe_far": ("hip", 25), "scarf_tail": ("neckBase", -40)}
        out = np.zeros((ref.h, ref.w, 4))
        for n in ref.order:
            layer = ref.layer(n)
            if n in turns:
                px, py = L[turns[n][0]]
                im = Image.fromarray(imops.to_uint8(np.concatenate([np.where(layer[..., 3:4] > 0, layer[..., :3] / np.maximum(layer[..., 3:4], 1e-6), 0), layer[..., 3:4]], -1)), "RGBA")
                im = im.rotate(turns[n][1], resample=Image.BICUBIC, center=(px - ref.ox, py - ref.oy))
                layer = np.asarray(im, np.float64) / 255.0
                layer[..., :3] *= layer[..., 3:4]
            out = layer + out * (1 - layer[..., 3:4])
        E = degrade(warp_to(reference.on_white(out), 1.45, 0.0, (10.0, 5.0), (1536, 2048)))
        res = self.cut(E, "yawn")
        self.assertFalse(res["registration"]["accepted"], res["registration"])

    def test_real_non_edits_are_refused(self):
        paths = [p for p in os.environ.get("OPTD_NEGATIVES", "").split(":") if p]
        if not paths:
            self.skipTest("set OPTD_NEGATIVES=16.jpg:17.jpg (the real back view and mirrored side view; never committed)")
        for p in paths:
            with self.subTest(image=p):
                res = self.cut(p, "yawn")
                reg = res["registration"]
                self.assertFalse(reg["accepted"])
                print(f"\n  {Path(p).name}: refused: {'; '.join(reg['reasons'])}", file=sys.stderr)


if __name__ == "__main__":
    unittest.main(verbosity=2)
