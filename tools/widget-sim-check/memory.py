#!/usr/bin/env python3
"""The drawn widgets' memory on the simulator (23 November 2026; Roger, TestFlight 2062.2: "过几天widget会变黑", the widget black
after a few days): the widget extension's physical footprint, read on the Mac host while the widgets are on the Home Screen.

A simulator's widget extension is a process of the Mac (its executable `.../Devices/<UDID>/.../LongroadWidget.appex/
LongroadWidget`), so `vmmap --summary PID` reads its footprint and its peak since launch ("Physical footprint" and "Physical
footprint (peak)"; `footprint PID` as a fallback, which gives no peak). tools/widget-sim-check.sh samples it after the UI test
placed the widgets, before and after filming, and after each of a few renders it forces (the simulator's appearance turned dark
and light: every widget is drawn again), then reports the peak, the steady footprint (the last samples) and how it moved across
the renders, and fails above the budget.

The budget (`BUDGET_MB`, 58 MB; WIDGET_SIM_MEMORY_BUDGET_MB overrides it) guards the simulator's own reading against a
regression; it is not the phone's limit. iOS ends a widget extension above about 30 MB, and a widget whose render is ended
shows black, but the simulator enforces no limit and its footprint is not the phone's: the first reading (Mac round on
63921028, 24 November 2026: both drawn widgets placed, 313 fonts) was a steady 46.0 MB with a peak of 53.8 MB, flat across the
renders, where the prototype measured 17-26 MB on Roger's phone (18 November 2026). Until then the budget was 24 MB, the
phone's limit less 6 MB, set to be calibrated by that first run; 58 MB is its peak and about 4 MB more. The phone's own reading
(Xcode's gauge, or the footprint the Mac reads from the phone as on 18 November) is what tells whether 30 MB is near. Growth
from the first render round to the last above
`GROWTH_MB` is reported (a cache that keeps something every render would grow so over days), not failed: four renders are too
few to tell a leak from a cache filling once.

    memory.py sample UDID LOG LABEL          append one sample (every LongroadWidget process of that simulator) to LOG (JSON lines)
    memory.py report LOG [--budget-mb MB]    print the summary; exit 0 within budget or not measured, 3 over it

Standard library only (the Mac's python3); `ps`, `vmmap` and `footprint` are macOS's. Tested on Linux with stand-ins
(tests/test_memory.py).
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

PROCESS = "LongroadWidget.appex/LongroadWidget"
BUDGET_MB = 58.0
GROWTH_MB = 2.0
UNITS = {"": 1, "B": 1, "K": 1024, "KB": 1024, "KIB": 1024, "M": 1024 ** 2, "MB": 1024 ** 2, "MIB": 1024 ** 2,
         "G": 1024 ** 3, "GB": 1024 ** 3, "GIB": 1024 ** 3}


def to_bytes(number: str, unit: str) -> int:
    return int(float(number) * UNITS[unit.upper()])


def parse_vmmap(text: str) -> dict:
    """`vmmap --summary`'s footprint and peak, in bytes (None where a line is missing)."""
    found = {"footprint": None, "peak": None}
    for line in text.splitlines():
        match = re.match(r"\s*Physical footprint( \(peak\))?:\s*([\d.]+)\s*([KMG]i?B?|B)?\s*$", line)
        if match:
            found["peak" if match.group(1) else "footprint"] = to_bytes(match.group(2), match.group(3) or "")
    return found


def parse_footprint(text: str) -> dict:
    """`footprint PID`'s "Footprint: 23 MB" (no peak), in bytes."""
    match = re.search(r"Footprint:\s*([\d.]+)\s*([KMG]i?B|B)", text)
    return {"footprint": to_bytes(match.group(1), match.group(2)) if match else None, "peak": None}


def widget_pids(udid: str, ps_output: str) -> list[int]:
    """The widget extension's processes of the simulator `udid`, from `ps -axo pid=,command=`."""
    pids = []
    for line in ps_output.splitlines():
        parts = line.strip().split(None, 1)
        if len(parts) == 2 and parts[0].isdigit() and PROCESS in parts[1] and f"/{udid}/" in parts[1]:
            pids.append(int(parts[0]))
    return pids


