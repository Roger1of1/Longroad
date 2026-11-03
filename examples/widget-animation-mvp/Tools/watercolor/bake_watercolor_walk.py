#!/usr/bin/env python3
"""Bake the app's own walk, drawn with the illustrator's watercolor parts on a systemSmall widget picture, into a timer-font
bank (research prototype, 2 November 2026; docs/research/2026-11-02-widget-animation-limits.md).

Inputs: a loop exported by run_loop_probe.sh (`loop OUT.json 1`: FigureRig set C in its loop mode, one cycle per second, Home's
normal state). Each frame is drawn as the production widget draws its still (WatercolorRenderer with the systemSmall metrics of
`SceneTheme.Placeholder.metrics`, zero insets: the sky and hill washes to the edges, the pencil line, the projection's dashes, the
sun), with the figure drawn strip by strip as `WatercolorFigure` does (tools/watercolor-art/figure_parts.draw_pose), its ground
point on the line at u. The figure walks in place, as on Home. No caption or button: those are live views over the picture.

Outputs, under --out:
  frames-<px>/frame-NN.png        the opaque source frames at each requested edge (px)
  fonts-<px>-q<Q>/                30 picture fonts with the MVP's family names (Longroad2DRun0..29, a drop-in replacement of
                                  Resources/Fonts) plus the shared LongroadBlink shutter font, built with ../font_builder.py
  measurements.json               font bytes per loop and per frame, decoded bytes per frame and per loop, JPEG error, the seam
                                  (pose and pixels, frame 30 against frame 0 and the next loop), foot contact against the line
  sheet-<px>.png, preview-<px>.gif, preview-<px>.mp4   the frames as the fonts hold them (decoded back from the fonts' JPEGs)
With --banks DIR: DIR/watercolor-walk-{510,255}-q<Q>/ (fonts, poster.png, bank.json) for use_bank.sh. With --overlay DIR: the
Figure Overlay test's transparent fonts (LRFigure0..29, PNG in OT-SVG), OverlayBackdrop.jpg, tile.json and overlay-idea.jpg.
With --fine: foot contact over the same loop sampled at a higher rate.

Needs Pillow, numpy and fontTools in a scratch virtual environment (build-time tools, never app dependencies), and ffmpeg for the
MP4. Deterministic for a given Pillow and libjpeg.

    python Tools/watercolor/bake_watercolor_walk.py --poses walk-loop-1s.json --out build/watercolor \
        [--edges 510,340,255] [--qualities 88,75] [--home walk-home.json] [--fine walk-loop-1s-240.json] \
        [--banks Banks] [--overlay build/overlay]
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import math
import re
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
TOOLS = HERE.parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(TOOLS))
sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
import figure_parts  # noqa: E402
import render_figure_still as still  # noqa: E402
from font_builder import BASE_GLYPHS, build_font, ligature_feature, square_glyph  # noqa: E402

# SceneTheme.Placeholder.metrics(for: .systemSmall) and SceneCanvas.systemSmall.referenceSize (170 pt, the largest iPhone
# systemSmall in the HIG table).
SMALL = dict(slopeStartX=0.12, slopeEndX=0.80, baselineY=0.84, topMarginY=0.08, figureSize=0.30,
             weatherCenterX=0.84, weatherCenterY=0.17, weatherSize=0.20)
WIDGET_PT = 170
REACH_PT = 0.5           # FigureDrawing.seamOverlap
FRAMES = 30
BLINK_FAMILY = "LongroadBlink"
PREFIX = "Longroad2DRun"  # the MVP's names, so a bank drops into Resources/Fonts without a Swift or project.yml change


def widget_backdrop(k: float, slope: float, u: float, u_projected: float, dark: bool = False, weather: str = "clear"):
    """The systemSmall picture without the figure at k px per pt: the image, the ground point at u (pt), the figure's height
    (pt) and the ground line's two ends (pt). `PlaceholderLayout` with zero insets; the washes as WatercolorBackdrop paints
    them (render_figure_still.backdrop with the widget's metrics). `weather` clear or cloudy (`WatercolorArt.Weather`)."""
    side = WIDGET_PT
    W = H = round(side * k)
    short = side
    box = short * SMALL["figureSize"]
    start_x = max(side * SMALL["slopeStartX"], box / 2)
    end_x = min(side * SMALL["slopeEndX"], side - box / 2)
    base = side * SMALL["baselineY"]
    tangent = math.tan(math.radians(slope))
    rise = max(base - side * SMALL["topMarginY"] - box, 0)
    span = min(end_x - start_x, rise / tangent) if tangent > 1e-9 else end_x - start_x
    g0 = (start_x, base)
    g1 = (start_x + span, base - span * tangent)
    point = lambda t: (g0[0] + (g1[0] - g0[0]) * t, g0[1] + (g1[1] - g0[1]) * t)
    line = [(0, g0[1]), g0, g1, (side, g1[1])]

    pic = still.fill(still.art(f"sky-{weather}", dark), W, H)
    ground = Image.new("L", (W, H), 0)
    ImageDraw.Draw(ground).polygon([(x * k, y * k) for x, y in line] + [(W, H), (0, H)], fill=255)
    pic.paste(still.fill(still.art("hill", dark), W, H), (0, 0), ground)

    size = short * SMALL["weatherSize"]
    cx, cy = side * SMALL["weatherCenterX"], side * SMALL["weatherCenterY"]
    pieces = [("sun", still.SUN_WIDTH, 0.0, 0.0)]
    if weather == "cloudy":                       # WatercolorArt.Weather.cloudyCloudWidth, cloudyCloudOffset
        pieces.append(("cloud", 1.5, 0.42, 0.18))
    for name, width, dx, dy in pieces:
        art = still.art(name, dark)
        w = size * width
        art = art.resize((round(w * k), round(w * k * art.height / art.width)), Image.LANCZOS)
        px, py = cx + dx * size, cy + dy * size
        pic.alpha_composite(art, (round(px * k - art.width / 2), round(py * k - art.height / 2)))

    lines = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(lines)
    draw.line([(x * k, y * k) for x, y in line], fill=still.PENCIL[dark] + (round(255 * still.PENCIL_OPACITY),),
              width=max(1, round(still.PENCIL_WIDTH * k)), joint="curve")
    up = (-math.sin(math.radians(slope)), -math.cos(math.radians(slope)))
    lift = still.PROJECTION["lift"]
    a, b = point(u), point(u_projected)
    a = (a[0] + up[0] * lift, a[1] + up[1] * lift)
    b = (b[0] + up[0] * lift, b[1] + up[1] * lift)
    length = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
    ochre = still.OCHRE[dark] + (round(255 * still.PROJECTION["opacity"]),)
    s = 0.0
    while s < length:
        e = min(s + still.PROJECTION["dash"][0], length)
        draw.line([((a[0] + ux * s) * k, (a[1] + uy * s) * k), ((a[0] + ux * e) * k, (a[1] + uy * e) * k)], fill=ochre,
                  width=max(1, round(still.PROJECTION["width"] * k)))
        s += sum(still.PROJECTION["dash"])
    r = still.PROJECTION["end"] * k
    draw.ellipse((b[0] * k - r, b[1] * k - r, b[0] * k + r, b[1] * k + r), fill=ochre)
    pic.alpha_composite(lines)
    return pic, point(u), box * still.FIGURE_SHARE, (g0, g1)


def draw_frames(poses, k: float, slope: float, u: float, u_projected: float, parts=None):
    """Each pose on the backdrop (RGB), or with `parts` only those parts on a clear sheet (RGBA)."""
    backdrop, foot, height_pt, _ = widget_backdrop(k, slope, u, u_projected)
    scale = height_pt * k / figure_parts.TABLE["figureHeight"]
    origin = (foot[0] * k, foot[1] * k)
    frames = []
    for pose in poses:
        if parts is None:
            pic = backdrop.copy()
            figure_parts.draw_pose(pic, pose, origin, scale, REACH_PT * k)
            frames.append(pic.convert("RGB"))
        else:
            sheet = Image.new("RGBA", backdrop.size, (0, 0, 0, 0))
            figure_parts.draw_pose(sheet, [p for p in pose if p["part"] in parts], origin, scale, REACH_PT * k)
            frames.append(sheet)
    return frames, origin, scale


def jpeg_bytes(image: Image.Image, quality: int) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="JPEG", quality=quality, optimize=True)
    return buffer.getvalue()


