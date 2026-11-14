# Sitting on the ground: resting and reading on Home

9 November 2026, branch `claude/sit-ground` (from `claude/sleepy-meitner-fcf9up` at `61eb5240`). The figure-alive notes
([2026-11-04](2026-11-04-figure-alive.md)) left resting standing (the breath) and reading drawn (the PSD's stride with the book),
because Home's picture has nothing to sit on and no clip sat on the ground. Roger's answer to making both real was "全面开干", then
"继续优化". This lane makes the hillside itself the seat: four new library clips sit the figure down on the slope under its feet,
rest, read and stand up again, on every slope tier, with her painted parts only (no new art). This note says what the app now plays,
what it costs, what was measured, and what Roger should look at. **Nothing here has run on a Mac or a phone yet.**

## What Release plays now (SceneRendering 3.10.0)

| Posture (spec 10.4) | Moving (Home, 30 fps; 15 under Low Power Mode or serious heat) | Still (widgets, Reduce Motion, critical heat) |
| --- | --- | --- |
| walking | the walk, as before | as before |
| standing (站着看路) | the breath and the trigger table's picks, as before | as before |
| **resting** (歇着) | **sits down on the ground** (`sit_ground_down`, 3.3 s: a hand down behind the hips, the hips land), **rests** with the knees up and the wrists over them (`sit_ground_idle`, a cyclic 10 s loop: the gaze drifting out and up, a lean, a hand sliding on its knee); the trigger table's long-seated cue only (the head scratch with the far hand after 25 minutes; no standing pick over a seat); leaving, **stands up** (`sit_ground_up`, 3.3 s: the near hand pushes on the ground) before the next posture blends in | **the seat** (`sit_ground_idle` at 0 s) instead of the stand |
| **reading** (坐着读书) | sits down as resting does, rests 1.5 s, then **brings the book up and reads** (`read_ground_idle`: 1.3 s lead-in, then a cyclic 12 s loop: the book held over the knees, the near hand resting under it, the head bowed and tilting, a page turned at 2.7 s and a lighter one at 11.5 s of the loop); no trigger table (the far hand holds the book); leaving, stands up | **the book up** (`read_ground_idle` at 2 s) instead of the drawn stride |
| running (戴头巾跑) | the drawn pose, as before (another lane adds the run cycle) | as before |

- **Resting ↔ reading stays seated.** A change between the two keeps the seat's stage and swaps its hold
  (`FigureActionStage.change(to:)`, `RigPoseSource`'s reseat): rest → read fades the reading in over 1.2 s while the far hand brings
  the book up; read → rest lets the far hand come back to its knee. No standing up in between.
- **The book.** SceneRendering draws the book (`FigureDrawing.Book`, 88 × 60 PSD px, the drawn reading pose's) at the far hand's
  grip while the posture is reading, as before (`WatercolorFigureStyle.holdsBook`); no renderer offset was needed: `read_ground_idle`
  turns the far hand so the book sits in front of the chest, over the knees, tilted towards the face. It appears when the posture
  becomes reading (the hand then on its knee, rising with it over 1.3 s) and goes when reading ends (the hand then still up, an
  empty hand for the 0.3 s it takes to come down to the knee).
- **Contact on a slope without a format change.** The hips are an IK target in `ground` space (0.31 units above the ground at the
  hip's own x), the feet by stance in `ground` space, the resting hands in the thighs' spaces, the book and the page turn in the
  chest's; ground space follows the slope, so the same clips sit on 0°, 5°, 11° and 18°. The clips are format versions 3 and 4 (no
  new field; the version 5 Swift player plays them).
- **Code.** FigureRig: the stage's two sit chains (`FigureActionStage.seatChain(of:)`: a seat in the clip's stage sits on the stone,
  none on the ground), no idle picks on a seated hold, `change(to:triggers:)` for a seated change-over, the exit played once when a
  posture is left. SceneRendering: `RigPoseSource` gives resting the trigger table (`tablePostures`), knows a seated plan
  (`isSeated`) and reseats between resting and reading. The postures manifest (`examples/character-parts-lab/postures.json`, synced
  to `Sources/FigureRig/Resources/`) names the clips. The lab's tools (`clip_check.js` `SEAT_CHAINS`, `motion.js`, `transitions.js`,
  `smoothness.js`, `stats.js`) play a ground-seated clip after its own chain.

## The clips

| Clip | 中文 | Length | What it does |
| --- | --- | --- | --- |
| `sit_ground_down` | 坐到地上 | 3.3 s | the back foot steps up beside the front one; the knees give, the chest over the feet; the hips go back and down behind the heels while the near hand reaches down behind them (2.47 s); the hips land (2.57 s); the feet slide forward into the knees-up seat; the near hand comes up over the thigh to its knee, the far one to its knee |
| `sit_ground_idle` | 坐在地上歇一会儿 | 10 s cyclic | the seat's rest (above): the wrists over the knees, the hands hanging in front of them; its arms keyed where its targets hold them, so a crossfade into it mixes the same arms |
| `read_ground_idle` | 坐在地上看书 | 1.3 s + 12 s cyclic | the book up from the far knee to the chest's front, the head bowed, the near hand resting under the book; page turns by the near hand |
| `sit_ground_up` | 从地上站起来 | 3.3 s | the feet draw back, the back leans forward, the far arm lets go of its knee and hangs forward, the near hand goes down beside the thigh and pushes on the ground, the hips leave the ground (1.2 s), the hand lifts off, the figure rises out of the squat and the back foot steps back to the stand |

Tuning rounds and the reasoning are in [`clips/TUNING-LOG.md`](../../examples/character-parts-lab/clips/TUNING-LOG.md) (9 November
2026) and [`clips/LIBRARY.md`](../../examples/character-parts-lab/clips/LIBRARY.md) (the beats, and why an override chain must hand
its targets over).

## What was measured

The app's own frames (`tools/figure-rig/app-probe/run.sh check`, Release's pose source at 30 fps, walk → resting → reading → walk on
each slope tier):

