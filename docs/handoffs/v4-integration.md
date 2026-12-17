# Three Ages v4 in the app and the widget (hand-over, 16 December 2026)

> Written on 16 December 2026 (Seattle) on `claude/v4-integration`, cut from the work branch `claude/sleepy-meitner-fcf9up` at
> `8f60e44a`. A hand-over branch like `claude/drawn-frames-handover` of 28 November 2026 ([drawn-ages.md](drawn-ages.md)):
> everything installed and checked as far as Linux allows, for one Mac round and a merge that belong to the session that
> owns the drawn Home, the widget and the test builds. Phase 1 (the drawings) is `508870cc`; Phase 2 (the transitions on the
> scene Home) follows it, below.

**Why.** Roger set Three Ages v4 as the character baseline on 14 December 2026 ("v4是对的，final那个已经过时了"). On 15
December 2026, about 16:00 Seattle, after the round-2 videos (`docs/specs/ui-mocks/v4-motion-2026-12-15/` on
`claude/v4-motion`), he was asked "这一版能交给主线放进 App 吗？" and answered "可以，放进去吧" (yes, put it in). His standing
rules for this animation are in [working-with-roger.md](../working-with-roger.md) (10 to 15 December 2026): videos approved
before code; v4, the older man at 96 %, seat A; still rests with a blink, no breathing loop; transitions with intention,
never a cut or a fade.

## Phase 1: the drawings, through the existing pipelines (no Swift change outside the tests)

### What changed

