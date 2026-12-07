# Review fixes, 20 November 2026: the widget simulator checks and continuous integration

The lane for the simulator check of the drawn widgets (`tools/widget-sim-check.sh`, `tools/widget-sim-check/`,
`UITests/WidgetSimCheckTests.swift`), the routine checks that run the Python tools' tests, and GitHub Actions. The outside
review of 19 November 2026 (written against `0fd5c496`) is the source of the items. Each claim was checked against the code
before it was fixed. Nothing here was run on the Mac or on GitHub.

## Items

| ID | What the review said | Confirmed? | Outcome |
|---|---|---|---|
| B-9 | The simulator check cannot see a flicker. It counts distinct pictures, and a dropped frame adds one. The timed check leaves out screenshots with no figure. | Yes: `analyze.py` `measure` (lines 123–134) only counts digests, and `timed_check.py` lines 104–107 skip a row whose `observed` is None. | Fixed in `aff17069` (analysis) and `577bbab0` (timed check). |
| B-24 | The script exits 0 whatever it finds. | Yes: `tools/widget-sim-check.sh` ended with `exit 0`. | Fixed in `1825c9e4`. |
| B-25 | Screenshots are taken in parallel, so their order and spacing are unreliable. Nothing has a time limit, and a failure cleans nothing up (about 450 MB of BMP, the status bar left pinned). | Yes: lines 211–218 start each `simctl io screenshot` in the background and then `wait`. There was no timeout and no trap. 48 BMPs at 1206 × 2622 × 4 bytes come to about 600 MB. | Fixed in `1825c9e4`. |
| B-26 | The timed check copies its numbers by hand: a 10 s period, a stretch from 4.95 to 6.75 s, a 402 pt screen and the widget's rectangle. | Yes: `timed_check.py` lines 32–35 and 65. | Fixed in `577bbab0`. |
| B-40 | The UI test that places the widgets relies on fixed waits, SpringBoard's English labels, and widget names copied from the source. | Yes: there were fixed `Thread.sleep` calls at lines 54–60, 91–116 and 186, and the names were string literals. | Fixed in `7c132d49`. **Needs the Mac:** only type-checked on Linux. The English labels stay, because the script sets the simulator to English. |
| B-8 (analysis tests) | Neither Python suite runs in a routine check. | Yes: `test_analyze.py` ran nowhere, and `test_widget_bake.py` ran only inside `bake.sh --drawn`. | Fixed in `67fab657`. The bake tests are wired in too (see below). |
| D-2 | CI covers only the figure. | Yes: `figure-linux.yml` has path filters for the figure only. | Fixed in `39d5273a`. It will not run until Actions gets runners again (D-1, below). |

### B-9: blank screenshots

- **Measurement.** `analyze.ink` now returns the ink's area as well as its box: the number of points sampled that are ink.
- **What counts as blank.** In a widget, a screenshot is blank (`analyze.blanks`) when it shows no ink, or when its ink is
  less than `BLANK_SHARE` (0.5) of the run's median ink area.
  - When no lane draws a frame, only the ground line is left (or, on the prototype, the ground and the dashed path).
  - A lighter frame, where one of the two lanes is drawing (B-10), keeps its outline. It is not counted as blank.
- **Effect on the action check.** Blank screenshots are left out of the action envelope. Any blank screenshot fails the check.
- **Timed check.** A blank screenshot now counts as a mismatch, and one blank makes the run OUT OF ORDER.
- **Tests.**
  - A walk, stop, stretch and walk passes.
  - The same film fails when one frame has no figure, or only a scrap of one. Counting pictures alone still says it moves.
  - In the timed check, a single blank makes the run OUT OF ORDER.
- **Against real screenshots.** The four simulator runs kept in `docs/ui-screenshots/widget-sim-*/` were measured.
  - Their contact sheets sample the same points `analyze.ink` samples (one pixel per point).
  - Across those 312 widget pictures (156 for each widget), no screenshot is blank. The smallest ink area is 0.85 of its run's
    median, and the threshold is 0.5.
  - A frame with no figure would keep only the ground line (about 80 × 1–2 points on the motion test, against a median
    of about 950).
- **Limit.** The simulator redraws every timer together. It therefore cannot reproduce the late timers behind the phone's
  flicker (`docs/progress.md` already says this). The check now catches the flicker the simulator can show. Roger's phone
  is still the test for the rest.

### B-24: the verdict and the exit status

- **What analyze.py checks.** `analyze.py --expect TAG` names a widget the check needs; by default, every `--rect`. The check
  passes when every expected widget was found, MOVES and CHANGES ACTION, and shows no blank screenshot.
- **How the verdict is reported.** It is the last line (`CHECK PASSED` or `CHECK FAILED: <why>`) and `report.json`'s
  `check`. The command exits 3 when the check fails, or 0 with `--report-only`.
- **Exit status of `tools/widget-sim-check.sh`.** It asks for both drawn widgets (`WIDGETS="motion-test prototype"`).
  - 0 only when the check passes.
  - 3 when the widgets were filmed and the check failed.
  - 1 when a step failed.
  - 2 on a usage error.
  - `--report-only` keeps the old "report, exit 0" behaviour.