def svg_document(jpeg: bytes, glyph_id: int) -> str:
    """font_builder.svg_document with the JPEG already encoded (so the bytes measured are the bytes embedded)."""
    em = 500
    encoded = base64.b64encode(jpeg).decode("ascii")
    return ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" '
            'id="glyph%d"><g transform="translate(0 -%d)"><image x="0" y="0" width="%d" height="%d" '
            'xlink:href="data:image/jpeg;base64,%s"/></g></svg>') % (em, em, glyph_id, em, em, em, encoded)


def bake(frames, quality: int, out: Path):
    """30 picture fonts (one glyph each, every seconds pair) and the blink font. Returns per-frame JPEG and font bytes."""
    out.mkdir(parents=True, exist_ok=True)
    rows = []
    for i, frame in enumerate(frames):
        jpeg = jpeg_bytes(frame, quality)
        family = f"{PREFIX}{i}"
        size = build_font(family, ["picture"], {}, ligature_feature(lambda _: "picture"),
                          [("picture", svg_document(jpeg, len(BASE_GLYPHS)))], out / f"{family}-Regular.ttf")
        rows.append({"frame": i, "jpegBytes": len(jpeg), "fontBytes": size})
    blink = build_font(BLINK_FAMILY, ["empty", "full"], {"full": square_glyph()},
                       ligature_feature(lambda s: "full" if s % 2 == 0 else "empty"), [], out / f"{BLINK_FAMILY}-Regular.ttf")
    return rows, blink


