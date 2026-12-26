#!/usr/bin/env python3
"""How many different pictures each widget showed (the night of 18 November 2026; tools/widget-sim-check.sh): reads a run of
simulator screenshots (`xcrun simctl io <device> screenshot --type=bmp`, taken one after another by film.py), and for each widget
rectangle the UI test reported (points) counts the distinct pictures inside it (a moving loop: many; a still: 1). It also finds,
on its own, every region of the screen below the status bar that changed between screenshots, so the result does not depend on
the UI test finding the widgets. Standard library only (BMP is uncompressed, so no image library is needed); runs on the Mac and
on Linux (tests/test_analyze.py).

For each widget it also says whether the figure changes what it does (19 November 2026): the ink's box per screenshot, and how
often its width or height steps beyond the walk's own swing (`actions`); at least two changes in the run is CHANGES ACTION. Said, and
since 26 December 2026 not judged: with the coast behind him the ink's box is the scenery's as much as his. That he changes what he does
is what the touch shows (tools/widget-sim-check.sh, 3c).

Blank screenshots (20 November 2026, review B-9: a widget that drops a frame shows MORE distinct pictures, so counting them could
not see the flicker Roger saw on his phone): a screenshot in which a widget shows no figure, or a figure whose ink covers less
than BLANK_SHARE of the run's median, is blank, and one blank screenshot fails the check.

The check (review B-24): it passes when every widget expected (`--expect TAG`, by default every `--rect`) was found, MOVES
and has no blank screenshot, and every one that only has to be there (`--present TAG`: the drawn widget before its first
night, where he sits and waits) was found and has none. The verdict is the last line printed and report.json's "check".

When the shots folder holds times.json (film.py: the clock before and after each screenshot, taken one after another), the
screenshots' own times replace `--interval` (the envelope, the times of the changes, the span).

Writes DIR/report.json, DIR/report.txt (also printed) and DIR/sheet-<tag>.png (each widget's pictures in order, at one pixel a
point, ten to a row) and DIR/sheet-region-<n>.png for the regions found. Exit 0 when the check passed (or with --report-only,
whatever it found), 3 when it failed, 1 when the screenshots could not be read, 2 on a usage error.

    analyze.py SHOTS --screen-width-pt W [--rect TAG X Y W H ...] [--expect TAG ...] [--present TAG ...] [--status-bar-pt 60]
               [--interval S] [--report-only] --out DIR
"""
from __future__ import annotations

import argparse
import hashlib
import json
import struct
import sys
import zlib
from pathlib import Path

GRID_PT = 8           # the change map's cell, in points
MOVING = 3            # this many distinct pictures or more in the run: it moves
# The figure's "action" (19 November 2026; Roger, TestFlight 1970.2: the walk loop moved "但是没有动作变化"): the ink's box in
# each screenshot (pixels unlike their row's median, the widget's sky and ground being level bands), sampled every point, above
# the diagnostic line's band (the bottom DIAGNOSTIC_SHARE of the widget; since 2 December 2026 the line is drawn only over a
# still, but the band stays out so the readings compare with earlier runs). Its width and height, each the largest within ENVELOPE_S
# either side (so a walk's legs opening and closing twice a second read as one action), make the envelope; a change of more
# than ACTION_PT (or ACTION_SHARE of the figure's median height) held for two screenshots in a row is a change of action:
# walking to standing (narrower), standing to arms overhead (taller), and back.
INK_DELTA = 48
DIAGNOSTIC_SHARE = 0.16
ENVELOPE_S = 0.5
ACTION_PT = 4.0
ACTION_SHARE = 0.1
CHANGES_ACTION = 2    # this many changes of action or more in the run: it changes what it does
CORNER_PT = 24.0      # the widget's top corners (its corner radius and a margin), where the wallpaper shows: never ink
EDGE_PT = 3.0         # the widget's edges (its border, and the point of wallpaper the rectangle takes in): never ink
BLOCK_GAP_PT = 6.0    # more empty rows than this between two bands of ink: separate things (a caption, the figure)
# A blank screenshot (review B-9): no ink, or ink over less than this share of the run's median ink area (points sampled). The
# figure is most of a widget's ink: a frame no lane draws leaves the scenery's (on the painted small picture 982 of 2429 points on a
# cloudy day, 914 of 2002 on a clear one, less at night, 26 December 2026); a lighter frame (one lane of two drawing, review B-10)
# keeps its outline and is not blank.
BLANK_SHARE = 0.5


