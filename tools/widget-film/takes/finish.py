"""What a clip's folder holds: NNN.webp (lossless, straight alpha, one canvas), build.json, sheet.png, and the numbers of its seams."""
from __future__ import annotations

import json
import shutil
from concurrent.futures import ThreadPoolExecutor

import cv2
import numpy as np
from PIL import Image, ImageDraw

import feet
import measure
import stage as S


def road_of(made) -> tuple[list, float]:
    """How far the ground goes back from the picture before to each picture, and after the last one (figure units), measured at the planted shoe."""
    row = [made.before, *made.pictures, made.after]
    ways, _ = feet.road(row, made.age)
    i, ok = np.arange(len(ways)), ~np.isnan(ways)
    ways = np.interp(i, i[ok], ways[ok]) / S.PX[made.age]
    return [round(float(v), 2) for v in ways[:-1]], round(float(ways[-1]), 2)


def whole_piece(p: np.ndarray, least: int = 700) -> np.ndarray:
    """Without the crumbs the flow leaves beside him: bits that hang on nothing."""
    count, lab, stats, _ = cv2.connectedComponentsWithStats((p[..., 3] > 0.12).astype(np.uint8), connectivity=8)
    small = [j for j in range(1, count) if stats[j, 4] < least]
    if count <= 2 or not small:
        return p
    gone = cv2.dilate(np.isin(lab, small).astype(np.uint8), np.ones((5, 5), np.uint8)) & (1 - np.isin(lab, [j for j in range(1, count) if stats[j, 4] >= least]).astype(np.uint8))
    return p * (1 - gone[..., None]).astype(np.float32)


