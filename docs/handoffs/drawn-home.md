# The drawn figure on the scene Home (handoff, 1 December 2026)

Decision: [D-UI-23](../specs/ui-design-decisions.md) (Roger, 1 December 2026: the figure in the app moves from the drawn frames,
not the rig; the widget plays a reduced version of the same animation). Before it: [D-UI-21](../specs/ui-design-decisions.md)
(AI-made frames allowed for the figure's animation), the widget's drawn packs ([widget-animation.md](widget-animation.md)).

**Since 16 December 2026 (Three Ages v4, [v4-integration.md](v4-integration.md)):** the grown-up's and the older man's walks
and run are the v4 loops, and their stand and seat are still pictures (one frame each, packed lossless) that blink: the blink
is each idle composition's one drawn move (`middle.blink`, `middle.seatBlink`, `old.blink`, `old.seatBlink`), led in by the
rest held 0.4 s, a lid every 2.9 to 5.9 s. What this page says below of their loops and of "no drawn move yet" predates it.
And a change of their posture plays its drawn transition (stop, start, sit, rise; SceneRendering 3.37.0, `SceneFrameTransitions`,
`SceneFrameChanges`; v4-integration.md, "Phase 2"): where this page says a change of clip dissolves, that holds only where no
transition is drawn (the child, the run, across ages) and at a transition's joins on a slope.

## What it does

On the scene Home (the Home of every build a person gets, the App Store build's too since 28 December 2026, D-UI-34) the figure is drawn from
drawn frames, moving and still. No bone of the rig is drawn there. The classic Home (DEBUG alone), the onboarding example, the Notebook's heads and the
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
  | walking | walk | `child.walk` → walkStopStretch (the other way round until 25 December 2026) |
  | walking, tired | tiredWalk → walk | `child.tiredWalk` → walk |
  | running | run → walk | `child.run` → walk |
  | running, tired | tiredRun → run → walk | `child.tiredRun` → run → walk |
  | recovering on foot | recover → tell → stand | `child.knees` → stand |

  Names not drawn yet (`tell`, `tiredSeat`, `recover`, `tiredWalk`, `tiredRun`, `old.run`) play by themselves once their frames
  are packed. An age with no clip for a state plays the child's. An idle state whose composition has a drawn move rests on its
  composition's rest clip instead and plays its moves ("The idle moves" below): today the child standing (`child.stand`, with
  his stretch), standing tired (`child.stand`, with his yawn) and seated tired (`child.seat`, with his seated yawn).
- **When.** Every clip loops and is read at the clock's own time, the walks and runs at 30 drawings a second (since 25 December
  2026; 15 before), the rest at 15 (the child's two sequences at 10), on the scene's clock (`SceneAnimationClock`: 30 fps at most, 15 under Low Power Mode or heat, paused under a sheet, in the
  background and out of sight). A change of clip dissolves over 0.3 s; after a gap over a second (the app was away) it cuts
  (`SceneFramePlayhead`).
- **Where.** Each frame's origin pixel (the ground point under the standing hip) lands on the figure's ground point at u, at
  the reference's scale (`FigurePlacement.scene`), lit by the picture's light, inked and faded as a drawn still
  (`SceneDrawnFigureView`). The pool of ground shadow under it is the rig's still's. A drawing stands on level ground: on a
  steep hill one foot sinks a little and the other floats.
- **Still.** Reduce Motion and critical heat draw the clip's first frame; the UI tests' `-DVFigureAt <t>` draws the frame at t
  and the clock holds it. An idle state with drawn moves (below) draws its rest clip's frame, never a move.
- **Fallback.** No table in the bundle, a missing file or a frame that does not decode: the rig draws the figure, and the
  console says why in a line starting `[drawn-home]`.

## The idle moves (2 December 2026, evening)

Roger, 2 December 2026: the standing figure sometimes stops moving; it should change every few seconds so it looks alive, and
not be forced into it, but composed from packs of moves that can be reused ("我希望你不是硬把它弄成灵活，而是把那些动作的组件包去把它
组合起来，因为我要可持续发展、可利用复用"). It replaces the idle minute of 2 December 2026 (a rest most of each minute, an action
from second 50), which acted once a minute and only for the tired seated child.

- **One table** (`tools/drawn-moves/moves.json`; how to add a pack: `tools/drawn-moves/README.md`). `moves`: the packs, each a
  run of one drawn clip's frames that starts and ends at its age's rest (`frames`, both ends played; `times` through; a `hold`
  frame held a little longer, drawn per play; a `cooldown` before it plays again, drawn per play). `idles`: for each age and
  idle state (`<age>.<state>`: seated, seatedTired, standing, standingTired, recovering) the clip it rests on and the moves it
  draws by weight, with the waits. `planned`: names composed but not drawn yet, skipped until they are. The waits and weights
  follow the rig's packs (`FigurePacks`, Roger's action pruning of 14 November 2026): standing, the first move 1–3 s into a
  glance, the next 3–8 s after one ends (tired 4–9 s, the older man a second calmer); seated 2–5 s, then 5–12 s (tired 6–12 s).
