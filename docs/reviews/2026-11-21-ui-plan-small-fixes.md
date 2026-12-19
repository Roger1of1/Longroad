# UI plan, small fixes lane (U-8, U-9, U-11; 21 November 2026)

The lane for three small items of the UI plan Roger approved on 20 and 21 November 2026 (Seattle time), on
`claude/ui-plan-small-fixes`, cut from `claude/sleepy-meitner-fcf9up` at `cbf649ee`. Nothing here is pushed. Every change is
checked on Linux (below); how it looks waits for the next Mac round, and nothing here claims anything about that.

## Roger's decisions, quoted

- The Notebook hub's road card, where "约 9,100" leaves the card in Chinese: "优化" (fix it).
- The three-stroke confidence tally and its words: "直接删掉把握大小这个说法，用户要确定性" (delete the notion of how sure the app
  is; users want certainty). He then agreed to keep the two words "Early estimate" / "早期估计" on the body age (a number that will
  change later must say so), without the stroke.
- The hub's "This week" tab: rename it "Last 7 days" / "最近 7 天" (it is a rolling seven days; review item A-19), and give the UI
  tests' sample data all four rows so the screenshot shows what a person sees.

## Outcomes

| ID | Outcome |
|---|---|
| U-8 | Fixed in `de33713e`. The projected value ("~9,100", "约 9,100") is measured, never guessed. The rule is `ProjectionLabelFit` (AppPresentation, pure, 8 tests, run on Linux): the plot takes what the value and its gap leave; when that would leave the line less than half the width, the value goes on a line of its own over the dashed line's end. The room is the wider of the value and a five-digit reference value in the same monospaced face, so the plot does not move when a projection crosses 9,999 to 10,000. **Hub** (`NotebookHubRoadLine`): a custom layout (`ProjectedValueLayout`) measures the value and the reference at their ideal sizes, keeps the 10-pt gap, centres the value on the end's height, and grows the drawing's frame by whatever the value reaches past the plot's top or bottom (`ProjectionLabelFit.overhang`), so it can no longer rise into the card's sub line. **Day so far page** (`StepsChart`): it could overflow too (an 80-pt room scaled with the text, which "约 25,000" outgrows from the larger sizes); it now measures the value unseen and sets the plot's trailing inset from it, 7-pt gap as before; when the value goes over the end, it takes the pencil note's row (the note only repeats the legend, and its arrow would point into the value). `LayoutDefectTests.testNotebookRoadValueStaysOnItsCard`: the calm day (four digits) and the long day (18,645), en and zh-Hans, the default size and AX3, no ink in the pad right of the card. |
| U-9 | Fixed in `d4bc48c4`. The three marks and High / Medium / Low confidence are gone: the slope entry on the classic Home (marks without words), the Recovery page's "\|\|\| High confidence", the previews. Deleted: `ConfidenceMarks` (view), `ConfidenceTally`, `SlopeReadout.confidenceMarks`, `EarlyBodyAgeEstimate.confidenceMarks`, `ReadoutText.confidenceWords`, `home.confidence.high/medium/low`, and the ink's `.tally` beat with `tallyMark` / `tallyLongest` (used only by the marks; `docs/specs/notebook-motion.md` updated). The `confidence:` slots of `ReadoutEntry` and `DetailFigure` are now `qualifier: Text?`. "Early estimate" / "早期估计" stays in words (`home.bodyAge.earlyEstimate`, renamed from `home.confidence.early`, whose namespace no longer described anything): after the entry's stamp and beside the page's figure, set as `marginLabel` (small caps, second ink, a size under the reading's name). Before, it was pen blue; alone, pen-blue small caps over the veiled entry's pen-blue "Tap to show" would read as a second control, which D-UI-9's colour rule reserves pen for. VoiceOver reads it as before (a plain text in the entry's combined label and on the page). The Recovery page's `detail.slope.conclusion.lowConfidence` keeps its key and place, reworded as given: "There isn't enough data yet, so the slope holds at gentle." / "数据还不够，所以坡度先停在缓坡。" Methods' body-age paragraph no longer mentions the mark in either language (`MethodsContentTests` now also checks it stays gone); the 95% confidence intervals and confidence sequences are untouched. The engine is untouched (`ConfidenceAssessor`, `ConfidenceLevel`, `ReadinessPolicy.displayTier`, `SlopeReadout.Conclusion.lowConfidence`); `SlopeReadout` is not `Codable` and not fingerprinted, so no stored or engine value changes. One motion key changes: the Recovery headline's written-once fingerprint was `(slope, marks)` and is now `(slope)`, so a device that already saw the page writes its headline once more. Documents: D-UI-9's rule "置信用三道计数刻痕加一个词" carries the dated amendment with Roger's words (see "Brief against the code"), the implementation plan's item 5, the product spec (section 6.4 and the Home hierarchy), `docs/architecture.md`, `docs/specs/notebook-motion.md` and the store checklist (`docs/release/app-store-submission.md`). Dated history (progress, research maps, older plans) is left as written. |
| U-11 | Fixed in `c8de83ea` (and `2787077d`: the two keys listed as counts that are never one). "Last 7 days" / "最近 7 天" and "Nothing to show for the last 7 days yet." / "最近 7 天还没有数据。" The readout catalogue takes digits only through placeholders (`strings.py check`, `ReadoutCatalogTests`), so the keys are `home.notebook.tab.week %lld` and `home.notebook.week.empty %lld`, filled with `NotebookWeek.dayCount`; the tab's case, identifiers and screenshot names are unchanged. The other `home.notebook.week.*` strings say nothing about "this week" (the range caption, the legend, the row names, "No reading"), and no VoiceOver text did; comments, the D-UI-19 spec line and the UI tests' messages now say "Last 7 days". **Sample week**: `ExampleDay.Script.calibrated` gains a sleep and a steps series (new script fields, empty for every other script): sleep about the usual 7 h 36 min with a short night (5 h 54 min), two long ones and one night with no record; steps about the usual 8,400 with a low day (4,300), a long walk (11,900) and today's 6,240 so far. The figure's row needs recorded mornings, which the calm day does not have (adding them would change Home's figure, the Notes, the hub's Today and the figure page in every calm-day screenshot), so the `notebook-week` stop and `AccessibilityAuditTests.testNotebookWeek` now run on `homeOldTimer` (the calm day plus seven recorded mornings), where the short night and the low day fall on an old-timer's morning and the long walk on a child's. **A bug this showed:** the ledger matched each head to its column day for day, but a figure-age record is keyed by its night's anchor day, so every head stood one column early and today's column always showed the dash. `NotebookWeek.headLevels(_:)` now matches a column with the night before it, as the sleep row does (`NotebookWeekTests.headsByTheirMorning`). `ExampleHomeTests.calmDayLedger` holds the sample's shape. |

