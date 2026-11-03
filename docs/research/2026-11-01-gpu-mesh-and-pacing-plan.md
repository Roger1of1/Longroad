# The figure as GPU meshes, and frame pacing from a display link: a plan

1 November 2026. Branch `claude/smooth-gpu-plan`, from `claude/player-smooth` at `472cb87f`. Design and measurement only: no
product code changed. One measuring tool was added (`tools/figure-rig/mesh-probe/`, never built into the app). It answers two of
Roger's open questions from the smooth-player round ([research](2026-11-01-smooth-player-research.md),
[render changes](2026-11-01-smooth-render-changes.md), [baseline](2026-11-01-smoothness-baseline.md)):

- **Q2, the remaining tessellation jumps.** Each frame, the bending parts are cut afresh into affine strips. When the cut changes,
  the paint jumps 2–3.5 PSD px at bent joints, and up to 12 px in folds.
- **Q4, 60 fps.** Can we afford 60 fps during fast gestures, or always, given the 30 fps cap Roger set to save battery?

**Status (3 November 2026):** P0 not run yet. P1 done ([mesh-p1](2026-11-02-mesh-p1.md): `FigureMesh`, `FigureMeshFrame`). P2 built
([mesh-p2](2026-11-03-mesh-p2.md)): the Metal renderer and the display link behind the DEBUG switch `-DVFigureRenderer metal`,
Release unchanged, checked on Linux only. P3 is ready to run ([checklist](../plans/2026-11-03-gpu-mesh-p3-checklist.md)). P4 and P5
wait for P3 and Roger.

Units: PSD px. The figure is 1,168 px tall. 1 PSD px = 0.095 pt on Home, 0.28 device px at @3x. "Measured" means measured in this
session (Linux x86-64, a 2.1 GHz Xeon virtual machine, Swift 6.2.4, release build). "Estimated" means worked out from Apple's
documentation and from counts. "Unknown" means it needs a device.

## Summary

- **Recommendation: draw the moving figure as fixed triangle meshes with Metal.** Use one `CAMetalLayer` inside the SwiftUI
  picture, driven by a `CADisplayLink` that asks for 30 fps and poses each frame at the frame's `targetTimestamp`. Each part is
  one mesh whose triangles never change. Only the vertex positions move: the same `FigureSkin.deform` the strips use today, the
  same function the parts lab draws with WebGL (`lab/figure-gl.js`). Widgets, Reduce Motion and every still keep today's
  `Canvas` strips. Apple frameworks only (Metal, QuartzCore, UIKit). No package.
- **Q2, measured: the mesh removes the jumps.** At 240 Hz, which separates re-cuts from motion, today's strips still jump up to
  10.0 px between consecutive steps in the walk and 11.1 px in the sit-down. The graded mesh moves at most 0.11 px a step in both,
  which is smooth motion of a small error, never a re-cut. Away from folds it also stays closer to the continuous bend: within
  2.0 px in the walk, where the strips stray up to 9.9 px at the shoe crease, and within 0.5 px seated, against 6.0 px.
- **CPU, measured on Linux.** Posing the graded mesh (3,593 vertices, 6,308 triangles, 28.7 KB of vertex data a frame) takes
  0.25 ms a frame in the walk. Today's strips take 0.15 ms. With the actions' simulation included, the mesh takes 0.36–0.41 ms and
  the strips 0.30–0.44 ms. That is 4–13 ms of CPU a second at 30 fps either way.
- **Drawing, unknown versus estimated.** Today each frame is about 184 clipped image draws and 12 offscreen layers in SwiftUI's
  `Canvas`. Nobody has measured that cost on a device yet. The Metal path would be one render pass with about 20 draw calls,
  about 6,300 triangles and roughly 80,000 fragments at @3x. That is estimated at well under a millisecond of GPU time, but it is
  not measured.
- **Q4, battery.** Apple's own example: bringing a whole screen down from 60 to 30 fps "could save up to 20%" of the app's battery
  drain (WWDC22). 60 fps everywhere is the expensive choice. Going by Apple's guidance, the cost is mostly the display and the
  system, not our pose maths, which measures at 8–22 ms of CPU a second at 60 fps. 60 fps only while one of the 7 fastest gestures
  plays (each 2.4–4.5 s) costs little on average. A display link can state that preference to the system (`preferredFrameRateRange`);
  `TimelineView` can only change how often it updates itself. 60 fps does not fix the strips' jumps: they keep their size and
  come twice as often. Only the mesh fixes them.
- **First step: measure on a phone with no code change.** Run `-DVFrameLog`, Animation Hitches and Power Profiler on today's
  build. That tells us whether the 30 fps frames are even, and what today's `Canvas` drawing costs.
- **Plan:** P0 measure on a phone, P1 pure mesh in FigureRig, P2 Metal renderer and display link behind a DEBUG switch, P3 pixel
  and power comparison, P4 optional 60 fps for fast gestures, P5 the switch in Release. About 13–16 days of agent work, 3 Mac rounds
  and 2 short sessions with a phone (details below).

## What draws the figure today

- **Pose to strips** (FigureRig, pure, tested on Linux). `FigureSkin` poses the bones and limb curves. `deform(_:_:)` maps a
  rest point through up to three blended bones, then `flex` of the way onto the limb's Hermite curve: the lab's mesh skinning,
  ported. `StripLayout` cuts each bending part into a quadtree of tiles, from 128 px down to 8 px, splitting while a tile's
  least-squares affine strays more than the tolerance from `deform`. The tolerance is 3 px, or 6 px through `FigureStripBudget` for
  heavy poses. A different pose gives a different cut. That is Q2.
- **Strips to pixels** (SceneRendering, macOS/iOS only). `WatercolorFigure` draws a `Canvas`. A multi-strip part becomes a
  transparency layer in which each strip, clipped and aliased, replaces what lies under it (`.copy`). A folding part becomes two
  layers. Walk: 147–219 strips a pose, mean 184, in 12 part layers. Actions: up to 383 strips.
