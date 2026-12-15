#!/usr/bin/env python3
"""Checks that scene_picture.py, the Python tools' copy of the picture's composition, is the Swift's (picture 2, 10 November 2026).

Usage (standard library, and Pillow for the art's own pixels; run with -I):
    tools/figure-rig/app-probe/run.sh export-layout /tmp/layout.json     # SceneRendering's own layout, from Swift
    python3 -I tools/watercolor-art/check_scene_picture.py --layout /tmp/layout.json

The export holds, for every size family at its reference size, Home's frame and the onboarding example's, and the scene Home's
full-screen picture on five screens (375 x 667 to 440 x 956 pt), on every slope tier: the layout's numbers (`PlaceholderLayout`), and at every twentieth of the road the ground point, the weather place and
each sky's pieces (`WatercolorSky.pieces`). This script computes the same with scene_picture.py and fails on any value that
differs by more than 1e-9 pt, so the review renders cannot drift from the app's picture unnoticed.

With Pillow it also holds the composition against the art itself:
- every sky sheet has the size `SkyPiece.Art.sheet` says, and its paint lies inside `SkyPiece.Art.paint` (the sun's and the
  moon's within `WatercolorSky.lightReach` of the sheet's middle), in the day's and the night's file;
- in Home's frame, the figure Release draws (`reach` in the export: the walking, standing, resting, reading and stretching
  figure) lies wholly on the wash: the frame's ragged edge mask is at least `WASH` opaque over all of it, on every slope tier,
  at every twentieth of the road;
- in the onboarding example's frame, every posture's still stays inside the frame. (It was held against a wash mask of its own
  until the example became a rounded piece with no wash edge, 23 November 2026.)

`tools/figure-rig/app-probe/run.sh check` runs it.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import scene_picture  # noqa: E402

ROOT = HERE.parents[1]
RESOURCES = ROOT / "Sources" / "SceneRendering" / "Resources"
ASSETS = ROOT / "App" / "Assets.xcassets"
TOLERANCE = 1e-9
# The wash's opacity under the figure: the edge mask is 0.88 to 1 opaque inside its ragged edge (lighter in the 13 pt next to
# it, tools/watercolor-art/build_wash_masks.py) and falls to 0 across the edge.
WASH = 0.9
# The frames whose figure is checked, and the edge mask each is held against. None: the frame's bounds only. The onboarding
# tour's example has been a rounded piece with no wash edge since 23 November 2026 (U-10); its masks (`tour-wash-*`) left the
# asset catalog on 14 December 2026 (the parts lab keeps two of them for its wide picture).
MASKS = dict(home="wash-edge", tour=None)
# Pixels per point the rects are checked at: the masks' @3x, and the same for a frame without a mask.
MASK_SCALE = 3


def flatten(value):
    if isinstance(value, (list, tuple)):
        for item in value:
            yield from flatten(item)
    else:
        yield value


class Comparison:
    def __init__(self):
        self.failures: list[str] = []
        self.values = 0

    def same(self, what: str, swift, python) -> None:
        a, b = list(flatten(swift)), list(flatten(python))
        if len(a) != len(b):
            self.failures.append(f"{what}: {len(a)} values in Swift, {len(b)} here")
            return
        for x, y in zip(a, b):
            self.values += 1
            if isinstance(x, str) or isinstance(y, str):
                if x != y:
                    self.failures.append(f"{what}: {x!r} in Swift, {y!r} here")
            elif abs(x - y) > TOLERANCE:
                self.failures.append(f"{what}: {x!r} in Swift, {y!r} here")


def check_layouts(document: dict, comparison: Comparison) -> int:
    for entry in document["layouts"]:
        what = f"{entry['frame']} {entry['slope']}"
        if scene_picture.SLOPE_DEGREES[entry["slope"]] != entry["slopeDegrees"]:
            comparison.failures.append(f"{what}: the tier's angle is {entry['slopeDegrees']} in Swift")
        layout = scene_picture.Layout(tuple(entry["size"]), entry["canvas"], entry["slopeDegrees"], tuple(entry["insets"]),
                                      composition=entry.get("composition", "framed"), bottom_inset=entry.get("bottomInset", 0.0))
        comparison.same(f"{what} groundStart", entry["groundStart"], layout.ground_start)
        comparison.same(f"{what} groundEnd", entry["groundEnd"], layout.ground_end)
        comparison.same(f"{what} figureSize", entry["figureSize"], layout.figure_size)
        comparison.same(f"{what} figureHeight", entry["figureHeight"], layout.figure_height)
        comparison.same(f"{what} weatherCenter", entry["weatherCenter"], layout.weather_center)
        comparison.same(f"{what} weatherSize", entry["weatherSize"], layout.weather_size)
        comparison.same(f"{what} polyline", entry["polyline"], layout.ground_polyline)
        comparison.same(f"{what} projection", entry["projection"], layout.projection_segment(0.3, 0.72))
        for place in entry["road"]:
            u = place["u"]
            center, side = layout.weather_place(u)
            comparison.same(f"{what} u={u} ground", place["ground"], layout.ground_point(u))
            comparison.same(f"{what} u={u} weather place", place["weather"] + [place["side"]], list(center) + [side])
            if layout.shows_ground:
                comparison.same(f"{what} u={u} figure", place["figureOrigin"] + [place["figureUnit"]],
                                list(layout.ground_point(u)) + [layout.figure_height / document["figureUnits"]])
            for weather, pieces in place["skies"].items():
                comparison.same(f"{what} u={u} {weather} sky", pieces, scene_picture.sky_pieces(weather, layout, u))
    return len(document["layouts"])


def check_art(failures: list[str]) -> int:
    """Every sky sheet's size and where its paint lies, in the day's and the night's file. Returns the files checked."""
    from PIL import Image

    count = 0
    for art, sheet in scene_picture.SHEET.items():
        for path in (RESOURCES / f"watercolor-{art}.png", RESOURCES / f"watercolor-{art}-dark.png"):
            if not path.exists():
                continue
            count += 1
            image = Image.open(path).convert("RGBA")
            if image.size != tuple(sheet):
                failures.append(f"{path.name}: {image.size}, SkyPiece.Art.sheet says {sheet}")
                continue
            box = image.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
            x, y, w, h = scene_picture.PAINT[art]
            inside = (x * sheet[0], y * sheet[1], (x + w) * sheet[0], (y + h) * sheet[1])
            if box is None or box[0] < inside[0] or box[1] < inside[1] or box[2] > inside[2] or box[3] > inside[3]:
                failures.append(f"{path.name}: its paint {box} leaves SkyPiece.Art.paint {inside}")
            if art in ("sun", "moon") and box is not None:
                cx, cy = sheet[0] / 2, sheet[1] / 2
                reach = max(((px - cx) ** 2 + (py - cy) ** 2) ** 0.5 for px in (box[0], box[2]) for py in (box[1], box[3]))
                alpha = image.getchannel("A").load()
                far = 0.0
                for py in range(sheet[1]):
                    for px in range(sheet[0]):
                        if alpha[px, py] > 8:
                            far = max(far, ((px + 0.5 - cx) ** 2 + (py + 0.5 - cy) ** 2) ** 0.5)
                if far > scene_picture.LIGHT_REACH * sheet[0] or reach < far:
                    failures.append(f"{path.name}: its paint reaches {far / sheet[0]:.3f} of the sheet, lightReach is {scene_picture.LIGHT_REACH}")
    return count