| Slope | Hips above the ground (seated) | Feet slip | Torso's largest step a frame | Book: over the knees, tilt |
| --- | --- | --- | --- | --- |
| flat 0° | 74.40 px (74.4 wanted) | 0.00 px | 16.8 px | 77 px, 19.3–27.4° |
| gentle 5° | 74.40 px | 0.00 px | 17.3 px | 63 px, 19.3–27.4° |
| uphill 11° | 74.40 px | 0.00 px | 17.9 px | 48 px, 19.3–27.4° |
| steep 18° | 74.40 px | 0.00 px | 18.6 px | 34 px, 19.3–27.4° |

(PSD px; the walk's own largest torso step is 12.8 px. The book's lowest corner is 161 px ahead of the hip and 128 px below the
head base on every tier: the legs turn with the ground, the body stays upright, so the steeper the slope the closer the knees come
up to the book.) The probe's other checks all pass, Release's digests (`fixtures/release-poses.txt`) changed for resting and reading
only, and the stone sit (`sit_down` → `sit_idle` → `stand_up`) still plays where a stage has a seat.

The lab's measures (`examples/character-parts-lab`):

- `clip_check`: 0 errors; 0 warnings for `sit_ground_down`, `sit_ground_idle`, `sit_ground_up`; 5 chain-seam warnings for
  `read_ground_idle` (its loop's end, the head bowed and the book arm up, against `sit_ground_up`'s first keys; the 0.3 s crossfade
  carries them and the transitions audit finds nothing there).
- `motion.js stats`: `sit_ground_up` clean; `sit_ground_down` one weight warning (the centre of mass 68 px behind the feet for about
  two frames at 2.41 s, just before the hand and the hips land: the drop onto the ground); the holds' "moving holds" warnings, as
  `idle_breathe`'s (the player's breath moves them).
