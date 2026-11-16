#!/usr/bin/env python3
"""Rulers: numbers that say whether an ingested clip can be shown, each frame against the blocking's frame at the same time.

    python3 -I tools/figure-frames/ingest/rulers.py CLIP_DIR --kit KIT_DIR [--sheet] [--offsets 6]

Writes CLIP_DIR/rulers.json and, with --sheet, CLIP_DIR/rulers-sheet.png (every frame over the blocking's outline, the worst
frames framed in red with the reason). Per frame and per clip:

- pose: the overlap of the two silhouettes (intersection over union) after registration, and the largest disagreement
  (what is missing or extra, how large, where on the body: head, upper body and arms, legs, feet or seat; front or back);
- palette: the figure's main colours (coat, scarf, hair, skin, trousers, shoes; each garment's median colour in her painted
  parts under examples/character-parts-lab/art/original) against the frame's: each pixel goes to the nearest garment, and
  each garment's median is compared with the blocking frame's (CIEDE2000; about 2 is the smallest difference a person
  sees side by side, above 6 it is plainly another colour) and with her painting's;
- drift: the head (the top fifth of the standing height) against the blocking's head at the same time, after the best
  shift (so the pose's own motion is taken out), as a mean colour difference (0-255): `faceDeviation`. A face drawn
  differently but the same way in every frame has a steady deviation; drift is how much that deviation jumps from one
  frame to the next, which is change the motion does not explain. Also the frame-to-frame wobble of the figure's area and height relative to
  the blocking's (%);
- contact: the lowest point of the figure (the soles, or the seat) against the ground line, in points on the phone
  (positive: floating; negative: sunk);
- edges: the share of the figure's pixels that are semi-transparent, and the mean edge width in pixels (a dirty matte
  shows as a wide, soft edge).

The thresholds are PROVISIONAL: set on the stand-ins and on deliberate faults made from them (standin.py --bad), until
real generated frames exist. Change THRESHOLDS below, not the measures.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import fflib  # noqa: E402
import ingest  # noqa: E402

FONT = "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc"

# PROVISIONAL (16 November 2026): looked at on the stand-in clip and its faults; see the README's ingest section.
THRESHOLDS = dict(
    pose_iou=0.85,          # below: the pose is not the blocking's
    colour_de=6.0,          # above (CIEDE2000, against the blocking at the same time): another colour
    drift=6.0,              # above (0-255, beyond the blocking's own change): the face changes more than it moves
    wobble=0.03,            # above (3 % frame to frame): the figure breathes in size
    contact_pt=2.0,         # above (points on the phone, either way): off the ground
    edge_width=2.0,         # above (px at 2 px per point; the stand-in's is about 1.5): a soft, dirty edge
    edge_width_keyed=2.4,   # the same on a blue or green key: a video's colour is at half resolution, so a keyed edge is
                            # softer (the blue stand-in: about 2.0)
)
GARMENTS = dict(
    coat=("torso", "uarm_near", "farm_near", "uarm_far", "farm_far"),
    scarf=("scarf_collar", "scarf_tail"),
    hair=("hair",),
    skin=("face", "hand_near", "hand_far", "neck"),
    trousers=("thigh_near", "thigh_far", "shin_near", "shin_far"),
    shoes=("shoe_near", "shoe_far"),
)
GARMENT_ZH = dict(coat="外套", scarf="围巾", hair="头发", skin="皮肤", trousers="裤子", shoes="鞋")
OUTLINE_L = 32.0            # Lab L below this is the outline's ink, not a garment's colour
ASSIGN_MAX = 30.0           # Lab distance beyond which a pixel belongs to no garment


def palette_reference() -> dict:
    """Each garment's median Lab colour in her painted parts (opaque, outline excluded)."""
    ref = {}
    for garment, parts in GARMENTS.items():
        pix = []
        for part in parts:
            a = fflib.rgba_array(Image.open(fflib.ORIGINALS / f"{part}.png"))
            m = a[..., 3] > 0.9
            lab = fflib.srgb_to_lab(a[..., :3][m].astype(np.float64))
            pix.append(lab[lab[:, 0] > OUTLINE_L])
        pix = np.concatenate(pix)
        ref[garment] = np.median(pix, axis=0)
    return ref


