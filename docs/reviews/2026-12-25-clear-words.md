# Clear first minute, lane F: words, Details, pages, focus

Date: 25 December 2026 (UTC; the night of 24 December in Seattle). Branch `claude/clear-words`, cut from `claude/clear-first-minute` at `9660ae07` (lanes A, G and H in it).
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), sections 2, 3.6, 3.7 and 6.6, with 3.10 (b), (c), (e), (g), (j), 3.12 (g), (h) and 3.13 (g) winning wherever they differ (D-UI-25).

## What this lane builds

1. **Details:** the sheet's name, its groups by the time they cover, the cards Energy, Steps, "Last night", Recovery, and the week tab.
2. **The pages:** Energy, Recovery, You today and Steps in the plan's names, with the person's number beside their usual where there is one.
3. **One number for steps** on the Steps page: the curve ends on the total.
4. **Focus and "How do you feel?"** in plain words, the five faces where they are used, the filled stop square.
5. **The day's sentences** ("Take a 25-min walk") and the widget's focus lines, which repeat the catalogue.
6. **Retired words** out of the app's English (plan 2.4), "figure" for the person in the picture among them, with a catalogue test that keeps them out.
7. Lane A's two leftovers: the group name over body age, and the report's line about calibrating.
8. After lane C: the focus session on the scene Home (3.10 (j)), and one set of words for `SceneAnswer`, `ReadoutText` and `WidgetFacts`.

## State

- Done: the two step totals of one page are one number: the curve counts the bucket that holds the waking moment, as the total does (`StepsCurve.cumulative`).
- Done: Details' cards and groups (Energy, Steps, Last night, Recovery, Body age), the week tab, and the pages Energy, Steps, Recovery and You today in the plan's names, each with the
  person's number beside their usual where there is one.
- Done: a focus session on the scene Home has no card of its own: the headline says until about when and what comes next, and the foot card's row shows the page filling (`SceneSessionWords`,
  `SceneSessionRow`). "Remind me then" stands beside the first session's walk, on both Homes. The focus words, the Live Activity's lines and the filled stop square.
- Done: "How do you feel?" as the tested preview shows it: headed by its question, a word under every face and every box, one line that says what the answers are for. The day's sentences.
- Done: the first-run pages, the tour and the beta row "How you look" in the new words; no "figure" for the person in the app's catalogue (VoiceOver's description of the picture kept
  "Figure walking" at first; the lead changed that one too). Two tests keep it so: `ClearWordsCatalogTests` (no retired word comes back, and the hill is never "the slope") and `OneNameTests` (one reading,
  one word on every surface).
- Done: the comments and the living documents (the specification, the scene's elements, the architecture, the field validation) quote the words as they are now; a hostile read of the whole diff.
- Done: UI tests, audits and tour stops for a focus session on the scene Home (`-DVScreen firstFocus`: a first session of somebody who has put notifications off).
- Done: a tap on a head in the week tab says why he looked so that day, and the card at the foot of Details' Today tab that says how to put the picture on the Home Screen (`WidgetOfferCard`,
  3.6; the plan allowed it to be cut).
- Done, with lanes D and E on the branch: one 30-minute rule for "as usual" (`NightHours.mostMinutesAsUsual`; Details and the widget each had a copy), the widget's words held to the app's
  catalogue (`WidgetOneNameTests`), one helper for "no word over the person" in the UI tests, and the tour's count.
- Done: the rhythm screen and the reading shortcut say "hill"; the still widget's sentence in the gallery says what the picture means; Delete All Data forgets the widget card's close mark and the
  scene Home's hint.
