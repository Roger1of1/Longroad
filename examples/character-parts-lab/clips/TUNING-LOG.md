# Tuning log

Prompts in words for the figure's actions: what an agent read in them, what it changed, how it came out and what Roger chose. Newest
first. The procedure is the repo skill [`.claude/skills/figure-motion`](../../../.claude/skills/figure-motion/SKILL.md); the vocabulary
and the checks are [`docs/handoffs/prompt-to-motion.md`](../../../docs/handoffs/prompt-to-motion.md). Edit lists
(`*.edits.json`, format `longroad-motion-edits`) rebuild every variant with `node tools/motion.js apply <edits> --out <clip>.json`.

Each entry:

```markdown
## <date> · <clip> · "<the prompt, as Roger wrote it>"

- Status: example | shown to Roger | chosen: <variant> | dropped
- Read as: what the words were taken to mean, and which parts and moves they touch
- Before: what `node tools/motion.js stats <clip>` said that matters here
- Variants: `<name>` (`<edit list>`): what it changes, in a line each
- Checks: `stats` and `check` on the variants
- Judgement: an honest comparison and the recommendation
- Roger: his answer, quoted, or "not yet"
- Media: the compare GIF and the contact sheet
```

## 2026-10-31 · scratch_head · "这个挠头还是反关节不合理"

- Status: shown to Roger
- Read as: the near arm reads reverse-jointed. Measured as played (the chosen B): through the scratch the upper arm stands 42 degrees
  past vertical and the elbow is bent about 80 degrees backwards (`farm0` −75 to −81; the hand target had `fold: back`, and the FK
  keys were built that way), so the forearm folds against the joint onto the crown.
- Before: the side-view audit stayed quiet: its backward-elbow window was −30 to −8 degrees, and anything past −30 counted as "an
  elbow pointing back by design". New check (`tools/motion/stats.js`, `SIDE.raisedReversed`): a near upper arm raised above
  horizontal with its elbow folded back past −30 degrees is a warning. It flags `scratch_head`, its two tuning variants and
  `wipe_sweat` (and its two variants).
- Tried and dropped (scratch files, not kept):
  - the near hand with the elbow forward and up, the arm drawn over the head: the arm covers the whole face (63–73 px, the
    face check), because the rig's shoulder sits at the front of the neck and the bones do not foreshorten;
  - the elbow up beside the ear with the hand bent behind the head: drawn behind, the upper arm disappears and the arm seems to
    come out of the back of the head; drawn in front, it wraps the head and the hand lands at the nape;
  - the hand above the ear with the elbow forward and down (as 侧耳听 holds it), three placements: the arm still covers the face.
- Variant: `scratch_head_far_hand` (`scratch_head_far_hand.edits.json`: `mirror` on the arms): the far hand scratches. Its arm is
  drawn behind the head, so the elbow never shows; the hand rests tilted on the crown, drawn over the hair (`farHandFront`); the near
  arm hangs; the face stays clear. It rises in front of the body and comes down in front, never past the face.
- Checks: `check` 0 errors, one warning (the far hand's target at full reach from 0.61 s: the far arm is drawn 26 % shorter; the hand
  still sits on the crown in the frames); `stats`: no side-view warning.
- Judgement: the only reading here that is both anatomically right and leaves the face visible. Recommend it; the far-hand
  `scratch` attachment has no art yet (the stand-in falls back to the drawn hand).
- Roger: not yet
- Media: [`scratch_head_far_hand.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_far_hand.gif),
  [`scratch_head_far_hand-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_far_hand-sheet.png)

## 2026-10-31 · wipe_sweat · (the same reversed joint, found by the new check)

- Status: shown to Roger
- Read as: as in the head scratch: the near arm 20 degrees past vertical with the elbow bent about 110 degrees backwards.
- Tried and dropped: the elbow forward with the near forearm across the forehead (two placements): the arm covers the face.
- Variant: `wipe_sweat_far_hand` (`mirror` on the arms): the far hand sweeps across the forehead, drawn over the head, its arm hidden.
- Checks: `check` 0 errors, 0 warnings; `stats`: no side-view warning.
- Judgement: recommend it over `wipe_sweat_face_a/b`, which keep the reversed elbow.
- Roger: not yet
- Media: [`wipe_sweat_far_hand.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_far_hand.gif),
  [`wipe_sweat_far_hand-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_far_hand-sheet.png)

## 2026-10-31 · wipe_sweat · (no prompt: `node tools/motion.js audit` flagged it)