def write(made, looks: bool = True) -> dict:
    made.pictures = [whole_piece(p) for p in made.pictures]
    whole = S.OUT / f"{made.age}.{made.word}"
    folder = S.WORK / f"{made.age}.{made.word}.new"                       # written beside its place, and put there when it is whole
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    assert len(made.pictures) % 3 == 0, f"{len(made.pictures)} pictures are no whole tenths"
    inked = np.max([p[..., 3] for p in made.pictures], 0) > 0.004
    ys, xs = np.nonzero(inked)
    x0, y0, x1, y1 = max(int(xs.min()) - 3, 0), max(int(ys.min()) - 3, 0), min(int(xs.max()) + 4, S.W), min(int(ys.max()) + 4, S.H)
    with ThreadPoolExecutor(2) as pool:
        list(pool.map(lambda one: Image.fromarray(S.straight(one[1][y0:y1, x0:x1]), "RGBA").save(folder / f"{one[0]:03d}.webp", lossless=True, quality=50, method=3), enumerate(made.pictures)))
    info = {"clip": f"{made.age}.{made.word}", "take": sorted({w for s in made.source for w in s.split() if w.count("-") >= 2}), "fps": 30, "frames": len(made.pictures),
            "canvas": [x1 - x0, y1 - y0], "pxPerUnit": S.PX[made.age], "originPx": [round(S.ORIGIN[0] - x0, 2), round(S.ORIGIN[1] - y0, 2)], "from": made.begin, "to": made.end}
    if made.first is not None:
        info["first"] = made.first
    if made.then is not None:
        info["then"] = made.then
    if "walk" in (made.begin, made.end) or "run" in (made.begin, made.end) or made.more.get("road"):
        into, after = made.more["road"] if "road" in made.more else road_of(made)
        info |= {"road": [*into[1:], after], "roadInto": into, "roadAfter": after, "roadSum": round(sum(into) + after, 1)}
    else:
        info |= {"road": [0] * len(made.pictures), "roadInto": [0] * len(made.pictures), "roadAfter": 0, "roadSum": 0}
    info["source"] = made.source
    if "lowest" in made.more:                                                     # where he sleeps: the picture that may be held
        info["lowest"] = made.more["lowest"]
    if made.note:
        info["note"] = made.note
    info["seams"] = measure.seams(made)
    (folder / "build.json").write_text(json.dumps(info, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    if looks:
        sheet(made, folder / "sheet.png")
        seam_sheet(made, folder / "seams.png")
    if whole.exists():
        was = S.WORK / f"{whole.name}.old"
        shutil.rmtree(was, ignore_errors=True)
        whole.rename(was)
        folder.rename(whole)
        shutil.rmtree(was)
    else:
        folder.rename(whole)
    folder = whole
    size = sum(f.stat().st_size for f in folder.glob("*.webp"))
    print(info["clip"], info["frames"], "pictures", info["canvas"], f"{size / 1e6:.1f} MB", "road", info["roadSum"], json.dumps(info["seams"]), flush=True)
    return info


def box_of(pictures) -> tuple[int, int, int, int]:
    inked = np.max([p[..., 3] for p in pictures], 0) > 0.1
    ys, xs = np.nonzero(inked)
    return max(xs.min() - 8, 0), max(ys.min() - 8, 0), min(xs.max() + 9, S.W), min(ys.max() + 9, S.H)


def cells(pictures, names, box, high: int, cols: int, ground=(0.87, 0.83, 0.745)) -> Image.Image:
    x0, y0, x1, y1 = box
    z = high / (y1 - y0)
    wide = int(round((x1 - x0) * z))
    rows = -(-len(pictures) // cols)
    made = Image.new("RGB", (cols * wide, rows * (high + 14)), (60, 60, 60))
    pen = ImageDraw.Draw(made)
    for i, (p, name) in enumerate(zip(pictures, names)):
        x, y = (i % cols) * wide, (i // cols) * (high + 14)
        one = S.shown(p[y0:y1, x0:x1], ground)
        made.paste(Image.fromarray(cv2.resize(one, (wide, high), interpolation=cv2.INTER_AREA if z < 1 else cv2.INTER_CUBIC)), (x, y + 14))
        pen.text((x + 3, y + 1), name, fill=(255, 255, 255))
    return made


def sheet(made, path, step: int = 2, high: int = 400, across: int = 2500) -> None:
    """Every second picture, large enough to judge a face; under them the coat before and after its brown patch was taken out."""
    box = box_of(made.pictures)
    cols = max(1, int(across / ((box[2] - box[0]) * high / (box[3] - box[1]))))
    ks = list(range(0, len(made.pictures), step))
    main = cells([made.pictures[k] for k in ks], [str(k) for k in ks], box, high, cols)
    was = made.more.get("uneven")
    if was is not None:
        ks = sorted(was)
        up = lambda v: int(S.ORIGIN[1] - v * S.PX[made.age])
        part = (box[0], up(measure.PARTS[made.age][0] + 20), box[2], up(measure.PARTS[made.age][1] - 90))
        coat = [cells([row[k] for k in ks], [f"coat {k} {word}" for k in ks], part, 230, 8) for row, word in ((was, "before"), (made.pictures, "after"))]
        whole = Image.new("RGB", (max(main.width, coat[0].width), main.height + coat[0].height + coat[1].height))
        y = 0
        for one in (main, *coat):
            whole.paste(one, (0, y))
            y += one.height
        main = whole
    main.save(path)


def seam_sheet(made, path, high: int = 620) -> None:
    """Each seam, picture by picture: the neighbour's last two, then the first seven; the last seven, then the neighbour's first two."""
    lead, tail = measure.neighbours(made)
    one = [*lead[-2:], *made.pictures[:8]]
    two = [*made.pictures[-8:], *tail[:2]]
    n = len(made.pictures)
    names = ["before", "before", *[str(i) for i in range(8)]], [*[str(i) for i in range(n - 8, n)], "after", "after"]
    rows = [cells(row, name, box_of(row), high, 10) for row, name in zip((one, two), names)]
    sheet_ = Image.new("RGB", (max(r.width for r in rows), sum(r.height for r in rows)))
    y = 0
    for r in rows:
        sheet_.paste(r, (0, y))
        y += r.height
    sheet_.save(path)
