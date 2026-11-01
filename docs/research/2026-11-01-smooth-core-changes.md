# Smooth player, core changes

1 November 2026, branch `claude/smooth-core` (from `claude/player-smooth` at `720b0f4e`, with `claude/smooth-baseline` at
`16e6b2f3` merged for its measuring tool). Roger asked for the figure's animation to become "业内顶级流畅丝滑". This branch carries
out the player items of the [research](2026-11-01-smooth-player-research.md) (section (d), items 2, 5, 6, 7 and 9) and two items the
[smoothness baseline](2026-11-01-smoothness-baseline.md) added, in the lab player (`examples/character-parts-lab/lab/rig.js`, the
reference) and the Swift port (`Sources/FigureRig/`), which keeps matching the lab within 0.001 px on the goldens. Nothing is merged;
Roger decides.

How the numbers were taken:

- `node tools/motion.js smooth --compare ../../docs/research/smoothness-baseline.json` (from `examples/character-parts-lab`): the
  baseline lane's tool, 31 scenes at 240 Hz, every score that moved by more than 10 % and its floor.
- `node tools/motion.js audit --transitions`: the round 6 transition audit, before and after.
- For the loop seams, the research appendix's method made concrete: each looping clip held for four wraps in the lab player (level
  ground, seed 7, breathing and blinks off so only the clip moves), the speed of the fastest of head, hands, elbows and hip at each
  wrap (PSD px/s) and its lowest within 0.5 s of the wrap.

Units: PSD px (the figure is 1,168 px tall; 1 px is 0.1 pt on Home).

| # | Item | State | Default |
| --- | --- | --- | --- |
| 1 | Cyclic loop seams (research item 2) | done | on for the three loops that use it (format version 4, `loop.cyclic`) |
| 2 | Fades sized by the pose gap (research item 5) | done; the "best walk phase" part not done | on (`gapFades`); no library clip changes |
| A | The foot's pivot in the air (baseline report, item 2) | done | on; feet on the ground and the walk unchanged |
| B | IK blends over large gaps (baseline report, item 3) | done as an option: it trades the snaps for a faster middle | off (`c2Weights`) |
| 3 | Layered idle (research item 6) | done | off (`idle: 0`); `idle: 1` or `2` to compare |
| 4 | Overlap by a per-bone lag (research item 7) | done | off: a clip key, `overlap` (version 4), 0 in every clip |
| 5 | Asymmetric blink (research item 9) | done | off (`blinkShape: 'even'`) |

## 1. Cyclic loop seams

