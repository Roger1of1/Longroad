#!/usr/bin/env python3
"""Tests for tools/widget-sim-check/memory.py (23 November 2026), on Linux with stand-ins for macOS's ps, vmmap and footprint:
the widget extension's processes found by the simulator's UDID, vmmap's footprint and peak read in any unit, footprint's as a
fallback, and the summary's peak, steady footprint, growth across renders and verdict against the budget.

    python3 -I tools/widget-sim-check/tests/test_memory.py
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
import memory  # noqa: E402

UDID = "1A2B3C4D-0000-1111-2222-333344445555"
APPEX = f"/Users/roger/Library/Developer/CoreSimulator/Devices/{UDID}/data/Containers/Bundle/Application/X/Longroad.app/PlugIns/LongroadWidget.appex/LongroadWidget"
OTHER = APPEX.replace(UDID, "FFFFFFFF-0000-1111-2222-333344445555")
PS = f"""  101 /sbin/launchd
 4242 {APPEX}
 4343 {OTHER}
 4444 /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild test
"""
VMMAP = """Process:         LongroadWidget [4242]
Path:            {path}
Physical footprint:         {now}
Physical footprint (peak):  {peak}
"""
MB = 1024 ** 2
# What `vmmap --summary` prints after its head, and `heap --sortBySize`: the shapes of macOS 15, the numbers made up.
SUMMARY = """ReadOnly portion of Libraries: Total=1.2G resident=402.1M(33%) swapped_out_or_unallocated=822.3M(67%)
Writable regions: Total=402.0M written=61.0M(15%) resident=66.2M(16%) swapped_out=0K(0%) unallocated=335.8M(84%)

                                VIRTUAL RESIDENT    DIRTY  SWAPPED VOLATILE   NONVOL    EMPTY   REGION
REGION TYPE                        SIZE     SIZE     SIZE     SIZE     SIZE     SIZE     SIZE    COUNT (non-coalesced)
===========                     ======= ========    =====  ======= ========   ======    =====  =======
CG image                          4000K    3600K    3600K       0K       0K       0K       0K        6
MALLOC_LARGE                      24.0M    18.5M    18.5M     512K       0K       0K       0K       31         see MALLOC ZONE table below
MALLOC_SMALL                     120.0M    30.2M    29.9M       0K       0K       0K       0K        9         see MALLOC ZONE table below
mapped file                       61.0M    20.0M       0K       0K       0K       0K       0K      260
===========                     ======= ========    =====  ======= ========   ======    =====  =======
TOTAL                            209.0M    72.3M    52.0M     512K       0K       0K       0K      306

                                 VIRTUAL   RESIDENT      DIRTY    SWAPPED ALLOCATION      BYTES DIRTY+SWAP          REGION
MALLOC ZONE                         SIZE       SIZE       SIZE       SIZE      COUNT  ALLOCATED  FRAG SIZE  % FRAG   COUNT
===========                      =======  =========  =========  =========  =========  =========  =========  ======  ======
DefaultMallocZone_0x104a88000     140.0M      48.7M      48.4M       512K     301222      31.0M      17.9M     37%      40
"""
HEAP = """Process:         LongroadWidget [4242]
Path:            /Users/roger/Library/LongroadWidget
All zones: 301222 nodes (32505856 bytes)

   COUNT      BYTES       AVG   CLASS_NAME                                        TYPE    BINARY
   =====      =====       ===   ==========                                        ====    ======
  120000    9000000      75.0   non-object
      41   12582912  306900.3   CFData                                            ObjC    CoreFoundation
    9000    2097152     233.0   SwiftUI.Text.Storage._SwiftObject                 Swift   SwiftUI
