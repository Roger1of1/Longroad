# Drawn figure: the day's age in the drawn-figure widget, as packs

The hand-over's one document for the main-line session. 28 November 2026, Seattle. Branch `claude/drawn-frames-handover`.

## For the main-line session

Read this section first. It is enough to merge, check and show the work. The sections after it are the detail.

### What the branch is

`claude/drawn-frames-handover` was cut from the work branch `claude/sleepy-meitner-fcf9up` at `17a546eb` and merged with
`claude/drawn-frames-next`'s notes (`fb61a942`). Two lanes then worked on it, and the reviewer merged both:

- **Lane A, the bake** (`claude/drawn-frames-handover-bake`, merged in `32845ab6`):
  - `3b18e93f` chore(generation): the ages lane's tools, notes and ledger, brought by path from `claude/drawn-frames-gen`;
  - `120e9c24` the final loops' frames (the grown-up's, the older man's stand and seat, the child's run);
  - `081731aa` the manifest `tools/widget-bake/drawn-ages/ages.json`;
  - `06ae52a4` `drawn_bake.py bake --ages` with every check;
  - `6064c7ef` the packs installed: fonts, the table's `ages`, both `Info-Prototype.plist`s.
  Its note: `tools/widget-bake/drawn-ages/NOTES.md`.
- **Lane B, the Swift side** (`claude/drawn-frames-handover-swift`, merged in `60bac6ff`):
  - `b51f359f` the widget plays the day's age as packs (WidgetCore's `DrawnFigureAges.swift`, `DrawnFigurePlays.swift`);
  - `f81c49c4` the beta Settings row "Widget clip (beta)".
  Its note is the rest of this file, from "Roger's requirement" on.
- **The close-out** on this branch: `6bb8aca1` (the bundled-packs test checks the table against the manifest; comments say
  seven packs, not eight), and `2a5ba956` (this document, docs/progress.md, CHANGELOG.md, docs/handoffs/widget-animation.md,
  the action-packs matrix). The reviewer then merged `claude/drawn-frames-next`'s latest notes (`4ed531cd`).
- **The work branch merged in** (28 November 2026): `cbcb5ad8` merges `claude/sleepy-meitner-fcf9up` at `977ad308` (its start
  rule, `27291de6`: a drawn widget moves within a second from its clip's own first frame, and the phone's stopwatch) into this
  branch, keeping both sides; `3a31b45c` makes the packs follow that rule; then this document's update.
