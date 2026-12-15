# FigureRig (`Sources/FigureRig`)

(This note lives next to its tools: a file in the target's folder would be an unhandled file to SwiftPM, a build warning.)

The walking figure's skeleton: the parts lab (`examples/character-parts-lab`, its rig in `lab/rig.js` and the walk sets in `walk-variants.json`, from `claude/walk-lab`) ported to Swift. It turns animation time and `WalkParameters` into a `FigurePose`: the illustrator's 20 parts, back to front, each as strips (a slice of the part image and an affine map), which `SceneRendering` draws. Foundation only, no clock and no randomness, so it builds and tests on Linux.

```swift
var rig = FigureRig(parameters: WalkParameters())   // the normal walk: young body, Steady, 5°, walk set C
rig.advance(to: seconds)                            // animation time; the rig integrates from its last time
let pose = rig.pose()                               // FigurePose, PSD pixels, figure space
let still = FigureRig.settledPose(phase: 0.3, parameters: WalkParameters())   // widgets, Reduce Motion
```

## Bodies (10 November 2026)

The rig poses one body at a time (`FigureBody`; docs/handoffs/characters.md, "Adding a figure to the app"): `FigureBody.reference`,
the first PSD, by default everywhere (`FigureRig(body:)`, `FigureActionPlayer(body:)`, `FigureActionStage(body:)`, the stills,
`FigureRigFrame.drawn(body:)`), bit for bit as before; or another age or build read from `figure-body-<id>.json` (`gen_art.py`
writes one per body the lab registers). `RigSkeleton` holds a body's measures (the lab's character rules); `ClipRetarget` maps the
clips onto it (`retargetMap`, `retargetClip`, `keepContacts`); its poses name each slot's image (`PartPose.image`).
`FigureBodyCatalog.resolve(family:age:)` is where the choice of body plugs in. Goldens on the TEST-ONLY bodies:
`node tools/figure-rig/export_clip_poses.js --character test_elder` (and `test_child`), `CharacterGoldenTests`.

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
- **Scarf** (`ScarfModel`, the lab's `scarf`; 9 November 2026, [the notes](../../docs/research/2026-11-09-scarf-hair.md)): the tail hangs from the knot in three segments, each a trail angle on a critically damped spring towards where a knitted tail would hang: gravity, the relative airflow (`tan(trail) = drag · v²`: about 13° at the tip walking, 40° running), a share of the knot's smoothed acceleration, never in front of the back's line, a slow drift (none in a widget loop). The walk seeds it with its own speed, so a fresh walk or run starts with its trail; stills hang as at rest. The first PSD's tail is drawn behind the near arm (`FigureSkin.drawOrder`).
- **Strips** (`StripLayout`): a rigid part is one strip. A bending part is cut into square tiles in part space, 128 px, split each frame into four while a tile's affine map would stray from the deformation by more than the tolerance (2 px) or could leave a seam open, down to 8 px; each tile's map is the least-squares fit at its four corners, and its source reaches 2 px past it.

## Where it differs from the lab

- **Strips, not a mesh.** The lab draws ~22-px triangles in WebGL. `FigurePose` carries axis-aligned source rects with one affine map each, and the legs are drawn at 35–45°, so straight bands across a bending knee cannot follow it (the deformation bends such a line by up to 35 px). Hence the adaptive tiles: over a settled cycle of seven walks (sets A, B and C, five bodies and spirits, 0–18°) they stay within 3.7 px of the lab's exact deformation (the lab's own mesh strays up to 5 px from it) and leave no seam open, with about 260 strips a pose (the normal walk: 190–295; `StripTests`). A larger `stripTolerance` costs fewer strips and widens the overlap with it: 3 px gives about 195, 4 px about 165.
- **Folds.** At B's and C's −60° push-off the lab's linear foot-and-toe blend turns the shoe's crease inside out, and a fully bent knee squeezes the back of the thigh: a few 8-px tiles draw mirrored or nearly flat, as the lab's own triangles do. Small at app size, but the renderer splits a folding part's layer there ("In the app", Seams); a smoother crease would be a change to the lab's skinning, not to the port.
- **Fixed steps everywhere.** The lab's page steps by the display's frame time; its tools (and this rig) step at 240 Hz.
- **Not ported:** the lab's still views (`view: widget/lock`, which bypass the springs; `settledPose` samples the settled walk instead), the rigid skinning mode, running's parameter set and the camera.

## Action clips: the clip player

`FigureActionPlayer` plays the lab's action clips (`examples/character-parts-lab/clips/`, format versions 1 to 3; `FORMAT.md`
is the contract) over the walk and the stand: a port of the lab's `createActionPlayer` in `lab/rig.js` with rig v2 (30 October
2026) and format version 3 (`claude/feet-relative`, the same day), matching it within 0.01 px (in fact within the fixture's
0.001 px rounding). It is the one player: `main` had ported the lab's version 1 player on its own (`claude/sleepy-meitner-fcf9up`,
30 October 2026); `claude/animation-main` (31 October 2026) kept this one and ported into it what `main`'s offered that callers
use or that fixed something: `update(by:)`, `still(of:at:)`, `pose(handingOverTo:weight:)`, and the inputs below.