"""


class FakeRun:
    def __init__(self, now="18.4M", peak="21.2M", vmmap_ok=True, footprint="LongroadWidget [4242]: 64-bit    Footprint: 17 MB",
                 summary="", heap=None):
        self.summary, self.heap = summary, heap
        self.now, self.peak, self.vmmap_ok, self.footprint, self.calls = now, peak, vmmap_ok, footprint, []

    def __call__(self, command, capture_output, text, timeout):
        self.calls.append(command[0])
        if command[0] == "ps":
            return subprocess.CompletedProcess(command, 0, PS, "")
        if command[0] == "vmmap":
            if not self.vmmap_ok:
                return subprocess.CompletedProcess(command, 1, "", "vmmap: no permission")
            return subprocess.CompletedProcess(command, 0, VMMAP.format(path=APPEX, now=self.now, peak=self.peak) + self.summary, "")
        if command[0] == "heap":
            if self.heap is None:
                raise FileNotFoundError("heap")
            return subprocess.CompletedProcess(command, 0, self.heap, "")
        return subprocess.CompletedProcess(command, 0, self.footprint, "")


class Parsing(unittest.TestCase):
    def test_only_this_simulators_widget_extension(self):
        self.assertEqual(memory.widget_pids(UDID, PS), [4242])
        self.assertEqual(memory.widget_pids("no-such", PS), [])

    def test_vmmap_footprint_and_peak_in_any_unit(self):
        self.assertEqual(memory.parse_vmmap(VMMAP.format(path="x", now="18.4M", peak="1.5G")),
                         {"footprint": int(18.4 * MB), "peak": int(1.5 * 1024 * MB)})
        self.assertEqual(memory.parse_vmmap(VMMAP.format(path="x", now="900K", peak="20MB"))["footprint"], 900 * 1024)
        self.assertEqual(memory.parse_vmmap("nothing here"), {"footprint": None, "peak": None})

    def test_where_the_memory_is_by_region_zone_and_class_and_no_path_in_it(self):
        said = memory.regions(UDID, FakeRun(now="66.3M", peak="72.3M", summary=SUMMARY, heap=HEAP))
        lines = said.splitlines()
        self.assertEqual(lines[0], "footprint 66.3 MB, peak 72.3 MB")
        held = lines[2:6]
        self.assertEqual([line.split(None, 1)[1] for line in held], ["MALLOC_SMALL", "MALLOC_LARGE", "CG image", "mapped file"])
        self.assertEqual([line.split()[0] for line in held], ["29.9", "19.0", "3.5", "0.0"], "dirty and swapped, largest first")
        self.assertIn("  DefaultMallocZone_0x104a88000     140.0M      48.7M", said)
        classes = lines[lines.index("classes on the heap, by their bytes (MB, how many, class):") + 1:]
        self.assertEqual([line.split(None, 2)[2] for line in classes],
                         ["CFData", "non-object", "SwiftUI.Text.Storage._SwiftObject"])
        self.assertNotIn("/Users", said)

    def test_where_the_memory_is_when_nothing_can_be_read(self):
        self.assertEqual(memory.regions("no-such", FakeRun()), "no LongroadWidget process\n")
        said = memory.regions(UDID, FakeRun(heap="heap[7]: a new shape\n  Path: /Users/roger/x\nCOUNT IS NOW A WORD\n"))
        self.assertNotIn("roger", said)
        self.assertIn("  COUNT IS NOW A WORD", said, "a table of another shape goes in as it came")
        self.assertIn("  not read", memory.regions(UDID, FakeRun()))

    def test_the_kept_timelines_by_size_with_what_is_in_them_and_no_path_of_the_macs(self):
        with tempfile.TemporaryDirectory() as folder:
            devices = Path(folder)
            self.assertEqual(memory.archives(UDID, devices), "no timeline is kept (no file under com.apple.chrono)\n")
            kept = devices / UDID / "data/Containers/Data/PluginKitPlugin/AB-12/SystemData/com.apple.chrono/timelines"
            (kept / "com.longroad.app.widget.drawn-prototype").mkdir(parents=True)
            (kept / "com.longroad.app.widget.touch-test").mkdir()
            small = kept / "com.longroad.app.widget.drawn-prototype" / "systemSmall--1.chrono-timeline"
            small.write_bytes(b"x" * MB + memory.MARKS["png"] * 2 + b"LRDrawnLifeChildSeat0-Regular")
            (kept / "com.longroad.app.widget.touch-test" / "systemSmall--1.chrono-timeline").write_bytes(b"bvx2" + b"y" * 3 * MB)
            (kept / "empty").write_bytes(b"")
            (devices / UDID / "data" / "another.png").write_bytes(memory.MARKS["png"])
            said = memory.archives(UDID, devices)
        lines = said.splitlines()
        self.assertEqual(lines[0], "4.00 MB in 2 files; MB, what is in it, name:")
        self.assertEqual(lines[1], "    3.00  begins 6276783279797979  timelines/com.longroad.app.widget.touch-test/systemSmall--1.chrono-timeline")
        self.assertEqual(lines[2], "    1.00  2 png, 1 font names  "
                                   "timelines/com.longroad.app.widget.drawn-prototype/systemSmall--1.chrono-timeline")
        self.assertNotIn(folder, said)

    def test_how_many_timelines_were_drawn_to_their_end(self):
        self.assertEqual(memory.given("", ""), "TIMELINES NOT READ: the widget's log names none")
        begins = "2026-12-30 09:10:11.123 Df LongroadWidget[1:2] [com.longroad.app.widget:drawn-figure-requests] "
        him, test = "com.longroad.app.widget.drawn-prototype.small", "com.longroad.app.widget.words-test.small"
        log = [
            f"timeline {him}: 14 entries, starts still, whole, in 52 ms", f"drawn {him}: 14 of 14 entries, 1016 texts, he moves, after 1380 ms",
            f"timeline {him}: 13 entries, moves at once, whole, in 12 ms", f"timeline {him}: 13 entries, moves at once, whole, in 12 ms",
            f"drawn {him}: 13 of 13 entries, 1104 texts, he moves, after 910 ms", f"placeholder {test} in 4 ms",
        ]
        archives = ("7.10 MB in 3 files; MB, what is in it, name:\n"
                    "    4.02  8 png, 51 font names  timelines/com.longroad.app.widget.drawn-prototype/systemSmall----164.33w.chrono-timeline\n"
                    "    0.60  5 png, 3 font names  placeholders/com.longroad.app.widget.drawn-prototype/systemSmall----164.33w.chrono-timeline\n")
        self.assertEqual(memory.given("\n".join(begins + line for line in log), archives),
                         "TIMELINES DRAWN TO THEIR END: drawn-prototype.small 2 of 3 (at most 1104 texts and 1380 ms, he moves, 4.02 MB kept)")
        log.append(f"timeline {test}: 14 entries, moves at once, whole, in 5 ms")
        self.assertEqual(memory.given("\n".join(begins + line for line in log), ""),
                         "TIMELINES NOT DRAWN TO THEIR END: drawn-prototype.small 2 of 3 (at most 1104 texts and 1380 ms, he moves); "
                         "words-test.small 0 of 1")

    def test_footprint_as_the_fallback(self):
        self.assertEqual(memory.parse_footprint("LongroadWidget [1]: 64-bit    Footprint: 17 MB (16384 bytes per page)"),
                         {"footprint": 17 * MB, "peak": None})
        readings = memory.sample(UDID, run=FakeRun(vmmap_ok=False))
        self.assertEqual(readings, [{"footprint": 17 * MB, "peak": None, "pid": 4242, "tool": "footprint"}])
        readings = memory.sample(UDID, run=FakeRun())
        self.assertEqual(readings[0]["tool"], "vmmap")
        self.assertEqual(readings[0]["peak"], int(21.2 * MB))


class Summary(unittest.TestCase):
    @staticmethod
    def samples(values, peak=None):
        out = []
        for label, value in values:
            readings = [] if value is None else [{"pid": 1, "footprint": int(value * MB), "peak": int((peak or value) * MB),
                                                  "tool": "vmmap"}]
            out.append({"label": label, "readings": readings})
        return out

    def test_within_budget_with_its_peak_steady_and_rounds(self):
        found = memory.summarize(self.samples([("placed", 15), ("render-1-dark", 16), ("render-1-dark-later", 15.5),
                                               ("render-2-light", 16.5), ("render-2-light-later", 16)], peak=20))
        self.assertTrue(found["ok"])
        self.assertEqual((found["peakMb"], found["steadyMb"]), (20.0, 16.0))
        self.assertEqual(found["renderRoundsMb"], [16.0, 15.5, 16.5, 16.0])
        self.assertEqual(found["growthMb"], 0.0)
        self.assertIn("MEMORY OK", found["line"])
        self.assertNotIn("GROWS", found["line"])

    def test_over_budget_fails_and_growth_is_said(self):
        found = memory.summarize(self.samples([("render-1", 52), ("render-2", 55), ("render-3", 59)]))
        self.assertFalse(found["ok"])
        self.assertIn("OVER BUDGET", found["line"])
        self.assertIn("GROWS 7.0 MB", found["line"])
        self.assertTrue(memory.summarize(self.samples([("render-1", 25)]), budget_mb=30)["ok"])

    def test_no_process_is_not_measured_and_does_not_fail(self):
        found = memory.summarize(self.samples([("placed", None), ("render-1", None)]))
        self.assertTrue(found["ok"])
        self.assertFalse(found["measured"])
        self.assertIn("NOT MEASURED", found["line"])

    def test_the_command_line(self):
        folder = Path(tempfile.mkdtemp(prefix="widget-sim-memory-"))
        self.addCleanup(shutil.rmtree, folder, True)
        log = folder / "samples.jsonl"
        log.write_text("\n".join(json.dumps(s) for s in self.samples([("placed", 60)])) + "\n")
        self.assertEqual(memory.main(["report", str(log), "--json", str(folder / "memory.json")]), 3)
        self.assertFalse(json.loads((folder / "memory.json").read_text())["ok"])
        self.assertEqual(memory.main(["report", str(log), "--budget-mb", "62"]), 0)
        self.assertEqual(memory.main(["report", str(folder / "none.jsonl")]), 0)
        self.assertEqual(memory.BUDGET_MB, 58.0)


if __name__ == "__main__":
    unittest.main(verbosity=1)
