#!/usr/bin/env python3
"""Checks that scene_picture.py, the Python tools' copy of the picture's composition, is the Swift's (picture 2, 10 November 2026).

Usage (standard library, and Pillow for the art's own pixels; run with -I):
    tools/figure-rig/app-probe/run.sh export-layout /tmp/layout.json     # SceneRendering's own layout, from Swift
    python3 -I tools/watercolor-art/check_scene_picture.py --layout /tmp/layout.json

The export holds, for every size family at its reference size, Home's frame and the onboarding example's, the scene Home's
full-screen picture on five screens (375 x 667 to 440 x 956 pt), and the close-ups at the top of the pages behind it on three
widths, on every slope tier: the layout's numbers (`PlaceholderLayout`), and at every twentieth of the road the ground point, the
weather place and each sky's pieces (`WatercolorSky.pieces`). This script computes the same with scene_picture.py and fails on any
value that differs by more than 1e-9 pt, so the review renders cannot drift from the app's picture unnoticed.

It holds the ground line itself too (25 December 2026, D-UI-26; `check_line`): in every picture with a ground one straight line
from the canvas's left edge to its right edge, through the road, at the tier's own angle (0.55 of it in the flat Lock Screen
family, level in the sky's close-up); the sky's piece keeps its clearance from it wherever the figure stands; and on the full
screen its lowest point keeps `FOOT_CARD_ROOM` pt over the foot card, also where a row stands over its buttons.

With Pillow it also holds the composition against the art itself:
- every sky sheet has the size `SkyPiece.Art.sheet` says, and its paint lies inside `SkyPiece.Art.paint` (the sun's and the
  moon's within `WatercolorSky.lightReach` of the sheet's middle), in the day's and the night's file;
- in Home's frame and the onboarding example's, the figure Release draws (`reach` in the export: the walking, standing,
  resting, reading and stretching figure on Home, every posture's still in the example) lies wholly on the wash: the frame's
  ragged edge mask is at least `WASH` opaque over all of it, on every slope tier, at every twentieth of the road.

`tools/figure-rig/app-probe/run.sh check` runs it.
"""
from __future__ import annotations

import argparse
import json
import math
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
MASKS = dict(home="wash-edge", tour="tour-wash-edge")
# The scene Home's foot card may have a row on top of the strip whose top `foot_top` is (pt; a focus session's, a sample's days to try),
# and the ground line's lowest point, at the screen's edge on the steepest hill, stands at least this far over it.
FOOT_ROW = 52
FOOT_CARD_ROOM = 32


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
        comparison.same(f"{what} drawnDegrees", entry["drawnDegrees"], layout.slope_degrees)
        comparison.same(f"{what} groundLowY", entry["groundLowY"], layout.ground_low_y)
        comparison.same(f"{what} hillTop", entry["hillTop"], layout.hill_top)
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


