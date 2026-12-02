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

## Files

| What | Where |
|---|---|
| The packer and its tests | `tools/drawn-home/pack.py`, `tools/drawn-home/tests/test_pack.py` (run by `tools/linux-check/python-tests.sh`) |
| The packed frames | `App/DrawnHome/drawn-home.json` and one `drawn-home-<clip>.frames` a clip (the frames' WebP bytes one after another) |
| The table's reader, the choice, the playhead | `Sources/SceneRendering/SceneFrameReels.swift` (pure; its tests run on Linux) |
| The idle minute | `Sources/SceneRendering/SceneIdleSchedule.swift` (pure; its tests are `SceneFrameReelsTests`') |
| Decoding and the shots | `Sources/SceneRendering/SceneFigureFrames.swift` (ImageIO; decoded frames kept up to 24 MB, so a short loop stays decoded whole; the next two decoded ahead) |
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
- The feet on the steep tiers of the hill.
- Whether a short loop repeating reads as alive or as stuck.
- Memory: decoded frames are 0.3 to 1.5 MB each, kept up to 24 MB (Xcode's memory gauge, with the scene Home open).
