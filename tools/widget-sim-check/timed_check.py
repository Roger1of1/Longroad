#!/usr/bin/env python3
"""Does a drawn widget sequence play in the right order? A timed check on the simulator (19 November 2026; 20 November 2026,
review B-9 and B-26).

film.py takes screenshots one after another with the clock read round each, and this check compares what the motion-test widget
shows in each with what it should show at that moment. The lanes count from the start of the day (UTC) minus 60 s (WidgetCore's
`DrawnFigureSequenceLanes.reference(for:)`, the hour's until 20 November 2026), a whole number of sequences before any moment (a sequence's L seconds divide 60), so at Unix
time t a sequence of L seconds at F frames a second shows its frame floor((t mod L) F), the drawn frame nearest that time.

The plan comes from the bake's table, Widget/DrawnFigure/drawn-loops.json (review B-26: it used to be copied by hand from the
19 November sequence): the sequence's F, L and scale, and its frames with the arms overhead, when the table records them
("overheadFrames": [first, last], frames at F, inclusive). Otherwise they are found in the drawn frames the bake read
(tools/widget-bake/drawn-sequences/<sequence>/frame-NNN.png, at the table's "sourceFps", sampled at F as drawn_bake.py samples
them): the frames whose ink reaches above the middle between the highest and the lowest top (sequence A on 20 November: its
frames 51 to 66, 5.1 s to 6.7 s). The widget's rectangle and the screen's scale come from the UI test's lines in a
tools/widget-sim-check.sh run folder (--run, its ui-test-steps.log), or from --rect and --screen-width-pt; a screen whose scale
is not the table's (3: the frames are baked for 3x screens) is refused.

What it reports: for every screenshot, the time, the sequence phase, the figure's ink height (arms overhead make it tallest), and
whether that agrees with the phase; the share that agree, leaving out a margin around each change; the blank screenshots (no
figure, or ink under analyze.BLANK_SHARE of the median: review B-9, they used to be left out), each a mismatch; and a contact
sheet of the screenshots sorted by phase, which should read as the sequence in order (walk, stop, stretch, walk). IN ORDER needs
AGREE_SHARE of the judged screenshots to agree and no blank one; exit 0 IN ORDER, 1 OUT OF ORDER or a failed step, 2 on a usage
error.

Usage (on the Mac, with the check simulator booted and the widgets already on its Home Screen, e.g. right after
tools/widget-sim-check.sh):
  python3 -I tools/widget-sim-check/timed_check.py --out DIR --run RUN [--seconds 30] [--device "Longroad Widget Check"]
  python3 -I tools/widget-sim-check/timed_check.py --out DIR --rect 211,89,164,164 --screen-width-pt 402 ...
"""
from __future__ import annotations

import argparse
import json
import struct
import subprocess
import sys
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(HERE))
from analyze import blanks, ink, read_bmp, sheet, to_pixels  # noqa: E402
import film  # noqa: E402

SEQUENCE = "walkStopStretch"   # sequence A: the motion test's
TABLE = ROOT / "Widget" / "DrawnFigure" / "drawn-loops.json"
FRAMES = ROOT / "tools" / "widget-bake" / "drawn-sequences"
MARGIN_S = 0.3          # left out around each change: a screenshot's own duration and the hand's travel
AGREE_SHARE = 0.9       # IN ORDER: this share of the judged screenshots agree with the phase (and none is blank)
SCALE_TOLERANCE = 0.02  # the screenshots' pixels a point may differ this much from the table's scale
ALPHA_CUT = 0               # a drawn frame's ink: alpha above this


# MARK: - The plan, from the bake's table and frames

def nearest_frame(k: int, drawn_fps: int, fps: int) -> int:
    """The drawn frame (at `drawn_fps`) nearest the time of frame k at `fps`: drawn_bake.py's `nearest_frame`."""
    return (2 * k * drawn_fps + fps) // (2 * fps)


