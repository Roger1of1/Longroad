#!/usr/bin/env python3
"""Does a drawn widget sequence play in the right order? A timed check on the simulator (19 November 2026).

tools/widget-sim-check.sh films the Home Screen with screenshots launched 0.25 s apart in the background, so the moment each
picture was taken is only roughly known and a contact sheet in file order can look shuffled. This check takes the screenshots one
after another, notes the clock around each, and compares what the motion-test widget shows with what it should show at that
moment. The lanes count from the start of the hour minus 60 s (WidgetCore's `DrawnFigureLanes.reference(for:)`), a whole number
of sequences before any moment, so sequence A's frame at Unix time t is floor((t mod 10) x 10), the drawn frame nearest
12 (t mod 10) (it plays at 10 fps from frames drawn at 12): walking until 4.1 s, standing, the stretch from about 4.6 s to
7.4 s (hands above the head from about 4.95 s to 6.75 s), then walking again.

What it reports: for every screenshot, the time, the sequence phase, the figure's ink height (arms overhead make it tallest), and
whether that agrees with the phase; the share that agree, leaving out a margin around each change; and a contact sheet of the
screenshots sorted by phase, which should read as the sequence in order (walk, stop, stretch, walk) if every lane shows its frame.

Usage (on the Mac, with the check simulator booted and the widgets already on its Home Screen, e.g. right after
tools/widget-sim-check.sh):
  python3 -I tools/widget-sim-check/timed_check.py --out DIR [--seconds 30] [--rect 211,89,164,164] [--device "Longroad Widget Check"]
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from analyze import ink_box, read_bmp, sheet, to_pixels  # noqa: E402

PERIOD_S = 10.0         # sequence A (walkStopStretch): 100 frames at 10 fps (from 120 drawn at 12)
STRETCH = (4.95, 6.75)  # phase seconds with the hands above the head (drawn frames 59-81 of 120: the figure at its tallest)
MARGIN_S = 0.3          # left out around each change: a screenshot's own duration and the hand's travel
SCREEN_WIDTH_PT = 402.0  # iPhone 17 Pro, the check's device


def booted_udid(name: str) -> str:
    out = subprocess.run(["xcrun", "simctl", "list", "devices", "booted", "-j"], capture_output=True, text=True, check=True)
    for devices in json.loads(out.stdout)["devices"].values():
        for device in devices:
            if device.get("name") == name and device.get("state") == "Booted":
                return device["udid"]
    raise SystemExit(f"timed_check: no booted simulator named {name!r} (run tools/widget-sim-check.sh first)")


def phase_of(t: float) -> float:
    return t % PERIOD_S


def expected(phase: float) -> str | None:
    """'stretch', 'other', or None inside the margin around a change."""
    low, high = STRETCH
    if low + MARGIN_S <= phase <= high - MARGIN_S:
        return "stretch"
    if phase <= low - MARGIN_S or phase >= high + MARGIN_S:
        return "other"
    return None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True)
    parser.add_argument("--seconds", type=float, default=30.0)
    parser.add_argument("--rect", default="211,89,164,164", help="the motion test's rectangle in points: x,y,w,h")
    parser.add_argument("--device", default="Longroad Widget Check")
    args = parser.parse_args()
    out = Path(args.out)
    (out / "shots").mkdir(parents=True, exist_ok=True)
    udid = booted_udid(args.device)
    rect = [float(v) for v in args.rect.split(",")]

    taken: list[tuple[Path, float, float]] = []
    end = time.time() + args.seconds
    index = 0
    while time.time() < end:
        path = out / "shots" / f"timed-{index:03d}.bmp"
        before = time.time()
        subprocess.run(["xcrun", "simctl", "io", udid, "screenshot", "--type=bmp", str(path)], capture_output=True)
        after = time.time()
        if path.exists():
            taken.append((path, before, after))
        index += 1
    if len(taken) < 4:
        raise SystemExit(f"timed_check: only {len(taken)} screenshot(s)")

    shots = [read_bmp(p) for p, _, _ in taken]
    scale = shots[0].width / SCREEN_WIDTH_PT
    box = to_pixels(rect, scale)
    rows = []
    for (path, before, after), shot in zip(taken, shots):
        middle = (before + after) / 2
        ink = ink_box(shot, box, scale)
        height = round(ink[3] - ink[1], 1) if ink else None
        rows.append({"file": path.name, "t": round(middle, 3), "uncertaintyS": round((after - before) / 2, 3),
                     "phase": round(phase_of(middle), 3), "inkHeightPt": height})
    heights = [r["inkHeightPt"] for r in rows if r["inkHeightPt"] is not None]
    if not heights:
        raise SystemExit("timed_check: no figure found in the rectangle")
    threshold = (min(heights) + max(heights)) / 2
    agree = judged = 0
    mismatches = []
    for r in rows:
        r["observed"] = None if r["inkHeightPt"] is None else ("stretch" if r["inkHeightPt"] >= threshold else "other")
        r["expected"] = expected(r["phase"])
        if r["expected"] is None or r["observed"] is None:
            continue
        judged += 1
        if r["expected"] == r["observed"]:
            agree += 1
        else:
            mismatches.append(r)

    order = sorted(range(len(rows)), key=lambda k: rows[k]["phase"])
    sheet(out / "sheet-by-phase.png", [shots[k] for k in order], box, scale)
    seconds_per_shot = (taken[-1][2] - taken[0][1]) / len(taken)
    report = {
        "screenshots": len(rows), "secondsPerShot": round(seconds_per_shot, 3), "inkHeightThresholdPt": round(threshold, 1),
        "inkHeightRangePt": [min(heights), max(heights)], "judged": judged, "agree": agree,
        "agreeShare": round(agree / judged, 3) if judged else None, "mismatches": mismatches, "rows": rows,
    }
    (out / "timed-report.json").write_text(json.dumps(report, indent=1))
    verdict = "IN ORDER" if judged and agree / judged >= 0.9 else "OUT OF ORDER"
    lines = [
        f"{len(rows)} screenshots, one every {seconds_per_shot:.2f} s; ink height {min(heights)}-{max(heights)} pt, "
        f"stretch from {threshold:.1f} pt",
        f"agree with the sequence's phase: {agree} of {judged} judged ({report['agreeShare']}); "
        f"left out within {MARGIN_S} s of a change",
    ]
    lines += [f"  mismatch: {m['file']} phase {m['phase']} s expected {m['expected']}, saw {m['observed']} "
              f"({m['inkHeightPt']} pt)" for m in mismatches[:20]]
    lines.append(f"VERDICT {verdict}  [sheet-by-phase.png: the screenshots sorted by phase]")
    (out / "timed-report.txt").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))
    return 0 if verdict == "IN ORDER" else 1


if __name__ == "__main__":
    sys.exit(main())
