# Three Ages v4 in the app and the widget (hand-over for the main line, 17 December 2026)

> Written on `claude/v4-integration` between 16 and 17 December 2026 (Seattle), cut from the work branch
> `claude/sleepy-meitner-fcf9up` at `8f60e44a`. A hand-over branch like `claude/drawn-frames-handover` of 28 November 2026
> ([drawn-ages.md](drawn-ages.md)): everything installed and checked as far as Linux allows, for one Mac round and a merge that
> belong to the session that owns the drawn Home, the widget and the test builds. This page is the one summary of the branch,
> as Roger asked on 16 December 2026, about 19:20 Seattle: "做好了打包成新推送，结合所有新内容给我一个最新版本" (when it is
> done, package it as a new push with all the new content: one latest version). The dated entries in
> [progress.md](../progress.md) keep the story step by step.

## Why, and what Roger decided

- **14 December 2026:** Three Ages v4 is the character baseline ("v4是对的，final那个已经过时了"). The older man is 96 % of the
  grown-up's height, and his seat is A, with the cane on the ground.
- **15 December 2026, about 16:00 Seattle:** after the round-2 videos (`docs/specs/ui-mocks/v4-motion-2026-12-15/` on
  `claude/v4-motion`), asked "这一版能交给主线放进 App 吗？", he answered "可以，放进去吧" (yes, put it in). His rules for
  this animation:
  - rests are still pictures with a blink, no breathing loop;
  - a change of pose moves with intention, never a cut or a fade between poses.
- **16 December 2026:**
  - The grown-up's belly flattened (平, after "肚子太夸张").
  - Both seats put on the ground ("现在坐着都出现了悬空问题").
  - "大人放进去老人重做" (put the grown-up in, redo the older man).
  - About 19:15, the older man's redone seat approved ("现在坐着是改好了做的可以") with a quicker rhythm, since done.
- His standing rules, among them "在正式融入代码之前，记得把视频给我过一下目，等我批准再说" (videos before code, 10 December), are in
  [working-with-roger.md](../working-with-roger.md).

## What the branch carries

| Commit | What |
| --- | --- |
| `508870cc` | The v4 drawings; the still rests that blink (no Swift change) |
| `c5ab85b`, `ea41663a` | Roger's 10 December words quoted; the transitions in place on the scene Home (SceneRendering 3.37.0) |
| `4cf0365` | The travel fix |
| `dad396d` | The grown-up's flat belly and feet on the ground |
| this commit | The older man's redone seat with the quicker sit and rise; this summary |

### 1. The v4 drawings, and still rests that blink

- **The sources.** All of them are in `tools/widget-bake/drawn-ages/`: its `ages.json` and
  [NOTES.md](../../tools/widget-bake/drawn-ages/NOTES.md), "Three Ages v4". Each source records its branch, commit and path on
  `claude/v4-motion`.
  - The packs (`ages`): the grown-up's walk and run, and the older man's walk (`old-walk-v4b`, the head step mended). The
    child's run is unchanged.
  - The rests (`rests`): the grown-up's and the older man's stand and seat, one still picture each with its blink.
  - The transitions (`transitions`): see 2 below.
  - The November packs of both ages are gone from the tree. They remain in git history and on `claude/drawn-frames-r9`.
- **The blinks change only the eye.** `blink_mend.py check rest-*` proves it for all four.
  - The grown-up's first blinks also changed about 5,600 semi-transparent outline pixels; they were mended (Phase 1). His
    seat's new blink was clean as delivered.
  - The older man's redone seat moved his body 49 px. Its blink record (`eyeBox`) predates the move, so the check applies the
    recorded `seat2.bodyShiftPx`.
