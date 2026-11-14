# A calm figure: media (13 November 2026)

Review media for Roger (captions in Chinese). Roger, after using the app: "这个人物得去掉有一些莫名其妙的动作，比如说走着走着突然蹲下来，就是非常不自然".
Every frame is the app's own pose source (`RigPoseSource`, run by `tools/figure-rig/app-probe` on Linux) at Home's 30 fps, drawn with
the illustrator's parts on Home's picture by `tools/watercolor-art/render_figure_home.py`. "之前" (before) is SceneRendering 3.21.0
(`c264cb0c`, the head of `claude/product-v3`); "现在" (now) is SceneRendering 3.22.0 (`claude/v3-figure-calm`). Each clip has one contact
sheet of key frames beside it. The captions under a panel say what the figure does (the posture asked for, then the clip or the legs:
"收步，停在落脚处" is the stride stopping on a planted foot, "站一会儿" is the beat before it lowers itself).

| File | What |
| --- | --- |
| `walk-to-rest-gentle-reference.mp4`, `-sheet.jpg` | walking, then the posture becomes resting; the child, the gentle slope (5°); 15 s |
| `walk-to-rest-steep-reference.mp4`, `-sheet.jpg` | the same, the child, the steep slope (18°) |
| `walk-to-rest-gentle-old.mp4`, `-sheet.jpg` | the same, the older man with his cane, the gentle slope |
| `walk-to-rest-steep-old.mp4`, `-sheet.jpg` | the same, the older man, the steep slope |
| `rest-to-walk.mp4`, `-sheet.jpg` | resting, then the posture becomes walking: it rises, stands a beat, steps off; the child, gentle |
| `standing-idle.mp4`, `-sheet.jpg` | 40 s of standing idle, before (ten gestures: a kick at a stone, a shrug, a head scratch, shading the eyes, a nod…) and now (four: a look around, a shift of the weight, a deep breath, a look up; the breath and the breeze between) |
| `come-into-sight-cold.mp4`, `-sheet.jpg` | Home opened on a resting figure (a cold launch): before it sits down in front of you, now it is already seated |
| `come-into-sight-sheet.mp4`, `-sheet.jpg` | a sheet over Home (the picture out of sight for 20 s) while the posture changes from walking to resting: before the figure sits down when the sheet closes, now it is seated already |

What the media show, in numbers (`tools/figure-rig/app-probe/run.sh report-transitions`, seconds from the posture change; the
child on the gentle slope; the other bodies and slopes are in `docs/progress.md`, "A calm figure"):

| | before | now |
|---|---|---|
| walking to resting: the stride stops on a planted foot | never (the stride was blended out in 0.5 s) | after 0.6 s |
| walking to resting: the figure stands before it lowers itself | 0.03 s | 0.83 s |
| walking to resting: lowering (`sit_ground_down`) | 3.3 s | 3.3 s (unchanged) |
| resting to walking: risen | 3.3 s | 3.3 s |
| resting to walking: stands before the first step | none | 0.87 s |
| resting to walking: the walk alone | 3.8 s | 5.3 s |
| Home opened on a resting figure: sits down | 3.3 s in front of you | already seated |

Made with (from the repository root; the exports are 2–17 MB each and stay out of the repository). The "before" checkout is
`git archive c264cb0c` with this branch's `tools/figure-rig/app-probe/main.swift` copied over its own (only that file knows the
`away:20` token of a picture out of sight and the legs' state in the captions):

```sh
docs/specs/ui-mocks/figure-natural/make.sh /path/to/before-checkout
```

The probe's other new commands: `report-transitions` (the table above, for every slope and body) and `check` (`checkCalm`), and
`tools/figure-rig/transition_jumps.py` (the frame-to-frame jumps of an `export-home` file).

## The seat on every body and slope, before the fix (14 November 2026)

`seat-resting-before.jpg` and `seat-reading-before.jpg`: the steady seat 2 s after a cold start, rows the child, the
grown-up and the older man, columns 0°, 5°, 11° and 18°, drawn by `tools/watercolor-art/render_scene_screen.py` at the
phone's scale from `app-probe export-home OUT resting:8 --slope TIER [--body ID]`. Resting is wrong for the grown-up on
5°, 11° and 18° and frayed for the older man on 11° and 18°; reading is fine. See `docs/progress.md`.

## The seat after round 3 (14 November 2026)

Same layout as the "before" sheets (rows the child, the grown-up, the older man; columns 0, 5, 11 and 18 degrees; the steady seat 2 s after
a cold start, drawn by `render_scene_screen.py` at the phone's scale): `seat-resting.jpg`, `seat-reading.jpg`.
`seat-zoom-{reference,middle,old}.png`: each body at twice the phone's scale, flat then 11 degrees (resting). `seat-film-*-down.jpg` and
`-up.jpg`: the lowering (4.8 to 8.4 s of the sit script) and the rise (53.0 to 55.8 s), 0.2 s a frame, the grown-up on flat and 11
degrees, the older man on 5 and 18 degrees. What changed (details in the commit messages): the hands rest on the knees (an arm that would
fold shut carries its target down the shin); a grown-up's long coat hangs from the hips to the ground once he is down (no balloon over the
knee, no pelvis ellipse); a seated hip follows the pelvis, not the leg; the cane is drawn behind the body once it leaves the hand; a hand
below its shoulder keeps its elbow below it in the lowering and the rise. Still wrong (plainly): the older man's cane is flung back past his
hips in the lowering and the rise (not planted in front); his knees on 11 and 18 degrees come up to his chin; the grown-up's coat has a
pointed tail behind and a thin slit at the hem in the crouch (1.0 to 1.6 s of the lowering, 2.0 to 2.2 s of the rise); the child's sleeve
stands out behind the back on 11 and 18 degrees; the older man's far arm still folds to 40 degrees in the first 0.4 s of the rise.
