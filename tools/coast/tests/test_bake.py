#!/usr/bin/env python3
"""Tests for tools/coast/bake.py: the day's lights follow the canvas's blend modes the sample was painted with (worked out by hand
here); a clear day is the art as painted; night darkens every layer and keeps the lighthouse pale; every strip joins its own copy
without a seam in every light, and so does the ground that runs on under it; the four sources are the ones PROVENANCE.md records;
the folders the repository carries (App/Coast/, Widget/Coast/) are what the tool makes, and `check` finds a file missing, a file too
many, a number changed by hand, an altered picture and a folder over its limit.

The widget's set: every layer at Home's place and as painted, cut only where nothing is painted or no widget shows it; one lighthouse,
where the table and the Swift have it; a strip ends in the colours that run on under it; both limits hold.

    python3 -I tools/coast/tests/test_bake.py
"""
from __future__ import annotations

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
import bake  # noqa: E402

LIGHTS = {name: bake.lights_of(name) for name in bake.LAYERS}
HOME, WIDGET = bake.FOLDERS
TABLE, PICTURES = HOME.make()
WIDGET_TABLE, WIDGET_PICTURES = WIDGET.make()
STRIPS = ("dunes", "path", "bank")


def levels(name: str, light: str) -> np.ndarray:
    """One of the widget's pictures, 0...255."""
    return np.asarray(WIDGET_PICTURES[f"coast-widget-{name}-{light}.webp"], dtype=float)


def join(pixels: np.ndarray) -> tuple[float, float]:
    """How much a strip changes from its last column to its first, and what neighbours in it change by at the most (0...255)."""
    ink = pixels[..., :3] * pixels[..., 3:]
    steps = np.abs(np.diff(ink, axis=1)).mean(axis=(0, 2)) * 255
    return float(np.abs(ink[:, 0] - ink[:, -1]).mean()) * 255, float(np.percentile(steps, 95))


class DayTests(unittest.TestCase):
    def test_a_clear_day_is_the_art_as_painted(self):
        for name, layer in bake.LAYERS.items():
            art = np.asarray(Image.open(bake.SOURCES / layer["source"]).convert("RGBA" if name != "bay" else "RGB"), dtype=float)
            self.assertLess(np.abs(LIGHTS[name]["clear"] * 255 - art).max(), 1e-6, name)

    def test_a_gray_day_is_the_samples_arithmetic(self):
        # A sand colour under cloud, by hand: a fifth of its colour goes to its own gray, 0.42 of its hue turns to #a9bcd6 (at the
        # same luminosity; nothing leaves the range), then #eef1f7 is multiplied over it.
        sand = np.array([[[0.9, 0.7, 0.5]]])
        gray = 0.3 * 0.9 + 0.59 * 0.7 + 0.11 * 0.5
        hue = np.array([0xA9, 0xBC, 0xD6]) / 255
        turned = hue + (gray - (0.3 * hue[0] + 0.59 * hue[1] + 0.11 * hue[2]))
        mixed = sand[0, 0] * 0.8 + gray * 0.2
        expected = (mixed + (turned - mixed) * 0.42) * np.array([0xEE, 0xF1, 0xF7]) / 255
        self.assertLess(np.abs(bake.day(sand, "cloudy", strip=False)[0, 0] - expected).max(), 1e-9)
        strips = (mixed + (turned - mixed) * 0.42 * 0.35) * np.array([0xEE, 0xF1, 0xF7]) / 255
        self.assertLess(np.abs(bake.day(sand, "cloudy", strip=True)[0, 0] - strips).max(), 1e-9)

    def test_a_colour_pushed_out_of_range_comes_back_at_its_luminosity(self):
        bright = bake.with_luminosity(np.array([[1.0, 0.2, 0.1]]), np.array([[0.8]]))
        self.assertAlmostEqual(float(bake.luminosity(bright)[0, 0]), 0.8, places=9)
        self.assertLessEqual(bright.max(), 1 + 1e-9)
        dark = bake.with_luminosity(np.array([[1.0, 0.2, 0.1]]), np.array([[0.1]]))
        self.assertAlmostEqual(float(bake.luminosity(dark)[0, 0]), 0.1, places=9)
        self.assertGreaterEqual(dark.min(), -1e-9)

    def test_rain_is_grayer_than_cloud_and_cloud_than_clear(self):
        def colourfulness(pixels):
            return float((pixels[..., :3].max(-1) - pixels[..., :3].min(-1)).mean())
        for name, lights in LIGHTS.items():
            if name == "bay":  # the bay turns blue instead: less of its own warmth, darker
                self.assertGreater(lights["clear"].mean(), lights["cloudy"].mean())
                self.assertGreater(lights["cloudy"].mean(), lights["rain"].mean())
                continue
            self.assertGreater(colourfulness(lights["clear"]), colourfulness(lights["cloudy"]), name)
            self.assertGreater(colourfulness(lights["cloudy"]), colourfulness(lights["rain"]), name)


