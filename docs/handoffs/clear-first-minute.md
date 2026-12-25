# A clear first minute (hand-over for the main line, 25 December 2026)

> Branch `claude/clear-first-minute`, cut from the work branch `claude/sleepy-meitner-fcf9up` at `e3243a37`, which has not moved since.
> Written by the session that planned it and led its eight lanes. **Not merged into the work branch, and nothing goes to `main`, before
> Roger's yes.** Times are Seattle time.
>
> **State (25 December, 10:40): complete.** All eight lanes are in, with the fixes that four independent reviews led to. Checked on Linux on `2b121a3c`, the last commit that changes the app: the app and the
> widget type-check in all four configurations, and every Mac-only package and test with them, without an error or a warning; 3,887 tests in 577 suites pass (one signature earlier; those that read the
> sources, again on it); the pictures' probe and the Python tools' tests pass.
> **Not run: anything on a Mac or on a phone.** The next step is the Mac round (below, "What the Mac round has to show").

## Why

Roger, 24 December 2026: people open the app and do not understand what it is about; the widget walks a moment and stops; some things are hidden behind a
tap for no reason; body age is too cautious. He wants something that can be shown from about 15 January 2027, and that a person understands who skips
every introduction. First how people receive, understand and touch the information; the character's animation after that.

The decisions are D-UI-25 and D-UI-26 in [ui-design-decisions.md](../specs/ui-design-decisions.md). The specification is
[the plan](../plans/2026-12-24-clear-first-minute.md); where its sections disagree, the later one wins (3.14, then 3.13, then 3.12, then 3.11 and 3.10, then the rest).

## What changes for a person