- `motion.js audit` (side view): all four clean. `audit --transitions`: score 0.0 for all four (nothing clearly visible).
- `motion.js smooth --compare ../../docs/research/smoothness-baseline.json`: the four new clips and their eight boundaries add
  0 pops, one C1 break of 166 px/s (the near elbow at 2.27 s of `sit_ground_down`, as the support hand reaches the ground: a
  "burst" under the 300 px/s pop floor), no 30 fps step over 60 px (largest 47 px), worst jerk 285k px/s³; the rest of the
  library scores as on the branch before (77 better, 4 worse, the calm variants' accepted trade).
- The arms on every tier (each clip alone, the rig's channels after IK): the far upper arm goes at most 34° behind the chest
  (55° in the first version, on 18°), the near one 46° in the rest on 18° (67° first; 18° on flat ground) and 56° for a moment
  as the sit-down's hand leaves the ground behind the hips. Further back than about 45°, the sleeve's hidden top end shows over
  the coat's back in the app's strips; the first version did that on 18° (rest, reading, the stand-up), which the app's frames
  showed close up and the lab's measures did not.

What the strips still draw badly, looked at close up in the app's frames (`export-sit`, rendered at 2.4 to 5 times Home's size).
**Since the merge into `claude/run-cycle` (9 November 2026) both are fixed in the strips**: a limb whose tile turns over is cut
finer and drawn without the seam's reach (FigureRig `StripLayout`, "The limbs' folds"); the knee's spike is gone, the seat's holes
and specks fell by some 95 % and lie under the coat (before and after in the [run-cycle notes](2026-11-09-run-cycle.md),
"Folds"); `app-probe/run.sh check` now draws and counts them. As first found:

- **The deepest knee fold frays** for about 0.3 s while sitting down and standing up: a dark spike at the knee's front (knees at
  39–41° on flat ground, 31–35° on 18°; the stone sit bends them to 66°). It is the strips' known limit at a full knee fold
  ([mesh notes](2026-11-02-mesh-p1.md), "The deepest knee fold is cleaner in the mesh"); the Metal mesh path
  (`-DVFigureRenderer metal`, not on in Release) draws it clean. A shallower squat would need the feet further forward while the
  hips are off the ground, which tips the weight back (the sit-down already has one frame or two of that).
- **A few yellow specks at the coat's back** while reading (the near elbow bent under the book), the same family of fray.

## What it costs

Release's pose source on Linux x86-64 (optimized, `tools/figure-rig/app-probe/run.sh measure-alive`; young body, Steady, 5°; each
posture after a second of walking, the sit-down included):

| | strips a pose (mean, max) | a frame (mean, max) | CPU a second |
| --- | --- | --- | --- |
| walking, 30 fps | 187 (225) | 0.19 ms (5.0) | 5.8 ms |
| standing, 30 fps | 133 (181) | 0.24 ms (1.7) | 7.3 ms |
| **resting, 30 fps** | **394 (426)** | **0.61 ms (2.0)** | **18.2 ms** |
| **reading, 30 fps** | **444 (487)** | **0.61 ms (1.7)** | **18.3 ms** |
| resting, 15 fps (Low Power Mode, serious heat) | 393 (426) | 0.87 ms (1.8) | 13.0 ms |
| reading, 15 fps | 444 (487) | 0.90 ms (1.9) | 13.6 ms |

With the limbs' folds cut finer (`claude/run-cycle`, the same measure, three runs): resting 397 (434) strips, 0.88–1.13 ms a
frame, reading 449 (518), 0.99–1.19 ms at 30 fps; 1.25–1.33 and 1.38–1.57 ms at 15 fps (the folding limbs are cut twice a frame).

Seated, the figure costs about two and a half times a standing one: the folded knees, hips and elbows cut every bending part into
many more strips (about 3 times the standing count). Before this branch a resting Home cost what a standing one does and a drawn
reading Home held its frame. The efficiency rules hold unchanged (15 fps under Low Power Mode or serious heat, the still at
critical heat, stills under Reduce Motion and in widgets, the clock paused in the background or out of sight). The phone's own
frame cost and battery are the device measurement's (`tools/figure-rig/measure-device.sh`); the Metal mesh path draws a part as
one mesh whatever its bend.

## Media (her painted parts only, the app's own poses)

