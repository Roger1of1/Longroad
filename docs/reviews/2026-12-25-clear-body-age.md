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

- Done: this note.
- Next: step 1.
- Open: steps 2 to 5; the full checks; the review of the whole diff.

## Decisions

None yet.

## Checks

None run yet.

## For the Mac round and the phone

Nothing yet.
