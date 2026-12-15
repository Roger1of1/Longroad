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
child on the gentle slope; the other bodies and slopes are in `docs/history/progress-2026-11-06-to-2026-11-20.md`, "A calm figure"):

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

## Sitting down and rising, old against new (14 November 2026, `claude/v3-figure-motion`)

Roger, 14 November, after the figure sat down and rested: "这个姿势还是穿透模型了 … 现在这些动作还远远不够，过于僵硬，你要当作自己的动画一样去做",
and "目前这个还是像木偶一样". `sit_ground_down` and `sit_ground_up` are new choreography (sheets in
`examples/character-parts-lab/clips/choreo/`, compiled by `tools/choreo.js`; the old clips are frozen beside the lab's tuning
examples as `sit_ground_*.before-2026-11-14.json`). Each file is the app's own pose source (`app-probe export-home
walking:3,resting:12,walking:8`, Home's 30 fps) drawn on Home's picture; "之前" is SceneRendering 3.22.0 as it was at `e6140d3d`
(the head of `claude/product-v3`), "现在" this branch. Both columns run on the same clock, so the figure stops at the same second
in both; the sheets have one row of 0.2 s frames for each (old above, new below).

| File | What |
| --- | --- |
| `sit-motion-child-gentle-down.mp4`, `-down-sheet.jpg` | the child on the gentle slope: the stop, the beat, the lowering, the landing and the settle (3.4 to 9 s) |
| `sit-motion-child-gentle-up.mp4`, `-up-sheet.jpg` | the same figure rising and walking on (14.9 to 19.6 s) |
| `sit-motion-middle-uphill-down.mp4`, `-up.mp4`, sheets | the grown-up (long coat) on the uphill slope (11°) |
| `sit-motion-old-steep-down.mp4`, `-up.mp4`, sheets | the older man with his cane on the steep slope (18°) |

Timeline, the child on the gentle slope (`app-probe/run.sh report-transitions`, seconds from the posture change): the stride stops on
a planted foot at 0.6 s; before, the figure then stood 0.83 s without moving and lowered itself over 3.3 s (the hips on the ground
2.6 s into the clip, 4.6 s on this script); now the clip starts at once (3.83 s on this script), the hips land 2.6 s into it and it
ends in the seat 3.8 s in (seated 4.4 s after the change, from 4.7 s before). The rise is 2.6 s until the stand takes over (3.3 s
before) and the first step follows 0.33 s later (0.87 s before): the walk's rig is under way 4.0 s after the posture changes (5.3 s
before). The other bodies and slopes are in `docs/history/progress-2026-11-06-to-2026-11-20.md`, "A calm figure".

What is different, beat by beat, in the child's lowering (`sit_ground_down`; clip seconds): 0 to 0.5 the weight arrives (the hips
dip and recover, the near arm swings on a few frames after them, the far arm later still); 0.3 to 0.95 the head and the eyes go
down to the ground beside the feet (the anticipation) while a breath out drops the shoulders and the back foot steps up; 1.15 to
2.0 the knees give and the hips go back and down together, the chest leaning 33 degrees over the vertical at most with the spine
curved (the pelvis first, the chest 0.1 s behind it, the neck and the head after; the old lean was 46 degrees, one plank), the head
held up so the face reads, the far hand to the far knee while the near arm swings back and down early; 2.0 to 2.6 the near hand
lands on the ground and takes weight while the hips sink onto it; 2.6 the hips land with a give (the chest folds a few degrees and
comes back), 2.85 the head nods, the feet slide out; 3.0 to 3.7 the back leans to its resting line, the near hand goes to its knee,
the far hand 0.3 s later, one deeper breath with the eyes half closing. The rise (`sit_ground_up`): look ahead, the feet come in, the
near hand goes down and takes the weight 0.5 s before the hips leave it, the hips rise first, the chest follows 0.1 s later and the
head last (the lean is 32 degrees, the old rise leaned 45), the hand lifts as the legs straighten, a balance, the first step.

What the scarf does (`lab/rig.js` `SCARF.fall*`, `ScarfModel.fallingHalfLife`): with the chest 30 degrees over the vertical the
back's line is the chest's axis, and the springs' slow half-life (0.24 s, the tip 0.38 s) kept all three segments straight along it
for half a second after the chest straightened, a board. A segment that hangs more than 12 degrees further out than where it is
going now falls faster (its half-life up to 0.5 shorter), as a tail does once nothing holds it. Only the action player asks for it:
the walk and the run are bit for bit as they were (`test_player.js`).

Made with (from the repository root, `/usr/bin/python3` first on the PATH; the exports stay out of the repository): the old
exports from `git archive e6140d3d` with its own `app-probe/run.sh export-home OUT walking:3,resting:12,walking:8 --slope SLOPE
[--body old|middle]`, the new ones the same from this checkout, then `python3 -I tools/figure-rig/film.py --poses OLD=之前 --poses
NEW=现在 --body BODY --from 3.4 --to 9 --step 0.2 --crop 0.16,0.40,0.66,0.78 --scale 0.6 --out X-sheet.jpg --mp4 X.mp4` (and `--from 14.9
--to 19.6` for the rise).

## The reading seat and the picks (14 November 2026, round 2)

- **The book** (`WatercolorFigure.drawBook`, `WatercolorArt.book*`; the Python mirror `tools/watercolor-art/render_figure_action.py`
  `BOOK`, `book_quad`, `book_turn`, equal): a reader's book in side view, not a 6 px white tick. The back of the near cover as a quadrilateral
  150 x 110 PSD px on the child (times the body's height over the reference's), its lower edge turned to 30 degrees on the page (the top
  towards the eyes, whichever way the far hand is turned), the page block a light sliver 11 px wide along its upper and far edges, ochre
  boards, a pencil line at 0.8 opacity and 2.4 PSD px (0.45 pt at least), gripped at the far hand's own centre (shares of its drawn box, the hand is
  another size on another body).
- **Reading** (`read_ground_idle`): the hands closer to the chest and lower, the gaze a look-at on the book: the child's head is bowed to it
  with the face readable, the grown-up's eyes are on the pages, the older man's face is clear of the collar. The older man's book is still mostly
  behind his hands (he clasps it at his chest): left for his seat once lane 1's cane and near hand are merged.
- **The picks** (`tools/picks_phase2.js`): `read_glance_up` (a blink, the eyes first, the chest behind the head, the return head first),
  `seat_deep_breath` (the chest's rise doubled, the shoulders with it), `look_around` (the chest follows the head 0.12 s later and less, the
  pelvis counter-moves, the first 1.4 s drawn in to 0.9) and `shift_weight` (the hip's swing 1.8x and its drop 3x, the chest against it). The
  child's `look_around` and `shift_weight` against the old ones are in the lead's hands as filmstrips (`pick-eval.py` in the lane's scratch;
  not committed).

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

The book is drawn right after the torso, or after the cane part when the pose carries one (`FigureDrawing.draw`'s `bookIndex`, the Python
mirror's `draw_figure`): the older man's stick leans on his shoulder, so the book reads in front of it. Both book changes were type-checked
against the stubs (`tools/linux-check/app-typecheck/build-ui.sh`: SceneRendering with full bodies and SceneRenderingTests, 0 errors, 0 warnings).