- **Clock.** `SceneAnimationClock` is `TimelineView(.animation(minimumInterval: 1/30, paused:))`. It pauses while the app is not
  active, while a sheet covers Home (`sceneAnimationPaused`) and while the figure is scrolled out of sight (`SceneViewport`). Each
  frame is posed at the schedule's `date`.
- **Stills.** Widgets, Reduce Motion and the onboarding example ask once for a settled pose and draw it in the same `Canvas`.
- **The lab** already draws one fixed mesh per part with WebGL (`examples/character-parts-lab/lab/figure-gl.js`, `buildMesh` and
  `skin` in `lab/rig.js`). Each part is a grid of 22 px cells over its box, at most 28 a side, two triangles a cell. A rigid part
  is one quad. Textures are premultiplied, blended `ONE, ONE_MINUS_SRC_ALPHA`, with linear filtering. The Swift port already
  reproduces those skinned vertices within 0.02 px (`LabGoldenTests.mesh`, `SlotPoseTests.meshes`).

## Measurements

All of these come from the new probe, `tools/figure-rig/mesh-probe/run.sh` (`counts`, `time`, `accuracy`), except the first row,
which is the app probe. The probe compiles the repository's FigureRig files, linked one by one, together with
`MeshProbe.swift` into a scratch package outside the repository, so it can read FigureRig's internal types.

### M1. Mesh sizes (measured)

| Mesh | Vertices (walk / actions, hair bending) | Triangles | Vertex data a frame (float2) |
|---|---|---|---|
| Today's strips, for comparison (`app-probe/run.sh measure`, `clips --adaptive`) | 147–219 strips (walk), up to 383 (actions) | — | — |
| The lab's grid, 22 px cells | 1,741 / 1,881 | 2,900 / 3,140 | 13.9 / 15.0 KB |
| 16 px cells | 2,904 / 3,140 | 5,062 / 5,480 | 23.2 / 25.1 KB |
| 11 px cells | 5,360 / 5,862 | 9,710 / 10,632 | 42.9 / 46.9 KB |
| **Graded**: shoes 7 px, thighs, shins and arms 14 px, torso, scarf and hair 22 px | **3,453 / 3,593** | **6,068 / 6,308** | **27.6 / 28.7 KB** |
| A fixed tiling of `Canvas` strips (never re-cut), 32 / 16 / 8 px tiles | 496 / 1,670 / 6,075 strips (walk) | — | — |

The last row rules out the cheap fix inside `Canvas`. Fixed tiles fine enough to follow the knee need 1,670 strips at 16 px, 9
times today's draws. Coarse fixed tiles (32 px, 2.7 times today's draws) stray further than today's strips (measured with M2's
method: 11.2 px at the shoe in the walk against 9.9 px, 20.9 px in the seated fold against 14.2 px).

### M2. Accuracy and jumps (measured)

Each frame, a point on a 4 px grid over every bending part's paint is drawn three ways: by the strip that wins it today (the last
strip whose source holds it), by a fixed tiling, and by the mesh triangle that holds it. Each result is compared with the
continuous bend (`FigureSkin.deform` at the point). Two numbers per sequence and method:

- The **error**, the largest distance from the continuous bend in a frame. "Outside folds" leaves out points where the bend keeps
  less than 0.3 of the area (a fully bent knee, the shoe's crease), where every method differs because the paint folds over
  itself.
- The **jump**, the largest change of that error between consecutive frames. A re-cut keeps its size when the frame rate rises.
  Smooth motion of the error shrinks in proportion, eight times from 30 fps to 240 Hz.

| Sequence | Method | Jump between frames: median / p95 / max | Error outside folds: median / max of the worst point |
|---|---|---|---|
| Home's walk, **240 Hz** | strips (today) | 1.61 / 3.30 / **9.98** | 2.18 / 9.98 (shoe crease) |
| | mesh, 22 px (the lab's) | 0.09 / 0.49 / 0.59 | 1.30 / 10.88 (shoe crease) |
| | **mesh, graded** | 0.03 / 0.09 / **0.11** | 0.41 / **1.99** |
| Home's walk, 30 fps | strips | 2.70 / 5.04 / 9.92 | 2.15 / 9.92 |
| | fixed 16 px tiles (1,670 strips) | 0.67 / 2.08 / 2.67 | 1.23 / 6.40 |
| | mesh, graded | 0.23 / 0.64 / 0.83 | 0.38 / 1.98 |
| `sit_idle` sitting down, **240 Hz** | strips (budget: 3 or 6 px) | 0.17 / 5.96 / **11.05** | 1.55 / 3.43 |
| | **mesh, graded** | 0.03 / 0.10 / **0.11** | 0.27 / **0.50** |
| `sit_idle` program 0–6 s, 30 fps | strips | 2.12 / 8.00 / 11.64 | 1.55 / 5.96 |
| | mesh, graded | 0.09 / 0.85 / 2.35 | 0.27 / 0.53 |
| `pick_up`, 30 fps | strips | 1.90 / 11.03 / 12.28 | 1.90 / 6.11 |
| | mesh, graded | 0.11 / 1.03 / 1.44 | 0.27 / 0.56 |
| `idle_breathe`, 30 fps | strips | 0.47 / 1.29 / 2.18 | 1.12 / 1.68 |
| | mesh, graded | 0.07 / 0.10 / 0.10 | 0.25 / 0.35 |

What the table says:

- **The strips' jumps are re-cuts.** At 240 Hz they stay as large as at 30 fps (walk max 9.98 against 9.92). This matches the
  render notes (2–3.5 px at the joints, up to 12 px in folds).
- **The mesh has none.** Its triangles never change and its vertices are a continuous function of the joints, so its frame-to-frame
  change only follows the motion. At 240 Hz it is 0.11 px at most, an eighth of its 30 fps value (0.83 px in the walk). The 30 fps
  maximum of 2.35 px in the sit chain is the error moving fast inside the forming fold, not a jump.
- **Accuracy needs the graded cells.** The lab's 22 px grid is too coarse for the shoe's crease, whose blend zone is about 22 px
  wide: it misses by up to 10.9 px at push-off. Shoes at 7 px and limbs at 14 px bring the walk's worst point to 2.0 px. Inside
  folds the graded mesh differs from the continuous bend by up to 6.6 px seated and 8.8 px in `pick_up`. The strips differ by up to
  14.2 and 17.1 px there. A fold has no single right answer: the lab draws the overlap, and so would the mesh.

### M3. CPU a frame and a second (measured, Linux)

Each figure is the median of 5 runs of the mean over the sequence. Run to run it varies by about ±15 %.

| Sequence | Rate | Today's strips: ms a frame (ms a second) | Mesh, graded: ms a frame (ms a second) |
|---|---|---|---|
| Home's walk (simulation 0.01 ms a frame) | 30 fps | 0.149 (4.5) | 0.254 (7.6) |
| | 60 fps | 0.136 (8.2) | 0.248 (14.9) |
| `sit_idle` program, the action player's simulation included | 30 fps | 0.436 (13.1) | 0.411 (12.3) |
| | 60 fps | 0.338 (20.3) | 0.358 (21.5) |
| The director's 60 s tour, simulation included | 30 fps | 0.299 (9.0) | 0.364 (10.9) |
| | 60 fps | 0.239 (14.3) | 0.334 (20.0) |

- Today's numbers from the app probe agree (`app-probe/run.sh measure`: a walk pose takes 0.14–0.18 ms at 3 px across three
  bodies; `clips --adaptive`: a stage frame takes 0.27–0.76 ms on average per clip). Single frames reach 1.3–5.2 ms, and
  15.5 ms once in the director's tour. That is probably where a clip starts, but this was not checked. If the spikes come from
  the stage rather than the strips, the mesh keeps them. They are worth a look before 60 fps: a 60 fps frame has a 16.7 ms budget.
- The lab's 22 px mesh costs 0.14 ms a frame, the same as the strips. The graded mesh costs about 0.1 ms more, all of it in
  `deform` (bone blends and the limb-curve lookup). Bones and curves alone take 0.02 ms. Moving the per-vertex work into a vertex
  shader would bring the CPU to about that, but it is not needed at these numbers.
- The action player's 240 Hz simulation costs the same each second at any frame rate (about 6–8 ms a second in the sit chain).
  Only the pose and the drawing scale with the frame rate.
- **Debug builds are 7–8 times slower** (measured: the same probe at `-Onone`: walk strips 1.08 ms, graded mesh 2.05 ms, the sit
  chain 3.5 ms a frame). The app's Debug configuration builds FigureRig at `-Onone` (`Package.swift`), so judge cost on a Release
  (Profile) build, not from a Debug run of `-DVFrameLog`.
- Phone cores are not this machine. Expect the same order of magnitude, and measure it in P0 and P3.

### M4. GPU and memory (estimated)

- **Fragments.** The 20 part boxes cover about 62,000 device pixels at @3x on Home (their summed PSD area, 774,792 px², times
  0.284²). With overlaps that is about 80,000 fragments, each one texture sample and one blend. The drawable is the figure's canvas
  (`WatercolorArt.figureCanvas`, 1.6 × 1.55 figure heights): about 530 × 514 px, 272,000 px, cleared each frame. For any iPhone GPU
  this is a tiny load, well under a millisecond a frame. To be measured with Metal System Trace in P3.
- **Encoding.** One render pass, one pipeline, about 20 draw calls (one per part; a texture switch each), vertex data written into
  shared memory. Estimated at tens of microseconds of CPU.
- **Memory.** Three drawables of 272,000 px × 4 B, about 3.3 MB. The part textures take about 0.44 MB decoded, 0.6 MB with
  mipmaps. Three vertex buffers of 29 KB. The index buffer is fixed, 6,308 × 3 UInt16, 38 KB.
- **What it replaces.** Today's `Canvas` frame: about 184 clipped `draw(_:in:)` calls under affine maps and about 12 transparency
  layers (`drawLayer`), each an offscreen pass, inside SwiftUI's renderer. Apple does not document whether the CPU or the GPU
  rasterizes a `Canvas`. Its cost is the main unknown P0 measures (the figure-animation handoff's backlog item 1 already asks
  for it).

### M5. Frame pacing (not measured yet)

The baseline's model says that a minimum interval of exactly 1/30 s, tested against jittered vsync timestamps, can turn into a
2:3 cadence: about 23 fps at 60 Hz, with frames alternately 33 and 50 ms apart. It also says that if the pose time is the
schedule's date rather than when the frame shows, a late frame is drawn a vsync off. Neither has been measured on a device.
`-DVFrameLog` exists for that (P0).

## Options

For each option: how a per-vertex deformation is expressed each frame, the watercolor edges (premultiplied alpha), draw order and
folds, seams, cost, SwiftUI integration with the pause rules, what can be tested on Linux, and widget stills.

| | A. SwiftUI `Canvas`, adaptive strips (today) | A2. `Canvas`, fixed tiles | B. SpriteKit: `SKSpriteNode` + `SKWarpGeometryGrid` in `SpriteView` | **C. Metal: `CAMetalLayer` + display link** | D. SwiftUI `.distortionEffect` / `.layerEffect` (iOS 17+) | E. Core Animation layers |
|---|---|---|---|---|---|---|
| Deformation per frame | Affine per strip; the cut changes with the pose | Affine per fixed tile | A grid of normalized destination positions per sprite (`init(columns:rows:sourcePositions:destinationPositions:)`, row-major `SIMD2<Float>`), set as `warpGeometry` in `update(_:)` | Our vertex positions (float2) in a buffer; fixed index buffer | A per-pixel *inverse* map (destination → source) in a `[[stitchable]]` shader | One layer per strip with `contentsRect` and an affine transform; no public mesh warp (`CAMeshTransform` is private API) |
| Watercolor edges | `Image` with `.interpolation(.high)`, normal blend | Same | SpriteKit's own texture handling; `usesMipmaps` only for power-of-two textures (our parts are not, e.g. 104 × 131) | Ours: decode to premultiplied RGBA8, mipmaps by blit, trilinear sampler, `one, oneMinusSourceAlpha` (as `figure-gl.js`) | `Layer.sample()` is linearly filtered, premultiplied; no mip levels documented | `contents` images, normal blend |
| Draw order, folds | Part order from the pose; a folding part split into 2 `.copy` layers so it has no hole | Same | `zPosition` per part; folds overlap (no hole) | Draw calls in the pose's order; folds overlap like the lab (no hole, no split layers) | One view per part (20 offscreen layers); **a fold cannot be expressed** (a pixel has two sources) | Layer order; same re-cut problem |
| Seams inside a part | Overlapping strips, aliased clips; `check_figure_seams.py` guards doubled outlines and holes | Same | None (one grid) | None: shared vertices, and rasterization rules make shared edges watertight | None, but holes at folds | Overlaps, as in A |
| Seams between parts | As painted (the PSD's overlaps) | Same | Same | Same | Same | Same |
| Re-cut jumps (Q2) | **Yes**: up to 10–12 px (M2) | No, but 1,670 strips at 16 px (M1) | No | **No** (M2) | No | Yes |
| CPU a frame | 0.15–0.44 ms pose (measured) + `Canvas` draw (unknown) | Pose plus 9 times the draws | Pose (about M3's mesh) + 13 `SKWarpGeometryGrid` objects + SpriteKit's scene update and its subdivision of the grid (undocumented, unknown) | 0.25–0.41 ms pose (measured) + encoding (est. < 0.05 ms) | Shader arguments; per pixel, an iterative inverse of the skinning (heavy) | About 200 layer updates a frame |
| GPU a frame | Unknown (184 clipped draws, about 12 offscreen layers) | Higher | Small (est.) | About 6,300 triangles, 80,000 fragments (est. well under 1 ms) | 20 offscreen passes over the reach of each part (an arm overhead moves about 57 pt) | Composite of about 200 layers |
| SwiftUI and pause rules | Native; `TimelineView(paused:)` | Native | `SpriteView(scene:isPaused:preferredFramesPerSecond:options:)`; a frame rate as an `Int`, no range; the scene's `update(_:)` time is not documented as the presentation time | `UIViewRepresentable` hosting the layer; the display link's `isPaused` from the same three conditions; `preferredFrameRateRange`, `targetTimestamp` | Native modifiers; UIKit-backed views cannot be inside | `UIViewRepresentable` |
| Linux testing | Pose and strips: yes; drawing: Python reference (`figure_parts.py`) | Same | Mesh maths: yes; SpriteKit: no | Mesh maths and draw list: yes; Metal encoder: Mac only (offscreen render in SceneRenderingTests on macOS) | Shader: no | Same as A |
| Widget stills | This path | — | Not in widgets (keep A) | Not in widgets (keep A) | Not needed for stills (keep A) | — |
| Verdict | Keep for stills and widgets | Rejected (cost) | Possible, less control | **Recommended** for the moving figure | Rejected (folds, inverse map, 20 passes) | Rejected |

Not considered further: SceneKit, which Apple is soft-deprecating (WWDC25 session 288), and RealityKit, a 3D engine for a 2D
layer. Core Image warp kernels have the inverse-map problem of D.

Why C over B. Both remove the re-cuts. Metal gives us the presentation time (`targetTimestamp`, and `MTLDrawable.presentedTime` to
measure when a frame actually reached the screen), a frame-rate range rather than an integer, mipmaps for any texture size, exactly
the lab's triangles (SpriteKit subdivides the grid in its own, undocumented way, `subdivisionLevels`), and no scene graph or
physics world for 20 quads. B would take somewhat less code. C's extra code is estimated at about 400 lines: a pipeline, one
shader of about 20 lines, texture loading and a representable view.

## Recommendation and design

### What is pure (FigureRig, Linux) and what is Mac-only

| Piece | Where | Linux |
|---|---|---|
| `FigureMesh`: per part, the grid (graded cells), rest points, bindings (`FigureSkin.binding`, `hairBinding`), UVs from the part's bundled image rect, a fixed UInt16 index list (the lab's `(a, b, c), (b, d, c)`); rigid parts and attachments with their own box as quads on the part's bone | FigureRig (new) | Yes |
| `FigureMeshFrame`: one frame's float2 positions in figure space plus a draw list (part, attachment key, hidden, the frame's draw order, which parts fold), built from the same `PlayerFrame` or rig skeleton the strips use today, so walk, stretch, hand-over blends and stage give the same pose | FigureRig (new) | Yes |
| Frame-rate policy: which rate the stage wants at time t (P4) | FigureRig (new, pure) | Yes |
| Host time to the scene clock (`targetTimestamp` + the offset between `CACurrentMediaTime()` and `Date.timeIntervalSinceReferenceDate`, taken at start and at each resume) | SceneRendering, a small pure struct | Yes (probe) |
| `FigureMetalRenderer`: device, pipeline (shader source compiled at first use with `makeLibrary(source:options:)`, so plain `swift build` and `swift test` on the Mac need no `.metal` step), textures, encode a `FigureMeshFrame` into a drawable or an offscreen texture | SceneRendering | No (macOS and iOS; offscreen in SceneRenderingTests on the Mac) |
| `FigureMetalView`: `UIViewRepresentable` whose view's layer is a `CAMetalLayer` (`bgra8Unorm`, `isOpaque = false`, `framebufferOnly`), plus the display link, under `#if canImport(UIKit)` (SceneRendering also builds for macOS tests) | SceneRendering | Type-check only, after stubs are added to `tools/linux-check/app-typecheck` |

**Reusing the lab.** The skinning is already shared. `FigureSkin.deform` is the lab's `skin()` ported, and the Swift tests hold
the lab's 22 px meshes within 0.02 px. The lab's `meshes` fingerprint in `tools/test_player.js` is a SHA-256 over Float32
positions. Swift cannot match it bit for bit (the port agrees within 0.0007 px, not bitwise), so Swift keeps tolerance goldens.
The lab's `buildMesh` already takes a per-rule `cell` and `maxCells`, which the rig v2 waist uses. Giving the v1 parts the graded
cells is a one-line change per rule, so the lab and the app would draw the same triangles. It changes the lab's `meshes` golden
(and only it), so it needs Roger's approval (question 2).

### Keeping frames identical in tests

- **Golden vertex positions.** A fixture (`tools/figure-rig/fixtures/mesh-poses.json`) holds the graded mesh's positions for
  about 20 frames: walk phases, the sit chain, the stretch, `wave`. A test compares within 0.01 px. Rounding of 1e-6 px between
  Linux and macOS math libraries passes, unlike the bitwise fingerprints that are known to fail on Linux. Lab parity: export the
  same frames from `figure-gl`'s meshes (`export_lab_poses.js` already exports meshes) and hold within 0.02 px.
- **Structure.** Every interior edge is shared by exactly two triangles. No rest triangle is degenerate. Indices fit UInt16 (3,593 <
  65,536). UVs stay inside the image. The draw list's order equals today's `FigurePose` order for every clip's arrangement.
- **Smoothness.** At 240 Hz over the walk, the sit chain and `pick_up`, no vertex's error against the continuous bend changes by
  more than 0.25 px a step (measured 0.11). Outside folds the error is at most 2.5 px (measured 2.0). The probe's `accuracy` mode
  becomes a test.
- **Determinism.** Positions depend on the pose alone, with no memory of earlier frames, so the existing "a function of time" tests
  carry over. The strip budget is not needed on this path: the vertex count is fixed whatever the pose.
- **Pixels (Mac only).** SceneRenderingTests render the same poses offscreen with Metal and with `ImageRenderer` over
  `WatercolorFigure`, at @3x. They report the share of pixels that differ by more than 8/255, the alpha-weighted silhouette IoU and
  a diff image for `docs/ui-screenshots/`. Expect differences at bent joints of up to the strips' tolerance (0.3 pt), at folds, and
  from filtering (SwiftUI's high-quality interpolation against trilinear mipmaps). The test pins tolerances, not bytes: GPU
  rasterization is not bit-stable across GPUs.

### Rollout

1. **DEBUG switch.** `-DVFigureRenderer metal` (a DEBUG launch argument, as `-DVFrameLog` and `-DVFigureClip` are) sets an
   environment value. `WatercolorFigureLayer` then draws its moving, opaque, coloured figure (Home's walk, the stretch, the
   actions' stage) with `FigureMetalView` instead of `SceneAnimationClock` + `Canvas`. Release, widgets, Reduce Motion, sketches,
   silhouettes, the book and every still stay on `Canvas`.
2. **Compare.** Pixel diffs on the Mac (above). On a phone: a side-by-side video, Animation Hitches, Power Profiler, and the frame
   log with `presentedTime`, Canvas against Metal.
3. **Release.** After Roger's approval and a Mac round, Release uses the Metal path for the moving figure. SceneRendering's version
   goes up (what Release draws changes; no fingerprint covers the figure's pixels). Steady tiles (the render notes' step B) are not
   built: the mesh supersedes them for moving frames, and stills have no previous frame to be steady against.

## Frame pacing: a display link with the cap kept

**Design.**

- **Driver.** One `CADisplayLink` per figure view, added to the main run loop in `.common` mode, so it keeps running while Home's
  scroll view tracks a finger. `preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30)` is Roger's
  cap, now asked of the system. The system picks a factor of the display's rate: 30 on 60 Hz and on 120 Hz panels. In Low Power
  Mode or when hot it may give less, and Apple says to adapt.
- **Time.** Each callback poses the figure at `targetTimestamp` ("when the next frame displays"), mapped onto the scene clock.
  `timestamp` and the time the callback runs are never used (WWDC21 10147: sampling at `timestamp` hitches when the rate changes;
  `targetTimestamp` gives a straight progress line). Missed callbacks are fine: the pose is a function of time, and the next
  `targetTimestamp` carries it on. If `presentedTime` shows a constant extra latency (Metal presents asynchronously), it shifts
  every frame equally and does not change smoothness.
- **Render.** The callback takes `layer.nextDrawable()`, builds the `FigureMeshFrame` (0.25–0.4 ms), encodes one pass and
  presents. `addPresentedHandler` records `presentedTime` for `-DVFrameLog`. These are true on-glass times, which the `Canvas`
  logger cannot see.
- **Pause rules, unchanged.** `isPaused = scenePhase != .active || sceneAnimationPaused || !inViewport`, the same three conditions
  `SceneAnimationClock` uses, passed into the representable on every SwiftUI update. While paused, the layer keeps its last frame
  (a `CAMetalLayer` keeps its contents). On resume the first frame is posed at the current time, exactly as today. The link is
  also paused when the view leaves its window, and invalidated on dismantle. Reduce Motion never creates the view: the context has
  already turned the clock off.
- **Placement.** The layer covers the figure's whole reach (`PlaceholderLayout.figureReach`, which already spans a walking
  segment). The figure's placement along the ground (`Travel.position(at:)`) is computed in the callback from the same time. The
  figure and its travel therefore come from one clock in one draw, and SwiftUI does not move the layer during a walk.
- **60 fps option (P4).** The pure policy says "fast" from 0.2 s before a fast clip's fade-in until 0.5 s after its fade-out.
  "Fast" means a clip whose fastest point steps more than 120 PSD px (11 pt) between 30 fps frames. From the baseline that is
  `cheer` 244, `stretch` 165, `scratch_head` 152, `wave` 142, `wipe_sweat` 141, `shade_eyes` 139 and `yawn` 138. The walk (79) and
  the rest stay at 30. While fast, `preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)`, the pair
  Apple gives games priority for. Poses do not change, only how often they are sampled. No goldens move.
  `CADisableMinimumFrameDurationOnPhone` is not needed: that key is only for rates above 60 Hz.
- **Canvas meanwhile.** Until P2, if P0 shows uneven 30 fps frames, the research's cheap hedges apply to the `TimelineView`. Pose
  at the date rounded to the 1/30 s grid, or use a minimum interval of 1/32 s so that a tick landing a hair early does not wait a
  third vsync. A display link cannot easily drive a `Canvas`: it would have to push its time through SwiftUI state, which adds its
  own update latency.

**What to measure first with `-DVFrameLog` (P0, no code change).** How to run it is in the
[render notes](2026-11-01-smooth-render-changes.md#item-1-frame-pacing-a-debug-logger-4acc2d1d). On a 60 Hz iPhone and, if
there is one, a ProMotion iPhone; Home's walk for 60 s, then `-DVFigureClip sit_idle` for 60 s:

1. The draw-interval histogram and the share within ±2 ms of 33.3 ms. Pass: 99 %. Many 50 ms intervals mean the 2:3 alias.
2. Hitch time, ms a second. Pass: at most 10.
3. The date against the draw: the spread of `date vs draw` and of `date lag`. A spread over 2 ms means the pose time is not the
   presentation time.
4. In Instruments on a **Release (Profile) build** (Debug is 7–8 times slower, M3): Animation Hitches; Time Profiler for the main
   thread's time in the figure's `Canvas` per frame and the render server's; the Core Animation FPS instrument, to see whether a
   ProMotion panel actually drops to 30 Hz under `TimelineView`; Power Profiler's CPU, GPU and display lanes, with Home showing the
   walk for 5 minutes against Home with the figure scrolled away (paused).
5. The same while scrolling Notes partly over the picture (a busy main thread).

That gives the cost of today's drawing (the number M4 lacks) and tells whether pacing needs fixing before the mesh lands.

**Battery, per Apple.**

- "Higher refresh rates can result in significant power consumption"; "take advantage of power-saving opportunities by using
  lower refresh rates whenever possible" (ProMotion guide). WWDC22 10083: "The display's refresh rate is determined by the
  animation with the highest frame rate in your app". In its example, bringing a 60 fps element down to 30 fps let the whole
  screen run at 30 and "could save up to 20% of the battery drain".
- Energy Efficiency Guide: use lower frame rates whenever possible, keep a consistent frame rate during an animation, and avoid
  several frame rates on screen at once. The 60 fps option therefore switches only at clip boundaries, and the whole picture runs
  at one rate.
- On a ProMotion iPhone, a display link that asks for 30 lets Core Animation run the panel at 30 Hz when nothing else moves. With
  `TimelineView` that is unknown (P0, item 4). On a 60 Hz iPhone the panel runs at 60 Hz regardless, and 30 fps saves the app's
  and the render server's work only.
- **How 60 fps interacts with the mesh.** The pose costs scale with the rate: the mesh needs 15–22 ms of CPU a second at 60 fps
  against 8–12 ms at 30 (M3, Linux). The simulation does not scale. The GPU work doubles from an estimated small base. With the
  strips, 60 fps doubles an unknown `Canvas` cost, and the re-cut jumps keep their size and come twice as often. So 60 fps is only
  worth trying on top of the mesh. Gestures alone would add a few seconds of 60 Hz per gesture; with the trigger table off, only
  the 3 s stretch at a focus session's end today. 60 fps everywhere is Apple's "up to 20 %" case and goes against the cap Roger
  set.

## Phased plan

| Phase | What | Pure / Mac / device | Effort | Done when |
|---|---|---|---|---|
| **P0** Measure today | `-DVFrameLog` and Instruments as above, on a phone, Debug and Release (Profile) builds | Device (Roger, about 45 min) | S (a checklist; no code) | Intervals, hitches, the `Canvas` cost a frame and Power Profiler's lanes recorded in `docs/progress.md` |
| **P1** Pure mesh | `FigureMesh`, `FigureMeshFrame` (walk, stretch with hand-over, stage), graded cells, the draw list, goldens and structure tests, the smoothness test from the probe, lab parity export | Linux | M (3–4 days) | FigureRigTests green on Linux; probe numbers as in M2 |
| **P2** Metal path behind `-DVFigureRenderer metal` | Renderer, shader, textures (premultiplied, mipmapped), `FigureMetalView` with the display link and pause rules, frame log with `presentedTime`; stubs for Metal and QuartzCore in `app-typecheck` | Mac only (type-check on Linux) | M–L (5–6 days) + a Mac round | Zero-warning builds; the DEBUG switch shows the moving figure through Metal |
| **P3** Compare | Pixel diffs on the Mac; on a phone, side-by-side video, hitches, Power Profiler (Canvas against Metal, 5 min each), Metal System Trace | Mac + device | S–M (2 days) + a Mac round + Roger about 1 h | Metal at least as good on every number; Roger's look at the video |
| **P4** 60 fps option | The pure policy for the 7 fast clips, `preferredFrameRateRange` switching, `-DVFigure60 fast` or `always` (DEBUG) | Linux + device | S (1–2 days) | Power Profiler at 30 against 60 with gestures; Roger decides |
| **P5** Release | Metal for the moving figure in Release; `Canvas` for stills and widgets; SceneRendering version; handoff, architecture and progress notes | Mac | S (1 day) + a Mac round | Roger's approval of the merge, after the round |

In all: about 13–16 days of agent work, 3 Mac rounds, 2 sessions with a phone. P0 can run now, P1 in parallel with it.

## Risks

1. **SwiftUI and a UIKit-backed layer.** Home's picture sits in `WashFrame`: `.compositingGroup()`, `.mask`, a `.multiply`
   overlay. Apple says UIKit-backed views may not render into SwiftUI's filtered layers (stated for shader effects). Whether the
   mask and the multiply rim apply to a `CAMetalLayer` must be checked on the first day of P2. Fallbacks: draw the edge mask and
   the rim in the same Metal pass (they are static textures), or put the figure's layer above `WashFrame` with its own mask.
   Medium.
2. **Colour match.** `Canvas` blends in non-linear space (`colorMode: .nonLinear` by default). The Metal path must blend encoded
   values (non-sRGB `bgra8Unorm` target, `rgba8Unorm` textures), and the layer's colour space must match. Checked by P3's pixel
   diff. Low.
3. **Presentation out of step with SwiftUI.** A `CAMetalLayer` presents asynchronously from Core Animation transactions
   (`presentsWithTransaction` is false by default). Scrolling moves the layer as a whole, which is fine. A layout change could
   disagree for one frame. If it shows, use `presentsWithTransaction`. Low.
4. **Two clocks.** The `TimelineView` must not also run while the Metal view draws. Anything else on Home animating faster sets
   the panel's rate anyway (WWDC22). Low.
5. **First frame.** Compiling the shader and uploading textures takes some milliseconds once. Do it when the view first appears,
   off the main thread where possible. Low.
6. **Testing gap.** The Metal encoder cannot run on Linux. Keep it thin, keep every decision in the pure draw list, and render
   offscreen in SceneRenderingTests on the Mac. Stub upkeep in `app-typecheck`. Medium effort, low risk.
7. **Folds look like the lab, not like today.** Where a knee folds fully, the mesh shows both sides' paint overlapping, as the lab
   does, instead of today's two-layer split. No hole either way. Roger should see it once (question 5).
8. **Stills and moving frames differ slightly.** A widget's still is cut by strips (within 3 px of the bend); the moving figure by
   the mesh (within 2 px). Switching Reduce Motion on mid-walk shows a sub-point change once. Negligible.
9. **Display link rates are hints.** Low Power Mode, heat and accessibility settings change them. Posing at `targetTimestamp`
   keeps motion right at any rate. The 60 fps option may silently stay at 30.
10. **Measurement in Debug.** Any cost judged from a Debug build is 7–8 times too high (M3). Use Release (Profile) for cost.

## Questions for Roger

1. **Build the GPU mesh?** It removes the small jumps at the knee and waist (up to 1 pt today), costs about the same CPU, and adds
   about three weeks of agent work and three Mac rounds. It is built behind a test switch first; Release changes only after you
   have seen it. Today's drawing stays for widgets and still pictures. We would not build the "steady tiles" fix.
2. **The mesh's fineness.** The lab's grid is coarse at the shoe: at push-off it misses the shoe's crease by up to 1 pt. A finer
   grid at the shoes and limbs brings that under 0.2 pt. May the lab use the same finer grid, so the lab and the app draw exactly the same
   picture? It changes one lab check value, deliberately.
3. **A phone session.** About 45 minutes with a phone and Xcode, to measure today's frame timing and battery before anything
   changes. Which iPhones can you use, a 60 Hz one, a ProMotion (120 Hz) one, or both?
4. **60 fps only for fast gestures?** Only while `cheer`, `stretch`, `scratch_head`, `wave`, `wipe_sweat`, `shade_eyes` or `yawn`
   plays; everything else stays at your 30 fps cap. We would show it next to 30 fps on the phone before you decide. 60 fps for
   everything is not recommended: Apple's own example puts that at up to 20 % more battery drain.
5. **Folded knees.** When a knee or elbow is fully bent, the GPU picture shows both sides of the fold overlapping, as the lab
   does. Is that the look you want? (Today's app splits the fold into two layers; either way there is no hole.)

## Sources

Apple documentation (read in this session through developer.apple.com's documentation data):

- [Optimizing iPhone and iPad apps to support ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays):
  frame pacing is automatic for UIKit, SpriteKit, SwiftUI and CAAnimation. It recommends lower refresh rates whenever possible,
  and gives special priority to 30 and 60 Hz for games. `CADisableMinimumFrameDurationOnPhone` is needed only above 60 Hz. The
  rates it lists are 120, 80, 60, 48, 40, 30, 24, 20, 16, 15, 12 and 10 Hz on iPhone.
- [`CADisplayLink.preferredFrameRateRange`](https://developer.apple.com/documentation/quartzcore/cadisplaylink/preferredframeraterange)
  (factors of the maximum rate; Low Power Mode, thermal and accessibility change it) and
  [`targetTimestamp`](https://developer.apple.com/documentation/quartzcore/cadisplaylink/targettimestamp).
- [`CAMetalDisplayLink`](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink) (iOS 17), its
  [`Update.targetPresentationTimestamp`](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink/update/targetpresentationtimestamp)
  and [`preferredFrameLatency`](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink/preferredframelatency).
  It is an alternative to `CADisplayLink` if the timing window needs control; Apple suggests `CADisplayLink` for less intensive
  apps.
- [`UIUpdateLink`](https://developer.apple.com/documentation/uikit/uiupdatelink) and
  [`UIUpdateInfo.modelTime`](https://developer.apple.com/documentation/uikit/uiupdateinfo/modeltime) (iOS 18): the UIKit-side
  equivalent for views, not needed for a Metal layer.
- [`MTLDrawable.presentedTime`](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime) and
  [`addPresentedHandler(_:)`](https://developer.apple.com/documentation/metal/mtldrawable/addpresentedhandler(_:));
  [`CAMetalLayer.presentsWithTransaction`](https://developer.apple.com/documentation/quartzcore/cametallayer/presentswithtransaction);
  [`MTLDevice.makeLibrary(source:options:)`](https://developer.apple.com/documentation/metal/mtldevice/makelibrary(source:options:));
  [`MTKView.preferredFramesPerSecond`](https://developer.apple.com/documentation/metalkit/mtkview/preferredframespersecond).
- SpriteKit: [`SKWarpGeometryGrid`](https://developer.apple.com/documentation/spritekit/skwarpgeometrygrid),
  [its initializer](https://developer.apple.com/documentation/spritekit/skwarpgeometrygrid/init(columns:rows:sourcepositions:destinationpositions:)),
  [Animate the Warping of a Sprite](https://developer.apple.com/documentation/spritekit/animate-the-warping-of-a-sprite) (set
  `warpGeometry` each update for per-frame warps), [`SKWarpable.subdivisionLevels`](https://developer.apple.com/documentation/spritekit/skwarpable/subdivisionlevels),
  [`SpriteView`](https://developer.apple.com/documentation/spritekit/spriteview) (`preferredFramesPerSecond: Int`, options
  including `allowsTransparency`), [`SKTexture.usesMipmaps`](https://developer.apple.com/documentation/spritekit/sktexture/usesmipmaps)
  (power-of-two only).
- SwiftUI: [`distortionEffect`](https://developer.apple.com/documentation/swiftui/view/distortioneffect(_:maxsampleoffset:isenabled:))
  and [`layerEffect`](https://developer.apple.com/documentation/swiftui/view/layereffect(_:maxsampleoffset:isenabled:)) (iOS 17;
  the shader returns the source position for a destination pixel; UIKit-backed views may not render into the filtered layer);
  [`Canvas`](https://developer.apple.com/documentation/swiftui/canvas) and
  [its initializer](https://developer.apple.com/documentation/swiftui/canvas/init(opaque:colormode:rendersasynchronously:renderer:))
  (`colorMode` `.nonLinear` by default, `rendersAsynchronously`);
  [`drawingGroup`](https://developer.apple.com/documentation/swiftui/view/drawinggroup(opaque:colormode:));
  [`animation(minimumInterval:paused:)`](https://developer.apple.com/documentation/swiftui/timelineschedule/animation(minimuminterval:paused:)).
- [Energy Efficiency Guide for iOS Apps: Avoid Extraneous Graphics and Animations](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/EnergyGuide-iOS/AvoidExtraneousGraphicsAndAnimations.html)
  (archived, 2016): lower frame rates, a consistent rate, one rate on screen, no drawing when not visible.

WWDC sessions (transcripts read in this session):

- [WWDC21 10147, Optimize for variable refresh rate displays](https://developer.apple.com/videos/play/wwdc2021/10147/): use the
  display link's own rate; prepare drawing with `targetTimestamp`; compute the time delta from previous target timestamps.
- [WWDC22 10083, Power down: Improve battery consumption](https://developer.apple.com/videos/play/wwdc2022/10083/): the display's
  refresh rate follows the fastest animation; 60 → 30 fps "could save up to 20% of the battery drain" in the example; audit with
  the Core Animation FPS instrument.
- [WWDC25 226, Profile and optimize power usage in your app](https://developer.apple.com/videos/play/wwdc2025/226/): Power
  Profiler's CPU, GPU, display and networking lanes; comparing two implementations.
- [WWDC25 288, Bring your SceneKit project to RealityKit](https://developer.apple.com/videos/play/wwdc2025/288/): SceneKit
  soft-deprecated across all platforms.

Repository: `Sources/FigureRig/FigureSkin.swift` (`deform`), `StripLayout.swift`, `FigureStripBudget.swift`,
`Sources/SceneRendering/WatercolorFigure.swift`, `WatercolorFigureLayer.swift`, `SceneAnimationClock.swift`, `SceneFrameLog.swift`,
`App/Notebook/WashFrame.swift`, `examples/character-parts-lab/lab/figure-gl.js` and `lab/rig.js` (`buildMesh`, `skin`),
`Tests/FigureRigTests/LabGoldenTests.swift` (`mesh`), `SlotPoseTests.swift`.

## Appendix: reproducing the numbers

```sh
# Swift 6.2 toolchain from tools/linux-check/setup-swift.sh; run.sh puts it on PATH itself.
FIGURE_PROBE_DIR=/your/scratch tools/figure-rig/mesh-probe/run.sh counts     # M1
FIGURE_PROBE_DIR=/your/scratch tools/figure-rig/mesh-probe/run.sh time       # M3 (about 30 s)
FIGURE_PROBE_DIR=/your/scratch tools/figure-rig/mesh-probe/run.sh accuracy   # M2 (about 35 s)
# Today's strips per pose and their pose time; the actions within the budget:
FIGURE_PROBE_DIR=/your/scratch tools/figure-rig/app-probe/run.sh measure
FIGURE_PROBE_DIR=/your/scratch tools/figure-rig/app-probe/run.sh clips --adaptive
# The Debug-build factor (M3): build the same scratch package unoptimized and run its `time` mode.
export PATH=/opt/swift-root/usr/bin:$PATH
swift build -c debug --product Probe --package-path /your/scratch && /your/scratch/.build/debug/Probe time
```

- **Samples.** Each bending part's paint on a 4 px grid: 22,915 points in the walk (hair rigid), 24,778 in the actions (hair
  bending).
- **Sequences.** Home's walk is `FigureRig`, young, Steady, 5°, after 8 s. The actions are `FigureActionStage(program: .clip(...))`
  with `FigureStripBudget(fine: 3, coarse: 6, high: 300, low: 220, dwell: 0.5, every: 0.1)`, as `RigPoseSource.stripBudget`. Every
  method in a frame is drawn from the same `FigureSkin`.
- **Graded cells** (`MeshProbe.cellSize`): shoes 7 px, thighs, shins, upper arms and forearms 14 px, everything else 22 px; at most
  64 cells a side (the lab's 28 for its own grid).
- **Today's draw-cost numbers** (184 strips, 12 layers) are from `app-probe/run.sh measure` and the figure-animation handoff. The
  GPU and memory figures in M4 are arithmetic on the part boxes (`FigurePartArt`) and the figure canvas (`WatercolorArt`).