def decode_fonts(directory: Path, count: int):
    """The pictures the fonts hold: each font's SVG glyph's embedded JPEG, decoded (what the widget would draw)."""
    from fontTools.ttLib import TTFont
    pictures = []
    for i in range(count):
        font = TTFont(directory / f"{PREFIX}{i}-Regular.ttf")
        document = font["SVG "].docList[0][0]
        if isinstance(document, bytes):
            document = document.decode("utf-8")
        data = re.search(r"base64,([A-Za-z0-9+/=]+)", document).group(1)
        pictures.append(Image.open(io.BytesIO(base64.b64decode(data))).convert("RGB"))
        # The ligature folds every seconds pair 00..59 into the one picture glyph.
        gsub = font["GSUB"].table.LookupList.Lookup[0].SubTable[0]
        ligatures = sum(len(v) for v in gsub.ligatures.values())
        assert ligatures == 60, ligatures
    return pictures


def pose_difference(a, b, scale: float) -> float:
    """The largest move (px) of any strip corner between two poses with the same strips."""
    worst = 0.0
    for pa, pb in zip(a, b):
        assert pa["part"] == pb["part"]
        if len(pa["strips"]) != len(pb["strips"]):
            return float("inf")
        for sa, sb in zip(pa["strips"], pb["strips"]):
            for x, y in ((sa[0], sa[1]), (sa[0] + sa[2], sa[1] + sa[3])):
                ax = sa[4] * x + sa[6] * y + sa[8]
                ay = sa[5] * x + sa[7] * y + sa[9]
                bx = sb[4] * x + sb[6] * y + sb[8]
                by = sb[5] * x + sb[7] * y + sb[9]
                worst = max(worst, math.hypot(ax - bx, ay - by) * scale)
    return worst


def joint_steps(joints, scale: float):
    """Per frame, the largest move (px) of the hands, ankles, knees and head from the frame before."""
    def points(j):
        return [*j["hands"], *j["ankles"], *j["knees"], j["head"]]
    steps = []
    for previous, current in zip(joints, joints[1:]):
        steps.append(max(math.hypot(p[0] - q[0], p[1] - q[1]) for p, q in zip(points(previous), points(current))) * scale)
    return steps


def contact(poses, k: float, slope: float, u: float, u_projected: float):
    """Each shoe's lowest painted point against the ground line, per frame: signed distance (px at k; positive above the line,
    negative into it), from the shoe parts drawn alone (alpha >= 128)."""
    _, _, _, (g0, g1) = widget_backdrop(k, slope, u, u_projected)
    nx, ny = -(g1[1] - g0[1]), (g1[0] - g0[0])           # a normal of the line (pt)
    norm = math.hypot(nx, ny)
    nx, ny = nx / norm, ny / norm
    if ny > 0:                                            # point it up (screen y grows down)
        nx, ny = -nx, -ny
    rows = []
    for shoe in ("shoe_near", "shoe_far"):
        sheets, _, _ = draw_frames(poses, k, slope, u, u_projected, parts={shoe})
        for i, sheet in enumerate(sheets):
            alpha = np.asarray(sheet.getchannel("A"))
            ys, xs = np.nonzero(alpha >= 128)
            # Distance of each pixel centre above the line through g0 (px).
            d = ((xs + 0.5) / k - g0[0]) * nx + ((ys + 0.5) / k - g0[1]) * ny
            if len(rows) <= i:
                rows.append({})
            rows[i][shoe] = float(d.min() * k)
    return rows


