# The drawn-figure widget's animation: how it works now

Handoff for whoever works on the moving figure in the Home Screen widget. State of the work branch
`claude/sleepy-meitner-fcf9up` at `b528e6a1` (19 November 2026, Seattle; TestFlight 1980.2). It replaces the handoff of
14 October 2026, which taught the October sample in `examples/widget-animation-mvp/` (still there, and still the origin of the
technique; its own README explains the sample). The October handoff, with the sample's acceptance list that
[the feasibility research](../research/2026-10-22-widget-animation-feasibility.md) cites, is in git history: `git show
b528e6a1:docs/handoffs/widget-animation.md`. The day-by-day story is in [progress](../progress.md), newest first: "The flicker
on the phone: relay lanes", "Sequences", "The prototype's black box", "The motion test moves but is blurry", "The drawn widget
did not move". The fixes made after the outside review of 19 November 2026 are in `docs/reviews/2026-11-20-fixes-*.md`; where
they change what this page says (the seat and the knees, the lane cap, a master switch), update this page with them.

## What it is

- **Two widgets, Internal and Beta builds only** (compiled under `LONGROAD_FREE`, registered in `Widget/LongroadWidgetBundle.swift`):
  - "Longroad — drawn figure (prototype)" (`Widget/DrawnFigure/DrawnFigureWidget.swift`, small and medium): the Hillside
    Walker's widget with the figure drawn as one of six drawn stills of the child (D-UI-21), chosen by the entry's posture,
    energy band and `recovering` (WidgetCore's `DrawnFigureDrawing`). Where it may move, it shows a light picture (the sky as a
    plain gradient, the ground line) with the moving figure at the still's place and scale, instead of the painted scene.
  - "Longroad — motion test (MVP)" (`Widget/DrawnFigure/MotionTestWidget.swift`): sequence A on a plain sky, whatever the
    environment and the app's data, to show that the technique works on a phone.
