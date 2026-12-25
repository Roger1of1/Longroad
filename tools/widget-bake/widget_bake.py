#!/usr/bin/env python3
"""The widget bake (docs/plans/2026-11-02-widget-animation-plan.md, step 2; docs/research/2026-11-04-widget-bake.md): the
production figure's poses (tools/widget-bake/probe, the app's own FigureRig, RigPoseSource mapping and action stage), drawn
with the illustrator's painted parts as WatercolorFigure draws them (tools/watercolor-art/figure_parts.draw_pose), packed into
timer-font banks with the MVP's font tools (examples/widget-animation-mvp/Tools/font_builder.py), checked, and described in a
manifest. Run by bake.sh beside it; the subcommands:

  jobs CATALOG OUT.json                 the probe's jobs for the catalog
  bake CATALOG --poses DIR --out DIR    render, pack, check; writes DIR/manifest.json and DIR/report.json; exit 1 on a breach
       [--fonts-only] [--processes N]   (--fonts-only: render and pack only, for the reproducibility run)
  compare RUN1 RUN2                     every font of RUN2 byte-identical to RUN1's; exit 1 otherwise
  install RUN --mvp DIR [--docs DIR]    the catalog's representative banks into the MVP (MVP font names, use_bank.sh), the
                                        manifest and report beside them, previews into DIR

Plan A: the figure alone, transparent (RGBA PNG in OT-SVG), on a square tile round the box it sweeps, for the exclusive lane
scheme (one lane open at a time): a one-second walk loop per slope tier and body key, and one-shot bursts (the wave). Plan B:
the MVP's opaque stack, the figure on the systemSmall picture (clear sky), JPEG at 255-340 px. Needs Pillow, numpy and
fontTools (build-time tools in a scratch virtual environment; never app dependencies). Deterministic for a given Pillow, zlib,
libjpeg and fontTools with SOURCE_DATE_EPOCH set (bake.sh sets it).
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
import math
import multiprocessing
import os
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MVP = ROOT / "examples" / "widget-animation-mvp"
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(ROOT / "tools" / "watercolor-art"))
sys.path.insert(0, str(MVP / "Tools"))
sys.path.insert(0, str(MVP / "Tools" / "watercolor"))
import figure_parts  # noqa: E402
import lanes  # noqa: E402
import bake_watercolor_walk as proto  # noqa: E402  (the 2 November prototype: the systemSmall backdrop, JPEG glyphs)
from font_builder import BASE_GLYPHS, build_font, ligature_feature  # noqa: E402

FORMAT = "longroad-widget-bake-manifest"
VERSION = 1
BLINK_FONT = "LongroadBlink-Regular"
MVP_TILE_PREFIX = "LRFigure"        # the MVP's Figure Overlay (test) fonts
MVP_STACK_PREFIX = "Longroad2DRun"  # the MVP's Running Person fonts
SHOES = ("shoe_near", "shoe_far")
# The render canvas round the figure's ground point (pt): room for a raised hand above the head and a stride either side.
CANVAS_PT = (120, 120)
ORIGIN_PT = (60, 100)


# MARK: - The catalog

def load(path: Path) -> dict:
    return json.loads(Path(path).read_text())


def bodies(catalog: dict, spec) -> list[dict]:
    rows = catalog["bodies"]
    return rows if spec == "all" else [b for b in rows if b["key"] in spec]


def slope_of(catalog: dict, tier: str) -> int:
    return int(catalog["statusTiers"][tier]["slopeDegrees"])


def walk_job(tier: str, body: dict) -> str:
    return f"walk-{tier}-{body['key']}"


def plan_banks(catalog: dict) -> list[dict]:
    """Every bank of the catalog, in a fixed order: plan A walks and bursts per scale, then plan B stacks per edge."""
    banks = []
    a = catalog["planA"]
    for tier in a["walk"]["statusTiers"]:
        for body in bodies(catalog, a["walk"]["bodies"]):
            for k in a["scales"]:
                banks.append(dict(id=f"tile-walk-s{slope_of(catalog, tier):02d}-{body['key']}-{k}x", plan="A",
                                  scheme="exclusive-loop", kind="walk", job=walk_job(tier, body), statusTier=tier, body=body,
                                  scale=k, loopSeconds=a["walk"]["loopSeconds"]))
    for burst in a.get("bursts", []):
        for tier in burst["statusTiers"]:
            for body in bodies(catalog, burst["bodies"]):
                for k in burst.get("scales", a["scales"]):
                    banks.append(dict(id=f"tile-{burst['name']}-s{slope_of(catalog, tier):02d}-{body['key']}-{k}x", plan="A",
                                      scheme="exclusive-oneshot", kind="burst", burst=burst["name"], clip=burst["clip"],
                                      seconds=burst["seconds"], job=f"{burst['name']}-{tier}-{body['key']}", statusTier=tier,
                                      body=body, scale=k))
    b = catalog.get("planB")
    if b:
        for tier in b["walk"]["statusTiers"]:
            for body in bodies(catalog, b["walk"]["bodies"]):
                for edge in b["edges"]:
                    banks.append(dict(id=f"stack-walk-s{slope_of(catalog, tier):02d}-{body['key']}-{edge}", plan="B",
                                      scheme="stack-loop", kind="walk", job=walk_job(tier, body), statusTier=tier, body=body,
                                      edge=edge, quality=b["quality"], sky=b["sky"], scale=3,
                                      loopSeconds=b["walk"]["loopSeconds"]))
    ids = [bank["id"] for bank in banks]
    assert len(ids) == len(set(ids)), "duplicate bank ids"
    return banks


def plan_jobs(catalog: dict) -> list[dict]:
    """The probe's jobs: one per walk (slope tier and body) and per burst, whatever banks share it."""
    jobs: dict[str, dict] = {}
    for bank in plan_banks(catalog):
        if bank["job"] in jobs:
            continue
        job = dict(id=bank["job"], kind=bank["kind"], statusTier=bank["statusTier"], bodyTier=bank["body"]["bodyTier"],
                   cane=bank["body"]["cane"], fps=catalog["fps"], tolerance=catalog["stripTolerance"])
        if bank["kind"] == "walk":
            job.update(loopSeconds=bank["loopSeconds"], warmUpLoops=catalog["warmUpLoops"])
        else:
            job.update(clip=bank["clip"], seconds=bank["seconds"])
        jobs[job["id"]] = job
    return list(jobs.values())


# MARK: - Geometry

def figure_height_pt(catalog: dict) -> float:
    w = catalog["widget"]
    return min(w["referencePt"]) * w["metrics"]["systemSmall"]["figureSize"] * w["figureHeightShare"]


def px_per_psd(catalog: dict, k: float) -> float:
    return figure_height_pt(catalog) * k / figure_parts.TABLE["figureHeight"]