class Shot:
    """One screenshot: top-down rows of 4 bytes a pixel (B, G, R, A or B, G, R, X as the BMP holds them)."""

    def __init__(self, width: int, height: int, rows: list[bytes]):
        self.width = width
        self.height = height
        self.rows = rows

    def crop(self, x: int, y: int, w: int, h: int) -> bytes:
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.width, x + w), min(self.height, y + h)
        if x1 <= x0 or y1 <= y0:
            return b""
        return b"".join(self.rows[r][4 * x0:4 * x1] for r in range(y0, y1))


def read_bmp(path: Path) -> Shot:
    """A 32- or 24-bit uncompressed BMP (BI_RGB or BI_BITFIELDS), bottom-up or top-down, as 4-byte pixels."""
    data = Path(path).read_bytes()
    if data[:2] != b"BM":
        raise ValueError(f"{path}: not a BMP")
    offset = struct.unpack_from("<I", data, 10)[0]
    header = struct.unpack_from("<I", data, 14)[0]
    if header < 40:
        raise ValueError(f"{path}: an OS/2 BMP header")
    width, height = struct.unpack_from("<ii", data, 18)
    bpp = struct.unpack_from("<H", data, 28)[0]
    compression = struct.unpack_from("<I", data, 30)[0]
    if bpp not in (24, 32) or compression not in (0, 3):
        raise ValueError(f"{path}: {bpp} bits a pixel, compression {compression}: not read")
    top_down = height < 0
    height = abs(height)
    stride = ((bpp * width + 31) // 32) * 4
    rows = []
    for r in range(height):
        start = offset + r * stride
        row = data[start:start + width * bpp // 8]
        if bpp == 24:
            row = b"".join(row[i:i + 3] + b"\xff" for i in range(0, len(row), 3))
        rows.append(row)
    if not top_down:
        rows.reverse()
    return Shot(width, height, rows)


def write_bmp(path: Path, width: int, height: int, pixel) -> None:
    """A 32-bit top-down BMP whose pixel (x, y) is pixel(x, y) -> (r, g, b) (the tests' screenshots)."""
    rows = bytearray()
    for y in range(height):
        for x in range(width):
            r, g, b = pixel(x, y)
            rows += bytes((b, g, r, 255))
    header = struct.pack("<IiiHHIIiiII", 40, width, -height, 1, 32, 0, len(rows), 2835, 2835, 0, 0)
    Path(path).write_bytes(b"BM" + struct.pack("<IHHI", 14 + len(header) + len(rows), 0, 0, 14 + len(header)) + header + rows)


def write_png(path: Path, width: int, height: int, rgb_rows: list[bytes]) -> None:
    """An 8-bit RGB PNG, every row unfiltered."""
    raw = b"".join(b"\x00" + row for row in rgb_rows)

    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    Path(path).write_bytes(png)


def to_pixels(rect_pt: list[float], scale: float) -> tuple[int, int, int, int]:
    x, y, w, h = rect_pt
    return round(x * scale), round(y * scale), round(w * scale), round(h * scale)


def digest(data: bytes) -> str:
    return hashlib.sha1(data).hexdigest()[:12]


def measure(shots: list[Shot], box: tuple[int, int, int, int]) -> dict:
    """The distinct pictures in `box` (pixels) over the run, in order of first appearance, and how often it changed."""
    digests = [digest(s.crop(*box)) for s in shots]
    order: list[str] = []
    for d in digests:
        if d not in order:
            order.append(d)
    changes = sum(1 for a, b in zip(digests, digests[1:]) if a != b)
    sequence = [order.index(d) for d in digests]
    distinct = len(order)
    verdict = "moves" if distinct >= MOVING else ("still" if distinct == 1 else "changed once or twice")
    return {"distinct": distinct, "changes": changes, "sequence": sequence, "verdict": verdict}


def ink_box(shot: Shot, box: tuple[int, int, int, int], scale: float) -> tuple[float, float, float, float] | None:
    """The box (points, from the widget's top left: x0, y0, x1, y1) of the pixels in `box` that differ by more than INK_DELTA in
    a channel from their row's median, sampled one a point, above the diagnostic line; None when there are none."""
    return ink(shot, box, scale)[0]


def ink(shot: Shot, box: tuple[int, int, int, int], scale: float) -> tuple[tuple[float, float, float, float] | None, int]:
    """`ink_box`, and the ink's area: how many of the points sampled are ink (square points)."""
    x, y, w, h = box
    step = max(1, round(scale))
    rows = range(y, y + round(h * (1 - DIAGNOSTIC_SHARE)), step)
    columns = list(range(x, x + w, step))
    found = None
    area = 0
    rows_ink: dict[float, list] = {}
    for r in rows:
        if not 0 <= r < shot.height:
            continue
        line = shot.rows[r]
        pixels = [tuple(line[4 * c:4 * c + 3]) for c in columns if 0 <= c < shot.width]
        if not pixels:
            continue
        median = tuple(sorted(p[k] for p in pixels)[len(pixels) // 2] for k in range(3))
        for c, p in zip(columns, pixels):
            if max(abs(p[k] - median[k]) for k in range(3)) > INK_DELTA:
                px, py = (c - x) / scale, (r - y) / scale
                # The widget's rounded top corners show the wallpaper, unlike the row's sky: not the figure's ink (the
                # bottom ones are below the diagnostic line already). Without this every box spanned the whole widget.
                if py < CORNER_PT and (px < CORNER_PT or px > w / scale - CORNER_PT):
                    continue
                # Nor its edges: the rectangle SpringBoard reports starts about a point outside the picture, on the border.
                if py < EDGE_PT or px < EDGE_PT or px > w / scale - EDGE_PT - 1:
                    continue
                area += 1
                row = rows_ink.setdefault(py, [px, px + 1, 0])
                row[0], row[1], row[2] = min(row[0], px), max(row[1], px + 1), row[2] + 1
    # The figure is the largest block of ink rows: a band of ink parted from it by more than BLOCK_GAP_PT of empty rows (a
    # placeholder's caption, "Open Longroad", at the top; 20 November 2026) is not the figure. Before this the caption held
    # every box 124 pt tall, so the prototype read ONE ACTION while it walked, stopped and stretched.
    blocks: list[list[float]] = []
    for py in sorted(rows_ink):
        if blocks and py - blocks[-1][-1] <= BLOCK_GAP_PT:
            blocks[-1].append(py)
        else:
            blocks.append([py])
    if blocks:
        figure = max(blocks, key=lambda b: sum(rows_ink[r][2] for r in b))
        found = [min(rows_ink[r][0] for r in figure), figure[0], max(rows_ink[r][1] for r in figure), figure[-1] + 1]
    return (tuple(found) if found else None), area


def blanks(areas: list[int]) -> dict:
    """The blank screenshots of a widget (review B-9), from each screenshot's ink area (`ink`): those without ink, and those
    whose ink covers less than BLANK_SHARE of the median of the screenshots that have some."""
    inked = sorted(a for a in areas if a > 0)
    median = inked[len(inked) // 2] if inked else 0
    threshold = BLANK_SHARE * median
    shots = [i for i, a in enumerate(areas) if a == 0 or a < threshold]
    return {"count": len(shots), "shots": shots, "inkAreaPt2": areas, "medianPt2": median, "thresholdPt2": round(threshold, 1)}


def actions(shots: list[Shot], box: tuple[int, int, int, int], scale: float, interval: float,
            times: list[float] | None = None) -> dict:
    """Whether the figure changes what it does over the run: each screenshot's ink box (`ink`), its envelope (the largest
    width and height within ENVELOPE_S either side), and the changes of the envelope held for two screenshots in a row; and
    the blank screenshots (`blanks`), which are left out of the envelope. `times`: each screenshot's time in seconds (film.py's
    clock), by default `interval` apart; the envelope then reaches as many screenshots either side as ENVELOPE_S holds at
    their median spacing."""
    measured = [ink(s, box, scale) for s in shots]
    blank = blanks([area for _, area in measured])
    boxes = [b for b, _ in measured]
    if times is None:
        times = [i * interval for i in range(len(shots))]
    spacing = sorted(b - a for a, b in zip(times, times[1:]))
    interval = spacing[len(spacing) // 2] if spacing else interval
    sizes = [(b[2] - b[0], b[3] - b[1]) if b and i not in blank["shots"] else None for i, b in enumerate(boxes)]
    seen = [s for s in sizes if s]
    if not seen:
        return {"inkBoxesPt": [], "actionChanges": 0, "verdict": "no figure found", "sizesPt": sizes, "blank": blank}
    reach = max(0, round(ENVELOPE_S / interval)) if interval > 0 else 0
    envelope = []
    for i in range(len(sizes)):
        near = [s for s in sizes[max(0, i - reach):i + reach + 1] if s]
        envelope.append((max(s[0] for s in near), max(s[1] for s in near)) if near else None)
    heights = sorted(s[1] for s in seen)
    threshold = max(ACTION_PT, ACTION_SHARE * heights[len(heights) // 2])
    level, pending, changes, at = None, 0, 0, []
    for i, e in enumerate(envelope):
        if e is None:
            continue
        if level is None:
            level = e
            continue
        if abs(e[0] - level[0]) > threshold or abs(e[1] - level[1]) > threshold:
            pending += 1
            if pending >= 2:
                changes += 1
                at.append(round(times[i - 1] - times[0], 2))
                level, pending = e, 0
        else:
            pending = 0
    widths = [s[0] for s in seen]
    return {
        "inkBoxesPt": [[round(v, 1) for v in b] if b else None for b in boxes], "thresholdPt": round(threshold, 1),
        "widthPt": [round(min(widths), 1), round(max(widths), 1)], "heightPt": [round(heights[0], 1), round(heights[-1], 1)],
        "actionChanges": changes, "changesAtS": at,
        "verdict": "changes action" if changes >= CHANGES_ACTION else ("one change of action" if changes == 1 else "one action"),
        "blank": blank,
    }


def shot_times(shots_dir: Path, files: list[Path]) -> list[float] | None:
    """Each screenshot's time in seconds from the first (the middle of the clock readings film.py took round it), from
    shots_dir/times.json; None without that file. A screenshot it does not list is an error: the times would not line up."""
    path = Path(shots_dir) / "times.json"
    if not path.exists():
        return None
    taken = {Path(s["file"]).name: (s["before"] + s["after"]) / 2 for s in json.loads(path.read_text())["shots"] if s.get("ok")}
    missing = [f.name for f in files if f.name not in taken]
    if missing:
        raise ValueError(f"{path} has no time for {', '.join(missing[:5])}")
    first = taken[files[0].name]
    return [round(taken[f.name] - first, 4) for f in files]


def check(report: dict, expected: list[str], present: list[str] = ()) -> dict:
    """The verdict (review B-24): every expected widget found, MOVES, and no blank screenshot (B-9); one that is only `present` found, and
    no blank screenshot."""
    problems = []
    if not expected:
        problems.append("no widget to judge (no rectangle from the UI test)")
    for tag in [*expected, *present]:
        result = report["widgets"].get(tag)
        if result is None:
            problems.append(f"{tag}: not found by the UI test")
            continue
        act = result["actions"]
        if tag in expected and result["verdict"] != "moves":
            problems.append(f"{tag}: {result['verdict']} ({result['distinct']} distinct picture(s))")
        if act["blank"]["count"]:
            problems.append(f"{tag}: {act['blank']['count']} blank screenshot(s), at {act['blank']['shots'][:12]}")
    return {"passed": not problems, "expected": expected, "present": list(present), "problems": problems}


def changed_regions(shots: list[Shot], scale: float, status_bar_pt: float) -> list[tuple[int, int, int, int]]:
    """Every region below the status bar whose pixels changed between two screenshots in a row: cells of GRID_PT points that
    changed, joined where they touch, as boxes in pixels, largest first."""
    cell = max(1, round(GRID_PT * scale))
    top = round(status_bar_pt * scale)
    width, height = shots[0].width, shots[0].height
    columns, rows = (width + cell - 1) // cell, (height - top + cell - 1) // cell
    moving = [[False] * columns for _ in range(rows)]
    for row in range(rows):
        y = top + row * cell
        h = min(cell, height - y)
        for column in range(columns):
            box = (column * cell, y, min(cell, width - column * cell), h)
            first = shots[0].crop(*box)
            if any(s.crop(*box) != first for s in shots[1:]):
                moving[row][column] = True
    seen = [[False] * columns for _ in range(rows)]
    boxes = []
    for row in range(rows):
        for column in range(columns):
            if not moving[row][column] or seen[row][column]:
                continue
            stack, cells = [(row, column)], []
            seen[row][column] = True
            while stack:
                r, c = stack.pop()
                cells.append((r, c))
                for dr, dc in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nr, nc = r + dr, c + dc
                    if 0 <= nr < rows and 0 <= nc < columns and moving[nr][nc] and not seen[nr][nc]:
                        seen[nr][nc] = True
                        stack.append((nr, nc))
            r0, r1 = min(r for r, _ in cells), max(r for r, _ in cells)
            c0, c1 = min(c for _, c in cells), max(c for _, c in cells)
            x0, y0 = c0 * cell, top + r0 * cell
            boxes.append((x0, y0, min(width, (c1 + 1) * cell) - x0, min(height, top + (r1 + 1) * cell) - y0))
    boxes.sort(key=lambda b: -b[2] * b[3])
    return boxes


def sheet(path: Path, shots: list[Shot], box: tuple[int, int, int, int], scale: float, per_row: int = 10) -> None:
    """Each screenshot's `box`, at one pixel a point (every scale-th pixel), in order, `per_row` to a row, 4 px apart."""
    step = max(1, round(scale))
    x, y, w, h = box
    tile_w, tile_h = max(1, w // step), max(1, h // step)
    gap = 4
    count = len(shots)
    columns = min(per_row, count)
    lines = (count + per_row - 1) // per_row
    width = columns * tile_w + (columns + 1) * gap
    height = lines * tile_h + (lines + 1) * gap
    canvas = [bytearray(b"\x80\x80\x80" * width) for _ in range(height)]
    for index, shot in enumerate(shots):
        left = gap + (index % per_row) * (tile_w + gap)
        top = gap + (index // per_row) * (tile_h + gap)
        for ty in range(tile_h):
            sy = y + ty * step
            if not 0 <= sy < shot.height:
                continue
            row = shot.rows[sy]
            line = canvas[top + ty]
            for tx in range(tile_w):
                sx = x + tx * step
                if 0 <= sx < shot.width:
                    b, g, r = row[4 * sx], row[4 * sx + 1], row[4 * sx + 2]
                    line[3 * (left + tx):3 * (left + tx) + 3] = bytes((r, g, b))
    write_png(path, width, height, [bytes(line) for line in canvas])


def analyze(shots_dir: Path, screen_width_pt: float, rects: list[tuple[str, list[float]]], status_bar_pt: float, out: Path,
            interval: float = 0.1, expected: list[str] | None = None, present: list[str] = ()) -> dict:
    files = sorted(Path(shots_dir).glob("*.bmp"))
    if len(files) < 2:
        raise ValueError(f"{shots_dir}: {len(files)} BMP screenshot(s); at least 2 are needed")
    shots = [read_bmp(f) for f in files]
    sizes = {(s.width, s.height) for s in shots}
    if len(sizes) != 1:
        raise ValueError(f"screenshots of different sizes: {sorted(sizes)}")
    scale = shots[0].width / screen_width_pt
    times = shot_times(shots_dir, files)
    if times is None:
        times = [round(i * interval, 4) for i in range(len(shots))]
    else:
        spacing = sorted(b - a for a, b in zip(times, times[1:]))
        interval = round(spacing[len(spacing) // 2], 3)
    out.mkdir(parents=True, exist_ok=True)
    report = {"screenshots": len(shots), "pixels": list(sizes.pop()), "scale": round(scale, 4), "intervalS": interval,
              "spanS": round(times[-1], 2), "timesS": times, "widgets": {}, "regions": []}
    for tag, rect in rects:
        box = to_pixels(rect, scale)
        result = measure(shots, box)
        result["actions"] = actions(shots, box, scale, interval, times)
        result["rectPt"] = rect
        result["sheet"] = f"sheet-{tag}.png"
        sheet(out / result["sheet"], shots, box, scale)
        report["widgets"][tag] = result
    for index, box in enumerate(changed_regions(shots, scale, status_bar_pt)[:6]):
        result = measure(shots, box)
        result["rectPt"] = [round(v / scale, 1) for v in box]
        result["sheet"] = f"sheet-region-{index + 1}.png"
        sheet(out / result["sheet"], shots, box, scale)
        report["regions"].append(result)
    report["check"] = check(report, [tag for tag, _ in rects] if expected is None else expected, present)
    (out / "report.json").write_text(json.dumps(report, indent=1) + "\n")
    text = summary(report)
    (out / "report.txt").write_text(text + "\n")
    return report


def summary(report: dict) -> str:
    lines = [f"{report['screenshots']} screenshots of {report['pixels'][0]} x {report['pixels'][1]} px ({report['scale']} px a point)"
             + (f", {report['intervalS']:g} s apart over {report['spanS']:g} s" if "intervalS" in report else "")]
    for tag, result in report["widgets"].items():
        x, y, w, h = result["rectPt"]
        line = (f"widget {tag} at ({x:g}, {y:g}) {w:g} x {h:g} pt: {result['distinct']} distinct picture(s), "
                f"{result['changes']} change(s): {result['verdict'].upper()}")
        act = result.get("actions")
        if act:
            line += f"; {act['actionChanges']} change(s) of action: {act['verdict'].upper()}"
            if "widthPt" in act:
                line += (f" (figure {act['widthPt'][0]:g}-{act['widthPt'][1]:g} pt wide, {act['heightPt'][0]:g}-"
                         f"{act['heightPt'][1]:g} pt high; changes at {act['changesAtS']} s)")
            blank = act.get("blank")
            if blank:
                line += (f"; {blank['count']} blank screenshot(s)" + (f" {blank['shots']}" if blank["count"] else "")
                         + f" (ink under {blank['thresholdPt2']:g} of a median {blank['medianPt2']} sq pt)")
        lines.append(line + f"  [{result['sheet']}]")
    if not report["widgets"]:
        lines.append("no widget rectangle reported by the UI test: see the regions")
    if report["regions"]:
        for index, result in enumerate(report["regions"], 1):
            x, y, w, h = result["rectPt"]
            lines.append(f"region {index} that changed, at ({x:g}, {y:g}) {w:g} x {h:g} pt: {result['distinct']} distinct "
                         f"picture(s), {result['changes']} change(s)  [{result['sheet']}]")
    else:
        lines.append("nothing below the status bar changed between screenshots: nothing on the Home Screen moved")
    verdict = report.get("check")
    if verdict:
        if verdict["passed"]:
            there = f"; {', '.join(verdict['present'])}: there, the figure in every screenshot" if verdict["present"] else ""
            lines.append(f"CHECK PASSED: {', '.join(verdict['expected'])}: each moves and shows the figure in every screenshot{there}")
        else:
            lines.append("CHECK FAILED: " + "; ".join(verdict["problems"]))
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("shots")
    parser.add_argument("--screen-width-pt", type=float, required=True)
    parser.add_argument("--rect", nargs=5, action="append", default=[], metavar=("TAG", "X", "Y", "W", "H"))
    parser.add_argument("--expect", action="append", default=None, metavar="TAG",
                        help="a widget the check needs (repeatable; default: every --rect)")
    parser.add_argument("--present", action="append", default=[], metavar="TAG",
                        help="a widget that has to be there and may stand still (repeatable)")
    parser.add_argument("--status-bar-pt", type=float, default=60)
    parser.add_argument("--interval", type=float, default=0.1,
                        help="seconds between screenshots, when the folder has no times.json (for the action envelope)")
    parser.add_argument("--report-only", action="store_true", help="exit 0 whatever the verdict")
    parser.add_argument("--out", required=True)
    args = parser.parse_args()
    rects = [(r[0], [float(v) for v in r[1:]]) for r in args.rect]
    try:
        report = analyze(Path(args.shots), args.screen_width_pt, rects, args.status_bar_pt, Path(args.out), args.interval,
                         args.expect, args.present)
    except (OSError, ValueError, KeyError, struct.error) as error:
        print(f"analyze: {error}", file=sys.stderr)
        return 1
    print(summary(report))
    return 0 if report["check"]["passed"] or args.report_only else 3


if __name__ == "__main__":
    sys.exit(main())
