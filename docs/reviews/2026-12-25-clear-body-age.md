# Clarity pass, lane A: body age opens

Dated 25 December 2026 in UTC (the night of 24 December in Seattle). Branch `claude/clear-body-age`, cut from
`claude/clear-first-minute` at `5f2d97c1`. The specification is the
[plan](../plans/2026-12-24-clear-first-minute.md), sections 3.5, 3.9 (the one body-age switch), 5, 6.1, and what 3.10 (g) and
3.12 (h) change about body age (D-UI-25).

## What this lane builds

Body age opens at once, as one number and one sentence, on today's formula (AgeEngine 3.7.0; lane B changes the formula), in
every place it is drawn: its page, the card on the Details sheet, the classic Home's entry, the sample
(`App/Example/ExampleHomeScreen.swift`), the older widget's three-second line, and one switch in Settings instead of two.

1. The veil goes everywhere, with the state that remembered it (`bodyAgeRevealed`, `revealBodyAge`, the reset on leaving the
   app). First, so that the other lanes edit files without it.
2. The older widget's three-second line without the range.
3. "Show body age" in Settings, one switch over the two stored preferences.
4. The page's new order and words; the chart with one line for body age and one dashed line for the real age; the card; the
   entry; what it says without a number. The range, "on par with your peers" and the calibration checklist leave the screens.
5. The art nobody draws any more: the backpack mark and the hatch colour.

## State

- Done: steps 1 to 5; `claude/clear-first-minute` merged at `c5bd5c4b`.
- Done by the lead: the diff read, the branch joined at `65fe5833`, the full type-check clean there, 3,503 Linux tests with one failure that is not this lane's.
- Open: nothing of the plan. What waits for other lanes is listed below.

## Decisions

Step 1, the veil:

- `App/Notebook/HatchedVeil.swift` is `App/Notebook/HatchLines.swift` now: the veil is deleted, the pattern stays for the
  forecast scorecard.
- Two things only the veil used are gone with it: `ReadoutEntry`'s second, tappable layer (`measureIsInteractive`) and the
  leading piece of `BesideOrUnderLayout` (`pieceLeads`).
- The UI tests that waited for "Tap to show" on Home with Notes open wait for the summary line (`Scene.summary`), which is drawn
  once the readouts are read. The Body age page's sign is `Detail.bodyAgeValue`, on the number. The Notebook's card is there
  from the first frame ("Not yet"), so `HomeTests.testBodyAgeIsOpenAtOnce` waits until its words hold a figure.
- The screenshot stops `home-bodyAgeShown` and `detail-bodyAgeShown` are gone: `home-more` and `detail-bodyAge` show the same
  screens now. The tour's launch count is corrected with them (249, counted by compiling its lists).
- Three more things had no other user and are gone: `AppLaunch.reveal`'s `evidence:` parameter, `NotebookFitTests`' drag
  before the tap on "Show", and the `.notebookPill` shorthand (the pill itself stays, on the landing cards).

Step 2, the widget's line:

- Before there is a settled number it says "Learning your body age" / 还在了解你的身体年龄. The plan retires the word "Calibrating"
  and gives this line no other.
- No AgeEngine version bump: only the shown words change (`AgeLine.text`). The stored form, which the settlement table keeps and
  the fingerprints cover, is the same to the character.

Step 3, the switch:

- Ticked means that neither stored preference hides body age. Unticking writes `hidesAgeLine` alone; ticking clears both in one
  write. Nobody's choice is migrated: whoever hid it either way finds the switch off.
- The beta builds' row that previews the figure stays hidden only for a person who turned body age off with the older switch
  (`bodyAgeOptOut`), because the figure is kept a grown-up for them (`SceneFocusSettingsModel.keepsFigureGrownUp`).
- The sentence under the old switch is gone (D-UI-22).
- With the switch off the weekly summary can still name body age: it asks only the older preference. As the plan has it.

Step 4, the page, the card and the entry:

- **The words come from one place** (`BodyAgeFigures.Comparison`, `ReadoutText.bodyAgeLine` and `bodyAgeTitle`): the shown whole
  difference, to the year. The engine's class (`BodyAgePresentation`) stays in storage, reports and exports.
- **The card** has the number as its title with a small "yrs", and the whole sentence under it; the page has the quiet line "This
  moves over months. The picture shows last night." Both are plan 3.12 (h), which gives them to lane F; they are built here because
  these files were open.
- **The page has no second title.** The sheet's header names it and is VoiceOver's heading, as the preview drew it (D-UI-22).
- **"Early"** stands right after the number, on the page as on the card; until now it stood at the far end of the line.
- **While the person's past nights are read for the first time** a missing number says "Not yet" (`Wait.notRead`), not "Wear your
  watch to sleep for a week": someone with two years of nights would be told to start over. The sign is
  `SceneScreenModel.isReadingHistory`, asked of the first run itself and not of Home's line, which a notice can take.
- **The first-run page** (`FirstRunDetailPage`) stands in for body age only while nothing is read yet. As soon as body age knows
  what it waits for, its own page says so.
- **The chart** needs a birthday (there is no real age to draw it beside otherwise) and two weeks with a number; without them it is
  left out, not explained. "Real age 36" stands at the start of the dashed line, on the side the body age leaves free, and under
  the chart at the accessibility sizes, where it is wider than the plot. Only the first and the last day are printed. A week without
  a number leaves its gap.
- **Without a number** the page says the sentence alone; the card and the entry say "Not yet" and the sentence under it, because
  there the title has to be short.
- `RangeMicroMark` and `MicroMarkDomain` lose their reference tick, and `BesideOrUnderLayout` with its rule is gone: body age
  was the only user of both.