def ground_line(catalog: dict, family: str, slope: float):
    """PlaceholderLayout with zero insets: the road's two ends on the ground line (pt) and the canvas size (pt)."""
    w, h = catalog["widget"]["families"][family]
    m = catalog["widget"]["metrics"][family]
    short = min(w, h)
    box = short * m["figureSize"]
    start_x = max(w * m["slopeStartX"], box / 2)
    end_x = min(w * m["slopeEndX"], w - box / 2)
    base = h * m["baselineY"]
    tangent = math.tan(math.radians(slope))
    rise = max(base - h * m["topMarginY"] - box, 0)
    span = min(end_x - start_x, rise / tangent) if tangent > 1e-9 else end_x - start_x
    return (start_x, base), (start_x + span, base - span * tangent), (w, h)


# MARK: - Drawing

def draw(pose, k: float, catalog: dict, parts=None) -> Image.Image:
    """One pose on a clear canvas at k px per pt, its ground point at ORIGIN_PT (whole pixels)."""
    sheet = Image.new("RGBA", (round(CANVAS_PT[0] * k), round(CANVAS_PT[1] * k)), (0, 0, 0, 0))
    if parts is not None:
        pose = [p for p in pose if p["part"] in parts]
    figure_parts.draw_pose(sheet, pose, origin(k), px_per_psd(catalog, k), catalog["widget"]["seamOverlapPt"] * k)
    return sheet


def origin(k: float):
    return (round(ORIGIN_PT[0] * k), round(ORIGIN_PT[1] * k))


def alpha_box(image: Image.Image):
    return image.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()


def png(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="PNG", optimize=True)
    return buffer.getvalue()


def svg_document(data: bytes, mime: str, glyph_id: int) -> str:
    """The MVP's OT-SVG picture glyph (font_builder.svg_document) around an already encoded picture."""
    em = 500
    return ('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="%d" height="%d" '
            'id="glyph%d"><g transform="translate(0 -%d)"><image x="0" y="0" width="%d" height="%d" '
            'xlink:href="data:%s;base64,%s"/></g></svg>') % (em, em, glyph_id, em, em, em, mime,
                                                             base64.b64encode(data).decode("ascii"))


def pack(pictures: list[list[bytes]], glyph_for_seconds, prefix: str, mime: str, out: Path) -> list[dict]:
    """One font per entry of `pictures` (its picture glyphs p0, p1, ...), named <prefix><index>-Regular; the `liga` rule maps
    seconds value s to glyph `glyph_for_seconds(font, s)`."""
    out.mkdir(parents=True, exist_ok=True)
    fonts = []
    for f, glyphs in enumerate(pictures):
        names = [f"p{n}" for n in range(len(glyphs))]
        documents = [(name, svg_document(data, mime, len(BASE_GLYPHS) + n)) for n, (name, data) in enumerate(zip(names, glyphs))]
        family = f"{prefix}{f}"
        path = out / f"{family}-Regular.ttf"
        size = build_font(family, names, {}, ligature_feature(lambda s, f=f: f"p{glyph_for_seconds(f, s)}"), documents, path)
        fonts.append({"file": path.name, "postScriptName": f"{family}-Regular", "bytes": size,
                      "sha256": hashlib.sha256(path.read_bytes()).hexdigest()})
    return fonts


# MARK: - Rendering a job

def render_job(job: dict, poses: dict, scales, catalog: dict) -> dict:
    """The job's frames at each scale: {k: [RGBA canvas]} (the walk's 31 frames, frame 30 being the next loop's first; a
    burst's frames), and the shoes alone at 3x for the contact check."""
    frames = {k: [draw(p, k, catalog) for p in poses["frames"]] for k in scales}
    shoes = {s: [draw(p, 3, catalog, parts={s}) for p in poses["frames"]] for s in SHOES}
    return {"frames": frames, "shoes": shoes}


def tile_of(frames: list[Image.Image], margin: int):
    """The square tile round the box the frames sweep (alpha > 0) plus `margin` + 1 px: (left, top, edge), and the swept box."""
    boxes = [alpha_box(f) for f in frames]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    pad = margin + 1
    x0, y0, x1, y1 = x0 - pad, y0 - pad, x1 + pad, y1 + pad
    edge = max(x1 - x0, y1 - y0)
    left = round((x0 + x1 - edge) / 2)
    top = round((y0 + y1 - edge) / 2)
    return (left, top, edge), (x0, y0, x1 - x0, y1 - y0)


# MARK: - Checks

def pose_difference(a, b, scale: float) -> float:
    return proto.pose_difference(a, b, scale)


def check_seam(bank: dict, poses: dict, tiles: list[Image.Image], catalog: dict) -> dict:
    """The walk: frame 30 (the next loop's first) against frame 0 in the pose and in the tile's pixels, the next loop against
    this one, and the step across the seam against the loop's median step. A burst: its hold settles (the last step)."""
    limits = catalog["checks"]
    scale3 = px_per_psd(catalog, 3)
    steps = proto.joint_steps(poses["joints"], scale3)
    if bank["kind"] == "walk":
        frames = poses["frames"]
        n = len(frames) - 1
        pose_seam = pose_difference(frames[n], frames[0], scale3)
        next_loop = max(pose_difference(a, b, scale3) for a, b in zip(poses["nextLoop"], frames[:n]))
        pixels = np.abs(np.asarray(tiles[n], np.int16) - np.asarray(tiles[0], np.int16)).max(axis=2)
        median = float(np.median(steps))
        # A pose 10^-5 px away can flip a pixel at an aliased strip edge: count the pixels that differ, not the largest delta.
        result = {"poseFrame30VsFrame0Px3x": round(pose_seam, 5), "poseNextLoopVsLoopPx3x": round(next_loop, 5),
                  "tilePixelsDiffering": int((pixels > limits["seamPixelMaxDelta"]).sum()), "tilePixelMaxDelta": int(pixels.max()),
                  "seamStepPx3x": round(steps[-1], 3), "medianStepPx3x": round(median, 3), "maxStepPx3x": round(max(steps), 3)}
        result["ok"] = (pose_seam <= limits["seamPosePx3x"] and next_loop <= limits["seamPosePx3x"]
                        and result["tilePixelsDiffering"] <= limits["seamPixelsDiffering"]
                        and steps[-1] <= limits["seamStepRatio"] * median)
    else:
        points = lambda j: [*j["hands"], *j["ankles"], *j["knees"], j["head"]]  # noqa: E731
        first, last = points(poses["joints"][0]), points(poses["joints"][-1])
        result = {"holdStepPx3x": round(steps[-1], 4), "maxStepPx3x": round(max(steps), 3),
                  "endVsStartJointsPx3x": round(max(math.hypot(a[0] - b[0], a[1] - b[1]) for a, b in zip(first, last)) * scale3, 3)}
        result["ok"] = steps[-1] <= limits["burstHoldStepPx3x"]
    return result