- Status: shown to Roger; superseded by `wipe_sweat_far_hand` (below): both variants keep the near elbow folded back about 107 degrees with the arm raised, the reversed joint Roger named in the head scratch
- Read as: the audit's side-view check, not Roger's words: while the wrist wipes the brow (0.64–1.0 s) the near forearm runs behind
  the front of the face by 48 px (eye, nose, mouth) for 11 frames, so in the side view the face cuts through the arm and the hand
  sits over the eyes. The audit's fixes: the arm beside the head, or the hand in front of the forehead only. Flow (a) of the skill.
- Before: `stats`: the side-view warning above; a `slow in and out` warning (the near hand's speed jumps by 754 px/s in one 1/240 s
  step at 0.51 s, where the hand target takes over); a `timing` note (the hand at about 7.3 m/s at life size on the raise, 0.27 s).
- Variants:
  - `wipe_sweat_face_a` (`wipe_sweat_face_a.edits.json`): the wrist's target in the head's space 0.1 units higher while it wipes
    (0.63–1.17 s): the hand wipes the upper forehead and the forearm passes above the eyes, over the hair. 2.2 s, as the original.
  - `wipe_sweat_face_b` (`wipe_sweat_face_b.edits.json`): A, plus what `stats` also found: the raise 30 % slower, the arm's start
    softer (`ease` −0.6), and the drop after the flick 25 % slower. 2.5 s.
