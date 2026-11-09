# Compose examples: one sentence → a new action

Worked examples of flow (b) and (c) of [`docs/handoffs/prompt-to-motion.md`](../../../../handoffs/prompt-to-motion.md) (the repo skill
`.claude/skills/figure-motion`), 30 October 2026, branch `claude/motion-compose`. Each sentence has its beat sheet
(`<name>.beats.json`, format `longroad-motion-beats`), the clip `node tools/motion.js make` compiled from it, and a side-by-side GIF and
contact sheet. **Not canonical**: nothing here is in `examples/character-parts-lab/clips/`, nothing plays in the app, and Roger has not
seen them yet. Judgements are in [`clips/TUNING-LOG.md`](../../../../../examples/character-parts-lab/clips/TUNING-LOG.md).

| Sentence | Sheet and clip | Beside it | Media | Rating |
| --- | --- | --- | --- | --- |
| 累了，弯腰扶膝喘两口气，再直起身继续走 | `tired_catch_breath` | the library's `hands_on_knees` | `tired_catch_breath-compare.gif`, `-compare-sheet.png` | good |
| 抬头看到一只鸟飞过，用手指着它 | `point_at_bird` (variants `_a` as written, `_b` livelier, `_c` calmer) | the three variants | `point_at_bird-compare.gif`, `-compare-sheet.png` | good; the variants differ only slightly |
| 老人慢慢坐到石头上，捶捶腿 (style `old`) | `old_sit_pound_legs` and its sit `old_sit_pound_legs_in` | the library's `sit_down` (young) | `old_sit_pound_legs-compare.gif`, `-compare-sheet.png` | fair |
| 开心地挥挥手打招呼 (style `happy`) | `happy_wave_hello` | the library's `wave` | `happy_wave_hello-compare.gif`, `-compare-sheet.png` | good, close to the library's wave |

The GIFs play each clip in the app's watercolor picture (the Home picture's shape, 5° slope): the figure walks in, stops, acts (a seated
action plays its chain: the sit, the action, the rest on the stone, standing up) and walks on. Rendered in Linux Chromium; colours can
differ slightly from Safari. Hands, eyes and the pointing finger are stand-ins until the illustrator's step 2 parts arrive.

Rebuild (in `examples/character-parts-lab/`; `node tools/test_motion_tune.js` checks that every sheet still gives its clips byte for
byte; a sheet's `reference` and `labels` set the comparison):

```sh
X=../../docs/specs/ui-mocks/actions/compose-examples
node tools/motion.js make $X/tired_catch_breath.beats.json --out $X
node tools/motion.js make $X/point_at_bird.beats.json --variants 3 --out $X
node tools/motion.js make $X/old_sit_pound_legs.beats.json --out $X
node tools/motion.js make $X/happy_wave_hello.beats.json --out $X
```