- **The moves** (`tools/drawn-moves/moves.json`): `middle.blink`, `middle.seatBlink`, `old.blink` and `old.seatBlink`, in
  every idle composition of both ages: standing, standing tired, recovering, seated and seated tired. The planned moves keep
  their names.
  - Each blink first holds the rest 0.4 s, so the move's 0.3 s dissolve in ends between identical pictures.
  - A lid falls every 2.9 to 5.9 s, irregularly (`every` 2.2 to 5.2 s; tune it again when a second move of theirs is drawn).
  - **Recovering** is included: without a drawn move the still stand would freeze.
- **The widget.** Its packs are the v4 walks and run. The stand and seat are **cycles** named `stand` and `seat` (rest on
  hold lanes, blink on relay lanes), not 2 s loops. `DrawnFigurePlays` finds them for every state that played those packs,
  with no WidgetCore change. The widget keeps its cuts.

### 2. Transitions of posture on the scene Home, in place (SceneRendering 3.37.0)

- **The paths.** For the grown-up and the older man:
  - walking to standing: stop;
  - standing to walking: start;
  - standing to seated: sit;
  - seated to standing: rise;
  - walking to seated: stop, then sit;
  - seated to walking: rise, then start.

  There are none for the child, the grown-up's run, or across ages; those still dissolve over 0.3 s. The older man runs on
  his walk, so his run stops and starts like his walk.
- **The code.** `SceneFrameTransitions` holds the paths and `SceneFrameChanges` decides when they play; both are pure,
  seeded and tested. `SceneFigureFrames.shot` asks them, with a `travels` flag set by `WatercolorFigureLayer`. The playhead
  cuts at the joins (`Reel.cuts`) and reports when a run on screen ends (`busyUntil`).
- **When a change plays:**
  - A change plays once, and the new posture is then remembered in memory per picture, so a later glance never replays it.
  - A change seen at a glance's start (back after 10 s or more away) shows the old pose first, then plays after a seeded
    0.6 to 1.4 s pause.
  - A change during a glance waits only for the blink on screen.
  - A stop starts on the walk's frame 0, so he walks on for up to 1 s (the older man up to 3 s).
  - A start is timed to end where the walk's frame 0 is due, and leaves out its own last frame, which the walk shows.
  - A change asked while one plays waits for it.
  - After a cold launch the day's posture shows as it is.
- **Joins.** On level ground they cut: into a transition, and out of it once it has played to its end. On a slope they keep
  the 0.3 s dissolve, because the sheared standing end and the turned seat stand differently there.
- **The frames.** Each transition's first and last frames are the pictures it joins, pixel for pixel: a rest, or the walk's
  frame 0. A frame that is a rest is encoded lossless, so the cut decodes the same picture.
- **Ground and lean.** A sit and a rise are dropped onto the line like held poses. A stop and a start lean like the walk at
  their walking end and are plumb where he stands, eased between.
- **Withdrawn on 25 December 2026 (D-UI-27): the road now moves back under his steps.** As built on 16 December: **in place, no
  scrolling road** (the coordinating session's answer of that day): Home's walk plays in place over a still
  picture, and so do the transitions. The feet slide in stop and start as they do in the walk, easing to none. Each
  transition's `build.json` keeps its road per frame where one was delivered, for a scrolling scene later.

### 3. The travel fix

A focus walk that starts moving the figure along the road while a change is waiting or playing ends it. The posture asked
for settles at once, and the playhead dissolves out of a transition left part-way. While the figure travels, no stop or
start plays; a stop plays once the travel is over.

### 4. The grown-up's seat: flat belly, feet on the ground

His seat, blink, sit and rise come from `round2/ground/middle/` at `31d082b`.
- **The belly** is a google/nano-banana edit composited on the belly only ($0.39 for all the belly edits).
- **The shoes** are warped down onto the ground his coat's hem rests on, with no generation; before, they hovered 12 px.

### 5. The older man's seat, redone with a quicker sit and rise

His seat, blink, sit and rise come from `round2/old-seat2/` at `085b8c5`.
- **The seat** is made from the painting, with nothing generated: his body moved down 49 px onto the line, and his own cane
  laid flat on it in front of his feet.
- **The sit and rise** are Veo 3.1 Fast first-and-last-frame takes, retimed to 5.4 s and 5.3 s (they were 7.7 s and 6.4 s).
  The effort plays at real time and the still parts are shortened. Their ends are the rests exactly.
- **Cost:** $3.278 for the redo.
- **No road travel any more:** the redone rise carries no road per frame, so the 58 px his old rise travelled at the end is
  gone.

## Sizes (17 December 2026)

- **The scene Home's frames** (`App/DrawnHome/`): 28 clips, **27.87 MB** (16 clips and 14.2 MB at `8f60e44a`). Internal and
  Beta only; Release carries none of it.
- **The widget's fonts:** 415 fonts, **20,129,856 bytes** of the 25,000,000-byte budget (487 fonts and 24,580,376 bytes at
  `8f60e44a`).