| Where | Until now | On this branch |
|---|---|---|
| First launch (test builds) | a tour of six pages, then Health | the painted picture at once, on a sample day. Rested, Usual and Worn out each turn the whole picture. "Use my data" asks for Health; "Look around first" asks for nothing, that day or later |
| Until one's own first picture (test builds) | a page of blank squared paper | the sample day, stamped "Sample day", with one honest line about when one's own comes |
| The hill | a level piece, a slope, a level piece | one straight line from the left edge to the right edge, in every picture |
| Home (scene, test builds) | a headline; the picture had to be guessed | three cells in the foot card (Energy now, 7-night recovery, Last night); a touch on a cell, the sky, the road or the person answers in the headline with a number beside the usual; a second touch opens the page |
| The Home Screen widget (test builds) | the person walks for a moment, then sits; no words; a touch opens the app | the person walks through the day, and rests at night, near bedtime and on a morning of very low recovery. One line in the sky: last night's hours until 11:00 ("Slept 5 h 50, so you look old"), then the day's sentence ("Take a 25-min walk"). A touch puts the person's number beside their usual there and names the sky and the hill for ten seconds; the next touch opens the app |
| Details (the Notebook) | cards named after the picture's parts | cards named after the readings, grouped by the time they cover: Energy, Steps, Last night, Recovery, Body age. Each page opens with its state and the person's number beside their usual |
| Body age | veiled, a range, "on par with your peers" | one number at once: "By our formula, your body age is 33", "3 years younger than your real age, 36" |
| The formula | nearly everybody within a year or two of their age, the typical person two years older | AgeEngine 3.8.0: the typical person about their real age, a fit one younger (Roger's yes or no by 2 January) |
| A focus session (scene Home) | a card over the picture | the headline says until when and what comes then ("Focus until about 10:20 AM", "Then walk 10 min"); "Remind me then" asks for notifications at the moment they help |
| "How do you feel?" | five small hikers | five plain faces, each with its word |
| The names | Notebook, Go, Steady, Care, Recover | Details, and one name per reading: Recovery, Energy, You today, Steps, Body age |

**The public (Release) build** still draws the classic Home, without the sample day, the answers on Home and the moving widget. It gets the straight hill, body age, the
formula, Details, the names, the sentences and the five faces. So what a video shows is the Beta build, which strangers install through a public TestFlight link
([public-test.md](../release/public-test.md)).

## The lanes and their notes

Each note has its decisions, its checks, and lists for the Mac and the phone.

| Lane | Branch | Note | State |
|---|---|---|---|
| A Body age, one number | `claude/clear-body-age` | [note](../reviews/2026-12-25-clear-body-age.md) | in |
| B AgeEngine 3.7.1 and 3.8.0 | `claude/clear-age-engine` | [note](../reviews/2026-12-25-clear-age-engine.md) | in |
| C Home answers a touch | `claude/clear-home` | [note](../reviews/2026-12-25-clear-home.md) | in |
| D The sample and first launch | `claude/clear-first-launch` | [note](../reviews/2026-12-25-clear-first-launch.md) | in |
| E The widget speaks and answers | `claude/clear-widget` | [note](../reviews/2026-12-25-clear-widget.md) | in |
| F Words, Details, pages, focus | `claude/clear-words` | [note](../reviews/2026-12-25-clear-words.md) | in |
| G The launch papers | `claude/clear-launch` | [note](../reviews/2026-12-25-clear-launch.md) | in |
| H One straight hill | `claude/clear-slope` | [note](../reviews/2026-12-25-clear-slope.md) | in |

After the lanes were in, four readers who had built none of it reviewed the whole (25 December, morning). What they found and what was decided is the plan's section 3.14;
the lanes that had built a thing mended it, and each note says how. The three worst: the night before last told as last night's after a night without the watch; Health read
before the first screen was answered, after "Delete all data"; and no history, ever, for somebody who refuses Health at first and allows it later.

## Versions

AgeEngine 3.8.0 (3.7.0 before), SceneEngine 3.15.0 (3.14.0), SceneRendering 3.41.0 (3.38.0; the paragraphs of 3.39.0, 3.40.0 and 3.41.0 are in
`SceneRendering.swift` in that order). ModelEngine and Insights are unchanged. What moved, test by test: [CHANGELOG.md](../../CHANGELOG.md), "Changed outputs".
All stored additions are optional and left out of the encoding when they are nil.

## Rules a later change must keep

1. **One bad night is not a steep hill.** The hill follows seven nights of recovery; last night is the person. No text may say otherwise.
2. **One name per reading, everywhere:** Recovery is the hill, Energy the sky, You today the person. "Age", "younger" and "older" belong to body age alone.
3. **Never a word over the person** (Roger, 1 December: D-UI-23), and no standing second line under the headline (28 November: D-UI-22).
4. **The heart is not named where somebody might take fright:** not on the widget, not in Home's answers about the night. On its own page it stands with a
   number, a calm reason, and "not a medical reading".
5. **"Tap" is the word in the app**, as on the iPhone; "touch" stays in the code and the papers. "Figure" is never the person's name in the app's English.
6. **Home and the widget print the same number for the same thing.** Each has one rule in one place: `ReadinessSummary.shareOffUsual`, `TypicalSteps`,
   `UsualNight`, `WalkSteps`, `ActionParameterCalculator.walkGoal`.
7. **A word on the first screen, Home, Details, body age or the widget that changes** changes too in `docs/release/launch-shot-list.md`,
   `docs/field-validation.md` (item 84), `docs/release/pilot-tester-guide.md` and `docs/release/public-test.md`. They quote the screens.
8. **English is the main language** (Roger, 24 December). Every sentence still has its Chinese.
9. **A settled night is "last night" for twenty hours** after its main sleep ended (`AppCore.LastNight`; `SceneSnapshot.lastNightUntil`). After that no surface gives an age, a
   reason, hours or advice from it. A new sentence about the night asks that rule first.
10. **Nothing is read from Health before the first screen is answered** (`HealthConsent.admitsReading`). A new way in to the engine goes through `AppEnvironment.hub`;
    `HealthConsentGuardTests` fails on any other.
11. **A time that is estimated** is said by `ApproximateClock`: the quarter hour it falls on, or the next one. A time that is planned (a focus stretch, on the widget) is said to
    the minute.

## What the Mac round has to show

The full round (CLAUDE.md, "Build and validation"), with the slow tests and the UI tests. Everything below compiles or runs only on a Mac; here it was type-checked
against stub SDKs. New or changed tests worth reading first when something is red:

- **Body age:** `AgeServiceTests`, `SettlementAgeAndCatchUpTests`, `InspectCoreTests`, `MethodsContentTests`, `BodyAgeOneNumberTests`, `HomeReadoutsModelTests`,
  `SceneScreenModelTests`, `SceneFocusSettingsModelTests`, `BodyAgeOptOutSceneTests`; UI: `HomeTests.testBodyAgeIsOpenAtOnce`, `NotebookFitTests.testBodyAgePagesFit`.
  `AgeEnginePackageTests.goldenValues` has three bit patterns read on Linux: if the Mac prints others, the Mac's go in.
- **Home:** `HomeAnswersTests` (seven), `HomeTests.testSceneWordsNeverCoverTheFigure` (now with every answer, a minute longer),
  `AccessibilityAuditTests.testHomeSceneAnswer`, and the unit tests that have never run, `HomeReadoutsModelTests` and `AppLinkTests`; the tour's `home-scene-answer*` and
  `home-scene-hint` stops. Every `home-scene*` picture now shows the key row.
- **The first launch:** `SampleDayTests` (ten), `HomeTests.testSceneFirstRunIsTheSampleDay`, the audits `testSampleFirstScreen`, `testSampleFirstScreenDark`,
  `testSampleLookingAround`, `testSampleWhileWaiting`, `testUseMyData` and `testFirstRunNeeds`; the tour's fifteen `sample-*` stops; `tools/check-release-harness.sh` (two new DEBUG arguments).
- **The hill:** `SceneDrawnFigureTests` and the renderers' tests; most stored screenshots with a hill change, and should. Look at the small widget with the person near the
  middle of the road on a Recover day, in sun and in cloud; at the hand, the seat, the stick and both feet on the line at the two ends of the road; and at the Lock Screen's
  rectangular widget on the four slopes.
- **The widget:** `SceneServiceTests`, `SceneTodayDetailTests` and `SceneWidgetTimelineTests`, which run only there. Then `tools/widget-sim-check.sh`: its new step 3c places the Internal
  build's words test and touches it four times (`VERDICT TOUCHES OK`), and the memory line stays under 58 MB (a peak of 54.9 at the last reading, 18 December). Lane E's note says
  what each failure means, and the three steps back if the phone shows a fault.
- **Details, the pages, focus and feeling:** `HomeReadoutsModelTests`, `SceneScreenModelTests`, `SceneScreenFocusTests`, `ExampleHomeTests`, `CheckInModelTests`,
  `FigureAgeReadoutTests`, `NotebookWeekTests`, `FocusSessionServiceTests`, `FeelCheckInServiceTests`, `SceneCurrentEnergyTests`, `SessionPresentationTests` and `AppCopyLanguageTests`;
  UI: `FocusSessionTests`, `CheckInTests`, `HomeTests` (a head in the week, the widget card, You today), `NotebookFitTests`, the audits `testHomeSceneFocus`, `testHomeSceneWalk` and
  `testNotebookWidgetCard`; the tour's `home-scene-focus`, `home-scene-focus-small`, `home-scene-walk` and `notebook-widget`.
- **What the reviews changed** (all of it from the morning of 25 December): `SceneServiceTests`, `SceneLastNightTests` and `ExampleSampleDayTests` (the night's twenty hours; the
  sample's steps), `BackfillLateAccessTests`, `OnboardingModelTests`, `SceneScreenModelTests` and `FirstDayPictureTests` (Health allowed late; a first night that is long over),
  `ProfileSettingsModelTests`, `SceneScreenFocusTests` and `FocusPanelStateTests` ("Remind me then" where notifications are refused), `SceneVocabularyTests`, `SessionWithoutSceneTests`;
  UI: `HomeAnswersTests` (`testADayWithoutASentenceIsToldByThePerson`, `testTheSkyUnderScrollingWordsHearsATap`), `SampleDayTests` (Apple's sheet without an answer), the
  tour's `home-scene-noAdvice`.
- **The replay lab:** `swift run -c release EngineReplayCLI --preset full --sri-only`, and `--preset holdout --sri-only`: the sections on sleep regularity must come out as
  they are recorded, apart from the version line.
- **For Roger's decision on the formula:** `lr-inspect` on a copy of his phone's store; section 5 has the table "新旧公式对照", one real week through both.

## On the phone

One pass: [field-validation.md](../field-validation.md), item 84. What each lane wants looked at beyond it is in its note: the widget's list in lane E's, that of Details, focus and
"How do you feel?" in lane F's. A simulator does not show these:

- the touch on the moving widget: whether the words come with the finger, whether he flickers or turns black under them, and whether the second touch opens the app;
- a widget's link opening Home on an answer (`longroad://scene?answer=recovery`, from Notes or Safari);
- the card at the foot of Details that says how to put the picture on the Home Screen: it asks the system whether a widget is there, and goes when one is placed;
- "Remind me then" in the middle of a first focus session, which brings the system's own question once;
- answers that stay while VoiceOver or Switch Control is on; and VoiceOver on the widget, which reads the line with its answer;
- a night without the watch: from the next morning on Home, Details and the widget say nothing of the night before, while the hill and the sky stay;
- Health: Apple's sheet swiped away, or the phone locked under it ("Use my data" stands there again); refusing everything once, then allowing it in Settings (the ninety days of
  history come in, and the first picture after them); "Delete all data", then a lock and an unlock on the first screen (the sample stays, nothing is read);
- "Remind me then" where notifications were refused before: it opens the system's settings for Longroad.

## The dates

| Day | What |
|---|---|
| Sun 27 or Mon 28 December | The Mac round on this branch; Roger's answer about the public link |
| Wed 30 December | The first Beta build on Roger's phone: the pass above, twenty touches on the widget first |
| Sat 2 January | Roger's yes or no on the body-age formula |
| Sun 3 January | The first build to Beta App Review |
| Tue 5 or Wed 6 January | Ten seconds with strangers, on the phone ([field-validation.md](../field-validation.md), item 84) |
| Thu 7 January | A full Mac round on the last tree |
| Fri 8 January | Freeze: only fixes after this. The frozen build goes to review again the same day |
| Tue 12 to Thu 14 January | The videos, filmed on exactly the build the public group has ([launch-shot-list.md](../release/launch-shot-list.md)) |
| about Fri 15 January | The first video |

## What waits for Roger

1. **The body-age formula**, by 2 January: the two tables in lane B's note. Without a yes AgeEngine goes back (below) before the build of 3 January.
2. **"Start focus" or "Focus 40 min"** on Home: three simulated newcomers all preferred the second, with a timer in place of the book. On 28 November Roger wanted the button as it
   is, so it is unchanged here.
3. **A public TestFlight link**, at most 200 people, by 28 December, because Beta App Review has to come before the phone tests. With a yes, the privacy policy takes the paragraph
   "Test versions." from [public-test.md](../release/public-test.md).

## If Roger says no to the new formula

[Lane B's note](../reviews/2026-12-25-clear-age-engine.md), "If Roger says no": two reverts with small conflicts; the rule for when there is a number and the new page stay.

## Known, and left as it is

None of these stops a build. Each is told in its lane's note.

- In the first weeks the widget says "No recovery reading" after a touch where Home says "Learning": the picture does not carry which of the two it is, and carrying it is a change of the engine's output.
- The classic Home (the public build) and the Lock Screen's rectangle still draw the faint dashes ahead of the person. Methods no longer describes them.
- Whoever allows Health late and only in part: without heart rate variability at first, the road stays dashed for up to four weeks after it is allowed; steps count from that day on.
- A reading of the history that is already running goes on to its end after "Look around first".
- The day's advice says "walk" and "steps" to somebody who uses a wheelchair, as it always has.
- Nobody who reads Chinese and has never seen the app has read its Chinese. Worth an hour before the freeze.

## Found on the way

- **Type-checking is not enough for Swift 6.** `typecheck.sh` passed the app while a closure could not leave the main actor (`sending value of non-Sendable type`, mended in `2b121a3c`): the Mac would have stopped
  at the first build. Only the SIL pass sees that. After a change that hands a closure to another module or actor, run `tools/linux-check/app-typecheck/silcheck.sh app both`; after a change of the Mac-only
  tests, `silcheck.sh tests <names>` (new on 25 December; clean on every target).
- `tools/linux-check` cannot see a wrong size in a picture: the small widget's sun touched the running grown-up on the steepest hill until the app probe
  (`tools/figure-rig/app-probe/run.sh check`) was run. After a change of `SceneLayoutMetrics`, run it, and `tools/widget-bake/tests/test_drawn_clear_of_sky.py`.
- A rule of the type (`DynamicTypeSourceGuardTests`) catches a scale factor in an ordinary label; the fix is a size of its own (`NotebookFont.captionTight`).
- `ShadowIsolationGuardTests` reads comments too: only the rule's own files may write a guarded name such as the constants of the day's age, even in a comment.
- The answer about the person gives hours only when they are more than half an hour from the usual. A test's day that is meant to show them needs a night further off (`UITestReadouts.oldTimer`, 5 h 50).
- A rule for a number that several screens print moves expected words in tests of the other screens: after a change of `ApproximateClock`, search `Tests` and `UITests` for quoted times.
- The stub SDKs stand in for the iPhone's, not for its layout. Nothing on this branch has been seen on a phone.
- Rehearsed on 25 December, nothing merged: `claude/pricing-storekit` (at `2559bc9b`) meets this branch in eleven files, three of which it met in the work branch already. The code's places are single ones:
  `AppEnvironment.swift` (both read something on the return to the app; keep both), `UITestFixtures.swift` (two), `UITestReadouts.swift`, `CatalogCountNounTests`, `UIStringCatalogTests`, the
  `XCTest` stub and `tools/strings.py`. The store's papers take the pricing branch's prices and this branch's words.