- Done: eleven findings of an independent reader of Home, Details, focus and "How do you feel?" (the evening of 25 December, UTC), Home's own files included. Each was checked against the code first;
  all eleven held, and each is a commit of its own:
  1. **"That brings today to about 8,300 steps" was a usual day's sum, said as today's.** It starts now where today is heading: the number the Steps page gives for bedtime, never less than the steps so
     far; without that number a typical day, without either nothing. One rule (`SceneDayAdvice`), for Home, the Steps page and the sample. The sample's two days with a walk head for 5,800 without it
     (the pace is slower, the steps so far and his place on the road are the same), so their line still says 8,300.
  2. **A day that asks for nothing left the scene Home without a word,** and used up the hint's only day unseen. For somebody new it was the usual day: the walk and the bedtime open 42 days after the
     first scored night. The person tells of it now, in the words of their own answer; without a reading of them the sky does, without a forecast the hill (`SceneAnswer.speaker`). Nothing stands
     under it but the hint on its day, and the hint's day is stored only when the hint is drawn. A touch on the words is a touch on that part. The classic Home keeps its empty line.
  3. **VoiceOver called the person's cell "Last night" on every day,** over "You moved more yesterday" too. The cells are Energy, Recovery and You today now, whatever they read
     (`SceneKeyCell.spokenName`); Voice Control takes these names and the words that are seen on a cell.
  4. **Without a forecast Home's energy said "Waiting" while Details said "High energy"** from the person's own answer. The cell takes that answer's word now, and the line "You said high at 8:10 AM"
     stands under the sky's sentence. The empty sky and its mark stay empty.
  5. **"Tomorrow morning starts fresh." after hard nights was untrue:** one confirmed hard night draws an old person for seven mornings. That day says "A hard night can show for up to a week." now;
     the other days keep the fresh start, which is true there. Which sentence stands on which day is a pure rule with a test against the engine's own window (`FigureAgeAdvice`).
  6. **At the largest text sizes the sky could not be tapped,** nor an answer put away: the words' scroll view lies over the picture. What is empty in it hears the picture's taps now, in the picture's
     own coordinates; the words keep theirs and a drag still scrolls.
  7. **Recovery said "Waiting" on days when nothing was on its way.** It says "Waiting" only while last night is, "Learning" until the person's usual is known, "No reading" on a trip or after a night
     without a score. One rule (`SlopeReadout.Wait.kind`) for the cell, its answer, the card and the page in Details and the classic Home; the page's line for the first weeks no longer promises a
     reading after the first night. The widget says "Waiting on sleep data" when it has no reading at all, and "No recovery reading" on a dashed road: whether the usual is still being
     learned does not travel with the picture (that would be an engine change), so on such a day it does not say "Learning".
  8. **Methods described faint dashes ahead of the person,** which the scene Home and the widgets no longer draw. It speaks of the dashed line on the Steps page now, in both languages. The classic
     Home of the public build and the Lock Screen's rectangle still draw the dashes.
  9. **The last walk before the three-hour limit said "Then back to it", and the session ended with it.** On an ordinary day (40 and 5 minutes) that is the fourth walk of every session that runs its
     full length. The line stands only where a focused stretch follows (`NextWalk.returnsToFocus`), on the scene Home and on the classic Home's card.
  10. **"Remind me then" did nothing and disappeared where the system refuses notifications** (after a Delete All Data, for one: the system keeps the refusal, Longroad forgets that it asked). The
      permission is read first now. Where the system asks no more, the tap opens Longroad's page in the system settings, as Settings does; nothing is noted and the line stays. Back in the app with
      notifications on, the walks are announced and the line goes.
  11. **"Slope not set yet" is "Hill not set yet"** on the Lock Screen's one line and in VoiceOver's description of the picture: the app speaks of the hill. The Chinese said 坡 all along and stays.
- What only a Mac or a phone can show stands at the end; the open points before it.

## Decisions

- **A page's top** follows the tested preview: the name and the time in the top row, the state as the title on the sheet, one line with the fact under it, and the hero card with nothing
  but the number and its drawing. A page that waits for data has the wait as its title.
- **Recovery** opens with Home's own sentence (`SceneAnswer.hill(_:percent:).fact`): one rule, one string. There is no second key under `detail.`.
- **The calm line** ends with "It isn't a health check." (Chinese: 不是体检结果) where the plan says "medical reading": the word "medical" is on `ForbiddenList`.
- **Energy** says the sky's word. Without a forecast it says the word of the person's own answer and shows a small card that says what it waits for; without either, one line.
- **Steps** shows one number and no sleep or bedtime rows. The advice card is there only on a day whose advice is a walk, with the reason for its length: the usual day beside the goal
  (`TypicalSteps`, `WalkSteps`), only where those two gave it.
