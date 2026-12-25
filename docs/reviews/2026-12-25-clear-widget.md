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
- In work: nothing. The lane's work is on `claude/clear-first-minute` since `a830b75b`. The answers to the outside review (below) end with
  `28aab6bd`.
- Not done: the second step (plan 3.8.5), which is not this lane's. Nothing here has been seen on a simulator or a phone yet; the pictures are
  drawn on Linux from the app's own tables and fonts.
- Next: the Mac round and the phone (the last section).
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
- **The walk's sentence stands twice.** The gallery's sample ("Take a 25-min walk", `WidgetFacts.Rest.sampleWalk`) is one of Home's two for a
  walk (`ActionConstants+Copy.swift`), in both languages. `WidgetOneNameTests.sampleWalk` holds the two together: whoever rewords one rewords
  the other.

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

## A review from outside, and what was done about it

A reader who had not built any of it went through the widget, its words, its touch and the data behind them (25 December, 09:10 Seattle).
Each finding was checked against the code first.

1. **An earlier night was told as last night's.** True: the settlement stays current for 36 hours, and his age, the hours and Home's report followed
   it. So after a night without the watch, and on every morning until the new night is in, the picture and Home gave the hours of the night
   before. Now one rule, `AppCore.LastNight`: a settled night is last night for twenty hours after its main sleep ended. After that the hill and the
   sky stay, and nothing is said of a night: no age, no reason, no hours, no advice behind Home's sentence. Home's cell and answer say "waiting"
   by themselves. Past midnight, and for someone who works at night, nothing changes.
   *Two edges, left as they are.* The timeline a widget has already been given is not cut between the end of last night (03:00 after waking at
   seven) and 04:00, when the scene day ends and a new picture is made. And a settled night whose main sleep is not on record is no night that can be
   named: the picture says nothing of it, where it used to draw his age.
2. **Before the first settled night everybody read "Awaiting WHOOP score".** True: that day's cycle has no name of a night yet, and whatever was not an
   Apple night was taken for WHOOP's. Now (`SubtitleComposer.AwaitedNight`): "Waiting on sleep data" until 14:00, "Wear your watch to bed" / 今晚戴着表睡
   from then until 04:00. The picture made in the morning changes at 14:00 by itself. WHOOP is named only where the person chose it as the source of
   their nights, or where the latest cycle on record is WHOOP's.
   *Two differences from the plan.* The words were to be Home's "Wear your watch tonight"; that is 23 letters, and the small widget's line holds 22 and
   cuts the rest. And where this morning's sleep is on record and only has to settle, the first sentence stays: whoever wore the watch is not told to.
   *Left.* The scene service cannot know whether a WHOOP is connected before its first cycle is in; for those minutes, in the Internal build, the words
   are the watch's.
3. **Over somebody who sat and read, the line advised a walk.** True, on the painted widget too, beside "End focus". Now the line is the session's
   (`SceneWidgetEntry.session`): "Focus until 10:22 AM", "Walk until 10:32 AM", to the minute because the stretch is planned; "Focusing" where the
   picture does not know the end, "Exercising" in a workout. A touch leaves the line, names the sky and the hill, and says nothing of last night.
4. **"High energy until 2:45 PM" could stand until 2:50.** True: the end was rounded to the nearest quarter hour, as on Home, but on the widget nothing
   changes the line before the energy itself does. It is rounded up there now: "until 3 PM".
   *Left, for whoever has Home's words.* Home says "until about 2:45 PM" for the same end until that has passed, so the two can be a quarter of an hour
   apart. They would agree if `ApproximateClock.quarterHour` rounded up for everyone.
5. **22 minutes under the usual was "as usual" one morning and "so you look old" on another.** True: the daily age judges a night against its own
   baseline, the usual beside it is the last weeks' mean, and any difference was enough. The hours stand beside a child or an old man now only
   when the two are more than 30 minutes apart; else the line is the reason alone ("Slept less, so you look old"), and a touch leaves it.
   *Left, for whoever has Home's words.* `SceneAnswer.slept` prints the two hours under "You slept less, …" at any difference.
