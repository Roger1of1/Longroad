# Open animation tools: what to adopt for the action bench

30 October 2026. Branch `claude/anim-research`, from `claude/animation` at `154e23a`. This is research. Nothing here is an adopted
change, and no code changed. Roger asked to keep building the animation creation bench (动画骨架创造台) and the action skeleton
before the illustrator's step 2 parts arrive, "参考 github 一些已有项目". This survey compares the open and well-documented tools
with what we have, then ranks what to take from them. We take concepts only (see section 4).

**What we have** (from [the handoff](../handoffs/figure-animation.md), the [lab README](../../examples/character-parts-lab/README.md)
and [`FORMAT.md`](../../examples/character-parts-lab/clips/FORMAT.md)):

- **Rig** (`lab/rig.js`): a procedural walk, analytic two-bone IK with soft reach, damped springs at 240 Hz, and curve bending.
- **Clip format v1 and its JS player:**
  - two tracks (`body`, `gesture`), override or additive, with masks, fades, held loops and `exit.next` chains;
  - IK targets in five spaces, with pins that capture a position;
  - part swaps, named draw orders and events;
  - breathing, blinks and follow-through added automatically.
- **Editor** (`lab/editor.html`):
  - a channel timeline, FK and IK posing, and keys set on every drag (always auto-key);
  - easing presets with one Bézier per segment, and a channel graph you can look at but not edit;
  - onion skin of the previous and next key, copy and paste of a pose, and a reference video;
  - undo, and a scene preview.
- **Swift:** `FigureRig` ports the walk. The clip player is not ported yet.

**Method and limits.** Every page listed in section 5 was opened in this session. The cloud session could not reach the
official doc sites of Spine (esotericsoftware.com), Rive (rive.app), Godot (docs.godotengine.org) and three.js (threejs.org).
So the other sources are:

- **Rive and Godot:** their documentation repositories on GitHub.
- **three.js:** the JSDoc in its MIT source.
- **Blender:** the UI description strings in its GPL source. They were read for terms only.
- **Spine:** only the Runtimes licence text was opened. **The Spine concepts below come from Spine's public user guide as known
  before this session and were not re-checked here.** They are marked † (a dagger). To check them, allow esotericsoftware.com
  in the session's network settings.
- **Spine Runtimes source:** not opened, and that includes ports and mirrors of it.

## 1. The tools

Where: **rig** (`rig.js`, rig data), **player** (`createActionPlayer`), **format** (`FORMAT.md`, `clip.schema.json`), **editor**
(`editor.html`), **Swift** (`FigureRig` and the coming clip player), **tools** (Node and Mac scripts).