## Brief against the code

- The tally sentence "置信用三道计数刻痕加一个词…" is in **D-UI-9**'s rules (`docs/specs/ui-design-decisions.md`), not D-UI-10;
  D-UI-10 item 5 is in the implementation plan's section 2 (`docs/plans/2026-10-10-ui-notebook-implementation.md`). The dated
  amendment is on the D-UI-9 sentence, with a one-line pointer on the plan's item 5; no new D-UI number.
- The new tab strings cannot keep their key names: a digit in a `home.` value must come through a placeholder.
- The UI tests' week had no figure heads either (not only sleep and steps), and the head row was misaligned (above).

## Tab width

Estimated from Alegreya Sans Medium's advance widths (`entrySentence`, 17.5 pt at the default size; the body style's scale at
each size; a CJK glyph taken as 1 em; each tab its word plus 2 x 12 pt of reach), against the 329 pt the header offers on a
393-pt phone: both pairs stay side by side through AX3 ("Today" + "Last 7 days" 318 pt, "今天" + "最近 7 天" 285 pt). At AX5 the
English pair was already a column with "This week" (392 pt) and still is (406 pt); the Chinese pair, which fitted with "这一周"
(321 pt), becomes a column too (361 pt). `RowOrColumnLayout` stacks them, as designed. On a 375-pt layout English stacks from AX3,
as it did. These are estimates without kerning or the system's CJK metrics: the Mac round shows the truth.

## Checks (21 November 2026, Linux)

- `tools/linux-check/run.sh` unfiltered, on `27135352` (the tree before the last commit): the build, the Python tools' tests (the
  simulator check, 49 tests, 2 skipped; the widget bake's skipped: no numpy or fontTools here), then 3212 tests in 467 suites with
  **one failure, this lane's**: `CatalogCountNounTests.countsBeforePluralNounsAreCovered` reported `home.notebook.tab.week %lld`
  and `home.notebook.week.empty %lld` (a count before a plural noun). The count is `NotebookWeek.dayCount` (7), never one, so both
  keys are listed in `neverOne` (`2787077d`). No bitwise fingerprint test failed (they carry glibc values since TS-4).
- The same run's slow type-check guard reported two expressions over the 2-s limit, both in files this lane does not touch,
  measured while three lanes compiled on four cores: `Sources/SceneEngine/ForecastCalibrator.swift:229` (2612 ms) and
  `Sources/FigureRig/FigureSkin.swift:90` (2400 ms). Not edited; the lead re-runs the guard on the integrated tree on a quiet
  machine.
- After the fix, `run.sh --filter "Catalog|Readout|Guard|ProjectionLabelFit|NotebookMotion"` on `2787077d`: 118 tests in 29
  suites, all passed (the catalog tests, the source guards, `ProjectionLabelFitTests` 8, `NotebookMotionTests`).
