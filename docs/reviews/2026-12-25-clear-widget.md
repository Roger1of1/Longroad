# Clear first minute, lane E: the widget

Date: 25 December 2026 (UTC; 24 December in Seattle). Branch `claude/clear-widget`, cut from `claude/clear-first-minute` at `5f2d97c1`.
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), sections 3.8.1 to 3.8.4, the widget rows of 3.9, and 6.5.

## What this lane builds

1. SceneEngine 3.15.0: one pure rule for who walks by day (`SceneParameters.walkingByDay(focusActive:)`, shared with Home), the reason
   behind the figure's age travelling with the picture (`figureAgeCause`), and a figure that is never faded.
2. The widget's one line in the sky, and the sky's piece whole under it.
3. A tap on him that answers with a reason (`WidgetFacts`, `NextFactIntent`).
4. Clean stills, the figure walking by day, the child's plain walk loop.
5. The add-widget gallery's picture and words, and the tester's line and rows only in Internal.

Not in this lane: the second step (plan 3.8.5).

## State

- Done: the walking rule, `SceneParameters.walkingByDay(focusActive:)` (`Sources/SceneEngine/SceneParameters+ByDay.swift`), with
  `figureEnergyBand`, which it reads, moved to SceneEngine unchanged. Nothing calls the rule yet, so no picture changes and no
  version moves.
- Next: the rest of part 1, SceneEngine 3.15.0 (`figureAgeCause`, `figureOpacity` always 1).
- Open: nothing yet.

## Decisions

- **The walking rule is the plan's sentence, read literally.** Standing or reading becomes walking when no focus session runs, the
  body is not recovering from a workout and the energy he is drawn at is high or steady. An unknown energy counts as steady, as the
  picture draws it. `PostureMapper` turns a sitting person into `.resting` after a workout, on a Very low morning and near bedtime,
  and `.resting` stays; so on a Very low morning he walks only while the person is on their feet or has just sat down.
- **For lane C:** call it once, on the parameters about to be drawn, before anything reads them (`parameters.walkingByDay(focusActive:)`);
  never on a snapshot that is stored. It returns the same value when nothing changes, and applied twice it changes nothing more.

## Checks

- `tools/linux-check/run.sh --filter SceneEngineTests` with the rule: 314 tests in 57 suites passed (25 December, 07:33 UTC).

## For the Mac round and the phone

(What must be looked at there.)

### What each change does to the widget's view tree

(Every widget build states it, with the memory number.)
