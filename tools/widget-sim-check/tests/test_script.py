#!/usr/bin/env python3
"""Tests for tools/widget-sim-check/film.py and tools/widget-sim-check.sh (20 November 2026, review B-24 and B-25), on Linux:
film.py with a stand-in for subprocess.run and the clock, and the whole script with stand-ins for the Mac's tools (uname, xcrun,
xcodebuild, sips, open, sleep) that film a synthetic Home Screen of two drawn widgets. They check that the script exits 0 only
when the touch test moves and both widgets show the figure in every screenshot, 3 when the check fails (0 with --report-only), 1
when a step fails (a 2x screen, a failed UI test); that a screenshot that hangs is stopped and the run goes on; and that every
exit clears the status bar's override and leaves no BMP behind. Since 26 November 2026 also the first seconds after Add Widget
(first_frames.py, on the UI test's exported attachments): a widget that settles on its picture passes, a grey box among them
fails with 3, and a UI test that filmed nothing is said and fails nothing. Since 28 November 2026 also the T7's build volume
(tools/mac-build-volume.sh, a stand-in here): checked after the build lock, it holds the build cache when it can be had, and a
variable pointing into it when it cannot stops the check before anything starts. Since 25 December 2026 also the touches (a second UI
test): three that hold are said with their times and with the control that took each (the widget's log), one that does not fails with 3,
and so does a second test that ends before it could touch, each after the film has been judged. Since 28 December 2026 also his picture
taken apart under the control (a third): the ways of it in which he answered, the app opened or nothing came of the touch, in one line
which fails nothing, and what the system said meanwhile, cut to the touches. Since 2 January 2027 also the movies (its own tests are in
test_recording.py, whose made-up runs are read here instead of a movie): recorded round each step, ended, read, judged and said; somebody who stands
still out walking for three seconds fails with 3, a shorter stop is said and keeps the movies; what cannot be recorded, compiled or read fails nothing.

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
sys.path.insert(0, str(HERE))
import analyze  # noqa: E402
import film  # noqa: E402
import test_recording as made_up  # noqa: E402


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
WIDGETS = {"touch-test": (5, 20, 40, 60), "prototype": (55, 20, 40, 60)}
WALK = [(12 if i % 2 else 7, 20) for i in range(10)]
FILM = WALK + [(6, 20)] * 10 + [(6, 28)] * 10 + WALK        # walk, stop, arms up, walk: 40 screenshots 0.1 s apart


def home_screen(motion: tuple, prototype: tuple):
    figures = {"touch-test": motion, "prototype": prototype}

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
    # The script's settling pauses; film.py's own waits are Python's. Of the movies' it is a real one, if a short one.
    "sleep": '#!/bin/sh\n[ "$1" != 0.5 ] || exec "$REAL_SLEEP" 0.1\nexit 0\n',
    "sips": '#!/bin/bash\n# sips <options> IN --out OUT\ncp "${@:$#-2:1}" "${@:$#}"\n',
    # The widget extension's memory (memory.py): a LongroadWidget process of the fake simulator when ps.txt says so.
    "ps": '#!/bin/sh\n[ ! -f "$FAKE_STATE/ps.txt" ] || cat "$FAKE_STATE/ps.txt"\n',
    "vmmap": '#!/bin/sh\necho "vmmap $*" >> "$FAKE_STATE/vmmap.log"\ncat "$FAKE_STATE/vmmap.txt"\n',
    # The result bundle, when the fake UI test kept attachments (the first seconds' screenshots, FAKE_STATE/attachments).
    # The second UI test, the touches, says what touches.txt says and ends with touches-status; the third says what it was asked for.
    "xcodebuild": ('#!/bin/sh\necho "$*" >> "$FAKE_STATE/xcodebuild.log"\n'
                   'prev=""\nfor a in "$@"; do\n'
                   '  [ "$prev" != -resultBundlePath ] || [ ! -d "$FAKE_STATE/attachments" ] || mkdir -p "$a"\n'
                   '  prev=$a\ndone\n'
                   'case "$*" in *testTouchHim*) cat "$FAKE_STATE/touches.txt"; exit "$(cat "$FAKE_STATE/touches-status")" ;;\n'
                   '  *testFilmTheScenes*) echo "[widget-sim] asked for $TEST_RUNNER_LONGROAD_WIDGET_SCENES"; exit 0 ;;\nesac\n'
                   'cat "$FAKE_STATE/ui-steps.txt"\n'
                   'exit "$(cat "$FAKE_STATE/xcodebuild-status")"\n'),
    "xcrun": r'''#!/bin/bash
echo "$*" >> "$FAKE_STATE/xcrun.log"
case "$1 $2" in
  "simctl list") cat "$FAKE_STATE/devices.json" ;;
  "xcresulttool export") [ ! -d "$FAKE_STATE/attachments" ] || cp -R "$FAKE_STATE/attachments/." "$7" ;;
  "simctl spawn")
    [ "$4 $5" != "defaults read" ] || printf '(\n    en\n)\n'
    [ "$4 $5" != "log show" ] || [ ! -f "$FAKE_STATE/widget-log.txt" ] || cat "$FAKE_STATE/widget-log.txt"
    ;;
  "--sdk macosx")
    [ ! -f "$FAKE_STATE/no-compiler" ] || exit 1
    cp "$FAKE_STATE/read-recording" "${@:$#}"
    ;;
  "simctl io")
    if [ "$4" = recordVideo ]; then
      [ ! -f "$FAKE_STATE/no-movie" ] || { echo "Unable to record"; exit 1; }
      trap 'echo "a movie" > "${@:$#}"; echo "ended ${@:$#}" >> "$FAKE_STATE/xcrun.log"; exit 0' INT
      echo "Recording started"
      while :; do "$REAL_SLEEP" 0.05; done
    elif [ "$5" = --type=bmp ]; then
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


# In the place of read-recording: the made-up pictures of a movie (test_recording.py), and when that movie began.
READER = r'''#!/bin/bash
name=${2##*/film-}
[ -d "$FAKE_STATE/movie-$name" ] || { echo "read-recording: $1 has no pictures" >&2; exit 1; }
cp "$FAKE_STATE/movie-$name"/film-* "$FAKE_STATE/movie-$name"/*.mov.json "$(dirname "$2")"
echo "240 pictures in 24 s"
'''


# The first seconds after Add Widget (26 November 2026): the new widget fills the screen in edit mode (FIRST_RECT, points), so
# first_frames.py has room for its corners and its flat-block test; its picture is a sky, a short ground line and, by kind, a
# figure in four colours, a flat grey block where the figure stands (an image WidgetKit masked), or nothing at all.
FIRST_RECT = (0, 0, 100, 100)


def first_screen(kind: str):
    colours = ((60, 40, 30), (150, 60, 50), (40, 90, 70), (200, 170, 60))

    def pixel(x: int, y: int):
        px, py = x / SCALE, y / SCALE
        if kind == "nothing":
            return (22, 24, 32)
        if py >= 88:
            return (245, 245, 245) if int(px) % 3 else (0, 0, 0)
        if 30 <= px < 70 and 75 <= py < 76:
            return (90, 100, 80)
        if kind == "box" and 36 <= px < 64 and 34 <= py < 75:
            return (120, 120, 120)
        if kind == "picture" and 40 <= px < 60 and 34 <= py < 75:
            return colours[(int(px) // 3 + int(py) // 3) % 4]
        return (180 - int(py), 200 - int(py), 240)
    return pixel


class Script(unittest.TestCase):
    """tools/widget-sim-check.sh end to end, with stand-ins for the Mac's tools."""

    pictures: dict = {}
    first_pictures: dict = {}

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="widget-sim-script-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)
        repo = self.tmp / "repo"
        (repo / "tools" / "widget-sim-check").mkdir(parents=True)
        shutil.copy(ROOT / "tools" / "widget-sim-check.sh", repo / "tools")
        for name in ("analyze.py", "film.py", "memory.py", "first_frames.py", "record.py", "recording.py", "read-recording.swift"):
            shutil.copy(TOOL / name, repo / "tools" / "widget-sim-check")
        (repo / "tools" / "generate-project.sh").write_text("#!/bin/sh\nexit 0\n")
        (repo / "tools" / "generate-project.sh").chmod(0o755)
        # The Mac's disk room (tools/mac-disk-room.sh, which the script calls since 25 November 2026): enough, as a stand-in, so
        # this test neither reads this machine's free space nor clears anything under its home folder.
        (repo / "tools" / "mac-disk-room.sh").write_text('#!/bin/sh\necho "== $1: room enough (a stand-in)"\n')
        # One build at a time (tools/mac-build-lock.sh, which the script calls since 27 November 2026; its own tests are in
        # tools/mac-build-lock/tests): free, as a stand-in, unless a test says another build holds it.
        (repo / "tools" / "mac-build-lock.sh").write_text(
            '#!/bin/sh\necho lock >> "$FAKE_STATE/order.log"\n'
            'if [ -f "$FAKE_STATE/lock-held" ]; then echo "$1: another Longroad build is running (a stand-in)" >&2;'
            ' exit 1; fi\necho "== $1: holds the build lock (a stand-in)"\n')
        # The T7's build cache volume (tools/mac-build-volume.sh, which the script calls since 28 November 2026; its own tests
        # are in tools/mac-build-volume/tests): not to be had, as a stand-in, so the check uses the home folder, unless a test
        # says the volume is ready (the volume is then a folder under this test's temporary folder, LONGROAD_BUILD_VOLUME).
        (repo / "tools" / "mac-build-volume.sh").write_text(
            '#!/bin/sh\necho volume >> "$FAKE_STATE/order.log"\n'
            'if [ -f "$FAKE_STATE/volume-ready" ]; then echo "== ${1}: the build cache volume is readable (a stand-in)"; exit 0;'
            ' fi\necho "${1}: the build cache volume cannot be used (a stand-in)" >&2\nexit 1\n', encoding="utf-8")
        (repo / "Widget" / "DrawnFigure").mkdir(parents=True)
        # Of the table of his film the script reads how many pixels a point his pictures have.
        (repo / "Widget" / "DrawnFigure" / "drawn-film.json").write_text('{"scale": 3}')
        self.script = repo / "tools" / "widget-sim-check.sh"
        self.state = self.tmp / "state"
        (self.state / "frames").mkdir(parents=True)
        bin_dir = self.tmp / "bin"
        bin_dir.mkdir()
        for name, body in STUBS.items():
            (bin_dir / name).write_text(body)
            (bin_dir / name).chmod(0o755)
        (self.state / "read-recording").write_text(READER)
        (self.state / "read-recording").chmod(0o755)
        devices = {"devices": {"iOS-26-2": [{"name": "Longroad Widget Check", "udid": "FAKE-UDID", "state": "Booted",
                                              "isAvailable": True}]}, "devicetypes": [], "runtimes": []}
        (self.state / "devices.json").write_text(json.dumps(devices))
        (self.state / "xcodebuild-status").write_text("0\n")
        self.ui_steps(3.0)
        self.touches()
        # Without the Longroad variables a Mac round sets (it runs these tests with LONGROAD_DERIVED_DATA on the T7's volume).
        inherited = {key: value for key, value in os.environ.items() if not key.startswith("LONGROAD_")}
        self.volume = self.tmp / "Volumes" / "Longroad Build"
        self.env = dict(inherited, PATH=f"{bin_dir}:{os.environ['PATH']}", FAKE_STATE=str(self.state),
                        REAL_SLEEP=shutil.which("sleep"), WIDGET_SIM_OUT=str(self.tmp / "out"),
                        LONGROAD_BUILD_VOLUME=str(self.volume), WIDGET_SIM_MINUTE="0.2")

    def ui_steps(self, scale: float, found=("touch-test", "prototype"), first: bool = False):
        lines = ["[widget-sim] step 01: home", f"[widget-sim] SCREEN {SCREEN_PT} {SCREEN_PT} {scale} 300 300"]
        if first:
            # Each widget filmed after its Add Widget, standing (in edit mode) where FIRST_RECT says.
            lines += [f"[widget-sim] FIRSTRECT {tag} " + " ".join(map(str, FIRST_RECT)) for tag in WIDGETS]
        for tag, rect in WIDGETS.items():
            lines.append(f"[widget-sim] RECT {tag} " + (" ".join(map(str, rect)) if tag in found else "unknown"))
        (self.state / "ui-steps.txt").write_text("\n".join(lines) + "\n")

    def touches(self, failed: str | None = None, status: int = 0, twice: str | None = None):
        """The second UI test's lines: the three touches, `failed` among them not doing what it should, and what two taps at once came to."""
        said = {"him": "he answers after 480 ms", "again": "he answers after 1310 ms", "beside": "the app opened"}
        lines = [f"[widget-sim] TOUCHED {what} " + ("FAILED: nothing came of it" if what == failed else f"ok: {words}")
                 for what, words in said.items()]
        if twice:
            lines.append(f"[widget-sim] TWICE {twice}")
        (self.state / "touches.txt").write_text("\n".join(["[widget-sim] TOUCHTEST 5 20 40 60", *lines]) + "\n")
        (self.state / "touches-status").write_text(f"{status}\n")

    def first_seconds(self, kinds: dict):
        """The UI test's first-seconds attachments, as BMPs (first_frames.py reads a BMP as it is): `kinds` per widget."""
        folder = self.state / "attachments"
        folder.mkdir(exist_ok=True)
        for tag, shown in kinds.items():
            for number, kind in enumerate(shown):
                path = folder / f"widget_sim_first_{tag}_{number:02d}_{1620 + 250 * number}ms.bmp"
                if kind not in self.first_pictures:
                    analyze.write_bmp(path, SCREEN_PT * SCALE, SCREEN_PT * SCALE, first_screen(kind))
                    self.first_pictures[kind] = path.read_bytes()
                path.write_bytes(self.first_pictures[kind])
        self.ui_steps(3.0, first=True)

    def frames(self, motion: list, prototype: list | None = None):
        prototype = prototype or motion
        for i, pair in enumerate(zip(motion, prototype)):
            path = self.state / "frames" / f"{i}.bmp"
            if pair not in self.pictures:
                analyze.write_bmp(path, SCREEN_PT * SCALE, SCREEN_PT * SCALE, home_screen(*pair))
                self.pictures[pair] = path.read_bytes()
            path.write_bytes(self.pictures[pair])
        shutil.copy(self.state / "frames" / f"{len(motion) - 1}.bmp", self.state / "frames" / "last.bmp")

    def run_script(self, *options, shots: int = len(FILM), movies: bool = False):
        command = ["bash", str(self.script), "--no-erase", "--shots", str(shots), "--interval", "0.1", *([] if movies else ["--skip-movies"]), *options]
        done = subprocess.run(command, env=self.env, capture_output=True, text=True, timeout=300)
        return done, self.tmp / "out"

    def assert_cleaned_up(self, out: Path):
        self.assertIn("simctl status_bar FAKE-UDID clear", (self.state / "xcrun.log").read_text())
        self.assertEqual(list((out / "shots").glob("*.bmp")), [], "no BMP left behind")

    def test_the_drawn_widget_itself_standing_still_fails_with_3(self):
        # From 26 to 29 December 2026 it passed: he waited there without a day. Then he stood still on the phone.
        self.frames(FILM, [(7, 20)] * len(FILM))
        done, out = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("CHECK FAILED: prototype: still (1 distinct picture(s))", done.stdout)
        self.assert_cleaned_up(out)

    def test_both_that_move_pass(self):
        self.frames(FILM)
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("CHECK PASSED", done.stdout.strip().splitlines()[-1])
        self.assertEqual(len(list((out / "shots").glob("shot-*.png"))), len(FILM))
        self.assertEqual(len(json.loads((out / "shots" / "times.json").read_text())["shots"]), len(FILM))
        self.assert_cleaned_up(out)

    def test_the_touches_are_tried_after_the_film_and_said_with_their_times(self):
        self.frames(FILM)
        self.widget_process("17.5M", "21.0M")
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT TOUCHES OK: he answers after 480 ms, he answers after 1310 ms\n", done.stdout)
        report = (out / "report.txt").read_text()
        self.assertIn("TOUCHES OK", report)
        self.assertIn("memory after-the-touches: pid 77: 17.5 MB (peak 21.0) (after the touches: not judged)", report)
        self.assertNotIn("after-the-touches", (out / "memory-samples.jsonl").read_text(), "not among the judged readings")
        self.assertEqual(len((out / "touches.log").read_text().splitlines()), 4)
        calls = (self.state / "xcodebuild.log").read_text().splitlines()
        self.assertEqual(len(calls), 2)
        self.assertIn("WidgetSimCheckTests/testPlaceTheDrawnFigureWidgets", calls[0])
        self.assertIn("WidgetSimCheckTests/testTouchHim", calls[1])
        order = done.stdout
        self.assertLess(order.index("== 3. "), order.index("== 3c. "))
        self.assertLess(order.index("== 3c. "), order.index("== 4. "))

    def film_minute(self, gaps: tuple = ()):
        """Twenty-four seconds of the made-up film for the minute's movie, these of its tenths never shown, and the widgets' log of them."""
        (self.tmp / "repo" / "Widget" / "DrawnFigure" / "drawn-film.json").write_text(json.dumps({"scale": 3, **made_up.film()}))
        folder = self.state / "movie-minute"
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir()
        made = made_up.Made(folder)
        made_up.a_minute(made, made_up.without(*gaps))
        (folder / "ui-test-steps.log").unlink()
        (self.state / "widget-log.txt").write_text("\n".join(made.log) + "\n")

    def test_the_movies_are_recorded_read_judged_and_said(self):
        self.frames(FILM)
        self.film_minute()
        done, out = self.run_script(movies=True)
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT FILM OK: prototype ", done.stdout)
        self.assertIn("touches: nothing to read", done.stdout)
        self.assertIn("FILM OK: prototype ", (out / "report.txt").read_text())
        log = (self.state / "xcrun.log").read_text().splitlines()
        self.assertEqual([line for line in log if "recordVideo" in line or line.startswith("ended ")], [line for name in ("minute", "touches", "scenes") for line in (
            f"simctl io FAKE-UDID recordVideo --codec h264 --force {out}/recording-{name}.mov", f"ended {out}/recording-{name}.mov")],
            "each is ended before the next begins")
        # The third UI test is asked for every pair, then for the heaviest in the medium size; the second is told how long to look away.
        self.assertIn("asked for off.people:6 child.middle:23 ", (out / "scenes.log").read_text())
        calls = (self.state / "xcodebuild.log").read_text().splitlines()
        self.assertEqual([call.split("WidgetSimCheckTests/")[1].split()[0] for call in calls],
                         ["testPlaceTheDrawnFigureWidgets", "testTouchHim", "testFilmTheScenes"])
        self.assertEqual(sorted(path.name for path in out.glob("recording-*.mov")), ["recording-minute.mov"], "the others are large, and the check passed")
        self.assertEqual(list(out.glob("film-*.rgb")), [])
        self.assertEqual(sorted(path.name for path in (out / "evidence").iterdir()),
                         ["recording-entries.jpg", "recording.json", "report.txt", "sheet-prototype.jpg", "timeline-archives.txt"])

    def test_a_film_that_stops_is_said_and_fails_nothing_yet(self):
        self.frames(FILM)
        self.film_minute(gaps=((60, 64), (90, 103)))
        done, out = self.run_script(movies=True)
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        said = "FILM NOT OK (said, holds nothing yet): prototype stands still out walking 2 time(s), 1."
        self.assertIn(f"VERDICT {said}", done.stdout)
        self.assertIn(said, (out / "report.txt").read_text())
        self.assertIn("CHECK PASSED", done.stdout.strip().splitlines()[-1])
        self.assertEqual(sorted(path.name for path in out.glob("recording-*.mov")), ["recording-minute.mov", "recording-scenes.mov", "recording-touches.mov"], "to look at")
        self.assertEqual(sorted(path.name for path in (out / "evidence").iterdir()),
                         ["recording-entries.jpg", "recording.json", "report.txt", "scenes.txt", "sheet-prototype.jpg", "timeline-archives.txt", "widget-log.txt"])

    def test_a_film_that_stands_still_fails_with_3(self):
        self.frames(FILM)
        self.film_minute(gaps=((60, 64), (90, 123)))
        done, out = self.run_script(movies=True)
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT FILM NOT OK: prototype stands still out walking 2 time(s), 3.", done.stdout)
        self.assertIn("CHECK FAILED: the movies show a fault of the film", done.stdout.strip().splitlines()[-1])
        self.assertTrue((out / "recording-scenes.mov").exists(), "to look at")
        evidence = {path.name for path in (out / "evidence").iterdir()}
        self.assertTrue({"recording.json", "recording-entries.jpg"} <= evidence, evidence)
        self.assert_cleaned_up(out)

    def test_movies_that_cannot_be_made_or_read_fail_nothing(self):
        self.frames(FILM)
        self.film_minute()
        for missing, said in (("no-movie", "VERDICT FILM NOT JUDGED: no recording could be read"), ("no-compiler", "VERDICT FILM NOT JUDGED: the movies could not be read")):
            with self.subTest(missing=missing):
                (self.state / missing).write_text("")
                done, out = self.run_script(movies=True)
                self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
                self.assertIn(said, done.stdout)
                (self.state / missing).unlink()
                (self.state / "count").unlink()
                shutil.rmtree(out)

    def test_two_taps_at_once_are_said_and_fail_nothing(self):
        self.frames(FILM)
        for said in ("he answers touch 4", "the app opened"):
            with self.subTest(said=said):
                self.touches(twice=said)
                done, out = self.run_script()
                self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
                line = f"TOUCHES OK: he answers after 480 ms, he answers after 1310 ms; two taps at once: {said}\n"
                self.assertIn(f"VERDICT {line}", done.stdout)
                self.assertIn(line, (out / "report.txt").read_text())
                shutil.rmtree(out)
                (self.state / "count").unlink()

    def test_the_widgets_log_says_which_control_took_each_touch(self):
        self.frames(FILM)
        line = "2026-12-28 22:06:22.368 Df LongroadWidget[24512:76f09f9] [com.longroad.app.widget:drawn-figure-requests] "
        (self.state / "widget-log.txt").write_text("".join(f"{line}{said}\n" for said in (
            "timeline com.longroad.app.widget.words-test.small: 14 entries, moves at once, in 13 ms",
            "touch com.longroad.app.widget.words-test.small through the toggle",
            "touch com.longroad.app.widget.words-test.small through the button")))
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT TIMELINES NOT DRAWN TO THEIR END: words-test.small 0 of 1\n", done.stdout)
        self.assertIn("TIMELINES NOT DRAWN TO THEIR END", (out / "report.txt").read_text())
        said = "TOUCHES OK: he answers after 480 ms, he answers after 1310 ms (through the toggle, button)\n"
        self.assertIn(f"VERDICT {said}", done.stdout)
        self.assertIn(said, (out / "report.txt").read_text())

    def test_a_touch_that_does_nothing_fails_with_3_after_the_film_was_judged(self):
        self.frames(FILM)
        self.touches(failed="again", status=65)
        done, out = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT TOUCHES NOT OK: 2 of 3 held (xcodebuild exit 65): TOUCHED again FAILED: nothing came of it", done.stdout)
        self.assertIn("CHECK FAILED: a touch on the touch test did not do what it should", done.stdout.strip().splitlines()[-1])
        self.assertIn("CHECK PASSED", (out / "report.txt").read_text(), "the film was judged, and held")
        self.assert_cleaned_up(out)

    def test_a_check_that_failed_leaves_what_there_is_to_look_at(self):
        self.frames(FILM)
        self.first_seconds({"touch-test": ["picture"] * 5, "prototype": ["picture"] * 5})
        for number in range(12):
            (self.state / "attachments" / f"widget_sim_touch_him_{number:02d}_{number}ms.png").write_bytes(b"a picture")
        self.widget_process("52.0M", "61.5M")
        done, out = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        left = sorted(path.name for path in (out / "evidence").iterdir())
        self.assertEqual(len([name for name in left if name.startswith("widget_sim_touch_him")]), 6, "the pictures of the touches, six at most")
        self.assertEqual([name for name in left if not name.startswith("widget_sim_touch")], [
            "first-frames.json", "first-prototype.jpg", "first-touch-test.jpg", "memory-regions.txt", "memory.json", "report.txt",
            "sheet-prototype.jpg", "sheet-touch-test.jpg", "timeline-archives.txt", "touches.txt",
            "ui-test-steps.txt"])
        self.assertIn("no timeline is kept", (out / "evidence" / "timeline-archives.txt").read_text())
        self.assertIn("MEMORY OVER BUDGET", (out / "evidence" / "report.txt").read_text())
        self.assertIn("footprint 52.0 MB, peak 61.5 MB", (out / "evidence" / "memory-regions.txt").read_text())

    def test_a_check_that_passed_leaves_its_report(self):
        self.frames(FILM)
        self.first_seconds({"touch-test": ["picture"] * 5, "prototype": ["picture"] * 5})
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertEqual(sorted(path.name for path in (out / "evidence").iterdir()),
                         ["report.txt", "sheet-prototype.jpg", "timeline-archives.txt"])
        self.assertIn("widget prototype", (out / "evidence" / "report.txt").read_text())

    def test_a_touch_test_that_never_touched_fails_with_3(self):
        self.frames(FILM)
        (self.state / "touches.txt").write_text("[widget-sim] FAILED no edit mode\n")
        (self.state / "touches-status").write_text("65\n")
        done, _ = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("TOUCHES NOT OK: 0 of 3 held (xcodebuild exit 65): FAILED no edit mode", done.stdout)

    def test_first_seconds_that_settle_on_the_picture_pass(self):
        self.frames(FILM)
        settles = ["nothing", "nothing", "picture", "picture", "picture", "picture", "picture"]
        self.first_seconds({"touch-test": settles, "prototype": settles})
        done, out = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT FIRST FRAMES CLEAN", done.stdout)
        self.assertIn("first frames prototype: the picture at 2.12 s after Add Widget", done.stdout)
        self.assertIn("CHECK PASSED", done.stdout.strip().splitlines()[-1])
        self.assertTrue((out / "first-touch-test.png").exists())
        self.assertIn("simctl spawn FAKE-UDID log show", (self.state / "xcrun.log").read_text())
        self.assertTrue((out / "widget-log.txt").exists())

    def test_a_box_in_the_first_seconds_fails_with_3(self):
        self.frames(FILM)
        settles = ["nothing", "picture", "picture", "picture", "picture"]
        self.first_seconds({"touch-test": settles, "prototype": ["nothing", "box", "box", "picture", "picture", "picture"]})
        done, out = self.run_script()
        self.assertEqual(done.returncode, 3, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("FIRST FRAMES NOT CLEAN: prototype: 2 box screenshot(s), at [1870, 2120] ms", done.stdout)
        self.assertIn("CHECK FAILED: a widget's first seconds were not a settled picture", done.stdout.strip().splitlines()[-1])
        self.assert_cleaned_up(out)

    def test_a_ui_test_that_filmed_nothing_is_said_and_fails_nothing(self):
        self.frames(FILM)
        done, _ = self.run_script()
        self.assertEqual(done.returncode, 0, done.stdout[-3000:] + done.stderr[-2000:])
        self.assertIn("VERDICT FIRST FRAMES NOT FILMED", done.stdout)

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
        self.widget_process("52.0M", "61.5M")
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
        self.ui_steps(3.0, found=("touch-test",))
        done, _ = self.run_script(shots=8)
        self.assertEqual(done.returncode, 3, done.stderr[-2000:])
        self.assertIn("prototype: not found by the UI test", done.stdout)

    def test_without_the_ui_test_nothing_is_judged(self):
        self.frames(FILM[:6])
        done, _ = self.run_script("--skip-test", shots=6)
        self.assertEqual(done.returncode, 3, done.stderr[-2000:])
        self.assertFalse((self.state / "xcodebuild.log").exists())
        self.assertIn("VERDICT TOUCHES NOT TRIED (--skip-test)", done.stdout)
        self.assertIn("VERDICT FILM NOT JUDGED (--skip-movies)", done.stdout)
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

    def test_another_build_on_the_mac_stops_the_check_before_anything_starts(self):
        (self.state / "lock-held").write_text("")
        done, out = self.run_script(shots=4)
        self.assertEqual(done.returncode, 1)
        self.assertIn("another Longroad build is running on this Mac; nothing was started", done.stderr)
        self.assertFalse((self.state / "xcodebuild.log").exists(), "nothing built")
        self.assertFalse((self.state / "xcrun.log").exists(), "no simulator touched")
        self.assertEqual(self.order(), ["lock"], "the build volume is not touched while another build holds the lock")
        self.assertFalse(out.exists(), "no run folder")

    def order(self):
        path = self.state / "order.log"
        return path.read_text().split() if path.exists() else []

    def test_the_build_volume_holds_the_build_cache_when_it_can_be_had(self):
        # 28 November 2026: the lock first, then the build volume (mounted, or a dead mount repaired), then the folders on it.
        self.frames(FILM[:6])
        self.volume.mkdir(parents=True)
        (self.state / "volume-ready").write_text("")
        done, _ = self.run_script("--report-only", shots=6)
        self.assertEqual(done.returncode, 0, done.stdout[-2000:] + done.stderr[-2000:])
        self.assertEqual(self.order(), ["lock", "volume"])
        self.assertIn(f"-derivedDataPath {self.volume}/DerivedData-LongroadCloseOut ",
                      (self.state / "xcodebuild.log").read_text())
        self.assertIn("the build cache volume is readable (a stand-in)", done.stdout)

    def test_without_the_build_volume_the_check_uses_the_home_folder(self):
        self.frames(FILM[:6])
        done, _ = self.run_script("--report-only", shots=6)
        self.assertEqual(done.returncode, 0, done.stdout[-2000:] + done.stderr[-2000:])
        self.assertIn("the build cache volume cannot be used (a stand-in)", done.stdout)
        self.assertIn("default to the home folder", done.stdout)
        self.assertIn(f"-derivedDataPath {Path.home()}/Library/Developer/Xcode/DerivedData-LongroadCloseOut ",
                      (self.state / "xcodebuild.log").read_text())

    def test_a_build_cache_on_a_volume_that_cannot_be_had_stops_the_check_before_anything_starts(self):
        for name, value in (("LONGROAD_DERIVED_DATA", "DerivedData-LongroadCloseOut"), ("WIDGET_SIM_OUT", "close-out-logs/x")):
            with self.subTest(variable=name):
                env = dict(self.env, **{name: str(self.volume / value)})
                command = ["bash", str(self.script), "--no-erase", "--shots", "4"]
                done = subprocess.run(command, env=env, capture_output=True, text=True, timeout=120)
                self.assertEqual(done.returncode, 1, done.stdout[-2000:] + done.stderr[-2000:])
                self.assertIn(f"FAILED: pointing into {self.volume}, which cannot be used now: {name}; nothing was started",
                              done.stderr)
                self.assertIn("the build cache volume cannot be used (a stand-in)", done.stderr)
                self.assertFalse((self.state / "xcodebuild.log").exists(), "nothing built")
                self.assertFalse((self.state / "xcrun.log").exists(), "no simulator touched")
                self.assertFalse((self.tmp / "out").exists(), "no run folder")

    def test_usage_errors_exit_2(self):
        done = subprocess.run(["bash", str(self.script), "--shots"], env=self.env, capture_output=True, text=True)
        self.assertEqual(done.returncode, 2)
        done = subprocess.run(["bash", str(self.script), "--frobnicate"], env=self.env, capture_output=True, text=True)
        self.assertEqual(done.returncode, 2)


if __name__ == "__main__":
    unittest.main(verbosity=1)
