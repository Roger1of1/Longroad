# The drawn widgets: black after days, black at the start, a slight flicker, a stutter

Written on the evening of 23 November 2026 in Seattle (24 November UTC; the file name carries the UTC date). Branch: a worktree
lane off `claude/sleepy-meitner-fcf9up` at `cbf649ee`. Internal and Beta builds only, except one fix of the Release Hillside
Walker (cause B below). Sheets for Roger beside this file, in
[2026-11-24-widget-black-and-flutter/](2026-11-24-widget-black-and-flutter/).

## What Roger saw (TestFlight 2062.2, iPhone 17 Pro, 23 November 2026)

- "会有轻微闪烁和卡顿感": a slight flicker and a stuttery feel are left.
- "过几天widget会变黑要点进去再出来才能继续": after a few days the widget turns black until he opens the app and comes back.
- Later the same day, from the medium motion test's probe: "faded肉眼可见闪，plain看起来挺稳定". The seated loop inside
  `.mask { }.opacity()` flickers visibly; the bare one looks steady. **Confirmed:** the group effect was the prototype's flicker.
  It has been removed since `63f4ba13` (the fade is now a veil of the backdrop). The probe has done its job and is replaced
  (part 3).
- Also: "小号组件好很多" (the small widgets are much better), but "一开始下载进去会黑屏，卡住好几秒才正常": right after an install
  or update, or after adding a widget, each drawn widget is black and stuck for several seconds before it starts.

## 1. Black (after days, and at the start): each cause

