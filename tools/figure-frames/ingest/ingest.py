#!/usr/bin/env python3
"""A generated video (or a folder of stills) of one clip of the figure's action becomes clean, registered frames.

    python3 -I tools/figure-frames/ingest/ingest.py --kit KIT_DIR --clip down|rest|up --out OUT_DIR \\
        (--video GEN.mp4 | --stills DIR) [--background white|blue|green] [--key R,G,B] [--fps 12] [--start 0] [--offset 0] \\
        [--scale-from OTHER/clip.json] [--feather 0.5] [--grow 0] [--stand-in]

Steps (it never invents or repaints a pixel: it only cuts, scales by one factor for the whole clip, and moves):

1. Sample: frame k is the source frame shown at k / fps seconds after `--start` (a still folder is taken in name order,
   one still per frame).
2. Matte every frame (matte.py): alpha from the plain background, the shadow, a ground line and stray pieces cut away.
3. Register to the blocking kit's framing (kit.json: the canvas, the ground line's y, the hips' x, the scale):
   - scale, ONE factor for the clip: the standing height (the figure's top to its lowest point, measured the same way on
     the clip's standing frames and on the blocking's), or, when a clip has no standing frames (the rest), the seated
     height against the blocking's seated height at the same times; `--scale-from` takes the factor of another clip
     ingested from the same framing instead;
   - y: the lowest point (the soles, or the seat) of those frames onto the blocking's;
   - x: the middle of the lowest band (the feet while standing, the seat and feet while seated) onto the blocking's.
     The hips cannot be seen in a silhouette; the planted feet are the stable mark while standing, and a seated
     figure's feet move, so the rest is placed by its whole contact band.
   One translation for the clip, never per frame: a model's camera wobble stays visible (the rulers measure it).
4. Crop to one fixed cell for the whole action (the same for down, rest and up: the hips' x +- 0.5 standing heights, from
   1.15 standing heights above the ground line to 0.1 below), at the page's 2 px per point, where the standing figure is as
   tall as the app draws the child (196 pt).
5. Write `frames/NNNN.png` (RGBA, the cell), `atlas-N.png` (each frame trimmed to its own box, packed, with a label strip
   under the cells when the source is a stand-in), and `clip.json` (fps, frame count, cell, anchor = the ground point
   under the hips in the cell, the source file and its hash, every parameter used, what was assumed).
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402
import matte as matting  # noqa: E402

PAGE_PX_PER_PT = 2.0
FIGURE_PT = 196.0                 # the child's drawn height on the 402 x 874 pt Home screen (PlaceholderLayout fullScreen)
CELL = dict(left=0.5, right=0.5, above=1.15, below=0.1)   # standing heights round the ground point under the hips
STANDING_SHARE = 0.97             # a frame stands when its height is within 3 % of the clip's tallest
BAND = 0.06                       # the lowest band, as a share of the standing height
LABEL = "占位：还不是 AI 画的"
FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"


def measure(alpha: np.ndarray) -> dict | None:
    """Top, lowest point, height and the lowest band's middle x of a silhouette (alpha > 0.5)."""
    solid = alpha > 0.5
    ys = np.nonzero(solid.any(axis=1))[0]
    if not len(ys):
        return None
    top, bottom = float(ys[0]), float(ys[-1] + 1)
    return dict(top=top, bottom=bottom, height=bottom - top, solid=solid)


def band_x(m: dict, band_px: float) -> float:
    solid = m["solid"]
    y0 = int(max(0, math.floor(m["bottom"] - band_px)))
    _, xs = np.nonzero(solid[y0:int(m["bottom"])])
    return float(xs.mean()) if len(xs) else float("nan")


def sample_video(path: Path, fps: float, start: float, count: int | None):
    frames, info = fflib.read_video(path)
    out, times = [], []
    k = 0
    while True:
        t = start + k / fps
        i = int(math.floor(t * info["fps"] + 1e-6))
        if i >= len(frames) or (count is not None and k >= count):
            break
        out.append(frames[i])
        times.append(round(t, 4))
        k += 1
    return out, times, info