- **Last night** says the hours beside the usual when they differ by half an hour or more, "about your usual" under that; another cause keeps its own sentence. Neither "old" nor "kid" stands in the list.
- **You today** puts a number beside its usual only when the record has both (`AgainstUsual`). The typical day of its steps is the walk's own (`TypicalSteps`). The seven heads are buttons: a
  tap says what made that day, there and in the week tab (3.6). In the tab a head's place is as wide as its column (37 pt on a 402-pt phone) and 48 pt high: the line names the weekday, so a
  finger that meant the neighbour sees it at once. VoiceOver keeps one element a row, which now says each day's reason too.
- "Energy now" and "Energy today" on the classic Home stay: they name two different readings there.
- **A focus session on the scene Home.** What is said at the top, in this order: the answer of a part that was touched, a notice (a session that could not be ended), the session's words, the
  day's. A stretch's end is said to five minutes (`ApproximateClock.fiveMinutes`), because a quarter of an hour would be half of a stretch. The row stands at the key row's height; on a walk it
  asks how the last stretch felt, 30 pt more, until a face is tapped, and then shows what was noted. A workout has no end of its own, so its headline says that it ends by itself.
  An answer that stands when a session starts or ends is put away (`HomeScenePage`): under VoiceOver, under Switch Control and at the accessibility text sizes it has no limit of its own.
- **"Remind me then"** is offered on a focused stretch with a walk after it, until a walk has begun once or the person has been asked about notifications. It asks the system's question and then
  schedules the walks of the running session again (`FocusPort.remindOfWalks`): what was scheduled at the start, before the permission, the system did not keep. Where the system refuses already
  (`WalkReminder.refused`) the way is Settings' own, `URL.notificationSettings`, and the way back tries once more by itself: the person has asked for the reminder already.
- **Beyond the plan's words,** where its section 3.14 does not say it already: "Tomorrow morning starts fresh." (3.6) is not said after hard nights; "Then back to it" (3.10 (j)) not on the last walk
  before the limit; the widget's hill on a dashed road (3.13) says that recovery is waiting while the sky is empty too, and nothing under a sentence that says why already.
- **The classic Home** keeps its session card, with the new words. Its line says both things at once: "Until about 10:55 AM, then walk 5 min".
- **"How do you feel?" is a new version of both questions** (`InsightsConstants.CheckIn`, version 2), because `CheckInQuestion` asks for one whenever the words of the answers change. The stored
  numbers stay 1 to 5. The engine's band mapping covers both versions (`SceneConstants.Scene.CurrentEnergy.questionVersions`), so an answer counts as it did; no stored input reads otherwise, so
  `SceneEngine.version` stays. The closed evaluation of the energy answers (`SpiritShadowEvaluation`) keeps reading version 1 alone and counts the new ones as not covered.
- **The energy scale** prints a word under each of its five boxes; before, only the two ends had one. "Feeling unwell" and "Off" are gone: the row and its empty box say both.
- **The tour and the last page of the old first run** (the public build and the classic Home) say Home's names too: "The hill is your recovery", and the three skies are named by the energy they
  stand for, because that row has no title since 28 November. The last page is "Learning your usual takes a few weeks. Until then the road is dashed."; its rows no longer repeat that line.
- **山坡 stays allowed as the hill in the picture** in lane D's "What do I need?", whose sentences are the plan's own (3.1); as the name of the picture it is retired. The exemption and its reason
  stand in `ClearWordsCatalogTests`.
- **The day's sentences** changed without a new library tag, as that file's rule says, so an old decision is said in today's words.
- **The widget card** says "Put the picture on your Home Screen", not the plan's "Put this": in Details nothing stands beside it that "this" could mean. It is there once the person has a settled
  picture and the system says that none of Longroad's widgets is on a screen (Lock Screen included); where the system does not say, there is no card. It asks again on the way back from the Home
  Screen, so the card goes when the widget is placed. Its close mark stands until Delete All Data: one flag in the app's own user defaults, as the scene Home's hint has. A DEBUG build shows it only with
  `-DVScreen widgetOffer`, so the question to the system itself is seen on a phone alone.
