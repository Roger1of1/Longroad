#!/usr/bin/env python3
"""Counts the frames a widget loop really delivers in a screen recording (research tool, 2 November 2026).

Record the Home Screen with the widget on it (Control Center's screen recording on the iPhone, or QuickTime on the Mac with the
phone connected), keep still for the length of the clip, then:

    python Tools/watercolor/analyze_recording.py RECORDING.mp4 --bank Banks/watercolor-walk-510-q88 [--start 2 --end 32]
    python Tools/watercolor/analyze_recording.py RECORDING.mp4 --overlay        # the Figure Overlay (test) widget

The templates are the pictures the widget draws: a bank's 30 fonts decoded (--bank), the overlay's backdrop with each of its
transparent figure fonts laid on the tile (--overlay, from Resources/), or 30 PNGs frame-00.png ... frame-29.png (--frames).
The widget is found without help: the pixels that change over the clip are the figure's; the templates are cut to the same box.
Every video frame is matched to its nearest template. If two widgets are on the page, crop the recording first or record one.

Reports: pose changes per second, the hold between changes (median, 95th percentile, longest), steps that skip poses or go
backwards, and frames that match no pose well (a double figure or an empty backdrop in the overlay test, a ghost in the stack:
RMSE above `--unmatched` times the median). Needs numpy, Pillow, ffmpeg/ffprobe, and fontTools for --bank and --overlay.
Checked on a synthetic recording (--self-test) with known drops, a double frame and a blank frame.
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

FRAMES = 30
SIDE = 64          # matching resolution (px) of the figure's box
MVP = Path(__file__).resolve().parents[2]


def font_picture(path: Path) -> Image.Image:
    """The picture a one-glyph picture font draws (its OT-SVG document's embedded image)."""
    from fontTools.ttLib import TTFont
    document = TTFont(path)["SVG "].docList[0][0]
    if isinstance(document, bytes):
        document = document.decode("utf-8")
    data = re.search(r"base64,([A-Za-z0-9+/=]+)", document).group(1)
    return Image.open(io.BytesIO(base64.b64decode(data)))


def bank_templates(bank: Path):
    return [font_picture(bank / "Fonts" / f"Longroad2DRun{i}-Regular.ttf").convert("RGB") for i in range(FRAMES)]


def overlay_templates():
    """The Figure Overlay widget's pictures: OverlayBackdrop with each LRFigure tile laid where FigureOverlayTile puts it."""
    backdrop = Image.open(MVP / "Resources" / "Assets.xcassets" / "OverlayBackdrop.imageset" / "OverlayBackdrop.jpg")
    tile = json.loads((MVP / "Tools" / "watercolor" / "overlay-tile.json").read_text())
    x, y, edge = tile["px3x"]
    pictures = []
    for i in range(FRAMES):
        picture = backdrop.convert("RGBA")
        figure = font_picture(MVP / "Resources" / "Fonts" / f"LRFigure{i}-Regular.ttf").convert("RGBA").resize((edge, edge))
        picture.alpha_composite(figure, (x, y))
        pictures.append(picture.convert("RGB"))
    return pictures


def probe_times(video: Path):
    out = subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_frames", "-show_entries",
                                   "frame=best_effort_timestamp_time", "-of", "json", str(video)])
    return [float(f["best_effort_timestamp_time"]) for f in json.loads(out)["frames"]]


