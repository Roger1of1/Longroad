# Clear first minute, lane E: the widget

Date: 25 December 2026 (UTC; 24 December in Seattle). Branch `claude/clear-widget`, cut from `claude/clear-first-minute` at `5f2d97c1`.
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), sections 3.8.1 to 3.8.4, the widget rows of 3.9, 3.10 (e) and (h),
3.12 (a) and, over all of them, 3.13; the work is described in 6.5. How the widget works now:
[widget-animation.md](../handoffs/widget-animation.md), "The words in the sky, and the touch" and "A build whose widget does not move".

## What this lane builds

1. SceneEngine 3.15.0: one pure rule for who walks by day (`SceneParameters.walkingByDay(focusActive:)`, shared with Home), the reason
   behind the figure's age, the day's advice and the day's numbers travelling with the picture, and a figure that is never faded.
2. The widget's one line in the sky, and the sky's piece whole under it.
3. One touch that turns the line into the person's number beside their usual and names the whole picture for ten seconds.
4. Clean stills, the figure walking by day, the child's plain walk loop.
5. The add-widget gallery's picture and words, and the tester's line and rows only in Internal.
6. A build whose widget does not move (`LONGROAD_STILL_WIDGET`), ready to switch on.

Not in this lane: the second step (plan 3.8.5).

## State

- Done:
  - The walking rule, `SceneParameters.walkingByDay(focusActive:)` (`Sources/SceneEngine/SceneParameters+ByDay.swift`), with
    `figureEnergyBand`, which it reads, moved to SceneEngine unchanged. Home and the widget call it.
  - SceneEngine 3.15.0: the figure is never faded (`figureOpacity` is always 1); the reason of the morning's recorded figure age beside
    its level (`figureAgeCause`), the time it was recorded (`SceneSnapshot.figureAgeSetAt`), the kind of the day's advice (`DayAdvice`)
    and the day's numbers beside the person's usual ones (`DayReadout`: last night's hours, the week's recovery in per cent off the
    usual, the typical day's steps beside the goal, whether his age is the morning before's for the same reason). All optional, left
    out of the encoding when nil, from today's settled report only.
  - The shared rules of 3.13 (e), one each for Home and the widget: `ReadinessSummary.shareOffUsual`/`percentOffUsual` (Insights),
    `TypicalSteps.of`/`behindWalk` (AppCore), `UsualNight` (Insights; `NotebookWeek.usual(_:)` calls it), `WalkSteps` (VitalsCore), and
    `ActionParameterCalculator.walkGoal`/`walkMinutes(typicalSteps:ageYears:)`.
  - The Home Screen widgets' layout (`SceneLayoutMetrics`): the band the words stand in (`SceneLineBand`), the sky's piece under it: small
    (0.82, 0.375) and 0.135 large (lane H's last numbers), medium (0.80, 0.33) and 0.165, the medium one's top margin 0.19.
  - The words: what they say (`WidgetFacts`), the touch (`WidgetTap`), the entries (`SceneWidgetTimeline.withWords`), where they stand
    (`SceneLinePlaces`), the view (`DrawnFigureWords`) and its intent (`PictureWordsIntent`).
  - One rule for every still (`DrawnFigurePicture`): a frame of his clip in the light picture; the child's walk is his plain loop.
  - The tester's line, the stopwatch, the clip preview and the figure preview in the Internal build alone; Settings' "Moving widget" row
    under a plain name; `LONGROAD_STILL_WIDGET`.
  - He rests through the night (`SceneInputsBuilder.habitualBedtimeOfSceneDay`): after midnight the usual bedtime was already the coming
    evening's, so he got up from his rest at 00:00 to sit, and by the new rule he would have walked until 04:00.
  - The handbook's sections, the contact sheet ([words.jpg](media/2026-12-25-clear-widget/words.jpg)), two pictures to show a
    person ([day.jpg](media/2026-12-25-clear-widget/day.jpg), [evening.jpg](media/2026-12-25-clear-widget/evening.jpg)) and their tool
    (`tools/watercolor-art/render_widget_words.py`).
  - The simulator check touches the words: the Internal build's words test (`Widget/DrawnFigure/WordsTestWidget.swift`, the drawn widget over
    a made-up morning; small with the toggle, medium with the button), a second UI test (`testTouchTheWords`) and the script's step 3c.
- In work: the last type-check and the last filtered tests.
- Next: see "For the Mac round and the phone".
- **For the merge: SceneRendering's version.** This lane's paragraph in `SceneRendering.swift` is 3.40.0, between 3.39.0 and 3.41.0;
  `SceneRendering.version` and its pin stay 3.41.0.

