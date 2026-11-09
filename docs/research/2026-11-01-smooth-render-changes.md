# Smooth render: what changed for the figure's steadiness

1 November 2026. Branch `claude/smooth-render`, from `claude/player-smooth` at `720b0f4e`, with `claude/smooth-baseline`
(`16e6b2f3`, the shared `shimmer` probe and the smoothness baseline) merged in first. The rendering-stability lane of Roger's
request that the figure's animation become "业内顶级流畅丝滑". It follows the
[smooth-player research](https://github.com/Roger1of1/Longroad/blob/claude/smooth-research/docs/research/2026-11-01-smooth-player-research.md)
(`claude/smooth-research`), section (d) items 1, 3, 4 and 11, and its measurements M2 (the strip budget flips) and M3 (a body or
spirit change cuts the walk). Nothing here is merged; merging into `main` needs Roger's approval after a Mac round.

Units: PSD px (the figure is 1,168 px tall; 1 PSD px = 0.1 pt on Home, about 0.3 device px at @3x). Times are Linux release
builds unless said otherwise.

## Summary

| Item | State | Commit | What Roger sees |
|---|---|---|---|
| 11. Shimmer probe | Shared mode merged from `claude/smooth-baseline`, extended with the re-cut jump and `--rate` | `aa8c7c43` (re-cut), `a454127c` (`--rate`) | nothing (a measuring tool) |
| 3A. Steady strip budget | Done | `a454127c` | a seated or bending figure no longer flickers between two cuts as it sits or rises |
| 3B. Steady tiles (hysteresis, geomorph) | **Not implemented**: measurements and the design below | `aa8c7c43` (the measuring API) | (would be: no 2–3 px crawl at the bent knee and waist of a still figure) |
| 4. Blend hard switches | Done for the walk's body, spirit and slope | `e22b4d40` | a data refresh while Home is open no longer jolts the walking figure |
| 1. Frame pacing | DEBUG logger done; the cap and the clock unchanged | `4acc2d1d` | nothing until Roger runs it on a device |

The commit message of `aa8c7c43` names step A as `c1c05fb9`; that was its hash before a message fix. The pushed step A is
`a454127c`.

## Item 11: the shimmer probe

The lead lane `claude/smooth-baseline` had already added `tools/figure-rig/app-probe/run.sh shimmer [OUT.json]` (per clip: the
budget's tolerance switches, strip-count changes, and how far a part's drawing moves between the 3 px and 6 px cuts of the same
pose). This branch keeps that one mode and extends it:

- `--rate HZ`: any frame rate (the drawn change sampled every 0.1 s at any rate). The budget table at 240 Hz separates the
  flips from the frame rate (the research's M2).
- A **re-cut table** (`recut` in the JSON): for Home's walk, the stretch at a focus session's end, the sit chain, `pick_up`,
  `idle_breathe` and `hands_on_knees`, each frame is drawn twice, with its own tiles and with the previous frame's tiles placed
  on this frame's skeleton (`FigureTiling`, `pose(tiling:)`). The difference is the tessellation alone: per frame, the largest
  move of a part's painted 4 px cells, and the 99th percentile over the moved cells (without the few cells in a fold, where
  strips overlap with different maps at any cut).
- Results committed for comparison: [`smooth-render-shimmer-30fps.json`](smooth-render-shimmer-30fps.json),
  [`smooth-render-shimmer-240hz.json`](smooth-render-shimmer-240hz.json) and the same at 240 Hz before step A,
  [`smooth-render-shimmer-240hz-before.json`](smooth-render-shimmer-240hz-before.json).
- `node tools/motion.js smooth --shimmer docs/research/smooth-render-shimmer-30fps.json --compare docs/research/smoothness-baseline.json`
  (from `examples/character-parts-lab`): **0 worse, 8 better** (cheer, scratch_head and yawn switch no more; the drawn change at
  a switch smaller for crouch_tie_shoe and the director's tour). The player itself is unchanged, so no other row moves.

## Item 3, step A: a steady strip budget (`a454127c`)

**What was wrong.** `FigureStripBudget` compared the strips at 3 px with `high` (260) and the strips at 6 px with `low` (150).
For a folding pose with more than 1.73 times as many strips at 3 px as at 6 px, both held at once, so the tolerance flipped on
consecutive frames: at 240 Hz, 7 switches in 25 ms as the figure sat down (0.546–0.571 s of `sit_idle`), each moving the far
thigh by 5–7.5 px.

**What changed** (`Sources/FigureRig/FigureStripBudget.swift`, `RigPoseSource.stripBudget` and `Staged`):

- One measure on one scale, the pose's strips at 3 px: coarse (6 px) above **300**, fine again below **220**, at least **0.5 s**
  in a state.
- The decisions are taken on a **0.1 s grid from the stage's start**, each from the stage's pose at that grid time
  (`FigureStripBudget.advance(_:to:)`), not from whichever frames were drawn. So the tolerance at a time is a function of
  time: the same switches at 30, 60 and 240 Hz (a test checks it). As the stage itself, a gap over 2 s (the app away) is skipped.
- Chosen by measurement: a scratch comparison of per-frame and grid rules with 260/200, 300/220 and 280/200. All remove the
  flicker; with 260, `cheer`, `scratch_head` and `yawn` still went coarse for half a second (two switches each), with 300 no
  standing gesture switches. The per-clip alternative (decide once per clip from its worst pose) would give the same one switch
  in and one out for a sitting chain, but needs a pre-scan and breaks on blends; not taken.

**Numbers** (`shimmer`, all 25 bundled clips as the DEBUG preview plays them plus the director's 60 s tour):

| | Before | After |
|---|---|---|
| Tolerance switches, 30 fps | 33 | 27 |
| Tolerance switches, 240 Hz | 153 | 27 (the same as at 30 fps) |
| `sit_idle` program (two turns), 240 Hz | 24 | 4 |
| `hands_on_knees` / `sit_down` / `stand_up`, 240 Hz | 21 / 19 / 19 | 3 / 3 / 3 |
| `cheer`, `scratch_head`, `yawn`, 30 fps | 2 each | 0 |
| Sit chain, switches a second, 240 Hz (re-cut table) | 1.54 | 0.26 |
| `pick_up`, switches a second, 240 Hz | 1.82 | 0.45 |

A switch that remains (one as the figure sits, one as it rises) still moves the far thigh by 5–6.6 px for one frame: step B or
a geomorph would hide it.

**Cost** (`clips --adaptive`): the most strips in any pose unchanged (383, `crouch_tie_shoe`); mean strips +0–2 % (`yawn`
+15 %, 155 → 179, now fine throughout; `scratch_head` +3 %); a pose drawn fine may reach 321 strips for up to 0.1 s before the
next decision (260 before). Frame time +0.03–0.10 ms (`sit_down` 0.30 → 0.40 ms, `idle_breathe` 0.19 → 0.21 ms): one 3 px layout
every 0.1 s.

**Media:** [`sit-down-budget-zoom.gif`](../specs/ui-mocks/actions/smooth/render/sit-down-budget-zoom.gif) (0.6 MB): the figure
beginning to sit (`sit_idle`, 0.45–0.75 s), frames at 60 fps played at 1/6 speed, cropped round the legs at @3x and magnified
1.5×. Left, the old budget: the cut flips 6 → 3 → 6 px within 33 ms (three switches; the thigh's back edge jumps). Right: one
switch, 0.15 s later.

**Release:** unchanged (the budget serves only the actions' stage: DEBUG previews and the trigger table, which is off).

## Item 3, step B: steady tiles (not implemented; design and numbers)

**What is left after step A** (re-cut table, the same pose drawn with the previous frame's tiles and with its own):

| Sequence | Frames whose tiles change (30 fps / 240 Hz) | Jump when they change, median / p95 (30 fps) | Worst single cell (30 fps) | Moved cells' 99th pct, p95 of frames (30 fps / 240 Hz) |
|---|---|---|---|---|
| Home's walk | 100 % / 80 % | 2.9 / 6.2 px | 11.9 px (far shoe's crease) | 3.0 / 2.3 px |
| Stretch at a focus session's end | 79 % / 31 % | 2.7 / 4.0 px | 5.3 px | 2.9 / 2.0 px |
| Sit chain (`sit_idle`) | 79 % / 62 % | 2.1 / 8.4 px | 12.6 px (far forearm) | 3.4 / 2.3 px |
| `pick_up` | 59 % / 24 % | 4.0 / 10.6 px | 12.6 px (far thigh) | 3.6 / 2.7 px |
| `hands_on_knees` | 51 % / 16 % | 3.1 / 5.4 px | 7.8 px | 3.4 / 2.0 px |
| `idle_breathe` | 21 % / 3 % | 1.3 / 1.8 px | 2.2 px | 1.1 / 0 px |

At 240 Hz the jumps keep their size while the motion between frames shrinks eightfold, so they are tessellation, not motion:
on a slow or still figure, a 2–3.5 px re-cut (about one device pixel) several times a second, a crawl at the bent knee, elbow
and waist; up to 12 px in folds (the shoe's crease at push-off, a fully bent knee or elbow), where strips overlap with
different maps at any cut. Step A does not touch these (the rows before and after it differ only in the switches).

**Why it was not built now.** The research's step B (per-part tile hysteresis: split above the tolerance, merge below half; a
0.15 s smootherstep geomorph for split and merged tiles) needs a memory of the previous tiles. Kept a function of time (the
lead's condition, and what the stretch's determinism tests require: the same pose for the same time whatever was asked
before), that memory must be updated on a fixed grid, each grid step deciding from the skeleton at that grid time, while each
frame places the tiles on its own skeleton: about **twice a pose's cost** (a decision layout per tick plus the frame's
placement; today 0.2–0.4 ms a frame on Linux). The seams must also hold between decisions: a held tile whose neighbour has bent
further must reach further (widen its overlap on the frame's own skeleton), which `check_figure_seams.py` would have to prove
over the walk, the stretch and the seated clips. And it touches three paths (the walk, the stretch's player, the stage). It is a
contained but week-sized change with seam risk, so this branch stops at the measurements and the measuring API.

**Design, ready to build** (all in FigureRig; Linux-testable):

1. `FigureTiling` (in this branch) grows per-tile morph state: the parent (or children) a tile morphs from and when.
2. `StripLayout.steadied(_ previous: FigureTiling, skin, at:)`: start from the previous leaves; split a leaf whose fit error
   exceeds the tolerance or whose seam is not covered; merge four siblings when the parent's error is under half the tolerance
   and covered; a split child starts at its parent's map and eases to its own over 0.15 s (`Handover.ease`), a merge keeps the
   children easing toward the parent's map and replaces them when done; a seam split snaps (no morph).
3. A `StripMemory` per drawn stream (the walk with its blends, the stretch, the stage), stepped on the 1/30 s grid from the
   stream's start, at most 2 s of catch-up (as the rigs), so frames stay a function of time; stills (no history) unchanged.
4. Verify with this re-cut table (target: moved cells' 99th percentile under 1 px p95 at 240 Hz; switches hidden by the morph),
   `check_figure_seams.py`, and the cost in `clips --adaptive`.

The research's step C, a fixed mesh drawn on the GPU (SpriteKit warp grid or Metal, Apple frameworks only), removes the
problem and most of the cost; it is the bigger change.

## Item 4: blend a new body, spirit or slope into the walk (`e22b4d40`)

**What was wrong.** `RigPoseSource.Caches.walkingPose` answered a new body, spirit or slope (a data refresh while Home is open)
with a new rig at the phase the old one had reached, in one frame.

**What changed** (`Sources/SceneRendering/RigPoseSource.swift`, `Sources/FigureRig/FigureRigFrame.swift`):

- The new `Walk` keeps the walk shown when that walk was drawn within the last 0.25 s (`Walk.blend(from:at:)`). Both rigs
  advance, the new one starting at the phase the old one reached, and the frames mix joint by joint over **0.5 s** (the
  stretch's hand-over length) with smootherstep, each rig about its own origin (`FigureRigFrame`, as the stretch's hand-over
  mixes the player into the walk). A change during a blend blends from the blend. Outside a blend the walk draws exactly as
  before (`rig.pose()`). The same after the stretch's hand-over.
- A frame of the blend is a function of the time and of when the change came, as the phase carry-over already was.
- `SceneRendering` 3.3.0 → **3.4.0**: what Release draws changes for the half second after such a change. No fingerprint
  covers the figure; the rig's goldens are unchanged.

**Numbers** (app probe `check`, each change at 20 moments of the cycle; tracked joints: head, hip, knees, ankles, elbows,
wrists, hands; "the walks' own" = either walk alone, sampled at the same moments):

| Change | Velocity jump between 240 Hz steps: cut → blend (walks' own) | Largest move in a 30 fps frame: cut → blend (walks' own fastest) |
|---|---|---|
| Body 0 → 1 | 6,155 → 256 px/s (256) | 62.6 → 56.1 px (56.1) |
| Body 1 → 2 | 6,337 → 156 px/s (156) | 64.1 → 49.9 px (49.9) |
| Spirit Go → Steady | 4,499 → 397 px/s (421) | 67.3 → 61.6 px (61.7) |
| Spirit Steady → Care | 4,884 → 256 px/s (256) | 63.2 → 56.0 px (56.1) |
| Slope 5° → 11° | 12,653 → 256 px/s (256) | 99.0 → **61.3** px (56.5) |

Every blended change stays under the audit's 600 px/s and at the walks' own velocity changes. For body and spirit no joint
moves more in a frame than the walks' own fastest point. **The slope change does not meet that strict bound**: the feet move
onto the steeper ground (about 40 px at the swing foot) during the blend, which adds to the walk's own motion: 61.3 px against
56.5 (+8.5 %), smoothly (no velocity jump beyond the walk's). A 1 s blend lowers it to 58.9 px; the check allows 10 % for a
slope change and says so. Tests: `RigPoseSourceTests.newWalkBlendsIn` and `blendEnds` (SceneRenderingTests, type-checked on
Linux only), the same in `app-probe check` (run on Linux), `FigureRigFrameTests`.

**Media:** [`walk-body-change.gif`](../specs/ui-mocks/actions/smooth/render/walk-body-change.gif) (1.7 MB, 30 fps, Home's
picture at half its @3x size): the young walk changing to body tier 2 (older) at 0.8 s. Left, the cut (the old code path,
replayed); right, the blend.

**Not covered:** a change during the stretch's own hand-over (its blend draws the new rig directly); changes between the stage
(actions) and the walk once the trigger table is on (the research's general inertializer, item 4 "general").

## Item 1: frame pacing, a DEBUG logger (`4acc2d1d`)

The cap (`SceneAnimationClock`: `TimelineView(.animation(minimumInterval: 1/30))`) and the clock's behaviour are unchanged.
`SceneFrameLog` records, for every draw of the moving figure's `Canvas`, `CACurrentMediaTime()` and the `TimelineView` date the
pose was made for, and prints a summary every 20 s of drawing:

```
[frame-log] draws 601 over 20.0 s (30.0 fps while drawing), pauses 0, repeats 0
[frame-log] draw intervals (ms): <25 0, 25-31 0, 31-35 590, 35-45 0, 45-55 10, 55-70 0, >=70 0; mean 33.61, sd 2.18; within 2 ms of 33.3: 98.3 %
[frame-log] hitch 8.3 ms/s (intervals over 37.3 ms, their excess over 33.3 ms per second drawn)
[frame-log] date vs draw (ms): mean 0.00, sd 2.15, largest 16.67; date lag (ms) min -0.1, median 0.0, max 16.7
```

(an illustration of the format, not a measurement). The research's pass mark: 99 % of intervals within 2 ms of 33.3 ms and a
hitch rate of at most 10 ms/s. Many 50 ms intervals (with 33 ms ones between) would confirm the baseline's model that a 1/30 s
minimum interval against jittered timestamps makes frames a 60 Hz vsync late; a large "date vs draw" spread would mean the date
is not the presentation time.

**How Roger runs it.**

- Simulator: `xcrun simctl launch --console booted com.longroad.app -DVUITest homeCalibrated -DVFrameLog YES` and read the
  `[frame-log]` lines after 20 s (`-DVFrameLog 10` for every 10 s). Add `-DVFigureClip sit_idle` to measure the actions'
  frames instead of the walk's.
- Device (the case that matters, ProMotion and 60 Hz): in Xcode, Product → Scheme → Edit Scheme → Run → Arguments, add
  `-DVFrameLog YES` (and `-DVUITest homeCalibrated` if Home needs sample data), run on the phone in a Debug build, leave Home on
  screen for a minute, copy the `[frame-log]` lines from Xcode's console. Instruments' Animation Hitches over the same minute
  gives Apple's own hitch numbers to set beside them.
- Release builds contain none of it (the launch argument and Home's environment line are `#if DEBUG`; the type is inert).

The UI-test tour does not print the summary yet (it would need the app's console from XCUITest); a later step can read the same
lines from the device log.

## What Roger must decide

1. **Strip budget thresholds** (step A): coarse above 300 strips instead of the handoff's 260, so standing gestures never
   switch, at a few more strips for them (`yawn` +15 %). Keep?
2. **Steady tiles** (step B): build the design above (about twice the per-frame pose computation, 0.2–0.4 ms → 0.4–0.8 ms on
   Linux; the drawing itself unchanged) for a still figure without the 2–3 px crawl, or go straight to a GPU mesh later (the
   research's step C, and its open question 5: a little more battery for a steadier seated figure)?
3. **The walk's blend length** (item 4): 0.5 s for every change. A slope change then moves the swing foot up to 8.5 % faster
   than the walk's own fastest for a moment; 1 s halves that but mixes two cadences for longer. Keep 0.5 s?
4. **Frame pacing**: run `-DVFrameLog` on a phone (and with Instruments) in the next Mac round; whether to change the clock
   (presentation time, or a display link at the same 30 fps cap) waits for those numbers. The cap stays his call.
5. **Merging**: the SceneRendering tests added or changed here (`RigPoseSourceTests`, `SceneFrameLogTests`,
   `FigureActionsRenderingTests`, the 3.4.0 version test) were type-checked on Linux against stub SDKs, not run; the frame log
   has not run on a device. A Mac round is needed before any merge.

## How the numbers were made

- `tools/figure-rig/app-probe/run.sh shimmer [OUT.json] [--rate 240]`, `clips --adaptive`, `check` (the walk-change table),
  on Linux (Swift 6.2.4, release), young body, Steady, 5°. "Before" ran the same probe on the tree at `16e6b2f3` with the
  measuring API copied in and the old budget rule (a scratch shim, not committed).
- Media: `run.sh export-walk-change OUT.json [cut]`, `run.sh export-seated OUT.json --rate 60 --from 0.45 --to 0.75
  [--legacy-budget]` (the old rule reimplemented in the probe for the "before" side), then
  `python3 -I tools/watercolor-art/render_figure_pair.py --left … --right … --labels … --out … [--box …] [--zoom …] [--fps …]`,
  which draws her painted parts as the app does (figure_parts.draw_pose on Home's picture at @3x) and sets two runs side by
  side. Only her parts and the app's own backdrop; nothing generated.
- Tests on Linux: `tools/linux-check/run.sh --filter "FigureRigTests|VitalsCoreTests"` (green), `app-probe/run.sh check` (all
  passed, seam check: no holes, 51 and 55 doubled outline px as before), `tools/linux-check/app-typecheck/run-all.sh` (exit 0;
  the five known Linux-only UITests errors), and SceneRenderingTests' changed files type-checked with SceneRendering's sources
  against the same stub SDK.
