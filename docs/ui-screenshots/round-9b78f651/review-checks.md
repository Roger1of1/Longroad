# Review checks, Mac round at 9b78f651 (24 November 2026, evening, Seattle)

This is the full close-out (`--skip-replay --ui-tests --slow`) on the work branch with `claude/ui-plan` merged (`a0f789ab`) and
the hub's road-line fix (`9b78f651`). It ran from 18:11 to about 20:00 and pushed its results as `796430f3`. The screenshots
are the flat set in `docs/ui-screenshots/`. The points follow `docs/handoffs/2026-11-24-ui-plan.md`, "What the Mac round must
show".

**Verdict: not green.** The UI suite ended with 5 failures in 3 tests, listed under point 3. No Beta archive.

The disk held out: free space fell to 149 MB during the UI tests (the tests' own attachments). Clearing Xcode's default
DerivedData and the Homebrew and node-gyp download caches brought it back; nothing failed for space.

## 1. Builds and guards

- Debug, Release, Internal, Beta: **PASS**, 0 warnings each.
- Release harness: **PASS**, clean in all three. Release: 41 needles absent. Internal and Beta: 29 needles absent; the drawn
  figure's tables, drawings and 313 loop fonts are present.
- `DVFirstPicture`: **PASS**. It is in the all-builds needle list (`NEEDLES`), so it is absent from every shipping build.
- `NotebookOpensCount` and `LongroadNotebookOpens`: **PASS**. Both are in `RELEASE_ONLY_NEEDLES`: absent from Release, allowed in
  Internal and Beta.
- `HomeStyleSetting` and `LongroadHomeStyle`: **PASS**. They are no longer in either needle list.
- Settings in a `-DVFreeBuild` run has no "Home" row: **PARTIAL**. `beta-settings_*` launches with `-DVFreeBuild`
  (`betaBuild()`). The visible part shows Connections, You, and Scene & focus (Body age, Hide body age on Home, Rate focus
  sessions, and a cut-off fourth row) with no "Home" row. The screenshot stops part-way through Scene & focus, so a row lower
  down is not ruled out.

## 2. Versions and fingerprints

- The full `swift test` run passed, so no stored fingerprint moved: **PASS**. That covers the framed picture's, the widgets'
  and `release-poses`.

## 3. UI tests

- `LayoutDefectTests.testNotebookRoadValueStaysOnItsCard` (8 launches): **PASS**. It failed at `63921028` and `70b990f1`.
- `HomeTests.testNotebookHandleOpensTheNotebook`: **PASS**.
- `HomeTests.testSceneFirstRunHasItsWordsAndLinks`: **PASS**.
- `HomeTests.testSceneNotesNeverOverlapTheText` and `testSceneAnnotationsOpenTheirPages`: **PASS**.
- `OnboardingFlowTests.testTourFitsOneScreen` and `testFinaleFollowsTheFirstPicture`: **PASS**.
- `FocusSessionTests` (`testFirstUseLinesAreNotOnAWalk`, `testStartFocusButtonStartsThenEndAndRate`): **PASS**.
- `AccessibilityAuditTests.testNotebookWeek`: **PASS**.
- **FAIL (new): `AccessibilityAuditTests.testNotebook`.** "Contrast failed", label "Rain" on the Energy card's bar, frame
  (300, 351.5, 29.7 x 15.7), measured 2.7:1.
- **FAIL (new): `AccessibilityAuditTests.testNotebookDark`.** "Rain" failed at 2.7:1. "Clear" and "Cloudy" were "nearly
  passed" at 4.1:1.
  - Both audits passed at `63921028`. The bar in `notebook_en_light_default` looks as it did then.
  - So something between `63921028` and `9b78f651` changed what the audit reaches or measures (the `claude/ui-plan` merge or
    the road-line fix). That cause is not investigated here.
- **FAIL: `ScreenshotTourTests.testTour`.** "settings-rhythm_en_light_default: did not open (no settings.screen)"
  (`UITests/Support/StopCapture.swift:20`). The zh-Hans stop of the same screen was captured later in the run, so the English
  launch may have been a one-off. Not rerun.
- The screenshot tour otherwise ran: 235 screenshots brought back.

## 4. Mac-only unit tests

- `swift test` with DV_SLOW_TESTS=1: **PASS**, 5435 tests in 831 suites, 2 known issues (the recorded SwiftData executor and
  history tests).
- No test or suite failed. That includes the named suites, which are compiled from these files and run under their display
  names:
  - `NotebookWeekTests`, `ExampleHomeTests`, `HomeReadoutsModelTests`, `OnboardingModelTests`, `SceneScreenModelTests`,
    `SceneScreenFocusTests` (`Tests/AppPresentationTests/`);
  - `MethodsContentTests`, `AppStateBackupSchemaTests` (`Tests/AppCoreTests/`).

## 5. Screenshots that change

- `notebook` (en light), the road line: **PASS**. The road line starts on the text column (with "Slept 7 h 20 min"). Its end
  ring sits about 10 pt before "~9,100", which ends inside the card. "Your usual" is centred over its bracket on the
  Recovery card.
- Scene Home stops, `notebook-week`, `detail-*`, `onboarding-*`, `focus`: in the set. They were looked at in the
  `63921028` round (`round-63921028/review-checks.md`) and were not re-read one by one here.

## 6. The first sight of the full-screen sketch

- `home-scene-firstRun_en_dark_default`: **PASS**.
  - Dark grid paper; "Getting your history" in light ink.
  - Its rule: the progress in pen blue, longer than a third, over a dim track.
  - "See an example ›" and "What comes when ›" on one line, in pen blue.
  - The figure stands on a pale dashed road at the full-screen ground height. No sky, no notes, no handle.
  - The strip at the foot.
- `home-scene-firstRun` light: in the set, the same layout; it was seen in the `63921028` round.
- `home-scene-firstRun-small_zh-Hans_light_default` (375 x 667): **PASS**.
  - "正在取回你的历史数据" with its rule.
  - "先看示例 ›" and "什么时候有什么 ›" on one line.
  - The figure on the dashed road, the strip at the foot. Nothing clipped or overlapping.

## 7. The first run over a painted picture

- `home-scene-firstRunPainted_en_light_default`: **PASS for the words; note the strip.**
  - The painted night sky (navy into brown), a moon with stars, and the road dashed in pale chalk.
  - "Getting your history", its rule and both links are in chalk-white; the rule's progress is brighter than its track.
  - One more line under the links: "Your energy is clear for the rest of today."
  - **No pen blue in the words, the rule or the links.** The only pen blue on the screenshot is the strip at the foot ("Start
    focus", "How do you feel?"), which is pen blue on every scene Home; if the strip counts, that is a question for the lead.

## 8. The subset re-check on `1dfbae54` (24 November 2026, night, Seattle; results `b02b1d52`)

Written by the coordinating session from the results commit and the screenshots, because the Mac's disk was full.
- `AccessibilityAuditTests` and `ScreenshotTourTests`: 58 tests, 0 failures, the 18 full-check audits skipped. All four
  configurations built with 0 warnings, and the release harness is clean.
- `notebook_en_light_default`: **PASS.** "Clear", "Cloudy" and "Rain" are in dark ink on the peach, lavender and blue washes.
- `notebook_en_dark_default`: **PASS.** The same words are in light chalk on the dark washes.
- `settings-rhythm_en_light_default`: **PASS.** It came back.

## Not done

- The Beta archive (step 4): not green at `9b78f651`. On `1dfbae54` the archive filled the Mac's disk three times (progress,
  24 November 2026); `tools/testflight-upload.sh` now builds on the T7 (`8d23cf92`).
- The widget simulator check: not asked this time; the widget's code has not changed since `cd2e457f`.
