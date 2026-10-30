# FigureRig (`Sources/FigureRig`)

(This note lives next to its tools: a file in the target's folder would be an unhandled file to SwiftPM, a build warning.)

The walking figure's skeleton: the parts lab (`examples/character-parts-lab`, its rig in `lab/rig.js` and the walk sets in `walk-variants.json`, from `claude/walk-lab`) ported to Swift. It turns animation time and `WalkParameters` into a `FigurePose`: the illustrator's 20 parts, back to front, each as strips (a slice of the part image and an affine map), which `SceneRendering` draws. Foundation only, no clock and no randomness, so it builds and tests on Linux.

```swift
var rig = FigureRig(parameters: WalkParameters())   // the normal walk: young body, Steady, 5°, walk set C
rig.advance(to: seconds)                            // animation time; the rig integrates from its last time
let pose = rig.pose()                               // FigurePose, PSD pixels, figure space
let still = FigureRig.settledPose(phase: 0.3, parameters: WalkParameters())   // widgets, Reduce Motion
```

## Coordinates

All in the PSD's pixels.

- **Part space:** a part image's pixels, origin at its top-left. `FigurePart.artBox` is the part's box in the PSD; the bundled images may be smaller, and the renderer scales by their size over the box's.
- **Figure space:** origin at the ground point under the hip, x forward (right), y down. The ground through the origin is tilted by the slope: y = −x · tan(slope). This is the one rule for every pose source (`FigureOrigin`, 30 October 2026): the drawn pose puts its origin under the drawn hip too (`FigureOrigin.drawnMap`), so a posture change keeps the hip over the scene's ground point. Figure space travels with the hip: `distanceWalked` (horizontal px since the rig started; `WalkParameters.distancePerCycle` per cycle) is how far, for a scene that moves the figure along the ground or scrolls the ground instead of letting the feet slide.
- Inside, the rig works in the lab's own space (1 unit = 240 px, y up) so the port follows the lab line by line; `LabJoints.toFigure` converts.

## What it does

- **Parameters** (`WalkParameters`, `WalkGait`): the body (κ, σ) and spirit (head pitch, foot lift, cadence) by the app's names or the lab's row indices `body` and `spirit`; the gait as a walk set by the lab's own keys, so `walk-variants.json`'s sets decode as they are (A, the lab's version 5; B; C, Roger's choice on 28 October 2026, the default: `WalkParameters.defaultGait`, one line to change); `flex`, `arms`, `secondary`, `loopT`, the slope.
- **Skeleton** (`RigSkeleton`, from `FigureRigArt`'s landmarks): bone lengths measured on the art; the far shoulder shares the near one's point (round 3).
- **Walk** (`WalkSolver`, the lab's `solve` for walking): heel strike, flat foot, heel rise and a Hermite swing that starts with the toe-off velocity; quintic heel roll; the heel landing further forward on an upslope (`biasSlope`); hip height as a smooth minimum of the wanted height and what both feet reach, then a fast spring, which with `hipTrack` follows its moving target without lag; two-bone leg IK easing past `ikSoft`; the lean split 35/45/20 % over hip, mid-spine and neck, the head keeping 15 %; arm swing with springs, forearm and wrist follow-through, the shoulder following and the arm bowing back (drag); the scarf tail on three segments swaying with the chest's acceleration plus a flutter. Running, the cane, reading and resting are left out: each would be another solver filling `LabJoints`, and the rest stays as it is.
- **Time** (`FigureRig`): fixed 240 Hz steps, as the lab's tools; `pose()` interpolates the skeleton between the last two steps. A gap over 2 s (the app was away) moves the gait ahead and simulates only the last 2 s. A time earlier than the rig's is ignored.
- **Deformation** (`FigureSkin`, the lab's `bones`, `chains` and `skin`): rigid parts follow their bone; bending parts blend two bones near the joint (the lab's mesh) and move 80 % (`flex`) of the way onto one smooth curve through the limb's three joints (round 5).
- **Strips** (`StripLayout`): a rigid part is one strip. A bending part is cut into square tiles in part space, 128 px, split each frame into four while a tile's affine map would stray from the deformation by more than the tolerance (2 px) or could leave a seam open, down to 8 px; each tile's map is the least-squares fit at its four corners, and its source reaches 2 px past it.

## Where it differs from the lab

- **Strips, not a mesh.** The lab draws ~22-px triangles in WebGL. `FigurePose` carries axis-aligned source rects with one affine map each, and the legs are drawn at 35–45°, so straight bands across a bending knee cannot follow it (the deformation bends such a line by up to 35 px). Hence the adaptive tiles: over a settled cycle of seven walks (sets A, B and C, five bodies and spirits, 0–18°) they stay within 3.7 px of the lab's exact deformation (the lab's own mesh strays up to 5 px from it) and leave no seam open, with about 260 strips a pose (the normal walk: 190–295; `StripTests`). A larger `stripTolerance` costs fewer strips and widens the overlap with it: 3 px gives about 195, 4 px about 165.
- **Folds.** At B's and C's −60° push-off the lab's linear foot-and-toe blend turns the shoe's crease inside out, and a fully bent knee squeezes the back of the thigh: a few 8-px tiles draw mirrored or nearly flat, as the lab's own triangles do. Small at app size, but the renderer splits a folding part's layer there ("In the app", Seams); a smoother crease would be a change to the lab's skinning, not to the port.
- **Fixed steps everywhere.** The lab's page steps by the display's frame time; its tools (and this rig) step at 240 Hz.
- **Not ported:** the lab's still views (`view: widget/lock`, which bypass the springs; `settledPose` samples the settled walk instead), the rigid skinning mode, running's parameter set and the camera.

## Actions: clips over the walk (30 October 2026)

The lab's action player (`createActionPlayer` in `lab/rig.js`, the contract `examples/character-parts-lab/clips/FORMAT.md`)
ported to Swift: `FigureClip` reads a clip, `FigureActionPlayer` plays clips over the walk and stand. In the app only the stretch
at a focus session's end plays (Roger, 30 October 2026; "In the app" below).

```swift
let clips = try files.map { try FigureClip(json: Data(contentsOf: $0)) }   // clips/*.json; refuses a broken clip (FigureClipError)
var player = FigureActionPlayer(parameters: WalkParameters(), clips: clips, options: .init(seed: 1))
player.startWalking()                     // or startStanding(atX:front:)
player.play("sit_down")                   // stops on the next foot plant; sit_down → sit_idle (held) → stand_up
let events = player.advance(to: seconds)  // a clock, interpolated between steps; update(by:) is the lab's update(dt)
let pose = player.pose()                  // FigurePose in the frame's draw order; player.swaps names the attachments
player.release()                          // ends sit_idle's held loop; player.walk() walks on once the clips are done
let still = FigureActionPlayer.still(of: clips[1], at: 1.0)   // a clip at a time, no clock (widgets, Reduce Motion)
let blend = player.pose(handingOverTo: rig, weight: 0.4)      // a walk taking over: joint by joint, each about its origin
```

- **What it does** (each as FORMAT.md says): the foot-plant stop and the one-step start; two tracks (`body`, `gesture`) with
  override and additive layering, masks, crossfades, held loops, `exit.next` and the interrupt rule; IK targets for the hip,
  feet and hands in ground, root, seat, head and chest space, with pins captured where an activation starts and the stand's
  planted feet; part swaps and the draw-order arrangements (`nearArmFront`, `nearHandFront`); breathing, blinks (seeded
  mulberry32, as the lab draws them), the follow-through of what the clips move, the hair turning about the crown and the scarf.
  Events: the clips' own and `clipStart`, `clipEnd`, `loopStart`, `footPlant`, `stopped`, `walking`.
- **Pieces:** `FigureClip` (reading and checking), `ClipSampling` (keys, eases), `ClipKinematics` (channels ⇄ joints, foot
  contacts, two-bone IK), `ClipTargeting` (spaces, pins, mulberry32), `StandSolver` (the lab's standing posture, its own breath
  off), `FigureActionPlayer`, `FigureActionStill` (the lab's `evalStatic`). The walk is the same `WalkSolver` with its breathing
  off; its own output is unchanged (bitwise the same poses).
- **Space:** figure space's origin is the ground under the figure's **root** (`rootX`, PSD px from the player's origin), not
  under the hip as for the walk: while walking they coincide; standing and sitting, the feet stay put while the hip moves. The
  player's API takes and returns PSD px; clips are in lab units.
- **Skin:** the hair bends with its follow-through (the lab's `hairMesh`: `FigureSkin`'s hair bone, `StripLayout(hairBends:)`),
  so the hair is in strips too; the walk's hair stays rigid.
- **Not ported:** the editor's helpers (`effectorIn`, `toWorld`) and the old body's cane (as for the walk). Attachments (open and
  scratching hands, closed eyes) have no art yet: `swaps` names them and the renderer draws the parts' own art meanwhile.
- **Inputs:** a clip with a number that is not finite or above 10⁶, or anything FORMAT.md forbids, is refused when read; the
  player ignores a non-finite time, slope or seat, simulates at most 2 s per call (`maxCatchUp`) and never runs backwards.
- **Hand-over** (`pose(handingOverTo:weight:)`, 30 October 2026): a `FigureRig` that takes over from the walking player is
  blended in joint by joint, each skeleton moved about its own figure-space origin (`LabJoints.aboutOrigin`: the two walks are
  in different worlds). Their bodies agree within a pixel (the same `WalkSolver`); the scarf (up to 20 px at its tip), the
  breath and the arms' follow-through are simulated apart, so a cut would show. The hair's turn fades out.
- **Cost:** a 30 fps frame (eight 240 Hz steps and a pose at 2 px) is about 2–4 ms in a Linux debug build.

## In the app

`SceneRendering`'s `RigPoseSource` (the app's `FigurePoseSources.current`) drives the rig; `WatercolorFigure` draws its poses.

- **Mapping:** walking only. κ and σ from `BodyShape`, head pitch, foot lift and cadence from `Spirit` (the lab's `BODY` and
  `SPIRIT` rows are the spec's tables), the slope from the layout, walk set C; values clamped, non-finite ones to the level
  body's or Steady's. Standing, running, reading and resting draw the PSD's drawn pose (`RestPoseProvider`), the reading book
  included.
- **The stretch at a focus session's end** (Roger, 30 October 2026: "a stretch when a focus session ends, then the figure
  walks on"; D-UI-16). The signal is the session's end time, `SceneRenderContext.focusEnd` → `FigurePoseRequest.focusEnd`,
  a stored moment that is the same for every view. Home is to pass `FocusSessionState.end` (`SceneScreenModel.session?.end`,
  kept through the 15-minute retention) in `HomePicture`'s `.appScreen(focusTimer:focusEnd:…)`: **not wired yet** (App/ is
  another lane's on 30 October 2026); widgets never pass it. For a walking request at or after it, `RigPoseSource` plays the
  clip player (`FigureActionPlayer`) from that
  moment: standing at the origin, `stretch` queued (`FigureActionClips.stretch`, the lab's `clips/stretch.json` bundled as
  `Resources/figure-clip-stretch.json`), `walk()` asked for after it. The stretch (3 s, its fade-out over 0.35 s), then the
  player's one-step start; where that step lands (its `walking` event: 3.57 s after the end for the normal walk, 3.35–3.50 s
  for the others, the far heel at phase 0.5) a rig starts at the player's phase (`Walk.anchor`) and blends in over 0.5 s
  (`Handover`); then the walk as before.
  - **Deterministic:** the stretch's frames are a function of the walk and the time since the end: the player steps at 240 Hz
    from the end, advanced at most a second a call (over 2 s it would pause), and a time before the one it shows starts it
    again from the end. Through the blend the rig, too, is started from the hand-over whenever it is first asked for. After the
    blend the walk keeps the walk's rules (a time under a second behind gives its latest pose; over a long gap it fast-forwards).
    The hand-over (time and phase) is found once per walk by running the player (about 12 ms optimized on Linux, the first frame
    after the end); later frames take 0.13 ms on average, 1.1 ms at most.
  - **Only walking stretches:** after a session the scene's posture comes from activity recognition. Standing, reading and
    resting keep the drawn pose, which the stretch could not end in without a cut, and stills (widgets, Reduce Motion, the
    onboarding example) ignore the end.
  - **What still cuts:** at the end itself the figure changes from the previous posture's pose to the player's stand: from the
    drawn pose (a reading segment: the change every posture change has, `FigureOrigin`) or, when the session ends in a walking
    segment, from mid-stride (the player starts standing; starting it walking would need the scene to say which segment the
    session ended in).
  - **Checks:** `app-probe/run.sh check` and SceneRenderingTests' `RigPoseSourceStretchTests`: the frames before the hand-over
    are the scripted player's, the walk after it carries the player's step on, the same pose for the same time after any
    other frames (through the blend), no stretch in stills, other postures, before the end or without the clip, the bundled
    clip the lab's byte for byte, and every frame inside `WatercolorArt.figureCanvas` (the hands reach 1.24 of the figure's
    height above the ground; the canvas 1.3). The seam check runs on the stretch's frames too.
- **Origin across a posture change** (30 October 2026): the drawn pose's origin was midway between its soles, 43.25 PSD px
  ahead of its hip (about 4 pt on Home), so switching between walking and another posture moved the figure. It is now under
  the drawn hip, on the line through the soles' midpoint tilted by the slope (the soles stand where they stood). Against the
  walk's still over every body and slope (`app-probe/run.sh check`, `FigureOriginTests`, `RigPoseSourceTests`) the hip stays
  over the ground point; what still changes is the pose: the drawn hip stands 16–48 px lower (its legs spread wider), its spine
  leans 13° where the walk's leans 1–16°, and its soles lie 11 px either side of their line. That is for a transition (the clip
  player) to smooth.
- **Time:** one rig per walk, advanced to the app screen's clock (seconds since the reference date); a new rig starts four
  cycles early, so the figure is already walking when it first shows, and at the phase the walk shown last had reached, so a
  new body, spirit or slope does not snap it back to the contact pose. A clock set back by more than a second starts the walk
  again at the phase it was at (the rig never runs backwards). Stills (widgets, Reduce Motion, the onboarding example)
  are `settledPose` at phase 0, the contact pose. Up to 4 rigs and 16 stills are kept, behind one lock.
- **Strips:** tolerance 3 px in the app. Measured by `app-probe/run.sh measure` over a settled cycle at 30 fps (Linux,
  optimized): the normal walk 147–219 strips a pose (mean 184) and 0.13 ms a pose; at 2 px 194–295 (0.18 ms), at 4 px 119–187
  (0.11 ms); an old body on 18° needs about a third more.
- **Seams:** a part in several strips is drawn in a layer of its own, each strip replacing what lies under its aliased clip, so
  the overlaps do not lay the outline's translucent edge down twice (see `FigureDrawing`). Where the shoe folds at push-off
  its heel and toe overlap with different pixels, and one such layer let the toe erase the heel (up to 26 device pixels on
  about 4 of 33 frames per shoe): a part with a strip squeezed under 0.3 of its area (`StripPose.areaScale`) is two layers,
  split there (29 October 2026). `app-probe/run.sh check` draws the walk's joined parts as the app does
  (`tools/watercolor-art/check_figure_seams.py`) and fails on a hole or on outlines laid down twice.

`app-probe/` builds those SceneRendering files (which import only Foundation, Synchronization, SceneEngine and FigureRig; with
`FigureActionClips` and the bundled clip) in a scratch package outside the repository, so the adapter can be checked and its
poses exported off the Mac:

```sh
tools/figure-rig/app-probe/run.sh check                     # the adapter's mapping and caches, the stretch, the placement
                                                            # maths, the seams of the walk's and the stretch's drawing
tools/figure-rig/app-probe/run.sh measure                   # strips per pose and pose time, per tolerance; the stretch
tools/figure-rig/app-probe/run.sh export OUT.json [frames]  # the app's walk at 30 fps, for render_figure_walk.py
tools/figure-rig/app-probe/run.sh export-focus-end OUT.json # Home at a focus session's end, for render_figure_action.py
tools/figure-rig/app-probe/run.sh export-clips OUT.json     # the lab's three action scenes with the Swift player
```

After a change to the lab's stretch, copy it again: `cp examples/character-parts-lab/clips/stretch.json
Sources/SceneRendering/Resources/figure-clip-stretch.json` (both checks compare the two).

## Checks and data

- `Tests/FigureRigTests`: the golden match (`LabGoldenTests`: the Swift presets equal the lab's sets; joints within 1e-6 px of the lab page for 4 s from rest for C and A on 0° and 5° and B on 5°; every skinned mesh point within 0.01 px for C on both slopes and A), the lab's motion check (`WalkMotionTests`: the velocity-kink ratios and foot miss of every set and case in the lab README's table), periodicity, determinism, every part once per pose, strip fit, seams and folds, the distance walked, and a performance guard (a pose of the normal walk: about 1.5 ms in a Linux debug build, 0.3 ms optimized). Run on Linux: `tools/linux-check/run.sh --filter FigureRigTests`.
- `FigureRigArt.swift` is generated by `tools/figure-rig/gen_art.py` from the lab's `art/` (boxes, landmarks and the images' painted 4-px cells; standard library only):

  ```sh
  python3 -I tools/figure-rig/gen_art.py --lab examples/character-parts-lab           # write
  python3 -I tools/figure-rig/gen_art.py --lab examples/character-parts-lab --check   # compare
  ```

- `tools/figure-rig/fixtures/lab-walk-poses.json` is exported from the lab's own page by `tools/figure-rig/export_lab_poses.js` (Playwright with Chromium; the page is built in a scratch folder as `lab/build.py` builds it):

  ```sh
  node tools/figure-rig/export_lab_poses.js --lab examples/character-parts-lab
  ```

- `tools/figure-rig/fixtures/lab-clip-frames.json` is exported from the lab's action player by `tools/figure-rig/export_lab_clips.js`
  (pure Node: `lab/rig.js` is required as it is). Seventeen scenarios (every clip from a walk on 0° and 5°, the stop and start, a
  higher seat, 20 s of blinks, a gesture over a sit, an old body on 11° without secondary motion, two synthetic clips for the
  additive mode, inner loops, every ease, root keys and the chest, ground and root spaces), with the calls it made, the events,
  swaps, draw order and locomotion at every frame and the final joints three times a second; two frames' skinned meshes (the hair
  turning); and stills of every clip. `ClipGoldenTests` replays the calls: the timelines are equal and the joints within 0.01 px
  (on Linux 2.2e-6 px, the fixture's rounding). `ClipFormatTests` and `FigureActionPlayerTests` check the reader, the
  kinematics, the lab's `test_player.js` cases, the clock and bad inputs. Regenerate it with the walk's after an art, rig or clip
  change:

  ```sh
  node tools/figure-rig/export_lab_clips.js --lab examples/character-parts-lab
  ```
