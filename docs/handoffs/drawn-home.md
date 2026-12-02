# The drawn figure on the scene Home (handoff, 1 December 2026)

Decision: [D-UI-23](../specs/ui-design-decisions.md) (Roger, 1 December 2026: the figure in the app moves from the drawn frames,
not the rig; the widget plays a reduced version of the same animation). Before it: [D-UI-21](../specs/ui-design-decisions.md)
(AI-made frames allowed for the figure's animation), the widget's drawn packs ([widget-animation.md](widget-animation.md)).

## What it does

On the scene Home (the Home of the Debug, Internal and Beta builds) the figure is drawn from drawn frames, moving and still. No
bone of the rig is drawn there. The classic Home (the App Store build), the onboarding example, the Notebook's heads and the
widgets that draw the rig are unchanged.

- **What plays.** `SceneFrameReels` (Sources/SceneRendering/SceneFrameReels.swift) turns the day's posture, energy band and
  recovery into a state (`SceneFrameState`, the widget's nine) and the day's body into an age (`SceneFrameAge`: the grown-up,
  the older man, else the child), and plays the first clip of that state's list that the frames' table holds:

  | State | Grown-up and older man (`<age>.<action>`) | Child |
  |---|---|---|
  | seated (resting, reading) | seat | `child.seat` |
  | seated, tired | tiredSeat → seat | `child.seatYawn` → seat |
  | standing | stand | `child.stand` |
  | standing, tired | tell → stand | `child.tiredYawn` → standYawn → stand |
  | walking | walk | `child.walkStopStretch` → walk |
  | walking, tired | tiredWalk → walk | `child.tiredWalk` → walk |
  | running | run → walk | `child.run` → walk |
  | running, tired | tiredRun → run → walk | `child.tiredRun` → run → walk |
  | recovering on foot | recover → tell → stand | `child.knees` → stand |

  Names not drawn yet (`tell`, `tiredSeat`, `recover`, `tiredWalk`, `tiredRun`, `old.run`) play by themselves once their frames
  are packed. An age with no clip for a state plays the child's.
- **When.** Every clip loops and is read at the clock's own time, 15 drawings a second (the child's two sequences at 10), on
  the scene's clock (`SceneAnimationClock`: 30 fps at most, 15 under Low Power Mode or heat, paused under a sheet, in the
  background and out of sight). A change of clip dissolves over 0.3 s; after a gap over a second (the app was away) it cuts
  (`SceneFramePlayhead`).
- **Where.** Each frame's origin pixel (the ground point under the standing hip) lands on the figure's ground point at u, at
  the reference's scale (`FigurePlacement.scene`), lit by the picture's light, inked and faded as a drawn still
  (`SceneDrawnFigureView`). The pool of ground shadow under it is the rig's still's. A drawing stands on level ground: on a
  steep hill one foot sinks a little and the other floats.
- **Still.** Reduce Motion and critical heat draw the clip's first frame; the UI tests' `-DVFigureAt <t>` draws the frame at t
  and the clock holds it. An idle state with a minute (below) draws its rest clip's first frame.
- **Fallback.** No table in the bundle, a missing file or a frame that does not decode: the rig draws the figure, and the
  console says why in a line starting `[drawn-home]`.

## The idle minute (2 December 2026)

Roger: "主要是现在把微静的很僵硬的动态问题改掉". Sitting or standing, the figure played a loop of a second or two for hours, which
looks stiff. The plan he agreed to: the figure rests most of each minute, and about once a minute it does something (stands up,
scratches the back of his head with the far hand, walks a few slow steps, sits back down). The drawings are being made.

- **What** (`SceneIdleSchedule`, Sources/SceneRendering/SceneIdleSchedule.swift). Each idle state at each age may have a minute
  (`SceneIdleMinute`): the clip it rests on, and its action clips in order, each played `times` through from its first frame,
  from second 50 of every minute (`actionSecond`). The rest of the minute the rest clip plays as every loop does.
