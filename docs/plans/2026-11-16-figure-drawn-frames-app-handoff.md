# The drawn figure in the app: handoff for the Mac round and the phone (16 November 2026)

Owner decision: [D-UI-21](../specs/ui-design-decisions.md). Plan: [the drawn-frames prototype](2026-11-16-figure-drawn-frames-plan.md).
Tools: [tools/figure-frames/README.md](../../tools/figure-frames/README.md). Branch: `claude/v3-figure-frames-app` (off `d19d88f9`,
not pushed, not merged).

Roger, 16 November 2026: "现在的思路就是做出一个最小的粒子，然后把这个粒子和我们的苹果桌面小组件的软件思路结合在一起，做出一个最小原型，
然后把这个原型推到 test flight，我通过手机来实测，如果实测可以的话，就实现量产自动化流程。" This branch is the app side of that smallest
unit: one action on one body (the child sits down on the ground, rests, rises), drawn from AI key drawings on Home, behind a beta
switch. The TestFlight build itself is made on Roger's Mac by another session.

## What is built

- **The particle.** While the child's stage plays the ground seat (`sit_ground_down` 3.8 s, the resting hold `sit_ground_idle`,
  `sit_ground_up` 2.57 s), Home draws the drawing the bank holds for that moment instead of the rig's parts. The rig still decides
  when (posture, bridging, beats, the stop on a planted foot, the step off); the drawings decide what the figure looks like then.
- **The bank** (`Sources/SceneRendering/Resources/DrawnFrames/reference/`, written by `tools/figure-frames/pack/pack_bank.py`;
  format `longroad-drawn-frames`, version 1, read by FigureRig's `FigureFrameBank`):

  | Clip | Stands for | Drawings | Held |
  |---|---|---|---|
  | `down` | `sit_ground_down`, 0 to 3.8 s | K01 stand (0 s, carried in), K02 look down (0.97 s), K03 hips back (1.33 s), K04 crouch (2.30 s), K05 land (2.50 s) | pose to pose |
  | `rest` | `sit_ground_idle`, a loop | K06 seat | the whole rest |
  | `up` | `sit_ground_up`, 0 to 2.6 s | K06 seat (0 s, carried in), K07 press (0.83 s), K09 nearly up (1.90 s) | pose to pose |

  Left out, listed in the manifest's `source.skipped`: K08 hips up (no usable drawing) and K10 standing (its time, 2.77 s into the
  rise, falls after the clip ends at 2.57 s; the rig draws the stand and the step off). Each key at its time from the kit's
  `keys.json`, converted to its rig clip's own time by the kit's `moments`, held until the next.
- **Size and format.** Eight images and the manifest, **392 KB** (manifest 5 KB). Each drawing is cropped to its own box in the
  ingest's cell (392 x 490 px; the drawings 130-189 x 256-420 px), lossless WebP with alpha (ImageIO decodes WebP on iOS 14 and
  later; no third-party code). Measured on these eight drawings (`pack_bank.py --measure`): PNG (optimised) 544 KB, **WebP
  lossless 387 KB** (29 % smaller, the same pixels), WebP lossy q95 156 KB, q90 123 KB (q95 moves the painted pixels by 2.5/255 on
  average and 15/255 at the 99th percentile, mostly on the outline; alpha exact). Lossless was chosen so that what Roger judges is
  exactly what came out of the ingest; `--quality 95` is one flag away.
