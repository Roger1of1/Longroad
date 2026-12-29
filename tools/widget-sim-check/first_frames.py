#!/usr/bin/env python3
"""What each drawn widget showed in its first seconds after Add Widget (26 November 2026; Roger, TestFlight 2153.2: "小组件刚下载
的时候 … 我会看到黑屏，然后一个方块儿，然后过几秒才能显示正常的画面": black, then a box, and only seconds later the picture).

The UI test (UITests/WidgetSimCheckTests.swift) films the whole screen from its tap on Add Widget for ten seconds, one screenshot
at most every 0.25 s, kept as attachments `widget_sim_first_<tag>_<nn>_<ms>ms` (ms after the tap), and logs where the new widget
stands in edit mode (`[widget-sim] FIRSTRECT <tag> x y w h`, points) and the screen's scale (`SCREEN ...`). tools/widget-sim-check.sh
exports the attachments into the run's ui-test/ folder; this tool reads them (a PNG through `sips`, which ships with macOS; a BMP
as it is), crops each to the widget (less INSET_PT at every edge: edit mode's jiggle and its remove badge), and says what the
widget showed in each:

- `picture`: the figure's ink (analyze.py's `ink`: pixels unlike their row's sky, above the diagnostic line; its box is the
  largest band of ink rows, the figure standing on its ground) is at least FIGURE_SHARE as tall as the reference, the median
  over the film's last REFERENCE_SHARE (by then the widget is drawn). The height, not the ink's area: the prototype's sloped
  ground alone is more than half the ink of a picture with the figure (a check on the six drawings, day and night), but only a
  band some 12 pt tall where the figure stands 38-81 pt over it;
- `box`: a flat block, the grey of an image WidgetKit masked (a placeholder drawn under `.redacted(reason: .placeholder)`): at
  least BLOCK_PT by BLOCK_PT points of one colour that fills BLOCK_FILL of its own box (text is one colour too, but thin
  strokes fill little of theirs);
- `figureless`: some ink, shorter than the share above (a sky and a ground line with no figure: a masked still too faint to
  count as ink, the night's grey on its dark sky, or a frame the lanes dropped);
- `nothing`: no ink at all (an empty platter, black or grey, or the gallery's sheet still sliding away).

The widget has settled at the first SETTLED_SHOTS pictures in a row from SHEET_MS after the tap: until then what stands there is the
gallery's own, its sheet and the sample of the widget it carries over, which dissolves into the widget (28 December 2026: the sample
until 1.35 s, the widget's own picture whole at 2.1 s; a screenshot in the middle of that dissolve had failed a check). FIRST FRAMES
CLEAN needs, for every widget filmed: a settled picture within the film, no box in any screenshot, no figureless screenshot between
SHEET_MS and it (the backdrop drawn without its figure is the masked placeholder too, where its grey is too faint against a night sky
to count as ink), and every screenshot after it a picture (a widget that went back to black or to a box). The time to the first
picture is reported, not failed, and so is `nothing` before it: an empty platter while the extension starts is the system's (to be
bounded once the first Mac runs have measured it).

Writes DIR/first-frames.json, DIR/first-<tag>.png (each widget's crops in order, at one pixel a point) and prints one line a
widget and the verdict last. Exit 0 clean (or with --report-only), 3 not clean, 1 nothing filmed or unreadable, 2 usage.

    first_frames.py --run RUN [--out DIR] [--report-only]
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from analyze import CORNER_PT, DIAGNOSTIC_SHARE, EDGE_PT, INK_DELTA, Shot, ink, read_bmp, sheet  # noqa: E402

INSET_PT = 6.0          # left out at the widget's edges: edit mode rocks it about 3 pt, and its remove badge sits on a corner
REFERENCE_SHARE = 0.4   # the reference: the median ink height of the last 40 % of the film's screenshots that have ink
FIGURE_SHARE = 0.6      # a picture's ink is at least this share of the reference's height (the drawings stand 38-81 pt tall)
SETTLED_SHOTS = 3       # this many pictures in a row: settled
SHEET_MS = 2000         # after this (ms from the tap) the gallery's sheet and its sample have gone and the widget is in view
BLOCK_PT = 20.0         # a flat block at least this wide and tall (points) ...
BLOCK_FILL = 0.7        # ... whose own box is at least this full of its one colour
BLOCK_QUANT = 16        # one colour: the same in every channel to within one step of this many levels
SHOT_NAME = re.compile(r"^widget_sim_first_(?P<tag>.+)_(?P<number>\d+)_(?P<ms>\d+)ms\.(?P<ext>png|bmp)$")


def steps(text: str) -> tuple[float | None, dict[str, list[float]]]:
    """The screen's scale and each widget's rectangle in edit mode (points), from the UI test's log."""
    scale = None
    rects: dict[str, list[float]] = {}
    for line in text.splitlines():
        if "[widget-sim]" not in line:
            continue
        words = line.split("[widget-sim]", 1)[1].split()
        if len(words) >= 4 and words[0] == "SCREEN":
            scale = float(words[3])
        if len(words) == 6 and words[0] == "FIRSTRECT":
            rects[words[1]] = [float(v) for v in words[2:6]]
    return scale, rects