- **Release carries none of it**: no drawing, table or `LRDrawn` font, and no widget kind (project.yml's
  `EXCLUDED_SOURCE_FILE_NAMES`; `tools/check-release-harness.sh` looks for each in the Release archive; `BuildVariantGuardTests`
  holds every use of the flag). WidgetCore, which every configuration builds, holds the pure arithmetic and the diagnostic text,
  but no font name (the outside review's W-2 is about what of it still reaches Release).
- **Who decided:** D-UI-21 (16 November 2026: AI-made frames allowed for the figure's animation, a prototype first), the widget
  animation plan ([plans/2026-11-02-widget-animation-plan.md](../plans/2026-11-02-widget-animation-plan.md), approved 4 November;
  its gate 0 skipped for the prototype at Roger's request), and Roger on 19 November 2026 (review W-3): the widget keeps
  animating, with no fallback to the still in StandBy or Low Power Mode ("w3不要停，别管低电量").

## The technique in five lines

A widget cannot run code or timers while it is on screen, but iOS redraws `Text(.timer)` by itself every second. The timer's
text ("0:07") is set in a custom font whose `liga` rule maps the two-digit seconds value to one glyph, and the glyph is a
picture (an OT-SVG PNG of the figure's ink on a transparent square tile) or nothing. A second timer set in a "shutter" font
(a full square for some seconds values, nothing for the others) masks it. Timers started at dates a fraction of a second apart
change their glyphs at different instants, so a stack of such lanes, each open only at its moments, plays a flip-book with no
timeline reload. Everything else (which drawing, when the picture changes) is the ordinary widget timeline.

**The timelines** (since 23 November 2026; Roger on 2062.2: black after a few days until the app was opened, and black for
several seconds after an install). A drawn widget never waits for the app (WidgetCore's `DrawnFigureTimeline`,
`SceneWidgetTimeline.renewedForDrawnFigure`; the prototype's `DrawnFigureTimelineProvider`, the motion test's provider):
- it asks for its next timeline within 3 h, a placeholder within 1 h, never `.never`;
- it carries a copy of the entry shown at each UTC day's start, through two days past its last entry, so no entry's timers count
  past a day;
- a timeline this kind and size has not had moving from this build within a day starts with the still (one picture, no timers)
  for 8 s, then the moving copy, so a cold start shows the drawing, not black (`DrawnFigureWarmUp`). Renewals go straight to the
  moving entries, with the same reference all day.

Before the first unlock after a restart, the store's marker is now "not readable yet" (30-minute retry), not a version mismatch
(`SceneWidgetStoreGate.unreadable`, the Hillside Walker too).

## Pitfall: black, then a box, before the first picture (26 November 2026)

**What Roger saw** (TestFlight 2153.2, right after installing and adding the drawn widget): "我会看到黑屏，然后一个方块儿，然后过几
秒才能显示正常的画面". Black, then a box, and only a few seconds later the picture.

**Why.**
- Before a widget's first timeline arrives, WidgetKit draws the entry of the provider's `placeholder(in:)`.
- It draws it under `.redacted(reason: .placeholder)`. That reason masks every image and every text into a grey block of the
  same size (SwiftUI's `RedactionReasons.placeholder`: "Text and images will be automatically masked").
- The drawn widgets' placeholder is the still in the light picture. The still is an image, so the child became a grey block.
  The diagnostic line became a bar. The Hillside Walker's painted scene is images too, so its placeholder was blocks as well.
- At night the light picture's sky is dark navy (`#232A40` to `#6B5433`), so the masked placeholder may well read as a black
  widget with a box in it. Roger looked in the evening.
- The 23 November warm-up did not help: it changes the first timeline entry, and the box comes before any timeline.
- The plain black before the box is most likely the time before the extension's first picture reaches the Home Screen: a cold
  start. Not yet measured; the request log below measures it.

**The fix.**
- Every widget's placeholder is the gallery's sample (`SceneWidgetEntry.gallery`: made up, no one's data). Its entry is marked
  `isSample`, and the view is drawn `.unredacted()` (`Widget/Views/WidgetSample.swift`, `unredactedSample(_:)`).
- The motion test draws no one's data in any entry, so it is never masked.
- Every other entry keeps the system's redaction. The caption and the diagnostic line are `.privacySensitive()` and stay hidden
  on a locked phone.
- The first picture asks for nothing slow. No store, no clip table check, no font lookup. The motion test's first seconds take
  their tile from the table alone (`DrawnFigureLoops.motionTestTile`) and ask CoreText for no font.
- Where the motion test stays still (Reduce Motion, the kill switch), it now draws the walking still, not an empty square.
- `WidgetPlaceholderGuardTests` (VitalsCoreTests, runs on Linux) fails if a widget's placeholder is not a sample drawn unredacted.

**The rule.** A widget's placeholder must look finished. Mark sample content `.unredacted()`. Never unredact a real entry.

**How to check.**
- Simulator: `tools/widget-sim-check.sh` step 4b. The UI test films 10 s after each Add Widget, a screenshot at most every
  0.25 s. `tools/widget-sim-check/first_frames.py` names each screenshot: nothing, figureless, box or picture. It fails on any
  box; on the sky and ground without the figure once the gallery's sheet has gone (1 s after the tap: a masked still on a night
  sky is too faint to count as a box); and on anything but the picture after the picture has settled (`first-frames.json`,
  `first-<tag>.png`). The time to the first picture is reported, not failed. The first Mac run calibrates it.
- The request log: each drawn widget logs every placeholder, snapshot and timeline request, with its time
  (`DrawnFigureRequestLog`; subsystem `com.longroad.app.widget`, category `drawn-figure-requests`). The simulator check saves it
  as `widget-log.txt`. On the phone, Console on the Mac shows it. The gap from the tap to the first request is the extension's
  start.
- Phone: install a new build, add each drawn widget, and watch. The first thing should be the drawing, never a grey block.
- Still open: the extension's cold start itself. It registers 313 fonts from `UIAppFonts` at launch (453 since 28 November
  2026, with the drawn packs; "The drawn packs" below). Registering them on demand
  needs a phone test first: the Home Screen, not the extension, draws the timers.

## Two lane schemes

**Since 20 November 2026 there is one** (the outside review's W-1, `docs/reviews/2026-11-20-fixes-widget.md`): the loops play on
the relay lanes too, each its drawn second twice over 2 s at 10 fps (20 lanes, 60 Texts, the pulse `LRDrawnPulse2-Regular`
every loop shares); `DrawnFigureLanes`, the exclusive lanes and the blink are gone, and the table is version 2 (loops and
sequences one `DrawnFigureLoops.Clip`). Lanes count from the start of the entry's UTC day less 60 s (the hour's before). The
moving figure has a kill switch in the beta Settings ("Moving widget figure (beta)", App Group key `LongroadDrawnFigureStill`),
read first; the motion test respects Reduce Motion and the switch; no breadcrumbs are written; the widgets' words live in
`Widget/DrawnFigure/DrawnFigureDiagnostic.swift`. The table below is how it was until then.

| | Loops (`DrawnFigureLanes`) | Sequences (`DrawnFigureSequenceLanes`) |
| --- | --- | --- |
| Plays | one second at 30 fps, repeated: `walk`, `stand`, `standYawn`, `seated`, `seatedYawn`, `knees` | L seconds at 10 fps: A `walkStopStretch` (10 s: walk, slow stop, stretch, walk) and B `tiredYawn` (6 s) |
| Used for | the seat and the knees in the prototype; any drawing whose sequence cannot play | the walking and standing drawings (A), the two yawns (B), and the motion test (A) |
| Lanes, timer Texts | 60 lanes (30 frames twice over two seconds), 180 Texts (picture and two shutters each) | F L lanes, one per frame: A 100 lanes, 300 Texts; B 60 lanes, 180 Texts |
| Open | each lane exactly 1/30 s of every two seconds; exactly one lane open at any moment | each lane two frames of every L seconds; exactly two lanes open at any moment |
| Shutter font | the blink, `LRDrawnBlink-Regular` (its square on even seconds) | a pulse, `LRDrawnPulse<L>-Regular` (its square for seconds values 0 mod L) |
| Weakness | every frame change is one lane closing as the next opens: two timers that must change in the same instant. A late one gives a blank or a double (the loops' "sometimes" flicker) | any timer may be up to one frame (100 ms) late, each on its own, and no moment is blank or shows a pose but the one due or the one before it |

**Relay lanes, in a paragraph** (`7b4ff08d`, after Roger saw TestFlight 1975.2 flicker badly). Lane i is open [(i − 1)/F,
(i + 1)/F) of every L seconds by two pulse shutters dated R + (i − 1)/F and R + (i + 1)/F − 1. Its picture timer is dated R +
i/F, so its value turns from L − 1 to 0 (mod L) at i/F, in the middle of its window, and its font draws frame i − 1 for L − 1,
frame i for 0, nothing for any other value. So lane i and lane i + 1 both draw the frame due at every moment, and each frame
change is one timer changing glyph while on screen. Two lanes draw every moment, and one or three for an instant when a timer is
late. Since 23 November 2026 every picture's alpha is binary, blue-noise dithered at the tile's pixels (`drawn_bake.py`
`resample(..., dither=True)`, `blue_noise.py`), so one, two or three copies give the same pixels. Until then the pictures were
baked with alpha 1 − sqrt(1 − a) for two copies, and a late timer's lone copy flashed lighter at the soft edges: Roger's "轻微闪烁"
on 2062.2. A moment with a late timer may still show two neighbouring poses on each other. A uniform delay of every timer
changes nothing; the bound is on how far apart two timers' changes land. The sequences' frames are drawn at 12 fps and played at
10. Since 23 November 2026 each played frame is the nearer drawn frame moved to its time by optical flow, committed in
`drawn-sequences/<name>-played/` (`generation/sequences/tools/retime.py`). Until then it was the drawn frame nearest its time,
which skipped one in six, a hitch twice a second (the review's B-39). Notes:
[reviews/2026-11-24-widget-black-and-flutter.md](../reviews/2026-11-24-widget-black-and-flutter.md).

**Which plays** (`DrawnFigureMotion`): the environment is asked first. Reduce Motion, Always-On (`isLuminanceReduced`, where the
system stops animating) and a family other than small or medium keep the still; every Home Screen style moves (full colour, and
the tinted and clear ones as a one-ink figure), StandBy and Low Power Mode included (Low Power is only named on the diagnostic
line, because the system may slow its timers). Then the bundle: the drawing's sequence if its table entry, lanes and fonts are
all there (`Sequence.isUsable`: a sequence without a pulse, or with the old 2F lanes, is refused); else the drawing's loop; else
the still, saying why. The line at the widget's bottom edge (`DrawnFigureDiagnostic`) says which ("▶ sequence: walk, stop, stretch
· full colour", "■ still: Reduce Motion is on", fonts missing, no table, a placeholder instead of the app's scene), and every drawn
entry leaves a breadcrumb in the App Group (`widget.drawnFigure.prototype` and `.motionTest`: the line, the picture, the family,
the dates), which nothing reads yet.

## Sharpness and size

The bake lays 3 tile pixels on a point of the 170 pt reference figure (`SCALE` in `drawn_bake.py`; 2 before 18 November, which
was blurry on Roger's 3x screen). A tile is drawn at most at its natural size, `edgePx / scale` points on a side, so one tile pixel
is one device pixel on a 3x phone; only smaller where there is less room (`DrawnFigureTile.edge`), and the motion test puts its
corner on the pixel grid (`snapped`).

## Files

| Where | What |
| --- | --- |
| `Sources/WidgetCore/DrawnFigureLoops.swift` | The table's model (`DrawnFigureLoops`, `Clip`), the drawings' loop and sequence names, `DrawnFigureMotion` (what plays), `DrawnFigureSequenceLanes` (the relay lanes' dates and reference), `DrawnFigureTile`. Pure, no SwiftUI |
| `Sources/WidgetCore/DrawnFigureTimeline.swift`, `SceneWidgetTimeline+DrawnFigure.swift` | The drawn widgets' timelines (23 November 2026): renewal, placeholder retry, UTC-day anchors, the cold start's still (`warmUp`) |
| `Sources/WidgetCore/DrawnFigurePrototype.swift` | The six drawings and their choice from the scene |
| `Widget/DrawnFigure/DrawnFigureDiagnostic.swift` | The widgets' names and descriptions (`DrawnFigureCopy`) and the diagnostic line's text (in WidgetCore until 20 November 2026) |
| `Widget/DrawnFigure/DrawnFigureLoopView.swift` | The SwiftUI lanes (`DrawnFigureClipView`), timer Texts masked by their shutters |
| `Widget/DrawnFigure/DrawnFigureWidget.swift` | The prototype widget, its light picture (`DrawnFigureLightScene`), the kill switch's reader, the drawings' loader, the font-registration check |
| `Widget/DrawnFigure/MotionTestWidget.swift` | The motion test widget |
| `Widget/Views/WidgetSample.swift` | `unredactedSample(_:)`: the placeholder, the gallery's sample, drawn as it is, not masked into grey blocks (26 November 2026; "Pitfall" above) |
| `Widget/DrawnFigure/drawn-loops.json`, `LRDrawn*.ttf` | The baked table and its fonts: 283 fonts, 14.87 MB on 20 November 2026 (six loops of 20, A's 100, B's 60, three pulses; A's `overheadFrames` for the timed check); 313 fonts, 14,447,312 bytes before the packs; **453 fonts, 22,721,760 bytes since 28 November 2026** (the seven drawn packs under `ages` add 140). Written by the bake, never by hand |
| `Widget/DrawnFigure/Info-Prototype.plist`, `App/Info-Prototype.plist` | Widget and app Info.plists of Internal and Beta, with every font in `UIAppFonts` (the app bundles them too since 18 November, so whichever process draws the timer finds them). Written by the bake |
| `Widget/DrawnFigure/drawn-figure.json`, `drawn-*.png`, `PROVENANCE.md` | The six stills and where each came from (four AI-made, the walking one the illustrator's own painting) |
| `SceneRendering`'s `SceneDrawnFigure`, `SceneDrawnMotionView`, `SceneDrawnLightView` | Where the still or the moving tile sits in the picture; the one-ink figure; the light picture |
| `tools/widget-bake/drawn_bake.py`, `lanes.py`, `bake.sh`, `tests/test_widget_bake.py` | The bake, its checks, the lane simulations, the tests |
| `tools/widget-bake/drawn-frames/`, `drawn-sequences/` | The drawn frames the bake reads: `loops.json` and one folder per loop; `sequences.json`, `walkStopStretch/`, `tiredYawn/`. Their notes (`NOTES.md`, `NOTES-loops2.md`) say how each was made |
| `tools/widget-bake/generation/` | The scripts that generated the frames on Replicate (Veo 3.1), committed for provenance; no token |
| `tools/widget-bake/blue_noise.py`, `blue-noise-64.txt`, `flutter_sheets.py` | The dither's thresholds (integer void-and-cluster, committed and checked); the before-and-after sheets of 23 November 2026 |
| `tools/widget-bake/generation/sequences/tools/retime.py`, `drawn-sequences/*-played/` | Sequences A and B retimed from 12 to 10 fps by optical flow (generation environment), the frames the bake plays |
| `tools/widget-sim-check.sh`, `tools/widget-sim-check/` | The simulator check (below); `memory.py`, its memory reading (step 5); `first_frames.py`, the first seconds after Add Widget (step 4b) |

## Bake

On Linux or a Mac, about 30 seconds for the loops (Python with the pinned build-time tools, in a scratch virtual environment; never
an app dependency):

```sh
tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences --install
```

It bakes the frames into fonts and the table, runs the checks (loop seams, tile bounds in small and medium, transparency against
light and dark skies with two copies laid, the fonts re-opened, the lanes simulated on the baked fonts at 1 ms steps, bytes and
decoded memory against the budget), bakes everything a second time and compares every font byte for byte, runs the bake's tests,
and with `--install` writes the fonts, the table and both Info-Prototype.plists. A first bake with a new plan must be installed
before `bake.sh` runs the tests, which read the installed table (`drawn_bake.py install <run>`). `--drawn standin` bakes a
stand-in from the walking still to try the pipeline; it is labelled as one, and the release harness refuses it in Internal and
Beta.

**To change what the figure does:** new frames into `drawn-frames/` or `drawn-sequences/` (and their JSON), rebake, install,
commit the fonts with the frames. A new sequence also needs its name in `DrawnFigureSequenceName`, the drawings that play it
(`DrawnFigureDrawing.sequence`), and the release harness and `BuildVariantGuardTests` counts.

## Checks

- **Linux, every change:** the bake's own run above (74 tests, 6 of them skipped, since the packs of 28 November 2026; 47 before); `tools/linux-check/run.sh --filter
  "WidgetCoreTests|VitalsCoreTests"` (WidgetCore itself does not build on Linux; on 19 November its drawn-figure tests ran in a
  scratch package with SceneEngine and VitalsCore); `tools/linux-check/app-typecheck/run-all.sh` for the widget and app code in
  all four configurations; `python3 -I tools/strings.py check`.
- **Mac round** (CLAUDE.md, "Build and validation"): the widget's build with 0 warnings and the release harness, which checks
  Release carries nothing of the prototype and Internal and Beta carry every font the table names, registered.
- **Simulator check, on the Mac, unattended:** `tools/widget-sim-check.sh` erases and boots its own simulator ("Longroad Widget
  Check"), builds Internal, runs `WidgetSimCheckTests` (the `Longroad Widget Check` scheme) to put both widgets on SpringBoard,
  takes 48 screenshots 0.25 s apart and counts, per widget, the distinct pictures and the changes of action
  (`tools/widget-sim-check/analyze.py`: CHANGES ACTION at two or more). `tools/widget-sim-check/timed_check.py` then checks that
  the screenshots follow the sequence's phase in order. Since 26 November 2026 it also films the first 10 s after each Add
  Widget and judges them (`first_frames.py`, step 4b: no grey box, the picture settles and stays; "Pitfall" above) and keeps the
  widget's request log. Give the script the T7's `LONGROAD_DERIVED_DATA` (CLAUDE.md). Latest
  evidence: `docs/ui-screenshots/widget-sim-7b4ff08d/` (both widgets drew the figure in every screenshot, 41 distinct pictures and
  3 changes of action each; 88 of 88 timed screenshots in phase).
- **What the simulator cannot show:** it redraws every timer in step, so it cannot show the phone's flicker, its memory limits or
  its redraw load. The phone is the only proof: TestFlight on Roger's iPhone 17 Pro, looked at by eye, with the diagnostic line
  read off the screen.

## The drawn packs (28 November 2026)

The drawn-figure prototype now plays the day's age. Each action drawn for one age is a **pack** (`middle.walk`), a clip in the
table's `ages`. One table, WidgetCore's `DrawnFigurePlays`, says which pack each state plays; with no pack, the child's drawings
play as before. Seven packs are installed: `child.run`; `middle.walk`, `middle.stand`, `middle.seat`, `middle.run`;
`old.stand`, `old.seat`. The older man's walk (3 s, 30 lanes, `LRDrawnPulse3`) is added later with one manifest entry and a
bake. A beta Settings row, "Widget clip (beta)", plays any pack on the phone.

- The hand-over and its checks: [drawn-ages.md](drawn-ages.md).
- The bake, the manifest and how to add a pack: `tools/widget-bake/drawn-ages/NOTES.md`.
- **The counts changed (28 November 2026):** 453 drawn fonts, 22,721,760 bytes (313 fonts, 14,447,312 bytes before). The
  bake's total cap, `TOTAL_FONT_BYTES_CAP`, was raised on purpose from 16,000,000 to 25,000,000 bytes on 27 November 2026
  for Roger's request to see the whole set in a test build. Each font still ships twice in Internal and Beta.

## Known limits and open items (19 November 2026)

- **Relay lanes not yet seen on a phone.** TestFlight 1980.2 carries them; until Roger has looked, the 100 ms bound is proven
  only by `lanes.simulate_sequence` (on time and with every timer up to 100 ms late, 11 runs a sequence; it fails at 150 ms) and
  by the simulator.
- **The seat and the knees still play the loop scheme** at 30 fps, whose two-timer frame changes are the loops' "sometimes"
  flicker (review W-1: bake them as two-second relay sequences at 10 fps, 20 lanes and 60 Texts).
- **Sequence A asks for 300 timer Texts a second**, more than the 180 seen working on a phone (review W-7). If A turns black or
  freezes, the fallback is a 6 s A (60 lanes, 180 Texts).
- **Memory measured on the simulator since 23 November 2026** (`tools/widget-sim-check.sh` step 5, `memory.py`): the extension's
  peak and steady footprint, four forced renders. The first reading (24 November 2026, both drawn widgets placed, 313 fonts):
  steady 46.0 MB, peak 53.8 MB, flat; the simulator's budget is now 58 MB, a regression guard (it was 24 MB, the phone's limit
  less 6 MB, until that first reading calibrated it). Not yet on a device. The bake's estimate for A (before
  that day's retime): 6.78 MB decoded once, 9.01 MB on screen with the backdrop;
  13.56 MB if a cache keeps both stored copies. A widget extension's limit is about 30 MB; the prototype's footprint was 17-26 MB
  on 18 November.
- **The fonts are bundled twice** (13.37 MB in the widget on 19 November 2026; 22.72 MB since 28 November 2026, so about
  45 MB in all; again in the Internal and Beta app) and registered by both processes
  (review W-6), and the widget checks every font's registration at start (W-5).
- **It plays all the time** the widget is on screen and allowed to move, StandBy and Low Power included (Roger's decision of 19
  November 2026); battery not yet measured (Instruments' Power Profiler: [xcode27-upgrade-and-energy.md](../release/xcode27-upgrade-and-energy.md),
  section 3). The plan's compile-time "switch, off by default" for Release does not exist yet, because nothing of it is in
  Release (review W-4 asks for a switch the Internal and Beta builds can flip).
- **Only the child is drawn.** The grown-up and the older man show the child's drawings. **Changed 28 November 2026:** the
  grown-up's walk, stand, seat and run, the older man's stand and seat, and the child's run play as drawn packs ("The drawn
  packs" below); the older man's walk is still being drawn.
- **App Review.** The technique uses `Text(.timer)` off-label; the plan's risk section covers the precedent and the fallback.
  Nothing of it is in the build submitted for review.
- **iOS 27.** Timer-text drawing and WidgetKit's renderer are undocumented behaviour a new system can change: re-check after the
  Xcode 27 upgrade (the order of checks: [xcode27-upgrade-and-energy.md](../release/xcode27-upgrade-and-energy.md), first
  section).
- **Licence.** The lane views come from the October sample, whose technique came from the MIT-licensed project
  WidgetAnimation (`examples/widget-animation-mvp/README.md`). Whether code, not only the idea, was carried over, and so whether
  the app must carry the MIT notice, is open (review W-29).
