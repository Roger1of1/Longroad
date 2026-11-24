#!/usr/bin/env python3
"""Tests for tools/widget-sim-check/film.py and tools/widget-sim-check.sh (20 November 2026, review B-24 and B-25), on Linux:
film.py with a stand-in for subprocess.run and the clock, and the whole script with stand-ins for the Mac's tools (uname, xcrun,
xcodebuild, sips, open, sleep) that film a synthetic Home Screen of two drawn widgets. They check that the script exits 0 only
when both widgets move, change action and show the figure in every screenshot, 3 when the check fails (0 with --report-only), 1
when a step fails (a 2x screen, a failed UI test); that a screenshot that hangs is stopped and the run goes on; and that every
exit clears the status bar's override and leaves no BMP behind.

    python3 -I tools/widget-sim-check/tests/test_script.py
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
TOOL = HERE.parent
ROOT = TOOL.parent.parent
sys.path.insert(0, str(TOOL))
import analyze  # noqa: E402
import film  # noqa: E402


class FakeRun:
    """subprocess.run for film.py: writes the screenshot after `takes` seconds of the fake clock, or hangs (a timeout) or fails
    for the indices given."""

    def __init__(self, clock: "FakeClock", takes: float = 0.3, hang: tuple = (), fail: tuple = ()):
        self.clock, self.takes, self.hang, self.fail, self.calls = clock, takes, hang, fail, 0

    def __call__(self, command, capture_output, text, timeout):
        index, path = self.calls, Path(command[-1])
        self.calls += 1
        if index in self.hang:
            path.write_bytes(b"BM half")
            self.clock.now += timeout
            raise subprocess.TimeoutExpired(command, timeout)
        self.clock.now += self.takes
        if index in self.fail:
            return subprocess.CompletedProcess(command, 1, "", "Invalid device state")
        path.write_bytes(b"BM")
        return subprocess.CompletedProcess(command, 0, "", "")


class FakeClock:
    def __init__(self):
        self.now = 1000.0
        self.slept: list[float] = []

    def time(self) -> float:
        return self.now

    def sleep(self, seconds: float) -> None:
        self.slept.append(round(seconds, 6))
        self.now += seconds


class Film(unittest.TestCase):

    def film(self, **options):
        folder = Path(tempfile.mkdtemp(prefix="widget-sim-film-"))
        self.addCleanup(shutil.rmtree, folder, True)
        clock = FakeClock()
        run = FakeRun(clock, options.pop("takes", 0.3), options.pop("hang", ()), options.pop("fail", ()))
        taken = film.film("UDID", folder, run=run, clock=clock.time, sleep=clock.sleep, **options)
        return folder, taken, clock

    def test_screenshots_one_after_another_with_their_times(self):
        folder, taken, clock = self.film(shots=5, interval=0.5, takes=0.2)
        self.assertEqual([t["file"] for t in taken], [f"shot-{i:03d}.bmp" for i in range(5)])
        self.assertTrue(all(t["ok"] for t in taken))
        self.assertEqual(clock.slept, [0.3] * 4, "the next starts interval after the last started; no wait after the last")
        self.assertEqual([round(t["before"] - 1000, 3) for t in taken], [0, 0.5, 1.0, 1.5, 2.0])
        self.assertEqual(json.loads((folder / "times.json").read_text())["shots"], taken)

    def test_a_slow_screenshot_is_not_waited_after(self):
        _, _, clock = self.film(shots=3, interval=0.25, takes=0.3)
        self.assertEqual(clock.slept, [])

    def test_a_screenshot_that_hangs_is_stopped_and_its_half_file_removed(self):
        folder, taken, _ = self.film(shots=4, interval=0, hang=(1,), timeout=20)
        self.assertEqual([t["ok"] for t in taken], [True, False, True, True])
        self.assertIn("no screenshot after 20 s", taken[1]["error"])
        self.assertFalse((folder / "shot-001.bmp").exists())
        self.assertEqual(round(taken[1]["after"] - taken[1]["before"], 3), 20)

    def test_three_failures_in_a_row_end_the_run(self):
        _, taken, _ = self.film(shots=10, interval=0, fail=(2, 3, 4))
        self.assertEqual(len(taken), 5)
        self.assertIn("Invalid device state", taken[-1]["error"])

    def test_seconds_film_until_the_time_is_up(self):
        _, taken, _ = self.film(seconds=3, interval=0, takes=0.5)
        self.assertEqual(len(taken), 6)

    def test_shots_or_seconds_not_both(self):
        with self.assertRaises(ValueError):
            film.film("UDID", Path(tempfile.gettempdir()), shots=3, seconds=3)


# The synthetic Home Screen: 100 x 100 pt at 3x, two 40 x 60 pt widgets (the UI test's RECT lines), each a sky, a ground band,
# the diagnostic line's band at its bottom, and a dark figure of the given width and height standing on the ground.
SCREEN_PT = 100
SCALE = 3
WIDGETS = {"motion-test": (5, 20, 40, 60), "prototype": (55, 20, 40, 60)}
WALK = [(12 if i % 2 else 7, 20) for i in range(10)]
FILM = WALK + [(6, 20)] * 10 + [(6, 28)] * 10 + WALK        # walk, stop, arms up, walk: 40 screenshots 0.1 s apart


def home_screen(motion: tuple, prototype: tuple):
    figures = {"motion-test": motion, "prototype": prototype}

    def pixel(x: int, y: int):
        px, py = x / SCALE, y / SCALE
        for tag, (wx, wy, ww, wh) in WIDGETS.items():
            if wx <= px < wx + ww and wy <= py < wy + wh:
                inside_y = py - wy
                if inside_y >= wh * (1 - analyze.DIAGNOSTIC_SHARE):
                    return (250, 250, 250) if int(px) % 3 else (0, 0, 0)
                width, height = figures[tag]
                if 20 <= px - wx < 20 + width and 46 - height <= inside_y < 46:
                    return (60, 40, 30)
                if inside_y >= 46:
                    return (110, 140, 90)
                return (180 - int(inside_y), 200 - int(inside_y), 240)
        return (40, 60, 120)
    return pixel


STUBS = {
    "uname": "#!/bin/sh\necho Darwin\n",
    "open": "#!/bin/sh\nexit 0\n",
    "sleep": "#!/bin/sh\nexit 0\n",          # the script's settling pauses; film.py's own waits are Python's
    "sips": '#!/bin/sh\n# sips -s format png IN --out OUT\ncp "$4" "$6"\n',
    # The widget extension's memory (memory.py): a LongroadWidget process of the fake simulator when ps.txt says so.
    "ps": '#!/bin/sh\n[ ! -f "$FAKE_STATE/ps.txt" ] || cat "$FAKE_STATE/ps.txt"\n',
    "vmmap": '#!/bin/sh\necho "vmmap $*" >> "$FAKE_STATE/vmmap.log"\ncat "$FAKE_STATE/vmmap.txt"\n',
    "xcodebuild": ('#!/bin/sh\necho "$*" >> "$FAKE_STATE/xcodebuild.log"\ncat "$FAKE_STATE/ui-steps.txt"\n'
                   'exit "$(cat "$FAKE_STATE/xcodebuild-status")"\n'),
    "xcrun": r'''#!/bin/bash
echo "$*" >> "$FAKE_STATE/xcrun.log"
case "$1 $2" in
  "simctl list") cat "$FAKE_STATE/devices.json" ;;
  "simctl spawn") [ "$4 $5" != "defaults read" ] || printf '(\n    en\n)\n' ;;
  "simctl io")
    if [ "$5" = --type=bmp ]; then
      n=$(cat "$FAKE_STATE/count" 2>/dev/null || echo 0)
      echo $((n + 1)) > "$FAKE_STATE/count"
      [ ! -f "$FAKE_STATE/hang-$n" ] || exec "$REAL_SLEEP" 30
      frame="$FAKE_STATE/frames/$n.bmp"
      [ -f "$frame" ] || frame="$FAKE_STATE/frames/last.bmp"
      cp "$frame" "$6"
    else
      : > "$6"
    fi
    ;;
esac
exit 0
''',
}


class Script(unittest.TestCase):
    """tools/widget-sim-check.sh end to end, with stand-ins for the Mac's tools."""

    pictures: dict = {}

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="widget-sim-script-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        repo = self.tmp / "repo"
        (repo / "tools" / "widget-sim-check").mkdir(parents=True)
        shutil.copy(ROOT / "tools" / "widget-sim-check.sh", repo / "tools")
        for name in ("analyze.py", "film.py", "memory.py"):
            shutil.copy(TOOL / name, repo / "tools" / "widget-sim-check")
        (repo / "tools" / "generate-project.sh").write_text("#!/bin/sh\nexit 0\n")
        (repo / "tools" / "generate-project.sh").chmod(0o755)
        (repo / "Widget" / "DrawnFigure").mkdir(parents=True)
        shutil.copy(ROOT / "Widget" / "DrawnFigure" / "drawn-loops.json", repo / "Widget" / "DrawnFigure")
        self.script = repo / "tools" / "widget-sim-check.sh"
        self.state = self.tmp / "state"
        (self.state / "frames").mkdir(parents=True)
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir()
        for name, body in STUBS.items():
            (bin_dir / name).write_text(body)
            (bin_dir / name).chmod(0o755)
        devices = {"devices": {"iOS-26-2": [{"name": "Longroad Widget Check", "udid": "FAKE-UDID", "state": "Booted",
                                              "isAvailable": True}]}, "devicetypes": [], "runtimes": []}
        (self.state / "devices.json").write_text(json.dumps(devices))
        (self.state / "xcodebuild-status").write_text("0\n")
        self.ui_steps(3.0)
        self.env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}", FAKE_STATE=str(self.state),
                        REAL_SLEEP=shutil.which("sleep"), WIDGET_SIM_OUT=str(self.tmp / "out"))

    def ui_steps(self, scale: float, found=("motion-test", "prototype")):
        lines = ["[widget-sim] step 01: home", f"[widget-sim] SCREEN {SCREEN_PT} {SCREEN_PT} {scale} 300 300"]
        for tag, rect in WIDGETS.items():
            lines.append(f"[widget-sim] RECT {tag} " + (" ".join(map(str, rect)) if tag in found else "unknown"))
        (self.state / "ui-steps.txt").write_text("\n".join(lines) + "\n")

    def frames(self, motion: list, prototype: list | None = None):
        prototype = prototype or motion
        for i, pair in enumerate(zip(motion, prototype)):
            path = self.state / "frames" / f"{i}.bmp"
            if pair not in self.pictures:
                analyze.write_bmp(path, SCREEN_PT * SCALE, SCREEN_PT * SCALE, home_screen(*pair))
                self.pictures[pair] = path.read_bytes()
            path.write_bytes(self.pictures[pair])
        shutil.copy(self.state / "frames" / f"{len(motion) - 1}.bmp", self.state / "frames" / "last.bmp")

    def run_script(self, *options, shots: int = len(FILM)):
        command = ["bash", str(self.script), "--no-erase", "--shots", str(shots), "--interval", "0.1", *options]
        done = subprocess.run(command, env=self.env, capture_output=True, text=True, timeout=300)
        return done, self.tmp / "out"

    def assert_cleaned_up(self, out: Path):
        self.assertIn("simctl status_bar FAKE-UDID clear", (self.state / "xcrun.log").read_text())
        self.assertEqual(list((out / "shots").glob("*.bmp")), [], "no BMP left behind")

    def test_two_widgets_that_move_and_change_action_pass(self):
        self.frames(FILM)
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("CHECK PASSED", done.stdout.strip().splitlines()[-1])
        self.assertEqual(len(list((out / "shots").glob("shot-*.png"))), len(FILM))
        self.assertEqual(len(json.loads((out / "shots" / "times.json").read_text())["shots"]), len(FILM))
        self.assert_cleaned_up(out)

    def widget_process(self, now: str, peak: str):
        appex = "/Users/x/Library/Developer/CoreSimulator/Devices/FAKE-UDID/data/Longroad.app/PlugIns/LongroadWidget.appex/LongroadWidget"
        (self.state / "ps.txt").write_text(f"  77 {appex}\n")
        (self.state / "vmmap.txt").write_text(f"Physical footprint:  {now}\nPhysical footprint (peak):  {peak}\n")

    def test_the_widget_extensions_memory_is_read_and_within_budget_passes(self):
        self.frames(FILM)
        self.widget_process("17.5M", "21.0M")
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("MEMORY OK: the widget extension's peak 21.0 MB, steady 17.5 MB", done.stdout)
        summary = json.loads((out / "memory.json").read_text())
        self.assertEqual(len(summary["renderRoundsMb"]), 8, "four renders, two readings each")
        self.assertIn("simctl ui FAKE-UDID appearance dark", (self.state / "xcrun.log").read_text())
        self.assertIn("vmmap --summary 77", (self.state / "vmmap.log").read_text())

    def test_the_widget_extensions_memory_over_its_budget_fails_with_3(self):
        self.frames(FILM)
        self.widget_process("22.0M", "27.5M")
        done, out = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("MEMORY OVER BUDGET", done.stdout)
        self.assertIn("CHECK FAILED: the widget extension's memory is over its budget", done.stdout.strip().splitlines()[-1])
        self.assert_cleaned_up(out)

    def test_a_blank_frame_fails_with_3(self):
        prototype = list(FILM)
        prototype[25] = (0, 0)
        self.frames(FILM, prototype)
        done, out = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("CHECK FAILED: prototype: 1 blank screenshot(s), at [25]", done.stdout)
        self.assert_cleaned_up(out)

    def test_a_widget_the_ui_test_did_not_find_fails(self):
        self.frames(FILM[:8])
        self.ui_steps(3.0, found=("motion-test",))
        done, _ = self.run_script(shots=8)
        self.assertEqual(done.returncode, 3, done.stderr[-2000:])
        self.assertIn("prototype: not found by the UI test", done.stdout)

    def test_without_the_ui_test_nothing_is_judged(self):
        self.frames(FILM[:6])
        done, _ = self.run_script("--skip-test", shots=6)
        self.assertEqual(done.returncode, 3, done.stderr[-2000:])
        self.assertFalse((self.state / "xcodebuild.log").exists())
        (self.state / "count").unlink()
        self.env["WIDGET_SIM_OUT"] = str(self.tmp / "out-skip-report-only")
        done, _ = self.run_script("--skip-test", "--report-only", shots=6)
        self.assertEqual(done.returncode, 0, done.stderr[-2000:])

    def test_a_screenshot_that_hangs_is_stopped_and_the_run_goes_on(self):
        self.frames(FILM[:6])
        (self.state / "hang-2").write_text("")
        self.env["WIDGET_SIM_SHOT_TIMEOUT"] = "1"
        done, out = self.run_script("--report-only", shots=6)
        self.assertEqual(done.returncode, 0, done.stdout[-2000:] + done.stderr[-2000:])
        taken = json.loads((out / "shots" / "times.json").read_text())["shots"]
        self.assertEqual([t["ok"] for t in taken], [True, True, False, True, True, True])
        self.assertIn("no screenshot after 1 s", taken[2]["error"])
        self.assert_cleaned_up(out)

    def test_a_2x_screen_is_refused(self):
        self.frames(FILM[:4])
        self.ui_steps(2.0)
        done, out = self.run_script(shots=4)
        self.assertEqual(done.returncode, 1)
        self.assertIn("baked for 3x", done.stderr)
        self.assertFalse((self.state / "count").exists(), "nothing filmed")
        self.assertIn("simctl status_bar FAKE-UDID clear", (self.state / "xcrun.log").read_text())

    def test_a_failed_ui_test_stops_the_run_and_still_cleans_up(self):
        self.frames(FILM[:4])
        (self.state / "xcodebuild-status").write_text("65\n")
        done, out = self.run_script(shots=4)
        self.assertEqual(done.returncode, 1)
        self.assertIn("xcodebuild exit 65", done.stderr)
        self.assert_cleaned_up(out)

    def test_usage_errors_exit_2(self):
        done = subprocess.run(["bash", str(self.script), "--shots"], env=self.env, capture_output=True, text=True)
        self.assertEqual(done.returncode, 2)
        done = subprocess.run(["bash", str(self.script), "--frobnicate"], env=self.env, capture_output=True, text=True)
        self.assertEqual(done.returncode, 2)


if __name__ == "__main__":
    unittest.main(verbosity=1)