- Checks: both clean in the audit ("the face clear"); `check` 0 errors, 0 warnings for both. A keeps the original's jerk warning
  (verdict "look closely"); B has only a `timing` note (the drop at about 5.6 m/s; the library's `wave` is 5.4) and the verdict
  "ready to show". A first try with the target 0.08 higher already cleared the check; 0.1 leaves a margin.
- Judgement: both fix what the audit found: the hand rests on the upper forehead with the eye visible under it instead of over the
  eyes, and nothing crosses the face. Honestly, the difference in the wipe itself is small (about a finger's width higher); what Roger
  will notice in B is the calmer arm. Recommend B (natural before striking; the original's raise was very fast). Both still show the
  raised sleeve's rounded top behind the head (LIBRARY.md's "fair"), which waits for the step 2 shoulder cap and sleeve art.
- Roger: not yet
- Media: [`wipe_sweat_face.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_face.gif),
  [`wipe_sweat_face-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/wipe_sweat_face-sheet.png)

## 2026-10-30 · stretch · "第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。"

- Status: shown to Roger
- Read as: in `stretch_big_b` (the stretch prompt below) the raised arms look broken. Measured as played, the arms stood about 30
  degrees past vertical, behind the head, with the wrists bent back about 33 degrees; together they read as an arm folding against
  its joints. (The original stands 13 degrees past vertical with the wrists back 26 degrees, which reads as a reach.)
- Before: `stats` gave no joint-limit warning: each joint alone is within its limits; the fault is the combination, seen from the side.
- Variants: `stretch_big_b2` (`stretch_big_b2.edits.json`): B's edits plus, over the reach, the upper arms 15 degrees lower (about 15
  degrees past vertical), the shoulders lifted and drawn back 0.03 units (a first try at 7 degrees put the near arm across the face),
  the wrists 30 degrees straighter, and the hands kept from flopping back as the arms settle.
- Checks: `check` 0 errors, 0 warnings; `stats` as B (the weight note on tiptoe, 44 px behind the feet, against 69 in the original).
- Judgement: the arms now go straight up beside the head and the face stays visible; it reads as a big, relaxed stretch.
- Roger: not yet
- Media: [`stretch_fix.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_fix.gif),
  [`stretch_fix-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_fix-sheet.png)

## 2026-10-30 · scratch_head · "挠头自然一点，不要那么机械"

- Status: chosen: B (now the canonical `clips/scratch_head.json`; the variants' edit lists start from the frozen `tuning-examples/sources/scratch_head.before-2026-10-30.json`)
- Read as: the scratching reads mechanical. Natural here: irregular scratches, a pause, the head answering the hand, the body not
  frozen, and moves at a human speed.
- Before: four `asymmetry` warnings: head.rot, the hand's angle and the hand target's x and y go back and forth every 4 frames (the y
  the same size each time); a `timing` note: the near hand reaches about 6,100 PSD px/s (9 m/s at life size) on the way up and down.
- Variants:
  - `scratch_head_natural_a` (`scratch_head_natural_a.edits.json`): `vary` on the near arm, its hand target and the head between 0.7 and
    1.7 s: each scratch up to a frame earlier or later and up to 30 % bigger or smaller (seed 1).
  - `scratch_head_natural_b` (`scratch_head_natural_b.edits.json`): the same with seed 2, plus `micro` on the chest and neck while the
    hand is on the head, a 0.13 s moving hold after the second scratch, the head 2 frames behind the hand, and the rise and the drop
    25 % and 30 % slower. 2.67 s instead of 2.3 s.
- Checks: both variants: no warnings; `check` 0 errors, 0 warnings. B keeps one `timing` note (the rise at about 7 m/s).
- Judgement: A answers the checks but hardly shows: a frame of jitter on 4 Hz scratches of about 24 px is below what one sees at
  30 fps; in stills it looks like the original. B is visibly calmer and less machine-like (the pause and the slower arm do most of it),
  but part of that is simply "slower". Recommend B; if Roger finds it too slow, keep its pause and head lag and drop the two retimes.
  Lesson for the vocabulary: for 机械, irregularity alone is not enough on small, fast motions; a pause and human speeds matter more.
- Roger (30 October 2026): "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as: B for the first two comparisons as his app listed them (scratch_head, sit_down) and a fix for the third, stretch.
- Media: [`scratch_head_natural.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_natural.gif),
  [`scratch_head_natural-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_natural-sheet.png),
  [`scratch_head_natural-paths.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/scratch_head_natural-paths.png)

## 2026-10-30 · stretch · "伸懒腰幅度大一点，结尾放松一点"

- Status: shown to Roger; B flagged (arms folded the wrong way), fixed as `stretch_big_b2` in the entry above
- Read as: a bigger stretch (deeper sink, more arch and shrug, higher on the toes, arms fully up) and a looser, slower release.
- Before: moves 1 (sink, 0–0.27 s), 2 (rise, 0.27–1.07 s), 3 (release, 1.6–2.53 s); a `weight` warning at 1.33 s: on tiptoe the
  centre of mass is 69 PSD px behind the balls of the feet; `timing` notes: the hands drop at about 6 m/s; the hold's tremble is
  regular (a note).
- Variants:
  - `stretch_big_a` (`stretch_big_a.edits.json`): `amplitude` ×1.25 about the stand on the whole body (the raised arms stop at
    straight up and a little back, 195°), the release 30 % slower with softer eases. 3.27 s.
  - `stretch_big_b` (`stretch_big_b.edits.json`): as A, plus the hips 0.15 units forward while on the toes, the release 45 % slower and
    softer, the forearms and hands trailing 2 frames, and the head settling 4° lower at the end. 3.43 s.
- Checks: no new warnings; the weight warning grows from 69 to 79 px in A (the bigger arch) and falls to 47 px in B; `check` 0 errors.
- Judgement: A is the clean answer to "幅度大一点": a bigger, more open stretch that still reads as the same action, and a gentler
  fall. B's ending is the more relaxed one (the trailing hands and the lowered head read as 放松), but its forward weight shift, though
  physically right, makes the figure lean visibly on tiptoe, which Roger did not ask for. Recommend A, with B's ending as an option
  (A's body + B's release and head) if he wants it looser still.
- Roger (30 October 2026): "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as: B for the first two comparisons as his app listed them (scratch_head, sit_down) and a fix for the third, stretch.
- Media: [`stretch_big.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_big.gif),
  [`stretch_big-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/stretch_big-sheet.png)

## 2026-10-30 · sit_down · "坐下再慢一点，坐稳前手扶一下膝盖"

- Status: chosen: B (now the canonical `clips/sit_down.json`; the variants' edit lists start from the frozen `tuning-examples/sources/sit_down.before-2026-10-30.json`)
- Read as: the descent (move 2, 0.17–0.93 s) slower; before the hips settle, a hand braces on a knee. The near hand, since it is in
  front; the far hand lands after contact as before, which keeps the two hands apart in time.
- Before: no warnings; moves 1 (glance and knees give), 2 (the descent), 3 (contact and settle); the hands land on the knees only after
  contact (0.93–1.2 s, a root-space target).
- Variants:
  - `sit_down_knee_a` (`sit_down_knee_a.edits.json`): the descent 30 % slower (contact at 1.17 s instead of 0.93 s); `touch` the near
    hand on the near knee (a target in the thigh's space, so it rides the thigh down), arriving at 1.0 s and staying. 1.63 s.
  - `sit_down_knee_b` (`sit_down_knee_b.edits.json`): the descent 45 % slower with softer eases, the hand on the knee from 0.97 s, a
    0.1 s moving hold at contact before the settle. 1.83 s.
- Checks: the first try of A had a pop: the paths image's speed plot showed the near hand jumping 4,500 px/s around 1.1 s, and `stats`
  and `clip_check` flagged a velocity jump of 36,000 px/s per step: the arm's IK flipped the elbow while the hand reached past the
  body. Fixed in the tool (knee and thigh touches now fix the elbow's side, `fold: forward`); both variants: no warnings, 0 errors.
- Judgement: A reads as asked: a slower sit with the hand guiding the weight down onto the stone, then the far hand joins. B is more
  careful and reads older; for this young figure A is the better answer. Recommend A.
- Roger (30 October 2026): "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as: B for the first two comparisons as his app listed them (scratch_head, sit_down) and a fix for the third, stretch.
- Media: [`sit_down_knee.gif`](../../../docs/specs/ui-mocks/actions/tuning-examples/sit_down_knee.gif),
  [`sit_down_knee-sheet.png`](../../../docs/specs/ui-mocks/actions/tuning-examples/sit_down_knee-sheet.png)

## Compose examples: new actions from one sentence (round 4, 30 October 2026)

Worked examples of flows (b) and (c) (`docs/handoffs/prompt-to-motion.md`): each sentence was read as a beat sheet and made with
`node tools/motion.js make`. Appended below the round 3 entries because this lane's rule for the log was append only; an integrator may
move them to the top to keep the log newest first. Sheets, clips and media:
[`compose-examples/`](../../../docs/specs/ui-mocks/actions/compose-examples/README.md). None is canonical; Roger has not seen them.

## 2026-10-30 · new action · "累了，弯腰扶膝喘两口气，再直起身继续走"

- Status: example
- Read as: five beats: a tired sag (`stand_tired`), the bend with the near hand on the near knee (`hands_on_knees`, a thigh-space
  contact; half-closed eyes), two heavy breaths (a `repeat` of the chest and shoulders lifting and sagging), straightening up
  (`stand_relaxed`), back to the stand. "继续走" is the walk resuming after the clip, which the scene shows.
- Before: no clip; the closest library clip is `hands_on_knees` (hand-keyed, with an inner loop of breaths).
- Variants: `tired_catch_breath` (`tired_catch_breath.beats.json`), compiled as written: 4.97 s, body track on the upper body.
- Checks: `make`: schema and parser ok, lints 0 errors and 0 warnings, stats no warnings and no notes, side view clean; verdict "ready
  to show". The first draft also put the far hand on the far knee: its target was out of reach (the far arm is drawn short), so only
  the near hand touches.
- Judgement: good. It reads at a glance as "out of breath, hands on knees"; beside the library's hand-keyed clip it bends with softer
  knees and rises a little sooner. Its breaths are smaller than the library's: a third breath or a larger chest lift would sell "喘" more.
- Roger: not yet
- Media: [`tired_catch_breath-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/tired_catch_breath-compare.gif),
  [`tired_catch_breath-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/tired_catch_breath-compare-sheet.png)

## 2026-10-30 · new action · "抬头看到一只鸟飞过，用手指着它"

- Status: example
- Read as: the gaze lifts first (a look-at target ahead and up, the chest opening a little), the near arm comes up pointing
  (`point_ahead` raised 38°), arm and gaze follow the bird over (the target moves at each beat), the arm drops while the eyes still
  watch it go, then rest.
- Before: no clip (`look_up_sky` is the nearest library action, without the arm).
- Variants: `point_at_bird_a` (as written), `point_at_bird_b` (livelier: anticipation and follow-through ×1.75, one more frame of
  overlap), `point_at_bird_c` (calmer: half the anticipation and follow-through, a longer drift), all from `point_at_bird.beats.json`
  with `make --variants 3`; 4.93–4.97 s.
- Checks: all three "ready to show" (notes only: arcs, the hand at about 6.4 m/s at life size as the arm comes up). The first sheet let
  the bird fly on behind the figure: the head tipped back so far that, from the side, the face disappeared behind the hair; the gaze now
  stays below about 65° of elevation, the bird passing high in front. The arm's drop was slowed to 0.85 s after the speed note found
  the hand at 6.8 m/s.
- Judgement: good: clear and readable, the head leading the arm. Honestly, variants made by amounts alone differ very little (B's arm
  settles with a small bounce, C is smoother); for Roger, two sheets with two readings (a quick point, a long follow) would be the more
  useful choice. The hand is the relaxed stand-in, so the pointing finger does not show until her step 2 hands arrive.
- Roger: not yet
- Media: [`point_at_bird-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/point_at_bird-compare.gif),
  [`point_at_bird-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/point_at_bird-compare-sheet.png)

## 2026-10-30 · new action, style old · "老人慢慢坐到石头上，捶捶腿"

- Status: example
- Read as: a seated action chained after a sit: `sit_down` copied as `old_sit_pound_legs_in` (its `exit.next` is the action); the head
  bows to the near leg, a loose fist lifts off the knee and pounds the thigh three times (a hand target in the thigh's space sliding
  between a point above the thigh and the thigh, each strike a little different by `vary`), a sigh with the hand resting on the thigh,
  the hand back on the knee, then `sit_idle`. Style `old` on both clips: 1.4 times slower, ranges ×0.85, a moderate stoop, a short
  moving pause after each big move.
- Before: no clip; the library's young `sit_down` is shown beside it.
- Variants: `old_sit_pound_legs` and `old_sit_pound_legs_in` (`old_sit_pound_legs.beats.json`); the action is 6.87 s after the 2.83 s sit (the young sit is 1.83 s).
- Checks: lints 0 errors and 1 warning, `sit_idle`'s own (its far-hand target is at full reach; LIBRARY.md, "Notes for the next
  agent"); stats notes only (arcs); verdict "look closely" because of that warning. Three drafts on the way: a fist raised by keying the
  arm went forward like a reach rather than up; the look-down on the spine plus the stoop was too hunched for Roger's taste (the look is
  on the head only now); a hard `in` ease made each strike a velocity jump, so the strikes are soft pats, which suits an older person.
- Judgement: fair. The slow sit, the bowed head and the stoop read as older without looking furtive. The pounding reads when you watch
  for it, but at the picture's size it is small (about 17 cm of lift at life size) and can look like fidgeting; her step 2 fist will help
  most, a bigger lift a little.
- Roger: not yet
- Media: [`old_sit_pound_legs-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/old_sit_pound_legs-compare.gif),
  [`old_sit_pound_legs-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/old_sit_pound_legs-compare-sheet.png)

## 2026-10-30 · new action, style happy · "开心地挥挥手打招呼"

- Status: example
- Read as: a gesture: the chin lifts and the chest opens as the near arm swings up to `wave_high` (open hand, drawn in front of the
  head), three waves of the forearm (a `repeat`, each flicking out in 0.17 s and coming back in 0.27 s, each a little different), the
  arm drops past rest and settles. Style `happy`: a little quicker and bigger, chin up, `eye: smile` (a copy of the open eye until her
  art arrives).
- Before: the library's hand-keyed `wave` (2.5 s).
- Variants: `happy_wave_hello` (`happy_wave_hello.beats.json`): 2.67 s, gesture track on the near arm with the chest at 0.5 and the head
  at 0.6, so it plays over the walk too.
- Checks: "ready to show" (notes only: arcs; the hand at about 6.7 m/s at life size on the raise, the library's wave 5.4). The checks
  found four problems on the way: with `wave_high` as it is plus the happy chin-up, the raised forearm covered the face for 42 frames
  (side view), so the wave is 16° lower; the happy style's snappier easing started each move at speed after a smooth stop (a velocity
  jump in `stats` and the lints), so `happy` and `lively` no longer use positive easing; the raise was 9.9 m/s, so it takes 0.6 s; and
  equal halves of each wave stayed even on the 30 fps grid whatever the jitter (asymmetry), so the flick out is quicker than the return
  and the compiler no longer winds up before each swing (anticipation only from a pause).
- Judgement: good, and close to the library's `wave`, which is the honest test of the compiler: one sentence lands near the hand-keyed
  clip (whose own `stats` has three asymmetry warnings for its even waves; this one has none). The library's hand is a little livelier;
  this one's chin-up reads happier.
- Roger: not yet
- Media: [`happy_wave_hello-compare.gif`](../../../docs/specs/ui-mocks/actions/compose-examples/happy_wave_hello-compare.gif),
  [`happy_wave_hello-compare-sheet.png`](../../../docs/specs/ui-mocks/actions/compose-examples/happy_wave_hello-compare-sheet.png)