- **Delete All Data, the card's close mark and the scene Home's hint** (`LongroadWidgetOfferClosed`, `LongroadTouchHint`). Both are in the app's own user defaults, which the erasure does not clear, so
  both survived a deletion until today. That was wrong: the deletion promises everything Longroad stored, and the hint's number can be a day. They are forgotten in `resetAfterErasure`, the one
  function where every deletion ends: done, failed half way (the same process goes back to the first launch), or finished at a later launch. A process that ends half way keeps them until the next
  launch finishes the deletion, so no state says something untrue. Beside the two, only the erasure's own record of an unfinished deletion is kept there, and it goes with the last step; `DeletionGuardTests`
  fails when a third flag appears.
- **The still widget's sentence in the gallery** (the public build's widget in all its sizes, the Lock Screen's in every build): "The hill is your recovery, the sky is your energy, and the person
  is you." It shows how far along the road the person is, but says "steps" nowhere, and the mark of what lies ahead is gone from it (3.10 (e)); so the sentence names what can be seen.
- New accessibility identifiers: `AccessibilityID.Focus.headline` ("focus.headline"), the scene Home's words while a session runs; `AccessibilityID.Notebook.weekRow` ("notebook.week.figure"
  and so on), a row of the week tab; `AccessibilityID.Notebook.widgetSteps` ("notebook.widgetSteps"), the steps the widget card unfolds.

## Checks

**The eleven findings,** on 25 December, 17:46 to 18:01 UTC, on `4b908c08` (this branch and the joined one at one commit) with two comments wrapped anew. What came after it (`2e772998`) is the lead's
change of three English words in `SceneVocabulary`, which only a Mac runs the tests of.