def garment_medians(rgba: np.ndarray, ref: dict) -> dict:
    """Each garment's median Lab in a frame (pixels assigned to the nearest garment colour) and its share of the figure."""
    a = rgba[..., 3]
    m = a > 0.9
    lab = fflib.srgb_to_lab(rgba[..., :3][m].astype(np.float64))
    lab = lab[lab[:, 0] > OUTLINE_L]
    names = list(ref)
    centres = np.stack([ref[n] for n in names])
    d = np.linalg.norm(lab[:, None, :] - centres[None, :, :], axis=2)
    nearest = d.argmin(axis=1)
    ok = d.min(axis=1) < ASSIGN_MAX
    out = {}
    total = max(len(lab), 1)
    for j, n in enumerate(names):
        sel = lab[(nearest == j) & ok]
        out[n] = dict(lab=np.median(sel, axis=0) if len(sel) > 20 else None, share=len(sel) / total)
    out["_unassigned"] = float((~ok).sum() / total)
    return out


def describe(mask: np.ndarray, anchor, standing_px: float) -> dict | None:
    """The largest piece of `mask`: its size and where it is on the body."""
    labels, n = fflib.label(mask)
    if n == 0:
        return None
    areas = np.bincount(labels.ravel(), minlength=n + 1)
    areas[0] = 0
    k = int(np.argmax(areas))
    ys, xs = np.nonzero(labels == k)
    up = (anchor[1] - ys.mean()) / standing_px
    zone = "head" if up > 0.8 else "upper body or arms" if up > 0.45 else "legs" if up > 0.12 else "feet or seat"
    side = "front" if xs.mean() > anchor[0] else "back"
    return dict(pixels=int(areas[k]), zone=zone, side=side, centre=[round(float(xs.mean()), 1), round(float(ys.mean()), 1)])


def head_crop(rgba: np.ndarray, standing_px: float):
    solid = rgba[..., 3] > 0.5
    ys = np.nonzero(solid.any(axis=1))[0]
    if not len(ys):
        return None
    y0 = int(ys[0])
    y1 = int(min(rgba.shape[0], y0 + 0.2 * standing_px))
    band = solid[y0:y1]
    xs = np.nonzero(band.any(axis=0))[0]
    x0, x1 = int(xs[0]), int(xs[-1]) + 1
    pre = rgba[y0:y1, x0:x1, :3] * rgba[y0:y1, x0:x1, 3:]
    return pre, rgba[y0:y1, x0:x1, 3], (x0, y0)


def head_difference(prev, cur, search: int = 6) -> float:
    """Mean colour difference (0-255) of two heads after the best integer shift of one onto the other."""
    if prev is None or cur is None:
        return float("nan")
    pa, aa, oa = prev
    pb, ab, ob = cur
    h = max(pa.shape[0], pb.shape[0]) + 2 * search
    w = max(pa.shape[1], pb.shape[1]) + 2 * search

    def place(p, a, o, dx=0, dy=0):
        P = np.zeros((h, w, 3), np.float32)
        A = np.zeros((h, w), np.float32)
        x = search + o[0] - min(oa[0], ob[0]) + dx
        y = search + o[1] - min(oa[1], ob[1]) + dy
        x, y = max(0, min(x, w - p.shape[1])), max(0, min(y, h - p.shape[0]))
        P[y:y + p.shape[0], x:x + p.shape[1]] = p
        A[y:y + a.shape[0], x:x + a.shape[1]] = a
        return P, A

    PA, AA = place(pa, aa, oa)
    best = float("inf")
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            PB, AB = place(pb, ab, ob, dx, dy)
            union = (AA > 0.5) | (AB > 0.5)
            if union.sum() < 20:
                continue
            best = min(best, float(np.abs(PA - PB)[union].mean() * 255))
    return best


def edges(rgba: np.ndarray) -> tuple[float, float]:
    a = rgba[..., 3]
    figure = a > 0.05
    semi = (a > 0.05) & (a < 0.95)
    solid = a > 0.5
    perimeter = (solid & ~fflib.erode(solid, 1)).sum()
    return float(semi.sum() / max(figure.sum(), 1)), float(semi.sum() / max(perimeter, 1))


def words_colour(de: float) -> str:
    return "看不出" if de < 2 else "小" if de < 4 else "稍有" if de < 6 else "明显" if de < 10 else "很大"


def words_drift(v: float) -> str:
    return "小" if v < 3 else "稍有" if v < 6 else "明显" if v < 12 else "很大"


