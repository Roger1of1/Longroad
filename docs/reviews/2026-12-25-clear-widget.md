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

- Done:
  - The walking rule, `SceneParameters.walkingByDay(focusActive:)` (`Sources/SceneEngine/SceneParameters+ByDay.swift`), with
    `figureEnergyBand`, which it reads, moved to SceneEngine unchanged. Nothing calls the rule yet, so no picture changes with it.
  - SceneEngine 3.15.0: the figure is never faded (`figureOpacity` is always 1), and the reason of the morning's recorded figure age
    travels beside its level (`SettlementFacts.figureAgeCause`, `SceneParameters.figureAgeCause`, VitalsCore's `FigureAgeCause`).
- Next: the sky piece's new place and the band of the line; then the line itself.
- Open: nothing yet.

## Decisions

- **The walking rule is the plan's sentence, read literally.** Standing or reading becomes walking when no focus session runs, the
  body is not recovering from a workout and the energy he is drawn at is high or steady. An unknown energy counts as steady, as the
  picture draws it. `PostureMapper` turns a sitting person into `.resting` after a workout, on a Very low morning and near bedtime,
  and `.resting` stays; so on a Very low morning he walks only while the person is on their feet or has just sat down.
- **For lane C:** call it once, on the parameters about to be drawn, before anything reads them (`parameters.walkingByDay(focusActive:)`);
  never on a snapshot that is stored. It returns the same value when nothing changes, and applied twice it changes nothing more.

- **`figureOpacity` stays in the encoding** and is always 1: stored formats only grow, and every renderer reads it. The rule that
  computed it and its constants are gone. `SettlementFacts.ageHalfWidth` stays for the same reason; nothing reads it any more.
- **A cause never travels without a level.** `SettlementFacts` drops a cause that comes without one, and the composer drops both for
  the no-data sketch and the cause alone when body age is off (the grown-up drawn then is a setting, not something the body did).

## Checks

- `tools/linux-check/run.sh --filter SceneEngineTests` with the rule: 314 tests in 57 suites passed (25 December, 07:33 UTC).
- SceneEngine 3.15.0: `run.sh --filter "SceneRenderingTests|SceneEngineTests|InsightsTests|WidgetCoreTests|VitalsCoreTests"` (07:55 UTC): of 1058 tests every one
  passes but one that is not this lane's (`StoredNameGuardTests`, "Every constant named like a stored name is pinned, or said not to be
  stored": `AccessibilityID.Scene.keyRow` of `5f2d97c1` wants a line in the guard's `notStored`). The new fingerprints
  (`MorningTierGoldenTests` 0xf3f3_79cb_8d17_0ba9 and 0x248e_2897_f8a6_d582, `RecoveringSceneTests` 0xa2a7_8bfd_4227_c0e3) were computed on
  Linux; they do not depend on the math library, and the Mac round confirms them.
- Type-check on Linux of the same change: VitalsCore, SceneEngine, Insights, AppCore, AppPresentation, SceneRendering, WidgetCore and
  the tests of AppCore, WidgetCore and SceneRendering: no error, no warning.

## For the Mac round and the phone

(What must be looked at there.)

### What each change does to the widget's view tree

(Every widget build states it, with the memory number.)