**What changed.** A loop may say `loop.cyclic: true` (clip format version 4). Its two seam keys (at `loop.start` and `loop.end`)
are then one key across the wrap: their automatic tangent is taken from the last key before the end, through the seam, to the first
key after the start, with the usual turning-point and 3 × limit rules ([FORMAT.md, "Cyclic loops"](../../examples/character-parts-lab/clips/FORMAT.md#cyclic-loops-v4)).
So the entry into the loop, the wrap and the exit after `release()` pass the seam at one speed. A cyclic loop that ends with the clip
keeps wrapping while it fades out after `release()` (it used to run into the clip's end, where a seam with speed would stop at
once). Clips without the flag sample bit for bit as before (the `player`, `walk`, `meshes` and `metrics` fingerprints in
`test_player.js` are unchanged).

- Where: `clipSeam`, `seamTangent`, `keyTangent`, `sampleKeys`, `sampleClip`, the wrap in `stepActions` (`lab/rig.js`);
  `FigureClip.Loop.cyclic`, `cyclicSeam`, `seamTangent`, `tangent`, `value(of:at:seam:)` (`FigureClip.swift`), `PlayableClip.seam`
  and the wrap in `stepActions` (`ActionPlayerActions.swift`), the still (`FigureActionStill.swift`); the schema, the parsers'
  version rules (version 4), the editor's graph and checker (curves and lints sampled as played), `motion-tune.js` (a retime keeps
  the flag).
- Clips moved to it: `idle_breathe`, `sit_idle`, `hands_on_knees` (version 2 → 4). `idle_breathe` had shared slopes set by hand at
  its seam (`tin`/`tout`); they were one-sided (each equal to the slope on one side), and the cyclic rule replaces them.
- New lint (`clip_check.js`): "loop seam stops", when every channel that moves inside a loop comes to rest at its seam. Before the
  change it fired on `sit_idle` (7 channels) and `hands_on_knees` (8); after, on none.

**Numbers.**

| Loop | Fastest point at the wrap (px/s), before → after | Its lowest within 0.5 s | Head at the wrap (°/s) | Chest at the wrap (°/s) |
| --- | --- | --- | --- | --- |
| `sit_idle` (0–3.2 s) | 0.8 → 36.2 | 0.8 → 7.1 | 0.56 → 10.3 | 0.04 → 4.0 |
| `hands_on_knees` (0.9–3.1 s) | 7.5 → 53.8 | 7.5 → 14.0 | 1.84 → 12.3 | 0.09 → 6.3 |
| `idle_breathe` (0–6.4 s) | 9.6 → 10.0 | 9.6 → 10.0 | 1.63 → 2.45 | 0.29 → 0.29 |

- Smoothness tool against the baseline: 0 worse, 7 better, all at `hands_on_knees`' seam: its velocity break at each wrap
  172 → 0 px/s (the eye: it arrived at the seam at rest and left it at 145 px/s), the seam's 30 fps jerk 128k → 19k px/s³, the clip's
  worst break 172 → 65 px/s.
- Transition audit: `sit_idle` 1.1 → 0.0 ("nothing moves for 0.63 s at the end before the clip lets go" is gone). `idle_breathe`
  keeps its 1.8 ("nothing moves for 1.07 s"): it is not its seam (that already carried speed), but the clip as a whole, whose fastest
  point moves at 17 px/s against the audit's 15 px/s line for "still". The research's "14 of 14 channels flat at the wrap" for
  `idle_breathe` missed its hand-set slopes; its finding for `sit_idle` and `hands_on_knees` holds.
- Goldens: the Swift player matches the lab within 0.0007 px on all 14 sequences (one new, `v4_cyclic_loops`: `hands_on_knees`
  wrapping twice and released, then `idle_breathe` released 0.05 s before its next wrap) and 144 stills. Changed: the four sequences
  that play `sit_idle`, from its first wrap on (up to 5.2 px), and three stills (`sit_idle` at 0.8 s, 0.96 px; `idle_breathe` at
  1.6 s, 0.23 px).

**Media.** [`1-loop-seams-speed.png`](../specs/ui-mocks/actions/smooth/core/1-loop-seams-speed.png): the fastest point's speed
over two and a half turns of each loop, before (orange) and after (blue), the wraps dashed: `sit_idle` no longer drops to zero
at the seam, `hands_on_knees` no longer drops and jumps. [`1-sit_idle-seam.gif`](../specs/ui-mocks/actions/smooth/core/1-sit_idle-seam.gif):
`sit_idle` in the Home picture, before (原来) and after (循环接缝不停), as the scene plays it (one turn held, then the stand-up).

**For Roger.** The three idles now keep moving through their seams; the look of the loops is otherwise unchanged. One look at the
GIF is enough. `idle_breathe` reads as almost still between its sways by design (its amplitude); item 3 below is the opt-in that adds
a little life to a standing figure.

## 2. Fades sized by the pose gap

**What changed.** The player sizes a clip's fade by the pose gap it covers ([FORMAT.md, "Fades from the gap"](../../examples/character-parts-lab/clips/FORMAT.md#fades-from-the-gap)):
`fade = max(own, min(0.6 s, 1.875 × g / 800 px/s))`, `g` measured as the transition audit measures a crossfade (hands, elbows and
head from the neck, the hip from the root; only the points the clip moves). At the start, from the figure as it is to the clip's first
still; the way out (into the next clip, or to the stand) decided when the clip starts, from its last still, so the exit begins that
long before the end; and as a fade out begins with nothing under the clip, at least long enough for the gap to the locomotion as it
is (the walk's swinging arms), which the old fade could not see. A fade the caller gives (`play(name, { fade })`, the director's
`crossfade`) is played as given; `gapFades: false` (Swift `Options.gapFades`) restores the clips' own fades.

- Where: `gapPoints`, `poseGap`, `gapFade`, `stillOf`, `fadeInFor`, `fadeOutFor`, `belowNow`, `exitFade`, and their use in
  `startInstance`, `beginExit`, `cutTrack`, `processQueue`, `stepActions` (`lab/rig.js`); `GapPoint`, `Instance.out`,
  `fadeIn(for:)`, `fadeOut(for:)`, `belowNow`, `exitFade` and `PlayerTuning.fadeSpeed`/`fadeLongest` (`ActionPlayerActions.swift`,
  `ActionPlayerLocomotion.swift`), `Options.gapFades`. `tracks()` now also reports each instance's `fadeIn` and `out`. The motion tools
  take `--player '{"gapFades":false}'` (audit, smooth) and `compare --players` (an option off and on, side by side).
- **The speed, tuned with the audit.** The research suggested about 1,000 px/s. Played over the walk, the clips as they were before
  round 6 (frozen in `tuning-examples/sources/`) still showed one swoop at 1,000 (the old `shrug`'s exit to the walk, 2.1 m/s at life
  size); at 800 px/s (about 1.2 m/s) none. Round 6's own hand-set fades work out at 690–790 px/s, so 800 is what Roger already
  approved by eye.
- Not done: entering a gesture at the walk phase with the smallest gap (wait up to half a cycle). It is not needed for any clip now
  (the gaps over the walk are covered by the fades), and it would delay a gesture by up to 0.54 s, which Roger may not want; it can
  follow if a gesture needs it.

**Numbers.**

- The library: **no clip changes**. Every gap asks for less than the clip's fade (the largest: `shrug`, `wave` and `yawn` from the walk,
  146–148 px, asking 0.34–0.35 s of 0.35–0.40 s; `sit_look_around` into `sit_idle`, 76 px, 0.18 of 0.20 s). The `player`, `walk`,
  `meshes` and `metrics` fingerprints are unchanged, and so is the version 1 stretch the app plays in Release (its gap from the stand is
  7 px). The transition audit and the smoothness tool show no change against item 1.
