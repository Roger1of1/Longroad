# Drawn figure: the day's age in the drawn-figure widget, as packs (Swift side)

28 November 2026, Seattle. Branch `claude/drawn-frames-handover-swift` (lane B of the hand-over, cut from
`claude/drawn-frames-handover`). Lane A bakes the first new clips into `Widget/DrawnFigure/drawn-loops.json` (`ages`) and
documents the bake in `tools/widget-bake/drawn-ages/NOTES.md`; this lane is the Swift side that reads and plays them. The plan
and its byte budget are in docs/progress.md, "Drawn frames: the whole set goes to the main line". Internal and Beta builds
only: nothing here reaches the public Release build.

## Roger's requirement: packs, not a fixed set

Roger, 28 November 2026, about 00:12 Seattle, verbatim:

> 然后记得把动画和动作就是能分成一种组件技能包，因为之后根据不同的运动状态，可能就是需要把动作和这种年龄按小组件一样打出不同的组合，就是确保能灵活调用，然后就是不要说做了一套动作就定型了，以后都是要灵活穿插的。

What it means here: an action drawn for an age is one **pack** (`middle.walk`). The motion state picks which packs play, by one
table. More actions will be drawn and mixed in later (the action-packs matrix,
docs/plans/2026-11-24-action-packs-matrix.md, section 8: each age's tell, the tired seat, recovering). Nothing in the code
treats the first eight packs as the final set.

## What the Swift side does

- **Before:** the drawn-figure widget ("drawn figure (prototype)") never read the day's age. On a grown-up's or an older man's
  day it played the child.
- **The table** (`DrawnFigureLoops.ages`, WidgetCore): an optional top-level `ages` object, age, then action name, then a clip
  of the present shape. Read leniently, like `probes`: no `ages`, a malformed clip, an age that is not an object, or an `ages`
  that is not an object never fails the table. **Action names are open**: any name is kept and can play (a table that carries
  `"old": {"tell": …}` tomorrow plays it with no code change). Only an age `FigureAgeLevel` does not know is dropped (no day is
  drawn at it). A clip that cannot be read is left out and named in `unreadable` (`ages.middle.seat`), so the widget logs it.
- **The model** (`Sources/WidgetCore/DrawnFigureAges.swift`): `DrawnFigureAction` (an open name over `String`, with constants
  `walk`, `stand`, `seat`, `run`, and the planned `tell`, `tiredSeat`, `recover`), `DrawnFigurePack` (an age and an action; raw
  value `middle.walk`), `DrawnFigureLoops.clip(_:)` and `.packs` (every pack the table holds usable), and the decision
  `DrawnFigureMotion.Decision.playPack` with two new still reasons, `noPack` and `packFontsMissing`.
- **The choice** (`Sources/WidgetCore/DrawnFigurePlays.swift`): one table, below.
- **The widget** (`Widget/DrawnFigure/DrawnFigureWidget.swift`): the entry reads the day's age with
  `WidgetStoreAccess.figureAge(for:at:)` (taken out of `figureBody`, so the pack and the rig's body always agree, the beta
  "Figure preview" included), asks `DrawnFigurePlays` for a play first, and keeps today's code path untouched when there is
  none.
- **Fallback:** a pack missing from the table, or unusable there, moves to the next action of the state's list; when none is
  held, exactly today's behaviour. A pack the table holds but whose fonts are not registered gives the still with the reason
  on the diagnostic line (as a loop does today).
- **Stills for the older bodies:** they have no drawn still. Wherever the still is drawn for an older age's pack (the kill
  switch, Reduce Motion, Always-On, a cold timeline's first seconds, missing fonts), the widget draws the painted scene with
  the rig's figure at the day's age. A child's pack (his run) keeps the child's drawn still (his walking drawing), as before.
  Under the clip preview the rig in those stills is the day's age, not the picked pack's.
- **Scale:** every body was drawn at one scale on one ground line. The clip's own `pxPerUnit` and `originPx` place it, as the
  present loops are placed. Nothing is re-scaled.
- **The period:** the older man's walk is 3 s (30 lanes, shutter `LRDrawnPulse3`). Everything that plays a clip already read
  the period from the clip: the lanes (`clip.lanes`, `clip.fonts`), the shutter (`clip.pulseFont`), the lane dates (`fps`
  only), the timeline's day reference (a day and a minute are whole multiples of 3 s) and the diagnostic's lane count. Only
  comments and tests assumed 2 s. `DrawnFigureSequenceLanes.loopSeconds` stays 2 for today's loops. The tests now play 3 s on
  the relay lanes too.
- **The app** plays no drawn clip: Home draws the rig's figure (`App/Home/DrawnFigure.swift` resolves the body only). So the app
  needed no change of clip choice, only the preview row.

## The plays table (`DrawnFigurePlays.table`)

Each state maps to an ordered list of actions. The first action the day's age has in the table plays; when none, today's
behaviour. `byAge` overrides one age's list for one state.

| State | Actions, first choice first | With the first bake |
|---|---|---|
| Seated (resting or reading, recovering or not) | `seat` | grown-up and older man: seat |
| Seated, tired | `tiredSeat`, `seat` | seat |
| Standing | `stand` | stand |
| Standing, tired | `tell`, `stand` | stand |
| Walking | `walk` | walk |
| Walking, tired | `tell`, `walk` | walk |
| Running | `run`, `walk` | grown-up and child: run; older man: walk |
| Running, tired | `run`, `walk` (child: none, he keeps his yawn) | grown-up: run; older man: walk |
| Recovering (standing, walking or running) | `recover`, `tell`, `stand` | stand |

"Tired" is the low and drained bands of the rig's figure (`SceneParameters.figureEnergyBand`), as for the child's drawings.
The child's own six drawings are in `loops` and `sequences`, not packs: he plays a pack only where his age has one (today only
his run), and his drawings everywhere else, exactly as before.