- **The transitions' sources:** only the frames the app plays, 78.9 MB of PNG, copied unchanged.
- **Versions:** SceneRendering 3.37.0 (3.36.0 at `8f60e44a`). No engine, stored-data or replay number moves. Release draws
  as in 3.36.0.

## Checked on Linux (17 December 2026, on this commit)

- `pack.py check`: 28 clips, clean. `test_pack.py`: 28 tests OK; the joins decode as the pictures they join, rests exactly.
- `blink_mend.py check rest-*`: only the eye changes, all four. The moves' tests: OK.
- **The widget's bake:** every check of every pack and cycle passes, the second bake is byte-identical (415 fonts, 0 differ),
  it is installed (0 differ), and its 98 tests pass.
- `tools/linux-check/run.sh --filter "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"`, with the pinned Pillow 12.3.0
  and numpy 2.5.3 first on PATH: 467 tests in 75 suites passed, among them the 9 transition tests and the repository's table, grounds and cells; the
  Python suites and the slow type-check guard clean.
- `tools/linux-check/app-typecheck/run-all.sh`: status 0. SceneRendering, with full bodies, and the app and the widget in all four configurations have 0
  errors and 0 warnings; the UI tests show only the six known Linux-only errors the script allows; no slow type-check.
- **The ground, through the app's own `SceneFrameGround.stand`** on the decoded frames, on level ground, −6°, 11° and 18°:
  - **The grown-up:** in the seat, every blink frame, the sit's settled frames and the rise's first six, the hem and the
    shoes both lie on the line within 0.5 px. As he starts to push up (rise frames 6–7), the drawing lifts his feet 3 px.
  - **The older man:** in every frame of the seat, the blink, the sit and the rise, nothing is more than half a pixel under
    the line (0.54 px once, sit frame 31 on −6°). His hand reaches only the ground while he lays the cane down and picks it
    up. The seat, the shoes and the lying cane form one ground part on the line. Its crook end reaches 1 px under his origin
    row, so the drop lifts the picture 1 px: in the app his seat is then 1 px and the cane's shaft about 3 px over the line,
    under a point on the phone.

## What the Mac round must check

The full close-out on `claude/v4-integration` (CLAUDE.md, "Build and validation", with the UI tests and the slow suite):
- the app and widget build with zero warnings, SceneRendering's SwiftUI side (`SceneFigureFrames`, `WatercolorFigureLayer`)
  among them;
- the release harness: Release carries none of `App/DrawnHome` or the drawn fonts, and Internal and Beta register all 415;
- the UI tests' frozen figure (`-DVFigureAt` plans no change);
- the Mac-only suites (`DrawnFigureAgesSceneTests`, `DrawnFigurePrototypeSceneTests`, `BuildVariantGuardTests`);
- then the widget simulator check (`tools/widget-sim-check.sh`), on a grown-up's and an older man's standing or seated day
  if the round can set one.

