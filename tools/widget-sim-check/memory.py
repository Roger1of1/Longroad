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
    memory.py regions UDID FILE              what the largest of those processes holds, by kind, into FILE
    memory.py archives UDID FILE             the timelines the system keeps drawn, how large each is and what is in it, into FILE
    memory.py given WIDGET_LOG ARCHIVES      one line: how many timelines each drawn widget gave, how many the system drew to their end

`regions` (28 December 2026) says where the memory is, so that a reading over the budget can be mended without guessing:
`vmmap --summary`'s region types and malloc zones by what they hold that is dirty, and `heap`'s classes by their bytes.

`archives` (the same day): WidgetKit draws a whole timeline at once, every entry in every light and ink it may need, and keeps it in a file.
The process holds that file's contents while it is made, and the phone's Home Screen reads it, so its size is a second measure of what a
timeline costs, and one that is the same on a phone.

`given` (29 December 2026; Roger, Beta 2905.2: the widget stood still on the phone) reads the widget's own log, which says when a timeline is
given and when the system has drawn its last entry (`DrawnFigureReceipts`), and `archives`' file: a widget whose timelines are not drawn to
their end goes on showing what was there before, and gives less the next time. (One that is overtaken by the next is not drawn to its end
either.)

Standard library only (the Mac's python3); `ps`, `vmmap`, `heap` and `footprint` are macOS's. Tested on Linux with stand-ins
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


REGION_ROW = re.compile(r"^(?P<name>\S.*?)\s{2,}(?P<numbers>[\d.]+[KMGB]?(?:\s+[\d.]+[KMGB%]?)+)\s*(?P<see>see .*)?$")
REGIONS_SHOWN = 14
CLASSES_SHOWN = 30


def size(text: str) -> int:
    match = re.match(r"([\d.]+)([KMGB]?)$", text)
    return to_bytes(match.group(1), match.group(2)) if match else 0


def region_rows(text: str) -> list[dict]:
    """The rows of `vmmap --summary`'s table of region types: name, and its dirty and swapped bytes (its columns: virtual, resident,
    dirty, swapped, volatile, nonvolatile, empty, count)."""
    rows, inside = [], False
    for line in text.splitlines():
        if line.startswith("REGION TYPE"):
            inside = True
        elif inside and line.startswith("TOTAL"):
            break
        elif inside and (match := REGION_ROW.match(line)):
            numbers = match["numbers"].split()
            if len(numbers) >= 4:
                rows.append({"name": match["name"], "resident": size(numbers[1]), "held": size(numbers[2]) + size(numbers[3])})
    return sorted(rows, key=lambda row: -row["held"])


def class_rows(text: str) -> list[dict]:
    """The rows of `heap`'s table of classes: count, bytes and name (its columns: count, bytes, average, class, type, binary)."""
    rows, inside = [], False
    for line in text.splitlines():
        if re.match(r"\s*COUNT\s+BYTES\s+AVG\s+CLASS_NAME", line):
            inside = True
        elif inside and (match := re.match(r"\s*(\d+)\s+([\d.]+[KMGB]?)\s+[\d.]+[KMGB]?\s+(\S.*?)(?:\s{2,}.*)?$", line)):
            rows.append({"count": int(match[1]), "bytes": size(match[2]), "name": match[3]})
    return sorted(rows, key=lambda row: -row["bytes"])


def regions(udid: str, run=subprocess.run) -> str:
    """Where the largest widget extension process of the simulator holds its memory. A table this tool cannot read goes in as it came,
    less the lines with a path."""
    readings = [r for r in sample(udid, run) if r.get("footprint")]
    if not readings:
        return "no LongroadWidget process\n"
    reading = max(readings, key=lambda r: r["footprint"])
    pid, mb = str(reading["pid"]), 1024 ** 2
    lines = [f"footprint {reading['footprint'] / mb:.1f} MB, peak {(reading['peak'] or 0) / mb:.1f} MB"]

    def told(command: list[str]) -> str:
        try:
            done = run(command, capture_output=True, text=True, timeout=100)
            return done.stdout if done.returncode == 0 else ""
        except (OSError, subprocess.TimeoutExpired):
            return ""

    def as_it_came(text: str, begins: str) -> list[str]:
        lines = [line.rstrip()[:160] for line in text[max(text.find(begins), 0):].splitlines() if line.strip() and "/" not in line]
        return ["  " + line for line in lines[:40]] or ["  not read"]

    summary = told(["vmmap", "--summary", pid])
    lines.append("region types, by what they hold (dirty and swapped), MB:")
    lines += [f"  {row['held'] / mb:6.1f}  {row['name']}" for row in region_rows(summary)[:REGIONS_SHOWN]] \
        or as_it_came(summary, "REGION TYPE")
    zones = [line.rstrip() for line in summary.splitlines() if re.match(r"\S*[Zz]one\S*_0x|MALLOC ZONE", line)]
    lines += ["malloc zones (as vmmap prints them):"] + [f"  {line[:160]}" for line in zones[:6]] if zones else []
    lines.append("classes on the heap, by their bytes (MB, how many, class):")
    heap = told(["heap", "--sortBySize", pid])
    lines += [f"  {row['bytes'] / mb:6.2f}  {row['count']:7d}  {row['name'][:110]}" for row in class_rows(heap)[:CLASSES_SHOWN]] \
        or as_it_came(heap, "COUNT")
    return "\n".join(lines) + "\n"


CHRONO = "com.apple.chrono"
# How a picture begins, and the names of his fonts (the shutters' too) and of the ground's, as they stand in a timeline's file where it is not
# compressed.
MARKS = {"png": b"\x89PNG\r\n\x1a\n", "jpeg": b"\xff\xd8\xff\xe0", "heic": b"ftyphei", "webp": b"WEBPVP8", "font names": b"LRFilm",
         "ground font names": b"LRGround"}
ARCHIVES_SHOWN = 40


def archives(udid: str, devices: Path | None = None) -> str:
    """The files the system keeps of the widgets' timelines in the simulator, the largest first: each one's size, how many pictures of a kind
    and how many of his fonts' names stand in it, and its name from the system's folder on (no path of the Mac's)."""
    data = (devices or Path.home() / "Library/Developer/CoreSimulator/Devices") / udid / "data"
    found = []
    for folder, _, names in os.walk(data):
        parts = Path(folder).parts
        if CHRONO not in parts:
            continue
        inside = "/".join(parts[parts.index(CHRONO) + 1:])
        for name in names:
            path = Path(folder) / name
            try:
                content = path.read_bytes()
            except OSError:
                continue
            if content:
                found.append((len(content), f"{inside}/{name}".lstrip("/"), content))
    if not found:
        return "no timeline is kept (no file under " + CHRONO + ")\n"
    found.sort(key=lambda one: (-one[0], one[1]))
    lines = [f"{sum(one[0] for one in found) / 1024 ** 2:.2f} MB in {len(found)} files; MB, what is in it, name:"]
    for size, name, content in found[:ARCHIVES_SHOWN]:
        counted = {what: content.count(mark) for what, mark in MARKS.items()}
        said = ", ".join(f"{count} {what}" for what, count in counted.items() if count) or "begins " + content[:8].hex()
        lines.append(f"  {size / 1024 ** 2:6.2f}  {said}  {name[:200]}")
    return "\n".join(lines) + "\n"


GIVEN = re.compile(r"\] timeline (?P<widget>\S+): \d+ entries,")
DRAWN = re.compile(r"\] drawn (?P<widget>\S+): \d+ of \d+ entries, (?P<texts>\d+) texts, (?P<shown>.+), after (?P<ms>\d+) ms")
KEPT = re.compile(r"^\s*(?P<mb>[\d.]+)  .*  timelines/(?P<kind>com\.longroad\.\S+)/system(?P<size>[A-Z][a-z]+)")
KINDS = "com.longroad.app.widget."


def given(log: str, archives: str) -> str:
    """What became of the drawn widgets' timelines, in one line: a widget (its kind and size) at a time, the most of its texts and of the
    milliseconds until its last entry was drawn, what he did in the last one, and the size the system keeps."""
    found: dict[str, dict] = {}
    for line in log.splitlines():
        if match := GIVEN.search(line):
            found.setdefault(match["widget"], {"given": 0, "drawn": []})["given"] += 1
        elif match := DRAWN.search(line):
            found.setdefault(match["widget"], {"given": 0, "drawn": []})["drawn"].append(match)
    if not found:
        return "TIMELINES NOT READ: the widget's log names none"
    kept: dict[str, float] = {}
    for line in archives.splitlines():
        if match := KEPT.match(line):
            widget = f"{match['kind']}.{match['size'].lower()}"
            kept[widget] = max(kept.get(widget, 0), float(match["mb"]))
    said, whole = [], True
    for widget, one in sorted(found.items()):
        words = f"{widget.removeprefix(KINDS)} {len(one['drawn'])} of {one['given']}"
        if one["drawn"]:
            texts, ms = (max(int(match[key]) for match in one["drawn"]) for key in ("texts", "ms"))
            words += f" (at most {texts} texts and {ms} ms, {one['drawn'][-1]['shown']}"
            words += f", {kept[widget]:.2f} MB kept)" if widget in kept else ")"
        else:
            whole = False
        said.append(words)
    return ("TIMELINES DRAWN TO THEIR END: " if whole else "TIMELINES NOT DRAWN TO THEIR END: ") + "; ".join(said)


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
    for name in ("regions", "archives"):
        p = sub.add_parser(name)
        p.add_argument("udid")
        p.add_argument("file")
    p = sub.add_parser("given")
    p.add_argument("log")
    p.add_argument("archives")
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
    if args.command in ("regions", "archives"):
        text = regions(args.udid) if args.command == "regions" else archives(args.udid)
        Path(args.file).write_text(text)
        print(text.splitlines()[0])
        return 0
    if args.command == "given":
        texts = [Path(name).read_text(errors="replace") if Path(name).is_file() else "" for name in (args.log, args.archives)]
        print(given(*texts))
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