def check_wash(document: dict, failures: list[str]) -> tuple[int, float]:
    """The figure's reach in the app's frames (`MASKS`): inside the frame, and in a wash frame against its edge mask. Returns
    the rects checked against a mask and the least opacity found under one."""
    from PIL import Image

    count, least = 0, 1.0
    masks = {}
    for entry in document["layouts"]:
        if entry["frame"] not in MASKS:
            continue
        name = MASKS[entry["frame"]]
        if name is not None and name not in masks:
            masks[name] = Image.open(ASSETS / f"{name}.imageset" / f"{name}@{MASK_SCALE}x.png").convert("RGBA").getchannel("A")
        mask = masks.get(name)
        if mask is not None:
            k, width, height = mask.width / entry["size"][0], mask.width, mask.height
        else:
            k, width, height = MASK_SCALE, round(entry["size"][0] * MASK_SCALE), round(entry["size"][1] * MASK_SCALE)
        for place in entry["road"]:
            if "reach" not in place:
                continue
            x, y, w, h = place["reach"]
            box = (int(x * k), int(y * k), int((x + w) * k) + 1, int((y + h) * k) + 1)
            if box[0] < 0 or box[1] < 0 or box[2] > width or box[3] > height:
                failures.append(f"{entry['frame']} {entry['slope']} u={place['u']}: the figure leaves the frame ({place['reach']})")
                continue
            if mask is None:
                continue
            opacity = mask.crop(box).getextrema()[0] / 255
            count += 1
            least = min(least, opacity)
            if opacity < WASH:
                failures.append(f"{entry['frame']} {entry['slope']} u={place['u']}: the wash is {opacity:.2f} opaque under the figure "
                                f"({place['reach']})")
    return count, least


