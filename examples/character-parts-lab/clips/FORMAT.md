# Action clip format, versions 1 to 5

Keyframed actions for the illustrator's figure (sit down, scratch the head, stretch, and later look around, yawn, drink, wave,
read), layered over the procedural walk and stand. This file is the contract: `lab/rig.js` (`parseClip`, `sampleClip`,
`createActionPlayer`) implements it in JavaScript for the lab, the editor and the review pages, and `FigureRig`'s
`FigureClip` and `FigureActionPlayer` implement the same rules in Swift. [`clip.schema.json`](clip.schema.json) is the JSON
Schema; `node tools/clip_check.js` checks every clip against the schema and the player's own parser and plays it to the end.

Status: version 1 on `claude/action-editor`, 28 October 2026; version 2 (additive, "v1.1": every version 1 file reads as before)
with rig v2 on `claude/rig-v2`, 30 October 2026 ([Version 2](#version-2-what-it-adds)); version 3 (feet by stance and relative foot
targets, so a clip moves a foot from wherever it stands) on `claude/feet-relative`, 30 October 2026
([Version 3](#version-3-what-it-adds)); version 4 (cyclic loops, so a held loop does not stop at its seam) on `claude/smooth-core`,
1 November 2026 ([Version 4](#version-4-what-it-adds)); version 5 (corrective deformations of her painted parts, fitted to the
illustrator's sketch of a key pose and keyed like any channel) on `claude/keypose-fit`, 2 November 2026, in both players since
3 November 2026 ([Version 5](#version-5-what-it-adds)). The Swift player (`FigureRig`'s `FigureActionPlayer`) reads versions 1 and 2 since
`claude/player-v2`, version 3 since `claude/feet-relative`, version 4 since `claude/smooth-core` and version 5 since 3 November
2026, matching the JS one within 0.01 px on golden frames and stills
(`tools/figure-rig/export_clip_poses.js`, `Tests/FigureRigTests/ClipGoldenTests.swift`); since `claude/animation-main` (31 October
2026) it is the app's only player. In the app, Release plays one clip: the stretch at a focus session's end, the version 1
stretch Roger approved on `main` (`Sources/SceneRendering/Resources/figure-clip-stretch.json`, the frozen copy in
`tools/fixtures/clips-v1/`); DEBUG launch arguments play any bundled clip.

## Units and coordinates

- **Space**: the rig's lab space. 1 unit = 240 PSD px (about the thigh); x points the way the figure faces (to the right on
  screen), y points up. The ground is the line y = x · tan(slope) through the origin. The Swift port works in the same space
  internally (`LabJoints`) and converts to PSD px at the end.
- **Angles**: degrees. **Time**: seconds. Keys sit on the clip's `fps` grid (30), but sampling is continuous.
- **Sides**: 0 = near (towards the viewer; the parts named `_near`), 1 = far. Facing right, the near side is the figure's right.

## A clip file

One JSON object per file, `clips/<name>.json`. Unknown keys are errors (a reader rejects them rather than guess).

| Key | Default | Meaning |
| --- | --- | --- |
| `format`, `version` | required | `"longroad-clip"`, and `1`, `2`, `3`, `4` or `5`: the lowest version that has every key the file uses (version 2 keys are marked **v2** below, version 3 keys **v3**, version 4 keys **v4**, version 5 keys **v5**; [Versioning](#versioning)). |
| `name` | required | `lower_snake_case`; the file name. |
| `title`, `note` | | Chinese title for people; a note for the next animator. |
| `duration` | required | Seconds. |
| `fps` | 30 | The authoring grid. |
| `loop` | `null` | `{ start, end }` with `0 ≤ start < end ≤ duration`: while the clip is held, time wraps from `end` to `start`. **v4** `cyclic` (`true` or `false`, default `false`): the keys at `start` and `end` are one key across the wrap ([Cyclic loops](#cyclic-loops-v4)). |
| `layer` | | `track` (`body` or `gesture`, default `body`), `mode` (`override` or `additive`, default `override`), `mask` (bone → weight 0..1; default every bone with keys, at 1); **v2** `reference` (additive clips: `stand` or `start`, [Layering](#layering)). |
| `fade` | `{ in: 0.3, out: 0.3 }` | Crossfade seconds into the clip and out of it. |
| `overlap` | `0` | **v4**: 0 to 4: the neck, the head, the forearms and the hands sampled later down each chain ([Overlap](#overlap-v4)). |
| `entry` | `{ locomotion: "stand" }` | `stand`: the player stops the walk on a foot plant before the clip starts. `any`: it may start over the walk. **v2** `posture`: `stand` or `seated`, the posture the clip starts from (for routes and the chain-seam lint; the player does not read it). |
| `exit` | `{ next: null }` | The clip that follows (crossfaded with its `fade.in`), or `null` to fade back to the stand. **v2**: `next` may be a weighted list `[{ name, weight > 0 }]`, drawn when the clip starts ([Player](#player)); `posture` as in `entry`, the posture it ends in. |
| `stage` | `{ slope: 0, seat: null }` | The ground and seat the clip was authored on (editor, previews). `seat` = `{ x, height, depth }` relative to where the clip starts; a player whose scene has no seat uses it. |
| `bones` | `{}` | Bone channels (below). |
| `ik` | `{}` | IK targets (below). |
| `swaps`, `order` | `{}`, `[]` | Part swaps and draw order (below). |
| `events` | `[]` | `{ t, name, data? }`, times not decreasing. |
| `pins` | none | **v2**: foot locks, `{ foot0?, foot1? }`, key tracks 0..1 ([Player](#player)); **v3** also `footFront`, `footBack` ([Feet](#feet-by-stance-and-relative-foot-targets-v3)). |
| `springs` | none | **v2**: spring settings while the clip plays, `{ <spring>: { field: number, mix?: keys } }` ([Springs](#springs-v2)). |
| `deform` | none | **v5**: corrective deformations of her painted parts, `{ <part>: { box, lattice, shapes, weight } }` ([Deform](#deform-v5)). |

A reader fills in the version 1 defaults; it does not add version 2 keys, so a version 1 file stays version 1 when written back.

## Skeleton: bones and channels

Each bone has one channel `rot`, except `root`, `hip`, `shoulder0` and `shoulder1`, which have `x` and `y`. Every value is
**absolute in its parent's frame**, so the walk's and the stand's poses decompose exactly into the same channels
(`kin.decompose`) and a clip blends with them bone by bone. Zero is shown with the standing pose's value (`stand`) for scale.

| Bone | Channel | Zero, and the positive direction | Parent | Stand |
| --- | --- | --- | --- | --- |
| `root` | `x`, `y` | The figure's ground point: `x` along the level from the clip's anchor (where it started), + forward; `y` lift off the ground. | world | 0, 0 |
| `hip` | `x`, `y` | The hip joint from the root: `x` + forward; `y` height above the ground line at `root.x`. | root | 0, 2.08 |
| `pelvis` | `rot` | Hip → mid-spine from straight up, + leaning forward. | world | 0 |
| `chest` | `rot` | Mid-spine → neck base, + bending forward. | pelvis | 0 |
| `neck` | `rot` | Neck base → head base, + forward. | chest | 0 |
| `head` | `rot` | The head's axis, + forward (chin down). | neck | −3 |
| `shoulder0/1` | `x`, `y` | Offset of the shoulder from its rest point in the chest's frame: `x` + forward, `y` + up along the chest (a shrug). | chest | 0, 0 |
| `uarm0/1` | `rot` | Shoulder → elbow from the chest's downward axis, + raised forward (180 = straight up along the chest). | chest | 4 / −3 |
| `farm0/1` | `rot` | Elbow flexion, + the forearm folds forward. Negative values are the 2-D projection of an elbow pointing back. | uarm | 10 / 8 |
| `hand0/1` | `rot` | Wrist, + bending the way the elbow folds. | farm | 6 |
| `thigh0/1` | `rot` | Hip → knee from straight down, + forward. Relative to the world, not the pelvis (the pelvis bone is the lower spine). | world | 18 / 10 |
| `shin0/1` | `rot` | Knee flexion, + the shin folds back. | thigh | 24 / 26 |
| `foot0/1` | `rot` | The sole against the line square to the shin, + toes up. | shin | 6 / 16 |
| `toe0/1` | `rot` | Toe bend from the sole, + up. | foot | 0 |

Forward kinematics (`kin.fk`), with `up(a, L) = (L sin a, L cos a)` and `down(a, L) = (L sin a, −L cos a)`:

```text
hip      = (root.x + hip.x, ground(root.x) + root.y + hip.y)
l1 = pelvis, l2 = l1 + chest, l3 = l2 + neck, headAngle = l3 + head
spineMid = hip + up(l1, PELVIS); neck = spineMid + up(l2, CHEST); headBase = neck + up(l3, NECK); head = headBase + up(headAngle, HEADL)
knee_i   = hip + down(thigh_i, THIGH); ankle_i = knee_i + down(thigh_i - shin_i, SHIN); pitch_i = thigh_i - shin_i + foot_i
shoulder_i = the chest frame's rest shoulder point + (y along the chest, -x along the chest's backward normal)
a0 = uarm_i - l2; elbow_i = shoulder_i + down(a0, UARM_i); wrist_i = elbow_i + down(a0 + farm_i, FARM_i); hand_i = wrist_i + down(a0 + farm_i + hand_i, 0.2)
```

The lengths are measured on the art (`rig.consts`, `kin.ARM`): PELVIS 0.881, CHEST 0.993, NECK 0.253, HEADL 0.25, THIGH 1, SHIN
0.927, near arm 0.838 + 0.906, far arm 0.646 + 0.631 (the far arm is drawn foreshortened).

**Rig v2 joints** (no new channels; the step 2 parts, [`parts-v2-spec.md`](../../../docs/ui-artist/parts-v2-spec.md) section 5):

- **Waist**: `spineMid` is the joint between `pelvis` and `chest`; the lean splits hip / waist / neck (35 / 45 / 20 %). With the v2
  parts, `pelvis` and `chest` are drawn rigid on their bones with a blend of ±0.06 units across the waist, so `chest.rot` turns the
  chest over the pelvis. PELVIS is 0.47 of hip → neck base until a `waist` landmark arrives with the step 2 art.
- **Shoulder cap** `cap0` (derived, not keyable): at the near shoulder, turned by the chest's turn plus `capGain` (0.5) of the upper
  arm's turn against the chest, both from the drawn pose: `turn = −(chestAxis − REST_CHEST) + 0.5 · (uarm0.rot − REST_UARM0)`, the
  arm's angle read in [−100°, 260°).
- **Toes**: `toe0/1.rot` bends the toe part (`toe_near`, `toe_far`) at the ball once the toe split exists (the ball at the
  `ballN`/`ballF` landmarks, else 0.75 of the foot); without it the shoe creases there, as in version 1.
- **Hair tufts** `tuft0` (back), `tuft1` (front) (derived): the head's frame, then a spring's turn about each tuft's root.

## Keys and easing

A numeric channel is an array of keys `{ t, v, ease? }`, `t` strictly increasing within `0..duration`. Its value at time `t`:
the first key's value before it, the last key's after it, and between keys `a` and `b` the **outgoing** key's easing, with
`u = (t − a.t) / (b.t − a.t)`:

- `smooth` (the default when `ease` is absent): a cubic Hermite through both values with tangents `m_a · h` and `m_b · h`
  (`h = b.t − a.t`). A key's tangent `m_j` (value per second) is 0 at the first and the last key and where the neighbours'
  slopes `d_l = (v_j − v_{j−1}) / (t_j − t_{j−1})` and `d_r` have opposite signs or one is zero (a turning point: slow in and slow
  out); otherwise `(v_{j+1} − v_{j−1}) / (t_{j+1} − t_{j−1})`, limited to `3 · min(|d_l|, |d_r|)`, so a segment never overshoots
  its keys. Motion passes smoothly through a breakdown key.
- **v2**: a key's own slopes `tin` and `tout` (value per second) replace the automatic tangent: a `smooth` segment from key `a` to
  key `b` uses `m_a = a.tout` and `m_b = b.tin` where given, the automatic tangents otherwise. `tin` ≠ `tout` is a broken tangent; a
  key with neither behaves as in version 1. Other easings ignore them. A user's slopes may overshoot.
- `linear`, `hold` (the value stays until the next key).
- A cubic Bézier `[x1, y1, x2, y2]` in the CSS convention (x1 and x2 in 0..1; y may leave 0..1 to overshoot):
  `v = a.v + (b.v − a.v) · y(s)` where `x(s) = u`. Solve by up to 8 Newton steps from `s = u` (clamped to 0..1, stopping when
  `|x′| < 1e-6`); if `|x(s) − u| > 1e-7` after that, 50 bisection steps on 0..1. Named Béziers: `in` (0.42, 0, 1, 1), `out` (0, 0,
  0.58, 1), `inOut` (0.42, 0, 0.58, 1), `backIn` (0.36, 0, 0.66, −0.56), `backOut` (0.34, 1.56, 0.64, 1), `backInOut` (0.68, −0.6,
  0.32, 1.6).

Angles interpolate as plain numbers (no wrapping): 170 → 200 turns 30°, not 330°.

### Cyclic loops (v4)

The automatic tangent is 0 at a channel's first and last key, so a loop whose keys sit at `loop.start` and `loop.end` comes to rest
at every wrap: in `sit_idle` every channel that moves stopped there, and the figure froze for a moment each 3.2 s; in
`hands_on_knees` (an inner loop) the channels arrived at `loop.end` at rest and left `loop.start` at speed, a velocity break each
wrap. With `loop.cyclic: true`, the key at `loop.start` and the key at `loop.end` (whose values the loop lint holds equal) are one
key across the wrap. Both take the tangent

```text
m = (v_next − v_prev) / ((t_next − loop.start) + (loop.end − t_prev))
```

where `prev` is the last key before `loop.end` and `next` the first key after `loop.start`, with the usual rules across the seam:
`m = 0` where `d_l = (v_end − v_prev) / (loop.end − t_prev)` and `d_r = (v_next − v_start) / (t_next − loop.start)` have opposite
signs or one is zero (a turning point at the seam), and `|m|` limited to `3 · min(|d_l|, |d_r|)`. So the entry into the loop (the
segment that arrives at `loop.start` in an inner loop), the wrap and the exit after `release()` all pass the seam at one speed (C1).
It applies to every numeric channel of the clip (bones, IK channels and weights, `pins`, a spring's `mix`); a key's own `tin` or
`tout` still wins; a channel without a key at both ends keeps the ordinary rule; other keys are unchanged. Readers pass the seam
where they sample (`sampleKeys(keys, t, clipSeam(c))` in `lab/rig.js`, `FigureClip.value(of:at:seam:)` in Swift), so the file
keeps no derived slopes. A cyclic loop that ends at the clip's `duration` keeps wrapping after `release()` while it fades out (its
seam keys carry speed; stopped at the clip's end it would stop at once), without a `loopStart` event; an inner one plays on to its
end as before. `clip_check.js` warns when every channel that moves inside a loop comes to rest at its seam.

Step tracks (swaps, order) hold the value of the last key at or before `t`, and `null` before the first key.

### Overlap (v4)

`overlap` (a number, 0 to 4; absent or 0: none) is the animator's "successive breaking of joints" done by the player: a masked
bone's channels are sampled at `t − lag × overlap`, with `lag` growing down each chain: the neck 0.02 s, the head 0.04 s, a forearm
0.03 s, a hand 0.06 s (the chest, the upper arms, the spine, the legs and the root lead: 0). Where an IK target takes the limb over
(`hand0` the near arm, `hand1` the far arm, `look` the neck and the head), the lag gives way by the target's weight
(`lag × overlap × (1 − weight)`), so contacts hold and nothing jumps as a target fades in or out. In a held loop that has wrapped, a
lagging time inside the loop wraps too. The clip's last pose arrives that much later (the lagging bones are still on their way when
the clip ends), which the fade covers. `OVERLAP_LAG` and `OVERLAP_IK` in `lab/rig.js` (`PlayableClip.overlapLag` and
`overlapIK` in Swift) hold the numbers; no clip in the library uses it yet.

## Layering

The pose is built from the bottom up:

1. **Locomotion**: the procedural walk (walk variant C, `walk-variants.json`) or stand, or a foot-plant transition between them
   (Player, below), decomposed into channels.
2. **Track `body`**, then **track `gesture`**. On each track, clip instances are composited in the order they started:
   - `override`: the instance's full pose is the pose below the track, with each keyed channel `c` of a masked bone replaced by
     `lerp(below[c], clip[c], mask[bone])`; then `pose = lerp(pose, full, w)` for every channel, `w` the instance's weight.
     A new instance crossfading in over an old one is therefore `(1 − w) · old + w · new`, and bones only the old one owned fade
     back to the pose below.
   - `additive`: `pose[c] += clip[c] · w · mask[bone]` for each keyed channel of a masked bone. **v2** with `layer.reference`, the
     keys are absolute values and the clip adds its difference: `pose[c] += (clip[c] − ref[c]) · w · mask[bone]`, `ref` the still
     stand's channel (`stand`) or the channel's value at time 0 (`start`); `root.x` then gets no anchor.
   - A channel is applied only if its bone is in the mask and it has keys; a masked bone without keys for a channel leaves that
     channel to the pose below.
3. Breathing, then the IK targets, then the secondary motion (Player).

An instance's weight is `smoother(fadeIn progress) · (1 − smoother(fadeOut progress))`, `smoother(x) = x³(6x² − 15x + 10)`.
When an override instance has fully faded in, the instances under it on its track are dropped; an additive instance drops nothing,
since it adds to what is under it (10 November 2026: before, `shift_weight` over a held `idle_breathe` dropped the breath in one
step as its fade in ended, a pop of about 57 PSD px). `root.x` keys are relative to the
instance's **anchor**: the composite pose's `root.x` when it started, minus the clip's own `root.x` at time 0, so chained clips
keep the figure where it is.

## IK targets

`ik.<effector>` = `{ space, x?, y?, roll?, weight }`, each channel a key track. Effectors:

| Effector | Target point | Channels | Spaces |
| --- | --- | --- | --- |
| `hand0`, `hand1` | The wrist. The hand keeps its angle to the forearm. | `x`, `y`, `weight` | `head`, `chest`, `root`, `ground`, `seat` |
| `foot0`, `foot1` | The **flat-heel point** (where the heel would touch if the sole were flat) and the `roll`: + toes up, turning about the heel; − heel up, turning about the ball with the toe staying flat. This is the walk's own stance model. | `x`, `y` (lift), `roll`, `weight`; **v3** option `relative` | `ground`, `root`, `seat` |
| **v3** `footFront`, `footBack` | As `foot0`/`foot1`, for the foot in front and the foot behind when the clip starts ([Feet](#feet-by-stance-and-relative-foot-targets-v3)). | as the feet | as the feet |
| `hip` | The hip joint. | `x`, `y`, `weight` | `seat`, `root`, `ground` |
| **v2** `look` | The head's gaze ([Look-at](#look-at-v2)). | `x`, `y`, `weight`; option `eyes` | `ground`, `root`, `seat`, `chest`, `pelvis`, `thigh0/1`, `shin0/1`, `farm0/1`, `hand0/1` |

**v2 hand targets**: the spaces also include the bone spaces `pelvis`, `neck`, `thigh0/1`, `shin0/1` and the other arm's `uarm`,
`farm` and `hand` (`hand0` may use `uarm1`, `farm1`, `hand1`; `hand1` the near ones); a channel `rot`, the hand's angle from
straight down (+ forward) as it would be with the space in its rest orientation (the drawn pose for bones and the head, level for
ground, root and seat), so the hand turns with the space; and an option `reach`: `wrist` (version 1: the wrist lands on the target)
or `hand` (the hand's end, 0.2 units past the wrist, lands on it; with `rot` the wrist is placed from it, without it the wrist is
found in four passes as the hand keeps its angle to the forearm). The hand's end is about the middle of the drawn hand, its palm:
the contact for a hand on a knee, the thigh, the head or the mouth. The drawn fingers reach further (`rig.consts.HAND_TIP`: 0.47
units past the wrist for the near hand, 0.44 for the far), so a hand meant to touch the ground or a seat with its fingertips wants
its target about 0.27 units higher than the surface; the lints warn when the drawn fingers go more than 12 PSD px into the ground
or the seat (`tools/clip_check.js`). And an option `fold`: `forward` or `back`, the elbow's side (the
forearm turned counter-clockwise from the upper arm, as a positive `farm.rot`, or clockwise), instead of the solution nearer the
FK elbow, which can flip in one step while the FK pose is ambiguous (an arm overhead). A hand target on a knee: `space: "thigh0"`, `y` 1.0. Hands are
solved in the order the clip lists them; a hand in the other arm's space reads that arm as solved so far. A hand target in a thigh's
or a shin's space (a hand resting on a leg) whose arm would throw its elbow more than 56 degrees back of straight down, more than 75
in front of it, or fold it sharper than 40 degrees is carried round the knee until it lies along the shin, then down the shin, the
least that holds those limits, as the hips come down (none from 1.7 lab units of hip height up on the reference, all of it under
0.5, scaled by the leg: since the merge, 17 November 2026, a standing figure's hands on its knees keep their targets) (`restingOnLeg`
in `lab/rig.js`, `ClipKinematics.resting(onLeg:)`; 14 November 2026, the calm
figure's seat); and with the hips low (under 1.7 lab units on the reference, scaled by the leg) a hand below its shoulder whose arm
would break them rests further out along the line from the shoulder (`openedHand`, `ClipKinematics.opened`). It happens on a body
whose knee comes up to its shoulder (the grown-up's long thighs and forearm on the ground seat's steeper tiers, and as he sits down
and stands up; the older man's far hand as he stands up on them); the child's seat is within the limits. (On the work branch, from
14 November 2026 until the merge of `claude/product-v3` on 17 November, a target nearer the shoulder than the arm reaches with its
wrist a hand's length clear of its fold floor rested further down the shin instead, `restOnLeg` and `clearReach`: the same
seats, product v3's rule kept.)

Spaces (`x` forward, `y` up):

- `ground`: x along the level from the instance's anchor; y above the ground line at that x. Feet: the support is the slope.
- `root`: the same from the current `root.x` (moves with the figure).
- `seat`: from the seat's front top corner (`seat.x`, ground at `seat.x` + `seat.height`); the seat's top is level. A hip target
  in seat space keeps a sit working when the seat is higher or lower than authored.
- `head`: origin at the head base; y along the head's axis, x square to it towards the face. `chest`: origin at the mid-spine,
  y along the chest.
- **v2** bone spaces (`rig.kin.boneFrame`): origin at the bone's start joint, y along the bone (start → end), x square to it towards
  the bone's front: forward for the spine and the head when upright, forward for a limb hanging down. `pelvis` hip → waist, `neck`
  neck base → head base, `thigh` hip → knee, `shin` knee → ankle, `uarm` shoulder → elbow, `farm` elbow → wrist, `hand` wrist → the
  hand's end. A space's turn (`rig.kin.boneTurn`) is the bone's world rotation from the drawn pose, counter-clockwise +.

**Pins**: a target channel without keys is *captured*: its value is the effector's current position in the space, taken from
the pose (before that effector's IK) at the first substep whose effective weight is above 0, and held until the weight channel
falls to 0 again. A `foot` target with only `weight` keys is the classic foot lock; the editor's static evaluation captures at
the start time of the activation.

**Solving** (each substep, after layering and breathing): `hip` targets move `hip.x`/`hip.y` (`lerp` by weight) before FK; then
FK; then the feet, then the hands (**v2**: with a `look` active, the hands outside the head's and the neck's spaces, then the look,
then the hands in those spaces, so a hand on the head follows the turned head). Each target solves two-bone IK with soft reach (legs 0.997, arms 0.99 of full length, the
rig's `ik2`) and blends the **angles** with the FK pose by its weight, so bone lengths never change; several targets on one
effector apply in order (locomotion pins first, then the tracks' instances). Knees always bend forward; an elbow takes the
solution nearer the FK elbow, so the animator chooses its side by the FK pose. A target's effective weight is its `weight`
channel times the instance's weight. A foot target also sets the foot's pitch (support angle + roll) and the toe (−roll when
negative).

### Feet by stance and relative foot targets (v3)

The stand puts either foot in front (the one that struck last when the walk stopped), and a foot target's keys are absolute in their
space, so a version 2 clip cannot move a foot from where it stands: a kick or a step keyed for one stand pulls the foot across in the
other. Version 3 adds two things, usually used together:

- **Feet by stance.** `ik.footFront` and `ik.footBack` (and `pins.footFront`, `pins.footBack`) name the foot further forward and the
  other one. When an instance starts, the player resolves them to `foot0`/`foot1`: the front foot is the one whose flat-heel point is
  further forward (larger x) in the last pose the player made; before any pose, or with both at the same x (within 1e-9 units), the
  stand's front foot. They keep their meaning for the whole instance. A clip names its feet either by side or by stance, in `ik` and
  `pins` together, not both. Leg bones (`thigh`, `shin`, `foot`, `toe`) stay by side: a clip that moves a foot by stance leaves the
  leg to the IK (it does not key that leg's bones). The editor's static evaluation (`evalStatic`) resolves them over its still
  stand (`front`, default 0).
- **Relative targets.** A foot target (by side or by stance) with `relative: true` captures the foot's contact (its flat-heel point
  `x`, `y` in the target's space and its `roll` from the support) at the same activation edge as a pin (the first substep whose
  effective weight is above 0, again each time the `weight` channel rises from 0), and its keyed `x`, `y` and `roll` are **offsets**
  added to that capture; an unkeyed channel is offset 0. So a target whose keys start at 0 begins exactly where the foot is, and a
  kick, a step or a seated leg stretch moves the foot from wherever it stands. In `ground` space the capture stays put in the world;
  in `root` space it moves with the root; `y` stays a height above the ground (or the seat) at the moved x, so on a slope a foot
  stepping forward also steps up.

A step changes which foot is in front, so the stand must follow it ([Player](#player), "Hand-over"): when a clip that names a foot
by stance or has a relative foot target hands over to the stand, the stand takes the foot further forward in the last pose as its
front foot. The stand holds its feet `rig.consts.STAND_FEET` from its hip (0.08 in front, 0.22 behind, 0.30 apart), so a step clip
that also keys `root.x` ends with the feet exactly there: stepping the back foot forward by `d + 0.30` and moving the root by `d`
(and, for a step longer than 0.30, the other foot following up by `d − 0.30`) leaves the stand nothing to pull. `clip_check.js` fails a
foot that slides more than 0.5 px while it touches the ground, which is what a mismatch would do in the fade out.

### Sitting on the ground (no seat)

(9 November 2026, `sit_ground_down`, `sit_ground_idle`, `read_ground_idle`, `sit_ground_up`; no format change.) A clip that sits on
the ground has no `stage.seat`: the ground is the seat. Its `hip` target is in `ground` space, so `y` is the hip's height above the
ground line at the hip's own `x` (0.31 units: the hip joint over the buttocks resting on the ground, the pose maker's `GEOM.butt`),
and the hips land on the slope wherever they sit, on any slope; a `hip.y` bone key alone would be a height above the ground at
`root.x` and float the hips on an upward slope (by 0.18 units at 18° with the hips 0.55 behind the root). The feet are
`footFront`/`footBack` targets in `ground` space with absolute keys, the same positions from the clip that sits down to the clip
that stands up, so the chain hands them over exactly and a still (`evalStatic`) of a seated loop puts them where the seat has
them; the hands rest over the knees in the thighs' spaces. On a slope the legs turn with the ground (the knees rise on an upward
slope) and the body stays upright, so a hand that must keep its place against the body on every slope (the book, a page turn)
is a target in the `chest` space instead. A seated clip without a seat belongs to the ground's sit chain (`sit_ground_down`,
`sit_ground_idle`, `sit_ground_up`; one with a seat to the stone's): the tools and the app's stage play it after that chain
(`SEAT_CHAINS` in `tools/clip_check.js`, `FigureActionStage.seatChain(of:)`). Within such a chain, a target a clip holds at its end
is held at weight 1 by the clip after it from its start (any space), since an override chain keeps the old clip's targets at full
weight until the new one has faded in and then drops them (and the new clip's target, at weight 1, carries the limb over during the
fade). Where the new clip's own target on that effector lets go while it fades in (its weight `b` falls below its highest so far,
`p`, before a fade that the gap stretched is over: the grown-up's stand-up on the steep tier), the old clip's target gives way with
it: its weight times (1 − w) / (1 − w · b / p), `w` the new clip's fade, so the limb is the crossfade of the two clips' results and
nothing ends in one step when the old clip leaves (15 November 2026; `coverTargets` in `lab/rig.js`, `FigureActionPlayer.coverTargets`;
while the new clip's target holds or takes hold, as the book's hand does when reading begins, the factor is 1). A hand target's
`rot` is dropped with it, so the clip after one keeps that hand's angle in its channel instead.

### Look-at (v2)

`ik.look` aims the head at a point: pitch only, since a side view cannot turn the head. The neck takes 0.4 of the turn and the head
the rest, so that the gaze from the eye (the pupil in the first PSD, PSD px 1000, 441, or a step 2 landmark `eye`; level when the
head is at REST_HEAD) passes through the target, the head's axis kept within 55° up and 45° down of the chest's; then the turn is
applied with the target's weight. Past the upper limit by more than 8°, the eyes look up: the swap `eye: up` (unless a clip shows
its own eyes, a blink is on, or `eyes: false`). A target more than 100° from the face's forward direction fades out by 140°. An
unkeyed `x`/`y` captures the point one unit along the current gaze (a held gaze). Numbers: `rig.consts.LOOK`. A look leaves with its
clip: an override clip crossfading in over it on its track takes the look's weight by how far it is in (14 November 2026), and an
override clip on the gesture track whose mask turns the head takes the body track's look by its weight times its head mask (17
November 2026, the merge of `claude/product-v3`: the reading hold's look on the book held the head down through the seated yawn).

## Part swaps and draw order

`swaps.<part>`: step keys whose value is an attachment name, `"none"` (the part is hidden) or `null` (the part's own art). Parts
are the 20 PSD layers (`art/parts.json`). An attachment is art drawn on the same PSD canvas, kept as
`art/attachments/<part>@<name>.png` (in the part's box, or with its own box in `parts.json` under `attachments`; a rigid part
draws it on its bone). Names used so far: `features` (eyes, brows, mouth): `eyesHalf`, `eyesClosed`; `eye_hi` (the eye white):
`eyesHalf`, `none`; `hand_near`, `hand_far`: `scratch`, `open`. A missing attachment draws the part's own art; the editor
lists it. Until the illustrator paints them, `eyesHalf` and `eyesClosed` are **stand-ins** made in the page from her own eye
stroke (`makeEyeStandIns` in `lab/figure-gl.js`).

The topmost instance whose weight is at least 0.5 decides each part it swaps to a non-null value; the automatic blink (Player)
applies to `features` and `eye_hi` only when no clip shows its own eyes.

**v2 slots.** `swaps` may also key the step 2 slots (`lab/rig.js` `RIG_SLOTS`, in the base draw order): `hand_far` (relaxed, open,
fist), `farm_far`, `uarm_far`, `shin_far`, `thigh_far`, `shoe_far`, `toe_far`, `shin_near`, `thigh_near`, `shoe_near`, `toe_near`,
`neck`, `skirt` (a long coat's part below the hips, optional), `pelvis`, `chest`, `cup`, `book` (open, closed), `cane`, `hand_near` (relaxed, open, fist, scratch, hold, palm_up), `uarm_near`,
`shoulder_near`, `farm_near`, `face`, `eye` (open, half, closed, up, smile), `mouth` (smile, yawn, content), `hair_tuft_back`,
`hair`, `hair_tuft_front`, `scarf_tail` (blown, hang), `scarf_collar`; the first attachment is the default. The image of an
attachment is `art/<slot>.<attachment>.png` (the default may be `art/<slot>.png`), with stand-ins in `art/standins/` until the art
arrives; a slot without art (the toes, the props, the tufts) is not drawn. A player draws one art set, the first PSD's parts (v1)
or the slots (v2), and shows a swap in the other set's names through aliases (`SWAP_ALIASES`): `features: eyesHalf` = `eye: half`,
`features: eyesClosed` = `eye: closed`, `features: none` = `eye: none` and `mouth: none`, `torso: x` = `chest: x` and `pelvis: x`;
`eye: half` = `features: eyesHalf` and `eye_hi: eyesHalf`, `eye: closed` = `features: eyesClosed` and `eye_hi: none`; a default
(`relaxed`, `blown`) and the slots the first PSD lacks have no v1 swap. With the slots, the blink swaps `eye` (half, closed, half).

**v2 draw order.** Besides a name, an `order` key's value may be an arrangement `{ move: [parts], after: part }` or `{ move,
before: part }` (exactly one of `after` and `before`), or a list of them applied in turn; moved parts keep their listed order and
parts not drawn are skipped. Names: `nearArmFront` (with the slots it also moves `shoulder_near`, after `uarm_near`),
`nearHandFront`, **v2** `farHandFront` (`hand_far` after `hair`, scratching with the far hand).

`order`: step keys naming a draw-order arrangement, or `null` for the rig's order (far side back, then the torso, the near arm,
the face, the hair, the scarf). Arrangements move parts to just after another part: `nearArmFront` puts `uarm_near`,
`farm_near` and `hand_near` after `hair` (the near arm in front of the head); `nearHandFront` puts only `hand_near` there (a hand
on the head while the arm passes behind it). The topmost instance with weight ≥ 0.5 and a non-null value decides.

## Deform (v5)

Proposal, 2 November 2026 (`claude/keypose-fit`; [the research](../../../docs/research/2026-11-02-keypose-from-sketch.md)). The
illustrator draws the strongest moment of a hard action; `tools/keypose.js` fits the figure to her sketch, the skeleton and then,
where the rig alone cannot bring a part's painted outline onto her line (a sleeve bunching at a bent elbow, a cuff, a hand's shape),
a small deformation of that part. A clip keys the deformation like any channel and the player draws the in-betweens. Her pixels
only move: every vertex of a part's mesh keeps its place in her painting (its UV); nothing is drawn or generated.

`deform.<part>` names a first-PSD part or a step 2 slot (the `swaps` names). A part the drawn art set lacks is skipped; the first
PSD's `torso` is the slots' `pelvis` and `chest` (the same PSD pixels), and the other way round.

| Key | Meaning |
| --- | --- |
| `box` | `[x0, y0, x1, y1]`: the lattice's extent in the drawn art, PSD px as the parts' boxes (`art/parts.json`); its first and last control points sit on its corners. |
| `lattice` | `[nx, ny]`, whole numbers 2 to 16: control points across and down. |
| `shapes` | `{ <name>: [[dx, dy], ...] }`, at least one: `nx × ny` control offsets, row by row from the box's top left, in PSD px (x right, y down, as the art is drawn), each within ±64. |
| `weight` | `{ <name>: keys }`: one key track per shape, values 0..1, sampled like any numeric channel (easings, `tin`/`tout`, the clip's cyclic seam). |

**The offset at a rest point** `p` (PSD px) is the shapes' offsets mixed by their weights, each the uniform cubic B-spline of its
control offsets. With `u = (p.x − x0) / (x1 − x0) · (nx − 1)` and `v` likewise:

```text
Δ(p) = Σ_shape weight_shape · Σ_{i, j} N(u − i) · N(v − j) · offset_shape[j · nx + i]
N(t) = 2/3 − t² + |t|³/2  for |t| ≤ 1;   (2 − |t|)³ / 6  for 1 ≤ |t| ≤ 2;   0 beyond
```

So it is smooth (C2), never larger than the largest control offset, and zero two grid steps outside the box (control points beyond
the box count as zero): a lattice cannot move anything far from the part it was fitted to (`latticeOffset` in `lab/rig.js`).

**Applying it.** Each vertex of the part's mesh (every attachment of a slot, each with its own box: the lattice is in PSD px, not in
an image's box) moves its rest point by `Δ` (PSD px to rig units: `x / 240`, `−y / 240`). It is then skinned exactly as before, with
the bone weights and the limb curve's segment of its **undisplaced** point (`rig.pose(J, deform)`; `skinDeformed` in `lab/rig.js`).
The deformation is therefore in the part's own drawn frame: it turns and bends with the bones, so a sleeve bunched at the peak of a
raise stays bunched along the arm through the in-betweens. Without `deform` every vertex is skinned bit for bit as before.

**Layering**, as the channels: sampling gives, per part, each shape with its weight. An `override` clip's part replaces what is
below by the instance's weight `w` (the shapes below are scaled by `1 − w`, its own by `w`); an `additive` clip's adds its shapes
by `w`. A shape with weight 0 is dropped. With `overlap` (v4) a part's weights are sampled at its bone's lagged time
(`DEFORM_BONE`: the forearm and hand parts with their bones, the neck, the head's parts with the head). The player's frame carries
`deform` (`{ part: [[{ box, lattice }, offsets, weight], ...] }`) only while some part has a shape with weight above 0, for
`rig.pose(J, frame.deform)`; `evalStatic` returns the clip's at full weight.

**What a fit guarantees, and the lint.** `tools/keypose.js` keeps every triangle of a deformed part's meshes from turning over or
keeping less than 0.3 of its area, at rest and in the fitted pose (where the pose itself has not folded the limb); keeps every vertex
within 28 PSD px; and at every joint the part shares with another holds the two parts' offsets together near the pivot (a part that
is not deformed holds its neighbour still there), so no seam opens. `tools/clip_check.js` fails a shape that turns a triangle over
or squeezes one below 0.3 at rest, or names a part the art lacks, and warns past 28 px.

**Characters.** A lattice corrects one painting: its box is in that PSD's pixels, so `retargetClip` drops `deform` on another body
(fit the sketch again on that body's art).

## Events, entry, exit, loops

- Events fire when the instance's time passes them (`t_prev < t ≤ t_now`; across a loop wrap, both ends). Names: `footPlant`
  (`data.foot`, the side, as the walk gives it; a clip that steps by stance gives `data.stance`, `front` or `back`, the foot as it
  was named when the clip started), `loopStart` (the player also emits it at each wrap), `canInterrupt`, `contact` (`data.part`: a
  hand on the head, the hips on the seat, a foot on a stone), and custom names starting with `x` (`xSound`).
- **Interrupting**: a new clip on a track waits while the current one has `canInterrupt` events and has not reached the first.
- **Ending**: when the top instance reaches `duration − fade` (the next clip's `fade.in`, or its own `fade.out`), the next clip
  starts crossfading in, or the instance fades out. An `override` clip owning `root` with `root.x` keys hands its final root to the
  stand; an `additive` clip hands nothing over ([Player](#player), "Hand-over").
- **Loops**: an instance of a clip with a `loop` starts *held*; while held, time wraps at `loop.end`. `release()` ends the hold:
  a loop that spans the whole clip leaves at once (to `exit.next`, or fading out); an inner loop plays on to the end. **v4**: a
  cyclic loop that spans to the clip's end keeps wrapping while it leaves ([Cyclic loops](#cyclic-loops-v4)).
- `entry.locomotion: stand` makes the player stop the walk first (on the next foot plant).

## Player

`createActionPlayer(ART, WALKS, { walk, body, spirit, slope, seed, clips, breathing, blinks, secondary, gapFades, c2Weights, idle, blinkShape, breath, breeze, blinkProfile })` in
`lab/rig.js`. `c2Weights` (opt-in, 1 November 2026; Swift `Options.c2Weights`): an IK weight or a foot lock (`pins`) segment that is
`smooth` and leaves and arrives flat (both slopes 0, as every 0 → 1 ramp has) follows the quintic `smoother` instead of the cubic, so
the limb starts and ends its blend with no step in its acceleration; its middle is 25 % steeper (1.875 against 1.5 times the average
rate).
It steps at a fixed 240 Hz (`update(dt)` runs `round(dt · 240)` substeps, at least one), like the walk tools and the Swift rig,
and is deterministic: the same clips, options, seed and calls give the same frames. Each substep, in order:

1. Clock, breathing phase, blink schedule.
2. Pending `play` requests start if their entry and the interrupt rule allow; a pending `walk` starts once the tracks are empty.
3. **Locomotion** steps (own rig instances for the walk and the stand, with the rig's own `breath` off):
   - *Stop on a foot plant* (`stop()`, or a clip needing the stand): at the next heel strike of either foot, the stand is placed
     with that foot in front (its flat-heel point 0.08 ahead of the stand's hip). Over `τ = clamp(2d / v, 0.35, 0.8)` s
     (`d` hip to stand, `v` walk speed) the hip follows a cubic from the walk's speed to rest (constant braking), the struck foot
     stays pinned and rolls flat, the other foot steps (push off for the first 10 % to a roll of `min(roll, −20°)`, swing with a
     lift of `0.1 · min(1.5, 0.4 + distance)`, land flat at 85 %) to 0.22 behind the stand's hip, and every other channel
     crossfades walk → stand with `smoother`. The step grows out of the walk's own foot (`lerp(walk, step, smoother(u / 0.6))`),
     which is still pushing off, so it never lags the moving hip.
   - *Start* (`walk()`): the back foot pushes off (for 15 %, to −22°) and steps to where the walk's heel strike will be, landing
     with the walk's strike angle; the front foot stays pinned; the hip accelerates at a constant rate
     (`τ = clamp(2d / v, 0.35, 0.8)`, `d = 0.08 − c0 + D/2` from the gait); the walk, started earlier in phase so its heel strike
     lands at `τ`, takes over exactly at that heel strike. In the second half the step blends into the walk's own swing
     (`lerp(step, walk, smoother((u − 0.4) / 0.6))`).
   - In both, the hip's height is held within reach of the feet on the ground, as in the walk: a smooth minimum (softness 0.03)
     of its height and `ankle.y + sqrt(r² − dx²)` for each foot less than 0.02 above the ground, `r = 0.993 · LEG`, each foot's
     term weighted `1 − smoother(sqrt(lift / 0.02))` (so a foot joins as it lands and leaves as it lifts, never in one step). The
     clamped height is mixed in by `smoother(u / 0.25) · smoother((1 − u) / 0.25)`, so at both ends the hip is exactly the walk's
     or the stand's (a soft minimum sits below its lowest candidate; applied in full it hopped the figure at both ends).
   - *Standing*: the stand's planted feet are pinned, at weight `1 − max(owned thigh, owned shin)`, so a clip that moves the
     hip keeps the feet where they are unless it takes the legs.
4. **Actions** advance (events, loops, fades, exits).
5. **Compose**: layering, then follow-through offsets on what the clips own, then breathing, then IK, then FK.
6. **Secondary motion** on the final pose.

Automatic motion (the numbers are `PLAYER_DEFAULTS` and the constants in `secondary`; the Swift player uses the same):

- **Breathing**: a breath of `4 s × (0.9 + 0.2 · r)` (`r` from the breath generator, drawn again at each breath, about 0.25 Hz);
  `b = breathCurve(phase) − 0.5`, the inhale taking 40 % of the breath; `chest −1.6° · b`, both shoulders `+0.03 · b` up the
  chest, head `+1.2° · b` (the gaze stays), scaled by `1 − 0.7 · walkShare`. The option `breath` (1 by default; Swift
  `Options.breath`; 10 November 2026) scales `b`: the app's standing and seated holds on Home breathe at 2
  (`FigureActionStage.standingBreath`, `seatedBreath`).
- **Breeze** (opt-in, the option `breeze`, 0 by default; Swift `Options.breeze`; 10 November 2026; the app's standing and seated
  holds on Home play it at 1, `FigureActionStage.standingBreeze`, `seatedBreeze`): a gust `g = 0.5 + 0.5 · (0.55 sin(2π t / 7.3 + φ0)
  + 0.30 sin(2π t / 4.1 + φ1) + 0.15 sin(2π t / 13.9 + φ2))` in 0..1, rising and falling over seconds (`BREEZE`). It moves the
  scarf's tail through the hanging scarf's own model (`scarf`; the two were reconciled on 10 November 2026): segment `i` (0 the
  knot's, 2 the tip's) is lifted off where it hangs by `breeze · (11° · g + 6° · (0.85 + 0.15 g) · (1 + sin(2π · 0.6 t − 0.6 i +
  φ3))) · (i + 1) / 3` trail degrees, added after the segment's spring and the back's line: the figure faces into the breeze, the
  tail lifts off its back with the gust and sways slowly on top, and since the lift is never negative it still never comes in front
  of the back. The hair is left alone: it moves only as the head moves (Roger, 9 November 2026: "头发没必要动"). The phases are
  drawn when the player starts from a mulberry32 of their own (seed `^ 0x165667B1`, four draws; the other draws are unchanged).
  Only with `secondary`. (Before the reconciliation the breeze leaned the streaming tail 9° and waved it 5° at 0.55 Hz over a
  1.4 Hz flutter, and lifted the hair's tips.)
- **Layered idle** (opt-in, the option `idle`, 0 by default; Swift `Options.idle`; 1 November 2026): small sines with mutually
  unrelated periods, added like the breath, scaled by `idle × (1 − walkShare)`: head `0.6° · sin(2π t / 5.3 + φ0)`, chest
  `0.4° · sin(2π t / 11.7 + φ1)`, hip x `1 px · sin(2π t / 7.9 + φ2)`, neck `0.3° · sin(2π t / 3.7 + φ3)` (`IDLE_LAYERS`), the phases
  drawn when the player starts from a mulberry32 of their own (seed `^ 0x27D4EB2F`; the other draws are unchanged). The stand's
  pinned feet hold the legs, so the feet do not move.
- **Blinks**: the first after `1.5 + 2r` s, then every `3 + 3r` s; each lasts `0.10 + 0.05r` s: `eyesHalf` for its first and
  last 30 %, `eyesClosed` between, `eye_hi` `eyesHalf` then `none`; with probability 0.15 a second blink follows 0.15 s later.
  `blinkShape: 'asymmetric'` (opt-in, 1 November 2026; Swift `Options.blinkShape`; the default is `'even'`, as above): closing fast
  and opening slowly, as people blink: the blink lasts 1.6 times the drawn length (0.16 to 0.24 s), `eyesHalf` for its first 20 %,
  `eyesClosed` to 50 %, `eyesHalf` for the last 50 %. The draws are the same, so the blinks come at the same times.
  `blinkProfile: 'heavy'` (14 November 2026, the action pruning: a tired body's blinks; Swift `Options.blinkProfile`, `.heavy`;
  `'normal'`, the default, is everything above): each blink lasts `blinkHeavyLength` (2.4) times the drawn length (0.24 to 0.36 s),
  `eyesHalf` for its first 15 %, `eyesClosed` to 55 %, `eyesHalf` for the rest; then, with probability `blinkHeavyHoldChance` (0.3),
  the lid stays half closed for `blinkHeavyHold` (0.6 to 1.2) s before it opens, and the next gap counts from there. Unlike the other
  options it changes on a live player: `setBlinkProfile('heavy' | 'normal')` (Swift `setBlinkProfile(_:)`, and
  `FigureActionStage.setBlinkProfile(_:)` on a stage, whose player's options are fixed when it is made); the next blink to start
  takes it, a blink under way ends as it began, and `reset()` keeps it. The blink draws are the same, so the blinks start at the
  same times until the first longer one has passed.
- **Random numbers**: mulberry32 (`a = a + 0x6D2B79F5` mod 2³²; `t = imul(a ^ a >>> 15, a | 1)`;
  `t ^= t + imul(t ^ t >>> 7, t | 61)`; result `((t ^ t >>> 14) >>> 0) / 2³²`), seeded with `seed` for the blinks and with
  `seed ^ 0x9E3779B9` for the breaths. Draw order: blinks: first gap; per blink: duration, double; then the next gap. A heavy blink
  draws whether it holds and the hold's length (two draws, in that order) from a generator of its own, seeded with
  `seed ^ 0x2C1B3C6D`.
- **Follow-through** (only where clips own the bones; the walk and stand keep their own): the forearm trails the upper arm
  (`−0.05 × ` its angular velocity in °/s, ±12°, spring 2.5 Hz, damping 0.55), the hand trails the forearm (`−0.07`, ±22°,
  3 Hz, 0.45), the arm bows (`−0.0005`, ±0.06, 3 Hz, 0.6) as the arm ends folded allows: all of its bow up to 95° of the elbow's
  fold (either way), none from 115°, `1 − smoother((fold − 95) / 20)` between (`rig.kin.bowRoom`, `BOW_FOLD`; 15 November 2026: the
  bow bends the limb's drawn curve sideways at its middle, which on a folded arm lies in the fold, and past about 115° the bowed curve
  crosses itself and tears the sleeve open as the arm swings; a fast swing at a fixed fold tears nowhere with the bow off); the head nods with the neck's vertical acceleration and lags the
  chest's turn (`0.3 · a − 0.03 · ω`, ±6°, 2.5 Hz, 0.5). Springs are `v += (−ω²(x − target) − 2ζωv) dt; x += v dt`.
- **Hair**: rigid with the head (9 November 2026, Roger: "头发没必要动"): the `hair` spring's `mix` is 0. A clip or the player's
  `springs` option may still ask for the follow-through with a `mix` above 0: the hair then turns about a point inside the top of
  the head with the head's vertical acceleration and turn (`0.2 · a + 0.025 · ω`, ±6°, 2.2 Hz, damping 0.3), points far from the
  crown following it.
- **Scarf** (9 November 2026, `docs/research/2026-11-09-scarf-hair.md`): the scarf model of `lab/rig.js` (`scarf`) run on the final
  pose. The tail hangs from the knot in three segments, each a trail angle (degrees from straight down, + back) on a critically
  damped spring towards where a knitted tail would hang: along the force `g (0, −1) − gain · a + drag · g · |w| w` (`a`, `v` the
  knot's acceleration and velocity smoothed over 0.15 and 0.2 s, `w = −v` the airflow, `g` 22.24 units/s²; the acceleration's tilt
  within ±`limit`°), the knot's segment keeping `tie` of the painted direction (the middle one 0.3 · `tie`), never in front of the
  back (the chest's axis down turned 8.6° back, a smooth maximum 6° wide, on the targets and on the springs), plus a drift of two
  slow sines (`windFreq` and 1.618 `windFreq` Hz, `wind`° at the tip; none in a widget loop). The springs' half-lives grow down the
  tail, `halfLife · (1 + lag · i)`. Standing, seated or reading it rests on the back; walking it trails a little, running about
  40°; a still hangs as at rest. The first PSD's tail is drawn behind the near arm (`scarf_tail` after `torso`).
- **v2**: these numbers are the `SPRING_DEFAULTS` table ([Springs](#springs-v2)); the hair tufts follow the same way when they exist.
- **Standing feet** (30 October 2026, for version 1 too): the stand's feet are pinned exactly where the stand means them, flat on
  the ground at its hip + 0.08 (front) and − 0.22 (back) (`rig.consts.STAND_FEET`), not where the stand solver's soft knee IK
  leaves them. They no longer drift with the stand's sway (up to 0.5 px before) and no planted foot jumps at the stop → stand and
  stand → start hand-overs (0.8–1.9 px before); the start's planted foot is pinned at the same point. Ankles of standing poses
  move by up to 1.9 px from the first version, knees by up to 6.4 px.
- **The foot's pivot in the air** (1 November 2026, `claude/smooth-core`, both players): a foot turns about its heel when its roll is
  above 0 and about its ball below (`footFromContact`, `contactOf`), continuous in position but not in velocity, so a roll crossing 0
  while it changes broke the ankle's speed in one step (557 px/s at the knee in every start of the walk, 815 in `kick_stone`). A foot
  whose flat-heel point is above the ground now turns about a pivot that moves from the ball to the heel within a band around flat:
  the two pivots' offsets blended by `smoother((roll + w) / 2w)` for `|roll| < w`, `w = 15° · smoother(lift / 0.06)` (full from about
  14 px up; the rolls cross 0 in the air 10 to 40 px up). A foot on the ground pivots on its heel or its ball exactly, as before (a
  loaded foot rolls on the edge it stands on); `contactOf` finds a contact in the band by eight steps of fixed-point iteration
  (within 0.003 px of the one the foot was made from). The walk itself has its own stance model and does not change.
- **v2 foot locks** (`pins`): while a clip plays, a foot's lock (0..1, a key track) replaces the stand's automatic pin weight
  `1 − max(owned thigh, owned shin)` for that foot, blended by the clip's weight in the order clips started: 0 frees the foot to
  follow the pose, 1 holds it on the stand's contact.
- **Hand-over** (as a clip fades out to the stand, at its exit or when cut, while standing): an `override` clip that owns `root` and
  keys `root.x` places the stand at its final root (`anchor + root.x(duration)`; cut: the root of the last pose). **v3**: a clip that
  names a foot by stance or has a relative foot target also makes the foot further forward in the last pose the stand's front foot
  (as `footFront` is resolved). The stand moves at the start of the next step, before the stand's own step, so that its pose and its
  pinned feet move together (moved at once, its hip stayed behind for one step: a 3.4 px miss of a stepped foot). An `additive` clip
  hands nothing over, whatever its version: what it adds, its root offset too, fades out with it over the planted feet. (Until 30 October 2026 the players moved the stand to `anchor + root.x(duration)` for additive
  clips too, so an additive clip with `layer.reference` keying `root.x` made the stand and its pinned feet jump by its last root
  offset in one step: 12 px for the test clip `t_nod`. No shipped clip did that.)
- **Cutting** (player calls, 30 October 2026): `cut(track, fade)` fades out every clip on a track now (a loop or not, before its
  `canInterrupt` or not), without starting its `exit.next` (a chained clip not yet started is dropped), with a `clipEnd` event
  carrying `data.cut`; `play(name, { cut: [tracks] })` (or `cut: true`, every other track) does the same to other tracks when the
  clip starts, over its fade in: a body clip that must end a gesture. `reset()` returns the player to the state it was made in.
- **v2 weighted exits**: a weighted `exit.next` is drawn once when the instance starts, from a mulberry32 seeded with
  `seed ^ 0x85EBCA6B` (one draw `r`; the first entry whose running sum of weights exceeds `r × total`).

### Fades from the gap

(1 November 2026, `claude/smooth-core`; both players; a player behaviour, no clip key.) A crossfade of weight `smoother(u)` over a
pose gap `g` moves the figure at up to `1.875 g / fade`: a short fade over a large gap is a swoop (the transition audit's
"crossfade" finding). So the player sizes a fade the clip does not get from its caller by the gap it covers, over the points the
clip moves (the head with the spine or the neck or a look; an arm's hand and elbow with that arm or its hand target; the hip with
the hip or the pelvis or a hip target), the arms and the head measured from the neck, the hip from the root on the ground:

```text
fade = max(own, min(fadeLongest, 1.875 · g / fadeSpeed))      fadeSpeed = 800 PSD px/s (about 1.2 m/s at life size), fadeLongest = 0.6 s
```

- **In**: `own` is the clip's `fade.in`; `g` is from the figure as it is (the last step's joints) to the clip's still at time 0
  (`evalStatic`, with the front foot it starts with); an additive clip, or a clip started before the first step, from the still stand.
- **Out**, decided when the clip starts: into its `exit.next`, `own` is that clip's `fade.in` and `g` from this clip's still at its
  `duration` to that clip's still at 0; to the stand, `own` is its `fade.out` and `g` from its last still to the still stand. The exit
  begins that long before the clip's end (and a chained clip starts with that fade).
- **As the fade out begins** (the exit, or a `cut` with no fade given): when no other clip is under it, it is at least long enough for
  the gap to the locomotion as it is then (the walk's swinging arms, or the stand), from the clip's last still (cut: from the figure as
  it is). A fade longer than what is left of the clip holds the clip's last pose while it ends.
- A fade given by the caller (`play(name, { fade })`, the director's `crossfade`) is played as given. The option `gapFades: false`
  (Swift `Options.gapFades`) gives every clip its own fades, as before.

Round 6 (31 October 2026) lengthened the fades of `shrug`, `wave`, `yawn` and others by hand; with these fades none of the library's
clips changes (each gap asks for less than its fade), while the clips as they were before round 6 lose their swoops by themselves.

### Springs (v2)

The player's secondary motion is a table of per-bone springs, `SPRING_DEFAULTS` in `lab/rig.js` (the version 1 numbers above, so a
version 1 clip plays as before). `createActionPlayer`'s `springs` option changes the defaults for a player; a clip's `springs`
changes them while it plays, each field lerped from the value below by the clip's weight, in the order clips started. Fields:

| Field | Meaning |
| --- | --- |
| `stiffness` | The spring's natural frequency in Hz (ω = 2π · stiffness). |
| `damping` | The damping ratio ζ (1 = critically damped). |
| `gain`, `turn` | The drive: `gain` × the driving rate (angular velocity of the upper arm or forearm, vertical acceleration of the neck or head) plus `turn` × the turn rate (chest or head, °/s); the target is clamped to ±`limit`. |
| `limit` | The largest target, degrees (units for `bow`). |
| `gravity` | 0..1. Tufts: the share of the head's turn from its drawn angle the tuft resists (it keeps hanging). Scarf: the hang's share over the painted direction (0: her painted tail, turning with the chest). |
| `wind`, `windFreq`, `windLag` | Tufts: a flutter `wind × sin(2π windFreq t − windLag)` (degrees). Scarf: a drift `wind × (0.6 sin(2π windFreq t + 0.9) + 0.4 sin(2π · 1.618 windFreq t + 2.4))` at the tip, a third of it per segment towards the knot (no `windLag`). |
| `halfLife`, `lag` | Scarf only: its critically damped springs' half-life (s) at the knot's segment, growing by `lag` per segment down the tail. |
| `drag` | Scarf only: the airflow's trail, `tan(trail) = drag · v²` (v in units/s; the walk's 3.25 units/s about 12°, the run's 6.5 about 40°). |
| `tie` | Scarf only: the knot's segment's share of the painted direction (the middle segment 0.3 of it). |
| `mix` | A key track (0..2) in a clip, a number in the option: scales the spring's motion (the scarf: the acceleration's share and the drift). |

| Spring | Drives | Default |
| --- | --- | --- |
| `farm0`, `farm1` | the forearm trailing the upper arm | stiffness 2.5, damping 0.55, gain −0.05, limit 12 |
| `hand0`, `hand1` | the hand trailing the forearm | 3, 0.45, −0.07, 22 |
| `bow0`, `bow1` | the arm bowing | 3, 0.6, −0.0005, 0.06 |
| `head` | the head nodding | 2.5, 0.5, gain 0.3, turn −0.03, 6 |
| `hair` | the hair about the crown | 2.2, 0.3, gain 0.2, turn 0.025, 6, **mix 0** (rigid with the head) |
| `scarf` | the scarf tail | halfLife 0.24, lag 0.3, gain 0.5, limit 20, drag 0.02, gravity 1, tie 0.35, wind 1.5, windFreq 0.13 |
| `tuft0`, `tuft1` | the hair tufts (P2) | 2.8 / 3.2, 0.25 / 0.3, gain 0.25 / 0.2, turn 0.04 / 0.03, limit 14 / 10, gravity 0.3 / 0.2, wind 1.5 / 1, windFreq 1.1 / 1.3, windLag 0 / 0.7, **mix 0** |

Until 9 November 2026 the scarf's fields were `halfLife` 0.18, `gain` 0.9, `gainX` −0.5, `limit` 10, `gravity` 0, `wind` 4,
`windFreq` 1.4, `windLag` 0.9 (a spring on the chest's acceleration over the painted direction and a 4° flutter) and the hair's and
the tufts' `mix` 1; no clip set them.

Deterministic: no clock or randomness besides the player's time.

The player returns per `update`: the final joints `J` (the rig's joint structure, plus `hairRot`; **v2** `tuftRot`), `swaps` (in
the art set's names), `order`, `events`, the locomotion mode and the walk's share; **v2** `look` (`{ target, weight, error, eye }`
or null) and `springs` (the substep's settings). Option **v2** `parts` (`v1` or `v2`) picks the art set the final rig draws.

## Characters and retargeting

The app's player ports these rules (FigureRig's `ClipRetarget`, `FigureActionPlayer(body:)`, 10 November 2026), held to this lab
on two test bodies by `tools/figure-rig/export_clip_poses.js --character <id>` (docs/handoffs/characters.md, "For the app").

Added 30 October 2026 (`claude/character-rig`). Clips are written for one body, the **reference figure**: the illustrator's first
PSD (`art/`, `young` in `characters/index.json`), whose units every number above is in. Another body (another age, another
build: `characters/<id>/`, imported with `tools/character.py add`; [characters.md](../../../docs/handoffs/characters.md)) plays the
same clips: the player retargets them. Nothing in a clip file changes, no key is added, and version 1 and 2 files read as before;
on the reference figure the player does exactly what it did (the walk's and the player's fingerprints in `tools/test_player.js`
and the Swift goldens are unchanged).

**The body.** A character's art is the reference's kind of art (`parts.json`, `landmarks.json`, the images) plus `character`: its
`character.json` and the reference's landmarks. The rig measures it against the reference from the landmarks:

| Measure | On a character | On the reference |
| --- | --- | --- |
| `THIGH` | 1 × its mean drawn thigh over the reference's | 1 |
| `SHIN`, the arms, `PELVIS`, `CHEST`, `NECK`, the foot | from its own landmarks (the waist from its `waist` pivot) | the same, 0.47 of hip → neck base for the waist |
| `KB` | its `LEG` over the reference's `LEG` | 1 |
| `STAND_FEET`, the hand (`HAND`), the stand's sway and breath, the shoulder offsets, the stop's step lift, the breathing shoulders | × `KB` | 0.08 / −0.22, 0.2, … |
| The walk's lengths (`stepLen`, `bias`, `biasSlope`, `lift`, `liftBase`, `bobAmp`, `hipSoft` of every set in `walk-variants.json`) | × `KB`; times and angles as written | as written |
| `REST_LEAN` (pelvis, chest, neck) | its drawn spine's angles minus the reference's, kept by the stand and the walk (a body drawn stooped stands stooped); `character.json` `stand.lean` replaces it | none |
| The stand's hip height | `stand.hipHeight` of `LEG` (bent knees below 0.975) | 0.975 of `LEG` |
| `FIG_H`, `HEAD_SIZE` | from its `crown` landmark (the hair's top) | from the first PSD's 288 px |
| The eye, the hair's pivot, the tufts' roots | its `eye`, `hairPivot`, `tuftBack`, `tuftFront` landmarks | the first PSD's points |
| The face a hand reaches for (`FACE`, `FACE_MAP`) | its `mouth` and `brow` landmarks (the middles of its painted mouth and brow), against the reference's | `mouth` and `brow` in `art/landmarks.json`; no map |

**Retargeting a clip** (`retargetMap` and `retargetClip` in `lab/rig.js`; the player does it when a clip is added, `addClip` and
`evalStatic` too). With `k` = the body's `LEG` over the reference's, and `S`, `S2` the still stands' channels (stand front 0) on
the reference and on the body:

| What | How |
| --- | --- |
| `root.x`, `root.y`, `hip.x` | × `k` |
| `hip.y` | × `S2[hip.y] / S[hip.y]`: the reference's stand height becomes the body's own, the ground stays the ground |
| `shoulder0/1.x`, `.y` | × the chests' ratio |
| `pelvis`, `chest`, `neck`, `head`, `uarm`, `farm`, `hand` `.rot` | + (`S2` − `S`) of that channel: a channel keeps its difference from the stand (a stooped body keeps its stoop and its gaze) |
| the legs' `.rot` | as written (their contacts are kept below) |
| IK targets in `ground`, `root`, `seat` | `x`, `y` × `k`; a `hip` target's `y` in `root` or `ground` space as `hip.y` |
| IK targets in `head` | where both bodies have a `mouth` and a `brow` landmark (15 November 2026): × the face's size (mouth to brow), and the player's head space is the body's face (`FACE_MAP`: the head's frame turned and moved so the reference's mouth and brow land on the body's; the older man's face is painted turned down about 18° from the head's axis); else × the heads' sizes' ratio (head base to crown) |
| IK targets in a bone space (`pelvis`, `neck`, `thigh0/1`, `shin0/1`, `uarm`, `farm`, `hand`) | × that bone's lengths' ratio |
| `stage.seat` | `x`, `height`, `depth` × `k` (a seat the scene sets with `setSeat` is the scene's, in world units) |
| additive clips without `layer.reference` | rotations as written, translations × their scale |
| tangents `tin`, `tout` | × the channel's scale |
| times, swaps, draw order, events, pins, springs | as written |

The retargeted values are affine in the keys, so every easing and tangent maps exactly; a clip is retargeted once (a retargeted
clip is not retargeted again).

**Contacts** (`keepContacts` in the player, after the stand's pins and before the clips' own foot and hand targets): for each leg a
clip moves (its thigh or shin owned, at that weight), the player puts the foot where the reference's foot would be for this pose,
scaled by `k` from the hip and from the ground (the composed pose mapped back to the reference's channels, forward kinematics on the
reference's skeleton); for each arm a clip moves, its hand's end likewise while the reference's is near the ground (fully within
0.08 units, not at all from 0.35), at the reference's hand angle, the elbow on the reference's side. Their IK's soft reach starts no
nearer than the reference limb's own extension in that pose, so a leg or an arm the reference holds straight stays straight. So a body with other
proportions or another stand keeps its feet on the ground and its hands off it; on a body that is the reference scaled, every
clip and pose is the reference's scaled (`tools/test_characters.js`). A clip's own targets still win.

**Style.** `character.json` `style.tempo` plays the body's clips slower or faster (the player's option `tempo`: clip time advances
by dt / tempo; fades stay in seconds); `style.spirit` is the spirit its pages walk it with. The player options `standFront`,
`standBack`, `stepLift`, `breathShoulder` and `tempo` given explicitly win over the character's.

**Lints.** `tools/clip_check.js`'s lints take the body's art (`lintClip(name, clips, ART, WALKS)`); its seat check scales by `KB`.
`node tools/character_check.js lint <id>` plays every clip and pose on a body and marks what the reference does too.

**Limits.** A body drawn in another pose than the first PSD's is measured from its pivots, but the head's axis is assumed drawn as
on the reference (no pivot gives it); a hand target in the head's space follows the body's face instead where the body has the
`mouth` and `brow` landmarks (above). The follow-through springs work on angles and units the same on every body (an arm's bow, the
hair and the scarf respond to accelerations, which do not scale). Hand targets in `ground` or `root` space scale by the legs, so
on a body whose arms are relatively shorter they can reach full stretch (a lint warning). Joint limits (`rig.JOINT_LIMITS`, each joint
against its parent; a thigh's as the hip's, `thigh.rot + pelvis.rot`, since the thigh channel is a world angle) are angles and the same for
every body.

## Versioning

`version` changes when a reader of the old version would misread a new file. Readers reject unknown keys, so **any new key means a
new version**, and readers then accept that version and every earlier one. (The Swift reader skips keys it does not know instead of
rejecting them; it refuses versions it does not implement, which is why a new key must raise the version: a version 2 reader given
`relative: true` in a file marked version 2 would drop it and play the offsets as positions.) The rule, as applied for versions 2
and 3:

1. A file says the lowest version that has every key it uses: a file using no version 2 key stays `1` (and stays byte-identical
   when written back), one using a version 3 key says `3`, one using a version 4 key `4`, one using a version 5 key `5`; `clipMinVersion(c)` in `lab/rig.js` tells which a clip needs and which
   keys need it (`byVersion`).
2. A reader accepts 1, 2, 3, 4 and 5, and rejects a file that uses a key of a later version than it says (it would be misread by a reader
   of the version it says): "version 2 cannot use ik.footBack: set version 3".
3. A reader of version 3 or 4 reads older files exactly as before: their keys keep their meaning and the player plays them as
   before (the walk is unchanged bit for bit). The changes for every version: the standing feet's fix (version 2, above) and the
   additive hand-over (version 3, "Hand-over"), which changes only clips that key `root.x` additively.
4. Additions within a version are not allowed; a later addition is version 6.

## Version 2: what it adds

The complete list (each optional; absent, version 1's behaviour):

| Where | Key | Values |
| --- | --- | --- |
| a numeric key | `tin`, `tout` | slopes, value per second (smooth segments) |
| `layer` | `reference` | `stand` or `start` (additive clips) |
| `entry`, `exit` | `posture` | `stand` or `seated` |
| `exit` | `next` | also `[{ name, weight }]` |
| `ik` | `look` | `{ space, x?, y?, weight, eyes? }` |
| `ik.hand0`, `ik.hand1` | `space` | also `pelvis`, `neck`, `thigh0/1`, `shin0/1`, the other arm's `uarm`, `farm`, `hand` |
| `ik.hand0`, `ik.hand1` | `rot`, `reach`, `fold` | keys (degrees); `wrist` or `hand`; `forward` or `back` |
| `swaps` | keys | the step 2 slots and their attachments |
| `order` | values | `farHandFront`; `{ move, after \| before }` or a list of them |
| top level | `pins` | `{ foot0?, foot1? }`, keys 0..1 |
| top level | `springs` | `{ <farm0/1, hand0/1, bow0/1, head, hair, scarf, tuft0/1>: { fields, mix? } }` |

Not taken: per-clip control of which swaps a layer owns (the survey's `layer.swaps`): a clip already owns only the slots it keys
with a non-null value.

## Version 3: what it adds

The complete list (each optional; absent, version 2's behaviour):

| Where | Key | Values |
| --- | --- | --- |
| `ik` | `footFront`, `footBack` | foot targets, the feet by stance, resolved when the clip starts |
| `ik.foot0`, `ik.foot1`, `ik.footFront`, `ik.footBack` | `relative` | `true`: keyed `x`, `y`, `roll` are offsets from the captured contact |
| `pins` | `footFront`, `footBack` | foot locks by stance |

Not taken: relative hand and hip targets (a hand already reaches into bone spaces, which move with the body), and stance names for
the leg bones' channels (a stepping or kicking leg is left to the IK).

## Version 4: what it adds

The complete list (each optional; absent, version 3's behaviour):

| Where | Key | Values |
| --- | --- | --- |
| `loop` | `cyclic` | `true`: the seam keys share one tangent across the wrap ([Cyclic loops](#cyclic-loops-v4)) |
| top level | `overlap` | 0 to 4: later sampling down the neck, head, forearms and hands ([Overlap](#overlap-v4)) |

`idle_breathe`, `sit_idle` and `hands_on_knees` use it (1 November 2026). `idle_breathe` had shared slopes set by hand at its seam
(`tin`/`tout`); the cyclic rule replaces them with the slope across the wrap.

## Version 5: what it adds

2 November 2026 (`claude/keypose-fit`) in the lab's JavaScript player; 3 November 2026 in the Swift player (`FigureClip` reads it
with the lab's checks, `FigureActionPlayer` layers and samples it, and the strips follow the deformed rest points, a rigid part
then cut into tiles; `FigureDeform.swift`; the deformed meshes match the lab's within 0.001 px, `DeformTests`). No bundled clip
uses it yet. The complete list (optional; absent, version 4's behaviour):

| Where | Key | Values |
| --- | --- | --- |
| top level | `deform` | `{ <part>: { box, lattice, shapes, weight } }`: corrective deformations of her painted parts ([Deform](#deform-v5)) |

The Swift side follows [the research note](../../../docs/research/2026-11-02-keypose-from-sketch.md), "The Swift side", steps 1 to
4 and 7; the step 2 slots (`slotPose()`) and the GPU mesh (`FigureMesh`) do not draw a deformation yet (`FigureSkin.deform(_:_:displacedBy:)`
is the call a mesh renderer makes per vertex).

## Example

```json
{
  "format": "longroad-clip", "version": 1, "name": "wave", "duration": 1.5,
  "layer": { "track": "gesture", "mask": { "uarm0": 1, "farm0": 1, "hand0": 1 } },
  "bones": {
    "uarm0": { "rot": [ { "t": 0, "v": 4 }, { "t": 0.5, "v": 150, "ease": "out" }, { "t": 1.1, "v": 150 }, { "t": 1.5, "v": 4 } ] },
    "farm0": { "rot": [ { "t": 0, "v": 10 }, { "t": 0.5, "v": 40 }, { "t": 0.7, "v": 10 }, { "t": 0.9, "v": 40 }, { "t": 1.5, "v": 10 } ] }
  },
  "events": [ { "t": 1.1, "name": "canInterrupt" } ]
}
```

## Appendix: State machine (`states.json`)

How the app's triggers choose the next action: a small table, `clips/states.json`, read by a "director" that drives the player
above through its public calls (`startWalking`, `startStanding`, `stop`, `walk`, `play`, `release`, `setSeat`, `update`) and adds
nothing to it. The JavaScript director is `createDirector` in `lab/editor-states.js` (the editor's 状态机 mode previews it in the
app's picture); `node tools/editor_check.js` checks the file and runs the director. A Swift director will implement the same rules.

Status: prototype, 30 October 2026, branch `claude/editor-v2`. **The triggers are placeholders:** when actions play in the app is
Roger's decision (handoff, open question 2). This appendix belongs to the editor lane; the rest of this file to the rig lane.

`states.json` is not a clip: clip readers skip it (and `clip.schema.json`), and no clip may be named `states`. Nor is `poses.json`, the
pose library (format `longroad-poses`, [LIBRARY.md](LIBRARY.md)); no clip may be named `poses`.

### The file

One JSON object. Unknown keys are errors, as in clips.

| Key | Default | Meaning |
| --- | --- | --- |
| `format`, `version` | required | `"longroad-states"`, `1`. |
| `title`, `note` | | For people. |
| `seed` | `1` | Whole number ≥ 0: seeds the director's random choices. |
| `initial` | required | The state the figure starts in. |
| `triggers` | `{}` | `name → { title?, note? }`. Names are `lower_snake_case`; the app fires them by name. |
| `states` | required | `name → state` (below), at least one. Names are `lower_snake_case`. |
| `transitions` | `[]` | A list (below). Order matters: it breaks ties in routes and fixes the order of weighted draws. |

A **state** has exactly one of:

- `locomotion`: `"walk"` (the procedural walk) or `"stand"`;
- `clip`: a clip's name. `loop` (default: whether the clip has a `loop`) says the state holds the clip's loop while it lasts.

Optional: `title` (for people) and `at`: `[x, y]`, where the editor draws the state (readers ignore it).

A **transition**:

| Key | Default | Meaning |
| --- | --- | --- |
| `from` | required | A state, or `"*"` (any state; needs a `trigger`). |
| `to` | required | A state. |
| `trigger` | none | The trigger that takes it. Without one the transition is **automatic** (below). |
| `after` | none | Automatic only: taken this many seconds after entering `from`. |
| `crossfade` | the target clip's `fade.in` | Seconds the target clip fades in over what plays. |
| `footPlant` | `false` | While walking, start at the next foot plant. |
| `canInterrupt` | `true` | `false`: wait until the current state's clip has finished (a held loop: the end of its current cycle). |
| `weight` | `1` | > 0. Several transitions eligible at the same moment: one is drawn by weight. |

### Rules

1. **Start.** The director starts the player walking (`walk`) or standing at the given place; a clip state starts standing and plays
   its clip.
2. **Triggers.** `fire(name)` looks at the transitions from the current state and from `"*"` with that trigger. None: the trigger
   is ignored. Otherwise one is drawn (rule 7) and becomes the **pending** transition, replacing an earlier pending one.
3. **Waits.** A pending transition starts on the first update where none of these holds:
   - `footPlant` while the player is walking, until a `footPlant` event, unless the target stops on a plant anyway (a `stand`
     state, or a clip whose `entry.locomotion` is `stand`; the player's stop always lands on a foot plant);
   - `canInterrupt: false` while the current state's clip has not finished (a held loop: until its next `loopStart`).

   With `canInterrupt: true` it starts at once; the player still holds a new clip on the same track until the current clip's first
   `canInterrupt` event (Events, entry, exit, loops).
4. **Taking a transition** makes `to` the current state at once, and asks the player:
   - to a **clip** state: if the current state holds a loop whose `exit.next` is that clip, `release()` (the player chains it); if
     the current, unheld clip chains to it by `exit.next`, nothing (it follows at the end); otherwise `play(clip, { fade:
     crossfade })`, after `setSeat(null)` when the clip uses seat space and the current state is not a clip (the seat goes where
     the clip starts);
   - to **walk**: `release()` a held loop, then `walk()` (the player starts once its tracks are empty);
   - to **stand**: `release()` a held loop, and `stop()` if walking; a clip fades out to the stand by itself.

   A released loop with an `exit.next` plays that clip on its way out (for example `sit_idle` → `stand_up`).
5. **Following the player.** The state's clip has *finished* at its `clipEnd`, or when its `exit.next` starts; then the state
   becomes the target of the automatic transition to a state that plays that clip (any such state if there is none).
6. **Automatic transitions** (no `trigger`, `from` the current state itself):
   - with `after`: once the time in the state reaches it (the smallest `after` first);
   - without: when the state's clip has finished; to a clip state already when the clip is within `crossfade` of its end, as the
     player does for `exit.next`. Never from a held loop or a locomotion state.

   A clip state that finishes with no automatic transition returns to the first `stand` state once the player is idle.
7. **Weighted draws.** With more than one candidate: `r = rng() × (sum of weights)`, and the first candidate in file order whose
   running sum of weights exceeds `r` wins. `rng` is mulberry32 (Player) seeded with `seed`, drawn only for such choices, so the
   same table, seed and calls give the same frames.
8. **Routes** (optional for readers; the editor uses it). `travel(state)` takes the shortest route by number of transitions
   (breadth-first, in file order), firing each leg's trigger when the figure reaches the leg's start and waiting for automatic
   legs: `sit_idle` → `walk` goes `rise`, then `stand_up` ends in `stand`, then `go`. A trigger fired by hand cancels the route.

### Checks

`parseStates` rejects format errors (unknown keys, a missing clip or state, `after` with a trigger, a weight ≤ 0). The editor also
warns about states the initial state cannot reach, a clip state whose clip chains (`exit.next`) somewhere its automatic transitions
do not go, a held loop with no way out, and unused triggers.

### Limits of version 1

- The player cannot cut a clip short; only loops are released. A transition out of a clip that is not a loop therefore waits for
  the clip's `canInterrupt` event (same track) or its end.
- A state whose clip is on the `gesture` track plays over whatever the body does; a transition from it to a `body` clip does not stop
  the gesture.
- No conditions, priorities or cooldowns: the app decides when to fire a trigger.

### Example

```json
{
  "format": "longroad-states", "version": 1, "seed": 7, "initial": "walk",
  "triggers": { "stop": { "title": "停下" }, "idle": { "title": "发呆" } },
  "states": { "walk": { "locomotion": "walk" }, "stand": { "locomotion": "stand" },
    "scratch": { "clip": "scratch_head" }, "stretch": { "clip": "stretch" } },
  "transitions": [
    { "from": "walk", "to": "stand", "trigger": "stop", "footPlant": true },
    { "from": "stand", "to": "scratch", "trigger": "idle", "weight": 2 },
    { "from": "stand", "to": "stretch", "trigger": "idle" },
    { "from": "scratch", "to": "stand" },
    { "from": "stretch", "to": "stand" },
    { "from": "stand", "to": "stretch", "after": 30 }
  ]
}
```