6. **VoiceOver could miss the answer.** True: it came as another element and was gone after ten seconds. The button's value is now the line and the
   whole answer ("Take a 25-min walk. 5,800 steps a day, goal 8,000. High energy. 7-night recovery: low"), so nothing has to be touched to hear it. A
   touch still answers and then opens the app.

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
- The same filter after that (13:57 UTC): 349 of 350 tests passed. The one that failed was a limit of this lane's typed wrong, 98 % for the hill's
  word on the smallest small widgets where 97.8 % is measured; it says 97 % now (`fd52e71a`).
- Every Linux suite of the packages this lane changed, on the joined tree (14:01 UTC): 1575 of 1580 tests passed. One of the five was this
  lane's (`NotebookTextStyleTests` counts the readers of the Bold Text weight, and `notebookLine` is a third), four came from other
  lanes. All five are put right on `claude/clear-first-minute`, whose full Linux run then passed at `a830b75b`: 3,830 tests in 569 suites, the
  lead's run.
- The type-check of this lane's tree (ended 14:06 UTC): the packages, the widget and the app in debug, release, Internal and Beta, `WidgetCoreTests`,
  `AppCoreTests` and `VitalsCoreTests` without an error or a warning. The UI tests show only the three gaps `run-all.sh` names as Linux's own.
- **After the outside review** (25 December, from 09:57 Seattle, this branch with `claude/clear-first-minute` at `daae9a19` in it):
  - The matching tests (the widget's, last night and the awaited night, the readouts, every source guard): 290 of 291 in 53 suites passed. The one
    that failed was not this lane's: a comment in `FigureAgeAdvice.swift` named a constant that only the rule's own files may name. It is reworded
    on `claude/clear-first-minute`.
  - The type-check of the packages, the widget and the app in all four builds, `WidgetCoreTests`, `AppPresentationTests` and `AppCoreTests`: no error,
    no warning (ended 10:11). The UI tests show only the gaps `run-all.sh` names as Linux's own, none of them in `WidgetSimCheckTests`.
  - Only a Mac runs `SceneServiceTests`, `SceneLastNightTests`, `SessionWithoutSceneTests`, `AppCopyLanguageTests` and `HomeReadoutsModelTests`,
    which hold a good part of points 1 to 3. On Linux they are type-checked and nothing more.
  - The simulator check would have been fooled by point 6: at rest the control's value now holds both sentences it looks for. It takes the words for
    an answer only when the line at rest is gone from them (`WidgetSimCheckTests.isAnswered`).
- `tools/widget-sim-check/tests`: `test_script.py` 26 tests, `test_names.py` 7, all pass.
- The words' ink: `render_widget_words.py check`: 4.95:1 at the least (the hill's wash at night), 5.47:1 on the sky, 4.5:1 asked.

## For the Mac round and the phone

### On the Mac

1. The close-out as always. Linux compiles this lane's code against stand-in SDKs, and it runs neither `SceneServiceTests`, `SceneTodayDetailTests`,
   `SceneWidgetTimelineTests` nor the app's own tests: a first failure is most likely there. Two of them are new, `theSceneDaysBedtime` and
   `restsThroughTheNight`.
2. `tools/widget-sim-check.sh`, after the build that should go to the phone. New is step 3c, the touches, and its line `VERDICT TOUCHES …`.
   - **All four hold:** look at the pictures `touches/widget_sim_touch_him_00…03`. If the words are there in the first or second of them,
     the toggle shows its other state with the touch, as planned. If they come only after about a second, it did not, and only the new timeline
     changed them: the button would do the same, more simply.
   - **"him" or "line" fails:** no answer came. Look at `touches.log`: the control's frame, or the intent.
   - **"again" or "far-side" fails:** a control lies where none should.
