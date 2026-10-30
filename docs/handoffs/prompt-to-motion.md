# Prompt to motion: changing the figure's actions from words

Written 30 October 2026 on `claude/motion-prompt` (from `claude/animation`). For agents. Roger (the owner) asked on 30 October 2026:
"继续做播放器，我需要那个调试根据我的prompt而非我自己来。储存一些通用动作与相对应的骨架动作": he does not want to drag keys in the action
editor; he describes a change in Chinese ("坐下再慢一点，手扶一下膝盖", "伸懒腰幅度大一点", "挠头太机械了，自然一点"), an agent makes it, shows
him, and iterates. This file is the vocabulary and the checks; the step-by-step loop is the repo skill
[`.claude/skills/figure-motion/SKILL.md`](../../.claude/skills/figure-motion/SKILL.md). The clip format is
[`clips/FORMAT.md`](../../examples/character-parts-lab/clips/FORMAT.md); the animation work as a whole is
[figure-animation.md](figure-animation.md); Roger's taste is in [working-with-roger.md](../working-with-roger.md) ("要自然传神": natural
before striking; variants side by side with a recommendation).

## The kit

All paths are under `examples/character-parts-lab/` unless they start with `docs/`.

| Piece | What it does |
| --- | --- |
| `lab/motion-tune.js` | Clip edits by intent: pure, deterministic operations on a clip object, each returning a new valid clip and a one-line summary. Node and pages (`createMotionTune()` after `lab/rig.js`). |
| `tools/motion.js tune` / `apply` | Run operations on a clip, chained with `+`, or an **edit list** (`*.edits.json`): one prompt's changes as one reproducible file. |
| `tools/motion.js stats` | What the clip does when it plays: its moves, per-channel ranges, peak speeds and accelerations, and the checks below in plain words, plus `tools/clip_check.js`'s lints. |
| `tools/motion.js preview` / `compare` | See it: the review scene as a GIF (walk in, stop, act, walk on), a **contact sheet** (12 frames across the clip with onion skin, one image to read) and a **motion-path** image (head, hands, hip, ankles: one dot per frame, key rings, speed plots). `compare` puts two or three clips side by side. |
| `tools/motion.js check` | The schema, the parser and the lints for a variant kept outside `clips/`, with the canonical clips as its chain. |
| `clips/TUNING-LOG.md` | Every prompt, its edit list and the outcome. |
| `docs/specs/ui-mocks/actions/tuning-examples/` | Three worked prompts with variants, edit lists and before/after GIFs. |

`node tools/motion.js ops` lists the operations and their arguments; `node tools/motion.js poses` the poses `pose` knows.

## Operations

| Operation | Use it for | Main arguments (defaults) |
| --- | --- | --- |
| `retime` | slower, faster, a move's duration | `factor` (1.3 = 30 % slower) or `length`; `from`, `to` (a move from `stats`) |
| `amplitude` | bigger, smaller motion of a part | `bones`, `scale`, `about` (`stand`, `start`, `end`, `mean`); joint limits hold, a raised arm stops at 195° |
| `offset` | a part held higher, lower, further forward | `bones` (+ `channel`) or `channels` (`ik.hand0.y`), `by` (degrees or units), `from`, `to`, `ramp` (0.2 s) |
| `hold` | stay longer at a pose | `at`, `duration`, `drift` (0.06: a moving hold) |
| `ease` | snappier (+) or softer (−) | `amount` −1..1, `bones`, `from`, `to` |
| `anticipate` | a wind-up before a big move | `move` or `at`, `bones`, `amount` (0.12 of the move), `lead` (0.3), `extend` |
| `overshoot` | going past and settling after a big move | `move` or `at`, `bones`, `amount` (0.08), `settle` (0.25 s) |
| `delay` | overlap and follow-through: a part later (or earlier) | `bones`, `frames` (2; negative = earlier), `extend` |
| `pose` | a named pose at a time | `pose` (name or `clip@t`), `at`, `bones`, `blend`, `hold` |
| `touch` | a hand on the knee, thigh, head, chest or hip | `hand` (0 near, 1 far), `on`, `at`, `hold` (or `"end"`), `blend` |
| `look` | the gaze somewhere for a while | `where` (`sky`, `up`, `ahead`, `down`, `feet`) or `x`, `y`; `at`, `hold` |
| `mirror` | the other hand or side | `bones` (default every sided bone) |
| `micro` | a held pose that stays alive | `bones` (upper), `amount` (1), `minHold` (0.4 s), `seed` |
| `vary` | repeats that differ (less mechanical) | `bones`, `amount` (0.15 of the swing), `frames` (1), `seed`, `from`, `to` |
| `rename` | the variant's name, title, note | `name`, `title`, `note` |

