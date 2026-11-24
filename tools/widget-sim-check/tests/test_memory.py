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


class FakeRun:
    def __init__(self, now="18.4M", peak="21.2M", vmmap_ok=True, footprint="LongroadWidget [4242]: 64-bit    Footprint: 17 MB"):
        self.now, self.peak, self.vmmap_ok, self.footprint, self.calls = now, peak, vmmap_ok, footprint, []

    def __call__(self, command, capture_output, text, timeout):
        self.calls.append(command[0])
        if command[0] == "ps":
            return subprocess.CompletedProcess(command, 0, PS, "")
        if command[0] == "vmmap":
            if not self.vmmap_ok:
                return subprocess.CompletedProcess(command, 1, "", "vmmap: no permission")
            return subprocess.CompletedProcess(command, 0, VMMAP.format(path=APPEX, now=self.now, peak=self.peak), "")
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
        found = memory.summarize(self.samples([("render-1", 18), ("render-2", 21), ("render-3", 25)]))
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
        log.write_text("\n".join(json.dumps(s) for s in self.samples([("placed", 30)])) + "\n")
        self.assertEqual(memory.main(["report", str(log), "--json", str(folder / "memory.json")]), 3)
        self.assertFalse(json.loads((folder / "memory.json").read_text())["ok"])
        self.assertEqual(memory.main(["report", str(log), "--budget-mb", "32"]), 0)
        self.assertEqual(memory.main(["report", str(folder / "none.jsonl")]), 0)
        self.assertEqual(memory.BUDGET_MB, 24.0)


if __name__ == "__main__":
    unittest.main(verbosity=1)
