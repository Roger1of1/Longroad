# A clear first minute (hand-over for the main line, 26 December 2026)

> Branch `claude/clear-first-minute`, cut from the work branch `claude/sleepy-meitner-fcf9up` at `e3243a37`, which has not moved since.
> Written by the session that planned it and led its lanes. **Not merged into the work branch, and nothing goes to `main`, before
> Roger's yes.** Times are Seattle time.
>
> **State (26 December, 08:29): complete, in three parts.** The first (24 December, 22:30, to 25 December, 12:58) is the sample day, one name per reading, the straight hill, body age as one
> number and the focus timer's minutes. The second (25 December, from 18:09) is the coast the person walks along and the pages that say it in plain words first. The third (26 December, from 00:01) is
> what Roger asked for when he had looked at both: Home is only the picture, the sky is painted again, and the widget is a picture without a word in which somebody lives.
> On 28 December, back from his trip, he had the person's face put straight on a hill, saw the film of the forty-three new actions, and said yes to all of them.
> Checked on Linux as one: the whole suite (4,022 tests), every target type-checked against the stub SDKs, words, art, ink and the coast's checks.
> **State (30 December, about 11:00):** the first Beta of this branch, 1.0.0 (2905.2), was on Roger's phone on 29 December (28 December, about 18:50: "你先全都放进去吧，然后给我推送一下，我自己去体验一下", put it all in, push it to me, I
> will try it myself). Its look was all right and its widget stood still. The mended one, 1.0.0 (2932.2) from `23f07fa1a`, is made and waits in the Organizer for Roger's click ([progress](../progress.md), the two newest entries). The rest of the report comes when Roger has used it.
> After his click comes the full round (below, "What the Mac round has to show"), on the newest commit, the App Store build of D-UI-34 in it. One line runs all of it, waits where something needs mending on this branch, and goes on by itself:
> `tools/mac-beta.sh` ([tools/README.md](../../tools/README.md), "One line from the checks to the upload window").
>
> **No build from an earlier commit of this branch** (`5d9c5b53` and before): those show a Home and a widget that Roger has taken back.

## Why

Roger, 24 December 2026: people open the app and do not understand what it is about; the widget walks a moment and stops; some things are hidden behind a
tap for no reason; body age is too cautious. He wants something that can be shown from about 15 January 2027, and that a person understands who skips
every introduction. First how people receive, understand and touch the information; the character's animation after that.

On the evening of 25 December he saw a sample and corrected it twice. At 18:09: what matters is that people understand what stands behind a tap, and the finer moving background he had made earlier
must not be lost. At 19:16: Home stays as clear as it was; behind a tap no numbers nobody can read ("steady 58 ms"), plain words first, and science only for whoever wants to see more.

On 26 December, at 00:01, he took more away: no focus button, no sentence and no word "Details" on Home; the widget has no word at all, answers every touch, changes over the day and should feel like a pet
that lives on the desktop ("这是对于 widget 和我们核心卖点的一个主要的要求", the main demand on the widget and on what the app is sold by); and the sun and the clouds are painted again.

The decisions are D-UI-25 to D-UI-33 in [ui-design-decisions.md](../specs/ui-design-decisions.md); the later one wins. The specifications are three, the later before the earlier:
[the plan of 24 December](../plans/2026-12-24-clear-first-minute.md), where the later section wins (3.14, then 3.13, 3.12, 3.11 and 3.10, then the rest), and
[the plan of 25 December](../plans/2026-12-25-coast-and-pages.md): the coast (section 3), the pages (4; the final words in 4.6), and
[the plan of 26 December](../plans/2026-12-26-picture-alone-and-living-widget.md): Home (2), the sky (3), the widget and its touch (4), the new actions (5), the pages' last polish (6).

## What changes for a person

