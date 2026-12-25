# Clear first minute, lane C: Home answers

Lane C of [the plan](../plans/2026-12-24-clear-first-minute.md) (D-UI-25), on branch `claude/clear-home`, cut from `claude/clear-first-minute` at
`5f2d97c1`. Begun late on 24 December 2026 in Seattle (25 December UTC, the date in the file's name). Every check here ran on Linux; how anything looks,
feels or sounds on a phone waits for the Mac round and is listed at the end.

## What this lane builds

- Plan 3.0: one time rule (`Sources/VitalsCore/ApproximateClock.swift`), the quarter hour with "about" (the nearest at first; since the reviews of 25 December the one the time falls on, or the next).
- Plan 3.3, 3.10 (a) and 3.13 (g): the key row in the foot card (Energy now, 7-night recovery, and the time his reason is about; `SceneKeyRow`), the word
  "Details" in the header, the one line until the first touch, and the end of the caption "Swipe up for the Notebook".
- Plan 3.4, 3.10 (b) and 3.13 (g): the headline answers a touch on a cell, the sky, the road or the person, or on itself (`SceneAnswer`, `SceneDayAdvice`,
  `SceneSpeech`); the fact under it opens the page; the touched part responds quietly in the picture (`sceneHighlight`, SceneRendering 3.39.0).
- The seam lane D builds the sample day on: `HomeScenePage(fixedTime:sample:playsOpening:)` and `SceneSampleChrome`.
- One entry from outside: `longroad://scene?answer=person|recovery|energy` opens Home with that part answered.

## State

- **Done:** all of the above, on the branch, type-checked, with their unit tests and UI tests. The classic Home (the public build's) draws as before.
- **Where things are:**

| What | File |
|---|---|
| The words of an answer, the fact under it, the cells' words | `Sources/AppPresentation/Scene/SceneAnswer.swift`, `SceneKeyCell.swift` (their fit: `SceneKeyRowFit.swift`); behind the day's sentence `SceneDayAdvice.swift` |
| What a touch does, and how long an answer stands | `Sources/AppPresentation/Scene/SceneTouch.swift`; the clock itself `App/Home/Scene/SceneAnswerClock.swift` |
| Where a sentence breaks | `Sources/AppPresentation/Scene/HeadlineBreak.swift` |
| What a finger on the picture lands on | `Sources/SceneRendering/SceneTouchMap.swift`, heard by `App/Home/Scene/SceneTouchLayer.swift` |
| The picture's response, and its pieces as marks | `Sources/SceneRendering/SceneHighlight.swift`, `SceneMarks.swift` |
| Who speaks at the top, decided in one place | `SceneHomeOverlay.speech` (App), drawn by `App/Home/Scene/SceneSpeech.swift` |
| The foot card's top row (the key row today; it may grow from 52 to 74 pt) | `App/Home/Scene/SceneFootRow.swift`, `SceneKeyRow.swift` |
| The link from outside | `Sources/AppCore/AppLink.swift`, `AppCoreConstants.Links.answerQuery` and `answerParts`; taken by `HomeScenePage(asked:)` |

- **Open, for others:**
  - Lane D: the sample shows its key row once its readouts serve the `.sleepDuration` and `.steps` series and today's report an action; without them the
    answers stand with "See why" under them.
  - Lane E: its widget's link names the parts as `AppCoreConstants.Links.answerParts` has them (`person`, `recovery`, `energy`; read on `claude/clear-widget`
    at `f516464b`), and is the plain link where the line was the day's sentence. The names stand in two places (`WidgetFacts.Part`, `Links`), so
    `AppContractTests` should compare them. A name this build does not know opens the plain Home.
  - Lane F: a focus session can speak through `SceneHomeOverlay.speech` and stand in the foot card's top row (plan 3.10 j). Until then its card stands over the
    buttons as before and the key row is away. When the session speaks, its start should put a standing answer away (`SceneTouch.putAway`): at an
    accessibility text size an answer has no time of its own, and the key row that would change it is gone.
- **The plan's 3.10 to 3.13 win over 3.3 and 3.4** where they differ.

## Decisions

Chosen here because the plan does not say.

The page and its words:

- **One value says who speaks** (`SceneSpeech`: the day's sentence, an answer, a sample's words) and one place decides it, so that a focus session can speak
  there later. The words and the line under them are one button, as large as they are and at least 44 pt high.
- **The headline has no line limit.** Where it would reach the figure the column scrolls above him, as it did; the column is also clipped where he begins.
- **The hint belongs to the words** ("Tap the road, the sky or the person"), so it is measured with them. It is never shown while VoiceOver runs, which has
  the key row; it goes with the first touch on a part or a cell, and after the day it was first shown on.
- **An answer asked for from outside is silent** (no finger is on the page), waits until Home's readings are in, and does not count as the first touch.
- **An answer stays while its page is open** and has its eight seconds again afterwards. Leaving the app puts it away.
- **In the UI tests' still mode an answer has no time limit**, so that no screenshot and no audit meets a page that changes by itself.
- **The day's sentence is matched with today's advice by writing the advice out again**, so that a fact never stands under a sentence it does not belong to.
- **A line of the catalogue is a value** (`CatalogLine`: the key and what fills it), so that every answer is tested in both languages against the catalogue
  itself, without SwiftUI. The app writes the times and counts in the person's own formats.

The facts:

- **The fact about the hours stands only where it bears the answer out**: the record judges a night against its own baseline and the usual is the last
  weeks' mean, so on a rare morning the two disagree. Then the link says "See why".
- **The hill's number stands only where it says what the hill says** (below the usual under an uphill, above it under a downhill). On a flat road a number
  inside the usual range is said too. Fewer than 5 percent is "As usual". Else the line names where the reading comes from.
- **The walk's steps are said only where the person's own typical day gave the walk its length** (`ActionParameterCalculator.walkMinutes`); in the first
  months it is 25 minutes for everyone. The widget's line also names the goal, so its rule (`TypicalSteps.behindWalk`) asks for more than Home's.
- **The two usuals (sleep, steps) are read with a day's first load** and again when the number of reports behind them has grown, after everything Home draws
  first.

The key row:

- **"7-night recovery" is drawn at 0.9 of its size before it gives way to "Recovery"**, as a type size of its own (`NotebookFont.captionTight`, 11.25 pt):
  `ViewThatFits` asks for the ideal width, so a scale factor would never be tried. Whole from a 402 pt screen, at 0.9 from 375 pt, "Recovery" below that and
  at larger text sizes.
- **The words shrink to 0.7, not 0.8**, because "Moved more" and its Chinese must fit 53 pt on a 320 pt screen; where even that is too narrow (a 320 pt
  screen from the text size xLarge) a cell gives its picture up and keeps the words. The pictures keep 28 pt.
- **VoiceOver's cell** says the reading's name, the whole answer and what the person said about themselves; its double tap opens the page.
- **The marks' paint follows the appearance, their sun or moon the hour**, as the picture's own sky does.

The picture:

- **The hill answers from 22 pt above its line down to the foot card**, never less than 44 pt. He, the grabber and the hill come before the sky. The map
  reads the road's height at any point from the picture's geometry (`SceneGeometry.groundY(at:)`), so it follows any road.
- **A finger that has moved 8 pt asks nothing** (`SceneTouch.stayed`, the pull's start distance), so a pull that begins on the road opens Details.
- **The sky's piece grows away from him**: about the lower corner of its paint that faces him. About its middle the grown-up in mid-stride would have met it
  on the smallest phones.
- **The picture owns the time of its own response** (`SceneHighlight.duration`); `NotebookMotion.Answer` keeps the words' fade and the eight seconds.
- **The grabber stands alone**: the caption went with its string, its font, the stored count of openings and its half of the placement rule
  (`SceneNotebookHandle`). It keeps 12 pt of air over a card with the key row on every slope, screen, body and posture.

The seam for the sample (lane D):

- **The sample's headline is a `String`, every other text a catalogue key.** The page has to measure the headline and break it at its clause, which it
  cannot do with a key.
- **The sample page never plays the cold-launch opening, and the real page can be told not to** (`playsOpening: false`), so that lane D's 0.6 s fade from
  the sample to the person's own Home is the only movement.
- **The dissolve lays the new day over the old one**, which stays whole until it is covered. Two half-clear pictures would show the paper between them, a
  dark flash in the dark appearance.
- **A headline that asks for something** ("Add your birthday") is itself the button, as Home's own setup prompt is.
- **The choices use `AnyLayout`** (equal columns, or one column at the accessibility sizes), not `RowOrColumnLayout`: that one gives each piece its own
  width, and three choices of unequal width do not look like the key row's cells. It still keeps one set of views.
- **The page plays the choices' selection tick itself**, when the chosen day changes, whoever chose it: a cell or a tap on the person.
- **Words that do not fit a choice's column go on under each other** and the row grows with them; nothing shrinks (`DynamicTypeSourceGuardTests`).
- **`pen-chosen`** is a new colour of the notebook (`tools/notebook-icons/tokens.json`): light `#DDE4F5`, dark `#36405E`. The pen on it reads at 6.7 to 1 in
  the light and 4.8 to 1 in the dark, the second ink at 5.9 and 4.7 (`NotebookColorTests`). No existing token read as blue on the card.

Names:

- **New identifiers:** `AccessibilityID.Sample.line` (the quieter words under a sample's headline); `Sample.status` is now the headline that says how far the
  person's own day is. `AccessibilityID.Scene.seeWhy` is gone: the fact and the words above it are one button (`Scene.answer`).

## Checks

Linux only; nothing of this lane has run on a Mac or a phone. The full Linux tests and `run-all.sh` are the lead's, on the joined tree.

| Commit | Command | Result |
|---|---|---|
| `8eedc938` | `run.sh --filter 'VitalsCoreTests\|ActionEngineTests\|SceneEngineTests\|SceneRenderingTests\|AppPresentationTests\|AppCoreTests\|Guard'` | 1,074 tests in 198 suites passed |
| `93872339` | `build-upper.sh` (AppCore, AppPresentation), `build-ui.sh` (SceneRendering in release and debug, SceneRenderingTests), `build-tests.sh` for AppPresentationTests, AppCoreTests and VitalsCoreTests | 0 errors, 0 warnings |
| `93872339` | `typecheck.sh app` in debug, beta, release and internal; `typecheck.sh widget debug` | 0 errors, 0 warnings |
| `93872339` | `typecheck.sh uitests` | the 6 errors `run-all.sh` knows (`NSPredicate(format:)` and two more of the Linux Foundation), none new |
| `52435919` | `python3 tools/strings.py check`; `python3 tools/notebook-icons/build.py --check`; `python3 tools/repo-check/repo_check.py` | clean; clean; only links into the folders this checkout leaves out |

The commits after `93872339` change documents only, or came from other lanes with the integration branch.

## For the Mac round and the phone

On the Mac:

- UI tests new or changed: `HomeAnswersTests` (five), `HomeTests.testSceneWordsNeverCoverTheFigure` (now with every part's answer too, so it takes about a
  minute longer), `HomeTests.testNotebookHandleOpensTheNotebook`, `AccessibilityAuditTests.testHomeSceneAnswer`.
- Mac-only unit tests: `HomeReadoutsModelTests` (`recoveryPercent`, `sleepAgainstUsual`), `AppLinkTests`.
- The tour's stops `home-scene-answerRecovery`, `home-scene-answerYou-small`, `home-scene-answerEnergy-largestText`, `home-scene-hint`; and every `home-scene*`
  stop, which now shows the key row and no caption under the grabber.
- Release: Home is the classic one, with the same buttons at its foot as before. `tools/check-release-harness.sh` looks for `DVTouchHint` and
  `LongroadTouchHint` as well.

On the phone (Beta, iPhone with an own picture):

1. **How fast an answer is.** Touch a cell: the tick and the new words in one moment, the sky or the road a breath later. No delay when he, the road or the
   sky is touched.
2. **The words and the figure.** On a steep day, with the longest answer ("You moved more yesterday, so you're like a kid today") and its fact: nothing over
   his head.
3. **"7-night recovery"** whole on this phone, and its smaller print beside "Energy now" no eyesore.
4. **The chosen cell** clearly blue in light and dark, not gray.
5. **The road's stronger line** behind his feet, and the sky's piece growing upward and away from him.
6. **A pull** that begins on the road, on the words and on the key row opens Details; a tap on the road answers.
7. **VoiceOver:** the headline, the picture, three buttons that each say their name and the whole answer; a double tap opens the page; nothing changes by
   itself.
8. **The largest text size:** three pictures alone in the card, the answer above him, scrolling where it must.
9. **The hint** on a fresh install of the Beta: it goes with the first touch and never comes back.