def read_video(video: Path, scale: int):
    """All frames, reduced by `scale` (RGB uint8), and the video's size."""
    info = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                                               "stream=width,height", "-of", "json", str(video)]))["streams"][0]
    w, h = info["width"] // scale, info["height"] // scale
    raw = subprocess.check_output(["ffmpeg", "-v", "error", "-i", str(video), "-vf", f"scale={w}:{h}:flags=area",
                                   "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "pipe:1"])
    return np.frombuffer(raw, dtype=np.uint8).reshape((-1, h, w, 3)), (info["width"], info["height"])


def moving_box(frames: np.ndarray, threshold: float):
    """The bounding box (x0, y0, x1, y1) of the pixels whose brightness changes over the clip."""
    luma = frames.astype(np.float32).mean(axis=3)
    spread = luma.max(axis=0) - luma.min(axis=0)
    ys, xs = np.nonzero(spread > threshold)
    if len(xs) == 0:
        raise SystemExit("analyze_recording: nothing moves in this recording")
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def template_box(templates):
    """The same box in the templates: where they differ from each other."""
    stack = np.stack([np.asarray(t, np.float32).mean(axis=2) for t in templates])
    spread = stack.max(axis=0) - stack.min(axis=0)
    ys, xs = np.nonzero(spread > 40)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def png_templates(frames_dir: Path):
    return [Image.open(frames_dir / f"frame-{i:02d}.png").convert("RGB") for i in range(FRAMES)]


def analyze(video: Path, pictures, start: float, end: float | None, unmatched: float, scale: int):
    times = probe_times(video)
    frames, size = read_video(video, scale)
    keep = [i for i, t in enumerate(times) if t >= start and (end is None or t <= end)]
    frames = frames[keep]
    times = [times[i] for i in keep]
    vx0, vy0, vx1, vy1 = moving_box(frames, 40)
    tx0, ty0, tx1, ty1 = template_box(pictures)
    # The same box in both, found with the same threshold: the video's is the template's scaled by s about its centre.
    s = ((vx1 - vx0) / (tx1 - tx0) + (vy1 - vy0) / (ty1 - ty0)) / 2
    cx, cy = (vx0 + vx1) / 2, (vy0 + vy1) / 2
    vw, vh = (tx1 - tx0) * s, (ty1 - ty0) * s
    box = (cx - vw / 2, cy - vh / 2, cx + vw / 2, cy + vh / 2)
    aspect = (tx1 - tx0) / (ty1 - ty0)
    shape = (max(8, round(SIDE * aspect)), SIDE)
    templates = np.stack([np.asarray(p.crop((tx0, ty0, tx1, ty1)).resize(shape, Image.BOX), np.float32) for p in pictures])
    # Brightness and contrast normalised (screen recordings shift both).
    mean = templates.mean(axis=(1, 2, 3), keepdims=True)
    normalised = (templates - mean) / (templates.std(axis=(1, 2, 3), keepdims=True) + 1e-6)
    observations = []
    for t, frame in zip(times, frames):
        crop = np.asarray(Image.fromarray(frame).crop(box).resize(shape, Image.BOX), np.float32)
        a = (crop - crop.mean()) / (crop.std() + 1e-6)
        errors = np.sqrt(((normalised - a) ** 2).mean(axis=(1, 2, 3)))
        best = int(np.argmin(errors))
        observations.append({"t": round(t, 4), "pose": best, "rmse": round(float(errors[best]), 4)})
    median = float(np.median([o["rmse"] for o in observations]))
    bad = [o for o in observations if o["rmse"] > unmatched * median]
    good = [o for o in observations if o["rmse"] <= unmatched * median]
    changes = [good[0]] + [b for a, b in zip(good, good[1:]) if a["pose"] != b["pose"]]
    steps = [(b["pose"] - a["pose"]) % FRAMES for a, b in zip(changes, changes[1:])]
    holds = np.diff([c["t"] for c in changes]) if len(changes) > 1 else np.array([0.0])
    window = observations[-1]["t"] - observations[0]["t"]
    return {
        "video": str(video), "videoSize": list(size), "framesAnalysed": len(observations), "windowSeconds": round(window, 3),
        "videoFramesPerSecond": round((len(observations) - 1) / window, 2) if window > 0 else None,
        "widgetBoxInVideo": [round(v * scale) for v in box],
        "distinctPoses": len({o["pose"] for o in good}),
        "poseChangesPerSecond": round((len(changes) - 1) / window, 2) if window > 0 else None,
        "holdMedianMs": round(float(np.median(holds)) * 1000, 1), "holdP95Ms": round(float(np.percentile(holds, 95)) * 1000, 1),
        "holdMaxMs": round(float(holds.max()) * 1000, 1),
        "stepsSkippingPoses": sum(1 for s in steps if 1 < s < FRAMES // 2), "stepsBackwards": sum(1 for s in steps if s >= FRAMES // 2),
        "unmatchedFrames": len(bad), "unmatchedAt": [o["t"] for o in bad][:20], "medianRMSE": round(median, 4),
    }


def self_test() -> int:
    """A synthetic 'Home Screen' recording at 60 fps: the loop at 30 fps, scaled and placed off-centre, with 3 held frames
    (drops), one double frame (two poses averaged) and one blank frame (the first frame's backdrop region greyed out)."""
    rng = np.random.default_rng(1)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        frames_dir = tmp / "frames"
        frames_dir.mkdir()
        size = 300
        pictures = []
        for i in range(FRAMES):
            image = Image.new("RGB", (size, size), (230, 220, 200))
            from PIL import ImageDraw
            d = ImageDraw.Draw(image)
            angle = 2 * np.pi * i / FRAMES
            x, y = 150 + 40 * np.cos(angle), 170 + 25 * np.sin(2 * angle)
            d.ellipse((x - 18, y - 60, x + 18, y - 24), fill=(120, 60, 40))
            d.rectangle((x - 12, y - 24, x + 12, y + 30), fill=(220, 180, 60))
            d.line((x, y + 30, x + 30 * np.sin(angle), y + 70), fill=(80, 50, 40), width=8)
            d.line((x, y + 30, x - 30 * np.sin(angle), y + 70), fill=(80, 50, 40), width=8)
            image.save(frames_dir / f"frame-{i:02d}.png")
            pictures.append(np.asarray(image, np.float32))
        video_dir = tmp / "video"
        video_dir.mkdir()
        index = 0
        poses = [(k // 2) % FRAMES for k in range(60 * 6)]          # 6 s at 60 fps
        for k in (102, 103, 232, 233, 302, 303):                    # three drops: a pose held for 4 video frames, the next missed
            poses[k] = poses[101 if k < 104 else 231 if k < 234 else 301]
        for k, pose in enumerate(poses):
            picture = pictures[pose]
            if k in (150, 151):
                picture = (pictures[pose] + pictures[(pose + 15) % FRAMES]) / 2      # a double figure
            if k in (200, 201):
                picture = np.full_like(picture, 0) + np.array([230, 220, 200], np.float32)   # the figure gone
            screen = np.full((900, 600, 3), 40, np.float32) + rng.normal(0, 2, (900, 600, 3))
            tile = np.asarray(Image.fromarray(picture.astype(np.uint8)).resize((240, 240), Image.BILINEAR), np.float32)
            screen[310:550, 190:430] = tile
            Image.fromarray(np.clip(screen, 0, 255).astype(np.uint8)).save(video_dir / f"{index:04d}.png")
            index += 1
        video = tmp / "synthetic.mp4"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", "60", "-i", str(video_dir / "%04d.png"), "-c:v", "libx264",
                        "-crf", "18", "-pix_fmt", "yuv420p", str(video)], check=True)
        result = analyze(video, png_templates(frames_dir), 0.2, None, 2.5, 2)
    print(json.dumps(result, indent=2))
    # Expected: 30 poses; 3 drops (holds of 66.7 ms, one skipped pose each); the double and the blank frame unmatched (2 video
    # frames each), each leaving one pose unseen (one more skip each); nothing backwards.
    ok = (result["distinctPoses"] == FRAMES and 28.0 <= result["poseChangesPerSecond"] <= 30.5
          and result["unmatchedFrames"] == 4 and 60 <= result["holdMaxMs"] <= 70 and result["stepsSkippingPoses"] == 5
          and result["stepsBackwards"] == 0)
    print("self-test", "passed" if ok else "FAILED")
    return 0 if ok else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("video", nargs="?", type=Path)
    parser.add_argument("--bank", type=Path, help="a bank directory (Banks/<name>) whose fonts the widget plays")
    parser.add_argument("--overlay", action="store_true", help="the Figure Overlay (test) widget")
    parser.add_argument("--frames", type=Path, help="30 PNGs frame-NN.png")
    parser.add_argument("--start", type=float, default=1.0, help="first second to analyse")
    parser.add_argument("--end", type=float, help="last second to analyse")
    parser.add_argument("--unmatched", type=float, default=2.5, help="RMSE above this times the median is 'no pose'")
    parser.add_argument("--scale", type=int, default=2, help="reduce the video by this factor first")
    parser.add_argument("--json", type=Path, help="write the result here")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    if not args.video or not (args.bank or args.overlay or args.frames):
        parser.error("a recording and one of --bank, --overlay, --frames are needed")
    pictures = (bank_templates(args.bank) if args.bank else overlay_templates() if args.overlay
                else png_templates(args.frames))
    result = analyze(args.video, pictures, args.start, args.end, args.unmatched, args.scale)
    print(json.dumps(result, indent=2))
    if args.json:
        args.json.write_text(json.dumps(result, indent=2) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