- **Deterministic.** What plays is a function of the clock alone: the same minute plays the same thing on every redraw, every
  request and after the app comes back. The playhead reads an action at its own time since it began
  (`SceneFramePlayhead.advance(to:at:reading:frames:)`), so it starts on its first frame, and dissolves in and out over 0.3 s
  like any change of clip, the outgoing action on its own frames.
- **All or nothing.** A minute plays only when the frames' table holds its rest clip and every action clip; otherwise the state's
  own clip plays all minute, as before (a stand-up without its sit-down would leave the figure standing).
- **Today** (placeholders, no new drawing): the tired seated child rests on his seated loop (`child.seat`) and plays his seated
  yawn twice (`child.seatYawn`, 2 s) from second 50. He played the yawn without end before; his still is now the seat's first
  frame. The fine seated child keeps his seated loop all minute: a yawn says tired, and a fine day shows no tiredness (the review
  of 2 December 2026; Roger's rule in [working-with-roger.md](../working-with-roger.md), no action out of nowhere). His own
  minute waits for the drawn idle actions.
- **The hook for the grown-up and the older man.** Their lists in `SceneIdleSchedule.minutes` are empty, so they play their
  loops all minute. When their idle actions are packed (tools/drawn-home/pack.py), each goes into its state's minute in order,
  for example `.seated: SceneIdleMinute(rest: ["middle.seat"], actions: [.init("middle.standUp"), .init("middle.scratch"),
  .init("middle.steps"), .init("middle.sitDown")])`. The names are the packer's clip names; nothing else changes.
- **The widget** plays the same minute as a baked cycle, acting at the same second ([widget-animation.md](widget-animation.md),
  "Hold lanes"; `SceneFrameReelsTests.sameSecondAsTheWidget` holds the two to one second and one length).
- **Why second 50.** The UI tests freeze the figure at time 0 (`-DVFigureAt 0`); an action at second 0 would be in every frozen
  screenshot of a seated child.
- SceneRendering 3.30.0.

**What to look at on the phone:** a tired seated child on Home (a young body age on a tired day, resting or reading). He
breathes on his seat; about ten seconds before the clock's minute changes he dissolves into the yawn, yawns twice, and dissolves
back. The same at that second every minute. On a fine day the seated child breathes on his seat all minute and never yawns. The
grown-up and the older man: as before. The app has no row that makes a day tired; the widget's beta "Widget clip" row plays the
same minute on any day ([widget-animation.md](widget-animation.md), "Hold lanes").

## The ground (2 December 2026)

The frames are drawn on level ground; the road comes in four slopes (D-UI-24: Go −6°, Steady flat, Care 11°, Recover 18°).
Roger asked for sitting and walking to meet the ground naturally ("坐着和走路的自然的地面接触"). On the first try he saw, in a
picture of four poses, feet in the ground and a hand and a seat over nothing; an outside review then checked every frame.

Each frame is stood on the line as it is decoded (`SceneFrameGround`, SceneRendering 3.32.0), in three steps, with the numbers
of its clip's `ground` in the table (the packer's `grounds()` and the constants under `HIP_SHARE`):

1. **Bend for the slope** (none on flat ground). Standing, walking, running and crouching clips shear the low body about the
   ground point: the whole slope at the ground, none from the hip up (0.47 of the age's standing height), so both feet stand on
   the line and the body stays upright, as the rig's legs do. Seated clips turn with the slope about the ground point: the parts
   on the ground fully, the body by 0.4 of the slope (a slight lean back), so the seat, the child's hand behind him and the feet
   all lie on the line.
2. **Drop:** a held pose (a seat, a stand, a crouch) moves until its lowest ink (alpha at least a half) lies on the line. A run
   is only raised out of the ground, never dropped, so its flight stays. A walk is not moved: its body rises and falls as drawn.
   (Dropping each walk frame onto its lowest foot was tried: the child's walk lifts both feet off the line in 9 of its 15 frames,
   because the far foot is drawn up to 13 px higher, for depth, while it bears the weight, so dropping bobbed his head by 21 px
   where the drawing bobs it by 8. A limp.)
3. **Snap**, a small one: a part drawn near the ground (a run of columns with any ink within 15 px of the line) whose lowest
   strong ink is at most 6 px off the line comes onto it as one piece, faint edge and all: the seated child's hand (3 px), the
   older man's stick (4 px), the grown-up's walking foot (up to 5 px under the line). A held pose snaps every such part; a walk
   only its lowest part at least 25 columns wide (the foot bearing the weight; the older man's planted stick, thinner and often
   lower, no longer stands for it, and a lifting toe is never taken for a stick), so a swinging foot is never pulled down. A part 6 to
   10 px off moves by less and less (none from 10 px), so a drawn float crossing the catch between frames does not pop. The
   columns beside a part ease to none over 10 px; the move fades upward over 100 px from the part's floor (the line, raised by
   its gap), so nothing far over the ground moves.