```swift
var player = FigureActionPlayer(parameters: WalkParameters())   // standing at x = 0, the bundled clips, seed 1
player.placeWalking()                          // or placeStanding(at:front:): at once, no transition
player.play(clip: "sit_down")                  // stops on the next foot plant, sits, then sits idle (its `next`)
let events = player.advance(to: seconds)       // clipStart, clipEnd, loopStart, footPlant, stopped, walking, contact, …
let pose = player.pose()                       // FigurePose: the first PSD's 20 parts in the clip's draw order, with attachments
let slots = player.slotPose()                  // FigureSlotPose: the step 2 slots (stand-ins until the art arrives)
player.release()                               // ends sit_idle's loop: stand_up follows
player.startWalking()                          // one step into the walk once no clip plays or waits; stopWalking() stops
player.play(clip: "stand_up", cut: [.gesture]) // rig v2: ends the gesture track's clips as it fades in; cut(track:) cuts now
player.reset()                                 // rig v2: back to the state it was made in (clips, options, slope kept)
player.update(by: 1 / 30)                      // the lab's update(dt): round(dt × 240) whole steps, at least one
let still = FigureActionPlayer.still(of: clip, at: 1.0)        // a clip at a time, no clock (widgets, Reduce Motion, previews)
let blend = player.pose(handingOverTo: rig, weight: 0.4)        // a walk taking over: joint by joint, each about its origin
```

- **Clips** (`FigureClip`, `Codable`): bone channels and keys with every easing (smooth, linear, hold, cubic Bézier and the
  named presets `in`, `out`, `inOut`, `backIn`, `backOut`, `backInOut`); IK targets for the hip, feet and hands with weights
  and spaces, unkeyed channels captured when the weight rises; part swaps by slot name and draw-order tracks (step keys);
  events; layering (`body` and `gesture` tracks, masks, override or additive, fades, loops, `next` chains, `entry`).
  **Version 2** (FORMAT.md, "Version 2: what it adds"): key slopes `tin`/`tout`; `layer.reference` (`stand`, `start`); entry
  and exit postures (read, not played); a weighted `exit.next` (`nextChoices`); `ik.look`; the hands' bone spaces (pelvis,
  neck, thighs, shins, the other arm's bones) with `rot`, `reach` and `fold`; the step 2 slots' swaps; draw-order moves
  (`{ move, after | before }` and lists, `FigureClip.DrawOrder`); `pins`; `springs`. **Version 3** (FORMAT.md, "Feet by
  stance and relative foot targets"): `ik.footFront`, `ik.footBack` and `pins.footFront`, `pins.footBack`, the feet by stance,
  named by side when an instance starts (`Effector.bySide(front:)`, `PlayableClip.targets(front:)`, `Instance.front`), the
  front foot being the one further forward in the last step's pose (`lastJoints`; before any step, the stand's); and
  `relative: true` on a foot target, whose keys are offsets from the contact captured when its weight rises. Reading checks what
  `parseClip` checks and lists every problem (`FigureClip.FormatError`); a file that uses a key of a later version than it says
  is refused (`versionTwoUses`, `versionThreeUses`, the lab's `clipMinVersion`), versions 4 and later too. Keys it does not
  know at all are skipped at any level, so a file that only adds keys reads; that is why a new key raises the version (a
  version 2 reader would skip `relative` and play offsets as positions, so it must refuse a version 3 file instead). Swaps are kept as slot name → attachment name strings, so new slots pass through. The order a
  clip lists its IK targets in matters (hands solve in that order; a hand in the other arm's space reads that arm as solved
  so far), and `JSONDecoder` drops it, so `FigureClip(json:)` and the library read clip files with a small order-keeping JSON
  reader (`ClipJSON`) into `ikOrder`; a tree (`FigureClip(parsing:)`, `Codable`) has no order and lists `hand0` first.
- **Bundled clips** (`FigureClipLibrary.bundled`): `Sources/FigureRig/Resources/*.json`, the target's only resources
  (`resources: [.process("Resources")]` in both package manifests), byte-for-byte copies of the lab's `clips/` (whichever
  version each file is) written by `tools/figure-rig/sync_clips.py`, which skips JSON of other formats (the schema,
  `states.json`, the pose library `poses.json`); `tools/linux-check/run.sh` runs its `--check`, so the bundle cannot drift from
  the lab. A bundled file that does not read is left out of `bundled` (`loadBundled()` reports it). The frozen version 1
  copies in the lab's `tools/fixtures/clips-v1/` are not bundled; the tests read them from there and play them against the lab:

  ```sh
  python3 -I tools/figure-rig/sync_clips.py            # copy the lab's clips into the resources
  python3 -I tools/figure-rig/sync_clips.py --check    # compare, change nothing
  ```

