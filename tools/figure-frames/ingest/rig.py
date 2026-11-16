#!/usr/bin/env python3
"""The rig's side of the drawn-frames comparison, drawn by the repository's own renderer from an app-probe export.

    tools/figure-rig/app-probe/run.sh export-home SIT.json walking:3,resting:12,walking:8 --slope flat --fps 30
    python3 -I tools/figure-frames/ingest/rig.py page SIT.json OUT_DIR       # the page's backdrop, rig and shadow atlases
    python3 -I tools/figure-frames/ingest/rig.py kit SIT.json KIT_DIR        # a STAND-IN blocking kit (until the kit
                                                                              # lane's tools/figure-frames/kit exists)

`page` writes, for docs/specs/ui-mocks/figure-frames/: `backdrop.jpg` (Home's full-screen picture at 402 x 874 pt, @2x,
10:30, clear, flat ground, without the figure and its shadow: render_scene_screen.ScreenPicture's backdrop), `rig-*.webp`
(the figure alone, every 30 fps frame of the action, each trimmed to its own box and packed into sheets), `shadow-*.webp`
(the pool under the figure per frame, white where there is none, to be multiplied) and `rig.json` (where every cell sits
on the screen, in points, and the action's spans).

`kit` writes the blocking in the kit's contract (kit.json, timing.json, frames-12/down|rest|up/NNNN.png: the figure alone
on white with a thin grey ground line, 1536 x 1536) with `"standIn": true`, so that ingest and rulers can run before the
kit lane delivers.

The action is read from the export: it starts where the figure stops walking (the stand beat) and ends where it walks
again; `down` runs to the start of `sit_ground_idle`, `rest` to the start of `sit_ground_up`, `up` to the end.
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402

sys.path.insert(0, str(fflib.ART))
import figure_parts  # noqa: E402
import render_picture as rp  # noqa: E402
import render_scene_screen as rss  # noqa: E402
import scene_picture as sp  # noqa: E402

PAGE_SCALE = 2.0            # page pixels per point (the drawn frames are ingested at the same scale)
SHADOW_SCALE = 1.0          # the shadow is soft; one pixel per point is plenty
SHEET_MAX = 4096            # atlas sheets stay within 4096 px a side (mobile Safari's comfortable image size)
WEBP_QUALITY = 90
KIT_CANVAS = 1536
KIT_GROUND_Y = 1290.0
KIT_HIP_X = 768.0
KIT_PX_PER_PSD = 0.8
GROUND_GREY = (170, 170, 170)


# -- the action in the export ---------------------------------------------------------------------------------------------

def load_export(path: Path) -> dict:
    doc = json.loads(Path(path).read_text())
    figure_parts.use_body(doc.get("body"))
    fps = float(doc.get("fps", 30))
    frames = doc["frames"]
    start = next(i for i, f in enumerate(frames) if f.get("plays") == "clips")
    end = next(i for i in range(start, len(frames)) if frames[i].get("plays") != "clips")
    first = lambda name: next(i for i in range(start, end) if name in (frames[i].get("clips") or []))  # noqa: E731
    idle, up = first("sit_ground_idle"), first("sit_ground_up")
    spans = dict(down=(start / fps, idle / fps), rest=(idle / fps, up / fps), up=(up / fps, end / fps))
    return dict(path=str(path), doc=doc, fps=fps, frames=frames, start=start, end=end, spans=spans,
                state=doc.get("state", ""), picks=doc.get("picks", []))


def phases(export: dict, t0: float) -> list:
    """Where the action changes phase, seconds after its start: stand (the beat), down, rest, up, stand (the beat after)."""
    out, last = [], None
    for i in range(export["start"], export["end"]):
        clips = export["frames"][i].get("clips") or []
        key = ("down" if "sit_ground_down" in clips else "up" if "sit_ground_up" in clips
               else "rest" if "sit_ground_idle" in clips else "stand")
        if key != last:
            out.append([round(i / export["fps"] - t0, 4), key])
            last = key
    return out


def pose_at(export: dict, seconds: float):
    i = min(len(export["frames"]) - 1, max(0, round(seconds * export["fps"])))
    return export["frames"][i]["pose"]


def screen_picture() -> rss.ScreenPicture:
    return rss.ScreenPicture(fflib.SCREEN, fflib.SLOPE, fflib.SCREEN_U, "clear", rp.minute_of("10:30"), "reference")


def draw_figure(pose, size, origin, px_per_psd: float, reach_px: float) -> Image.Image:
    sheet = Image.new("RGBA", size, (0, 0, 0, 0))
    figure_parts.draw_pose(sheet, pose, origin, px_per_psd, reach_px)
    return sheet


# -- the page's rig side --------------------------------------------------------------------------------------------------

def pack(cells, max_w=SHEET_MAX, max_h=SHEET_MAX, pad=2):
    """Shelf-packs (w, h) cells into sheets: returns [(sheet, x, y)] per cell and the sheets' sizes."""
    places, sheets = [], []
    sheet, x, y, row = 0, 0, 0, 0
    used_w = 0
    for w, h in cells:
        if x + w > max_w:
            x, y, row = 0, y + row + pad, 0
        if y + h > max_h:
            sheets.append((used_w, y + row if row else y))
            sheet, x, y, row, used_w = sheet + 1, 0, 0, 0, 0
        places.append((sheet, x, y))
        x += w + pad
        row = max(row, h)
        used_w = max(used_w, x)
    sheets.append((used_w, y + row))
    return places, sheets