Body parts (`bones`): `head` (neck, head), `spine` (pelvis, chest), `torso` (hip, pelvis, chest), `arm0` / `near_arm`, `arm1` /
`far_arm`, `arms`, `leg0` / `near_leg`, `leg1` / `far_leg`, `legs`, `upper` (spine, head, arms), `body` (all but the root), any bone
(`uarm0`, `farm1`, …), or several joined by commas. A part brings its limb's IK target and its part swaps along where that makes
sense (`delay`, `vary`, `mirror`).

Units: angles in degrees, positions in rig units (1 unit = 240 PSD px, about a thigh; the figure is 4.87 units tall). Times in
seconds; changed keys land on the 30 fps grid. Directions: `rot` + is forward (a head turning forward drops the chin; a spine bending
forward leans in); `hip.x` + is forward; `uarm` 0 hangs down and 180 points straight up.

## Vocabulary

Roger writes short Chinese. Read the whole sentence first: what changes, which part, how much, and when in the clip. The amounts
below are a first step; look at the result and adjust. "一点 / 一点点 / 稍微" is the small amount, "再…一点" the same again on top of the
last round, "很 / 明显 / 大一点" the large one, and "太…了" takes back about half of the last change.

### How much and how fast

| Roger says | Means | Do (small → large) |
| --- | --- | --- |
| 慢一点, 再慢一点, 慢慢地 | the named move (or the clip) takes longer | `retime` that move ×1.2 → ×1.5 |
| 快一点, 别拖, 磨蹭, 拖沓 | shorter | `retime` ×0.85 → ×0.7; `ease` +0.2 |
| 利落, 干脆 | quick out of a pose, a clean settle | `ease` +0.5; `retime` the moves ×0.85; shorter holds |
| 太急, 突然, 太快了 | the move starts or ends too abruptly | `retime` that move ×1.25 and `ease` −0.4 |
| 停久一点, 多停一会儿 | a longer hold at the pose | `hold` +0.3 s → +0.6 s at the pose's key (a moving hold) |
| 别停, 连贯, 流畅 | no stop between moves | `retime` the hold's range ×0.5; `ease` −0.3 on its ends |
| 幅度大一点, 夸张一点, 用力, 舒展 | more motion | `amplitude` ×1.2 → ×1.4 about `stand` on the part (the body by default) |
| 幅度小一点, 收着, 含蓄, 别那么夸张 | less motion | `amplitude` ×0.85 → ×0.7 |
| 柔和, 软一点, 轻柔 | gentler starts and stops | `ease` −0.5; `retime` ×1.1; `overshoot` 0.05 at the end |
| 有弹性, 活泼 | spring in it | `anticipate` 0.1, `overshoot` 0.1, `ease` +0.3 |
| 有预备, 先蓄力 | a wind-up | `anticipate` 0.12 → 0.2 (`extend` when the move must keep its speed) |
| 有重量感, 沉, 重 | weight | a sink before (`anticipate` 0.15 on `torso`), a give on landing (`overshoot` 0.1 on `hip`), a beat at the contact (`hold` 0.1) |
| 轻, 轻快 | lightness | `retime` ×0.85, `ease` +0.4, smaller `anticipate` |
| 结尾放松, 收尾慢一点 | a looser ending | `retime` the last move ×1.3, `ease` −0.5 on it, `delay` forearms and hands 2 frames, `offset` the head +4 at the end |

### Natural and alive

Run `stats` first: it names what reads mechanical. Fix what it finds before guessing.