def png_top(path: Path, cut: int = ALPHA_CUT) -> int | None:
    """The first row (from the top) of an 8-bit RGBA PNG with a pixel whose alpha is above `cut`; None when there is none. The
    standard library's zlib only (the Mac's python3 has no Pillow): the rows are inflated and unfiltered one at a time, the
    alpha channel alone (each PNG filter works within a channel), and it stops at the first row with ink."""
    data = Path(path).read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path}: not a PNG")
    pos, idat, header = 8, [], None
    while pos + 8 <= len(data):
        length, kind = struct.unpack_from(">I4s", data, pos)
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            idat.append(body)
        elif kind == b"IEND":
            break
        pos += 12 + length
    if header is None:
        raise ValueError(f"{path}: no IHDR")
    width, height, depth, color, _, _, interlace = header
    if depth != 8 or color != 6 or interlace:
        raise ValueError(f"{path}: {depth}-bit, colour type {color}, interlace {interlace}: needs 8-bit RGBA, not interlaced")
    stride = 4 * width
    inflate = zlib.decompressobj()
    chunks = iter(idat)
    buffer = bytearray()
    prior = bytes(width)
    for row in range(height):
        while len(buffer) < stride + 1:
            chunk = next(chunks, None)
            if chunk is None:
                buffer += inflate.flush()
                break
            buffer += inflate.decompress(chunk)
        if len(buffer) < stride + 1:
            raise ValueError(f"{path}: the image data ends at row {row} of {height}")
        kind = buffer[0]
        alpha = bytearray(buffer[4:stride + 1:4])       # the alpha bytes of the row, still filtered
        del buffer[:stride + 1]
        if kind == 1:                                    # Sub
            for i in range(1, width):
                alpha[i] = (alpha[i] + alpha[i - 1]) & 255
        elif kind == 2:                                  # Up
            alpha = bytearray((a + b) & 255 for a, b in zip(alpha, prior))
        elif kind == 3:                                  # Average
            alpha[0] = (alpha[0] + (prior[0] >> 1)) & 255
            for i in range(1, width):
                alpha[i] = (alpha[i] + ((alpha[i - 1] + prior[i]) >> 1)) & 255
        elif kind == 4:                                  # Paeth
            alpha[0] = (alpha[0] + prior[0]) & 255
            for i in range(1, width):
                a, b, c = alpha[i - 1], prior[i], prior[i - 1]
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                alpha[i] = (alpha[i] + (a if pa <= pb and pa <= pc else (b if pb <= pc else c))) & 255
        elif kind != 0:
            raise ValueError(f"{path}: row {row} has filter {kind}")
        if max(alpha) > cut:
            return row
        prior = bytes(alpha)
    return None


def sequence_plan(table: Path = TABLE, name: str = SEQUENCE, frames: Path | None = None) -> dict:
    """The timed check's plan for sequence `name`: its period (L seconds), frame rate F, scale, and the phase window (seconds)
    with the arms overhead, from the table's "overheadFrames" or else from the drawn frames' tops (see the module's notes)."""
    loops = json.loads(Path(table).read_text())
    entry = loops.get("sequences", {}).get(name)
    if entry is None:
        raise ValueError(f"{table} has no sequence {name!r}: the widget plays no such sequence")
    fps, seconds, scale = int(entry["fps"]), int(entry["seconds"]), entry.get("scale", 3)
    if seconds <= 0 or 60 % seconds:
        raise ValueError(f"{name}: {seconds} s does not divide a minute: the lanes' phase would not be t mod {seconds}")
    count = fps * seconds
    plan = {"sequence": name, "periodS": seconds, "fps": fps, "scale": scale, "framesDigest": entry.get("framesDigest")}
    if entry.get("overheadFrames"):
        first, last = entry["overheadFrames"]
        plan.update(source=f"{Path(table).name} overheadFrames", overheadFrames=[first, last])
    else:
        folder = Path(frames) if frames else FRAMES / name
        drawn_fps = int(entry.get("sourceFps", fps))
        files = sorted(folder.glob("frame-*.png"))
        if len(files) != drawn_fps * seconds:
            raise ValueError(f"{folder}: {len(files)} frames; the table's sequence is {seconds} s drawn at {drawn_fps} fps "
                             f"({drawn_fps * seconds} frames): not the frames it was baked from")
        played = [nearest_frame(k, drawn_fps, fps) for k in range(count)]
        tops: dict[int, int] = {}
        for i in sorted(set(played)):
            top = png_top(files[i])
            if top is None:
                raise ValueError(f"{files[i]}: an empty frame")
            tops[i] = top
        heights = [tops[i] for i in played]
        middle = (min(heights) + max(heights)) / 2
        overhead = [k for k, top in enumerate(heights) if top < middle]
        if not overhead or overhead != list(range(overhead[0], overhead[-1] + 1)):
            raise ValueError(f"{folder}: the tallest frames ({overhead[:20]}) are not one run of frames: the timed check's "
                             "two states (arms overhead, anything else) do not fit this sequence")
        first, last = overhead[0], overhead[-1]
        plan.update(source=f"the tops of {folder.name}'s drawn frames (at {drawn_fps} fps, sampled at {fps})",
                    overheadFrames=[first, last], topsPx=heights)
    if not 0 <= first <= last < count:
        raise ValueError(f"{name}: overhead frames {first}-{last} outside its {count} frames")
    plan["windowS"] = [round(first / fps, 4), round((last + 1) / fps, 4)]
    return plan