def check_feet(bank: dict, poses: dict, shoes: dict, catalog: dict) -> dict:
    """Contact: in every frame the lower shoe's lowest paint (alpha >= 128) against the ground line through the ground point,
    signed (pt; positive above the line's centre): within the pencil line's top edge (no gap) and at most `contactBeyondLinePt`
    below its bottom edge. A burst stands on both feet: both shoes. Slip: a planted foot in the ground's frame (figure space
    plus the distance walked, or the stage's ground distance) over the flat-foot part of each stance (walk) or the whole burst
    (both feet), px at 3x."""
    limits = catalog["checks"]
    slope = math.radians(slope_of(catalog, bank["statusTier"]))
    up = (-math.sin(slope), -math.cos(slope))
    ox, oy = origin(3)
    half = proto.still.PENCIL_WIDTH / 2
    lowest, highest = [], []           # per frame: the lower shoe's lowest paint; the higher one's (a burst stands on both)
    stray = {}                         # frame -> paint pixels torn off a shoe (not part of its body)
    for i in range(len(poses["frames"])):
        distances = []
        for s in SHOES:
            body, loose = shoe_body(np.asarray(shoes[s][i].getchannel("A")) >= 128)
            if loose:
                stray[i] = stray.get(i, 0) + loose
            ys, xs = np.nonzero(body)
            if len(xs) == 0:
                continue
            distances.append(float(((xs + 0.5 - ox) * up[0] + (ys + 0.5 - oy) * up[1]).min() / 3))
        lowest.append(min(distances))
        highest.append(min(distances) if bank["kind"] == "walk" else max(distances))
    tangent = math.tan(slope)
    scale3 = px_per_psd(catalog, 3)
    joints = poses["joints"]

    def world(j, leg):
        x, y = j["ankles"][leg]
        d = j["distance"]
        return (x + d, y - d * tangent)

    drift = 0.0
    if bank["kind"] == "walk":
        gait = poses["gait"]
        lo, hi = gait["beta"] * gait["rollIn"], gait["beta"] * gait["heelRise"]
        for leg in (0, 1):
            window = []
            for j in joints + [None]:
                phase = None if j is None else (j["phase"] - 0.5 * leg) % 1
                if j is not None and lo <= phase <= hi:
                    window.append(world(j, leg))
                elif window:
                    drift = max(drift, max(math.hypot(p[0] - window[0][0], p[1] - window[0][1]) for p in window) * scale3)
                    window = []
    else:
        for leg in (0, 1):
            first = world(joints[0], leg)
            drift = max(drift, max(math.hypot(world(j, leg)[0] - first[0], world(j, leg)[1] - first[1]) for j in joints) * scale3)
    result = {"shoePaintAboveLinePt": [round(min(lowest), 3), round(max(highest), 3)],
              "lineHalfWidthPt": half, "plantedSlipPx3x": round(drift, 4),
              "strayShoePixels": {"frames": sorted(stray), "pixels": sum(stray.values()),
                                  "note": "paint torn off a bending shoe by the strip drawing (the 2 November research's push-off "
                                          "artefact); reported, not a breach"}}
    result["ok"] = (max(highest) <= half and min(lowest) >= -(half + limits["contactBeyondLinePt"])
                    and drift <= limits["slipPx3x"])
    return result


def shoe_body(mask: np.ndarray):
    """The shoe's body (the largest 8-connected patch of a mask) and the count of the other pixels (specks torn off it)."""
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return mask, 0
    remaining = set(zip(ys.tolist(), xs.tolist()))
    best: list = []
    while remaining:
        seed = remaining.pop()
        patch, stack = [seed], [seed]
        while stack:
            y, x = stack.pop()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    q = (y + dy, x + dx)
                    if q in remaining:
                        remaining.remove(q)
                        patch.append(q)
                        stack.append(q)
        if len(patch) > len(best):
            best = patch
    body = np.zeros(mask.shape, bool)
    py, px = zip(*best)
    body[list(py), list(px)] = True
    return body, int(mask.sum() - body.sum())


def check_bounds(bank: dict, poses: dict, canvas_frames: list[Image.Image], tile, swept, k: float, catalog: dict) -> dict:
    """The figure never leaves its tile (clear margin on the tile's border in every frame; the render canvas never clipped it),
    and its swept box stays inside the widget's canvas with the ground point anywhere on the slope (u = 0 and u = 1), in every
    family the bank serves."""
    margin = catalog["checks"]["tileMarginPx"]
    left, top, edge = tile
    W, H = canvas_frames[0].size
    clipped = any(b[0] < 1 or b[1] < 1 or b[2] > W - 1 or b[3] > H - 1 for b in (alpha_box(f) for f in canvas_frames))
    border = 0
    for frame in canvas_frames:
        alpha = np.asarray(frame.getchannel("A"))[top:top + edge, left:left + edge]
        ring = np.ones(alpha.shape, bool)
        ring[margin:-margin, margin:-margin] = False
        border = max(border, int(alpha[ring].max()))
    ox, oy = origin(k)
    sx, sy, sw, sh = swept
    pad = margin + 1                   # the swept box was grown by this; the painted box is inside it
    box_pt = ((sx + pad - ox) / k, (sy + pad - oy) / k, (sx + sw - pad - ox) / k, (sy + sh - pad - oy) / k)
    still = alpha_box(draw(poses["still"], k, catalog))
    still_pt = ((still[0] - ox) / k, (still[1] - oy) / k, (still[2] - ox) / k, (still[3] - oy) / k)
    slope = slope_of(catalog, bank["statusTier"])
    ranges, outside, still_outside = {}, {}, {}
    for family in families(bank):
        g0, g1, (w, h) = ground_line(catalog, family, slope)

        def beyond(box, u):
            fx, fy = g0[0] + (g1[0] - g0[0]) * u, g0[1] + (g1[1] - g0[1]) * u
            return max(-(fx + box[0]), -(fy + box[1]), fx + box[2] - w, fy + box[3] - h)
        inside = [u / 1000 for u in range(1001) if beyond(box_pt, u / 1000) <= 0]
        ranges[family] = [inside[0], inside[-1]] if inside else None
        outside[family] = round(max(0.0, beyond(box_pt, 0), beyond(box_pt, 1)), 2)
        still_outside[family] = round(max(0.0, beyond(still_pt, 0), beyond(still_pt, 1)), 2)
    result = {"renderCanvasClipped": clipped, "tileBorderAlphaMax": border, "paintedBoxPt": [round(v, 2) for v in box_pt],
              "uRangeInsideWidget": ranges, "outsideWidgetAtEndsPt": outside, "stillOutsideWidgetAtEndsPt": still_outside}
    # The figure must stay in its tile; in the widget, the positions where its sweep stays inside are recorded (the adapter
    # shows the still elsewhere) and must exist.
    result["ok"] = not clipped and border == 0 and all(r is not None for r in ranges.values())
    return result


