# The figure visibly alive: media (9 November 2026)

Review media for Roger (open `index.html`, captions in Chinese). Every frame is the app's own pose source (`RigPoseSource`, run by
`tools/figure-rig/app-probe` on Linux) at Home's 30 fps, drawn with the illustrator's parts on Home's picture by
`tools/watercolor-art/render_figure_home.py`. "Before" is what Release played from 4 to 9 November 2026 (TestFlight 1567.2:
SceneRendering 3.9.0's manifest and trigger table, `export-home --before`); "after" is SceneRendering 3.10.0. Context: the
figure-animation handoff, "The figure visibly alive".

| File | What |
| --- | --- |
| `sketch-reading-before-after.mp4`, `-sheet.png` | The gray sketch figure, as Home draws it with no data yet (the sketch states), in the picture of Roger's screenshot of 9 November, 8:58: dark appearance, flat ground, u = 0, reading; 45 s. His figure was gray because his body age was calibrating, which another lane draws in colour |
| `standing-before-after.mp4`, `-sheet.png` | Home opened on a standing figure, light appearance, gentle slope; 45 s |
| `closeup-standing-resting.mp4`, `-sheet.png` | Close-up: standing (reading plays the same) and resting, after; 45 s |
| `resting-dark.mp4` | Resting in the dark appearance (evening), after; 45 s |
| `running-before-after.mp4` | Running: the drawn stride before, the walk after; 12 s |

Made with (from the repository root; the exports are about 12 MB each, kept out of the repository):

```sh
P="tools/figure-rig/app-probe/run.sh"
$P export-home /tmp/standing-before.json standing:45 --before
$P export-home /tmp/standing-after.json standing:45
$P export-home /tmp/roger-before.json reading:45 --slope flat --before
$P export-home /tmp/roger-after.json reading:45 --slope flat
$P export-home /tmp/resting-after.json resting:45
$P export-home /tmp/running-before.json running:12 --before
$P export-home /tmp/running-after.json running:12
R="python3 -I tools/watercolor-art/render_figure_home.py"
$R --poses /tmp/roger-before.json /tmp/roger-after.json --labels 之前,现在 --dark --slope 0 --u 0 --projected none --sketch \
    --out sketch-reading-before-after.mp4 --sheet sketch-reading-before-after-sheet.png --sheet-every 3
$R --poses /tmp/standing-before.json /tmp/standing-after.json --labels 之前,现在 \
    --out standing-before-after.mp4 --sheet standing-before-after-sheet.png --sheet-every 3
$R --poses /tmp/standing-after.json /tmp/resting-after.json --labels 站着/读书,歇着 --zoom --scale 2.4 \
    --out closeup-standing-resting.mp4 --sheet closeup-standing-resting-sheet.png --sheet-every 3
$R --poses /tmp/resting-after.json --labels 现在 --dark --out resting-dark.mp4
$R --poses /tmp/running-before.json /tmp/running-after.json --labels 之前,现在 --out running-before-after.mp4
```

The picks with the fixed seed (a cold launch shows the same sequence; a return from the background continues it): standing and
reading `look_around` at 4.0 s, `nod` at 19.3 s, `look_around` at 35.3 s; resting `deep_breath` at 5.0 s, `yawn` at 24.3 s.