**What stays as drawn, for the redraw** (Roger, 2 December 2026: "先保留，以后重画", keep them, redraw later):
- the far foot of the stands and seats, drawn 4 to 11 px higher than the near one (the painter's way of saying it is behind);
- the seated child's seat (13 px over his line) and the older man's seat (17 px: he sits over the ground, his feet on his
  stick lying on it);
- the child's far foot while it bears the weight in his walk (up to 16 px; 8 of 15 frames) and in the walk-stop-stretch (up
  to 20 px), and the older man's far foot in his walk (up to 10 px).
Pulling these onto the line by program needs 10 to 17 px and stretches a leg or a coat by a quarter or more; a walk dropped
frame by frame onto its lowest foot bobbed the child's head 21 px where the drawing bobs it 8 (a limp). They go to the
generation session with the next drawings (stand up, scratch the head, sit down): far foot on the line, seats on the ground.

**The outside review** (2 December 2026, every frame of the 16 clips on the four slopes, contact by contact; its report and
crops were in the session's scratch folder): the first snap (catches up to 18 px, its fade measured from each column's own
lowest ink) dragged the child's chin and smile down 12.6 px, an old man's coat edge 10.7 px, a thigh 15.5 px, tore the
hand on the stick and the scarf by 2 to 4 px, stretched socks by a third, left faint toe slivers in the air and glued
swinging feet to the ground. The snap above answers each: measured on every frame of every clip and slope, no ink 100 px or
more over the line changes, the largest step between neighbouring pixels is 0.84 px (was up to 15), the largest stretch 9 %
(was 34 %), no ink is more than 0.64 px under the line, and no foot but the lowest moves in a walk (one frame of the
walk-stop-stretch, where both feet land together, excepted). The reviewer's re-check confirmed each of those gone and found one
thing new: the older man's walk let his planted stick stand for his foot, so his foot hung 4 to 6 px up in 11 frames; the
widest-foot rule above puts it down (his foot over 1.5 px in 17 of 45 frames, from 35, all drawn more than 6 px up).

The stood frame is the one kept (decoded and stood once a frame and slope). The drawn widget cannot bend its timer fonts, so its
ground lies level under the figure instead (`SceneDrawnLanding`; [widget-animation.md](widget-animation.md), "The landing").

Checked: the prototype (Python, the same steps) over every frame of the 16 clips on the four slopes, after the outside review;
the Swift by `SceneFrameGroundTests` (blocks for feet, a seat, a hand, a chin and a body, on 18°, 11° and −6°, the chin and the
faint edge after the review). What only the phone shows: how the bend looks in motion.

## Files

