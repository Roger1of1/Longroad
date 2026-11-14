# The joint lines: where the figure's parts join

9 November 2026, branch `claude/joint-lines` (from `claude/run-cycle` at `2e6a9919`). Roger watched the one-take close-up of the
figure (`docs/specs/ui-mocks/actions/tour/tour-closeup.mp4`) and said: "可以减弱手脚关节连接的线使其更加真实" (weaken the lines where
the hands, feet and limb joints connect, so it looks more real). This note says which lines those are, how they are softened from
the illustrator's own pixels, what is kept, the numbers before and after, and what Release draws differently (SceneRendering
3.11.0). Everything ran on Linux; nothing has run on a Mac or a phone yet.

## 给 Roger 的中文摘要

- 那些线是什么：小人是画师画的 20 块，每块四周都有她的铅笔轮廓。关节处一块压在另一块上，上面那块的"末端轮廓"就横在腿上、胳膊上。
  不动时像衣服的褶，一动起来就像剪纸拼的木偶缝。最明显的是：膝盖（大腿末端压在小腿上）、手肘（前臂末端压在上臂上）、肩膀（上臂顶端压在毛衣上）。
- 怎么改的：只改颜色，不改形状。把这几段轮廓"溶"回她自己旁边的水彩颜色里（取旁边一点点的颜料，纹理还在，不是平涂），并且只在
  "动起来时这段线真的压在另一段肢体上"的地方改，沿着线慢慢过渡，没有断头。被盖住的那一端（袖子里的手腕、鞋里的袜子、毛衣下的大腿根）也一起减弱，弯的时候露出来也不会出现一道缝。
- 保留的：外轮廓全部保留；衣服本来的边全部保留：袖口、鞋口、裤脚、毛衣下摆。
- 数字（App 里的大小，86 个动作画面，跟调参用的画面不重合）：近侧膝盖的线暗度 −67%，远侧膝盖 −49%，近侧手肘 −78%，远侧手肘 −41%；袖口、鞋口、毛衣下摆基本不变（±几个百分点）。
- 远侧膝盖剩下的主要是"深色大腿压在浅色小腿上"的明暗交界，不是线；肩膀只减了 14%，因为那里大部分是手臂压在身体前面的真实外轮廓，按原则保留。
- 动作、姿势一点没变（姿势指纹逐位相同），只是图片颜色变了。看图：`docs/specs/ui-mocks/actions/joint-lines/`（每个关节的前后对比，和整段一镜到底的特写视频）。

## Which lines read as seams

The figure is her first PSD's 20 parts. Each has her pencil outline all round, two or three PSD pixels of ink at the edge of the
paint. The rig draws them in its own order (`FigureSkin.drawOrder`, lab/rig.js `PARTS`), which at the far elbow differs from the
PSD's: the far upper arm lies over the far forearm. At each joint one part lies on top:

| Joint | On top | Its end's outline | Covered | Its end's outline | Kept as hers |
| --- | --- | --- | --- | --- | --- |
| Knee (near, far) | thigh | **a rounded line across the trousers: the seam** | shin | under the thigh; peeks out at deep bends | the knees' silhouettes |
| Elbow (near) | forearm | **a rounded line across the sleeve: the seam** | upper arm | under the forearm | the forearm's side over a bent arm |
| Elbow (far) | upper arm | none: she drew no outline on that end | forearm | under the upper arm | the arm's sides |
| Shoulder (near) | upper arm | **its top end's arc over the sweater** | sweater | under the arm | the arm's sides over the body (a real edge: the arm is in front) |
| Shoulder (far) | sweater | the sweater's front edge (a real edge) | upper arm | under the sweater | the sweater's edge |
| Wrist | the sleeve's cuff | the cuff: clothing | hand | its wrist end, peeking out when the wrist bends | the cuff |
| Ankle | shoe | the shoe's top: clothing | shin (sock) | the sock's end inside the shoe | the shoe's top, the trousers' hem painted across the shin |
| Hip | sweater | its hem: clothing | thighs | their tops under the sweater | the hem |