class NightTests(unittest.TestCase):
    def test_the_night_sky_is_todays(self):
        # At the height of Home's headline (30% of the screen) the bay by night has the colour of today's night sky there.
        for weather in bake.LIGHTS:
            wash = np.asarray(Image.open(bake.WASHES / f"watercolor-sky-{weather}-dark.png").convert("RGB"), dtype=float)
            row = int(0.3 * wash.shape[0])
            today = np.median(wash[row - 8:row + 8].reshape(-1, 3), axis=0)
            bay_row = int(0.3 * 874 / bake.UNIT / bake.LAYERS["bay"]["depth"] * 724)
            made = np.median(LIGHTS["bay"][f"{weather}-night"][bay_row - 8:bay_row + 8].reshape(-1, 3), axis=0) * 255
            self.assertLess(np.abs(made - today).max(), 6, f"{weather}: {made} against {today}")

    def test_every_layer_is_dark_and_only_the_lighthouse_pale(self):
        tower = bake.tower_mask(724, 2172)
        for weather in bake.LIGHTS:
            night = LIGHTS["bay"][f"{weather}-night"]
            self.assertLess(np.percentile(night[tower == 0].max(-1), 99.9), 0.55, weather)
            self.assertGreater(night[tower > 0.99].mean(), 0.35, weather)
        for name in ("dunes", "path", "bank"):
            day, night = LIGHTS[name]["clear"], LIGHTS[name]["night"]
            self.assertLess(night[..., :3].mean(), 0.5 * day[..., :3].mean(), name)


class JoinTests(unittest.TestCase):
    def test_each_strip_joins_its_own_copy_in_every_light(self):
        # The last column beside the first changes no more than neighbours do anywhere in the strip. The widget's path and grass stand
        # still and are cut off where it ends; the ones that move in it (tools/widget-bake/ground_bake.py) are whole, and shorter.
        for name in STRIPS:
            for light, pixels in LIGHTS[name].items():
                widgets = levels("dunes", light) / 255 if name == "dunes" else bake.widget_strip(name, pixels, width=1260)[0]
                for whose, strip in (("Home's", pixels), ("the widget's", widgets)):
                    ends, steps = join(strip)
                    self.assertLess(ends, steps * 1.25, f"{whose} {name} {light}")

    def test_the_ground_under_a_strip_is_its_lowest_colour(self):
        for name in ("dunes", "bank"):
            for light, pixels in LIGHTS[name].items():
                deep = TABLE["layers"][name]["lights"][light]["deep"]
                self.assertEqual(len(deep), bake.DEEP_PATCHES)
                self.assertTrue((pixels[-8:, :, 3] == 1).all(), f"{name} {light}: its lowest rows are not whole")
                width = pixels.shape[1]
                for index, text in enumerate(deep):
                    under = pixels[-8:-3, round(index * width / 12):round((index + 1) * width / 12), :3].mean(axis=(0, 1))
                    self.assertLess(np.abs(bake.colour(text) - under).max() * 255, 1.01, f"{name} {light} {index}")
        self.assertNotIn("deep", TABLE["layers"]["path"]["lights"]["clear"])

    def test_the_bay_has_no_transparent_edge(self):
        self.assertTrue(all(PICTURES[f"coast-bay-{light}.webp"].mode == "RGB" for light in LIGHTS["bay"]))


