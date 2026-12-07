#!/usr/bin/env python3
"""Screenshots of a simulator taken one after another, each with the clock read before and after it (20 November 2026, review
B-25: tools/widget-sim-check.sh used to launch them 0.25 s apart in the background, so their order and spacing were unknown, and
one that hung kept the script waiting for ever).

Each screenshot is `xcrun simctl io <udid> screenshot --type=bmp FOLDER/<prefix>-<nnn>.bmp`, stopped after --timeout seconds;
the next starts --interval seconds after the last one started, or at once when it took longer. Three failures in a row end the
run. FOLDER/times.json lists every screenshot tried: its file, the clock before and after (Unix seconds), whether it was
written, and why not. analyze.py and timed_check.py read it. Standard library only (the Mac's python3).

    film.py UDID FOLDER (--shots N | --seconds S) [--interval 0.25] [--timeout 20] [--prefix shot]

Exit 0 when at least two screenshots were written, 1 when fewer, 2 on a usage error.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

FAILURES_IN_A_ROW = 3


def screenshot_command(udid: str, path: Path) -> list[str]:
    return ["xcrun", "simctl", "io", udid, "screenshot", "--type=bmp", str(path)]


def film(udid: str, folder: Path, shots: int | None = None, seconds: float | None = None, interval: float = 0.25,
         timeout: float = 20.0, prefix: str = "shot", run=subprocess.run, clock=time.time, sleep=time.sleep) -> list[dict]:
    """Takes the screenshots (`shots` of them, or as many as `seconds` holds) and writes folder/times.json; returns its list.
    `run`, `clock` and `sleep` are the test's stand-ins for subprocess.run, time.time and time.sleep."""
    if (shots is None) == (seconds is None):
        raise ValueError("give the number of screenshots or the seconds to film, not both")
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    taken: list[dict] = []
    end = clock() + seconds if seconds is not None else None
    failures = 0
    index = 0
    while (shots is None or index < shots) and (end is None or clock() < end):
        path = folder / f"{prefix}-{index:03d}.bmp"
        before = clock()
        entry = {"file": path.name, "before": round(before, 4)}
        try:
            done = run(screenshot_command(udid, path), capture_output=True, text=True, timeout=timeout)
            entry["ok"] = done.returncode == 0 and path.exists()
            if not entry["ok"]:
                entry["error"] = (done.stderr or "").strip()[-300:] or f"exit status {done.returncode}, no file"
        except subprocess.TimeoutExpired:
            entry["ok"] = False
            entry["error"] = f"no screenshot after {timeout:g} s (stopped)"
        after = clock()
        entry["after"] = round(after, 4)
        if not entry["ok"]:
            path.unlink(missing_ok=True)             # half a file, from a screenshot stopped mid-way, is no screenshot
        taken.append(entry)
        failures = 0 if entry["ok"] else failures + 1
        if failures >= FAILURES_IN_A_ROW:
            break
        index += 1
        rest = interval - (after - before)
        if rest > 0 and (shots is None or index < shots):
            sleep(rest)
    (folder / "times.json").write_text(json.dumps({"udid": udid, "intervalS": interval, "timeoutS": timeout, "shots": taken},
                                                  indent=1) + "\n")
    return taken


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("udid")
    parser.add_argument("folder")
    amount = parser.add_mutually_exclusive_group(required=True)
    amount.add_argument("--shots", type=int)
    amount.add_argument("--seconds", type=float)
    parser.add_argument("--interval", type=float, default=0.25)
    parser.add_argument("--timeout", type=float, default=20.0)
    parser.add_argument("--prefix", default="shot")
    args = parser.parse_args()
    started = time.time()
    taken = film(args.udid, Path(args.folder), args.shots, args.seconds, args.interval, args.timeout, args.prefix)
    written = [t for t in taken if t["ok"]]
    print(f"film: {len(written)} of {len(taken)} screenshot(s) in {time.time() - started:.1f} s"
          + (f", one every {(written[-1]['after'] - written[0]['before']) / len(written):.2f} s" if written else ""))
    for t in taken:
        if not t["ok"]:
            print(f"film: {t['file']}: {t['error']}", file=sys.stderr)
    return 0 if len(written) >= 2 else 1


if __name__ == "__main__":
    sys.exit(main())
