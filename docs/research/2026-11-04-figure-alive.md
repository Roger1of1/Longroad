# The figure alive: what Release plays in each posture

4 November 2026, branch `claude/figure-alive` (from `claude/sleepy-meitner-fcf9up` at `ba651a83`). Roger installed the TestFlight
build and the figure did not move while he looked at his phone: in Release only `walking` animated (the postures manifest mapped
standing, running, reading and resting to the PSD's drawn still, and `FigurePoseSources.triggers` was nil), and walking needs the
watch to report sustained walking. To the proposal "standing and resting animate, the trigger table is turned on, and the
smooth-player review's recommendations are adopted" he answered **"全面开干"**. This note says what the app now does, what it
costs, what stays drawn and why, and what to look for on the phone. Nothing here has run on a Mac or a phone yet.

## What Release plays now (SceneRendering 3.8.0)

| Posture (spec 10.4) | Moving (Home, 30 fps; 15 under Low Power Mode or serious heat) | Still (widgets, Reduce Motion, critical heat) |
| --- | --- | --- |
| walking | the walk (set C), as before; the stretch after a focus session (the frozen version 1 clip), as before | the walk's contact pose, as before |
| **standing** (站着看路) | **the breath**: `idle_breathe` held (cyclic, 6.4 s), with the player's layered idle at 1; **the trigger table** over it: while the figure idles, after a seeded 20–40 s wait, one of a look around, a nod or a shift of weight (a pick of the breath itself just keeps breathing), then the breath again; **the library's stretch** when a focus session ends while the figure stands | **the stand** (`idle_breathe` at 0 s) instead of the drawn stride |
| **resting** (歇着) | **the breath**, as standing, quietly: no table, no picks | the stand |
| reading (坐着读书) | the drawn pose with the book, as before | as before |
| running (戴头巾跑) | the drawn pose, as before | as before |

Every posture change into or out of standing and resting blends over half a second, as 3.5.0's do: the old posture is let go
first (the breath fades out to the stand; a pick still playing is **cut**, faded over its own fade-out, so it does not keep the
walk waiting), then the two skeletons are mixed. The picks keep the feet where they stand (`look_around`, `nod`, `shift_weight`);
none starts during a change's blend or once the posture is being left, and after the app was away (no frames for more than 2 s)
the next pick waits a whole wait from the return, so the figure does not burst into an action the moment Home reappears.

The stretch: a session that ends while the figure walks is the walk's own stretch (Release's frozen version 1, unchanged); one that
ends while it stands is the table's `focusEnded` cue, which plays the library's `stretch`, now the calmer variant Roger took. The
table's other cue, the head scratch after 25 minutes seated (`longSeated`), plays only on a seated hold, so it does not play while
reading draws the PSD's pose; a drawn reading figure therefore holds its frame again with the table on (the clock draws nothing
while it reads).

How the pieces fit (code): the stage's posture program now takes the table, `FigureActionStage.Program.posture(_:triggers:)`
(FigureRig), instead of the table replacing the standing posture. `RigPoseSource` builds the standing posture's program with
`FigurePoseSources.triggers`, hands it the cues it `accepts` only while it is drawn on its own, and tells it to stay quiet while a
blend draws it (`quiet(until:)`). The postures manifest (`examples/character-parts-lab/postures.json`, bundled by `sync_clips.py`)
says `standing` and `resting` hold `idle_breathe`; `FigureActionStage.standingIdle` is the layered idle's amplitude on a standing
hold.

## The clips Roger took (item 1)

The smooth-player round's variants ([clip variants](2026-11-01-smooth-clip-variants.md)) are the canonical clips, by the
figure-motion skill's procedure (originals frozen as `docs/specs/ui-mocks/actions/tuning-examples/sources/<clip>.before-2026-11-04.json`,
edit lists repointed, LIBRARY.md and TUNING-LOG.md updated, Swift resources, lab goldens and mesh goldens regenerated):