class ScaleTests(unittest.TestCase):
    """The Recovery page's one road: where each tier stands on it, the road under him there, and no bare corner."""

    def test_the_road_goes_down_level_up_and_steeply_up(self):
        def slope(x):
            return bake.scale_ground(x - 5) - bake.scale_ground(x + 5)
        go, steady, care, recover = (slope(x) for x in bake.SCALE_STANDS.values())
        self.assertLess(go, -1)
        self.assertAlmostEqual(steady, 0, places=6)
        self.assertGreater(care, 1.5)
        self.assertGreater(recover, 1.7 * care)
        self.assertEqual([round(x / 298, 3) for x in bake.SCALE_STANDS.values()], [0.125, 0.375, 0.625, 0.875])

    def test_each_tier_stands_on_the_path(self):
        entry = TABLE["scale"]
        self.assertEqual(sorted(entry["stand"]), ["care", "go", "recover", "steady"])
        for light, name in (("day", "coast-scale.webp"), ("night", "coast-scale-night.webp")):
            pixels = np.asarray(PICTURES[name]).astype(float)
            self.assertEqual(pixels.shape, (312, 894, 3))
            self.assertEqual(entry["lights"][light]["size"], [894, 312])
            for tier, (x, y) in entry["stand"].items():
                self.assertAlmostEqual(y, bake.scale_ground(x), places=2)
                at = pixels[round(y * 3), round(x * 3) - 3:round(x * 3) + 4].mean(axis=0)
                self.assertGreater(at[0] - at[2], 25, f"{light} {tier}: {at} is not the path's sand")

    def test_the_bay_lies_pale_behind_the_road(self):
        """The same place as Home (26 December 2026): sky, the far shore and the water over the lowest of the road; `air` is the sky at the
        picture's top, for what a host shows over it."""
        left, top, right, low = bake.scale_box((bake.LAYERS["bay"]["length"], bake.LAYERS["bay"]["depth"]))
        horizon = (bake.HORIZON_UNDER_TOP - top) / (low - top) * bake.SCALE_SIZE[1]
        lowest = max(bake.scale_ground(x) for x in bake.SCALE_STANDS.values())
        self.assertTrue(20 < horizon < lowest - 20, f"the horizon at {horizon}, the road down to {lowest}")
        for light, name in (("day", "coast-scale.webp"), ("night", "coast-scale-night.webp")):
            pixels = np.asarray(PICTURES[name]).astype(float)
            sky, water = (pixels[round(y * 3) - 9:round(y * 3) + 9, 300:380].mean(axis=(0, 1)) for y in (horizon - 20, horizon + 12))
            self.assertGreater((sky[0] - sky[2]) - (water[0] - water[2]), 10, f"{light}: warm sky {sky} over cool water {water}")
            shore, open_sky = (pixels[round(horizon * 3) - 12:round(horizon * 3) - 6, x:x + 60].mean(axis=(0, 1)) for x in (560, 90))
            self.assertGreater(np.abs(shore - open_sky).max(), 6, f"{light}: no hill on the horizon")
            air = bake.colour(TABLE["scale"]["lights"][light]["air"]) * 255
            self.assertLess(np.abs(pixels[:6].mean(axis=(0, 1)) - air).max(), 3, light)

    def test_no_lighthouse_stands_behind_the_road(self):
        """The one place it has is Home's: ahead of him, coming nearer all day."""
        left, top, right, low = bake.scale_box((2172, 724))
        rows, columns = np.nonzero(bake.tower_mask(724, 2172))
        self.assertGreater(columns.min(), right + 100)

    def test_the_grass_goes_on_to_the_lower_edge(self):
        """Where the road climbs on the right the grass's strip ends above the picture's edge; its lowest colour runs on."""
        for name in ("coast-scale.webp", "coast-scale-night.webp"):
            low = np.asarray(PICTURES[name])[-1].astype(int)
            self.assertTrue((low[:, 1] >= low[:, 0]).all(), f"{name}: a pale corner")
            self.assertLess(np.abs(np.diff(low, axis=0)).max(), 12, name)
        right = np.asarray(PICTURES["coast-scale.webp"])[:, 860].astype(int)
        steps = np.abs(np.diff(right[170:], axis=0)).max()
        self.assertLess(steps, 14, "the strip's lower edge shows")


