# The widget bake: the production figure as timer-font banks

4 November 2026. Branch `claude/widget-bake` (base `claude/sleepy-meitner-fcf9up` at `ba651a83`). Step 2 of the
[widget animation plan](../plans/2026-11-02-widget-animation-plan.md), which Roger approved with the rest ("全面开干", 4 November):
a Linux pipeline that bakes the production rig's figure, drawn with her painted parts, into the timer-font banks a Home Screen
widget can cycle at about 30 fps, so that after the phone test (gate 0) the widget work is only integration. Basis: the
[2 November research](2026-11-02-widget-animation-limits.md) (lane schemes, prototype bake, device test in section 6) and the
[22 October spike](2026-10-22-widget-animation-feasibility.md) (adapter sketch).

Tools, tests, banks and documents only. Nothing in `App/`, `Widget/` or `Sources/` changed. Labels: **measured** (on this Linux
machine, from files), **derived** (arithmetic from measured values), **unverified** (nobody has checked it on a device).

## 给 Roger 的中文摘要

- 现在一条命令（`tools/widget-bake/bake.sh`）就能把 app 里真正的小人（同一套骨架、她画的零件）烘成组件能播的字体动画，约 4 分钟。
- 烘了 102 套：每种坡度（4）× 每种身体（6，含拐杖档）的 1 秒走路，2 倍和 3 倍屏各一套；每种身体一段约 3 秒的挥手；还有整画版（备选方案）。
- 每套都自动检查：循环接缝、脚踩在线上不打滑、小人不出框、透明边没有白边、字体能打开、计时器每毫秒都放对了帧、内存不超 15 MB、两次烘出来一模一样。全部通过。
- 发现三件事：① 3 倍屏的挥手内存会超标，所以挥手只烘 2 倍；② 中号组件在最陡的坡、走到坡顶时，小人头会出框 2–3 点（现在的静图也会出框 1–2 点）；③ 挥手从站姿开始、回到站姿，和现在组件里的静图差得较多，正式接进组件时要加个过渡。
- 测试 app 里装了 5 套代表性的，你测手机时用 `use_bank.sh 名字` 就能换着看，不用改代码。
- 下一步（第 3 步）只剩把这些接进正式组件：开关、字体、时间线、点小人挥手。

## 1. Summary

- **One command** (measured): `tools/widget-bake/bake.sh` exports the poses from the app's own code, draws them with the
  illustrator's parts, packs them with the MVP's font tools, runs every check, bakes a second time to prove the fonts are
  byte-identical, and with `--install` puts five representative banks into the MVP and previews into
  `docs/specs/ui-mocks/widget/bake/`. About 4 minutes on 4 cores once the probe is built (its first build takes about 1.5 minutes).
- **Built (measured):** 102 banks. Plan A (transparent figure tiles, exclusive lanes): the one-second walk for 4 slope tiers × 6
  body keys at 2x and 3x (48), and the wave burst (3 s, played once, then held) for 6 body keys at 2x (6). Plan B (opaque
  whole-picture stack): the same walks on a clear sky at 340 and 255 px (48). The cane key has no painted part yet, so its 18
  banks are the oldest body's pictures and point at those fonts (`fontsOf`).
- **Sizes (measured):** a plan A walk loop is 0.74–0.76 MB of fonts at 3x and 0.39–0.40 MB at 2x; it decodes to 4.4–4.9 MiB at 3x
  (square tile, every frame) and puts 6.9–7.3 MB on screen with the systemMedium backdrop. A wave burst is 1.09–1.11 MB at 2x,
  6.5–7.2 MiB decoded. Plan B: 0.75–0.78 MB and 13.2 MiB per loop at 340 px, 0.48–0.50 MB and 7.4 MiB at 255 px.
- **Checks:** all 102 banks pass (measured). The checks found three things the plan should know: the wave cannot be 3x within
  15 MB, the oldest steep walks leave the top of a systemMedium widget near the top of the slope, and the wave's ends are not the
  standing still (section 4).