- `home.bodyAge.*.one` and `detail.bodyAge.*.one` are the singulars. The catalogue has no plural forms anywhere, so the call site
  chooses (as `detail.scrub.oneStep` does), and `CatalogCountNounTests` holds the reason.
- The Linux check builds all of `AppPresentation/Readouts` now and runs its tests (all but `FigureAgeReadoutTests` and
  `NotebookWeekTests`); until now six files of it by name.

Step 5, the art:

- The backpack mark (`NotebookMark.bodyAge`, `body-age` in `tools/notebook-icons`) and the colour `hatch` have no user left.
  The generator's list of what the mock-ups have and the app does not (`NOT_EXPORTED`) names the backpack.
- `build.py --verify-mocks` needs `docs/specs/ui-mocks/src`, which this checkout leaves out. Run against copies of its six files it
  passes for this change, and names nine older differences: the four kinds of slope of D-UI-24 (`tier-downhill`, `tier-flat`,
  `tier-gentle`) were never entered there. They are not this lane's.

## Where lane B plugs in

- `BodyAgeFigures.state(summary:latestEstimate:actualAge:isReadingHistory:)` is the only place that decides between a number, an
  early number and a wait, and `ReadoutText.bodyAgeWait` has all three texts. AgeEngine 3.7.1 on `claude/clear-age-engine` names what
  is missing (`BaselineAgeEstimate.missing`), so two lines are left, after the report's number and before the estimate's: with
  something missing, `.waiting(.notRead)` while `isReadingHistory`, else `.waiting(.cardioFitness)` or `.waiting(.nights)` as the
  estimate says. A test for each beside `BodyAgeFiguresTests.waits`.
- `CalibrationChecklist.swift` and its tests are deleted here and edited there (3.7.1): the deletion stands, nothing shows the checks.
- "From this formula on" / 从新公式算起 under the chart: `BodyAgeDetailPage.number(_:isEarly:)`, under `WeeklyAgeChart`, while
  `line.weeks.count` is under `ReadoutConstants.bodyAgeChartWeeks`. With fewer than two weeks of the new formula there is no chart.
- The Methods page (`Sources/AppCore/Settings/MethodsContent.swift`) still says that Home keeps body age hidden until it is shown,
  that the page adds the likely range, that an early estimate comes with its range and four checks, and what "Your age ±0 yrs"
  means on the widget (it reads "Body age ±0 yrs" now); `MethodsContentTests` pins some of it.

## What other lanes must know

- Lane D: `detail.firstRun.when.weeks.body`, `detail.firstRun.when.months.body` and `onboarding.finale.later.body` still speak of
  calibrating and of an early estimate.
- Lane F: body age's part of 3.12 (h) is done. The group's name "Updated weekly" is not (`home.notebook.when.longer`).
- `Insights.ReportCopy.hazeBodyAgeCalibrating` still says "Body age is still calibrating" in the report's text.

## Checks

On Linux, no simulator; each on the tree it names. Times and machine load are left out: several lanes share the machine.

| Step | Command | Result |
|---|---|---|
| 1 (`1c5d3890`) | `typecheck.sh app debug` | 0 errors, 0 warnings |
| 1 | `typecheck.sh uitests debug` | only the 6 known Linux-only errors |
| 1 to 3 (`b47adfbc`) | `run.sh --filter` (guards, readouts, AgeEngine) | 581 tests, 1 failure: `DynamicTypeSourceGuardTests` on `App/Home/Scene/SceneSampleChrome.swift` (`minimumScaleFactor(`), the Home lane's file |
| 4 | `build-upper.sh` (AppCore, AppPresentation, full bodies) | 0 errors, 0 warnings |
| 4 | `build-tests.sh AppPresentationTests` | 0 errors, 0 warnings |
| 4 | `typecheck.sh app debug`, `typecheck.sh widget debug` | 0 errors, 0 warnings |
| 4 | `typecheck.sh uitests debug` | only the 6 known Linux-only errors |
| 4 | `python3 tools/strings.py check` | clean |

Text widths, measured with the app's own font files at every text size: every word of the page fits the narrowest column (216 pt, a
320-pt screen), the widest at AX5 being 202 pt; the card's number with its unit takes 126 of 256 pt at AX5, and "Early" goes under
it there. On a 375-pt screen and wider it stays beside the number at every size.

## For the Mac round and the phone

Only the Mac can run these:

- Unit tests: `HomeReadoutsModelTests` (`bodyAgeWithoutAnEstimate`, `earlyEstimateFromLatestWeekly`), `SceneScreenModelTests` (the first
  run's `isReadingHistory`), `SceneFocusSettingsModelTests` (the one switch), `AppCopyLanguageTests`, `SceneServiceTests` and
  `BodyAgeOptOutSceneTests` (the widget's line).
- UI tests: `HomeTests.testBodyAgeIsOpenAtOnce`, `NotebookFitTests.testBodyAgePagesFit`, the two body-age audits in
  `AccessibilityAuditTests`.
- Screenshots: `detail-bodyAge`, `detail-bodyAgeCalibrating`, `notebook` and `home-more`.

To look at on the phone:

- The page: the number is there in the first frame; "Real age 36" does not touch the pen line, over or under the dashed line; at the
  largest text size those words stand under the chart, and only the last day is printed.
- The card in the sheet: "33" with a small "yrs", the sentence under it; "Early" after the number while it is an early one.
- Settings, Scene & focus: one row, "Show body age". Off, the card, the entry and the widget's line are gone, and the person in the
  picture keeps changing with the nights. Someone who had hidden body age with either old switch finds it off.
- The older widget (Release): a tap says "Body age −3 yrs" for three seconds.
- Without a birthday in Health: "By our formula, your body age differs by", the difference with its sign, no chart.