- The clips before round 6, transition audit with each clip's own fades → with gap fades (over the walk, as the audit plays a gesture
  that may start anywhere):

  | Clip (before round 6) | Own fade in / out | Gap fade in / out | Audit findings, own → gap |
  | --- | --- | --- | --- |
  | `shrug` | 0.12 / 0.25 s | 0.32 / 0.38 s | score 3.9 → 0.0; both swoops (3.4 and 2.6 m/s) and both snaps gone |
  | `wave` | 0.15 / 0.30 s | 0.32 / 0.30 s | the swoop (2.8 m/s) gone; a snap at the fade in (vis 2.0) remains: round 6 also changed its keys |
  | `wipe_sweat` | 0.15 s in | about 0.34 s (147 px) | its swoop (2.8 m/s) gone |

  The fastest hand's speed relative to the neck in the first 0.15 s of the fade in: `shrug` 1,720 → 1,327 px/s, `wave` 1,662 →
  1,369 px/s; at `shrug`'s exit to the walk 2,107 → 1,370 px/s.
- Goldens: Swift matches the lab within 0.0007 px. The library's sequences are bit-identical; three changed where the test clips
  have short fades over large gaps (`v2_reach_order`'s `t_reach` leaves earlier and the run ends at step 662 instead of 734;
  `t_look` fades in longer over the walk in `v2_cut`; the frozen version 1 `scratch_head` over `sit_idle` in `v1_frozen_clips`,
  steps 1032–1872, before its stretch, which is unchanged).