def save_webp(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="WEBP", quality=WEBP_QUALITY, alpha_quality=100, method=6, exact=False)


def command_page(args) -> int:
    export = load_export(args.poses)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    picture = screen_picture()
    layout = picture.layout
    # the backdrop, @3x as the app's renderer draws it, then @2x for the page
    backdrop = picture.backdrop().convert("RGB")
    size2 = (round(fflib.SCREEN[0] * PAGE_SCALE), round(fflib.SCREEN[1] * PAGE_SCALE))
    backdrop.resize(size2, Image.LANCZOS).save(out / "backdrop.jpg", quality=90, optimize=True)
    origin_pt = layout.ground_point(fflib.SCREEN_U)
    figure_height_pt = layout.figure_height
    px_per_psd = figure_height_pt * PAGE_SCALE / rp.BODY_UNITS
    # a work canvas round the origin, large enough for any pose of the action
    half_w, above, below = 0.8 * figure_height_pt, 1.15 * figure_height_pt, 0.2 * figure_height_pt
    work = (round(2 * half_w * PAGE_SCALE), round((above + below) * PAGE_SCALE))
    work_origin = (half_w * PAGE_SCALE, above * PAGE_SCALE)
    times, figs, boxes = [], [], []
    shadows, sboxes = [], []
    swork = (round(2 * half_w * SHADOW_SCALE), round(0.5 * figure_height_pt * SHADOW_SCALE))
    sorigin = (half_w * SHADOW_SCALE, 0.25 * figure_height_pt * SHADOW_SCALE)
    for i in range(export["start"], export["end"]):
        frame = export["frames"][i]
        pose = frame["pose"]
        fig = picture.figure_light(draw_figure(pose, work, work_origin, px_per_psd, rp.REACH_PT * PAGE_SCALE))
        box = fig.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
        figs.append(fig.crop(box))
        boxes.append(box)
        times.append(round(i / export["fps"], 4))
        # the pool: the sprite multiplied onto white, clipped to the ground (y >= the ground line)
        pool = picture.shadow(pose)
        unit = figure_height_pt * SHADOW_SCALE / rp.BODY_UNITS
        center = (sorigin[0] + pool["center"] * unit, sorigin[1])
        white = Image.new("RGBA", swork, (255, 255, 255, 255))
        ground = [(0, sorigin[1]), (swork[0], sorigin[1]), (swork[0], swork[1]), (0, swork[1])]
        shaded = rp.multiply_sprite(white, rp.art("shadow"), center, pool["length"] * unit, pool["depth"] * unit,
                                    0.0, sp.shadow_opacity(pool), ground).convert("RGB")
        a = 255 - np.asarray(shaded, np.int16).min(axis=2)
        ys, xs = np.nonzero(a > 0)
        sbox = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1) if len(xs) else (0, 0, 1, 1)
        shadows.append(shaded.crop(sbox))
        sboxes.append(sbox)
    rig = dict(
        note="The rig's own frames of the action (Release's figure, app-probe export-home), drawn by "
             "tools/watercolor-art/figure_parts.draw_pose at 2 px per point; the pool under the feet per frame "
             "(multiply). Positions are in points of the 402 x 874 pt screen.",
        source=dict(export=Path(export["path"]).name, state=export["state"], clips=export["picks"]),
        screen=list(fflib.SCREEN), scale=PAGE_SCALE, shadowScale=SHADOW_SCALE, fps=export["fps"],
        origin=[round(v, 3) for v in origin_pt], figureHeight=figure_height_pt, groundY=round(origin_pt[1], 3),
        actionStart=times[0], duration=round((export["end"] - export["start"]) / export["fps"], 4),
        spans={k: [round(v[0] - times[0], 4), round(v[1] - times[0], 4)] for k, v in export["spans"].items()},
        phases=phases(export, times[0]), sheets=[], shadowSheets=[], frames=[])
    for cells, scale, prefix, key in ((figs, PAGE_SCALE, "rig", "sheets"),
                                      (shadows, SHADOW_SCALE, "shadow", "shadowSheets")):
        places, sizes = pack([c.size for c in cells])
        mode = "RGBA" if prefix == "rig" else "RGB"
        fill = (0, 0, 0, 0) if prefix == "rig" else (255, 255, 255)
        sheets = [Image.new(mode, (max(1, w), max(1, h)), fill) for w, h in sizes]
        for cell, (s, x, y) in zip(cells, places):
            sheets[s].paste(cell, (x, y))
        for s, image in enumerate(sheets):
            name = f"{prefix}-{s}.webp"
            save_webp(image, out / name)
            rig[key].append(name)
        for n, (s, x, y) in enumerate(places):
            if prefix == "rig":
                rig["frames"].append(dict(t=times[n]))
            box = boxes[n] if prefix == "rig" else sboxes[n]
            ox, oy = (work_origin if prefix == "rig" else sorigin)
            rig["frames"][n][prefix] = [s, x, y, cells[n].size[0], cells[n].size[1],
                                        round(origin_pt[0] + (box[0] - ox) / scale, 3),
                                        round(origin_pt[1] + (box[1] - oy) / scale, 3)]
    fflib.write_json(rig, out / "rig.json")
    total = sum(c.size[0] * c.size[1] for c in figs)
    print(f"rig page: {len(figs)} frames, {len(rig['sheets'])} rig sheets ({total / 1e6:.1f} M px), "
          f"{len(rig['shadowSheets'])} shadow sheets -> {out}")
    return 0


