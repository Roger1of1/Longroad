# Review checks on the Mac: the full round at ff36aab3 (20 November 2026)

The "Mac must check" points of `docs/reviews/2026-11-20-fixes-widget.md`, `-app.md`, `-figure.md` and `-checks.md`, one line
each. Screenshots are the round's, in `docs/ui-screenshots/` (brought back by `tools/mac-close-out.sh`, results commit
`89973be8`); the widget checks are in `widget-sim/` beside this file. Read by eye where the point is visual.

## The round

- Full suite (`DV_SLOW_TESTS=1`): 5351 tests, **FAIL**: 3 failures, fixed in `4ba343cb` and re-run on the Mac: `swift test
  --filter "DynamicTypeSourceGuardTests|UIStringCatalogTests"` 15 tests in 2 suites passed; `tools/linux-check/python-tests.sh`
  the simulator check's 49 tests (1 skipped), exit 0.
  1. `UIStringCatalogTests.swift:236`: 42 CJK literals in `Widget/DrawnFigure/DrawnFigureDiagnostic.swift`.
  2. `DynamicTypeSourceGuardTests.swift:118`: `Widget/DrawnFigure/DrawnFigureWidget.swift` `dynamicTypeSize(...)` not allowed.
  3. `test_timed_check.Plan.test_nearest_frame_is_the_bakes`: SystemExit without fontTools (Homebrew python3 3.14).
- App and widget builds, Debug / Release / Internal / Beta: **PASS**, 0 warnings each.
- Release harness, Release / Internal / Beta: **PASS**, clean.
- UI tests: **PASS**, 110 executed, 20 skipped (the 18 full audits), 0 failures; 207 screenshots.

## Widget lane (`-fixes-widget.md`, "What the Mac round must look at")

- WidgetCoreTests (`DrawnFigureLoopsTests`) and SceneRenderingTests (`SceneDrawnFigureTests`): **PASS** (in the full suite; neither
  among its failures).
- Zero-warning builds in all four configurations: **PASS**.
- Release-only needles `DrawnFigureCopy`, `DrawnFigureDiagnostic`, `(prototype)`, `(MVP)`, `LongroadDrawnFigureStill` absent from
  Release: **PASS** (all five in the harness's list; "Release: clean (40 needles absent; ...; no drawn-figure file)").
- Internal and Beta pass the new font-name and table checks: **PASS** ("carries drawn-loops.json and the 283 font(s) it names, each
  registered and named as its file"; the app carries the 283 too; drawn-figure.json and its 6 drawings).
- The simulator check: the prototype and the motion test move: **PASS** after a fix to the check (below): CHECK PASSED, motion test
  41 distinct pictures, 3 changes of action; prototype 36 and 3; 0 blank screenshots each.
- The medium motion test's probe blinks with the 2 s pulse: **NOT CHECKED** (the simulator check places the small widgets only).
- The timed check reads sequence A's `overheadFrames` from the table: **PASS** ("arms overhead 5.1-6.7 s (from drawn-loops.json
  overheadFrames)"); 83 of 83 judged screenshots agree with the phase, 0 blank, IN ORDER.
- On the phone (10 fps loops, the Settings switch, Reduce Motion, Bold Text, a placeholder's caption): not on the Mac. In the
  simulator the prototype does show its placeholder caption ("Open Longroad") over the moving figure.

## App lane (`-fixes-app.md`, "What tonight's Mac round must show")

1. `home-scene` (light and dark): **PASS**: each note beside what it names (energy by the sun, recovery and day so far on the
   ground), none under the why line.
2. `home-scene-sky1800` (light and dark): **PASS**: dusk inks, every word readable.
3. `home-scene-sky2200`: **PASS**: chalk lines and light words on the night sky, readable.
4. `home-scene-small` (en and zh-Hans): **PASS**: 375 x 667 box centred with grey bands; the notes on the picture, clear of the text
   block and of the strip.
5. `home-scene-largestText` and `-largestTextNight`: **zh-Hans PASS, en LOOK AGAIN**. In Chinese the notes are a list under the
   why line (精力 · 晴到下午 2:39, 恢复 · 平稳) over a faded figure. In English the why line wraps to four lines and the list is not
   on screen (it may be further down the scroll); the sun is drawn at full strength through "will do" and the figure under
   "steady, and your / energy is clear", so the veil reads weaker there than in Chinese.
6. `notebook`: **PASS**: the hub's title "Notebook", the "So far today" group. `notebookWeek`: **FAIL**: the ledger shows one row,
   "Recovery · the slope"; no "Steps" row.
7. The Recovery page at 90 nights: **NOT CHECKED**: the tour's `detail-slope` shows 28 nights; its stamp reads "Recovery · Since
   Sat, Oct 10".
- UI tests `HomeTests.testSceneNotesNeverOverlapTheText`, `testSceneAnnotationsOpenTheirPages`, `testSceneNamesTheFigure`,
  `AccessibilityAuditTests.testHomeScene*`, `testNotebook*`: **PASS** (0 failures in the UI run).
- By hand, Increase Contrast at 10:30 and 22:00 (A-5): **NOT RUN** tonight.

## Figure lane (`-fixes-figure.md`, "What the Mac round must re-record")

- `SceneRenderingPackageTests` version pin 3.26.0: **PASS** (in the full suite, not among its failures).
- `RigPoseSourceTests.mapping` and `RigPoseSourceTests.tiredFloor`: **PASS** (same).
- The widget's baked stills (F-41): not re-baked on the Mac (the Mac's python3 has no fontTools).

## Checks lane (`-fixes-checks.md`)

- First `--report-only` run, the blank threshold on real screenshots: **PASS**: 0 blank; motion test median ink 937 sq pt
  (threshold 468.5), prototype 1042 (threshold 521). Its verdict was CHECK FAILED, "prototype: one action": the prototype's
  placeholder caption at the top counted as the figure's ink, holding every box 124 pt tall. Fixed in `2f0197ff`
  (`analyze.py`: the figure is the largest block of ink rows); the same 48 screenshots then read CHECK PASSED (prototype 59-74
  pt high, 2 changes of action). Reports before and after are in `widget-sim/`.
- B-40, the UI test that places the widgets (no fixed waits, names from the source): **PASS**: it placed both widgets three times
  tonight.
- B-25, screenshots one after another with times: **PASS**: `shots/times.json` written, 0.259 s apart.
- `tools/widget-sim-check.sh` wrote its first run folder on the Mac and filled the disk with full-size screenshots (stopped at 299
  MB free); `8ad742dc` now puts it on "Longroad Build" when mounted, and the later runs used it.
