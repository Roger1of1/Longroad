# Smoothness baseline of the action player

1 November 2026, branch `claude/smooth-baseline` (from `claude/player-smooth` at `720b0f4e`). Roger wants the figure's animation
to become industry-top smooth. Before anyone optimizes, this records an objective baseline: a measuring tool for the action
player and its numbers over the whole clip library. **Nothing in the player changed**: `lab/rig.js` and `Sources/FigureRig` are
untouched; this branch adds a tool, a probe mode, a test, this report and the raw scores.

- Tool: `examples/character-parts-lab/tools/motion/smoothness.js`, run as `node tools/motion.js smooth` (from
  `examples/character-parts-lab`). Test: `node examples/character-parts-lab/tools/test_smoothness.js`.
- App probe mode: `tools/figure-rig/app-probe/run.sh shimmer [OUT.json]` (strip shimmer, Swift, Linux).
- Raw scores for later diffs: [`smoothness-baseline.json`](smoothness-baseline.json) (format `longroad-smoothness`, version 1).

The Swift port in `Sources/FigureRig/` matches the lab within 0.0007 px, so the lab's joints are the app's joints. The art
measures (swaps, strips) and the frame pacing are about what the app draws and when.

## How to run

```sh
cd examples/character-parts-lab
node tools/motion.js smooth                       # the text report, about 10 s for 31 scenes (twice each, see "ablation")
node tools/motion.js smooth wave sit_idle         # some clips only (a path to a variant file plays it in place of the clip)
node tools/motion.js smooth --compare ../../docs/research/smoothness-baseline.json [--strict]
                                                  # what moved against the baseline; --strict exits 1 if any score got worse
# This baseline, with the frame-pacing model and the app probe's strip shimmer:
FIGURE_PROBE_DIR=/tmp/my-probe ../../tools/figure-rig/app-probe/run.sh shimmer /tmp/shimmer.json
node tools/motion.js smooth --md --pacing --shimmer /tmp/shimmer.json --out ../../docs/research/smoothness-baseline.json
node tools/test_smoothness.js                     # the metrics on synthetic signals (11 tests, about 1 s)
```

`--compare` lists every clip, transition and baseline score that moved by more than 10 % and an absolute floor (for example 30
px/s for the worst pop, 0.1 px for skate), and the shimmer rows when both files carry them.

## Method

**Scenes.** Every clip is played in the contexts of the existing transition audit (`tools/motion/transitions.js`, `scenesFor`
and its timings): a body clip, or a gesture that needs the stand, after a 2 s walk-in and a stop on a foot plant, then 0.45 s of
standing and the walk on; a gesture that may start anywhere (nod, shrug, wave, wipe_sweat, yawn) over the walk and also from the
stand; a seated clip after `sit_down` and 1.5 s of `sit_idle`, then `sit_idle` and `stand_up`; the sit chain itself. One change:
a held loop is released only after it has wrapped twice, so every loop seam is crossed twice (the audit releases after 2.5 s,
which never reaches the seam of `hands_on_knees`). Three baselines with no clip: the walk (4.5 s), the stand (6.5 s), and the
walk stopping on a foot plant, standing 1.45 s and starting again. 31 scenes in all, played at the player's 240 Hz with decisions
on the 30 fps grid, as the app's stage takes them; walk set C, 5° slope, seed 7.

**Points.** Every joint (hip, waist, neck, head base, head, shoulders, elbows, wrists, knees, ankles), the hand's palm and
fingertips, the heel, ball and toe tip, the eye and the scarf's tip: 27 points. Units are PSD px (240 a rig unit; the figure is
1168 px tall, so 1 px is about 1.5 mm at life size). On Home's 402 pt layout one PSD px is 0.0946 pt, 0.28 device px at @3x.

**Measures and thresholds.**

