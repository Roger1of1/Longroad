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
