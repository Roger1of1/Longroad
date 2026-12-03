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
  (`SceneDrawnFigureView`). The pool of ground shadow under it is the rig's still's. A drawing stands on level ground; since 3
  December 2026 each frame is bent to the slope it stands on ("The figure on sloped ground" below).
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

## The figure on sloped ground (3 December 2026)

Roger, 2 December 2026: "人在坐着和走路的时候跟地面的接触要自然一点" (when the figure sits and walks, its contact with the ground
must look natural), on the four slopes of D-UI-24 (Go a downhill at −6°, Steady flat, Care an uphill at 11°, Recover a very
steep slope at 18°). The frames are drawn on level ground. Placed with their origin on the slope, one foot sank and the other
floated, and a seat's bottom and feet did not follow the hill: on an 18° uphill the typical clip was 6.8 tile px off and the
worst 32.1 (the older man's seat; tile px are device px at 3x, and Home draws the figure about three times the tile's size).
The study of 2 December 2026 measured rotations, per-frame placement, whole-figure shears and the low-body shear on every
drawn clip and frame at −6°, 0°, 11° and 18°; this is its recommendation.

- **What.** On a slope each frame is drawn through the Metal function `standOnSlope` (`App/Home/Scene/StandOnSlope.metal`), a
  SwiftUI `distortionEffect` (`SceneStandOnSlope`) with its clip's ground (`SceneSlopeContact`, the table's `ground`):
  - the low body is sheared by tan θ times a weight w, 0 at the knee (0.30 of the body's height; the older man's cane hand,
    0.45 and linear, so the stick stays straight; a seat's ground, 0.25 of the seated height) and 1 at the soles (31.25 units up
    and below), so the soles, a seat, the cane's tip and the stick on the ground follow the slope; the head and the torso stay
    as drawn;
  - a seat's legs are sheared whole by a box from its seat to its knee (measured on the frames), so the shins do not kink, and
    the shear is anchored at the seat's contact (55 units behind the origin, where every seat is placed); the view then moves
    down so that contact, not the origin, lies on the line;
  - the child's and the grown-up's walks and runs (the child's walk with its stretch too) lean into the climb by 0.3° a degree
    of slope (5.4° at 18°, 1.8° back on the downhill), the rig's own walk value; the shear is then by tan(1.3 θ), so the feet
    stay down; the older man does not lean (his stoop carries the effort; Roger wants his head up);
  - past the slope's ends (the road's corners, where it meets its level plateaus; the figure stands about 22 pt inside the
    road's start on a 402 pt screen, its rear foot reaching past it) the soles follow the level plateau, the body still
    leaning;
  - the view is padded by the clip's measured room (`padding`), so ink that moves out of the cropped frame (the heel behind on
    an uphill, a seat's coat draping down to the lower ground) is drawn, and the padding is taken back from its layout.
- **Exactness.** Level ground (Steady) applies nothing: every frame is drawn as before, pixel for pixel. Each clip of a dissolve
  takes its own ground; the still (Reduce Motion, critical heat, a frozen UI test) the same. On a slope every contact that
  touches the ground in the drawing stays on it: worst 0.0, 0.0 and 0.2 tile px at −6°, 11° and 18° over the twelve clips the
  study measured, every frame (the study's own contact detection, 3 December 2026); the drawings' own flat-ground contact stays
  as drawn (the far foot drawn 3 to 4 tile px higher for depth, the older man's walk floating up to 4 px).
- **The parameters are measured, not listed** (`tools/widget-bake/ground_contact.py`, `app_ground`): the packer
  (`tools/drawn-home/pack.py`) measures each clip's height, its seat's knee, its room, on the frames it plays, by the rules in
  that file's table, and writes them as the clip's `ground` in `drawn-home.json` (an optional key read leniently: the version
  stays 1). A clip whose name names no body (`ground_contact.KIND_WORDS`: seat, knees, run, walk, stand, yawn, tell, stretch)
  is refused, so a new kind of clip gets its rule before it plays. `check` rebuilds every ground from the sources.
- **The check** (`tools/drawn-home/tests/test_ground_contact.py`, run by `tools/linux-check/python-tests.sh`): the function's
  twin (`stand_on_slope`, line for line) inverts its map on every painted pixel and is the identity on level ground; real
  frames warped through it keep every contact at its drawn clearance over the slope within a fraction of a tile pixel at −6°,
  11° and 18°, past the slope's ends too, where placing the origin alone leaves the study's errors; the parameters against the
  study's measured values. `SceneSlopeContactTests` (Linux) checks the arguments SceneRendering hands the function.
- **Where the function lives, and why.** In the app target, so Xcode compiles it into the app's `default.metallib`, which
  `ShaderLibrary.default` reads; `DrawnHome` hands it to the frames when the bundle has it (else the frames stand as drawn and
  the console says so in a `[drawn-home]` line). A SceneRendering resource would need SwiftPM to compile Metal for `swift test`
  on the Mac, and the Linux package to leave it out. project.yml leaves it out of Release with the frames; the release harness
  refuses a `default.metallib` in Release and requires one holding `standOnSlope` in Internal and Beta.
- **Xcode 26 ships the Metal compiler as a component of its own** ("Metal Toolchain"). `tools/mac-metal-toolchain.sh` (called
  by the round, the archive and the widget check) downloads it once when it is missing (`xcodebuild -downloadComponent
  MetalToolchain`) and otherwise stops with Roger's steps: Xcode, Settings, Components, Metal Toolchain, Get.
- SceneRendering 3.32.0.

**What the Mac round and the phone must show** (Metal and SwiftUI do not render on Linux; none of it has run on a Mac yet):
- The Mac: the four configurations build with 0 warnings (the Metal file in Debug, Internal and Beta); the release harness finds
  `default.metallib` with `standOnSlope` in Internal and Beta and none in Release; the package's tests (`swift test --filter
  "SceneSlopeContact|SceneGroundLanding|SceneFrameReels|DrawnFigure"`).
- The UI tests' screenshots of the scene Home, tier by tier (the round's `home-scene-*` shots; `-DVFigureAt 0` freezes frame 0):
  - **Steady (flat):** the figure exactly as before.
  - **Go (−6°, `home-scene-goDownhill`):** both feet of the walk on the line, the body leaning back a little (1.8°); a seat's
    feet down on the line ahead, its seat on the line behind.
  - **Care (11°) and Recover (18°, `home-scene-steepRain`, a Recover day):** no toe buried in the hill ahead, no heel hanging in the air behind; the walk leaning
    forward a little (3.3°, 5.4°); a seat with its feet raised on the hill ahead and its coat or seat down on the lower ground
    behind; the older man's cane straight, its tip on the line; his stick on the ground lying along the slope.
- The phone (Internal or Beta, the scene Home), on a Care or Recover morning if one comes, else Go:
  - the walk's feet meet the ground at every step; nothing about the head or the face changes;
  - a seat (a resting day): the grown-up's coat at 18° drapes to the lower ground behind (stretched up to about 1.5 times over
    its lowest band: the first thing to judge), the child's hand behind him reaches the lower ground, the older man's stick lies
    along the slope;
  - early in the day (the figure at the road's start), the rear foot on the level ground before the slope;
  - a change of clip (the walk to a seat) dissolves with each picture on its own ground;
  - smoothness (the distortion runs on the GPU every frame; it should cost nothing visible).

## Files

| What | Where |
|---|---|
| The packer and its tests | `tools/drawn-home/pack.py`, `tools/drawn-home/tests/test_pack.py` (run by `tools/linux-check/python-tests.sh`) |
| The packed frames | `App/DrawnHome/drawn-home.json` and one `drawn-home-<clip>.frames` a clip (the frames' WebP bytes one after another) |
| The table's reader, the choice, the playhead | `Sources/SceneRendering/SceneFrameReels.swift` (pure; its tests run on Linux) |
| The idle minute | `Sources/SceneRendering/SceneIdleSchedule.swift` (pure; its tests are `SceneFrameReelsTests`') |
| Decoding and the shots | `Sources/SceneRendering/SceneFigureFrames.swift` (ImageIO; decoded frames kept up to 24 MB, so a short loop stays decoded whole; the next two decoded ahead) |
| Drawing | `WatercolorFigureLayer` (`framesClock`, `framesFigure`) |
| On a slope (3 December 2026) | `App/Home/Scene/StandOnSlope.metal` (the Metal function), `Sources/SceneRendering/SceneStandOnSlope.swift` (the distortion), `SceneSlopeContact.swift` (each clip's ground and the function's arguments; pure, its tests run on Linux), `tools/widget-bake/ground_contact.py` (the rules and the function's twin), `tools/drawn-home/tests/test_ground_contact.py`, `tools/mac-metal-toolchain.sh` |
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
2. `python3 tools/drawn-home/pack.py pack` and `check`; commit `App/DrawnHome/` with it. The packer measures the clip's ground on
   its frames ("The figure on sloped ground" above); a clip whose action's words name no body is refused: give the word its
   body in `KIND_WORDS` (`tools/widget-bake/ground_contact.py`) and look at the clip on the slopes (a seat placed as the others,
   its contact 55 units behind its origin).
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
- The feet and the seats on the slopes ("The figure on sloped ground" above).
- Whether a short loop repeating reads as alive or as stuck.
- Memory: decoded frames are 0.3 to 1.5 MB each, kept up to 24 MB (Xcode's memory gauge, with the scene Home open).
