#!/usr/bin/env python3
"""The film of the ground that moves back under him (26 December 2026; docs/handoffs/coast-widget.md, "The ground that moves"): what the
Home Screen widget in which he lives would show, drawn off the Mac from the baked fonts alone.

    P=<bake.sh's python>
    $P -I -B tools/widget-bake/ground_film.py --out FOLDER --export WIDGETS.json --walk RUN steady --walk RUN go

`--walk`: what `ground_bake.py bake --out RUN` made, and the road he walks there; as many as are to be seen. Writes into FOLDER
`ground-moves.mp4` (12 seconds, three pixels to a point, as on a Home Screen: the medium widget of each walk, and their small ones side by
side under them), `ground-feet.png` (a second of the feet of each, a mark on the ground where the planted shoe came down) and
`ground-still.png` (one moment).

Each picture is played, not drawn: at each tenth of a second every lane's two shutters and its timer are read at their dates, as iOS
would show them on time, and the glyphs of the open lanes are laid on each other in their order. Round them stands the widget's own
still picture (tools/watercolor-art/render_living_widget.py). WIDGETS.json: the Swift's pools of shadow
(`tools/figure-rig/app-probe/run.sh export-widgets WIDGETS.json`). Needs ffmpeg.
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
import render_living_widget as living  # noqa: E402

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

K = living.K
# The seconds shown, from the lanes' first moment: over the end of a minute, where the strip ends too.
FIRST, SECONDS = 54, 12
PLACE = 0.42                                         # where on the road he walks, a share of it
MARGIN, GAP, CORNER = 60, 72, 22 * K                 # px: round the widgets, between two in a row; and their corners' radius
FEET, CLOSE = (90, 33), 3                            # pt: the part of a widget round his feet; and how much larger the sheet shows it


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


class Strip:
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
        # The line's right end lies this far right of the window's left side, a step less for each lane.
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


class Walk:
    """One bake on one road: his lanes, the ground's, and what stands still behind them, on the medium and on the small widget."""

    def __init__(self, run: Path, slope: str, pools: dict | None):
        table, report = (json.loads((run / name).read_text(encoding="utf-8")) for name in (ground.TABLE, "report.json"))
        self.of, clip = ground.clip_of(table)
        self.lands = [frames[0] for frames in report["checks"]["slip"]["plantedFrames"]]
        self.him, self.strip = Him(run / "Fonts", clip), Strip(run / "Fonts", clip)
        light = clip["ground"]["light"]
        self.widgets = [living.Widget(family, slope, PLACE, "clear" if light == "night" else light, light == "night", self.of.clip.split(".")[0])
                        for family in living.FAMILIES]
        self.pools = pools
        self.still = [self.behind(widget) for widget in self.widgets]

    def behind(self, widget: living.Widget) -> Image.Image:
        """The bay, the sky's piece in it and the dunes, and from the line he walks on down the still ground that runs on under the strip."""
        picture = Image.new("RGBA", widget.size, (0, 0, 0, 255))
        widget.layer(picture, "bay")
        widget.draw_piece(picture)
        widget.layer(picture, "dunes")
        (left, fall), (wide, high) = (widget.layout.ground_y(0) * K, widget.layout.figure_shear), widget.size
        ends = [(0, left), (wide, left + fall * wide)]
        shape = Image.new("L", widget.size, 0)
        ImageDraw.Draw(shape).polygon([*ends, (wide, high), (0, high)], fill=255)
        rows = np.arange(high)[:, None] - (left + fall * (np.arange(wide)[None] + 0.5)) + self.strip.table["linePx"]
        stops = self.strip.table["below"]
        colours = [[int(text[n:n + 2], 16) for _, text in stops] for n in (1, 3, 5)]
        soft = np.stack([np.interp(rows + 0.5, [row for row, _ in stops], one) for one in colours], axis=-1)
        picture.paste(Image.fromarray(np.round(soft).astype(np.uint8), "RGB"), (0, 0), shape)
        return picture

    def picture(self, which: int, now: int) -> Image.Image:
        """The medium (0) or the small widget (1) at `now`."""
        widget, picture = self.widgets[which], self.still[which].copy()
        foot = [value * K for value in widget.layout.ground_point(widget.u)]
        for tile in self.strip.shown(now, widget.size[0]):
            lay(picture, tile, 0, round(foot[1] - self.strip.table["linePx"]), foot[0], widget.layout.figure_shear)
        if self.pools:
            widget.draw_pool(picture, self.pools)
        # Level lines keep their gradient at his soles and lose it on the way up, and there what lies ahead of him and behind goes by at
        # another speed than the ground does: by up to a fifth where his stride ends on the steepest road (`SceneFigureBend`).
        tall = living.TALL[widget.age] * widget.layout.figure_height * K / living.figure_parts.TABLE["figureHeight"]
        for tile in self.him.shown(now):
            left, top = (round(at - origin) for at, origin in zip(foot, self.him.origin))
            lay(picture, tile, left, top, foot[0], widget.layout.figure_shear, foot[1], tall)
        return picture

    def feet(self, now: int) -> Image.Image:
        """The part of the medium widget round his feet, `CLOSE` times as large."""
        x, y = (value * K for value in self.widgets[0].layout.ground_point(PLACE))
        wide, high = (side * K for side in FEET)
        left, top = round(x - 0.45 * wide), round(y - 0.68 * high)
        return self.picture(0, now).crop((left, top, left + wide, top + high)).convert("RGB").resize((wide * CLOSE, high * CLOSE), Image.LANCZOS)

    def stands(self, frame: int) -> float:
        """Where the place on which his planted shoe's heel came down lies at his frame `frame`, from his ground point (pixels): the heel is
        read from the tile at which its sole came flat, and the ground has gone back with it since."""
        since, landed = min(((frame - lands) % ground.FPS, lands) for lands in self.lands)
        alpha = np.asarray(self.him.shown(landed * lanes.TICK // ground.FPS + 1)[0].getchannel("A"), float) / 255
        near = ground.GAITS[self.of.clip].near * self.of.step * ground.FPS / sum(ground.way_of(self.of.clip))
        return max(ground.road.shoes(alpha, round(self.him.origin[1]), round(near)))[0] - self.him.origin[0] - self.of.step * since


def lay(
    picture: Image.Image, tile: Image.Image, left: int, top: int, pivot: float, fall: float, ground: float = 0, tall: float | None = None
) -> None:
    """Lays a lane's tile on the picture, bent to the road about his ground point (`SceneDrawnBend`): him, who stands `tall` on `ground`; or the
    strip under him, which has the road's gradient all over."""
    room = picture.height
    sheet = Image.new("RGBA", (picture.width, picture.height + 2 * room))
    sheet.paste(tile, (left, top + room))
    if fall:
        back = living.bend(fall, tall, (pivot, ground + room))
        sheet = sheet.convert("RGBa").transform(sheet.size, Image.PERSPECTIVE, back, Image.BILINEAR).convert("RGBA")
    picture.alpha_composite(sheet.crop((0, room, picture.width, room + picture.height)))


def rounded(picture: Image.Image) -> Image.Image:
    """The corners a Home Screen gives a widget."""
    mask = Image.new("L", (picture.width * 2, picture.height * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), CORNER * 2, fill=255)
    cut = picture.convert("RGBA")
    cut.putalpha(mask.resize(picture.size, Image.LANCZOS))
    return cut


def board(walks: list[Walk], now: int) -> Image.Image:
    """The widgets on a plain Home Screen colour: the medium ones under each other, the small ones side by side."""
    rows = [[walk.picture(0, now)] for walk in walks] + [[walk.picture(1, now) for walk in walks]]
    wide = max(sum(one.width for one in row) + GAP * (len(row) - 1) for row in rows) + 2 * MARGIN
    sheet = Image.new("RGBA", (wide, sum(row[0].height + MARGIN for row in rows) + MARGIN), (*living.WALLPAPER, 255))
    y = MARGIN
    for row in rows:
        x = MARGIN
        for one in row:
            sheet.alpha_composite(rounded(one), (x, y))
            x += one.width + GAP
        y += row[0].height + MARGIN
    return sheet.convert("RGB")


def moment(count: int) -> int:
    """The middle of the film's frame `count`, in ticks from the lanes' first moment."""
    return (FIRST * ground.FPS + count) * lanes.TICK // ground.FPS + lanes.TICK // (2 * ground.FPS)


def feet_sheet(walks: list[Walk]) -> Image.Image:
    """A second of his feet in its ten frames, two columns a walk: a mark on the ground where the planted shoe came down, until the other does."""
    gap, foot = 16, 26
    wide, high = (side * K * CLOSE for side in FEET)
    sheet = Image.new("RGB", (2 * len(walks) * (wide + gap) + gap, 5 * (high + foot + gap) + gap), (255, 255, 255))
    pen = ImageDraw.Draw(sheet)
    for n, walk in enumerate(walks):
        for count in range(10):
            x, y = gap + (2 * n + count // 5) * (wide + gap), gap + (count % 5) * (high + foot + gap)
            sheet.paste(walk.feet(moment(count)), (x, y))
            at = x + 0.45 * wide + walk.stands(count) * CLOSE
            pen.polygon([(at, y + high + 3), (at - 9, y + high + 21), (at + 9, y + high + 21)], fill=(200, 40, 40))
    return sheet


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--walk", nargs=2, action="append", required=True, metavar=("RUN", "ROAD"), help=f"a bake's folder, and {', '.join(ground.SLOPES)}")
    parser.add_argument("--export", type=Path, help="the Swift's pools of shadow; without it none is drawn")
    args = parser.parse_args(argv)
    args.out.mkdir(parents=True, exist_ok=True)
    pools = living.swift_pools(args.export)
    walks = [Walk(Path(run), slope, pools) for run, slope in args.walk]
    pictures = [board(walks, moment(count)) for count in range(SECONDS * ground.FPS)]
    wide, high = pictures[0].size
    film = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{wide}x{high}", "-r", str(ground.FPS), "-i", "-",
                             "-r", "30", "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-g", "9999", "-keyint_min", "9999",
                             "-sc_threshold", "0", "-movflags", "+faststart", str(args.out / "ground-moves.mp4")], stdin=subprocess.PIPE)
    for picture in pictures:
        film.stdin.write(picture.tobytes())
    film.stdin.close()
    if film.wait():
        return 1
    pictures[3].save(args.out / "ground-still.png")
    feet_sheet(walks).save(args.out / "ground-feet.png")
    print(f"ground-film: {wide} x {high}, {len(pictures)} frames of {1000 // ground.FPS} ms, in {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