def families(bank: dict) -> list[str]:
    return ["systemSmall", "systemMedium"] if bank["plan"] == "A" else ["systemSmall"]


def check_halo(bank: dict, poses: dict, tiles: list[Image.Image], tile, k: float, catalog: dict) -> dict:
    """The tile laid over the widget's backdrop (light and dark sky) against the figure drawn straight onto that backdrop, as
    WatercolorFigure draws it: largest channel difference over every frame (a halo or fringe shows as a large one)."""
    left, top, edge = tile
    ox, oy = origin(k)
    slope = slope_of(catalog, bank["statusTier"])
    w = catalog["widget"]
    pad = round(4 * k)
    result = {}
    for dark in (False, True):
        backdrop, foot, _, _ = proto.widget_backdrop(k, slope, w["u"], w["uProjected"], dark=dark)
        ax, ay = round(foot[0] * k), round(foot[1] * k)
        x0, y0 = ax - ox + left - pad, ay - oy + top - pad
        region = backdrop.crop((x0, y0, x0 + edge + 2 * pad, y0 + edge + 2 * pad))
        worst = 0
        for pose, tile_image in zip(poses["frames"], tiles):
            laid = region.copy()
            laid.alpha_composite(tile_image, (pad, pad))
            direct = region.copy()
            figure_parts.draw_pose(direct, pose, (ox - left + pad, oy - top + pad), px_per_psd(catalog, k), w["seamOverlapPt"] * k)
            a = np.asarray(laid.convert("RGB"), np.int16)[pad:pad + edge, pad:pad + edge]
            b = np.asarray(direct.convert("RGB"), np.int16)[pad:pad + edge, pad:pad + edge]
            worst = max(worst, int(np.abs(a - b).max()))
        result["darkSkyMaxDelta" if dark else "lightSkyMaxDelta"] = worst
    result["ok"] = max(result.values()) <= catalog["checks"]["haloMaxDelta"]
    return result


# MARK: - A bank

def bake_job(task) -> list[dict]:
    """Renders one job and makes every bank that uses it (fonts, checks), in a worker process."""
    job, banks, catalog, poses_dir, out, fonts_only, mvp_ids = task
    poses = load(Path(poses_dir) / f"{job['id']}.poses.json")
    scales = sorted({b["scale"] for b in banks})
    rendered = render_job(job, poses, scales, catalog)
    results = []
    for bank in banks:
        try:
            results.append(make_bank(bank, poses, rendered, catalog, Path(out), fonts_only, bank["id"] in mvp_ids))
        except Exception as error:  # noqa: BLE001 - reported per bank, the bake fails on it
            results.append({"id": bank["id"], "error": f"{type(error).__name__}: {error}", "ok": False})
    return results


def make_bank(bank, poses, rendered, catalog, out: Path, fonts_only: bool, mvp: bool) -> dict:
    k = bank["scale"]
    canvas_frames = rendered["frames"][k]
    if bank["kind"] == "walk":
        played = canvas_frames[:-1]           # frame 30 is the next loop's first (the seam check's)
    else:
        played = canvas_frames
    tile, swept = tile_of(canvas_frames, catalog["checks"]["tileMarginPx"])
    left, top, edge = tile
    tiles = [f.crop((left, top, left + edge, top + edge)) for f in canvas_frames]
    entry = {"id": bank["id"], "plan": bank["plan"], "scheme": bank["scheme"], "kind": bank["kind"],
             "scene": scene_of(bank, catalog), "families": families(bank), "source": poses["state"],
             "frames": len(played), "fps": catalog["fps"]}
    folder = out / "banks" / bank["id"]
    if bank["plan"] == "A":
        entry["scale"] = k
        ox, oy = origin(k)
        entry["tile"] = {"edgePx": edge, "edgePt": round(edge / k, 4),
                         "topLeftFromGroundPointPt": [round((left - ox) / k, 4), round((top - oy) / k, 4)],
                         "sweptBoxPx": list(swept[2:]),
                         "sweptBoxFromGroundPointPt": [round((swept[0] - ox) / k, 4), round((swept[1] - oy) / k, 4)],
                         "note": "the square tile's top-left corner from the ground point at u (pt at the 170 pt reference; "
                                 "scale with the widget's short side / 170)"}
        pictures = [png(t) for t in tiles[:len(played)]]
        entry["pictureDigests"] = [lanes.picture_digest(p) for p in pictures]
        if bank["kind"] == "walk":
            entry["loopSeconds"] = bank["loopSeconds"]
            plan = [[p] for p in pictures]
            glyph = lambda f, s: 0  # noqa: E731
        else:
            last = len(played) - 1
            entry["burst"] = {"name": bank["burst"], "clip": bank["clip"], "seconds": bank["seconds"], "holdFrame": last,
                              "windows": lanes.burst_windows(last), "loopSecondsOfPlan": 2 * lanes.burst_windows(last),
                              "referenceDate": "burst start - 60 s",
                              "pauseAfterSeconds": round((last + 0.5) / catalog["fps"], 4),
                              "clipDuration": poses.get("clipDuration")}
            plan = [[pictures[f] for f in lanes.burst_frames_of_font(i, last)] for i in range(lanes.LANES)]
            glyph = lambda f, s, last=last: lanes.burst_glyph_for_seconds(f, last, s)  # noqa: E731
        prefix = font_prefix(bank)
        entry["fontPrefix"] = prefix
        entry["fonts"] = pack(plan, glyph, prefix, "image/png", folder / "Fonts")
        if mvp and bank["kind"] == "walk":
            pack(plan, glyph, MVP_TILE_PREFIX, "image/png", out / "mvp" / bank["id"] / "Fonts")
        entry["decoded"] = decoded_tile(entry, len(pictures))
    else:
        entry["edge"] = bank["edge"]
        entry["quality"] = bank["quality"]
        entry["loopSeconds"] = bank["loopSeconds"]
        slope = slope_of(catalog, bank["statusTier"])
        w = catalog["widget"]
        backdrop, foot, _, _ = proto.widget_backdrop(3, slope, w["u"], w["uProjected"], weather=bank["sky"])
        ax, ay = round(foot[0] * 3), round(foot[1] * 3)
        ox, oy = origin(3)
        pictures, frames_rgb = [], []
        for frame in canvas_frames:
            picture = backdrop.copy()
            picture.alpha_composite(frame.crop((ox - ax, oy - ay, ox - ax + picture.width, oy - ay + picture.height)))
            picture = picture.convert("RGB")
            if bank["edge"] != picture.width:
                picture = picture.resize((bank["edge"], bank["edge"]), Image.LANCZOS)
            frames_rgb.append(picture)
        pictures = [proto.jpeg_bytes(f, bank["quality"]) for f in frames_rgb[:len(played)]]
        entry["pictureDigests"] = [lanes.picture_digest(p) for p in pictures]
        prefix = font_prefix(bank)
        entry["fontPrefix"] = prefix
        entry["fonts"] = pack([[p] for p in pictures], lambda f, s: 0, prefix, "image/jpeg", folder / "Fonts")
        if mvp:
            pack([[p] for p in pictures], lambda f, s: 0, MVP_STACK_PREFIX, "image/jpeg", out / "mvp" / bank["id"] / "Fonts")
            Image.open(io.BytesIO(pictures[0])).convert("RGB").quantize(colors=256, method=Image.Quantize.MEDIANCUT).save(
                out / "mvp" / bank["id"] / "poster.png", optimize=True)
        e = bank["edge"]
        entry["decoded"] = {"perFrameBytes": e * e * 4, "allFramesBytes": e * e * 4 * len(pictures),
                            "model": "edge x edge x 4 bytes per frame, every frame decoded (unverified on a device)"}
        tiles = frames_rgb
    entry["fontBytes"] = sum(f["bytes"] for f in entry["fonts"])
    entry["framesDigest"] = hashlib.sha256("".join(entry["pictureDigests"]).encode()).hexdigest()[:16]
    entry["fontsDigest"] = hashlib.sha256("".join(f["sha256"] for f in entry["fonts"]).encode()).hexdigest()[:16]
    if mvp:
        write_mvp_edition(entry, bank, poses, tiles, catalog, out)
    if fonts_only:
        return entry
    checks = {}
    if bank["plan"] == "A":
        checks["seam"] = check_seam(bank, poses, tiles, catalog)
        checks["feet"] = check_feet(bank, poses, rendered["shoes"], catalog)
        checks["bounds"] = check_bounds(bank, poses, canvas_frames, tile, swept, k, catalog)
        entry["tile"]["uRangeInsideWidget"] = checks["bounds"]["uRangeInsideWidget"]
        checks["transparency"] = check_halo(bank, poses, tiles, tile, k, catalog)
    else:
        seam = np.abs(np.asarray(tiles[-1], np.int16) - np.asarray(tiles[0], np.int16)).max(axis=2)
        differing = int((seam > catalog["checks"]["seamPixelMaxDelta"]).sum())
        checks["seam"] = {"framePixelsDiffering": differing, "framePixelMaxDelta": int(seam.max()),
                          "ok": differing <= catalog["checks"]["seamPixelsDiffering"]}
    checks["fonts"] = check_fonts(entry, folder / "Fonts")
    checks["lanes"] = check_lanes(entry, folder / "Fonts")
    if bank["plan"] == "A":
        entry["continuity"] = continuity(bank, poses, canvas_frames, k, catalog)
    checks["budget"] = check_budget(entry, bank, catalog)
    entry["checks"] = checks
    entry["ok"] = all(c["ok"] for c in checks.values())
    return entry