- The tests that match, on Linux: 178 tests in 22 suites, all pass. Once more after the last merge (`4c3a02b9`, lane E's second round in it), with the tests of last night's rule: 198 in 26 suites, all
  pass. The type-check was not repeated there: the joined tree has its own.
- Type-check on Linux: the packages, the app in Debug, Release, Internal and Beta, `WidgetCoreTests`, `SceneRenderingTests`, `AppPresentationTests` and `AppCoreTests`: no error, no warning.
- The UI tests' type-check: the same eight errors in seven files as below, all Linux's own.
- `python3 tools/strings.py check`, the stubs' guard and the repository's checks: pass.

**Before them,** 16:46 to 17:05 UTC, after the machine's restart, on `c7568184`; the filtered tests once more after a merge (`e1d09891`), with `SceneHomeSketch` beside them: 47 tests in 7 suites, all
pass.

- Filtered tests, `StoredName|DeletionGuard|WidgetCopy|OneName|ClearWords|BuildVariantGuard`: 40 tests in 6 suites, all pass.
- Type-check on Linux: the packages, the app in Debug, Release, Internal and Beta, `WidgetCoreTests` and `VitalsCoreTests`: no error, no warning.
- The UI tests' type-check: only errors that Linux's Foundation and XCTest cause (`NSPredicate(format:)`, `NSNumber` as an argument, `executionTimeAllowance`), eight in seven files.
- `python3 tools/strings.py check`: pass.

Not run by this lane: the full test suite and the full type-check (the integration branch's), and anything on a Mac. An earlier run of this lane's wider filter (690 tests) had 3 failing tests; they were
corrected (`6f33cf87`), and that wider filter has not been run again here.

## Open points

- The widget cannot say "Learning" while the person's usual is being learned: that does not travel with the picture (`SceneParameters`), and adding it would change the engine's output. It says "No
  recovery reading" on those days, and Home, Details and the page say "Learning".
- The person's own cell has one word for no reading, "Waiting", and its answer says that they are drawn "once last night is in". A morning without a usual to compare with has a night and no person all
  the same: finding 7's flaw, one cell further. It belongs with the rule for last night (3.14 (a)), so it is left to it.
- The UI tests' old-timer's day (`UITestReadouts.oldTimer`, and `noAdvice` after it) sleeps 7 h 20 against a usual 7 h 36. Since `3c86e247` hours that near stand under no answer, so nothing there
  shows the person's answer with its fact any more: `testTouchingThePictureAnswers`, the old-timer's case of `testSceneWordsNeverCoverTheFigure` and the tour's `home-scene-answerYou-small` pass and see
  less than they were made for. A night of 5 h 50 (`asleepHours`, with 6 h 10 `inBedHours`, as in the sample's worn-out day) brings it back.
- The classic Home (the public build) and the Lock Screen's rectangle still draw the faint dashes ahead of the person, which Methods no longer describes: only the scene Home and the Home Screen
  widgets leave them out (`withoutProjectedPosition`).
- The App Store subtitle still says "hillside" (`docs/release/app-store-submission.md`, with a replacement proposed beside it): Roger's decision.
- One Chinese reader who has not seen the app reads the Chinese before the freeze (6.6).

## For the Mac round and the phone

Built and run on the Mac only (Linux type-checks them): `HomeReadoutsModelTests`, `SceneScreenModelTests`, `SceneScreenFocusTests`, `ExampleHomeTests`, `CheckInModelTests`,
`FigureAgeReadoutTests` and `NotebookWeekTests` in AppPresentationTests; `FocusSessionServiceTests`, `FeelCheckInServiceTests`, `SceneCurrentEnergyTests`, `SessionPresentationTests` and
`AppCopyLanguageTests` in AppCoreTests; WidgetCoreTests, SceneRenderingTests, InspectCoreTests. UI tests this lane wrote or changed: `FocusSessionTests` (a first session on the scene Home, on the
standard phone and on 375 x 667; the walk's five faces), `HomeTests` (a head in the week, the widget card, You today), `CheckInTests`, `HomeAnswersTests`, `NotebookFitTests`,
`AccessibilityAuditTests` (`testHomeSceneFocus`, `testHomeSceneWalk`, `testNotebookWidgetCard`), and the tour's new stops `home-scene-focus`, `home-scene-focus-small`, `home-scene-walk` and
`notebook-widget`. With the eleven findings came `HomeAnswersTests` (`testADayWithoutASentenceIsToldByThePerson`, `testTheSkyUnderScrollingWordsHearsATap`), a smoke test of the day without advice
(`homeNoAdvice`), the tour's stop `home-scene-noAdvice`, and new cases in `SceneScreenFocusTests`, `FocusPanelStateTests`, `ExampleSampleDayTests` and `SceneVocabularyTests`.

What to look at, in both languages, light and dark, and once at the largest text:

1. **Details, Today:** five cards in this order: Energy, Steps, Last night, Recovery, Body age. Each says its name and the time it covers. At the foot, without a widget on the phone, the card with
   the three steps: are "Edit" and "Add Widget" (编辑, 添加小组件) the names the phone itself shows? Place the widget and come back: the card is gone.
2. **Details, Last 7 days:** a tap on a head says why ("Tuesday: you slept less") under the row, a second tap takes it away.
3. **The pages** Energy, Recovery, You today and Steps: the number beside the usual is the one Home and the widget say. One number for steps.
4. **A focus session on the scene Home:** nothing over the figure; the headline says until about when; the row under the actions fills. As somebody who was never asked about notifications,
   "Remind me then" brings the system's question once, and the walk of the running session is then announced. An answer that stands when a session starts or ends goes away.
5. **"How do you feel?":** a word under every face and every box; the two unwell boxes; the reminder after a session.
6. **The Live Activity and the Lock Screen:** "Focusing", the filled stop square, the five faces.
7. **The classic Home** (the public build): the summary line and the entries in the new words, the first-run pages and the tour.
8. **VoiceOver:** the week's rows (a day and its reason), the session's words on the scene Home, the widget card's button (Expanded, Collapsed) and its close mark.
9. **Delete All Data,** in a Beta build on a phone (Debug keeps both flags for the run only): after the new first run the line "Tap the road, the sky or the person" stands on Home again, and, once the
   picture has settled, the widget card stands in Details again.
10. **The eleven findings:** what a phone can show of them stands in [field validation](../field-validation.md), item 84. The four that no test can settle: the headline of a day without advice, read by somebody new; at the
   largest text size a tap on the sky beside the words, and the words still scrolling under a finger; "Remind me then" with notifications off in the system settings; and Voice Control, which should
   know the cells by their names ("Tap You today") and by the words that are seen on them.
