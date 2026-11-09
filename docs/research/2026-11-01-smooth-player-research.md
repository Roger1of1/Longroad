# Smooth figure player: what the best runtimes do, and what we should change

1 November 2026. Branch `claude/smooth-research`, from `claude/player-smooth` at `720b0f4e`. Research only: no code, clip or
test changed. Roger asked for the figure's animation to become "业内顶级流畅丝滑" (smooth and silky at the industry's best).
This document compares our player with the open runtimes and the published techniques, measures where our motion is not
smooth, and ranks what to change. Nothing here is adopted until Roger decides; the 30 fps cap stays his call.

## (a) Summary

Our player is already ahead of the open 2D runtimes on the basics: it simulates at a fixed 240 Hz and interpolates between
steps (Spine's physics steps without interpolating the remainder, VRM's springs step once per frame), it evaluates exact cubic
Hermite curves (Spine and DragonBones pre-sample their Béziers into straight pieces), and its crossfades use a quintic weight that
starts and ends with zero velocity and acceleration (Spine and DragonBones mix linearly, Live2D with a sine). So the gap to
"silky" is not the curve maths. It is in six places; this lane measured four of them and the round 6 audit a fifth: **(1)** how
frames reach the screen: the app draws on a
`TimelineView` schedule capped at 30 fps and samples the schedule's date, and nobody has yet measured whether those frames are
evenly spaced on a device (Apple's guidance is to drive animation from the presentation time); **(2)** every held loop stops dead
at its seam: in `idle_breathe` all 14 keyed channels have zero slope at the wrap, so the standing figure freezes for about a
second every 6.4 s (the transition audit's "nothing moves for 1.07 s"); **(3)** the strip tessellation changes from frame to
frame: at 30 fps the tiles change on 21 to 100 % of frames and each change moves the paint by about 2 to 3.5 PSD px (median), up to 10 px when the
strip budget switches, and the budget's hysteresis band does not hold (a pose can need more than 260 strips at 3 px and fewer than
150 at 6 px, so it flips on consecutive frames at 60 fps); **(4)** hard switches the app makes without any blend: a new body or
spirit while Home is open replaces the walk in one frame (13 to 25 PSD px mean, up to 28 px); **(5)** fixed fade lengths that
leave "swoops" when the pose gap is large (fixed by hand for five clips in round 6); **(6)** at 30 fps the fast gestures jump
12 to 22 pt between frames (the hands in `wave` and `cheer`), which reads as strobing. The ranked list in section (d) starts with
measuring and fixing frame pacing, then the loop seams and the tessellation, then blends for the hard switches; most items are
small, deterministic and testable on Linux against the lab, and none adds a dependency.

## Method and limits

- **Read in this session** (raw source on GitHub, Apple's documentation JSON): the Spine 4.2 runtime's `AnimationState`,
  `Animation` (curves), `PhysicsConstraint`, `TransformConstraint` and `MeshAttachment` (spine-ts); DragonBonesJS's
  `AnimationState` and `BaseTimelineState`; rive-runtime's state machine, transitions, interpolators, linear animation instance
  and mesh; Live2D's CubismNativeFramework (eye blink, breath, physics, motion fades, easing) and its sample app's breath set-up;
  lottie-ios's keyframe interpolation; the VRM spring bone specification and UniVRM's `VRMSpringBone`; Daniel Holden's
  `Motion-Matching` repository (`spring.h`, `controller.cpp`) and `Spring-It-On`'s licence; Blender's `curve.cc` (auto handles);
  Apple's pages on ProMotion, `CADisplayLink`, `TimelineView`, `UIUpdateLink` and hitches. Line numbers below are as read on
  1 November 2026; the branches move.
- **Could not open**: theorangeduck.com (Holden's blog: "Spring-It-On", "Dead Blending") and unity.com are outside this
  session's allowed network domains; GDC Vault talks need a login. For those, this document relies on Holden's MIT code on
  GitHub, on search-result summaries and on what was known before this session, and says so where it does. Allowing
  theorangeduck.com and unity.com in the session's network settings would let a later lane check them.
- **Spine source.** The 30 October survey ([animation tools survey](2026-10-30-animation-tools-survey.md), section 4) advised not
  opening the Spine Runtimes at all because of their licence. This lane opened five spine-ts files because the lead asked for
  `AnimationState` and the 4.2 constraints by name. Everything below about Spine is described in our own words, as behaviour;
  nothing was copied, and an implementer should work from this description and from the papers, not from Spine's code.
- **Measured here** (scratch Swift package outside the repository linking `Sources/FigureRig`, Python over the clip JSON, and the
  lab's own `node tools/motion.js audit --transitions`; method in the appendix). Not committed: this lane changes no code.
- **Licences** (we learn from code; we never copy it or add it: the owner forbids third-party packages, MIT included):
  Spine Runtimes: Spine Runtimes License (integration needs a Spine Editor licence). DragonBonesJS: MIT. rive-runtime: MIT.
  Live2D Cubism Native Framework: Live2D Open Software License (the Core is proprietary; businesses above ¥10M revenue need a
  release licence). lottie-ios: Apache-2.0. UniVRM: MIT (the VRM specification repository shows no licence file at its root).
  Motion-Matching and Spring-It-On (Holden): MIT. Blender: GPL (concepts only).

## Our player today (what it already does)

| Area | What we have | Where |
|---|---|---|
| Time | Fixed 240 Hz steps; `pose()` interpolates the skeleton between the last two steps, so any frame time gets an exact pose; a gap over 2 s is skipped | `FigureActionPlayer.advance(to:)`, `interpolated()` ([FigureActionPlayer.swift](../../Sources/FigureRig/FigureActionPlayer.swift) lines 308, 483); `FigureRig.advance(to:)` |
| Curves | Exact cubic Hermite per segment; automatic tangents are monotone (zero at turning points and at the first and last key, limited to 3 × the smaller neighbouring slope); v2 `tin`/`tout`; CSS Béziers solved exactly; 2,649 of 2,657 segments in the 25 clips are `smooth` | `keyTangent`, `sampleKeys` ([rig.js](../../examples/character-parts-lab/lab/rig.js) lines 1122, 1131); `FigureClip.tangent`, `value(of:at:)` ([FigureClip.swift](../../Sources/FigureRig/FigureClip.swift) lines 1203, 1231) |
| Blending | Two tracks; within a track, instances stack and each lerps over what is below with weight `smoother(in) × (1 − smoother(out))` (quintic: C2 at both ends); an instance fully faded in drops those under it, so nothing dips toward a rest pose | `weightOf`, `compose` (rig.js 1535, 1724); `Instance.weight` ([ActionPlayerActions.swift](../../Sources/FigureRig/ActionPlayerActions.swift) line 106) |
| Locomotion | Stop on a foot plant, one-step start, hip path as a cubic with the speeds at both ends, the hop at stop and start fixed (31 October) | `locoPose`, `beginStop`, `beginWalk` (rig.js 1429–1530); `locomotionPose()` |
| Secondary | Critically damped exact springs by half-life (Holden's form) for the walk and the scarf; underdamped follow-through springs at 240 Hz on forearms, hands, arm bow, head, hair and tufts, driven by angular velocity and vertical acceleration | `spring`, `springTrack`, `dampedSpring`, `secondary` (rig.js 161, 169, 1321, 1833); `DampedSpring`, `secondary` ([ActionPlayerAutomatic.swift](../../Sources/FigureRig/ActionPlayerAutomatic.swift)) |
| Automatic | One breath curve (inhale 40 %) with seeded period jitter; seeded blinks as attachment swaps (half, closed, half) | `breathCurve`, `stepAuto`, `blinkState` (rig.js 1319, 1711, 1721) |
| Contacts | Standing feet pinned exactly at the stand's points; clip pins; IK after FK | `standPins`, `compose` |
| App clock | `TimelineView(.animation(minimumInterval: 1/30))`, the frame's `date` handed to the pose source; the stage decides on a 1/30 s grid and poses a copy at the frame's time | [SceneAnimationClock.swift](../../Sources/SceneRendering/SceneAnimationClock.swift) line 28; [FigureActionStage.swift](../../Sources/FigureRig/FigureActionStage.swift) |
| Drawing | Bending parts cut each frame into a quadtree of tiles (128 down to 8 px) that split while their affine misses the lab's bend by more than the tolerance (3 px; 6 px for heavy poses through `FigureStripBudget`); a multi-strip part drawn in its own layer with aliased `.copy` clips | [StripLayout.swift](../../Sources/FigureRig/StripLayout.swift), [FigureStripBudget.swift](../../Sources/FigureRig/FigureStripBudget.swift), [WatercolorFigure.swift](../../Sources/SceneRendering/WatercolorFigure.swift) |
| Checks | Velocity jump per 1/240 s step (600 px/s), third difference at 30 fps, crossfade gap and speed, foot slide, loop and chain seams | [tools/motion/transitions.js](../../examples/character-parts-lab/tools/motion/transitions.js), `tools/motion/stats.js`, `tools/clip_check.js`, `tools/check_motion.js` |

## What this lane measured

Units: PSD px (the figure is 1,168 px tall; 1 PSD px = 0.1 pt on Home, about 0.3 device px at @3x; 1 PSD px ≈ 1.5 mm at life
size).

**M1. Loop seams stop dead.** The three looping clips key every channel at `loop.start` and `loop.end`, and the automatic tangent
is zero at a clip's first and last key, so at every wrap all those channels reach zero speed at the same instant.

| Clip | Loop | Channels with zero slope at the wrap | A cyclic slope would be | Audit (now) |
|---|---|---|---|---|
| `idle_breathe` | 0–6.4 s | 14 of 14 | 27–63 % of each channel's peak speed | "nothing moves for 1.07 s at the end before the clip lets go" (score 1.8, the library's second worst) |
| `sit_idle` | 0–3.2 s | 7 (4 would move through) | 38–51 % (pelvis, chest, head) | "nothing moves for 0.63 s" (1.1) |
| `hands_on_knees` | 0.9–3.1 s (inside the clip) | 16 keyed at the seam; 8 change slope at the wrap | e.g. pelvis leaves 0.9 s at −7.1 °/s but arrives at 3.1 s at 0 | under the lint's 20 °/s |

The loop-seam lint (`clip_check.js` lines 106–109) compares value and slope at the two ends; zero against zero passes, so it
cannot see a seam that stops. The round 6 log read these stillness findings as "slow breathing, subtle by design"; they are the
seam.

**M2. The strip tessellation moves the paint between frames.** For every 30 fps frame, each sample point of each bending part
(a 6 px grid) is mapped through the strip the renderer would draw it with (the last strip whose source holds it, as `.copy`
makes the last strip win) and through the same pose cut at 0.5 px (the reference). The change of that error from one frame to the
next is what the eye sees as shimmer; smooth motion changes it smoothly, a split, a merge or a budget switch makes it jump.

| Sequence (as the app plays it) | Frames whose tiles changed | Jump when tiles changed (median / p95 / max) | Jump when tiles stayed (median / p95) | Budget switches |
|---|---|---|---|---|
| Walk, 3 px, 30 fps, 8 s | 100 % | 2.75 / 3.64 / 4.65 | (none stayed) | 0 |
| `idle_breathe` (stage), 30 fps, 20 s | 21 % | 2.58 / 2.93 / 2.98 | 0.79 / 1.56 | 0 |
| `wave` (stage), 30 fps, 20 s | 49 % | 1.89 / 2.92 / 2.98 | 0.83 / 1.74 | 0 |
| `sit_idle` program (sit down, idle, stand up), budget, 30 fps, 20 s | 50 % | 3.52 / 7.61 / 10.51 | 0.78 / 1.76 | 5 |
| Walk, 240 Hz, 3 s (separates pops from motion) | 72 % of steps | 1.89 / 3.22 / 4.65 | 0.64 / 1.58 | 0 |
| `sit_idle` program, 240 Hz, 3 s | 22 % | 3.07 / 6.96 / 10.29 | 0.15 / 0.93 | 7 |

At 240 Hz the pops keep their size while the smooth part shrinks eightfold, so they are tessellation, not motion. On a nearly
still figure (breathing, seated) a 2.5–3.5 px jump is about one device pixel on an outline, several times a second: a crawl at
the bent knee and the waist. **The budget's hysteresis does not hold** (`FigureStripBudget.pose`, which compares the 3 px count
with `high` = 260 and the 6 px count with `low` = 150): in the sit chain and `pick_up` there are poses with 261–274 strips at
3 px and 138–149 at 6 px at once, so the budget switches back and forth on consecutive frames while the figure passes through
them: 10 of 12 switches within 0.2 s of the previous one at 240 Hz, 8 of 15 at 60 fps; at 30 fps it depends on where the frames
fall. Each flip moves the folded thigh by up to 6–10 px (0.6–1 pt). The handoff's "hysteresis: no flicker at the threshold"
assumed the 3 px count stays below 1.73 × the 6 px count; for these poses it is 1.8–1.9.

**M3. A new body or spirit cuts the walk.** `RigPoseSource.Caches.walkingPose` (line 163) answers new parameters with a new rig
at the phase the old one reached, in one frame. Largest joint jump (head, hips, knees, ankles, elbows, wrists, hands), 20
moments of the cycle: spirit 1 → 2 mean 13.3 px, max 20.8; spirit 0 → 1 12.6 / 20.9; body 0 → 1 19.0 / 25.1; body 1 → 2
24.6 / 28.3 px (up to 2.8 pt, about 8 device px).

**M4. How far points move between two 30 fps frames.** Fastest point per sequence (PSD px per frame): the walk 56 (ankles;
hands 45), `shrug` 58, `pick_up` 56, `wave` 124 (near hand), `stretch` 141, `cheer` 221. So at the cap the walk moves at most
5.6 pt per frame, while `wave`, `stretch` and `cheer` move a hand 12–22 pt per frame, one to two hand widths.

**M5. C2 tangents would remove less than expected.** Over the rotation channels of the 25 clips, solving the interior slopes for
continuous acceleration (Blender's method, below, with turning points and end keys kept flat and the monotone limit kept)
lowers the summed acceleration jumps at keys by 28 % (median per clip 30–60 %). Most of the large jumps sit at turning points,
where the slope is held at zero and the two sides' accelerations differ.

**M6. The walk in place.** The default walk covers 842 px per 1.08 s cycle, 780 px/s. Home walks it in place (the travel of a
focus session's walking segment is minutes long), so a planted foot slides backwards at about 78 pt/s, 2.6 pt a frame. This is
the largest unnatural cue in the Home walk, and it is a staging question (open question 3 in the handoff), not the player's.

## (b) What the runtimes and techniques do

### Spine 4.2 (Esoteric Software; Spine Runtimes License)

- **Mixing.** A new entry on a track mixes from the current one over `mixDuration` (from `AnimationStateData`, per pair of
  animations). The mix is **linear** in time (`mix = mixTime / mixDuration`, applied to the outgoing entry as `1 − mix`)
  ([AnimationState.ts L251–L314](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/AnimationState.ts#L251-L314)).
  An entry interrupted mid-mix keeps how far it had got (`interruptAlpha`, L513), and entries form a chain (`mixingFrom`), so an
  interruption mixes from a mix.
- **"Dipping".** When two entries key the same property, a naive two-weight mix passes through the setup pose. Spine classifies
  each timeline (`computeHold`, L725; modes `HOLD_FIRST`, `HOLD_SUBSEQUENT`, `HOLD_MIX`, L1229–L1242) so the outgoing animation
  stays at full strength where the incoming one will cover it, and `holdPrevious` forces that. *Ours:* stacking lerps over the
  locomotion pose and dropping covered instances does the same by construction.
- **Rotation direction.** Mixing rotations remembers which way each bone has been turning so it never takes the long way round
  mid-mix (`applyRotateTimeline`, L360). *Ours:* angles are plain numbers (FORMAT.md), fine while joint angles stay small.
- **Attachments and draw order while mixing** switch at thresholds of the mix (`mixAttachmentThreshold`,
  `mixDrawOrderThreshold`, L265). *Ours:* swaps and order switch at instance weight 0.5.
- **Curves.** Each Bézier segment is pre-sampled by forward differencing into ten points and read back **piecewise linearly**
  ([Animation.ts L267–L310](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/Animation.ts#L267-L310)):
  cheap, but the velocity steps ten times per segment. *Ours* is exact.
- **Physics constraint (4.2).** Per bone: inertia (how much of the bone's own movement becomes offset), strength (spring back),
  damping (velocity kept per 1/60 s), mass, wind, gravity, a speed limit on what feeds in, and a keyable mix. It runs at a fixed
  `step` with the remainder carried, **without interpolating** the remainder
  ([PhysicsConstraint.ts L124–L240](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/PhysicsConstraint.ts#L124-L240)).
  *Ours:* 240 Hz with interpolation, deterministic.
- **Meshes.** A mesh attachment has a fixed triangle list and fixed UVs; animation moves vertices only
  ([MeshAttachment.ts L49–L57](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/attachments/MeshAttachment.ts#L49-L57)).
  **Topology never changes from frame to frame.** The `TransformConstraint` (mix of rotate, translate, scale, shear toward
  another bone, local or relative) is how riggers make one bone follow another with a weight.
- **Lesson:** our curve and mix maths are already better; take the fixed-topology principle for drawing, and keep the
  threshold idea for swaps (already ours).

### DragonBones (MIT)

- Fades are **linear** (`_advanceFadeTime`,
  [AnimationState.ts L667–L700](https://github.com/DragonBones/DragonBonesJS/blob/master/DragonBones/src/dragonBones/animation/AnimationState.ts#L667-L700)).
- Layers share weight top-down: a higher layer takes its weight first and lower layers get what is left (`BlendState.update`,
  L1553–L1590).
- Tweens are named quad eases or a sampled curve read linearly between samples
  ([BaseTimelineState.ts L233–L275](https://github.com/DragonBones/DragonBonesJS/blob/master/DragonBones/src/dragonBones/animation/BaseTimelineState.ts#L233-L275)).
- **Lesson:** nothing to take for smoothness; the "higher layer first" weight rule is a clean model if we ever add more tracks.

### Rive runtime (MIT)

- A transition's mix advances **linearly** in time (`m_mix += seconds / mixTime`,
  [state_machine_instance.cpp L223–L229](https://github.com/rive-app/rive-runtime/blob/main/src/animation/state_machine_instance.cpp#L223-L229))
  and is then shaped by the transition's own **interpolator**, a cubic Bézier or an elastic ease (`apply`, L1016–L1060;
  [cubic_ease_interpolator.cpp](https://github.com/rive-app/rive-runtime/blob/main/src/animation/cubic_ease_interpolator.cpp),
  [elastic_ease.cpp](https://github.com/rive-app/rive-runtime/blob/main/src/animation/elastic_ease.cpp)).
- **Exit time** waits for a point in the outgoing animation; **pause on exit** holds it there while mixing; the outgoing
  animation's **spilled time** (what overshot its end this frame) is handed to the incoming state, so no time is lost at the
  boundary (L975–L1010; [linear_animation_instance.cpp L340–L425](https://github.com/rive-app/rive-runtime/blob/main/src/animation/linear_animation_instance.cpp#L340-L425)).
- Meshes have a fixed index buffer ([mesh.cpp L53–L80](https://github.com/rive-app/rive-runtime/blob/main/src/shapes/mesh.cpp#L53-L80)).
- **Lesson:** a per-transition shape is useful (we have one global `smoother`); "exit time" is our `canInterrupt`; spilled time
  we get for free from the 240 Hz step.

### Live2D Cubism SDK (Open Software License; Core proprietary)

- **Motion fades** use a sine ease, `0.5 − 0.5 cos(πx)`, for fade-in and fade-out, multiplied
  ([ACubismMotion.cpp L95–L115](https://github.com/Live2D/CubismNativeFramework/blob/develop/src/Motion/ACubismMotion.cpp#L95-L115),
  [CubismMath.hpp L98–L104](https://github.com/Live2D/CubismNativeFramework/blob/develop/src/Math/CubismMath.hpp#L98-L104)):
  C1 at the ends. *Ours* (quintic) is C2.
- **Eye blink** is a continuous parameter, not a swap: closing 0.10 s, closed 0.05 s, opening 0.15 s (closing faster than
  opening), the next blink drawn uniformly up to 2 × 4 − 1 = 7 s later
  ([CubismEyeBlink.cpp L33–L57, L86–L150](https://github.com/Live2D/CubismNativeFramework/blob/develop/src/Effect/CubismEyeBlink.cpp#L33-L150)).
- **Breath** is several sines added to different parameters with long, mutually unrelated periods (head angles and body angle at
  about 3.5, 5.5, 6.5 and 15.5 s, the breath itself at 3.2 s, each at half weight), so the idle never visibly repeats
  ([CubismBreath.cpp L41–L55](https://github.com/Live2D/CubismNativeFramework/blob/develop/src/Effect/CubismBreath.cpp#L41-L55);
  the sample app's set-up, [LAppModel.mm L257–L271](https://github.com/Live2D/CubismNativeSamples/blob/develop/Samples/Metal/Demo/proj.ios.cmake/src/LAppModel.mm#L257-L271)).
- **Physics** (pendulum chains for hair and clothes) runs at a fixed rate; within one frame it **interpolates the inputs** for
  each substep between last frame's parameters and this frame's, and it **interpolates the output** by the leftover fraction
  ([CubismPhysics.cpp L860–L1016](https://github.com/Live2D/CubismNativeFramework/blob/develop/src/Physics/CubismPhysics.cpp#L860-L1016)).
  *Ours* does both by construction (clip time advances per substep; `interpolated()`).
- **Lesson:** layered incommensurate idle motion and an asymmetric, longer blink; our physics timing already matches theirs.
  (Concepts only: we choose our own periods and amplitudes.)

### Lottie (Apache-2.0)

- Each keyframe pair eases its progress with a cubic Bézier, and positions can follow a spatial Bézier path with in and out
  tangents ([KeyframeInterpolator.swift L30–L56](https://github.com/airbnb/lottie-ios/blob/master/Sources/Private/Utility/Interpolatable/KeyframeInterpolator.swift#L30-L56),
  [KeyframeExtensions.swift L24–L46](https://github.com/airbnb/lottie-ios/blob/master/Sources/Private/Utility/Interpolatable/KeyframeExtensions.swift#L24-L46)).
- By default it renders at the device's frame rate, interpolating between authored frames; `respectAnimationFrameRate` steps at
  the file's rate instead ([LottieAnimationLayer.swift L736–L745](https://github.com/airbnb/lottie-ios/blob/master/Sources/Public/Animation/LottieAnimationLayer.swift#L736-L745)).
- **Lesson:** sample continuously at the display's time (we do); authored "on twos" stepping is a style, not smoothness.

### Transitions: crossfade, inertialization, dead blending, springs

- **Crossfade** (ours, Spine, DragonBones, Rive, Live2D): evaluate both poses and lerp. Velocity stays continuous if the weight
  starts and ends flat (ours does), but during the fade the output moves at `(1 − w)·v_old + w·v_new + w′·(new − old)`: a large
  pose gap over a short fade is a swoop (our audit's "1.875 × gap / fade").
- **Inertialization** (David Bollo, GDC 2018, "Inertialization: High-Performance Animation Transitions in *Gears of War*",
  [GDC Vault](https://www.gdcvault.com/play/1025165/Inertialization); not opened, needs a login): switch to the new pose at
  once, record the offset `x0 = old − new` and its velocity `v0` per channel, and decay the offset to zero. As the talk is widely
  reproduced, the offset follows a quintic in time that starts at `x0`, `v0` and an initial acceleration and ends at zero value,
  velocity and acceleration at `t1` (the blend time, shortened to `−5·x0 / v0` when the offset is already closing fast; a `v0`
  that points away is zeroed first). Cost: one pose instead of two. Risk: an offset added to a moving target can push a limb
  through the body or past a joint limit.
- **Springs as inertializers** (Daniel Holden, "Spring-It-On", 2021; MIT code in
  [Motion-Matching/spring.h L115–L186](https://github.com/orangeduck/Motion-Matching/blob/main/spring.h#L115-L186)): the same
  offset decayed by an exact critically damped spring with a half-life (`decay_spring_damper_exact`,
  `inertialize_transition`, `inertialize_update`); the demo uses a 0.1 s half-life
  ([controller.cpp L1280](https://github.com/orangeduck/Motion-Matching/blob/main/controller.cpp#L1280)). Our `spring` and
  `springTrack` in rig.js are this family already.
- **Dead blending** (Holden, 2023; blog not reachable here, summary from search results and the Unreal Engine 5.3 API docs, which
  list an experimental `AnimNode_DeadBlending` with `ExtrapolationHalfLife`, its min and max, and velocity clamps
  ([UE docs](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/AnimNode_DeadBlending), seen in search
  results, not opened)): extrapolate the outgoing pose with its velocity decaying exponentially, and crossfade from that
  extrapolation to the new pose. It keeps the cheapness of inertialization (the old animation is not evaluated) and the
  predictability of a crossfade (no offsets added to a moving target).
- **Contacts** (Holden's motion-matching demo): a foot in contact is locked; it unlocks when the animation's foot strays more than
  an unlock radius (0.2 m in the demo), and the lock and unlock are themselves inertialized (half-life 0.1 s)
  ([controller.cpp L796–L860, L1418–L1419](https://github.com/orangeduck/Motion-Matching/blob/main/controller.cpp#L796-L860)).
  *Ours:* pins and stance pins already lock feet exactly.
- **Motion-matching ideas that fit a 25-clip library:** pick the moment to start (we stop on foot plants already; gestures over
  the walk start at once), pick among candidate clips by the pose gap they would cause, and size the transition by the gap.

### Curve continuity

- **Auto-clamped handles** (Blender's `HD_AUTO_ANIM`): flat at extrema, and a handle never passes the neighbouring keys' values,
  so no overshoot ([curve.cc L3194–L3215](https://github.com/blender/blender/blob/main/source/blender/blenkernel/intern/curve.cc#L3194-L3215)).
  Our automatic tangent is the same idea (a Fritsch–Carlson style limit).
- **Continuous acceleration** (Blender's F-curve auto-handle smoothing): the interior handles of a run of auto keys are solved
  together, by a tridiagonal system, so the second derivative is continuous at every key, with limits for clamped keys and a
  cyclic form for cyclic curves ([curve.cc L3555–L3640, L3740](https://github.com/blender/blender/blob/main/source/blender/blenkernel/intern/curve.cc#L3555-L3640);
  GPL, concept only). M5 shows what it would buy us: 28 % fewer acceleration jumps, because most of ours sit at the flat
  turning points that it also keeps flat.
- **Loop seams:** a cyclic curve takes its seam keys' tangents from the neighbours across the seam (Blender's cyclic case
  above). We do not (M1).

### Secondary and overlapping motion

- **VRM spring bones** ([VRMC_springBone-1.0, "Update procedure" and "Center Space"](https://github.com/vrm-c/vrm-specification/blob/master/specification/VRMC_springBone-1.0/README.md);
  [UniVRM VRMSpringBone.cs L18–L50](https://github.com/vrm-c/UniVRM/blob/master/Packages/VRM/Runtime/SpringBone/VRMSpringBone.cs#L18-L50)):
  per-frame Verlet on each joint's tail (inertia `1 − dragForce`, stiffness × dt toward the rest direction, gravity), then the
  bone length restored and colliders pushed out. A **center** node makes the chain feel motion relative to it, so whole-body
  travel does not shake the hair. Per-frame Verlet without a fixed step changes with the frame rate; ours does not.
- **Spine physics** and **Live2D physics**: above. **Dynamic Bone**-style tools (Unity) are the same Verlet-chain family.
- **Overlap by time offset** ("successive breaking of joints", the classic animation principle): a child bone repeats its
  parent's motion a little later. Animators do it by hand by shifting keys; runtimes get it from physics (follow-through), which
  we have. Sampling a child's channels slightly late is the cheap procedural form.
- **Procedural idle:** Live2D's layered sines above.

### Frame pacing on Apple platforms

- Apple: "Always use `targetTimestamp` to drive any animation, physics, or other time-related content provided in your
  `CADisplayLink` callback", where `targetTimestamp` is when the frame will show; "The system automatically handles frame
  pacing for UIKit, SpriteKit, SwiftUI, and CAAnimation animations"; on iPhone, rates above 60 Hz need
  `CADisableMinimumFrameDurationOnPhone` (our app does not set it, so on an iPhone its display links run at most 60 Hz); "In iOS 15 and later,
  the system provides games with special priority to 30Hz and 60Hz refresh rates"
  ([Optimizing iPhone and iPad apps to support ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays)).
  A display link's `preferredFrameRateRange` asks for a rate; "the system typically provides a consistent frame rate by choosing
  one that's a factor of the display's maximum refresh rate … 30, 20, or 15 hertz"
  ([preferredFrameRateRange](https://developer.apple.com/documentation/quartzcore/cadisplaylink/preferredframeraterange)).
- `TimelineView`: the `.animation(minimumInterval:)` schedule updates "no more quickly than the provided interval"
  ([AnimationTimelineSchedule](https://developer.apple.com/documentation/swiftui/animationtimelineschedule)), and `context.date` is
  "the date from the schedule that triggered the current view update"
  ([TimelineView.Context.date](https://developer.apple.com/documentation/swiftui/timelineview/context/date)). Apple does not say
  whether that date is the presentation time, nor how the interval is compared with the display's vsyncs. A minimum interval
  equal to exactly two 60 Hz vsyncs can alias: if a tick lands a hair early it waits a third vsync, and 33/50 ms intervals
  alternate (a 2:3 judder at an average 24 fps). This is a hypothesis to measure, not a known fact.
- `UIUpdateLink` (iOS 18 and later; our minimum is iOS 26): attached to a view, it has `preferredFrameRateRange` and
  `requiresContinuousUpdates`, and each update's `UIUpdateInfo.modelTime` "attempts to maintain constant latency between model
  changes and their onscreen presentation"
  ([UIUpdateLink](https://developer.apple.com/documentation/uikit/uiupdatelink),
  [modelTime](https://developer.apple.com/documentation/uikit/uiupdateinfo/modeltime)).
- Industry: Unity found `Time.deltaTime` stuttered even at a locked frame rate because it sampled the clock at the start of the
  frame, before work whose length varies, and changed how it is derived in 2020.2
  ([Unity blog](https://unity.com/blog/engine-platform/fixing-time-deltatime-in-unity-2020-2-for-smoother-gameplay), search summary
  only). Croteam's "The Elusive Frame Timing: A Case for Smoothness Over Speed" (GDC 2018,
  [GDC Vault](https://gdcvault.com/browse/gdc-18/play/1025031), search summary only) shows micro-stutter when game time and
  display time disagree on a single GPU, and argues for display timing. The common rule: **even spacing beats a higher average
  rate, and the time you animate to should be the time the frame is shown.**
- **Motion blur and smears.** At 24–30 fps, film and 2D animation bridge large per-frame displacements with motion blur or drawn
  smear frames; without them a hand that jumps more than its own width per frame strobes (M4).

### Rendering stability

- Every reference runtime deforms a **fixed** mesh (Spine, Rive above; our own lab draws a fixed 22 px mesh in WebGL); the app's
  CPU strips are the only adaptive, per-frame tessellation in the comparison. Where level of detail must change, graphics
  practice morphs between levels instead of switching ("geomorphing": Hoppe's progressive meshes, 1996; Strugar's CDLOD;
  [overview](https://en.wikipedia.org/wiki/Level_of_detail_(computer_graphics))).
- **No pixel snapping for skeletal motion:** snapping suits pixel art; smooth subpixel motion needs filtered (bilinear or better)
  sampling. Our parts are drawn through affine maps without snapping (right). The aliased `.copy` clips inside a part layer put
  each seam on whole device pixels; inside the paint the neighbours carry the same pixels, so it does not show.
- Lowering image interpolation quality (backlog item 1's first cost option, `.medium`) trades cost for crawl on subpixel motion;
  measure shimmer before and after if it is taken.

### Measuring smoothness

- **Kinematic smoothness:** log dimensionless jerk (LDLJ; Hogan and Sternad, 2009) and spectral arc length (SPARC; Balasubramanian
  et al., 2012 and 2015, [PMC4674971](https://pmc.ncbi.nlm.nih.gov/articles/PMC4674971); reference code in
  [monalysa](https://monalysa.readthedocs.io/en/latest/smoothness.html)) are the two standard measures, both on the speed profile
  of a point. They are duration- and amplitude-independent, so clips of different lengths compare.
- **Discontinuities:** velocity change per simulation step and the third difference at the display rate (ours: 600 px/s and
  the 30 fps snap in `transitions.js`).
- **Foot skating:** the share of frames in which a foot within a height threshold of the ground moves more than a threshold
  (motion-synthesis papers use about 5 cm height and 2.5 cm per frame, or a speed threshold; e.g.
  [OmniControl](https://arxiv.org/pdf/2310.08580), [RoHM](https://arxiv.org/pdf/2401.08570)); ours is "slides more than 1.5 px".
- **Frame time:** a histogram of presented-frame intervals (expected 33.3 ms) and Apple's hitch rate, milliseconds of delay per
  second: ≤ 10 ms/s good, ≤ 25 warning, ≤ 50 critical ([Understanding hitches](https://developer.apple.com/documentation/xcode/understanding-hitches-in-your-app)).
- **Tessellation shimmer** (new, M2): the frame-to-frame change of the drawn error field.

## (c) Gap table

Effort: S about a day, M two to four days, L a week or more, including the lab and Swift parity and goldens where the player
changes. Gain is what Roger would see on Home.

| Technique | Who does it | Ours | Expected visible gain | Effort | Risk |
|---|---|---|---|---|---|
| Fixed-step simulation with interpolation | Live2D physics, game engines | **Have** (`advance(to:)`, `interpolated()`) | – | – | – |
| Exact curve evaluation | (Spine and DragonBones pre-sample) | **Have** (`sampleKeys`, `FigureClip.value`) | – | – | – |
| Flat, overshoot-free auto tangents | Blender auto-clamped | **Have** (`keyTangent`, `FigureClip.tangent`) | – | – | – |
| C2 weights for fades | (Spine, DragonBones linear; Live2D sine) | **Have** (`smoother`) | – | – | – |
| No dipping, interruptions | Spine holds, Rive mix-from | **Have** by construction (`compose`) | – | – | – |
| Cyclic tangents at loop seams | Blender cyclic curves | **No** (zero slopes; M1) | High for idles: no freeze each wrap | S | Low |
| Even frame pacing, sampling at presentation time | Apple guidance, Unity, Croteam | **Unknown** (`TimelineView` date; never measured) | High if pacing is uneven; nothing otherwise | S to measure, M to change | Low to medium |
| Fixed or morphing tessellation | Spine, Rive, Live2D meshes; LOD geomorphing | **No** (per-frame quadtree; budget flips; M2) | Medium to high on still poses | S (budget) to M (tiles), L (GPU mesh) | Medium |
| Blend across hard switches (inertialize or crossfade) | Bollo, Holden, UE | **No** in `RigPoseSource` (M3); yes for the stretch hand-over | High when it happens | S (crossfade) to M (inertializer) | Low to medium |
| Transition length from the pose gap | motion matching practice | **No** (fixed `fade`; audit only measures) | Medium: no swoops, also in new clips | S | Low |
| Entry at the best moment | motion matching | **Partial** (stops on foot plants; gestures start at once) | Medium over the walk | S–M | Low |
| Inertialization instead of crossfades | Gears of War, UE | **No** | Low for us (crossfades already C1/C2) | M–L | Medium to high |
| Velocity-driven follow-through | Spine physics inertia, Live2D | **Have** (`secondary`) | – | – | – |
| Spring center space | VRM | **Partial** (springs read local rates; the scarf world acceleration) | Low (we walk in place) | S | Low |
| Overlap by time offset | animators; procedural rigs | **No** | Medium to high in gestures | S–M | Medium (contacts) |
| Layered idle noise | Live2D breath | **Partial** (one breath curve) | Medium for a standing figure | S | Low |
| Continuous, asymmetric blink | Live2D | **No** (swap, symmetric, 0.10–0.15 s) | Low to medium | S | Low |
| C2 interior tangents | Blender continuous acceleration | **No** | Low (M5: −28 %) | S–M | Medium (every clip shifts) |
| Smear or blur, or a higher rate, for fast moves | film, 2D animation | **No** (M4) | High for `wave`, `stretch`, `cheer` | M | Medium (Roger's cap; watercolor edges) |
| No pixel snapping, filtered sampling | all | **Have** | – | – | – |
| LDLJ or SPARC, foot skating, frame-time and shimmer metrics | research, Apple | **Partial** (jumps, snaps, slides) | Indirect | S–M | None |

## (d) Ranked recommendations

Each item says where, what algorithm, numbers to start from, how to verify, and what it touches. Player items change both
`lab/rig.js` and the Swift port and their goldens together (the Swift fixture must keep matching within 0.001 px). Items that
change what Release draws (the walk, the stretch, the clock) also follow the version and fingerprint rules for SceneRendering in
CLAUDE.md and `docs/architecture.md` (sections 5 and 6); DEBUG-only paths do not.

### 1. Measure frame pacing on a device, then animate to the presentation time

- **Where:** `SceneAnimationClock` ([SceneAnimationClock.swift](../../Sources/SceneRendering/SceneAnimationClock.swift)), and the
  `time` that `RigPoseSource.pose(for:)` receives.
- **Step A, measure (DEBUG only, a few lines):** for 20 s of Home's walk and of `-DVFigureClip sit_idle`, log
  `CACurrentMediaTime()` at each Canvas draw and the `timeline.date` handed in; also record Instruments' Animation Hitches.
  Report the histogram of draw intervals (33.3 ms expected; 50 ms means a skipped 60 Hz vsync), the jitter of `date` against the
  draw time, and the hitch rate. Pass: 99 % of intervals within ±2 ms of 33.3 ms, hitch rate ≤ 10 ms/s.
- **Step B, if the cadence is even but `date` jitters:** quantize the pose time to the global 1/30 s grid
  (`(t × 30).rounded() / 30`). The stage already decides on a 1/30 s grid; caches hit more often.
- **Step C, if intervals are uneven:** drive the figure from a `UIUpdateLink` on the figure's view with
  `preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)` (Roger's cap, now asked of the system,
  which picks an even factor of the display rate), `requiresContinuousUpdates` only while the figure moves, and the pose time
  from `UIUpdateInfo.modelTime` (or a `CADisplayLink`'s `targetTimestamp`), published to the Canvas; keep the pause rules
  (`scenePhase`, the sheet, the viewport). A cheaper hedge to test first: a `minimumInterval` of 1/32 s still gives at most one
  frame per two 60 Hz vsyncs (and per four 120 Hz ones) but no longer aliases to three when a tick lands early.
- **Gain:** every frame of every motion, the walk included, if pacing turns out uneven; none if it is even. **Effort:** S, then
  M. **Risk:** low for A and B; medium for C (SwiftUI update timing; widgets and Reduce Motion are untouched).

### 2. Make loop seams cyclic

- **Where:** `keyTangent` and `sampleKeys` (rig.js 1122, 1131), `FigureClip.tangent(_:_:)` and `value(of:at:)`
  (FigureClip.swift 1231, 1203); the clip's `loop` is known where the instance samples (`sampleClip`, rig.js 1282).
- **Algorithm:** for a clip with `loop`, treat the keys at `loop.start` and `loop.end` (equal values, which the lint already
  checks) as one key: its tangent is `(v_next − v_prev) / ((t_next − loop.start) + (loop.end − t_prev))`, where `next` is the
  first key after `loop.start` and `prev` the last before `loop.end`, with the usual rules applied across the seam (zero if
  `prev`, seam and `next` make a turning point; limited to 3 × the smaller neighbouring slope). Both seam keys use it, so the
  entry into the loop, the wrap and the exit after `release()` are all C1. Gate it behind format version 4 (or a `loop.cyclic`
  flag) so older clips play as before, and move the three loops to it.
- **Start from:** `idle_breathe`, `sit_idle`, `hands_on_knees`. Add a lint for "every channel flat at the seam".
- **Verify:** `node tools/motion.js audit --transitions`: the 1.07 s and 0.63 s stillness findings go; a speed plot of the head and
  chest across three wraps shows no dip to zero; `node tools/test_player.js`; the Swift fixture regenerated and matching.
- **Gain:** the idle figure no longer freezes about once every 6.4 s (`idle_breathe`) or 3.2 s (`sit_idle`). High once the trigger
  table plays idles. **Effort:** S. **Risk:** low (three clips; a subtle change Roger should see once).

### 3. Make the tessellation hold still between frames

- **Where:** `FigureStripBudget.pose(_:)`, `RigPoseSource.stripBudget`, `StripLayout` (the per-frame split), Swift only (the lab
  draws a fixed mesh).
- **Step A, the budget (S):** decide with one measure on one scale. For example, count at 3 px always: go coarse above 260, back to
  fine below 200 (both 3 px counts), and stay at least 0.5 s in a state; or decide once per clip from its worst pose (a deterministic
  pre-scan when the clip starts). Today's band (3 px count > 260, 6 px count < 150) flips on consecutive frames for poses whose
  ratio exceeds 1.73 (M2).
- **Step B, the tiles (M):** carry the previous frame's tiles per part. Split a tile when its error passes the tolerance (3 px);
  merge four children only when the parent's error falls below half of it (1.5 px). Then morph: a child born of a split starts
  at its parent's affine map and eases to its own over 0.15 s (5 frames at 30 fps) with `smoother`; a merge keeps the children
  until the parent's map is within 0.25 px of theirs. Stills (no previous frame) are unchanged. This is geomorphing applied to our
  quadtree.
- **Step C, later (L):** draw the parts as fixed meshes on the GPU (`SKWarpGeometryGrid` or Metal; Apple frameworks only, no
  packages), which is how every reference runtime avoids the problem and also answers backlog item 1's cost list.
- **Verify:** the shimmer probe (appendix): at 240 Hz, the jump when tiles change at most 1 px p95 (today 3.2 px for the walk, 7 px
  in the sit chain); budget switches at most one per 0.5 s; strip counts and frame time within the budget
  (`tools/figure-rig/app-probe/run.sh clips --adaptive`); the seam check (`check_figure_seams.py`) still passes.
- **Gain:** medium to high on still and slow poses (sitting, breathing, the stretch's hold), low during the walk, where motion
  hides it. **Effort:** S + M (+ L). **Risk:** medium (seams and the `.copy` layers; slightly more strips with hysteresis).

### 4. Blend across the hard switches in `RigPoseSource`

- **Where:** `RigPoseSource.Caches.walkingPose` (new body, spirit or slope: a new rig at the same phase, M3); next, the switches
  between the stage and the walk once the trigger table is on, and the DEBUG clip program's `reset` each turn.
- **Algorithm, first (S):** reuse what the stretch's hand-over already does (`Handover`, `pose(handingOverTo:weight:)`): keep the
  old rig for 0.5 s, advance both, and blend joint by joint with `LabJoints.interpolate` and `Handover.ease` (smootherstep). Both
  walks are at the same phase, so the blend is short and safe.
- **Algorithm, general (M):** a small `PoseInertializer` in FigureRig working on channels (`ClipKinematics.decompose` of the last
  shown joints and of the new source, `forward` after): at a switch, offset `x0 = old − new` and `v0` from the last two frames per
  channel, decayed either by Bollo's quintic over 0.3 s (ends exactly, which keeps frames a function of time) or by a critically
  damped spring with a 0.1 s half-life (Holden's default). Re-apply the foot pins after the offset so planted feet do not slide.
  Deterministic: the offset is a function of the switch time and the two sources.
- **Not covered:** the walk to the PSD's drawn poses (backlog item 2) has no skeleton on one side; draw the stand from the rig
  first, as the backlog proposes.
- **Verify:** across a body or spirit change at 20 moments of the cycle, no joint moves more in one frame than the walk's own
  fastest point (56 px at 30 fps), and no velocity jump above the audit's 600 px/s.
- **Gain:** high where it happens (a data refresh while Home is open; trigger hand-overs). **Effort:** S, then M. **Risk:** low,
  then medium.

### 5. Size transitions by the pose gap, and enter gestures at the best moment

- **Where:** `startInstance`, `beginExit`, `cutTrack`, `processQueue` (rig.js 1565–1622; `ActionPlayerActions` 238–330).
- **Algorithm:** at a clip's start, measure the gap `g` the audit measures (hands, elbows and head, neck-relative, between the
  current output and the clip's first pose) and use `fade = clamp(max(clip.fade.in, 1.875 × g / v_max), …, 0.6 s)` with
  `v_max` = 1.5 m/s at life size, about 1,000 PSD px/s (the audit flags 2 m/s). The same at the exit against the pose below. For
  a gesture that may start over the walk, wait at most half a cycle (0.54 s) for the walk phase with the smallest `g`, found once
  per clip over 16 phases.
- **Verify:** `audit --transitions` reports no "swoop" anywhere, including the over-the-walk scenes; events keep their order;
  goldens updated.
- **Gain:** medium: the round 6 fixes (shrug's hand crossing 147 px in 0.12 s, about 3.4 m/s) become automatic, also for clips
  made from Roger's words later. **Effort:** S–M. **Risk:** low (timings shift by tenths of a second).

### 6. A layered idle so a standing or seated figure is never frozen

- **Where:** `stepAuto` and the breathing lines of `compose` (rig.js 1711, 1763–1768); `ActionPlayerAutomatic`.
- **Algorithm:** add three or four small sines with mutually unrelated periods and seeded phases (mulberry32), for example head
  ±0.6° at 5.3 s, chest ±0.4° at 11.7 s, hip x ±1 px at 7.9 s, neck ±0.3° at 3.7 s (our own numbers), scaled by `(1 − walkW)` and
  by a clip-level `idle` mix (0 for clips that want stillness), added like the breath, with the feet pinned.
- **Verify:** side-by-side GIFs for Roger (`node tools/motion.js compare`); the audit's stillness finding never fires during a
  standing idle; the head's path stays within about 2 px.
- **Gain:** medium (the trigger table leaves the figure standing 20–40 s between picks). **Effort:** S. **Risk:** low.

### 7. Overlap by a per-bone time lag (opt-in)

- **Where:** `sampleClip` in `compose` (rig.js 1282, 1733) and the Swift compose.
- **Algorithm:** sample a masked bone's FK channels at `t − lag[bone] × overlap`, with `lag` growing down each chain (chest 0,
  neck 0.02 s, head 0.04 s; upper arm 0, forearm 0.03 s, hand 0.06 s) and `overlap` a new clip key (0 by default, so no current
  clip changes). Skip channels under an active IK target, so contacts hold.
- **Verify:** Roger's eye on two or three gestures side by side; the transition audit unchanged; LDLJ of the hand path no worse.
- **Gain:** medium to high for "bend rather than swing". **Effort:** S–M. **Risk:** medium (format version 4; timing of contacts).

### 8. Decide what to do about fast gestures at 30 fps (Roger)

- **Data (M4):** `wave` moves a hand 12 pt per frame, `stretch` 14 pt, `cheer` 22 pt; the walk 5.6 pt.
- **Options:** (a) slow the fastest moves in the clips (the style tempo); (b) allow 60 fps only while such a clip plays (the
  same display link as item 1, `preferredFrameRateRange` 60 during the clip); (c) a two-sample smear of the hands and forearms
  (draw the part at `t` and `t − 1/60` at half opacity each), which watercolor's translucent edges may show as doubling; (d) accept.
  Recommendation: (a) now; show (b) on a device beside (a) before asking.
- **Effort:** S for (a), M for (b) and (c). **Risk:** (b) breaks the cap as stated; (c) can look like a double image.

### 9. Blinks: asymmetric and a little longer

- **Where:** `PLAYER_DEFAULTS.blinkDur` and `blinkState` (rig.js 1324, 1721); `ActionPlayerAutomatic.blinkState`.
- **Algorithm:** times in seconds instead of shares: half 0–0.04 s, closed 0.04–0.10 s, half 0.10–0.20 s (closing fast, opening
  slow, as people blink and as Live2D times it). Simulated at 30 fps with random frame phases, today's 0.10–0.15 s blink shows in
  nine different frame patterns (mostly half, closed, closed, half); this one shows in two (half, closed, closed, half, half, half
  and half, half, closed, half, half, half).
- **Gain:** low to medium (the eyes draw attention). **Effort:** S. **Risk:** low.

### 10. Continuous-acceleration tangents, opt-in

- **Where:** `keyTangent` / `FigureClip.tangent`, as a new ease (`smooth2`) or a clip key.
- **Algorithm:** Blender's idea: for each run of free keys between flat ones (turning points, ends), solve the tridiagonal
  system `m_{j−1}/h_{j−1} + 2 m_j (1/h_{j−1} + 1/h_j) + m_{j+1}/h_j = 3 (s_{j−1}/h_{j−1} + s_j/h_j)` (Thomas algorithm), then
  clamp each slope to the monotone bound; cyclic for loops (with item 2).
- **Verify:** acceleration jumps at keys (the script in the appendix); the audit; Roger's eye.
- **Gain:** low to medium (M5). **Effort:** S–M. **Risk:** medium if applied to approved clips, so opt-in.

### 11. Keep it measurable

- Add to the existing tools: a per-clip LDLJ or SPARC score for the hands, head and ankles at 240 Hz (`tools/motion/stats.js`);
  the shimmer probe as `tools/figure-rig/app-probe/run.sh shimmer`; a frame-interval and hitch check in the Mac round while
  Home's figure walks (an XCTest metric); and the loop-seam stop lint (item 2). **Effort:** S–M. **Gain:** indirect: it keeps the
  other ten from regressing.

### Considered and not recommended now

- **Inertialization instead of every crossfade:** our crossfades are already velocity-continuous with C2 weights; the main gains
  (one pose evaluated instead of two, uniform interruptions) matter little at our cost, and offsets added to moving targets
  bring their own failures. Use it only for hard switches (item 4).
- **Linear mixes, pre-sampled curves, per-frame Verlet springs:** steps backwards from what we have.
- **Pixel snapping:** wrong for subpixel skeletal motion.
- **Elastic or back eases by default:** a style choice, not smoothness.

## (e) Open questions for Roger

1. **The 30 fps cap.** Keep it, and first make sure the 30 frames are evenly spaced (item 1)? For the fast gestures (hands moving
   12–22 pt a frame), would you look at 60 fps during those clips only, beside a slowed version, before deciding?
2. **The walk in place.** On Home a planted foot slides backwards at about 78 pt/s (2.6 pt a frame). It is the biggest unnatural
   cue in the walk. You left how the figure travels for later ("画里走的形式不要管先"); when you return to it, a moving ground or
   real travel removes it.
3. **Idle loops.** May the loops stop pausing at their seams (item 2)? `idle_breathe` would breathe on without the one-second
   freeze; you would see it once.
4. **Stillness or life.** Should a standing or seated figure always move a little (item 6), or is calm stillness between actions
   the look you want? Two short GIFs side by side would settle it.
5. **Drawing cost for steadiness.** Steadier strips cost somewhat more drawing per frame (item 3); a GPU mesh later removes the
   trade-off but is a bigger change. Is a little more battery acceptable for a steadier seated figure?
6. **Blinks.** A slightly slower, asymmetric blink (0.2 s instead of 0.10–0.15 s)?

## Appendix: how the measurements were made

- **Shimmer (M2) and budget flips.** A scratch SwiftPM package outside the repository with `Sources/FigureRig` linked in and a
  probe on the public API: `FigureRig` and `FigureActionStage` (`program: .clip(name)`, bundled clips and states) advanced at
  30 fps (and 240 Hz); each frame laid out at the app's tolerance (the walk at 3 px; actions through
  `FigureStripBudget(fine: 3, coarse: 6, high: 260, low: 150)`, as `RigPoseSource.Staged` does) and at 0.5 px as the reference.
  Sample points: a 6 px grid over each multi-strip part's source rects; a point is mapped by the last strip whose `source` holds
  it (`StripPose.transform`). Error = app minus reference; shimmer = the largest change of the error at any point since the
  previous frame; frames are split by whether any part's list of strip rects changed. The budget probe logs every switch with
  both strip counts.
- **Parameter cut (M3).** Two `FigureRig`s, the second created as `RigPoseSource.Walk` creates one (started
  `warmUpCycles + phase` cycles before the switch time), compared at 20 moments; joints from `joints()`.
- **Per-frame displacement (M4).** `FigureRig.joints()` and `FigureActionStage.engine.joints()` at 30 fps; walk speed from
  `WalkParameters().distancePerCycle / cycleDuration`.
- **Loop seams (M1) and C2 (M5).** Python over `examples/character-parts-lab/clips/*.json`, re-implementing the automatic tangent
  from FORMAT.md, the cyclic seam slope, and a Blender-style tridiagonal solve with flat turning points and the monotone limit;
  rotation channels with only `smooth` segments and no `tin`/`tout`.
- **Audit.** `node tools/motion.js audit --transitions` on `claude/player-smooth` at `720b0f4e`.
- **Blinks.** 20,000 simulated blinks per rule, sampled at 30 fps with a random phase.
