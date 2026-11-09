# Shoe specks: paint torn off the shoes at push-off

4 November 2026. Branch `claude/shoe-specks` (base `claude/figure-alive` at `07908678`). The widget bake lane found 7–15 shoe
pixels per walk loop that are not joined to the shoe, around each push-off, in every walk bank
([widget bake](2026-11-04-widget-bake.md), section 4); Home's walk shows them too. This note gives the cause, the fix in the strips
(Release's `Canvas` path) and the numbers. Labels: **measured** (on this Linux machine, from files), **derived**.

## 给 Roger 的中文摘要

- 小人走路蹬地时，鞋子旁边会多出几颗散落的像素点（每步 7–15 颗）。原因是：鞋在脚掌处弯折，蹬地时脚背会"折叠"，而画法是把鞋切成小方块各自贴图，每块都往外多画一点来盖住接缝；在折叠处多画的那一点被拉到了鞋外面，就成了散点。
- 修法：只在鞋子真正折叠的那些帧，把鞋切得更细（4 像素一块），并且不再往外多画；其它部位、其它帧一点都没变。
- 结果：4 种坡度 × 3 种身体 × 30 帧和 240 帧，修之前一共 2613 颗散点，修之后 0 颗；没有出现破洞；条带数量只多约 1.5%，耗时看不出差别。组件烘焙重跑也是 0 颗。
- GPU（Metal）那条画法本来就没有这个问题。

## 1. Cause

![Before: the strips, their slices, the mesh](../specs/ui-mocks/actions/specks/crease-before.png)

*The far shoe at push-off (Home's walk at 240 Hz, @3x, magnified). Left: the strips as drawn, the stray pixels in red. Middle:
the strips' slices; the magenta ones are squeezed under 0.3 of their area. Right: the same frame drawn from the GPU mesh (the
lab's deformation): no specks.*

- **The fold** (derived from the skin). A shoe blends its foot and toe bones linearly over about 22 PSD px at the ball
  (`ramp(d, -0.04, 0.05)` in the lab's `shoeMesh`, `FigureSkin.binding` in Swift). At push-off the toe turns up to 60° against
  the foot, so across that band the deformation turns by about h/22 per px, h being the height above the ball (up to about
  50 px on the instep). Above about 21 px the instep folds over itself; the tiles there keep a few percent of their area, or
  mirror it. The lab's triangles fold the same way, but a triangle never paints past its own corners.
- **The strips reach past their tiles** (measured). Each strip's slice reaches its margin past its tile (2–3 PSD px) plus the
  seam overlap `FigureDrawing.seamOverlap` (0.5 pt), which `FigurePlacement.reach` turns into part space as 0.5 pt divided by
  the map's √|areaScale|. On a strip squeezed to 2 % of its area that is 7 times the usual, about 40 PSD px. Across the fold
  that reach is mapped with the tile's own affine map, not with the deformation, and lands up to about 10 device px off the
  shoe: the diagonal lines of single pixels along the crease and the short column under the toe.
- **What carries how much** (measured, all 36 cases below, 2,613 stray px in all): bounding the overlap so that it never
  reaches more than 0.5 pt on screen leaves 444; no overlap at all leaves 139; no overlap and no margin leaves 54 (an 8-px
  tile's own map misplaces the fold's paint); 2-px tiles with neither leaves 0. Dropping the squeezed tiles instead left holes
  through the shoe. So the fix has to keep the crease's strips small and stop them reaching past themselves, only there.
- **Not** stray paint in the art, a mask edge or an attachment: the shoe images are clean, and the mesh path draws the same
  images with no speck.

## 2. Fix

In the strip cutting (FigureRig) and the strips' drawing (SceneRendering's `FigureDrawing`, and its Python mirror
`tools/watercolor-art/figure_parts.py`). The skeleton, the skin and the lab are unchanged; poses (joints) are bit for bit as before.

- **When**: a shoe *creases* in a frame when one of its strips keeps under `StripPose.creaseArea` (0.3) of its area, the share
  at which `FigureDrawing` already splits a part's layer at the fold (`PartPose.creases`, new, public).
- **Cutting** (`StripLayout`, "The shoes' crease"): the shoes' lattice steps 4 px (`creaseUnit`; the largest tile stays 128 px).
  An ordinary frame is cut exactly as before, down to 8 px. A frame where the 8-px cut creases is cut again down to 4 px with
  the same tolerance; then each tile reaches past its sides only as far as its seam needs (half its twist as the tile draws
  it, at least `creaseReach` = 1 px), a tile squeezed under 0.3 only that need, a tile the fold turns over (under
  `foldArea`) not at all, and the turned-over tiles come first in the crease's layer, so that their unpainted corners replace
  none of their neighbours' paint.
- **Drawing**: a creasing shoe is drawn without the seam overlap (`FigureDrawing.draw`, `overlap: 0`); every other part as
  before.
- **Checks**: `check_figure_seams.py` fails on a speck (a shoe pixel at least 50 % opaque not 8-connected to the rest of the
  shoe, the widget bake's own measure) and has `--specks-only`; the app probe's new `export-walk` exports walk set C for a slope
  tier, body row, rate and tolerance; `app-probe/run.sh check` runs the speck check on 24 exports (4 slope tiers × body rows 0
  and 4 × 30 fps, 240 Hz, and 30 fps with the bake's 1 px strips).

## 3. Results

![Before](../specs/ui-mocks/actions/specks/push-off-before.png)
![After](../specs/ui-mocks/actions/specks/push-off-after.png)

*The four push-off frames with the most stray pixels, per case, before and after (Home @3x, magnified 8 times; stray pixels
outlined in red). [Same frame as section 1, after](../specs/ui-mocks/actions/specks/crease-after.png).*

Stray shoe pixels (measured; alpha ≥ 128, not joined to the shoe; Home @3x; walk set C, 1.2 s from the app's pose source):

| Run (4 slope tiers × body rows 0, 2, 4) | Before: px per case (frames with specks) | After |
| --- | --- | --- |
| 30 fps, Home's 3 px strips (36 frames) | 13–28 (6–10 frames), worst frame 5–10 px | 0 |
| 240 Hz, Home's 3 px strips (288 frames) | 137–206 (45–72 frames), worst frame 8–14 px | 0 |
| 30 fps, the widget bake's 1 px strips | 12–25 | 0 |
| All 36 cases | 2,613 | 0 |

Everything else (measured):

| Check | Before | After |
| --- | --- | --- |
| Holes: a pixel opaque inside the old drawing (2 px all round) under 50 % in the new one, the 36 cases | — | 0 |
| Pixels changed (> 8/255), the 36 cases | — | shoes only, in the frames a shoe creases: 1,797 of 4,320 frames, about 39 px a changed frame; every other part's strips bit for bit the same |
| Against the GPU mesh (the lab's deformation), Home's walk at 240 Hz, 288 frames: paint the mesh has not / misses / holes / specks | 598 / 170 / 0 / 139 px | 160 / 164 / 0 / 0 px |
| Seam check (`check_figure_seams.py`): doubled outline px, walk / focus end / alive | 51 / 55 / 9, no hole | 32 / 25 / 3, no hole, no speck |
| Strips a pose, the 36 cases: mean (max) | 216.1 (425) | 219.2 (438) |
| `run.sh measure`, Home's 3 px, young 5° / level 11° / old 18°: mean (max) | 183.8 (219) / 198.5 (227) / 246.2 (281) | 186.5 (219) / 201.2 (228) / 248.8 (290) |
| A pose's time, optimized (same runs) | 0.17–0.30 ms | 0.18–0.22 ms (within the runs' noise) |
| `run.sh clips --adaptive`: strips per clip | — | the same for all 25 clips (no clip creases a shoe); the walk 183.2 → 186.2, the director tour 166.7 → 167.3 |
| `StripTests` (7 walks at 2 px): fit, seams, strips mean (max) | ≤ 3.7 px, 0.8 px to spare, 262 (389) | ≤ 3.7 px, 0.2 px to spare, 272 (406); a shoe's fold now holds up to 12 folded 4-px tiles (the bound is 16) |
| Widget bake, `tile-walk-s05-b0-3x` and `tile-walk-s18-b4c-3x` (`bake.sh --only … --no-repro`) | 9 and 11 stray px | 0 and 0; contact, slip, seam and every other check as before |
| The GPU mesh path (`FigureMesh`): specks in Home's walk at 240 Hz and in `kick_stone`, `crouch_tie_shoe`, `step_forward`, `step_back`, `sit_down` | 0 | 0 (unchanged: it never reaches past a triangle, so nothing to fix) |

The walking still (widgets, Reduce Motion) creases its far shoe at phase 0: 34 device pixels change at the crease on Home @3x
(it had no speck). Standing, resting, reading and running draw as before.

## 4. Versions and fingerprints

- **SceneRendering 3.9.0** (`SceneRendering.swift`, the version note): Release's drawing changes in the walk's creasing frames.
  No engine, storage or encoding changes (`docs/architecture.md`, sections 5–6): FigureRig is not a versioned engine and the
  skin is unchanged, so the lab's goldens (`LabGoldenTests`, `ClipGoldenTests`, `MeshGoldenTests`) stand.
- **`tools/figure-rig/fixtures/release-poses.txt`**: the six walking digests moved (still walking, moving walking, walk gentle
  body 0, walk uphill body 2, the focus end's stretch and walk, the walk changing body) because those poses' creasing shoes are
  cut and reach differently; the eight standing, resting, reading and running digests are unchanged.
- **Checks run**: `tools/linux-check/run.sh --filter "FigureRigTests|VitalsCoreTests"` (408 tests pass);
  `tools/figure-rig/app-probe/run.sh check` (all pass, with the seam and speck checks); `tools/linux-check/app-typecheck/run-all.sh`;
  the mesh probe (`counts` unchanged: 6,075 strips for fixed 8-px tiles); the widget bake for two banks.
- **For the Mac round**: SceneRenderingTests' `FigureStripTests.noHolesAcrossTheWalk` draws each strip alone (with the overlap)
  as its reference; its Python emulation on the new strips finds no hole, but only the Mac run decides.
