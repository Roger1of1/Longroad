#!/usr/bin/env python3
"""The scene Home's full-screen picture (SceneRendering 3.21.0, `SceneComposition.fullScreen`) for review off the Mac: the washes, the
pencil line, the sky's piece, the pool of shadow and the figure in the app's own pose (the reading figure with its book, where the
export's frame says it holds one), on a 402 x 874 pt screen (or another size),
composed as render_picture.py composes Home's frame, with the composition scene_picture.py copies from the Swift. The words are not
drawn (see check_scene_ink.py for their contrast); the hill's wash is filled to the whole screen here, where the app fills the band
the hill can occupy (a rougher grain in this render than on the phone).

Usage (a Python with numpy and Pillow; run with -I), one sheet per body, a column per slope tier:
    for body in reference middle old; do
      for tier in flat gentle uphill steep; do
        extra=""; [ $body != reference ] && extra="--body $body"
        tools/figure-rig/app-probe/run.sh export-home /tmp/scene-$body-$tier.json walking:3 --slope $tier $extra
      done
      python3 -I tools/watercolor-art/render_scene_screen.py --poses /tmp/scene-$body-{flat,gentle,uphill,steep}.json \\
          --body $body --u 0.5 --out /tmp/scene-$body.jpg [--weather clear|cloudy|rain] [--time 10:30]
    done

`--u` is where the figure stands on its range (0 to 1; the sky's piece changes sides at 0.48 of the width). `--size 375x667` for another
screen (`--inset` is its bottom safe-area inset: 34 pt by default, 0 on a screen 700 pt tall or less). `--body` is only the label and the height ratio (middle 1.189, old 0.992).
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import render_picture as rp  # noqa: E402
import scene_picture as sp  # noqa: E402

K = rp.K
HEIGHTS = {"reference": 1.0, "middle": 1.189, "old": 0.992}


class ScreenPicture(rp.Picture):
    """`render_picture.Picture` over the whole screen."""

    def __init__(self, size, slope, u, weather, minute, body, bottom_inset=34.0):
        super().__init__(slope, u, None, weather, minute, 2, body_scale=1.0, body_height=HEIGHTS[body])
        self.layout = sp.Layout(size, "appScreen", sp.SLOPE_DEGREES[slope], composition="fullScreen", bottom_inset=bottom_inset)
        self.size = (int(size[0] * K), int(size[1] * K))
        self.place, self.side = self.layout.weather_place(u)
        self._ground = None
        self._washes = None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, nargs="+", required=True, help="app-probe export-home JSONs, one per slope tier")
    parser.add_argument("--body", default="reference", choices=list(HEIGHTS))
    parser.add_argument("--u", type=float, default=0.5)
    parser.add_argument("--at", type=float, default=2.0)
    parser.add_argument("--weather", default="clear", choices=["clear", "cloudy", "rain"])
    parser.add_argument("--time", default="10:30")
    parser.add_argument("--size", default="402x874")
    parser.add_argument("--inset", type=float, help="the screen's bottom safe-area inset (pt)")
    parser.add_argument("--scale", type=float, default=0.3)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    size = tuple(float(v) for v in args.size.split("x"))
    inset = args.inset if args.inset is not None else (0.0 if size[1] <= 700 else 34.0)
    columns = []
    for path in args.poses:
        poses = rp.load_poses(path)
        frame = rp.frame_at(poses, args.at)
        picture = ScreenPicture(size, poses["slope"], args.u, args.weather, rp.minute_of(args.time), args.body, inset)
        columns.append(picture.compose(frame["pose"], book=bool(frame.get("book"))).convert("RGB"))
    w, h = columns[0].size
    out = Image.new("RGB", (w * len(columns) + 8 * (len(columns) - 1), h), (0xE6, 0xE1, 0xD6))
    for index, image in enumerate(columns):
        out.paste(image, (index * (w + 8), 0))
    out = out.resize((round(out.width * args.scale / 0.3 * 0.3), round(out.height * args.scale / 0.3 * 0.3)), Image.LANCZOS)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    out.save(args.out, quality=88)
    print(f"render_scene_screen: {args.out} ({out.width} x {out.height})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
