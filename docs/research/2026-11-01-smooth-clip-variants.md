# Smooth player: clip variants for Roger to pick

**Adopted on 4 November 2026** (Roger: "全面开干", branch `claude/figure-alive`): every variant below but `pick_up_eye_half` is now
its canonical clip (the originals frozen as `tuning-examples/sources/<clip>.before-2026-11-04.json`), `wave` with `overlap: 1`;
see [the figure-alive notes](2026-11-04-figure-alive.md).

1 November 2026, branch `claude/smooth-clips` (from `claude/player-smooth` at `472cb87f`). The clip lane of the smooth player
round (Roger: "去github研究优化动作播放器因为最终要做成业内顶级流畅丝滑的动画"). The [smoothness baseline](2026-11-01-smoothness-baseline.md)
and the [player changes](2026-11-01-smooth-core-changes.md) left four kinds of roughness that live in the clips, not in the player:
reaches that are too fast, fast gestures that strobe at 30 fps, acceleration snaps at keys, and instant eye swaps. This branch adds
**variants** of the clips concerned, made with the repo's motion workflow (`.claude/skills/figure-motion`), so that each choice is
one word from Roger. **Nothing canonical changed**: no clip in `examples/character-parts-lab/clips/`, no player code, nothing in
`Sources/FigureRig/Resources` (so no Swift goldens), no player option.

- The variants and their edit lists: [`docs/specs/ui-mocks/actions/tuning-examples/smooth/`](../specs/ui-mocks/actions/tuning-examples/smooth/)
  (`<variant>.json` and `<variant>.edits.json`; `node tools/test_motion_tune.js` checks that every edit list still gives its variant
  byte for byte).
- The side-by-side GIFs (原来 on the left, the variant on the right, her painted parts on plain paper at 30 fps, as the figure plays):
  [`docs/specs/ui-mocks/actions/smooth/clips/`](../specs/ui-mocks/actions/smooth/clips/).
- The raw scores of the originals and the variants (format `longroad-smoothness`, for later `--compare`):
  [`smooth-clip-variants.json`](smooth-clip-variants.json).
- The log entry: `examples/character-parts-lab/clips/TUNING-LOG.md`, "2026-11-01 · ten variants of nine clips (smoothness round)".