| Clip | Took | What it changes (`motion.js smooth --compare` against the baseline) |
| --- | --- | --- |
| `wipe_sweat` | `wipe_sweat_slow_reach` | the reach's pop 816 px/s → none; worst break 628 → 98 |
| `pick_up` | `pick_up_slow_reach` (not `pick_up_eye_half`: the app's eyes have no smile) | pops 377 and 331 → none; worst break 355 → 249 |
| `kick_stone` | `kick_stone_soft_keys` | worst break at the kick 222 → 94 |
| `shrug` | `shrug_soft_keys` | worst break 112 → none |
| `sit_stretch_legs` | `sit_stretch_legs_eye_half` | two half-closed frames before the eyes close |
| `cheer` | `cheer_calm` | largest 30 fps step 244 → 93 PSD px |
| `wave` | `wave_calm`, **with `overlap: 1`** | largest step 142 → 89; the neck, head, forearm and hand follow a little later |
| `scratch_head` | `scratch_head_calm` (no overlap: its elbow flips) | largest step 152 → 90; worst break 242 → 103 |
| `stretch` (the library's) | `stretch_calm` | largest step 165 → 94 |

Options: `overlap` is new as a tune operation (`node tools/motion.js tune <clip> overlap --amount 1`); on the calm wave the
side-view audit is clean and the transition audit scores 0.0. The layered idle at 1 is on where a standing figure idles (the
standing and resting holds and their picks); seated holds and the DEBUG previews keep 0. The blink shape and `c2Weights` are
unchanged.

Checks: `motion.js audit`: 43 clips, every library clip clean (the 6 with side-view warnings are old tuning examples, as before).
`smooth --compare docs/research/smoothness-baseline.json`: 77 scores better, **4 worse**, all the same trade the variants note
reported and Roger accepted: frames stepping over 60 px go up for `cheer` (19 → 28), `stretch` (31 → 38), `wave` (18 → 24) and the
wave's fade out to the walk (8 → 9), because the fast moves now spread over more, smaller steps (the largest step drops from
142–244 to 89–94 px). No pop, break or seam is worse.

## Resting, reading and running: what stays drawn and why

- **Resting.** The spec's 歇着 sits, but the drawn pose it replaces stands (the PSD's figure mid-stride, the same as every other
  posture). Home's picture has sky, hill, sun, cloud and rain and **nothing to sit on** where the figure stands (no stone or bench
  in `Resources/watercolor-*.png`), and no library clip sits on the ground (the ground sits exist only as poses, `sit_ground_*`).
  `sit_down` → `sit_idle` → `stand_up` would therefore sit the figure on air. So resting holds the standing breath, quietly. A
  seated rest is one manifest entry once the art has a seat (`{"plays": "clips", "enter": "sit_down", "hold": "sit_idle", "exit":
  "stand_up"}`), with the seat drawn where the lab's placeholder stone is.
- **Reading.** The book is not painted into the PSD: the renderer draws it (`FigureDrawing.Book`) at a point of the far hand's
  strip, so it would follow a moving far hand, rotation included. But reading is seated by the spec, and the picture has no seat;
  standing, the stand's far arm hangs down, so the book would ride at the hip; and the library has no clip that holds a book up.
  Reading keeps the drawn pose. Next step: a seat in the art, then a `sit_idle`-based reading hold with the far hand raised and the
  eyes down (a new clip for Roger to see), with `longSeated`'s head scratch moved to the near hand or dropped while the book is held.
- **Running.** No run cycle yet; the drawn pose stays.

## What it costs

Release's pose source on Linux x86-64 (optimized, `tools/figure-rig/app-probe/run.sh measure-alive`; young body, Steady, 5°):

| | strips a pose (mean, max) | a frame (mean, max) | CPU a second |
| --- | --- | --- | --- |
| walking, 30 fps | 185 (225) | 0.24–0.29 ms (5.6) | 7–9 ms |
| standing, 30 fps (64 s: the breath, two picks) | 133 (178) | 0.33–0.41 ms (2.5) | 10–12 ms |
| resting, 30 fps | 133 (178) | 0.36 ms (2.5) | 11 ms |
| standing, 15 fps (Low Power Mode, serious heat) | 133 (173) | 0.47–0.51 ms (1.8) | 7 ms |

