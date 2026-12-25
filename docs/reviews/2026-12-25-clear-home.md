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
- **Done:** `ApproximateClock.quarterHour(_:after:calendar:)` for lanes D, E and F. It returns a `Date`; the caller writes it in its own clock style and puts
  "about" in the sentence.
- **Next, in order:** the seam's round two (plan 3.10 c and f); the answers' pure type and its strings; the clause break of the headline; the key row with
  the picture's own pieces as marks; the hit targets; the response in the picture; UI tests; the walking rule from lane E.
- **Open:** `SceneSampleChrome.Row.readings` keeps the row's height and draws nothing until the key row is built (a later commit of this lane; the value's
  shape does not change).
- **Changes of the lead's to the plan's 3.3 and 3.4 (25 December 2026, from drawing the screens with the app's art), built and folded into the plan with
  the parts they touch:** the cells' marks are pieces of the picture at 28 pt; the chosen cell is clearly blue with its value in pen; a sentence of two
  clauses breaks at the clause; no dotted mark by his foot on the scene Home.

## Decisions

Chosen here because the plan does not say.

- **The sample's headline is a `String`, every other text a catalogue key.** The page has to measure the headline and break it at its clause, which it
  cannot do with a key.
- **The sample page never plays the cold-launch opening, and the real page can be told not to** (`playsOpening: false`), so that lane D's 0.6 s fade from
  the sample to the person's own Home is the only movement.
- **The dissolve lays the new day over the old one**, which stays whole until it is covered. Two half-clear pictures would show the paper between them, a
  dark flash in the dark appearance.
- **A line that asks for something** ("Add your birthday and sex in Health") is drawn as a pen link with its chevron, so that it reads as tappable.
- **The choices use `AnyLayout`** (equal columns, or one column at the accessibility sizes), not `RowOrColumnLayout`: that one gives each piece its own
  width, and three choices of unequal width do not look like the key row's cells. It still keeps one set of views.
- **The page plays the choices' selection tick itself**, on every tap, also on the day already chosen (the words change then too).

## Checks

| Commit | Command | Result |
|---|---|---|
| the seam | `build-upper.sh`, `build-ui.sh`, `typecheck.sh app debug` | 0 errors, 0 warnings |
| the seam | `python3 tools/strings.py check` | clean |
| `ApproximateClock` | `swift test` on VitalsCore with `ApproximateClockTests` alone, in a package of its own | 7 tests passed |

## For the Mac round and the phone

Nothing yet.