- **The integration for the next Mac round** (28 November 2026): `claude/integrate-next` starts at this branch's `58a9c039`
  (and merges its later notes, `8cc66772`), merges `claude/mac-build-volume` (the T7's dead mount repaired before a Mac build)
  and adds one port: the stopwatch names a pack picked in "Widget clip (beta)" (`Event.clip`; never the day's own choice),
  broader start-clip tests, and `DrawnFigurePrototypeTests` on Linux (docs/progress.md, "One integration for the next Mac round"). It also contains
  `977ad308`, so it merges into the work branch the same way as this branch.

- **The older man's walk** (28 November 2026, evening, the outside session): the branch fast-forwarded to the work branch's
  head `85155519`, then one commit adds `old.walk` (`old-walk11-3s`), the stand and seat with the ear's hole filled
  (`old-stand3b`, `old-seat3b`), the bake (484 fonts), the bake test's shutter rule and the notes ("The older man's walk"
  below).

**How the main line merges it.** This branch contains the work branch's head `85155519`
(`git merge-base --is-ancestor 85155519 claude/drawn-frames-handover` succeeds). While the work branch is still at
`85155519`, merging this branch into it is a **fast-forward**: no conflict and nothing to untangle. If the work branch has
moved on, it is an ordinary merge of the new commits only.

What the first hand-over changed against the work branch's head of then, `977ad308` (`git diff --stat 977ad308`, without the
frames, the fonts and the ages lane's generation tools):

- the app and the widget: `App/Home/DrawnFigure.swift`, `App/Settings/SceneFocusSection.swift`, `App/Info-Prototype.plist`,
  `Widget/DrawnFigure/DrawnFigureWidget.swift`, `Widget/DrawnFigure/DrawnFigureDiagnostic.swift`,
  `Widget/DrawnFigure/Info-Prototype.plist`, `Widget/DrawnFigure/PROVENANCE.md`, `Widget/DrawnFigure/drawn-loops.json`,
  `Widget/WidgetStoreAccess.swift`, `Shared/Localizable.xcstrings`;
- WidgetCore: `Sources/WidgetCore/DrawnFigureAges.swift` (new), `DrawnFigurePlays.swift` (new), `DrawnFigureLoops.swift`,
  `DrawnFigurePrototype+Scene.swift` (a pack's state read from a scene, beside the drawing's);
- tests: `Tests/WidgetCoreTests/DrawnFigureAgesTests.swift` (new, runs on Linux too), `DrawnFigureAgesSceneTests.swift` (new,
  Mac only), `DrawnFigureStartFrameTests.swift` (one switch case for packs), `Tests/VitalsCoreTests/BuildVariantGuardTests.swift`,
  `tools/widget-bake/tests/test_widget_bake.py`;
- tools: `tools/widget-bake/drawn_bake.py`, `tools/widget-bake/bake.sh`, `tools/check-release-harness.sh`,
  `tools/linux-check/Package.swift.linux` (the packs' files in `pureWidgetCore`), `tools/widget-bake/drawn-ages/` (`ages.json`,
  `NOTES.md`, a `build.json` per loop), `tools/widget-bake/generation/` (the ages lane's tools, `NOTES.md`, `ledger.md`,
  `generations.jsonl`, and small edits to `lib/extract.py`, `lib/models.json`, `lib/workdir.py`);
- documents: `docs/progress.md`, `CHANGELOG.md`, `docs/handoffs/drawn-ages.md` (this file),
  `docs/handoffs/widget-animation.md`, `docs/plans/2026-11-24-action-packs-matrix.md`,
  `docs/reviews/2026-11-26-drawn-frames-operator.md`, `docs/working-with-roger.md`.

No engine, SceneRendering, storage or encoding changes; no version or fingerprint moves. Release builds carry none of it.

### What is installed

Eight packs, in `Widget/DrawnFigure/drawn-loops.json` under `ages`: `child.run`; `middle.walk`, `middle.stand`, `middle.seat`,
`middle.run`; `old.walk`, `old.stand`, `old.seat`. Each plays 2 s on 20 relay lanes with the shutter `LRDrawnPulse2`, except
`old.walk`: 3 s on 30 lanes with `LRDrawnPulse3`.

**The older man's walk is in** (the evening of 28 November 2026; Roger: "可以的看着"). See "The older man's walk" below.

### What to run on the Mac before anything is merged to main

Linux builds and runs WidgetCore's drawn-figure files and their pure tests (`tools/linux-check/run.sh --filter
WidgetCoreTests`: `DrawnFigureLoopsTests`, `DrawnFigureStartFrameTests`, `DrawnFigureAgesTests`, and since the integration of
28 November 2026 `DrawnFigurePrototypeTests`). It cannot build the rest of WidgetCore, the widget or the app; it type-checks them
against stub SDKs. The scene-based tests (`DrawnFigureAgesSceneTests`, and `DrawnFigurePrototypeSceneTests`, the two scene tests
that moved out of `DrawnFigurePrototypeTests`) ran on Linux only in a scratch package with a stand-in for SceneRendering
(docs/progress.md, "Drawn frames: the hand-over is built"). The Mac's run is the real one.

1. `swift test --no-parallel --filter DrawnFigure`. `DrawnFigureAgesTests.bundledPacks` must pass: the table holds exactly
   the packs that `tools/widget-bake/drawn-ages/ages.json` lists, each usable, every font file beside it, each with a first
   frame. `DrawnFigureAgesSceneTests.childUnchanged` holds the child's choice to the work branch's.
2. The close-out from CLAUDE.md, on this branch (after merging it into the work branch, on the work branch):
   `caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`.
3. `tools/widget-sim-check.sh` for the drawn widgets in the simulator (give it `LONGROAD_DERIVED_DATA`, CLAUDE.md).
4. `tools/check-release-harness.sh` on the Release, Internal and Beta builds (the close-out runs it). It must find no
   `DrawnFigureClipPreview` or `LongroadDrawnFigureClip` (nor the stopwatch's needles) in Release, and every `LRDrawn` font
   registered in Internal and Beta.
5. On the phone, with the Internal build (since 25 December 2026 the two tester's rows of this step are in it alone, not in the
   Beta): add the drawn widget on a grown-up's day (or pick a pack in "Widget clip (beta)" first) and read "Widget start times (beta)": the pack's first frame should come at once and move within a second.
   Where a pack was picked, each entry it drew says so under its line ("Picked in Settings: Grown-up · Walk", "设置里选的：大人
   · 走路"); on a day's own pack there is no such line.

### What changes for a person with the Beta build

Only the drawn-figure widget changes ("Hillside Walker" in the gallery since 18 December 2026, when it became the test
builds' one Home Screen widget; "Longroad — drawn figure (prototype)" until then). Internal and Beta only.

- **It follows the day's age.** On a grown-up's day it plays the grown-up's packs: walk, stand, seat, run. On an older man's
  day it plays his walk, his stand and his seat (running, he walks).
- **Body age turned off:** the day is the grown-up's (`SceneComposer.figureAge`), so that phone now sees the grown-up. (That is the stored opt-out, which only
  phones that set it before 25 December 2026 still have. The one switch since then, "Show body age", hides the number and leaves the figure alone, D-UI-25.)
- **The child:** a fine running child plays his new drawn run. Everything else of the child is as before.
- **The older man walking or running:** his own walk, 3 s, tired or not (he has no run and no tired walk yet).
- **The first second after adding the widget** (or after a restart into a new build): a pack starts on its own first frame,
  as the child's clips do since the work branch's change of 27 November 2026 (`DrawnFigureStartFrame`), and moves within a
  second with no visible switch. The line at the bottom says "■ first frame: moves in a moment".
- Where the widget keeps a still (the kill switch, Reduce Motion, Always-On, or a first frame that cannot be drawn), an older
  body shows the painted scene with the rig's figure at the day's age. The child keeps his drawn still.

The full mapping, state by state, is in "The plays table" below.

### How Roger looks at each pack on his phone

1. Put the "Hillside Walker" widget on the Home Screen (small or medium; in builds before 18 December 2026 it is named
   "Longroad — drawn figure (prototype)").
2. Open Longroad. Go to Settings, then "Scene & focus" ("画面与专注").
3. Tap the row "Widget clip (beta)" ("组件动作（测试版）"). Each tap shows the next pack, for example "Grown-up · Walk"
   ("大人 · 走路"), then "Old-timer · Stand" ("老人 · 站着"). With eight packs there are nine steps: "Follow the day" and the
   eight.
4. Go back to the Home Screen. Within a few seconds the widget plays that pack. No line names it while it moves: since
   2 December 2026 the widget writes its line only over a still picture, at the top edge, and then the line names the pack
   and says "picked in Settings" ("设置里选的"); over a moving picture those words are its VoiceOver label. Step 6 shows
   which pack was drawn.
5. To go back to normal, tap the row until it shows "Follow the day" ("跟着今天"). This choice does not lapse at midnight.
6. To see how fast a picked pack started: remove the widget, add it again, then open "Widget start times (beta)" ("组件启动计时
   （测试版）") in the same section. The entries it drew carry the line "Picked in Settings: Grown-up · Walk" ("设置里选的：大人 ·
   走路"), so each pack's start can be told apart.

### The bytes

- The drawn fonts: **484 fonts, 24,432,260 bytes** (about 24.43 MB; counted on this branch: `ls Widget/DrawnFigure/LRDrawn*.ttf`
  and their total size). Before the packs: 313 fonts, 14,447,312 bytes. The eight packs add 170 fonts and the 3 s shutter one;
  the older man's walk alone 31 (1,710,892 bytes), on top of the first seven's 453 fonts, 22,721,760 bytes.
- `TOTAL_FONT_BYTES_CAP` in `tools/widget-bake/drawn_bake.py` was raised **on purpose** from 16,000,000 to 25,000,000 bytes
  (27 November 2026), for Roger's request to see the whole set on the main line in a test build. The reason and the measured
  total are written beside it.
- Internal and Beta carry every drawn font **twice**: in the widget and again in the app. So about 49 MB of these fonts in a
  Beta build (about 45 MB before the older man's walk).
- **The fallback**, if the phone objects: keep only `middle.walk` in `ages.json` (delete the other entries), bake again and
  install (lane A's command in `tools/widget-bake/drawn-ages/NOTES.md`). Lane A measured it at 15,753,096 bytes in 333 fonts,
  under the old 16 MB. No Swift change is needed: the widget plays what the table holds.

### What only the phone can settle

- The widget extension's start with 484 drawn fonts registered (313 before the packs, 453 with the first seven): whether a
  pack's first frame still comes at once and moves within a second. The stopwatch's page, "Widget start times (beta)" in
  Settings, shows each start in milliseconds on the phone.
- The extension's memory with the larger font set (the simulator's reading of 24 November 2026 was with 313 fonts).
- The first 3 s shutter (`LRDrawnPulse3`, the older man's walk) on a device. No 3 s shutter has played on a phone yet.
- The older bodies' stills: the painted scene with the rig's figure is heavier than the child's drawn still.

### Before any public release

The illustrator's consent for the generated frames, the grown-up's coat's front vent included, was settled on 5 December 2026
(owner to-do 3). These packs are in Internal and Beta only until Roger clears the drawn figure for release; his request covered
test builds.

### The older man's walk

**In, since the evening of 28 November 2026.** Roger turned down four versions (27 and 28 November; `docs/progress.md` has each
verdict in his words) and took `old-walk11-3s` at about 22:22 Seattle: "可以的看着". His head up and looking ahead, the
illustrator's own head of the older man resting on the scarf, the band under the waistcoat mended. It came in as the hand-over
said it would: **one entry in `ages.json`, its frames and a bake; no Swift change**.

- 3 s on 30 lanes (`LRDrawnOldWalk0` ... `29`, 1,709,640 bytes) with the first 3 s shutter, `LRDrawnPulse3-Regular.ttf`;
  `bundledPacks` checks that it is 3 s. Tile 104 x 201 px at 3x.
- 484 fonts, 24,432,260 bytes in all, under the 25 MB cap (lane A had estimated about 24.3 MB).
- It plays by itself on an older man's walking and running days (the plays table already listed `walk` there), and the
  preview row offers it ("Old-timer · Walk", "老人 · 走路"; no new string).
- The same bake mended his stand and seat: a small hole in the matte beside the ear (a keyed-out earring) showed the sky as a
  dot. `old-stand3b` and `old-seat3b` fill it from the skin round it; nothing else in them changed
  (`tools/widget-bake/drawn-ages/NOTES.md`).
- One of the bake's tests assumed exactly three shutters at the end of the table's file list; with a pack that brings a new
  period there are four. `test_the_installed_sequences` now expects the loops', A's and B's, then each period a pack adds.

### Open questions for Roger

- **The mapping**, to confirm on the phone (the table in "The plays table" below).
- **A recovering grown-up:** stand (as built) or sit?
- **A tired running child:** keep his standing yawn (as built), or play his run?

### Known small things, left as they are

- **Two words differ between the widget's line and the Settings row** (Chinese): "站立" on the diagnostic line
  (`Widget/DrawnFigure/DrawnFigureDiagnostic.swift`) and "站着" in the row (`settings.widgetClip.stand`); "运动后缓一缓"
  and "缓一缓" for recovering. Beta and Internal only. To be made one word when Roger has seen the row.

## The Swift side (lane B's note)

28 November 2026, Seattle. Written on `claude/drawn-frames-handover-swift` (lane B of the hand-over, cut from
`claude/drawn-frames-handover`), corrected in the close-out for the seven packs lane A installed. Lane A bakes the new clips
into `Widget/DrawnFigure/drawn-loops.json` (`ages`) and documents the bake in `tools/widget-bake/drawn-ages/NOTES.md`; this
lane is the Swift side that reads and plays them. The plan and its byte budget are in docs/progress.md, "Drawn frames: the
whole set goes to the main line". Internal and Beta builds only: nothing here reaches the public Release build.

## Roger's requirement: packs, not a fixed set

Roger, 28 November 2026, about 00:12 Seattle, verbatim:

> 然后记得把动画和动作就是能分成一种组件技能包，因为之后根据不同的运动状态，可能就是需要把动作和这种年龄按小组件一样打出不同的组合，就是确保能灵活调用，然后就是不要说做了一套动作就定型了，以后都是要灵活穿插的。

What it means here: an action drawn for an age is one **pack** (`middle.walk`). The motion state picks which packs play, by one
table. More actions will be drawn and mixed in later (the action-packs matrix,
docs/plans/2026-11-24-action-packs-matrix.md, section 8: each age's tell, the tired seat, recovering). Nothing in the code
treats the packs installed (eight since the evening of 28 November 2026) as the final set.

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
- **A pack's cold start** (since the merge of the work branch's start rule, 28 November 2026): a cold timeline's first second
  draws the pack's own first frame, the frame due when its moving entry starts, as one glyph of that lane's font with no timer,
  placed exactly where the pack's clip plays (`DrawnFigureLoops.startClip(for:)` for a pack,
  `DrawnFigureArt.firstFrameMotion(_:at:)` for a pack, `DrawnFigureStartFrame`). The diagnostic line and the stopwatch say
  "first frame", as for a drawing's clip. The 3 s period changes nothing in it: "00", the text's seconds pair, is 0 mod 3.
- **Stills for the older bodies:** they have no drawn still. Wherever the still is drawn for an older age's pack (the kill
  switch, Reduce Motion, Always-On, a first frame that cannot be drawn, missing fonts), the widget draws the painted scene with
  the rig's figure at the day's age. A child's pack (his run) keeps the child's drawn still (his walking drawing), as before.
  Under the clip preview the rig in those stills is the day's age, not the picked pack's.
- **Scale:** every body was drawn at one scale on one ground line. The clip's own `pxPerUnit` and `originPx` place it, as the
  present loops are placed. Nothing is re-scaled.
- **The period:** the older man's walk is 3 s (30 lanes, shutter `LRDrawnPulse3`); every other pack plays 2 s. Everything that
  plays a clip already read the period from the clip: the lanes (`clip.lanes`, `clip.fonts`), the shutter (`clip.pulseFont`),
  the lane dates (`fps` only), the timeline's day reference (a day and a minute are whole multiples of 3 s) and the
  diagnostic's lane count. Only comments and tests assumed 2 s. `DrawnFigureSequenceLanes.loopSeconds` stays 2 for today's
  loops. The tests now play 3 s on the relay lanes too.
- **The app** plays no drawn clip: Home draws the rig's figure (`App/Home/DrawnFigure.swift` resolves the body only). So the app
  needed no change of clip choice, only the preview row.

## The plays table (`DrawnFigurePlays.table`)

Each state maps to an ordered list of actions. The first action the day's age has in the table plays; when none, today's
behaviour. `byAge` overrides one age's list for one state.

| State | Actions, first choice first | With the eight packs installed (28 November 2026, evening) |
|---|---|---|
| Seated (resting or reading, recovering or not) | `seat` | grown-up and older man: seat |
| Seated, tired | `tiredSeat`, `seat` | seat |
| Standing | `stand` | stand |
| Standing, tired | `tell`, `stand` | stand |
| Walking | `walk` | grown-up and older man: walk |
| Walking, tired | `tell`, `walk` | grown-up and older man: walk |
| Running | `run`, `walk` | grown-up and child: run; older man: walk |
| Running, tired | `run`, `walk` (child: none, he keeps his yawn) | grown-up: run; older man: walk |
| Recovering (standing, walking or running) | `recover`, `tell`, `stand` | stand |

"Tired" is the low and drained bands of the rig's figure (`SceneParameters.figureEnergyBand`), as for the child's drawings.
The child's own six drawings are in `loops` and `sequences`, not packs: he plays a pack only where his age has one (today only
his run), and his drawings everywhere else, exactly as before.

**With the eight packs this is the agreed mapping, to confirm with Roger on the phone.** All eight are installed (the older
man's walk since the evening of 28 November 2026).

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
  (the lanes exist because single timers could be late). Late or not, the pose jumps from the last frame of one action to the
  first of another: there are no transition frames between two packs.
- **What the start rule of 27 November 2026 changes here (re-checked at the merge, 28 November 2026):** nothing in the phase.
  A moving entry's lanes still count from the day's reference, and the cold start's first frame is the frame due at the moving
  entry's date (`Clip.startFrame(at:)`), not the clip's frame 0. So a cut between two packs still lands at the day-reference
  phase. The rule only covers a cold timeline's first entry: a step change would be an ordinary moving entry, with no still
  before it. What the rule adds is a standard any mix must meet: "a warm-up is a frame of what follows, never another
  picture" (docs/handoffs/widget-animation.md, "Pitfall: a warm-up must look like the first frame"). A hard cut between two
  packs is exactly such a switch, so playing steps in a row by entries would break it; the baked sequence below meets it. The
  stopwatch can now measure how late the extension makes each entry against its date (`DrawnFigureStopwatchLog`, "Drawn: moving
  · N ms after its time"), which is the measurement a timed step change would need first; when the Home Screen shows an entry
  it still does not record.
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

## The clip preview row (Internal only since 25 December 2026; Internal and Beta before)

Settings, "Scene & focus" ("画面与专注") section, under "Moving widget" (until then "Moving widget figure (beta)"): **Widget clip (beta)**
("组件动作（测试版）"). A tap steps through "Follow the day" (the default) and every pack the widget's table holds (read from the
widget extension's own `drawn-loops.json`, every age and action under `ages`), so a pack baked later appears by itself. The
value reads "Grown-up · Walk" ("大人 · 走路"); an action with no words in the catalog shows its name from the table. The choice is
stored in the App Group under `LongroadDrawnFigureClip` (the raw value, `middle.walk`), the widgets' timelines are reloaded, and
the drawn-figure prototype plays that pack whatever the day's age and state. A picked pack the table does not hold leaves the
day's own choice. The kill switch, Reduce Motion and Always-On still keep the still. The widget's diagnostic line says
"picked in Settings". The motion test ignores the choice. Unlike "Figure preview" it does not lapse at midnight.

- Code: `DrawnFigureClipPreviewSetting` and `DrawnFigureClipPreviewRow` (App/Home/DrawnFigure.swift),
  `DrawnFigureClipPreviewSwitch` (Widget/DrawnFigure/DrawnFigureWidget.swift), all under
  `#if LONGROAD_FREE && LONGROAD_MOTION_TEST`: a choice an earlier Beta stored is not read any more. The app does not
  link WidgetCore; it reads the table's `ages` keys with `JSONSerialization` and does not check that a clip is usable (the
  widget then plays the day's choice).
- Guard: `BuildVariantGuardTests.drawnFigureClipPreviewIsInternalOnly`; needles `DrawnFigureClipPreview` and
  `LongroadDrawnFigureClip` in `RELEASE_ONLY_NEEDLES` (tools/check-release-harness.sh).
- Strings: `settings.widgetClip.*` in Shared/Localizable.xcstrings: the title, the hint, "Follow the day", the three ages and the
  seven known actions (in every build's catalog, unreachable in Release, like the other beta rows).

**How Roger uses it on the phone:**

1. Put the "Hillside Walker" widget on the Home Screen (small or medium; in builds before 18 December 2026 it is named
   "Longroad — drawn figure (prototype)").
2. Open Longroad, then Settings, then "Scene & focus".
3. Tap "Widget clip (beta)" until it shows the pack to look at, for example "Old-timer · Walk".
4. Go back to the Home Screen. The widget plays that pack within a few seconds. A line names it and says "picked in
   Settings" only when the picture is still (at the top edge, since 2 December 2026); a moving pack carries no line.
5. Tap the row again for the next pack. Tap until it shows "Follow the day" to go back to the day's own choice.

## Recipes

**To add a pack** (for example the older man's tell):

1. Draw its frames and add one entry for it to the bake's manifest (`tools/widget-bake/drawn-ages/`; lane A documents this half
   in `tools/widget-bake/drawn-ages/NOTES.md`). Its action name is camelCase with no dot (`tell`, `tiredSeat`); its fonts are
   `LRDrawn<Age><Action><n>-Regular`.
2. Bake (`tools/widget-bake/bake.sh --drawn`). The table gains `ages.<age>.<action>`, and the fonts and the Info.plists follow.
3. Nothing else, if the action is already in a list of `DrawnFigurePlays.table` (`tell`, `tiredSeat`, `recover` are): it plays
   by itself, and the preview row offers it. A new name goes into the list of the state that should play it (next recipe).
4. On the Mac, `swift test --filter DrawnFigureAgesTests` (`bundledPacks` checks that the table holds exactly the packs of
   `ages.json`, each usable), then the release harness.

**To change which pack a state plays:** change that state's line in `DrawnFigurePlays.table`
(Sources/WidgetCore/DrawnFigurePlays.swift), or add a line to `byAge` for one age. Then update the test that pins the agreed
lines (`DrawnFigureAgesTests.playsTable` and, if the planned packs' mapping changes, `mapping`, which runs on the test's fixture
of the eight planned packs).

## What Linux could and could not check

Since the merge of the work branch's start rule (28 November 2026) the packs' pure files (`DrawnFigureAges.swift`,
`DrawnFigurePlays.swift`) build on Linux with the rest of WidgetCore's drawn-figure files (`pureWidgetCore` in
tools/linux-check/Package.swift.linux), and `DrawnFigureAgesTests` runs there with `tools/linux-check/run.sh --filter
WidgetCoreTests`, `bundledPacks` included, against the real table, fonts and manifest. A scene's state for a pack moved, unchanged,
to `DrawnFigurePrototype+Scene.swift` with the drawing's; its tests are `DrawnFigureAgesSceneTests` (Mac only). Since the
integration of 28 November 2026 (`claude/integrate-next`) `DrawnFigurePrototypeTests` runs on Linux too; its two scene tests
moved, unchanged, to the Mac-only `DrawnFigurePrototypeSceneTests`. Before the merge:
WidgetCore, its tests, the widget and the app built only on macOS; on Linux they were type-checked against stub SDKs
(`tools/linux-check/app-typecheck/run-all.sh`), not run. The pure WidgetCore files of this work (DrawnFigureLoops, DrawnFigureAges,
DrawnFigurePlays, DrawnFigurePrototype) and their tests (`DrawnFigureAgesTests`, `DrawnFigureLoopsTests`) were also run on Linux
in a scratch package outside the repository, with a stand-in for SceneRendering's `figureEnergyBand` (band by eye brightness);
that run is a preview, not the Mac's. The build-variant guard (VitalsCoreTests) runs on Linux. The close-out ran the same
scratch package again on the merged branch, with the real table and fonts (docs/progress.md, "Drawn frames: the hand-over is
built").

## What the main-line session runs on the Mac

1. After merging this branch: `swift test --no-parallel --filter "DrawnFigure"` first (the new tests and the bundled table with
   its packs: `DrawnFigureAgesTests.bundledPacks` compares the table with `tools/widget-bake/drawn-ages/ages.json`, eight
   packs since the evening of 28 November 2026), then the close-out:
   `caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow` on the merged branch.
2. `tools/widget-sim-check.sh` for the drawn widgets in the simulator, then a look with the clip preview at each pack.
3. `tools/check-release-harness.sh` on the Release, Internal and Beta builds (the close-out runs it).

## Risks only the phone can settle

- The widget extension's start with 484 drawn fonts registered (313 before the packs; 453 with the first seven):
  whether a pack's first frame still comes at once and moves within a second (the stopwatch's page shows it).
- The extension's memory with the larger font set.
- The first 3 s shutter (`LRDrawnPulse3`, the older man's walk) on a device: the 2 s, 6 s and 10 s shutters have
  played; 3 s has not.
- The older bodies' stills: the painted scene with the rig's figure is heavier than the child's drawn still (now drawn at a
  cold start only where a pack's first frame cannot be drawn).

## State

- **Done (commit 1):** packs with open action names, lenient table reading, the plays table with fallback chains, play steps
  (modelled), fallback to today's behaviour, the widget's wiring and diagnostic line, the widget's reading of the clip
  preview's App Group key, tests (`Tests/WidgetCoreTests/DrawnFigureAgesTests.swift`).
- **Done (commit 2):** the app's preview row listing the table's packs, its strings, the release-harness needles and the guard
  test. Linux checks on this state: `tools/linux-check/app-typecheck/run-all.sh` status 0 (only the known UITests gaps);
  `tools/linux-check/run.sh --filter BuildVariantGuardTests` 15 of 15 passed; `tools/strings.py check` clean;
  `tools/check-release-harness.sh` checked for syntax only (it needs the Mac's builds); the pure WidgetCore tests 28 of 28
  passed in the scratch package.
- **The work branch's start rule merged in (28 November 2026):** `cbcb5ad8` (the merge, both sides kept), `3a31b45c` (the packs
  start on their own first frame; a pack's scene state beside the drawing's; the packs' pure files and tests on Linux).
- **Merged (28 November 2026):** both lanes, into `claude/drawn-frames-handover`. Close-out `6bb8aca1`: `bundledPacks`
  compares the table with the manifest (it had required the eight planned packs, which failed with seven installed);
  `DrawnFigurePack.firstBake` left WidgetCore for a test fixture; comments say seven packs.
- **The integration (28 November 2026):** `claude/integrate-next` ("What the branch is" above): this branch, the T7's
  fix, and the port of the stopwatch's picked pack, the broader start-clip tests and `DrawnFigurePrototypeTests` on Linux.
- **The older man's walk (28 November 2026, evening):** in, with one manifest entry and a bake, no Swift change; his stand
  and seat mended at the ear ("The older man's walk" above).
- **In progress:** nothing.
- **Next:** the Mac runs above, on the work branch once it has merged this branch; Roger looks on the phone and confirms the
  mapping.