Before this branch a standing or resting Home held its frame (no frames at all while nothing moved); now it draws every frame,
as a walking Home does, so the figure's cost on a standing Home is about the walk's (fewer strips, a little more pose time: the
player's 240 Hz steps). The efficiency rules hold unchanged: 15 fps under Low Power Mode or serious heat, the still at critical
heat, stills under Reduce Motion and in widgets, the clock paused in the background, under a full-height sheet or scrolled out of
sight (the stage then skips the gap and re-arms its wait). A drawn reading figure still holds. The device's own frame cost and
battery are the phone measurement's (`tools/figure-rig/measure-device.sh`; a standing Home should now show drawing, not `held`).

Smoothness in the app's own frames (app probe `check`, 30 fps): through walk → stand 60 s → walk the torso never moves further
in a frame than the walk moves it (12.8–13.2 PSD px against the walk's 12.8); over 180 s of standing with five picks a joint's
largest step is 16.9 PSD px (1.6 pt) and its largest velocity jump 297 px/s, against 352 px/s for the same picks played alone
from the stand, so the hand-overs between the breath and the picks add nothing; leaving mid-pick, the walk is drawn alone within
1.5 s. The drawn seams of the standing figure: 91 poses, 9 doubled outline pixels, no holes.

## UI tests and determinism

Every UI-test launch passes `-DVFigureAt 0` (`LaunchScenario.figurePin`, unless a test passes its own): in DEBUG, alone, it stops
a posture's clips at their first frame, so a standing or resting figure shows the same frame in every run and the clock holds it
(no continuous redraw during audits). The walk walks as before. `FigureActionsTests` keeps its own `-DVFigureClip … -DVFigureAt …`.
Release compiles none of it.

## Media (her painted parts only, the app's own poses)

- [`alive/alive-home.gif`](../specs/ui-mocks/actions/alive/alive-home.gif): Home as the app draws it, 30 fps, captioned in Chinese:
  walking → standing (the blend, the breath), 16 s left out, the first pick (a nod at 23.6 s) and back to the breath, 37 s left
  out, a shift of weight cut by the change to resting, the resting breath, 2 s left out, resting → walking. Its sheet:
  [`alive-home-sheet.png`](../specs/ui-mocks/actions/alive/alive-home-sheet.png).
- [`alive/alive-closeup.gif`](../specs/ui-mocks/actions/alive/alive-closeup.gif): the same frames of the nod and of the change to
  resting, close up ([sheet](../specs/ui-mocks/actions/alive/alive-closeup-sheet.png)).
- [`alive/wave-adopted.gif`](../specs/ui-mocks/actions/alive/wave-adopted.gif): the wave before and after (calm, with overlap),
  in the lab ([sheet](../specs/ui-mocks/actions/alive/wave-adopted-sheet.png)).
- The other adopted clips' before/after: the variants' GIFs, [`smooth/clips/`](../specs/ui-mocks/actions/smooth/clips/), and their
  redrawn library GIFs, [`library/`](../specs/ui-mocks/actions/library/).

Made with `tools/figure-rig/app-probe/run.sh export-alive OUT.json 30 0-6.5 22.8-26.5 63.8-71.5 73.5-79` and
`python3 -I tools/watercolor-art/render_figure_alive.py --poses OUT.json [--zoom --scale 2 --only 22.8-26.5 63.8-71.5]`.

## For Roger on the phone (中文)

- 打开首页，小人站着时：应该在轻轻呼吸，头和身子有很小的晃动，偶尔眨眼；不再是一张不动的画。
- 站着 20–40 秒左右，会随机做一个小动作：左右张望、点一下头、或者换一下重心，做完回到呼吸。不会每次一样。
- 专注结束时如果小人站着，会伸个懒腰（新版，比以前慢一点）；如果在走，还是原来那个伸懒腰再继续走。
- 歇着时也在呼吸，但不会做小动作；画里没有可以坐的石头，所以不坐下。
- 坐着读书和跑步还是原来的画（读书要先有能坐的地方，跑步还没有动作）。
- 走 → 站、站 → 走、站 → 歇之间都是半秒的平滑过渡，不应该看到一跳。
- 小组件和"减少动态效果"下还是静止的，站着时显示新的站姿。
- 请留意：呼吸是否太明显或太不明显；小动作的频率（现在 20–40 秒一次）是否合适；有没有任何一下突然跳动或脚滑。

## Open

- A seat in the art (a stone or bench where the figure stands), then a seated rest and a seated reading hold with the book; the
  head scratch while reading would then need the near hand or the book put down.
- A run cycle for running.
- The key-pose sketch request in the illustrator doc names `scratch_head` at 1.0 s; in the calm scratch the same moment is about
  1.1 s (the rise is 0.1 s longer). The keypose tests and presets trace the frozen copy.
- Not verified off Linux: the Mac round (SceneRenderingTests, the zero-warning builds, the UI tests with the pin) and a phone
  (frame cost, battery, how the breath and the picks read at Home's size).