- **Behaviour** (the lab's, rule for rule; `FORMAT.md`, "Player"): each 1/240 s step runs the clock, breathing and the blink
  schedule; the queue (a clip with `entry: stand` first stops the walk; a clip with `canInterrupt` events waits for the first;
  `play(cut:)` cuts the other tracks); the locomotion; the clips (events, loops, fades, chains); then the pose: the locomotion
  as channels, the tracks over it (additive clips with a reference add their difference from it), follow-through on what the
  clips own, breathing, the hip targets, forward kinematics, the feet (the stand's feet, then the clips' targets), the hands
  outside the head and the neck, the look-at, the hands on the head and the neck, the blink; then the secondary motion on the
  final pose (follow-through springs, the hair, the hair tufts, the scarf).
  - *Stop*: at the next heel strike the struck foot is pinned and rolls flat, the other steps up beside it, the hip brakes
    on a cubic (τ = clamp(2d / v, 0.35, 0.8) s). *Start*: one step that hands over to the walk at its heel strike.
  - *Standing feet* (rig v2, version 1 clips too): pinned exactly at the stand's own foot points (`RigSkeleton.standFeet`, flat
    at the hip + 0.08 and − 0.22), so they no longer drift with the stand's sway nor jump at the stop's and the start's
    hand-overs; a clip that owns a thigh or a shin frees that foot, unless its `pins` lock it.
  - *Hand-over* (`handOff`): as a clip fades out to the stand, an override clip that owns `root` and keys `root.x` leaves the
    stand at its final root; a clip that moves a foot by stance or relative to its contact (version 3) leaves it with the foot
    further forward as its front (a step changes which foot leads); an additive clip hands nothing over. The stand moves at
    the start of the next step (`Loco.handOver`), before its own step, so its pose and its pinned feet move together.
  - *Look-at* (`ik.look`): the neck takes 0.4 of the turn, the head the rest, within 55° up and 45° down of the chest; past the
    upper limit by 8° the slots' `eye` shows `up`; a target behind the face fades out.
  - *Springs*: the per-bone settings table (`SpringTable.defaults`, the lab's `SPRING_DEFAULTS`), changed by `Options.springs`
    and, while a clip plays, by its `springs` lerped in by its weight; `mix` scales a spring. Since 9 November 2026 the hair's
    and the tufts' `mix` is 0 (rigid with the head; a clip may ask for their follow-through) and the scarf's fields are
    `ScarfModel`'s (`halfLife`, `lag`, `gain`, `limit`, `drag`, `gravity`, `tie`, `wind`, `windFreq`).
  - *Breathing* about 0.25 Hz (4 s ± 10 %); *blinks* and *weighted exits* from the lab's seeded mulberry32, the same numbers in
    the same order (seed for the blinks, seed ^ 0x9E3779B9 for the breaths, seed ^ 0x85EBCA6B for the exits, one draw when a
    clip with a weighted list starts). No clock and no system randomness: the same calls and times give the same poses, bit
    for bit.
  - *Blink profile* (14 November 2026, the action pruning; the lab's `blinkProfile`): `.normal` by default, or `.heavy` for a tired
    body (blinks of 0.24–0.36 s that close fast and open slowly, and three in ten holding the half lid 0.6–1.2 s, drawn from a
    generator of its own, seed ^ 0x2C1B3C6D). Unlike the other options it changes live: `setBlinkProfile(_:)` on the player, and on
    `FigureActionStage` (whose player's options are fixed when the stage is made) and `FigureDirector`; the next blink takes it.
  - The walk and the stand are `WalkSolver`'s, with breathing off (the player breathes); the walk itself is unchanged, and
    `FigureRig` is bit-identical to before the player (the player's scarf has a path of its own for the spring settings).
- **Output.** Figure space has its origin on the ground under the root (the figure's ground point; while walking, the hip, as
  in `FigureRig`). `distance` is the root's place (PSD px) from where the player started: a scene places the figure there to
  keep planted feet planted.
  - `pose()`: the first PSD's 20 parts. `PartPose.attachment` (additive, nil by default and always nil from `FigureRig`)
    carries the swap in the first PSD's names (`attachments`; a clip's slot swaps show through the lab's aliases, `eye: half`
    as `features: eyesHalf` and `eye_hi: eyesHalf`): nil is the part's own image, `"none"` (`PartPose.hidden`) hides the part,
    any other name is `art/attachments/<part>@<name>.png`. The hair follows through (the lab's `hairMesh`) only when a clip
    asks for it (4 strips then); otherwise it is one strip on the head, as in `FigureRig`.
  - `slotPose()` (rig v2): the step 2 slots (`FigureSlot`, the lab's `RIG_SLOTS`) that have art, from the illustrator's step 2
    parts over the stand-ins in `art/standins` (`FigureRigArt.slotImage`, generated by `gen_art.py`); each `SlotPose` names the
    image it shows (the attachment's own, else the slot's default) and its strips in that image's box. The pelvis and the
    chest are rigid on their bones with a blend of ±0.06 units across the waist; the shoulder cap turns with the chest plus
    half the upper arm's turn; the eyes and the mouth ride on the head; the tufts on their springs once they have art.
    `slotAttachments` gives the swaps in the slots' names, with the blink and the look-at's eyes as the `eye` slot's.
  - Both come in the clip's draw order (`drawOrder`; `arrangement` is its name when it is a named one).
  - `look` (the look-at's world target, the weight it took, the elevation it missed, its eyes) and `tuftRotation`.
- **The director** (`FigureStates`, `FigureDirector`; the lab's `parseStates` and `createDirector` in `lab/editor-states.js`):
  reads `clips/states.json` (format `longroad-states`) against a clip library and runs it on a player: triggers (`fire`),
  routes (`travel(to:)`), automatic transitions, foot-plant and end-of-clip waits, weighted choices from mulberry32 seeded with
  the table's seed; it drives the player only through its public calls. The triggers stay unwired (when actions play is
  Roger's decision). Since 31 October 2026 `sync_clips.py` bundles the table as `Resources/states.json`
  (`FigureStates.bundled`) for the app's DEBUG preview (`FigureActionStage`); the director's tests read the lab's file.
- **Cost** (Linux, x86-64, a shared machine, so ranges): optimized, a step 10–17 µs while sitting down with every IK target
  and 4–6 µs walking (the version 1 player measured 9 µs and 3 µs on the same machine), a pose 0.15–0.4 ms and a slot pose
  about the same; a debug build 110–160 µs a step and 2–4 ms a pose. A seated pose needs more strips than the walk (fully
  bent knees): about 410 at the app's 3 px tolerance and 575 at 2 px, against about 184 and 250 walking.
- **Fixed in both players** (30 October 2026, `claude/feet-relative`): an additive clip with `layer.reference` that keyed
  `root.x` handed its root to the stand when it ended (`beginExit` added the anchor, which such a clip does not use), so the
  stand and its pinned feet jumped by the clip's last `root.x` offset in one step (12 px for the test clip `t_nod`); now an
  additive clip hands nothing over and its offset fades out over the planted feet. And a root hand-over moved the stand after
  its step had been solved, leaving the stand's hip behind for one step (a 3.4 px foot miss in a test step); the stand now
  moves before its next step.
- **Stills** (`still(of:at:parameters:seat:front:)`, `FigureActionStill`; the lab's `evalStatic`, the editor's pose): a clip at
  one of its times over the still stand at the origin, no clock, springs, breathing or blinks; an unkeyed IK channel captures
  the clip's own pose where that effector's activation began (posing the clip up to it at that time), a relative foot target
  the stand's foot there. Its pose, joints, attachments in both art sets' names, draw order and look-at match the lab's within
  0.001 px on every bundled and test clip at three times (`ClipGoldenTests`, 144 stills).
- **Hand-over** (`pose(handingOverTo:weight:)`, from `main`'s player): a `FigureRig` that takes over from the walking player is
  blended in joint by joint, each skeleton moved about its own figure-space origin (`LabJoints.aboutOrigin`: the two walks are
  in different worlds). Their bodies agree within a pixel (the same `WalkSolver`); the scarf (up to 20 px at its tip), the
  breath and the arms' follow-through are simulated apart, so a cut would show. The hair's and the tufts' turns fade out.
- **Inputs** (from `main`'s player and reader): a clip with a number that is not finite or above 10⁶ (`FigureClip.maxMagnitude`),
  a stage slope of 90° or more, an event the schema does not name or whose `data` is not an object, or a title that is not
  text, is refused when read, with what FORMAT.md forbids. The player reads a slope that is not finite or is 89° or steeper as
  level, walks a gait that would divide by zero with the default set's values (`WalkParameters.walkable`), reads positions,
  phases and fades that are not finite as 0, ignores a seat with a negative height or no depth and a time the step count
  cannot hold, simulates at most 2 s per call (`maxCatchUp`) and never runs backwards. `pixelsPerUnit` (240) converts its lab
  units (positions given to it) to the PSD px it gives.
- **Where it differs from the lab**: a gap over `maxCatchUp` (2 s; the app was away) is not simulated, so a replay must step
  through a long stretch (`ClipReplay.advance(everyStep:)`); within one clip, swaps are composed in slot-name order rather
  than the file's key order, which changes nothing unless one clip swaps two names that alias to the same slot.
- **Not ported**: the editor's `effectorIn` and `toWorld`, the characters' retargeting (Swift plays one body), and the old
  body's cane.

## In the app

`SceneRendering`'s `RigPoseSource` (the app's `FigurePoseSources.current`) drives the rig; `WatercolorFigure` draws its poses.

- **Mapping:** the postures the manifest walks (walking; running too since 9 November 2026). κ and σ from `BodyShape`, head
  pitch, foot lift and cadence from `Spirit` (the lab's `BODY` and `SPIRIT` rows are the spec's tables), the slope from the
  layout, walk set C; values clamped, non-finite ones to the level body's or Steady's. The other postures play what the postures
  manifest says (since 9 November 2026 standing, reading and resting breathe, each with its trigger table; a posture the manifest
  draws gets the PSD's drawn pose, `RestPoseProvider`, the reading book included).
- **The stretch at a focus session's end** (Roger, 30 October 2026: "a stretch when a focus session ends, then the figure
  walks on"; D-UI-16). The signal is the session's end time, `SceneRenderContext.focusEnd` → `FigurePoseRequest.focusEnd`,
  a stored moment that is the same for every view. Home passes `FocusSessionState.end` (`SceneScreenModel.session?.end`,
  kept through the 15-minute retention) in `HomePicture`'s `.appScreen(focusTimer:focusEnd:…)`; widgets never pass it. For a
  walking request at or after it, `RigPoseSource` plays the clip player (`FigureActionPlayer`) from that moment: standing at
  the origin, `stretch` queued (`FigureActionClips.stretch`: the version 1 stretch Roger approved, bundled as
  `Resources/figure-clip-stretch.json`, the lab's frozen `tools/fixtures/clips-v1/stretch.json`; the lab's current stretch is
  version 2 and moves into the app when Roger chooses), `startWalking()` asked for after it. Every part draws its own art
  (`RigPoseSource.stretchAttachments` is false: the eyes the clip closes and the player's blinks are not drawn, as on `main`;
  drawing them is Roger's call). The stretch (3 s, its fade-out over 0.35 s), then the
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
    clip the frozen version 1 stretch line for line, and every frame inside `WatercolorArt.figureCanvas` (the hands reach 1.24
    of the figure's height above the ground; the canvas 1.3). The seam check runs on the stretch's frames too. Since
    `claude/animation-main` the merged player plays it; its standing feet are pinned exactly where the stand means them, so
    against `main`'s first player the far knee moves up to 5.5 PSD px (about 0.5 pt on Home) and the far ankle 1.8 px during the
    stretch, the rest of the body not at all, and the hand-over is the same, 3.571 s after the end at phase 0.501.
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
- **Actions** (31 October 2026; the figure-animation handoff, backlog item 4): a request's `actions` (only the App's DEBUG
  launch arguments set them: `-DVFigureClip`, `-DVFigureDirector`, `-DVFigureTriggers`, `-DVFigureAt`) and a posture's clips
  play on a `FigureActionStage`, within the strip budget (`FigureStripBudget`: 3 px, or 6 px for a pose over 300 strips). Since
  4 November 2026 standing and resting breathe (the postures manifest's `idle_breathe` hold) and a trigger table plays over the
  hold; since 14 November 2026 the tables are the packs (`FigurePoseSources.packs`, FigureRig's `FigurePacks`: the cell of the age
  drawn, the energy and whether the body is recovering), and a walk whose cell stops is drawn now and then as a stand or the
  ground seat (`FigureWalkBreaks`, `FigureBreakSchedule`; never while a focus session's walk moves the figure). The table's
  `focusEnded` cue reads `focusEnd` too and defers to the walk's stretch: a session that ends while the figure walks stretches it
  once; its `energyReported` cue reads the reported reading's `observedAt` (the check-in's tell).
- **Strips:** tolerance 3 px in the app. Measured by `app-probe/run.sh measure` over a settled cycle at 30 fps (Linux,
  optimized): the normal walk 147–219 strips a pose (mean 184) and 0.13 ms a pose; at 2 px 194–295 (0.18 ms), at 4 px 119–187
  (0.11 ms); an old body on 18° needs about a third more.
- **Seams:** a part in several strips is drawn in a layer of its own, each strip replacing what lies under its aliased clip, so
  the overlaps do not lay the outline's translucent edge down twice (see `FigureDrawing`). Where the shoe folds at push-off
  its heel and toe overlap with different pixels, and one such layer let the toe erase the heel (up to 26 device pixels on
  about 4 of 33 frames per shoe): a part with a strip squeezed under 0.3 of its area (`StripPose.areaScale`) is two layers,
  split there (29 October 2026). `app-probe/run.sh check` draws the walk's joined parts as the app does
  (`tools/watercolor-art/check_figure_seams.py`) and fails on a hole or on outlines laid down twice.
- **The shoes' crease** (4 November 2026, [docs/research/2026-11-04-shoe-specks.md](../../docs/research/2026-11-04-shoe-specks.md)):
  at push-off the instep folds over, and strips reaching past their tiles across the fold (their margin, and the seam overlap
  of 0.5 pt, more in part space the more a strip is squeezed) left 7–15 stray pixels a walk. A shoe that creases (a strip under
  0.3 of its area, `PartPose.creases`) is now cut again down to 4-px tiles, its tiles reach only as far as their seams need,
  and it is drawn without the seam overlap; every other frame and part is cut and drawn as before. `app-probe/run.sh check`
  also fails on a stray shoe pixel over walk set C at the four slope tiers, two bodies, 30 fps and 240 Hz
  (`check_figure_seams.py --specks-only` on `export-walk`).

`app-probe/` builds those SceneRendering files (which import only Foundation, Synchronization, SceneEngine and FigureRig; with
`FigureActionClips` and the bundled clip) in a scratch package outside the repository, so the adapter can be checked and its
poses exported off the Mac:

```sh
tools/figure-rig/app-probe/run.sh check                     # the adapter's mapping and caches, the stretch, the placement
                                                            # maths, the seams of the walk's and the stretch's drawing, and
                                                            # the shoes' specks across slopes, bodies and rates
tools/figure-rig/app-probe/run.sh export-walk OUT.json [--slope TIER] [--body ROW] [--rate HZ] [--seconds S] [--tolerance PX]
                                                            # walk set C for one slope tier and body, for the speck check
tools/figure-rig/app-probe/run.sh measure                   # strips per pose and pose time, per tolerance; the stretch
tools/figure-rig/app-probe/run.sh export OUT.json [frames]  # the app's walk at 30 fps, for render_figure_walk.py
tools/figure-rig/app-probe/run.sh export-focus-end OUT.json # Home at a focus session's end, for render_figure_action.py
tools/figure-rig/app-probe/run.sh export-clips OUT.json     # the lab's three action scenes with the Swift player
tools/figure-rig/app-probe/run.sh clips [--adaptive]        # each bundled clip as the DEBUG preview plays it: strips, time
tools/figure-rig/app-probe/run.sh export-actions OUT.json CLIP|director|triggers SECONDS [FREEZE_AT]   # for render_figure_walk.py
```

## Meshes for a GPU renderer (not drawn yet)

`FigureMesh` (2 November 2026; the GPU mesh plan's phase P1, [docs/research/2026-11-02-mesh-p1.md](../../docs/research/2026-11-02-mesh-p1.md))
holds the 20 parts as fixed triangle grids, built once: graded cells (7 px at the shoes, 14 px on the limbs, 22 px elsewhere),
cells without paint left out, a rigid part one quad. `FigureRig.meshFrame()`, `FigureActionPlayer.meshFrame()` (and its
hand-over) and `FigureActionStage.meshFrame()` place every vertex for the frame with the same `FigureSkin.deform` the strips
are cut against, and give the draw list (the clip's order, attachments, folds). Nothing in the app draws it; the strips stay
what every renderer draws. Checks: `MeshTests` and `MeshGoldenTests` (`fixtures/mesh-poses.json`); measurements and pictures:
`mesh-probe/run.sh` and `mesh-probe/render_mesh_pair.py`.

## Measuring on a phone

The GPU plan's phase P0 ([docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md](../../docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md),
"What to measure first") on today's `Canvas` path, from an optimized build: never Debug, which runs the figure 7–8 times slower.
`tools/figure-rig/measure-device.sh` builds and installs the app, then records Animation Hitches and Time Profiler, each with the
os_signpost instrument, and Power Profiler when this Xcode has it. It prints and writes `summary.md`: the frame intervals between
the figure's `draw` signposts, the hitch time ratio, the cost per frame (`pose`, `draw`), the main thread's time in the figure's
code, and the share of time held or paused (`FigureSignposts`; subsystem `com.longroad.app`, category `figure`).

**Roger:** plug the iPhone into the Mac mini with a cable, unlock it, trust the Mac, and keep Developer Mode on. Then put Longroad
on the phase's screen and leave the phone alone while it records (about 3 minutes a phase). Screen on (Auto-Lock: Never for
the session), brightness about half, not charging above 80 %. **The Mac session** (the cloud session starts it through Remote
Control, as for a close-out round) runs one command per phase:

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase
tools/figure-rig/measure-device.sh --phase home                                 # Home as it opens: reading is `held`; standing breathes
tools/figure-rig/measure-device.sh --phase focus --skip-build --keep-running    # a focus session running: the figure walks
tools/figure-rig/measure-device.sh --phase scrolled --skip-build --keep-running # Home scrolled down to its Notes: `paused`
tools/figure-rig/measure-device.sh --phase lowpower --skip-build                # Low Power Mode on (Control Center): 15 fps
```

Without `--keep-running` the app is relaunched on Home before each recording; with it, Roger first starts the session or scrolls,
and the recordings attach to the app as it runs.

The default build is `Longroad Internal` (Release settings, Roger's own variant). `--configuration Release` builds the App Store
build. `--configuration DebugOptimized --args "-DVUITest homeCalibrated"` builds Debug with Swift optimization on for every target,
so the DEBUG launch arguments work: Home on sample data, the figure walking, the same on any phone. The signing team comes from
`DEVELOPMENT_TEAM` or the keychain's first Apple Development certificate (`--team` otherwise). `--publish` commits `summary.md` to
`docs/measurements/` on the current branch and pushes it; use it only with Roger's authorization for that push (CLAUDE.md).
`python3 -I tools/figure-rig/measure_summary.py DIR` summarises any folder of traces again, and `--self-test` checks its parser.

**Pass marks** (the GPU plan's P0): while drawing, at least 99 % of the intervals within 2 ms of 33.3 ms (66.7 ms in Low Power
Mode). Many intervals of about 50 ms are the 2:3 cadence the baseline predicts for `TimelineView`; the hedge is one constant, a
minimum interval of 1/32 s in `SceneRenderingConstants.Animation`. The hitch time ratio should be under 5 ms/s (Apple: 5–10 a warning, over 10
critical), and `pose` plus `draw` well under a frame's 33 ms. Home with a reading figure should show `held` for nearly all of the
recording (a standing or resting figure breathes since 4 November 2026 and draws every frame, as the walk does), and a scrolled
Home `paused`. Power Profiler's CPU lane gives the figure's energy: walk and breath against held.

**One checklist with the GPU mesh's P3:** this section is part P0, today's `Canvas` path from an optimized build; the comparison of
`Canvas` and Metal is [the P3 checklist](../../docs/plans/2026-11-03-gpu-mesh-p3-checklist.md) (part A on the Mac, part B with the
phone; run P0 in the same sitting as B, before it). Both read the same signposter: the Metal path's `pose` and `encode`, and this
path's `pose` and `draw`. Both paths hold a frame by the same rule (`held` here; the display link stops there) and both follow Low
Power Mode (`rate`). The summariser reads its traces as they are (`measure_summary.py /tmp`, for its `/tmp/mesh-p3-*.trace`). Its
parts B2, B3 and B5 can also be run as `measure-device.sh --configuration DebugOptimized --args "-DVUITest homeCalibrated
-DVFigureRenderer metal" --phase walk-metal` (and without the renderer argument for `walk-canvas`).

What only a phone can tell: everything above. The script and its summary have run only against a stand-in `xcrun` on Linux;
Apple does not document xctrace's export format, so a number that looks wrong should be read in Instruments, the authority.

## Checks and data

- `Tests/FigureRigTests`: the golden match (`LabGoldenTests`: the Swift presets equal the lab's sets; joints within 1e-6 px of the lab page for 4 s from rest for C and A on 0° and 5° and B on 5°; every skinned mesh point within 0.01 px for C on both slopes and A), the lab's motion check (`WalkMotionTests`: the velocity-kink ratios and foot miss of every set and case in the lab README's table), periodicity, determinism, every part once per pose, strip fit, seams and folds, the distance walked, and a performance guard (a pose of the normal walk: about 1.5 ms in a Linux debug build, 0.3 ms optimized). Run on Linux: `tools/linux-check/run.sh --filter FigureRigTests`.
- `Tests/FigureRigTests` for the clips: the golden match (`ClipGoldenTests`: thirteen sequences replayed step for step; joints
  within 0.01 px, in fact within the fixture's 0.001 px rounding, and the same events, attachments in both art sets' names,
  draw order, look-at and locomotion at every step), the slots' meshes (`SlotPoseTests`: the waist, the shoulder cap, the
  eyes, the mouth and the hands' attachments within 0.02 px of the lab's), determinism (bit for bit, one frame against
  every step, and `reset`), planted feet (exact, and no jump at the stand's hand-overs), every clip to its end with its chain
  on 0° and 5°, the seat, blinks, `cut`, a step's and an additive clip's hand-over, the springs option, the pose handed to
  the renderer, the reader (`FigureClipTests`: the bundled clips, the frozen version 1 clips, round trip, listing order,
  defaults, unknown keys, version 2 and version 3 keys, versions,
  rejections, easing with key slopes, the JSON reader; `ClipFormatTests`: what `main`'s reader refused beyond the lab's), the
  stills (`ClipGoldenTests`, against `evalStatic`), the API `main`'s player had (`FigureActionPlayerTests`: `update(by:)`
  against `advance(to:)`, the stop's and the start's hip, bad inputs, stills, the hand-over to the walk), the director
  (`DirectorTests`: five runs step for step, the table's checks, seeded picks) and a performance guard.
- `FigureRigArt.swift` is generated by `tools/figure-rig/gen_art.py` from the lab's `art/` (boxes, landmarks and the images' painted 4-px cells; rig v2's step 2 images too, the stand-ins in `art/standins` until the illustrator's arrive; standard library only):

  ```sh
  python3 -I tools/figure-rig/gen_art.py --lab examples/character-parts-lab           # write
  python3 -I tools/figure-rig/gen_art.py --lab examples/character-parts-lab --check   # compare
  ```

- `tools/figure-rig/fixtures/lab-walk-poses.json` is exported from the lab's own page by `tools/figure-rig/export_lab_poses.js` (Playwright with Chromium; the page is built in a scratch folder as `lab/build.py` builds it):

  ```sh
  node tools/figure-rig/export_lab_poses.js --lab examples/character-parts-lab
  ```

- `tools/figure-rig/fixtures/lab-clip-poses.json` and `lab-director.json` are exported by `tools/figure-rig/export_clip_poses.js`,
  which loads `lab/rig.js` and `lab/editor-states.js` straight into Node (they have no DOM; the lab page runs the same files in
  Chromium's V8) and drives `createActionPlayer` in 1/240 s steps through thirteen sequences: walk → stop → `sit_down` →
  `sit_idle` (two loops) → `stand_up` → walk on, on 0° and on 5° from another phase; `scratch_head` standing; `scratch_head`
  over `sit_idle`; `stretch` from a walk; the frozen version 1 clips (back-compatibility); and four over test clips defined in
  the script (their JSON text goes into the fixture) that use every version 2 key the lab's clips do not yet: the look-at
  with hands on the head, key slopes and springs; a hand in the other arm's space listed first, reach, rot, fold, slot swaps
  and draw-order moves; additive references; foot locks and weighted exits; `cut`; and three for version 3: a test step
  (`t_step`) then the library's `kick_stone`, `step_back`, `step_forward` and `shift_weight` on 5°, each from the stand the
  last left, then the walk; `sit_stretch_legs` over `sit_idle`; a relative target by side in root space (`t_tap`) and a stance
  lift (`t_lift`) cut before its end. A second player with the step 2 slots
  (`parts: 'v2'`, the stand-ins from `tools/load_art.js`) runs each script in lockstep (its joints must be the first's) for the
  slots' attachments and meshes. It records the calls with their steps (the Swift test replays them), the joints every 24
  steps, every step's events, attachments and locomotion, the slots' meshes (the hair bending with its follow-through among
  them) at a few steps, and the hashes of its sources; stills of every clip at three of its times (`evalStatic`, on level
  ground; the version 3 clips also on 5° with the far foot in front, the seated ones on a higher seat); then five runs of
  `createDirector` over `clips/states.json`. It replaces `main`'s `export_lab_clips.js` and `lab-clip-frames.json` (31 October
  2026), whose frames came from the lab before rig v2: the merged player differs from them by design (standing feet pinned,
  `sit_down` and `scratch_head` retuned). Clip files are any JSON in `clips/` whose `format` is `longroad-clip` (`states.json` and
  `poses.json` are skipped):

  ```sh
  node tools/figure-rig/export_clip_poses.js --lab examples/character-parts-lab
  ```

- `tools/figure-rig/fixtures/lab-run-poses.json` is exported by `tools/figure-rig/export_lab_run.js` (9 November 2026): the
  run's golden poses from the parts lab (`lab/rig.js` and the run in `walk-variants.json`'s `runs`), loaded straight into Node,
  stepped at 1/240 s with the joints sampled every few steps and, for some cases, every part's skinned mesh at one step. A
  build-time tool, never shipped and never run by the tests:

  ```sh
  node tools/figure-rig/export_lab_run.js [--lab <dir>] [--out <file>]
  ```

- `tools/figure-rig/intake.py` takes a delivery of new animation (clips, postures, attachments, a PSD or layer PNGs) into the
  app in one command: it validates the clips and the art, copies them in, regenerates the bundled clips, the art tables, the
  app's part images and the lab goldens (the steps above), runs the lab's player, character and motion-tuning tests and the
  figure tests on Linux, and prints what changed. `--check` changes nothing and exits 1 when anything would regenerate
  differently (CI: `.github/workflows/figure-linux.yml`; also `tools/check.sh`). Its docstring lists the steps; the handoff's
  "Dropping in new animation" (`docs/handoffs/figure-animation.md`) describes a delivery:

  ```sh
  python3 -I tools/figure-rig/intake.py DELIVERY [--figure ID [--title T] [--age A]] [--replace] [--no-tests]
  python3 -I tools/figure-rig/intake.py --check
  ```

- `tools/figure-rig/ci-tests.sh [--small-stack] [swift test arguments]` runs FigureRig's and SceneEngine's tests on Linux in a
  scratch SwiftPM package outside the repository (`FIGURE_TESTS_DIR`, default `$TMPDIR/longroad-figure-tests`) that declares
  only those packages and their tests, as `tools/linux-check/Package.swift.linux` declares them: for CI
  (`.github/workflows/figure-linux.yml`) and for a quick look before the full `tools/linux-check/run.sh`. `--small-stack` runs
  the tests under `ulimit -s 512`, the 512 KB thread stacks of Apple platforms, where an unoptimized test build can overflow.
- `tools/figure-rig/film.py` draws a filmstrip of `app-probe/run.sh export-home` files: the figure's region at each time in a
  grid with the time on each cell, each frame drawn by `tools/watercolor-art/render_scene_screen.py`; several `--poses` files
  are stacked (old over new) and `--mp4` also writes a video of the same crop. For review by hand (needs Pillow; run with
  `python3 -I`).
- `tools/figure-rig/transition_jumps.py` reads an `app-probe/run.sh export-home` file and reports how smoothly the figure
  changes posture: for each posture change, the clips that played after it, the largest frame-to-frame jump of any part and
  the standing time. It reads files only; the figure's own checks are the tests (`GroundSitTests`, the pose source's posture
  tests). For review by hand (standard library only; run with `python3 -I`).