def measure_clip(clip_dir: Path, kit_dir: Path, offsets: int = 6) -> dict:
    clip = json.loads((clip_dir / "clip.json").read_text())
    kit = fflib.load_kit(kit_dir)
    files = sorted((clip_dir / "frames").glob("*.png"))
    gen = [fflib.rgba_array(Image.open(f)) for f in files]
    anchor = clip["anchor"]
    standing_px = ingest.FIGURE_PT * ingest.PAGE_PX_PER_PT
    first = clip["blocking"]["firstBlockingFrame"]

    def blocking(i):
        return ingest.blocking_cell(kit, clip["clip"], i)

    ref = palette_reference()
    frames = []
    for k, g in enumerate(gen):
        b = blocking(k + first)
        gs = g[..., 3] > 0.5
        rec = dict(frame=k, t=clip["sampling"]["times"][k])
        if b is None:
            rec["noBlocking"] = True
            frames.append(rec)
            continue
        bs = b[..., 3] > 0.5
        rec["iou"] = round(float((gs & bs).sum() / max((gs | bs).sum(), 1)), 4)
        rec["missing"] = describe(bs & ~gs, anchor, standing_px)
        rec["extra"] = describe(gs & ~bs, anchor, standing_px)
        gm, bm = garment_medians(g, ref), garment_medians(b, ref)
        colour = {}
        for n in GARMENTS:
            if gm[n]["lab"] is None or bm[n]["lab"] is None:
                colour[n] = dict(vsBlocking=None, vsPainting=None, share=round(gm[n]["share"], 4),
                                 blockingShare=round(bm[n]["share"], 4))
                continue
            colour[n] = dict(vsBlocking=round(float(fflib.delta_e2000(gm[n]["lab"], bm[n]["lab"])), 2),
                             vsPainting=round(float(fflib.delta_e2000(gm[n]["lab"], ref[n])), 2),
                             share=round(gm[n]["share"], 4), blockingShare=round(bm[n]["share"], 4))
        rec["colour"] = colour
        des = [v["vsBlocking"] for v in colour.values() if v["vsBlocking"] is not None]
        lost = [n for n, v in colour.items() if v["blockingShare"] > 0.03 and v["share"] < 0.4 * v["blockingShare"]]
        rec["colourWorst"] = max(des) if des else None
        # a garment whose pixels went to another garment's colour is the one that changed
        rec["colourWorstGarment"] = (lost[0] if lost else max(colour, key=lambda n: colour[n]["vsBlocking"] or -1)) if des else None
        rec["garmentsLost"] = lost
        hg, hb = head_crop(g, standing_px), head_crop(b, standing_px)
        rec["faceDeviation"] = round(head_difference(hb, hg), 2)
        rec["areaRatio"] = round(float(gs.sum() / max(bs.sum(), 1)), 4)
        gy = np.nonzero(gs.any(axis=1))[0]
        by = np.nonzero(bs.any(axis=1))[0]
        rec["heightRatio"] = round(float((gy[-1] - gy[0] + 1) / max(by[-1] - by[0] + 1, 1)), 4) if len(gy) and len(by) else None
        rec["contactPt"] = round(float((anchor[1] - (gy[-1] + 1)) / ingest.PAGE_PX_PER_PT), 2) if len(gy) else None
        rec["blockingContactPt"] = round(float((anchor[1] - (by[-1] + 1)) / ingest.PAGE_PX_PER_PT), 2) if len(by) else None
        share, width = edges(g)
        rec["edgeShare"], rec["edgeWidth"] = round(share, 4), round(width, 3)
        frames.append(rec)

    # drift and wobble: how far a frame jumps from BOTH its neighbours (the smaller of the two jumps), so that a single odd
    # frame is caught and its neighbours are not blamed for it
    def jumps(key, out, relative):
        for i in range(len(frames)):
            v = frames[i].get(key)
            if v is None:
                continue
            near = [frames[j].get(key) for j in (i - 1, i + 1) if 0 <= j < len(frames) and frames[j].get(key) is not None]
            if near:
                frames[i][out] = round(min(abs(v / n - 1) if relative else abs(v - n) for n in near), 4)

    jumps("faceDeviation", "drift", False)
    jumps("areaRatio", "areaWobble", True)
    jumps("heightRatio", "heightWobble", True)
    # contact relative to the blocking's own (the rig's soles sit a little into the line)
    for f in frames:
        if f.get("contactPt") is not None and f.get("blockingContactPt") is not None:
            f["contactVsBlockingPt"] = round(f["contactPt"] - f["blockingContactPt"], 2)

    T = THRESHOLDS
    keyed = clip["matte"]["params"].get("background") in ("blue", "green")
    edge_limit = T["edge_width_keyed"] if keyed else T["edge_width"]
    for f in frames:
        flags = []
        if f.get("iou") is not None and f["iou"] < T["pose_iou"]:
            flags.append("pose")
        if (f.get("colourWorst") or 0) > T["colour_de"] or f.get("garmentsLost"):
            flags.append("colour")
        if (f.get("drift") or 0) > T["drift"]:
            flags.append("drift")
        if max(f.get("areaWobble") or 0, f.get("heightWobble") or 0) > T["wobble"]:
            flags.append("wobble")
        if abs(f.get("contactVsBlockingPt") or 0) > T["contact_pt"]:
            flags.append("contact")
        if (f.get("edgeWidth") or 0) > edge_limit:
            flags.append("edges")
        f["flags"] = flags

    # the best time offset (does the clip lag or lead the blocking?)
    offs = {}
    for o in range(-offsets, offsets + 1):
        vals = []
        for k, g in enumerate(gen):
            b = blocking(k + first + o)
            if b is None:
                continue
            gs, bs = g[..., 3] > 0.5, b[..., 3] > 0.5
            vals.append((gs & bs).sum() / max((gs | bs).sum(), 1))
        if len(vals) >= 0.6 * len(gen):
            offs[o] = float(np.mean(vals))
    best = max(offs, key=offs.get) if offs else 0
    # a still pose matches at every offset: name an offset only when it fits clearly better than none
    if offs and 0 in offs and offs[best] - offs[0] < 0.01:
        best = 0

    def stat(key, fn=np.median):
        v = [f[key] for f in frames if f.get(key) is not None]
        return round(float(fn(v)), 4) if v else None

    summary = dict(
        frames=len(frames),
        poseIouMedian=stat("iou"), poseIouWorst=stat("iou", np.min),
        colourMedian=stat("colourWorst"), colourWorst=stat("colourWorst", np.max),
        driftMedian=stat("drift"), driftWorst=stat("drift", np.max), faceDeviationMedian=stat("faceDeviation"),
        areaWobbleMedian=stat("areaWobble"), heightWobbleMedian=stat("heightWobble"),
        areaWobbleWorst=stat("areaWobble", np.max),
        contactVsBlockingMedianPt=stat("contactVsBlockingPt"),
        contactWorstPt=round(float(max((abs(f.get("contactVsBlockingPt") or 0) for f in frames), default=0)), 2),
        edgeShareMedian=stat("edgeShare"), edgeWidthMedian=stat("edgeWidth"),
        bestOffsetFrames=best, bestOffsetSeconds=round(best / clip["fps"], 4),
        meanIouAtOffsets={str(k): round(v, 4) for k, v in offs.items()},
        flagged=[dict(frame=f["frame"], flags=f["flags"]) for f in frames if f.get("flags")],
    )
    ranked = sorted((f for f in frames if f.get("flags")), key=lambda f: (-len(f["flags"]), f.get("iou") or 0))
    summary["worst"] = [f["frame"] for f in ranked[:6]]
    words = dict(
        pose=f"姿势与底稿重合 {round((summary['poseIouMedian'] or 0) * 100)}%（最差一帧 {round((summary['poseIouWorst'] or 0) * 100)}%）",
        colour=f"颜色偏差：{words_colour(summary['colourMedian'] or 0)}"
               + (f"（最差一帧{GARMENT_ZH.get(_worst_garment(frames), '')}{words_colour(summary['colourWorst'])}）"
                  if summary["colourWorst"] and summary["colourWorst"] > THRESHOLDS["colour_de"] else ""),
        drift=f"脸部逐帧变化：{words_drift(summary['driftMedian'] or 0)}",
        wobble=f"大小忽大忽小：{'小' if (summary['areaWobbleMedian'] or 0) < 0.01 else '稍有' if (summary['areaWobbleMedian'] or 0) < 0.03 else '明显'}",
        contact=f"脚或坐处离地：{abs(summary['contactVsBlockingMedianPt'] or 0):.1f} 点（最差 {summary['contactWorstPt']:.1f} 点）",
        edges=f"边缘干净度：{'干净' if (summary['edgeWidthMedian'] or 0) < edge_limit - 0.25 else '略软' if (summary['edgeWidthMedian'] or 0) < edge_limit else '发虚'}",
        timing="节奏与底稿对齐" if best == 0 else f"比底稿{'晚' if best > 0 else '早'} {abs(best)} 帧",
        flagged=f"有问题的帧：{len(summary['flagged'])} / {len(frames)}",
    )
    return dict(format="longroad-figure-frames-rulers/1", clip=clip["clip"], standIn=clip.get("standIn"),
                thresholds=THRESHOLDS, thresholdsNote="provisional until real generated frames exist", summary=summary,
                words=words, frames=frames)


