#!/usr/bin/env python3
"""Home's figure as Release plays it through its postures, as a captioned GIF (the figure-alive notes, 4 November 2026; the
sit-on-the-ground notes, 9 November 2026).

Usage (a Python with Pillow; run with -I):
    tools/figure-rig/app-probe/run.sh export-alive /tmp/alive.json 30 0-6 22.3-26.5 63.5-71.5 73.5-79
    tools/figure-rig/app-probe/run.sh export-sit /tmp/sit.json --slope steep 0-10 18-33 50-59
    python3 -I tools/watercolor-art/render_figure_alive.py --poses /tmp/alive.json \
        [--out docs/specs/ui-mocks/actions/alive/alive-home.gif] [--scale 1.2] [--sheet docs/.../alive-sheet.png] [--mp4 out.mp4]

The poses come from the app's own pose source as Release makes it (`RigPoseSource` with the product's trigger table, run by
tools/figure-rig/app-probe on Linux): Home's normal state (young body, Steady, a gentle 5° slope) at 30 fps through the
probe's script (walking, standing, resting, walking), every frame asked for as Home's clock asks. Only the frames inside the
export's windows carry poses; each window is drawn as render_figure_walk.py draws the walk (render_figure_still.py's Home
picture, the figure strip by strip as `WatercolorFigure` draws it, attachments and hidden parts included, and the book in the far
hand while the figure reads, as `FigureDrawing` draws it after the torso), on the export's slope (the hill drawn at its angle),
with a caption under the picture in Chinese for Roger (the posture, what the figure does, the time). Between two windows a short
card says how much time was left out. Her painted parts only; nothing generated. Deterministic.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import figure_parts  # noqa: E402
import render_figure_action as action  # noqa: E402
import render_figure_still as still  # noqa: E402

REACH_PT = 0.5   # FigureDrawing.seamOverlap
FONT = Path("/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc")
POSTURE = {"walking": "走路", "standing": "站着", "resting": "歇着", "reading": "坐着读书", "running": "跑"}
CLIP = {"idle_breathe": "呼吸（微动）", "nod": "点头", "look_around": "左右张望", "shift_weight": "换重心", "stretch": "伸懒腰",
        "scratch_head": "挠挠头"}
# A posture's own clips (not picks): what the figure does in it
POSTURE_CLIP = {"sit_ground_down": "坐到地上", "sit_ground_idle": "坐在地上歇着", "read_ground_idle": "坐在地上看书",
                "sit_ground_up": "从地上站起来"}
INK = (60, 52, 44)
PAPER = (246, 240, 228)


def caption(frame: dict, previous: dict | None) -> str:
    """What the frame shows, in Roger's words; `previous`: the posture it is changing from, if it is."""
    posture = frame["posture"]
    if previous is not None and previous["posture"] != posture:
        return f"{POSTURE.get(previous['posture'], previous['posture'])} → {POSTURE.get(posture, posture)}（过渡）"
    own = [POSTURE_CLIP[c] for c in frame.get("clips", []) if c in POSTURE_CLIP]
    if posture == "walking":
        return f"走路：先{'、'.join(own)}" if own else "走路"
    clips = [c for c in frame.get("clips", []) if c != "idle_breathe" and c not in POSTURE_CLIP]
    if clips:
        return f"{POSTURE.get(posture, posture)}：{'、'.join(CLIP.get(c, c) for c in clips)}（随机小动作）"
    if own:
        return f"{POSTURE.get(posture, posture)}：{'、'.join(own)}"
    if posture == "resting":
        return "歇着：站着呼吸（画里没处可坐）"
    if frame.get("clips"):
        return f"{POSTURE.get(posture, posture)}：呼吸（微动）"
    return POSTURE.get(posture, posture)


def label_bar(width: int, height: int, text: str, t: float, font, small) -> Image.Image:
    """Two lines under the picture: what the figure does, then the time (whole seconds, so the bar changes once a second and
    the GIF stores only the figure in between)."""
    bar = Image.new("RGB", (width, height), PAPER)
    draw = ImageDraw.Draw(bar)
    draw.text((8, height * 0.33), text, font=font, fill=INK, anchor="lm")
    draw.text((8, height * 0.75), f"第 {int(t)} 秒（App 里 30 帧/秒）", font=small, fill=INK, anchor="lm")
    return bar