def continuity(bank: dict, poses: dict, canvas_frames, k: float, catalog: dict) -> dict:
    """How far the bank's ends are from the still the widget draws today for the same scene (the walk's settled pose at
    phase 0; the standing posture's drawn pose): the overlap of the painted silhouettes (alpha >= 128; 1 = the same) and the
    shift of their centres (pt). Reported, not checked: a burst that starts or ends away from the still needs the entry
    transition (step 3)."""
    still = np.asarray(draw(poses["still"], k, catalog).getchannel("A")) >= 128

    def compare(frame):
        mask = np.asarray(frame.getchannel("A")) >= 128
        ys, xs = np.nonzero(mask)
        sy, sx = np.nonzero(still)
        return {"silhouetteOverlap": round(float((mask & still).sum() / (mask | still).sum()), 3),
                "centreShiftPt": round(math.hypot(xs.mean() - sx.mean(), ys.mean() - sy.mean()) / k, 2)}
    if bank["kind"] == "walk":
        return {"frame0VsStill": compare(canvas_frames[0])}
    return {"firstVsStill": compare(canvas_frames[0]), "holdVsStill": compare(canvas_frames[-1])}


def font_prefix(bank: dict) -> str:
    """Unique PostScript-safe family prefixes, so every bank can be registered beside the others."""
    body = bank["body"]["key"].upper()
    slope = slope_of_bank(bank)
    if bank["plan"] == "A":
        kind = "Walk" if bank["kind"] == "walk" else bank["burst"].capitalize()
        return f"LRT{kind}S{slope:02d}{body}X{bank['scale']}F"
    return f"LRS{bank['sky'].capitalize()}S{slope:02d}{body}E{bank['edge']}F"


def slope_of_bank(bank: dict) -> int:
    return int(bank["id"].split("-s")[1][:2])


def scene_of(bank: dict, catalog: dict) -> dict:
    tier = catalog["statusTiers"][bank["statusTier"]]
    scene = {"posture": "walking" if bank["kind"] == "walk" else "standing", "statusTier": bank["statusTier"],
             "slopeTier": tier["slopeTier"], "slopeDegrees": tier["slopeDegrees"], "spirit": tier["spirit"],
             "bodyTier": bank["body"]["bodyTier"], "cane": bank["body"]["cane"], "bodyKey": bank["body"]["key"]}
    if bank["plan"] == "B":
        scene["sky"] = bank["sky"]
    if bank["kind"] == "burst":
        scene["burst"] = bank["burst"]
    return scene


def decoded_tile(entry: dict, pictures: int) -> dict:
    edge = entry["tile"]["edgePx"]
    w, h = entry["tile"]["sweptBoxPx"]
    lanes_at_once = min(pictures, lanes.LANES)
    return {"perFrameSquareBytes": edge * edge * 4, "allFramesSquareBytes": edge * edge * 4 * pictures,
            "allFramesSweptBoxBytes": w * h * 4 * pictures, "lanesAtOnceSquareBytes": edge * edge * 4 * lanes_at_once,
            "model": "square tile x 4 bytes per picture glyph, every picture decoded (the conservative model; the swept box is "
                     "the image's own content; unverified on a device)"}


def check_fonts(entry: dict, folder: Path) -> dict:
    """Every font re-opened: its PostScript name, all 60 seconds pairs mapped, and every picture it draws one of the bank's."""
    known = set(entry["pictureDigests"])
    problems = []
    for font in entry["fonts"]:
        table = lanes.read_font(folder / font["file"])
        if table["postScriptName"] != font["postScriptName"]:
            problems.append(f"{font['file']}: PostScript name {table['postScriptName']}")
        if any(d not in known for d in table["seconds"]):
            problems.append(f"{font['file']}: a ligature draws a picture that is no frame of the bank")
    return {"fonts": len(entry["fonts"]), "problems": problems, "ok": not problems}


def check_lanes(entry: dict, folder: Path) -> dict:
    fonts = [lanes.read_font(folder / f["file"]) for f in entry["fonts"]]
    if entry["scheme"] == "exclusive-oneshot":
        return lanes.simulate("exclusive-oneshot", fonts, entry["pictureDigests"], last_frame=entry["burst"]["holdFrame"])
    # A loop also plays as a burst: three seconds from a whole second, then the frame-0 pose held.
    return lanes.simulate(entry["scheme"], fonts, entry["pictureDigests"], pause_frames=3 * entry["fps"], seconds=120)


