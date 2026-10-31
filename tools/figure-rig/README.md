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
- **Figure space:** origin at the ground point under the hip, x forward (right), y down. The ground through the origin is tilted by the slope: y = −x · tan(slope). Figure space travels with the hip: `distanceWalked` (horizontal px since the rig started; `WalkParameters.distancePerCycle` per cycle) is how far, for a scene that moves the figure along the ground or scrolls the ground instead of letting the feet slide.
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
- **Folds.** At B's and C's −60° push-off the lab's linear foot-and-toe blend turns the shoe's crease inside out, and a fully bent knee squeezes the back of the thigh: a few 8-px tiles draw mirrored or nearly flat, as the lab's own triangles do. Small at app size; a smoother crease would be a change to the lab's skinning, not to the port.
- **Fixed steps everywhere.** The lab's page steps by the display's frame time; its tools (and this rig) step at 240 Hz.
- **Not ported:** the lab's still views (`view: widget/lock`, which bypass the springs; `settledPose` samples the settled walk instead), the rigid skinning mode, running's parameter set and the camera.

## In the app

`SceneRendering`'s `RigPoseSource` (the app's `FigurePoseSources.current`) drives the rig; `WatercolorFigure` draws its poses.

- **Mapping:** walking only. κ and σ from `BodyShape`, head pitch, foot lift and cadence from `Spirit` (the lab's `BODY` and
  `SPIRIT` rows are the spec's tables), the slope from the layout, walk set C; values clamped, non-finite ones to the level
  body's or Steady's. Standing, running, reading and resting draw the PSD's drawn pose (`RestPoseProvider`), the reading book
  included.
- **Time:** one rig per walk, advanced to the app screen's clock (seconds since the reference date); a new rig starts four
  cycles early, so the figure is already walking when it first shows. Stills (widgets, Reduce Motion, the onboarding example)
  are `settledPose` at phase 0, the contact pose. Up to 4 rigs and 16 stills are kept, behind one lock.
- **Strips:** tolerance 3 px in the app. Measured by `app-probe/run.sh measure` over a settled cycle at 30 fps (Linux,
  optimized): the normal walk 147–219 strips a pose (mean 184) and 0.13 ms a pose; at 2 px 194–295 (0.18 ms), at 4 px 119–187
  (0.11 ms); an old body on 18° needs about a third more.
- **Seams:** a part in several strips is drawn in a layer of its own, each strip replacing what lies under its aliased clip, so
  the overlaps do not lay the outline's translucent edge down twice (see `FigureDrawing`).

`app-probe/` builds those SceneRendering files (which import only Foundation, Synchronization, SceneEngine and FigureRig) in a
scratch package outside the repository, so the adapter can be checked and its poses exported off the Mac:

```sh
tools/figure-rig/app-probe/run.sh check                     # the adapter's mapping and caches, the placement maths
tools/figure-rig/app-probe/run.sh measure                   # strips per pose and pose time, per tolerance
tools/figure-rig/app-probe/run.sh export OUT.json [frames]  # the app's walk at 30 fps, for render_figure_walk.py
```

## Action clips: the clip player

`FigureActionPlayer` plays the lab's action clips (`examples/character-parts-lab/clips/`, format versions 1 to 3; `FORMAT.md`
is the contract) over the walk and the stand: a port of the lab's `createActionPlayer` in `lab/rig.js` with rig v2 (30 October
2026) and format version 3 (`claude/feet-relative`, the same day), matching it within 0.01 px (in fact within the fixture's
0.001 px rounding).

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
  - *Springs*: the per-bone settings table (`SpringTable.defaults`, the lab's `SPRING_DEFAULTS`: the version 1 numbers),
    changed by `Options.springs` and, while a clip plays, by its `springs` lerped in by its weight; `mix` scales a spring.
  - *Breathing* about 0.25 Hz (4 s ± 10 %); *blinks* and *weighted exits* from the lab's seeded mulberry32, the same numbers in
    the same order (seed for the blinks, seed ^ 0x9E3779B9 for the breaths, seed ^ 0x85EBCA6B for the exits, one draw when a
    clip with a weighted list starts). No clock and no system randomness: the same calls and times give the same poses, bit
    for bit.
  - The walk and the stand are `WalkSolver`'s, with breathing off (the player breathes); the walk itself is unchanged, and
    `FigureRig` is bit-identical to before the player (the player's scarf has a path of its own for the spring settings).
- **Output.** Figure space has its origin on the ground under the root (the figure's ground point; while walking, the hip, as
  in `FigureRig`). `distance` is the root's place (PSD px) from where the player started: a scene places the figure there to
  keep planted feet planted.
  - `pose()`: the first PSD's 20 parts. `PartPose.attachment` (additive, nil by default and always nil from `FigureRig`)
    carries the swap in the first PSD's names (`attachments`; a clip's slot swaps show through the lab's aliases, `eye: half`
    as `features: eyesHalf` and `eye_hi: eyesHalf`): nil is the part's own image, `"none"` (`PartPose.hidden`) hides the part,
    any other name is `art/attachments/<part>@<name>.png`. The hair follows through (the lab's `hairMesh`): 4 strips there,
    1 in `FigureRig`.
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
- **Where it differs from the lab**: a gap over `maxCatchUp` (2 s; the app was away) is not simulated, so a replay must step
  through a long stretch (`ClipReplay.advance(everyStep:)`); within one clip, swaps are composed in slot-name order rather
  than the file's key order, which changes nothing unless one clip swaps two names that alias to the same slot.
- **Not ported**: the editor's `evalStatic`, `effectorIn` and `toWorld` (posing without the clock), and the old body's cane.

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
  rejections, easing with key slopes, the JSON reader), the director (`DirectorTests`: five runs step for step, the table's
  checks, seeded picks) and a performance guard.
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
  steps, every step's events, attachments and locomotion, and the hashes of its sources; then five runs of `createDirector`
  over `clips/states.json`. Clip files are any JSON in `clips/` whose `format` is `longroad-clip` (`states.json` and
  `poses.json` are skipped):

  ```sh
  node tools/figure-rig/export_clip_poses.js --lab examples/character-parts-lab
  ```
