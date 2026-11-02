# 进度与交接

> **接手先读这里。** 本文件只写现状：做完一步（提交、合入、跑完回放、owner 做出裁定、发现阻断）就更新对应的节，**与那一步的代码放在同一个提交里**。
> 历史不留在这里：按阶段的摘要在 [CHANGELOG.md](../CHANGELOG.md)，逐任务的结论在各阶段计划，逐轮记录在 git 历史
> （2026-10-09 之前的完整版：`git show 14299a3:docs/progress.md`）。
>
> Last updated: 1 November 2026 (the smooth player on `claude/player-smooth`). Sections 1–7 below are still largely in Chinese (written before the 14 October English rule); new entries are in English.

## Smooth player: research, measurement and the first fixes (1 November 2026, branch `claude/player-smooth`)

Roger: "去github研究优化动作播放器因为最终要做成业内顶级流畅丝滑的动画". Branched from `claude/animation-main` at `720b0f4`
(green Mac round); four lanes, merged here; nothing is in `main`, and none of it has been through a Mac round yet.
- **Research** (`e35a834`, `docs/research/2026-11-01-smooth-player-research.md`): Spine 4.2, DragonBones, Rive, Live2D Cubism,
  Lottie, inertialization and dead blending, curve continuity, spring bones, Apple frame pacing, tessellation stability, smoothness
  metrics. Our curves, fades and substeps already match or beat the reference runtimes; the roughness is in loop seams, strip
  re-cuts, hard switches, frame pacing and 30 fps strobing of fast gestures. Ranked 11 changes with sources and licenses (nothing
  copied, no packages).
- **Measurement** (`16e6b2f`): `node tools/motion.js smooth [--compare docs/research/smoothness-baseline.json] [--pacing]
  [--shimmer F]` (lab, 240 Hz and 30 fps: pops, C1 breaks, jerk, skate, jitter, swaps, eyes) and `app-probe/run.sh shimmer`
  (strip budget switches and re-cut jumps); `tools/test_smoothness.js`. Baseline: `docs/research/2026-11-01-smoothness-baseline.md`.
- **Rendering** (`claude/smooth-render`, `docs/research/2026-11-01-smooth-render-changes.md`): the strip budget decides on one
  measure with real hysteresis (coarse above 300 strips at 3 px, fine below 220, 0.5 s dwell, every 0.1 s from the stage's
  start): tolerance switches 153 → 27 at 240 Hz (sit chain 24 → 4), cost unchanged at the worst pose (383 strips). A new body,
  spirit or slope blends into the walk over 0.5 s (SceneRendering 3.4.0): velocity jumps 4,500–12,650 → 156–397 px/s; a slope
  change still peaks 8.5 % above the walk's own fastest point, smoothly. A DEBUG-only `-DVFrameLog YES|<seconds>` logs frame
  intervals and hitches for a device run. Steady tiles (step B) are a design note only (about twice the pose cost).
- **Player** (`claude/smooth-core`, `docs/research/2026-11-01-smooth-core-changes.md`; lab and Swift together, goldens within
  0.0007 px): cyclic loop seams (format version 4, `loop.cyclic`; `idle_breathe`, `sit_idle`, `hands_on_knees`; a seam-stop
  lint), fades sized by the pose gap (no library clip changes today), the foot's pivot blended in the air (the walk's start and
  `kick_stone` lose their 557 and 815 px/s knee breaks; the walk itself is bit for bit; the start step after Release's stretch
  moves up to about 2 px, noted under SceneRendering 3.4.0), and opt-in, off by default: C2 IK ramps (`c2Weights`), a layered idle
  (`idle`), per-bone overlap (`overlap`, format version 4), an asymmetric blink (`blinkShape`).
- **Before and after** (`motion.js smooth --compare`): 0 worse, 16 better (walk start and stop pops 557 → 0, `kick_stone` 815 → 0,
  the `hands_on_knees` seam 172 → 0 px/s). Left: `wipe_sweat` and `pick_up` reach fast (IK switch 816 px/s; the clips need longer,
  earlier reaches), key snaps in `scratch_head`, `kick_stone`, `shrug`, instant eye swaps in `sit_stretch_legs` and `pick_up`.
- **Fast gestures at 30 fps**: `cheer` moves a hand 23 pt between frames, `wave` 13 pt. Side by side at 30 and 60 fps, real time and
  half speed: `docs/specs/ui-mocks/actions/smooth/fps/` (lab render; Roger's cap stays 30 until he decides).
- **Checks (Linux, merged head):** FigureRig and VitalsCore 330 tests passed; `app-probe check` all passed with the seam check
  (51 and 55 doubled outline px, no holes, as before); `app-typecheck/run-all.sh` exit 0 (0 errors, 0 warnings; UITests only the
  5 known gaps); lab `test_player` 46, `test_motion_tune` 22, `clip_check`, `test_pose_maker --editor` 12, `test_characters` 8,
  `test_smoothness` 11, `pose.js check` 0 failing; `motion.js audit` identical to before; `sync_clips.py --check` clean.
- **For Roger:** the 300/220 budget; steady tiles now (about 2 × pose cost) or a GPU mesh later; the 0.5 s walk blend; a
  `-DVFrameLog` run on a phone before any clock change; the 30 fps cap for fast gestures (slow them, 60 fps only during them, or
  keep); `idle` off/1/2, `overlap` per gesture, blink shape, `c2Weights` or retuning `wipe_sweat`/`pick_up`; one look at the three
  cyclic idles. Then a Mac round before any merge.
- **Clip variants for Roger to pick** (`ce7de57`, `docs/research/2026-11-01-smooth-clip-variants.md`; variants only, no canonical
  clip, Swift resource or golden changed): `wipe_sweat_slow_reach` (pop 816 → none), `pick_up_slow_reach` (377 and 331 → none),
  `cheer_calm` / `stretch_calm` / `scratch_head_calm` / `wave_calm` (fastest step per 30 fps frame 244 / 165 / 152 / 142 → 93 / 94
  / 90 / 89 PSD px, 0.3–0.63 s longer, less snap), `kick_stone_soft_keys` (key snap 223 → 94), `shrug_soft_keys` (112 → none),
  `sit_stretch_legs_eye_half`, `pick_up_eye_half` (two half-closed frames; the latter not for the app yet: the app's eyes have no
  smile art). GIFs in `docs/specs/ui-mocks/actions/smooth/clips/`.
- **GPU mesh and frame pacing plan** (`92389e3`, `docs/research/2026-11-01-gpu-mesh-and-pacing-plan.md`, measuring tool
  `tools/figure-rig/mesh-probe/`): draw the moving figure as fixed meshes with Metal (`CAMetalLayer` in the picture, a
  `CADisplayLink` at 30 fps posing at `targetTimestamp`, vertices from `FigureSkin.deform`); widgets, Reduce Motion and stills keep
  the strips. Measured on Linux (release): strips jump up to 10–11 px per 240 Hz step, a graded mesh (3,593 vertices) at most
  0.11 px; CPU 0.25 ms (walk) and 0.36–0.41 ms (actions) per frame against 0.15 and 0.30–0.44 ms for strips. Estimated: GPU well
  under 1 ms, about 4 MB. Phases P0 phone measurement, P1 pure mesh with goldens, P2 Metal renderer behind a DEBUG switch, P3 pixel
  diff and power, P4 optional 60 fps for the seven fastest gestures, P5 Release after Roger: about 13–16 days, 3 Mac rounds, 2
  phone sessions. Five questions for Roger at the end of the plan.
- **Key poses from the illustrator's sketch** (`063ab04`, `docs/research/2026-11-02-keypose-from-sketch.md`; Roger agreed on
  2 November to "the illustrator draws, the program connects"): `node tools/keypose.js fit <photo> <points>` levels a phone photo
  of a pencil sketch by its drawn ground line, finds the ink, fits the skeleton (from clicked joints, or the clip's own pose with
  `--adopt` for the angles that differ), then small bounded corrective deformations per part (smooth, no folded triangles, at most
  28 PSD px, joints kept closed). Clip format version 5 `deform` (named shapes with a 0..1 weight track), lab player only; existing
  clips bit for bit. On four test sketches traced from her own figure, the outline miss goes 7.9–10.2 → 2.3–3.8 PSD px;
  `scratch_head_keyed` plays with 0 pops. Her real sketch has not arrived; the sketch request (with the 1.0 s reference frame) is in
  the illustrator doc, section "第二批补充：关键姿势草图". Swift work left (about 2–3 days and a Mac round): read version 5, layer the
  weights, offset rest points before skinning; version 5 clips stay out of `clips/` until then.
- **GPU mesh, phase 1** (`f29fc6a`, `docs/research/2026-11-02-mesh-p1.md`): `Sources/FigureRig/FigureMesh.swift`, pure and
  `Sendable`: graded grids (7 px at shoes, 14 px limbs, 22 px elsewhere; cells without paint within 4 px dropped: 2,754 vertices,
  4,620 triangles) and `meshFrame()` on the rig, the player and the stage through the same `FigureSkin.deform` as the strips.
  Nothing the app draws changed. Linux release: walk 0.177 ms a frame (strips 0.118), actions at 30 fps 0.25–0.31 ms (strips
  0.24–0.40). 9 new tests: goldens for 8 poses within 0.01 px, the lab's 22 px meshes within 0.02 px, draw lists match `FigurePose`
  for all 25 clips, no flipped triangle outside folds, seams at most 3.1 px off the continuous bend (strips 9.8). Pictures from a
  CPU stand-in rasterizer (not Metal): `docs/specs/ui-mocks/actions/mesh/` (the deepest knee fold frays with strips, not with the
  mesh; at 240 Hz the strips change 3.2 times as many pixels per step). P2 (the Metal renderer) waits for Roger.
- **Checks on the merged head (Linux):** FigureRig and VitalsCore 339 passed; `app-probe check` all passed, seams unchanged (51 and
  55 doubled outline px, no holes); `app-typecheck/run-all.sh` exit 0; lab `test_player` 47, `test_motion_tune` 22, `clip_check`,
  `test_pose_maker --editor` 12, `test_characters` 8, `test_smoothness` 11, `test_keypose_fit` 8, `pose.js check` 0 failing;
  `motion.js audit` unchanged; `smooth --compare` 0 worse, 16 better.
- **How far a Home Screen widget can animate the figure** (`9da3413`, `docs/research/2026-11-02-widget-animation-limits.md`;
  Roger, 2 November: widgets cannot animate normally, only the open-source timer-font technique gets near 30 fps; find how far it
  goes for our figure). Ceiling (derived; nothing measured on a Home Screen yet): 30 poses a second in full-colour systemSmall on
  the Home Screen, the walk in a one-second loop (walk set C's `loopSeconds = 1`, 8 % faster than the app's 1.08 s); tinted and
  clear Home Screens, StandBy, the Lock Screen and Always-On show a still. The MVP's opaque stack bakes the backdrop into every
  frame: one watercolor loop at 510 px is 1.43 MB of fonts (measured) and 29.8 MiB decoded (derived), at the reported 30 MB limit
  by itself. New: a figure-only "exclusive" lane scheme (two shutters, each lane open exactly 1/30 s) allows transparent frames,
  so sky, weather and position stay live: 0.13–0.76 MB of fonts and 2.7–4.8 MiB decoded per loop (measured/derived), also
  systemMedium; a timer simulation finds exactly one lane open at every millisecond, but it needs the system to update 180 timers
  together (unverified). Ranked techniques: entry transitions (up to 2 s) and `ProgressView(timerInterval:)` are documented; the
  timer-font stack is public API used off-label (an Apple DTS engineer called it an unsupported hack with battery drain, 2024,
  reported; one unconfirmed breakage report on iOS 26.2); the private `_clockHandRotationEffect` is reported broken for Xcode
  26.1+ builds: avoid. Prototype (measured, Linux): her walk baked at 510 px (q88 1,428,832 B; q75 841,000 B; 255 px 486,044 B),
  loop seam 0 pixels, planted shoe within −1.38…+1.05 px of the pencil line. Two test widgets added to the standalone MVP
  (`examples/widget-animation-mvp/`: the opaque bank and "Figure Overlay (test)"), type-checked against the stub SDK only, with a
  90-minute device test plan (recording analyser, Instruments memory, Power Profiler; pass: ≥ 27 changes/s, extension < 15 MB,
  ≤ 5 % more power). Conflicts: spec 10.2/10.6/10.8 (no limb animation in the widget), 11.6 (15 MB target), D-UI-3, R-P6-6 and
  animation plan step 5 assume a still. Media: `docs/specs/ui-mocks/widget/`.
- **Plan for the widget** (`docs/plans/2026-11-02-widget-animation-plan.md`, proposed, not adopted): move only the figure as a
  transparent tile, in short bursts (after the day's picture changes or a tap), on full-colour Home Screen systemSmall (medium if
  the tile works), the still everywhere else; gates: the phone test (Roger, about 90 minutes), then spec and decision drafts,
  the bake pipeline from the production rig, the widget behind a compile-time switch with a Mac round, and Roger's phone before
  Release. Plan B if the tile fails: the whole-picture stack at 255–340 px with a small catalog.

## `main` brought into the animation work: one clip player (31 October 2026, branch `claude/animation-main`)