def check_budget(entry: dict, bank: dict, catalog: dict) -> dict:
    """Font bytes against the bank kind's cap; decoded bytes on screen (the bank's every frame, plus for a tile the widget's
    backdrop as one picture at the bank's scale, in its largest family) against spec 11.6's 15 MB target."""
    limits = catalog["checks"]
    kind = f"{bank['kind']}-{'tile' if bank['plan'] == 'A' else 'stack'}"
    cap = limits["fontBytesPerBank"][kind]
    if bank["plan"] == "A":
        w, h = max((catalog["widget"]["families"][f] for f in families(bank)), key=lambda s: s[0] * s[1])
        backdrop = round(w * bank["scale"]) * round(h * bank["scale"]) * 4
        on_screen = entry["decoded"]["allFramesSquareBytes"] + backdrop
    else:
        backdrop = 0
        on_screen = entry["decoded"]["allFramesBytes"]
    result = {"fontBytes": entry["fontBytes"], "fontBytesCap": cap, "backdropBytes": backdrop, "onScreenBytes": on_screen,
              "onScreenCap": limits["onScreenBytes"]}
    result["ok"] = entry["fontBytes"] <= cap and on_screen <= limits["onScreenBytes"]
    return result


# MARK: - The MVP edition (use_bank.sh)

def write_mvp_edition(entry: dict, bank: dict, poses: dict, tiles, catalog: dict, out: Path) -> None:
    """A bank as the MVP plays it: the MVP's font names (packed beside the bank's), bank.json, and for a tile its backdrop
    (the systemSmall picture at the bank's slope, u 0.62, clear sky, 510 px) and the tile's place in it (overlay-tile.json's
    fields: fractions of the side and px at 3x)."""
    folder = out / "mvp" / bank["id"]
    folder.mkdir(parents=True, exist_ok=True)
    w = catalog["widget"]
    info = {"name": bank["id"], "scheme": "exclusive-tile" if bank["plan"] == "A" else "stack", "source": poses["state"],
            "scene": entry["scene"], "loopSeconds": entry.get("loopSeconds"), "framesPerLoop": entry["frames"],
            "fontBytesPerLoop": None, "manifest": "../widget-bake-manifest.json"}
    if bank["plan"] == "A":
        slope = slope_of(catalog, bank["statusTier"])
        backdrop, foot, _, _ = proto.widget_backdrop(3, slope, w["u"], w["uProjected"])
        backdrop.convert("RGB").save(folder / "OverlayBackdrop.jpg", quality=88, optimize=True)
        side = backdrop.width
        edge3 = entry["tile"]["edgePt"] * 3
        x3 = foot[0] * 3 + entry["tile"]["topLeftFromGroundPointPt"][0] * 3
        y3 = foot[1] * 3 + entry["tile"]["topLeftFromGroundPointPt"][1] * 3
        swept = entry["tile"]["sweptBoxFromGroundPointPt"]
        info["tile"] = {"x": x3 / side, "y": y3 / side, "edge": edge3 / side, "px3x": [round(x3), round(y3), round(edge3)],
                        "sweptBoxPx3x": [round(foot[0] * 3 + swept[0] * 3), round(foot[1] * 3 + swept[1] * 3)]
                        + [round(v * 3 / bank["scale"]) for v in entry["tile"]["sweptBoxPx"]]}
        info["fonts"] = f"{MVP_TILE_PREFIX}0-Regular ... {MVP_TILE_PREFIX}29-Regular (the Figure Overlay (test) widget's names)"
        info["fontBytesPerLoop"] = sum(f.stat().st_size for f in (folder / "Fonts").glob("*.ttf"))
        info["scale"] = bank["scale"]
    else:
        info["edge"] = bank["edge"]
        info["quality"] = bank["quality"]
        info["fonts"] = f"{MVP_STACK_PREFIX}0-Regular ... {MVP_STACK_PREFIX}29-Regular (Running Person's names)"
        info["fontBytesPerLoop"] = sum(f.stat().st_size for f in (folder / "Fonts").glob("*.ttf"))
        info["decodedBytesPerLoop"] = entry["decoded"]["allFramesBytes"]
    (folder / "bank.json").write_text(json.dumps(info, indent=2) + "\n")


# MARK: - Previews