def _worst_garment(frames) -> str:
    worst = max((f for f in frames if f.get("colourWorst") is not None), key=lambda f: f["colourWorst"], default=None)
    return worst.get("colourWorstGarment") if worst else ""


REASON_ZH = dict(pose="姿势", colour="颜色", drift="脸变", wobble="忽大忽小", contact="离地", edges="边缘")


def contact_sheet(clip_dir: Path, kit_dir: Path, result: dict, out: Path, columns: int = 10, scale: float = 0.5) -> None:
    clip = json.loads((clip_dir / "clip.json").read_text())
    kit = fflib.load_kit(kit_dir)
    files = sorted((clip_dir / "frames").glob("*.png"))
    if len(files) <= 4:                                  # a few stills: full size, in a row
        columns, scale = len(files), 1.0
    columns = max(1, min(columns, len(files)))
    cell = tuple(clip["cell"])
    font = ImageFont.truetype(FONT, 14)
    big = ImageFont.truetype(FONT, 20)
    cw, ch = round(cell[0] * scale), round(cell[1] * scale)
    rows = (len(files) + columns - 1) // columns
    head = 64
    sheet = Image.new("RGB", (max(columns * (cw + 6) + 6, 1000), head + rows * (ch + 26)), (250, 248, 244))
    draw = ImageDraw.Draw(sheet)
    title = f"{clip['clip']}: {result['words']['pose']}  {result['words']['colour']}  {result['words']['flagged']}"
    if clip.get("standIn"):
        draw.rectangle((0, 0, sheet.width, 30), fill=(255, 236, 200))
        draw.text((8, 4), ingest.LABEL + "  (stand-in, not AI-made)", fill=(150, 40, 20), font=big)
    draw.text((8, 36), title + "  （红线：底稿轮廓）", fill=(40, 30, 20), font=big)
    worst = set(result["summary"]["worst"])
    by_frame = {f["frame"]: f for f in result["frames"]}
    for k, f in enumerate(files):
        g = Image.open(f).convert("RGBA")
        bg = Image.new("RGBA", g.size, (255, 255, 255, 255))
        bg.alpha_composite(g)
        b = ingest.blocking_cell(kit, clip["clip"], k + clip["blocking"]["firstBlockingFrame"])
        if b is not None:
            b = b[..., 3] > 0.5
            outline = b & ~fflib.erode(b, 2)
            arr = np.asarray(bg).copy()
            arr[outline] = (220, 40, 40, 255)
            bg = Image.fromarray(arr, "RGBA")
        tile = bg.convert("RGB").resize((cw, ch), Image.LANCZOS)
        x = 6 + (k % columns) * (cw + 6)
        y = head + (k // columns) * (ch + 26)
        sheet.paste(tile, (x, y))
        rec = by_frame.get(k, {})
        text = f"{k} IoU {rec.get('iou', 0):.2f}"
        if k in worst:
            draw.rectangle((x - 3, y - 3, x + cw + 2, y + ch + 2), outline=(220, 30, 30), width=4)
            text += " " + "/".join(REASON_ZH[r] for r in rec.get("flags", []))
        draw.text((x, y + ch + 4), text, fill=(200, 30, 30) if k in worst else (60, 50, 40), font=font)
    sheet.save(out)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("clip", type=Path)
    parser.add_argument("--kit", type=Path, required=True)
    parser.add_argument("--sheet", action="store_true")
    parser.add_argument("--offsets", type=int, default=6)
    args = parser.parse_args()
    result = measure_clip(args.clip, args.kit, args.offsets)
    fflib.write_json(result, args.clip / "rulers.json")
    if args.sheet:
        contact_sheet(args.clip, args.kit, result, args.clip / "rulers-sheet.png")
    s = result["summary"]
    print(f"rulers {result['clip']}: IoU median {s['poseIouMedian']} worst {s['poseIouWorst']}, colour median "
          f"{s['colourMedian']} worst {s['colourWorst']}, drift median {s['driftMedian']} worst {s['driftWorst']}, "
          f"area wobble {s['areaWobbleMedian']}, contact {s['contactVsBlockingMedianPt']} pt (worst {s['contactWorstPt']}), "
          f"edges {s['edgeShareMedian']}, best offset {s['bestOffsetFrames']}, flagged {len(s['flagged'])}/{s['frames']}")
    for w in result["words"].values():
        print("  ", w)
    return 0


if __name__ == "__main__":
    sys.exit(main())
