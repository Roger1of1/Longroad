# Clear first minute, lane C: Home answers

Lane C of [the plan](../plans/2026-12-24-clear-first-minute.md) (D-UI-25), on branch `claude/clear-home`, cut from `claude/clear-first-minute` at
`5f2d97c1`. Begun late on 24 December 2026 in Seattle (25 December UTC, the date in the file's name). Every check here ran on Linux; how anything looks,
feels or sounds on a phone waits for the Mac round and is listed at the end.

## What this lane builds

- Plan 3.0: one time rule (`Sources/VitalsCore/ApproximateClock.swift`), the nearest quarter hour with "about".
- Plan 3.3: the key row in the foot card (Energy, Recovery, You today, each with its value; `App/Home/Scene/SceneKeyRow.swift`), and the end of the
  caption "Swipe up for the Notebook".
- Plan 3.4: the headline answers a touch on a cell, the sky, the hill or the person (`Sources/AppPresentation/Scene/SceneAnswer.swift`), "See why" opens
  the page, and the touched part responds quietly in the picture (`sceneHighlight` in SceneRendering).
- The seam lane D builds the sample day on: `HomeScenePage(fixedTime:sample:)` and `SceneSampleChrome`.

## State

- **Done:** the seam for lane D: `HomeScenePage(fixedTime:sample:playsOpening:)`, `SceneSampleChrome` (its doc comment says how to build a sample day on
  it), the sample's foot card with its choices, `HomeActionStrip`'s `top` slot. All nil by default: the person's own Home draws as before.
- **Done:** the seam's round two (plan 3.10 c and f): the choices outlined, the chosen one blue (`NotebookColor.penChosen`, new), a line over them in the
  card; the stamp outlined; the headline can ask for something and carry the thin rule; Home's own two buttons under a sample's row
  (`Buttons.home`, for the time their own day is being drawn); a tap on the person draws the next choice. The header's button says "Details".
- **Done:** `ApproximateClock.quarterHour(_:after:calendar:)` for lanes D, E and F. It returns a `Date`; the caller writes it in its own clock style and puts
  "about" in the sentence.
- **Done, pure and tested, not on screen yet:** the answers and the facts under them (`SceneAnswer`, `SceneDayAdvice`), the key row's cells and their fit
  (`SceneKeyCell`, `SceneKeyRowFit`), the clause break (`HeadlineBreak`), what a touch does and how long an answer stands (`SceneTouch`), the hint's memory
  (`SceneTouchHint`), the two usuals read once a day (`HomeUsuals`, `HomeReadoutsModel.sleepAgainstUsual(drawn:)`, `typicalSteps`), which parts answer
  (`HomeLayout.Layout.parts`, `showsKeyRow`), and every string of `scene.answer.*` and `scene.key.*`.
- **Written, checks running, not on screen yet:** the hit targets (`SceneTouchMap`), the picture's response (`sceneHighlight`, `SceneHighlight`) and its
  pieces as marks (`SceneSkyMark`, `SceneRoadMark`): SceneRendering 3.39.0.
- **Next, in order:** the key row; the page; the caption's end; UI tests.
- **Open:** `SceneSampleChrome.Row.readings` keeps the row's height and draws nothing until the key row is built (a later commit of this lane; the value's
  shape does not change).
- **The plan's 3.10, 3.11 and 3.12 win over 3.3 and 3.4** where they differ: the cells' marks are pieces of the picture at 28 pt; the chosen cell is clearly
  blue with its value in pen; a sentence of two clauses breaks at the clause; the line under an answer is its fact; no dotted mark by his foot on the
  scene Home; the hill is one straight line (lane H draws it, this lane follows `groundPolyline`); the hint says "the road", not "the hill".

## Decisions

Chosen here because the plan does not say.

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
- **New identifier:** `AccessibilityID.Sample.line` (the quieter words under a sample's headline), and `Sample.status` is now the headline that says how far
  the person's own day is.

- **A line of the catalogue is a value** (`CatalogLine`: the key and what fills it), so that every answer is tested in both languages against the catalogue
  itself, without SwiftUI. The app writes the times and counts in the person's own formats.
- **The fact about the hours stands only where it bears the answer out**: the record judges a night against its own baseline and the usual is the last
  weeks' mean, so on a rare morning the two disagree. Then the link says "See why".
- **The walk's steps are said only where the person's own typical day gave the walk its length** (`ActionParameterCalculator.walkMinutes`, now public); in
  the first months it is 25 minutes for everyone.
- **The key row's words shrink to 0.7, not 0.8**, because "Moved more" and its Chinese must fit 53 pt on a 320 pt screen; where even that is too narrow (a
  320 pt screen from the text size xLarge) a cell gives its picture up and keeps the words. The pictures keep 28 pt.
- **The hill answers from 22 pt above its line down to the foot card**, never less than 44 pt; he, the grabber and the hill come before the sky. The map is
  made from the picture's own geometry (`SceneGeometry.groundLine`, the ground's polyline), so it follows any road.
- **The picture owns the time of its own response** (`SceneHighlight.duration`); `NotebookMotion.Answer` keeps the words' fade and the 8 seconds.
- **The marks' paint follows the appearance, their sun or moon the hour**, as the picture's own sky does.
- **The usuals are read with a day's first load and again when the number of reports behind them has grown**, after everything Home draws first.

## Checks

| Commit | Command | Result |
|---|---|---|
| the seam | `build-upper.sh`, `build-ui.sh`, `typecheck.sh app debug` | 0 errors, 0 warnings |
| the seam | `python3 tools/strings.py check` | clean |
| `ApproximateClock` | `swift test` on VitalsCore with `ApproximateClockTests` alone, in a package of its own | 7 tests passed |
| the seam's round two | `build-real.sh`, `build-sys.sh`, `build-upper.sh`, `build-ui.sh`, `typecheck.sh app debug` | 0 errors, 0 warnings |
| the seam's round two | `python3 tools/strings.py check`, `python3 tools/notebook-icons/build.py --check` | clean |
| the pure pieces | `swift test` on the pure files of AppPresentation and the engines, in a package of its own | 104 tests passed |
| the pure pieces | VitalsCoreTests (the source guards) on a copy of the worktree | one failure, fixed (Chinese punctuation in `HeadlineBreak`), the rest passed |
| the pure pieces | `python3 tools/strings.py check` | clean |

## For the Mac round and the phone

Nothing yet.