| What | Where |
|---|---|
| The packer and its tests | `tools/drawn-home/pack.py`, `tools/drawn-home/tests/test_pack.py` (run by `tools/linux-check/python-tests.sh`) |
| The packed frames | `App/DrawnHome/drawn-home.json` and one `drawn-home-<clip>.frames` a clip (the frames' WebP bytes one after another) |
| The table's reader, the choice, the playhead | `Sources/SceneRendering/SceneFrameReels.swift` (pure; its tests run on Linux) |
| The idle minute | `Sources/SceneRendering/SceneIdleSchedule.swift` (pure; its tests are `SceneFrameReelsTests`') |
| The ground on a slope | `Sources/SceneRendering/SceneFrameGround.swift` (pure; `SceneFrameGroundTests` run on Linux), each clip's `ground` in the table |
| Decoding and the shots | `Sources/SceneRendering/SceneFigureFrames.swift` (ImageIO; each frame stood on the figure's slope as it is decoded; kept up to 24 MB, so a short loop stays decoded whole; the next two decoded ahead) |
| Drawing | `WatercolorFigureLayer` (`framesClock`, `framesFigure`) |
| The scene Home sets it | `App/Home/Scene/DrawnHome.swift`, `SceneHomePicture` (`.environment(\.sceneFigureFrames, …)`) |
| Build variants | `project.yml` (`- path: App/DrawnHome`, resources; `drawn-home*` left out of Release), `tools/check-release-harness.sh` (check 4), `BuildVariantGuardTests.drawnHomeFramesAreNotInRelease` |

## The packer

```sh
python3 tools/drawn-home/pack.py pack     # writes App/DrawnHome/ from the widget bake's sources
python3 tools/drawn-home/pack.py check    # reads it back against the sources
```

It reads the same sources as the widget's bake: `tools/widget-bake/drawn-ages/` (ages.json, the eight age packs, 30 fps),
`drawn-frames/` (loops.json, the child's six loops, 30 fps) and `drawn-sequences/` (sequences.json, the child's two sequences
retimed to 10 fps). A 30 fps clip plays every second frame at 15 fps. Each clip's frames are cropped to the box round all its
frames' ink (one size and one origin a clip) and encoded as lossy WebP at quality 90 with lossless alpha: 16 clips, 14.2 MB
(the eight packs alone 7.3 MB; 37.9 MB as PNG). `check` requires the alpha exactly and the colour within 3 levels on average
where the frame is opaque. Pillow (with WebP) and numpy; the system python3 here has Pillow 13.0.0 and libwebp 1.6.0, written
into the table.

## Adding a clip

1. Put its frames where the widget's bake reads them and add its line: an age pack to `drawn-ages/ages.json` (key
   `<age>.<action>`, the actions above), a child's loop to `drawn-frames/loops.json` and the packer's `CHILD_LOOPS`.
2. `python3 tools/drawn-home/pack.py pack` and `check`; commit `App/DrawnHome/` with it.
3. If its name is not in `SceneFrameReels`' lists, add it where it should play; `SceneFrameReelsTests.everyStatePlays` says
   what each state plays with the repository's table.
4. The widget's bake is separate (`tools/widget-bake/bake.sh`), with its own font cap (about 0.57 MB left on 1 December 2026).

## Limits and open points

- No drawn in-between from one action to another (sit down, stand up, walk to run): a dissolve stands in.
- One loop a state, 1 to 3 seconds long: the rig played a new gesture every 3 to 8 seconds. Since 2 December 2026 the idle
  states can rest and act within a minute ("The idle minute" above); only the child's tired seat has a minute yet, a
  placeholder. The next drawn clips (Roger's plan page of 1 December 2026, item 2): the grown-up's and the older man's tired and
  recovering clips, the sit-down and stand-up, the older man's run, small gestures.
- No book: reading draws the seat.
- The child's November drawings are flat-washed; his run and the older bodies are textured.
- Size: the Debug, Internal and Beta app grows by about 14 MB. Release carries none of it.
- Rights: the illustrator's written consent is owed before the drawn figure reaches the App Store build.

## What to look at on the phone

- The dissolve at a change of clip (from the walk to a seat, and back).
- The ground on all four slopes (a Go, Steady, Care and Recover morning): the planted foot, the seat, the child's hand behind
  him and the older man's stick on the line; no foot in the hill. And whether the bent legs look natural in motion.
- Whether a short loop repeating reads as alive or as stuck.
- Memory: decoded frames are 0.3 to 1.5 MB each, kept up to 24 MB (Xcode's memory gauge, with the scene Home open).