- **Adapter:** pure Swift from `SceneParameters` and the widget's environment to a bank or the still, every difference reported;
  31 tests pass on Linux against the real SceneEngine and the bake's manifest, zero warnings (measured).
- **Step 3** needs the widget view, timeline and fonts behind the switch (section 6). Nothing here was run on a device.

## 2. The command

```sh
tools/widget-bake/bake.sh             # bake and check the whole catalog (outputs in $TMPDIR/longroad-widget-bake)
tools/widget-bake/bake.sh --install   # the same, then the representative banks, the manifest and the evidence into the repo
tools/widget-bake/bake.sh --only tile-walk-s05,stack-walk-s05   # a subset while working (no --install)
tools/widget-bake/Adapter/linux-probe.sh                         # the adapter's tests against SceneEngine and the manifest
```

| Step | What it does | Where |
| --- | --- | --- |
| 1. Probe | `probe/probe.sh` builds `probe/main.swift` in a scratch package with the same sources `tools/figure-rig/app-probe` links (it reads app-probe's file list, so they stay in step) and exports one pose file per job: the walk through `RigPoseSource.parameters(for:)` (the app's mapping from `SceneParameters`) with `loopSeconds = 1`, 8 loops of warm-up, 31 frames and the next loop; the burst as `RigPoseSource` plays actions (a `FigureActionStage` running `.clip("wave")` with the bundled clips, the action seed). Slope and spirit come from one status tier (`SlopeTier(tier:)`, `SpiritMapper`), as SceneEngine couples them. Run twice; the two exports must be identical. | `probe/` |
| 2. Bake | `widget_bake.py bake`: draws each pose with `figure_parts.draw_pose` (as `WatercolorFigure` draws it, strip tolerance 1 px) at 2x and 3x of the 170 pt systemSmall reference, cuts the square tile round the box the bank sweeps, packs RGBA PNG pictures into OT-SVG fonts with `font_builder.py` (plan A), or lays the 3x figure on the systemSmall picture and packs JPEG q88 at 340 and 255 px (plan B); every check of section 4; `manifest.json`, `report.json`. 4 processes. | `widget_bake.py`, `lanes.py` |
| 3. Reproducibility | The bake again from the second export, fonts only; `compare` requires every font byte-identical. `SOURCE_DATE_EPOCH` fixes the fonts' timestamps; the Python tools are pinned (Pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0) in a scratch virtual environment so zlib, libjpeg and fontTools are the same on every machine. | `bake.sh` |
| 4. Lanes and tests | The MVP's `simulate_lanes.py` (the three schemes' arithmetic) and `tests/test_widget_bake.py` (19 tests: glyph plans, the lane simulation on synthetic fonts, and each check failing on an injected fault). | `tests/` |
| 5. Install | `--install`: the MVP editions of the banks listed in `catalog.json` (`install.banks`; the MVP's font names) into `examples/widget-animation-mvp/Banks/`, the manifest beside them, the evidence into `examples/widget-animation-mvp/Evidence/widget-bake/`, previews into `docs/specs/ui-mocks/widget/bake/`. | `widget_bake.py install` |

Timings (measured, 4 cores, the probe already built; two runs): probe export 23 s, bake and checks 129–147 s, total 209–245 s
including the second export, the reproducibility bake, the lane simulation and the tests.

**Re-running when the clips or the rig change.** The bake reads whatever the branch holds (`Sources/FigureRig`, the bundled clips,
`Sources/SceneRendering/Resources/figure-part-*.png`); the burst's clip is named in `catalog.json` (`"clip": "wave"`), so adopting a
variant under that name, or naming another clip there, is a re-run. The manifest's `inputs` records digests of the catalog, the
exported poses, the parts, the watercolor art and the tools, and the commit it was made from (`generatedFrom`): a changed pose
digest after a re-export means the installed banks are stale. Today's banks are from the clips on `ba651a83` (the `wave` adopted on
31 October, not `wave_calm`).