## Known

- **The running grown-up's hair in the words' band** (lane H's finding: 2.4 pt on the small widget's steepest hill from u = 0.93, 4.5 and
  3.2 pt on the medium one's two steep hills): solved here without touching the layout or his place. While he runs there the line stands
  that much higher (3.3 pt on the small widget, 5.4 on the medium one, at most), as wide and as large as ever.
- **On a run on the steepest hill the small widget's word by the sun shrinks** to 0.74 of its 12.5 pt on the largest iPhone and 0.58 on
  the smallest, for the few steps in which the flying hair passes it. Everywhere else both words keep 0.85 or more.
- **At dusk on the medium widget** the fading sun may sink behind the top of the word under it, where the piece is at the left and no other
  place is free. Everywhere else the word leaves it room to sink.
- **The walk's sentence.** The gallery's sample says the plan's "Take a 25-min walk"; the day's own line is Home's, whatever ActionEngine's
  words are when lane F's are in. The two must agree (`WidgetFacts.Rest.sampleWalk`).

## Decisions

- **The walking rule is the plan's sentence, read literally.** Standing or reading becomes walking when no focus session runs, the
  body is not recovering from a workout and the energy he is drawn at is high or steady. An unknown energy counts as steady, as the
  picture draws it. `PostureMapper` turns a sitting person into `.resting` after a workout, on a Very low morning and near bedtime,
  and `.resting` stays; so on a Very low morning he walks only while the person is on their feet or has just sat down.
- **`figureOpacity` stays in the encoding** and is always 1: stored formats only grow, and every renderer reads it. The rule that
  computed it and its constants are gone. `SettlementFacts.ageHalfWidth` stays for the same reason; nothing reads it any more.
- **A cause never travels without a level.** `SettlementFacts` drops a cause that comes without one, and the composer drops both for
  the no-data sketch and the cause alone when body age is off (the grown-up drawn then is a setting, not something the body did).
- **The words read the picture and nothing else**, so a line can never name a state that is not drawn. The numbers are used only where
  they agree with the reason: hours above the usual never stand beside "slept less".
- **The repeated morning's plain pair is for the length of sleep only**, as the plan's table has it; another repeated reason keeps its words.
- **Hours in whole minutes, steps to the hundred, the usual read once a day and settlement**, so that a tiny shift makes no new picture.
- **Where Home has no sentence** (after 20:00 without advice, the first days) the widget keeps its own lines about the energy (3.10 (h)).
- **The line is a second control, a button** under the toggle's reach: if a phone keeps a control's touches to its frame, a touch on the
  words still answers, only a moment later, with the new timeline.
- **Every still is a frame of his clip** in the light picture. The painted scene stands in only where no frame can be drawn.
- **The hint is counted over both sizes** and by answered touches only.

## Checks

- `tools/linux-check/run.sh --filter SceneEngineTests` with the walking rule: 314 tests in 57 suites passed (25 December, 07:33 UTC).
- SceneEngine 3.15.0, `--filter "SceneRenderingTests|SceneEngineTests|InsightsTests|WidgetCoreTests|VitalsCoreTests"` (07:55 UTC): 1058 tests,
  every one passes but `scene.keyRow`'s pin, added since. The new fingerprints (`MorningTierGoldenTests` 0xf3f3_79cb_8d17_0ba9 and
  0x248e_2897_f8a6_d582, `RecoveringSceneTests` 0xa2a7_8bfd_4227_c0e3) were computed on Linux; they do not depend on the math library, and
  the Mac round confirms them.
- The words' code, `--filter "SceneLine|SceneSkyClearance|WidgetCoreTests|SceneWidgetEntry|DrawnFigure|Guard|SceneRenderingTests"` (13:49 UTC,
  the first complete run): 344 of 349 tests passed. The other five were this lane's own limits on the smallest widgets (141 to 155 pt high,
  the iPhone SE and mini): there the hint met the sun and the hill's word was set smaller. Both rooms are shares of the picture's height
  since, as the line's band is.
- `tools/widget-sim-check/tests`: `test_script.py` 26 tests, `test_names.py` 7, all pass.
- The words' ink: `render_widget_words.py check`: 4.95:1 at the least (the hill's wash at night), 5.47:1 on the sky, 4.5:1 asked.

## For the Mac round and the phone

(What must be looked at there.)

### What each change does to the widget's view tree

(Every widget build states it, with the memory number.)
