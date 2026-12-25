# Clarity pass, lane A: body age opens

Dated 25 December 2026 in UTC (the evening of 24 December in Seattle). Branch `claude/clear-body-age`, cut from
`claude/clear-first-minute` at `5f2d97c1`. The specification is the
[plan](../plans/2026-12-24-clear-first-minute.md), sections 3.5, 3.9 (the one body-age switch), 5 and 6.1 (D-UI-25).

## What this lane builds

Body age opens at once, as one number and one sentence, on today's formula (AgeEngine 3.7.0; lane B changes the formula), in
every place it is drawn: its page, the card on the Details sheet, the classic Home's entry, the sample
(`App/Example/ExampleHomeScreen.swift`), the older widget's three-second line, and one switch in Settings instead of two.

1. The veil goes everywhere, with the state that remembered it (`bodyAgeRevealed`, `revealBodyAge`, the reset on leaving the
   app). The UI tests wait for signs that do not depend on it. First, so that the other lanes edit files without it.
2. The page's new order and words; the chart with one line for body age and one dashed line for the real age; the card; the
   states without a number.
3. "Show body age" in Settings, one switch over the two stored preferences.
4. The older widget's three-second line without the range.
5. What nobody reads any more: the range, "on par with your peers", the calibration checklist, and their strings and tests.

## State

- Done: this note; step 1 (the veil is gone from every place, with its state, its nine strings and its identifiers; the page,
  the card and the entry open on today's words, still with the range).
- Next: step 2.
- Open: steps 3 to 5; the full checks; the review of the whole diff.

## Decisions

- `App/Notebook/HatchedVeil.swift` is `App/Notebook/HatchLines.swift` now. The veil is deleted; the hatch pattern itself stays,
  because the usual band of the charts and the forecast scorecard draw it.
- Two things only the veil used are gone with it: `ReadoutEntry`'s second, tappable layer (`measureIsInteractive`) and the
  leading piece of `BesideOrUnderLayout` (`pieceLeads`).
- The UI tests that waited for "Tap to show" on Home with Notes open wait for the summary line (`Scene.summary`), which is drawn
  once the readouts are read. The Body age page's sign is `Detail.bodyAgeValue`, on the number. The Notebook's card is there
  from the first frame ("Not yet"), so `HomeTests.testBodyAgeIsOpenAtOnce` waits until its words hold a figure.
- The screenshot stops `home-bodyAgeShown` and `detail-bodyAgeShown` are gone: `home-more` and `detail-bodyAge` show the same
  screens now. The tour's launch count is corrected with them (249, counted by compiling its lists).
- Three more things had no other user and are gone: `AppLaunch.reveal`'s `evidence:` parameter, `NotebookFitTests`' drag
  before the tap on "Show", and the `.notebookPill` shorthand (the pill itself stays, on the landing cards).

## What another lane must know

- Lane B: the Methods page still says that Home keeps body age hidden until it is shown
  (`Sources/AppCore/Settings/MethodsContent.swift`, "Where the numbers come from", the paragraph on the baseline age), which
  stopped being true with step 1.

## Checks

Step 1: `python3 tools/strings.py check` clean; the app target type-checks (`typecheck.sh app debug`, 0 errors, 0 warnings; the
unused `.notebookPill` shorthand was deleted after that run); the UI tests type-check but for the six errors Linux always gives
(`NSPredicate(format:)`, `NSNumber`, `executionTimeAllowance`, listed in `run-all.sh`).

## For the Mac round and the phone

Nothing yet.