def sample(udid: str, run=subprocess.run) -> list[dict]:
    """One reading of every widget extension process of the simulator: pid, footprint and peak (bytes), and the tool used."""
    listed = run(["ps", "-axo", "pid=,command="], capture_output=True, text=True, timeout=30)
    readings = []
    for pid in widget_pids(udid, listed.stdout):
        try:
            vm = run(["vmmap", "--summary", str(pid)], capture_output=True, text=True, timeout=60)
            reading = parse_vmmap(vm.stdout) if vm.returncode == 0 else {"footprint": None, "peak": None}
            tool = "vmmap"
            if reading["footprint"] is None:
                fp = run(["footprint", str(pid)], capture_output=True, text=True, timeout=60)
                reading, tool = parse_footprint(fp.stdout), "footprint"
        except (OSError, subprocess.TimeoutExpired) as error:
            reading, tool = {"footprint": None, "peak": None}, f"failed: {error}"
        readings.append(dict(reading, pid=pid, tool=tool))
    return readings


def summarize(samples: list[dict], budget_mb: float = BUDGET_MB) -> dict:
    """The peak (the largest peak or footprint any process showed), the steady footprint (the median of the last three samples
    that found the process), the growth across the render rounds, and the verdict."""
    mb = 1024 ** 2
    readings = [r for s in samples for r in s["readings"] if r.get("footprint") is not None]
    if not readings:
        return {"measured": False, "samples": len(samples), "budgetMb": budget_mb, "ok": True,
                "line": "MEMORY NOT MEASURED: no LongroadWidget process found when sampled (the extension ends between renders)"}
    peak = max(max(r["footprint"], r.get("peak") or 0) for r in readings)
    found = [s for s in samples if any(r.get("footprint") is not None for r in s["readings"])]
    per_sample = [max(r["footprint"] for r in s["readings"] if r.get("footprint") is not None) for s in found]
    last = sorted(per_sample[-3:])
    steady = last[len(last) // 2]
    rounds = [v for s, v in zip(found, per_sample) if s["label"].startswith("render")]
    growth = (rounds[-1] - rounds[0]) if len(rounds) >= 2 else None
    result = {
        "measured": True, "samples": len(samples), "samplesWithProcess": len(found), "pids": sorted({r["pid"] for r in readings}),
        "peakMb": round(peak / mb, 2), "steadyMb": round(steady / mb, 2),
        "renderRoundsMb": [round(v / mb, 2) for v in rounds], "growthMb": None if growth is None else round(growth / mb, 2),
        "budgetMb": budget_mb, "growthNoteMb": GROWTH_MB,
        "tools": sorted({r["tool"] for r in readings}),
    }
    result["ok"] = result["peakMb"] <= budget_mb
    note = ""
    if result["growthMb"] is not None and result["growthMb"] > GROWTH_MB:
        note = f"; GROWS {result['growthMb']} MB over {len(rounds)} renders (look for a cache that keeps something every render)"
    result["line"] = (f"MEMORY {'OK' if result['ok'] else 'OVER BUDGET'}: the widget extension's peak {result['peakMb']} MB, "
                      f"steady {result['steadyMb']} MB (budget {budget_mb:g} MB; renders {result['renderRoundsMb']})" + note)
    return result


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("sample")
    p.add_argument("udid")
    p.add_argument("log")
    p.add_argument("label")
    p = sub.add_parser("report")
    p.add_argument("log")
    p.add_argument("--budget-mb", type=float, default=float(os.environ.get("WIDGET_SIM_MEMORY_BUDGET_MB") or BUDGET_MB))
    p.add_argument("--json")
    args = parser.parse_args(argv)
    if args.command == "sample":
        readings = sample(args.udid)
        with open(args.log, "a") as log:
            log.write(json.dumps({"label": args.label, "at": round(time.time(), 3), "readings": readings}) + "\n")
        shown = ", ".join(f"pid {r['pid']}: {r['footprint'] and round(r['footprint'] / 1024 ** 2, 1)} MB"
                          f" (peak {r['peak'] and round(r['peak'] / 1024 ** 2, 1)})" for r in readings) or "no process"
        print(f"memory {args.label}: {shown}")
        return 0
    path = Path(args.log)
    samples = [json.loads(line) for line in path.read_text().splitlines() if line.strip()] if path.is_file() else []
    result = summarize(samples, args.budget_mb)
    if args.json:
        Path(args.json).write_text(json.dumps(result, indent=1) + "\n")
    print(result["line"])
    return 0 if result["ok"] else 3


if __name__ == "__main__":
    sys.exit(main())