**With the first bake this is the agreed mapping, to confirm with Roger on the phone:**

| The scene | Child | Grown-up (`middle`) | Older man (`old`) |
|---|---|---|---|
| Resting or reading | his seat drawings (unchanged) | seat | seat |
| Standing | his stand drawings (unchanged) | stand | stand |
| Walking | his walk drawings (unchanged) | walk | walk |
| Running, fine | **run** (was the walk) | run | walk (he has no run) |
| Running, tired | standing yawn (unchanged) | run | walk |
| Standing, walking or running while recovering | hands on knees (unchanged) | stand | stand |
| Tired, otherwise | his yawns (unchanged) | same as fine | same as fine |
| No age (a sketched figure, no snapshot yet) | as the child | | |

A day with body age turned off is a grown-up's day (`SceneComposer.figureAge`), so those phones now see the grown-up's packs.
Questions for Roger: should a recovering grown-up stand (as built) or sit? Should a tired child's run stay the yawn?

**One vocabulary with the rig's packs (Sources/FigureRig/FigurePacks.swift, not changed):** the drawn `walk` and `run` are the
rig's locomotion names (`FigurePostures`: "walk", "run"). The rig names its acts by the concrete clip: the drawn `tell` is the
rig's `yawn` for the child, `hand_on_back` for the grown-up and `cane_rest` for the older man; `tiredSeat` is the rig's
`seat_yawn`; `recover` is the rig's `hands_on_knees_once` (the older man's recovering is `cane_rest` and `deep_breath` there).
The drawn `stand` and `seat` match the rig's postures `standing` and `resting`/`reading`. The drawn names are roles (what the
state needs), the rig's are clips (how it is done). One vocabulary would map each drawn role to the rig clip it draws.

## Mixing packs: modelled, not played

A play is a list of steps (`DrawnFigurePlay.steps`), each a pack and how long it runs (`seconds`, nil for the whole entry).
Today every play has one step, and the widget plays only the first. Playing several steps in a row is **not** done, because it
is neither small nor safe in the timeline as it stands. The facts:

- **Where the entries are built:** `DrawnFigureTimelineProvider.getTimeline` (Widget/DrawnFigure/DrawnFigureWidget.swift) takes
  the Hillside Walker's entries, renewed by WidgetCore's `SceneWidgetTimeline.renewedForDrawnFigure` (an entry per scene
  change, one at each UTC day's start, renewal within 3 hours). The view draws one clip per entry. A step change would have to
  be a new entry at each change.
- **What a cut looks like:** every clip's lanes count from the day's reference (`DrawnFigureSequenceLanes.reference`), so a
  clip shown from time t starts at frame (t·F mod F·L), not at its first frame. A cut at a whole minute lands both loops on
  their frame 0, but only if WidgetKit swaps the entry at that instant. The code relies nowhere on entry swaps being exact
  (the lanes exist because single timers could be late), and nothing here measured how late a swap is. Late or not, the pose
  jumps from the last frame of one action to the first of another: there are no transition frames between two packs.
- **What it costs in entries:** alternating two steps every few seconds means hundreds to thousands of entries per 3-hour
  timeline, each a full view of up to 100 lanes with three timers each. Changing the pack every few minutes is a few dozen
  entries, which is plausible, but each change is still a hard cut, and an entry change once made the widget flash on
  Roger's phone (TestFlight 1970.2, "有时候打开widget会闪烁"). The reload budget counts reloads, not entries; the risk is the
  extension's memory and the system's handling of many heavy entries, which only the phone can tell.
- **What the bake would have to provide for a clean mix:** the mix baked as one sequence, the way sequence A (walk, stop,
  stretch) is played today: frames of both actions with drawn transition frames between them, at 10 fps, a period that divides
  60 and at most 100 lanes (10 s), with its own pulse font. The bake can already cut a sequence together from drawn loops
  (`assembledFromLoops`, hard cuts); a smooth one needs transition frames. Such a sequence then plays as one step with no
  timeline change. That is the path to "灵活穿插" that fits the widget as it is.

## The clip preview row (Internal and Beta only)

Settings, "Scene & focus" ("画面与专注") section, under "Moving widget figure (beta)": **Widget clip (beta)**
("组件动作（测试版）"). A tap steps through "Follow the day" (the default) and every pack the widget's table holds (read from the
widget extension's own `drawn-loops.json`, every age and action under `ages`), so a pack baked later appears by itself. The
value reads "Grown-up · Walk" ("大人 · 走路"); an action with no words in the catalog shows its name from the table. The choice is
stored in the App Group under `LongroadDrawnFigureClip` (the raw value, `middle.walk`), the widgets' timelines are reloaded, and
the drawn-figure prototype plays that pack whatever the day's age and state. A picked pack the table does not hold leaves the
day's own choice. The kill switch, Reduce Motion and Always-On still keep the still. The widget's diagnostic line says
"picked in Settings". The motion test ignores the choice. Unlike "Figure preview" it does not lapse at midnight.

- Code: `DrawnFigureClipPreviewSetting` and `DrawnFigureClipPreviewRow` (App/Home/DrawnFigure.swift),
  `DrawnFigureClipPreviewSwitch` (Widget/DrawnFigure/DrawnFigureWidget.swift), all under `#if LONGROAD_FREE`. The app does not
  link WidgetCore; it reads the table's `ages` keys with `JSONSerialization` and does not check that a clip is usable (the
  widget then plays the day's choice).
- Guard: `BuildVariantGuardTests.drawnFigureClipPreviewIsBetaOnly`; needles `DrawnFigureClipPreview` and
  `LongroadDrawnFigureClip` in `RELEASE_ONLY_NEEDLES` (tools/check-release-harness.sh).
- Strings: `settings.widgetClip.*` in Shared/Localizable.xcstrings: the title, the hint, "Follow the day", the three ages and the
  seven known actions (in every build's catalog, unreachable in Release, like the other beta rows).

**How Roger uses it on the phone:**

1. Put the "Longroad — drawn figure (prototype)" widget on the Home Screen (small or medium).
2. Open Longroad, then Settings, then "Scene & focus".
3. Tap "Widget clip (beta)" until it shows the pack to look at, for example "Old-timer · Walk".
4. Go back to the Home Screen. The widget plays that pack within a few seconds. Its bottom line names it and says
   "picked in Settings".
5. Tap the row again for the next pack. Tap until it shows "Follow the day" to go back to the day's own choice.

## Recipes

**To add a pack** (for example the older man's tell):

1. Draw its frames and add one entry for it to the bake's manifest (`tools/widget-bake/drawn-ages/`; lane A documents this half
   in `tools/widget-bake/drawn-ages/NOTES.md`). Its action name is camelCase with no dot (`tell`, `tiredSeat`); its fonts are
   `LRDrawn<Age><Action><n>-Regular`.
2. Bake (`tools/widget-bake/bake.sh --drawn`). The table gains `ages.<age>.<action>`, and the fonts and the Info.plists follow.
3. Nothing else, if the action is already in a list of `DrawnFigurePlays.table` (`tell`, `tiredSeat`, `recover` are): it plays
   by itself, and the preview row offers it. A new name goes into the list of the state that should play it (next recipe).
4. On the Mac, `swift test --filter DrawnFigureAgesTests` (`bundledPacks` checks every pack the table holds), then the
   release harness.

**To change which pack a state plays:** change that state's line in `DrawnFigurePlays.table`
(Sources/WidgetCore/DrawnFigurePlays.swift), or add a line to `byAge` for one age. Then update the test that pins the agreed
lines (`DrawnFigureAgesTests.playsTable` and, if the first bake's mapping changes, `mapping`).

## What Linux could and could not check

WidgetCore, its tests, the widget and the app build only on macOS; on Linux they are type-checked against stub SDKs
(`tools/linux-check/app-typecheck/run-all.sh`), not run. The pure WidgetCore files of this work (DrawnFigureLoops, DrawnFigureAges,
DrawnFigurePlays, DrawnFigurePrototype) and their tests (`DrawnFigureAgesTests`, `DrawnFigureLoopsTests`) were also run on Linux
in a scratch package outside the repository, with a stand-in for SceneRendering's `figureEnergyBand` (band by eye brightness);
that run is a preview, not the Mac's. The build-variant guard (VitalsCoreTests) runs on Linux.

## What the main-line session runs on the Mac

1. After merging both lanes: `swift test --no-parallel --filter "DrawnFigure"` first (the new tests and the bundled table with
   its packs: `DrawnFigureAgesTests.bundledPacks` returns early while the table has no `ages`, so check that it checks the
   eight once lane A's table is in), then the close-out:
   `caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow` on the merged branch.
2. `tools/widget-sim-check.sh` for the drawn widgets in the simulator, then a look with the clip preview at each pack.
3. `tools/check-release-harness.sh` on the Release, Internal and Beta builds (the close-out runs it).

## Risks only the phone can settle

- The widget extension's start with about 484 fonts registered (today 313): the cold start's black seconds, and whether the
  warm-up still covers them.
- The extension's memory with the larger font set.
- The first 3 s shutter (`LRDrawnPulse3`) on a device: the 2 s, 6 s and 10 s shutters have played; 3 s has not.
- The older bodies' stills: the painted scene with the rig's figure is heavier than the child's drawn still; whether a cold
  start of an older day shows black longer.

## State

- **Done (commit 1):** packs with open action names, lenient table reading, the plays table with fallback chains, play steps
  (modelled), fallback to today's behaviour, the widget's wiring and diagnostic line, the widget's reading of the clip
  preview's App Group key, tests (`Tests/WidgetCoreTests/DrawnFigureAgesTests.swift`).
- **Done (commit 2):** the app's preview row listing the table's packs, its strings, the release-harness needles and the guard
  test. Linux checks on this state: `tools/linux-check/app-typecheck/run-all.sh` status 0 (only the known UITests gaps);
  `tools/linux-check/run.sh --filter BuildVariantGuardTests` 15 of 15 passed; `tools/strings.py check` clean;
  `tools/check-release-harness.sh` checked for syntax only (it needs the Mac's builds); the pure WidgetCore tests 28 of 28
  passed in the scratch package.
- **In progress:** nothing.
- **Next:** the reviewer merges lane A's table; the Mac runs above; Roger looks on the phone and confirms the mapping.