- **The sources** (`tools/widget-bake/drawn-ages/`, its [NOTES.md](../../tools/widget-bake/drawn-ages/NOTES.md), "Three Ages
  v4"): the grown-up's walk and run and the older man's walk (`old-walk-v4b`, the head step mended) replace their November
  packs; the stand and seat of both are now **rests**, one still picture each with its blink (`ages.json`'s new `rests`). The
  child's run is unchanged. The seven November folders are gone from the tree (in git history and on `claude/drawn-frames-r9`).
- **The grown-up's two blinks were mended** (`drawn-ages/blink_mend.py`): as delivered, each blink frame also changed the
  colour of about 5,600 semi-transparent outline pixels (up to 60 levels premultiplied), which would have flickered the whole
  outline at every blink. Now only the eye's opaque pixels differ from the rest. The older man's blinks were already clean.
- **The app's drawn Home** (`App/DrawnHome/`, `tools/drawn-home/pack.py`): 20 clips, 13.13 MB (16 clips, 14.2 MB before).
  - `middle.walk`, `middle.run`, `old.walk` at 15 fps as before (every second drawn frame).
  - `middle.stand`, `middle.seat`, `old.stand`, `old.seat`: one frame each.
  - `middle.standBlink`, `middle.seatBlink`, `old.standBlink`, `old.seatBlink`: every second drawn frame and always the
    last, so each ends on its rest (5, 5, 4 and 4 frames, 0.27 to 0.33 s).
  - The rests and blinks are **lossless WebP**. Lossy, each frame carries its own noise: a blink frame decoded a level or two
    off the rest over the whole body (hundreds of pixels more than 8 levels off), so the still figure would shimmer at every
    blink. Lossless, every pixel but the eye's decodes identically (`test_pack.py`'s `RestTests` check it on the decoded
    files).
  - A blink meets the ground as its rest does: the same size, origin and ground (`seatBlink` turns with the slope as `seat`).
- **The moves** (`tools/drawn-moves/moves.json`): four drawn moves, `middle.blink`, `middle.seatBlink`, `old.blink`,
  `old.seatBlink`. Every idle composition of the grown-up and the older man (standing, standing tired, recovering, seated,
  seated tired) now names its blink, beside the planned moves, which keep their names and stay planned.
  - A blink move first holds the rest 0.4 s (its `hold` on frame 0). A move dissolves in from the rest over 0.3 s
    (`SceneFramePlayhead.dissolve`); without the lead-in the closed lid would be half transparent. With it the dissolve ends
    between two identical pictures, and the blink itself plays at full strength.
  - `every` is 2.2 to 5.2 s in those ten compositions, so a lid falls every 2.9 to 5.9 s, irregularly (Roger's 3 to 6 s);
    `cooldown` 1 to 2 s is below it. Tune `every` again when a second move of theirs is drawn.
  - **Recovering** is included although the brief named standing and seated: recovering on foot rests on the stand, and
    without a drawn move it would play the still stand frozen. A blink fits any state (the table's rule: only moves the
    body's state explains; a blink says nothing about it). The tired forms are included for the same reason.
- **The widget** (`Widget/DrawnFigure/`, `tools/widget-bake/drawn-cycles/cycles.json`): **415 fonts, 20,131,664 bytes**
  against the 25,000,000-byte budget (487 fonts, 24,580,376 bytes before; 4.87 MB now free).
  - Packs `middle.walk` (1.09 MB), `middle.run` (1.38 MB) and `old.walk` (1.75 MB) are the v4 frames; `child.run` unchanged.
  - The stand and seat are **cycles**, no longer 2 s relay loops: `middle.stand` (30 s), `middle.seat` (60 s),
    `old.stand` (20 s), `old.seat` (60 s), each composed from its fine composition. The rest is on hold lanes and the blink
    on relay lanes, 54 to 93 KB each. They are named after the packs they replace, so `DrawnFigurePlays` finds them for every
    state that played those packs (standing, standing tired and recovering on foot; seated and seated tired): it looks for a
    cycle before a pack under one name, and no pack of those names exists any more. No WidgetCore change.
  - At 10 fps a blink is three frames and the closed lid shows for one or two. The lead-in hold is too short for hold lanes
    and is not played, as the bake's rule says.
- **Tests changed** (Swift, tests only): `SceneFrameReelsTests.repositoryTable` (20 clips; the rests one frame, each blink
  with its rest's size, origin and ground), `SceneFrameGroundTests.repositoryGrounds` (20 clips; `seatBlink` turns),
  `SceneMovesTests.repositoryCells` (the grown-up and the older man rest and blink in every idle state; twelve blinks in a
  row each led in by the rest and 2.9 to 6.0 s apart). Python: `test_pack.py` (`RestTests`).
- **Versions:** none moved. Data only, as for the scarf of 2 December 2026: no engine, SceneRendering or stored-data version
  changes; replay numbers do not move. CHANGELOG says "Changed outputs: None".

### Checked on Linux (16 December 2026)

- `python3 tools/drawn-home/pack.py check`: 20 clips, 13.13 MB, clean. `test_pack.py`: 26 tests OK. The moves' tests: 5 OK.
  `blink_mend.py check rest-*`: only the eye changes, all four.
- The widget's bake, with `bake.sh`'s header command (with `--cycles`): every check of every pack and cycle passes, the second
  bake byte-identical (`compare: 415 fonts and the table, 0 differ`), installed and `installed: 0 differ`; the bake's tests
  after the install: 98, 6 skipped, OK.
- `tools/linux-check/run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"`: 457 tests in 74 suites passed
  (the bundled packs and cycles, the repository's table, grounds and cells among them), the Python suites and the slow
  type-check guard clean. It needs the pinned Pillow 12.3.0 and numpy 2.5.3 first on PATH (`build_figure_parts --check`
  differs under Pillow 13).
- `tools/linux-check/app-typecheck/run-all.sh`: status 0. The app and the widget in all four configurations, the package's
  tests and the SIL pass 0 errors and 0 warnings; the UI tests only the six known Linux-only errors the script allows
  (`NSPredicate(format:)`, `CVarArg`, `executionTimeAllowance`); no slow type-check.

### What only the Mac and the phone can check

- **The Mac round** (CLAUDE.md, "Build and validation"; the full close-out with UI tests and the slow suite, on this branch):
  the app and widget build with zero warnings, the release harness (Release carries none of `App/DrawnHome` or the fonts;
  Internal and Beta register all 415 fonts), the UI tests' frozen figure (`-DVFigureAt`) on the new frames, and the Mac-only
  suites (`DrawnFigureAgesSceneTests`, `DrawnFigurePrototypeSceneTests`, `BuildVariantGuardTests`).
- **The widget simulator check** (`tools/widget-sim-check.sh`, widget-animation.md, "Checks") on a grown-up's and an older
  man's standing day, if the round can set one; otherwise by eye on the phone.
- **On the phone (Beta)** — what a tester sees:
  - The grown-up and the older man look like the v4 sheet: the lemon trench coat, the yellow vest and the round glasses. The
    older man is a little shorter than the grown-up.
  - Standing or seated, each holds one still picture and blinks every 3 to 6 s, irregularly; nothing else moves. Tired and
    recovering look the same, for now.
  - The older man sits on the ground with the cane lying straight in front of his feet.
  - Walking and running use the new loops. The older man walks when he runs, as before.
  - On a slope, the rests and blinks stand as before (one picture, so the blink cannot shift the feet), and the walks lean
    into the slope.
  - The widget: standing or seated, the figure blinks every few seconds; walking and running as on Home.
  - **Since Phase 2** (below), a change of posture plays its drawn transition; before it, it dissolved over 0.3 s.
- **Memory:** a decoded rest is one frame, so the idle grown-up and older man hold less in memory than the loops did. Xcode's
  gauge with the scene Home open is the measure.

### Conflicts to expect

`claude/relaxed-curie-o7ykir` (the cleanup lane from the same `8f60e44a`) rewrites `docs/progress.md` (the two weeks' entries
move to `docs/history/`), edits `CHANGELOG.md`, `docs/working-with-roger.md`, `docs/handoffs/drawn-ages.md`,
`docs/handoffs/widget-animation.md`, `Widget/DrawnFigure/PROVENANCE.md` (one path), `tools/widget-bake/drawn-ages/NOTES.md`
(the bake command, lines 54–66) and the docstring of `tools/drawn-home/pack.py`. Each overlap is in text: keep both sides,
with this branch's entries on top. No code or data file of this branch is touched by that lane.

## The grown-up's seat redone (16 December 2026, evening)

Roger, about 17:10 Seattle: "大人放进去老人重做" (put the grown-up in, redo the older man). The grown-up's seat, its blink, his
sit and his rise now come from `claude/v4-motion` at `31d082b` (`round2/ground/middle/`):
- **The belly** is the flat one he chose (平), a google/nano-banana edit composited on the belly only.
- **The shoes** are warped down onto the ground his coat's hem rests on, with no generation. Before, they hovered 12 px.

The packing rules hold: every second frame and the last; the rest and blink lossless; the joins decode exactly. The blink
differed from the rest only at the eye as delivered. **The older man's seat, blink, sit and rise are unchanged here**; his
redone ones replace them in a later step.

**The ground, with the app's own code** (`SceneFrameGround.stand` on the decoded frames; level ground, −6°, 11° and 18°):
- In the seat, all five blink frames, the sit's last nine frames and the rise's first six, the hem and the shoes both lie on
  the line within 0.5 px. Nothing hovers, and the drop, snap and turn undo none of it.
- In the rise's frames 6 and 7 (drawn 12 and 14), as he starts to push up, his feet are 3 px over the line, on every slope
  alike. That is in the drawing; the snap leaves them because they join the coat's ground part.

**Sizes:** the drawn Home 28 clips, 29.35 MB; the widget 415 fonts, 20,131,712 bytes (the `middle.seat` cycle rebaked).

On the phone: the seated grown-up, his belly flatter and his shoes on the ground with his coat, on every slope.

## Phase 2: transitions on the scene Home (16 December 2026)

Roger, 15 December 2026, of a figure that stopped dead and flashed into a seat: "完全没有衔接动作，也没有灵性，这就非常不好".
So on the scene Home a change of posture now plays the drawn transition once, where one is drawn.

### What changed

- **The sources** (`tools/widget-bake/drawn-ages/trans-<age>-<action>/`, `ages.json`'s new `transitions`): the eight round-2
  transitions, `middle.stop`, `middle.start`, `middle.sit`, `middle.rise`, and the older man's four. Each entry names the
  clip it starts on and the clip it ends on (`startsOn`, `endsOn`).
  - Only the frames the app plays are kept: every second drawn frame and the last, 86.8 MB of the 171.5 MB delivered,
    copied unchanged. `build.json` is whole, with a `keptFrames` record, and keeps every list as delivered:
    `roadPxPerFrameList` per drawn frame, for a scrolling scene later.
  - The rest stay on `claude/v4-motion`.
- **The app's drawn Home** (`tools/drawn-home/pack.py`): 28 clips, **29.35 MB** (13.13 MB before).
  - The transitions are at 15 fps. Every first and last frame is the picture it joins: a rest pixel for pixel, or the
    walk's frame 0, all checked on the decoded files.
  - A frame that is a rest is encoded lossless (`losslessFrames`), so the cut onto the lossless rest decodes the same
    picture.
  - **Ground:** a sit and a rise are held poses dropped onto the line frame by frame; round 2 already snapped them, so the
    drop moves them by under a pixel. A stop and a start are not dropped, like the walk.
  - **Lean on a slope:** a stop and a start lean like the walk at their walking end and are plumb where he stands, eased
    smoothly between (at most 0.05 of the lean a frame). Where the ease starts and ends comes from where the road speed
    falls under a tenth of the walking pace. The road speed itself dips at every step, so it doesn't drive the lean.
- **SceneRendering 3.37.0.** `SceneFrameTransitions` is the table of paths. `SceneFrameChanges` plans when they play: pure,
  seeded, tested. `SceneFigureFrames.shot` asks it and takes a new `travels` flag, which `WatercolorFigureLayer` sets from
  the focus walk. The playhead cuts into and out of a transition (`SceneFramePlayhead.Reel.cuts`) and reports when a run on
  screen ends (`busyUntil`). Release is unchanged: the drawn Home is not in it.
- **The paths:**
  - walking to standing: stop;
  - standing to walking: start;
  - standing to seated: sit;
  - seated to standing: rise;
  - walking to seated: stop, then sit;
  - seated to walking: rise, then start.
  They hold between the grown-up's and between the older man's walk, stand and seat. The tired and recovering states share
  those clips, so a change between them plays nothing. None plays for the child, for the grown-up's run, or across ages: the
  0.3 s dissolve stays there. The older man runs on his walk, so his run stops and starts like his walk.

### The rules for when a change plays, settled here

- **The posture last shown is remembered** (`shown`, in memory per picture). A change plays once. After it, the new posture
  is the one remembered, so a later glance shows it as it is and never replays it.
- **A change seen at the start of a glance** (the picture back after 10 s or more away, `SceneIdleGlances.newGlance`): the
  old posture shows first. The transition starts after a pause of 0.6 to 1.4 s, drawn per change and moment
  (mulberry32, seeded like the idle timeline), then the new posture settles.
- **A change during a glance** plays at once, except that it does not cut into the idle move on screen: it waits for the
  blink to end.
- **A stop starts on the walk's frame 0.** The walk loop follows the clock, so the stop waits up to one walk cycle (1 s for
  the grown-up, 3 s for the older man) while he goes on walking.
- **A start is timed to end where the walk's frame 0 is due**, and leaves out its own last frame (the walk's frame 0), which
  the walk then shows. Until the first transition starts, the old clip holds.
- **A change asked while a path plays** waits for it to end, then plans from where it ended.
- **While a focus walk moves the figure along the road**, no stop or start plays: the clip changes as before. A stop plays
  once the travel is over, in place. A focus walk that starts travelling while a change holds or plays **ends it** (fixed on
  16 December after the coordinating session's review of `ea41663a`): the clip asked for settles at once and nothing of the
  change plays later. Before the fix, the older man could sit about 3 s, then rise for 6.4 s, while the focus walk carried
  him along the road.
- **Joins:** a transition cuts in (its first frame is the picture it leaves) and cuts out once it has played to its end (its
  last frame is the picture it joins), on level ground. One left part-way (the focus walk above) dissolves out over 0.3 s, as
  any undrawn change. On a slope the joins keep the 0.3 s dissolve: there a sit's standing end is sheared and the seat it
  joins is turned, so the two stand differently.
- **After a cold launch** nothing is remembered: the first picture shows the day's posture as it is.

### Choices taken without asking (as the coordinating session asked: keep today's Home behaviour, write it down)

1. **In place, no scrolling road** (the coordinating session's answer of 16 December): Home's walk plays in place over a
   still picture, so stop and start do too. The brief's "the ground follows the feet" assumed a scrolling road, which Home
   doesn't have; it doesn't apply here. The feet slide during stop and start just as they do in the walk, easing from the
   walk's pace to none.
2. **The older man's rise** also carries road travel (58 px, for the last part of his push-up). In place, his feet move
   that much while he straightens: the same treatment as stop and start.
3. **Only the played frames are kept** in the repository (86.8 MB instead of 171.5 MB). Packing at 30 fps would need the
   others from `claude/v4-motion`.
4. **Slopes dissolve at the joins** instead of cutting (above): a cut there would jump by the difference between the two
   bends.
5. **The memory is per picture and in memory only**: no stored "last posture" across launches. That would be a stored-data
   change, outside this integration.
6. **The run** (the grown-up's) has no transition: a change to or from it dissolves, as today.

### Checked on Linux (16 December 2026)

- `python3 tools/drawn-home/pack.py check`: 28 clips, 29.35 MB, clean; `test_pack.py`: 28 tests OK (`TransitionTests`: every
  join decodes as the picture it joins, a rest exactly; the leans eased).
- `tools/linux-check/run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"`: 466 tests in 75 suites passed,
  `SceneFrameTransitionsTests` among them (8 tests: the paths, a change during a glance and at a glance's start, the start's
  join, the queue, no transition while travelling, another request, the playhead's cuts, the repository's paths), the Python
  suites and the slow type-check guard clean. After the travel fix: `run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"` 467 tests in 75 suites passed (9 transition tests,
  the new one for travel starting while a change holds or plays), the Python suites and the type-check guard clean;
  `app-typecheck/run-all.sh` status 0, the UI tests' six known Linux-only errors only.
- `tools/linux-check/app-typecheck/run-all.sh`: status 0 (again after the travel fix); SceneRendering with full bodies and the app and the widget in all four
  configurations 0 errors and 0 warnings; the UI tests only the six known Linux-only errors; no slow type-check.
- The widget's bake tests (98, 6 skipped, OK): the new `transitions` key leaves the widget's table as it was.
- `tools/check.sh`: all passed (Python 3.9 not installed here).

### What only the Mac and the phone can check

- The Mac round on this branch: SceneRendering's SwiftUI side (`SceneFigureFrames`, `WatercolorFigureLayer`) builds with zero
  warnings, the UI tests' frozen figure is unchanged (`-DVFigureAt` never plans a change), and the release harness.
- On the phone (Beta), with a day whose posture changes, the grown-up's or the older man's:
  - walking to standing: he walks on for up to a second (the older man up to three), slows over his last steps and stops,
    with no flash;
  - standing to seated: a lowering and a settle;
  - back up: a push up;
  - setting off: a lean into the first step, and the walk goes on without a hitch;
  - watch the older man's feet as he straightens at the end of his rise (the 58 px of choice 2): if they visibly slide, say
    so.
- Leave Home for more than 10 s while the posture changes, and come back: the old pose shows for about a second, then the
  change plays once. Come back again and it doesn't replay.
- On a slope the joins dissolve briefly. And memory: a transition decodes up to 116 frames as it plays, kept within the 24 MB
  budget.