def check_line(document: dict, failures: list[str]) -> tuple[int, float, float]:
    """The ground line of every picture with a ground, from the Swift's own numbers: two points, on the canvas's left and right
    edges; the road's ends on it; its angle the tier's (0.55 of it in the flat Lock Screen family); the sky's piece clear of it by
    half the sun's sheet and 4 pt, at right angles, at every place of the figure; on the full screen its lowest point over the foot
    card. Returns the lines checked, the least room the sky's piece has beyond its clearance and the least over the card (pt)."""
    count, spare, card = 0, float("inf"), float("inf")
    for entry in document["layouts"]:
        if entry["canvas"] == "accessoryCircular":
            continue
        what = f"{entry['frame']} {entry['slope']}"
        width, height = entry["size"]
        line = entry["polyline"]
        count += 1
        if len(line) != 2 or line[0][0] != 0 or line[-1][0] != width:
            failures.append(f"{what}: the ground line is {line}, not one line from edge to edge")
            continue
        (ax, ay), (bx, by) = line
        degrees = math.degrees(math.atan2(ay - by, bx - ax))
        composition = entry.get("composition", "framed")
        # The flat Lock Screen family draws every tier flatter, and the sky's close-up leans with none.
        share = 0.55 if entry["canvas"] == "accessoryRectangular" else 0 if composition == "closeSky" else 1
        drawn = entry["slopeDegrees"] * share
        if abs(degrees - drawn) > TOLERANCE:
            failures.append(f"{what}: the ground line is drawn at {degrees} degrees, not {drawn}")

        def over(point) -> float:
            """How far a point lies over the line, at right angles to it."""
            return ((ay - point[1]) * (bx - ax) + (by - ay) * (point[0] - ax)) / math.hypot(bx - ax, by - ay)

        for name in ("groundStart", "groundEnd"):
            if abs(over(entry[name])) > TOLERANCE:
                failures.append(f"{what}: the road's {name} lies {over(entry[name])} pt off the ground line")
        clearance = 0.95 * entry["weatherSize"] + 4
        # The close-ups of the road and of him have no piece in their sky.
        for place in entry["road"] if entry["weatherSize"] > 0 else []:
            room = over(place["weather"]) - clearance
            spare = min(spare, room)
            if room < -TOLERANCE:
                failures.append(f"{what} u={place['u']}: the sky's piece comes {-room:.2f} pt too near the ground line")
        if composition == "fullScreen":
            room = scene_picture.foot_top(height, entry.get("bottomInset", 0.0)) - FOOT_ROW - max(ay, by)
            card = min(card, room)
            if room < FOOT_CARD_ROOM:
                failures.append(f"{what}: the ground line comes within {room:.1f} pt of the foot card")
    return count, spare, card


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
    """The figure's reach in the app's wash frames against each frame's edge mask. Returns the rects checked and the least
    opacity found under one."""
    from PIL import Image

    count, least = 0, 1.0
    masks = {}
    for entry in document["layouts"]:
        name = MASKS.get(entry["frame"])
        if name is None:
            continue
        if name not in masks:
            masks[name] = Image.open(ASSETS / f"{name}.imageset" / f"{name}@3x.png").convert("RGBA").getchannel("A")
        mask = masks[name]
        k = mask.width / entry["size"][0]
        for place in entry["road"]:
            if "reach" not in place:
                continue
            x, y, w, h = place["reach"]
            box = (int(x * k), int(y * k), int((x + w) * k) + 1, int((y + h) * k) + 1)
            if box[0] < 0 or box[1] < 0 or box[2] > mask.width or box[3] > mask.height:
                failures.append(f"{entry['frame']} {entry['slope']} u={place['u']}: the figure leaves the frame ({place['reach']})")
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
    all three bodies): 16 pt inside both edges, nothing of the figure or of a sky's piece above 0.29 of the height, the ground
    line's lowest point 150 pt over the bottom and the road's low end `groundRoom` (112) pt over the foot's top (SceneRendering
    3.27.0). Returns the places checked, the least room at the sides and the least under the top line (pt)."""
    count, side, top = 0, float("inf"), float("inf")
    for entry in document["layouts"]:
        if entry.get("composition") != "fullScreen":
            continue
        width, height = entry["size"]
        what = f"{entry['frame']} {entry['slope']}"
        if height - entry["groundLowY"] < 150 - 1e-6:
            failures.append(f"{what}: the ground line's lowest point is {height - entry['groundLowY']:.1f} pt over the bottom edge")
        low = max(entry["groundStart"][1], entry["groundEnd"][1])
        room = scene_picture.foot_top(height, entry.get("bottomInset", 0.0)) - low
        if room < scene_picture.FULL_SCREEN["groundRoom"] - 1e-6:
            failures.append(f"{what}: the road's low end keeps {room:.1f} pt over the foot's top")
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
    failures: list[str] = []
    lines, spare, card = check_line(document, failures)
    for failure in failures[:20]:
        print("FAIL:", failure)
    if failures:
        print(f"check_scene_picture: {len(failures)} failed on the ground line")
        return 1
    print(f"check_scene_picture: the ground is one straight line from edge to edge in {lines} pictures; the sky's piece keeps its "
          f"clearance from it ({max(spare, 0):.2f} pt to spare at the least), the foot card {card:.1f} pt on the full screen")
    try:
        import PIL.Image  # noqa: F401
    except ImportError:
        print("check_scene_picture: the art and the wash masks skipped: this python3 has no Pillow")
        return 0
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