class WidgetTests(unittest.TestCase):
    """The small set the widget in which he lives draws: what of the art is in it, and where."""

    # The widest picture there is, 348 x 157 points, in units of the coast.
    WIDEST = 348 / (bake.WIDGET_CHILD * 157 / 170 / bake.CHILD * bake.UNIT)

    def test_every_layer_lies_where_home_has_it_and_is_as_painted(self):
        left, top, right, bottom = bake.WIDGET_BAY
        unit = bake.LAYERS["bay"]["depth"] / 724  # to a row of the source
        layers, home = WIDGET_TABLE["layers"], TABLE["layers"]
        for name in ("horizon", "lantern", "overGround"):
            self.assertAlmostEqual(layers["bay"][name] + top * unit, home["bay"][name], delta=0.1)
        for light, pixels in LIGHTS["bay"].items():
            self.assertLess(np.abs(levels("bay", light) - pixels[top:bottom, left:right] * 255).max(), 0.51, light)
        for name in STRIPS:
            layer = bake.WIDGET_LAYERS[name]
            self.assertEqual(layers[name]["edge"] - layer["cut"], home[name]["edge"], name)
            self.assertEqual([layers[name][key] for key in ("speed", "lean")], [home[name][key] for key in ("speed", "lean")], name)
            fine = LIGHTS[name]["clear"].shape[0] / home[name]["depth"]
            # Down to where it goes over into its lowest colours, or to its painted end.
            deep = min(layer["depth"] - layer.get("fade", 0), home[name]["depth"] - layer["cut"])
            rows = round(deep * bake.WIDGET_PIXELS)
            for light, pixels in LIGHTS[name].items():
                self.assertEqual(pixels[:int(layer["cut"] * fine), :, 3].max(initial=0), 0, f"{name} {light}: paint over the cut")
                made = levels(name, light)
                box = (0, layer["cut"] * fine, made.shape[1] / bake.WIDGET_PIXELS * fine, (layer["cut"] + rows / bake.WIDGET_PIXELS) * fine)
                painted = bake.resized(bake.premultiplied(pixels), box, (made.shape[1], rows)) * 255
                # (A strip one unit out of its place is off by 1.8 or more.)
                self.assertLess(np.abs(bake.premultiplied(made[:rows] / 255) * 255 - painted).mean(), 1.2, f"{name} {light}")

    def test_the_bay_the_path_and_the_grass_are_as_wide_as_the_widest_widget(self):
        layers = WIDGET_TABLE["layers"]
        for name in ("path", "bank"):
            self.assertGreaterEqual(layers[name]["length"], self.WIDEST, name)
        # The bay from edge to edge with its lighthouse at any of its places, so that no mirrored copy shows a second one.
        swift = (bake.ROOT / "Sources" / "SceneRendering" / "SceneCoastLayout+Widget.swift").read_text()
        places = [float(share) for found in re.findall(r"case \.\w+(?:, \.\w+)?: return \[([\d., ]+)\]", swift) for share in found.split(",")]
        self.assertEqual(sorted(places), [0.3, 0.35, 0.4, 0.6, 0.6])
        bay = layers["bay"]
        self.assertGreaterEqual(bay["tower"], max(places) * self.WIDEST)
        self.assertGreaterEqual(bay["length"] - bay["tower"], (1 - min(places)) * self.WIDEST)

    def test_one_lighthouse_stands_where_the_table_and_the_swift_have_it(self):
        left, top, right, bottom = bake.WIDGET_BAY
        unit, bay = bake.LAYERS["bay"]["depth"] / 724, WIDGET_TABLE["layers"]["bay"]
        rows, columns = np.nonzero(bake.tower_mask(724, 2172)[top:bottom, left:right] > 0.5)
        found = (columns.min() * unit - bay["tower"], rows.min() * unit - bay["horizon"],
                 (columns.max() + 1) * unit - bay["tower"], (rows.max() + 1) * unit - bay["horizon"])
        swift = (bake.ROOT / "Sources" / "SceneRendering" / "SceneCoastLayout+Widget.swift").read_text()
        x, y, width, height = map(float, re.search(
            r"static let paint = CGRect\(x: (\S+), y: (\S+), width: (\S+), height: (\S+)\)", swift).groups())
        for here, there in zip(found, (x, y, x + width, y + height)):
            self.assertAlmostEqual(here, there, delta=1.3, msg=f"{found}: a pixel is {unit:.2f} units")
        self.assertAlmostEqual(rows.min() * unit, bay["lantern"], delta=1.3)

    def test_from_where_a_strip_hides_what_is_behind_it(self):
        """The Swift's tests lay the layers by these (`SceneCoastWidgetTests.hides`), in units under each strip's top."""
        for name, units in (("dunes", 54), ("path", 37), ("bank", 47)):
            for light in LIGHTS[name]:
                open_rows = np.flatnonzero((levels(name, light)[..., 3] < 250).any(axis=1))
                self.assertLessEqual((open_rows.max() + 1) / bake.WIDGET_PIXELS, units, f"{name} {light}")

    def test_the_two_near_dunes_meet_under_the_sources_edge(self):
        """The far dune's sand stands between them at that edge; from there down it only grows less, and is gone 12 units further on."""
        layer = bake.WIDGET_LAYERS["dunes"]
        first = round((bake.LAYERS["dunes"]["depth"] - layer["cut"]) * bake.WIDGET_PIXELS)
        for light in ("clear", "night"):
            green = bake.colour(WIDGET_TABLE["layers"]["dunes"]["lights"][light]["deep"][0]) * 255
            sand = (levels("dunes", light)[first:, :, 0] - green[0] > (20 if light == "clear" else 9)).sum(axis=1)
            self.assertGreater(sand[0], 60, light)
            self.assertTrue((np.diff(sand) <= 1).all(), f"{light}: {sand}")
            self.assertEqual(sand[round(12 * bake.WIDGET_PIXELS):].max(), 0, light)

    def test_a_strip_ends_in_the_colours_that_run_on_under_it(self):
        for name in ("dunes", "bank"):
            for light in LIGHTS[name]:
                pixels = levels(name, light)
                deep = np.stack([bake.colour(text) for text in WIDGET_TABLE["layers"][name]["lights"][light]["deep"]])
                self.assertEqual(len(deep), bake.DEEP_PATCHES)
                self.assertTrue((pixels[-3:, :, 3] == 255).all(), f"{name} {light}")
                self.assertLess(np.abs(pixels[-1, :, :3] - bake.along(deep, pixels.shape[1]) * 255).max(), 2.5, f"{name} {light}")

    def test_what_one_light_takes_decoded(self):
        self.assertEqual(bake.decoded_problems(WIDGET_TABLE), [])
        # By hand: a cloudy day and a cloudy night, four pictures each and the light and the cloud, four bytes a pixel.
        for light, land, pieces in (("cloudy", "cloudy", ("sun", "cloud")), ("cloudy-night", "night", ("moon-dark", "cloud-dark"))):
            lights = {name: light if name == "bay" else land for name in bake.LAYERS}
            sizes = [WIDGET_PICTURES[f"coast-widget-{name}-{lights[name]}.webp"].size for name in bake.LAYERS]
            for piece in pieces:
                with Image.open(bake.WASHES / f"watercolor-{piece}.png") as sheet:
                    sizes.append(sheet.size)
            self.assertEqual(bake.decoded(WIDGET_TABLE)[light], sum(4 * width * height for width, height in sizes))
        large = json.loads(json.dumps(WIDGET_TABLE))
        large["layers"]["bay"]["lights"]["rain"]["size"] = [2002, 408]
        self.assertRegex(" ".join(bake.decoded_problems(large)), r"^the widget's rain takes [\d,]+ bytes decoded, at most 4,600,000$")