| Roger says | Means | Do |
| --- | --- | --- |
| 自然一点, 像真人, 别那么机械, 太机械 | the motion is too regular, too synchronised, too still | per `stats`: `vary` (regular repeats), `delay` the head or one arm 2–3 frames (parts starting and stopping together), `micro` (dead holds), `ease` −0.3 (jerks), a slower move where a hand is very fast |
| 僵硬, 死板, 像机器人 | stiff: parts move as one block | `delay` forearms, hands and head 2 frames; `overshoot` 0.06 on the arms; `amplitude` the spine ×1.15 so the body joins in; `micro` |
| 有精神, 精神一点, 开心 | upright and brisk | `offset` spine −3 (chest back), head −3 (chin up); `retime` ×0.9; `ease` +0.3; `amplitude` ×1.1 |
| 累, 没精神, 懒洋洋, 疲惫 | tired | `offset` spine +4 and head +6 (a slump, chin down), shoulders `offset` y −0.01; `retime` ×1.25; `amplitude` ×0.85; longer holds |
| 稳一点, 别晃 | less wobble | `amplitude` ×0.7 on the tremble or drift; check `weight` in `stats` |

### Pose and place

| Roger says | Means | Do |
| --- | --- | --- |
| 头低一点 / 头抬高一点 | chin down / up | `offset` head +5 / −5 (the turn is shared by the neck and head) |
| 手再高一点 / 低一点 | a hand higher / lower | an FK arm: `offset` the arm's `uarm` +10..15 / −10; a hand on an IK target: `offset` `ik.hand0.y` +0.1 |
| 身体前倾, 弯腰 / 挺直, 站直 | lean in / straighten | `offset` spine +5..10 / −4 |
| 重心往前 / 往后, 重心不稳 | the weight over the feet | `offset` `hip.x` ±0.05..0.15; `stats` warns when the weight leaves the feet |
| 蹲低一点, 坐深一点 | lower hips | `offset` `hip.y` −0.05 (a seated hip is on a seat target: `ik.hip.y`) |
| 看一眼, 低头看, 抬头看天 | a glance | `look` `down`, `feet`, `sky`, hold 0.3–0.6 s |
| 手扶膝盖, 摸头, 手放胸口, 手叉腰 | a hand on the body | `touch` `knee0`, `head`, `chest`, `hip` |
| 换只手, 用另一只手 | the other side | `mirror` with `bones: arms`; then check the part swaps (the scratching hand exists only as the near hand) |
| 像 … 一样的姿势, 摆个 … | a pose | `pose` from `motion.js poses`, or `clip@t` |

Sides: the figure faces right, so the **near** side (0, drawn in front) is the figure's right. Roger may say 左手 / 右手 from his own
view or the figure's; when it matters, answer with 前面那只手 (near) / 后面那只手 (far) and show it.

Body words: 头 head; 脖子 neck; 上身, 身子 upper or spine; 腰 spine; 胸 chest; 屁股, 胯 hip; 肩膀 shoulder0/1; 手, 胳膊 the arm (the one
that acts, else both); 腿 legs; 膝盖 the knee (thigh and shin); 脚 the foot; 眼睛 the eye swaps (edit `swaps` by hand).

## Animation principles as checks

Each principle, what `stats` (and the images) check, and the usual fix. `stats` prints its findings as `warning (check)` or
`note (check)`; notes are judgements to look at, not errors.