| | Cause | Verdict | Evidence | Fix |
| --- | --- | --- | --- | --- |
| A | **The timeline waited for the app.** The prototype rode the Hillside Walker's timeline. Every placeholder there is `.never`: no snapshot, a version mismatch, an expired snapshot (after the next 04:00 without a new snapshot), and the lock. From then on the widget never asked again. An entry the system could no longer draw (an evicted render, a re-render on a change of appearance, a render ended for memory) stayed black until the app reloaded the timelines, which is exactly "open the app and come back". | **Confirmed** (code) | `SceneWidgetPlanner.staleTimeline` and `sessionWithoutSceneTimeline` return `.never`; so does `SceneWidgetTimeline.placeholder`'s default. `SceneTimelineProvider` passes it on; the app reloads only when it writes a snapshot or a setting changes (`WidgetCenterReloader`). | `DrawnFigureTimeline` and `SceneWidgetTimeline.renewedForDrawnFigure` (WidgetCore) and the prototype's own `DrawnFigureTimelineProvider`. The next timeline is asked for within 3 h, or within 1 h for a placeholder, and never `.never`: about 8 timelines a day, well inside WidgetKit's 40-70. The motion test is renewed within 3 h (was 6 h). The Release Hillside Walker's policy is unchanged. |
| B | **Before the first unlock after a restart** (an iOS update restarts the phone overnight), the store's schema marker cannot be read: its folder is Data Protection class C. The gate took the failed read for a **version mismatch**: "Open Longroad to finish updating", `.never`, until the app ran. This hits the Hillside Walker in Release too. | **Confirmed** (code; Apple's class C semantics) | `SceneWidgetStoreGate.evaluate`: `canOpen` false (its read throws), the marker exists, so `.mismatch`. `VitalsStoreLocation.storeProtection` is `.completeUntilFirstUserAuthentication`. | A marker that exists but cannot be read is `.unreadable`. The loader answers it as the store not readable yet: the "unavailable" placeholder, asked again in 30 min. A malformed marker is still a mismatch. Tests: `SceneWidgetLoaderTests` (`unreadableMarkerRetries`, and a folder in the marker's place in `gateFromMarker`). |
| C | **One entry lived for days.** A placeholder's entry was never replaced, and its lanes count from the start of its UTC day less 60 s, so its timers read "49:12:07", "100:00:00", and so on. | **Ruled out** as a cause of black; **bounded anyway** | `lanes.check_timer_tail` (in every bake): for every value to 3 h, every 7 s to 50 h and every 997 s to 1,000 h, the line's last glyph is its seconds pair's picture, at most 9 glyphs, all one advance. A UTC midnight inside one entry changes nothing: the reference is fixed per entry, and the phase is the seconds value mod L, with L dividing 60. Apple documents hours past 24 for `.timer` ("36:59:01"); only the phone shows that iOS keeps doing so after 100 h. | Every drawn timeline carries a copy of the entry shown at each UTC day's start, through two days past its last entry. No entry's timers count past 24 h 1 min (tests: `DrawnFigureTimelineTests.anchors`). |
| D | **Memory** (a widget extension is ended above about 30 MB, and an ended render shows black). | **Not confirmed, not ruled out**: measured from now on | What a render decodes and keeps (code): the 283 (now 313) fonts registered from `UIAppFonts` at launch. The first render created CoreText fonts for a sample of **every** clip (up to 32), now only for the clip on screen. A still, when drawn, is kept for the process's life (six at most, 0.45-0.75 MB each). The Hillside Walker's painted art (`NSCache`, freed under pressure) and its figure bodies (one set per body, three bodies at most, about 0.7 MB each) live in the **same process** when both widgets are placed. Nothing in our code grows without bound; CoreText's and WidgetKit's own caches cannot be read on Linux. | `tools/widget-sim-check.sh` step 5 (`tools/widget-sim-check/memory.py`) reads the widget extension's footprint and lifetime peak on the Mac host (`vmmap --summary`). It samples after placing, before and after filming, and after 4 renders it forces (the appearance dark and light, two readings each). It reports peak, steady and growth, and **fails above 24 MB**: the phone's limit of about 30 MB less 6 MB, because the simulator is not the phone and the painted Hillside Walker shares the process. The 18 November device reading was 17-26 MB. Growth over 2 MB across the renders is reported, not failed. |
| E | **A crash or a thrown error** in the provider or the views. | **Ruled out** (code) | No `fatalError`, `precondition`, `try!` or force-unwrap in `Widget/` or the drawn WidgetCore and SceneRendering files. Every thrown error in the loader becomes a placeholder; the views read optionals. | None needed. |
| F | **A cold start draws black for several seconds** (just installed, updated or added). The first render of a moving entry is the heaviest thing the extension does: 283 fonts are registered, every clip's sample fonts are created, and 60 to 300 timer texts in picture fonts are laid out before anything shows. | **Confirmed** (Roger, 23 November) | His report; the costs above (code). | A timeline that this widget kind and size has not had moving from this build within a day and a renewal starts with **the still**: one PNG, no timers, in the same light picture and at the clip's place. A copy that moves follows **8 s** later (`DrawnFigureTimeline.warmUp`, `movingFrom`), so the system has the still on screen while it prepares the moving entry. The gallery and the placeholder draw the still. The mark lives in the extension's own defaults (`DrawnFigureWarmUp`: build and time, per kind and size). A **renewal goes straight to the moving entries**, whose lanes count from the same reference all day, so nothing restarts. Fonts are checked only for the clip about to play. The diagnostic line says "■ still: starting, moves in a moment". W-3 stands: only these first seconds are still. |

Not done here: registering the fonts on demand instead of all 313 from `UIAppFonts` at launch. That is the larger cold-start cost
left; whether the process that draws the timers then finds them is unknown, so it needs a phone test first.

## 2. The slight flicker: idempotent copies

The relay lanes draw every frame through two lanes. The pictures were baked with alpha 1 − √(1 − a), so that two copies give the
drawn alpha. Measured on the committed frames: **14-18 % of the ink's pixels are partly transparent** (edges, hair, scarf, washes).
A lone copy (one timer late, for an instant) differed from two on 14-17 % of the ink's pixels: **up to 57 levels** on the light
sky, 21-23 on average over those pixels. Three copies differed by up to 35.

**Fix:** every picture's alpha is now binary, dithered at the tile's own 3x pixels by a 64 x 64 blue-noise threshold map
(`tools/widget-bake/blue_noise.py`: Ulichney's void-and-cluster in integer arithmetic, committed as `blue-noise-64.txt` and
regenerated and compared by the tests). Every pixel kept is in the drawn colour. **1, 2 or 3 copies give identical pixels**
(delta 0 in every clip). Over any 8 x 8 block the kept share stays within 4.5-8.3 % of the drawn coverage (mean 0.6-0.8 %), so at
460 ppi the edges still read soft.

New checks in every bake: `check_dither` (binary alpha, kept colour exact, block coverage, copies alike), and
`lanes.simulate_sequence(..., pictures=)` (`copies_alike`), which reads every picture back from the fonts and fails unless 1, 2
and 3 copies match. Sheet: [flutter.png](2026-11-24-widget-black-and-flutter/flutter.png): soft edges enlarged 4x, before (1, 2,
3 copies differ) and after (identical).

## 3. The stutter

**(a) 12 fps drawn, 10 fps played.** The nearest drawn frame skipped one in six (drawn frames 3, 9, 15, ... never shown): a hitch
twice a second. In sequence A's walk, the step at a skipped frame was **1.52x** the others (`steps.json`).

- **Tried and not used:** blending the two nearest frames in premultiplied RGBA. The step evened out (0.92x), but two poses laid
  together show two half-transparent legs at every stride, and the frame is sharp only every fifth frame: a pulse twice a
  second. The walk loop's lane had found the same in November (`drawn-frames/NOTES.md`: "double feet and ghost legs").
- **Used:** motion-compensated retiming, the method the walk loop was made with. Each played frame is the nearer drawn frame,
  moved to its time along its own optical flow (OpenCV DIS, alpha-weighted smoothing), by at most 0.4 of a drawn frame. The
  tool is `tools/widget-bake/generation/sequences/tools/retime.py --install`, run once in the generation environment, which is
  not bit-identical across machines; the bake reads the committed result, so it stays byte-reproducible anywhere. Step at a
  skipped frame: **1.12x**, with no ghosts. Results:
  - A: 80 of 100 frames moved. B: 48 of 60.
  - Committed in `tools/widget-bake/drawn-sequences/walkStopStretch-played/` and `tiredYawn-played/`, with `retime.json`:
    **+16 MB of PNG** in the repository (review D-14's weight).
  - The unmoved frames are the drawn ones.
  - Lane counts and lengths are unchanged: A 100 lanes, B 60.
- Sheet: [cadence.png](2026-11-24-widget-black-and-flutter/cadence.png), the first 1.4 s of A's legs in three rows: nearest,
  blend, flow.

**(b) The loops** stay at 10 fps (frames 0, 3, ..., 27 of their 30). The **15 fps seated loop** is baked as a probe
(`probes.seated15` in the table, WidgetCore's `DrawnFigureProbeName`):
- frames 0, 2, ..., 28, twice; 30 lanes, 90 timers;
- fonts `LRDrawnProbeSeated<n>-Regular`, the loops' pulse;
- simulated as every clip is: a lag of up to 66.7 ms is tolerated (it fails at 100 ms).

The medium motion test now shows the seated loop at 10 fps and at 15 fps side by side, labelled "10 fps" and "15 fps". This
replaces the plain/faded probe.

## Sizes

313 fonts, **14.45 MB** (was 283 and 14.87 MB): dithered alpha compresses better than soft alpha, and that pays for the probe's 30
fonts (1.65 MB). Under the 16 MB cap; carried twice in Internal and Beta (widget and app). On screen at most 8.87 MB (A with the
backdrop), against spec 11.6's 15 MB. Per clip: `Widget/DrawnFigure/PROVENANCE.md`, "What is installed now".

## Checks on Linux (this lane)

- `bake.sh --drawn ... --install`, run three times. Each run bakes twice: 313 fonts and the table, **0 differ**. Installed byte for
  byte (`installed`). Every check of every clip passes, `dither` and the copies among them. Bake tests: 65 (59 run, 6 skipped:
  the rig's controls).
- `blue_noise.py --check`: the committed matrix is what the generator makes.
- The widget-sim-check suites all pass: analyze 19, names 3, timed check 13, memory 7, script 16. The script runs end to end on
  stand-ins: memory within budget passes; over budget exits 3 with the reason; nothing found is "not measured".
- WidgetCore's drawn-figure tests in a scratch package with SceneEngine and VitalsCore (`figureEnergyBand` stubbed): 17 of 17,
  the new timeline arithmetic and the probe table among them. The tests that use `SceneWidgetTimeline` are type-checked only.
- `linux-check/run.sh --filter "BuildVariantGuardTests|ReleaseHarness"`: 13 tests passed, both Python suites passed, no slow
  type-check.
- `app-typecheck/run-all.sh`: every unit clean except `LongroadUITests`' 6 known stub errors. Two findings were fixed and their
  units rerun clean:
  - a Double literal in the new test;
  - the motion test's `kind` made `nonisolated`, for its provider, which is not on the main actor.
- `strings.py check` clean; `bash -n` and shellcheck clean on `widget-sim-check.sh`.
- Commits `3447e7fa` (the bake, the frames, the fonts) and `70c30a96` (the widgets, the gate, the memory reading).

## What the Mac round must run and look at

1. On the work branch with this lane merged:
   `cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/mac-close-out.sh --skip-replay`.
   Look at:
   - the four builds at 0 warnings;
   - the release harness: 313 fonts in the Internal and Beta widget and app, each registered; none in Release;
   - `WidgetCoreTests` (new: `DrawnFigureTimelineTests`, the loader's `unreadableMarkerRetries`);
   - `BuildVariantGuardTests`.
2. `LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" tools/widget-sim-check.sh`, then
   `python3 -I tools/widget-sim-check/timed_check.py --out <run folder>/timed --run <run folder>`. Look at:
   - the last lines `VERDICT ... MEMORY ...` and `CHECK PASSED`;
   - `memory.json`: peak, steady, the eight render readings and whether they grow. **The first run calibrates the budget.**
     "Not measured" means no `LongroadWidget` process was alive when sampled: say so and look at `memory-samples.jsonl`. If the
     peak is over 24 MB, note how much the Hillside Walker alone takes before changing anything;
   - the timed check IN ORDER: sequence A's arms overhead are still frames 51-66;
   - the motion test (medium) in the UI test's step screenshots: "10 fps" and "15 fps" under the two seated figures;
   - a screenshot within the first seconds after placing should show the still, then the moving widget.
3. A Beta build for Roger.

## What only the phone can confirm

- **The flicker:** is it gone? Watch the edges and the scarf of the seated loop and of the walk.
- **10 vs 15 fps** (medium motion test): is 15 smoother, and as steady? If yes, the next step is the loops at 15 fps: 30 lanes
  each, 6 x 30 more fonts, about +10 MB, over the 16 MB cap. That is a decision for Roger.
- **The stutter:** does A's walk read even now?
- **Cold start:** right after installing the build, and after adding a widget, does each drawn widget show the drawing at once
  and start moving within about 10 s, never black?
- **After days:** does the widget stay alive without opening the app? The renewal is every 3 h. Also after a restart, before
  unlocking.
- **Memory on the device:** Xcode's debug gauge or Instruments, attached to the widget extension. Battery stays unmeasured.
