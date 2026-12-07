#!/usr/bin/env python3
"""Home's picture with the figure as Release plays it, as an MP4 at the app's 30 fps, one or more panels side by side (before
and after), captioned in Chinese for Roger (9 November 2026, "The figure visibly alive").

Usage (a Python with Pillow, and ffmpeg with libx264; run with -I):
    tools/figure-rig/app-probe/run.sh export-home /tmp/before.json standing:45 --before
    tools/figure-rig/app-probe/run.sh export-home /tmp/after.json standing:45
    python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/before.json /tmp/after.json --labels 之前,现在 \
        --out docs/specs/ui-mocks/actions/alive-2/standing-before-after.mp4 [--dark] [--slope 5] [--u 0.62] [--projected 0.86|none]
        [--sketch] [--scale 1.0] [--zoom] [--sheet SHEET.png] [--sheet-every S] [--sheet-columns N] [--sheet-scale F]
        [--seconds 0-45] [--zero]

Another body (the probe's `export-home --body ID`, docs/handoffs/characters.md): each export names its body, and its panel draws
that body's own images (figure_parts.use_body), so the reference and other bodies can stand side by side.

Each panel is drawn as render_figure_alive.py draws Home (render_figure_still.py's picture at @3x: the sky and the hill for the
appearance, `--dark` for the dark one; the ground line at `--slope` degrees; the figure strip by strip as `WatercolorFigure`
draws it, attachments, hidden parts and the reading book included; then Home's frame on the pad), reduced to `--scale` pixels
per point. `--sketch` draws the figure as the sketch states do (`.figureSketch`: first run, a calibrating body age, low watch
wear): colourless, its lower half faded to 0.45 from half its height over 0.14 of it, and the whole at 0.55
(`WatercolorFigure`, `SceneTheme.Placeholder`). Only the figure's canvas (`WatercolorArt.figureCanvas`) is redrawn each
frame, through the same frame and masks, so a frame is the whole picture's. Under each panel: its label, what the figure does
(the posture and the clip on its stage; a walk's stop, which the probe's frames name as `drawn`, as "停下" and its clip) and the
second (`--zero`: from the window's start). A sheet stamps each frame's second in its corner. Her painted parts only; nothing
generated. Deterministic, apart from the encoder's own bits.
"""
from __future__ import annotations