def sheet(pictures, columns: int, cell: int, label: bool = True) -> Image.Image:
    rows = math.ceil(len(pictures) / columns)
    gap = 6
    out = Image.new("RGB", (columns * (cell + gap) + gap, rows * (cell + gap) + gap), (0xE6, 0xE1, 0xD6))
    draw = ImageDraw.Draw(out)
    font = ImageFont.load_default()
    for i, picture in enumerate(pictures):
        x, y = gap + (i % columns) * (cell + gap), gap + (i // columns) * (cell + gap)
        out.paste(picture.resize((cell, cell), Image.LANCZOS), (x, y))
        if label:
            draw.rectangle((x + 2, y + 2, x + 20, y + 13), fill=(255, 255, 255))
            draw.text((x + 4, y + 2), f"{i:02d}", fill=(0, 0, 0), font=font)
    return out


def gif(pictures, path: Path, loops: int = 2):
    frames = pictures * loops
    palette = frames[0].quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    indexed = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    durations = [40 if i % 3 == 2 else 30 for i in range(len(indexed))]   # 30 fps in centiseconds: 30, 30, 40 ms
    indexed[0].save(path, save_all=True, append_images=indexed[1:], duration=durations, loop=0, optimize=False, disposal=1)


def mp4(pictures, path: Path, seconds: int = 4):
    if not shutil.which("ffmpeg"):
        return False
    tmp = path.parent / (path.stem + "-frames")
    tmp.mkdir(exist_ok=True)
    for i in range(seconds * FRAMES):
        pictures[i % FRAMES].save(tmp / f"{i:04d}.png")
    # H.264 in 4:2:0 needs even sides: an odd edge gets one px of padding.
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-framerate", "30", "-i", str(tmp / "%04d.png"),
                    "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20",
                    "-preset", "slow", "-movflags", "+faststart", str(path)], check=True)
    shutil.rmtree(tmp)
    return True


def package_bank(folder: Path, fonts: Path, poster: Image.Image, stats: dict, source: str) -> None:
    """A bank ready for use_bank.sh: the 30 picture fonts (the MVP's names; the blink font is the MVP's own), the Reduce Motion
    poster (frame 0 as the fonts hold it) and bank.json."""
    (folder / "Fonts").mkdir(parents=True, exist_ok=True)
    for i in range(FRAMES):
        shutil.copyfile(fonts / f"{PREFIX}{i}-Regular.ttf", folder / "Fonts" / f"{PREFIX}{i}-Regular.ttf")
    poster.quantize(colors=256, method=Image.Quantize.MEDIANCUT).save(folder / "poster.png", optimize=True)
    (folder / "bank.json").write_text(json.dumps({
        "name": folder.name, "source": source, "loopSeconds": 1, "framesPerLoop": FRAMES,
        "fonts": f"{PREFIX}0-Regular ... {PREFIX}{FRAMES - 1}-Regular (the MVP's names: a drop-in replacement)",
        **{k: stats[k] for k in ("edge", "quality", "fontBytesPerLoop", "decodedBytesPerFrame", "decodedBytesPerLoop")},
    }, indent=2) + "\n")


OVERLAY_FAMILY = "LRFigure"