# MARK: - The widget's place, from the UI test

def run_geometry(run: Path, tag: str = "motion-test") -> dict:
    """The widget `tag`'s rectangle (points) and the screen (width in points, scale) the UI test reported in a
    tools/widget-sim-check.sh run folder (ui-test-steps.log: `[widget-sim] SCREEN w h scale px-w px-h`, `[widget-sim] RECT tag x y
    w h`)."""
    log = Path(run) / "ui-test-steps.log"
    if not log.exists():
        raise ValueError(f"{log}: missing (a run of tools/widget-sim-check.sh with its UI test)")
    screen, rect = None, None
    for line in log.read_text().splitlines():
        words = line.split()
        if len(words) >= 5 and words[1] == "SCREEN":
            screen = {"widthPt": float(words[2]), "heightPt": float(words[3]), "scale": float(words[4])}
        if len(words) >= 7 and words[1] == "RECT" and words[2] == tag and words[3] != "unknown":
            rect = [float(v) for v in words[3:7]]
    if screen is None or rect is None:
        raise ValueError(f"{log}: no SCREEN line or no RECT for {tag}: the UI test did not find the widget")
    return {"rectPt": rect, "screenWidthPt": screen["widthPt"], "scale": screen["scale"]}


def refuse_scale(scale: float, plan: dict, where: str) -> None:
    if abs(scale - plan["scale"]) > SCALE_TOLERANCE:
        raise ValueError(f"{where}: {scale:g} px a point; the {plan['sequence']} frames are baked for {plan['scale']}x screens "
                         "(drawn-loops.json): use a 3x iPhone simulator")


# MARK: - The judgement

def phase_of(t: float, period: float) -> float:
    return t % period


def expected(phase: float, window: list[float], margin: float = MARGIN_S) -> str | None:
    """'stretch', 'other', or None inside the margin around a change."""
    low, high = window
    if low + margin <= phase <= high - margin:
        return "stretch"
    if phase <= low - margin or phase >= high + margin:
        return "other"
    return None


def judge(shots: list, times: list[float], box: tuple[int, int, int, int], scale: float, plan: dict,
          names: list[str] | None = None) -> dict:
    """Each screenshot's ink height against the phase it was taken at (`times`: Unix seconds, each the middle of its clock
    readings); blank screenshots are mismatches."""
    measured = [ink(shot, box, scale) for shot in shots]
    blank = blanks([area for _, area in measured])
    rows = []
    for i, ((found, area), t) in enumerate(zip(measured, times)):
        is_blank = i in blank["shots"]
        height = round(found[3] - found[1], 1) if found and not is_blank else None
        rows.append({"file": names[i] if names else str(i), "t": round(t, 3), "phase": round(phase_of(t, plan["periodS"]), 3),
                     "inkHeightPt": height, "inkAreaPt2": area, "blank": is_blank})
    heights = [r["inkHeightPt"] for r in rows if r["inkHeightPt"] is not None]
    threshold = (min(heights) + max(heights)) / 2 if heights else None
    agree = judged = 0
    mismatches = []
    for r in rows:
        r["expected"] = expected(r["phase"], plan["windowS"])
        if r["blank"]:
            r["observed"] = "blank"
            mismatches.append(r)
            continue
        r["observed"] = "stretch" if r["inkHeightPt"] >= threshold else "other"
        if r["expected"] is None:
            continue
        judged += 1
        if r["expected"] == r["observed"]:
            agree += 1
        else:
            mismatches.append(r)
    in_order = bool(heights) and judged > 0 and agree / judged >= AGREE_SHARE and not blank["count"]
    return {
        "screenshots": len(rows), "plan": {k: v for k, v in plan.items() if k != "topsPx"},
        "inkHeightThresholdPt": round(threshold, 1) if threshold is not None else None,
        "inkHeightRangePt": [min(heights), max(heights)] if heights else None, "judged": judged, "agree": agree,
        "agreeShare": round(agree / judged, 3) if judged else None, "blank": blank["count"],
        "blankMedianPt2": blank["medianPt2"], "mismatches": mismatches, "rows": rows,
        "verdict": "IN ORDER" if in_order else "OUT OF ORDER",
    }