| Measure | Definition | Threshold |
| --- | --- | --- |
| Speed, acceleration, jerk | First, second, third finite differences per point, at 240 Hz and at 30 fps (every 8th substep) | — |
| 30 fps step | How far a point moves between two drawn frames, as the screen shows it (the app's stage draws the walk, its stop and its start in place, so there the root's travel is taken out) | A step over 60 px (5.7 pt on Home, 1800 px/s) strobes |
| Pop | A substep whose velocity change \|p(k) − 2p(k−1) + p(k−2)\| × 240 is at least the floor and N times its local median (±24 substeps, leaving out the substep and two either side). Substeps within 3 are one pop; points popping within 3 substeps are one event, reported by its worst point | Floor 300 px/s (1.25 px off the path in one substep; the transition audit calls 600 "reads as a pop"), N = 4 |
| Pop kind | jump (C0: the point moves in one substep and carries on), kink (C1: one substep alone), snap (a step in acceleration: the change stays high afterwards), burst (a sharp turn over a few substeps) | — |
| Break at an instant | The same velocity change in excess of its local median at each key of a playing clip, each fade's start and end, each loop seam and each stop/start edge | 60 px/s over the median and 4 times it |
| Skate | A heel or ball within 0.1 px of the ground for at least 12 substeps is planted; its skate is how far it moves along the ground from where it was planted, its slide the fastest it moves then | — |
| Jitter | The hip's and the root's fourth difference over √70: white noise of s px reads s, any path up to a cubic reads 0 | — |
| Swaps | Each change of a slot's attachment: its source (a clip, a blink, the look-at), the art's alpha centroid shift and the share of painted pixels that change (lab v2 stand-ins, from which the app's bundled attachments are cut), and the part's speed then | — |
| Eyes | The eye at 30 fps: blinks and how many frames show the half-closed eye; the look-at's eye switching; one-frame flicker | — |

**Causes.** Each pop gets candidate causes from what happens within 6 substeps (25 ms): a loop seam, a clip starting or ending,
a covered clip leaving the track, an IK effector or the look-at switching on or off, the walk's stop or start and where in it,
a foot changing its pivot (heel or ball), a limb near full reach, a foot plant or other event, a clip key, a fade in progress.
Each scene is also played a second time with the follow-through springs off (ablation): a pop that shrinks below half without
them is tagged as the springs'. No pop in the library was.

**Scores.** Per clip, over the frames its instance is on the track (the worst over its scenes); per transition, over each
boundary of the audit's `boundariesOf` and 0.15 s either side (the worst over the scenes it appears in): the worst 30 fps jerk,
the largest 30 fps step and the frames over 60 px, the pop count and the worst pop, the break count and the worst break, skate
and hip jitter. The per-joint peaks (speed, acceleration, jerk at both rates) are in the JSON's `joints`.

### What is approximate

- The swaps' art jump is measured on the lab's v2 stand-ins at full resolution. The app draws the first PSD's parts with
  attachments cut from the same stand-ins (same boxes, scaled down); its eye is the `features` and `eye_hi` pair, so the eye
  numbers are close, not exact.
- The strip shimmer's drawn change is measured on a 4 px grid over each strip's tile (its source less the overlap), not over
  the painted pixels; the "with overlaps" column counts the overlaps and folds too and is an upper bound.
- The frame pacing is a model, not a device measurement: the late-frame rate (2 %), the timestamp jitter (0.3 ms) and which
  date SwiftUI hands the view are assumptions (see the section).
- The 30 fps grid has one phase (frames at multiples of 1/30 s from the scene's start); another phase moves the 30 fps jerk and
  step a little. The 30 fps step ignores the stage's recentring (at most 2 px a frame).
- Causes are candidates within 25 ms. Two were confirmed by tracing the substeps: the walk start's knee pop is the stepping foot's
  roll crossing 0 (it changes pivot from ball to heel at 197°/s), and wipe_sweat's is its IK weight starting over a gap of about
  600 px.
- No clip in the library uses the look-at effector (`look`), so look-at transitions are not exercised.

## Where the roughness comes from

Ranked by how visible and how frequent. The joint paths themselves are clean: in 31 scenes there are only 7 unique pops over
the rule (28 scene instances), no jumps (C0), no whole-body hop, no foot skate and no jitter worth the name.

1. **30 fps strobing of fast gestures.** 10 of 25 clips have frames where a point steps more than 60 px between two drawn
   frames: cheer 244 px (23 pt on Home) at the near fingertips, 19 frames over 60 px; stretch 165 px (31 frames); scratch_head
   152 (19); wave 142 (18); wipe_sweat 141 (22); shade_eyes 139 (17); yawn 138 (14). The walk's own swing foot steps up to 79 px
   (7.5 pt) a frame, 39 frames in 4.5 s. Cause: the 30 fps cap against gesture speeds up to 7600 px/s at the fingertips (cheer;
   about 11 m/s at life size). The curves are smooth; the frame rate cannot show them.
2. **The foot's pivot switch.** `footFromContact` and `contactOf` turn the foot about the heel for roll ≥ 0 and about the ball
   below it: continuous in position, not in velocity. When the roll crosses 0 while changing, the ankle's velocity steps. Every
   walk start (24 of 24 scenes) has a 557 px/s break at the stepping knee about 0.47 s into the start (u = 0.82 of its 0.57 s);
   kick_stone has 815 px/s at its contact. The transition audit sees the same start event at the ankle (344 px/s).
3. **IK blends starting or ending over a large gap.** An effector's weight eases in over a short time while its target is far
   from the hand: the hand's acceleration steps (a snap). wipe_sweat's far hand 816 px/s (IK `hand1` on at 0.667 s, 0.13 s ramp,
   about 600 px gap); pick_up's near hand 377 and 331 px/s where its IK `hand0` ramp starts and ends (0.83 and 0.93 s), its
   elbow 278 px/s between; stand_up's near hand 184 px/s as `hand0` lets go (0.367 s, at the sit_idle hand-over);
   crouch_tie_shoe's elbow 317 px/s where the arm turns from straightening to bending under the ramp. Turning the
   follow-through springs off changes these by a fifth or less either way (ablation): none is the springs'.
4. **Acceleration steps at keys on short, fast segments.** The clips' curves are C1 at every key (the analytic check finds one
   slope break in the library, sit_down's shoulders at 1.367 s, 2.2 px/s, bezier into smooth), but cubic Hermite curves are not
   C2: acceleration steps at each key. On short fast segments that reads as a snap: scratch_head's far hand 242 and 165 px/s,
   kick_stone's foot 222 and 120 px/s, shrug's wrist 112, sit_down's elbow 82, shade_eyes' hand 75. 24 of the 27 breaks at keys
   are snaps.
5. **Instant art swaps on parts that are still.** pick_up swaps the eye open → smile while the head moves 7 px/s (the eye art's
   centroid moves 20.2 px, 61 % of its painted pixels change) and the near hand relaxed → hold at 36 px/s (8.9 px, 18 %);
   sit_stretch_legs closes the eyes open → closed with no half frame (18.9 px, 61 %). The same swaps on a fast part are masked
   (cheer's fists at 3400–5500 px/s). Blinks show their half frame every time (61 blinks, 3.5 frames each at 30 fps); half ↔
   closed moves 18.3 px of eye art by design.
6. **Frame pacing (model).** One frame a vsync late is a hitch of a vsync's motion: the walk's swing foot (2387 px/s relative to
   the hip) steps 39.8 px (3.8 pt) more at 60 Hz, 19.9 px (1.9 pt) at 120 Hz. If the pose's time is the callback's or the
   schedule's rather than the presentation time, the late frame is also drawn that far off and snaps back. If the minimum
   interval is tested against jittered timestamps, about 59 % of frames take a vsync longer (an average of 23 fps at 60 Hz, 26 fps
   at 120 Hz, swing-foot step error RMS 14 px at 60 Hz). Needs a device trace to settle.
7. **Strip budget switches.** `FigureStripBudget` switches between 3 and 6 px 0–4 times per clip (13 of 25 clips never; the
   seated clips 2–4 times), each a one-frame change of a part's drawing of up to 7.5 px (scratch_head's far forearm; 0.7 pt,
   about 2 device px at @3x), 6.5 px on the far thigh in the seated clips. The tiles also re-cut on almost every frame at one
   tolerance (every one of the walk's 89 frame-to-frame steps, about 10 strips each time), which by construction stays within
   the 3 px tolerance (0.28 pt).
8. **The stop's and the start's edges.** In every scene that stops and starts: 221 or 204 px/s at a knee as the start begins,
   116 px/s (near knee) as the stop begins.
9. **A loop seam.** hands_on_knees' seam (3.1 s → 0.9 s) breaks the head's velocity by 172 px/s at the eye, every wrap;
   sit_idle's and idle_breathe's seams are clean.
10. **Draw-order flips, skate and jitter: small.** 18 draw-order changes (`nearArmFront` 4 on and off, `farHandFront` 5 on and
    off), the moved hand at 463–4939 px/s then. Planted feet drift at most 0.03 px outside the walk and 0.20 px in its stance;
    the hip's jitter is at most 0.0015 px RMS; the root has none.

## Tables

### Worst 15 velocity breaks

Seven unique pops pass the rule; the next eight largest breaks (at keys, edges and seams, under the 300 px/s floor) complete the
fifteen. Size: the velocity change in one 1/240 s substep (for a break, its excess over the local median).

| # | Size (px/s) | Kind | Joint | Where | At | Cause | Scenes |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 816 | snap (pop) | far fingertips | inside wipe_sweat, over the walk | 0.67 s into it | IK `hand1` of wipe_sweat on (key at 0.667 s) | 1 |
| 2 | 815 | kink (pop) | far knee | inside kick_stone | 0.81 s into it | the far foot's pivot switches ball → heel (roll crosses 0 at 248°/s); its contact event | 1 |
| 3 | 557 | burst (pop) | far knee | the walk starting | u = 0.82 of the start | the far foot's pivot switches ball → heel (197°/s) | 22 |
| 4 | 557 | burst (pop) | near knee | the walk starting | u = 0.82 of the start | the near foot's pivot switches ball → heel (197°/s) | 2 |
| 5 | 377 | snap (pop) | near fingertips | inside pick_up | 0.84 s into it | IK `hand0` of pick_up on (key at 0.833 s) | 1 |
| 6 | 331 | snap (pop) | near fingertips | inside pick_up | 0.93 s into it | IK `hand0` reaches 1; its contact event (key at 0.933 s) | 1 |
| 7 | 317 | burst (pop) | near elbow | inside crouch_tie_shoe | 0.90 s into it | the elbow turns from straightening to bending under the IK ramp (key at 0.900 s) | 1 |
| 8 | 278 | snap | near elbow | inside pick_up | 0.867 s | key of pick_up (IK `hand0` ramp) | 1 |
| 9 | 242 | snap | far fingertips | inside scratch_head | 1.633 s | key of scratch_head (a scratching stroke) | 2 |
| 10 | 222 | snap | far ball | inside kick_stone | 0.700 s | key of kick_stone (the kick) | 1 |
| 11 | 221 | burst | far knee | the walk starting | its first substep | stand → start | 22 |
| 12 | 204 | snap | near knee | the walk starting | its first substep | stand → start | 2 |
| 13 | 184 | snap | near fingertips | hand-over sit_idle → stand_up | 0.367 s into stand_up | IK `hand0` lets go | 3 |
| 14 | 172 | kink | eye | loop seam of hands_on_knees | each wrap | the loop's end and start velocities differ | 2 |
| 15 | 165 | snap | far fingertips | inside scratch_head | 1.000 s | key of scratch_head | 2 |

Also under the floor: 120 (kick_stone's toe at 1.233 s), 116 (the stop begins, near knee, 24 scenes), 112 (shrug's wrist at
1.3 s, in its fade out to the walk). Breaks by kind of instant: keys 27 (snap 24, burst 3; worst 628 px/s, wipe_sweat's IK
start measured as excess); stop/start edges 3 (worst 221); seams 1 (172); fade edges 1 (112).

### Per clip

Jerk at 30 fps in thousands of px/s³; the largest 30 fps step and the frames whose step exceeds 60 px; the worst break's joint
and instant.

| Clip | Jerk (k px/s³) | Largest step (px) | Frames > 60 px | Pops | Worst pop (px/s) | Breaks | Worst break (px/s) | Skate (px) | Hip jitter (px) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| cheer | 4493 | 244 (near fingertips) | 19 | 0 | - | 0 | - | 0.01 | 0.0002 |
| crouch_tie_shoe | 533 | 53 (head) | 0 | 1 | 317 | 3 | 295 (near elbow, key at 0.900 s) | 0.01 | 0.0004 |
| deep_breath | 123 | 4 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| hands_on_knees | 890 | 56 (near fingertips) | 0 | 0 | - | 3 | 172 (eye, loop seam) | 0.01 | 0.0006 |
| idle_breathe | 123 | 4 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| kick_stone | 1304 | 64 (far heel) | 1 | 1 | 815 | 5 | 222 (far ball, key at 0.700 s) | 0.01 | 0.0001 |
| look_around | 123 | 21 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| look_up_sky | 123 | 17 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| nod | 558 | 51 (near fingertips) | 0 | 0 | - | 0 | - | 0.01 | 0.0009 |
| pick_up | 1523 | 61 (near fingertips) | 1 | 2 | 377 | 4 | 355 (near fingertips, key at 0.833 s) | 0.01 | 0.0005 |
| scratch_head | 1933 | 152 (far fingertips) | 19 | 0 | - | 6 | 242 (far fingertips, key at 1.633 s) | 0.01 | 0.0000 |
| shade_eyes | 1289 | 139 (far fingertips) | 17 | 0 | - | 1 | 75 (far fingertips, key at 2.800 s) | 0.01 | 0.0000 |
| shift_weight | 123 | 5 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| shrug | 719 | 63 (near fingertips) | 2 | 0 | - | 3 | 112 (near wrist, key at 1.300 s) | 0.01 | 0.0010 |
| sit_down | 504 | 39 (near elbow) | 0 | 0 | - | 1 | 82 (far elbow, key at 1.533 s) | 0.01 | 0.0007 |
| sit_idle | 949 | 47 (eye) | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| sit_look_around | 257 | 22 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| sit_stretch_legs | 160 | 26 | 0 | 0 | - | 0 | - | 0.01 | 0.0000 |
| stand_up | 1044 | 57 (near fingertips) | 0 | 0 | - | 4 | 181 (near fingertips, key at 0.367 s) | 0.01 | 0.0014 |
| step_back | 177 | 25 | 0 | 0 | - | 0 | - | 0.01 | 0.0001 |
| step_forward | 253 | 25 | 0 | 0 | - | 0 | - | 0.02 | 0.0001 |
| stretch | 1693 | 165 (near fingertips) | 31 | 0 | - | 1 | 66 (near wrist, key at 2.400 s) | 0.01 | 0.0001 |
| wave | 835 | 142 (near fingertips) | 18 | 0 | - | 0 | - | 0.01 | 0.0010 |
| wipe_sweat | 3605 | 141 (far fingertips) | 22 | 1 | 816 | 1 | 628 (far fingertips, key at 0.667 s) | 0.01 | 0.0009 |
| yawn | 2005 | 138 (far fingertips) | 14 | 0 | - | 0 | - | 0.01 | 0.0010 |

The 123k jerk of the quiet stand clips is the stop's last settle, which falls inside their instance's first frames.

### Per transition

Each boundary's window and 0.15 s either side, the worst over the scenes it appears in. The fade-ins from the stand that read
232k jerk and a 26 px step all inherit them from the stop that ends just before them.

| Transition | Scenes | Jerk (k px/s³) | Step (px) | Pops | Worst pop (px/s) | Breaks | Worst break (px/s) | Skate (px) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| the walk starting | 24 | 1053 | 55 | 1 | 557 | 1 | 221 (far knee) | 0.03 |
| hand-over sit_idle -> stand_up | 3 | 984 | 47 | 0 | - | 1 | 184 (near fingertips) | 0.01 |
| loop seam of hands_on_knees | 1 | 128 | 5 | 0 | - | 1 | 172 (eye) | 0.01 |
| the walk stopping on a foot plant | 24 | 846 | 51 | 0 | - | 1 | 116 (near knee) | 0.03 |
| fade out of shrug to the walk | 1 | 719 | 63 | 0 | - | 2 | 112 (near wrist) | 0.00 |
| hand-over sit_down -> sit_idle | 3 | 487 | 24 | 0 | - | 1 | 82 (far elbow) | 0.01 |
| fade out of scratch_head to the stand | 1 | 1933 | 152 | 0 | - | 0 | - | 0.01 |
| fade in of wipe_sweat from the stand | 1 | 1371 | 141 | 0 | - | 0 | - | 0.01 |
| fade in of cheer from the stand | 1 | 1282 | 56 | 0 | - | 0 | - | 0.03 |
| fade in of wipe_sweat from the walk | 1 | 1199 | 139 | 0 | - | 0 | - | 0.00 |
| fade in of shade_eyes from the stand | 1 | 1168 | 139 | 0 | - | 0 | - | 0.03 |
| fade out of wave to the stand | 1 | 819 | 135 | 0 | - | 0 | - | 0.01 |
| fade out of wave to the walk | 1 | 786 | 138 | 0 | - | 0 | - | 0.00 |
| fade out of wipe_sweat to the walk | 1 | 770 | 51 | 0 | - | 0 | - | 0.00 |
| fade in of scratch_head from the stand | 1 | 715 | 113 | 0 | - | 0 | - | 0.03 |
| fade out of wipe_sweat to the stand | 1 | 710 | 17 | 0 | - | 0 | - | 0.01 |
| fade in of wave from the walk | 1 | 706 | 142 | 0 | - | 0 | - | 0.00 |
| fade in of wave from the stand | 1 | 650 | 133 | 0 | - | 0 | - | 0.01 |
| fade in of nod from the walk | 1 | 558 | 51 | 0 | - | 0 | - | 0.00 |
| fade out of yawn to the walk | 1 | 526 | 50 | 0 | - | 0 | - | 0.00 |
| fade in of shrug from the walk | 1 | 520 | 55 | 0 | - | 0 | - | 0.00 |
| fade in of yawn from the walk | 1 | 506 | 50 | 0 | - | 0 | - | 0.00 |
| fade in of stretch from the stand | 1 | 459 | 48 | 0 | - | 0 | - | 0.03 |
| fade out of nod to the walk | 1 | 415 | 51 | 0 | - | 0 | - | 0.00 |
| fade out of shrug to the stand | 1 | 414 | 61 | 0 | - | 0 | - | 0.01 |
| fade in of nod from the stand | 1 | 360 | 17 | 0 | - | 0 | - | 0.01 |
| fade in of sit_down from the stand | 3 | 315 | 26 | 0 | - | 0 | - | 0.03 |
| fade in of hands_on_knees from the stand | 1 | 284 | 39 | 0 | - | 0 | - | 0.03 |
| fade in of shrug from the stand | 1 | 277 | 47 | 0 | - | 0 | - | 0.01 |
| hand-over sit_look_around -> sit_idle | 1 | 257 | 21 | 0 | - | 0 | - | 0.01 |
| fade in of step_forward from the stand | 1 | 253 | 26 | 0 | - | 0 | - | 0.03 |
| fade out of shade_eyes to the stand | 1 | 245 | 40 | 0 | - | 0 | - | 0.01 |
| fade in of crouch_tie_shoe, deep_breath, idle_breathe, kick_stone, look_around, look_up_sky, pick_up, shift_weight, step_back from the stand (each) | 1 | 232 | 26 | 0 | - | 0 | - | 0.03 |
| fade out of stand_up to the stand | 3 | 214 | 27 | 0 | - | 0 | - | 0.01 |
| loop seam of sit_idle | 3 | 188 | 27 | 0 | - | 0 | - | 0.01 |
| fade out of stretch to the stand | 1 | 143 | 11 | 0 | - | 0 | - | 0.01 |
| fade out of pick_up to the stand | 1 | 130 | 10 | 0 | - | 0 | - | 0.01 |
| fade out of hands_on_knees to the stand | 1 | 97 | 13 | 0 | - | 0 | - | 0.01 |
| hand-over sit_idle -> sit_stretch_legs | 1 | 94 | 20 | 0 | - | 0 | - | 0.01 |
| hand-over sit_idle -> sit_look_around | 1 | 87 | 18 | 0 | - | 0 | - | 0.01 |
| fade out of nod to the stand | 1 | 63 | 9 | 0 | - | 0 | - | 0.01 |
| fade out of look_up_sky to the stand | 1 | 23 | 5 | 0 | - | 0 | - | 0.01 |
| hand-over sit_stretch_legs -> sit_idle | 1 | 19 | 3 | 0 | - | 0 | - | 0.01 |
| fade out of crouch_tie_shoe, deep_breath, look_around, cheer, shift_weight, step_forward, step_back, kick_stone, yawn to the stand; fade in of yawn from the stand; loop seam of idle_breathe | 1 | 8–15 | 3–4 | 0 | - | 0 | - | 0.01 |

### Baselines

| Scene | Jerk (k px/s³) | Step (px) | Pops | Worst pop (px/s) | Skate outside / in the walk (px) | Hip jitter RMS / peak (px) | Root jitter RMS / peak (px) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| the walk, 4.5 s (legs included) | 1229 | 79 | 0 | - | 0.00 / 0.20 | 0.0010 / 0.006 | 0.0000 / 0.000 |
| the stand, 6.5 s | 8 | 4 | 0 | - | 0.00 / 0.00 | 0.0000 / 0.000 | 0.0000 / 0.000 |
| the walk stopping, standing 1.45 s, starting again | 1051 | 52 | 1 | 555 | 0.03 / 0.20 | 0.0015 / 0.022 | 0.0000 / 0.001 |

### Swaps and draw order

The art jump of each kind of swap (lab v2 stand-ins), with every clip that makes it.

| Swap | Sources (count) | Art centroid moves (px) | Painted pixels changed | Part speed at the change (px/s) |
| --- | --- | --- | --- | --- |
| eye open ↔ smile | cheer, pick_up (2 each way) | 20.2 | 61 % | 7 (pick_up, on) – 1039 |
| eye open → closed, no half frame | sit_stretch_legs (1) | 18.9 | 61 % | 30 |
| eye half ↔ closed | blinks (55, 54); deep_breath, hands_on_knees, look_around, sit_stretch_legs, stretch, yawn (9, 10) | 18.3 | 50 % | 2–1328 |
| eye open ↔ half | blinks (55, 54); 10 clips (16, 17) | 0.8 | 23 % | 3–1322 |
| eye open ↔ up | look_up_sky's own swap (1 each way) | 1.2 | 10 % | 8 (on), 430 (off) |
| hand_near relaxed ↔ fist | cheer (1 each way) | 11.7 | 29 % | 3921–5507 |
| hand_far relaxed ↔ fist | cheer (1 each way) | 11.4 | 24 % | 3442–5304 |
| hand_near relaxed ↔ hold | pick_up (1 each way) | 8.9 | 18 % | 36 (on), 508 (off) |
| hand_near relaxed ↔ open | stretch, wave (3 each way) | 1.5 | 19 % | 1640–3812 |
| mouth smile ↔ yawn | yawn (2 each way) | 0.1 | 81 % | 77–1091 |
| hand_far relaxed ↔ open, hand_near relaxed ↔ palm_up | scratch_head, shade_eyes, stretch, yawn; shrug | 0: no image of its own, the default is drawn | — | 80–2721 |

Draw order: 18 changes (`nearArmFront` on 4 and off 4, `farHandFront` on 5 and off 5); the moved hand at 463–4939 px/s then.

Eyes at 30 fps: 61 blinks in 31 scenes, every one with a half-closed frame, 3.5 frames each (half and closed). The look-at's eye
switched twice, both look_up_sky's own swap; no one-frame flicker and no switching within a frame at 240 Hz.

### Strip shimmer (Swift, app probe)

`tools/figure-rig/app-probe/run.sh shimmer`: each bundled clip as the DEBUG preview plays it (`FigureActionStage` program
`.clip`, one turn, a seated clip sitting down first), 30 fps, young body, Steady, 5°, with `RigPoseSource.stripBudget` (fine 3
px, coarse 6 px, coarse above 260 strips, fine again below 150). "Drawn change at a switch": the same pose cut at 3 px and at 6
px, the largest move of a part's drawing (PSD px) at the frames where the budget switched; "any frame": the same over every third
frame, what a switch there would cost.

| Clip | Frames | Tolerance switches | Frames at 6 px | Strip-count changes at one tolerance | Mean change (strips) | Drawn change at a switch (px) | Part | Any frame: max / median (px) | With overlaps, max (px) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| walk (FigureRig, 3 px, no budget) | 90 | 0 | 0 | 89 | 9.8 | - | - | - | - |
| cheer | 105 | 2 | 2 | 73 | 7.1 | 5.08 | shoe_near | 7.57 / 4.24 | 6.91 |
| crouch_tie_shoe | 186 | 2 | 117 | 98 | 8.4 | 6.56 | thigh_far | 6.56 / 5.25 | 25.65 |
| deep_breath | 198 | 0 | 0 | 69 | 2.4 | - | - | 5.88 / 3.90 | 5.77 |
| hands_on_knees | 228 | 3 | 111 | 105 | 5.8 | 5.66 | thigh_near | 6.33 / 5.47 | 6.33 |
| idle_breathe | 402 | 0 | 0 | 87 | 2.0 | - | - | 4.25 / 3.80 | 4.32 |
| kick_stone | 96 | 0 | 0 | 49 | 7.4 | - | - | 6.01 / 3.84 | 6.94 |
| look_around | 156 | 0 | 0 | 58 | 3.4 | - | - | 5.63 / 3.90 | 5.34 |
| look_up_sky | 132 | 0 | 0 | 51 | 2.5 | - | - | 4.24 / 3.93 | 4.46 |
| nod | 54 | 0 | 0 | 20 | 3.5 | - | - | 6.11 / 3.43 | 6.11 |
| pick_up | 132 | 2 | 74 | 73 | 8.5 | 5.42 | thigh_near | 6.34 / 4.86 | 12.89 |
| scratch_head | 102 | 2 | 5 | 57 | 9.6 | 7.50 | farm_far | 7.68 / 3.72 | 7.68 |
| shade_eyes | 132 | 0 | 0 | 66 | 6.8 | - | - | 6.84 / 6.51 | 7.36 |
| shift_weight | 180 | 0 | 0 | 52 | 2.2 | - | - | 4.30 / 3.77 | 4.48 |
| shrug | 69 | 2 | 20 | 31 | 10.7 | 6.50 | farm_far | 6.50 / 3.60 | 6.50 |
| sit_down | 327 | 3 | 230 | 171 | 8.0 | 6.53 | thigh_far | 6.62 / 5.55 | 9.66 |
| sit_idle | 464 | 4 | 307 | 220 | 8.3 | 6.53 | thigh_far | 6.62 / 5.55 | 10.72 |
| sit_look_around | 404 | 2 | 324 | 193 | 6.6 | 6.53 | thigh_far | 6.98 / 5.55 | 9.73 |
| sit_stretch_legs | 410 | 4 | 271 | 211 | 7.4 | 6.53 | thigh_far | 6.21 / 5.55 | 10.54 |
| stand_up | 314 | 3 | 217 | 164 | 8.2 | 6.53 | thigh_far | 6.62 / 5.55 | 9.66 |
| step_back | 90 | 0 | 0 | 51 | 4.3 | - | - | 5.96 / 5.38 | 5.81 |
| step_forward | 85 | 0 | 0 | 46 | 4.3 | - | - | 6.69 / 5.20 | 6.99 |
| stretch | 108 | 0 | 0 | 64 | 6.9 | - | - | 7.51 / 3.97 | 6.86 |
| wave | 99 | 0 | 0 | 56 | 4.6 | - | - | 4.70 / 3.63 | 5.58 |
| wipe_sweat | 90 | 0 | 0 | 49 | 9.2 | - | - | 7.38 / 3.80 | 8.18 |
| yawn | 153 | 2 | 46 | 61 | 5.6 | 5.54 | farm_far | 7.42 / 3.97 | 11.62 |
| director tour (60 s) | 1800 | 2 | 221 | 904 | 7.8 | 6.33 | thigh_far | 7.67 / 5.02 | 12.06 |

Reading: a switch changes the drawing of one part for one frame by 5–7.5 px (0.5–0.7 pt on Home, 1.4–2.1 device px at @3x),
mostly the far thigh as the figure sits or rises, which is where the budget was meant to act. The strip count changes on most
frames at a fixed tolerance (the tiles follow the bend); by construction each re-cut stays within the tolerance of the lab's
deformation, 3 px (0.28 pt). The 25.65 px "with overlaps" of crouch_tie_shoe is the fully bent knee's fold, where the strips
overlap with different maps at any tolerance.

### Frame pacing

**How the app turns a frame into time.** `SceneAnimationClock` wraps `TimelineView(.animation(minimumInterval: 1/30, paused:))`
and hands `timeline.date` to its content; `WatercolorFigureLayer` asks the pose source for `time:
date.timeIntervalSinceReferenceDate` and places a walking segment at `Travel.position(at: date)`. `RigPoseSource` advances the
walk's `FigureRig` or the actions' `FigureActionStage` to that time; both interpolate linearly between the two 240 Hz steps around
it (`FigureRig.skeleton()`, `FigureActionPlayer.interpolated()`), so the sample time is not quantized; the stage takes its
decisions on a 1/30 s grid from its start (`FigureActionStage.tick`) but poses the engine at the exact time (`engineNow`). The
time is therefore the TimelineView context's date: SwiftUI documents it as the date from the schedule that triggered the update,
a callback or schedule time, **not a presentation timestamp** (TimelineView offers none; `CADisplayLink.targetTimestamp` would
be one). Whether the `.animation` schedule's dates are the callback's wall-clock time or a fixed grid, and how the minimum
interval is tested, cannot be settled off a device; the model below covers each case.

**Model.** 6000 frames at 60 and 120 Hz (2 and 4 vsyncs a 30 fps frame). "late render": a frame shown one vsync late with
probability 2 % (the callback, and its date, on time); "late update, interval": the update itself one vsync late, the minimum
interval counting from it; "late update, grid": the same with the schedule's dates on a fixed 1/30 s grid; "threshold": the
update fires at the first callback at least 1/30 s after the last, timestamps jittered by 0.3 ms. Date: "callback" (when the
update ran), "grid" (the schedule's date), "target" (the vsync it is shown at, the ideal). "Drawn off": the pose's time against
the time it is on screen, times the speed; "step error": the step's deviation from 1/30 s of motion. Speeds of the walking figure:
swing foot (near toe tip) 2387 px/s peak, 1140 RMS relative to the hip; hand 1372 / 934; head 62 / 39; the hip's travel 783 (only
on screen if the figure or the ground moves at the walk's own speed).

| Display | Model | Date | Shown intervals (vsyncs: frames) | Sample spacing SD (ms) | Irregular frames | Pose time vs shown, max (ms) | Swing foot drawn off (px) | Swing foot step error max / RMS (px) | Hip travel drawn off (px) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 60 Hz | late render | callback | 1: 117, 2: 5765, 3: 117 | 0.00 | 0.0 % | 16.3 | 39.0 | 0.0 / 0.00 | 12.8 |
| 60 Hz | late render | target | 1: 117, 2: 5765, 3: 117 | 3.29 | 3.9 % | 0.0 | 0.0 | 39.8 / 3.75 | 0.0 |
| 60 Hz | late update, interval | callback = target | 2: 5880, 3: 119 | 2.32 | 2.0 % | 0.0 | 0.0 | 39.8 / 2.68 | 0.0 |
| 60 Hz | late update, grid | grid | 1: 125, 2: 5749, 3: 125 | 0.00 | 0.0 % | 16.3 | 38.9 | 0.0 / 0.00 | 12.8 |
| 60 Hz | late update, grid | callback = target | 1: 125, 2: 5749, 3: 125 | 3.40 | 4.2 % | 0.0 | 0.0 | 39.8 / 3.88 | 0.0 |
| 60 Hz | threshold | callback | 2: 2448, 3: 3551 | 7.94 | 59.6 % | 1.3 | 3.0 | 42.3 / 14.44 | 1.0 |
| 60 Hz | threshold | target | 2: 2448, 3: 3551 | 8.19 | 59.2 % | 0.0 | 0.0 | 39.8 / 14.62 | 0.0 |
| 120 Hz | late render | callback | 3: 111, 4: 5777, 5: 111 | 0.00 | 0.0 % | 8.2 | 19.5 | 0.0 / 0.00 | 6.4 |
| 120 Hz | late render | target | 3: 111, 4: 5777, 5: 111 | 1.60 | 3.7 % | 0.0 | 0.0 | 19.9 / 1.83 | 0.0 |
| 120 Hz | late update, interval | callback = target | 4: 5878, 5: 121 | 1.17 | 2.0 % | 0.0 | 0.0 | 19.9 / 1.35 | 0.0 |
| 120 Hz | late update, grid | grid | 3: 107, 4: 5785, 5: 107 | 0.00 | 0.0 % | 8.2 | 19.5 | 0.0 / 0.00 | 6.4 |
| 120 Hz | late update, grid | callback = target | 3: 107, 4: 5785, 5: 107 | 1.57 | 3.6 % | 0.0 | 0.0 | 19.9 / 1.79 | 0.0 |
| 120 Hz | threshold | callback | 4: 2515, 5: 3484 | 3.86 | 58.6 % | 1.3 | 3.2 | 22.5 / 7.06 | 1.0 |
| 120 Hz | threshold | target | 4: 2515, 5: 3484 | 4.11 | 58.1 % | 0.0 | 0.0 | 19.9 / 7.24 | 0.0 |

**Reading.** When every frame lands on its vsync, sampling is exactly 1/30 s and nothing is lost. A frame one vsync late always
costs a hitch of one vsync's motion (39.8 px of swing foot at 60 Hz, 3.8 pt on Home; 19.9 px, 1.9 pt at 120 Hz). If the date is
not the presentation time, the late frame is also drawn that far behind and the next one catches up: the same size again, in
the other sense. With a presentation timestamp only the uneven step remains. The "threshold" rows are the knife-edge case:
1/30 s is exactly two (or four) vsyncs, so a test of jittered timestamps against it fails on about 59 % of frames, giving 23 fps
at 60 Hz and 26 fps at 120 Hz with a constant 2/3 (4/5) cadence judder. A device trace settles which case holds: log
`timeline.date` deltas against `CACurrentMediaTime()` and the display link's timestamps in a DEBUG build.

## Reproducing and comparing

The raw scores are in [`smoothness-baseline.json`](smoothness-baseline.json): `thresholds`, per clip (`clips`), per transition
(`transitions`, with how many scenes each was measured in), `baselines`, the 60 largest grouped `pops` and `breaks`, `swaps`,
`orders`, `eyes`, `causes`, the clips' own `keyBreaks`, the per-joint peaks (`joints`: speed, acceleration and jerk at 240 Hz and
at 30 fps), and the `pacing` model and `shimmer` probe rows this report quotes. A later run with `--compare` against it lists
what moved; the player is deterministic, so an unchanged player and library compare with no rows.