def illustrate(frame: Image.Image, tile: Image.Image, at, slope: float, u: float, u_projected: float, path: Path) -> None:
    """Three panels: a baked frame (the stack's picture), the figure's transparent tile alone, and the same tile laid over a
    cloudy backdrop with the figure further down the hill (u 0.40): what the exclusive scheme would let the widget do."""
    panel = 340
    gap, label = 12, 22
    out = Image.new("RGB", (3 * panel + 4 * gap, panel + 2 * gap + label), (0xE6, 0xE1, 0xD6))
    draw = ImageDraw.Draw(out)
    font = ImageFont.load_default()
    side = frame.width
    checker = Image.new("RGB", (side, side), (250, 250, 250))
    cd = ImageDraw.Draw(checker)
    for y in range(0, side, 24):
        for x in range(0, side, 24):
            if (x // 24 + y // 24) % 2:
                cd.rectangle((x, y, x + 23, y + 23), fill=(222, 222, 222))
    checker = checker.convert("RGBA")
    checker.alpha_composite(tile, at)
    ImageDraw.Draw(checker).rectangle((at[0], at[1], at[0] + tile.width - 1, at[1] + tile.height - 1), outline=(200, 60, 60),
                                      width=3)
    other, foot, _, _ = widget_backdrop(3, slope, 0.40, u_projected, weather="cloudy")
    _, home_foot, _, _ = widget_backdrop(3, slope, u, u_projected)
    moved = (round(at[0] + (foot[0] - home_foot[0]) * 3), round(at[1] + (foot[1] - home_foot[1]) * 3))
    other.alpha_composite(tile, moved)
    panels = [(frame, "stack: backdrop baked into every frame"), (checker.convert("RGB"), "exclusive: the figure alone (tile)"),
              (other.convert("RGB"), "the same tile: cloudy sky, u 0.40")]
    for i, (image, text) in enumerate(panels):
        x = gap + i * (panel + gap)
        out.paste(image.resize((panel, panel), Image.LANCZOS), (x, gap))
        draw.text((x, gap + panel + 5), text, fill=(40, 30, 25), font=font)
    out.save(path, quality=88, optimize=True)


def overlay(poses, slope: float, u: float, u_projected: float, out: Path) -> dict:
    """The figure-overlay test (exclusive lanes, Shared/FigureOverlayAnimation.swift): the figure alone, transparent, on a
    square tile round the box it sweeps over the loop, at 3x, as 30 picture fonts LRFigure0..29 (PNG in OT-SVG); the backdrop
    without the figure (OverlayBackdrop.jpg); the tile's place as fractions of the widget's side (tile.json). Checks that the
    backdrop with a tile laid over it is the baked frame."""
    out.mkdir(parents=True, exist_ok=True)
    names = set(figure_parts.TABLE["layerOrder"])
    figures, _, _ = draw_frames(poses, 3, slope, u, u_projected, parts=names)
    full, _, _ = draw_frames(poses, 3, slope, u, u_projected)
    boxes = [f.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox() for f in figures]
    x0, y0 = min(b[0] for b in boxes) - 2, min(b[1] for b in boxes) - 2
    x1, y1 = max(b[2] for b in boxes) + 2, max(b[3] for b in boxes) + 2
    side = figures[0].width
    edge = max(x1 - x0, y1 - y0)
    sx = min(max(round((x0 + x1 - edge) / 2), 0), side - edge)
    sy = min(max(round((y0 + y1 - edge) / 2), 0), side - edge)
    backdrop, _, _, _ = widget_backdrop(3, slope, u, u_projected)
    backdrop = backdrop.convert("RGB")
    backdrop.save(out / "OverlayBackdrop.jpg", quality=88, optimize=True)
    fonts = out / "Fonts"
    fonts.mkdir(exist_ok=True)
    png_total = png8_total = font_total = 0
    worst = 0
    for i, figure in enumerate(figures):
        tile = figure.crop((sx, sy, sx + edge, sy + edge))
        buffer = io.BytesIO()
        tile.save(buffer, format="PNG", optimize=True)
        png = buffer.getvalue()
        png_total += len(png)
        buffer = io.BytesIO()
        figure.crop((x0, y0, x1, y1)).quantize(colors=256, method=Image.Quantize.FASTOCTREE,
                                               dither=Image.Dither.NONE).save(buffer, format="PNG", optimize=True)
        png8_total += len(buffer.getvalue())
        document = svg_document(png, len(BASE_GLYPHS)).replace("image/jpeg", "image/png")
        family = f"{OVERLAY_FAMILY}{i}"
        font_total += build_font(family, ["picture"], {}, ligature_feature(lambda _: "picture"), [("picture", document)],
                                 fonts / f"{family}-Regular.ttf")
        # The widget lays the tile over the backdrop: that must be the baked frame.
        laid = backdrop.convert("RGBA")
        laid.alpha_composite(tile, (sx, sy))
        worst = max(worst, int(np.abs(np.asarray(laid.convert("RGB"), np.int16) - np.asarray(full[i], np.int16)).max()))
    illustrate(full[7], figures[7].crop((sx, sy, sx + edge, sy + edge)), (sx, sy), slope, u, u_projected,
               out / "overlay-idea.jpg")
    tile = {"x": sx / side, "y": sy / side, "edge": edge / side, "px3x": [sx, sy, edge],
            "sweptBoxPx3x": [x0, y0, x1 - x0, y1 - y0]}
    (out / "tile.json").write_text(json.dumps(tile, indent=2) + "\n")
    result = {
        "tile": tile, "fontBytesPerLoop": font_total, "pngRGBABytesPerLoop": png_total,
        "png8SweptBoxBytesPerLoop": png8_total,
        "decodedBytesPerLoopSquareTile": edge * edge * 4 * FRAMES,
        "decodedBytesPerLoopSweptBox": (x1 - x0) * (y1 - y0) * 4 * FRAMES,
        "backdropPlusTileVsBakedFrameMaxDelta": worst,
    }
    print(f"overlay: tile {edge} px at ({sx}, {sy}), swept box {x1 - x0} x {y1 - y0} px, {font_total:,} font bytes per loop, "
          f"decoded {edge * edge * 4 * FRAMES / 2**20:.2f} MiB (square) / {(x1 - x0) * (y1 - y0) * 4 * FRAMES / 2**20:.2f} MiB "
          f"(swept box), backdrop + tile vs baked frame max delta {worst}")
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--poses", type=Path, required=True, help="run_loop_probe.sh loop OUT.json 1")
    parser.add_argument("--home", type=Path, help="run_loop_probe.sh home OUT.json (contact comparison)")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--edges", default="510,340,255", help="frame edges in px (510 = 170 pt at 3x)")
    parser.add_argument("--qualities", default="88,75", help="JPEG qualities (88 = the MVP's)")
    parser.add_argument("--u", type=float, default=0.62)
    parser.add_argument("--u-projected", type=float, default=0.86)
    parser.add_argument("--fine", type=Path, help="the same loop exported at a higher rate (run_loop_probe.sh loop OUT 1 5 1 240)")
    parser.add_argument("--banks", type=Path, help="package the 510 and 255 px banks (first quality) here, ready for use_bank.sh")
    parser.add_argument("--overlay", type=Path, help="write the figure-overlay test's fonts, backdrop and tile here")
    args = parser.parse_args()

    document = json.loads(args.poses.read_text())
    assert document["loopSeconds"] == 1 and len(document["frames"]) == FRAMES + 1, "a one-second loop at 30 fps"
    slope = document["slopeDegrees"]
    poses = document["frames"][:FRAMES]
    seam_pose = document["frames"][FRAMES]
    edges = [int(e) for e in args.edges.split(",")]
    qualities = [int(q) for q in args.qualities.split(",")]
    args.out.mkdir(parents=True, exist_ok=True)
    report = {"source": document["state"], "loopSeconds": 1, "framesPerLoop": FRAMES, "slopeDegrees": slope,
              "u": args.u, "uProjected": args.u_projected, "banks": [], "seam": {}, "contact": {}}

    # Draw once at 3x (the app's own scale on a 3x iPhone), reduce for the smaller edges.
    big, _, scale3 = draw_frames(poses + [seam_pose], 3, slope, args.u, args.u_projected)
    for edge in edges:
        frames = big if edge == 510 else [f.resize((edge, edge), Image.LANCZOS) for f in big]
        folder = args.out / f"frames-{edge}"
        folder.mkdir(exist_ok=True)
        for i, frame in enumerate(frames[:FRAMES]):
            frame.save(folder / f"frame-{i:02d}.png", optimize=True)
        for quality in qualities:
            fonts = args.out / f"fonts-{edge}-q{quality}"
            rows, blink = bake(frames[:FRAMES], quality, fonts)
            pictures = decode_fonts(fonts, FRAMES)
            error = max(int(np.abs(np.asarray(p, np.int16) - np.asarray(f, np.int16)).max()) for p, f in zip(pictures, frames))
            mean = float(np.mean([np.abs(np.asarray(p, np.int16) - np.asarray(f, np.int16)).mean()
                                  for p, f in zip(pictures, frames)]))
            report["banks"].append({
                "edge": edge, "quality": quality, "fontBytesPerLoop": sum(r["fontBytes"] for r in rows), "blinkBytes": blink,
                "fontBytesPerFrame": [min(r["fontBytes"] for r in rows), max(r["fontBytes"] for r in rows)],
                "jpegBytesPerLoop": sum(r["jpegBytes"] for r in rows),
                "decodedBytesPerFrame": edge * edge * 4, "decodedBytesPerLoop": edge * edge * 4 * FRAMES,
                "jpegErrorMax": error, "jpegErrorMean": round(mean, 3),
            })
            print(f"{edge} px q{quality}: {report['banks'][-1]['fontBytesPerLoop']:,} font bytes per loop, "
                  f"decoded {edge * edge * 4 * FRAMES / 2**20:.1f} MiB per loop, JPEG error mean {mean:.2f} max {error}")
            if quality == qualities[0]:
                sheet(pictures, 6, 170).save(args.out / f"sheet-{edge}.png", optimize=True)
                gif([p.resize((min(edge, 255), min(edge, 255)), Image.LANCZOS) for p in pictures], args.out / f"preview-{edge}.gif")
                mp4(pictures, args.out / f"preview-{edge}.mp4")
                if args.banks and edge in (510, 255):
                    package_bank(args.banks / f"watercolor-walk-{edge}-q{quality}", fonts, pictures[0], report["banks"][-1],
                                 document["state"])
        # The seam in pixels: the next loop's first frame drawn against frame 0.
        seam = np.abs(np.asarray(frames[FRAMES], np.int16) - np.asarray(frames[0], np.int16))
        report["seam"][f"pixelsDifferent{edge}"] = int((seam.max(axis=2) > 2).sum())
        report["seam"][f"maxChannelDelta{edge}"] = int(seam.max())

    # The seam in the pose: frame 30 (the next loop's first) and the whole next loop against this one.
    next_loop = document["nextLoop"]
    report["seam"]["poseFrame30VsFrame0Px3x"] = pose_difference(seam_pose, poses[0], scale3)
    report["seam"]["poseNextLoopVsLoopPx3x"] = max(pose_difference(a, b, scale3) for a, b in zip(next_loop[:FRAMES], poses))
    steps = joint_steps(document["joints"], scale3)
    report["seam"]["jointStepPx3x"] = {"seam29to30": steps[-1], "median": float(np.median(steps)), "max": max(steps),
                                       "min": min(steps)}

    # Foot contact against the drawn line at 3x, this loop and (optionally) Home's own walk at the same phases.
    rows = contact(poses, 3, slope, args.u, args.u_projected)
    stance = [min(r.values()) for r in rows]          # the lower shoe in each frame
    report["contact"]["loop"] = {"lowerShoeAboveLinePx3x": [round(v, 2) for v in stance],
                                 "min": min(stance), "max": max(stance)}
    if args.home:
        home = json.loads(args.home.read_text())
        cycle = home["cycleSeconds"]
        # Home's frames at the same gait phases as the loop's 30 (nearest 30 fps frame of Home's first cycle).
        picks = [round(i / FRAMES * cycle * 30) for i in range(FRAMES)]
        home_rows = contact([home["frames"][p] for p in picks], 3, slope, args.u, args.u_projected)
        home_stance = [min(r.values()) for r in home_rows]
        report["contact"]["home"] = {"cycleSeconds": cycle, "lowerShoeAboveLinePx3x": [round(v, 2) for v in home_stance],
                                     "min": min(home_stance), "max": max(home_stance)}
    if args.fine:
        fine = json.loads(args.fine.read_text())
        rate = round(fine["fps"])
        fine_rows = contact(fine["frames"][:rate], 3, slope, args.u, args.u_projected)
        lower = [min(r.values()) for r in fine_rows]
        report["contact"][f"loopAt{rate}Hz"] = {"min": min(lower), "max": max(lower),
                                                "samplesMoreThan2_4PxBelow": sum(1 for v in lower if v < -2.4)}
    if args.overlay:
        report["overlay"] = overlay(poses, slope, args.u, args.u_projected, args.overlay)
    (args.out / "measurements.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({k: report[k] for k in ("seam", )}, indent=2))
    print("contact (lower shoe above the line, px at 3x): loop", round(report["contact"]["loop"]["min"], 2), "to",
          round(report["contact"]["loop"]["max"], 2), *(["; Home", round(report["contact"]["home"]["min"], 2), "to",
                                                          round(report["contact"]["home"]["max"], 2)] if args.home else []))
    return 0


if __name__ == "__main__":
    sys.exit(main())