Units: PSD px (the figure is 1,168 px tall; 1 PSD px = 0.0946 pt on Home's 402 pt layout). Jerk at 30 fps in thousands of
px/s³. A "break" is a velocity change in one 1/240 s step at a key or a fade edge, in excess of its local median (px/s); a "pop" is
one over 300 px/s and four times the median. "Step" is how far a point moves between two drawn 30 fps frames; the tool counts a
step over 60 px as strobing.

## How the numbers were taken and how the variants were made

All numbers are `node tools/motion.js smooth <clip> <variant.json>` (from `examples/character-parts-lab`): each clip and its variant
played in the same contexts (walk in, stop, act, walk on; a gesture also over the walk; a seated clip after `sit_down` and
`sit_idle`), worst over the scenes. The transition audit (`motion.js audit --transitions`), the side-view audit (`motion.js audit`)
and `clip_check.js` were run on every variant.

- **Reaches** (`wipe_sweat`, `pick_up`): the hand's IK target used to take over in 0.10-0.13 s while the arm's own pose was far
  from it (the hand pulled 110-250 px in that time). The variants start the target's ramp earlier, make it 0.27-0.33 s long, and
  either slow the arm's own rise (`wipe_sweat`) or key the arm's own pose at the contact to the pose the target solves to
  (`pick_up`), so the ramp blends between nearby poses. Without the player's opt-in `c2Weights`.
- **Fast gestures** (`cheer`, `stretch`, `scratch_head`, `wave`): only the key-to-key segments where a point stepped more than
  95 px between two 30 fps frames were lengthened, a whole frame at a time, until no frame stepped more than that in any scene (a
  scratch search over the segments; the result is a list of `retime` edits, one per segment, each with its new `length`). A key with
  its own slopes (`tin`/`tout`) is kept inside a segment, so both its sides stretch by one factor and it keeps one slope (stretched
  separately, `cheer`'s raised arm got a broken tangent and a 361 px/s kink). Poses, holds, repeats and swaps are untouched.
- **Snaps at keys** (`scratch_head`, `kick_stone`, `shrug`): the same, segment by segment, driven by the worst break at a key:
  for each, the segment before or after the key that lowered the break more got one frame more, until the worst break was under
  110 px/s (`shrug`: 65).
- **Eyes** (`sit_stretch_legs`, `pick_up`): the clip's `eye` swap track takes `half` (the half-closed art the blinks use), so two
  frames of it go before the closed or smiling eye with the `swap` operation. The format supports it; nothing new was needed.

## Summary

| Variant | Problem | Before → after (`smooth`) | Length | Media |
| --- | --- | --- | --- | --- |
| `wipe_sweat_slow_reach` | IK switch, 816 px/s pop | pop 816 → none; worst break 628 → 98 | 2.37 → 2.57 s | [`wipe_sweat_slow_reach.gif`](../specs/ui-mocks/actions/smooth/clips/wipe_sweat_slow_reach.gif) |
| `pick_up_slow_reach` | IK switch, pops 377 and 331 | pops 2 (377) → 0; worst break 355 → 249 | 3.8 s (same) | [`pick_up_slow_reach.gif`](../specs/ui-mocks/actions/smooth/clips/pick_up_slow_reach.gif) |
| `pick_up_eye_half` | eye open → smile in one frame | two half-closed frames before the smile and after it; **lab art only** (section 4) | 3.8 s (same) | [`pick_up_eye_half.gif`](../specs/ui-mocks/actions/smooth/clips/pick_up_eye_half.gif) (close-up, 1/3 speed) |
| `cheer_calm` | 30 fps strobing | step 244 → 93 px per frame (23 → 8.8 pt) | 2.9 → 3.53 s | [`cheer_calm.gif`](../specs/ui-mocks/actions/smooth/clips/cheer_calm.gif) |
| `stretch_calm` | 30 fps strobing | step 165 → 94 px per frame (15.6 → 8.9 pt) | 3.0 → 3.5 s | [`stretch_calm.gif`](../specs/ui-mocks/actions/smooth/clips/stretch_calm.gif) |
| `scratch_head_calm` | 30 fps strobing and snaps at keys | step 152 → 90 px per frame (14.4 → 8.5 pt); worst break 242 → 103 | 2.77 → 3.13 s | [`scratch_head_calm.gif`](../specs/ui-mocks/actions/smooth/clips/scratch_head_calm.gif) |
| `wave_calm` | 30 fps strobing | step 142 → 89 px per frame (13.4 → 8.4 pt) | 2.67 → 2.97 s | [`wave_calm.gif`](../specs/ui-mocks/actions/smooth/clips/wave_calm.gif) |
| `kick_stone_soft_keys` | snap at the kick's key | worst break 223 → 94 | 2.6 → 2.7 s | [`kick_stone_soft_keys.gif`](../specs/ui-mocks/actions/smooth/clips/kick_stone_soft_keys.gif) |
| `shrug_soft_keys` | snap where the arms drop | worst break 112 → under 60 (none recorded) | 1.7 → 1.77 s | [`shrug_soft_keys.gif`](../specs/ui-mocks/actions/smooth/clips/shrug_soft_keys.gif) |
| `sit_stretch_legs_eye_half` | eyes open → closed in one frame | two half-closed frames first, as a blink | 4.6 s (same) | [`sit_stretch_legs_eye_half.gif`](../specs/ui-mocks/actions/smooth/clips/sit_stretch_legs_eye_half.gif) (close-up, 1/3 speed) |

## 1. Reaches that are too fast

### `wipe_sweat_slow_reach` (擦汗（抬手慢一点）)

| | |
| --- | --- |
| What changed | The arm's rise from rest to the brow (0.33-0.80 s) retimed ×1.4: it takes 0.65 s instead of 0.47 s and the hand reaches the brow at 1.0 s instead of 0.8 s. The far hand's target (`ik.hand1.weight`) fades in over 0.33 s from 0.67 s, while the rising hand passes within about 60 px of the brow, instead of over 0.13 s from 0.67 s, when the hand was 250 px above it. Everything after the contact (the wipe, the drop) plays as before, 0.2 s later. 3 edits. |
| `smooth` before → after | jerk 3,605k → 2,099k; largest 30 fps step 141 (22 frames over 60) → 133 (21); pops 1, worst 816 → 0; breaks 1, worst 628 (the IK key at 0.667 s) → 1, worst 98 (the release key at 1.367 s, the original's 98 at 1.167 s moved) |
| Other checks | transition audit 1.4 → 0.6; side view clean; `clip_check` 0 errors, 0 warnings (largest speed jump per step 391 → 234 px/s) |
| Not changed | The largest 30 fps step (133 px) is now the arm's drop after the wipe (1.6-1.9 s), which the brief did not cover; a `retime` of that drop (1.37-1.77 s in the variant) would bring it under 100 if wanted. |
| Media | [`smooth/clips/wipe_sweat_slow_reach.gif`](../specs/ui-mocks/actions/smooth/clips/wipe_sweat_slow_reach.gif) |
| 给 Roger | 擦汗抬手慢了约四成（0.47 秒变 0.65 秒），手贴上额头前那一下猛拽没了，后面动作不变，只是整体晚 0.2 秒。 |

### `pick_up_slow_reach` (弯腰捡东西（伸手慢一点）)

| | |
| --- | --- |
| What changed | The near hand's target fades in over 0.27 s from 0.67 s instead of over 0.10 s from 0.83 s. The arm's own pose at the contact (0.93 s) is the pose the target solves to (upper arm 41°, elbow 26°, wrist 29° instead of 58°, 20°, 38°), so the hand no longer swings 110 px back towards the feet in 0.1 s as the target takes over; on the way down the elbow is a little bent (30° at 0.73 s instead of 18°), so the arm is not held at full stretch while the find is still out of reach. The contact (0.93 s), the pick, the timing and the length are unchanged. 6 edits. The eyes are a separate variant (section 4). |
| `smooth` before → after | jerk 1,523k → 868k; largest step 61 (1 over 60) → 58 (0); pops 2, worst 377 (and 331) → 0; breaks 4, worst 355 → 2, worst 249 |
| Left | The 249 px/s break is the near elbow at 0.867 s (278 before): the find sits at 97-99 % of the arm's reach at the contact, so the elbow goes from straight to bent quickly as it comes in reach. Under the pop floor; moving the contact point up or nearer the body would remove it but changes the pose. |
| Other checks | transition audit 0.0 → 0.0; side view clean; `clip_check` 0 errors; its one warning is the original's (the drawn fingers 40.5 px into the ground → 35.5 px; the target lands the palm on the ground); largest speed jump per step 269 → 100 px/s. An earlier try (ramp from 0.67 s without the bent elbow) added "hand 0's target is at full reach"; this one does not. |
| Media | [`smooth/clips/pick_up_slow_reach.gif`](../specs/ui-mocks/actions/smooth/clips/pick_up_slow_reach.gif) (the first 2.2 s: bend, reach, pick, rise) |
| 给 Roger | 弯腰时手提前慢慢伸向地面，不再在最后 0.1 秒猛地往回一拽，其余不变。 |

## 2. Fast gestures that strobe at 30 fps

The brief: no point more than about 100 PSD px between two 30 fps frames, slowing only the fastest stretches. All four reach it.
Honest costs: the slowed moves spread over more frames, so the count of frames stepping over 60 px goes **up** for three of them
(the motion is now drawn in more, smaller steps between 60 and 95 px); and the gestures lose some snap, most of all `cheer`, whose
fling up is now about three times as long. The other way to the same smoothness is 60 fps during fast gestures, Roger's open
decision ([progress](../history/progress-before-2026-11-06.md), "Smooth player"; [`smooth/fps/`](../specs/ui-mocks/actions/smooth/fps/)).

### `cheer_calm` (欢呼（快处放慢）)

| | |
| --- | --- |
| What changed | The arms' fling up (0.27-0.53 s) takes 0.77 s instead of 0.27 s and their drop (1.57-1.77 s) 0.33 s instead of 0.2 s, segment by segment (9 `retime` edits); the poses, the bounces at the top, the fists and the smile are unchanged. The fade in is 0.25 s instead of 0.15 s: with the calmer arms, the short fade's change of course stood out in the transition audit (1.7). The clip is 0.63 s longer. |
| Largest 30 fps step | **244 → 93 px per frame** (23 → 8.8 pt; near fingertips); frames over 60 px 19 → 28 |
| `smooth` before → after | jerk 4,493k → 475k; pops 0 → 0; breaks 0 → 0 |
| Other checks | transition audit 1.1 → 0.0; side view clean; `clip_check` 0 errors, 0 warnings (largest speed jump per step 562 → 111 px/s) |
| Media | [`smooth/clips/cheer_calm.gif`](../specs/ui-mocks/actions/smooth/clips/cheer_calm.gif) |
| 给 Roger | 欢呼举手从 0.27 秒放慢到 0.77 秒，每帧手最多动约 9 pt（原来 23 pt），不再跳帧，但少了一点爆发感。 |

### `stretch_calm` (伸懒腰（快处放慢）)

The library's `stretch` (`clips/stretch.json`), not the frozen version 1 stretch that Release plays after a focus session
(`Sources/SceneRendering/Resources/figure-clip-stretch.json`), which is untouched.

| | |
| --- | --- |
| What changed | The arms' rise (0.30-0.67 s) takes 0.53 s instead of 0.37 s and their release (1.83-2.23 s) 0.73 s instead of 0.4 s (11 `retime` edits); the reach at the top, its hold and the closed eyes are unchanged. 0.5 s longer. |
| Largest 30 fps step | **165 → 94 px per frame** (15.6 → 8.9 pt; near fingertips); frames over 60 px 31 → 38 |
| `smooth` before → after | jerk 1,693k → 652k; pops 0 → 0; breaks 1, worst 66 → 0 |
| Other checks | transition audit 0.4 → 0.0; side view clean; `clip_check` 0 errors, 0 warnings (largest speed jump per step 282 → 180 px/s) |
| Media | [`smooth/clips/stretch_calm.gif`](../specs/ui-mocks/actions/smooth/clips/stretch_calm.gif) |
| 给 Roger | 伸懒腰的举手和放手放慢，每帧最多约 9 pt（原来 16 pt），中间伸展和停顿不变。 |

### `scratch_head_calm` (挠头（快处放慢，挠得匀）): items 2 and 3 in one

| | |
| --- | --- |
| What changed | The far arm's rise (0-0.43 s) takes 0.53 s and its drop from the head (2.23-2.60 s) 0.57 s instead of 0.37 s (the 30 fps steps); the two shortest scratching strokes (0.97-1.00 s and 1.57-1.63 s) one frame longer each (the snaps at keys). 6 `retime` edits; the poses, the contact, the order and the number of strokes are unchanged. 0.37 s longer. |
| Largest 30 fps step | **152 → 90 px per frame** (14.4 → 8.5 pt; far fingertips); frames over 60 px 19 → 19 |
| Snaps at keys | worst break 242 (far fingertips, 1.633 s) → 103; breaks 6 → 4 |
| `smooth` before → after | jerk 1,933k → 794k; pops 0 → 0 |
| Other checks | transition audit 1.7 → 0.6 (the fade out's change of course, 57 px against 38 inside, is gone); side view clean; `clip_check` 0 errors; its one warning is the original's ("hand 1's target is at full reach", from 0.8 s instead of 0.7 s: the far hand's reach over the crown); largest speed jump per step 225 → 130 px/s |
| Media | [`smooth/clips/scratch_head_calm.gif`](../specs/ui-mocks/actions/smooth/clips/scratch_head_calm.gif) |
| 给 Roger | 挠头的抬手和放下放慢，最短的两下挠各多一帧，手不再闪，也不再一顿一顿。 |

### `wave_calm` (挥手（快处放慢）)

| | |
| --- | --- |
| What changed | The arm's rise to the wave (0.33-0.63 s) takes 0.5 s instead of 0.3 s and its drop (2.17-2.30 s) 0.23 s instead of 0.13 s (4 `retime` edits); the three waves keep their rhythm. 0.3 s longer. |
| Largest 30 fps step | **142 → 89 px per frame** (13.4 → 8.4 pt; near fingertips); frames over 60 px 18 → 25 |
| `smooth` before → after | jerk 835k → 721k; pops 0 → 0; breaks 0 → 0 |
| Other checks | transition audit 0.0 → 0.0; side view clean; `clip_check` 0 errors, 0 warnings (largest speed jump per step 210 → 120 px/s) |
| Media | [`smooth/clips/wave_calm.gif`](../specs/ui-mocks/actions/smooth/clips/wave_calm.gif) |
| 给 Roger | 挥手的抬手和放下放慢，三下挥动的节奏不变，每帧最多约 8 pt（原来 13 pt）。 |

## 3. Snaps at keys

`scratch_head`: section 2 (one variant does both).

### `kick_stone_soft_keys` (踢石子（出脚不顿）)

| | |
| --- | --- |
| What changed | The swing from the back to the stone (0.70-0.80 s) takes 0.17 s instead of 0.1 s, and the frame after the contact two frames (2 `retime` edits). The backswing, the contact pose and the follow-through are unchanged; everything after plays 0.1 s later. |
| `smooth` before → after | worst break 223 (far ball, the key at 0.70 s where the foot turns from the backswing into the kick) → 94 (breaks 4 → 3); jerk 1,321k → 577k; largest step 65 (1 over 60) → 40 (0) |
| Other checks | transition audit 0.6 → 0.6 (the player's walk start under every clip); side view clean; `clip_check` 0 errors, 0 warnings (largest speed jump per step 211 → 81 px/s) |
| Media | [`smooth/clips/kick_stone_soft_keys.gif`](../specs/ui-mocks/actions/smooth/clips/kick_stone_soft_keys.gif) |
| 给 Roger | 踢石子出脚从 0.1 秒变 0.17 秒，脚从后摆转向前踢时不再一顿。 |

### `shrug_soft_keys` (耸肩（放下不顿）)

| | |
| --- | --- |
| What changed | The segments at 1.10-1.13 s and 1.17-1.30 s, where the shrug lets go and the arms drop, are a frame longer each (2 `retime` edits). The poses are unchanged; 0.07 s longer. |
| `smooth` before → after | worst break 112 (near wrist at 1.3 s; over the walk it coincides with the start of the fade out) → none over the 60 px/s floor (breaks 3 → 0); jerk 707k → 588k; largest step 63 (2 over 60) → 59 (0) |
| Other checks | transition audit 0.0 → 0.0; side view clean; `clip_check` 0 errors, 0 warnings (largest speed jump per step 108 → 75 px/s) |
| Media | [`smooth/clips/shrug_soft_keys.gif`](../specs/ui-mocks/actions/smooth/clips/shrug_soft_keys.gif) |
| 给 Roger | 耸肩放下双手时多两帧，落手不再一顿，总长只多 0.07 秒。 |

## 4. Instant eye swaps

The format supports it on that track: `swaps.eye` takes `half` (FORMAT.md, "Part swaps and draw order"), so no format or player
change was needed. One catch for the smile: the lab and the review pages draw the step 2 slots (`eye`: open, half, closed, up,
smile), but the app draws the first PSD's parts (`SceneRendering` renders `FigurePose`, not `slotPose()`), where `eye: half` and
`eye: closed` show as `features: eyesHalf` and `eyesClosed` (as the blinks do) and `eye: smile` has no counterpart: the app shows
the open eye for it. So the closing in `sit_stretch_legs` works in both, and the smile's in-between only in the lab's art.

### `sit_stretch_legs_eye_half` (坐着伸腿（闭眼有过渡）)

| | |
| --- | --- |
| What changed | The eyes show the half-closed art for two frames from 1.47 s and close at 1.53 s, instead of going from open to closed in one frame (1 `swap` edit). They already opened through half (2.13-2.27 s). Nothing else changes. |
| `smooth` before → after | the eye: open → closed in one frame (the art's centroid moves 18.9 px, 61 % of its pixels change) → open → half (0.8 px, 23 %), two frames, then half → closed (18.3 px, 50 %), exactly as every blink does. Every motion score is identical (jerk 160k, step 26 px, no pops or breaks). In the app's art it is `features` eyesHalf then eyesClosed, the blink's own pair. |
| Other checks | transition audit 0.0 → 0.0; side view clean; `clip_check` 0 errors; its one warning is the original's (the seated far hand's target at full reach, as in `sit_idle`) |
| Media | [`smooth/clips/sit_stretch_legs_eye_half.gif`](../specs/ui-mocks/actions/smooth/clips/sit_stretch_legs_eye_half.gif) (the faces, 1.27-2.40 s, at 1/3 speed and 1.2× size, so the two frames can be seen) |
| 给 Roger | 坐着伸腿闭眼前加两帧半闭眼，像眨眼那样慢慢闭上。 |

### `pick_up_eye_half` (弯腰捡东西（笑眼有过渡）): lab art only

| | |
| --- | --- |
| What changed | Two frames of the half-closed eye before the smile (2.13 s) and before the eyes open again (2.87 s), instead of open ↔ smile in one frame (2 `swap` edits). Nothing else; it does not include the reach fix (`pick_up_slow_reach`), so each is one choice. |
| `smooth` before → after | the eye: open → smile in one frame (20.2 px, 61 %) → open → half (0.8 px, 23 %) then half → smile (19.6 px, 50 %); smile → open likewise. The second step stays large because the smiling eye is drawn lower than the open and the half-closed ones (as the closed eye is: half → closed moves 18.3 px in every blink), so the in-between makes the change read like a blink rather than removing it. Every motion score is the original's. While he looks down at the find his eyes are half under the fringe, so it shows little either way. |
| In the app today | **Not suitable**: the app has no smiling eye (above), so it shows the open eye through the smile and this variant would add two half-closed frames twice, a half blink at 2.13 s and again at 2.87 s. Worth adopting only together with the app drawing the step 2 slots (or a first-PSD smile attachment). |
| Proposal | For a truly gradual smile: one more attachment, `eye.smile_half` (the smile's curve with the lid half down), keyed for two frames between `half` and `smile`. It needs art (a stand-in from her eye stroke, as `half` was made, or the illustrator's), a slot entry (`lab/rig.js` `RIG_SLOTS`, `FigureSlot.swift`) and the bundled image, so it was not done here. |
| Other checks | transition audit 0.0; side view clean; `clip_check` 0 errors (the original's one warning) |
| Media | [`smooth/clips/pick_up_eye_half.gif`](../specs/ui-mocks/actions/smooth/clips/pick_up_eye_half.gif) (the faces, 1.93-3.13 s, at 1/3 speed, lab art) |
| 给 Roger | 捡东西后眯眼笑前后各加两帧半闭眼（只对实验室新版眼睛有效，App 现在的眼睛没有笑眼，先不建议换）。 |

## Checks (Linux, this branch)

- `node tools/test_player.js` 46 passed (the walk's fingerprints unchanged); `test_motion_tune.js` 22 passed (31 edit lists
  reproduce their variants; the test now also reads `tuning-examples/smooth/`); `test_pose_maker.js --editor` 12; `test_characters.js`
  8; `test_smoothness.js` 11.
- `clip_check.js` over the 25 library clips and the 10 variants together: 0 errors; the variants' warnings are their originals'
  (above); none new.
- `motion.js audit`: 43 clips, the same 6 with side-view warnings as before (old tuning examples), every library clip clean;
  the 10 variants, audited by path: clean. `motion.js audit --transitions` on the variants: worst 0.6 (none visible).
- `/usr/bin/python3 -I tools/figure-rig/sync_clips.py --check`: `Sources/FigureRig/Resources` matches the lab's 25 clips (no variant
  is synced).

## Adopting one

When Roger picks a variant: freeze the canonical clip as `tuning-examples/sources/<clip>.before-<date>.json` and point earlier edit
lists that name the clip at it, rebuild the variant's edit list with `rename` back to the canonical name into `clips/<clip>.json`,
then the checks, the review GIF, `sync_clips.py`, `export_clip_poses.js` and the FigureRig goldens, as the skill's "Record and
adopt" says. `wipe_sweat`, `cheer`, `stretch`, `scratch_head`, `wave`, `kick_stone` and `shrug` change length (0.07-0.63 s longer).