| Principle | Check | Fix |
| --- | --- | --- |
| Anticipation | The `moves` list: does a big move start from a counter-move? The contact sheet before each big move. | `anticipate` |
| Follow-through and overlap | `overlap`: three or more bones start a move within a frame of each other; `follow-through`: they stop together. | `delay` (head 2–3 frames after the chest, forearms after upper arms), `overshoot` |
| Arcs | `arcs`: a point moves in a straight line over a move; the paths image. | a breakdown off the line (`pose` with `blend` mid-move), FK instead of a linearly keyed IK target |
| Slow in and slow out | `slow in and out`: a point's speed jumps within a 1/240 s step; bell-shaped speed plots in the paths image; dot spacing. | `ease`, a key between, `retime` |
| Timing | `timing`: a hand faster than about 4 m/s at life size (the figure as a 1.7 m person); the moves' durations. | `retime` the move |
| Weight shift | `weight`: the centre of mass outside the feet on the ground while standing (on tiptoe, the balls of the feet); feet sliding or under the ground. | `offset` `hip.x` over the feet; foot pins (`ik.foot0` weight 1) |
| Asymmetry | `asymmetry`: back-and-forth keys at even timing or the same size (three cycles or more; a one- or two-frame tremble is a note), or both arms in exact unison. | `vary`; `delay` one arm 2–4 frames |
| Moving holds | `moving holds`: nothing the clip keys moves for 0.3 s or more (only the player's breathing). | `micro`; `hold` with `drift` |
| Secondary motion | Automatic in the player: breathing, blinks, hair, scarf and the forearm, hand and head springs (FORMAT.md, "Player"). | a clip's `springs` (by hand) |
| Joint limits | `joint limits`: an angle past `rig.JOINT_LIMITS` as played, after IK. | `amplitude` with its clamp; a different elbow side (`fold`) |
| Staging and silhouette | The contact sheet: does each pose read as a silhouette; is a hand lost behind the body or the head? | `offset`, `pose`; draw order (`order`, by hand) |

Then look. Numbers do not judge "自然": read the contact sheet and the motion paths yourself (the Read tool shows the PNG), and play the
GIF frame by frame where a frame looks wrong (`ffmpeg -i x.gif -vf "select=eq(n\,40)" -vframes 1 f.png`). Two habits from the worked
examples: the speed plots found an elbow flipping in one frame that the contact sheet hid, and the life-size speed note found a hand
moving at 9 m/s that looked merely "brisk".

## When a prompt is vague: variants

Make two or three variants rather than one guess, and show the original beside them:

- **Amounts**: A the default amount, B about twice the change (or the large amount of the table).
- **Readings**: when the words allow two meanings (自然 as irregular rhythm, or as more body involvement), A one, B the other, or B both.
- **Problems found**: fix what `stats` found in B, not silently in A, so Roger sees what it changes.

Name variants `<clip>_<slug>_a`, `_b` (`sit_down_knee_a`), each with its edit list (`<name>.edits.json`, with the prompt in it) and a
`note` saying what it changes. Labels in the GIF are short Chinese: `原来`, `A（慢一点，先扶膝）`, `B（更慢，扶膝停一下）`.

## Showing Roger

- Make the side-by-side GIF with `compare` (the original first). Show it to Roger in the side panel (the `SendUserFile` tool, or an
  artifact page when several images belong together), not as a download; add the contact sheet when the difference is in a few
  frames.
- Write in plain, short Chinese. One line per variant: what changed, in his words. Then a recommendation and one question.
  For example:

  > 做了两个版本，左边是原来的：
  > A：坐下慢了三成，屁股碰到石头前，前面那只手先扶住膝盖。
  > B：更慢一点，扶膝盖后停一下再坐稳，看起来更小心。
  > 我推荐 A，B 有点像老人坐下。要哪个？还是再改？

- Say honestly when a variant is worse or only different. Do not call a change better because the checks are quiet.
- When Roger picks one, make it the clip: apply its edit list with `rename` back to the canonical name, write it to `clips/<name>.json`,
  and follow the skill's last steps (checks, the editor copy, the log, the Swift goldens when they apply).

## Limits (October 2026)

What the operations cannot express yet; do these by hand in the clip (FORMAT.md) or in the action editor:

- New actions from nothing ("挥手", "喝水"): compose by hand from `pose` keys at times, then tune. The pose library (`clips/poses.json`,
  from the library lane) helps; there is no "make a wave" operation.
- Facial expression, eyes and hands (`swaps`), draw order, events and per-clip springs: edit the keys by hand.
- Path shape: there is no "make this arc rounder"; add a breakdown (`pose` with `blend`) or key the bone in FK.
- Range edges of `retime` inside a segment stretch the whole segment; `anticipate` replaces keys inside the wind-up; `delay` on a clip
  with an inner loop refuses.
- Contacts in the world (a hand on a table, a foot on a step) beyond the body places of `touch`: write the IK target by hand.
- Timing between clips (the crossfade, the chain, when an action plays): the clip's `fade`, `exit`, and `clips/states.json`.
- `stats` has no hand–body interpenetration check: in a side view without depth, a hand in front of the body overlaps it by design.
- The images are Linux Chromium (SwiftShader) renders; colours and edges can differ slightly from Safari and the app.