`docs/specs/ui-mocks/actions/sit-ground/`, made with `tools/figure-rig/app-probe/run.sh export-sit OUT.json --slope gentle|steep
2-10.5 21.5-28 52.5-59.5` and `tools/watercolor-art/render_figure_alive.py` (captions in Chinese; three windows: walking → resting
(sitting down, the rest), resting → reading (the book up), reading → walking (standing up)):

- [`sit-ground-5-closeup.gif`](../specs/ui-mocks/actions/sit-ground/sit-ground-5-closeup.gif) (15 fps) and
  [`.mp4`](../specs/ui-mocks/actions/sit-ground/sit-ground-5-closeup.mp4) (30 fps), [sheet](../specs/ui-mocks/actions/sit-ground/sit-ground-5-closeup-sheet.png):
  close up, 5°.
- [`sit-ground-18-closeup.gif`](../specs/ui-mocks/actions/sit-ground/sit-ground-18-closeup.gif), [`.mp4`](../specs/ui-mocks/actions/sit-ground/sit-ground-18-closeup.mp4),
  [sheet](../specs/ui-mocks/actions/sit-ground/sit-ground-18-closeup-sheet.png): close up, 18°.
- [`sit-ground-5-home.mp4`](../specs/ui-mocks/actions/sit-ground/sit-ground-5-home.mp4),
  [`sit-ground-18-home.mp4`](../specs/ui-mocks/actions/sit-ground/sit-ground-18-home.mp4): the whole Home picture, 30 fps.

The fold fix that followed (`4cad0c17`, cutting a folding limb finer) removed the knee spike and the coat specks these
pictures were made to show. The two close-up MP4s were rendered again from that code (`--zoom --scale 3`); the GIFs and sheets
are the earlier renders.

## For Roger on the phone (中文)

- 歇着：小人会先坐到山坡上（后脚先收一步，膝盖弯下，一只手往后撑地，屁股落地），然后两手搭在膝盖上坐着，偶尔看看天、身子前后靠一下。
  要走时一只手撑地站起来，再接着走。
- 读书：同样先坐下，歇一秒半，再把书从膝盖上拿到胸前，低头看，另一只手放在书下面，隔一会儿翻一页。
- 歇着和读书之间切换时不用站起来，直接在地上换动作。
- 四种坡度（平地、缓坡、上坡、陡坡）都是坐在坡上：屁股贴着地，脚不滑。坡越陡，膝盖越高、离书越近。
- 小组件和"减少动态效果"下：歇着显示坐在地上的样子，读书显示坐着拿书的样子。
- 请看：
  1. 书是不是太小（现在用的是原画里读书姿势那本书，88 × 60 像素）；
  2. 书在开始读书时直接出现在手里、结束时直接消失，这样可不可以接受；
  3. 18° 陡坡朝上坡坐时，膝盖离书比较近，看着是否别扭；
  4. 坐下、站起来的速度（各 3.3 秒）是否自然，有没有哪一下突然跳动；
  5. 坐下和站起来蹲得最低的那一下（约 0.3 秒），膝盖前面会有一点毛刺（现在的画法在膝盖弯到最深时的老问题，Metal 新画法没有），手机大小下看不看得出来。

## Open

- The book pops in and out with the posture (it is drawn while the posture is reading, as before); a hand-over (the book laid on
  the ground, or picked up from it) would need the renderer to draw it apart from the hand.
- `read_ground_idle`'s chain-seam lint warnings stay (a loop that holds the book cannot end at the stand-up's first keys).
- The knee's fray at the deepest fold (above): the mesh renderer, or a shallower way down and up.
- Under the UI tests' pin (`-DVFigureAt 0`) resting and reading stop at the sit-down's first frame, the stand (reading with the book
  at the hanging far hand): the same in every run, but a screenshot of a resting or reading Home shows the stand.
- The seated frame's cost (above), about 18 ms of CPU a second at 30 fps on Linux: to be measured on the phone.
- Not verified off Linux: the Mac round (SceneRenderingTests, the zero-warning builds, the UI tests) and a phone (frame cost,
  battery, how the seat and the book read at Home's size).
