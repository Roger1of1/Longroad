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
  - The Home Screen widgets' layout (`SceneLayoutMetrics`): the band the words stand in (`SceneLineBand`), the sky's piece under it, small
    (0.79, 0.37) and medium (0.80, 0.33), both 0.165 large, and the medium one's top margin 0.19, so that his head stays under the words.
    `tools/watercolor-art/scene_picture.py` has the same numbers. The straight ground line and the rule that moves the piece away from a
    steep one are lane H's.
  - The shared rules of 3.13 (e), one each for Home and the widget: `ReadinessSummary.shareOffUsual`/`percentOffUsual`
    (Insights), `TypicalSteps.of`/`behindWalk` (AppCore), `UsualNight` (Insights; `NotebookWeek.usual(_:)` calls it), `WalkSteps`
    (VitalsCore), and `ActionParameterCalculator.walkGoal`/`walkMinutes(typicalSteps:ageYears:)` split out so that they can be asked.
  - The advice's kind beside the day's sentence (`DayAdvice`, VitalsCore; `SceneParameters.advice`, `SceneSnapshot.eveningAdvice`) and the
    time his age was set (`SceneSnapshot.figureAgeSetAt`), both optional and left out of the encoding when nil: the widget's line is made
    from the kind, never from the sentence's words.
- In work, committed as it stands so that nothing is lost, **not built or tested yet** (the queue for the four cores was full):
  - the day's numbers beside the person's usual ones, travelling with the picture as one optional value (`DayReadout`, VitalsCore;
    `SceneInputs.readout`, `SceneParameters.readout`): last night's hours beside the usual night (`NightHours`, both or neither, whole
    minutes), the week's recovery in whole per cent off the usual (nil under 5%), the typical day's steps beside the goal where they gave
    today's walk its length (`WalkSteps`), and whether his age is the morning before's for the same reason
    (`FigureAgeShadow.repeatsTheMorningBefore`). From today's settled report only, left out of the encoding when nil. AppCore puts them
    together in one pure place (`UsualDay.swift`); the usual night and the typical day are read together, once a day and settlement;
  - the words and the touch wired into the widget (`DrawnFigureWords`, `NextFactIntent`, the provider's `withWords`), on the plan's older
    rule; section 3.13 (one touch names the whole picture) replaces it next;
  - one rule for every still (`DrawnFigurePicture`): a frame of his clip in the light picture; the child's walk is his plain loop;
  - the tester's line, the stopwatch, the clip preview and the figure preview in the Internal build alone; Settings' "Moving widget" row
    under a plain name; `LONGROAD_STILL_WIDGET`, a build whose widget never moves.
- Next: plan 3.13 as it was changed at 04:20: the hours in the line, and the three words with one touch.
- Open: nothing yet.
- **For the merge: SceneRendering's version.** The layout's paragraph in `SceneRendering.swift` is 3.40.0, as the lead numbered it;
  `SceneRendering.version` keeps the highest number, 3.41.0. Later commits of this lane that change what a build draws add to the same
  paragraph.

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

- The layout: `run.sh --filter SceneRenderingTests` (08:01 UTC): 142 tests in 18 suites passed, the new `SceneLineBandTests` among them: on
  the seven sizes of either family, four slopes, both sides and three weathers the piece is whole, under the words (1 pt at the least, on
  the medium one) and over the ground (19 pt at the least), and his hair is under the words at every place on the road (2 pt at the least,
  on the medium one's steep roads).

## For the Mac round and the phone

(What must be looked at there.)

### What each change does to the widget's view tree

(Every widget build states it, with the memory number.)