import argparse
import json
import math
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_action as action  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5                    # FigureDrawing.seamOverlap
CANVAS = (-0.8, -1.3, 1.6, 1.55)  # WatercolorArt.figureCanvas, in figure heights: x, y, width, height from the ground point
SKETCH = dict(opacity=0.55, reveal=0.5, fade=0.14, lower=0.45)   # SceneTheme.Placeholder's sketch figure
FONT = Path("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
POSTURE = {"walking": "走路", "standing": "站着", "resting": "歇着", "reading": "读书", "running": "跑步"}
CLIP = {"seat_look_up": "坐着抬头", "seat_look_around": "坐着张望",
        "idle_breathe": "呼吸", "nod": "点头", "look_around": "左右张望", "look_up_sky": "抬头看天", "deep_breath": "深呼吸",
        "yawn": "打哈欠", "shift_weight": "换重心", "stretch": "伸懒腰", "shrug": "耸肩", "scratch_head": "挠头",
        "shade_eyes": "手搭凉棚远望", "kick_stone": "踢石子", "wipe_sweat": "擦汗", "wave": "挥手", "sit_down": "坐下",
        "sit_idle": "坐着", "stand_up": "站起来", "hand_on_back": "扶腰", "shoulder_roll": "活动肩颈", "cane_rest": "拄拐歇一下",
        "bounce_toes": "踮脚弹两下", "seat_yawn": "坐着打哈欠", "seat_doze": "坐着打盹", "seat_deep_breath": "坐着深呼吸",
        "read_glance_up": "看书时抬头", "hands_on_knees": "弯腰扶膝喘气", "hands_on_knees_once": "弯腰扶膝喘两口气",
        "sit_ground_down": "慢慢坐到地上", "sit_ground_up": "站起来", "sit_ground_idle": "坐着歇", "read_ground_idle": "看书"}
HOLDS = ("idle_breathe", "sit_ground_idle", "read_ground_idle")   # a posture's own hold: named only when nothing else plays
INK = {False: (60, 52, 44), True: (226, 214, 196)}
PAPER = {False: (246, 240, 228), True: (42, 36, 28)}


def caption(frame: dict) -> str:
    """What the figure does in this frame, in Roger's words."""
    posture = POSTURE.get(frame["posture"], frame["posture"])
    plays = frame.get("plays")
    if plays == "drawn":
        return f"{posture}：静止的画" + ("（拿着书）" if frame.get("book") else "")
    if plays == "walk":
        return f"{posture}：走路（原地）" if frame["posture"] == "walking" else f"{posture}：暂用走路"
    clips = frame.get("clips", [])
    picks = [CLIP.get(c, c) for c in clips if c not in HOLDS]
    holds = [CLIP[c] for c in ("read_ground_idle", "sit_ground_idle") if c in clips]   # the book's hold first
    # A walk's stop (the probe's "drawn": the stand or the ground seat drawn instead of the walk, `RigPoseSource`).
    if frame["posture"] == "walking" and frame.get("drawn") in ("stand", "seat"):
        return f"停下：{'、'.join(picks or holds or ['歇一会儿'])}"
    if picks:
        return f"{posture}：{'、'.join(picks)}"
    # Coming off the walk and going back to it (13 November 2026): the stage walks in place, stops on a planted foot, stands a beat.
    loco = frame.get("loco")
    if loco == "walking":
        return f"{posture}：走（原地）"
    if loco == "stopping":
        return f"{posture}：收步，停在落脚处"
    if loco == "starting":
        return f"{posture}：起步"
    if frame["posture"] != "standing" and not frame.get("clips") and loco == "standing":
        return f"{posture}：站一会儿"   # the beat before it lowers itself, or before it steps off
    return f"{posture}：{holds[0] if holds else '呼吸'}"


def sketch_figure(layer: Image.Image, origin: tuple[float, float], scale: float) -> Image.Image:
    """`layer` (the figure alone, RGBA) as a sketch: grey, its lower half faded, the whole at the sketch's opacity."""
    grey = layer.convert("LA").convert("RGBA")
    top_px = (min(p["box"][1] for p in figure_parts.TABLE["parts"].values()) - figure_parts.drawn_origin(0)[1]) * scale
    top, bottom = origin[1] + top_px, origin[1]
    ramp = []
    for y in range(layer.height):
        s = (y - top) / (bottom - top) if bottom != top else 1
        if s <= SKETCH["reveal"]:
            a = 1.0
        elif s >= SKETCH["reveal"] + SKETCH["fade"]:
            a = SKETCH["lower"]
        else:
            a = 1 + (SKETCH["lower"] - 1) * (s - SKETCH["reveal"]) / SKETCH["fade"]
        ramp.append(round(255 * a * SKETCH["opacity"]))
    gradient = Image.new("L", (1, layer.height))
    gradient.putdata(ramp)
    gradient = gradient.resize(layer.size)
    grey.putalpha(ImageChops.multiply(grey.getchannel("A"), gradient))
    return grey


class Picture:
    """Home's picture for one appearance, slope and place: the backdrop and its finished frame made once, and each figure frame
    drawn into the figure's canvas only, through the same frame."""

    def __init__(self, dark: bool, slope: float, u: float, projected: float | None, sketch: bool):
        still.SLOPE_DEG = slope
        self.dark, self.sketch, self.slope = dark, sketch, slope
        self.backdrop, foot, height_pt = still.backdrop(dark, u, projected)
        K = still.K
        self.scale = height_pt * K / figure_parts.TABLE["figureHeight"]
        self.origin = (foot[0] * K, foot[1] * K)
        h = height_pt * K
        W, H = self.backdrop.size
        self.box = (max(0, math.floor(self.origin[0] + CANVAS[0] * h)), max(0, math.floor(self.origin[1] + CANVAS[1] * h)),
                    min(W, math.ceil(self.origin[0] + (CANVAS[0] + CANVAS[2]) * h)),
                    min(H, math.ceil(self.origin[1] + (CANVAS[1] + CANVAS[3]) * h)))
        rim = still.tint(still.mask("wash-rim"), still.RIM + (1.0,))
        self.rim = Image.alpha_composite(Image.new("RGBA", (W, H), (255, 255, 255, 255)), rim).convert("RGB").crop(self.box)
        self.edge = still.mask("wash-edge").crop(self.box)
        self.page = Image.new("RGBA", (W, H), still.PAD[dark] + (255,)).crop(self.box)
        self.shadow = still.tint(still.mask("wash-recess-shadow", dark), still.RECESS_SHADOW[dark]).crop(self.box)
        self.lip = still.tint(still.mask("wash-recess-lip", dark), still.RECESS_LIP[dark]).crop(self.box)
        self.finished = still.finish(self.backdrop.copy(), dark)

    def frame(self, pose, book: bool) -> Image.Image:
        """The picture at @3x with `pose` (render_figure_still.finish's frame, redrawn over the figure's canvas)."""
        x0, y0, x1, y1 = self.box
        origin = (self.origin[0] - x0, self.origin[1] - y0)
        figure = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        action.draw_figure(figure, pose, origin, self.scale, book)
        if self.sketch:
            figure = sketch_figure(figure, origin, self.scale)
        pic = self.backdrop.crop(self.box)
        pic.alpha_composite(figure)
        painted = ImageChops.multiply(pic.convert("RGB"), self.rim).convert("RGBA")
        painted.putalpha(self.edge)
        region = self.page.copy()
        region.alpha_composite(painted)
        region.alpha_composite(self.shadow)
        region.alpha_composite(self.lip)
        out = self.finished.copy()
        out.paste(region.convert("RGB"), (x0, y0))
        return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, nargs="+", required=True, help="export-home JSONs, one per panel")
    parser.add_argument("--labels", default="", help="the panels' labels, comma-separated")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--dark", action="store_true")
    parser.add_argument("--slope", type=float, default=5.0, help="the ground's angle (degrees): flat 0, gentle 5, uphill 11, steep 18")
    parser.add_argument("--u", type=float, default=0.62)
    parser.add_argument("--projected", default="0.86", help="the projection's end, or none")
    parser.add_argument("--sketch", action="store_true", help="the figure as the sketch states draw it")
    parser.add_argument("--scale", type=float, default=1.0, help="output pixels per point")
    parser.add_argument("--zoom", action="store_true", help="a close-up: the figure's canvas only, at --scale pixels per point")
    parser.add_argument("--seconds", default="", help="FROM-TO: only these seconds of the exports")
    parser.add_argument("--zero", action="store_true", help="count the seconds shown from the window's start (--seconds)")
    parser.add_argument("--sheet", type=Path, default=None, help="also a contact sheet: one frame every --sheet-every seconds")
    parser.add_argument("--sheet-every", type=float, default=3.0)
    parser.add_argument("--sheet-columns", type=int, default=0, help="the sheet's columns (default 3, one panel 5)")
    parser.add_argument("--sheet-scale", type=float, default=0.0, help="a sheet frame's size over the video's (default 1/2, one panel 2/3)")
    parser.add_argument("--crf", type=int, default=26)
    args = parser.parse_args()

    documents = [json.loads(p.read_text()) for p in args.poses]
    labels = [s for s in args.labels.split(",")] if args.labels else [""] * len(documents)
    window = tuple(float(v) for v in args.seconds.split("-")) if args.seconds else (0.0, 1e9)
    panels = [[f for f in d["frames"] if "pose" in f and window[0] <= f["t"] <= window[1]] for d in documents]
    count = min(len(p) for p in panels)
    projected = None if args.projected == "none" else float(args.projected)
    picture = Picture(args.dark, args.slope, args.u, projected, args.sketch)

    crop = picture.box if args.zoom else (0, 0, still.FRAME_PT[0] * still.K, still.FRAME_PT[1] * still.K)
    size = (round((crop[2] - crop[0]) / still.K * args.scale), round((crop[3] - crop[1]) / still.K * args.scale))
    font_px = max(11, round(size[0] / 22))
    bar_h = round(font_px * 3.1)
    font = ImageFont.truetype(str(FONT), font_px) if FONT.exists() else ImageFont.load_default()
    small = ImageFont.truetype(str(FONT), round(font_px * 0.8)) if FONT.exists() else ImageFont.load_default()
    gap = 8
    width = len(panels) * size[0] + (len(panels) - 1) * gap
    width += width % 2
    height = size[1] + bar_h
    height += height % 2
    ink, paper = INK[args.dark], PAPER[args.dark]

    args.out.parent.mkdir(parents=True, exist_ok=True)
    encoder = subprocess.Popen(
        ["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{width}x{height}", "-r", "30",
         "-i", "-", "-c:v", "libx264", "-preset", "slow", "-crf", str(args.crf), "-pix_fmt", "yuv420p", "-movflags", "+faststart",
         str(args.out)],
        stdin=subprocess.PIPE,
    )
    sheet: list[Image.Image] = []
    next_sheet = panels[0][0]["t"] if count else 0.0
    for k in range(count):
        composed = Image.new("RGB", (width, height), paper)
        for i, frames in enumerate(panels):
            frame = frames[k]
            figure_parts.use_body(documents[i].get("body"))
            pic = picture.frame(frame["pose"], bool(frame.get("book"))).crop(crop).resize(size, Image.LANCZOS)
            x = i * (size[0] + gap)
            composed.paste(pic, (x, 0))
            draw = ImageDraw.Draw(composed)
            label = labels[i] if i < len(labels) else ""
            draw.text((x + 8, size[1] + bar_h * 0.3), (f"{label}  " if label else "") + caption(frame), font=font, fill=ink, anchor="lm")
            shown = frame["t"] - (window[0] if args.zero else 0.0)
            draw.text((x + 8, size[1] + bar_h * 0.75), f"第 {int(shown + 1e-6)} 秒", font=small, fill=ink, anchor="lm")
        encoder.stdin.write(composed.tobytes())
        if args.sheet is not None and panels[0][k]["t"] >= next_sheet - 1e-6:
            sheet.append((composed.copy(), panels[0][k]["t"] - (window[0] if args.zero else 0.0)))
            next_sheet = max(next_sheet, panels[0][k]["t"]) + args.sheet_every   # (after a gap in the frames, from the frame's own time)
    encoder.stdin.close()
    if encoder.wait() != 0:
        print("render_figure_home: ffmpeg failed", file=sys.stderr)
        return 1
    shown = args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out
    print(f"{shown}: {count} frames ({count / 30:.1f} s at 30 fps), {width} x {height}, {args.out.stat().st_size:,} bytes")
    for d, label in zip(documents, labels):
        print(f"  {label or d.get('state', '')}: picks {', '.join(d.get('picks', [])) or 'none'}")
    if args.sheet is not None and sheet:
        cols = args.sheet_columns or (3 if len(panels) > 1 else 5)
        share = args.sheet_scale or (1 / 2 if len(panels) > 1 else 2 / 3)
        thumb = (round(width * share), round(height * share))
        rows = (len(sheet) + cols - 1) // cols
        grid = Image.new("RGB", (cols * thumb[0], rows * thumb[1]), paper)
        stamp = ImageFont.truetype(str(FONT), max(12, thumb[1] // 14)) if FONT.exists() else ImageFont.load_default()
        for i, (image, t) in enumerate(sheet):
            cell = image.resize(thumb, Image.LANCZOS)
            # The second, large enough to read on the sheet (the frame's own line is small at a sheet's size).
            ImageDraw.Draw(cell).text((8, 6), f"{t:.1f} 秒", font=stamp, fill=ink, anchor="la")
            grid.paste(cell, ((i % cols) * thumb[0], (i // cols) * thumb[1]))
        grid.save(args.sheet, optimize=True)
        print(f"{args.sheet.relative_to(ROOT) if args.sheet.is_relative_to(ROOT) else args.sheet}: {len(sheet)} frames")
    return 0


if __name__ == "__main__":
    sys.exit(main())
