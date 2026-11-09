# GPU mesh, phase P3: the comparison checklist

3 November 2026. Phase P3 of the [GPU mesh and frame pacing plan](../research/2026-11-01-gpu-mesh-and-pacing-plan.md): compare the
Metal path that phase P2 built ([P2 note](../research/2026-11-03-mesh-p2.md)) with today's `Canvas` path, first on Roger's Mac,
then on his phone. Nothing here changes code. Run it on the branch that holds P2 (the integrating session names it; written
`<branch>` below).

The Metal path is a DEBUG switch: `-DVFigureRenderer metal` (a launch argument). Without it every build draws as before. The other
DEBUG arguments used below: `-DVUITest homeCalibrated` (Home with sample data), `-DVFrameLog <seconds>` (the frame log),
`-DVFigureClip <clip>` and `-DVFigureAt <seconds>` (an action, frozen at a time).

**Who does what.** The cloud session starts a Remote Control session on the Mac mini (`claude remote-control` running in
`~/Longroad`, working-with-roger.md, "The Mac rounds") and gives it part A, then part B. That session runs commands only. It pushes
the close-out script's own result commits; the screenshots, logs and traces of this checklist go to the branch only with Roger's
authorization for that push (CLAUDE.md), under `docs/ui-screenshots/mesh-p3/`. Roger is needed only in part B: the phone on a cable,
unlocked, untouched while a measurement runs, and two short looks.

