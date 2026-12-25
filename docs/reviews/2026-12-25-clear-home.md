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

- **Done:** nothing yet but this note.
- **Next, in order:** the seam for lane D; `ApproximateClock` for lanes D, E and F; the answers' pure type and its strings; the key row; the hit targets;
  the response in the picture; UI tests; the walking rule from lane E when it arrives on the integration branch.
- **Open:** nothing yet.

## Decisions

None yet.

## Checks

None yet.

## For the Mac round and the phone

Nothing yet.