**Done on 17 December 2026, but for the simulator check.** After the merge into `claude/sleepy-meitner-fcf9up`, the full
round ran there on `9d93520a` (results `c49c4b0d`) and was green: 5,552 package tests in 848 suites with the slow ones, 0
warnings in the four configurations, the release harness clean (none of the drawn Home or the drawn fonts in Release; the
415 fonts and the 28 frame files in Internal and Beta), 119 UI tests run with 0 failures, the three Mac-only suites in the
package's run. Its pictures show v4's older man and grown-up walking on the scene Home, and the grown-up seated on Care's
hill; the older man's seat is in no stop of the tour. The whole record: [progress.md](../progress.md), the entry of that
midday. The simulator check is still owed; it cannot set an age or a posture, so it films the child.

## The phone checklist (Beta)

- **The look:** the grown-up and the older man look like the v4 sheet (the lemon trench coat, the yellow vest, the round
  glasses). The older man is a little shorter.
- **Rests:** standing or seated, each holds one still picture and blinks every 3 to 6 s, irregularly. Nothing else moves,
  tired and recovering included, and nothing shimmers or flickers at a blink.
- **The grown-up seated:** the flatter belly, and his shoes on the ground with his coat's hem, on every slope.
- **The older man seated:** on the ground, his cane lying flat in front of his feet, nothing under the ground.
- **A day whose posture changes:**
  - walking to standing: he walks on briefly, slows over his last steps and stops, with no flash;
  - sitting down: a lowering and a settle. For the older man it is quicker now, and he lays his cane down at the ground;
  - getting up: a push up, his cane picked up from the ground. Watch his feet as he straightens: if they visibly slide, say
    so;
  - setting off: a lean into the first step, and the walk goes on without a hitch.
- **Glances:** leave Home for more than 10 s while the posture changes, then come back. The old pose shows for about a
  second, then the change plays once; it doesn't replay on the next glance.
- **Focus walk:** start one just as a change plays. The change stops and the walk shows at once; nothing slides while he
  travels.
- **Slopes:** the joins dissolve briefly, and the walks, stops and starts lean into the slope.
- **The widget:** standing or seated, the figure blinks every few seconds; walking and running use the v4 loops.
- **Memory:** in Xcode's gauge with the scene Home open, the frames stay within the 64 MB they are kept to (24 MB until 25 December 2026). A transition
  decodes up to 81 frames as it plays.

## Choices made without Roger (each to confirm or change)

1. **No scrolling road** on Home: the stops and starts play in place, like the walk. *Not confirmed: on 25 December 2026
   Roger asked for the moving coast, which the videos he approved on 15 December had shown (D-UI-27).*
2. **Slopes dissolve at the joins** instead of cutting.
3. **The last posture is kept in memory only**, not stored across launches.
4. **The grown-up's run** has no transition.
5. **Only the played frames** of the transitions are kept in the repository.
6. **Blinks in the tired and recovering states** too, so no rest freezes.

## Open for Roger

- **google/nano-banana** made several keys and the belly edit. The rights section of
  [PROVENANCE.md](../../Widget/DrawnFigure/PROVENANCE.md) has a row for that service since 25 December 2026. Closed on 28
  December 2026: the two pages named there were read, and nothing in them speaks against the pictures in the app.

## Conflicts to expect

`claude/relaxed-curie-o7ykir` (the cleanup lane from the same `8f60e44a`) touches only text this branch also edits:
- `docs/progress.md` (its two weeks' entries move to `docs/history/`);
- `CHANGELOG.md`;
- `docs/working-with-roger.md`;
- `docs/handoffs/drawn-ages.md` and `docs/handoffs/widget-animation.md`;
- `Widget/DrawnFigure/PROVENANCE.md` (one path);
- `tools/widget-bake/drawn-ages/NOTES.md` (the bake command);
- the docstring of `tools/drawn-home/pack.py`;
- `docs/architecture.md`'s SceneRendering row.

Keep both sides, with this branch's entries on top. No code or data file of this branch is touched by that lane.