An overnight lane (Roger asleep; the lead session's task): merge `main` (`8373f6f`, the takeover Roger merged) into
`claude/animation` (`eef01ba`) on a new branch, so that one Mac round validates both and the animation can follow into `main`.
`claude/animation` and `main` are untouched. `git merge origin/main` gave 23 conflicts; the merge commit's message says how each
was resolved, so a lane still on `claude/animation` can repeat it.
- **One player.** This branch's `FigureActionPlayer` (format versions 1–3, rig v2) stays; `main`'s first port (its `FigureClip`,
  `FigureActionPlayer` for version 1, `ClipSampling`, `ClipTargeting`, `StandSolver`, `export_lab_clips.js`,
  `lab-clip-frames.json`) is retired. Ported into ours from it: `update(by:)` (the lab's `update(dt)`); `still(of:at:)` for widgets
  (`FigureActionStill`), ported anew from the lab's rig v2 `evalStatic` and matched against it; `pose(handingOverTo:weight:)`
  with `LabJoints.aboutOrigin` (the focus-end stretch's blend); and its input checks: a slope that is not finite or is 89° or
  steeper, a gait that would divide by zero (`WalkParameters.walkable`, the gait divide-by-zero fix, also in `WalkSolver`), positions,
  phases and fades that are not finite, a seat with a negative height or no depth, a time the step count cannot hold (in
  `FigureActionStage` too); in the reader, a number that is not finite or above 10⁶, a stage slope of 90° or more, an event that is
  neither the format's nor `x` + a capital, event data that is not an object, a title or note that is not text.
  `FigureOrigin` (main's shared origin rule) stays; its doc names the player's `distance`.
- **The walk is `main`'s, bit for bit.** `main`'s `WalkSolver`/`WalkParameters` fixes (`walkable`), the eye white under the
  features (`FigureSkin.drawOrder`, `rig.js`) and the NaN guards in `FigureSkin` went into this branch's restructured solver and
  skin. The lab's fingerprints: `walk`, `metrics` and `player` unchanged; `meshes` changed only by `main`'s eye order (`rig.meshes`
  lists `eye_hi` before `features`; with the old order the hash is the old one, checked), so `test_player.js` holds the new
  golden. `lab-clip-poses.json` and `lab-director.json` regenerated: every sequence, event and attachment bit-identical (only
  `rig.js`'s source hash moved); added the stills and the hair's mesh.
- **SceneRendering keeps both.** `main`'s focus-end stretch stays on its own path in `RigPoseSource` (the stage's `focusEnded`
  cue could not keep it exact: only while walking, one step, the 0.5 s blend, frames a function of the time since the session's
  end), now played by the merged player. The trigger table's `focusEnded` cue reads the same `focusEnd` (`focusActive` is gone)
  and defers to it: a session that ends while the figure walks is the walk's stretch, never also a cue. `main`'s walk pause
  (`SceneAnimationClock`, `SceneViewport`, `HomeSheetCover`), origin rule, folding parts' split layers, eye order and its part
  images made once (the attachments' images now too) stay; so do this branch's `FigureActionStage`, DEBUG switches, attachments
  and strip budget. `FigurePoseSources.triggers` stays nil. Home passes both `focusEnd` and the DEBUG preview.
- **Release against `main`: the same behaviour.** The stretch after a focus session, nothing else new: walking only, the same clip
  (the version 1 stretch Roger approved, `figure-clip-stretch.json`; the library's own `stretch` is version 2 and retuned), the same
  hand-over (3.571 s after the end at phase 0.501) and 0.5 s blend, every part its own art (`RigPoseSource.stretchAttachments`
  false, so the clip's closed eyes and the player's blinks are not drawn, as on `main`). Measured by running both players on the
  stretch: the merged player pins the stand's feet exactly, so the far knee moves up to 5.5 PSD px (about 0.5 pt on Home) and the
  far ankle 1.8 px; every other joint is identical. No engine output changes, so no version or fingerprint moves.
- **Tests.** Dropped: `main`'s `ClipGoldenTests` (17 scenarios against the lab before rig v2, which our player differs from by
  design: standing feet pinned, `sit_down` and `scratch_head` retuned) and its skin golden, replaced by this branch's 13 sequences,
  a new stills golden (`ClipGoldenTests.stills`: 144 stills of all 35 clips against `evalStatic`, joints within 0.0007 px,
  attachments, draw order, look-at) and the hair's mesh in `SlotPoseTests` (126 meshes within 0.0007 px). `main`'s `ClipFormatTests`
  keeps the refusals ours lacked; its other cases are dropped: `"version": 2` is valid here (version 4 is refused instead), unknown
  keys, bones, channels and mask bones are skipped by design since format version 2 (the version guards), `"hip": {}` reads in the
  lab too, and its lab-clip values, random numbers, easing, channel round trip and contacts duplicate `FigureClipTests` and
  `ActionPlayerTests`. `main`'s `FigureActionPlayerTests` keeps the clock (`update(by:)` against `advance(to:)`), the stop's and
  the start's hip, bad inputs, stills and the hand-over; every clip to its end, the seat, the blinks, the poses and the cost
  duplicate `ActionPlayerTests`. Changed: the cue test (`focusEnd`), `FigureActionsRenderingTests` (`focusEnd`, the drawn pose on
  the request's slope, one stretch per session, a preview over the stretch), `RigPoseSourceStretchTests` (the bundled clip is the
  frozen version 1 stretch line for line; the stretch's frames are the player's without attachments).
- **Docs.** The handoff keeps this branch's text with `main`'s facts folded in; "For any agent": once this branch passes the
  Mac round and Roger merges it, `main` has one player. FORMAT.md, the FigureRig README, the actions README and the docs index
  updated; the branch cleanup command in section 5 no longer deletes `claude/animation`. CLAUDE.md is `main`'s.
- **Checks (Linux):** `tools/linux-check/run.sh`: 2,402 tests in 361 suites, the only failures the 16 known bitwise-fingerprint
  tests, exit 0; `--filter "FigureRigTests|VitalsCoreTests"`: 322 tests, all passed (the 13 golden sequences within 0.0007 px,
  the 144 stills within 0.0007 px, the 126 slot meshes within 0.0007 px). `app-typecheck/run-all.sh` exit 0: App and Widget in
  Debug, Release, Internal and Beta and through SIL, AppCore, AppPresentation, WidgetCore and SceneRendering's bodies (also in
  DEBUG), 0 errors and 0 warnings; UITests only the 5 known Linux gaps. `RigPoseSourceStretchTests`, `SceneViewportTests`,
  `FigureActionsRenderingTests`, `RigPoseSourceTests`, `LimbClockTests` (with SceneRendering's sources) and `HomeSheetCoverTests`
  type-check clean against the same stubs (`WatercolorFigureStyleTests` only misses stub APIs for its pixel reads, as before);
  they run only on macOS. `app-probe/run.sh check`: all passed, the stretch hands over 3.571 s after the end at phase 0.501, no
  holes in the walk's or the stretch's seams (51 and 55 doubled outline pixels). `build_figure_parts.py --check`,
  `make_standins.py --check`, `sync_clips.py --check` clean. The lab: `test_player.js` 38, `clip_check.js` (every clip, 0 errors),
  `test_motion_tune.js` 20, `test_pose_maker.js --editor` 12 (195 editor checks), `test_characters.js` 8, and after
  `build.py --actions` `editor_check.js build/action-editor.html` all 195 checks passed.
- **Only the Mac:** the app, widget and UI-test builds with zero warnings (the stubs type-check them); `RigPoseSourceStretchTests`,
  `HomeSheetCoverTests`, `SceneViewportTests`, `FigureActionsRenderingTests` and the other SceneRenderingTests; `FigureActionsTests`'
  screenshots; the FigureRig goldens against macOS's math library; then on a device, the stretch on Home and 30 fps.
- **Open for Roger** (none changes Release today): the app's stretch could move to the library's version 2 `stretch` (retuned
  chest and head: up to 4.5 PSD px at the hands), and draw its closed eyes and the blinks (`stretchAttachments`); the trigger
  table is still his call (the figure-animation handoff, open question 2).
- **Mac round on `ef0e6db` (`a5f73cf`, 31 October 2026; macOS 15.7.7, Xcode 26.3).** An earlier attempt the same day was
  void: the checkout was switched to another branch mid-build (`error: fatalError`), and its result commit landed on that branch
  unpushed; Roger dropped it and ran again alone. The rerun: App and Widget in Debug, Release, Internal and Beta built
  with 0 warnings; UI tests 68 executed, 0 failures, 150 screenshots. `swift test` (DV_SLOW_TESTS=1): 4,197 tests, 3 failed:
  - `FigureActionsRenderingTests.playsActions` ("a preview over the stretch", added by this branch's merge): the test's
    second pose source was first asked at t0 + 3.5, so its stage started there and drew the clip's first frame, not the
    3.5 s seated frame. The test now asks it at t0 first, as the first source was. `app-probe check` holds the same case
    (passes on Linux; without the first request it differs, confirming the cause).
  - `SceneViewportTests.figureReach` (from `main`): `SceneViewport.enclosing` rebuilt a single rectangle from its edges and
    missed its width by an ulp. Ported `claude/sleepy-meitner-fcf9up`'s fix (`e26dd09`) verbatim: a single rectangle comes
    back as it is.
  - `VitalsStoreCompactionTests.timedOutVacuumIsRolledBackThenGivenUp` (from `main`; passed on the earlier Mac rounds of
    `887cd37` and `b830ecc`, failed here): after three zero-budget attempts the marker was still pending, so at least one
    attempt was not a timed-out VACUUM. The likely cause: a budget of 0 waits for no lock, and the containers the test used
    just before close their connections when SwiftData lets them go, not always at once. The test now waits (at most 5 s)
    until a raw connection can checkpoint the log in full and take a write lock, and names each attempt's outcome on a
    failure (that line ported from `cb41863`). The wait's SQLite logic was checked with Python's sqlite3 (a reader
    mid-read or a writer holding the lock: not free; idle connections: free); the test file type-checks clean against the
    app-typecheck stubs with Storage's prepared sources (an injected error is caught); the test itself runs only on macOS.
  - Checks (Linux): `app-typecheck/run-all.sh` exit 0 (App and Widget in all four configurations and through SIL, 0 errors,
    0 warnings; UITests only the 5 known Linux gaps); `app-probe/run.sh check` all passed.

## Takeover audit and fixes (29 October 2026, branch `claude/sleepy-meitner-fcf9up`)

Roger handed the whole project to a new session ("详细了解……能 debug，优化，修补的地方。你主要接手的就是这个整个项目"). The branch
starts at `claude/animation` (`e16a630`, a superset of `main`), so one Mac round validates the animation and these fixes together.
Six read-only audits (animation, AppCore and Ingestion, the presentation layer, the engines, storage and data sources, tooling and
docs) were traced through their callers; each fix below was checked against the code before it was made.
- **Linux baseline on `e16a630`:** `run.sh` 2,236 tests, 15 failing, all of them the known bitwise-fingerprint tests (B3);
  `app-typecheck/run-all.sh` exits 0 (App and Widget in four configurations, 0 errors, 0 warnings); the lab's `test_player.js`
  (10) and `clip_check.js` pass.
- **Tooling:**
  - `tools/mac-close-out.sh`: the branch defaults to the one checked out on the Mac (no longer `claude/gifted-ride-wodtmy`) and
    `main` is refused; after its pull the script runs the branch's own copy when the pull changed it; the simulator lookup and the
    Swift version check no longer read a SIGPIPE as "not found"; a round with no screenshots keeps the last set instead of
    committing its removal; failing tests are listed before SwiftData `error:` lines and the summary always carries the exit
    status; a failed replay preset is reported instead of stopping the script; a refused push no longer leaves a rebase in
    progress; the result commit's subject is in English.
  - `tools/run-simulator.sh`: the same SIGPIPE fix.
  - `tools/linux-check/setup-swift.sh`: runs `apt-get update` first and marks a finished install, so a half-done install is
    completed by the next run instead of exiting 0.
  - `tools/linux-check/run.sh` exits 1 on a failure other than the known fingerprint tests, or on a crash.
  - `tools/figure-rig/app-probe/run.sh` puts the installed toolchain on `PATH` and says when its build fails (it exited 1 silently
    in a shell without Swift on `PATH`).
  - `tools/linux-check/app-typecheck/`: a warning now fails a step (the bar is zero), `<unknown>` diagnostics count, and the UI
    tests' check no longer reads a SIGPIPE as clean. Re-run: exit 0, every step 0 errors and 0 warnings.
- **Apple Watch cycles now close in the store (Ingestion).** `AppleNightAssembler` stamped every cycle with its own night's read
  time. A night's stored record keeps its first read time (`ingest(appleNight:)` is idempotent by content), so when the next night
  closed a cycle its stamp did not move and `VitalsStore.ingest(cycle:)` kept the open copy: on the daily path every Apple cycle
  stayed `end == nil` for good, only backfill pages stored closed ones. Effects: `FeatureRowBuilder` fills the strain slot with the
  daytime load only for closed cycles, so for every Apple-only user (the whole public build) the production load column (L1,
  R-P7-I24) was empty after the backfill, and the TRAINING label and action D lost the load with it; `CatchUpPlanner` kept the
  backfill's last cycle as "the last closed one" and re-read every night since from HealthKit at each settlement. The replay lab
  builds closed cycles, so its numbers describe the intended path, not this one. Fix: a closed cycle carries the later of its
  night's and the next night's read time, as a WHOOP cycle's `updated_at` moves when it closes. Existing stores repair themselves
  on the next catch-up (the re-ingested cycles are `.replaced`, which replays from there). No engine changed, so no version bump.
  Tests: `AppleNightAssemblerTests.closedCycleStamp` and the incremental test (Linux: `IngestionTests` 174 passed);
  `AppleNightlyReaderTests.closedCycleReachesTheStore` runs two mornings through a real store (Mac only).
- **Backup restore (Storage, `b217d84`, `0e2881b`).** Backups carried only 15 of a settlement's 28 fields, and restoring one
  overwrote the other 13 (body age, microlife components, the ladder, …) with defaults: an empty ladder made `SceneInputsBuilder`
  throw, which stopped every scene refresh (Home's picture and the widget froze on that day), and the age history of those days was
  lost. Now the 13 travel as an additive optional group, `ExportEnvelope.Settlement.ageColumns` (left out for a row whose columns are
  all at their defaults); restoring an older backup keeps a local row's 13 columns; a settlement without a ladder draws with the
  reference ladder instead of throwing. An older backup no longer reverts a focus session that ended, was costed or was rated
  locally. Mac: the new `ImportTests`, `ExportTests` and `SceneServiceRobustnessTests` cases and the golden-vector imports.
- **Focus sessions and the Live Activity (`a426c0e`, `0993383`, `60bd81a`).** The Live Activity no longer shows a weather change that
  has passed as upcoming (the presentation filters by the render-time clock; an exercise card goes stale at the first change so
  the system redraws it). A Live Activity rating names its session and is written only to it (buttons from older builds are
  dropped); starting a session ends older cards at once. The session-end sheet waits while another sheet is open and opens once
  afterwards. Mac: the new AppCore and AppPresentation tests; device: a locked exercise card, two sessions within 15 minutes, a
  session ended from the widget while Settings is open.
- **Pipeline (`577b970`–`ff2f1d4`).** A background settlement that outlives its 20 s limit no longer loses the steps after it
  (actions, report, acute push, late fill, weekly jobs): `TriggerHub` records the last cycle whose steps ran to the end (App Group
  `pipeline.followUpsDone`, not backed up), and a later `.alreadySettled` for another cycle runs them once; every step is
  idempotent. `bounded` no longer cancels a timed-out step, as its documentation said. Apple Watch reads no longer spend WHOOP's
  12-a-day request budget. Engine outputs, feature rows and action days encode their label sets sorted, so the stored bytes no
  longer follow the per-launch hash seed (no numeric change, no version bump). The lane also fixed a Swift 6 compile error in
  `closedCycleReachesTheStore` (a `var` captured by a `@Sendable` clock). Mac: `TriggerHubTests.followUpsResumeAfterBackgroundTimeout`,
  `BackfillTriggerTests.timedOutBackfillIsNotCancelled`, `AppleNightlyReaderTests.appleReadsDoNotSpendTheWhoopBudget`, the AppCore
  and Ingestion suites.
- **The walking figure (`c7d1fe6`–`2911894`).** Inside a part's layer each strip replaces what is under it, and at walk C's
  push-off the shoe's toe erased its heel: a slot of up to 26 device pixels on about 4 of 33 frames per shoe. A part with a strip
  squeezed under 0.3 of its area is now drawn as two layers: no holes over six walks (young to old, 0–18°), under one doubled
  outline pixel a pose (`tools/watercolor-art/check_figure_seams.py`, part of `tools/figure-rig/app-probe/run.sh check`). The eye
  white now draws under the features while walking, as in the PSD (Swift, `rig.js`, the lab fixture; the 28 October review GIFs
  still show the old order). A gait that divides by zero is refused when decoded and cannot crash the rig. A new body, spirit or
  slope keeps the walk's step, and a clock set back no longer freezes it. The part images are made once, and an opaque figure
  skips the offscreen mask. Linux: `FigureRigTests` and the source guards (251), the app probe, the lab's player and clip checks.
  Mac: `FigureStripTests.joinedLayers`, `noHolesAcrossTheWalk`, `noSeams`, `RigPoseSourceTests.replacingWalkKeepsItsStep`,
  `clockSetBack`; device: the shoe at push-off, the pupil, a spirit change while Home is open, 30 fps.
- **Cleanup (`ede8d1f`–`84862bc`).** Removed what nothing read: eight colour tokens (from `tokens.json`, `NotebookColor` and the
  regenerated colorsets), five `NotebookFont` roles and the Reddit Mono Medium face they alone used (font file and both Info.plists),
  two accessibility IDs, the paywall's test-only `offersNotNow`, `HandNote.Reading`, a no-op button-style parameter, two engine
  constants and a test-only baseline method (no engine output changed; the two cold-start constants the spec pins stay, with
  comments saying they are not gates). Home's slope entry no longer changes once the slope page has been opened (Home reads no
  series). Home resolves the scene chrome once per evaluation and its footer reads only the layout; the verdict line is one pure
  function (`HomeVerdictLine.make`) instead of an inline copy and a test-only twin. The in-app end sheet's rating names its session,
  and the focus service now requires one. `PublicBuildTests` sweeps Home's notes, the four detail pages, an exercise session (new
  DEBUG screen `exerciseSession`) and Methods for "WHOOP". Mac: the full suites, the new public-build UI tests and the font change
  in the zero-warning builds.
- **HealthKit, background time and time zones (`4bd7d49`, `1416d51`, `475a09f`, `287e307`).** HealthKit's per-quantity source
  lists were read once per process, so a Watch paired with the app alive gave sleep but no heart rate, HRV, SpO₂, respiratory rate
  or temperature until a relaunch; they are now refreshed before every settlement and backfill read (a failed refresh keeps the
  old lists). The HealthKit observer calls its completion handler once, within 20 s, while the pipeline runs on in its pass (it
  used to wait for the whole pipeline, weekly jobs included, and risk HealthKit backing off). A background refresh has one 25 s
  deadline from the handler's entry: each step gets the time left, late fill, weekly jobs and backfill start only with at least
  5 s left, and a skipped or overrun step leaves the cycle for the next trigger (the follow-up record above). A time-zone change
  is adopted inside the pipeline gate's exclusive section (no run mixes two zones), then a new generation; the notification
  scheduler reads the device's zone at each call (the remaining services followed in wave 3, below). Linux: `HealthKitSourceTests` and
  `IngestionTests` (270). Mac: `TriggerHubTests` (`settlementsRefreshSourceLists`, `shortBudgetSkipsOptionalStepsWithoutRecording`,
  `budgetBoundsTheSettlement`), `BackgroundRefreshTests.handlerDeadlineReachesHub`, `TimeZoneChangeTests`; device: a second Watch
  paired while suspended, a manual time-zone change, a simulated background task, several nights of sleep deliveries.
- **Data hygiene (`e35c217`–`603c3ad`).** A night deleted in Apple Health now leaves the store with its cycle, recovery, sleeps,
  daytime aggregate and settlement, but only when a read's coverage vouches for it (`HealthKitSource.appleNightRead`: inside the
  onsets it saw, the limited-history bound applied, ended before the samples it read, never a night still forming, and nothing
  when there is no Apple Watch sleep source, which is also what HealthKit answers with sleep access off); the night before is
  restamped, so the engine replays from it (`VitalsStore.removeAppleNights`). WHOOP (internal build): a 401 from a data endpoint
  refreshes the token once and retries; WHOOP traffic goes through an ephemeral session with no URL cache; keychain deletes throw
  on real failures. After a full replay the `engineRun` readers (acute notifications, actions, age, experiments) no longer decode
  the whole event history (`EngineRunWindow`, additive Storage queries). No engine output changed. Mac: `TokenRejectionTests`,
  `WhoopURLSessionTests`, the new `EventLogTests`, `AppleNightIngestTests.removeAppleNights`, `AppleNightlyReaderTests` and
  `EngineRunWindowTests` cases, the full AppCore suite; device: delete a sleep session in Health and see the night go at the next
  settlement, and nothing removed with sleep access off.
- **Linux check of the merged branch (`65759fd` plus the probe fix):** `run.sh` 2,254 tests, exit 0, the only failures the 16 known
  bitwise-fingerprint tests (one of them, `covariateFiltersChangeOnGapNights`, also fails on `e16a630` when run alone);
  `app-typecheck/run-all.sh` exit 0 (App and Widget in four configurations and SIL, 0 errors, 0 warnings; UITests only the 5 known
  Linux gaps); `app-probe/run.sh check` passed with no holes and 51 doubled outline pixels over 70 poses; the lab's player (10)
  and clip checks; `strings.py check` and `build.py --check` (61 marks, 32 colour sets) clean.
- **Mac round on `e9ba22c` (29 October 2026, `da01348`):** Debug, Release, Internal and Beta built with **0 warnings**; **67 of 67 UI
  tests** passed (the new `PublicBuildTests` sweeps and `FreeBuildTests` among them); 144 shots. The unit suite ran **3,976 tests
  with 1 failing**, named in the message this time (the failing-test-first listing works): `EngineServiceCrossSourceTests
  .statusEveryRunEventsOnFlipAndWeekly`. Cause: the data-hygiene lane read the last cross-source check with a newest-first
  single-row fetch (`latestEvent(kind:)`); of two checks logged at the same instant it returned the earlier one, so the service
  saw a flip that was not one and logged again. Fix: back to the ascending read's last row (a few dozen rows a year), and
  `latestEvent(kind:)` with its test removed (nothing else used it). Linux: Ingestion's bodies and IngestionTests type-check
  clean against the stubs. The SwiftData "permission" lines in the log are the known Mac environment noise.
- **Roger's open decisions 2 and 3, following the recommendations (unanswered by 30 October 2026):**
  - A new backup's passphrase needs at least 8 characters (`BackupModel.minimumNewPassphraseLength`); the sheet says "Use at
    least 8 characters." (`settings.data.passphrase.tooShort`). Imports take any non-empty passphrase, so older backups still open.
    Mac: `BackupModelTests`.
  - The Live Activity's cost sentence (read from heart rate) is `privacySensitive` on the Lock Screen and in the Dynamic Island
    (`FocusActivityPresentation.sayIsHealthData`), as the app's session-end sheet is; the rating question and the session's lines
    are not. Mac: `FocusActivityPresentationTests`, the widget's zero-warning build; device: a locked phone shows it redacted.
- **Roger's open decision 1, following the recommendation: Insights 1.3.0 (`8cc6b42`).** On a scored, non-TRAVEL night whose band
  position alone is unavailable, an acute yellow or confirmed red, or a likely off-signal, now shows Recover instead of dashed
  Steady (spec 10.1 and the haze table carry the exception). The haze drops the band reason, the new optional
  `ReadinessSummary.bandUnavailable` keeps it, and confidence is low. `AgeEngine.StatusItem`, the engines and every push are
  unchanged; the replay lab does not read the report builder, so no replay number moves. Knock-on effects: the settlement's
  `statusTier` column and an experiment unit's tier follow the display tier, so on red-only or likely-only nights they read Recover
  (yellow nights are never randomized). The same bump makes `BandCalculator.wrap` return 0 instead of 1440 for bedtimes on both
  sides of midnight. On the first launch after the update every stored report is rebuilt once with an `engineUpgraded` revision.
  Linux: 799 Insights, AgeEngine, replay-lab and VitalsCore tests pass. Mac: the full suite, especially `ReportSceneConsistencyTests`,
  `Phase7EndToEndTests`, `InsightsServiceTests` and `DailyReportSettlementTests`.
- **Mac round on `cf43ec0` (30 October 2026, `9144b34`): all green.** 3,986 unit tests passed (`DV_SLOW_TESTS=1`), the
  cross-source fix and decisions 1–3 included; Debug, Release, Internal and Beta built with 0 warnings; 67 of 67 UI tests passed;
  144 shots. `cf43ec0` (`main` + the animation + the takeover fixes up to Insights 1.3.0) meets the merge bar for `main`. **Roger
  approved the merge on 30 October 2026 ("合并")**: `main` is fast-forwarded to `cf43ec0` from Roger's Mac
  (`git push origin cf43ec07:refs/heads/main`; this session can push only its own branch). Wave 3 below sits on top of it and
  needs its own round before it follows.
- **Wave 3, started 30 October 2026 while Roger's Mac round on `cf43ec0` ran** (not in that round; the next one validates it):
  - **Figure origin (`27c8a7b`, `cfa0bfa`).** The drawn pose (standing, reading, resting, running) now uses the walk's origin, the
    ground under the hip (`FigureRig.FigureOrigin`, one rule for every pose source). This removes the 43.25 PSD px (about 4 pt)
    slide along the ground at every posture change; the soles stand where they did. What remains is the poses themselves: the
    drawn hip is 16–48 px lower and the lean differs (for the young body on 0–5° the head lands about 5 pt further ahead than
    before, level and old bodies line up better), which a transition from the clip player will smooth. Linux: the app probe and
    `FigureOriginTests`. Mac: `RigPoseSourceTests.postureChangeKeepsTheHip`, `RestPoseTests`; device: a real posture change.
    `docs/specs/ui-mocks/walk/render-rest.png` still shows the old origin.
  - **Store compaction after "Delete All Data" (`62c9456`, `470ff3b`, `6f7d715`).** The erasure service leaves a `compact-pending`
    marker file beside `default.store` (not in App Group defaults, which the deletion wipes). The next launch, before the app's
    writable container opens (never the widget's read-only one), runs `PRAGMA wal_checkpoint(TRUNCATE)`, `VACUUM` and the
    checkpoint again on a plain SQLite connection within 0.5 s (VACUUM is interrupted past the budget and rolled back), and clears
    the marker only when all three succeed. Busy, I/O errors and timeouts are logged, keep the marker and never block the launch;
    a VACUUM that times out on three launches is given up. A Linux proof against libsqlite3 (45 checks) shows the deleted bytes
    leave both the file and the WAL (426 KB → 16 KB). Mac: `VitalsStoreCompactionTests` (6) and the new `DataErasureTests` case;
    device: time it on an iPhone, and check that Core Data's history tables (keys and timestamps only) are not left behind.
    Not done: compaction after "Disconnect WHOOP and delete its data" (one line, but it would VACUUM a full store at launch; time
    it on a device first).
  - **The action-clip player in Swift (`6e191f4`, `eeea075`, `c7045c8`, `02088f9`).** `FigureClip` (the lab's `parseClip` rules, plus
    non-finite and out-of-range values refused with every problem listed), `FigureActionPlayer` (the foot-plant stop and start,
    crossfades, held loops, IK pins such as a seat, part swaps, draw-order arrangements, breathing, seeded `mulberry32` blinks,
    follow-through; `update(by:)` as the lab's `update(dt)`, `advance(to:)` for a clock) and `FigureActionPlayer.still(of:at:)`
    for widgets. Golden frames from the lab's own player (`tools/figure-rig/export_lab_clips.js` → `fixtures/lab-clip-frames.json`:
    17 scenarios, 2 meshes, 42 stills) match frame for frame: identical events, swaps, draw order and locomotion, joints within
    2.2e-6 px on Linux (tolerance 0.01 px). The walk's output is bitwise unchanged (2,165 poses hashed). An action's origin is the
    ground under its root (`FigureOrigin`'s doc): the hip while walking, the planted feet's ground once it stands or sits. Not
    wired into the app yet: when actions play is Roger's open question; `RigPoseSource` wiring and the attachment art come next.
    Linux: 275 FigureRig and source-guard tests after the merge, the app probe, the lab's player. Mac: the FigureRig tests against
    macOS's math library; device: the per-frame cost (2–4 ms a 30 fps frame in a Linux debug build, about 500 strips while sitting).
  - **Backend follow-ups (`d5852ec`, `d085c73`, `f2ea7e6`).** A time-zone change now also reaches the experiment unit service, the
    check-in and unwell-tag services and the WHOOP traffic governor (updated in place) and the profile reader (rebuilt); age in
    whole years already followed. The engine no longer relies on the coordinator's one-shot history signal: each stored snapshot
    carries a digest of the unlabeled rows it processed (`_observationsDigest` in `StoredEngineSnapshot`, additive; a snapshot
    without one is checked once), and a mismatch resumes from the newest checkpoint whose digest still matches (reason
    `processedRowsChanged`), so a signal lost to a crash or a failed WHOOP call gives the same result as a full replay
    (`SettlementCoordinatorTests.lostSignalAfterFailedSleepsEqualsFullReplay`, byte for byte). `EngineService.loadInputs` keeps its
    decoded records until `VitalsStore.observationRevision` moves (raw observation writes, Apple-night removal, and
    `forgetNightSourceTimeline()`, which the source switch, the import and both deletions call). No engine output changed. Mac: the
    new Storage, Ingestion and AppCore tests (`StoredEngineSnapshotTests`, `EngineCheckpointTests`, `EngineInputsCacheTests`,
    `ObservationRevisionTests`, three new `TimeZoneChangeTests` cases, `WhoopTrafficGovernorTests.adoptedCalendarDatesLaterRateLimits`)
    and the full suites; tests whose stored history changes without a forced replay now resume instead of advancing, so a replay
    count may need updating. Device: a manual time-zone change, then a check-in and a focus session.
- **Mac round on `e36257e` (30 October 2026, `43189ae`), wave 3:** Debug, Release, Internal and Beta built with 0 warnings; 67 of
  67 UI tests passed; 144 shots. The unit suite ran **4,035 tests with 1 failing**: `EngineInputsCacheTests.everyWritePathInvalidates`
  (5 issues, one cascade). Cause: the test's "changed Apple daily" kept the fixture's fixed `fetchedAt`, so the store refused it as
  stale (`applyObservation` keeps a changed row only under a newer stamp) and nothing was written; the cache was right not to read
  again, and every later expectation was one read ahead. Production stamps each re-read daily with the time of that read. Fix: the
  test's changed daily carries a later stamp. Linux: IngestionTests type-check clean against the stubs. Wave 3 otherwise meets the
  merge bar once this test passes on the Mac.
- **Wave 4, 30 October 2026 (backend first; Roger: predictions that fit the body, a picture that follows it fast):**
  - **The walk pauses while it cannot be seen (`169542b`).** Both figure layers share one clock (`SceneAnimationClock`, a
    `TimelineView(.animation(minimumInterval:paused:))` that holds its last frame); the walk resumes from the clock's time. It pauses
    when the app is not active, when the figure itself is scrolled out of sight (`SceneViewport`, the figure's reach against the scroll
    view's bounds: with Notes open the hill's foot can stay visible while the figure is gone), and under a full-height sheet
    (`HomeSheetCover`, 0.6 s after the sheet starts opening). The session-end sheet at 72 % keeps it walking (the head shows above it;
    the stretch plays then); dragged to full height it pauses. A paused walk also stops `WashFrame`'s per-frame offscreen pass. Mac:
    `HomeSheetCoverTests`, `SceneViewportTests`; device: an Instruments energy check with Notes scrolled and a sheet open, and the
    figure after a sheet is swiped away.
  - **The stretch after a focus session (`584ac13`, `1e5abb6`, Home's `focusEnd` in the merge `e5a29ef`).** Following Roger's decision
    (D-UI-16), `RigPoseSource` plays the clip player's `stretch` from `SceneRenderContext.focusEnd` (Home passes the session's end,
    kept through its 15-minute retention), then one step, then blends the walk in over 0.5 s (the bodies agree within 0.1 px, the
    scarf tip by up to 20 px). Frames depend only on the walk and the time since the end. Only the walking posture stretches (after
    a reading session at a desk the recognizer usually gives sitting, so it does not show then); the switch into the stand at the end
    is still a cut; widgets and Reduce Motion keep their stills. The first frame costs about 12 ms, later ones 0.13 ms (Linux,
    optimized). Review media: `docs/specs/ui-mocks/actions/app-focus-end-stretch.gif`, the three clips rendered from the Swift player
    (`swift-*.gif`), and the walk GIF and `render-rest.png` re-rendered with the eye order and the shared origin. Mac:
    `RigPoseSourceStretchTests`; device: the stretch on Home after a session.
  - **LP6 shadow groundwork (`6df8ce9`, `1beb7af`).** Roger let the LP6 protocol's §15 recommendations stand (30 October 2026).
    Issued-forecast records now carry, additively, the full issue-time `ForecastInputs` with their availability, F0-fixed under the
    reference parameters, the issue trigger and a shadow block of five C1 entries (`C1-λ0.25` … `C1-λ4`). `PersonalOffsetCalibration`
    (SceneEngine, pure) implements protocol §3 and §6: the weekly Monday 00:00 cutoff, 5-minute corrections, 45–75 min matching, the δ
    grid −0.08…+0.12, Σ|error| + λk² with the protocol's ties, δ = 0 without data. `IssuedForecastRecorder` writes the block through
    `PersonalOffsetShadow`; nothing that draws reads it (a source guard and byte-identical snapshot tests). Stored F0 bands and C1
    entries recompute bit for bit, also from a restored encrypted backup; lr-inspect 6d reports this with operations-only lines (no
    outcome scores). No version bumps; the display is unchanged. Linux: 781 SceneEngine, Insights, Ingestion and VitalsCore tests.
    Mac: `PersonalOffsetShadowTests`, `ShadowForecastLinesTests`, the AppCore, InspectCore and Storage suites; device: the first
    issue's cost (expected under 0.3 s). **Open for Roger:** a record grows from about 0.9 KB to 4.4–6 KB (the full sleep history is
    needed to recompute bit for bit), roughly 35–45 MB a year at 20 records a day. Before a trial: LP2's typed energy record still
    lacks the question id and version, the exposure (the sky shown when answering) and the surface; enrolment and consent; the
    analysis scripts.
  - **LP4 Steps A and B: a current-energy axis (`0ff1cfa`–`aed5882`), no visible change.** Spirit gets its own axis behind
    `SpiritPolicy.morningTier` (the default, today's tier-coupled spirit; a pre-change golden of 90 compositions pins it, so SceneEngine
    stays 3.8.0). `CurrentEnergyPolicy` uses a valid explicit energy answer (3 h, cut by a recorded sleep that starts after it and by
    04:00, 5-minute corrections); without one, **Roger's LP4-D10 change (30 October 2026): a prediction from the two-process forecast
    with the person's parameters**, on the sky's 5-minute grid, low exactly when the sky rains and high whenever it is clear (marked
    "predicted"); else unknown. One constant (`CurrentEnergyPolicy.fallback`) switches the fallback to unknown. The "drained" line at
    θ + 0.08 is the lane's own provisional value (confidence low). With the initial parameters an 8 h night reads high until 12:55,
    steady through the dip, low from 20:00, drained from 21:15; a 3 h night reads drained all day. AppCore threads the inputs into
    `SceneInputs` and keeps a shadow reading (`SceneService.shadowSpiritReading()`); lr-inspect section 6e prints the Step B freshness
    table (`CurrentEnergyFreshness`, rules fixed in code). **Step C** (switch the policy, a predicted spirit timeline in the snapshot
    so widgets change on time, the "Energy" readout marked "estimated", `ReloadBudget.Reason.checkIn`, spec, methods page, version and
    fingerprints) waits for Roger's go after a Mac round. Linux: the full suite (2,329, only the known fingerprint tests fail). Mac:
    the AppCore, InspectCore and WidgetCore tests, the golden on macOS's math library.
  - **Update latency (`86c791b`, `537454d`, `50815e9`, `163b690`; SceneEngine 3.9.0).** The picture now follows the body within one
    5-minute bucket while the app is open (`docs/research/2026-10-30-update-latency.md` has the before/after table). Recognition
    re-reads the last hour of buckets, so a late Watch sync corrects the posture; a live refresh runs 20 s after each bucket while the
    app is open (`TriggerHub.liveRefresh()`), and Home redraws after every refresh (it used to wait up to 60 s). The widget reloads for
    posture and position only when its picture changes (moves under 0.02 of the road add up until they show); reloads while the app
    is in the foreground go as `.foreground`, which WidgetKit does not count, and spend no daily cap (the spec's caps are unchanged).
    Sleep writes without a new settlement and check-ins refresh at once. SceneEngine 3.9.0 puts the pose's own time changes on the
    timeline (`basePostureTimeline`: reading 10 minutes into sitting, resting from habitual bedtime − 30 min), so the app and the
    widget change the pose on the minute; older snapshots and any pose that holds expand as 3.8.0. What remains is the system's:
    Watch-to-iPhone sync and the hourly background deliveries for steps and heart rate. Mac: `UpdateLatencyTests` (13), the AppCore,
    WidgetCore and AppPresentation suites; device: a walk with the app open, the widget on returning Home, 15 minutes sitting with the
    app closed.
  - **Merged-head check (Linux):** the LP4 golden (`MorningTierGoldenTests`) hashed the composition with `SceneParameters.sceneVersion`
    in it, so the update-latency lane's bump to 3.9.0 moved the hash with no change in the picture (confirmed by reverting that lane's
    engine files: the golden passed). The golden now pins the version string it was recorded under and compares the composition
    itself. Full suite: only the known bitwise-fingerprint tests fail; `app-typecheck/run-all.sh` exit 0.
- **Mac round on `66e0869` (31 October 2026, `887cd37`), wave 4:** Debug, Release, Internal and Beta built with 0 warnings; 67 of 67
  UI tests passed; 144 shots. The unit suite ran **4,147 tests with 2 failing**, both in `UpdateLatencyTests` and both the tests' own
  arithmetic: the fixture ladder moves the figure about 2.64e-5 of the road per step below 4,000 (0.2133/4000 ÷ 2.0181), not the
  5.5e-5 the tests assumed, so 540 steps (0.014) and three 162-step moves (0.013) never reached the 0.02 visibility threshold. With
  the real slope the observed reloads are exactly the expected behaviour (rounds 2 and 4 reload, 1 and 3 do not). Fix: 288-step
  moves (0.0076, 0.0152, 0.0228: the third shows) and 1,080-step moves (0.0285 each). AppCoreTests type-check clean against the
  stubs. Everything else in waves 3 and 4 passed on the Mac (the inputs-cache and golden fixes included).
- **Merge into `main` approved (Roger, 31 October 2026: "合并"), after the targeted re-run of `UpdateLatencyTests` on his Mac.**
  `main` is fast-forwarded to `fefef69` from Roger's Mac (this session can push only its own branch): the animation, the takeover
  fixes, Insights 1.3.0, waves 3 and 4. The earlier approval for `cf43ec0` is superseded (that push was never made).
- **Not done in this round, by choice:**
  - Device-only performance checks of the walk (see the figure handoff's backlog): Home's `WashFrame` re-composites the whole
    masked picture every frame, and nothing pauses the walk while the picture is scrolled off or under a sheet.
- **Open decisions for Roger** (recommendations in brackets; unanswered items follow them; 1–3 are done as recommended, see above):
  1. When a sick user's slope band is unavailable (five or more nights tagged unwell), a yellow or red acute night shows dashed
     Steady instead of Recover (`AgeEngine.StatusItem` returns nil before the recover check; spec 6.5 and 10.1 say R2 forces the
     lowest tier and likely means Recover). [Show Recover on the display tier only, in `DailyReportBuilder`, with an Insights bump
     that also carries the `wrap` fix; no push changes.]
  2. Backup passphrase: today one character is accepted, and a backup holds years of health data. [At least 8 characters, with a
     plain hint under the field.]
  3. The Live Activity's lock-screen cost sentence (heart-rate based) is not marked privacy-sensitive, while the in-app end sheet
     is. [Mark it `privacySensitive`, so a locked phone shows it redacted.]
  4. Remote branch cleanup: this session cannot delete branches on GitHub (its access is scoped to its own branch). The command for
     Roger's Mac, which archives the three branches with commits of their own as tags first, is in section 5. [Run it after the Mac
     round.]
  5. Two engine improvements that would change behaviour-layer output and need a preregistration: the weekly sleep-midpoint SD
     test leaves out the finished week's Sunday night, and the SWC band's "≥ 5 nights in the first 8 weeks" rule uses the row index,
     so it is not applied again after a cold-start reset. [Leave both for a preregistered round after launch.]
     Drafted on 30 October 2026, awaiting Roger's approval (nothing runs before it):
     [behaviour week's Sunday night](plans/2026-10-30-behavior-week-sunday-night-preregistration.md) (the night is not lost: the
     newest week is judged on ≤ 6 nights only until the next week counts it with 7) and
     [SWC early phase after a cold-start reset](plans/2026-10-30-swc-early-phase-cold-start-preregistration.md) (the rule never
     applies after any reset; untested by the standard populations, which hardly ever have a 61-night gap). Each would bump
     ModelEngine only on adoption. Mac rounds keep `--skip-replay`: the close-out's replay step rewrites section 37.

## Roger takes the round 6 fixes (31 October 2026, `claude/animation`)

Roger: "先换上".
- **Adopted as canonical clips:**
  - `scratch_head` ← `scratch_head_far_close`, the far hand on the crown.
  - `wipe_sweat` ← `wipe_sweat_far_soft`.
  - `shrug`, `wave` and `yawn` ← their `_soft_entry` variants.
  - `stand_up` ← `stand_up_release`, `sit_look_around` ← `sit_look_around_elbow`, `shade_eyes` ← `shade_eyes_order`.
  - The replaced files are frozen as `tuning-examples/sources/<clip>.before-2026-10-31.json`, and the earlier edit lists point at them.
- **The stop/start hop fix** (`claude/stop-start-hop`) is merged.
- **Product triggers stay off.** Turning them on is a new behaviour, not a swap, and waits for Roger's word.
- **Tool and test updates:**
  - The side-view check no longer flags a far hand whose target is the head, since it belongs behind the head.
  - Every canonical clip is clean.
  - The tests that used the old near-hand scratch as an example read its frozen copy.
  - The Swift tests expect the far-hand scratch.
  - The probe's shared scratch folder in /tmp must be cleared when another worktree has used it: a stale link broke one run.
- **Checks (Linux):**
  - FigureRigTests|VitalsCoreTests 303 passed, Swift resources and goldens regenerated, `app-probe check` passed.
  - `test_player` 39, `test_motion_tune` 22, `test_pose_maker --editor` 12, `test_characters` 8, `clip_check` exit 0.
  - `audit`: every canonical clip clean.
  - `audit --transitions`: every clip "nothing clearly visible" or below.
- **Media:** the review GIFs of the eight clips are redrawn.

## Round 6: interim joint and hand art, transitions, the main reconciliation (31 October 2026, `claude/animation`)

Roger: "有些画师没覆盖到的关节连接和手势你能按照风格自己生成补齐吗，这个还是有点怪异，动作库里有很多衔接都不自然", then "还能做什么，我要睡了不要停" and
"达到上限了定时检查重启". An hourly scheduled task resumes the lanes after a usage limit and integrates them.
- **Interim art from her own paint** (`claude/art-fill`), made with NumPy and Pillow only: no generative model, D-UI-2. Each piece is marked `interim`, with the step 2 layer that replaces it.
  - Joint ends, now at the spec's minimum: hips, knees, ankles, the upper-arm ends, the far elbow and the neck. They are drawn by the step 2 rig only; the walk still draws her original parts.
  - Six hand shapes: near open, fist, scratch and hold; far fist and scratch. Also a yawning mouth, and smiling and upward eyes.
  - Left for her: the wrists (cuffs too short), a palm-up hand, the far open hand and a pointing hand.
  - The app bundles 9 attachments (19,956 bytes); they show only in DEBUG previews.
  - The fold on the inside of a deep bend is the rig's skinning, not art (backlog 3).
  - Review: `docs/specs/ui-mocks/art-fill/index.html`.
- **Transitions** (`claude/transitions`):
  - `node tools/motion.js audit --transitions` plays each clip in context and ranks visible seams.
  - Variants for Roger in `tuning-examples/transitions/`:
    - `sit_look_around_elbow` (the far elbow flipped 147 px in a step);
    - `wipe_sweat_far_soft`;
    - `shrug_soft_entry`, `wave_soft_entry` and `yawn_soft_entry` (the arms were flicked in from the walk in 0.12 s);
    - `shade_eyes_order`;
    - `stand_up_release`.
  - Three head scratches: `scratch_head_far_behind`, `scratch_head_far_close` (recommended) and `scratch_head_near_nape`.
  - New operations: `fade`, `ik`, `order`, `swap`, `key`.
  - A `pose` wrapping bug is fixed, along with the scene GIFs for seated and over-the-walk gestures.
  - A player defect: the stop/start hop (backlog 11). Fixed in `lab/rig.js` and the Swift player on `claude/stop-start-hop` (the
    walk unchanged; the stop/start fingerprints and goldens changed); it waits for Roger's OK and is not merged.
  - Review: `docs/specs/ui-mocks/actions/transitions/index.html`.
- **Poses:** `hand_head` and `wipe_brow` were rebuilt with the far hand, and the pose check now errors on a raised near arm folded back (133 poses, 0 failing).
- **`main` into the animation work** (`claude/animation-main`, a separate branch; `b468f5b`, round 6 included):
  - One clip player: ours, with `main`'s API and guards ported. `main`'s first player and its pre-rig-v2 goldens are retired.
  - `main`'s walk work and the focus-end stretch are kept on `main`'s own path, running on our player.
  - Release is `main`'s behaviour: the far knee moves up to 0.5 pt during the stretch, because the standing feet are pinned.
  - Checks on Linux: the full `run.sh` (2,402 tests, only the 16 known fingerprint failures); FigureRig and VitalsCore 322; `app-typecheck` status 0; `app-probe` passed with no seam holes; all lab tests.
  - It needs Roger's Mac round before any merge into `main`.
  - Left for Roger: whether the app's stretch moves to the library's version 2 `stretch`, whether the stretch draws closed eyes, and the trigger table.
- **The stop and start hop** (`claude/stop-start-hop`, `0ed5d19`, waiting for Roger's OK; not merged):
  - The hip clamp now eases in and out over each transition's ends, and feet ease into and out of the minimum.
  - Repro hops go from −2.2, +4.1, −3.9 and +4.5 px to under 1 px, continuing the walk's own motion. The audit's eight player hops are gone.
  - The steady walk, meshes and metrics are unchanged; the `player` fingerprint changes, and the springs settle within 1.5 s.
  - Swift matches within 0.0007 px. FigureRigTests pass; `test_player` 39.
  - GIF: `docs/specs/ui-mocks/actions/transitions/stop-start/stop-start.gif`.
- **Checks (Linux, after both merges):**
  - FigureRigTests|VitalsCoreTests: 303 passed.
  - `build_figure_parts`, `gen_art` and `make_standins --check`: all match. `app-probe check`: all passed.
  - `test_player` 38, `test_motion_tune` 22, `test_pose_maker --editor` 12, `test_characters` 8.
  - `clip_check`: exit 0. `audit`: 43 clips, 8 with side-view warnings (all known; fixes wait for Roger).

## The reversed head scratch; this branch as the animation entry point (31 October 2026, `claude/animation`)

Roger: "播放器你能调用就行，推到一个分支并告诉其他agent以后涉及动画可以调用。这个挠头还是反关节不合理".
- **The branch.**
  - `claude/animation` was deleted on GitHub by the takeover session's branch cleanup (its list in this file on `main`, item "Remote branch cleanup") and pushed back from this session with all of rounds 2–5. Nothing was lost.
  - `main` has its own older Swift player and the focus-end stretch. Merging `main` in gives 23 conflicts, so it was aborted pending reconciliation. Roger does not need the two players merged now: he asked that the player be callable from this branch, and that other agents use it.
  - The handoff now opens with "For any agent": which calls to make, the DEBUG switches, the tools, and "do not delete this branch".
- **The head scratch.**
  - As played, the chosen B held the near upper arm 42° past vertical with the elbow bent about 80° backwards, keyed that way, with the hand target's `fold: back`.
  - The side-view audit missed it: it treated elbows past −30° as "pointing back by design". New check `SIDE.raisedReversed`: a raised near arm with its elbow folded back past −30° is a warning. It flags `scratch_head` and `wipe_sweat` (and their earlier variants).
  - Near-hand fixes all cover the face in this side view, because the shoulder sits at the front of the neck and the bones don't foreshorten. Tried: elbow forward and up, elbow up behind the head, and the hand above the ear in three placements.
  - So `scratch_head_far_hand` and `wipe_sweat_far_hand` (`mirror` on the arms) use the far hand, whose arm is drawn behind the head. Both have no side-view warnings. They wait for Roger; `test_motion_tune` lists the two canonical clips as flagged until he adopts the fixes.
- **Checks:** `test_motion_tune` 20 passed; `clip_check` and `check` on both variants 0 errors (the far scratch hand's target is at full reach, a warning).
- **Next:** Roger's choice on the two far-hand variants. The catalogue pose `hand_head`, captured from the old scratch, has the same reversed elbow and should follow; the pose maker's own check does not catch it yet.

## Animation round 5: actions in the app (DEBUG), rig loose ends, editor version 3 (31 October 2026, merged into `claude/animation`)

Roger: "继续？" Three lanes on what did not wait for his answers, merged into `claude/animation`:
- **Actions in the app, DEBUG only** (`claude/app-actions`):
  - `FigureActionStage` (FigureRig) drives the player or the director on the screen's clock. `RigPoseSource` draws it, places the figure at the player's `distance`, skips hidden parts and draws attachments.
  - Three eye attachments (2,698 bytes) are cut by `build_figure_parts.py`.
  - An adaptive strip budget (3 px, or 6 px past 260 strips) keeps seated clips at 228–254 strips against the walk's 183.
  - Launch arguments `-DVFigureClip <clip>`, `-DVFigureDirector YES`, `-DVFigureTriggers YES` and `-DVFigureAt <s>` are compiled only in DEBUG. Release is unchanged; no trigger is wired.
  - The recommended trigger table (`FigureActionTriggers.recommended`) waits for Roger. Turning it on is one change: `FigurePoseSources.triggers`.
  - `UITests/FigureActionsTests` saves screenshots of sit_down, scratch_head and step_forward for the Mac round.
- **Rig loose ends** (`claude/rig-fixes`):
  - Thigh limits are measured against the pelvis (`R.jointAngle`), so lying and ground poses no longer trip the lint.
  - The level-ground tools set slope 0.
  - The hand's reach point stays the palm. New `HAND_TIP` and a lint for drawn fingers in the ground flag `pick_up` (about 30 px) and `crouch_tie_shoe` (about 50 px); these are for Roger, since fixing them changes what plays.
  - `stand_up`'s near hand gets `fold: forward`; the reference is bit-identical.
  - The 4 pt posture jump is written up for the renderer (handoff backlog 2).
  - `wipe_sweat` has two variants for Roger; B is recommended.
  - Every clip plays bit-identically on the reference; goldens and walk fingerprints are unchanged.
- **Editor version 3** (`claude/editor-v3`):
  - Authors feet by stance and relative foot targets, with a stand toggle; the version follows the keys.
  - Fixed: stance clips threw an error while drawing.
  - Another body is shown beside hers; editing stays on her.
  - The pose panel groups the 133 poses by family, with search, thumbnails and 等画 badges.
  - `editor_check`: 195 checks; tour `editor-v3-tour.gif`.
- **Integration:**
  - `test_characters` measures slope poses on their own slope and compares sinking against the reference's own depth (8 passed again).
  - `pose-maker.js` reads limits through `jointAngle`.
  - The editor tap check was flaky about one run in four: the tap after a drag lost its click to the drag's momentum. The check now waits for it to settle (8 of 8 runs pass); the editor's touch controls get `touch-action: manipulation`.
  - The director's doc comment now says the table is bundled.
- **Checks (Linux):**
  - FigureRigTests|VitalsCoreTests: 303 passed. `app-typecheck/run-all.sh`: status 0; App and Widget have 0 errors and 0 warnings in four configurations; the UI tests show only the 5 known Linux `NSPredicate` gaps. `app-probe check`: all passed. `build_figure_parts --check`: matches.
  - `test_player` 38, `clip_check` exit 0, `test_motion_tune` 20, `test_pose_maker --editor` 12, `test_characters` 8, `test_pose_map` 9, `editor_check` all passed.
  - `pose.js check`: 0 failing. `make_standins --check`, `test_character.py` and `test_psd_read.py` OK. `audit`: 41 clips, 3 flagged (stretch_big_a, stretch_big_b, wipe_sweat).
- **Next:** Roger's answers (the trigger table, `stretch_big_b2`, the wipe_sweat variant, the pose sheets), then the Mac round on this branch: zero-warning builds, the new rendering and UI tests, and the screenshots.

## Animation round 4: the one-sentence platform (30 October 2026, merged into `claude/animation`)

Roger: "把平台搭建好确保以后我给你不同年龄，姿态的画你都能套入到骨架并生成相应的姿势，姿势准备齐全，我一句话你就能操作那个平台生成".
Four lanes, merged into `claude/animation`:
- **Feet** (`claude/feet-relative`):
  - Clip format version 3: feet by stance (`footFront`/`footBack`) and relative foot targets. The older Swift reader refuses version 3.
  - Fixed in both players: the additive-exit root jump, and a hand-over that moved the stand one step late.
  - New clips: `kick_stone`, `step_forward`, `step_back`, `shift_weight`, `sit_stretch_legs`.
  - 13 Swift golden sequences within 0.001 px.
- **One sentence** (`claude/motion-compose`):
  - Beat sheets (`longroad-motion-beats`) compile into clips (`compose`). `style` covers ages and moods.
  - `motion.js make` runs compose, style, check, stats and preview in one command, with variants.
  - `audit` adds side-view checks: the broken-looking overhead arm, a backward elbow, the arm across the face, a hand inside the head.
  - Four worked sentences are in `docs/specs/ui-mocks/actions/compose-examples/`. The skill and the procedure doc cover flows (a)–(f).
- **Characters** (`claude/character-rig`):
  - `tools/psd_read.py` reads PSD with no dependency. `tools/character.py add|check|list` imports a figure by layer names and its `pivots` layer.
  - Retargeting by body proportions is in FORMAT.md, "Characters and retargeting"; her figure plays bit-identically.
  - Walks by age (`middle`, `older`, `child`; C untouched).
  - TEST-ONLY bodies `test_elder` and `test_child`, made from her parts, with sheets in `docs/specs/ui-mocks/characters/`.
  - Character pickers in the lab and the editor. Handoff: [handoffs/characters.md](handoffs/characters.md).
- **Poses** (`claude/pose-maker`):
  - `lab/pose-maker.js` compiles pose recipes on any body, with balance, contact, limits and the side-view checks.
  - `tools/pose.js` has make, check, compile, sheet, list, grid, fit, overlay and save, plus the annotation page `build/pose-fit.html`.
  - The catalogue grows from 35 to 133 poses in 9 families: 105 from recipes, 28 captured; 8 wait for props.
  - Fitter round trips: 1.9 px mean exact, 8.1 px with 3 px noise.
  - The docs are in `clips/POSES.md`.
- **Integration:**
  - `rig.js` conflicts were resolved: `evalStatic` retargets, then resolves stance names.
  - Generated pages were rebuilt.
  - The skill and the procedure doc now name the shipped commands.
  - LIBRARY.md's pose table now points to POSES.md.
  - The handoff lists the loose ends (backlog 10).
- **Checks (Linux):**
  - `run.sh --filter "FigureRigTests|VitalsCoreTests"`: 284 passed. `sync_clips.py`: 25 clips.
  - `test_player.js` 36, `test_motion_tune.js` 20, `test_pose_maker.js --editor` 12, `test_characters.js` 8 (true after the character merge; after the pose merge two of its tests failed, unnoticed until round 5, which fixed them), `test_pose_map.js` 9.
  - `test_character.py` and `test_psd_read.py` OK.
  - `clip_check.js`: exit 0. `pose.js check`: 133 poses, 0 failing. `editor_check.js`: all passed. `make_standins.py --check`: up to date.
- **Next:** show Roger the pose catalogue, the sentence examples and the test elder. Then the Mac round on this branch before any merge.

## Roger's first tuning picks (30 October 2026, `claude/animation`)

Roger: "bb，第三个伸懒腰好像把手臂反关节折叠了像骨折一样。修改。" Read as B for the first two comparisons as his app listed them, and a fix
for the third (the log quotes it, so he can correct the reading):
- `scratch_head` and `sit_down` are now their B variants.
  - The earlier examples rebuild from frozen copies in `tuning-examples/sources/`.
  - Swift resources and goldens were regenerated; `FigureClipTests` no longer pins the two clips' old durations.
  - The two review GIFs were redrawn.
- `stretch_big_b2` fixes the stretch, shown to Roger, not yet canonical.
  - The arms had stood 30 degrees past vertical with the wrists bent back 33 degrees.
  - Now they stand 15 degrees past vertical, the shoulders lift and draw back so the arm passes beside the face, and the wrists are nearly straight.
- The skill `figure-motion` gains three rules:
  - the current bundling;
  - freeze a canonical clip before overwriting it;
  - look at overhead arms large.
- Checks:
  - FigureRigTests|VitalsCoreTests: 282 passed;
  - test_player: 31;
  - test_motion_tune: 13;
  - clip_check: 20 clips, 0 errors;
  - editor_check: all passed.

## Animation round 3: player, tuning by words, motion library (30 October 2026, merged into `claude/animation`)

Roger: "继续做播放器，我需要那个调试根据我的prompt而非我自己来。储存一些通用动作与相对应的骨架动作". Three lanes, merged cleanly:
- **Swift player v2** (`claude/player-v2`):
  - `FigureActionPlayer` reads clip format version 2 and runs rig v2: look-at, the new hand spaces, springs, pins, weighted exits.
  - Stand feet are pinned exactly, so they no longer drift or jump.
  - The step 2 slots (`FigureSlot`, `slotPose()`) and the director table (`FigureStates`, `FigureDirector`) are ported.
  - `sync_clips.py` bundles the lab's own `clips/` again.
  - 10 golden sequences match the lab within 0.001 px. The walk is bit-identical.
  - `FigurePart` gained no cases (the app's art generator owns that switch). The renderer and triggers remain (handoff backlog 4).
- **Tuning from Roger's words** (`claude/motion-prompt`):
  - `lab/motion-tune.js`: 15 clip operations, including retime, amplitude, hold, anticipate, overshoot, delay, pose, touch, look, mirror and vary.
  - `tools/motion.js`: tune, apply edit lists, stats (plain-word motion checks), check, preview (GIF, contact sheet, motion paths), compare.
  - The vocabulary and procedure in [handoffs/prompt-to-motion.md](handoffs/prompt-to-motion.md), and the repo skill `.claude/skills/figure-motion/`.
  - `clips/TUNING-LOG.md`, with three worked examples in `docs/specs/ui-mocks/actions/tuning-examples/`.
- **Motion library** (`claude/motion-library`):
  - 35 key poses in `clips/poses.json`, loaded by the editor's pose panel.
  - 15 new draft clips, indexed in `clips/LIBRARY.md` (use, timing, key poses, art each waits for).
  - The page `docs/specs/ui-mocks/actions/library.html`, with a GIF and a contact sheet per clip.
  - Dropped: `shake_head` (a side view can't show it), `kick_stone` and `sit_stretch_legs` (a foot can't move from where it stands; backlog 8).
- **Integration:**
  - Swift bundles all 20 clips.
  - Editor and library pages rebuilt.
  - `motion-tune.js` fixes found once the library's clips met the tuning tests:
    - a touch that emptied a hand's weight track crashed;
    - an operation's result now takes the version its keys need, so mirroring twice gives version 1 back.
  - The test now fails on a crash rather than counting it as a refusal; refusals are budgeted per operation; slopes are compared to 2e-4 after a retime round trip.
  - The editor's export keeps `pins` and `springs`.
- **Checks (Linux):**
  - `run.sh --filter "FigureRigTests|VitalsCoreTests"`: 282 passed, with `sync_clips.py --check` matching 20 clips.
  - `test_player.js`: 31 passed.
  - `test_motion_tune.js`: 13 passed.
  - `clip_check.js`: 20 clips, 0 errors.
  - `editor_check.js`: all checks passed.
- **Next:** show Roger the library and the three tuning examples. Then the renderer and triggers in the app, relative foot targets, and the Mac round on this branch before any merge.

## Animation bench, round 2 (30 October 2026, merged into `claude/animation`)

Roger: "在获得素材之前继续搭建动画骨架创造台，可以参考github一些已有项目，继续完善动作骨架". Four lanes, merged cleanly:
- **Research** (`claude/anim-research`): `docs/research/2026-10-30-animation-tools-survey.md`.
  - It surveys DragonBones, Spine (concepts only), Rive, Godot, three.js, Theatre.js (its editor package is AGPL-3.0, so concepts only), Blender, Live2D, IK and springs, and video pose.
  - Main advice: keep our track player and add a small director table.
- **Rig v2** (`claude/rig-v2`):
  - Slots and attachments under the step 2 names, with stand-ins cut from her parts (`tools/make_standins.py`).
  - A waist joint (chest over pelvis), a shoulder cap, look-at, more IK spaces, per-bone springs.
  - Clip format version 2 with motion lints.
  - Stand feet pinned exactly (no drift, no hand-over jump).
  - The walk is bit-identical.
- **Editor v2** (`claude/editor-v2`):
  - Graph editor, motion paths, pose library with mirror, auto-key and dopesheet tools, ghosts.
  - A state-machine preview whose table, `clips/states.json`, is the contract for app triggers.
  - A checker, iPad touch and Chinese help; tour GIF `docs/specs/ui-mocks/actions/editor-v2-tour.gif`.
- **Swift clip player** (`claude/clip-player-swift`): `FigureActionPlayer` in `FigureRig` plays format version 1 over the walk, matching the lab within 0.01 px on five sequences. `PartPose` gains an additive `attachment`.
- **Integration:** the lab's clips are now version 2, so `tools/figure-rig/sync_clips.py` bundles the frozen version 1 copies (`tools/fixtures/clips-v1/`) until the Swift player reads version 2. The copies differ from the bundled ones only in their `$schema` path. The editor copy is rebuilt on the merged rig.
- **Checks (Linux):**
  - `run.sh --filter "FigureRigTests|VitalsCoreTests"`: 267 passed (with `gen_art.py` and `sync_clips.py --check`).
  - `test_player.js`: 31 passed.
  - `clip_check.js`: all clips play, 0 errors.
  - `make_standins.py --check`: up to date.
  - `editor_check.js` on the rebuilt editor: 135 passed.
- **Next** (handoff backlog): the Swift player on version 2 and rig v2, the renderer drawing attachments, triggers once Roger decides when actions play, and the editor tried in Safari and on an iPad.

## Figure animation consolidated on `claude/animation` (29 October 2026)

Roger: "把动画这部分的进度放到github一个分支方便以后的agent调用，这个还需要很多改进". `claude/animation` = `claude/walk` (the walk in the app) + `claude/action-editor` (clip format, JS player, action editor, Vision draft tool, three prototype clips) + `claude/parts-spec` (the illustrator's step 2 brief). The one conflict, two tool rows in the lab README, kept both. **Handoff: [handoffs/figure-animation.md](handoffs/figure-animation.md)** (state, architecture, commands, open questions, improvement backlog).
- **Checks (Linux):** `run.sh --filter "FigureRigTests|VitalsCoreTests"`: 247 passed (with `gen_art.py --check`); `test_player.js`: 10 passed; `clip_check.js`: every clip plays to the end.
- **Mac round on `claude/walk` at `6226083` (29 October 2026, `d858dc3`), the walk in the app:**
  - Debug, Release, Internal and Beta built with **0 warnings**.
  - **63 of 63 UI tests** passed; 144 shots.
  - The unit suite ran **3,912 tests with 1 failing**. The commit message does not name it: Swift Testing printed its failure glyph (U+100884), which the script's `✘` pattern missed, and the three lines it did catch are SwiftData permission messages. The script now also matches `Test … failed after` and `recorded an issue`; this takes effect from the round after next, because the script runs the copy it read before its own pull.
  - **The failing test:** "Cut into four slices per part … no seam, no outline drawn twice" (`FigureStripTests`). The sliced figure was **darker by 18 of 255** at its worst channel, against a bound of 16; no seam (lightening) was reported.
  - **Fix (not verified on the Mac yet):** the test keeps 16 for seams but bounds darkening separately at 32. A doubled outline is about 90 darker (+48 % alpha on the outline), up to 120 in the renderer lane's simulation, so 32 still catches it, while 18 is the noise of drawing through a layer. The message now also counts the channels darker than 16.
  - **Checked on the Mac (29 October 2026):** Roger ran `swift test --filter FigureStripTests` on `claude/animation` at `b021f25` and both tests of the suite passed (2 of 2, including the seam test). The full suite runs again in the next Mac round on this branch.
- **Picture guides for the parts brief (29 October 2026):** Roger found the written brief too abstract for the illustrator, so `docs/ui-artist/parts-v2/visual/` now has 12 images in plain Chinese: the 20 parts on the figure (two maps) and as cards, the torso split, the far limbs to lengthen, the joint rule, four covered-end lines to erase, the 15 pivot dots, the hands, eyes and mouths, the shoulder cap and the Procreate layer order. Only her art and plain diagram shapes; emoji appear only as gesture and face references, labelled as such. Generator: `examples/character-parts-lab/tools/parts_visual.py` (Pillow and NumPy; reproducible). The brief itself does not link them yet.
- **Animation tools survey (30 October 2026, branch `claude/anim-research`, documents only):** [research/2026-10-30-animation-tools-survey.md](research/2026-10-30-animation-tools-survey.md) compares DragonBones, Spine (concepts), Rive, Godot, three.js, Theatre.js, OpenToonz, Synfig, Blender, Live2D, IK solvers, secondary motion and video pose tools with the bench, and ranks editor work (must-have before the parts arrive: v2 slot and attachment names, format v1.1 before the Swift player port, motion lints, a pose library with mirror, motion paths, chain ghosting, retime tools, key mode, a Safari and iPad pass). Not adopted; Spine's, Rive's, Godot's and three.js's own doc sites were unreachable from the session, so the Spine concepts are unverified there.
- **Not done:** a full Mac round on `claude/animation`, the device check, the Swift clip player, and Roger's three answers for the parts brief. The branch is not merged into `main`.

## Walk animation: the normal walk from the illustrator's parts (28 October 2026, branch `claude/walk-base` and lanes)

Roger: "现在进入动画阶段组织一个团队，目前动画的正常走路姿势怎么优化，基于原作人物的腿设计应该是稍微大幅度地走路，现在把正常走路这一步做好". Today the app's figure is five painted pieces with a bob and a scarf swing; its legs never step. The illustrator's PSD parts (20, cut at the joints) and the parts lab, a JS skeleton tuned over five rounds of Roger's feedback, are on `claude/character-parts-lab` and were never brought into the app.
- **Base (`claude/walk-base`):** a new pure target `FigureRig` (Foundation only; built and tested on Linux through `Package.swift.linux`) holding the pose types the lanes share: `FigurePose` → `PartPose` → `StripPose` (a slice of a part image and its affine map into figure space, in PSD pixels), `RigRect`, `RigAffine`, `FigurePart` (the PSD's 20 parts).
- **Lanes:**
  - `claude/walk-lab`: the lab brought onto the base, with three walk variants of rising amplitude and review media for Roger.
  - `claude/figure-rig`: the skeleton ported to Swift.
  - `claude/figure-render`: the app-scale part images and the SwiftUI renderer.
- **Roger's choice (28 October 2026):** walk **C** (+30 % stride, a quicker beat), and the figure stays at its spot for now ([D-UI-16](specs/ui-design-decisions.md)).
- **Integrated on `claude/walk`:** the three lanes are merged, and `RigPoseSource` is the app's pose source.
  - It maps body and spirit to the rig.
  - It keeps one rig per walk behind a `Mutex`, and a still per walk and phase, with the caches bounded.
  - Postures other than walking keep the drawn pose.
  - Strips use a 3 px tolerance: about 184 a frame, 0.13 ms a pose (Linux, optimized).
  - A part with several strips is drawn into its own layer with `.copy` clips, so the outline is not doubled at the seams.
  - Review GIF: `docs/specs/ui-mocks/walk/app-walk-C.gif`.
  - Linux checks: `run-all.sh` exits 0 (0 errors, 0 warnings, all four configurations), `FigureRigTests` 24 passed, `VitalsCoreTests` 223 passed; `gen_art.py --check` now runs in `tools/linux-check/run.sh`.
  - **Known:** switching between walking and other postures moves the figure by about 4 pt, because the two poses have different origins.
- **Next:** a Mac round on `claude/walk` (the `.copy` seam fix, zero-warning builds, UI tests, the tour), then a device check of 30 fps and battery cost.
- **In parallel:**
  - `claude/action-editor`: the clip format, the player, the action editor and the Vision tool; three prototype clips with the existing parts.
  - `claude/parts-spec`: the illustrator's step 2 brief, published for Roger. It waits on three answers from him: which hand scratches, the shoulder cap before raised sleeves, and the far limbs changing length only.

## Cards on every screen (28 October 2026, D-UI-15, branch `claude/cards-everywhere`)

Roger: "全都改成这种形式啊", meaning every screen in the Home and slope-page form. Three lanes, each on its own branch from `claude/storage-cleanup`, merged into `claude/cards-everywhere`:
- **Detail and Methods** (`claude/cards-detail`):
  - The weather, road, body-age and first-run pages follow the slope page: the headline, the facts, the chart with "How it's figured"; the data source stays on the sheet.
  - Methods: one card per section, the contents on one card.
- **Settings, paywall and buttons** (`claude/cards-settings`):
  - The primary button style is the pen outline app-wide (rust outline for delete); Start focus is unchanged.
  - Settings: one card per group, with its mark in the card's left column and footnotes inside the card.
  - The paywall, lock card, landing card, check-in, session-end, delete-all and settings sheets are on cards.
  - New shared `App/Notebook/NotebookCard.swift`.
- **Onboarding, picture states, focus and the widget** (`claude/cards-onboarding`):
  - Onboarding is on cards; the tour's example is painted into the pad through `WashFrame` and its own masks (`tour-wash-*`). `TapedFrame` and the tape tokens are removed.
  - The unpainted states (first run, locked, focus before data) draw the sketch on the pad without the recess.
  - The focus entry sits on Home's cards; the locked Home's lock card is 12 pt under the picture.
  - The widget's Start/End focus button is pen-outlined, and its caption chip uses the card white.
- **Open design gaps (widget):** the widget's sketch still sits on the scene's own paper, not pad A; its caption and button use the system font; the Live Activity has no grain.
- **Verified on Linux (merged head):**
  - `run-all.sh`: exit 0. App and Widget in Debug, Release, Internal and Beta: 0 errors, 0 warnings. SIL clean. UITests: only the 5 known Linux gaps.
  - `VitalsCoreTests`: 223 passed.
  - `strings.py check` and `build.py --check` (61 marks, 40 colour sets): clean.
- **Mac round on `c7ad90e` (28 October 2026, `5f7e8cc`):** 3,874 unit tests passed; Debug, Release, Internal and Beta built with 0 warnings; 145 shots; **62 of 63 UI tests passed.**
  - **The failure:** `testSessionEndMedium`. On one card, the session-end note is about 40 pt taller than before, which put Skip below the screen at the medium height. The audit could not measure its contrast ("not on screen").
  - **Fix (not verified on the Mac yet):** the sheet opens at 72% of the screen (`SessionEndSheet.partialDetent`) instead of `.medium`, and a longer note scrolls inside it (`presentationContentInteraction(.scrolls)`). The stub SDK gained `PresentationDetent.fraction`/`height` and `presentationContentInteraction`.
  - **Linux checks:** `run-all.sh` exits 0.
  - **Re-check:** `tools/mac-close-out.sh` gained `LONGROAD_UI_ONLY`, which runs a subset of the UI tests and adds its shots to the last full round's set. The re-check builds all four configurations and runs the session-end audits and `FocusSessionTests`. The fix touches only `App/Focus/SessionEndSheet.swift`; the full unit and UI suites ran on `c7ad90e`.
- **Mac round on `2afa394` (28 October 2026, `cd8a89e`): green.** Debug, Release, Internal and Beta built with 0 warnings, and **63 of 63 UI tests passed**, `testSessionEndMedium` included; 144 shots. The subset option did not apply yet, because the script runs the copy it read before its own pull, so the whole UI suite ran. The unit tests were skipped (`--skip-tests`): the full suite passed on `c7ad90e`, and the commits since then touch only the app's session-end sheet, the Linux stubs, the close-out script and docs. `claude/cards-everywhere` meets the merge bar for `main`.
- **Merged into `main` (28 October 2026, Roger: "合并"):** `claude/cards-everywhere` at `a9e4d8b`. It carries:
  - cards on every screen and the pen-outlined primary button (D-UI-15);
  - the purchase-free Beta build (scheme "Longroad Beta");
  - the storage cleanup Roger approved (schemas V1–V3 removed, V4 the floor);
  - the illustrator's app icon;
  - the session-end sheet at 72%;
  - the close-out subset option.
  Validated by the full unit suite on `c7ad90e` (3,874 passed) and the builds and full UI suite on `2afa394` (0 warnings in four configurations, 63 of 63). The work branch `claude/gifted-ride-wodtmy` is fast-forwarded to `main`.
- **Next:** Roger archives the Longroad Beta scheme from `main` and uploads it to TestFlight (internal only).

## Mac round on `961630b` (28 October 2026, `337b920`): Beta build, storage cleanup and the new icon, all green

3,873 unit tests passed (`DV_SLOW_TESTS=1`); Debug, Release, Internal and Beta built with 0 warnings; 63 of 63 UI tests passed (`FreeBuildTests` and the new `SchemaV4Tests` included); 144 shots, among them the six `beta-*` stops. The Beta shots show Settings without the unlock section, onboarding without the trial page, Home unlocked after an expired trial, and the delete-all sheet without the purchase line. `claude/storage-cleanup` (the Beta build, the storage cleanup Roger approved, the new icon) met the merge bar for `main` and went in with `claude/cards-everywhere` on 28 October 2026 (`6874be4`), and the card layout for the remaining screens (`claude/cards-*`) is being built on top of it.

## New app icon (28 October 2026, D-UI-11)

Roger supplied the illustrator's painting as the new logo ("这是新的logo，改好"): the figure shading its eyes, yellow jacket, red scarf, on the notebook grid. `App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` is that image, converted from the JPEG to an opaque 1024 × 1024 PNG with nothing else changed. Dark, clear and tinted appearances are not made yet. On `claude/storage-cleanup`, to be validated by its Mac round (asset catalog compile, zero warnings).

## Storage cleanup: old schemas and test-only APIs (27 October 2026, branch `claude/storage-cleanup`)

**Approved by Roger on 28 October 2026 ("那就删除"), after an explanation of what is removed and the risks:** the one exception
to the additive rule. Roger chose option B, "old structures in the code" (清理数据库里过时的旧东西). The branch starts from `claude/free-beta`, so one Mac round validates both.

- **Schema history (`VitalsSchema`):** V1–V3, the frozen classes `V1.EngineStateRecord` and `V2.DailySettlement` (both files) and
  the three lightweight stages are gone. `MigrationPlan` lists V4 alone, with no stages, and stays attached to the container.
  - V4 is untouched: version 4.0.0, the same eight models in the same order. The eight `@Model` classes are code-identical to
    `claude/free-beta` once comments are stripped. `EngineStateRecord` and `DailySettlement` stay nested in `V2` / `V3`, which
    are now plain namespaces.
  - Why no store needs V1–V3: 4.0.0 existed on 24 September (`d48c152`), before the App Group moved to
    `group.com.longroad.app` on 25 September (`79bbf1f`, a separate app with empty stores), and backups import by the envelope's
    `schemaVersion`. From now on every schema migrates from V4 and stays additive (`docs/architecture.md` section 5).
- **Tests:** the three migration suites are replaced by `SchemaV4Tests`: the V4 layout pinned column by column (names, Swift
  types, no relationships, uniqueness, indices or `@Attribute` options), the classes' nesting, the V4-only plan, and a store
  written with the bare V4 schema (one row per table, every field off its default) reopening through `container(at:)` intact.
  The 28-field settlement round trip moved to `SettlementLookupTests`; `ReadOnlyStoreTests` builds its unmarked store with V4.
- **Test-only Storage APIs removed:** `VitalsStore.ingest(workout:)`, `invalidateDerivedState(fromCycleStart:)` and
  `settlementCount()`. Callers use `rowCounts()["DailySettlement"]`, a backup import (for a `workout` row), `ingest(whoopWorkout:)`
  (the `ImportTests` fixture), and `loadStates(featureKeyPrefix:)`, which now pins the `updatedAt` convention: cycle start for the
  snapshot and checkpoints, `Date.distantPast` for the flag, memo, backfill-progress and holiday-table rows. Tests of the removed
  method's own semantics are gone.
- **Kept for old backups:**
  - `ObservationKind.workout`: the import writes `kind` verbatim (R-18-1), and the WHOOP purge and lr-inspect still name it.
  - The import gate: envelopes at `schemaVersion` 1–4 are accepted.
  - `ExportEnvelope`'s tolerant decoding of envelopes without scene, focus, experiment or app-state sections.
  - There is no `healthDaily` alias to keep: that kind was renamed before any row was written.
- No engine or output change, so no version bumps.
- **Verified on Linux:**
  - `tools/linux-check/app-typecheck/run-all.sh` exits 0: the Storage API compiles; App and Widget in all four configurations
    with 0 errors and 0 warnings; SIL clean; UITests show only the 5 known Linux gaps.
  - `run.sh --filter VitalsCoreTests`: 223 passed. `strings.py check`: clean.
  - A probe outside the repository type-checked all of StorageTests and IngestionTests (bodies included) against the stub
    modules, with the `Schema.Entity` / `Schema.Attribute` / `SchemaProperty` API added from Apple's documentation: 0 errors and
    0 warnings. It caught one missed caller (`ImportTests`), now fixed.
- **Needs the Mac round:**
  - StorageTests and IngestionTests building and passing for real, above all `SchemaV4Tests` (the Swift type names SwiftData reports
    are pinned as strings, so a wrong guess there fails the test, not the store).
  - Then, on Roger's phone, this build opens the existing 88-day store with nothing lost.

## Purchase-free Beta build (27 October 2026, branch `claude/free-beta`)

Roger: "现在测试版本不需要有任何付费的部分，把那块板块隐藏" (the test version has no paid part; hide that section). Decision note: [release plan §9](plans/2026-10-22-public-release-apple-watch-only.md#9-purchase-free-beta-build-decision-of-27-october-2026).

- **Variants (compile-time `LONGROAD_FREE`, never a runtime TestFlight or sandbox check; guideline 2.5.19):**

  | Configuration (scheme) | WHOOP | Purchase | Build number |
  |---|---|---|---|
  | Release (`Longroad`, App Store) | no | yes, unchanged | `<commits>` |
  | Beta (`Longroad Beta`, new) | no | no | `<commits>.2` |
  | Internal (`Longroad Internal`) | yes | no (new) | `<commits>.1` |
  | Debug | yes | yes (paywall UI tests) | `<commits>` |

- **App:** `BuildVariant.purchasesAvailable` (DEBUG `-DVFreeBuild YES` forces it off) goes through `AppEnvironment.production(whoopAvailable:purchasesAvailable:)`. Without the purchase, the StoreKit store is not constructed and `Transaction.updates` is not observed. The entitlement is `.unlocked` from launch and for good: `EntitlementService.purchaseFree` loads nothing and writes no cache. It hands over a lock start that an earlier install left, once, so the backfill fills that gap. The widget reads `LONGROAD_FREE` itself (`EntitlementAccess.current`), so a stale locked cache cannot lock it.
- **Hidden in the purchase-free builds:**
  - Settings: "Longroad Unlock" (status, paywall link, Restore purchases; `SettingsSection.sections(for:purchasesAvailable:)`).
  - Onboarding: the trial page (`OnboardingModel.purchasesAvailable`); a DEBUG start on it opens the finale.
  - Home: the lock card, "Your free trial ends within a day" and the paywall sheet. Home never locks, and the sheet binding is off.
  - DEBUG shortcuts: `paywall` and `locked` land on an unlocked Home.
  - Data page: the "whether or not Longroad is unlocked" note. Delete-all sheet: the App Store purchase line.
  - Widget: "Unlock in Longroad".
  - No copy changed.
- **Left:**
  - The in-app privacy policy keeps "Purchases and Free Trial" and "When Access Ends". It stays word for word the same as the hosted page (plan §7 item 2); Roger's call.
  - The paywall, `TrialTerms` and the purchase code stay compiled in but cannot be reached.
- **Tests:**
  - AppCore `EntitlementServiceTests` (5 new): unlocked for good, nothing written, a stale cache ignored, purchase/restore/products throw, a lock start handed over once.
  - AppPresentation: `SettingsSectionTests`, `OnboardingModelTests` (3 new), and the new `PurchaseFreePresentationTests` (the chrome never locks or waits, Start focus never opens the paywall, the stale cache is never read).
  - WidgetCore `EntitlementAccessTests`; VitalsCore `BuildVariantGuardTests` (Beta configuration and scheme; `LONGROAD_FREE` only in Internal and Beta and read only in `BuildVariant` and `WidgetStoreAccess`; `-DVFreeBuild` DEBUG-only and among the release-harness needles).
  - UI: `FreeBuildTests` (6 tests; they also sweep each screen's accessibility tree for "trial", "unlock", "purchase", "price" and their Chinese words) and six `beta-*` tour stops (144 launches). The onboarding suites now share `AppLaunch.tapOnboardingPrimary`.
- **Tooling:** `check-release-harness.sh` also looks for `DVFreeBuild`; `mac-close-out.sh` builds Beta too; the Linux stub type-check covers Beta (and Internal with `LONGROAD_FREE`); the XCTest stub gains `XCTAssertNil`.
- **Verified on Linux:**
  - `tools/linux-check/app-typecheck/run-all.sh` exits 0: App and Widget in Debug, Release, Internal and Beta with 0 errors and 0 warnings; SIL clean for those eight and for AppPresentation, WidgetCore and AppCore. UITests show only the 5 known Linux gaps (6 before: the two copies of the onboarding helper are now one).
  - `run.sh --filter VitalsCoreTests`: 223 passed.
  - `strings.py check` and `notebook-icons/build.py --check`: clean.
  - Probes outside the repository: the AppCore, AppPresentation and WidgetCore test targets type-check against the stub modules with 0 errors and 0 warnings (AppCoreTests without `ActionConstantsPinTests`, whose `@testable import HealthKitSource` the stubs cannot serve). The entitlement suites ran for real on the actual sources: 33 passed.
- **Needs the Mac round:**
  - The Beta build with 0 warnings, and its archive (build number `.2`).
  - The unit tests above, `FreeBuildTests`, and the `beta-*` shots.
  - On a device: a Beta install over a public one with an expired trial opens unlocked, widget included.
- **Next:** Roger archives the **Longroad Beta** scheme and uploads it as "TestFlight Internal Only" (release doc §8 item 14). The App Store submission stays on the **Longroad** scheme. Merging into `main` needs his approval after a green round.

## TestFlight upload (26–27 October 2026)

- **First upload refused:** Roger archived `main` (1.0.0 (871)); App Store Connect's validation rejected it for a missing `NSHealthUpdateUsageDescription`. Longroad writes nothing to Health (`toShare: []`), but the validator requires the update purpose string whenever the code references `requestAuthorization(toShare:read:)`.
- **Fix (this commit, on the work branch):** `App/Info.plist` and `App/InfoPlist.xcstrings` gain the update purpose string, in English and Chinese, saying that nothing is written (iOS never shows it, since no type is requested for sharing); `XcodeCatalogTests` now requires it instead of forbidding it. Linux: `run.sh --filter VitalsCoreTests` 219 passed; `strings.py check` clean. Plist-only change, archived from `claude/gifted-ride-wodtmy` for TestFlight; it reaches `main` with the next validated merge.
- **Uploaded (27 October 2026):** Roger archived `claude/gifted-ride-wodtmy` at `bd95f0c` (scheme Longroad, public) and uploaded **1.0.0 (872)** to App Store Connect. Before the archive, Xcode had rewritten `Shared/Localizable.xcstrings` and `App/InfoPlist.xcstrings` in the Mac checkout during its earlier build (string-catalog sync), which blocked `git checkout` and `git pull`; Roger discarded them (`git checkout -- '*.xcstrings'`). Next: turn that sync off in the project (`SWIFT_EMIT_LOC_STRINGS`), validated with the next Mac round.
- **Export compliance (27 October 2026, Roger: "加"):** `App/Info.plist` declares `ITSAppUsesNonExemptEncryption = NO` (only the operating system's encryption: HTTPS, CryptoKit for the backup), so later uploads skip the question; `XcodeCatalogTests` requires it. On `claude/yellow-pad`; it reaches `main` with that branch.

## Yellow pad: vintage paper, round cards, the picture recessed (27 October 2026, D-UI-15, branch `claude/yellow-pad`)

Roger, drawing over two screenshots: the information should stand out on a yellow notebook page, and Start focus is too abrupt. Decisions and both revisions are in [D-UI-15](specs/ui-design-decisions.md); mock-ups and build notes are in `docs/specs/ui-mocks/yellow-pad/` (README, `index.html`; v1 in `png/v1/`, v2 in `png/v2/`).

- **Mock rounds:**
  - **v1 (torn white scraps on a saturated pad):** Roger: too abrupt, too fragmented.
  - **v2 (pale pad, soft shadows, a rectangular well):** Roger: still fluorescent; the box around the picture doubles its edge; the pieces are too square; Notes should not be one joined piece; the margin icons should be on white.
  - **v3 (current):** the aged pad B `#EEE4CC`, sheets `#F2EAD6`, night `#2A241C`, a faint static grain on the pad. The picture is recessed along its own wash edge with two static masks and no rectangle. Cards have a 16-pt radius, a soft two-layer shadow, shared edges and 12-pt gaps. With Notes open, each entry is its own card holding its icon. No highlighter; Start focus is a pen-outlined button. Sent to Roger with the recommendations (pad B, icons inside the cards). **Roger's answer (27 October): pad A `#F2EBDA` (sheet `#F5EFE1`), icons inside the cards, the rest approved.** The app's `paper`, `sheet` and button-ring tokens now follow pad A; the mocks are re-rendered with A.
- **In the app (merged from `claude/yellow-pad-build`):**
  - **Pieces:** `NotebookPiece`/`.notebookPiece`, with the shape and shadow in `NotebookPieceStyle.standard` and placement in `NotebookMetrics` (`App/Notebook/NotebookPiece.swift`).
  - **Grain:** `NotebookPaperGrain` (`App/Notebook/NotebookPaper.swift`).
  - **Art:** the recess masks `wash-recess-shadow`/`wash-recess-lip`, the card's ambient shadow and the grain are generated by `tools/watercolor-art/build_wash_recess.py` and `build_paper_art.py`, ports of the mock's generators that match its @2x images pixel for pixel. Edge tables come from `card-edge-profiles.json`, kept in sync by `build.py --check`.
  - **Screens:** Home and the slope page use the cards; the other screens pick up the pad through the token. The painting now blends normally in light mode too.
  - **Tokens:** the v3 tokens are in `tools/notebook-icons/tokens.json`, with four values moved to the nearest passing shade for the existing contrast tests: light `ink-3` `#5F6677`, night `wash-band` `#4A4335`, the night margin rule (183,96,78) and light `ink-2` `#4D5566`.
  - **Projects:** `project.yml` now turns off Xcode's string extraction and catalog sync (`SWIFT_EMIT_LOC_STRINGS`, `LOCALIZED_STRING_SWIFTUI_SUPPORT`, `STRING_CATALOG_GENERATE_SYMBOLS`) for the project and every target, so builds should stop rewriting `*.xcstrings`.
- **Verified on Linux (at `c29136f`; the merge tree is identical):**
  - `tools/linux-check/app-typecheck/run-all.sh` exits 0: App and Widget in Debug, Release and Internal with 0 errors and 0 warnings, SIL clean, and only the 6 known Linux gaps in UITests.
  - `run.sh --filter VitalsCoreTests`: 220 passed.
  - `strings.py check` and `notebook-icons/build.py --check` (61 marks, 42 colour sets, card-edge tables): clean.
- **Needs the Mac round:**
  - How the pad, grain, cards and recess look in light and dark, and the frame rate while the figure walks.
  - Large Dynamic Type sizes, the UI tests, the audit, and asset-catalog compilation.
  - Whether the `.xcstrings` files stay unchanged after the build.
- **Mac round on `e48dcc8` (27 October, `95d0ec2`, pad B, before the switch to A): all green.** 3,871 unit tests passed (`DV_SLOW_TESTS=1`); Debug, Release and Internal built with 0 warnings; 57 of 57 UI tests passed; 132 shots. The shots match the v3 mock: the recess along the wash edge, round cards, separate Notes entries holding their icons, the pen-outlined Start focus, light and dark. After the round `git status` on Roger's Mac was empty: the builds no longer rewrite the `*.xcstrings` files (the `project.yml` setting group works). Three faults seen in the shots: the pad's grid stops in a hard line above the action strip (the footer's backdrop is plain pad), "Tap to show" wraps onto two lines in the body-age card, and the slope page's first card also holds the usual range and heart rate (the mock has a separate facts card).
- **Fixes (not verified on the Mac yet):**
  - **Seam (`0618bd8`):** Home's footer no longer draws its own strip of paper and sits below the scroll view instead of floating over it, so the pad's grid, margin rule and grain run on unbroken behind the actions strip. Onboarding's footer loses the same cut.
  - **"Tap to show" (`248aedb`):** the body-age row uses `RowOrColumnLayout`, so each part keeps its natural width and the row stacks at large sizes.
  - **Slope page (`ea3216c`):** three cards as in the mock: the headline; the facts (usual range, sleeping heart rate); the chart with "How it's figured". The data source sits on the sheet.
  - **Checks (Linux):** `run-all.sh` exits 0 (0 errors, 0 warnings, SIL clean); `VitalsCoreTests`: 220 passed; `strings.py check` and `build.py --check`: clean.
- **Mac round on `1503ff7` (27 October, `0138728`, pad A with the fixes): all green.** 3,871 unit tests passed (`DV_SLOW_TESTS=1`); Debug, Release and Internal built with 0 warnings; 57 of 57 UI tests passed; 132 shots. The shots show the grid running unbroken behind the actions strip (light and dark, Notes open and closed), "Tap to show" on one line, and the slope page's three cards. `claude/yellow-pad` (which also carries the export-compliance key and the work branch's commits) meets the merge bar for `main`: full macOS tests, zero-warning builds, UI tests.
- **Merged into `main` (27 October 2026, Roger: "合并"):** `claude/yellow-pad` at `7b8eb7d`, validated by the Mac round on `1503ff7` (`0138728`). It carries D-UI-15 v3 (pad A, round cards, the recess), the Health update purpose string, the export-compliance key and the string-catalog setting. The work branch `claude/gifted-ride-wodtmy` is fast-forwarded to `main` and stays the default branch for `tools/mac-close-out.sh`.
- **Next:** Roger archives `main` and uploads the next TestFlight build (scheme "Longroad"). Merging into `main` needs his approval after a green round.

## Home clarity: a clear public Home, a hand-made notebook layer (26 October 2026, D-UI-14, branch `claude/home-clarity`)

Roger: Home should show little, in clear lettering, with more behind a tap in a hand-made manner, and the "how it works" pages more hand-drawn. Decisions in [D-UI-14](specs/ui-design-decisions.md) (with Roger's answers on the mock-ups): upright Alegreya Sans on Home (mock A2, chosen over the system font so Home and the painting read as one page); a "Notes" section that unfolds in place; the hand-drawn slope detail as the model; up to three margin notes on detail pages; the picture "painted on the page" (P1, no tape); no Chinese handwriting face. Mock-ups and their build notes: `docs/specs/ui-mocks/home-clarity/`; plan: [plans/2026-10-26-home-clarity-plan.md](plans/2026-10-26-home-clarity-plan.md). Branch `claude/home-clarity` starts from the work branch at `77bbda1` and has the green round's commits merged in.

- **Home (lane, merged `26f1e17`):** new `NotebookTextStyle` cases for Home (verdict Medium 30, summary 17, date 18, upright, lining figures); `HomeSummary` (slope, sky, today's road in words; empty until loaded, while the entitlement is pending and when locked) and `HomeLayout` flags `showsSummary` / `showsNotes`; Home is the picture, the date, the verdict, the summary and a pen-blue "Notes" toggle whose four full entries unfold in place (two pencil notes, English only), collapsing on background; footer in `RowOrColumnLayout`; the picture painted on the page through two wash masks made once (`tools/watercolor-art/build_wash_masks.py`, byte-identical to the mock's), multiply on light paper and normal on dark, with an additive `SceneLayoutInsets` in SceneRendering (zero by default, widgets unchanged). UI tests open Notes first; the audit anchors on the summary and adds `testHomeMore` (+ dark); the tour adds `home-more` (light and dark); new identifiers `scene.summary`, `scene.notesToggle`, DEBUG screen `homeMore`.
- **Detail pages (lane, merged `df0db65`):** five hand-drawn marks from the notebook pen (`tools/notebook-icons/marks_notes.py`: underline, double underline, brace, bracket, curved arrow); `HandNote` (Reenie Beanie in English, upright pen blue in Chinese) and `ChartNoteRow`; `HandDrawnLine`, a seeded deterministic wobble that replaces `ChartLine` and `ChartVLine`; the slope page as in mock E/F (ring on today's tier, double underline, usual range as a number line with a brace, pencil chart over a wash with a note and arrow, the "how it's figured" drawing with last night as its own tick because the band excludes it); a plain-words conclusion derived from the readout (`SlopeReadout.conclusion`, every case tied to the engine rule it rests on: SWC band, hysteresis m = 0.1 / n = 1, display rules, the overnight layer); an underline on the weather, road and body-age values.
- **Integration fixes (after an independent review):** the conclusion prints one decimal (two if one still ties) when rounding would put the average on an edge it is outside of (keys now `%@ %@`); VoiceOver focus moves into Notes a moment after the rows appear; the tests bring the Notes toggle wholly above the footer before tapping it; the summary leaves out parts whose entry Notes does not list during a focus session; Notes closes when Home locks; the exercise session's pencil note is upright in Chinese (`HandNote`); the pencil-note rule now reads two per screen, three on detail pages.
- **Verified on Linux:** `tools/linux-check/app-typecheck/run-all.sh` status 0 (App and Widget in Debug, Release and Internal, 0 errors, 0 warnings; SIL clean for 9 targets; UITests only the 6 known Linux gaps), re-run after the fixes; `run.sh --filter VitalsCoreTests` 219 passed (source guards); `strings.py check` and `notebook-icons/build.py --check` (61 marks) clean; the slope-conclusion tests ran in a probe (13 passed). Not run: macOS unit tests (AppPresentation, SceneRendering), Xcode builds, UI tests, rendering (lining figures, the multiply blend inside the scroll view, where the pencil notes land, AX5, VoiceOver).
- **Mac round on `2c4dd42` (26 October, `56fe813`):** 3,870 unit tests passed (`DV_SLOW_TESTS=1`); 57 of 57 UI tests passed (the new Notes test, `testHomeMore` and its dark pass included); the tour brought back 132 shots. Debug, Release and Internal built with **3 warnings**, all in `HomeEntries.swift` (`HomeMarginNote` read main-actor statics inside the `@Sendable` alignment-guide closures). The screenshots show Home, the painted picture (grid and margin rule through the wash in light, normal blend in dark), the Chinese Home and the hand-drawn detail pages as in the mock-ups, with three faults: the Home note "Your usual" lay on top of the slope's range mark (its placement assumed a mark width), the Notes shot showed the entries mostly under the footer (opening did not scroll), and the road chart's "now" time label ran into the start label (also in the round before; the tour runs at night, so "now" sits early on the axis).
- **Fixes after that round (not verified on the Mac yet):** the note is placed from the mark's own trailing edge, and the closures read local values (no warnings); opening Notes scrolls the verdict to the top (mock D); the road chart labels "now" only between 0.4 and 0.6 of the axis and labels the end from 0.6. The stub SDK's `alignmentGuide` closure is now `@Sendable`, as in the SDK, and reproduces the three warnings on the old code; the fixed code type-checks with 0 errors and 0 warnings (App and Widget, three configurations; SIL clean for 9 targets).
- **Mac round on `a66063f` (26 October, `97d8057`): all green.** 3,870 unit tests passed; Debug, Release and Internal built with **0 warnings**; 57 of 57 UI tests passed; 132 shots. The road chart's time labels no longer collide. Two of the fixes did not show in the Notes shot: the note "Your usual" still lay over the range mark (the alignment guides inside the overlay evidently do not move it), and the shot still showed the unscrolled page (the DEBUG `homeMore` screen opens Notes while Home is being set up, so `onChange` may not fire, and in the update that inserts the entries the page is not yet tall enough to scroll).
- **Second fixes (not verified on the Mac yet):** the note hangs from a zero-width frame at the mark's trailing edge and is moved with `offset` (no alignment guides); the scroll to the verdict runs 150 ms after the entries appear and also on appear when Notes is already open. Type-check: App 0 errors, 0 warnings in three configurations; SIL clean.
- **Price (Roger, 26 October 2026):** free download, the free 14-day trial, then a one-time unlock at **$12.99** (was $8.99), permanent, not a subscription ([release plan](plans/2026-10-22-public-release-apple-watch-only.md), decisions of 26 October). The app reads the price from the App Store (`displayPrice`); the StoreKit configuration, the DEBUG sample store, previews, fixtures, README and the store texts in `release/app-store-submission.md` now say $12.99. In App Store Connect: app price Free; `com.longroad.app.unlock` at $12.99.
- **Mac round on `85af1f5` (26 October, `4c570ad`): all green.** 3,870 unit tests passed; Debug, Release and Internal built with 0 warnings; 57 of 57 UI tests passed; 132 shots. The Notes shot (light, dark, Chinese) now shows the page scrolled to the verdict with the four entries above the footer, and the notes "Your usual" and "Then cloudy" beside their marks; the paywall shows $12.99 (from the local StoreKit configuration). `claude/home-clarity` (which carries the work branch's validated commits) meets the merge bar for `main`: full macOS tests, zero-warning builds, UI tests.
- **Merged into `main` (26 October 2026, Roger: "合并"):** `claude/home-clarity` at `845b0fb`, which carries the work branch `claude/gifted-ride-wodtmy` (Field Notebook, the lanes, the watercolor picture, the UI-test fixes) and D-UI-14, validated by the Mac round on `85af1f5` (`4c570ad`). The work branch is fast-forwarded to `main` and stays the default branch for `tools/mac-close-out.sh`.
- **Next:** the TestFlight upload from `main` (public scheme "Longroad"; the internal scheme only as "TestFlight Internal Only"), after Roger's App Store Connect set-up (paid apps agreement, the app record, the two in-app purchases with the unlock at $12.99).

## Move to a new Claude account (26 October 2026)

Roger's Claude account is about to be closed. Roger asked to keep what Claude knows about Roger's preferences and to push the important code ("代码方面只要把重要的推上去就行，我就怕你对我的记忆与偏好全没了"). Chat history, claude.ai pages, the cloud environment and session scratchpads do not move between accounts; the repository does.

- **Preferences:** [working-with-roger.md](working-with-roger.md), from Roger's own messages since 26 September 2026: how to answer (plain Chinese, answer first, batched questions with recommendations, images in the side panel), how to work (large finished chunks, parallel lanes, everything in GitHub), the Mac-round routine, product taste, people, and the setup steps for the new account. Linked as item 0 of CLAUDE.md's "Read first".
- **claude.ai pages:** the ones the documents link to are copied to [artifacts/](artifacts/README.md) (style lab, hill sample, art collaboration note, art onboarding, Home directions, both icon rounds; the Docs pages exported as Markdown). The Notebook screens, motion lab, illustrator step 1 and privacy policy were already in the repository. D-UI-3, D-UI-9, D-UI-11 and the art pipeline research now name the copies next to the old links. Two pages unrelated to Longroad were sent to Roger as files instead.
- **Code:** the full-app stub type-check that had lived in the session scratchpad is now `tools/linux-check/app-typecheck/` (paths made portable through `env.sh`; output in the git-ignored `.build/app-typecheck`), with a README; CLAUDE.md asks for it before a Mac round that follows App, Widget or Mac-only package changes. Verified on `03c306c` plus this commit: `run-all.sh` exits 0 (App and Widget in Debug, Release and Internal, and the SIL stage for them and for AppPresentation, WidgetCore and AppCore: 0 errors, 0 warnings; SceneRendering full bodies 0/0; UITests show only the known Linux-only `NSPredicate(format:)` and `NSNumber`/`CVarArg` errors), and `sanity.sh` reports every injected error. Everything else was already pushed: the work branch, and the animation consultant's branch `claude/character-parts-lab`.
- **Open at the move (unchanged):** the `testOnboardingProfile` pseudo-language finding (Mac round of 24 October below); Roger's answer on `ITSAppUsesNonExemptEncryption` ([release/app-store-submission.md](release/app-store-submission.md)); the Mac round on `claude/lanes-integration` and the LP1/LP2 adoption decisions; the LP4/LP6 decisions; Roger's TestFlight steps (App Store Connect record, agreements, signing team).

## New research handoff for Claude (14 October 2026)

- **Read first:** [State and Energy Algorithms](plans/2026-10-14-state-energy-research-handoff.md) (from `codex/state-energy-research-2026-10-14`, merged into the Field Notebook branch `claude/gifted-ride-wodtmy` on 22 October 2026 together with its rules).
- **Completed:** English scientific foundations, industry comparison, candidate F0-F4 ranking, a prospective validation protocol, and an archived nap-aware prototype with 1,201 passed structural checks across 20 nap scenarios. The handoff now also records prelaunch priorities LP1-LP6 and concrete acceptance criteria at Roger's request.
- **Pending:** merging LP1–LP3 (implemented and integrated on `claude/lanes-integration` on 23 October 2026; awaiting the Mac round and Roger's approval), real-user future-energy evaluation, ordinal personal calibration, wearable residual comparison, and separate scene-axis mappings. The prototype is not a production change.
- **Owner intent:** comfortable presentation and coherent combinations of body, slope, spirit, and future sky; state/energy forecasting only, excluding disease prediction.
- **Next:** use the handoff's [prelaunch priorities and acceptance criteria](plans/2026-10-14-state-energy-research-handoff.md#prelaunch-priorities-and-acceptance-criteria): LP1-LP3 first, LP4 next, LP5 integration verification, and LP6 as a bounded calibration trial. LP1-LP3 and the LP5 audit are integrated on `claude/lanes-integration` but not merged; LP4 and LP6 are designs awaiting Roger. Use Roger's latest instructions to determine the authorized scope.
- **Working rules:** see [CLAUDE.md](../CLAUDE.md), the single source (language, publication and merge authorization, validation).

## Parallel follow-up lanes (22 October 2026)

Roger asked (22 October 2026) to pursue the recommended next steps in parallel. Each lane worked on its own branch from the Field Notebook branch head `77d408c` and updated only its own line below. On 23 October 2026 the six reviewed lane branches were merged into `claude/lanes-integration` (first bullet). All of it went into the work branch on 23 October 2026 (`263cae7`) and into `main` on 26 October; the "not merged" notes in the lines below are as of 23 October.

- **Lanes integration (23 October 2026):** branch `claude/lanes-integration`, created from the work branch head `a7b047c` (Field Notebook and the 22 October UI-test fixes), pushed on 23 October. Merge commits, in this order: widget spike, LP4 + LP6, LP5, LP3, LP2, LP1. Conflicts and how they were resolved: `docs/README.md` (kept both new rows, twice); `InspectStoreLoader` (LP2's label-outcome counts and LP3's issued forecasts both read the check-ins; kept both, decoding the check-ins once); SceneEngine version (LP2 landed first and keeps 3.7.0, LP1 becomes 3.8.0: `SceneEngine.version`, the package test, the architecture table, LP1's code comments, the spec 10.3 draft note, field validation §56 and the LP1 line below now say 3.8.0; the LP1 preregistration keeps sections 1–6 and records the renumbering as addendum A5); `ForecastLabelRecorder` (LP2's typed labels, with LP1's reference-time nap cut applied once in the shared write step); `SceneServiceForecastTests` (both lanes' tests kept). `Localizable.xcstrings` merged without conflict and `strings.py check` is clean. Cross-lane fixes: LP1's tests used API that LP2 removed (`record(checkInValue:)`, the untyped `ForecastLabel` init) and now use the session-rating and check-in paths (in the LP1 merge commit); an LP3 test assertion pinned SceneEngine 3.6.0, and LP3's nap summary did not follow LP1's issue-time rule (fixed in a separate commit, see the LP3 line); LP5's G5 is closed for evaluation by LP3's record. Checked, no change needed: LP2, LP3 and the calibrator agree that an energy answer is a check-in's explicit `energy` (1–5), stamped with the check-in's `recordedAt` (LP2's energy-label reference and record time, LP3's response time); LP1's label inputs are read at the store-read time just after the rating and cut at the reference time; LP2's per-slot overwrite (R-P7-F5) applies to calibration only, and LP3 keeps its own preregistered cleaning. The LP5 no-bump exception for the chart-only `rolling7` was kept: only the charts read it (export and the weekly digest read point values). Fingerprints: no recorded hash changed; LP1's no-nap parity tests and its reuse of the 3.4.0 golden hash are unchanged. Linux: `run.sh --filter "SceneEngineTests|InsightsTests|ModelEngineTests|VitalsCoreTests"` runs 1,302 tests, and only the 16 known bitwise fingerprint tests fail. Mac-only code (AppCore, InspectCore, App) was reviewed by reading the declarations it uses; it needs the Mac round. Integration review fixes (23 October, cross-lane review, not pushed): the scene-element reference (`docs/specs/ui-scene-elements.md`) gains LP1 3.8.0 notes for S and W, and its open item on naps not entering S is marked superseded; the Methods forecast sentence now names naps recorded since waking (LP1 addendum A8, a deviation from LP1 constraint 6 for Roger's copy sign-off; spec §16 item 19 carries the matching pending note); the LP5 audit's widget cell for late-arriving records now says the issued forecast is persisted (G5); the LP6 protocol has an integration note (F0-display trains on energy answers only; LP3's compact record does not yet meet §6 and §11), mirrored in the handoff LP6 row and the LP4 + LP6 line below; the calibration-constant comments in `SceneConstants+Forecast.swift` say energy labels only (comments only, no output or version change); section 1's handoff line and the section 5 branch inventory are up to date. Linux after these fixes: `run.sh --filter "SceneEngineTests|InsightsTests|VitalsCoreTests"` ran 583 tests, and only the known bitwise fingerprint test (`指纹`, SleepDebtTermTests) fails; `strings.py check` clean; the changed AppCore and AppCoreTests files parse (`swiftc -parse`), and `MethodsContentTests` needs the Mac round. Second cross-lane review fixes (23 October, not pushed; no engine output or version change): the spec 10.3 note and §16 item 19, the scene-element S and W notes and field validation §56 no longer name temporary branches (§56's header had paired the lane branch with the integration's 3.8.0; it now reads "SceneEngine 3.8.0; pending Roger's adoption of the spec 10.3 note"); the scene-element calibration-label paragraph says labels store inputs with daytime sleep cut at their reference time (LP1 addendum A3); lr-inspect 6a says, in its type comment and its output, that it does not model same-day naps; the `ForecastScorecard.energyOnlySinceVersion` comment now says 3.7.0 is fixed (LP2 shipped as 3.7.0) instead of inviting a change after LP1's bump; the dependency-guard record (`ThirdPartyDependencyGuardTests` doc, README, CONTRIBUTING) names the widget-animation example's MIT-licensed code in `examples/widget-animation-mvp/` (never linked into the app or widget, notices in its `Licenses/`) as the one exception to "fonts only", and `noBinaryFrameworks()` now also scans `examples/`. Linux after these fixes: `run.sh --filter "SceneEngineTests|InsightsTests|VitalsCoreTests"` ran 583 tests, and only the known bitwise fingerprint test (`指纹`) fails; the guard flags a planted `.a` under `examples/`; the changed InspectCore files parse (`swiftc -parse`). Full-app stub type-check on the integrated head (Linux, session-only harness; stubs stand in for the iOS SDK only): App and Widget in debug and release, AppCore and AppPresentation with full bodies: 0 errors, 0 warnings; the UI-test target shows only known Linux and stub gaps. Remaining: one Mac round on this branch, which also carries the work branch's UI-test fixes (`cd ~/Longroad && git pull && LONGROAD_BRANCH=claude/lanes-integration caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`), then Roger's decisions on adopting LP1 and LP2 (spec 10.3 note, R-P7-32 label set, copy sign-off) before this branch is fast-forwarded into the work branch.

- LP2 (typed energy / feeling / session labels): done on `claude/lp2-typed-forecast-labels` (feat `87b6297`, docs `affcc21`, review fixes after them) and integrated on `claude/lanes-integration` on 23 October, SceneEngine 3.7.0. Labels declare `ForecastLabel.outcome` (energy / feeling / sessionRating / legacyUnknown / unrecognized, additive JSON; an unknown value from a newer build is `unrecognized`, never recovered); a check-in writes an energy label only when energy was answered plus a feeling label (`energy ?? feel` removed); session ratings stay as `sessionRating`; calibration and scorecard use only energy; the same-slot overwrite stays per check-in (R-P7-F5); pre-3.7.0 payloads are recovered from the event kind and retained check-ins, else `legacyUnknown`; scorecards scored before 3.7.0 are no longer shown and do not block an energy-only card at the same cutoff (`ForecastScorecard.scoresEnergyOnly`, shared by the job, `latestScorecard` and lr-inspect 6c, which lists every card with its version); lr-inspect counts by outcome; scorecard, methods, `detail.weather.how` and `detail.weather.ratings` copy now say energy answers, and `settings.sceneFocus.footer` no longer claims focus ratings teach the energy forecast; the methods page states the per-check-in slot rule. No notification effect, no preregistration needed. Verified on Linux: SceneEngine, Insights and VitalsCore tests 522/523 (the one red is the known bitwise R fingerprint), after the second review round SceneEngine 149/150 (same red), `strings.py check`; probe packages (warnings as errors) ran the real recorder write path, job read path (per-check-in overwrite, legacy recovery), the `latestScorecard` filter, the scorecard dedup at a cutoff holding a 3.6.0 card, and lr-inspect 6c with the new InspectCore test file; changed macOS-only files parse. Open for Roger: approve the change to R-P7-32's label set; keep (current) or reset personal parameters calibrated before 3.7.0 from mixed labels; sign off the changed copy that came from approved mocks: catalog `detail.weather.how`, `detail.weather.ratings %lld` and `settings.sceneFocus.footer`, plus the `ForecastScorecardCopy` summary sentence (field-notebook.html, night-and-home-states.html and unlock-settings-methods.html under docs/specs/ui-mocks are now stale). Remaining: Mac round (AppCore / InspectCore tests, including the new loader, scorecard-filter, same-cutoff and 6c tests). At integration LP2 landed before LP1 and keeps 3.7.0, so `ForecastScorecard.energyOnlySinceVersion` stays "3.7.0"; section 1 notes the integration branch's engine versions.

- LP3 (persist issued forecasts before the outcome): implemented on `claude/lp3-issued-forecasts` (base `77d408c`) and integrated on `claude/lanes-integration` on 23 October; not merged into the work branch. Pilot choices locked first in [plans/2026-10-22-lp3-issued-forecast-evaluation.md](plans/2026-10-22-lp3-issued-forecast-evaluation.md) (+60 min, ±15 min, 30-min issue slots, one-to-one matching, persistence / personal-frequency / clock-time / always-mid baselines, ordinal error; no comparison run); its section 4 matching wording was amended the same day before any data (see the plan's Amendments). SceneEngine `IssuedForecast` record + pure `issue` (no output change and no version bump of its own; each record stores the current `SceneEngine.version`, 3.8.0 after the lanes integration); Insights `IssuedForecastEvaluator` (explicit `energy` only; Insights stays 1.2.0); AppCore `IssuedForecastRecorder` appends at most one `issuedForecast` event per slot and settlement cycle after each snapshot write (fenced, append-only, nothing user-facing changes; Methods copy still true; a cycle change inside a slot can add a second record, and evaluation keeps the earliest per slot); lr-inspect section 6d prints the locked counts, scores, paired counts and mean paired difference. Review fixes (23 Oct): 6d mean paired-difference column; plan amendment recorded; tests for the SceneService write path (once per slot, recalibration in the slot changes nothing, fence both when the snapshot is refused and when the snapshot is admitted but the record is refused, wake source) and for 6d and its loader; plan wording amended again (issue cadence is per slot and cycle; inputs comment matches section 2). Linux: `run.sh --filter "InsightsTests|SceneEngineTests"` passes except the known bitwise fingerprint test; `strings.py check` clean; the 6d tests pass in a Linux probe with a stub dataset. AppCore / InspectCore code and their tests (`IssuedForecastRecorderTests`, the LP3 cases in `SceneServiceForecastTests`, `IssuedForecastLinesTests`) are statically reviewed only and need the Mac round. Remaining: that Mac round; a later preregistered confirmatory rule (and probabilistic metrics) before any winner is claimed; shadow candidates F1–F3 need their own issued records. Aligned with LP1 at the lanes integration (23 October, before any data): the record's nap summary (`sleepEpisodesAfterWake`) now counts exactly the daytime sleep the issued forecast used under LP1's issue-time rule (`DaytimeSleep.knownIntervals`) instead of every episode after the wake, the record gains an optional `latestDaytimeSleepEnd`, and an assertion that pinned SceneEngine 3.6.0 was removed (another test checks the stored version); plan amendment and LP1 addendum A7 recorded; `SceneServiceForecastTests` checks the nap reaches the issued record (Mac).

- LP1 (nap-aware sleep pressure and post-nap inertia): on `claude/lp1-nap-aware-forecast`, integrated on `claude/lanes-integration` on 23 October (not merged into the work branch): engine part and AppCore wiring implemented; the handoff's LP1 acceptance criteria are not yet met. [Preregistration](plans/2026-10-22-lp1-nap-aware-preregistration.md) committed first; its section 6 addenda (23 October review) record four deviations: availability = store-read time (WHOOP `updated_at` can precede the fetch), the timeline is unchanged only up to nap start − 90 min (clear-window look-ahead; R up to the start), labels cut daytime sleep at their reference time but cannot define the section 5 "nap known before the reference time" set (store-read availability is always after it; that set needs LP3's persisted issued forecasts or an exposed ingest time), and the Apple/WHOOP data-path limits. SceneEngine 3.8.0 (3.7.0 on the lane branch; renumbered at integration because LP2 took 3.7.0 first): optional, additive `ForecastInputs.daytimeSleep`; completed naps available at issue time move S and restart W (main-wake W₀/τ_W reused: declared, uncalibrated); no qualifying nap → bitwise 3.7.0 (the same forecast as 3.6.0). Acceptance: (1) a known nap changes later forecasts — engine yes (Linux), app path written but unrun (`SceneServiceForecastTests`, `ForecastDaytimeSleepInputsTests`: Mac round); same-day arrival limited (Apple ≥ 1 h naps not within 90 min of waking; WHOOP via sleep observer or correction poll; field check `field-validation.md` §56); (2) transient inertia: yes, assumption; (3) no-nap path: Linux parity + recorded hash, macOS fingerprints pending; (4) delayed / out-of-order / cross-midnight / shift / timezone / missing cases: engine and `observed()` level on Linux, only nap-present and delayed-import through `SceneService` (Mac); (5) versioning recorded; spec 10.3 has a draft 3.8.0 note pending Roger's adoption (adopt or remove before merge); `lr-inspect` still recomputes without naps (its section 6a says so since the second integration review); no forecast replay section, so no preview. Linux `run.sh --filter SceneEngineTests`: 159/160 (only the known `指纹` test). Owner question: should a sleep-observer delivery on a settled day refresh the scene or spend a WHOOP sleep request? Copy sign-off (integration review, 23 October; addendum A8, a deviation from constraint 6): the Methods forecast sentence said the personal inputs are "only last night's sleep and your exercise times", false under 3.8.0; on `claude/lanes-integration` it now reads "last night's sleep, any nap the app has recorded since you woke, and your exercise times" (both languages, `MethodsContentTests.keyFacts` pins it on the Mac), and spec §16 item 19 carries the matching pending note; it stands or falls with the spec 10.3 adoption.

- LP5 (end-to-end quality and freshness verification): audit done on `claude/lp5-quality-freshness-audit`, corrected after two review rounds (23 October) and integrated on `claude/lanes-integration`: [docs/research/2026-10-22-lp5-quality-freshness-audit.md](research/2026-10-22-lp5-quality-freshness-audit.md) (8 scenarios x 5 stages with code or test evidence; ran on the `77d408c` baseline, current-energy row n/a until LP4). Fixed: G7, the slope chart's 7-night line mixed ln rMSSD and ln SDNN across a WHOOP -> SDNN-only switch (series: `MetricSeriesBuilder.rollingValue`; App chart: drawn in runs that break at nil nights, `SlopeReadout.lineRuns`; no `Insights.version` bump, exception recorded at the rule in `Insights.swift` and kept at the integration review, which checked that only the charts read `rolling7`; Roger may still reject it). Documented, not implemented: G1 app screen / Home readouts ignore the widget's 04:00 expiry before the first refresh; G2 Home "Today's road" shows 0 % for a placeholder figure; G3 the wear gate under a non-current settlement uses an old day (fix: the stored previous-cycle `AppleDailyRecord`); G4 source rows name only the current night source; G5 issued forecasts recomputed (closed for evaluation at the lanes integration by LP3's immutable record with LP1's availability rule; audit updated); G6 calibration's `figureSketch` freezes focus Δu and drops the VoiceOver position word; G8 late watch sync never re-derives the settled wear facts; G9 with no newer cycle a settlement stays `.current` up to 36 h and every refresh re-dates it, so app, Home and widget show yesterday's slope and "Last night" report as today's (fix: expire on the settled sleep's end + 20 h); G10 the 28-night chart neither names nor separates the HRV measure. Tests: Linux `QualityAxisIndependenceTests`, `SDNNSourceSwitchTests`, two `MetricSeriesTests`; `SlopeReadoutTests.lineRunsBreakAtGaps` (readouts probe on Linux); Mac-only `ReportSceneConsistencyTests.staleRewriteKeepsChronicFacts` and the `NightsChart` change (statically reviewed). Linux: SceneEngineTests only the known bitwise fingerprint test red; InsightsTests 163/163; readouts probe 64/64. Remaining: G1/G2/G9 on the Mac; owner decisions on G3, G4, G6, G8, G9 (provisional subtitle), G10 (copy); re-run the audit on the integrated LP1/LP3/LP4 head; device checks listed in the audit.

- LP4 + LP6 (separate slope and spirit inputs; bounded calibration trial — design only): done on `claude/lp4-lp6-design`, docs only, revised after two three-reviewer checks, integrated on `claude/lanes-integration` on 23 October. [LP4 scene-axes design](plans/2026-10-22-lp4-scene-axes-design.md): coupling evidence (including display-tier rules and the methods page), current energy as the spirit source (explicit energy answers, provisional 3 h validity cut by recorded sleep and the 04:00 scene day passed in as `SceneInputs.spiritHorizon`, explicit unknown/expired with the last time), additive contracts (explicit public inits for the new types) with a bit-identical legacy policy first, guarded by goldens recorded on 3.6.0 before any type change, and a SceneEngine bump only when the policy flips (written as 3.7.0; 3.9.0 at the earliest after LP2 and LP1, see the design's version note), Step B's on-demand shadow reading for the debug page, the full list of 12 production and 15 test `SceneParameters` sites, `.checkIn` reload cap (Step C, with the spec §10.6 edit), tests, migration, risks, decisions LP4-D1–D16. [LP6 trial protocol](plans/2026-10-22-lp6-calibration-trial-protocol.md): one personal threshold offset in shadow (all five λ candidates stored on device) vs the displayed four-parameter calibration, 60 ± 15 min energy matching, calendar-day dev/held-out split with a development cohort closed at D_dev while enrolment continues, fixed analysis schedule (the pre-declared interim amendment is the one amendment that covers earlier data), exposure and comparator-divergence analyses, confirmation size powered for the actual promotion rule (about 54 participants at a true effect of 0.10 bands), decisions LP6-Q1–Q12. Verified by re-reading every cited path at `77d408c` and a small power simulation; no code or strings changed. Remaining: Roger's decisions; LP4 implementation needs LP2's typed energy record; LP6 needs LP2 and LP3 records and a consented pilot data path before enrolment; LP2 and LP3 are now integrated, but LP3's record keeps compact inputs, not the full issue-time `ForecastInputs`, F0-fixed band and shadow block that LP6 §6 and §11 (LP3 items 1 and 5) require, so that prerequisite stays open (integration note under the protocol's status line, 23 October).

- Widget animation feasibility spike: done on `claude/widget-animation-spike` (base `77d408c`; integrated on `claude/lanes-integration` on 23 October, not merged into the work branch; merges `codex/widget-animation-handoff`; examples and docs only, production `App/` and `Widget/` untouched), two rounds of review fixes applied 23 October. [Feasibility report](research/2026-10-22-widget-animation-feasibility.md): technique, font bytes (0.55–0.68 MB per 30-frame loop, 0.59 MB average, measured; 192 loops, 114–131 MB for the production axes at 0.59–0.68 MB per loop, derived), decoded memory (20–30 MiB per loop, derived; a 510 px loop alone sits at the spec's 30 MB (MiB) limit), energy and App Review (2.5.1, 2.4.2) risks, conflicts with spec 10.2/10.6 (no widget limb animation), D-UI-3/4/7, the continuous body, position u and the uphill-only slope model, an LP4 check and a per-item handoff acceptance table; recommends keeping the still widget for release and measuring the MVP on a device first; six decisions for Roger. Prototype in `examples/widget-animation-mvp/`: signed-slope walk/run rig (−8°…+18°) with numeric contact check (22/22 pass, 6/6 injected faults caught), road marks that move with the planted heel (exporter-checked) as ground texture, multi-bank export/bake/configure with duplicate-key checks, fail-closed pose and road-mark checks, and a refusal of body, cane or spirit labels the rig cannot draw (9 banks re-exported headlessly, 271 fonts verified), and a Swift adapter sketch from `SceneParameters` that reports slope, body and spirit differences and keeps faint figures, non-systemSmall families, legacy and incomplete banks on the still; ties among banks that differ only in spirit go to the requested spirit, then bank id (23/23 tests via `Adapter/linux-probe.sh` against the real SceneEngine, zero warnings; the probe refuses a probe-dir that is the repository or another package). Remaining: device measurement of memory (including a large registered catalog), energy and Home Screen frame rate; body/age variant art and every device-only acceptance item (section 8.1); Roger's decisions.

- Field Notebook full-app stub type-check: dropped (23 October 2026). Roger's Mac round of 22 October (`5683825`) compiled the full app and widget with 0 warnings, which covers what this lane was to check; its harness lived only in the session scratchpad. It was kept in use there and committed on 26 October 2026 as `tools/linux-check/app-typecheck/` (see the account-move section).

## Merged on 23 October 2026: public build, UI refresh, UI audit round 2

The three branches below (`claude/public-build`, `claude/ui-refresh`, `claude/ui-audit-round2`) are merged into `claude/gifted-ride-wodtmy`; the per-branch Mac commands in their sections are superseded by one round on the work branch (section 6 command, default branch). Merge resolutions: `OnboardingModel` (the public build's `whoopAvailable` with the refresh's step-only paging and `page(of:)`), the public onboarding UI test and model test follow the six-page flow (one tour page; "About you" on the Health page), the tour comment counts 63 stations. Checked after the first two merges: full-app stub type-check in Debug, Release (public) and Internal, App and Widget 0 errors and 0 warnings, AppCore / AppPresentation / WidgetCore clean; Linux `VitalsCoreTests|IngestionTests|SceneEngineTests|InsightsTests` 744 tests, only the known bitwise fingerprint test red; `strings.py check` clean.

## Watercolor picture (24 October 2026, D-UI-13)

Roger, after seeing the illustrator's first painted figure on Home: "Make the sun, and the background with it, in a similar watercolor-doodle style; every rule follows this painting (no backpack, no hat)." Recorded as D-UI-13 (`docs/specs/ui-design-decisions.md`), with notes in spec 10.2 and 10.8 and in the animation plan.

- **Art** (`tools/watercolor-art/build_scene_art.py` → `Sources/SceneRendering/Resources/watercolor-*.png`, 2.4 MB, deterministic): her PSD's 17 visible layers in five pieces sharing one 321 × 584 px frame (legs; torso with neck, coat, arms and hands; head; scarf end; scarf collar; `figure.json` records the frame, the pieces' boxes and the feet). Procedural watercolor in her manner (pooled colour, grain, a thin broken pencil contour, doodled rays): sky washes for clear, cloudy and rain, a hill wash, sun, cloud and rain, each light and dark, from the `SceneTheme` tokens. Washes are 760 px wide (widget memory). The PSD is not in the repository.
- **Renderer** (`SceneRendering` 3.2.0): `WatercolorRenderer` draws every picture (Home, the onboarding tour's example, the Home Screen and Lock Screen widgets); `SceneRendererRegistry` falls back to the placeholder when the art is missing (`WatercolorArt.isAvailable`). Same geometry and palette decisions as the placeholder (`PlaceholderLayout`, `PlaceholderPalette`). Figure (`WatercolorFigureStyle`): 1.2 × the layout's figure box; κ bends the upper body at the hip; spirit turns the head about the neck; no cane (this is the young figure; the cane comes with the older figure's painting, Roger, 24 October 2026); running leans, resting slumps, reading bows the head over a book (only walking is painted); app-screen motion is the walk's bob, the breath and the scarf's swing (`LimbClock`); monochrome families draw ink silhouettes; a sketch is colourless with its lower half faded. Backdrop (`WatercolorBackdrop`): the sky's wash (paper on an empty sky), the hill's wash under the ground line (a rainy day's shade over it), the line in pencil (ink at the placeholder's width when monochrome, dashed for a sketch), the projection, the weather art (a cloudy sky's cloud covers half the sun). Art is read through `Bundle.module` and kept in an `NSCache`.
- **Tests:** `WatercolorFigureStyleTests` and `WatercolorArtTests` (new); `SceneRendererSelectionTests` now expect the watercolor renderer for every family and the art in the package; the package version test 3.2.0. The smoke tests (every family × light and dark renders deterministically; walking and reading differ) run on the new renderer.
- **Verified on Linux:** full-app stub type-check (session harness, stubs extended for `ImageIO`, `Image(decorative:scale:)`, `clipped`, `saturation`, `mask(alignment:_:)` and others): App and Widget in Debug, Release and Internal, 0 errors and 0 warnings, also through SIL; `SceneRendering` with full function bodies, 0 errors and 0 warnings, and through SIL. Previews of the scenes rendered by a Linux mirror of the renderer (sent to Roger). Not run: `SceneRenderingTests` (macOS), Xcode builds, the screenshot tour.
- **Mac round on `0df5a56` (24 October, `6456929`):** 3,859 unit tests passed (the new watercolor tests among them, so the art loads through `Bundle.module` under `swift test`); Debug, Release and Internal built with 0 warnings; 53 of 54 UI tests passed and the screenshot tour shows the watercolor picture on the simulator (Home light and dark, the steep rainy day, the first-run sketch). The one failure is `testOnboardingProfile` in the pseudo-language again: the profile rows now read on one line each with the note under the name (the `LabelStampLayout` fix worked), and the finding without an element remains; candidates in the tree are the region row's garbled "Match this iPhone (@)" value and the two-line footer. Not a blocker for internal TestFlight; still open for the merge into `main`.
- **Fix for the last UI-test failure (26 October, not verified):** the tree of `testOnboardingProfile` [pseudo] shows the Apple Health page's footer with "Allow access" and "Not now" stacked: the pseudo-language had pushed `OnboardingActionRow`'s `ViewThatFits` to its second copy. That is the pattern of the lock card's and the landing page's unnamed "Text clipped" findings (22 October), which went away when their `ViewThatFits` became `RowOrColumnLayout`; the audit lab flags `ViewThatFits` too (R, 2 of 2 in rounds 2 and 3). The other onboarding pages the audit visits show one button in that row, so it stays on its first copy there. `OnboardingActionRow` is now `RowOrColumnLayout` (one set of buttons, same look); the footer guidance in `PageFooter` and `DetailSheetFooter` now names `RowOrColumnLayout`. The profile rows' `ViewThatFits` (`RuledRow`) was left alone: Settings › You shows the same rows and passes. Checked on Linux: `tools/linux-check/app-typecheck` (App and Widget in Debug, Release and Internal, 0 errors and 0 warnings; SIL clean). The next Mac round verifies it.
- **Mac round blocked by an unpushed result (26 October):** Roger's terminal showed the close-out's push refused (the account-move commit had landed meanwhile), and the next `git pull` stopped on "divergent branches": the round's result commit is still only on the Mac (no result commit after `6456929` on GitHub). `tools/mac-close-out.sh` now pulls with `--rebase` at the start and pushes a leftover result commit before the round, and if its own retry fails it says how to push by hand; the standard command in CLAUDE.md pulls with `--rebase`.
- **Mac round on `b025427` (26 October, `a170396`): all green.** 3,859 unit tests passed (`DV_SLOW_TESTS=1`); Debug, Release and Internal built with 0 warnings; 54 of 54 UI tests passed, `testOnboardingProfile` included, so the action row's `RowOrColumnLayout` (`5584503`) cleared the last finding. The leftover result `b025427` (24 October, same code as the green round before it) had reported 342 issues in `swift test`, all on SwiftData saves refused with "you don't have permission" (Cocoa error 513); with nothing changed in Storage since that green round, it was an environment fault on the Mac at the time, and this round passes. The work branch now meets the merge bar for `main` (full macOS tests, zero-warning builds, UI tests); merging still needs Roger's approval for that action.
- **Simulator in one command (24 October):** Roger asked to try the build in the Simulator; this session cannot reach his Mac, so `tools/run-simulator.sh [scenario] [light|dark]` builds Debug, installs and launches it with sample data (`homeCalibrated` by default). Not run yet (no Mac here).
- **Roger's follow-up (24 October):** this is the young figure, so no cane; an older figure with the cane will be painted; this build is only to see the effect. The other poses, the older figures, the body-age mark and the app icon come from the illustrator. The cane was removed from the renderer the same day.

## Mac round of 24 October 2026 (`cb653bd`, testing `81c6507`)

All 3,851 unit tests passed (`DV_SLOW_TESTS=1`); the app and widget built with 0 warnings in Debug, Release (public) and Internal. Of the 54 UI tests one failed (11 in the round before): `testOnboardingProfile`, a "Text clipped" finding without an element in the pseudo-language pass. Every contrast line, the hit-area finding and every "Text clipped" finding with an element are gone.

- **Audit lab, round 3:** the tracking variants were flagged (K1 `View.tracking`, K2 `Text.tracking`: 1 of 2 each, the "Sleep and heart rate" probe) and the kerning variants were not (K3, K4, K6 the app's style: 0 of 2), nor was the control without spacing (K5). So applying the letter spacing as kerning is what cleared the small-caps findings. The ink measurement found no ink past any probe's frame at XXXL or AX5, so the check reacts to tracking in a way the drawn pixels do not show; the 13 pt overflow read off the downscaled AX5 shot of 23 October was not reproduced. Controls: R flagged 2 of 2 again; U ("Today Today") 0 of 2 this time.
- **The remaining finding:** the tree shows the profile rows' name and note sharing the name column in an `HStack`: "Birth year" and "From Health" both wrapped to two lines (66.7 and 74.3 pt wide), the region row's note likewise. `RuledRow`'s name and note are now a `LabelStampLayout` (the note goes under the name when they do not fit), and the note has a vertical `fixedSize` like the name. Same look whenever they fit. Not verified: the next Mac round.

## UI-test fixes after the Mac round of 24 October 2026 (`bbb0bf0`, testing `8b58cc9`)

The Mac round on the merged work branch (`8b58cc9`) passed all 3,851 unit tests (`DV_SLOW_TESTS=1`) and built the app and widget with 0 warnings. Of the 54 UI tests, 11 failed, all of them `AccessibilityAuditTests` (20 in the round before): check-in (light, dark), the slope detail page (light, dark), methods scorecard, onboarding finale, onboarding "Apple Health and you", settings, Settings › Apple Health, Settings › You, walk rhythm. Every other UI test passed, including the onboarding flows, Home, the public build and the screenshot tour (214 shots). The Release and Internal builds were not in the summary: the script that ran was the copy on the branch Roger's checkout was on before the run (`claude/lanes-integration`, which predates the two-variant build step); the script itself checked out and tested the work branch, so the next round runs the current script.

- **Harness regression (17 of the failure lines).** Every contrast failure measured 1.0:1 or 1.1:1 (the slope page's tier words and "ms", the methods paragraphs, three settings rows). The element shots are black and the full-screen shots show the pages scrolled to the bottom: the round-2 re-check swiped up for an element in the bottom strip and then measured the elements after it, which the swipe had carried off screen. Fixed in `AccessibilityAuditTests.run`: elements are measured where the audit saw them, and the screen's evidence is taken, before anything moves; bottom-strip elements come last, top to bottom, each scrolled up by a slow drag of measured length (`UITests/Support/ScrollIntoView.swift`) instead of a swipe; an element not wholly on screen when its turn comes keeps the audit's finding ("not measured"). Pixel code moved to `UITests/Support/ScreenPixels.swift`.
- **"Hit area is too small" on "High confidence" (slope page).** The confidence marks are one combined element (`children: .ignore`) that the audit took for a control. They are static text, and now say so (`.isStaticText`).
- **Squeezed profile rows (pseudo-language, finding without an element).** On the onboarding "About you" section the tree shows "Sex" and "From Health" squeezed into columns 26 and 43 pt wide beside "Not read yet": in `RuledRow`'s inline line the dotted leader, which stretches without limit, took an equal share of the line with the name. The name now ranks between the value and the leader (`layoutPriority` 0.5), so the leader only gets what is left. No change where everything fits.
- **"Text clipped" (the remaining findings with an element).** Every one is a small-caps label with positive tracking that wraps at some larger size: "What Longroad reads", "Apple Health" (page label), "From Apple Health", "The first few weeks", "Gentle · Steady", "And your energy?", "Your usual range", "Sleeping heart rate", "High confidence", "Flat", "Gentle". The AX5 shot of Settings › Apple Health shows the first one wrapped with "WHAT LONGROAD" drawn 13 pt past the column its rule spans (measured on `audit_testSettingsAppleHealth_en_ax5.png`); at the default size the same text fits its frame. Working reading: with the letter spacing applied as tracking, the text breaks its lines narrower than it draws them. `NotebookTextModifier` now applies the same letter spacing as kerning (`.kerning`), which is expected to wrap within the frame; nothing changes at the default size. Not verified: the lab measures it (next point).
- **Audit lab, round 3** (`App/Debug/AuditLabScreen.swift`). Round 2's result: flagged R (`ViewThatFits` in its side-by-side arrangement) and U ("Today Today" in the margin column), 2 of 2 each; round 1's positive controls H and M were not flagged with the labels one point larger, so the layout pattern alone does not predict the check. Round 3 keeps A, R and U as controls and adds the K variants: two wrapping captions in a 180 pt column with the letter spacing as `View.tracking` (K1, the old style), `Text.tracking` (K2), `View.kerning` (K3, the new style), `Text.kerning` (K4), none (K5) and the style itself (K6). `AuditLabTests` reports the audit's flags at the default size and, at XXXL and AX5, how far each K probe's ink reaches past its frame (`ink` lines and `audit_lab_<size>_<probe>` crops).
- **Clip evidence at large sizes.** For each "Text clipped" finding the harness now relaunches at XXXL and AX5, finds the text by type and label, scrolls it into view and measures how far its ink reaches past its frame: `[clip-check]` lines (in the result commit message, new section in `tools/mac-close-out.sh`) and `audit_<test>_<pass>_<size>_clip<n>` crops. Evidence only; the audit's findings stay the failures.
- **Verified on Linux:** `tools/linux-check/run.sh --filter VitalsCoreTests` 218 tests passed (source guards included); full-app stub type-check (session-only harness): App and Widget in Debug, Release and Internal, 0 errors and 0 warnings, also through SIL; AppCore, AppPresentation and WidgetCore clean; the UI-test target shows only the known Linux gaps (`NSPredicate(format:)`, `NSNumber` as `CVarArg`). Not run: macOS unit tests, Xcode builds, UI tests.
- **Next:** the usual Mac round (section 6). If K3 and K6 still overflow, the lab's other variants say which spacing to use.

## Public build: Apple Watch only (23 October 2026)

Branch `claude/public-build`, created from the work branch head `01789ac`; merged into `claude/gifted-ride-wodtmy` on 23 October 2026 together with the UI refresh and the UI audit round 2. Implements the [public release scope](plans/2026-10-22-public-release-apple-watch-only.md) with Roger's answers of 23 October (its section 7).

- **Mechanism (compile-time, plan section 3).** `project.yml`: new `Internal` configuration (release type) and scheme `Longroad Internal`; `LONGROAD_WHOOP` in Debug (`DEBUG LONGROAD_WHOOP`) and Internal; Release (the App Store build, scheme `Longroad` archive) is public. Internal build numbers are `<commit count>.1`. The App reads the flag once (`App/BuildVariant.swift`); `AppEnvironment.production(whoopAvailable:)` and `uiTest(_:whoopAvailable:)` take it as a `Bool`. Public: `WhoopUnavailable` placeholders instead of the WHOOP reader, OAuth authorizer, keychain credential store, traffic governor and revoke transport (no WHOOP network call, the keychain items are never opened); the night source is fixed to Apple Watch by the pure `Ingestion.NightSourceResolution` (TriggerHub, backfill and settlement get it from the composition root). DEBUG `-DVPublicBuild YES` forces the public behaviour.
- **Surfaces.** Onboarding: Apple Watch path only, no WHOOP controls, no duplicate-steps step (`OnboardingModel(whoopAvailable:)`). Settings: no night-source switch, cross-source row, WHOOP page, WHOOP device changes, WHOOP step-writes note or WHOOP Journal import; public wording for the Connections footnote, the Data row and the diagnostics line (three new `.public` strings); delete-all lists without WHOOP lines; no WHOOP section in the diagnostics report. Methods: `MethodsContent.publicSections` (seven WHOOP paragraphs rewritten for Apple Watch nights or dropped). The Start Exercise Focus intent description has a public variant. Alert-layers footnote, Home, detail pages, focus and widget were already gated on the night source. The weekly digest's "Your WHOOP wasn't worn enough…" is now device-neutral in both variants.
- **Also:** `VERSION` 1.0.0 (first App Store version); trial display name "14-day Trial" (StoreKit config, UI-test purchase store, fixtures, comment); `tools/check-release-harness.sh` also refuses `DVPublicBuild` in Release; `tools/mac-close-out.sh --with-app` also builds Release and Internal and reports their warnings.
- **Tests added.** `NightSourceResolutionTests` (Linux), `BuildVariantGuardTests` (Linux source guards on `project.yml` and where the flag is read), public cases in `MethodsContentTests`, `MethodsModelTests`, `OnboardingModelTests`, `DiagnosticsReportTests` (macOS), UI tests `PublicBuildTests` (onboarding, settings, data page, unreachable WHOOP page) and nine `public-*` screenshot-tour stations. The existing WHOOP UI tests keep running in Debug.
- **Verified on Linux (not on a Mac yet):** `tools/strings.py check` clean; `tools/linux-check/run.sh --filter "VitalsCoreTests|IngestionTests|InsightsTests"` 557 tests passed, including the new guards and `NightSourceResolutionTests`. Full-app stub type-check (scratchpad harness): App and Widget 0 errors and 0 warnings in all three flag sets — Debug (`DEBUG LONGROAD_WHOOP`), Release/public (no flag) and Internal (`LONGROAD_WHOOP`) — also through SIL; AppCore, AppPresentation and WidgetCore 0/0; the AppCoreTests and AppPresentationTests targets type-check with no error in the changed files; UITests show only the known Linux/stub errors (one more of the known `NSPredicate(format:)` kind, in `PublicBuildTests`). Not run: macOS unit tests, Xcode builds, UI tests.
- **Next:** Roger's Mac round on this branch (`LONGROAD_BRANCH=claude/public-build`), then the device check of plan section 5 (public over internal). App Store Connect: "14-day Trial" display name, the public store text and review notes ([release doc](release/app-store-submission.md) sections 3 and 5), archive checklist (section 8, item 14).

## UI-test fixes after the Mac round of 23 October 2026 (`a15bb93`)

The Mac round on `b20f53f` passed all 3,831 unit tests (`DV_SLOW_TESTS=1`) and built the app and widget with 0 warnings. Of the 50 UI tests, `HomeTests` now passes and 20 failed, all of them `AccessibilityAuditTests`. The changes below are on `claude/ui-audit-round2` (from `01789ac`), made on Linux and not merged into the work branch. The next Mac round decides: `cd ~/Longroad && git pull && LONGROAD_BRANCH=claude/ui-audit-round2 caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`, or the usual command once the branch is merged.

- **What the audit lab measured** (`docs/ui-screenshots/audit_lab.txt`): 39 probes on one screen, 9 flagged, and every variant was all or nothing across its three sub-point phases. Flagged 3 of 3: the caption beside a time stamp in an `HStack` (H; the stamp itself 0 of 3), and the caption as a pen link's label, alone (M) or in `LabelStampLayout` (N). Flagged 0 of 3: the caption alone (A), with a flexible frame (B), with `fixedSize` (D), in the system caption font (G), in a `VStack` (L), and beside the stamp in `LabelStampLayout` with a hugging (K) or a flexible (P) label.
- **Decision from that data.** The layout around a text decides. Its own flexible frame, the width it is offered (slack included), its sub-point position and its font and tracking do not. H and K draw identical frames at the default size, so the check is not a default-size geometry test. The audit steps the text size and lays the screen out again (other projects report the same), and the reading that fits is that it flags a text that a larger size squeezes beside a sibling that keeps its width. Judged by that, the 22 October experiments: flexible frames on texts are refuted and removed wherever they were added, except the tier column's words, which pass inside their own layout. `LabelStampLayout` is supported and becomes the rule. Its 8 pt slack showed no effect on a button label; it stays only in the buttons that now pass ("Settings", "Tap to show", the night-data link). `TierColumn` stays (its words passed).
- **Squeezed labels (supported by the lab).** `LabelStampLayout` no longer keeps a trailing piece that cannot get narrower beside the label: it moves under the label like a text stamp, so no label is squeezed. New `placement: .lineEnd` for pieces printed at the right edge. Moved onto it: the check-in "And your energy?" with "Optional" (the fixed-size "Optional" squeezed the question to two lines in the pseudo-language, the lab's H pattern at the default size); the walk-rhythm tier head ("Gentle · Steady", "Flat · Go"; name, "Today" and the fixed-size cycle mark); the onboarding page header (the page mark wrapped "First weeks" on the finale, and would squeeze "The picture" at larger sizes); the paywall's "What's included" head; and, replacing a `ViewThatFits` (next point), detail sections' title and note, the hero figure and its confidence marks, and the session end's Skip and footnote.
- **Swapped or duplicated views (best-supported reading, not measured).** `ViewThatFits` keeps each arrangement as views of its own and switches between them as the text size steps. Every flagged slope text ("Your usual range", "Sleeping heart rate", "Last 28 nights") and "Delete everything" sat in a `ViewThatFits` that the pseudo-language had pushed to its second arrangement, and only there: in English the same texts pass. New `RowOrColumnLayout` (one set of views, in a row or a column or two-column grid) and `DetailFactsLayout` replace `ViewThatFits` on the flagged screens: detail facts, sections, hero figure, chart legend, tier scale, delete-all buttons, lock-card buttons and links, session-end footer and walk-rhythm legend. `SessionFactsRow`, the rating figures (`RatingFigureStrip`, on the check-in and session-end sheets; the Live Activity's styles are untouched) and the today line switch arrangement at accessibility sizes through `AnyLayout` instead of `if`/`else`, so their views persist.
- **Slope page, "Hit area is too small" without an element (light and dark).** `testHomeDetailWeather` passed, so the cause is a slope-only block (tier scale, confidence marks, nights chart, legend). The tier scale's `ViewThatFits` held a hidden `Grid` copy of its four cells, which carry a value ("Today"). That is the candidate, now one set of cells in `RowOrColumnLayout`. Not verified.
- **"Now Now" (scene, focus, landing).** The margin label sits in a fixed 50 pt column, which a word in small capitals outgrows at the accessibility sizes. There the label now sits above the sentence in the text column (`AnyLayout`); below them nothing moves. This does not explain why "Today Today" on Home, the same component, was never flagged (lab variants T and U measure it).
- **Onboarding, "Element has no description" (5 tests: the page's paper, the footer's paper, the first page's empty back-button slot).** The page-turn modifier (`LeavingPage` in `OnboardingContent`) applied `.accessibilityHidden(false)` to every page at rest, which overrode the decoration's own `.accessibilityHidden(true)`. Settings and methods share the paper and the container but not that modifier, and pass. At rest the page now gets no hidden modifier (it is a plain container); a leaving page is one empty element for the length of the turn. Confidence: medium.
- **`testLanding`, contrast 2.2:1 on "—".** The element shot shows the "Start focus" button: the dash lay under the opaque footer, and the harness measured the footer. The harness now scrolls an element that reaches into the bottom strip up out of it (at most two swipes) before measuring its pixels. This is not an exemption: an element that does not move is measured where it is.
- **Not explained; expected to stay uncertain:** "Check-in" on the check-in sheet (the same eyebrow passes on the paywall), "The first few weeks" on the finale (English; the stops above and below pass), "How did this session feel?" (a single text in a `VStack`, flagged in every round since the grey-box UI), "From Apple Health" (a section heading without a stamp), the locked card's "Free trial" and its finding without an element (its tree shows an empty piece in the combined eyebrow, next to a stamp whose format string the pseudo-language garbled: "Ended @ Ended Sat, Oct 17"), and the session-end sheet's findings without an element (English and pseudo-language). Some may go with the layout changes on the same screens; none has a measured cause.
- **Audit lab, round 2** (`App/Debug/AuditLabScreen.swift`, same test, two probes per variant): controls A and H; `ViewThatFits` drawn in its second (Q) or first (R) arrangement; a size-dependent `if`/`else` (X) against `AnyLayout` (Y); a two-line caption alone (S); "Now Now" (T) against "Today Today" (U) in the 50 pt margin column; the caption off the pixel grid (Z; some flagged frames sit at y .38, .50 and .83); the pen link with the caption (M) against plain link text (O).
- **Harness.** A pass with "Text clipped" findings also photographs its screen at the largest standard and the largest accessibility text size (`audit_<test>_<pass>_xxxl` and `_ax5`, carried to `docs/ui-screenshots/` with the other `audit_*` shots), because its default-size evidence shows nothing cut. The bottom-strip contrast re-check scrolls first (above). No new exemptions.
- **Verified on Linux:** `strings.py check`; `tools/linux-check/run.sh --filter VitalsCoreTests` (source guards); the full-app stub type-check (session-only harness): App and Widget in debug and release, 0 errors and 0 warnings; the UI-test target shows only the 8 known Linux and stub gaps.

## UI-test fixes after the Mac round of 22 October 2026 (`5683825`)

The Mac round on `77d408c` passed all 3,733 unit tests (`DV_SLOW_TESTS=1`) and built the app and widget with 0 warnings. 27 of the 48 UI tests failed: 26 accessibility audits and `HomeTests.testEntriesOpenTheirDetailPage`. The fixes below were made on Linux and are not verified yet; the next Mac round (section 6) decides.

- **Text clipped (English and pseudo-language passes).** Almost none of the flagged texts is cut in the element screenshots. The changes below are experiments, not verified fixes. They rest on a hypothesis from Mac round 4: the audit flags a text offered exactly its own width. The round-4 evidence is confounded, because the "Unlocked" change also replaced a system `Label`. The 22 October run contradicts the hypothesis. "Weather Weather" in the same eyebrow `HStack` was flagged on Home (y 584) but not on the scene page (y ≈ 619). "Steep Steep" was flagged although its tier column already offered it about 14 pt more than it used, while "Flat Flat" and "Gentle Gentle", the widest words of their columns, passed. "Now Now" was flagged with 20 pt to spare in its 50 pt margin frame, and "Today Today" in the same frame was not. So the flags may follow position, string and the tracked small-caps styles rather than the offered width; the audit lab (below) is meant to tell. If it points at font metrics, the next round fixes the type styles in `Shared/Notebook`, not single rows. Offered width alone leaves a hugging text's own frame at its glyphs, so the flagged texts now also get a flexible frame on the text itself, the round-4 pattern ("Unlocked", `82a0ee5`). Whether the audit measures that frame or only the glyphs is not known: "Now Now" was flagged with a 30 pt frame inside its fixed 50 pt one. The experiments:
  - **Label + stamp lines** use `LabelStampLayout` (`App/Notebook/LabelStampLayout.swift`). It offers the label all the width the stamp leaves and places the stamp right after the label's text (its ideal width plus the gap), not after the label's frame. Eyebrows and headings give the label a flexible frame (`.frame(maxWidth: .infinity, alignment: .leading)`), so its own frame spans the line while the stamp stays where it was; every such row already sat in a full-width column, so nothing moves. This covers the onboarding page name, readout entries, detail sheets, index cards, onboarding rows, finale stops, methods sections, `IndexSection` and the rhythm table head.
  - **Button labels** keep hugging labels, because a flexible label would make the button fill the line: `RunningHead`, "Tap to show" and the night-data link stay in a `LabelStampLayout` that reports up to 8 pt of slack. The four button-label failure lines are not addressed: "Settings" 204×44, "Tap to show" 142×44, "Use Apple Watch at night instead" 303×44 and "Delete everything" 276×50 were reported with frames far larger than their text, so neither offered slack nor frame slack explains them. The lab's M and N variants measure a button label. The stacked delete-all button is back as it was (its slack had widened the rust fill on one side only). "Tap to show" keeps the experiment: the slack replaces its 6 pt trailing padding, the button grows by at most 2 pt, and the words stay where they were. The session-end fact values also use the layout, with a hugging number.
  - **Single texts** beside a `Spacer` or in a full-width column get a flexible frame: detail sheet and detail-section titles, the check-in and session-end questions, the fact cells and "What's included". Where a flexible frame replaced a `Spacer`, the stack spacing keeps the old minimum gap (the spacing on both sides of the `Spacer`'s minimum): 24 pt in the rhythm head and "What's included", 16 pt in the check-in question and detail sections.
  - **Slope tier words** ("Uphill", "Steep") sit in a small `TierColumn` layout. The column is 4 pt wider than its widest piece, and each word has a flexible frame and is placed at the column's width, so its frame spans the column. The column measures its heights at the width it places the words at, so a word that wraps when measured is never placed one line shorter.
  - **Home's margin label** ("Now") may wrap downwards and has a flexible frame across the margin column, still right-aligned, so nothing moves.
  - **Held back.** Visible tweaks that rested only on the hypothesis were not made: "≤5" and "≥20" stay two texts 1 pt apart, and the index card's stacked stamp keeps the mock's 3 pt gap (`LabelStampLayout(lineGap:)`).
  - **Not addressed: `testLanding` and `testLocked` [pseudo], "Text clipped" without an element.** Their wording, "Text of this element may be clipped", differs from every SwiftUI text finding ("Text of this SwiftUI.AccessibilityNode…", the session-end findings without an element included). Labels inside other combined eyebrows ("Longroad Unlock", "The first few weeks") were reported as texts of their own. So the culprit may be a container, such as the index card (a `.contain` element with an identifier), rather than its eyebrow. The index card's eyebrow got the same flexible label as the others, but that is not counted as a fix. The pass's tree attachment (`audit_<test>_pseudo_tree`) is the next step.
- **Onboarding.** VoiceOver's escape action moved from the page's plain `VStack` to the onboarding container, after `.accessibilityElement(children: .contain)`, as on `IndexPage` and `MethodsPage`. This targets the unlabeled-element and hit-area findings. The WHOOP credential fields now carry their names as accessibility labels.
- **Settings "Body age" contrast 1.6:1.** The tick-box row's accessibility representation hides the system switch's label (`labelsHidden` plus `accessibilityLabel`). With its label shown, the switch had laid out a phantom text that was never drawn.
- **Audit harness.** Compact buttons (narrower than 80 % of the window) now get the same pixel contrast re-check as text elements, for the "Restore purchases" and "Disconnect WHOOP…" false positives. Full-width row buttons (ruled rows with an action, readout entries, tick-box rows) keep the audit's verdict: their ink title would hide a faint secondary text in a darkest-against-lightest pixel check. Findings without an element attach the accessibility tree (`audit_<test>_<pass>_tree`, carried to `docs/ui-screenshots/`), and their failure line names it; the tree can narrow such a node down by elimination at most, never name it. There are no new exemptions. Failure lines print element frames with two decimals. A new DEBUG audit lab (`-DVScreen auditLab`, `App/Debug/AuditLabScreen.swift`) and `UITests/AuditLabTests` only report and never fail on findings. The lab is a paired, repeated measurement: one caption ("Weather Weather") in ten layout and font variants, each drawn at the same three sub-point vertical phases of a 3x screen. The pairs are a hugging text against one with a flexible frame (A/B), the eyebrow with a hugging label against one with a flexible label (K/P), and a link button's label alone against one in a slack-reporting `LabelStampLayout` (M/N). So a layout effect shows across all phases and a position effect across the phases of one variant. The lab screen is a container element with its identifier, as the app's pages are, so the probes keep their own identifiers. The test runs only the textClipped audit, in English, and prints every probe's width and top edge with two decimals; the close-out script copies its `[audit-lab]` lines into the result commit message. With the lab and the weather detail audit below, the UI test count becomes 50.
- **Slope detail page, "Hit area is too small" without an element (light and dark, English pass): a candidate, not a verified fix.** The slope page was the only audited screen where a non-button element carried the selected trait: the current tier cell. That trait is gone. The cell keeps "Today" as its value, as onboarding's tour cells do, so VoiceOver still announces the current tier. The cell is larger than 44 pt both ways, so the trait may not be the cause. If the issue stays: the new `testHomeDetailWeather` audits the weather detail page, which shares the sheet frame, hero figure, fact cells, detail sections and data-source rows with the slope page but has no tier scale, nights chart or confidence marks. If weather reports the same issue, the culprit is a shared block; if not, it is one of the slope-only blocks. Roger is also asked to run Accessibility Inspector's Audit once on the slope page in the simulator (launch arguments `-DVUITest homeCalibrated -DVScreen detailSlope`): it highlights nodes the UI test cannot name.
- **HomeTests ("road" opened no detail page).** `revealEntry` waits until the row stops moving. It keeps swiping while the tap point is still under the floating footer.
- **`RuledRow`.** This is a layout bug, not an audit finding. A row with a value now stacks its name and value, as at accessibility sizes, when a long value would leave the name and its note a column narrower than 140 pt (scaled with Dynamic Type). Before, the Region row's name and note were squeezed to one or two characters per line in English, on both the settings "You" page and the onboarding "About you" page. By estimate from the screenshots, no other English or Chinese row changes. Rows with a short value, such as the methods contents, stay side by side.


## UI refresh: Home, onboarding, labels (23 October 2026, branch `claude/ui-refresh`)

Roger approved three changes on 23 October 2026 (section 3; D-UI-12): "Field Notebook style stays; the problem is too much text and a flat hierarchy." They are built on `claude/ui-refresh`, branched from the work branch head `01789ac` and pushed; not merged into the work branch. Screenshots come from the next Mac round (section 6, with `LONGROAD_BRANCH=claude/ui-refresh`) and go to Roger before the changes are final. Detail sheets, settings, the paywall, focus and check-in layouts are unchanged apart from the larger labels.

- **Home leads with the verdict.** Top to bottom:
  1. Header: settings button and the date (date label 16 pt, was 15).
  2. The taped picture (unchanged).
  3. The verdict: margin label "Today" / "Now" (12.5 pt, ink-2) and the sentence, for example "A 25-min walk will do", in italic 24 pt ink (was 19.5), the largest text on the page, with 16 pt above and 12 below (was 9 and 4). Notices, the setup and trial links, and the first-run line with its backfill rule sit in the same place as before.
  4. While focusing: the session entry (unchanged).
  5. Slope as one line: margin icon, "Gentle slope · Steady", "46 ms", chevron. Waiting: "Waiting on sleep data" (or "Waiting for your first night", "Not assessed today") and "—".
  6. Weather as one line: the icon of the weather now, "Clear until 2:10 PM", "4 h 10 m" (no number when the weather holds for the rest of the day), chevron. Waiting: "Starts with last night's sleep" (first run: "Starts with your first night") and "—".
  7. Today's road: the full entry as before (label and time, "62% of today's road", steps, road mark, "Slept 7 h 10 min").
  8. Body age, now last: the full entry as before, veiled by default ("Hidden for privacy", hatched veil, "Tap to show" reveals it in place, "Updates Mondays"; the detail page's "Show" and "Hide on Home again" unchanged).
  9. Footer: "Start focus" / "End focus" and "How do you feel?" (unchanged).
  - Only on the detail pages now: slope's label, "Since Oct 3", confidence ticks, range micro mark and "Usual 41–55"; weather's label, forecast time, 8-hour colour strip and "Hit rate 72%" / "Not scored yet"; what a waiting slope or weather line waits for ("Last night isn't in yet", "After the first sync", the not-assessed reason).
  - While reading: session entry, weather line, today's road; walking: session entry, weather line (unchanged rule). Without body age (switched off or hidden on Home): slope, weather, road.
  - Code: `App/Home/CompactEntry.swift` (new, Home-only; `App/Notebook/ReadoutEntry` untouched); `HomeLayout` (AppPresentation) has the new order `[slope, weather, road, bodyAge]` and `Entry.isCompact`; VoiceOver reads a compact line as "Slope, Gentle slope · Steady, 46 ms". Identifiers unchanged (`scene.entry.slope|weather|road|bodyAge`, `scene.bodyAgeReveal`, `scene.chromeLine`, `scene.canvas`, footer). Removed as dead: `StripMicroMark`, `MicroStripBlock`, `ReadoutText.slopeWaitContext`, `HomeReadouts.hitRate`, and the catalog keys `home.slope.usual`, `home.weather.hitRate`, `home.weather.unscored`, `home.slope.wait.firstData.context`, `home.slope.wait.lastNight.context`, `home.weather.wait.firstData.context`, `home.weather.wait.lastNight.context`.
- **Onboarding: ten pages became five to seven, six in the usual public flow** (Apple Watch, no WHOOP step writes, trial not started). Pages and their numbers ("Page N", no total):
  1. **The picture** (`tour`, one page, was three): the example picture (steep slope, clear sky, walking; pencil notes "Steep today" bottom left and "Next few hours" top right, the two allowed per screen), title "Your day in one picture", lead "Each morning Longroad reads last night and draws your day.", then three rows, each a margin icon, its sentence and its cells: "The slope is today's resistance" with Flat · Go, Gentle · Steady, Uphill · Care, Steep · Recover (Steep pencil-circled, read as "Example"); "The sky is the next few hours" with Clear · Focus now, Cloudy · A dip ahead, Rain · Take a walk; "Start focus, then take a walk" with Read · Seated → Walk · A few minutes. Then the personal-experiment fine print (R-P6-21). Footer: Continue. The three pages' two-sentence bodies are gone.
  2. **Night data** (`whoop`): unchanged (WHOOP and Apple Watch internals untouched).
  3. **Apple Health and you** (`health`, was two pages): title, lead, "What Longroad reads" rows and the on-device note as before, then a small-caps "About you" section: Sex and Birth year ("From Health"), Region (opens the region sheet), "Add details in Health ›" when Health has none. Sex and birth year say "Not read yet" until access has been requested (HealthKit cannot tell a refusal), then what Health gave. Footer as before: Allow access and Not now, then Continue with "Access requested". The profile page's lead and footnote were dropped (each row's "From Health" and the region's "Life tables & holidays" say it).
  4. **Duplicate steps** (`whoopWrites`): only when WHOOP writes steps to Health; unchanged.
  5. **Notifications**: unchanged (three short rows; the "Time Sensitive" sentence belongs to the permission).
  6. **Free trial**: only until entitled; unchanged.
  7. **The first weeks** (`finale`): unchanged.
  - Page numbers: the picture 1, night data 2, Health 3, then one per step of the flow: usual public flow 1–6, already entitled 1–5, WHOOP step writes and trial 1–7.
  - Model: `OnboardingFlow` (AppCore) no longer has `.profile` in the flow; `OnboardingFlow.page(of:)` maps `.profile` to `.health`. `OnboardingStep` keeps every case and raw value (additive rule; the step is not stored). `-DVStep profile` opens the Health page; `onboarding.step.profile` is its "About you" section; `onboarding.tourPage.slope|weather|focus` are the tour page's three rows. `OnboardingModel.tourPage` and the tour paging are gone; `OnboardingPageNumber.number(step:steps:)`; `TourPage` names the three rows and holds the example's parameters. `App/Onboarding/OnboardingProfileStep.swift` became `OnboardingProfileSection.swift`.
  - Strings (`tools/strings.py`): new `onboarding.tour.title`, `onboarding.tour.lead`; removed `onboarding.tour.slope.body`, `onboarding.tour.weather.body`, `onboarding.tour.focus.body`, `onboarding.profile.lead`, `onboarding.profile.footer`.
- **Labels one step larger and darker.** `NotebookFont`: header label 15 → 16, entry label 12.5 → 13.5, margin label 11.5 → 12.5 (tracking kept at the mock's em values); `NotebookTextStyle`: margin labels and time stamps ink-3 → ink-2 (ink-3 stays for drawn marks: pending icons, chevrons, dashed lines). This reaches every small-caps label and stamp in the app (Home, detail pages, settings, methods, onboarding, paywall, check-in). The Live Activity keeps the mock's 12.5 pt label (new role `NotebookFont.liveActivityLabel`, style `liveActivityCaption`): the system caps the lock-screen view and the expanded island at 160 pt, and the two-line cost sentence with the rating figures already sits close to it, so the widget and Live Activity layouts are unchanged. Home's verdict sentence (`todayLine`) is 24 pt, scaling with `.title2`.
- **Tests and screenshot tour.** Updated: `OnboardingFlowTests` (AppCore; new cases for the page count and `page(of:)`), `OnboardingPageNumberTests`, `OnboardingModelTests` (one tour page, Health goes on to notifications, `-DVStep profile` starts on Health, new page numbers, the one example), `HomeLayoutTests` (order, `isCompact`), `OnboardingCatalogTests` (tour title, lead and row sentences; the bodies are gone; A1 on the focus row), UI `OnboardingFlowTests` (one Continue on the tour, three rows present, "About you" on the Health page, no profile page), UI `HomeTests` (opens the four entries in Home's new order). Screenshot tour (54 stations, about 111 shots by default): removed `onboarding-tour-sky`, `onboarding-tour-focus` and the `-DVStep profile` page shot; added `onboarding-tour-rows` (the tour page scrolled to its rows) and `onboarding-profile` (the Health page after Allow access, scrolled to "About you"), with a new `Stop.reveal` (scroll to an element before the shot). `AccessibilityAuditTests` is unchanged: its `-DVStep profile` audit now audits the Health page, whose "About you" section carries the anchor.
- **Docs:** D-UI-12 in `docs/specs/ui-design-decisions.md`; dated English notes in the specification's sections 10.6 (Home hierarchy) and 10.7 (onboarding pages), and its R-P6-21 transparency sentence now points at the one tour page. `CLAUDE.md` still lists D-UI-1 through D-UI-11 (agents do not edit it).
- **Verified on Linux:** `python3 tools/strings.py check` clean; `tools/linux-check/run.sh --filter VitalsCoreTests` 214/214 (the source guards and catalog tests, among them `OnboardingCatalogTests`, `NotebookTextStyleTests`, `NotebookFontTests`, `DynamicTypeSourceGuardTests`, `UIStringCatalogTests`); a probe package (session scratchpad) ran `OnboardingFlowTests`, `OnboardingPageNumberTests`, `HomeLayoutTests` and the other Readouts tests, 72/72. Full-app stub type-check (session-only harness, stubs stand in for the iOS SDK): App and Widget, DEBUG and release, 0 errors and 0 warnings at the type-check and SIL stages; AppCore and AppPresentation with full bodies and SIL, 0/0; the changed test files `OnboardingFlowTests`, `OnboardingModelTests`, `OnboardingPageNumberTests` and `HomeLayoutTests` type-check against them; UITests only the 8 known Linux and stub errors (`NSPredicate(format:)`, `NSNumber` as `CVarArg`, `ElementType.button`, `matching(NSPredicate)`, `allElementsBoundByIndex`), as on the base. Not run here: `OnboardingModelTests`, the UI tests and the screenshot tour, the real compiler, and the real layout (label widths, the 24 pt verdict, compact lines at accessibility sizes): the Mac round.
- **For Roger after the Mac round** (`docs/ui-screenshots/`): `home_*` (verdict and compact lines), `home-bodyAgeShown_*` (body age at the bottom, shown), `home-steepRain_*`, `home-firstRun_*`, `home-appleWatchOnly_*` (waiting lines), `onboarding-tour_*` and `onboarding-tour-rows_*`, `onboarding-health_*` and `onboarding-profile_*`, plus any detail or settings page for the larger labels. Open questions:
  1. Body age stays a full entry, moved to the bottom, rather than one line: a one-line veiled row would put "Tap to show" inside the row's button. Make it one line too?
  2. The tour's bodies are gone; "A forecast for your mind, not the weather" is now only implied by the sky cells (Focus now, A dip ahead, Take a walk). Bring that one sentence back as the sky row's second line?
  3. The notifications page is kept as it was. Fold it into another page, or drop its three sentences?
  4. The hit rate and "Since Oct 3" are now only on the detail pages. Keep it so?
  5. Time stamps are now ink-2, the same ink as the labels beside them (told apart by the typeface). Keep, or put stamps back to ink-3?
  6. The Live Activity labels stay at 12.5 pt. Raise them after a device check of the 160 pt cap?

## 1. 现状

- **全部合入 `main`**：阶段 1–7、4b、车道 I（只戴 Apple Watch）、阶段 6 灰盒 UI（T1–T14）、2026-10-08 的后端补完（`14299a3`），
  以及 2026-10-09 的清理与重整（文档目录分层与新文档、四个大包按功能分子目录、三条清理车道去掉死代码与重复，引擎输出不变）。
- **最近一次全量验证**（owner 的 Mac 第十二轮，工作分支 `0f06c27`，结果 `be6613d`）：`DV_SLOW_TESTS=1` 全量 3,576 条全过（比第十轮少的 10 条
  是清理时随死代码删掉的测试）、app 与 widget 零警告、UI 测试 24 条全过。第十一轮没编过：一处静态审查之后的小改误删了 `HealthKitQuerying.swift`
  的 `import os`（`OSAllocatedUnfairLock` 在 os 里，Linux 上这个文件跳过、查不出），补回后第十二轮一次全绿。
- **引擎**：ModelEngine 2.19.0、AgeEngine 3.6.0、SceneEngine 3.6.0、ActionEngine 1.2.0、Experiment 1.2.0、Insights 1.2.0。全部采纳都有预注册、
  Linux 预览与 macOS 正式回放，两者至今逐数相同；终版全量回放第 37 节两组种子硬预算全过。
  On `claude/lanes-integration` (23 October 2026, not merged): SceneEngine 3.8.0 (3.7.0 = LP2 typed forecast labels, 3.8.0 = LP1 nap-aware forecast); the other engine versions are unchanged.
- **Baseline phase work is complete.** The 14 October research handoff identifies additional state/energy forecast gaps and proposed improvements; LP1-LP3 and the LP5 G7 fix are implemented and integrated on `claude/lanes-integration` (not merged, awaiting the Mac round and Roger's approval); the rest are not adopted or implemented. UI decisions and release manual work remain active.
- **进行中（2026-10-10 起，工作分支 `claude/gifted-ride-wodtmy`）**：Field Notebook UI 整体替换灰盒（D-UI-9、D-UI-10）。**第 0–7 步做完、已推，等 owner 的 Mac 一轮**
  （第 6 节命令；第一次在真编译器上编整个替换，预计会有编译错误要回来修）。owner 外出前授权一口气做完；
  计划 [2026-10-10-ui-notebook-implementation.md](plans/2026-10-10-ui-notebook-implementation.md)（第 5 节 0–7 步），调研地图在
  [research/2026-10-09-notebook-ui-maps/](research/2026-10-09-notebook-ui-maps/)。做到哪一步看这里的子条目与 `git log`。只在 owner 的 Mac 全绿后合入 main。
  每小时的「自动续跑」Routine（`trig_01GXrrEHsTvzLQZVQJf48z6m`）在撞上用量上限后接着做，第 7 步推送后删掉（2026-10-16）。
  - 第 0 步（计划、D-UI-10、地图入库）：完成。
  - 第 1a 步（字体与图标的管线）：完成，待 Mac 首轮看 actool 第一次过 SVG、两个 target 的字体注册。`tools/notebook-icons/`（一个笔压模型，56 个记号，
    `--verify-mocks` 与样稿逐字相同、只差已裁定的 check / walk / run）→ `Shared/Notebook.xcassets`；8 个上游静态 TTF 与四份 OFL 进 `Shared/Fonts/`、
    App 与 Widget 的 Info.plist 都注册；`Shared/Notebook/` 的 `NotebookMark` / `MarkImage` 与 `NotebookFont`（按样稿字号表的 39 个角色；
    DEBUG 第一次取字时用 CoreText 核对 8 个字面都已注册（since 29 October 2026, seven: Reddit Mono Medium was removed, no role used it），注册坏了 UI 测试当场崩）；
    字号守门扩到 App / Shared / Widget（`.custom(` 只放行 NotebookFont、必须 `relativeTo:`）；新测试 `NotebookMarkCatalogTests`、`NotebookFontTests`；
    `linux-check` 先跑 `--check`。
  - 第 1c 步：完成，已并回——端口 E3–E5、`HomeReadoutsModel`（E6）、`Readouts/` 纯函数（E10）、假端口、
    DEBUG 样例来源 `UITestReadouts`（第 22 条，连画面快照也答）与五个 `home…` 启动场景；E1、E2 随第 2 步。静态审查修正：挡住的读不记
    `sceneRevision`（放行后 `reloadIfSceneChanged()` 必重读），第 2 步的首页视图仍要在权益变化时调 `load()`。
  - 第 1b 步·字串（D-UI-10 第 18 条）：完成，Linux 全量过（只剩已知的指纹一类）。目录英文 123 个键一次改成 sentence case（中文不动，句中提到的按钮照新标签写），
    Swift 侧同改 `WidgetCopy` 的 Start / End focus、通知动作「Not relevant」、方法页两句与调试入口；例外：App Intents 的句子键与 Siri 短语、InfoPlist、
    组件名、StoreKit 商品名、Apple / WHOOP 的功能名、隐私政策（与网页逐字相同，仍写 Delete All Data / How I Feel，待 owner 两边一起改）。新前缀 `home.` `detail.`
    （数字只经占位符、只有 `detail.source.*` 可以点名 WHOOP）：`tools/strings.py`、`StringCatalogFile`、新守门 `ReadoutCatalogTests`，`toolListsMatchGuards` 核对两边的前缀表；
    「数字」两边同一口径 Unicode Nd（Python `isdecimal` = `CharacterSet.decimalDigits`，下标的「VO₂」放行、全角数字照报）。
  - 第 1b 步（令牌与通用组件，车道 1b-design）：完成，待 Mac 编（零警告、预览）。颜色令牌一处来源 `tools/notebook-icons/tokens.json` → 34 个浅深 colorset 与
    `AccentColor`（钢笔蓝；样稿没有的深色值按第 20 条推出、写在令牌的 `why`）；`Shared/Notebook/` 加 `NotebookColor`、字样 `NotebookTextStyle`、
    `NotebookMetrics`、五个评分小人条 `RatingFigureStrip`（app 与 Live Activity 共用，评分模型不动）；`App/Notebook/` 12 个组件文件（纸与页边栏、
    读数条目、详情页框、置信刻痕、斜线遮罩、铅笔圈、按钮、横线行、索引卡、页脚、胶带、来源标，各带浅深预览）；根上 tint 换成钢笔蓝；
    新测试 `NotebookColorTests`、`NotebookTextStyleTests`。没有新文案（字由调用方给），旧屏与 `App/Chrome/` 不动。
    静态审查：字样换色改走 `.notebookText(_:color:)`（在后面再写 `.foregroundStyle` 盖不过修饰器里那一个，「还没有」的句子与「—」原先没降色）。
  - 第 6a 步（Live Activity 与灵动岛，车道 6a）：完成，待 Mac 编（widget 零警告、`FocusActivityPreviews` 四组预览）。`Widget/LiveActivity/` 全部改成笔记本的一条：
    纸色底（`activityBackgroundTint`）+ 方格 + 双页边线、页边的姿势小人（`figure-pose-*`，取代经 `SceneView` 画的 `FocusFigureGlyph`）、小型大写标签、
    此刻该做什么的一句、天气记号 + Reddit Mono 钟点、正计时的系统进度条；收尾与走动段的评分都是 `RatingFigureStrip` 的五个小人（`RateFocusIntent` /
    `RateSegmentIntent`），收尾后不出「Noted」、不出时间戳（内容冻结、不改契约，第 16 条）；灵动岛各区按深色外观取令牌（黑底上墨是粉笔色），紧凑态是圆环、
    天气记号或勾。WidgetCore：`FocusActivityPresentation` 删 `figureParameters`、`ratingValues`、`caption`，换成 `pose` / `label` / `say` / `progressLabel`；
    `WidgetCopy` 加三句与两问（E8），`widget.reading` / `widget.exercising` 的中文对齐 app 的「在读书」「在运动」（`AppContractTests` 钉住）；
    `NotebookFont.liveActivityCost`。云端：探测包编 WidgetCore 这三个文件并跑它们的测试（13 条全过）、`VitalsCoreTests` 守门全过。
    `SceneSymbols.selfRating`（E9）widget 已不用，但 app 的 `RatingFaces`、`CheckInSheet` 还在用：第 3 步删掉它们之后一并删。
    静态审查：系统把锁屏那一条与灵动岛展开态封顶 160 pt、从底下截，走动段带天气与收尾两行成本句加评分小人行贴着上限——锁屏照样稿 `.la-rate`
    下边距 -6、进度条上方收到 8，灵动岛的小人换小一号（`RatingFigureStripStyle.island`，30×39、格高 44）、放小人时不写标签那一行，两处字号封顶 xLarge
    （守门例外）；成本句未到时那一句就是评分组的组名，读屏藏掉那一句（`sayRepeatsRatingQuestion`）；`pose` / `label` / `say` 的注释改对；
    `ui-scene-elements.md` 的 Live Activity 一节、规格 10.5 与 SceneRendering 三处注释同步。Mac 上看预览：走动段带天气、收尾两行成本句，默认字号与 xLarge。
  - 第 3 步（结束弹层、打卡、落点卡片）：完成，待 Mac 编与 UI 测试。结束弹层 = 半高详情页（成本句、事实行 `SessionEndFacts`、五个小人，点后停 0.9 秒再记）；
    打卡 = 整页详情页（小人选感觉、五个小方框记精力、「身体不适」勾选框 + 删掉的钢笔链接，记下即收起）；落点卡片 = 索引卡（日子只取 id 推得出的，`LandingStamp`）。
    纯函数（含 `UnwellMarkSpan`）在云端探测包编、跑；巡览加 `landingAcute`、`checkInDark`、`sessionEndExercise`，审计加 `testLanding`、`testCheckInDark`、
    `testSessionEndExercise`；结束弹层的两站与三条审计都带 DEBUG 的 `-DVEndSheetSample reading|exercise`（样例会话的成本句与三格 / 两格事实行，对照样稿 p5——
    UI 测试没有心率桶，真开真结束的那一场只有一格；真路径由 `FocusSessionTests` 管）；`RatingFaces` 随第 2 步删。
    静态审查修正：落点卡片答过之后关闭键交出答案（原先 1.1 秒里点关闭会丢）；钢笔链接点击区至少 44 × 44（「Skip」）；精力小方框封顶 44（AX4 / AX5 不冲出屏边）；
    结束弹层心率一格按引擎的单边分档（≤ +5 含负数都算差不多，去掉「under your usual」）；`CheckInControls.swift` 挪进 `App/Notebook/`；
    走动后回落的慢档（> 10；成本计算没观察到回落时取的单段下界只在 > 10 时才计）写「≥ n min · Slow to settle」、不再说回到平时；打卡 Save 旁的时段小字按此刻
    （每分钟刷新）算，跨 12 点 / 18 点与记下的时段一致；这一车道的 15 个英文值改成句首大写（「Off」「Optional」「Night of %@」、
    事实行各档；单位「min」「bpm」照小写，D-UI-10 第 18 条）。
    未做、待 owner 定：落点卡片的量值行（见第 7 节）。
  - 第 2 步（首页，车道 home，`worktree-wf_23ea6a0d-6c0-1`）：完成，待 Mac 编（零警告）与 UI 测试。首页（胶带固定的画、今天一行与回填细线、
    四条读数、页脚 Start / End focus 与 How do you feel?）、四个详情页（一个弹层）、会话条目（读段一页横线、走动段今天的路、运动没有终点的小径，
    只用三档词，走动段五个小人自评）、锁定首页（线稿 + 整幅画开付费墙 + 锁定卡）；例外 E1、E2 删单击 / 双击画面与点小人的年龄行；删旧件八个与
    两条守门豁免。UI 测试改按页脚按钮开始 / 结束、新 `HomeTests`；巡览加首页各状态与四个详情页（首页与坡度页另拍深色），审计加首页与坡度页（浅、深）。
    云端：字串与源码守门、纯函数探测包全过（Linux 全量只剩已知的指纹一类）。静态审查修正：详情页与首页同一时刻（取时刻表与时钟里晚的）、
    首跑只在这一页读数还在等时开首跑页（`HomeLayout.opensFirstRunPage`，带测试）、权益未判定的条目禁用、「Why it waits」只给只戴 Apple Watch 的夜、
    元素清单的外框与计时节同步。第二轮：空闲时会话与读数条目改按画的时刻表（`SceneSchedule`），换天气的那一刻天气条目与画一起换；
    换天气的倒数不足一分钟写「1 m」（`DurationParts.make(countdown:)`，带测试）；首页读数第一次读完之前各条一律「Not yet」（禁用）。
    第三轮（读屏）：身体年龄图的读屏说明按图的窗（12 周）说，不再按点数说「last 1 weekly updates」；坡度四档里今天那一格读「Today」（带选中）。
  - 第 4 步（车道 4：付费墙、试用条款、设置各页、走动节奏表、数据页与锈红删除弹层、方法页）：完成，待 Mac 编（零警告）与 UI 测试。共用组件
    （`IndexPage`、`TrialTerms`、`WhoopConnectPanel`、`HealthAccessPanel`、`ProfileFactRows`、`RegionSheet`、`WellnessDisclaimer`…）在 `App/Notebook/`，
    引导的旧件（`TrialTermsView`、`OfferDetails`、`IncludedFeatureList`、`HealthAccessView`、`WhoopConnectView`、`ProfileFactsView`、`RegionPicker`、
    `Disclaimer`）在第 5 步换掉删掉了；E7 方法页文案与新的 § 10；纯函数 `TrialDates`、`WalkRhythmToday`、`MethodsChapter` 与 `MethodsModel` 在云端探测包编、跑过，
    App 侧用 SwiftUI 替身模块在 Linux 上做了类型检查（DEBUG 与非 DEBUG、warnings-as-errors）；巡览加 4 站（选地区、Apple 健康、删除确认、§ 9 记分卡）、审计加 7 条（不加豁免）；Linux 全量 2120 条只红已知的 16 条指纹。
  - 第 5 步（车道 5：引导）：完成，待 Mac 编（零警告）与 UI 测试。每一步是笔记本的一页（`OnboardingPage`：页眉的返回、页名、「page N」与只画走过的刻痕，
    A8 不带总数；页脚每页同一个位置；翻页从右滑进、减弱动态效果时不动），纯函数 `OnboardingPageNumber` 与 `OnboardingModel.pageNumber`（探测包编、跑过）；
    价值说明沿用 `TourPage` 的陡坡、下雨、读书，铅笔旁注跟着示例，坡度说 resistance（A9）、天空说「next few hours」、第三页「Start focus, then take a walk」（A1）；
    夜间数据四种状态（WHOOP 凭据字段与页脚的「Connect WHOOP」、已连「connected」不带时刻、一键登录的墨色「Sign in with WHOOP」不放标志、Apple Watch 路），
    Apple 健康、About you（第 4 步的档案行与选地区弹层）、重复的步数、通知（每周小结的时刻按常量印）、试用（共用 `TrialTerms`，按钮在条款下面的正文里，
    放行即翻到收尾）、收尾（路的时间线、身体年龄早期估计的说法、免责的页边注）；中文的铅笔注用系统字。换上第 4 步的共用件后删掉引导的旧件与
    `App/Chrome/PointLabel`、`ActionButtonLabel`，死键同删。`OnboardingCatalogTests` 加 A8 / A9 / A1 / A4、A10 三条；巡览加 6 站（价值说明第 2、3 页、
    Apple Watch 路、已连 WHOOP、一键登录、选地区），审计加 4 条（夜间数据、About you、试用、收尾；不加豁免）；App 侧用替身模块在 Linux 上做了类型检查（DEBUG 与非 DEBUG、warnings-as-errors）；
    Linux 全量 2123 条只红已知的 16 条指纹。
    静态审查（第一轮 13 条、确认 12 条，车道在用量上限时中断，2026-10-15 接手修完）：通知页的周报常量是 `AppCoreConstants.Weekly`（原写法 Mac 上编不过；
    替身模块把它放错了层，一并改正）；设置的「Alert layers · N of 3 on」从子页退回时 `load()` 重读 readiness；VO2 / 睡眠 RHR 输入框以标题为读屏名字；
    夜间来源、解锁、走动节奏与引导「counted」几种自画行在辅助功能字号下上下叠；示例格读「Example」不带「已选」；巡览按每页小格的新标识
    `onboarding.tourPage.<页>` 认价值说明第 2、3 页、已连 WHOOP 等 Continue；睡眠 RHR 参照值挪进 `Sources/AppPresentation/Settings/`（带测试）；
    付费墙删掉到不了的「Not now」分支；引导往回翻改成当前一页向右滑走、露出底下的上一页（样稿 `turn(to, -1)`）；坡度四档的名字与动词并成一处
    （首页的 `detail.slope.tier.*`，见并入这一步的提交）。
  - 第 6b 步（收尾，车道 6b）：完成，待 Mac 编（零警告）与 UI 测试。`App/Chrome/` 只剩 `AccessibilityID.swift`（删 `ChromeColors`、`ChromeMetrics`、
    `FootnoteText`、`SectionCaption`，根视图的启动中 / 启动失败两页换成笔记本的纸与字样）；删没有调用者的 `RatingFaces`、`SceneSymbols.selfRating`（E9）、
    `AgeLineSpeech` 与 `AgeLine(displayed:)`；纸上的方格与双页边线并成 `Shared/Notebook/NotebookPaperShapes.swift`（app 与 Live Activity 共用）；
    Live Activity 那一句的中文与 app 会话条目同字（`WidgetCopyTests` 对着目录钉住）；英文句首大写定成守门（还剩的 41 个值改掉，单位显式清单、
    占位符开头与 iPhone 例外，`UIStringCatalogTests` 与 `tools/strings.py` 同规则）；巡览加结束弹层的深色、审计加结束弹层与删除确认的深色；
    文档按 map-doc-revisions 同步（规格第 1、3、6.4、10.2、10.5、10.6、10.7、11.8、14 节，D-UI-9 的计时与打卡一句、D-UI-10 第 7、18 条的落地，
    阶段 6 计划 R-P6-4 / 5 / 9 / 11 / 22 / 24 标作废或修订，元素总表、实机清单第 46、47、49、54 项与新的第 55 项、上架文案、架构、README、交接说明）。
    Linux 全量只红已知的指纹一类；`strings.py check`、`notebook-icons --check` 过。
  - 第 7 步交叉审查（包的一组）：今天的路详情页的在床时段改按那晚入睡时的时区偏移（原按此刻的，夏令时切换后的早上两端各差一小时；
    `HomeReadoutsModelTests` 加秋、春两例与切换当夜两点后入睡）；补删没有调用者的 `AppPreferences.effectivelyHidesAgeLine`（与 `AgeLineSpeech`
    同因）、`PaywallModel.isShowingFailure`（付费墙与试用步改成行内显示失败后不再绑它）、`HomeLayout.detailPages`（只有测试用）。
  - 第 7 步交叉审查（共用的一组）：`-DVScreen landing` 不再把卡片叠在整个首页上（盖住页眉的设置键与日期，用户看不到这种版面），改成场景屏
    把样例落点放进落点端口、走真路径画在页眉下面——巡览的 `landing` / `landingAcute` 与审计 `testLanding` 不用改（锚点同一个），
    `docs/ui-screenshots/landing_*.png` 下一轮 Mac 重拍；上架清单第 9 步补上 `UITestReadouts`（与 `check-release-harness.sh` 的 `NEEDLES` 一致）。
  - 第 7 步交叉审查（首页的一组）：锁定卡的「Restore purchases」不再弹系统提示框，结果写在按钮下面一句（进行中「Checking purchase status」、
    没找到 / 连不上写原因，与设置购买节、付费墙同一做法；样稿「No toasts」）——`SceneScreenModel` 加 `isRestoring`（进行中再按不再调端口），
    删掉只为提示框绑定的 `isShowingRestoreFailure`；锁定卡的「What's included」改用新入口 `PaywallEntryPoint.lockedIncluded`，付费墙读到报价、
    有试用项时滚到包含哪些功能那一张表（样稿 `data-scroll="inc"`；原与主按钮一样停在顶上）；首页身体年龄的早期估计在眉行写出「Early estimate」
    （原只画一道刻痕，词只给读屏；规格 6.4、D-UI-10 都说标了），读数条目眉行里写出词时按词的基线对齐。巡览 `home-earlyEstimate` 下一轮 Mac 重拍。
  - 第 7 步交叉审查（引导的一组）：翻页途中离开的一页不再跟着模型换内容——价值说明一页造的时候就记下自己是哪一页（`TourPageView.page`，
    原读 `model.tourPage`，Continue / Back 一改，离开的一页在 .46 秒里画成新一页的示例与标题、页眉却还是旧的「Page N」）；试用一页给试用还是
    解锁改由 `OnboardingModel.offersTrial` 判（不看当前一步；原经 `primaryAction`，Not now 或返回翻走时离开的一页换成「Unlock Longroad」），
    `OnboardingModelTests` 加一条钉住 Not now 之后照旧。第二轮补上购买 / 恢复成交后的那一换：`PaywallModel` 在购买或恢复开始时留住那一刻的
    报价（`offer` 在进行中、等转换、等批准与放行之后给它；取消、失败、恢复没找到回到现算），原先试用成交、权益转为试用中，报价里的试用项一消失，
    试用一页在 .46 秒的离场里画成「Longroad Unlock / Unlock Longroad」（交易先于购买返回时，进行中还画成解锁的价格与按钮），付费墙收起前的导语
    同样会换；`OnboardingModel` 另记下开始那一刻的 `offersTrial`（没读到报价、按权益猜的那一种：试用用过时恢复成已解锁会猜成试用），
    付费墙回到可买、读商品或读不到时放开。`PaywallModelTests` 加一条、`OnboardingModelTests` 加两条（交易先到的试用、恢复、取消之后照旧现算）。
  - 第 7 步交叉审查（组件的一组）：走动段标签下那一句的中文改成「站起来走一走」（原与标签同为「起身走走」，锁屏 Live Activity、灵动岛与
    app 首页会话条目上下两行同字）——`WidgetCopy.walkSay` 与目录 `focus.walk.title` 一起改（`WidgetCopyTests` 逐字钉住两边相同），
    元素总表同步；标签「起身走走」（`SessionProgress.title`、`WidgetCopy.walkBreak`、通知标题）不动。英文本来就不同，不变。
  - 第 7 步交叉审查（UI 测试的一组）：无障碍审计不再整条豁免屏幕底部 120 pt（Field Notebook 把首页的 Start focus 与「How do you feel?」、
    引导各页的按钮与链接、删除确认的两个按钮都放进了这一条里的不透明页脚，`testHomeDark`、`testOnboardingNightData`、`testDeleteAllSheetDark`
    原本审不到它们），伸进这一条的元素不论类型按截图实测像素复核（≥ 4.5:1 留附件、不够就失败带实测值），没有加新豁免；巡览全矩阵里定了深浅的站
    （`checkInDark`）不再与跟组合走的 `checkIn` 重拍六张，缺省巡览照旧；`home-bodyAgeShown` / `home-earlyEstimate` 点完要等「Tap to show」消失
    （新字段 `Stop.vanishes`，锚点在点之前就在，原先点没生效也会存成「显出」）；`AppLaunch.maxSwipes`、`Stop.tapRoot` 的注释去掉过时的「表单懒加载」。
  - 第 7 步交叉审查（包的一组，日历）：手机设成和历、佛历时首页读数不再落到别的年份——`HomeReadoutsModel` 只取注入日历的时区，「今天」与
    实际年龄按公历算（原拿设备日历取年月日：今天落在 8 年 / 2569 年，读不到报告、四条读数停在「还没有」，实际年龄差出几百岁；2028-02-29 还会撞
    `LocalDay` 的非法日期断言）；`WeekIndexDate.mondayStart` 与 app 的 `LocalDay.startDate(in:)` 同样按公历建、只取时区（原身体年龄的
    「updated」、详情页图的横轴与「since」落到别的世纪、别的星期几），显示照旧按本人的日历。`HomeReadoutsModelTests`、`SmallReadoutsTests`
    各加一条（和历、佛历）。后端一半随后补上（共用的一组）：`AppEnvironment.production` 与 DEBUG 的 `uiTest` 把设备日历换成公历版本
    （`Ingestion.CivilCalendar`：只取时区、地区与周规则，本来是公历时原样返回）再交给档案年龄、周序号、周任务、HealthKit 锚点与各日闸——原拿
    设备日历，和历下档案年龄为负、建不出档案（`needsProfile` 一直成立），佛历下差出几百岁，周序号成 -104941 / 28684；通知调度器仍拿设备日历
    （`UNCalendarNotificationTrigger` 按它读年月日）。公历用户逐位不变、不升版本；和历、佛历用户的日闸日键重置一次（未发布，不做迁移）。
    注意：跑过旧构建的佛历测试机上存的周序号（约 28684）大于新的（约 353）——`weeklyJobs.lastWeek.*` 让五个周任务（实验周分析、预报校准、
    行为关联、周报、感觉一致率）永不到期（`WeeklyJobRunner.isDue`；进行中实验的 `lastAnalyzedWeek` 同理），`_ageWeekly` 的 `weekIndex` 与
    `DisplayLagState` / `BodyShapeState` 的上次周序号让身体年龄周更停住，都不会自己恢复；拿佛历机验这次修复前要删 app 重装（或清掉这些键与
    年龄周更状态）。和历机旧序号为负（-104941）、旧构建也建不出档案，不受影响。
    `CivilCalendarTests` 四条。再补设置一半（包的一组）：「WHOOP Device Changes」的 `ProfileSettingsModel` 也换成
    `CivilCalendar.gregorian`——`HardwareChangeDay` 只存年月日、不带纪元，和历下平成年间的日子当成令和（2019-04-15 → 31 年被当成晚于今天而
    拒绝，1996-08-01 → 8 年存成 2026-08-01）；`HardwareChangeListTests` 加一条（和历）。`CivilCalendarTests` 的设备日历改用非 ja_JP 缺省的
    周规则（周一起、首周 4 天），原先抄周规则的两行删了也照样过。
  - 第 7 步交叉审查（共用的一组，收口脚本）：截图巡览已到 55 站，缺省巡览 2 × 55 + 3 张英文深色 = 113 张，超过收口脚本原来按张数定的 60 张上限，
    下一轮只会带回 `audit_*` / `failure_*`、Field Notebook 的巡览截图一张也带不回（第 7 步要逐屏对样稿）——`tools/mac-close-out.sh` 改成只有
    全矩阵巡览（`TEST_RUNNER_DV_SCREENSHOT_TOUR_FULL=1`）且多于 60 张时才只带审计证据与失败附件，缺省巡览全带；`ScreenshotTour` 的类型注释
    改掉过时的「只有浅色、几分钟」。
  - 第 7 步交叉审查（设置的一组）：设置购买节恢复没找到 / 连不上的那一句不再在状态变了之后还挂着——本节的 `PaywallModel` 不买（买在付费墙
    自己的模型里），它的 `failure` 只在下一次恢复时清，原先恢复没找到、再从「Unlock」买下后，「Unlocked ✓ one-time purchase」下面还写着
    「No purchases found」（开了试用同样）；改成记下恢复结束时的 `PurchaseStatus`，状态还是它时才写结果（灰盒的提示框关掉就清，
    这是 Notebook 版新出的）。
  - 第 7 步交叉审查（包的一组，锁定卡）：首页锁定卡恢复没找到 / 连不上的那一句不再挂到下一次锁定——`SceneScreenModel.restoreFailure` 原只在
    下一次恢复开头清，恢复没找到、再从付费墙买下（或开了试用），日后退款或试用到期再锁上时，新的锁定卡没按过恢复也写着上一次的结果；
    改成 `load()` 读到不再锁定（与恢复同一判据 `LockPresentation.reason`）就清（权益每变一次视图都调 `load()`，另有每分钟一次）。
    `SceneScreenModelTests` 加一条（仍锁定照留、解锁清掉、退款后的锁定卡没有旧结果）。
  - 第 7 步交叉审查（包的一组，坡度详情页）：夜班（正午之后才睡，醒来日 = 夜锚点日 = 今天）的人坡度详情页「Sleeping heart rate · Last night」
    不再空着——序列原只要 `today−28…today−1`，`todayReport` 给的那份锚点日是今天，落在窗外；睡眠心率改按 `TodayReport.lookup`（前天到今天，
    `pick` 挑得出的锚点日都在里面），28 夜 HRV 的图止于「Last night」那一夜（新纯函数 `TodayReport.lastNightAnchor`：今天醒来的那份锚点日是
    今天时为今天，否则昨天），仍是 28 格，带与 SDNN 的退路也读得到那一夜；平常人的窗不变。`TodayReportTests` 加一条（探测包编、跑过，63 条全过），
    `HomeReadoutsModelTests` 原条加睡眠心率的窗、另加一条夜班。
  - 第 7 步交叉审查（首页的一组，打卡与详情页）：打卡弹层 Save 旁的时段小字不再按系统此刻的时区算——记下用的是组合根日历的时区（启动时的
    快照，`FeelCheckInService.record`），进程活着时换了时区（东京启动、檀香山 13:00 再打开）小字说「Afternoon」、记成东京 08:00 的「Morning」；
    `CheckInPort` 加 `timeZone`（组合根给 `calendar.timeZone`，`latestCheckInToday` 也用它），`CheckInModel.timeZone` 转给弹层，
    `CheckInModelTests` 加一条。首页详情页的序列不再只在打开时读一次：页开着时「Last night」那份报告落下（手表这时同步、结算写下报告）或换了
    （PENDING 换成正式结算），坡度的「Sleeping heart rate · Last night」原一直「Not in yet」、28 夜的图与夜班的窗停在打开时，天气与今天的路的
    在床时段同样；`HomeDetailSheet` 的 `.task` 改按页加那份报告（周期与 `generatedAt`）为键重读，`HomeReadoutsModel` 里「页开着时才落下的那份也是」
    一句改写。
  - 第 7 步（整个替换的交叉审查与验证）：完成，待 Mac。按领域九个审查员（首页、Notebook 与根、设置、引导、组件、包、UI 测试、整合、计划）
    对 `1177ab1..HEAD` 审，每条三个怀疑者核实、两票成立才修，修完再审：第一轮 18 条确认 15、第二轮 6 / 6、第三轮 4 / 4，再对第三轮的修复
    （日历、锁定卡、夜班的睡眠心率）聚焦审一轮 6 / 6，下一轮没有新的。各组修的内容见上面「第 7 步交叉审查」各条。Linux 全量（`573550a`）
    2,128 条只红已知的 16 条指纹，源码守门 214 条、`strings.py check`、`notebook-icons --check` 都过；App / Widget / UI 测试只做了静态审查与
    替身类型检查，没有真编译过。
  - **待 owner 定**（实施中记下、没有照样稿做的几处；回来逐条定）：
    1. 通知落点卡片没有样稿的量值行（周报「98 bpm」+ 四个周日的小图、负荷提醒「61 bpm」+ 七晚；第 3 步记的缺口，做法见第 7 节）。
    2. 隐私政策仍写 Title Case 的「Delete All Data」「How I Feel」：必须与网页版逐字相同（`PrivacyPolicyContentTests`），要改由 owner 两边一起改。
    3. 方法页 § 10「身体年龄怎么算」按段落写，没有照样稿画系数表。
    4. 设置的解锁一行不写价格（设置不读 App Store 商品；价格只在付费墙与引导的试用一步）。
    5. 付费墙用四行的试用条款账本（`TrialTerms`：试用时长、到期停什么、之后的价格、不需要付款信息），不是样稿付费墙的两条事实。
    6. 英文句首大写的守门（第 6b 步）让引导的页码、小注也大写：样稿是手写味的「page 3」「connected」，现在是「Page 3」「Connected」；要小写就给
       这几个键开守门例外。
    7. 坡度四档的中文动词两处原先不同（首页「稳着来」「悠着点」、引导「稳着走」「留点力」），统一成首页的说法，走动节奏表的档名也随之带上动词。

## 2. 阶段 7 与车道 I：任务结果

结论、裁定与数字在[阶段 7 计划](plans/2026-09-25-phase7-algorithms-and-data.md)与[车道 I 计划](plans/2026-09-26-phase7-lane-i-apple-only.md)的各任务节；
回放节在 [replay-results.md](replay-results.md)。

| 任务 | 结果 | 合入 | 回放节 |
|---|---|---|---|
| T1–T3 地基 | 回放实验室 A / B、Insights 包契约（R-P7-2） | `b4f744b` | 16 |
| T4 HealthKit 新读项 | 步行心率、心率恢复、轮椅、锻炼元数据、白天零步心率；只落库 | `ba91508` | — |
| T5 跨源 RHR | 个人偏移（R-P7-G10…G14）；预注册「+6 bpm 阶跃 21 天内 ≥ 80%」结构上达不到，停在收口闸（G13） | `ad0f963` | 17 |
| T6–T7 SRI、身体年龄 | 睡眠日栅格、剂量曲线；非步数活动与轮椅 | `9242bc8` | 18 |
| T8–T9 实验 | 提示与 MCAR 分析集、有效性门、四态、臂依赖停止（Experiment 1.2.0） | `3252a45` | — |
| T10–T11 急性刻度（A3） | 采纳 4-01（ModelEngine 2.15.0）；男性回到预算内，提醒精度 32.7% → 37.9% | `2bf5bc0` | 20 |
| T12 月经周期（A4） | 两次预注册都没有可行格 → 不采纳，生产留 `.legacy`（R-P7-M12、M13）；部件在 main | `881a32f`、`f81b28b` | 21、21.Q |
| T13 白天零步心率 | X2 调参不过 → 不采纳；白天辅助 z 只输出 | `f81b28b` | 33 |
| T14 协变量边缘化 | ModelEngine 2.12.0 | `f268d9f` | 19 |
| T15 标签 | 采纳 T15₀（打 CLOCK_SHIFT、FEELING_UNWELL，ModelEngine 2.17.0）；ALTITUDE 不采纳 | `11e455b` | 31 |
| T16 坡度档滞回 | m = 0.1、n = 1（ModelEngine 2.13.0） | `9dea04c` | 22 |
| T17 长期层推断 | HAC / GLS 约束全不过 → 保留 C0 | `f81b28b` | 32 |
| T18 心肺通道 | 步行心率、心率恢复进长期层与周报（ModelEngine 2.18.0） | `11e455b` | 34 |
| T19★ T22 T23 数据产品 | `DailyReport` 单一真相、感觉打卡与一致率、图表序列与样式契约 | `3825b19` | — |
| T20 准备度解释 | 按偏离排的至多三个因素（R-P7-E40…E44） | `881a32f` | — |
| T21 有点不对劲 | 第二次口径采纳 θ 2.75 · 任意通道 · 门不算（Insights 1.1.0，R-P7-E46）；possible 只让画面变阴 | `f81b28b` | 30、30b |
| T24–T25 周报 v2、导出、行为关联 | 行为关联 q ≤ 0.05（R-P7-E34） | `881a32f` | 28 |
| T26 精神预报 | 两过程预报与命中率记分卡（SceneEngine 3.5.0，R-P7-F1…F6） | `881a32f` | — |
| T27 动作引擎 1.2.0 | A 采纳对照 28 天基线、C 改提前上床、W 新来源 | `11e455b` | — |
| T28 收口 | 终版回放两组种子硬预算全过（R-P7-H12）；十二周端到端 6 条；规格附录 A 与实机清单同步 | `dff2112`、`dc39d56` | 37 |
| T29–T32 Apple 夜 | 实验室测量层、Apple 夜组装、HealthKit 夜间读项、夜间来源（R-P7-I10） | `421be57`、`d2971c1`、`6eff311`、`6bb034a`、`1565e9a` | 23 |
| T33a–d Apple 引擎结构 | 2.14.0 按设备的结构（R-P7-I21）；消融诊断：差距在测量层；呼吸率门维持现行；L1 负荷列（2.19.0，R-P7-I24） | `6476169`、`1afb242`、`a1b52b8` | 24–26、36 |
| T34 生殖健康读取 | 只在月经锚定规则下生效：生产 `.legacy` 时不申请、不读（R-P7-I4） | `f81b28b` | — |
| T35 来源中立 | 报告、睡眠需求、图表与 HRV 质量按夜间来源；年龄 `dataNotes` 标来源随 UI 定 | `6476169` 起 | — |
| T36 没有结算也画 | 线稿态 | `6476169` | — |
| T37 Apple 复验 | 两部分都过：两种来源共用 T11 之后的全部采纳值（R-P7-I23） | `2bf5bc0`、`a1b52b8` | 27、35 |
| T38 旧表 SDNN 坡度 | f 0.20 · g 1（ModelEngine 2.16.0） | `f81b28b` | 29 |

## 3. 仍有效的 owner 裁定

计划里的裁定表（R-P7-1…、R-P7-I9…I18 等）照旧有效；下面是只记在这里的。

| # | 问题 | 裁定 |
|---|---|---|
| R-P7-I1 | 支持只戴 Apple Watch 的用户吗 | **支持**（车道 I）。已预注册的任务不改预注册，由车道 I 在 Apple 人群上复验，过不了预算的参数按来源分设 |
| R-P7-I2 | 单持用户夜里不戴表 | 要求戴表睡觉（引导页讲明）；没戴的夜按缺失；白天项照常 |
| R-P7-I3 | 健康 app 性别没填或选「其他」 | 维持现状：不建档案，提示去健康 app 设置 |
| R-P7-I4 | 妊娠、哺乳、激素避孕 | 读 HealthKit 生殖健康三类：只在本机、不落库（只进引擎快照）、不进导出与诊断、只对女性档案请求 |
| R-P7-I5 | 男女差异的误报预算 | 已预注册的不改；按性别的约束只进车道 I 的预注册；其余回放按性别分开报告 |
| R-P7-I6 | 旧款手表缺传感器 | 缺哪个就只关哪个通道 |
| R-P7-I7 | Historical permission to publish merges into `main` | **Superseded on 14 October 2026:** GitHub publication and merges require Roger's explicit authorization for the action. |
| R-P7-I8 | macOS 才能编的包与回放数字怎么验证 | 原为 GitHub Actions macOS；2026-10-02 起 runner 不可用，**改由 owner 的 Mac 跑 `tools/mac-close-out.sh`**（B6） |
| R-P7-I19 | 车道 I 开放问题 Q-I1…Q-I3 | 按推荐缺省：旧表 SDNN 先在实验室验、过预注册才用；一个档案一个夜间来源、不按夜混；对外描述为「Apple Watch 即可，WHOOP 可选」 |
| R-P7-I20 | T33 的按性别约束碰上 WHOOP 口径自己已超预算 | 对 Apple 的那一项约束改为「不高于同性别 WHOOP 值」，其余照硬预算（WHOOP 男性超额已由 T11 解决） |
| R-P7-I21 | T33a 健全性检查 (ii) 差 1 个百分点 | 事后修订、如实记录：加 (ii′)「入滤波的夜 ÷ 戴表的夜 ≥ 85%」，(ii) 或 (ii′) 过即可；预算与留出不动 |
| R-P7-I22 | 产品取向（UI 不要严密的数字，要趋势预测与大体提醒） | ① 推送精度与检出延迟是产品指标，触发推送的选参加精度护栏（不低于现行）；② 只推高把握的，低把握的只让画面变阴；③ 优先预报记分卡、准备度解释、行为归因与周报；④ T38 提前；⑤ 只影响画面的参数放宽预注册（写明依据、留出照跑），触发推送或通知的参数照旧先预注册；⑥ 负荷列、长期层细调排后 |
| R-P7-I23 | T37 第二部分怎么复验 | 车道 I 计划 T37「第二部分」：按性别硬预算、T16 生产 (m, n) 对 Apple、T21 生产设置的 possible 与 likely；两组种子都过则共用 |
| R-P7-I24 | T33b 执行口径 | 车道 I 计划 T33「T33b 执行口径」：活动能量进 `aw-` 行的 strain 槽、Apple 回归块三列、L∅ / L0 / L1 判定 |
| R-P7-I25 | Apple 夜的 HRV 质量 | 当夜 RMSSD 样本 < 3 → reduced；读不到样本数不降；WHOOP 的夜不看（Insights 1.2.0） |
| R-P7-H12 | T28 终版回放怎么判 | 阶段 7 计划 T28「执行口径」：`--final` 四段写第 37 节，硬预算逐条勾，不选参 |
| 2026-10-07 | WHOOP API 条款（B4） | WHOOP 书面许可（选项 A）；书面答复由 owner 存档，审核问到时附上。架构不改。选项记录在 [history/b4-whoop-terms-decision.md](history/b4-whoop-terms-decision.md) |
| 2026-10-07 | UI 设计 | 另开会话与 owner 讨论 UI（只讨论与记录、不写代码），决定记在分支 `claude/ui-design-discussion` 的 `docs/specs/ui-design-decisions.md`（D-UI-1…9）；全屏样稿 `docs/specs/ui-mocks/`，实施交接 `docs/plans/2026-10-09-ui-notebook-handoff.md`。动 UI 前先读 |
| 2026-10-08 | 第三方 SDK | **不接任何第三方统计、崩溃收集、广告或外部 SDK**：隐私标签一直是「不收集数据」。崩溃与耗电只用系统自带的（Organizer、MetricKit 只存本机）。守门 `ThirdPartyDependencyGuardTests` |
| 2026-10-08 | 最低系统 | 留 iOS 26，升 Xcode 27 也不改；iOS 27 的功能按系统版本开关 |
| 2026-10-08 | WHOOP 总开关 | 要一个彻底关掉 WHOOP 的开关以防变卦，排在后面（草案见第 5 节） |
| 2026-10-09 | UI 实施前 12 问 | 见 D-UI-10（A1…A12）与实施计划第 2、3 节（10 个例外、24 条实施缺省，owner 不在时按已有裁定定，回来可逐条改） |
| 2026-10-22 | Public release scope | The first public release is Apple-Watch-only; the WHOOP path is hidden from the public build through a compile-time variant (no runtime or remote switch) and stays available to Roger in an internal build. Release flow: TestFlight internal for daily use, App Review submission with manual release, art as a later reviewed build. Plan: [2026-10-22-public-release-apple-watch-only.md](plans/2026-10-22-public-release-apple-watch-only.md). Supersedes the 2026-10-08 "WHOOP 总开关" draft |
| 2026-10-23 | Release and adoption answers | Release-scope plan section 7 answered (public build without WHOOP; TestFlight internal + held App Store submission in parallel; 1.0.0; 9+; existing account; United States and EU; "14-day Trial"; review notes without a video; privacy policy on GitHub Pages). LP1 (nap-aware forecast) and LP2 (energy-only learning labels) are adopted: `claude/lanes-integration` is merged into the work branch once the UI tests are green. UI changes approved in principle (Home leads with the one-line verdict, onboarding cut to 5–6 pages, labels one size larger); screenshots go to Roger before they are final (D-UI-12; built on `claude/ui-refresh`, see "UI refresh" above) |
| 2026-10-23 | Public privacy policy | The public text drops the WHOOP sections (in-app `PrivacyPolicyContent` and `docs/privacy-policy.md`, word for word; new test `publicTextNamesNoWHOOP`). The hosted page is `docs/privacy-site/index.html`, generated from the doc; it is hosted at https://roger1of1.github.io/longroad-privacy/ (public repository `Roger1of1/longroad-privacy`, GitHub Pages; Roger created the repository), and `AppCoreConstants.Links.privacyPolicy` holds that URL. Update the page whenever the policy changes |

## 4. 阻断与风险

| # | 项 | 状态 |
|---|---|---|
| B1 | Mac 上中断的车道未推送 | 已解除（2026-09-26 推送、全部接续合入） |
| B2 | 云端没有 Swift 工具链 | 有替代：`tools/linux-check/`（mirror.gcr.io 的官方镜像层）。Linux 上能编、跑的范围见 [architecture.md](architecture.md) 第 7 节；最近一次全量 2,108 条，只红已知的约 16 条按位指纹 |
| B3 | 回放数字的平台差异 | 已定：Linux 与 macOS 的数学库末位可能不同，写进 `replay-results.md` 的数字与合入验证一律在 macOS 上跑；Linux 只做预览 |
| B4 | WHOOP API 条款（缓存期限） | 已解除（2026-10-07，书面许可） |
| B5 | WHOOP 应用审批（10 人上限） | 已解除（2026-10-08） |
| B6 | GitHub Actions 的 macOS runner 起不来 | 2026-10-02 起（run #53、#54 都没分到 runner，多半是花费上限）。**现行流程是 owner 的 Mac**（第 6 节）。owner 有空可在 GitHub Settings → Billing and plans 看 Actions 用量；恢复后 `macos-verify.yml` 照旧可用 |

## 5. Next steps (rewritten 29 October 2026; the earlier list is in git history)

1. **Now:** `main` at `fefef69` (merged with Roger's approval on 31 October 2026, from his Mac). Next: the device checks listed in the
   wave notes (the walk's 30 fps and battery, the stretch, a time-zone change, a second Watch, the update latency), then LP4 Step C
   (spirit from the body on screen) when Roger has seen it on a device.
2. **TestFlight:** Roger archives the **Longroad Beta** scheme from `main` and uploads it as "TestFlight Internal Only" (release
   doc section 8, item 14). The App Store submission stays on the **Longroad** scheme.
3. **Release by hand** ([release/app-store-submission.md](release/app-store-submission.md) section 8): App Store Connect, the device
   checklist items 43–55 (item 52 must pass before release), store screenshots.
4. **Waiting for Roger:**
   - The takeover audit's open decisions (top of this file, "Takeover audit and fixes").
   - `claude/animation-main` (one clip player, `main` merged into the animation work, 31 October 2026): its Mac round, then the
     merge into `main`; and two choices that do not change Release today: the focus-end stretch on the library's version 2
     `stretch`, and drawing its closed eyes and blinks (`RigPoseSource.stretchAttachments`). See the top entry.
   - (Answered 30 October 2026, the recommendations stand: the parts brief's three questions, ready to forward; the first action,
     a stretch when a focus session ends. See [figure-animation.md](handoffs/figure-animation.md).)
   - LP4 (decisions LP4-D1–D16) and LP6 (LP6-Q1–Q12): [research handoff](plans/2026-10-14-state-energy-research-handoff.md).
   - Release-scope plan section 7, items 5–11 (App Store research: the review flow, the appointment, the account type).
   - Whether Settings should also hint at an "unusual" cross-source offset (today only at `shifted`).
   - WHOOP one-tap sign-in: waits for WHOOP's answer on a PKCE public client or a sign-in relay (R-P6-7).
   - The shape of the age `dataNotes` source label in the report.
   - Remote branch cleanup (Roger, 29 October 2026: "过时的可以都清理掉"). This session's GitHub access is limited to its own branch,
     so Roger runs it on the Mac. It archives the three branches with commits of their own as tags (`archive/character-parts-lab`
     `b073737`, `archive/gifted-ride-wodtmy` `d1d4f58`, `archive/codex-widget-animation-handoff` `63fc408`), then deletes every
     branch except `main` and the current work branch; all the others are contained in the work branch. **Keep `claude/animation`
     and `claude/animation-main`** (Roger, 31 October 2026: the animation's entry point for other agents; an earlier run of this
     command deleted `claude/animation` and it was pushed back), so `claude/animation` is no longer in the list below; the animation
     rounds' lane branches (`claude/player-v2`, `claude/app-actions`, …) are contained in `claude/animation-main`:

     ```sh
     cd ~/Longroad && git fetch origin && git tag archive/character-parts-lab origin/claude/character-parts-lab && git tag archive/gifted-ride-wodtmy origin/claude/gifted-ride-wodtmy && git tag archive/codex-widget-animation-handoff origin/codex/widget-animation-handoff && git push origin archive/character-parts-lab archive/gifted-ride-wodtmy archive/codex-widget-animation-handoff && git push origin --delete claude/action-editor claude/cards-detail claude/cards-everywhere claude/cards-onboarding claude/cards-settings claude/character-parts-lab claude/figure-render claude/figure-rig claude/free-beta claude/gifted-ride-wodtmy claude/home-clarity claude/lanes-integration claude/lp1-nap-aware-forecast claude/lp2-typed-forecast-labels claude/lp3-issued-forecasts claude/lp4-lp6-design claude/lp5-quality-freshness-audit claude/parts-spec claude/public-build claude/storage-cleanup claude/ui-audit-round2 claude/ui-refresh claude/walk claude/walk-base claude/walk-lab claude/widget-animation-spike claude/yellow-pad claude/yellow-pad-build codex/widget-animation-handoff
     ```
5. **Xcode 27:** [release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md) (a full round after the upgrade; two iOS 27
   code paths get compiled for the first time). From April 2027 uploads need the iOS 27 SDK.
6. **Candidate (needs a new preregistration):** the acute layer's "two-night combined z ≥ 2" (section 26 of the replay results: three
   measures slightly better, detection only 0.9 points higher, inside the tie line, not adopted).

## 6. Mac validation

```sh
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

- `--slow` before a merge into `main` (the full suite, about 15 minutes); drop `--skip-replay` when replay numbers are needed (the
  four final presets, 30–40 minutes). A full round takes about 40–50 minutes.
- The script validates the checked-out branch (or `LONGROAD_BRANCH`), refuses `main`, and after its pull runs the branch's own copy.
  The result goes back to the branch as one commit: the test summary with its exit status, failing tests, compiler errors and
  warnings in the message, screenshots in `docs/ui-screenshots/` (replacing the last round's, unless the round brought none).
- On a link failure the script keeps the linker's words, runs `swift package clean` and builds once more.
- The accessibility audit's rules and exemptions are in the type comment of `UITests/AccessibilityAuditTests.swift`; when a text
  contrast check fails, re-check against the measured pixels of the element's screenshot.
- Roger's Mac: Mac mini (Apple silicon), macOS 15.7, Xcode 26.3 (Swift 6.2.4). If a pull or push fails, check that `Roger1of1` is the
  active `gh` account (`gh auth switch --user Roger1of1`).
- A test device that ran an old build with the Buddhist calendar should have the app deleted and reinstalled (section 1, "calendar":
  an old stored week index stops the weekly jobs and the body-age update).

## 7. 有意的偏差与已知的小缺口（别当成 bug）

- **夜间来源**：`AppleNightlyReader` 直接实现 `WhoopReading` / `WhoopBackfillReading`，结算、回填、引擎服务不分来源（WHOOP 路径逐位不变）；
  夜间来源现算、不落盘（R-P7-I10）。已有 Apple 历史的人再连 WHOOP 不会自动换来源（有意），要在设置里换。
- **Apple 用户的准备度解释**：「昨天的负荷」是活动能量千卡数（无单位、按人的范围比），UI 定稿时标单位。
- **没有结算时**字幕沿用「等今晨数据」句，没有专门的「第一晚」文案（UI 定）。
- **通知落点卡片没有样稿 p7 / p8 的量值行**（周报「98 bpm」+ 四个周日的小图 +「92 on Sep 14」；负荷提醒「61 bpm」+ 七晚 +「usual 50–56」）：
  `NotificationLanding` 不带度量，要从通知 id 推周号 / 周期号（`weekly.<n>` / `acute.<cycleID>`）再读 `InsightsPort.weeklyDigest` / `series` / `report`
  （调研地图 map-ports-coverage 第 6 节、critique P11 的 `LandingMeasure`；周报窗口实为 8 周，不是样稿的 3 周）。实施计划第 4 节没列这个纯函数，
  做不做待 owner 定；要做就放 `Sources/AppPresentation/Readouts/`、带测试，卡片的初始化器不变。
- **详情层（图表与报告详情）还没有视图**，读口 `InsightsPort` 已接好；视图接上时一并补这几处输入（2026-10-09 清理时查到，都不影响场景屏与推送）：
  生产的 `SeriesInputs` 没填 `activityEquivalents`、`userTagged`、`reproductivePauses`、`experimentLocks`、`appleDeviceChanges`（图表少这几类标注）；
  `vo2SampleSD` 恒为常数 1.2、不是个人的 SD；`DataNoteKind.vo2HeatExcluded` 与 `.zeroStepHeartRateUnavailable` 没有产出方；
  SpO₂ 图表的带仍用 Insights 自己的滞后 MAD 规则，不是 T11 引擎的辅助基线。
- **回放 CLI 的坑**：`--preset smoke --output docs/replay-results.md` 会写进冻结的第 22 节、`--preset rf3 --output` 会覆盖冻结的第 15 节、
  `--acute-grid` 把 `--preset holdout` 当 full——写正式数字时只用各节节首写着的命令。