- `tools/strings.py check` ("目录与源码一致") and `selftest` ("全部通过"): clean.
- App type-check on stub SDKs (`tools/linux-check/app-typecheck/run-all.sh`, every step, on `c8de83ea`): the packages,
  AppCore and AppPresentation with full bodies, SceneRendering and its tests, WidgetCore, every Mac-only test target
  (AppCoreTests, AppPresentationTests, WidgetCoreTests, InspectCoreTests, WhoopClientTests, HealthKitSourceTests,
  VitalsCoreTests, StorageTests, IngestionTests), App and Widget in Debug, Release, Internal and Beta, and the SIL checks: 0
  errors and 0 warnings; no slow type-check ("58 logs, no expression over 2000 ms and no function body over 6000 ms").
  LongroadUITests had one error of this lane, `XCTAssertGreaterThan`, which the stub XCTest lacks (fixed in `27135352` with
  `XCTAssertTrue`); re-run, it has only its known Linux-only errors: four `NSPredicate(format:)`, one `NSNumber` as `CVarArg`,
  one `executionTimeAllowance`.
- AppPresentation's model tests (`NotebookWeekTests`, `ExampleHomeTests`, the readout tests) and `MethodsContentTests` are
  Mac-only: type-checked above, run in the Mac round.

## What the next Mac round must show

Screenshots that change, and what to look for:

1. `notebook` (en light and dark, zh-Hans light): the road card's "~9,100" / "约 9,100" ends inside the card, 10 pt after the dashed
   line's ring, centred on its height; the line is shorter than before (by about 12 pt in English and 31 in Chinese, estimated
   from Reddit Mono Light's widths: the room is now the five-digit "~88,888", about 72 pt, or "约 88,888", about 91, where it was a
   fixed 70); the card a few points taller where the value reached above the drawing. No "||| High confidence" anywhere (the hub never had it).
2. `notebook-week` (en light and dark, zh-Hans light): the tab reads "Last 7 days" / "最近 7 天", both tabs on one line; four rows:
   the figure's heads (child, grown-up, grown-up, old-timer, child, grown-up, old-timer, today's in the pen-washed column), the
   recovery glyphs, sleep bars with the dashed usual and a dash on the sixth column, steps bars with the dashed usual. The Home
   behind the sheet is the old-timer's day now (only its top edge shows).
3. `detail-road` (both languages): the value at the dashed end inside the card with its 7-pt gap; in English the plot keeps about
   its width (79 pt of room for 80 before), in Chinese it is about 18 pt narrower (the room reserves "约 88,888").
4. `detail-slope` (en light and dark, zh-Hans): no tally and no "High confidence" under the caption; the caption is the last line
   before the usual-range drawing.
5. Body age while calibrating, shown (`detail-bodyAgeCalibrating` after "Show", and the classic Home's body-age entry in the
   `homeBodyAgeCalibrating` scenario): "EARLY ESTIMATE" / "早期估计" in second-ink small caps, no mark; on the entry after the stamp,
   on the page at the figure's line end or under it. No screenshot in the tour shows the early estimate revealed (the stops keep it
   veiled): look at it in the simulator, light and dark, default size and AX3.
6. The classic Home (`home`, `public-home`, `beta-home`, the `home-more*` stops): the slope entry's eyebrow has no marks.

UI tests: `LayoutDefectTests.testNotebookRoadValueStaysOnItsCard` (new: 8 launches), `HomeTests` (the Notebook test taps the
Last 7 days tab), `AccessibilityAuditTests.testNotebook*` (now on the old-timer's day for the week) and `testHomeDetail*`,
`ScreenshotTour`. Mac-only unit tests touched: `NotebookWeekTests`, `ExampleHomeTests`, `HomeReadoutsModelTests`,
`SlopeReadoutTests`, `SmallReadoutsTests`, `BodyAgeFiguresTests`, `HomeLayoutTests`, `HomeSummaryTests`, `SceneHomeWordsTests`,
`MethodsContentTests`.

## Left open

- At AX5 the tab titles stack in both languages (estimate above). Keeping them on one line there would need a shorter word or a
  smaller tab face; not done without Roger.
- On the Day so far page at the accessibility sizes, the "now" value ("5,935", in the same large face) sits over the now dot and
  can reach above the plot's top inset into the row where the projected value now goes; the two are far apart horizontally only
  when the day is young. Not measured; look at `detail-road` at AX3 and AX5 in the Mac round.
- The calm day's earlier reports still say 7.2 h asleep every night (`NightCoverage`); the new sleep series is what the ledger
  reads. Nothing shows both, so they were not reconciled.
- The figure's row in the screenshot depends on the hub's figure read finishing before the tour's shot (the ledger's anchor
  appears when the week is read); if the row is missing in `notebook-week`, the tour needs to wait for a head.