- **`--skip-test`.** Without the UI test there are no rectangles, so nothing is judged. The run fails unless `--report-only`
  is given.

### B-25: order, time limits, cleanup

- **Screenshots in order.** The new `tools/widget-sim-check/film.py` takes the screenshots one after another.
  - Each screenshot stops after 20 s (`WIDGET_SIM_SHOT_TIMEOUT`), and a half-written file is removed.
  - Three failures in a row end the run.
  - The clock is read before and after each screenshot and written to `shots/times.json`. `analyze.py` uses these times for
    the envelope, the times of the changes and the span.
- **Time limits.** The long commands run under a limit: simctl boot, bootstatus, erase and create; `generate-project.sh`; the
  build and UI test (`WIDGET_SIM_TEST_TIMEOUT`, 3600 s by default); and xcresulttool.
  - macOS has no `timeout(1)`, so a small python3 wrapper runs each command in its own session and stops the whole process
    group. It exits 124 when the limit runs out and 130 on ^C.
- **Cleanup.** An EXIT trap runs on every exit, including a failed step. It:
  - clears the status bar's override;
  - converts the BMPs to PNG with sips;
  - removes the BMPs (`--keep-bmp` keeps them).
- **Tests.** `tests/test_script.py` runs `film.py` against a fake clock. It also runs the whole script on Linux, with
  stand-ins for `uname`, `xcrun`, `xcodebuild`, `sips`, `open` and `sleep` filming a synthetic Home Screen of two widgets.
  It covers:
  - a passing run;
  - a blank frame (exit 3);
  - a widget the UI test did not find;
  - `--skip-test` and `--report-only`;
  - a screenshot that hangs: it is stopped and the run goes on;
  - a 2x screen and a failed UI test (exit 1).

  Every one of these cases leaves no BMP behind and clears the status bar.

### B-26: the plan comes from the bake

`timed_check.sequence_plan` takes the sequence's period (`seconds`), frame rate (`fps`) and `scale` from
`Widget/DrawnFigure/drawn-loops.json`. The window with the arms overhead comes from one of two places:

- **The table, when it records the window.** The field is `"overheadFrames": [first, last]`: frames at `fps`, inclusive.
  **For the bake lane:** recording it in the table at bake time would make the table the single source. The timed check
  already prefers it.
- **Otherwise, the drawn frames the bake read.** These are in `tools/widget-bake/drawn-sequences/<sequence>/`, at the
  table's `sourceFps`. They are sampled at `fps` the way `drawn_bake.nearest_frame` samples them. The overhead frames are
  those whose ink reaches above the middle between the highest and the lowest top.
  - For sequence A this gives frames 51–66, or 5.1–6.7 s. The hand-copied numbers were 4.95–6.75 s, taken from drawn
    frames 59–81 of 120.
  - A standard-library PNG reader (`png_top`) finds the tops; the Mac's python3 has no Pillow. It undoes the filters on
    the alpha channel only and stops at the first row with ink. It agrees with Pillow on all 192 drawn frames and takes
    about 0.2 s for sequence A.
- **Refused plans.**
  - The number of frames in the folder does not match the table.
  - The period does not divide a minute.
  - The tallest frames are not one run of frames.

**The widget's rectangle and the screen's scale.**

- They come from the UI test's `SCREEN` and `RECT` lines in a run folder (`--run`).
- Alternatively, give them explicitly with `--rect` and `--screen-width-pt`. There is no hand-copied default any more.
- A screen whose scale is not the table's (3x) is refused. Both `timed_check.py` and `widget-sim-check.sh` refuse it.

### B-40: waits and names

**Waits.** Every fixed `Thread.sleep` in `WidgetSimCheckTests` is gone. `waitUntil` checks a condition again every 0.25 s
until it holds or a time limit passes. The test now waits for:

- the app's first window;
- a Home Screen icon;
- edit mode, or the "Edit Home Screen" menu;
- the Add Widget item;
- the gallery's Longroad result (3 s; on iOS 26.2 it falls back to tapping by position, as before);
- one of the widget's names;
- the page centred after a swipe;
- the page closing after Add Widget;
- edit mode ending;
- both widgets' ▶/■ words on the Home Screen.

A step that is not met in time logs that and goes on, except where the test already failed before (no icon now fails too).

**Names.** The UI-test target cannot import WidgetCore. The names therefore stay in the UI test. The new
`tests/test_names.py` fails on Linux in these cases:

- the UI test's names differ from `WidgetCopy.motionTestName` or `WidgetCopy.drawnPrototypeName`;
- its tags differ from the script's `WIDGETS`;
- the words the test finds widgets by (▶, ■, "TEST") are no longer written by `DrawnFigureDiagnostic`.

### B-8: the Python tests in the routine checks

The new `tools/linux-check/python-tests.sh` runs both suites:

- **The simulator check's suite.** Standard library only: 49 tests.
- **The bake's suite.** It needs numpy, Pillow and fontTools.
  - Without one of these modules, the suite is skipped. A line says so and names the missing modules.
  - With `LONGROAD_REQUIRE_IMAGING=1` (CI), a missing module is a failure instead.