- **Into the app.** `pack.py pack` and `pack.py moves` (the moves alone, no frame encoded again) write it into the frames'
  table as `moves`; `pack.py check` and `test_pack.py` refuse a move whose clip or frames the table lacks, a hold outside its
  frames, a composed name neither drawn nor planned or of another age, and a table whose `moves` differ from the file. The app
  reads it (`SceneMoves`, `SceneFrameTable.idleCell(_:age:)`): a composition plays where its rest and at least one move are
  drawn; otherwise the state's own clip plays as before (`SceneFrameReels`).
- **A glance** (`SceneIdleGlances`): starts when an idle state's composition first plays, when another takes over (the state or
  the age changed), and when the picture comes back after 10 s or more away (the idle research of 17 November 2026); a shorter
  absence goes on.
- **The moves** (`SceneIdleTimeline`, pure and seeded from the glance's start and composition): the first move within `first`,
  the next `every` after one ends; each drawn by weight among the moves ready, never the one just played while another is
  ready, never the move the glance before opened with; a move waits for its own cooldown, so a composition with one drawn move
  plays it at that pace and not every few seconds (one move every few seconds reads as a tic). Each move plays from its first
  frame (`SceneFramePlayhead.Reel.run`), dissolves in from the rest and back into it over 0.3 s like any change of clip, and
  holds its last frame while it dissolves out. Its first frames are decoded half a second before it starts.
- **Today** (the drawings there are; no new drawing): the child standing stretches (`child.stretch`, frames 44–74 of sequence
  A, 3.1 s plus a hold of up to 0.6 s with his arms up, again after 10–20 s); standing tired he yawns (`child.yawn`, frames 0–41
  of sequence B, 4.2 s plus up to 0.5 s, again after 8–16 s); seated tired he yawns on his seat (`child.seatYawn`, the seated
  yawn's loop twice, 2 s, again after 10–20 s). Both sequences' ends match his stand loop's first frame to a pixel or two, so
  the dissolves join like drawings; the seated yawn is a held yawn, dissolved in and out from the seat as before. The fine
  seated child, the recovering child, the grown-up and the older man have no drawn move yet: they play their loops as before.
- **What the next packs give.** Each age's composition already names its moves (`planned`): the child's `shiftWeight`,
  `deepBreath`, `bounceToes`, `wipeSweat`, `seatDeepBreath`, `seatDoze`; the grown-up's `shoulderRoll`, `handOnBack`, `yawn`,
  `kneesOnce`, …; the older man's `caneRest`, …. A pack drawn and added to `moves` plays by itself in every composition that
  names it; with three or four drawn moves a cell moves every few seconds.
- **The widget** composes its idle cycles from the same table since 3 December 2026 ([widget-animation.md](widget-animation.md),
  "Hold lanes: a period that rests and acts"; tools/drawn-moves/README.md, "The widget"): the bake draws the moves as
  `SceneIdleTimeline` does from a glance at second 0 and repeats them every 20, 30 or 60 s. Today only the tired seated child
  plays one (his seated yawn twice every 30 s); the standing child keeps sequences A and B.
- SceneRendering 3.33.0.

**What to look at on the phone:** the child standing on a fine day (a young body age, a standing hold): within 1–3 s of opening
Home he stretches, arms over his head, and again every 15–25 s or so, each time held a little differently at the top. Tired, he
yawns instead. Seated tired, he yawns on his seat within 2–5 s, then every 15–25 s. Leave Home for 10 s and come back: he moves
again within a few seconds. The fine seated child, the grown-up and the older man: as before.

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

**The lean** (6 December 2026, SceneRendering 3.35.0; Roger chose A after the 18° sheet and the child's walk on 18°: "a看着可以";
[the proposal](../reviews/2026-12-05-slope-lean-proposal.md)): on a slope the walks and runs lean into the road from the ground
point, 0.3° a degree of slope, forward uphill and the same share back downhill: 3.3° on Care's 11°, 5.4° on Recover's 18°, 1.8°
back on Go's −6°. It is part of step 1, before the low body is sheared: a horizontal shear by each pixel's height over the
drawn ground's row, so nothing moves up or down (the feet, the stick's tip and a run's flight keep their heights, and the drop
and the snap find them as before) and nothing bends (the older man's stick stays one straight stick; the arms, the scarf and
the coat lean with the body). Stands, seats, crouches and yawns stand plumb. The child's walk-stop-stretch takes the lean frame
by frame (the table's `lean.weights`, the packer's `PLUMB`): plumb from his last step to his first, frames 43 to 76, which hold
the stretch his standing idle plays (44 to 74), easing out over 37 to 43 and back in over 76 to 81, where the ink below his hip
stops and starts changing; `pack.py check` refuses a move that would play a leaning frame. A leaned frame takes about half as
long again to stand (once per frame and slope, as it is decoded). The widget's figure stays upright.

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

The stood frame is the one kept (decoded and stood once a frame and slope). The drawn widget cannot bend its timer fonts in
parts: from 2 December 2026 its ground lay level under the figure, which hid the small widget's slope, and since 4 December 2026
the whole figure is bent to the slope and the line runs straight under it (from edge to edge of every picture since 25 December
2026, D-UI-26; since 28 December his face stays straight there, as here: D-UI-33; [widget-animation.md](widget-animation.md), "The
landing").

Checked: the prototype (Python, the same steps) over every frame of the 16 clips on the four slopes, after the outside review;
the Swift by `SceneFrameGroundTests` (blocks for feet, a seat, a hand, a chin and a body, on 18°, 11° and −6°, the chin and the
faint edge after the review; since 6 December the lean's weights, and the repository's table: the walks and runs lean, every
move plays plumb frames) and the packer's tests (`tools/drawn-home/tests`). What only the phone shows: how the bend and the
lean look in motion.

## Files

| What | Where |
|---|---|
| The packer and its tests | `tools/drawn-home/pack.py`, `tools/drawn-home/tests/test_pack.py` (run by `tools/linux-check/python-tests.sh`) |
| The ground each drawing covers | `tools/drawn-home/road.py`, `tests/test_road.py`; each walking clip's `road` in the table |
| The packed frames | `App/DrawnHome/drawn-home.json` and one `drawn-home-<clip>.frames` a clip (the frames' WebP bytes one after another) |
| The table's reader, the choice, the playhead | `Sources/SceneRendering/SceneFrameReels.swift` (pure; its tests run on Linux) |
| The idle moves | `tools/drawn-moves/moves.json` (the table, its README), `Sources/SceneRendering/SceneMoves.swift` (its reader, a composition resolved), `SceneIdleTimeline.swift` (the glances and the moves; pure, `SceneMovesTests` run on Linux) |
| The ground on a slope | `Sources/SceneRendering/SceneFrameGround.swift` (pure; `SceneFrameGroundTests` run on Linux), each clip's `ground` in the table |
| Decoding and the shots | `Sources/SceneRendering/SceneFigureFrames.swift` (ImageIO; each frame stood on the figure's slope as it is decoded; kept up to 64 MB since 25 December 2026, when walks and runs went to 30 drawings a second, so the longest loop stays decoded whole on the steepest slope; the next two decoded ahead). What plays, and how far the road has gone under him, is each picture's own (`SceneFigurePlayer`) |
| Drawing | `WatercolorFigureLayer` (`framesClock`, `framesFigure`) |
| The scene Home sets it | `App/Home/Scene/DrawnHome.swift`, `SceneHomePicture` (`.environment(\.sceneFigureFrames, …)`) |
| Build variants | `project.yml` (`- path: App/DrawnHome`, resources, in every configuration), `tools/check-release-harness.sh` (check 4), `BuildVariantGuardTests.homePicturesAreInEveryBuild` |

## The packer

```sh
python3 tools/drawn-home/pack.py pack     # writes App/DrawnHome/ from the widget bake's sources
python3 tools/drawn-home/pack.py check    # reads it back against the sources
python3 tools/drawn-home/pack.py road --footprints FOLDER   # measures only the roads again, and draws the footprints
```

It reads the same sources as the widget's bake: `tools/widget-bake/drawn-ages/` (ages.json, the eight age packs, 30 fps),
`drawn-frames/` (loops.json, the child's six loops, 30 fps) and `drawn-sequences/` (sequences.json, the child's two sequences
retimed to 10 fps). The walks and runs keep every drawing (30 fps), a loop its source holds twice once; any other 30 fps clip
plays every second frame at 15 fps. Each clip's frames are cropped to the box round all its
frames' ink (one size and one origin a clip) and encoded as lossy WebP at quality 90 with lossless alpha: 16 clips, 14.2 MB
(the eight packs alone 7.3 MB; 37.9 MB as PNG). `check` requires the alpha exactly and the colour within 3 levels on average
where the frame is opaque. Pillow (with WebP) and numpy; the system python3 here has Pillow 13.0.0 and libwebp 1.6.0, written
into the table.

**The road** (25 December 2026, for the coast he walks along: [coast-scene.md](coast-scene.md)). Every clip that walks says how far
the ground passes under him from each frame to the next, in its own pixels (`road`; 0 where he stands). `road.py` measures it from
the packed frames: the shoes on the ground are found again a few drawings later, and the road is what explains their moves. Its
picture of footprints (time downward, place on the road across) shows at a glance whether a shoe holds: an upright band. Measured on
25 December 2026, points on a 402 x 874 Home, the farthest a flat shoe lies from its place: the child's walk 0.04, the grown-up's
0.03, the older man's 0.5; `check` refuses more than 1 in a walk. The runs 0.7, but for the child's run where its loop closes (2.7)
and one step (1.5), where the drawn shoe itself jumps; the stops and starts 1.3, but for one drawing of the older man's stop in which
his shoes change places (3.3). The older man's cane is set down a little early: its tip slides 5 pt in his walk.

## Adding a clip

1. Put its frames where the widget's bake reads them and add its line: an age pack to `drawn-ages/ages.json` (key
   `<age>.<action>`, the actions above), a child's loop to `drawn-frames/loops.json` and the packer's `CHILD_LOOPS`.
2. `python3 tools/drawn-home/pack.py pack` and `check`; commit `App/DrawnHome/` with it. A clip that walks needs a line in the
   packer's `GAITS`; look at its footprints.
3. If its name is not in `SceneFrameReels`' lists, add it where it should play; `SceneFrameReelsTests.everyStatePlays` says
   what each state plays with the repository's table.
4. The widget's bake is separate (`tools/widget-bake/bake.sh`), with its own font cap (about 0.42 MB left on 3 December 2026).
   A move of the moves table joins the widget's cycles that compose it at that bake (tools/drawn-moves/README.md, "The widget").
5. The words keep off the figure by height (`FigureReach`, 17 December 2026). A clip that rises higher than its age's other
   clips fails `FigureReachTests.drawnFrames`, which reads the packed table: write the value it prints into
   `FigureReach.drawnUp`, with a SceneRendering version note. Until then the scene Home's words could come down onto the new
   drawing at a large text size.

## Limits and open points

- No drawn in-between from one action to another (sit down, stand up, walk to run): a dissolve stands in.
- One loop a state, 1 to 3 seconds long: the rig played a new gesture every 3 to 8 seconds. Since 2 December 2026 the idle
  states compose their moves from the moves table ("The idle moves" above); only three moves of the child's are drawn yet. The
  next drawn clips (Roger's plan page of 1 December 2026, item 2): small gestures for each age (the table's `planned`), the
  grown-up's and the older man's tired and recovering clips, the sit-down and stand-up, the older man's run.
- No book: reading draws the seat.
- The space the words keep off the figure (`FigureReach`) holds the drawn frames in height only (SceneRendering 3.38.0, 17
  December 2026): its sides and its foot are still the rig's, which nothing reads for the words (the text column reads the
  zones' top, the Notebook's handle their foot). Measured on 17 December 2026 with the app's own `SceneFrameGround.stand` on
  every frame of the 28 clips, on the four slopes (a one-off program, not in the repository; points on a 402 x 874 pt
  screen):
  - **The top.** No stood frame rises over its row. The walks, the stops, the starts, the runs and the stretch keep their
    packed top exactly. A stand, a sit or a rise is moved by its drop, 0.8 px at most over it (a quarter of a point). A seat
    turns with the road, up to 4.5 px higher on Go's downhill, far under its row.
  - **The foot.** On level ground and on Go's downhill every frame lies inside the rig's rows. On an uphill a seat turns
    with the road, and its far end on the line lies lower than the row's foot: the seated child's hand behind him 4 pt under
    it on Care's 11° and 12 pt on Recover's 18°. On Recover's also, by less: the grown-up's sit and rise (1.8 pt), his seat
    (0.3 pt), the child's walk (0.4 pt) and the first step of his stretch clip (1.8 pt). The older man's nowhere. Not
    changed: it shows only where the figure sits at the road's low end, and since 26 December 2026 (D-UI-30) nothing stands
    near his feet there: the grabber and the quick note's mark stand on one line 28 pt over the home indicator
    (`SceneNotebookHandle`).
  - A frame a dissolve is still fading out of is not held either (the child sitting down out of a stretch, the grown-up
    out of a run).
- The child's November drawings are flat-washed; his run and the older bodies are textured.
- Size: the frames were about 14 MB then and are 29.6 MB since the walks and runs went to 30 drawings a second; every build carries them (D-UI-34).
- Rights: the illustrator's consent was settled on 5 December 2026 (owner to-do 3); the drawn figure reaches the App Store
  build when Roger clears it.

## What to look at on the phone

- The dissolve at a change of clip (from the walk to a seat, and back).
- The ground on all four slopes (a Go, Steady, Care and Recover morning): the planted foot, the seat, the child's hand behind
  him and the older man's stick on the line; no foot in the hill. And whether the bent legs look natural in motion.
- Whether a short loop repeating reads as alive or as stuck.
- Memory: decoded frames are 0.3 to 1.5 MB each, kept up to 64 MB (Xcode's memory gauge, with the scene Home open).