def sample_stills(folder: Path, fps: float):
    files = sorted(p for p in Path(folder).iterdir() if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp"))
    frames = [np.asarray(Image.open(p).convert("RGB")) for p in files]
    h, w = frames[0].shape[:2]
    return frames, [round(k / fps, 4) for k in range(len(frames))], dict(width=w, height=h, fps=fps, frames=len(frames),
                                                                         files=[p.name for p in files])


def resample(rgba: np.ndarray, S: float, T: tuple[float, float], size: tuple[int, int]) -> np.ndarray:
    """The cell of `size` whose pixel (x, y) shows source point ((x - Tx) / S, (y - Ty) / S): one scale, one move,
    premultiplied Lanczos (no dark or light fringe from resampling straight alpha)."""
    h, w = rgba.shape[:2]
    pad = int(math.ceil(max(size) / S)) + 8
    src = Image.fromarray(rgba, "RGBA").convert("RGBa")
    big = Image.new("RGBa", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    big.paste(src, (pad, pad))
    box = ((0 - T[0]) / S + pad, (0 - T[1]) / S + pad, (size[0] - T[0]) / S + pad, (size[1] - T[1]) / S + pad)
    cell = big.resize(size, Image.LANCZOS, box=box)
    return np.asarray(cell.convert("RGBA"))


def kit_to_out(kit: dict) -> float:
    """Output pixels per kit pixel: the kit's standing figure (BODY_UNITS PSD px at its scale) drawn 196 pt tall at 2 px/pt."""
    return FIGURE_PT * PAGE_PX_PER_PT / kit["body_px"]


def cell_in_kit(kit: dict) -> tuple[float, float, float, float]:
    H = kit["body_px"]
    return (kit["hip_x"] - CELL["left"] * H, kit["ground_y"] - CELL["above"] * H, kit["hip_x"] + CELL["right"] * H,
            kit["ground_y"] + CELL["below"] * H)


_BLOCKING: dict = {}


def blocking_cell(kit: dict, clip: str, i: int) -> np.ndarray | None:
    """The blocking's frame `i` of `clip` in the cell (RGBA float 0..1): the kit's frame cut to the cell and scaled to it
    first (Lanczos), then matted (white, no shadow; the kit's ground line is cut). Kept for the process."""
    key = (kit["dir"], clip, i)
    if key not in _BLOCKING:
        files = fflib.kit_frames(kit, clip)
        if not 0 <= i < len(files):
            _BLOCKING[key] = None
        else:
            k_out = kit_to_out(kit)
            x0, y0, x1, y1 = cell_in_kit(kit)
            size = (int(round((x1 - x0) * k_out)), int(round((y1 - y0) * k_out)))
            rgb = Image.open(files[i]).convert("RGB")
            # white beyond the kit's canvas
            pad = Image.new("RGB", (rgb.width + 2 * size[0], rgb.height + 2 * size[1]), (255, 255, 255))
            pad.paste(rgb, size)
            box = (x0 + size[0], y0 + size[1], x1 + size[0], y1 + size[1])
            small = np.asarray(pad.resize(size, Image.LANCZOS, box=box))
            a, _ = matting.matte(small, background="white", shadow=False)
            _BLOCKING[key] = a
    return _BLOCKING[key]


def blocking_measures(kit: dict, clip: str, indices, band_kit: float) -> dict:
    """measure() of the blocking's frames, in kit pixels (top, bottom, height) with the lowest band's middle x."""
    k_out = kit_to_out(kit)
    x0, y0, _, _ = cell_in_kit(kit)
    out = {}
    for i in indices:
        a = blocking_cell(kit, clip, i)
        if a is None:
            continue
        m = measure(a[..., 3])
        if m is None:
            continue
        out[i] = dict(top=m["top"] / k_out + y0, bottom=m["bottom"] / k_out + y0, height=m["height"] / k_out,
                      bandx=band_x(m, band_kit * k_out) / k_out + x0)
    return out


def pack(sizes, max_w=4096, pad=2):
    places, x, y, row = [], 0, 0, 0
    for w, h in sizes:
        if x + w > max_w:
            x, y, row = 0, y + row + pad, 0
        places.append((x, y))
        x += w + pad
        row = max(row, h)
    width = max((p[0] + s[0] for p, s in zip(places, sizes)), default=1)
    return places, (width, y + row)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--kit", type=Path, required=True)
    parser.add_argument("--clip", choices=fflib.CLIPS, required=True)
    parser.add_argument("--out", type=Path, required=True)
    src = parser.add_mutually_exclusive_group(required=True)
    src.add_argument("--video", type=Path)
    src.add_argument("--stills", type=Path)
    parser.add_argument("--background", choices=["white", "blue", "green"], default="white")
    parser.add_argument("--key", help="R,G,B of a blue or green key; default: each frame's border median")
    parser.add_argument("--fps", type=float, default=12.0)
    parser.add_argument("--start", type=float, default=0.0, help="seconds of the source skipped before frame 0")
    parser.add_argument("--frames", type=int, help="at most this many frames")
    parser.add_argument("--offset", type=float, default=0.0,
                        help="seconds the blocking is ahead of the clip (rulers.py reports the best offset)")
    parser.add_argument("--source-start", type=float,
                        help="the export's second the source's frame 0 shows (default: the stand-in's sidecar, else the "
                             "kit's start of the clip: a generation that follows the blocking video from its start)")
    parser.add_argument("--scale-from", type=Path, help="another clip.json of the same framing: use its scale")
    parser.add_argument("--feather", type=float, default=matting.DEFAULTS["feather"])
    parser.add_argument("--grow", type=float, default=matting.DEFAULTS["grow"])
    parser.add_argument("--stand-in", action="store_true", help="the source is a stand-in (labelled everywhere)")
    args = parser.parse_args()

    kit = fflib.load_kit(args.kit)
    if args.video:
        frames, times, info = sample_video(args.video, args.fps, args.start, args.frames)
        source = dict(kind="video", file=args.video.name, sha256=fflib.sha256(args.video), **info)
    else:
        frames, times, info = sample_stills(args.stills, args.fps)
        if args.frames:
            frames, times = frames[:args.frames], times[:args.frames]
        source = dict(kind="stills", folder=args.stills.name, **info)
    if not frames:
        sys.exit("ingest: no frames")
    stand_in = args.stand_in
    sidecar = (args.video.parent if args.video else args.stills.parent) / "standin.json"
    if sidecar.exists():
        stand_in = True

    # 2. matte
    mattes, reports = [], []
    for rgb in frames:
        a, report = matting.matte(rgb, background=args.background, feather=args.feather, grow=args.grow,
                                  key=tuple(int(v) for v in args.key.split(",")) if args.key else None)
        mattes.append(np.clip(np.round(a * 255), 0, 255).astype(np.uint8))
        reports.append(report)
    params = reports[0]["params"]

    # 3. register
    kit_start = kit["clips"].get(args.clip, {}).get("start", 0.0)
    source_start = args.source_start
    if source_start is None and sidecar.exists():
        side = json.loads(sidecar.read_text()).get("clips", {})
        key = next((k for k in side if args.video and side[k].get("file") == args.video.name), None)
        source_start = side[key].get("blockingStart") if key else None
    if source_start is None:
        source_start = kit_start
    source_start += args.start
    offset_frames = int(round((source_start + args.offset - kit_start) * kit["fps"]))
    block_index = [k + offset_frames for k in range(len(frames))]
    band_b = BAND * kit["body_px"]
    gm = [measure(m[..., 3].astype(np.float32) / 255) for m in mattes]
    bm = blocking_measures(kit, args.clip, block_index, band_b)
    heights = np.array([m["height"] if m else 0 for m in gm])
    tallest = heights.max()
    standing = [k for k, m in enumerate(gm) if m and m["height"] >= STANDING_SHARE * tallest]
    b_heights = np.array([m["height"] for m in bm.values() if m])
    b_tallest = b_heights.max() if len(b_heights) else 0
    b_standing = [i for i, m in bm.items() if m and m["height"] >= STANDING_SHARE * b_tallest]
    blocking_stands = b_tallest > 0.9 * kit["body_px"]
    assumed = []
    if args.scale_from:
        other = json.loads(args.scale_from.read_text())
        s = float(other["registration"]["scale"])
        mode = "scale from " + args.scale_from.parent.name
        assumed.append(f"the scale is {args.scale_from}'s: the same framing in the source")
        use, buse = list(range(len(gm))), [i for i in block_index if i in bm]
    elif len(standing) >= 3 and blocking_stands and len(b_standing) >= 3:
        mode = "standing"
        s = float(np.median([bm[i]["height"] for i in b_standing]) / np.median([gm[k]["height"] for k in standing]))
        use, buse = standing, b_standing
        assumed.append(f"{len(standing)} frames stand (within {round((1 - STANDING_SHARE) * 100)} % of the tallest); "
                       "their median height is the blocking's standing height")
    else:
        mode = "matched heights"
        pairs = [(gm[k]["height"], bm[block_index[k]]["height"]) for k in range(len(gm))
                 if gm[k] and block_index[k] in bm and bm[block_index[k]]]
        s = float(np.median([b / g for g, b in pairs]))
        use, buse = list(range(len(gm))), [i for i in block_index if i in bm]
        assumed.append("fewer than 3 standing frames (a seated clip, or a single still): the scale makes the median height "
                       "the blocking's at the same times, so a pose that is lower or taller than the blocking's is partly "
                       "scaled away and the rulers' height ratio says nothing; a standing still's height is its standing "
                       "height")
    band_g = band_b / s
    g_bottom = float(np.median([gm[k]["bottom"] for k in use]))
    b_bottom = float(np.median([bm[i]["bottom"] for i in buse]))
    g_x = float(np.nanmedian([band_x(gm[k], band_g) for k in use]))
    b_x = float(np.nanmedian([bm[i]["bandx"] for i in buse]))
    t = (b_x - g_x * s, b_bottom - g_bottom * s)          # source px -> kit px: kit = src * s + t
    assumed.append(f"the lowest point of those frames lies on the blocking's ({b_bottom:.1f} px in the kit; the kit's ground "
                   f"line is at {kit['ground_y']:.1f})")
    assumed.append("x: the middle of the lowest band (" + ("the planted feet" if mode == "standing" else "the feet, or seat and feet")
                   + ") onto the blocking's; one translation for the whole clip")

    # 4. crop to the fixed cell
    k_out = kit_to_out(kit)
    cx0, cy0, cx1, cy1 = cell_in_kit(kit)
    cell = (int(round((cx1 - cx0) * k_out)), int(round((cy1 - cy0) * k_out)))
    S = s * k_out
    T = ((t[0] - cx0) * k_out, (t[1] - cy0) * k_out)
    anchor = ((kit["hip_x"] - cx0) * k_out, (kit["ground_y"] - cy0) * k_out)
    out = Path(args.out)
    (out / "frames").mkdir(parents=True, exist_ok=True)
    for old in (out / "frames").glob("*.png"):
        old.unlink()
    for old in out.glob("atlas-*.png"):
        old.unlink()
    cells, boxes, clipped = [], [], []
    for k, m in enumerate(mattes):
        total = float(m[..., 3].sum()) / 255 * S * S
        c = resample(m, S, T, cell)
        fflib.save_png(Image.fromarray(c, "RGBA"), out / "frames" / f"{k:04d}.png")
        inside = float(c[..., 3].sum()) / 255
        clipped.append(round(max(0.0, 1 - inside / max(total, 1e-6)), 4))
        box = Image.fromarray(c[..., 3]).point(lambda v: 255 if v > 0 else 0).getbbox() or (0, 0, 1, 1)
        cells.append(Image.fromarray(c, "RGBA").crop(box))
        boxes.append(box)

    # 5. the atlas
    places, size = pack([c.size for c in cells])
    strip = 40 if stand_in else 0
    atlas = Image.new("RGBA", (max(size[0], 420), size[1] + strip), (0, 0, 0, 0))
    for c, p in zip(cells, places):
        atlas.paste(c, p)
    if stand_in:
        draw = ImageDraw.Draw(atlas)
        draw.rectangle((0, size[1] + 4, atlas.width, atlas.height), fill=(255, 236, 200, 255))
        draw.text((8, size[1] + 8), LABEL + "  (stand-in, not AI-made)", fill=(150, 40, 20, 255), font=ImageFont.truetype(FONT, 22))
    fflib.save_png(atlas, out / "atlas-0.png")

    clip = dict(
        format="longroad-figure-frames/1",
        standIn=stand_in,
        label=LABEL if stand_in else None,
        clip=args.clip,
        fps=args.fps,
        frameCount=len(cells),
        pxPerPoint=PAGE_PX_PER_PT,
        cell=list(cell),
        anchor=[round(v, 3) for v in anchor],
        anchorMeaning="the ground point under the hips (the kit's hipX on its ground line), in cell pixels; on Home it is "
                      "the figure's ground point, and the standing figure is 196 pt tall",
        blocking=dict(kit=str(Path(kit["dir"]).name), kitStandIn=kit["standIn"],
                      start=round(source_start, 4), kitStart=kit_start, offsetSeconds=args.offset,
                      firstBlockingFrame=offset_frames),
        source=source,
        sampling=dict(fps=args.fps, start=args.start, times=times),
        matte=dict(params=params, perFrame=[dict(shadow=r.get("shadowPixels"), groundLine=r.get("groundLinePixels"),
                                                 holes=r.get("holePixels"), removed=r.get("removedPieceCount"),
                                                 grain=r.get("grain"), tolerance=r.get("tolerance")) for r in reports]),
        registration=dict(mode=mode, scale=round(s, 6), translate=[round(v, 3) for v in t], kitToCell=round(k_out, 6),
                          cellInKit=[round(v, 3) for v in (cx0, cy0, cx1, cy1)], standingFrames=standing,
                          measured=dict(sourceLowest=round(g_bottom, 2), sourceBandX=round(g_x, 2),
                                        blockingLowest=round(b_bottom, 2), blockingBandX=round(b_x, 2),
                                        sourceTallest=round(float(tallest), 2)),
                          clippedShare=clipped, assumed=assumed),
        atlas=dict(sheets=["atlas-0.png"], frames=[[0, p[0], p[1], c.size[0], c.size[1], b[0], b[1]]
                                                   for c, p, b in zip(cells, places, boxes)],
                   frameMeaning="[sheet, x, y, w, h, left, top]: the frame's trimmed box in the sheet, and where it sits "
                                "in the cell"),
    )
    fflib.write_json(clip, out / "clip.json")
    worst = max(clipped)
    print(f"ingest {args.clip}: {len(cells)} frames, {mode} registration, scale {s:.4f}, cell {cell[0]} x {cell[1]} px, "
          f"most cut off by the cell {worst:.1%} -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