**Where it runs:**

- `tools/linux-check/run.sh` runs it after the generated-file checks. `LINUX_CHECK_PYTHON_TESTS=0` skips it.
- `tools/mac-close-out.sh` runs it after swift test, on the Mac's python3. Its lines go into the summary and the result
  commit. It does not change the exit status.

**For the other lane:** once fontTools is imported lazily (B-8), the skip can be narrowed. Without fontTools, the bake's
suite would run and its font tests would skip themselves. That is a one-line change in `python-tests.sh`.

### D-2: the second workflow

`.github/workflows/tools-linux.yml` ("Tools and logic (Linux)") has two jobs.

**`tools` job.** It runs on pushes and pull requests that touch these files, and takes a few minutes. It runs:

- `tools/strings.py check`;
- `python-tests.sh`, with numpy, Pillow and fontTools at `bake.sh`'s pinned versions (read from its `PINS` line; pip cache)
  and `LONGROAD_REQUIRE_IMAGING=1`;
- the simulator check's suite again on Python 3.9, the Mac's python3.

**`logic` job.** It runs `tools/linux-check/run.sh` with Swift 6.2 and takes about 25 minutes. It runs only:

- on a pull request that is not a draft, or one marked ready for review;
- on a manual run.

It does not run on every push to a draft's branch.

The Swift toolchain is not cached. `setup-swift.sh` keeps its "ready" mark inside `/opt/swift-root`, so a restored
toolchain would skip the apt packages the script installs. The download is about as quick as restoring a cache would be.

*Added on 5 December 2026 (Seattle):* the workflow never ran. The `logic` job's `env` read `${{ runner.temp }}`, and the
`runner` context exists only inside steps, so GitHub could not parse the file: each run carried the file's path as its name
and failed in 0 seconds, with no job. Fixed by `claude/ci-green` (merged into the work branch on 6 December 2026): a first
step writes the folder to `$GITHUB_ENV`, and the `tools` job runs on pushes to the work branch and `main` (progress, "CI green
again, and the Actions minutes"). Its first run on GitHub passed (run 47511338137, 5 December 2026).

### D-1: Actions has no runner (only the owner can fix it)

**Evidence.** Read through the GitHub API on 20 November 2026:

- "Figure (Linux)" runs 143–150 all failed in 2–4 seconds.
- Run 150 (`44683650159`, 05:50 UTC on 20 November, pull request #7) has one job, `136112725299`. It started and completed
  within 2 seconds, with no runner and no steps.

This matches the review: since 14 November no job gets a machine. The likely cause is the account's Actions minutes or
spending limit.

**What Roger can do.** Only Roger can see this, at Settings → Billing and plans → Usage (Actions), where the spending limit
is set. The new workflow adds nothing until then. It is kept cheap so it does not use up the minutes when they come back.

*Added on 5 December 2026 (Seattle):* the cause was the monthly minutes. The runs of "Figure (Linux)" got runners again from
16:00 on 30 November, Seattle (00:00 UTC on 1 December, when the month's minutes start over), and used about 900 minutes in
the next three days. `claude/ci-green` (merged on 6 December 2026) keeps the month within the free 2,000 minutes (progress,
"CI green again, and the Actions minutes", and "Owner to-dos", item 1).

## Checks run here (Linux)

- **Simulator check's tests** (`tools/widget-sim-check/tests`): 49 pass on python3.13. They also pass on a bare python3.9,
  with 2 skips because Pillow and `drawn_bake` are not there.
  - `test_script.py` also passes with python3.9 as `python3`, so the script's own `film.py` and `analyze.py` run on 3.9.
- **Bake tests:** 47 pass (6 skipped, as before, for want of the probe's poses). They pass with system python3.13 and
  fontTools 4.68. They also pass in a venv with the bake's pins (Pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0).
- **`tools/linux-check/python-tests.sh`** behaves as intended in three cases:
  - all modules present: both suites run;
  - python3.9 without the modules: the bake's suite is reported skipped, exit 0;
  - with `LONGROAD_REQUIRE_IMAGING=1`: exit 1.
- **Shell checks.** shellcheck and `bash -n` are clean on `widget-sim-check.sh`, `python-tests.sh`, `run.sh` and
  `mac-close-out.sh`.
- **Other checks.**
  - `tools/strings.py check` is clean.
  - The workflow's YAML parses.
- **UI test type-check.** `tools/linux-check/app-typecheck/typecheck.sh uitests`, against the stub SDK, reports only the 6 known
  Linux gaps. It caught three waits written with a closure in parentheses as the only argument, which bound it to the
  defaulted timeout; they are fixed.

## Not run

- **Anything on the Mac:** the simulator, xcodebuild, the UI test, sips, and the close-out with its new step.
- **GitHub Actions:** it has no runners (D-1).
- **The full `tools/linux-check/run.sh`.** Its Swift part is unchanged. The new block was run on its own.

The first Mac run of `tools/widget-sim-check.sh` should be read with `--report-only` once, to see the blank threshold
against real screenshots: the median ink area and `thresholdPt2` are in `report.txt`.