def sheet(pictures, columns: int, cell: int, labels) -> Image.Image:
    rows = math.ceil(len(pictures) / columns)
    gap = 6
    out = Image.new("RGB", (columns * (cell + gap) + gap, rows * (cell + gap) + gap), (0xE6, 0xE1, 0xD6))
    draw = ImageDraw.Draw(out)
    font = ImageFont.load_default()
    for i, (picture, label) in enumerate(zip(pictures, labels)):
        x, y = gap + (i % columns) * (cell + gap), gap + (i // columns) * (cell + gap)
        out.paste(picture.resize((cell, cell), Image.LANCZOS), (x, y))
        draw.rectangle((x + 2, y + 2, x + 22, y + 13), fill=(255, 255, 255))
        draw.text((x + 4, y + 2), f"{label:02d}", fill=(0, 0, 0), font=font)
    return out


def previews(run: Path, ids, catalog: dict, docs: Path) -> list[Path]:
    """For each bank: the frames as its fonts hold them, laid on the widget's backdrop at the ground point (light sky), as a
    contact sheet (every frame of a walk, every third of a burst) and a 30 fps GIF of the systemSmall widget at 255 px."""
    manifest = load(run / "manifest.json")
    banks = {b["id"]: b for b in manifest["banks"]}
    written = []
    docs.mkdir(parents=True, exist_ok=True)
    w = catalog["widget"]
    for bank_id in ids:
        bank = banks[bank_id]
        folder = run / "banks" / (bank.get("fontsOf") or bank_id) / "Fonts"
        pictures = []
        for name in banks[bank.get("fontsOf") or bank_id]["fonts"]:
            pictures.extend(font_pictures(folder / f"{name}.ttf"))
        order = sorted(range(len(pictures)), key=lambda n: frame_index(bank, n))
        frames = [pictures[n] for n in order]
        k = bank["scale"]
        backdrop, foot, _, _ = proto.widget_backdrop(k, bank["scene"]["slopeDegrees"], w["u"], w["uProjected"])
        dx, dy = bank["tile"]["topLeftFromGroundPointPt"]
        at = (round(foot[0] * k + dx * k), round(foot[1] * k + dy * k))
        laid = []
        for tile in frames:
            picture = backdrop.copy()
            picture.alpha_composite(tile.convert("RGBA"), at)
            laid.append(picture.convert("RGB"))
        step = 1 if bank["kind"] == "walk" else 3
        crop = (max(at[0] - 10 * k, 0), max(at[1] - 4 * k, 0), at[0] + bank["tile"]["edgePx"] + 10 * k,
                at[1] + bank["tile"]["edgePx"] + 4 * k)
        cells = [p.crop(crop) for p in laid[::step]]
        path = docs / f"{bank_id}-sheet.jpg"
        sheet(cells, 10 if bank["kind"] == "walk" else 8, 96, list(range(0, len(laid), step))).save(path, quality=82, optimize=True)
        written.append(path)
        small = [p.resize((255, 255), Image.LANCZOS) for p in laid]
        if bank["kind"] == "burst":
            small = small + [small[-1]] * 15      # the hold
        path = docs / f"{bank_id}.gif"
        proto.gif(small, path, loops=1)
        written.append(path)
    return written


def frame_index(bank: dict, n: int) -> int:
    """The frame number of the n-th picture in font order."""
    if bank["kind"] == "walk":
        return n
    last = bank["burst"]["holdFrame"]
    order = [f for lane in range(lanes.LANES) for f in lanes.burst_frames_of_font(lane, last)]
    return order[n]


def font_pictures(path: Path) -> list[Image.Image]:
    from fontTools.ttLib import TTFont
    import re
    out = []
    for document, _, _ in TTFont(path)["SVG "].docList:
        if isinstance(document, bytes):
            document = document.decode("utf-8")
        out.append(Image.open(io.BytesIO(base64.b64decode(re.search(r"base64,([A-Za-z0-9+/=]+)", document).group(1)))).copy())
    return out


# MARK: - Commands

def inputs_digest(catalog_path: Path, poses_dir: Path) -> dict:
    """What the banks are made from: the catalog, the exported poses (the rig, the clips and the mapping as the branch has
    them), the painted parts and the watercolor art, and the tools."""
    def digest(paths):
        h = hashlib.sha256()
        for p in sorted(paths):
            h.update(p.name.encode())
            h.update(p.read_bytes())
        return h.hexdigest()[:16]
    resources = ROOT / "Sources" / "SceneRendering" / "Resources"
    tools = [HERE / "widget_bake.py", HERE / "lanes.py", MVP / "Tools" / "font_builder.py",
             MVP / "Tools" / "watercolor" / "bake_watercolor_walk.py", ROOT / "tools" / "watercolor-art" / "figure_parts.py",
             ROOT / "tools" / "watercolor-art" / "render_figure_still.py", ROOT / "tools" / "watercolor-art" / "figure-parts.json"]
    versions = {}
    for name in ("PIL", "numpy", "fontTools"):
        module = __import__(name)
        versions[name] = getattr(module, "__version__", getattr(module, "version", "?"))
    return {"catalog": digest([catalog_path]), "poses": digest(list(poses_dir.glob("*.poses.json"))),
            "parts": digest(list(resources.glob("figure-part-*.png"))), "art": digest(list(resources.glob("watercolor-*.png"))),
            "tools": digest(tools), "python": versions, "sourceDateEpoch": os.environ.get("SOURCE_DATE_EPOCH")}


def git_head() -> str:
    try:
        head = subprocess.check_output(["git", "-C", str(ROOT), "rev-parse", "--short=10", "HEAD"], text=True).strip()
        dirty = subprocess.run(["git", "-C", str(ROOT), "diff", "--quiet", "--", "Sources", "tools", "examples"]).returncode
        return head + ("+changes" if dirty else "")
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def dedupe(entries: list[dict], out: Path) -> None:
    """A bank whose pictures are another's (the cane key until the cane is painted) points at that bank's fonts."""
    first: dict[tuple, str] = {}
    for entry in entries:
        key = (entry["scheme"], entry.get("scale"), entry.get("edge"), entry["framesDigest"])
        if key in first:
            entry["fontsOf"] = first[key]
            entry["note"] = (f"the same pictures as {first[key]} (no painted part tells them apart yet): the catalog serves "
                             f"{first[key]}'s fonts for this key")
            shutil.rmtree(out / "banks" / entry["id"], ignore_errors=True)
            entry["fontBytesShipped"] = 0
        else:
            first[key] = entry["id"]
            entry["fontBytesShipped"] = entry["fontBytes"]


def cmd_jobs(args) -> int:
    jobs = plan_jobs(load(args.catalog))
    Path(args.out).write_text(json.dumps(jobs, indent=1) + "\n")
    print(f"widget-bake: {len(jobs)} probe jobs -> {args.out}")
    return 0


def cmd_bake(args) -> int:
    catalog = load(args.catalog)
    banks = plan_banks(catalog)
    if args.only:
        banks = [b for b in banks if any(b["id"].startswith(p) for p in args.only.split(","))]
    out = Path(args.out)
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    mvp_ids = set(catalog["install"]["banks"])
    by_job: dict[str, list] = {}
    for bank in banks:
        by_job.setdefault(bank["job"], []).append(bank)
    jobs = {j["id"]: j for j in plan_jobs(catalog)}
    tasks = [(jobs[name], group, catalog, str(args.poses), str(out), args.fonts_only, mvp_ids) for name, group in by_job.items()]
    processes = args.processes or os.cpu_count() or 1
    with multiprocessing.Pool(processes) as pool:
        results = [entry for group in pool.map(bake_job, tasks, chunksize=1) for entry in group]
    order = {b["id"]: n for n, b in enumerate(banks)}
    results.sort(key=lambda e: order[e["id"]])
    errors = [e for e in results if "error" in e]
    for e in errors:
        print(f"widget-bake: {e['id']}: {e['error']}")
    if errors:
        return 1
    dedupe(results, out)
    manifest = {"format": FORMAT, "version": VERSION, "generatedFrom": git_head(),
                "inputs": inputs_digest(Path(args.catalog), Path(args.poses)), "blinkFont": BLINK_FONT,
                "fps": catalog["fps"], "lanes": lanes.LANES, "banks": [manifest_entry(e) for e in results]}
    (out / "manifest.json").write_text(dump(manifest))
    (out / "fonts.json").write_text(json.dumps({e["id"]: e["fonts"] for e in results if "fontsOf" not in e}, indent=1) + "\n")
    if args.fonts_only:
        print(f"widget-bake: {len(results)} banks (fonts only) -> {out}")
        return 0
    report = {"banks": {e["id"]: e["checks"] for e in results}, "summary": summary(results, catalog)}
    (out / "report.json").write_text(dump(report, "banks"))
    print_table(results)
    failed = [e["id"] for e in results if not e["ok"]]
    for bank_id in failed:
        bad = [name for name, c in next(e for e in results if e["id"] == bank_id)["checks"].items() if not c["ok"]]
        print(f"widget-bake: BREACH {bank_id}: {', '.join(bad)}")
    print(json.dumps(report["summary"], indent=1))
    return 1 if failed else 0


def dump(document: dict, rows: str = "banks") -> str:
    """JSON with one row of `rows` per line: small enough to commit, easy to diff."""
    head = json.dumps({k: v for k, v in document.items() if k != rows}, indent=1)[:-2]
    items = document[rows]
    if isinstance(items, dict):
        body = ",\n".join(f" {json.dumps(k)}: {json.dumps(v, separators=(',', ':'))}" for k, v in items.items())
        return f'{head},\n "{rows}": {{\n{body}\n }}\n}}\n'
    body = ",\n".join("  " + json.dumps(v, separators=(",", ":")) for v in items)
    return f'{head},\n "{rows}": [\n{body}\n ]\n}}\n'


def manifest_entry(entry: dict) -> dict:
    keep = ("id", "plan", "scheme", "kind", "scene", "families", "scale", "edge", "quality", "frames", "fps", "loopSeconds",
            "burst", "tile", "fontPrefix", "fontsOf", "note", "fontBytes", "fontBytesShipped", "decoded", "framesDigest",
            "fontsDigest", "continuity", "source", "ok")
    out = {k: entry[k] for k in keep if k in entry}
    if "fontsOf" not in entry:
        out["fonts"] = [f["postScriptName"] for f in entry["fonts"]]
    if "checks" in entry:
        out["onScreenBytes"] = entry["checks"]["budget"]["onScreenBytes"]
    return out


def summary(results: list[dict], catalog: dict) -> dict:
    def group(pred):
        rows = [e for e in results if pred(e)]
        if not rows:
            return None
        shipped = sum(e["fontBytesShipped"] for e in rows)
        return {"banks": len(rows), "distinctBanks": sum(1 for e in rows if "fontsOf" not in e),
                "fontBytesShipped": shipped, "fontBytesPerBank": [min(e["fontBytes"] for e in rows), max(e["fontBytes"] for e in rows)],
                "onScreenBytes": [min(e["checks"]["budget"]["onScreenBytes"] for e in rows),
                                  max(e["checks"]["budget"]["onScreenBytes"] for e in rows)],
                "passed": sum(1 for e in rows if e["ok"])}
    out = {}
    for plan, kind in (("A", "walk"), ("A", "burst"), ("B", "walk")):
        for size in sorted({e.get("scale") if plan == "A" else e.get("edge") for e in results if e["plan"] == plan}):
            g = group(lambda e: e["plan"] == plan and e["kind"] == kind and (e.get("scale") if plan == "A" else e.get("edge")) == size)
            if g:
                out[f"plan {plan} {kind} {'@%dx' % size if plan == 'A' else '%d px' % size}"] = g
    out["checksPassed"] = f"{sum(1 for e in results if e['ok'])} of {len(results)} banks"
    return out


def print_table(results: list[dict]) -> None:
    print(f"{'bank':32} {'frames':>6} {'fonts KB':>9} {'on screen MB':>12} {'seam':>5} {'feet':>5} {'bounds':>6} {'halo':>5} "
          f"{'lanes':>5} {'budget':>6}")
    for e in results:
        c = e["checks"]
        mark = lambda name: ("ok" if c[name]["ok"] else "FAIL") if name in c else "-"  # noqa: E731
        print(f"{e['id']:32} {e['frames']:>6} {e['fontBytes'] / 1e3:>9.0f} {c['budget']['onScreenBytes'] / 1e6:>12.2f} "
              f"{mark('seam'):>5} {mark('feet'):>5} {mark('bounds'):>6} {mark('transparency'):>5} {mark('lanes'):>5} "
              f"{mark('budget'):>6}" + (f"  = {e['fontsOf']}" if "fontsOf" in e else ""))


def cmd_compare(args) -> int:
    a, b = Path(args.first), Path(args.second)
    fonts_a = sorted(p.relative_to(a) for p in a.glob("banks/*/Fonts/*.ttf"))
    fonts_b = sorted(p.relative_to(b) for p in b.glob("banks/*/Fonts/*.ttf"))
    if fonts_a != fonts_b:
        print(f"widget-bake compare: the runs made different font files ({len(fonts_a)} and {len(fonts_b)})")
        return 1
    differ = [str(p) for p in fonts_a if (a / p).read_bytes() != (b / p).read_bytes()]
    mvp_a = sorted(p.relative_to(a) for p in a.glob("mvp/*/Fonts/*.ttf"))
    differ += [str(p) for p in mvp_a if not (b / p).exists() or (a / p).read_bytes() != (b / p).read_bytes()]
    print(f"widget-bake compare: {len(fonts_a) + len(mvp_a)} fonts, {len(differ)} differ" + (f": {differ[:5]}" if differ else ""))
    return 1 if differ else 0


def cmd_install(args) -> int:
    """The representative banks into the MVP's Banks/, the manifest and report beside them, previews into --docs."""
    run = Path(args.run)
    catalog = load(args.catalog)
    banks_dir = Path(args.mvp) / "Banks"
    for bank_id in catalog["install"]["banks"]:
        source = run / "mvp" / bank_id
        if not source.exists():
            print(f"widget-bake install: {bank_id} has no MVP edition in {run}")
            return 1
        target = banks_dir / bank_id
        if target.exists():
            shutil.rmtree(target)
        shutil.copytree(source, target)
    shutil.copyfile(run / "manifest.json", banks_dir / "widget-bake-manifest.json")
    evidence = Path(args.mvp) / "Evidence" / "widget-bake"
    evidence.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(run / "report.json", evidence / "report.json")
    for extra in ("lane-simulation.txt", "compare.txt", "timings.txt", "tests.txt"):
        if (run / extra).exists():
            shutil.copyfile(run / extra, evidence / extra)
    if args.docs:
        for path in previews(run, catalog["install"]["previews"], catalog, Path(args.docs)):
            print(f"widget-bake install: {path.relative_to(ROOT) if path.is_relative_to(ROOT) else path} "
                  f"({path.stat().st_size:,} bytes)")
    print(f"widget-bake install: {len(catalog['install']['banks'])} banks -> {banks_dir}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("jobs")
    p.add_argument("catalog", type=Path)
    p.add_argument("out", type=Path)
    p = sub.add_parser("bake")
    p.add_argument("catalog", type=Path)
    p.add_argument("--poses", type=Path, required=True)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument("--fonts-only", action="store_true")
    p.add_argument("--only", help="comma-separated bank id prefixes")
    p.add_argument("--processes", type=int)
    p = sub.add_parser("compare")
    p.add_argument("first")
    p.add_argument("second")
    p = sub.add_parser("install")
    p.add_argument("run")
    p.add_argument("--catalog", type=Path, default=HERE / "catalog.json")
    p.add_argument("--mvp", type=Path, default=MVP)
    p.add_argument("--docs", type=Path)
    args = parser.parse_args()
    return {"jobs": cmd_jobs, "bake": cmd_bake, "compare": cmd_compare, "install": cmd_install}[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