**What is committed.** The tools; five representative MVP banks (3.7 MB); the full catalog's manifest (all 102 banks' scene keys,
font names, bytes, decoded memory, tile placement, the positions inside each family, the continuity numbers) and the checks'
report; three contact sheets and GIFs (0.9 MB). The full catalog (about 53 MB of fonts) stays in the bake's output directory.

## 3. The catalog built and the projected full catalog

Measured on this branch's bake (`examples/widget-animation-mvp/Banks/widget-bake-manifest.json`). "Shipped" counts each set of
pictures once (the cane keys share the oldest body's fonts). "Decoded" assumes every picture of the bank stays decoded at its own
size (square tile for plan A), which is the conservative reading of an unmeasured behaviour (device test 3). "On screen" adds the
widget's backdrop as one picture at the bank's scale in its largest family (systemMedium for plan A: 1092 × 510 px at 3x).

| Banks | Count (distinct) | Fonts per bank | Shipped | Decoded per bank | On screen | Tile edge |
| --- | --- | --- | --- | --- | --- | --- |
| Plan A walk, 3x | 24 (20) | 0.74–0.76 MB | 15.1 MB | 4.44–4.86 MiB (swept box 2.61–2.89) | 6.9–7.3 MB | 197–206 px |
| Plan A walk, 2x | 24 (20) | 0.39–0.40 MB | 7.8 MB | 1.99–2.21 MiB (1.18–1.34) | 3.1–3.3 MB | 132–139 px |
| Plan A wave, 2x, 91 frames | 6 (5) | 1.09–1.11 MB | 5.5 MB | 6.52–7.20 MiB (4.47–4.65) | 7.8–8.5 MB | 137–144 px |
| Plan B walk, 340 px, clear | 24 (20) | 0.75–0.78 MB | 15.3 MB | 13.23 MiB | 13.9 MB | — |
| Plan B walk, 255 px, clear | 24 (20) | 0.48–0.50 MB | 9.7 MB | 7.44 MiB | 7.8 MB | — |

The 5° young-body walk matches the 2 November prototype (measured): 0.76 MB of tile fonts, a 203 px tile round a 113 × 203 px
sweep (the prototype's 205 and 113 × 205), the seam step 5.9 px against a median of 7.3, 0.76 MB at 340 px.

Previews (her parts only; every picture decoded back from the bank's fonts and laid on the widget's backdrop at the ground
point): the 5° young walk at 3x ([sheet](../specs/ui-mocks/widget/bake/tile-walk-s05-b0-3x-sheet.jpg),
[GIF](../specs/ui-mocks/widget/bake/tile-walk-s05-b0-3x.gif)), the 18° oldest walk with the cane key at 3x
([sheet](../specs/ui-mocks/widget/bake/tile-walk-s18-b4c-3x-sheet.jpg), [GIF](../specs/ui-mocks/widget/bake/tile-walk-s18-b4c-3x.gif)),
and the wave at 2x ([sheet](../specs/ui-mocks/widget/bake/tile-wave-s05-b0-2x-sheet.jpg),
[GIF](../specs/ui-mocks/widget/bake/tile-wave-s05-b0-2x.gif)); the GIFs are the systemSmall widget at 255 px, 30 fps.

Projected (derived from the rows above):

| Catalog | Fonts in the extension | Note |
| --- | --- | --- |
| Plan A as built: walks at 2x and 3x, wave at 2x | 28.4 MB | fonts are not thinned per device, so both scales ship to every phone |
| Plan A, walks at 3x only, wave at 2x | 20.6 MB | a 2x phone draws the 3x tile scaled down (decoded 4.4–4.9 MiB, within budget) |
| + the wave at every slope tier (4) | +16.5 MB at 2x | the wave is baked at 5° only; on other slopes the feet would not meet the line |
| + spirit apart from slope after LP4 (× 4 walks) | 3x walks 60 MB | a one-second loop shows spirit only through head pitch and foot lift |
| The wave at 3x (trial bake, measured) | 2.13 MB per bank | decodes to 16.5 MB (91 pictures of about 213 px), 18.7 MB on screen: over the 15 MB target, so the catalog bakes it at 2x (`catalog.json`, `"scales": [2]`); under the swept-box reading it would be about 10 MB (unverified) |
| Plan B with 4 skies (clear, cloudy, rain, empty) | 61 MB at 340 px, 39 MB at 255 px | position u and projection û stay frozen at 0.62 and 0.86 |

## 4. Check results

All 102 banks pass every check (measured; `Evidence/widget-bake/report.json`). Thresholds are in `catalog.json` (`checks`);
`tests/test_widget_bake.py` shows each check failing on an injected fault.

| Check | Rule | Result |
| --- | --- | --- |
| Loop seam (walk) | frame 30 (the next loop's first) against frame 0: pose within 0.05 px at 3x, at most 8 tile pixels more than 2 levels apart; the next loop equals this one; the step across the seam at most 1.6 × the loop's median step | pose 2 × 10⁻⁵ px; next loop 0; at most 1 pixel differs (an aliased strip edge); seam step at most 1.12 × the median; plan B frames: 0 pixels |
| Burst hold | the last step before the hold at most 0.5 px at 3x | at most 0.07 px (breathing) |
| Planted foot: contact | the shoe body's lowest paint (alpha ≥ 128; specks excluded, below) between 1.3 pt below and 0.8 pt above the line's centre (the 1.6 pt pencil line plus 0.5 pt) in every frame; a burst: both shoes | walks −0.73 … +0.33 pt; wave −0.38 … +0.06 pt |
| Planted foot: slip | the planted ankle in the ground's frame (figure space plus the distance walked, or the stage's ground distance) over each flat-foot stance (the gait's `rollIn` to `heelRise` share of stance), or both feet over the whole burst: at most 1 px at 3x | 0.0 px: the rig plants the ankle exactly |
| Tile bounds | no paint on the tile's outer pixel in any frame; the render canvas never clipped; the positions u where the sweep stays inside the widget, per family, exist (recorded for the adapter) | all pass; systemSmall: the whole slope at every tier; systemMedium at 18°: u up to 0.959–0.977 (below) |
| Transparency | the tile laid over the backdrop against the figure drawn straight onto it, light and dark sky, every frame: at most 2 levels | at most 2 levels (rounding), light and dark |
| Fonts | every font re-opened: PostScript name, all 60 seconds pairs mapped, every picture one of the bank's frames | all 2,850 fonts |
| Lane timers | `lanes.py` reads each bank's own fonts (ligatures and the pictures' digests) and plays the timers at 1 ms steps with `simulate_lanes.py`'s arithmetic: a loop for 2 minutes and as a 3 s burst then held; a one-shot from its start to 2 s after its pause | 102 of 102: no wrong millisecond, never zero or two lanes, 29.99 changes per second, every hold the right picture |
| Budget | fonts at most 1.0 MB (walk tile), 3.5 MB (burst tile), 0.8 MB (stack); on screen at most 15 MB (spec 11.6's target) | largest on screen 13.9 MB (plan B at 340 px); tiles at most 8.5 MB |
| Reproducibility | two pose exports identical; two bakes' fonts byte-identical | identical (2,850 fonts) |

Findings for other lanes and for step 3 (measured, reported, not breaches):

- **Paint torn off the shoe.** Every walk bank (48 of 48) has 7–15 shoe pixels per loop that are not attached to the shoe, around
  each push-off (frames 0–5 and 15–20); the wave has none: the bending shoe's strips leave specks below it, the artefact the 2 November research saw
  at 240 Hz. The app draws the same strips (`FigureDrawing`), so the widget shows what Home shows. Worth a look by the rig lane;
  the contact check measures the shoe's body, not the specks.
- **systemMedium at the steepest slope.** At 18° the walk's sweep leaves the top of a systemMedium widget by 1.8–3.3 pt at u = 1
  (the head at its highest); the still figure already overflows by 0.8–2.3 pt there. `PlaceholderLayout` reserves the figure box
  (0.30 of the short side) above the slope's top, but the painted figure is 1.2 times that box. The manifest records the safe
  positions (u ≤ 0.959–0.977) and the adapter shows the still beyond them. systemSmall is inside everywhere.
- **The wave's ends are not the standing still.** The burst starts and ends on the action stage's stand; the standing posture's
  still is the PSD's drawn pose. Their silhouettes overlap 37–50 % and their centres are 2.9–4.1 pt apart, so switching between
  them jumps. The walk's frame 0 is close to the walk's still (overlap 0.92–0.98, centres within 0.12 pt).
- **The wave moves fast:** up to 19.6 px at 3x (6.5 pt) between 30 fps frames, as the smooth-player round found; a calmer
  variant, once adopted as `wave`, is a re-run.

## 5. The adapter

`tools/widget-bake/Adapter/WidgetBakeAdapter.swift` (Foundation and SceneEngine only). `WidgetBakeAdapter.select(parameters,
request:environment:manifest:)` returns `.play(bank:fonts:figureOpacity:substitutions:)` or `.still(reason)`, where still means
the existing `LayeredSceneView` with the same parameters. Rules, in order:

1. The manifest must be this format, a known version, 30 fps over 60 lanes.
2. Environment: Reduce Motion, reduced luminance (Always-On), any rendering mode but full colour (tinted and clear Home Screens,
   the Lock Screen, StandBy at night), the container background removed (StandBy), Low Power Mode (read when the timeline is
   built), missing fonts, a family other than systemSmall or systemMedium (plan B: systemSmall only) → still.
3. Sketch states (`figureSketch`, `dashedGround`) → still. An empty sky plays in plan A (the sky is drawn live).
4. Posture: the walk only for `walking`; a burst for an upright figure (walking or standing), else still.
5. Figure opacity below 1: plan A plays and fades the tile (the still's own rule: the whole figure); plan B → still.
6. The bank: same plan, kind and burst, slope tier, body tier (nearest by κ; the level tier when the body is locked) and cane (and
   sky for plan B), in the widget's family, with every check passed and complete fonts (an alias must point at a bank with fonts).
   The screen's scale first, else the nearest, reported. Slope, body tier, cane and sky are never substituted: a missing
   combination is the still. Ties go to the lowest id.
7. Plan A: the position u must lie in the bank's recorded range for the family, else still.
8. Reported substitutions: the body rounded to its tier, a spirit that is not the bank's (after LP4, or none of the four tiers),
   a burst played from another posture than the stand it was baked in, another scale, and plan B's frozen position.

`WidgetBakeTiming` gives the dates the view needs: the loop reference (the current minute minus 60 s, as the MVP), a burst's
reference (its start minus 60 s, so no timer counts down and the windows line up) and pause (`pauseAfterSeconds`, half a frame into
the hold frame), lane i's picture and shutter dates, and the tile's frame from the layout's ground point and the widget's short
side.

Tests (`WidgetBakeAdapterTests.swift`, Swift Testing, 31 tests; `Adapter/linux-probe.sh`): the exact tile per slope tier and per
scale, systemMedium; each environment fallback, and that it outranks sketch and posture; other families; sketch states; empty sky;
postures without a loop; opacity in plan A; body rounding, the locked body, a missing tier, the cane key through `fontsOf`, a cane
without its bank; a spirit apart from the slope and one outside the four tiers; a position outside the recorded range; a failed
bank; a broken alias; catalog order; an unknown manifest version; the wave per body, at 2x on a 3x screen, from walking, on a slope
without a wave, in a seated posture, an unknown burst; plan B's sky, empty sky, position, opacity and family; lane fonts and dates;
the tile's frame; and the bake's own manifest: every bank passed, every alias resolves, and all 48 walk scenes (4 slopes × 6 body
keys × 2 scales) and the 6 waves select their own bank with nothing substituted. Result (measured): 31 passed, zero warnings.

## 6. What step 3 needs

Step 3 of the plan (the production widget behind a switch, on the Mac):

- **The view.** A tile view generalising the MVP's `FigureOverlayAnimation`: 60 lanes, each a timer glyph in the bank's font for
  that lane (`WidgetBakeBank.font(forLane:)`) masked by two `LongroadBlink` shutters (`WidgetBakeTiming.exclusiveLane`), laid over
  `LayeredSceneView`'s backdrop layer at `WidgetBakeTiming.tileFrame` (the ground point from `PlaceholderLayout.groundPoint(at:)`),
  with `.opacity(figureOpacity)`. Bursts use `Text(timerInterval:pauseTime:)` with `burstTimes`. Plan B, if chosen, is the MVP's
  `RunnerAnimation` with the bank's font names.
- **The timeline.** Bursts, not constant motion: the entry that changes the day's picture gets the walk for a few seconds (a walk
  bank paused after whole loops holds frame 0, which is within 0.12 pt of the still); the tap intent starts the wave and the next
  entry returns to the still. The wave's ends differ from the standing and walking stills (section 4), so the switch needs an
  entry transition (a cross-fade, at most 2 s) or a clip that starts and ends on the posture's still; Roger's call whether the
  wave plays with the age line.
- **The fonts.** Only in the extension, listed in its `UIAppFonts` (generate the list from the manifest), behind a compile-time
  switch that is off by default; a manifest of only the shipped banks in the bundle. Choose the scales: both (28.4 MB) or walks
  at 3x only (20.6 MB).
- **Decisions the device test feeds:** the decode model (whole frames or lanes on screen; device test 3 measures it), whether the
  3x wave fits after all, and plan A against plan B.
- **Mac round:** build with zero warnings, UI tests, screenshots of every fallback.

## 7. How this connects to the device test

The 2 November device test (research doc, section 6) runs unchanged; the new banks only add choices. On the Mac, after
`git pull`:

```sh
cd examples/widget-animation-mvp
Tools/watercolor/use_bank.sh tile-walk-s05-b0-3x     # Figure Overlay (test): the production 5° walk as a plan A tile
Tools/watercolor/use_bank.sh stack-walk-s05-b0-340   # Running Person: plan B at 340 px (or watercolor-walk-510-q88 as before)
xcodegen generate && open LongroadRunnerMVP.xcodeproj
python Tools/watercolor/analyze_recording.py REC.MP4 --overlay      # uses the installed tile's place (overlay-tile.json)
Tools/watercolor/use_bank.sh legacy                  # back to the checked-in widgets
```

`tile-walk-s18-b4c-3x` (the steepest, oldest walk) and `tile-walk-s05-b0-2x` (softness at 2x), and `stack-walk-s18-b4c-255` are
there to vary the test. Each bank's `bank.json` and the manifest give its font bytes and the decoded memory to set against
Instruments' numbers (test 3). The wave burst has no MVP widget yet (it needs the pause and the 60-font plan): it is checked here
by simulation only.

## 8. Limits

- Nothing ran on a device; frame delivery, memory, energy and the exclusive scheme's timers in step are the device test's.
- The MVP's Swift change (the tile's place moved into `Shared/FigureOverlayTile+Bank.swift`, which `use_bank.sh` rewrites) was
  not compiled with Apple's SDK; it moves three constants into an extension.
- The bake draws with the Python port of `WatercolorFigure` at strip tolerance 1 px (the app uses 3 px on the fly); the prototype
  showed the same pipeline matches the app's poses.
- The cane, the backpack and the older figures have no painted parts; the body tiers differ by the rig's κ and σ only.
- Spirit is baked with its slope tier; cadence is fixed by the one-second loop (8 % quicker than the app at Steady, accepted in the
  plan).
