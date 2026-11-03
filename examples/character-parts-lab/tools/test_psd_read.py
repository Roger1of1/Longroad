#!/usr/bin/env python3
"""Tests for tools/psd_read.py on small PSDs that the tests write themselves (write_psd, below), so no real file is needed.

    /usr/bin/python3 examples/character-parts-lab/tools/test_psd_read.py

write_psd is a minimal PSD writer (8-bit RGB, raw or RLE channels, Unicode names, hidden layers, groups, layer offsets, opacity,
blend modes, clipping, and the merged image) for tests and fixtures; tools/test_character.py uses it to import a test body
through a PSD. Standard library and NumPy only.
"""
import struct
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import psd_read  # noqa: E402


def packbits(row):
    """PackBits-encode one row (bytes): runs of 3 or more equal bytes as repeats, the rest as literals of at most 128."""
    out, i, n = bytearray(), 0, len(row)
    while i < n:
        j = i
        while j + 1 < n and row[j + 1] == row[i] and j - i < 127:
            j += 1
        if j - i >= 2:
            out += bytes([257 - (j - i + 1)]) + row[i:i + 1]
            i = j + 1
            continue
        k = i
        while k < n and k - i < 128 and not (k + 2 < n and row[k] == row[k + 1] == row[k + 2]):
            k += 1
        out += bytes([k - i - 1]) + row[i:k]
        i = k
    return bytes(out)


def channel_data(plane, compression):
    """A channel's bytes (with the compression word) for a (h, w) uint8 plane."""
    h, w = plane.shape
    if compression == "raw" or h == 0 or w == 0:
        return struct.pack(">H", 0) + plane.tobytes()
    rows = [packbits(plane[y].tobytes()) for y in range(h)]
    return struct.pack(">H", 1) + b"".join(struct.pack(">H", len(r)) for r in rows) + b"".join(rows)


def pascal(name):
    b = name.encode("ascii", errors="replace")[:255]
    s = bytes([len(b)]) + b
    return s + b"\0" * ((4 - len(s) % 4) % 4)


def block(key, data):
    if len(data) % 2:
        data += b"\0"
    return b"8BIM" + key.encode("latin-1") + struct.pack(">I", len(data)) + data


def luni(name):
    u = name.encode("utf-16-be")
    return block("luni", struct.pack(">I", len(name)) + u)


def flatten(layers):
    """Layer dicts (back to front, groups with children) -> the records in file order: a group's end divider, its children, the
    group itself."""
    out = []
    for l in layers:
        if "children" in l:
            out.append({"name": "</Layer group>", "divider": 3, "hidden": False})
            out += flatten(l["children"])
            out.append({**l, "divider": 1})
        else:
            out.append(l)
    return out


def write_psd(path, width, height, layers, compression="rle", flat=None):
    """Write an 8-bit RGB PSD. layers: back to front, each {name, rgba (h, w, 4) uint8, left, top, hidden?, opacity?, blend?,
    clipping?} or a group {name, children: [...], hidden?, opacity?}. flat: the merged image (h, w, 3 or 4), default white."""
    records, chan_blobs = [], []
    for l in flatten(layers):
        a = l.get("rgba")
        if a is None:
            a = np.zeros((0, 0, 4), np.uint8)
        h, w = a.shape[:2]
        top, left = l.get("top", 0), l.get("left", 0)
        if h == 0 or w == 0:
            top = left = 0
        chans = [(-1, a[..., 3]), (0, a[..., 0]), (1, a[..., 1]), (2, a[..., 2])]
        blobs = [channel_data(np.ascontiguousarray(p), compression) for _, p in chans]
        rec = struct.pack(">iiiiH", top, left, top + h, left + w, len(chans))
        rec += b"".join(struct.pack(">hI", cid, len(b)) for (cid, _), b in zip(chans, blobs))
        flags = 0x02 if l.get("hidden") else 0
        rec += b"8BIM" + l.get("blend", "norm").encode("latin-1") + bytes([l.get("opacity", 255), 1 if l.get("clipping") else 0, flags, 0])
        extra = struct.pack(">I", 0) + struct.pack(">I", 0) + pascal(l["name"]) + luni(l["name"])
        if l.get("divider"):
            extra += block("lsct", struct.pack(">I", l["divider"]))
        rec += struct.pack(">I", len(extra)) + extra
        records.append(rec)
        chan_blobs.append(b"".join(blobs))
    info = struct.pack(">h", len(records)) + b"".join(records) + b"".join(chan_blobs)
    if len(info) % 2:
        info += b"\0"
    layer_info = struct.pack(">I", len(info)) + info
    lm = layer_info + struct.pack(">I", 0)   # no global layer mask info
    head = b"8BPS" + struct.pack(">H", 1) + b"\0" * 6 + struct.pack(">HIIHH", 3, height, width, 8, 3)
    if flat is None:
        flat = np.full((height, width, 3), 255, np.uint8)
    planes = [np.ascontiguousarray(flat[..., c]) for c in range(3)]
    rows = [packbits(p[y].tobytes()) for p in planes for y in range(height)]
    image = struct.pack(">H", 1) + b"".join(struct.pack(">H", len(r)) for r in rows) + b"".join(rows)
    data = head + struct.pack(">I", 0) + struct.pack(">I", 0) + struct.pack(">I", len(lm)) + lm + image
    Path(path).write_bytes(data)