def filmed(folder: Path) -> dict[str, list[tuple[int, int, Path]]]:
    """Each widget's first-seconds screenshots in `folder`: (number, ms after the tap, file), in order; a BMP beside a PNG of
    the same name wins."""
    found: dict[str, dict[int, tuple[int, int, Path]]] = {}
    for path in sorted(Path(folder).glob("widget_sim_first_*")):
        match = SHOT_NAME.match(path.name)
        if not match:
            continue
        number, ms = int(match["number"]), int(match["ms"])
        shots = found.setdefault(match["tag"], {})
        if number not in shots or path.suffix == ".bmp":
            shots[number] = (number, ms, path)
    return {tag: [shots[n] for n in sorted(shots)] for tag, shots in found.items()}


def load(path: Path) -> Shot:
    """A screenshot: a BMP as it is, a PNG through sips (macOS) into a BMP removed once read."""
    if path.suffix == ".bmp":
        return read_bmp(path)
    sips = shutil.which("sips")
    if not sips:
        raise ValueError(f"{path.name}: a PNG, and no sips to read it with (run this on the Mac)")
    with tempfile.TemporaryDirectory(prefix="first-frames-") as folder:
        bmp = Path(folder) / "shot.bmp"
        done = subprocess.run([sips, "-s", "format", "bmp", str(path), "--out", str(bmp)], capture_output=True, text=True,
                              timeout=60)
        if done.returncode != 0 or not bmp.exists():
            raise ValueError(f"{path.name}: sips could not make a BMP of it: {done.stderr.strip()[:200]}")
        return read_bmp(bmp)


def crop(shot: Shot, rect_pt: list[float], scale: float) -> Shot:
    """The widget's rectangle less INSET_PT at every edge, as a Shot of its own (so a film of full screenshots stays small)."""
    x, y, w, h = rect_pt
    inset = INSET_PT
    x0, y0 = round((x + inset) * scale), round((y + inset) * scale)
    x1, y1 = round((x + w - inset) * scale), round((y + h - inset) * scale)
    x0, y0, x1, y1 = max(0, x0), max(0, y0), min(shot.width, x1), min(shot.height, y1)
    if x1 <= x0 or y1 <= y0:
        return Shot(0, 0, [])
    rows = [shot.rows[r][4 * x0:4 * x1] for r in range(y0, y1)]
    return Shot(x1 - x0, y1 - y0, rows)