class FolderTests(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp()) / "Coast"
        shutil.copytree(bake.OUT, self.folder)
        self.addCleanup(shutil.rmtree, self.folder.parent)

    def problems(self, folder: bake.Folder = HOME):
        return bake.check_folder(self.folder, folder, TABLE, PICTURES)

    def test_the_folders_the_repository_carries_are_the_tools(self):
        self.assertEqual(self.problems(), [])
        self.assertEqual(bake.check_folder(WIDGET.place, WIDGET, WIDGET_TABLE, WIDGET_PICTURES), [])
        self.assertEqual(bake.source_problems(), [])

    def test_a_missing_file_and_one_too_many(self):
        (self.folder / "coast-bay-rain.webp").rename(self.folder / "coast-bay-fog.webp")
        self.assertEqual(self.problems(), ["coast-bay-rain.webp is missing", "coast-bay-fog.webp is not one of the coast's files"])

    def test_a_number_changed_by_hand(self):
        table = json.loads((self.folder / bake.TABLE).read_text())
        table["layers"]["bank"]["speed"] = 1.3
        (self.folder / bake.TABLE).write_text(json.dumps(table))
        self.assertEqual(self.problems(), ["coast.json: layers is not what the tool writes"])

    def test_another_picture_under_a_files_name(self):
        shutil.copy(self.folder / "coast-path-rain.webp", self.folder / "coast-path-clear.webp")
        self.assertRegex(" ".join(self.problems()), r"^coast-path-clear\.webp: colour off by ")
        shutil.copy(self.folder / "coast-dunes-clear.webp", self.folder / "coast-path-clear.webp")
        self.assertRegex(" ".join(self.problems()), r"^coast-path-clear\.webp: RGBA \(1934, 296\), not RGBA \(2760, 264\)$")

    def test_a_folder_over_its_limit(self):
        self.assertRegex(" ".join(self.problems(HOME._replace(most=1000))), r"^\d+ bytes, at most 1000$")

    def test_a_source_that_was_changed(self):
        sources = self.folder.parent / "source"
        shutil.copytree(bake.SOURCES, sources)
        Image.open(sources / "dunes.png").transpose(Image.FLIP_LEFT_RIGHT).save(sources / "dunes.png")
        self.assertRegex(" ".join(bake.source_problems(sources)), r"^source/dunes\.png: [0-9a-f]{64} is not in PROVENANCE\.md$")


if __name__ == "__main__":
    unittest.main()