| Where | Until now | On this branch |
|---|---|---|
| First launch (test builds) | a tour of six pages, then Health | the painted picture at once, on a sample day, with one line under the road ("Tap the road, the sky or the person") and two buttons. "Use my data" asks for Health; "Look around first" asks for nothing, that day or later |
| Until one's own first picture (test builds) | a page of blank squared paper | the sample day, stamped "Sample day", with one honest line about when one's own comes |
| The picture (scene Home, test builds) | a painted hill the person walks on in place, a sun with an ink line and rays | a coast: a bay with a lighthouse, dunes, a sandy path and its grass. The path moves back under the person by what the planted shoe covers, and the rest more slowly the farther off it is; in every weather, by day, at dusk and by night. Sun, clouds, rain and moon are soft washes in the bay's own colours, in every build |
| The hill | a level piece, a slope, a level piece | one straight line from the left edge to the right edge, in every picture |
| Home (scene, test builds) | the date, the day's sentence, the picture, two buttons; what the picture meant had to be guessed | only the picture, with a larger person: the date, one mark for Details, one small mark for a note, and the grabber at the foot. One touch on the road, the sky or the person opens the page that explains it; until the first touch, one day at most, a line over the grabber says so. Words stand there only where something is asked for, or while a focus session runs |
| A page behind a touch (every build) | a number with its unit, bars, shares, a method | the picture close up, one sentence ("Your body needs more rest"), what to do today ("Take it easy today. Leave hard exercise for another day."), one drawing that explains it. Every number and the method stand behind one closed row, "See the numbers" |
| The Home Screen widget (test builds) | the person walks for a moment, then sits; no words; a touch opens the app | a picture without a word in which somebody lives. He walks through the day, stops and looks, stretches, sits down from 20:00 and sleeps from bedtime to the morning, with something new about every quarter of an hour. A touch on him: three pencil strokes at once, and a second or two later he looks at you and answers (a wave, a laugh, his trick, enough), not the same way twice running; a touch beside him opens the app. VoiceOver keeps the words |
| Details (the Notebook) | cards named after the picture's parts | the day's sentence as its title, then five cards named after the readings (Energy, Recovery, Last night, Steps, Body age), each with its word and one plain line, and "Focus timer" as the last row; Settings opens from its header |
| Body age | veiled, a range, "on par with your peers" | one number at once: "By our formula, your body age is 33", "3 years younger than your real age, 36" |
| The formula | nearly everybody within a year or two of their age, the typical person two years older | AgeEngine 3.8.0: the typical person about their real age, a fit one younger |
| The focus timer | "Start focus" with an open book, on Home | the last row of Details on the test builds; on the public build's classic Home still a button, "Focus 40 min" with a timer: the day's own minutes (25 to 50), or the person's own from Settings. The first stretch always has them; the personal comparison varies what comes after it |
| A focus session (scene Home) | a card over the picture | the headline says until when and what comes then ("Focus until about 10:20 AM", "Then walk 10 min"); "Remind me then" asks for notifications at the moment they help |
| The end of a focus session | "Focused 1h 35m, HR a bit high, fast drop after walks", over "+6 bpm" and "≤ 3 min" | "You focused for 1h 35m", on the sheet, the Lock Screen and in the Shortcuts reply; on the sheet the measured numbers stand behind "See the numbers" |
| "How do you feel?" | a button, five small hikers and Save | a small mark at the foot: one touch opens five plain faces with their words, one more keeps the note and closes the slip. The full sheet stands behind the Energy page's link and on the classic Home |
| The names | Notebook, Go, Steady, Care, Recover | Details, and one name per reading: Recovery, Energy, You today, Steps, Body age |