**Pass (the plan's P3):** Metal at least as good as `Canvas` on every number below, and Roger, having seen the side-by-side video,
prefers it or sees no difference. Then P5 (Metal in Release) waits only for his approval and a Mac round.

## A. The Mac alone (about 60 minutes, no phone)

### A1. The close-out round

```sh
cd ~/Longroad && git fetch origin && git checkout <branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

It covers what Linux could only type-check: SceneRenderingTests with `FigureMetalRenderingTests` (the Metal path's pixels against
`Canvas` on the Mac's GPU), `RigPoseSourceTests` and `SceneFrameLogTests`; Debug, Release, Internal and Beta app and widget builds
with zero warnings; the UI tests. **Pass:** green, 0 warnings.

### A2. The pixel comparison, with pictures

```sh
cd ~/Longroad
mkdir -p docs/ui-screenshots/mesh-p3
LONGROAD_FIGURE_DIFF_DIR="$PWD/docs/ui-screenshots/mesh-p3" swift test --no-parallel --filter FigureMetalRenderingTests 2>&1 | tee /tmp/mesh-p3-pixels.log
grep '\[figure-metal\]' /tmp/mesh-p3-pixels.log
```

Nine lines, one per pose: the drawn pose, Home's walk at frames 1, 6, 14 and 22, and `sit_idle` (1.40 s), `pick_up` (0.90 s),
`stretch` (1.73 s), `wave` (1.20 s), each with the share of painted pixels that differ by more than 8/255, the share still
different when the Metal picture may shift by one device pixel, the alpha-weighted IoU and the mean colour difference where both
are opaque. Nine `<pose>-canvas-metal-diff.png` files: `Canvas` | Metal | red where they differ.

- **Pass:** the test is green. Expected from the P1 CPU reference: about 10 % differing and about 5 % beyond a one-pixel shift in
  the walk, more at the deepest folds (where the strips fray), interior colour within 1–2/255. A colour-space or premultiplication
  mistake shows as an interior difference over 6/255; a wrong placement or orientation as an IoU far below 0.9.
- **Then (the cloud session):** pin the tolerances in `FigureMetalRenderingTests.Tolerance` at the measured worst plus a margin,
  and, if the walk's numbers are clearly worse than the reference, try `FigureMetalRenderer.mipBias` at 0 and −1 (one constant).

### A3. Home in the Simulator: the figure inside the wash (the plan's risk 1)

```sh
cd ~/Longroad
tools/run-simulator.sh homeCalibrated
UDID=$(xcrun simctl list devices booted | sed -nE 's/.*\(([0-9A-F-]{36})\) \(Booted\).*/\1/p' | head -1)
shot() {  # shot <name> <launch arguments...>: a screenshot of Home 8 s after launch
  xcrun simctl terminate "$UDID" com.longroad.app 2>/dev/null || true
  xcrun simctl launch "$UDID" com.longroad.app -DVUITest homeCalibrated "${@:2}"
  sleep 8
  xcrun simctl io "$UDID" screenshot "docs/ui-screenshots/mesh-p3/sim-$1.png"
}
shot walk-canvas
shot walk-metal -DVFigureRenderer metal
shot sit-canvas -DVFigureClip sit_idle -DVFigureAt 1.4
shot sit-metal -DVFigureClip sit_idle -DVFigureAt 1.4 -DVFigureRenderer metal
xcrun simctl terminate "$UDID" com.longroad.app
xcrun simctl launch --console-pty "$UDID" com.longroad.app -DVUITest homeCalibrated -DVFigureRenderer metal -DVFrameLog 10 \
  > /tmp/mesh-p3-sim-console.log 2>&1 &
console=$!; sleep 30; kill "$console" 2>/dev/null
grep -E 'frame-log|platform view|placeholder|Metal' /tmp/mesh-p3-sim-console.log
```

- **Pass (risk 1):** in `sim-walk-metal.png` and `sim-sit-metal.png` the figure sits in the picture as in the `Canvas` shots: under
  the wash's ragged edge mask, the warm rim multiplied over it, the recess shadow over it; no yellow placeholder box; no console line
  about a platform view not rendering into an effect. Home's picture uses only `compositingGroup()`, `mask` and a `multiply` overlay
  (`App/Notebook/WashFrame.swift`), for which Apple documents no such limit (the limit is documented for `drawingGroup()` and the
  shader effects). If it fails, the fallback is the plan's first one: draw the edge mask and the rim in the Metal pass and put the
  layer between `WashFrame`'s mask and its recess (P2 note, "Risk 1").
- The console shows `[frame-log metal] renderer ready: … ms` once, then `[frame-log metal] …` summaries every 10 s. The Simulator's
  pacing is not a phone's: only that the lines appear is checked here.
- The cloud session diffs the four PNGs around the figure (`Canvas` against Metal) once they are pushed.

## B. With Roger's phone (about 75 minutes; the Mac session drives Instruments)

Roger: plug the iPhone into the Mac mini, unlock it, trust the Mac, keep Developer Mode on (Settings → Privacy & Security), put it
on the table, screen on (Settings → Display & Brightness → Auto-Lock → Never for the session), brightness about half, Low Power Mode
off, not charging above 80 % if that setting is on. Do not touch it while a measurement runs. If there are two phones (a 60 Hz one
and a ProMotion one), part B runs once per phone; B6 needs the ProMotion one.

**First, with the phone already connected: P0**, today's `Canvas` path from an optimized build, as Release ships it (about 15
minutes): the phases of `tools/figure-rig/README.md`, "Measuring on a phone" (`tools/figure-rig/measure-device.sh`; home, focus,
scrolled, lowpower). That gives the baseline numbers of Release, held frames and Low Power Mode included; part B below then compares
the two paths on the DEBUG switch. The same summariser reads part B's traces too (`python3 -I tools/figure-rig/measure_summary.py
/tmp`, for `/tmp/mesh-p3-*.trace`). Since SceneRendering 3.7.0 the `Canvas` path also stops drawing a still drawn pose, and since
8 November 2026 a frozen DEBUG preview too (one rule for both paths, `FigureHold`), so B5's "frozen" pair now shows both paths
holding.

### B0. Build once: Debug's switch, Release's optimization

The switch exists only in DEBUG builds, and a Debug build is 7–8 times slower than Release (the plan's M3), so the measurements use
a Debug build with Swift optimization on for every target (packages included), as a Profile build would be.

```sh
cd ~/Longroad && git fetch origin && git checkout <branch> && git pull --rebase
xcrun devicectl list devices                   # the phone's identifier, "available (paired)"
xcrun xctrace list devices                     # the same phone as Instruments sees it
xcrun xctrace list templates                   # Animation Hitches, Time Profiler, Metal System Trace, Power Profiler
export DEVICE=<the phone's identifier>
export DEVELOPMENT_TEAM=<Roger's team ID>      # Xcode → Settings → Accounts, or developer.apple.com → Membership
tools/generate-project.sh
xcodebuild build -project Longroad.xcodeproj -scheme Longroad -configuration Debug -destination "id=$DEVICE" \
  -derivedDataPath /tmp/longroad-device -allowProvisioningUpdates SWIFT_OPTIMIZATION_LEVEL=-O SWIFT_COMPILATION_MODE=wholemodule \
  > /tmp/longroad-device-build.log 2>&1; tail -1 /tmp/longroad-device-build.log
grep -cE 'swift-frontend .*-module-name (SceneRendering|FigureRig) .* -O ' /tmp/longroad-device-build.log   # not 0: optimized
xcrun devicectl device install app --device "$DEVICE" /tmp/longroad-device/Build/Products/Debug-iphoneos/Longroad.app
```

Helpers for the rest (paste once):

```sh
launch() {  # launch <launch arguments...>: the app afresh with these arguments
  xcrun devicectl device process launch --device "$DEVICE" --terminate-existing com.longroad.app "$@"
}
logrun() {  # logrun <label> <launch arguments...>: 70 s of the app's console with the frame log every 20 s
  xcrun devicectl device process launch --device "$DEVICE" --terminate-existing --console com.longroad.app -DVFrameLog 20 "${@:2}" \
    > "/tmp/mesh-p3-$1.log" 2>&1 &
  local pid=$!; sleep 70; kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  grep -E '^\[frame-log' "/tmp/mesh-p3-$1.log"
}
trace() {  # trace <template> <label> <seconds> <launch arguments...>: an Instruments recording of the running app
  launch "${@:4}"; sleep 5
  xcrun xctrace record --template "$1" --device "$DEVICE" --attach Longroad --time-limit "$3s" --output "/tmp/mesh-p3-$2.trace"
}
```

(If `devicectl` reads the app's `-DV…` arguments as its own options, put `--` before them in `launch` and `logrun`.)

### B1. Frame pacing from the app's own log (5 minutes)

```sh
logrun walk-canvas -DVUITest homeCalibrated
logrun walk-metal  -DVUITest homeCalibrated -DVFigureRenderer metal
logrun sit-canvas  -DVUITest homeCalibrated -DVFigureClip sit_idle
logrun sit-metal   -DVUITest homeCalibrated -DVFigureClip sit_idle -DVFigureRenderer metal
```

`Canvas` logs when its `Canvas` closure ran (`[frame-log]`), Metal when the GPU finished each frame (`[frame-log metal]`, from
the command buffer's completed handler), with a fifth line: frames dropped and how long after its target time each frame
finished. Neither is the time a frame reached the screen: the drawable's presented handler (`addPresentedHandler`,
`presentedTime`) does not compile for the iOS 26 Simulator SDK that Xcode 26.3 builds the app against ("value of type 'any
CAMetalDrawable' has no member 'addPresentedHandler'"; the macOS SDK has it, but the Metal view runs only on iOS). The device SDK
shares those Metal headers and no device build could be tried, so the frame log stays on the GPU's completion time everywhere
(8 November 2026). **The pacing criteria are Animation Hitches' (B2) alone**; this log is the quick look and the check that
nothing is dropped.

- **Pass:** Metal's `dropped` is 0: every frame posed was drawn and finished (a frame counts as dropped when no vertex buffer or
  drawable was free, or when its command buffer failed on the GPU). The intervals, the hitch estimate and `date vs draw` are read
  beside B2, not judged on their own: Metal's are GPU completions, `Canvas`'s CPU draws (many 50 ms `Canvas` intervals would be the
  2:3 cadence the baseline predicts for `TimelineView`).

### B2. Animation Hitches (5 minutes)

```sh
trace 'Animation Hitches' hitches-walk-canvas 60 -DVUITest homeCalibrated
trace 'Animation Hitches' hitches-walk-metal  60 -DVUITest homeCalibrated -DVFigureRenderer metal
trace 'Animation Hitches' hitches-sit-canvas  60 -DVUITest homeCalibrated -DVFigureClip sit_idle
trace 'Animation Hitches' hitches-sit-metal   60 -DVUITest homeCalibrated -DVFigureClip sit_idle -DVFigureRenderer metal
for t in /tmp/mesh-p3-hitches-*.trace; do
  xcrun xctrace export --input "$t" --toc > "${t%.trace}-toc.xml"
done
grep -o 'schema="[^"]*hitch[^"]*"' /tmp/mesh-p3-hitches-walk-metal-toc.xml | sort -u     # the hitch tables' schema names
# then, per trace and schema: xcrun xctrace export --input <trace> --xpath '/trace-toc/run[@number="1"]/data/table[@schema="<name>"]'
```

**Pass (the pacing criteria, on the screen's own time):** Metal's hitch time ratio no higher than `Canvas`'s, at most 10 ms/s
(Apple's "good"), with no hitch longer than one 60 Hz vsync (16.7 ms) while only the figure moves; the frame rate the trace shows
for the figure's layer is the link's 30 fps (15 under Low Power Mode).

### B3. Time Profiler with the signposts (3 minutes)

```sh
trace 'Time Profiler' time-walk-canvas 30 -DVUITest homeCalibrated
trace 'Time Profiler' time-walk-metal  30 -DVUITest homeCalibrated -DVFigureRenderer metal
xcrun xctrace record --template 'Time Profiler' --instrument 'os_signpost' --device "$DEVICE" --attach Longroad --time-limit 30s \
  --output /tmp/mesh-p3-signposts-walk-metal.trace     # after launch … -DVFigureRenderer metal
```

Read: the main thread's time a frame in the figure. `Canvas`: SwiftUI's `Canvas` rendering of `WatercolorFigure` (the number the
plan's M4 lacks). Metal: the signposts of category `figure` (subsystem `com.longroad.app`), "pose" (the mesh frame from the pose source) and "encode" (the draw list,
upload and encoding). Expected for Metal: about 0.2–0.4 ms "pose" (M3 measured on Linux), tens of microseconds "encode".

### B4. Metal System Trace (2 minutes, Metal only)

```sh
trace 'Metal System Trace' gpu-walk-metal 10 -DVUITest homeCalibrated -DVFigureRenderer metal
trace 'Metal System Trace' gpu-sit-metal  10 -DVUITest homeCalibrated -DVFigureClip sit_idle -DVFigureRenderer metal
```

Read: GPU time a frame for the `figure` encoder (estimated well under 1 ms), and that drawables are presented on the 30 fps
cadence. The first-use work happens once, off the main thread (the log's "renderer ready" line).

### B5. Power Profiler (about 25 minutes)

Five minutes each, the app untouched:

```sh
trace 'Power Profiler' power-walk-canvas   300 -DVUITest homeCalibrated
trace 'Power Profiler' power-walk-metal    300 -DVUITest homeCalibrated -DVFigureRenderer metal
trace 'Power Profiler' power-frozen-canvas 300 -DVUITest homeCalibrated -DVFigureClip sit_idle -DVFigureAt 1.4
trace 'Power Profiler' power-frozen-metal  300 -DVUITest homeCalibrated -DVFigureClip sit_idle -DVFigureAt 1.4 -DVFigureRenderer metal
```

Read the CPU, GPU and display lanes. The frozen pair shows a still pose, which both paths now draw once and hold (8 November 2026:
the `Canvas` clock holds a frozen preview as the Metal path's display link does). **Pass:** Metal's CPU and GPU no higher than
`Canvas`'s in the walk, and both near idle frozen.

### B6. The panel's rate (ProMotion phone only, 2 minutes)

```sh
launch -DVUITest homeCalibrated
xcrun xctrace record --instrument 'Core Animation FPS' --device "$DEVICE" --attach Longroad --time-limit 20s --output /tmp/mesh-p3-fps-canvas.trace
launch -DVUITest homeCalibrated -DVFigureRenderer metal
xcrun xctrace record --instrument 'Core Animation FPS' --device "$DEVICE" --attach Longroad --time-limit 20s --output /tmp/mesh-p3-fps-metal.trace
```

(`xcrun xctrace list instruments | grep -i fps` gives the instrument's exact name if it differs.) Read whether the panel runs at
30 Hz while only the figure moves. The display link asks for exactly 30 (`preferredFrameRateRange` 30…30); for `TimelineView` it was
unknown (the plan's P0, item 4).

### B7. The side-by-side video and two looks (Roger, about 5 minutes)

1. The Mac session runs `launch -DVUITest homeCalibrated`, then `launch -DVUITest homeCalibrated -DVFigureRenderer metal`. For each,
   Roger records 10 seconds of Home with the iPhone's screen recording (Control Center) and AirDrops both films to the Mac (or the
   Mac session records with QuickTime Player: File → New Movie Recording, the iPhone as the camera). The cloud session puts them
   side by side for Roger.
2. Folded knees (the plan's question 5): `launch -DVUITest homeCalibrated -DVFigureClip sit_idle -DVFigureAt 1.4`, then the same
   with `-DVFigureRenderer metal`; Roger takes a screenshot of each (side button and volume up). The Metal knee shows both sides of
   the fold overlapping, as the parts lab does; the strips fray the outline there.
3. The same two screenshots answer risk 1 on the phone: the figure under the wash's edge, rim and recess as with `Canvas`.

## C. What to record

The cloud session, from what the Mac session pushes (with Roger's authorization): a progress entry with, per phone and per path,
Animation Hitches' ratio and its longest hitch (the pacing verdict), the frame log's dropped count and its four other numbers for
reference (share within 2 ms, hitch ms/s, `date vs draw` sd), the main
thread's ms a frame, the GPU ms a frame, the Power Profiler lanes, the panel's rate, the pixel comparison's nine lines with the
tightened tolerances, and Roger's verdict on the video and the knees. Then, if every number passes, P5 is a one-line switch and a
Mac round (the plan's "Rollout", step 3).