def summary(report: dict, seconds_per_shot: float | None = None) -> list[str]:
    plan = report["plan"]
    low, high = plan["windowS"]
    lines = [f"{report['screenshots']} screenshots" + (f", one every {seconds_per_shot:.2f} s" if seconds_per_shot else "")
             + f"; sequence {plan['sequence']}: {plan['periodS']} s at {plan['fps']} fps, arms overhead {low:g}-{high:g} s "
             f"(from {plan['source']})"]
    if report["inkHeightRangePt"]:
        lines.append(f"ink height {report['inkHeightRangePt'][0]}-{report['inkHeightRangePt'][1]} pt, stretch from "
                     f"{report['inkHeightThresholdPt']} pt")
    lines.append(f"agree with the sequence's phase: {report['agree']} of {report['judged']} judged ({report['agreeShare']}); "
                 f"left out within {MARGIN_S} s of a change; {report['blank']} blank screenshot(s)")
    lines += [f"  mismatch: {m['file']} phase {m['phase']} s expected {m['expected']}, saw {m['observed']} "
              f"({m['inkHeightPt']} pt high, {m['inkAreaPt2']} sq pt of ink)" for m in report["mismatches"][:20]]
    lines.append(f"VERDICT {report['verdict']}  [sheet-by-phase.png: the screenshots sorted by phase]")
    return lines


# MARK: - On the Mac

def booted_udid(name: str) -> str:
    out = subprocess.run(["xcrun", "simctl", "list", "devices", "booted", "-j"], capture_output=True, text=True, check=True,
                         timeout=60)
    for devices in json.loads(out.stdout)["devices"].values():
        for device in devices:
            if device.get("name") == name and device.get("state") == "Booted":
                return device["udid"]
    raise SystemExit(f"timed_check: no booted simulator named {name!r} (run tools/widget-sim-check.sh first)")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", required=True)
    parser.add_argument("--seconds", type=float, default=30.0)
    parser.add_argument("--run", help="a tools/widget-sim-check.sh run folder: the widget's rectangle and the screen's scale")
    parser.add_argument("--rect", help="the motion test's rectangle in points, x,y,w,h (without --run)")
    parser.add_argument("--screen-width-pt", type=float, help="the screen's width in points (with --rect)")
    parser.add_argument("--device", default="Longroad Widget Check")
    parser.add_argument("--table", default=str(TABLE))
    parser.add_argument("--frames", help=f"the drawn frames (default {FRAMES.relative_to(ROOT)}/<sequence>)")
    parser.add_argument("--sequence", default=SEQUENCE)
    parser.add_argument("--timeout", type=float, default=20.0, help="seconds before a screenshot is stopped")
    args = parser.parse_args()
    if bool(args.run) == bool(args.rect) or (args.rect and not args.screen_width_pt):
        parser.error("give --run RUN, or --rect x,y,w,h with --screen-width-pt W")
    out = Path(args.out)
    try:
        plan = sequence_plan(Path(args.table), args.sequence, Path(args.frames) if args.frames else None)
        if args.run:
            geometry = run_geometry(Path(args.run))
            refuse_scale(geometry["scale"], plan, f"{args.run}: the UI test's screen")
        else:
            geometry = {"rectPt": [float(v) for v in args.rect.split(",")], "screenWidthPt": args.screen_width_pt}
    except (OSError, ValueError, KeyError) as error:
        print(f"timed_check: {error}", file=sys.stderr)
        return 1
    udid = booted_udid(args.device)
    taken = film.film(udid, out / "shots", seconds=args.seconds, interval=0, timeout=args.timeout, prefix="timed")
    written = [t for t in taken if t["ok"]]
    if len(written) < 4:
        print(f"timed_check: only {len(written)} screenshot(s) of {len(taken)}", file=sys.stderr)
        return 1
    shots = [read_bmp(out / "shots" / t["file"]) for t in written]
    scale = shots[0].width / geometry["screenWidthPt"]
    try:
        refuse_scale(scale, plan, "the screenshots")
    except ValueError as error:
        print(f"timed_check: {error}", file=sys.stderr)
        return 1
    box = to_pixels(geometry["rectPt"], scale)
    report = judge(shots, [(t["before"] + t["after"]) / 2 for t in written], box, scale, plan, [t["file"] for t in written])
    order = sorted(range(len(shots)), key=lambda k: report["rows"][k]["phase"])
    sheet(out / "sheet-by-phase.png", [shots[k] for k in order], box, scale)
    report["secondsPerShot"] = round((written[-1]["after"] - written[0]["before"]) / len(written), 3)
    report["rectPt"] = geometry["rectPt"]
    (out / "timed-report.json").write_text(json.dumps(report, indent=1))
    lines = summary(report, report["secondsPerShot"])
    (out / "timed-report.txt").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))
    return 0 if report["verdict"] == "IN ORDER" else 1


if __name__ == "__main__":
    sys.exit(main())
