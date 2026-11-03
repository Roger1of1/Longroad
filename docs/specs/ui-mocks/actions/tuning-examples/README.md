# Tuning examples: prompts in words → clip variants

Worked examples of the prompt-to-motion loop ([`docs/handoffs/prompt-to-motion.md`](../../../../handoffs/prompt-to-motion.md), the repo
skill `.claude/skills/figure-motion`), 30 October 2026. Each prompt has two variants of a canonical clip, made with
`examples/character-parts-lab/tools/motion.js` from an edit list; the canonical clips in `examples/character-parts-lab/clips/` are
unchanged. Judgements and recommendations are in [`clips/TUNING-LOG.md`](../../../../../examples/character-parts-lab/clips/TUNING-LOG.md).

| Prompt | Variants (edit lists beside them) | Before and after (original first) |
| --- | --- | --- |
| 坐下再慢一点，坐稳前手扶一下膝盖 | `sit_down_knee_a.json`, `sit_down_knee_b.json` | `sit_down_knee.gif`, `sit_down_knee-sheet.png` |
| 伸懒腰幅度大一点，结尾放松一点 | `stretch_big_a.json`, `stretch_big_b.json` | `stretch_big.gif`, `stretch_big-sheet.png` |
| 挠头自然一点，不要那么机械 | `scratch_head_natural_a.json`, `scratch_head_natural_b.json` | `scratch_head_natural.gif`, `scratch_head_natural-sheet.png`, `scratch_head_natural-paths.png` |
| (31 October, no prompt: the audit found `wipe_sweat`'s forearm crossing the face) | `wipe_sweat_face_a.json`, `wipe_sweat_face_b.json` | `wipe_sweat_face.gif`, `wipe_sweat_face-sheet.png` |

[`transitions/`](transitions/): the transition round (31 October 2026, Roger: "动作库里有很多衔接都不自然", "这个还是有点怪异"): fixes
for the seams `node tools/motion.js audit --transitions` ranked visible, and three more head-scratch readings, each with its edit list
(`sit_look_around_elbow`, `shrug_soft_entry`, `wave_soft_entry`, `yawn_soft_entry`, `wipe_sweat_far_soft`, `shade_eyes_order`,
`stand_up_release`, `scratch_head_far_behind`, `scratch_head_far_close`, `scratch_head_near_nape`). Their GIFs, sheets and the review
page are in [`../transitions/`](../transitions/); the judgements in `clips/TUNING-LOG.md`.

[`smooth/`](smooth/): the smooth player round (1 November 2026): variants for Roger to pick that remove roughness the smoothness
measure (`node tools/motion.js smooth`) found in the clips: slower reaches (`wipe_sweat_slow_reach`, `pick_up_slow_reach`), fast
gestures under 100 PSD px per 30 fps frame (`cheer_calm`, `stretch_calm`, `scratch_head_calm`, `wave_calm`), softer keys
(`kick_stone_soft_keys`, `shrug_soft_keys`) and half-closed eyes between open and closed or smiling (`sit_stretch_legs_eye_half`,
`pick_up_eye_half`). Their GIFs are in [`../smooth/clips/`](../smooth/clips/); the numbers in
[`docs/research/2026-11-01-smooth-clip-variants.md`](../../../../research/2026-11-01-smooth-clip-variants.md).

Rebuild (in `examples/character-parts-lab/`; `node tools/test_motion_tune.js` checks that every edit list still gives its variant):

```sh
T=../../docs/specs/ui-mocks/actions/tuning-examples
node tools/motion.js apply $T/sit_down_knee_a.edits.json --out $T/sit_down_knee_a.json
node tools/motion.js compare sit_down $T/sit_down_knee_a.json $T/sit_down_knee_b.json \
     --labels 原来,A（慢一点，先扶膝）,B（更慢，扶膝停一下） --name sit_down_knee --out $T --paths false
```

The GIFs play each clip in the app's watercolor picture (the Home picture's shape, 5° slope), as the actions review does: the figure
walks in, stops, acts (a sit plays its chain: sit, rest, stand up) and walks on. Rendered in Linux Chromium; colours can differ
slightly from Safari.