**The public (Release) build** has all of it since 28 December 2026 (D-UI-34: it is the Beta plus the purchase). Until then it drew the classic Home, without the sample day, the coast and the moving widget. It got the pages in plain words (on the painted hill), the straight hill, body age,
the formula, Details, the names, the sentences and the five faces. So what a video shows is the Beta build, which strangers install through a public TestFlight link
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
| I The coast on the scene Home | `claude/coast-scene` | [coast-scene.md](coast-scene.md) | in |
| J The pages behind a touch | `claude/coast-pages` | [coast-pages.md](coast-pages.md) | in |
| K Home as clear as it was | `claude/coast-home` | [coast-home.md](coast-home.md) | in |
| L The coast on the widget | `claude/coast-widget` | [coast-widget.md](coast-widget.md) | the still coast is in; the ground that moves is a proof, not in |
| M The end of a focus session | `claude/coast-focus-end` | [the plan of 25 December, 4.8](../plans/2026-12-25-coast-and-pages.md) | in |
| N Home as a picture, the quick note, Details | `claude/quiet-home` | [quiet-home.md](quiet-home.md) | in |
| O The sky in the coast's paint | `claude/soft-sky` | [soft-sky.md](soft-sky.md) | in |
| P The widget somebody lives in | `claude/living-widget` | [living-widget.md](living-widget.md) | in, with the drawings Roger has seen |
| Q The ground that moves behind the widget's person | `claude/coast-ground` | [coast-widget.md](coast-widget.md), "The ground that moves" | a proof, in no build |
| R Forty-three new actions | `claude/living-actions`, and built in on `claude/living-actions-in` | `docs/handoffs/living-actions.md` | in, since 28 December 2026, about 18:50 |
| S He looks at you the moment a finger touches him | `claude/instant-answer` (it has R in it) | `docs/handoffs/living-widget.md`, "The touch" | in, with R |

Lanes K and J took back parts of C and F on the evening of 25 December, and N and P took back parts of K, F and E on the 26th; where two notes disagree, the later holds. Lane E's widget with words is gone. How the coast and the pages came about, and what the
other branches on GitHub hold that the app does not: [coast-and-pages.md](coast-and-pages.md).

After the first eight lanes were in, four readers who had built none of it reviewed the whole (25 December, morning). What they found and what was decided is the plan's section 3.14;
the lanes that had built a thing mended it, and each note says how. The three worst: the night before last told as last night's after a night without the watch; Health read
before the first screen was answered, after "Delete all data"; and no history, ever, for somebody who refuses Health at first and allows it later.

The evening's work had two readers of its own, one for the moving coast and one for the pages: 23 findings, each with what was done about it, in
[the review of 26 December](../reviews/2026-12-26-coast-and-pages.md). The worst: after a bad night in a good week Home said "You may feel old today" while the pages asked for a hard workout; an easy day turned
into its opposite at 8 PM; and the old painted hill came back for up to a minute at dusk.

On the 26th one more reader, who had built none of it either, ran weeks of a Home Screen through the living widget's real sources: no way for it to go black, empty or frozen, and seven faults, all mended
([the review](../reviews/2026-12-26-living-widget.md)). The worst: most answers to a touch began before the phone could have drawn them, and where the system came late the evening never came.

## Versions

AgeEngine 3.8.0 (3.7.0 before), SceneEngine 3.15.0 (3.14.0), SceneRendering 3.47.0 (3.38.0; the paragraphs of 3.39.0 to 3.47.0 are in
`SceneRendering.swift` in that order), FocusSession 3.3.0 (3.2.0: the sentence a session ends with), Experiment 1.3.0 (1.2.0; protocol `rhythm-2x2-v2`). ModelEngine and Insights are unchanged. What moved, test by test: [CHANGELOG.md](../../CHANGELOG.md), "Changed outputs".
All stored additions are optional and left out of the encoding when they are nil.

## Rules a later change must keep

1. **One bad night is not a steep hill.** The hill follows seven nights of recovery; last night is the person. No text may say otherwise.
2. **One name per reading, everywhere:** Recovery is the hill, Energy the sky, You today the person. "Age", "younger" and "older" belong to body age alone.
3. **Never a word over the person** (Roger, 1 December: D-UI-23). **Home is only the picture** (26 December: D-UI-30): no sentence, no button and no card on an ordinary day. What explains the picture stands
   on the page a touch opens; what is offered stands in Details. **The widget has no word, number or button in any state** (D-UI-31).
4. **A page opens in plain words** (D-UI-28): no unit, no per cent, no word of the science before "See the numbers", which is closed whenever a page opens. A new sentence keeps the six rules of the
   plan's 4.6. The heart is not named where somebody might take fright: not in a headline.
