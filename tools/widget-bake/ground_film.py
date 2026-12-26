#!/usr/bin/env python3
"""The film of the ground that moves back under him (26 December 2026; docs/handoffs/coast-widget.md, "The ground that moves"): what the
widget shows, drawn off the Mac from the baked fonts alone.

    P=<bake.sh's python>
    $P -I -B tools/widget-bake/ground_film.py --out FOLDER --export WIDGETS.json [--fonts FOLDER] [--slope steady]

Writes into FOLDER `ground-moves.mp4` (8 seconds: the medium and the small widget as they are on a Home Screen, three pixels to a point,
and his feet three times as large; under them the same widgets with a ground that stands still), `ground-feet.png` (ten frames of his
feet, a mark under the ground's same place in each) and `ground-still.png` (one moment).

Each picture is played, not drawn: at each tenth of a second every lane's two shutters and its timer are read at their dates, as iOS
would show them on time, and the glyphs of the open lanes are laid on each other in their order. Round them stands the widget's own
still picture (tools/watercolor-art/render_widget_words.py's, him and the coast as large as the ground is baked for). WIDGETS.json: the
Swift's pools of shadow (`tools/figure-rig/app-probe/run.sh export-widgets WIDGETS.json`). Needs ffmpeg.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path[:0] = [str(HERE), str(ROOT / "tools" / "watercolor-art")]
import ground_bake as ground  # noqa: E402
import lanes  # noqa: E402
import render_widget_words as words  # noqa: E402
import widget_coast as coast  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

K = words.K
# The seconds shown, from the lanes' first moment: over the end of a minute, where the strip ends too.
FIRST, SECONDS = 56, 8
FAMILIES = ("systemMedium", "systemSmall")
MARGIN, CLOSE = 60, 3                                # px round the widgets; how much larger his feet are shown
FEET = (90, 33)                                      # pt: the part of the medium widget round them


class Him:
    """His lanes, from his fonts and their shutter."""

    def __init__(self, folder: Path, clip: dict):
        paths = [folder / name for name in clip["files"]]
        self.values = [lanes.read_font(path)["seconds"] for path in paths]
        self.pictures = {digest: Image.fromarray(picture) for path in paths for digest, picture in lanes.read_pictures(path).items()}
        self.pulse = lanes.read_pulse(ground.PULSE)
        self.origin = clip["originPx"]

    def shown(self, now: int) -> list[Image.Image]:
        """The pictures of the lanes open at `now` (ticks from the lanes' first moment), the first at the back."""
        return [self.pictures[self.values[lane][value]] for lane, value in open_lanes(now, self.pulse)]


class Ground:
    """The ground's lanes, from the strip's font and its shutters."""

    def __init__(self, folder: Path, clip: dict):
        self.table = clip["ground"]
        self.font = ground.Reading(folder / self.table["file"])
        self.lines = [self.font.picture(value) for value in range(60)]
        shutters = [(one["widthPx"], ground.Reading(folder / one["file"])) for one in self.table["shutters"]]
        self.pulses = [(width, [any(name in font.squares for name in font.drawn[value]) for value in range(60)]) for width, font in shutters]

    def shown(self, now: int, width: int) -> list[Image.Image]:
        """The strip in a window `width` pixels wide, as each lane open at `now` shows it."""
        pulse = next(pulse for square, pulse in self.pulses if square >= width)
        # The line's right end lies as far right of the window as the widget lays it (`DrawnFigureGround.trailing`).
        ends = [self.table["pieces"] * self.table["piecePx"] - self.table["stepPx"] * lane for lane in range(ground.LANES)]
        found = []
        for lane, value in open_lanes(now, pulse):
            line = self.lines[value]
            left = line.shape[1] - ends[lane]
            found.append(Image.fromarray(line[:, left:left + width]))
        return found


def open_lanes(now: int, pulse: list[bool]) -> list[tuple[int, int]]:
    """The lanes both of whose shutters show their square at `now`, and the seconds each one's picture timer shows."""
    found = []
    for lane in range(ground.LANES):
        picture, opens, closes = ((now - date) // lanes.TICK % 60 for date in lanes.sequence_dates(lane, ground.FPS))
        if pulse[opens] and pulse[closes]:
            found.append((lane, picture))
    return found


class Widget:
    """One widget: its still picture, and where the lanes lie on it."""

    def __init__(self, family: str, slope: str, pools: dict | None, below: str):
        self.widget = words.Widget(family, slope, 0.35, "sun", "grown", figure_scale=ground.LARGER)
        self.size, self.pools = self.widget.size, pools
        self.foot = tuple(value * K for value in self.widget.layout.ground_point(self.widget.u))
        self.fall = self.widget.layout.figure_shear
        picture, layout = Image.new("RGBA", self.size, (0, 0, 0, 255)), self.widget.layout
        rows, lights = coast.rows(layout, self.widget.u, self.widget.tower), coast.lights(self.widget.weather, True, False)
        for name in ("bay", "dunes"):
            coast.draw(picture, rows[name], name, lights[name], self.widget.points[0], K)
            if name == "bay":
                self.widget.draw_piece(picture, (0, 0))
        # The colour that runs on below, from the line he walks on down.
        ends = [(0, layout.ground_y(0) * K), (self.size[0], layout.ground_y(self.widget.points[0]) * K)]
        ImageDraw.Draw(picture).polygon([*ends, (self.size[0], self.size[1]), (0, self.size[1])], fill=below)
        self.still = picture
        self.standing = self.widget.backdrop(pools=pools)

    def lay(self, picture: Image.Image, tile: Image.Image, left: int, top: int) -> None:
        """Lays a lane's tile on the picture, bent to the road about his ground point (`SceneDrawnBend`)."""
        room = self.size[1]
        sheet = Image.new("RGBA", (self.size[0], self.size[1] + 2 * room))
        sheet.paste(tile, (left, top + room))
        if self.fall:
            pivot = self.fall * self.foot[0]
            sheet = sheet.convert("RGBa").transform(sheet.size, Image.AFFINE, (1, 0, 0, -self.fall, 1, pivot), Image.BILINEAR).convert("RGBA")
        picture.alpha_composite(sheet.crop((0, room, self.size[0], room + self.size[1])))

    def laid_him(self, picture: Image.Image, him: Him, now: int) -> Image.Image:
        for tile in him.shown(now):
            self.lay(picture, tile, round(self.foot[0] - him.origin[0]), round(self.foot[1] - him.origin[1]))
        return picture

    def moving(self, him: Him, strip: Ground, now: int) -> Image.Image:
        """The widget with the ground that moves."""
        picture = self.still.copy()
        for tile in strip.shown(now, self.size[0]):
            self.lay(picture, tile, 0, round(self.foot[1] - strip.table["linePx"]))
        if self.pools:
            self.widget.draw_pool(picture, self.pools)
        return self.laid_him(picture, him, now)

    def feet(self, picture: Image.Image) -> Image.Image:
        """The part of it round his feet."""
        wide, high = (side * K for side in FEET)
        left, top = round(self.foot[0] - 0.45 * wide), round(self.foot[1] - 0.68 * high)
        return picture.crop((left, top, left + wide, top + high))


class Walking:
    """Him over a ground that stands still: his drawings where they are drawn, no sway, a frame each tenth of a second."""

    def __init__(self):
        walk = ground.make_walk(sways=False)
        self.tiles, self.origin = walk.tiles, walk.origin

    def shown(self, now: int) -> list[Image.Image]:
        return [self.tiles[now * ground.FPS // lanes.TICK % ground.FPS]]


def rounded(picture: Image.Image, radius: int) -> Image.Image:
    """The corners a Home Screen gives a widget."""
    mask = Image.new("L", (picture.width * 2, picture.height * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius * 2, fill=255)
    cut = picture.convert("RGBA")
    cut.putalpha(mask.resize(picture.size, Image.LANCZOS))
    return cut


def board(rows: list[tuple[str, list[Image.Image], Image.Image]]) -> Image.Image:
    """The rows under each other on a plain Home Screen colour, each with its name, its two widgets, and his feet close up beside its name."""
    wide = 3 * MARGIN + sum(picture.width for picture in rows[0][1])
    tall = rows[0][1][0].height
    feet = rows[0][2]
    high = MARGIN + len(rows) * (tall + MARGIN) + 10 + feet.height + MARGIN
    sheet = Image.new("RGBA", (wide, high + high % 2), (*words.WALLPAPER, 255))
    pen, font = ImageDraw.Draw(sheet), words.words_font(30)
    y = MARGIN
    for name, pictures, _ in rows:
        pen.text((MARGIN, y - 46), name, font=font, fill=words.LABEL)
        x = MARGIN
        for picture in pictures:
            sheet.alpha_composite(rounded(picture, words.CORNER * K), (x, y))
            x += picture.width + MARGIN
        y += tall + MARGIN
    x = MARGIN
    for name, _, close in rows:
        pen.text((x, y - 30), f"His feet, three times as large: {name[0].lower()}{name[1:]}", font=words.words_font(24), fill=words.LABEL)
        sheet.paste(close, (x, y + 10))
        x += close.width + MARGIN
    return sheet.convert("RGB")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--fonts", type=Path, default=ground.FOLDER, help="the folder of the fonts and their table, or a bake's")
    parser.add_argument("--export", type=Path, help="the Swift's pools of shadow; without it none is drawn")
    parser.add_argument("--slope", default="steady", choices=ground.SLOPES)
    args = parser.parse_args(argv)
    args.out.mkdir(parents=True, exist_ok=True)
    table = json.loads((args.fonts / ground.TABLE).read_text(encoding="utf-8"))
    clip = table["ages"][ground.NAME[0]][ground.NAME[1]]
    folder = args.fonts / "Fonts" if (args.fonts / "Fonts").is_dir() else args.fonts
    him, strip, walking = Him(folder, clip), Ground(folder, clip), Walking()
    pools = words.swift_pools(args.export)
    widgets = [Widget(family, args.slope, pools, clip["ground"]["below"]) for family in FAMILIES]

    def close(picture: Image.Image) -> Image.Image:
        feet = widgets[0].feet(picture)
        return feet.convert("RGB").resize((feet.width * CLOSE, feet.height * CLOSE), Image.LANCZOS)

    def frame(count: int) -> tuple[Image.Image, Image.Image]:
        now = (FIRST * ground.FPS + count) * lanes.TICK // ground.FPS + lanes.TICK // (2 * ground.FPS)
        moving = [widget.moving(him, strip, now) for widget in widgets]
        still = [widget.laid_him(widget.standing.copy(), walking, now) for widget in widgets]
        return board([("The ground moves back under him", moving, close(moving[0])),
                      ("The ground stands still, as today", still, close(still[0]))]), moving[0]

    pictures = [frame(count) for count in range(SECONDS * ground.FPS)]
    wide, high = pictures[0][0].size
    film = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{wide}x{high}", "-r", str(ground.FPS), "-i", "-",
                             "-r", "30", "-c:v", "libx264", "-preset", "slow", "-crf", "15", "-pix_fmt", "yuv420p", "-g", "9999", "-keyint_min", "9999",
                             "-sc_threshold", "0", "-movflags", "+faststart", str(args.out / "ground-moves.mp4")], stdin=subprocess.PIPE)
    for picture, _ in pictures:
        film.stdin.write(picture.tobytes())
    film.stdin.close()
    if film.wait():
        return 1
    pictures[2][0].save(args.out / "ground-still.png")

    # Ten frames of his feet, one second: two columns, each with a mark under the same place of the ground.
    crops = [close(moving) for _, moving in pictures[:10]]
    gap, foot = 16, 26
    sheet = Image.new("RGB", (2 * crops[0].width + 3 * gap, 5 * (crops[0].height + foot + gap) + gap), (255, 255, 255))
    pen = ImageDraw.Draw(sheet)
    for count, crop in enumerate(crops):
        x, y = gap + (count // 5) * (crop.width + gap), gap + (count % 5) * (crop.height + foot + gap)
        sheet.paste(crop, (x, y))
        # Where the shoe that lands first in its half second stands: the second starts with one shoe down, the other lands at its middle.
        at = x + (0.45 * crop.width + (stands(him, count // 5) - him.origin[0] - ground.STEP * (count % 5)) * CLOSE)
        pen.polygon([(at, y + crop.height + 3), (at - 9, y + crop.height + 21), (at + 9, y + crop.height + 21)], fill=(200, 40, 40))
        pen.text((x + crop.width - 60, y + crop.height + 2), f"{count + 1}", font=words.words_font(20), fill=words.LABEL)
    sheet.save(args.out / "ground-feet.png")
    print(f"ground-film: {wide} x {high}, {len(pictures)} frames of {1000 // ground.FPS} ms, in {args.out}")
    return 0


def stands(him: Him, half: int) -> float:
    """Where the heel of the shoe that stands through this half of his second lies on his tile when the half begins (pixels)."""
    alpha = np.asarray(him.shown(half * 5 * lanes.TICK // ground.FPS + 1)[0].getchannel("A"), float) / 255
    line, factor = round(him.origin[1]), ground.STEP * ground.FPS / sum(ground.walk_road())
    soles = ground.road.shoes(alpha, line, round(ground.WALK_GAIT.near * factor))
    return max(soles)[0]


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