3. In its report, the memory line. The last one was a peak of 54.9 MB of 58 on the simulator (18 December, `c806f1c8`; 57.7 on 2 December, before
   v4's smaller packs). This lane
   takes timers away and adds a few texts, so it should not rise. The two judged widgets have no words on a fresh simulator; the reading "with the
   words test" does, and is said without being judged.

### On the phone

With the Beta (the build people get) and then, for points 3 and 4, the Internal build, whose gallery has "Longroad — words test (MVP)".

1. **Gallery.** Edit, Add Widget, Longroad, Hillside Walker: small and medium show him walking on a hill under a sun, "Take a 25-min walk" along the
   top and the sentence "… Tap for more." No grey box and no black, there and in the first seconds after adding.
2. **The line.** Before eleven it is last night, from eleven the day's sentence. Compare both with Home: the same hours, the same words.
3. **Twenty touches on him,** each after the line is back. Count: how many answered, and did the words change under the finger or a moment later?
   Then twenty on the words test's medium size, which has the button. The better one stays (`DrawnFigureWords.chosen`).
4. **Ten quick touches.** The app opens at the second or third one; go back and go on. The widget may never be black, blank or without him.
5. **A touch on the line** answers too, at most a moment later. **A touch on the far side of the hill** opens the app. **A second touch while the
   words stand** opens the app on what the line was about: last night's on him, the recovery's on the hill.
6. **After ten seconds** the line is back by itself. After three answered touches "Tap for more" is gone from both sizes.
7. **The looks:** dark, tinted, clear, the largest text size, a sun, a cloud and rain; the words never touch him, the sun or the road.
   Where the phone hides private content while it is locked (StandBy): no words.
8. **Still:** Reduce Motion on, and Settings, "Moving widget" off: one clean frame of him in the same picture, the words and the touch as before.
9. **VoiceOver:** "What the picture says", then the line and the whole answer, "button"; after a double tap the three words as one text, and
   another double tap opens the app.
10. **The night:** near bedtime he sits and rests, and he is still resting at 00:30. At 04:00 the day begins.
11. **One hour on the Home Screen,** then a workday and a night: the battery's share for Longroad, and whether he ever stood still, black or double.
12. **A night without the watch.** The next morning: the hill and the sky as the day before, a grown-up in the picture, no hours of sleep on the
    widget or on Home ("Last night: Waiting"), and no "you look old" from the day before.
13. **The first day, before any night has settled** (a phone that has never worn a watch to bed): in the morning the widget says "Waiting on sleep
    data", after 14:00 "Wear your watch to bed", without the app having been opened in between.
14. **A focus session,** started in the app: the widget says "Focus until …" with the end of the stretch, "Walk until …" in the break, and the day's
    line again after "End focus". The same on the Release build's widget, beside its button.

### If something does not hold

In this order: the button instead of the toggle (`DrawnFigureWords.chosen`, one constant); the line alone, without a touch (`WidgetLine.answer`
nil in `SceneWidgetTimeline.withWords`); a build whose widget does not move (`LONGROAD_STILL_WIDGET`, four steps in the handbook).

### What each change does to the widget's view tree

| Change | View tree | Timers, entries, files |
|---|---|---|
| The words | `DrawnFigureWords` beside the picture in one `ZStack`, after it; nothing holds both. At rest: one clear button of the strip's size, and one toggle whose two states WidgetKit draws ahead: two texts off, up to three on. While the answer stands: up to three texts, no control | no timer; at most two more entries in a timeline; no font, no picture |
| He walks by day | the same clip view with another clip: the child's walk has 20 lanes, where the long stretch he played standing has 100 | 60 timer texts in place of 300; the grown-up's walk has 20 lanes, the older man's 30 |
| Stills | the light picture with one glyph of the clip, where the painted scene with its caption, focus button and drawn figure stood | no timer; one entry as before |
| The tester's line | gone from the Beta; in the Internal build as before, on a still at the bottom, on a moving picture in its spoken label | none |
| The words test (Internal) | a third widget: the same view over a made-up morning | nothing until somebody adds it |
| `LONGROAD_STILL_WIDGET` | the stills everywhere | no timer at all |

The fonts are as they were: 415 files, 20,129,856 of the 25,000,000 bytes allowed. The memory number belongs here after the first run on the Mac.