def card(width: int, height: int, text: str, font) -> Image.Image:
    image = Image.new("RGB", (width, height), PAPER)
    ImageDraw.Draw(image).text((width // 2, height // 2), text, font=font, fill=INK, anchor="mm")
    return image


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, required=True, help="tools/figure-rig/app-probe/run.sh export-alive's JSON")
    parser.add_argument("--out", type=Path, default=ROOT / "docs" / "specs" / "ui-mocks" / "actions" / "alive" / "alive-home.gif")
    parser.add_argument("--sheet", type=Path, default=None, help="also a contact sheet: one frame a second of every window")
    parser.add_argument("--scale", type=float, default=1.2, help="output pixels per point")
    parser.add_argument("--zoom", action="store_true", help="a close-up: the figure's surroundings only, --scale pixels per point")
    parser.add_argument("--u", type=float, default=0.62)
    parser.add_argument("--gap-frames", type=int, default=24, help="frames of the card between two windows")
    parser.add_argument("--only", nargs="*", default=[], help="draw only these windows of the export (FROM-TO, seconds)")
    parser.add_argument("--mp4", type=Path, default=None, help="also an MP4 of the same frames (ffmpeg, 30 fps)")
    args = parser.parse_args()

    document = json.loads(args.poses.read_text())
    frames = document["frames"]
    # The hill at the export's slope (render_figure_still draws Home's picture at its SLOPE_DEG)
    still.SLOPE_DEG = float(document.get("slopeDegrees", still.SLOPE_DEG))
    backdrop, foot, height_pt = still.backdrop(False, args.u, 0.86)
    K = still.K
    scale = height_pt * K / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * K, foot[1] * K)
    size = (round(still.FRAME_PT[0] * args.scale), round(still.FRAME_PT[1] * args.scale))
    # The close-up: a box around the figure (points, from its ground point: 0.6 of its height either side, 1.2 above, 0.15 below).
    crop = None
    if args.zoom:
        crop = (foot[0] - 0.6 * height_pt, foot[1] - 1.2 * height_pt, foot[0] + 0.6 * height_pt, foot[1] + 0.15 * height_pt)
        size = (round((crop[2] - crop[0]) * args.scale), round((crop[3] - crop[1]) * args.scale))
    # The caption's type follows the output's width (about 24 characters a line), not the zoom.
    font_px = max(11, round(size[0] / 24))
    bar_h = round(font_px * 2.9)
    font = ImageFont.truetype(str(FONT), font_px) if FONT.exists() else ImageFont.load_default()
    small = ImageFont.truetype(str(FONT), round(font_px * 0.8)) if FONT.exists() else ImageFont.load_default()

    out: list[Image.Image] = []
    sheet: list[tuple[Image.Image, str]] = []
    last_shown_t = None
    only = [tuple(float(v) for v in spec.split("-")) for spec in args.only]
    for k, frame in enumerate(frames):
        if "pose" not in frame or (only and not any(a <= frame["t"] <= b for a, b in only)):
            continue
        if last_shown_t is not None and frame["t"] - last_shown_t > 0.5:
            skipped = frame["t"] - last_shown_t
            gap = card(size[0], size[1] + bar_h, f"…… 略过 {skipped:.0f} 秒 ……", font)
            out.extend([gap] * args.gap_frames)
        pic = backdrop.copy()
        action.draw_figure(pic, frame["pose"], origin, scale, bool(frame.get("book")))
        finished = still.finish(pic, False)
        if crop is not None:
            # finish() gives Home's frame at K pixels a point.
            finished = finished.crop(tuple(round(v * K) for v in crop))
        picture = finished.resize(size, Image.LANCZOS)
        # A posture change is captioned for its first second (the old posture let go, then the half-second blend).
        changing = next((frames[k - b] for b in range(1, 31) if k - b >= 0 and frames[k - b]["posture"] != frame["posture"]), None)
        text = caption(frame, changing)
        composed = Image.new("RGB", (size[0], size[1] + bar_h), PAPER)
        composed.paste(picture.convert("RGB"), (0, 0))
        composed.paste(label_bar(size[0], bar_h, text, frame["t"], font, small), (0, size[1]))
        out.append(composed)
        if args.sheet is not None and abs(frame["t"] * 2 - round(frame["t"] * 2)) < 1e-6:
            sheet.append((composed, text))
        last_shown_t = frame["t"]

    palette = out[0].quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [image.quantize(palette=palette, dither=Image.Dither.NONE) for image in out]
    durations = [40 if i % 3 == 2 else 30 for i in range(len(indexed))]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    indexed[0].save(args.out, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)
    shown = args.out.relative_to(ROOT) if args.out.is_relative_to(ROOT) else args.out
    print(f"{shown}: {len(indexed)} frames, {size[0]} x {size[1] + bar_h}, {args.out.stat().st_size:,} bytes ({document.get('state', '')})")
    if args.mp4 is not None:
        # The same frames as an H.264 MP4 at 30 fps (even sizes for yuv420p), through ffmpeg's stdin.
        import subprocess
        w, h = out[0].size[0] // 2 * 2, out[0].size[1] // 2 * 2
        args.mp4.parent.mkdir(parents=True, exist_ok=True)
        encode = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", "30",
                                   "-i", "-", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-preset", "slow",
                                   "-movflags", "+faststart", str(args.mp4)], stdin=subprocess.PIPE)
        for image in out:
            encode.stdin.write(image.convert("RGB").crop((0, 0, w, h)).tobytes())
        encode.stdin.close()
        encode.wait()
        print(f"{args.mp4.relative_to(ROOT) if args.mp4.is_relative_to(ROOT) else args.mp4}: {len(out)} frames, {args.mp4.stat().st_size:,} bytes")
    print("picks: " + ", ".join(document.get("picks", [])))
    if args.sheet is not None and sheet:
        cols = 6
        thumb = (size[0] // 2, (size[1] + bar_h) // 2)
        rows = (len(sheet) + cols - 1) // cols
        grid = Image.new("RGB", (cols * thumb[0], rows * thumb[1]), PAPER)
        for i, (image, _) in enumerate(sheet):
            grid.paste(image.resize(thumb, Image.LANCZOS), ((i % cols) * thumb[0], (i // cols) * thumb[1]))
        grid.save(args.sheet, optimize=True)
        print(f"{args.sheet.relative_to(ROOT) if args.sheet.is_relative_to(ROOT) else args.sheet}: {len(sheet)} frames")
    return 0


if __name__ == "__main__":
    sys.exit(main())