def check_full_screen(document: dict, failures: list[str]) -> tuple[int, float, float]:
    """The scene Home's clearances on every full-screen frame, from the figure's reach in the export (every posture Release plays,
    all three bodies): 16 pt inside both edges, nothing of the figure or of a sky's piece above 0.29 of the height, the ground's low
    end 150 pt over the bottom and `groundRoom` (112) pt over the foot's top (SceneRendering 3.27.0). Returns the places checked, the
    least room at the sides and the least under the top line (pt)."""
    count, side, top = 0, float("inf"), float("inf")
    for entry in document["layouts"]:
        if entry.get("composition") != "fullScreen":
            continue
        width, height = entry["size"]
        what = f"{entry['frame']} {entry['slope']}"
        if height - entry["groundStart"][1] < 150 - 1e-6:
            failures.append(f"{what}: the ground's low end is {height - entry['groundStart'][1]:.1f} pt over the bottom edge")
        low = max(entry["groundStart"][1], entry["groundEnd"][1])
        room = scene_picture.foot_top(height, entry.get("bottomInset", 0.0)) - low
        if room < scene_picture.FULL_SCREEN["groundRoom"] - 1e-6:
            failures.append(f"{what}: the ground's low end keeps {room:.1f} pt over the foot's top")
        for place in entry["road"]:
            for weather, pieces in place["skies"].items():
                for art, (x, y, w, h) in pieces:
                    px, py, pw, ph = scene_picture.PAINT[art]
                    if y + py * h < 0.29 * height - 1e-6:
                        failures.append(f"{what} u={place['u']} {weather} {art}: the sky's piece rises into the verdict's block")
            x, y, w, h = place["reach"]
            count += 1
            side = min(side, x, width - (x + w))
            top = min(top, y - 0.29 * height)
            if x < 16 - 1e-6 or width - (x + w) < 16 - 1e-6:
                failures.append(f"{what} u={place['u']}: the figure comes within {min(x, width - (x + w)):.1f} pt of an edge")
            if y < 0.29 * height - 1e-6:
                failures.append(f"{what} u={place['u']}: the figure rises {0.29 * height - y:.1f} pt into the verdict's block")
    return count, side, top


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--layout", type=Path, required=True, help="tools/figure-rig/app-probe/run.sh export-layout's JSON")
    args = parser.parse_args()
    document = json.loads(args.layout.read_text())
    comparison = Comparison()
    layouts = check_layouts(document, comparison)
    for failure in comparison.failures[:20]:
        print("FAIL:", failure)
    if comparison.failures:
        print(f"check_scene_picture: {len(comparison.failures)} values differ from the Swift")
        return 1
    print(f"check_scene_picture: scene_picture.py matches the Swift ({layouts} layouts, {comparison.values:,} values)")
    try:
        import PIL.Image  # noqa: F401
    except ImportError:
        print("check_scene_picture: the art and the wash masks skipped: this python3 has no Pillow")
        return 0
    failures: list[str] = []
    sheets = check_art(failures)
    rects, least = check_wash(document, failures)
    places, side, top = check_full_screen(document, failures)
    for failure in failures[:20]:
        print("FAIL:", failure)
    if failures:
        print(f"check_scene_picture: {len(failures)} failed")
        return 1
    print(f"check_scene_picture: {sheets} sky sheets hold their paint where WatercolorSky says; the figure lies on the wash in "
          f"{rects} places (the edge mask at least {least:.2f} opaque under it); on the full screen {places} places keep the figure "
          f"{side:.1f} pt inside the edges at the least and {top:.1f} pt under the verdict's top line")
    return 0


if __name__ == "__main__":
    sys.exit(main())