def blob(h, w, color, seed=0):
    """A test layer: a soft-edged ellipse of a colour with some noise, so RLE has both runs and literals."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2))
    a = np.clip((1.0 - r) * 4, 0, 1)
    rgb = np.clip(np.array(color)[None, None, :] + rng.integers(-6, 7, (h, w, 3)), 0, 255)
    return np.dstack([rgb, np.round(a * 255)]).astype(np.uint8)


class PsdReadTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def doc(self, compression):
        A, B, C = blob(20, 30, (200, 60, 40), 1), blob(16, 12, (40, 90, 200), 2), blob(9, 9, (250, 250, 0), 3)
        layers = [
            {"name": "图层 3", "rgba": blob(5, 5, (0, 0, 0)), "left": 1, "top": 1, "hidden": True},
            {"name": "thigh_near", "rgba": A, "left": 40, "top": 7},
            {"name": "hand_near", "children": [
                {"name": "line", "rgba": B, "left": 3, "top": 50},
                {"name": "shade", "blend": "pass", "children": [{"name": "dark", "rgba": C, "left": 6, "top": 55, "blend": "mul "}]},
            ]},
            {"name": "hand_near.open", "rgba": B, "left": 3, "top": 50, "hidden": True},
            {"name": "empty", "rgba": np.zeros((0, 0, 4), np.uint8)},
        ]
        path = self.dir / f"t-{compression}.psd"
        flat = np.zeros((80, 90, 3), np.uint8)
        flat[..., 1] = 128
        write_psd(path, 90, 80, layers, compression, flat=flat)
        return path, A, B, C

    def test_round_trip(self):
        for compression in ("raw", "rle"):
            path, A, B, C = self.doc(compression)
            psd = psd_read.read_psd(path)
            self.assertEqual((psd.width, psd.height), (90, 80))
            names = [l.path for l in psd.descendants()]
            self.assertEqual(names, ["图层 3", "thigh_near", "hand_near", "hand_near/line", "hand_near/shade", "hand_near/shade/dark",
                                     "hand_near.open", "empty"], compression)
            by = {l.path: l for l in psd.descendants()}
            self.assertFalse(by["图层 3"].visible)
            self.assertTrue(by["thigh_near"].visible)
            self.assertFalse(by["hand_near.open"].visible)
            self.assertEqual(by["hand_near"].kind, "group")
            self.assertEqual(by["hand_near/shade"].kind, "group")
            self.assertEqual(by["thigh_near"].box, (40, 7, 70, 27))
            np.testing.assert_array_equal(by["thigh_near"].rgba(), A)
            np.testing.assert_array_equal(by["hand_near/line"].rgba(), B)
            self.assertEqual(by["hand_near/shade/dark"].blend, "mul ")
            self.assertEqual(by["empty"].rgba().shape, (0, 0, 4))
            flat = psd.flat()
            self.assertEqual(flat.shape, (80, 90, 4))
            self.assertTrue((flat[..., 1] == 128).all() and (flat[..., 3] == 255).all())

    def test_group_composite(self):
        path, A, B, C = self.doc("rle")
        psd = psd_read.read_psd(path)
        g = [l for l in psd.descendants() if l.name == "hand_near"][0]
        rgba, box = g.composite()
        self.assertEqual(box, (3, 50, 15, 66))          # the union of the line (3, 50)-(15, 66) and the shade (6, 55)-(15, 64)
        # Where the shade is fully opaque over an opaque line pixel, multiply darkens it: the product of the colours
        y, x = 59 - 50, 10 - 3
        line, dark = B[59 - 50, 10 - 3].astype(float), C[59 - 55, 10 - 6].astype(float)
        if line[3] == 255 and dark[3] == 255:
            np.testing.assert_allclose(rgba[y, x, :3], np.round(line[:3] * dark[:3] / 255), atol=1)
        # Outside the shade the group shows the line as it is (alpha everywhere; colour where it is opaque)
        np.testing.assert_array_equal(rgba[0:5, 0:3, 3], B[0:5, 0:3, 3])
        opaque = B[0:5, 0:3, 3] == 255
        np.testing.assert_array_equal(rgba[0:5, 0:3, :3][opaque], B[0:5, 0:3, :3][opaque])

    def test_packbits(self):
        rng = np.random.default_rng(5)
        for row in [b"", b"a", b"aaaa", b"abc" * 100, bytes(rng.integers(0, 3, 700, dtype=np.uint8)), b"\0" * 1000]:
            if row:
                self.assertEqual(psd_read.unpackbits(packbits(row), len(row)), row)

    def test_not_a_psd(self):
        p = self.dir / "x.psd"
        p.write_bytes(b"GIF89a" + b"\0" * 40)
        with self.assertRaises(psd_read.PsdError):
            psd_read.read_psd(p)


if __name__ == "__main__":
    unittest.main(verbosity=1)