**Media.** [`2-gap-fades-speed.png`](../specs/ui-mocks/actions/smooth/core/2-gap-fades-speed.png): the fastest hand's speed through
`shrug` and `wave` (as they were before round 6) over the walk, own fades (orange) against gap fades (blue): the spikes at the start
(and `shrug`'s at its exit) are the swoops. [`2-shrug-gap-fade.gif`](../specs/ui-mocks/actions/smooth/core/2-shrug-gap-fade.gif): that
`shrug` over the walk, 原来（固定淡入） and 按姿势差定长.

**For Roger.** Nothing to decide for the library as it is: it plays exactly as he approved. The rule is a guard, so that a clip made
from his words later does not swoop in or out even when its fade is short.

## A. The foot's pivot in the air

From the [smoothness baseline](2026-11-01-smoothness-baseline.md) (its cause 2). **What changed.** `footFromContact` and `contactOf`
turn a foot about its heel when its roll is above 0 and about its ball below: continuous in position, not in velocity, so a roll that
crosses 0 while it changes broke the ankle's speed in one 1/240 s step. Every crossing in the library happens with the foot in the
air (the start's stepping foot 41 px up at 197°/s, `kick_stone`'s kick 10 and 28 px up, `step_forward`'s 18 px up). A foot whose
flat-heel point is above the ground now turns about a pivot that moves from the ball to the heel within a band around flat (the
two pivots' offsets blended by smoother; the band 15° wide either side from about 14 px up, narrowing to nothing on the ground). A
foot on the ground pivots exactly as before, since a loaded foot rolls on the edge it stands on (a first try that blended on the
ground too made the stepping clips' planted feet skate and their 30 fps jerk worse, so it was dropped). The inverse (`contactOf`)
finds a contact in the band by eight steps of fixed-point iteration, within 0.003 px. On another body the band's height scales with
its legs.

- Where: `PIVOT_BAND`, `PIVOT_LIFT`, `pivotWidth`, `footOffset`, `footFromContact`, `contactOf` (`lab/rig.js`); `pivotBand`,
  `pivotLift`, `pivotWidth`, `footOffset`, `foot(_:support:ground:)`, `contact(_:support:ground:)` (`ClipKinematics.swift`; the
  callers pass the ground's tangent).
- **The walk**: the steady walk (`FigureRig`, `WalkSolver`, Release's walk on Home) has its own stance model and never calls these;
  its `walk`, `meshes` and `metrics` fingerprints are unchanged, bit for bit. Its own heel-to-ball switch happens with the foot flat
  and at rest, so it has no break to fix.
- **Release**: the app plays one clip in Release, the version 1 stretch after a focus session, then walks on with one start step;
  that step's foot in the air changes by up to about 2 px for a few frames (the knee's 557 px/s break goes). `FigureRig` is not one of
  the versioned engines (`docs/architecture.md`, section 6), and the stop and start fix of 31 October set the precedent (no version
  change for the player's output); the app probe's stretch check still passes (hand-over 3.571 s after the end at phase 0.501). The
  `player` fingerprint in `test_player.js` moved (`a6aadc1d…` → `fb0d1f25…`): only feet in the air within 15° of flat changed.

**Numbers.** Smoothness tool against the baseline: 0 worse; the walk starting 1 pop → 0 (worst 557 → 0 px/s), its 30 fps jerk 1,053k
→ 927k px/s³; `kick_stone` 1 pop → 0 (815 → 0 px/s), its breaks at instants 5 → 4; the stop-and-start baseline 555 → 0 px/s.
Transition audit: the player's own finding "the walk starting: the near ankle jumps in speed by 344 px/s" (under all 25 clips) is
gone; `kick_stone` 0.7 → 0.6; nothing new. Goldens: the sequences with a stop or a start or a stepping clip change by up to 2.8 px
in a few samples where a foot is in the air near flat (none in the others), and 12 stills of `kick_stone`, `step_forward`,
`step_back` and the test steps by up to 2.8 px; Swift matches within 0.0007 px.

**Media.** [`A-foot-pivot-knee.png`](../specs/ui-mocks/actions/smooth/core/A-foot-pivot-knee.png): the faster knee's speed at 240 Hz
through a start from the stand and through `kick_stone`, before (orange: the vertical steps are the breaks) and after (blue). A GIF
would not show it: the break lasts one 1/240 s step.

**For Roger.** Nothing to decide: a one-step knee "click" in every start of the walk (and in the kick) is gone; nothing else moves.

## B. IK weight ramps over large gaps

From the [smoothness baseline](2026-11-01-smoothness-baseline.md) (its cause 3). **What was asked.** An IK weight that ramps from 0
to 1 (or back) over a short time while the target is far from the limb's own pose makes a step in the hand's acceleration at the
ramp's ends: `wipe_sweat`'s far hand 816 px/s (0.13 s over about 600 px), `pick_up` 377 and 331, `crouch_tie_shoe`'s elbow 317,
`stand_up` 184. The ramps are `smooth` key segments from 0 to 1 with flat slopes: a cubic, C1 but not C2 at its ends.

**What changed.** A player option, `c2Weights` (lab and Swift, **off by default**): an IK weight or foot-lock segment that leaves and
arrives flat follows the quintic `smoother` (C2 at both keys) instead of the cubic. Other segments and every held weight are
unchanged. The lab's tools take it as `--player '{"c2Weights":true}'`; one new golden sequence (`opt_c2_weights`: `pick_up`,
`wipe_sweat`, `sit_down` → `sit_idle` → `stand_up`) plays with it, Swift within 0.0007 px.

**Why off.** Measured with the smoothness tool, it removes the snaps but makes the middle of each ramp 25 % faster:

| Clip | Off (cubic) | On (quintic) |
| --- | --- | --- |
| `wipe_sweat` | worst pop 816 px/s, worst break 628 | no pop, worst break 98; 30 fps jerk 3,605k → 5,056k px/s³ |
| `pick_up` | 2 pops (377, 331) | 3 pops; jerk 1,523k → 2,501k; largest 30 fps step 61 → 74 px |
| `stand_up` | worst break 181 (184 at the hand-over from `sit_idle`) | 78 (0 at the hand-over); jerk 1,044k → 1,353k |
| `sit_down`, `hands_on_knees` | | jerk up 12 % and 39 %, one more 60 px frame in `hands_on_knees` |

Against the baseline: 26 scores better and 14 worse with it on (0 worse with it off). The cause is in the clips, not the curve: a
hand pulled 400–600 px to its target in 0.10–0.13 s moves at 3,000–4,000 px/s whatever the ramp's shape. The fix that removes both
the snap and the speed is in the clips: start those IK ramps earlier and make them longer (about 0.3 s), or key the arm's own pose
closer to the target so the gap is small. Sizing the ramp by the gap in the player (as item 2 sizes fades) would stretch
`wipe_sweat`'s ramp past its own hold (about 1.4 s for 600 px at 800 px/s), so it was not done.

**Media.** [`B-c2-weight-ramps.png`](../specs/ui-mocks/actions/smooth/core/B-c2-weight-ramps.png): the hand's speed at 240 Hz
through `wipe_sweat`'s and `pick_up`'s IK ramps, cubic (orange) and quintic (blue).

**For Roger.** Whether to retune `wipe_sweat` and `pick_up` (longer, earlier reaches) through the figure-motion flow; the option stays
off unless he prefers it after seeing them.

## 3. Layered idle (opt-in)

**What changed.** A player option `idle` (lab and Swift, **0 by default: nothing changes**): four small sines with mutually unrelated
periods are added like the breath, scaled by `idle × (1 − the walk's share)`: the head ±0.6° every 5.3 s, the chest ±0.4° every
11.7 s, the hip ±1 px along the ground every 7.9 s, the neck ±0.3° every 3.7 s (the research's own numbers, not Live2D's), their
phases drawn from the seed with a generator of their own, so blinks, breaths and weighted exits draw as before. The stand's pinned
feet hold the legs. ([FORMAT.md, "Player"](../../examples/character-parts-lab/clips/FORMAT.md#player).) A clip-level switch (a clip
that wants stillness turning it off) is not added: it would be a new format key, and the option is a matter of taste first.

- Where: `IDLE_LAYERS`, `idlePhase` (`initAuto`) and the lines after the breath in `compose` (`lab/rig.js`); `Automatic.idleLayers`,
  `idlePhase` and the same place in `compose` (Swift), `Options.idle`.
- Numbers (standing 24 s): the head is up to 3.9 px from where it would be without the layers at `idle: 1` (7.8 px at `idle: 2`),
  the near hand 3.0 px (5.9), the feet not at all (under 0.01 px), nothing in the walk; the head's mean speed standing goes from 5.4
  to 5.9 px/s at `idle: 1` (the breath is most of it). One new golden sequence (`opt_idle_layers`, `idle: 1.5`: 8 s standing, `idle_breathe`, walking on), Swift within
  0.0007 px.

**Media.** [`3-idle-layers.gif`](../specs/ui-mocks/actions/smooth/core/3-idle-layers.gif): `idle_breathe` in the Home picture, 原来,
微动 1 (`idle: 1`) and 微动 2 (`idle: 2`). [`3-idle-head-speed.png`](../specs/ui-mocks/actions/smooth/core/3-idle-head-speed.png): the
standing head's speed over 24 s, breath only against `idle: 1`.

**For Roger.** Stillness or life (the research's open question 4): should a standing or seated figure always move a little? `idle: 1`
is very quiet next to the breath; `idle: 2` reads as a person shifting slightly. Off unless he wants it.

## 4. Overlap by a per-bone lag (opt-in)

**What changed.** A clip key `overlap` (clip format version 4; 0 to 4; absent or 0 in every clip, so nothing plays differently):
the neck, the head, the forearms and the hands are sampled `lag × overlap` later, the lag growing down each chain (neck 0.02 s, head
0.04 s, forearm 0.03 s, hand 0.06 s; the research's numbers), so the parts further out follow the ones they hang from. Under an IK
target on that limb (a hand target, or the look-at for the neck and head) the lag gives way by the target's weight, so contacts hold
and nothing jumps as the target fades in or out; in a held loop that has wrapped the lagging time wraps too. ([FORMAT.md,
"Overlap"](../../examples/character-parts-lab/clips/FORMAT.md#overlap-v4).)

- Where: `OVERLAP_LAG`, `OVERLAP_IK`, `sampleClip` (and the instance's `wrapped`), `parseClip`, `clipMinVersion` (`lab/rig.js`); the
  schema; `FigureClip.overlap`, `PlayableClip.overlapLag`, `overlapIK`, `overlapWeights`, `time(_:at:ik:wrapped:)`, `Instance.wrapped`
  (Swift). The motion tools write the key after `fade`.
- Checks: a test clip `t_overlap` (overlap 1.5: an arm swing, a nod, then a hand target on the chest that takes the arm) plays in a new
  golden sequence `v4_overlap` (over the walk, then from the stand) and in the stills; Swift within 0.0007 px.
- Seen on two gestures (`wave`, `scratch_head` at overlap 1 and 2): `wave` audits clean at both (side view and transitions).
  `scratch_head` at overlap 1 gets a side-view warning: its far elbow, which the clip swings from pointing back (−47°) to forward
  (+38°) as the hand leaves the head, stays bent backwards 17° for 4 frames (22° at overlap 2), because the forearm lags through that
  flip. A clip whose elbow flips like that should keep overlap 0 (or have it tuned per bone, which the key does not offer).

**Media.** [`4-wave-overlap.gif`](../specs/ui-mocks/actions/smooth/core/4-wave-overlap.gif) and
[`4-scratch_head-overlap.gif`](../specs/ui-mocks/actions/smooth/core/4-scratch_head-overlap.gif): 原来, 跟随 1 (`overlap: 1`) and
跟随 2 (`overlap: 2`) side by side in the Home picture.

**For Roger.** Whether the gestures should "bend rather than swing" this way, and how much (1 or 2): if yes, the clips he picks get
`overlap` in their files (version 4) through the figure-motion flow; `scratch_head` is the one to leave out.

## 5. Asymmetric blink (opt-in)

**What changed.** A player option `blinkShape` (`'even'`, the default, as before; or `'asymmetric'`). An asymmetric blink closes
fast and opens slowly, as people blink (and as Live2D times it): it lasts 1.6 times the drawn length (0.16 to 0.24 s instead of 0.10
to 0.15 s), half closed for its first 20 %, closed to 50 %, half closed for the last 50 %. The random draws are the same, so the
blinks come at the same moments and nothing else moves. ([FORMAT.md, "Player", Blinks](../../examples/character-parts-lab/clips/FORMAT.md#player).)

- Where: the options, the blink's length and `blinkState` (`lab/rig.js`); `FigureActionPlayer.Options.blinkShape`,
  `FigureActionPlayer.BlinkShape`, `blinkState(clock:shape:)` (`ActionPlayerAutomatic.swift`).
- Checks: a test in `test_player.js` (same number of blinks, each 0.16 to 0.24 s, closed after at most 22 % and half for the last
  45 % or more); the golden sequence `opt_idle_layers` now also plays `blinkShape: 'asymmetric'`, and Swift matches it frame for
  frame (327 Swift tests pass on Linux).

**Numbers.** What a viewer sees at 30 fps (20,000 blinks of each shape, random lengths and frame phases; H half, C closed):

| | Frames a blink | Of them closed | Most common patterns |
| --- | --- | --- | --- |
| even (now) | 3.74 | 1.49 | HCCH 45 %, HCH 32 %, HHCH 7 % |
| asymmetric | 6.01 | 1.80 | HCCHHH 37 %, HCHHH 14 %, HCCHH 14 % |

Every blink still shows a closed frame. The even blink opens as fast as it closes (often one half frame each side); the asymmetric
one closes in one half frame and opens through three.

**Media.** [`5-blink-strip.png`](../specs/ui-mocks/actions/smooth/core/5-blink-strip.png): the head at 30 fps from 2.70 s in
`idle_breathe` (seed 1), the same blink, even on top, asymmetric below.
[`5-blink-shape-quarter-speed.gif`](../specs/ui-mocks/actions/smooth/core/5-blink-shape-quarter-speed.gif): 原来（眨眼对称） and
慢睁眼 side by side, 2.5 to 3.2 s at a quarter of the speed.

**For Roger.** Which blink he prefers; one look at the strip or the GIF is enough. It costs nothing to switch.

## Not done, and the baseline's other findings

These are notes for Roger; this branch does not change them.

- **The best walk phase to enter a clip** (research item 5's second half): not done. Clips still enter at the walk's phase of the
  moment; the fade sized by the gap (item 2) covers what this would have avoided.
- **Acceleration steps at keys on short, fast segments** (baseline finding 4; research item 10, C2 tangents): not done.
  `scratch_head`'s far hand (242 px/s at its key at 1.633 s), `kick_stone`'s foot (222 at 0.700 s) and `shrug`'s wrist (112) still
  snap at a key. The clip curves are cubic Hermite, smooth in speed but not in acceleration. Two ways: retime or add keys in those
  three clips through the figure-motion flow (no format change), or a C2 tangent rule as a new opt-in key (a clip format version
  and both players). The first is smaller.
- **Instant eye swaps without a half frame** (baseline finding 5): not changed. `sit_stretch_legs` closes the eyes open → closed in
  one frame, and `pick_up` swaps the eye open → smile while the head is nearly still. A one-frame `eyesHalf` key before each swap in
  those two clips would soften it (a clip edit, no format change); a player rule that puts a half frame between any open and closed
  eye swap is the other way (it changes the default frames, so fingerprints).
- **`idle_breathe` still audits as slow** (the stillness warning, 1.8): its loop is long and quiet by design; the cyclic seam (item 1)
  removed its stop at the wrap, not its slowness.

## What Roger decides

1. Items 2 and A are on by default. Item 2 changes no library clip (it guards clips made later). Item A changes the start step
   after Release's stretch by up to about 2 px for a few frames, with no version change (as the 31 October stop and start fix).
2. `c2Weights` (B): leave off, and retune `wipe_sweat` and `pick_up` instead?
3. `idle` (3): off, 1 or 2.
4. `overlap` (4): which gestures, 1 or 2 (not `scratch_head`).
5. `blinkShape` (5): even or asymmetric.
6. The three cyclic idles (1): one look on the Mac.