`docs/specs/ui-mocks/actions/joint-lines/diagnosis.jpg` marks the softened segments in red on the drawn figure and labels the
kept clothing edges. A second line was found on the way: `build_figure_parts.py`'s Lanczos resampling clipped the ringing past
full alpha channel by channel, so the one-pixel ring just inside every edge came out up to 22/255 brighter than the paint. Her dark
outline hid it everywhere; once the outline at a joint is faded it shows as a light line, so the resampling now keeps the colour
the filter gives before clipping on those pixels (every other pixel is Pillow's as before).

## How it is softened

`examples/character-parts-lab/tools/joint_lines.py` (NumPy and Pillow, deterministic, no model and no new painting: D-UI-2). Her
parts are kept exactly as cut in `art/original/`; the script writes `art/<part>.png`, which every downstream tool reads, so the
lab and the app draw the same pixels: the stand-ins (`make_standins.py`, the derived hands and joint fills), the app's part images
and attachments (`build_figure_parts.py`: Home's strips, the Metal meshes, stills, previews, the widget bake), the lab's pages.
For each of the 16 joint ends (`ENDS`; the 10 parts that have one):

1. **Her outline.** Within 4 px of the part's edge, a pixel's ink is how much darker it is than her paint just inside (none up to
   8 % darker, all of it from 38 %), so the wash's own grain is left alone.
2. **The paint just inside.** Each rim pixel takes her paint mirrored inward across the rim, along the edge's normal, so the fill
   carries the wash's texture along the edge rather than a flat colour.
3. **Where it is a joint line, measured on the moving figure.** The rig's skinning carries a joint end only partly with the part
   it joins, so the overlap she drew is not the one the moving figure keeps (the far thigh's end lies across the far shin in the
   walk, mostly past it in the drawn pose). Each pixel of the end is carried into 22 of Release's poses (`art/joint-poses.json`:
   the drawn pose, the walk, standing, the run, sitting and reading on the ground, the stretch; the app probe's own strips) by its
   part's strip, and looked up in the joined part as that pose lays it out: deep inside its paint counts, within a pixel or two of
   its edge does not. The share of poses decides: from 10 % of the poses the fade comes in, from 50 % all of it. So a line that
   is a seam in most poses goes, a line that is mostly silhouette stays.
4. **Only the end.** From 1.4 of the limb's half-widths short of the end's tip, ramping in over 0.5, so a line she painted across
   the limb elsewhere (the trousers' hems) is never touched.
5. **How much.** An end on top of the part it joins moves 85 % of the way to the paint; a covered end, all the way. The weight
   falls off smoothly along the outline toward the silhouette, so no step remains.

Only colours change: the alpha of every pixel is kept exactly, so the rig's paint masks (`gen_art.py --check` unchanged), every
strip, mesh and pose, the release-pose digests and the seam check's numbers stay as they were.

Tried and left: a symmetric ±30° swing of the joined part about the pivot instead of the real poses (it dilutes the drawn overlap
and still misses the far knee: knee −74 %, elbow −65 % against −80 % and −81 %); a 4-px alpha feather at the softened edges (it
removes the last light hint of an edge under ringing filters, but the derived hand stand-ins and joint fills sample that alpha,
which moves rig v2's paint masks: left for the illustrator's step 2 parts).

## Numbers

`tools/watercolor-art/measure_joint_lines.py` draws each pose as `WatercolorFigure` does at Home's size (@3x) and measures the line
along each seam: the band within 2 px of the upper part's edge where it lies over the lower part's paint, inside the figure,
within the joint's disc; a pixel's line darkness is its black top-hat (how far it lies below the picture closed by a 5-px square:
a line up to 3 px wide counts, a step from one paint to another does not), less an allowance for the grain. Mean per pose.

On 86 poses of the one-take tour (walking, standing with a nod, sitting down, resting, reading, standing up, running, walking;
none of them among the 22 the fade was measured on):

| Seam | | Darkness before → after | Line pixels before → after |
| --- | --- | --- | --- |
| Knee (near) | softened | 1.67 → 0.55 (−67 %) | 22.4 → 7.2 (−68 %) |
| Knee (far) | softened | 0.78 → 0.40 (−49 %) | 9.4 → 5.1 (−46 %) |
| Elbow (near) | softened | 4.40 → 0.97 (−78 %) | 34.6 → 16.0 (−54 %) |
| Elbow (far) | softened | 0.81 → 0.48 (−41 %) | 8.2 → 5.6 (−31 %) |
| Shoulder (near) | softened | 6.56 → 5.67 (−14 %) | 62.1 → 58.0 (−7 %) |
| Wrist (near): cuff | kept | 0.63 → 0.66 (+5 %) | 8.5 → 8.2 |
| Wrist (far): cuff | kept | 0.57 → 0.54 (−6 %) | 6.1 → 5.1 |
| Ankle (near): shoe top | kept | 0.26 → 0.23 | 2.2 → 1.4 |
| Ankle (far): shoe top | kept | 0.89 → 0.93 (+4 %) | 5.4 → 5.9 |
| Hip: sweater hem | kept | 2.14 → 2.06 (−3 %) | 20.6 → 20.2 |
| Shoulder (far): sweater | kept | 0.03 → 0.02 | 0.2 → 0.2 |

On 45 poses of the walk, run, ground seat and stretch (which overlap the 22): knee near −80 %, far −51 %; elbow near −81 %, far
−24 %; shoulder −14 %; the kept edges within ±15 % (the few-pixel ankle counts move most). What is left: at the far knee, mostly the
tonal step from the dark far thigh to the lighter shin; at the far elbow, the upper arm's sides over the bent forearm; at the near
shoulder, the arm's sides over the body, kept on purpose (only the top end's arc near the collar is a joint line).

Per end, on the art (`joint_lines.py measure`; the share of her outline ink in the end's zone that is removed, the zone including
the silhouette parts that stay): thighs at the knees 61 % (near) and 82 % (far), the near forearm at the elbow 65 %, the near
upper arm at the shoulder 68 %; the covered ends 88–93 %. The far upper arm's elbow end and the far thigh's top have almost no
outline of hers.

The images: alpha unchanged in all 29; colours moved on 40–600 pixels a part (at 10 % alpha and above), most by more than 8/255
at the softened ends; the resampling's edge ring moved every part's outermost ring by up to 22/255 (face, hair, scarf, torso,
shoes: nothing else on those).

## Checks (Linux)

- `joint_lines.py --check`, `make_standins.py --check`, `build_figure_parts.py --check`, `gen_art.py --check` (the paint masks
  unchanged), `sync_clips.py --check`, `intake.py --check` (now runs the first two as well, in the order the art is made); the
  Linux check (`tools/linux-check/run.sh`) runs `joint_lines.py --check` before `build_figure_parts.py --check`.
- `tools/figure-rig/app-probe/run.sh check`: all passed; "release poses: 14 cases as before"; the seam check's holes, specks and
  doubled outline pixels the same as with the old images (they read alpha only: 32 doubled px over the walk's 70 poses, 128 over
  the run's 21, before and after).
- FigureRig and VitalsCore (`run.sh --filter`): 437 passed; `ci-tests.sh --small-stack`: 436 passed; `app-typecheck/run-all.sh`:
  status 0.
- The lab: `test_player` 47, `test_motion_tune` 22, `clip_check` clean, `test_pose_maker --editor` 12, `test_characters` 8,
  `test_smoothness` 11, `test_keypose_fit` 8, `test_run` 5, `pose.js check` 133 poses, none failing.

## Pipeline

```sh
/usr/bin/python3 examples/character-parts-lab/tools/joint_lines.py         # art/original -> art/ (--check, measure, weights, poses)
/usr/bin/python3 examples/character-parts-lab/tools/make_standins.py       # the stand-ins from art/
/usr/bin/python3 -I tools/watercolor-art/build_figure_parts.py             # the app's images from art/ and the stand-ins
python3 -I tools/watercolor-art/measure_joint_lines.py --poses P.json --before OLD_RESOURCES_COPY
```

`joint_lines.py`'s docstring has the app-probe commands that make `art/joint-poses.json`. The poses only say where the parts lie:
new clips or a retuned rig leave the softened art valid; rewrite the poses when the parts or their skinning change much. Re-cutting
the first PSD (`extract_psd.py --v1`) now writes to `art/original/`. The app probe's `export-alive` takes `--script tour` for the
one-take close-up (walking 4 s, standing 30, resting 22, reading 24, running 9, walking 6).

## What Release draws (SceneRendering 3.11.0)

The part images change in colour only (the note in `SceneRendering.swift`). Home's `Canvas` path, the Metal path, the stills
(widgets, Reduce Motion, heat) and the widget bake draw the same new images; poses, strips and frame rates are unchanged.

## Open

- The installed widget banks in `examples/widget-animation-mvp/Banks` were baked before this change; `tools/widget-bake/bake.sh
  --install` picks up the new images.
- On a phone: whether Core Graphics' high-quality interpolation leaves a faint light hint where the outline was (the Python
  renderers' bicubic does, very slightly, at strong zoom). If it shows, the 4-px alpha feather above is the next step, with the
  rig v2 stand-ins' masks and the lab goldens regenerated.
- The test bodies in `examples/character-parts-lab/characters/test_*` were made from her original parts and are not rebuilt.
- When the illustrator paints the step 2 parts (`docs/ui-artist/parts-v2-spec.md`), she can leave the joint ends without an
  outline; this step then has nothing to do for them.

## Media

`docs/specs/ui-mocks/actions/joint-lines/`: `diagnosis.jpg` (the softened segments in red, the kept edges labelled);
`knee.jpg`, `elbow.jpg`, `shoulder.jpg`, `wrist.jpg`, `ankle.jpg`, `hip.jpg` (before and after at Home's size, enlarged 5 times,
in four or three poses each); `tour-closeup.mp4` (the one-take close-up after, 1 MB: `run.sh export-alive tour.json 30 0-12
21-31 34-45 55-62 78-95 --script tour`, then `render_figure_alive.py --poses tour.json --zoom --scale 3 --mp4`, re-encoded at CRF
24; the earlier take, before, is `../tour/tour-closeup.mp4`); `tour-compare.mp4` (before and after side by side: walking into
standing, then running into walking, 20 s); `weights.jpg` (where on each part the fade may apply, before the ink decides).