- **Resolution.** The cell's 0.3356 pixels per figure unit (the child's 1168 units are 392 px), which is what the ingest makes
  (`ingest.PAGE_PX_PER_PT` 2 px a point for a 196 pt child). The packer never scales up, and scales down to 450 px for the child
  (sharp at @3x for a 150 pt figure, the part images' own 0.375) when an ingest is finer. So the drawings are sharp at @3x up to a
  131 pt figure: on the classic Home (the child stands 153 pt, the probe's measure) they are magnified 1.17 times, on the scene
  Home (196 pt on a 6.1-6.3 inch phone) 1.5 times; the rig's parts are magnified 1.05 and 1.34 times there. For sharper
  in-betweens, ingest at more pixels a point.
- **The schedule** (FigureRig, pure, tested on Linux): `FigureFrameSchedule` maps what the stage does (a clip and its own time, or
  the hold and how long) to a drawing or nil; `FigureFramePlayhead` follows the stage tick by tick (the stage's 1/30 s grid) and
  puts every hand-over on a drawing boundary: inside a clip each drawing is held exactly its frames (two at 15 a second, three at
  10), a change to another clip or back to the rig waits for the drawing on screen to finish its hold, and a change into a clip
  waits for one of its drawings to begin. Drawings are held, never blended. The 30 frames a second cap is untouched.
- **Drawing it** (`WatercolorFigure.draw(_:placement:slopeDegrees:in:)`): the image's anchor (figure space's origin, the ground
  point under the hips) on the figure's ground point, at the figure's scale (the placement's points per unit over the bank's
  pixels per unit), turned about the anchor by the slope's angle; the light's colour and the sketch, opacity and silhouette
  treatments apply as to the parts; the ground shadow is the rig's pose's (the pose is still computed every frame). Decoded on
  demand (`DrawnFrameBank`: the drawing asked for now, the next three off the main thread, at most eight kept, about 0.3 MB each);
  a bank that cannot be read leaves the rig drawing, and one console line starting `[drawn-frames]` says why.
- **Where it never applies:** another body than the child (the grown-up and the older man draw their rig), the reading posture
  (its book is drawn at the rig's far hand; the bank has no book, so reading stays the rig's, including its sit-down), a posture
  change's blend, the walk and the run, every still (widgets, Reduce Motion, the onboarding example, "See an example"), and the
  DEBUG Metal path (the drawn figure keeps Home on `Canvas`).
- **The switch.** "Drawn figure (beta)" / "逐帧人物（测试）", a tick box in Settings, Scene & focus, right under the Home row:
  built exactly as the scene Home's switch (`App/Home/Scene/FigureFrames.swift`, the pattern of `HomeStyle.swift`): compiled only
  under `LONGROAD_FREE` (Beta and Internal, the TestFlight builds), **on by default** there, stored in the app's own user defaults
  (`LongroadFigureFrames`), never in Release (the release harness looks for `FigureFramesSetting` and `LongroadFigureFrames` in
  Release only; `BuildVariantGuardTests.figureFramesAreBetaOnly`). DEBUG reads `-DVFigureFrames on` instead, off by default, so the
  UI tests and screenshots are unchanged.
- **SceneRendering 3.23.0**: a Beta build draws something new, so the version moved (its note in `SceneRendering.swift`, the pin in
  `SceneRenderingPackageTests`). With the switch off nothing is drawn differently: `release-poses` unchanged, no engine version,
  no fixture, no frame-rate constant, no widget code touched. The CHANGELOG and `docs/progress.md` are the lead's.

## What the Mac round must run

The full round of `CLAUDE.md` on this branch (it must be pushed first; that is the lead's call):

```sh
cd ~/Longroad && git pull --rebase && LONGROAD_BRANCH=claude/v3-figure-frames-app caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

It runs the full macOS tests (the new `SceneRenderingTests/DrawnFrameBankTests`: the bundled bank reads, every drawing decodes
at its manifest's size, the pose source gives the seat's drawings in order through a walk that sits down and walks on, and none
while walking), the app and widget zero-warning builds in Debug, Release, Internal and Beta, the UI tests, and the release
harness check on all three shipping configurations (`DVFigureFrames` must be absent from all of them, `FigureFramesSetting` and
`LongroadFigureFrames` from Release). Then the TestFlight session archives `Longroad Beta` (and `Longroad Internal` if Roger
wants it) as usual.

A quick look in the simulator, before or instead of the phone (a Debug build, any posture; the figure sits down, rests about 10 s,
rises, again and again):

```sh
xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVFigureFrames on -DVFigureClip sit_ground_down
```

## What to look at on the phone

1. **Switch it on.** Settings, Scene & focus: "Drawn figure (beta)" is ticked by default. The bank is the child's: if today's
   figure is the grown-up or the older man, set "Figure preview (beta)" to Child for the day.
2. **Make the child rest.** The resting posture is the engine's (`PostureMapper`): sitting still for 10 minutes or more and one of
   these: a Recover morning, the recovery after exercise (until it falls under its threshold), or within 30 minutes before the
   usual bedtime. A beta build has no switch that forces it; the Debug launch above is the fast path. Reading (sitting still
   otherwise) uses the same sit-down but stays the rig's, because of the book.
3. **What to watch:**
   - Size and place: the drawings' feet and seat on the ground line, not floating or sinking; the drawn child as tall as the rig's
     child next to the frames before and after. Each key was scaled on its own to the blocking's height at its moment, so the head
     may change size slightly from key to key (the page `docs/specs/ui-mocks/figure-frames/` lists the jumps).
   - The hand-overs: the rig's stand into the drawn stand as the lowering begins (the walk stops on a planted foot first, the rig
     draws that); the drawn "nearly up" into the rig's stand as the rise ends (K10 is not used, see above). These are pops between
     two different pictures of the child: that is what the prototype shows.
   - The rest: with the keys alone the resting child is **one still drawing for the whole rest** (minutes): no breath, no gesture.
     The rig's rest breathes and plays a gesture every 5-12 s. The real rest loop (in-betweens, 10 a second) is what fixes this; the
     prototype cannot, and D-UI-19's "never looks frozen" does not hold during the drawn rest.
   - The slope: each drawing is turned by the hill's angle about the ground point, so on the steeper tiers (11 and 18 degrees) the
     drawn standing child leans with the hill where the rig's stands upright; the seated keys sit on the slope.
   - Light: at dusk and night the drawings take the picture's light as the parts do.
   - Memory and battery: at most eight decoded drawings (about 2.5 MB); a new drawing decodes in a millisecond or two; the clock and
     its 30 frames a second are the rig's, unchanged. Worth a look in Xcode's memory gauge with the switch on and off.
4. **What Roger should judge:** does the drawn child read as the illustrator's child at the phone's scale and on the painted hill;
   is pose to pose (keys only) already better than the puppet, or only with in-betweens; are the pops at the hand-overs and the
   still rest acceptable for now; does anything look generated. If yes, the next step is the in-betweens and the production
   pipeline; if no, the keys or the method change before anything else is built.

## Not built yet

- **In-between clips** (the lowering and the rise at 15 drawings a second, the rest loop at 10, 5 s each from the video model). The
  format, the schedule and the packer already take them without code changes: ingest each with `ingest.py --fps 15` (down, up) or
  `--fps 10` (rest) (the ingest's default 12 is refused: it would judder), then
  `pack_bank.py --kit KIT --keys KEYS --clip down=DIR --clip rest=DIR --clip up=DIR` (a clip given replaces the keys' version of
  it; `--check` rebuilds and compares bytes). About 146 drawings, about 7 MB lossless or 3 MB at q95; the bank sits in
  SceneRendering's resources, which the widget extension bundles too, so before that size it should move to the app target's
  resources or be left out of the widget.
- **Other bodies** (the grown-up, the older man), **other actions** (the reading seat with its book, the stretch, the idle
  gestures), **other angles**: each is a bank of its own; the reader takes one body today (`DrawnFrameBank.reference`).
- **The widget.** Untouched. A drawn still there would need: the drawing for each still the widget shows (the resting seat is the
  rest loop's first drawing) rendered at the widget's own display size, not decoded from the bank in the widget process (about
  30 MB of memory there); baked on the Mac by `tools/widget-bake/` like its other banks, which today draw the rig's poses with the
  parts (`figure_parts.draw_pose`): the bake would place the bank's drawing by its anchor and pixels per unit instead, for the
  postures the bank covers; and the switch in the App Group (as the age preview's `LongroadFigureAgePreview` is), so the widget
  follows the app. The widget's stills would then change only where the bank has a drawing.
- **The production pipeline**: generations through a route whose terms allow shipping (D-UI-21: the web product is for looking
  only), the rulers' thresholds set on real frames, the illustrator's corrections, and the automation Roger asked for once the
  phone test passes.
- **Release**: nothing here reaches the public build.

## Checks run here (Linux) and what could not be verified

- `tools/figure-rig/ci-tests.sh --small-stack`: 535 tests in 94 suites passed (FigureRig's and SceneEngine's, the new
  `DrawnFramesTests` among them: the format, 15 and 10 a second at 30 frames a second, the loop, nil outside the clips, the keys'
  own times, the hand-overs, a real stage's ground seat followed tick by tick, the bundled bank through a real stage); the eight
  lines `grep skipped` finds are the two `DV_SLOW_TESTS` skips and three test names containing the word.
- The app probe (`tools/figure-rig/app-probe/run.sh`, which compiles `RigPoseSource` and `FigurePoseSource` off the Mac): its
  `check` passed ("release poses: 17 cases as before"); the new `checkDrawnFrames` follows Release's pose source through walking,
  resting and walking on flat and steep ground (drawn from 2.87 s to 34.57 s, nine drawings, none while walking or in a blend, the
  three clips in order, none under its hold) and finds **the poses the same frame for frame whether the drawn frames are asked for
  or not**. The script's Python passes after it (seams, specks, the picture) ran 56 checks, all within their allowances, before the
  lane's own 50-minute limit stopped the run; they read only poses, which the digests show unchanged.
- `tools/linux-check/app-typecheck/run-all.sh`: the app and the widget in Debug, Release, Internal and Beta with 0 errors and 0
  warnings, SceneRendering's bodies and SceneRenderingTests clean, the six known errors of `LongroadUITests debug`, the SIL checks
  clean, no slow type-check (the ImageIO stub gained `kCGImageSourceShouldCacheImmediately`, which the SDK has).
- `tools/linux-check/run.sh --filter "BuildVariantGuardTests|DrawnFramesTests"`: 22 tests passed; its slow type-check guard found
  one expression of `FigureSkin.swift` (from the coat lane) at 2.3 s over the 2 s limit, now in typed steps (no behaviour change;
  FigureRig has no expression over 300 ms).
- `tools/strings.py check`; `pack_bank.py` run twice: identical bytes, and `--check` passes.
- **Not verified here:** SceneRendering, the app and the widget compile and run only on a Mac. Not seen: a drawing drawn on screen
  (its place, scale and turn are arithmetic read by eye, not rendered), ImageIO decoding these WebP files, Xcode's handling of the
  resource folder (the loader looks at the bundle's top and in `DrawnFrames/reference/`), the memory and the battery on a phone.
  The exact checks and their results are in the lane's report to the lead.

## Risks for the Mac round

- SceneRendering's new code is type-checked against stubs only: `DrawnFrameBank` (a `Mutex` holding decoded images in a
  `@unchecked Sendable` box, `Task.detached` decoding ahead, ImageIO options as a `[CFString: Any]` dictionary), the drawing in
  `WatercolorFigure`, the environment value. A Swift 6 concurrency diagnostic the stubs do not raise would stop the zero-warning
  build.
- `FigureFramesRow` binds a tick box with `@State` over the shared observable setting and a computed `isOn` (the pattern of the
  Settings sections' models); compiled only in Beta and Internal.
- Resources: `.process("Resources")` with a subfolder of `.webp` files and a `.json`; if Xcode warns about them, the zero-warning
  build fails. The bank adds 392 KB to the app's and the widget extension's bundles.
- The version: SceneRendering 3.23.0 here; a lane merged before this one may have taken that number (the lanes rule: take the next
  free one when merging).
- On the phone: the pops at the hand-overs, the still rest, the lean on steep slopes, and a drawing magnified 1.5 times on the
  scene Home are expected findings, not failures.