def flat_block(shot: Shot, scale: float) -> dict | None:
    """The largest flat block of ink in `shot` (a crop), sampled one a point above the diagnostic line, as `analyze.ink` samples
    it: the ink samples of the most common colour (to within BLOCK_QUANT), their box (points) and how full of them it is; None
    when that box is under BLOCK_PT a side or less full than BLOCK_FILL."""
    step = max(1, round(scale))
    width_pt, height_pt = shot.width / scale, shot.height / scale
    rows = range(0, round(shot.height * (1 - DIAGNOSTIC_SHARE)), step)
    columns = list(range(0, shot.width, step))
    samples: dict[tuple[int, int, int], list[tuple[float, float]]] = {}
    for r in rows:
        line = shot.rows[r]
        pixels = [tuple(line[4 * c:4 * c + 3]) for c in columns]
        if not pixels:
            continue
        median = tuple(sorted(p[k] for p in pixels)[len(pixels) // 2] for k in range(3))
        for c, p in zip(columns, pixels):
            if max(abs(p[k] - median[k]) for k in range(3)) <= INK_DELTA:
                continue
            px, py = c / scale, r / scale
            if py < CORNER_PT and (px < CORNER_PT or px > width_pt - CORNER_PT):
                continue
            if py < EDGE_PT or px < EDGE_PT or px > width_pt - EDGE_PT - 1:
                continue
            colour = tuple(v // BLOCK_QUANT for v in p)
            samples.setdefault(colour, []).append((px, py))
    if not samples:
        return None
    colour, points = max(samples.items(), key=lambda item: len(item[1]))
    x0, x1 = min(p[0] for p in points), max(p[0] for p in points) + 1
    y0, y1 = min(p[1] for p in points), max(p[1] for p in points) + 1
    spacing = step / scale
    cells = max(1.0, ((x1 - x0) / spacing) * ((y1 - y0) / spacing))
    fill = len(points) / cells
    if x1 - x0 < BLOCK_PT or y1 - y0 < BLOCK_PT or fill < BLOCK_FILL:
        return None
    return {"boxPt": [round(x0, 1), round(y0, 1), round(x1, 1), round(y1, 1)], "fill": round(fill, 3),
            "colour": [v * BLOCK_QUANT for v in colour]}


def height(box: tuple[float, float, float, float] | None) -> float:
    """The height (points) of an ink box (`analyze.ink`), 0 for none."""
    return 0.0 if box is None else box[3] - box[1]


def classify(ink_height: float, reference: float, block: dict | None) -> str:
    """What one screenshot shows: `box`, `nothing`, `figureless` or `picture` (see the module's notes), from its ink's height
    (points), the reference height and its flat block."""
    if block is not None:
        return "box"
    if ink_height <= 0:
        return "nothing"
    if ink_height < FIGURE_SHARE * reference:
        return "figureless"
    return "picture"


def judge(classes: list[str], times_ms: list[int]) -> dict:
    """One widget's verdict from its screenshots' classes in order: when it settled, what came before (since SHEET_MS; a box at any
    time) and after."""
    settled = next((i for i in range(len(classes) - SETTLED_SHOTS + 1)
                    if times_ms[i] >= SHEET_MS and all(c == "picture" for c in classes[i:i + SETTLED_SHOTS])), None)
    problems = []
    boxes = [i for i, c in enumerate(classes) if c == "box"]
    if boxes:
        problems.append(f"{len(boxes)} box screenshot(s), at {[times_ms[i] for i in boxes][:8]} ms")
    waiting = len(classes) if settled is None else settled
    before = Counter(classes[i] for i in range(waiting) if times_ms[i] >= SHEET_MS or classes[i] == "box")
    bare = [i for i in range(waiting) if classes[i] == "figureless" and times_ms[i] >= SHEET_MS]
    if bare:
        problems.append(f"{len(bare)} screenshot(s) without the figure before the picture, at {[times_ms[i] for i in bare][:8]} ms")
    if settled is None:
        problems.append(f"no settled picture within {round(times_ms[-1] / 1000, 2) if times_ms else 0} s")
        after: list[int] = []
    else:
        after = [i for i in range(settled, len(classes)) if classes[i] != "picture"]
        if after:
            shown = [f"{classes[i]} at {times_ms[i]} ms" for i in after[:6]]
            problems.append("after the first picture: " + ", ".join(shown))
    return {
        "classes": classes, "timesMs": times_ms, "settledAt": settled,
        "firstPictureMs": times_ms[settled] if settled is not None else None,
        "before": {k: before.get(k, 0) for k in ("nothing", "figureless", "box", "picture")},
        "afterNotPicture": len(after), "problems": problems, "clean": not problems,
    }


def line(tag: str, result: dict) -> str:
    before = result["before"]
    counted = ", ".join(f"{before[k]} {k}" for k in ("nothing", "figureless", "box", "picture") if before[k])
    if result["firstPictureMs"] is None:
        head = f"first frames {tag}: no settled picture in {len(result['classes'])} screenshot(s)"
    else:
        head = (f"first frames {tag}: the picture at {result['firstPictureMs'] / 1000:.2f} s after Add Widget "
                f"(screenshot {result['settledAt'] + 1} of {len(result['classes'])})")
        head += f"; before it {counted}" if counted else "; nothing before it"
    if result["problems"]:
        head += "; " + "; ".join(result["problems"])
    return head


def first_frames(run: Path, out: Path, folder: Path | None = None) -> dict:
    """Every filmed widget's first seconds in the run folder `run` (its ui-test-steps.log and ui-test/), written to `out`."""
    log = run / "ui-test-steps.log"
    scale, rects = steps(log.read_text(errors="replace") if log.exists() else "")
    films = filmed(folder or (run / "ui-test"))
    report: dict = {"widgets": {}, "missing": [], "unreadable": []}
    if not films:
        report["missing"].append("no first-seconds screenshots (widget_sim_first_*) in the run's ui-test folder")
    if films and scale is None:
        report["missing"].append("no SCREEN line in ui-test-steps.log: the screen's scale is unknown")
    for tag, shots in sorted(films.items()):
        rect = rects.get(tag)
        if rect is None or scale is None:
            report["missing"].append(f"{tag}: no FIRSTRECT line in ui-test-steps.log")
            continue
        crops: list[Shot] = []
        times: list[int] = []
        for _, ms, path in shots:
            try:
                crops.append(crop(load(path), rect, scale))
            except (OSError, ValueError, subprocess.SubprocessError) as error:
                report["unreadable"].append(str(error))
                continue
            times.append(ms)
        if not crops:
            continue
        measured = [round(height(ink(c, (0, 0, c.width, c.height), scale)[0]), 1) for c in crops]
        tail = [h for h in measured[int(len(measured) * (1 - REFERENCE_SHARE)):] if h > 0]
        reference = sorted(tail)[len(tail) // 2] if tail else 0.0
        blocks = [flat_block(c, scale) for c in crops]
        classes = [classify(h, reference, b) for h, b in zip(measured, blocks)]
        result = judge(classes, times)
        result.update({"rectPt": rect, "inkHeightPt": measured, "referencePt": reference,
                       "blocks": [b for b in blocks if b][:8]})
        report["widgets"][tag] = result
        if crops[0].width and crops[0].height:
            sheet(out / f"first-{tag}.png", crops, (0, 0, crops[0].width, crops[0].height), scale)
    problems = [f"{tag}: {p}" for tag, r in report["widgets"].items() for p in r["problems"]]
    report["clean"] = bool(report["widgets"]) and not problems
    report["problems"] = problems
    return report


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--run", required=True, type=Path, help="a tools/widget-sim-check.sh run folder")
    parser.add_argument("--out", type=Path, help="where to write (default: the run folder)")
    parser.add_argument("--shots", type=Path, help="the screenshots' folder (default: RUN/ui-test)")
    parser.add_argument("--report-only", action="store_true", help="exit 0 whatever the verdict")
    args = parser.parse_args(argv)
    out = args.out or args.run
    out.mkdir(parents=True, exist_ok=True)
    report = first_frames(args.run, out, args.shots)
    (out / "first-frames.json").write_text(json.dumps(report, indent=1) + "\n")
    for tag, result in sorted(report["widgets"].items()):
        print(line(tag, result))
    for note in report["missing"] + report["unreadable"][:5]:
        print(f"first frames: {note}")
    if not report["widgets"]:
        print("FIRST FRAMES NOT FILMED: " + ("; ".join(report["missing"]) or "nothing readable"))
        return 0 if args.report_only else 1
    if report["clean"]:
        print("FIRST FRAMES CLEAN: every widget's first settled picture came within the film and stayed")
        return 0
    print("FIRST FRAMES NOT CLEAN: " + "; ".join(report["problems"]))
    return 0 if args.report_only else 3


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
