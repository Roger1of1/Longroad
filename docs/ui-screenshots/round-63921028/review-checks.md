# Review checks, Mac round at 63921028 (24 November 2026, Seattle)

The close-out round (`tools/mac-close-out.sh --skip-replay --ui-tests --slow`) ran from 15:19 to 17:09 and pushed `cd2e457f`.
The widget simulator check and the timed check ran on `cd2e457f` from 17:13 to 17:21. The round's screenshots are the flat
set in `docs/ui-screenshots/`; the widget evidence is in `widget-sim/` beside this file.

## Round summary

- Builds: Debug, Release, Internal, Beta: **PASS**, 0 warnings each.
- `swift test` (DV_SLOW_TESTS=1): **PASS**, 5430 tests in 830 suites, 2 known issues.
- Python tools' tests: **PASS** (58, 1 skipped; the widget bake's tests skipped, no fontTools).
- Release harness: **PASS**, clean in Release, Internal and Beta.
- UI tests: **FAIL**, 116 run, 20 skipped, 4 failures, all in one test:
  `LayoutDefectTests.testNotebookRoadValueStaysOnItsCard` (`UITests/LayoutDefectTests.swift:185`), at
  AccessibilityXXXL only: "ink across 12.0 pt of the pad right of the road card" for homeCalibrated en, homeCalibrated
  zh-Hans, homeLongValues en, homeLongValues zh-Hans. At the default size the value sits inside the card (`notebook_*`).
- Widget simulator check: motion **PASS**, memory **FAIL** (over the 24 MB budget; see below). The first attempt at 17:10
  died with "disk I/O error errno:28" (the Mac's own disk was full). 2.6 GB of leftover `tmp/uitest-*` stores in Longroad's
  container on the "iPhone 17 Pro" UI-test simulator were deleted, and the rerun was clean. The UI suite leaves these stores
  behind on every round, so they will fill the disk again.
- Timed check: **PASS**, IN ORDER.

## Widget (docs/reviews/2026-11-24-widget-black-and-flutter.md)

- 313 fonts in Internal and Beta, absent from Release: **PASS**. Internal and Beta: the widget carries drawn-loops.json and
  the 313 fonts it names, each registered; the app carries the 313 too. Release: "no drawn-figure file".
- `WidgetCoreTests` and `BuildVariantGuardTests`: **PASS** (inside the full `swift test` run).
- memory.json: **FAIL against the 24 MB budget; flat.** 11 samples, all with the process (vmmap). Peak 53.8 MB, steady 46.0 MB.
  The eight render readings are 46.0 each, so 0.0 MB growth. This is the first, calibrating run: the budget or the figure
  needs a decision. The Hillside Walker alone was not measured separately.
- Timed check: **PASS**, IN ORDER. 95 screenshots, 83 of 83 judged agree with the sequence's phase, 0 blank. Arms overhead at
  5.1-6.7 s, i.e. frames 51-66 at 10 fps (`widget-sim/timed-report.txt`, `widget-sim/sheet-by-phase.png`).
- Motion: **PASS**. Motion-test: 47 distinct pictures in 48 screenshots, 2 changes of action, 0 blank. Prototype: 46 distinct,
  2 changes of action, 0 blank (`widget-sim/report.txt`, `sheet-motion-test.png`, `sheet-prototype.png`).
- "10 fps" / "15 fps" captions in the medium motion test: **NOT SHOWN**. `WidgetSimCheckTests` places only the small size of
  each widget, so no screenshot holds the medium motion test. Needs the phone, or a medium placement in the check.
- The still in the first seconds after placing: **PASS**. `widget-sim/placed-first-seconds.png` shows the prototype's still
  ("still: starting, moves in a moment") beside the motion test. The motion test's own first frame, seen in edit mode right
  after it was added, is a grey placeholder (a block over a line), not the figure. The prototype is the one meant to show a
  still.

## Scene Home (docs/reviews/2026-11-21-ui-plan-scene-home.md)

- Scene Home stops: **PASS with a note.** In `home-scene_en_light_default` the ground and figure sit lower, and the grabber is a
  short dark stroke between the ground notes and the strip. Nothing meets. That stop shows no "Swipe up for the Notebook"
  caption, though the review expected one on each fresh launch. `home-scene-small` does show it.
- Smallest phone (`home-scene-small`, 375 x 667): **PASS**. The handle and caption sit under the ground notes, above the strip;
  no overlap.
- Largest text (`home-scene-largestText_*_AX3`): **FAIL (look at it).** In English the date, headline and summary run over the
  sun and the figure's head. The grabber sits on the figure's legs, and the notes list does not appear. In Chinese the list
  shows Energy and Recovery only (no Day so far), the sun sits under the summary's first line, and the grabber again overlaps
  the figure. `testSceneNotesNeverOverlapTheText` passes, so whatever it measures, it does not catch this.
- UI tests `HomeTests.testNotebookHandleOpensTheNotebook` (tap and swipe up from the handle),
  `testSceneNotesNeverOverlapTheText`, `testSceneAnnotationsOpenTheirPages`: **PASS**.
- Accessibility audits on the scene Home (`testHomeScene`, `testHomeSceneDark`, `testScene`): **PASS**. The handle is not
  flagged.
- Release harness needles (`NotebookOpensCount`, `LongroadNotebookOpens`): **PASS**. The harness is clean in all three
  variants.

## First day (docs/reviews/2026-11-21-ui-plan-first-day.md)

- UI tests `testTourFitsOneScreen`, `testFinaleFollowsTheFirstPicture`, `testFreshInstallReachesSceneWithTrial`,
  `FocusSessionTests.testFirstUseLinesAreNotOnAWalk`: **PASS**.
- `onboarding-finale-reading` (zh-Hans): **PASS**. "第一张画，今天就到" with the reading rule under "正在读最近 90 天的记录。"
  Nothing clipped.
- `onboarding-tour-small` (375 x 667): **PARTIAL**. Both rows and Continue are on screen, but the sky row's captions ("Focus
  now", "A dip ahead", "Take a walk") are cut by the scroll edge. The example's notes do not cover the figure.
- `home-scene-firstRun` (en light): **PASS**. Paper, "Getting your history" with its rule, the two links on one line, the
  figure on the dashed road, the strip at the foot.
- Fresh install on a phone with months of Apple Watch nights: **phone only**, not run.

## Small fixes (docs/reviews/2026-11-21-ui-plan-small-fixes.md)

- `notebook` (en light): **PASS**. "~9,100" ends inside the road card after the dashed line's ring.
- `notebook-week` (en light): **PASS**. "Last 7 days" on one line with Today; four rows; old-timer heads on Mon and Thu;
  Thu in the pen-washed column; a dash on Wed's sleep. Child and grown-up heads are hard to tell apart at this size.
- `detail-road` (zh-Hans): **PASS**. "约 9,100" at the dashed end inside the card.
- `LayoutDefectTests.testNotebookRoadValueStaysOnItsCard`: **FAIL** at AX3 (above).
- Other stops (`detail-slope`, body age early estimate, classic Home eyebrows, `detail-road` at AX3/AX5): not looked at in
  this pass; the screenshots are in the set.

## Step 5 (Beta archive)

Not done: the UI tests failed, and the widget check failed on memory. The brief allows the archive only after a green round.