# -- a stand-in blocking kit ----------------------------------------------------------------------------------------------

def command_kit(args) -> int:
    export = load_export(args.poses)
    out = Path(args.out)
    picture = screen_picture()
    size = (KIT_CANVAS, KIT_CANVAS)
    origin = (KIT_HIP_X, KIT_GROUND_Y)
    timing = dict(fps=12, clips={})
    for clip, (t0, t1) in export["spans"].items():
        if clip not in args.clips.split(","):
            continue
        n = int(math.floor(min(t1 - t0, args.seconds or 1e9) * 12 + 1e-6))
        folder = out / "frames-12" / clip
        for k in range(n):
            pose = pose_at(export, t0 + k / 12)
            fig = picture.figure_light(draw_figure(pose, size, origin, KIT_PX_PER_PSD, rp.REACH_PT * KIT_PX_PER_PSD
                                                   * rp.BODY_UNITS / picture.layout.figure_height))
            page = Image.new("RGBA", size, (255, 255, 255, 255))
            ImageDraw.Draw(page).line([(0, KIT_GROUND_Y + 1), (KIT_CANVAS, KIT_GROUND_Y + 1)], fill=GROUND_GREY + (255,),
                                      width=2)
            page.alpha_composite(fig)
            fflib.save_png(page.convert("RGB"), folder / f"{k:04d}.png")
        timing["clips"][clip] = dict(start=round(t0, 4), end=round(t1, 4), frames=n)
    standing = rp.BODY_UNITS * KIT_PX_PER_PSD
    kit = dict(standIn=True,
               note="STAND-IN blocking written by tools/figure-frames/ingest/rig.py kit until the kit lane's "
                    "tools/figure-frames/kit delivers; same contract.",
               canvas=[KIT_CANVAS, KIT_CANVAS], background="white", groundY=KIT_GROUND_Y, hipX=KIT_HIP_X,
               scale=KIT_PX_PER_PSD, scaleUnit="pixels per PSD pixel of the figure", standingHeightPx=round(standing, 2),
               fps=12, source=Path(export["path"]).name, state=export["state"])
    fflib.write_json(kit, out / "kit.json")
    fflib.write_json(timing, out / "timing.json")
    print(f"stand-in kit: {', '.join(f'{c} {v['frames']}' for c, v in timing['clips'].items())} frames -> {out}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    for name in ("page", "kit"):
        p = sub.add_parser(name)
        p.add_argument("poses", type=Path)
        p.add_argument("out", type=Path)
        if name == "kit":
            p.add_argument("--clips", default="down,rest,up")
            p.add_argument("--seconds", type=float, help="at most this long a clip (the self-test's short kit)")
    args = parser.parse_args()
    return command_page(args) if args.command == "page" else command_kit(args)


if __name__ == "__main__":
    sys.exit(main())
