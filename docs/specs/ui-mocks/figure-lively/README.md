# Home's figure lively and never stuck: media (10 November 2026)

Review media for Roger (captions in Chinese). Every frame is the app's own pose source (`RigPoseSource`, run by
`tools/figure-rig/app-probe` on Linux) at Home's 30 fps, drawn with the illustrator's parts on Home's picture by
`tools/watercolor-art/render_figure_home.py`. "之前" (before) is TestFlight 1594.2 (SceneRendering 3.11.0, made from `e02e92d8`);
"现在" (now) is SceneRendering 3.12.0: the deeper breath and the breeze between picks, the new tables, the stage seeded by the
second it starts. Context: the figure-animation handoff, "Home's figure lively and never stuck".

| File | What |
| --- | --- |
| `standing-before-after.mp4`, `-sheet.png` | Home opened on a standing figure (reading plays the same), light appearance, gentle slope, Home's size; 60 s |
| `resting-before-after.mp4`, `-sheet.png` | Home opened on a resting figure, the same picture; 30 s |
| `closeup-dark-before-after.mp4`, `-sheet.png` | Close-up of the standing figure on the dark art (the picture Home draws at night since D-UI-17), the first 20 s |

Made with (from the repository root; the exports are 8–17 MB each, kept out of the repository). The "before" exports were made
on `e02e92d8` before the change, the "after" ones after it:

```sh
P="tools/figure-rig/app-probe/run.sh"
$P export-home /tmp/before-standing.json standing:60     # on e02e92d8
$P export-home /tmp/before-resting.json resting:30       # on e02e92d8
$P export-home /tmp/after-standing.json standing:60
$P export-home /tmp/after-resting.json resting:30
R="python3 -I tools/watercolor-art/render_figure_home.py"
$R --poses /tmp/before-standing.json /tmp/after-standing.json --labels 之前,现在 \
    --out standing-before-after.mp4 --sheet standing-before-after-sheet.png --sheet-every 4
$R --poses /tmp/before-resting.json /tmp/after-resting.json --labels 之前,现在 \
    --out resting-before-after.mp4 --sheet resting-before-after-sheet.png --sheet-every 3
$R --poses /tmp/before-standing.json /tmp/after-standing.json --labels 之前,现在 --dark --zoom --scale 2.4 --seconds 0-20 \
    --out closeup-dark-before-after.mp4 --sheet closeup-dark-before-after-sheet.png --sheet-every 2
```

The picks in these exports (Home opened at the probe's fixed second; another second gives another order): before, standing
`look_around` at 4.0 s, `nod` at 19.3 s, `look_around` at 35.3 s, `deep_breath` at 51.5 s, and resting `deep_breath` at 5.0 s,
`yawn` at 24.3 s; now, standing `look_around` at 2.1 s, `look_up_sky` at 13.0 s, `shrug` at 23.4 s, `shift_weight` at 32.9 s,
`look_up_sky` at 44.7 s, `nod` at 54.1 s, and resting `deep_breath` at 3.6 s, `look_up_sky` at 19.2 s. Between them, now, the
breath lifts the shoulders about 1.5 pt each breath and the breeze leans and waves the scarf's tail.