| Tool | Licence | What it does well | What we should adopt (concept) | Where |
| --- | --- | --- | --- | --- |
| **DragonBones** (DragonBonesJS runtime; the editor is now LoongBones) | MIT (runtime) | Armature, slots, display swap. Animation states sit on **layers**: higher layers take weight first, and lower ones get what is left. **Groups** with fade-out modes (same layer, same group, both, all). Per-state **bone masks** (with children). A **`displayControl`** flag says which state may swap slot displays. `resetToPose` off for layering. | Make "who decides swaps" an explicit per-clip flag instead of only "the top instance at weight ≥ 0.5". Masks that can include child bones. Groups as a lighter alternative to a third track, if face clips need one later. | player, format |
| **Spine** (concepts only) | Editor commercial. Runtimes under the Spine Runtimes License: every user must hold a Spine Editor licence. | † Skeleton → **slots** (one visible attachment each, and the draw order) → **attachments** (region, mesh, point, path, clipping). **Skins** map a slot and a name to an attachment, can be combined, and can carry their own bones and constraints. **Constraints:** IK (1–2 bones, mix, softness, bend direction), transform, path, and in 4.2 **physics** (inertia, strength, damping, mass, wind, gravity, keyable mix, reset). **AnimationState:** numbered tracks, mix durations per pair, alpha, additive tracks, empty animations to mix out, a queue with delays, listener events, thresholds for attachments, draw order and events during a mix. **Editor:** dopesheet, graph, ghosting, auto key, and a preview that tests mixes. | Our player already follows AnimationState. Keep it. Take **skins** for the P3 bodies. Take a **transform constraint** for the v2 shoulder cap (`cap0` = chest + 0.5 × upper arm). Take a **physics table with a keyable mix** and a reset. Take a **mix preview panel** in the editor. | player, rig, format, editor, Swift |
| **Rive** | Runtime MIT (`rive-runtime`). The editor is proprietary. The docs repository states no licence. | A state machine with layers that play at once (the lower layer in the list wins). Entry, Any and Exit states. 1D and additive blend states. Transitions have conditions, a duration, an **exit time**, an interruptible flag, and a **randomised weighted exit**. Listeners turn pointer and other events into actions. Inputs (boolean, number, trigger) are now deprecated in favour of data binding to view-model properties. | A small data-driven **director**: conditions on the app's state, exit time, an interruptible flag, and weighted random idles. Bind it to typed app state, not loose inputs (Rive's own lesson). No graph UI. | player (director), Swift |
| **Godot** (Skeleton2D, AnimationPlayer, AnimationTree) | MIT. Docs CC BY 3.0; class reference MIT. | Skeleton2D and Bone2D with a **rest pose**. Polygon2D weights. Track **update modes**: continuous, discrete, **capture** (blend from the current value to the first key). A RESET track. **AnimationTree:** Blend2/3 with filters, OneShot, TimeScale, 1D/2D blend spaces. A state machine with switch modes (immediate, sync, at end) and **`travel()`** (shortest path through intermediate states). **SkeletonModification2D:** FABRIK, CCD with angle limits, **Jiggle** (stiffness, mass, damping, gravity, per-joint overrides, reset). Editor: insert keys for the selected bones with loc/rot/scale toggles ("keep only rot" for cutout), onion skin past and future. | **`travel()`** routing between postures (stand → seated through `sit_down`). **Joint angle limits** in the rig. **Jiggle-style per-bone settings.** Key-type toggles when keying. | player, rig, editor, Swift |
| **three.js** AnimationMixer | MIT | Per-action weight, `timeScale`, fade in and out. Crossfade **with warp** (the two clips' speeds meet during the fade). `halt`, `syncWith`. **Additive clips relative to a reference frame** (`makeClipAdditive`). `zeroSlopeAtStart/End`. Ping-pong loops. | An **additive reference pose**: author in absolute values and store or apply the difference. A per-instance `timeScale` in the player API. Warp or phase-sync later, for a cyclic gesture over the walk. | format, player, Swift |
| **Theatre.js** | `@theatre/core` Apache-2.0. **`@theatre/studio` (the editor) AGPL-3.0.** The brief said Apache-2.0 only. | Sequence editor with a dope sheet. **Changing a value while sequencing creates a key** (auto-key). A curve popover with draggable handles. A graph editor for fine-tuning. | Auto-key that is always on and plain to see. Summary (aggregate) key rows. A curve-preset popover. UX ideas only. | editor |
| **OpenToonz** | Modified BSD. The manual repository states no licence. | **Skeleton tool:** Build, Animate and IK modes that key automatically. **Pinned centres**, either kept over a frame range or temporary (shift-click while posing). Hooks. Swapping drawings from a label on the figure. **Plastic tool:** mesh, rigidity painting, per-vertex stacking order, **Global Key** (key every vertex). | **Temporary pins while posing** (hold the shoulder while dragging the hand), separate from the clip's IK. Swap attachments from a handle on the figure. Global key versus keying only what changed. | editor |
| **Synfig** | GPL-3.0. Docs CC BY-SA 4.0. | Skeleton layer: bones with a width and a tip width that set their influence, and automatic weights with "Link to Skeleton". A Skeleton Deformation layer (a raster grid mesh). Reset Pose. | Little that is new. Bone-width influence is a way to weight the short v2 pelvis/chest overlap blend. | rig |
| **Blender** (graph editor, NLA, Grease Pencil, COA Tools) | GPL-3.0. COA Tools GPL-3.0. | **F-curves:** handle types, easing, Back amount, Elastic amplitude and period, and modifiers (**Noise**: scale, strength, phase as a seed, depth; Cycles; Stepped). **Motion paths:** a range around the current frame or the keys, frame numbers, keys highlighted, a step. **NLA strips:** Replace, Combine, Add, Subtract, Multiply; influence; blend in and out; auto blend; Hold or Nothing outside the strip; repeat, scale, reverse. **Grease Pencil onion skin:** by keys, frames or selection; a fade; colours before and after; the loop start shown. **COA Tools:** PSD → sprites → armature, with a JSON export. | **Motion paths** with frame ticks. NLA as the mental model for our tracks: override = Replace, additive = Add, fades = blend in and out, and our hold rule = Hold. A **Noise layer** for idles. Overshoot easing with an amount. Fading, tinted ghosts. | editor, player |
| **Live2D Cubism** | Framework: Live2D Open Software License. Core: proprietary. Businesses above ¥10M revenue need a Cubism SDK Release License. The spec repository shows no licence. | Parameters blended by motions with per-motion and **per-curve fades**. **Expressions** blend with Add, Multiply or Overwrite. **pose3:** one part of a group shown at a time, with **linked parts** and a fade-in. **physics3:** inputs (source, weight, reflect) drive chains of pendulums (mobility, delay, acceleration, radius), which drive outputs; normalisation; gravity and wind; a fixed physics fps. EyeBlink and LipSync parameter groups. | **Linked swaps** (eye, brow and mouth change together). **Small additive face clips** (an expression) over any body clip. A physics table with normalised inputs and outputs. The route itself stays "not Live2D" (D-UI-16). | format, rig, player |
| **IK: FABRIK and CCD** | Algorithms from published papers (FABRIK: Aristidou and Lasenby, 2011). Caliko (Java, FABRIK) MIT. Godot's 2D solvers MIT. | FABRIK: forward and backward passes keep bone lengths, the motion looks natural, and a "magnet" can bias the solve. CCD: rotates one joint at a time towards the target, supports angle limits, and can look robotic. | **Keep analytic two-bone IK for the limbs** (exact, with no iterations). Use a **CCD-style spread with limits for look-at** over chest, neck and head. Use FABRIK only for chains of three or more bones (scarf, hair tufts, a cane), and later. | rig, Swift |
| **Secondary motion** (springs, verlet jiggle, Spine 4.2 physics) | (as above) | Godot Jiggle: per-joint stiffness, mass, damping and gravity, and a reset. Spine physics †: a keyable mix and a reset; it should run at 30–60 fps. Live2D: pendulum chains. | Keep our damped springs at 240 Hz substeps (deterministic). Move their constants into a **per-bone table**. Add a **keyable mix** per clip. Add a **reset** at posture switches and loop bakes. | rig, format, Swift |
| **Motion from video** (Apple Vision, MediaPipe) | Vision is a system framework. MediaPipe Apache-2.0. | **Vision:** 19 joints (head, arms, root, legs), with no hands, heels or toes. 3D request from macOS 14 / iOS 17. A newer Swift request from macOS 15 / iOS 18. **MediaPipe Pose:** 33 landmarks including heels, foot index and hand points. A visibility score per landmark. World landmarks in metres. Temporal smoothing. | **Stay with Vision** (owner rule). Borrow MediaPipe's ideas: smoothing weighted by visibility, metric world coordinates for the 3D path, then **key reduction** and **contact detection** to turn 30 fps samples into sparse, editable keys. | tools |
| **Principles in code** (arcs, spacing, anticipation, overshoot, idle noise) | — | Blender motion paths show arcs and spacing. Back and Elastic easing take amounts. The Noise modifier gives seeded, layered noise. | A spacing view (dots per frame on the path). Lints for arcs and kinks. Overshoot presets with an amount. A seeded low-frequency noise layer for holds. | editor, player |

## 2. Recommendations for the bench

Complexity: **S** is about a day in the lab, with tests. **M** is a few days, including the Swift parity it needs. **L** is a week
or more.

### Must-have now, before the parts arrive

1. **Slots, attachments and skins ready for the v2 parts (S–M; format, rig, editor, Swift).**
   - **Why:**
     - `clip.schema.json` lists the 20 v1 part names, so swap keys on `eye`, `mouth`, `pelvis`, `chest`, `shoulder_near` or
       `toe_*` would be rejected.
     - The [parts spec](../ui-artist/parts-v2-spec.md) section 6 sketches a different JSON shape (`attachments`, `drawOrder`
       moves) from FORMAT v1 (`swaps`, `order`).
   - **Do:**
     - Keep FORMAT's shape and take the spec's slot and attachment names (`eye@half`).
     - Check swap names against the art manifest, not a fixed enum.
     - Put an **alias table** in `parts.json` (`features@eyesHalf` → `eye@half`, `torso` → `chest`) so the five clips still play.
     - In the editor, list each slot's attachments with thumbnails, and swap from a handle on the figure (OpenToonz).
     - Treat the P3 bodies as **skins** (Spine, DragonBones): the same slots in one manifest per body. A skin may add a slot
       (`cane`).
2. **Settle format v1.1 before the Swift player port (S; format, player).**
   - **Why:** the port is next on the handoff's backlog, and Swift should implement one format, not two.
   - **Do:** take section 3's additions, then add parser and schema support and player tests. The editor UI for some of them
     comes under "next".
3. **Clip validation lints (S–M; editor, tools, later Swift tests).**
   - **Why:** we have structural checks and a play-to-end run. Most motion faults are not caught.
   - **Do:** add these lints, shown live in the editor's warning bar and run by `clip_check.js`:
     - a pinned foot that slides more than 0.5 px;
     - a foot or hand below the ground or the seat;
     - joint angles outside a limits table measured on the art (Godot's CCD limits);
     - an IK target beyond 0.99 of the limb for more than a few frames;
     - velocity kinks (reuse `check_motion.js`'s ratio);
     - a loop seam: value and slope at `loop.end` against `loop.start`;
     - a chain seam: the last pose against `exit.next`'s first pose and posture;
     - unknown slots or attachments;
     - a fade longer than half the clip;
     - a long clip with no `canInterrupt`;
     - keys off the 30 fps grid.
4. **Pose library with mirror (S–M; editor).**
   - **Why:** once the parts land, clips are built from key poses (contact, passing, seated, arms up, hand on head). Rebuilding
     them by hand each time is slow.
   - **Do:**
     - Keep named poses in `clips/poses.json`, with editor thumbnails.
     - Apply a pose to the selected bones only, with a 0–100 % blend.
     - **Mirror** swaps the near and far channels (side 0 ↔ 1). In this side view, mirroring gives the opposite phase of a
       pose. It also answers "which hand scratches".
     - With the v1 art the far arm is 27 % shorter, so mirrored arm poses only match once the v2 equal-length limbs arrive.
       Poses built on IK targets mirror better.
     - Facing left is a flip at draw time, not a mirror.
5. **Motion paths with spacing (S; editor).**
   - **Why:** Roger judges motion by eye ("要自然传神"). Arcs and spacing are the two principles a channel graph hides.
   - **Do:**
     - Draw the paths of the wrist, ankle, head top and hip over the clip, or over ±N frames (Blender's range options).
     - Put one dot per 30 fps frame, so spacing shows as dot distance. Keys are bigger dots, and frame numbers are optional.
     - Dragging the path itself comes later.
6. **Ghosting that serves chains (S; editor).**
   - **Why:** the onion skin shows only the previous and next key. Chains (`sit_down` → `sit_idle` → `stand_up`) fail at their
     seams.
   - **Do:**
     - A frames mode: every k-th frame, N before and after, fading with distance, tinted differently before and after (Blender
       Grease Pencil, Godot).
     - Ghost the previous clip's last frame and `exit.next`'s first frame.
     - An optional ghost of the stand pose.
7. **Dopesheet and retime tools (M; editor).**
   - **Why:** timing is where actions read as natural or mechanical. Today keys move one at a time on single rows.
   - **Do:**
     - Summary rows per group and per clip (Theatre.js aggregate rows), and box select across rows.
     - Scale the selected keys about the playhead, and insert or remove frames at the playhead (ripple).
     - **Stagger** the selected bones by 1–3 frames down a chain, for overlap (shoulder → elbow → wrist).
     - A breakdown slider: a new key at x % between its neighbours.
     - Key kinds (key, breakdown, hold) drawn differently.
     - Change the duration with an option to stretch the keys.
8. **Visible key mode (S; editor).**
   - **Why:** today every drag keys, which is right most of the time (OpenToonz Animate, Theatre.js) but adds unwanted channels.
   - **Do:**
     - "Key changed bones" (the default) or "key the whole pose" (OpenToonz Global Key).
     - Channel toggles such as rotation only (Godot's cutout advice).
     - A **scratch** mode that previews a pose without keying it until 打关键帧 (K) is pressed (Spine's auto key off †).
     - **Temporary pins while posing** (OpenToonz): hold the shoulder or the hip while dragging the hand.
9. **Safari and iPad pass (S–M; editor).**
   - **Why:** backlog item 7. The editor has run only in Chromium, and the illustrator works on an iPad.
   - **Do:**
     - Handles of 44 pt at least.
     - One finger poses, two fingers scrub and pan, and pinch zooms (already there).
     - A long press opens a key menu, and a two-finger tap undoes (Procreate's convention).
     - Pencil for precise joints.
     - No controls that only appear on hover.

### Next

1. **An editable graph editor (M; editor, format, Swift).**
   - Several channels overlaid. Drag keys in time and value.
   - **Tangent handles** stored as per-key slopes (section 3). Auto-clamped (today's monotone `smooth`), flat and broken
     tangents.
   - Overshoot presets with an amount (Blender's Back), and a velocity view next to the value curve.
   - It needs the v1.1 tangents so the curve you see is the one Swift plays.
2. **A director for the app's triggers (M; player, Swift).** See "Tracks or a state machine" below.
3. **A look-at constraint (M; rig, format, editor, Swift).**
   - The head (and later `eye@up`) aims at a point in a space (a bird, the sun, a passer-by).
   - The turn is spread over chest, neck and head with fixed shares and limits, a CCD-style spread like the walk's 35/45/20
     lean split.
   - Looking around is on Roger's list.
4. **A per-bone physics table (M; rig, format, editor, Swift).**
   - Move the follow-through, hair and scarf constants from `PLAYER_DEFAULTS` and `rig.js` into data. Each entry gets frequency,
     damping, gain and limit (Godot Jiggle, Spine physics †, Live2D pendulums).
   - A **keyable mix** per clip (a calmer scarf while seated).
   - A **reset** at posture switches and loop bakes. This also addresses the GIF loop jump (backlog 8).
   - Editor sliders.
5. **Additive layers with a reference pose, and face clips (S; format, player).**
   - Author additive clips in absolute values against `stand` or the clip's first frame (three.js reference frame).
   - First use: small face and expression clips (a yawn: `mouth@yawn`, `eye@closed`, a head tilt) over any body clip, with
     **linked swaps** (Live2D pose3 links).
6. **Seeded idle noise (S; player, Swift).**
   - A low-frequency layer (0.1–0.3 Hz, under 1°) on chest, neck and head, active only during holds and seated idles. Blender's
     Noise modifier (scale, strength, phase as the seed, depth).
   - Deterministic and off while walking. Keep it subtle, since Roger rejects mechanical motion.
7. **A mix preview panel (S–M; editor).**
   - Buttons that fire clips, `stop()`, `walk()` and `release()` while the scene preview runs, to test interrupts and
     transitions (Spine's Preview view †).
   - Show the track stack and its weights live.

### Later

1. **Editable motion paths (L; editor):** drag a frame's dot and solve the keys around it.
2. **Hand-to-prop targets (M; format, rig):** an IK space on a prop (P2 `cup`, `book`), a slot that follows a hand, and two-hand
   grips.
3. **Skins for the P3 bodies (M; rig, Swift):** per-body landmarks and bone lengths behind the same clips. Angles and IK spaces
   carry over.
4. **FABRIK chains (M; rig):** for scarf segments, hair tufts or a cane, if the springs fall short.
5. **Video → clip upgrades (M; tools):** run `extract_pose.swift` on a Mac first. Then add visibility-weighted smoothing,
   contact detection, key reduction, and the 3D path for the side.
6. **Phase-synced cyclic gestures over the walk (M; player):** three.js warp and `syncWith`, for example carrying a cup.
7. **Mesh deform keys (L; rig, format):** only if faces or hands need squash. The rig's curve bending covers the limbs.
8. **A visual state-machine editor (L; editor):** not needed while the director table stays small.

### Tracks or a state machine: which fits our triggers

Our triggers are few, discrete and rare: a focus session ends, a long seated stretch, a stop on the hill. They play over one
procedural walk.

- **Spine's AnimationState:** tracks, mixes and a queue. Our player already works this way, and a state machine would not
  replace it.
- **The Rive and Godot state machines:** a graph UI, which is more than we need.
- **What we need from them is their data:**
  - **Postures** as states: walk, stand, seated.
  - **Routes** through transition clips, like Godot's `travel()`.
  - **Rules:** a typed app event, conditions on posture or seat, a priority, a cooldown, and an exit time or the next
    `canInterrupt`.
  - **Weighted random idles,** like Rive's randomised exit.

So: keep the tracks and add a small, pure, seeded director that reads a table. The example below is illustrative only. When
actions play is Roger's call (handoff open question 2).

```json
{
  "routes": [ { "from": "stand", "to": "seated", "via": "sit_down" }, { "from": "seated", "to": "stand", "via": "stand_up" } ],
  "idles": { "seated": [ { "clip": "sit_idle", "weight": 3 }, { "clip": "look_around", "weight": 1 } ] },
  "rules": [
    { "on": "focusEnded", "when": { "posture": ["stand", "walk"] }, "play": "stretch", "cooldown": 1800 },
    { "on": "sittingLong", "when": { "posture": ["seated"] }, "play": "scratch_head", "priority": 1 }
  ]
}
```

## 3. Rig and clip format

### What FORMAT v1 lacks

| Concept | Who has it | v1 today | Smallest addition |
| --- | --- | --- | --- |
| Per-key tangents | Blender handles, Godot Bézier tracks, Theatre.js curves, Spine graph † | Automatic monotone Hermite, or one normalised Bézier per segment. No slopes the user controls across a key. | Optional `tin` and `tout` on a key (value per second) for `smooth` segments. If absent, the automatic tangent is used, as now. `tin ≠ tout` is a broken tangent. |
| v2 slots and attachments | Spine †, DragonBones, Live2D pose3 | A fixed enum of the 20 v1 parts in the schema | Swap keys are slot names checked against the art manifest. Aliases live in `parts.json`, not in clips. |
| Additive reference | three.js `makeClipAdditive`, Spine additive tracks † | Additive clips store deltas, with no reference stated | `layer.reference`: `"stand"` or `"start"`. Keys are absolute, and the player adds `clip − reference`. If absent, keys are deltas, as now. |
| Look-at | Godot LookAt, Spine transform constraint † | None | `ik.look`: `{ space, x, y, weight }`. Its shares and limits are rig data. |
| Physics mix | Spine physics mix †, Live2D physics weight | Secondary motion on or off for the whole player | `physics`: `{ hair, scarf, forearm, hand, head }`, each a weight-key track (0..1). The default is 1. |
| Weighted exits | Rive randomised exit | `exit.next` is one name or null | `exit.next` may also be `[{ name, weight }]`, drawn from the player's seeded RNG |
| Posture metadata | Godot state machine and `travel()` | Only `entry.locomotion` | `entry.posture` and `exit.posture` (`stand` or `seated`), for the director's routes and the chain-seam lint |
| Linked swaps | Live2D pose3 `Link` | Each part keyed alone | None in the format: links (`eye` → `brow`) go in `parts.json` |
| Swap ownership | DragonBones `displayControl` | The top instance at weight ≥ 0.5 decides | Optional `layer.swaps`: `true` or `false` (default true). A gesture can then move an arm without touching the face. |

**Versioning.** FORMAT says readers reject unknown keys, so any new key means a new `version`. Ship all of the above as one bump:
"v1.1" is written `"version": 2`.

- Readers accept 1 and 2.
- The editor writes 1 when a clip uses none of the new keys, so the five clips stay byte-identical.
- Do it before the Swift port.

### Rig changes (data, not clips)

- **Transform constraint for the shoulder cap.** Spine † and Godot RemoteTransform2D. `cap0` follows the chest plus a gain
  (0.5 to start) of the upper arm's angle, as the [parts spec](../ui-artist/parts-v2-spec.md) section 5 describes. Make it a
  named constraint in rig data with a gain, so the editor can tune it.
- **Joint limits** per bone. They are used by the lints, by the editor's FK drag (soft clamp) and by look-at.
- **Physics table and reset** (next, item 4).
- **Skins** (later, item 3): `bodies/<name>/parts.json` and its landmarks, with the same slots.
- **Swaps stay instant.** A cross-dissolve (Live2D pose3 `FadeInTime`) suits Live2D's soft art. At 30 fps an instant swap reads
  better for blinks. Revisit for hands only if they pop.

## 4. Licence notes: what we must not copy

- **Owner rule.** No third-party code in the repository or the app, MIT included. Ideas, published algorithms (FABRIK, CCD,
  Hermite and Bézier curves) and format concepts are fine. Write our own code from our own spec.
- **Spine.**
  - Never open or copy the Spine Runtimes, including ports and generated API docs: npm and unpkg `spine-*` packages, the
    `spine2d` crate, and pub.dev's `spine_flutter` docs.
  - Their licence requires every user to hold a Spine Editor licence, and it points to a section of the Editor licence that was
    not opened here.
  - Use the user guide for concepts only.
  - The Photoshop export script (`spine-scripts`) is BSD-3 and separate from the runtimes. Its layer-tag idea is fine; its code
    is not to be copied.
- **Theatre.js.** The studio, where the sequence and graph editors live, is **AGPL-3.0** with a network-use clause. Copy nothing
  from it, not even small UI snippets.
- **GPL.** Blender, COA Tools and Synfig: no code. Blender's strings were read for terms only.
- **Docs under CC.** Godot's docs are CC BY 3.0 and Synfig's are CC BY-SA 4.0. Paraphrase, and do not paste their text or images
  into the repository (BY-SA would bind our docs).
- **Live2D.**
  - The framework is under the Open Software License, the Core is proprietary, and a release licence is required above ¥10M
    revenue.
  - CubismSpecs shows no licence, so treat it as all rights reserved.
  - Concepts only. Do not copy parameter-ID lists or spec text.
- **Rive.** The runtime is MIT, the docs repository shows no licence, and the `.riv` format is Rive's. Concepts only.
- **MediaPipe.** Apache-2.0. It is still third-party, so it stays out of the repository, the app and committed tools. Its model
  files' terms were not checked.
- **Apple Vision** is a system framework and is already used by `tools/extract_pose.swift`.
- **Assets.** Use no sample characters, rigs or art from any of these projects in our tests or reviews.

## 5. Sources (URLs opened in this session)

DragonBones

- https://github.com/DragonBones/DragonBonesJS
- https://raw.githubusercontent.com/DragonBones/DragonBonesJS/master/README.md
- https://raw.githubusercontent.com/DragonBones/DragonBonesJS/master/LICENSE
- https://github.com/DragonBones/DragonBonesJS/tree/master/DragonBones/src/dragonBones/animation
- https://raw.githubusercontent.com/DragonBones/DragonBonesJS/master/DragonBones/src/dragonBones/animation/Animation.ts (doc comments)
- https://raw.githubusercontent.com/DragonBones/DragonBonesJS/master/DragonBones/src/dragonBones/animation/AnimationState.ts (doc comments)

Spine (licence and the export scripts only; no runtime source)

- https://raw.githubusercontent.com/EsotericSoftware/spine-runtimes/4.2/LICENSE
- https://github.com/EsotericSoftware/spine-scripts
- https://github.com/EsotericSoftware/spine-scripts/tree/master/photoshop
- https://raw.githubusercontent.com/EsotericSoftware/spine-scripts/master/photoshop/LICENSE

Rive

- https://github.com/rive-app/rive-runtime
- https://raw.githubusercontent.com/rive-app/rive-runtime/main/LICENSE
- https://github.com/rive-app/rive-docs
- https://raw.githubusercontent.com/rive-app/rive-docs/main/editor/state-machine/state-machine.mdx
- https://raw.githubusercontent.com/rive-app/rive-docs/main/editor/state-machine/states.mdx
- https://raw.githubusercontent.com/rive-app/rive-docs/main/editor/state-machine/layers.mdx
- https://raw.githubusercontent.com/rive-app/rive-docs/main/editor/state-machine/transitions.mdx
- https://raw.githubusercontent.com/rive-app/rive-docs/main/editor/state-machine/listeners.mdx
- https://raw.githubusercontent.com/rive-app/rive-docs/main/editor/state-machine/inputs.mdx

Godot

- https://raw.githubusercontent.com/godotengine/godot/master/LICENSE.txt
- https://github.com/godotengine/godot-docs
- https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/animation/introduction.rst
- https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/animation/animation_tree.rst
- https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/animation/2d_skeletons.rst
- https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/animation/cutout_animation.rst
- https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/SkeletonModification2DFABRIK.xml
- https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/SkeletonModification2DCCDIK.xml
- https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/SkeletonModification2DJiggle.xml

three.js

- https://raw.githubusercontent.com/mrdoob/three.js/dev/src/animation/AnimationAction.js (JSDoc)
- https://raw.githubusercontent.com/mrdoob/three.js/dev/src/animation/AnimationUtils.js (JSDoc)
- https://raw.githubusercontent.com/mrdoob/three.js/dev/LICENSE

Theatre.js

- https://github.com/theatre-js/theatre
- https://raw.githubusercontent.com/theatre-js/theatre/main/README.md
- https://raw.githubusercontent.com/theatre-js/theatre/main/LICENSE
- https://github.com/theatre-js/theatre-docs/
- https://github.com/theatre-js/theatre-docs/tree/main/docs
- https://raw.githubusercontent.com/theatre-js/theatre-docs/main/docs/getting-started/basics/README.md

OpenToonz and Synfig

- https://github.com/opentoonz/opentoonz
- https://github.com/opentoonz/opentoonz_docs
- https://github.com/opentoonz/opentoonz_docs/tree/master/source
- https://raw.githubusercontent.com/opentoonz/opentoonz_docs/master/source/creating_cutout_animation.rst
- https://raw.githubusercontent.com/opentoonz/opentoonz_docs/master/source/create_animations_using_plastic_tool.rst
- https://github.com/synfig/synfig
- https://github.com/synfig/synfig-docs
- https://raw.githubusercontent.com/synfig/synfig-docs/master/source/layers/skeleton.rst
- https://raw.githubusercontent.com/synfig/synfig-docs/master/source/layers/skeleton_deformation.rst

Blender (UI strings, for terms only)

- https://github.com/blender/blender
- https://raw.githubusercontent.com/blender/blender/main/source/blender/makesrna/intern/rna_nla.cc
- https://raw.githubusercontent.com/blender/blender/main/source/blender/makesrna/intern/rna_fcurve.cc
- https://raw.githubusercontent.com/blender/blender/main/source/blender/makesrna/intern/rna_animviz.cc
- https://raw.githubusercontent.com/blender/blender/main/source/blender/makesrna/intern/rna_grease_pencil.cc
- https://github.com/ndee85/coa_tools

Live2D Cubism

- https://github.com/Live2D/CubismWebFramework
- https://raw.githubusercontent.com/Live2D/CubismWebFramework/develop/README.md
- https://raw.githubusercontent.com/Live2D/CubismWebFramework/develop/LICENSE.md
- https://github.com/Live2D/CubismSpecs
- https://raw.githubusercontent.com/Live2D/CubismSpecs/master/FileFormats/physics3.json.md
- https://raw.githubusercontent.com/Live2D/CubismSpecs/master/FileFormats/motion3.json.md
- https://raw.githubusercontent.com/Live2D/CubismSpecs/master/FileFormats/exp3.json.md
- https://raw.githubusercontent.com/Live2D/CubismSpecs/master/FileFormats/pose3.json.md
- https://raw.githubusercontent.com/Live2D/CubismSpecs/master/FileFormats/model3.json.md

IK

- https://github.com/FedUni/caliko (cites Aristidou and Lasenby, "FABRIK", *Graphical Models* 73(5), 2011)
- The Godot FABRIK and CCDIK class references above

Motion from video

- https://developer.apple.com/tutorials/data/documentation/vision/vndetecthumanbodyposerequest.json
- https://developer.apple.com/tutorials/data/documentation/vision/vndetecthumanbodypose3drequest.json
- https://developer.apple.com/tutorials/data/documentation/vision/detecthumanbodyposerequest.json
- https://developer.apple.com/tutorials/data/documentation/vision/vnhumanbodyposeobservation/jointname.json
- https://github.com/google-ai-edge/mediapipe/blob/master/docs/solutions/pose.md
- https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/LICENSE
- https://raw.githubusercontent.com/google-ai-edge/mediapipe/master/mediapipe/python/solutions/pose.py (landmark names only)

Not reachable from this session: the host did not resolve, so these pages need the host allowed to be checked.

- Spine: https://esotericsoftware.com/spine-applying-animations and https://esotericsoftware.com/spine-runtimes-license
- Rive: https://rive.app/docs/editor/state-machine/state-machine (read from rive-docs instead)
- Godot: https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html (read from godot-docs instead)
- three.js: https://threejs.org/docs/#api/en/animation/AnimationAction (read from the JSDoc instead)