5. **"Tap" is the word in the app**, as on the iPhone; "touch" stays in the code and the papers. "Figure" is never the person's name in the app's English.
6. **Every screen prints the same number for the same thing.** Each has one rule in one place: `ReadinessSummary.shareOffUsual`, `TypicalSteps`,
   `UsualNight`, `WalkSteps`, `ActionParameterCalculator.walkGoal`.
7. **A word on the first screen, Home, Details, body age or the widget that changes** changes too in `docs/release/launch-shot-list.md`,
   `docs/field-validation.md` (item 84), `docs/release/pilot-tester-guide.md` and `docs/release/public-test.md`. They quote the screens.
8. **English is the main language** (Roger, 24 December). Every sentence still has its Chinese.
9. **A settled night is "last night" for twenty hours** after its main sleep ended (`AppCore.LastNight`; `SceneSnapshot.lastNightUntil`). After that no surface gives an age, a
   reason, hours or advice from it. A new sentence about the night asks that rule first.
10. **Nothing is read from Health before the first screen is answered** (`HealthConsent.admitsReading`). A new way in to the engine goes through `AppEnvironment.hub`;
    `HealthConsentGuardTests` fails on any other.
11. **The focus timer keeps its word.** The minutes it says (on the classic Home's button, and to VoiceOver in Details) and the first stretch's come from one rule (`PersonalRhythm.resolve`, through `FocusSessionService.focusMinutes()` and the planner's
    fallback), and a press hands over the minutes it showed (`FocusSessionService.start(saidMinutes:)`). Whoever changes how a session's rhythm is chosen changes both, and Settings' table
    (`RhythmTableModel`), which reads the same rule; `ExperimentWiringTests` presses the button on every hill, on a morning not settled yet and on one with an alert.
12. **The road moves by the shoe.** A clip that walks carries how much ground each of its drawings covers (`drawn-home.json`, `road`; `tools/drawn-home/road.py`), and the coast moves by exactly that.
    A new or changed walk is measured again (`pack.py road|check`), never given a speed by hand.
13. **A length of time** reads "5h 50m", "7h" and "45 min" in English (5 小时 50 分, 7 小时, 45 分钟), and never breaks over two lines.
14. **A time that is estimated** is said by `ApproximateClock`: the quarter hour it falls on, or the next one. A time that is planned (a focus stretch) is said to
    the minute.
15. **No page contradicts Home or the person.** What the day asks for is decided once (`DayCall`): the person's own mark, then in the evening the bed, then Home's easy day, then the look, then a low week. A page's own advice
    ("A good day for a hard workout") stands only where the day asks for nothing.
16. **He is alive, and he is well** (D-UI-31, the matrix of 23 November): he answers every touch; a fine day never yawns or droops; no props and no umbrella; nothing that floats, twitches or pumps; every clip begins and ends on the very
    picture of the posture it joins. A new action is a folder of drawings and one row in `tools/widget-bake/drawn-minutes/life.json`, and Roger sees its film first.
17. **His face stays straight on a hill** (Roger, 28 December: D-UI-33). No picture of him is slanted from his soles to his hair. Before a new action is shown to Roger, look at his face large, on the steepest road.

## What the Mac round has to show

The full round (CLAUDE.md, "Build and validation"), with the slow tests and the UI tests. Everything below compiles or runs only on a Mac; here it was type-checked
against stub SDKs. New or changed tests worth reading first when something is red:

- **Body age:** `AgeServiceTests`, `SettlementAgeAndCatchUpTests`, `InspectCoreTests`, `MethodsContentTests`, `BodyAgeOneNumberTests`, `HomeReadoutsModelTests`,
  `SceneScreenModelTests`, `SceneFocusSettingsModelTests`, `BodyAgeOptOutSceneTests`; UI: `HomeTests.testBodyAgeIsOpenAtOnce`, `NotebookFitTests.testBodyAgePagesFit`.
  `AgeEnginePackageTests.goldenValues` has three bit patterns read on Linux: if the Mac prints others, the Mac's go in.
- **Home:** `HomeTouchTests` (a touch opens its page; the line over the grabber goes after the first; a pull from the road opens Details; the widget's link opens Home), `CheckInTests.testTheQuickNoteIsOneTouch`,
  `HomeTests.testDetailsFromTheSceneHome`, `NotebookFitTests.testTheSceneHomesSheetsFit`, `AccessibilityAuditTests.testQuickNote`, and the unit tests that have never run, `HomeReadoutsModelTests` and `AppLinkTests`; the tour's
  `home-scene-*` stops, with the new ones for the quick note, Details and the pages. Every `home-scene*` picture changes: no words, no card, a larger person, the coast, the new sky.
- **The coast:** the lists in [coast-scene.md](coast-scene.md) and, for the widget, [coast-widget.md](coast-widget.md); the release harness, which looks for the coast's pictures in every
  shipping build (Release too since D-UI-34).
- **The pages:** the lists in [coast-pages.md](coast-pages.md): the tests of each page, "See the numbers" closed when a page opens, the pages at the largest text sizes, in the dark and on the smallest
  phone.
- **The first launch:** `SampleDayTests` (ten), `HomeTests.testSceneFirstRunIsTheSampleDay`, the audits `testSampleFirstScreen`, `testSampleFirstScreenDark`,
  `testSampleLookingAround`, `testSampleWhileWaiting`, `testUseMyData` and `testFirstRunNeeds`; the tour's fifteen `sample-*` stops; `tools/check-release-harness.sh` (two new DEBUG arguments).
- **The hill:** `SceneDrawnFigureTests` and the renderers' tests; most stored screenshots with a hill change, and should. Look at the small widget with the person near the
  middle of the road on a Recover day, in sun and in cloud; at the hand, the seat, the stick and both feet on the line at the two ends of the road; and at the Lock Screen's
  rectangular widget on the four slopes.
- **The widget:** the lists in [living-widget.md](living-widget.md), "For the Mac round and the phone": the four builds, the package tests of SceneRendering, WidgetCore and AppCore, the release harness (every shipping build: the fonts and the table of
  the drawn clips; Release and Beta: no touch test), then `tools/widget-sim-check.sh`. The Internal build's touch test must move and say "answers touch 1", then "2"; the memory line stays under 58 MB (54.9 at the last reading before this branch, 18 December; 72.3 and 67.5 at its first two here, 28 December, the cause found and mended after the second): a check that fails leaves `memory-regions.txt` with its report, which says where the memory is.
- **The sky:** `SceneDaylightRenderingTests` and `SceneCoastTests`, which read the drawn colours; every stored picture with a sun, a cloud or a moon changes, the classic Home's and the Lock Screen's too.
- **Details, the pages, focus and feeling:** `HomeReadoutsModelTests`, `SceneScreenModelTests`, `SceneScreenFocusTests`, `ExampleHomeTests`, `CheckInModelTests`,
  `FigureAgeReadoutTests`, `NotebookWeekTests`, `FocusSessionServiceTests`, `FeelCheckInServiceTests`, `SceneCurrentEnergyTests`, `SessionPresentationTests` and `AppCopyLanguageTests`;
  UI: `FocusSessionTests`, `CheckInTests`, `HomeTests` (a head in the week, the widget's offer, You today), `NotebookFitTests`, the audits `testHomeSceneFocus`, `testHomeSceneWalk` and
  `testNotebookWidgetCard`; the tour's `home-scene-focus`, `home-scene-focus-small`, `home-scene-walk` and `notebook-widget`.
- **What the reviews changed** (all of it from the morning of 25 December): `SceneServiceTests`, `SceneLastNightTests` and `ExampleSampleDayTests` (the night's twenty hours; the
  sample's steps), `BackfillLateAccessTests`, `OnboardingModelTests`, `SceneScreenModelTests` and `FirstDayPictureTests` (Health allowed late; a first night that is long over),
  `ProfileSettingsModelTests`, `SceneScreenFocusTests` and `FocusPanelStateTests` ("Remind me then" where notifications are refused), `SceneVocabularyTests`, `SessionWithoutSceneTests`;
  UI: `SampleDayTests` (Apple's sheet without an answer), the
  tour's `home-scene-noAdvice`.
- **The focus button and the comparison under it** (25 December, noon): `ExperimentWiringTests` (four new ones: the minutes on the button are the first stretch's, also when the morning is settled
  between a look and a press), `ExperimentUnitServiceTests`, `ExperimentAnalysisJobTests` (its made-up person's first stretch no longer counts), `HomeLayoutTests`, `SceneScreenFocusTests`,
  `FocusPanelStateTests`, `RhythmTableModelTests` (Settings shows what a settled comparison found), `PrivacyPolicyContentTests` (a new section). **One long run of its own,
  about 20 minutes, needed once:** `DV_SLOW_TESTS=1 DV_EXPERIMENT_MC_FULL=1 swift test --filter AttritionNullSimulationTests`. It is the official run of the simulations in
  [the paper](../plans/2026-12-25-focus-first-stretch.md), section 6; the Linux numbers there are a preview. What would stop the button's minutes is in the paper's section 5: first of all a false-verdict rate **with the gate** above 7.1%. Without the gate the
  rate is only reported, and may be higher (8.1% in the preview).
- **The replay lab:** `swift run -c release EngineReplayCLI --preset full --sri-only`, and `--preset holdout --sri-only`: the sections on sleep regularity must come out as
  they are recorded, apart from the version line.
- **For Roger to look at** (he has said yes to the formula): `lr-inspect` on a copy of his phone's store; section 5 has the table "新旧公式对照", one real week through both.

## On the phone

One pass: [field-validation.md](../field-validation.md), item 84. What each lane wants looked at beyond it is in its note: the widget's list in [living-widget.md](living-widget.md), Home's in [quiet-home.md](quiet-home.md), that of
the pages in [coast-pages.md](coast-pages.md). A simulator does not show these:

- **the widget, first of all:** whether he moves smoothly, without a flicker, a black tile or a box, walking and when he stops and sets off; whether the three strokes are there in the very moment of the touch; how long until he looks at you and answers, and four touches in a row; seated at
  20:00, asleep at night, up in the morning; small and medium together; tinted and clear Home Screens; and that it is never black after some days;
- the widget's link opening Home, also when the app was not running (`longroad://scene`, from Notes or Safari);
- Home's marks against the grass in the sun, a pull up from the grabber beside the home indicator, and the quick note at every text size;
- the coast: whether the path stays under the shoe as the person sets off, walks and stops; how soon the first picture of it is there (its layers are decoded at Home's first view); how warm the phone
  gets in ten minutes of walking;
- the offer at the end of Details' Today that says how to put the picture on the Home Screen: it asks the system whether a widget is there, and goes when one is placed;
- "Remind me then" in the middle of a first focus session, which brings the system's own question once;
- VoiceOver on the picture (three actions: Recovery, Energy, You today) and on the widget (one element that says what the picture shows; its action opens the app);
- a night without the watch: from the next morning on Details and the pages say nothing of the night before, while the hill and the sky stay;
- Health: Apple's sheet swiped away, or the phone locked under it ("Use my data" stands there again); refusing everything once, then allowing it in Settings (the ninety days of
  history come in, and the first picture after them); "Delete all data", then a lock and an unlock on the first screen (the sample stays, nothing is read);
- "Remind me then" where notifications were refused before: it opens the system's settings for Longroad.

## The dates

| Day | What |
|---|---|
| At once (Roger, 28 December, about 18:50) | The round before an archive, the widget's simulator check, and the first Beta build on Roger's phone: the pass above, twenty touches on the widget's person first. Then his report |
| After that build is up | The full Mac round on this branch. The public link's papers go into App Store Connect ([public-test.md](../release/public-test.md)) |
| Sun 3 January, or two days after that build | The first build to Beta App Review: it takes a day or two, so the 6th is the last day on which the dates below still hold |
| Tue 5 or Wed 6 January | Ten seconds with strangers, on the phone ([field-validation.md](../field-validation.md), item 84) |
| Thu 7 January | A full Mac round on the last tree |
| Fri 8 January | Freeze: only fixes after this. The frozen build goes to review again the same day |
| Tue 12 to Thu 14 January | The videos, filmed on exactly the build the public group has ([launch-shot-list.md](../release/launch-shot-list.md)) |
| about Fri 15 January | The first video |

## What Roger decided

On 25 December 2026, about 11:14, to the three questions sent with the pictures: "三件事都按建议" (all three as recommended).

1. **The body-age formula stays:** AgeEngine 3.8.0. The way back is in [lane B's note](../reviews/2026-12-25-clear-age-engine.md), "If Roger says no", should his own numbers look wrong to him.
2. **The focus button says "Focus 40 min"** with a timer. Built; since 26 December it stands on the classic Home alone (in no build a person gets since the 28th, D-UI-34), and the scene Home's is a row in Details (table above). What it costs, and he has been told: the comparison of reading lengths now learns from a session's
   second stretch on, so more slowly, and nothing from somebody who reads one stretch at a time.
3. **A public TestFlight link, at most 200 people.** Yours to set up from [public-test.md](../release/public-test.md): a build uploaded with `--external`, Beta App Review, then the link. The policy
   has its section "Test Versions" in the app and on the hosted page, which was replaced on 25 December at 17:04 (`Roger1of1/longroad-privacy`, `aa8b602`): nothing is left to do there for the test link. A
   change of the policy after this goes to both again. The support page is not hosted yet; the App Store needs it, the test link does not. The two pages on one image
   service's terms were read on 28 December ([progress.md](../progress.md), "Owner to-dos", item 17): nothing against it.

On the evening of the same day, about 19:12: "海边和新页面放进 app" (D-UI-27, the coast with its AI-made bay; D-UI-28, the pages), and at 19:16 what Home must stay like and how a page has to speak (D-UI-28 and
D-UI-29, his words there).

On 26 December, about 00:01: Home without the focus button, its sentence and the word "Details"; a small mark for a note; the sun and the clouds painted again; the widget without words, alive and answering (D-UI-30, D-UI-31, D-UI-32, his
words there and in the plan). About 00:10: up to 40 US dollars for new drawings until he is back from his trip, no waste. 11.60 were spent; nothing more has to be bought.

On 28 December, about 17:05, back from the trip, Roger saw that the widget's person has a crooked face on a hill wherever he turns it to the reader; that is mended (D-UI-33). Every other polish waits, by Roger's word: 3 and 4 below
rest until Roger takes them up.

**What still waits for him:**

1. His yes to the merge, after the green round.
2. Whether the road moves back behind the widget's person too. The proof is made ([coast-widget.md](coast-widget.md)); recommended, on a branch of its own, once a phone has shown what the living widget costs.
3. One word: whether the person who slept badly "may feel old today" or "may feel tired today" (asked on 25 December; "old" stands until he answers, because it is what the picture shows).

## Known, and left as it is

None of these stops a build. Each is told in its lane's note.

- The classic Home (DEBUG alone since 28 December, D-UI-34) and the Lock Screen's rectangle still draw the faint dashes ahead of the person. Methods no longer describes them.
- Whoever allows Health late and only in part: without heart rate variability at first, the road stays dashed for up to four weeks after it is allowed; steps count from that day on.
- A reading of the history that is already running goes on to its end after "Look around first".
- The day's advice says "walk" and "steps" to somebody who uses a wheelchair, as it always has.
- The living widget has never been on a phone. What it may use at once (300 texts, 60 MB of drawings) is what a phone bore in November and December; if one shows a fault, "Moving widget" in Settings stops it on that phone, and
  `LONGROAD_STILL_WIDGET` in a build.
- On a road the app does not know yet the grabber stands at 2.65:1 at dusk on the smallest screen (3.5:1 on the grass). Details opens from the mark at the top too.
- Nobody who reads Chinese and has never seen the app has read its Chinese. Worth an hour before the freeze.

## Found on the way

- **A name belongs to the words, and comes before their veil** (the Mac, 29 December). `sceneVeil` lays a soft wash behind words, 10 pt larger on every side. An `accessibilityLabel` or
  `accessibilityIdentifier` given after it names the two together: the element is as large as the wash, and a line of text loses its words. The screen looks right all the same; only VoiceOver and the UI tests see it. `SceneVeilGuardTests` holds the order.
- **Two containers with nothing beside the inner one are one element, and the outer name wins** (the same round). `.accessibilityElement(children: .contain)` "creates a new accessibility element, or modifies the AccessibilityChildBehavior of the existing accessibility element"
  (<https://developer.apple.com/documentation/swiftui/view/accessibilityelement(children:)>). A page that is named inside a page's frame needs something beside it, or the frame takes its name.
- **The accessibility audit's "Text clipped" is a question for a whole page.** On a sheet lower than the screen it reports nearly every text, whatever the text does. Give the sheet a DEBUG argument that opens it large, ask there, and ask everything else at its own height
  (`forcesLargeEndSheet`, `forcesLargeQuickNote`); a new argument goes into `tools/check-release-harness.sh` too, which looks for it in every shipping build (`BuildVariantGuardTests` fails until it does).
- **A drag in a UI test begins where the page lies.** One that starts on a sheet's header, or above the sheet, scrolls nothing and says nothing (`ScrollIntoView`).
- **Type-checking is not enough for Swift 6.** `typecheck.sh` passed the app while a closure could not leave the main actor (`sending value of non-Sendable type`, mended in `2b121a3c`): the Mac would have stopped
  at the first build. Only the SIL pass sees that. After a change that hands a closure to another module or actor, run `tools/linux-check/app-typecheck/silcheck.sh app both`; after a change of the Mac-only
  tests, `silcheck.sh tests <names>` (new on 25 December; clean on every target).
- `tools/linux-check` cannot see a wrong size in a picture: the small widget's sun once touched the running grown-up on the steepest hill until the app probe
  (`tools/figure-rig/app-probe/run.sh check`) was run. After a change of `SceneLayoutMetrics`, run it, and `tools/watercolor-art/render_living_widget.py check` for the widget; `SceneLivingLayoutTests` holds every clip of the installed table clear of the sky's pieces and the edge.
- A rule of the type (`DynamicTypeSourceGuardTests`) catches a scale factor in an ordinary label; the fix is a size of its own (`NotebookFont.captionTight`).
- `ShadowIsolationGuardTests` reads comments too: only the rule's own files may write a guarded name such as the constants of the day's age, even in a comment.
- The answer about the person gives hours only when they are more than half an hour from the usual. A test's day that is meant to show them needs a night further off (`UITestReadouts.oldTimer`, 5 h 50).
- A rule for a number that several screens print moves expected words in tests of the other screens: after a change of `ApproximateClock`, search `Tests` and `UITests` for quoted times.
- A type-check's time limit is the processor's time, and a busy machine moves it all the same: with five jobs side by side, three old test expressions passed 2,000 ms by 9 to 220 ms
  (`WhoopBackoffTests`, `ForecastTravelInputsTests`, `StoreIndexesTests`). They stand in typed steps now and take under 300 ms. A single such warning is checked with its file alone, not with a second full run.
- The stub SDKs stand in for the iPhone's, not for its layout. Nothing on this branch has been seen on a phone.
- Rehearsed on 25 December, nothing merged: `claude/pricing-storekit` (at `2559bc9b`) meets this branch in fourteen files, three of which it met in the work branch already. The code's places are single ones:
  `AppEnvironment.swift` (both read something on the return to the app; keep both), `UITestFixtures.swift` (two), `UITestReadouts.swift`, `CatalogCountNounTests`, `UIStringCatalogTests`, the
  `XCTest` stub and `tools/strings.py`. The store's papers take the pricing branch's prices and this branch's words. The privacy policy meets in its three copies
  (`PrivacyPolicyContent.swift`, `docs/privacy-policy.md`, `docs/privacy-site/index.html`): one date, the day of that merge; in the page, the pricing branch's paragraph on how access ends, and this branch's
  "Test Versions" after it.
