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
