# The drawn-figure widget's animation, until 26 December 2026

> **The widget this page describes is gone.** Since 26 December 2026 (D-UI-31) the Home Screen widget is a picture without a word in which
> he lives: [living-widget.md](living-widget.md) says how it works, and is the way in. What still holds here is what the phone taught about
> timer fonts (relay lanes, binary alpha, nothing that holds the lanes together, a timeline that never waits for the app) and the emergency
> stop with its build condition `LONGROAD_STILL_WIDGET`. The files, clips, bakes, words and checks named below left with that widget.
> And since 28 December 2026 (D-UI-34) every build has the moving widget, the App Store build too, in the drawn widget's kind: what this page
> says of "none in the public build", of `LONGROAD_FREE` and of the two Info-Prototype.plists is history.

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

- **Three widgets, none in the public build** (registered in `Widget/LongroadWidgetBundle.swift`): the drawn figure's in the
  Internal and Beta builds (compiled under `LONGROAD_FREE`), its motion test in the Internal build alone since 17 December 2026
  (`LONGROAD_MOTION_TEST` on top of `LONGROAD_FREE`, project.yml), and beside it since 25 December 2026 the words test.
  - The drawn figure's widget (`Widget/DrawnFigure/DrawnFigureWidget.swift`, small and medium), in the gallery "Hillside
    Walker" / "山坡小人" since 18 December 2026 (until then "Longroad — drawn figure (prototype)"; the next bullet): the
    Hillside Walker's widget with the figure drawn as one of six drawn stills of the child (D-UI-21), chosen by the entry's
    posture, energy band and `recovering` (WidgetCore's `DrawnFigureDrawing`). Where it may move, it shows a light picture
    (since 4 December 2026 the painted scene's sky, hill, line and sky's piece, each one plain picture; until then a plain
    gradient and the line) with the moving figure at the still's place and scale, bent to the slope, instead of the painted
    scene.
  - "Longroad — motion test (MVP)" (`Widget/DrawnFigure/MotionTestWidget.swift`): sequence A on a plain sky, whatever the
    environment and the app's data, to show that the technique works on a phone. A test widget: in Beta too until 17 December
    2026, when Roger asked for a gallery with only the finished widgets ("把多余的widget删掉就只剩下成品"). It stays where
    tests run: `tools/widget-sim-check.sh` builds Internal and films it beside the prototype, and a failed check still tells
    the technique from the prototype's gating. To look at it on a phone, install the Internal build (scheme `Longroad
    Internal`). Its probe's 30 fonts (`LRDrawnProbeSeated*`, 1.63 MB in the widget and again in the app) still ship in Beta,
    unused there: taking them out needs a second widget Info.plist and a harness rule of its own, not done.
  - "Longroad — words test (MVP)" (`Widget/DrawnFigure/WordsTestWidget.swift`): the drawn widget itself over a made-up morning,
    the same one at any hour, to try the words and the touch. A simulator, or a phone before its first night, has nothing to
    say, and a sample may never stand in the real widget.
- **One Hillside Walker on the Home Screen (18 December 2026).** Roger, asked which of the two widgets is the finished one:
  "只留会动的". In the Internal and Beta builds the drawn widget is the Hillside Walker's Home Screen widget:
  - it shows the Hillside Walker's own name in the gallery (`WidgetCopy.displayName`), and its own name and sentence are gone
    (`DrawnFigureCopy` was removed). Since 25 December 2026 it has a sentence of its own again, about what it does
    (`WidgetFacts.galleryDescription`: "Your recovery and energy in one moving picture. Tap for more.");
  - the painted scene's widget (`SceneWidget`) offers only its three Lock Screen sizes there (`SceneWidget.families` under
    `LONGROAD_FREE`), so the Home Screen gallery, and StandBy, have one Hillside Walker, the one that moves. Release keeps all
    five sizes on the painted scene's widget; `BuildVariantGuardTests.hillsideWalkerSizesByBuild` holds both lists;
  - both kinds stay as they are. So a drawn widget already on a Home Screen stays where it is through the update, and a
    still Hillside Walker in a small or medium size loses its size: it goes blank or disappears, and is removed by hand
    (the tester guide says so). What iOS does with it was not tried on a device;
  - the word "prototype" stays in names nobody is shown: the kind (`com.longroad.app.widget.drawn-prototype`, a stored name),
    the simulator check's tag and file names (`prototype`), `DrawnFigureDiagnostic.Subject.prototype`, the app's
    `DrawnFigureStopwatchFile.prototypeKind`, the Info.plists' file names;
  - **left for the day the drawn figure goes public:** which kind draws the public build's Home Screen sizes. Keeping this
    split (the drawn kind for the Home Screen, the scene kind for the Lock Screen) changes nothing on testers' phones, and the
    public kind's string then says "prototype", which nobody sees. Letting the scene kind draw the moving figure itself (one
    kind, as the public build has always had) empties every drawn widget placed until then, once. No public user is affected
    either way while the app is in TestFlight only.
- **Release carries none of it**: no drawing, table or `LRDrawn` font, and no widget kind (project.yml's
  `EXCLUDED_SOURCE_FILE_NAMES`; `tools/check-release-harness.sh` looks for each in the Release archive, and for the motion
  test's type and name in the Beta archive too; `BuildVariantGuardTests`
  holds every use of the flags). WidgetCore, which every configuration builds, holds the pure arithmetic and the diagnostic text,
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
- a timeline this kind and size has not had moving from this build within a day starts with a still (one picture, no timers),
  then the moving copy, so a cold start shows the drawing, not black (`DrawnFigureWarmUp`). Since 27 November 2026 the still
  lasts 1 s, not 8, and it is the clip's own first frame (`DrawnFigureStartFrame`; "Pitfall: a warm-up must look like the first
  frame" below). Renewals go straight to the moving entries, with the same reference all day.

Before the first unlock after a restart, the store's marker is now "not readable yet" (30-minute retry), not a version mismatch
(`SceneWidgetStoreGate.unreadable`, the Hillside Walker too).

## The words in the sky, and the touch (25 December 2026)

Three people who had never seen the app were shown the widget alone: "a sticker". So it says something now (D-UI-25; plan
[2026-12-24-clear-first-minute.md](../plans/2026-12-24-clear-first-minute.md), sections 3.8 and 3.13).

- **At rest one line** stands along the top: last night until eleven o'clock ("Slept 5h 50m, so you look old"), then the day's
  sentence in Home's words. Under it (medium: beside it) "Tap for more", until three touches were answered. While a focus session runs the
  line is the session's ("Focus until 10:22 AM"), and a touch leaves it.
- **One touch, ten seconds.** On him or on the line: the line becomes the person's number beside their usual ("Slept 5h 50m, usually
  7h 36m"; on an easy day the hill asks for, the Recovery page's headline, "Your body needs more rest": no per cent on the Home Screen, D-UI-28),
  "Medium energy" stands by the sky's piece, "7-night recovery: low" in the hill. A touch anywhere else opens the app. While
  the answer stands there is no control, and a touch anywhere opens the app on the page of what the line at rest was about
  (`longroad://scene?answer=recovery`; until D-UI-29, later on 25 December 2026, on Home's own answer; gone with the widget's words on 26 December).
- **What says it.** `WidgetFacts` (pure; the words in `WidgetFacts+Copy.swift`) reads the entry's picture and nothing else: the numbers
  travel with it (`SceneParameters.readout`), so the widget can never name a state it does not draw. `SceneWidgetTimeline.withWords` puts
  the words into the entries and adds **at most two** (the end of the morning, the end of an answer), each only where the words change.
- **Where it stands.** `SceneLineBand` (the line) and `SceneLinePlaces` (the two words, the finger's places) are pure and worked out
  from the layout the picture is drawn from. `SceneLinePlacesTests` holds every room clear of him, the sky's piece, the ground line, the
  other words and the edge, on every slope and size, at forty places on the road. To see it: `tools/watercolor-art/render_widget_words.py`.
- **The view** (`DrawnFigureWords`) lies over the picture as a sibling in one stack: plain texts and two clear controls. **It never holds
  the picture, and nothing round it does** (no mask, opacity, blend or group: `WidgetWordsGuardTests`), because the clip is up to a
  hundred timer texts, and whatever held them made them flicker or drew a black box.
- **The control over him is a `Toggle` that is always off.** WidgetKit draws a toggle's two states ahead, so the answer comes with the
  finger and not with the next timeline. `DrawnFigureWords.chosen` is the one constant that puts a `Button` in its place, whose answer
  comes when the new timeline does. Under the line lies such a button too, for a phone that keeps the toggle's touches to its frame.
- **The touch is stored** as one App Group value, `widget.tap` (`WidgetTap`: the size, the time, how many were answered). A second touch
  while the answer stands changes nothing. Delete All Data clears it.
- **VoiceOver** hears one button, "What the picture says", then the picture. The button's value is the line and the whole answer
  (`WidgetLine.spoken`), because the answer stands for ten seconds only. Where the system hides private content (a locked phone) no word
  is drawn.
- **To try it without a night:** the Internal build's "Longroad — words test (MVP)". Its small size has the toggle and its medium size
  the button, so one build tries both on a phone. `tools/widget-sim-check.sh` touches the small one.
- **A cost to know:** the words add no font, no picture and no timer. An entry that is about to answer holds the texts of both states.

**If the phone shows a fault,** in this order: the button instead of the toggle (`DrawnFigureWords.chosen`); no control at all
(`WidgetLine.answer` nil: the line alone, and every touch opens the app); a build whose widget does not move (next section).

## A build whose widget does not move (`LONGROAD_STILL_WIDGET`, 25 December 2026)

For the day App Review objects to how the widget moves, or a new iOS breaks it for everyone. The widget then shows one frame of his
clip, held still in the same light picture, with the same words and the same touch. No timer is drawn anywhere in it.

1. In `project.yml`, under `SWIFT_ACTIVE_COMPILATION_CONDITIONS`, write the flag after the others on Release's line and on Beta's alike
   (`LONGROAD_STILL_WIDGET`, `LONGROAD_FREE LONGROAD_STILL_WIDGET`): the two may differ in the purchase alone (D-UI-34), and a guard says so.
2. The type-check on Linux names the same flags, and `BuildVariantGuardTests` compares the two: add `-D LONGROAD_STILL_WIDGET` to those
   configurations' lines in `tools/linux-check/app-typecheck/typecheck.sh`, `silcheck.sh` and `needles.sh`.
3. `BuildVariantGuardTests.stillWidgetBuild` says that no configuration sets the flag today: change its expectation with it.
4. Generate the project, build and upload as always.

What changes by itself: `DrawnFigureMotionSwitch.isOff` is always true, Settings has no "Moving widget" row, and the gallery's sentence
no longer says that the picture moves. The fonts stay in the bundle: his still is one glyph of one of them. On one phone alone the same
is done in Settings, "Moving widget", without a new build.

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

## Pitfall: a warm-up must look like the first frame (27 November 2026)

**What Roger saw** (TestFlight 2171.2 on his iPhone 17 Pro, right after adding both drawn widgets). The picture came at once
(the 26 November fix). Then both widgets stood still for a long, unpredictable time. The motion test began to move after a
while, the prototype only later. When each began, the figure jumped to another pose and place. His words:
"主要是想要杜绝，就是用户刚一打开小组件的时候，这种就是要等半天的这种落差感……要保证这个打开的体验要丝滑".

**Why.**
- **Once the placeholder was fixed, the 8 s were only waiting.** The 23 November warm-up held the still for 8 s to cover a black
  start. Since 26 November the placeholder is the finished, unredacted picture, so there was no black left to cover. The 8 s
  were dead time on every add, restart into a new build and update.
- **The still was another drawing.** The prototype's still was the illustrator's painted still of the drawing
  (`DrawnFigureArt.stillMotion`), the motion test's the walking still at the clip's tile. Neither is any frame of the clip. So
  when the moving entry came, the pose and the place changed at once: a visible switch, however late or early it came.
- **On the phone the moving entry came much later than 8 s.** Not yet known why: the extension's cold start (313 fonts
  registered from `UIAppFonts`), the heavy moving entry (sequence A asks for 300 timer texts), or WidgetKit drawing the next
  entry late. Nobody had measured it on a device. The stopwatch below measures it.

**The fix.**
- `DrawnFigureTimeline.warmUp` is 1 s. The still-first entry stays: it gives the system one cheap, real picture to show while it
  renders the moving one.
- The still is the clip's first frame: the frame the moving entry shows at its own date (WidgetCore's `DrawnFigureStartFrame`,
  `DrawnFigureLoops.Clip.startFrame(at:)`). It is drawn statically, as one glyph in one font, at exactly the place, size and
  scale the clip view uses (the prototype: `DrawnFigureArt.firstFrameMotion`, placed by the same `placed(_:content:)` as the
  clip; the motion test: the same tile and placement, `MotionTestLoop`). No timer, no shutter, no other font asked about.
- **Which glyph and font.** The moving entry's lanes count from R = `DrawnFigureSequenceLanes.reference(for:)` of its date d.
  At d the frame due is k = `frameDue(fps:seconds:at: d)`. The two lanes open at d are k and k + 1:
  - lane k's picture timer (dated R + k/F) shows a seconds value 0 mod L, which its font draws as frame k, its own;
  - lane k + 1's (dated R + (k + 1)/F) shows L − 1 mod L, which its font draws as frame k, the one before its own;
  - both lanes' shutters show their full square.
  So the still is the plain text "0:00" in lane k's font (`LRDrawnWalkStopStretch<k>-Regular` for sequence A), twice. Its "00" is the
  font's `liga` pair for a value 0 mod every L, which draws frame k. The "0" and ":" are empty glyphs, and every glyph is one tile
  wide, so only the last lands in the slot, as a timer's seconds pair does. The view is the lanes' own glyph view
  (`DrawnFigureGlyph`, now taking a plain text too), so the layout is the same code.
- **Why the switch is invisible.** Lane k's frame k and lane k + 1's are the same PNG (the bake crops each frame once), with
  binary alpha (blue-noise dithered since 23 November). The still lays that glyph twice, one copy on the other
  (`DrawnFigureStartFrame.copies`), as the two open lanes do, so it composites alike even where a smaller widget scales the tile
  and its edges are resampled. The first frame of the moving entry is therefore pixel for pixel the still, and the next change
  is the clip's next frame. `InstalledFirstFrames` in tools/widget-bake/tests/test_widget_bake.py checks both on every installed clip and every
  frame; `DrawnFigureStartFrameTests` checks the arithmetic (Linux). Shown late, the moving entry starts where the clip is due
  then, as dropped frames would.
- Which clip: the prototype's drawing's sequence where the table has one, else its loop (`DrawnFigureLoops.startClip(for:)`, the
  table alone); the motion test's sequence A, else the walk loop (`motionTestTile`). The frame's date is the moving entry's
  (`DrawnFigureEntry.movesAt`, `MotionTestEntry.movesAt`). The placeholder and a snapshot, which no moving entry follows, take
  their own date plus 1 s (`DrawnFigureTimeline.firstFrameDate`): where the timeline asked for right after them will start.
- **Fallbacks.** Where the table has no clip, or that one font is not registered (one CoreText lookup per font and process, a
  fault logged), today's stills are drawn. The kill switch, Reduce Motion and Always-On keep their own stills as before. The
  diagnostic line says `■ first frame: moves in a moment` for the first frame, `■ still: starting, moves in a moment` for a
  fallback.
- The medium motion test's probes still appear only when the clip moves (they ask their own fonts).

**The rule.** A warm-up is a frame of what follows, never another picture. When the reason for a wait goes away, remove the wait.
(Since 30 December 2026 there is no warm-up at all: the next pitfall.)

**How to check.**
- Linux: `DrawnFigureStartFrameTests` (WidgetCoreTests, which now builds on Linux), `InstalledFirstFrames` (the bake's tests).
- Simulator: `tools/widget-sim-check.sh`, step 4b (the first 10 s after Add Widget, `first_frames.py`) and the 15 s film: the
  picture settles at once and stays, and the clip moves.
- Phone: add each drawn widget and watch the first seconds; then read the stopwatch below.

## Pitfall: a first entry that stands still may stand there for good (30 December 2026)

**What Roger saw** (Beta 2905.2 on the iPhone 17 Pro, 29 December): the Hillside Walker stood completely still, for hours.

**What the builds say, side by side.** WidgetKit has to do two things for him to move: draw the timeline, and later put up the entry that
moves. Every build whose first entry was a still picture needed the second one too, and the phone was slow to do it, or never did:

| build | first entry | the entry that moves | on the phone |
| --- | --- | --- | --- |
| 1970.2, 2062.2 (18 to 23 November) | moves | the same | walked within seconds (a short black start, the placeholder of that time) |
| 2171.2 (27 November) | 8 s still | 300 texts, 38 MB | stood for a long, unpredictable time ("要等半天"), then moved |
| 2343.2 (18 December) | 1 s still | at most 138 texts, 14 MB; about 1,000 texts a timeline | moved |
| 2905.2 (29 December) | 1 s still | up to 297 texts, 56 MB; 2,444 to 2,981 a timeline | stood still |

**The rules since.**
- **The first entry moves** (`DrawnFigureLife`, `DrawnFigureTimeline`: `warmUp`, `startsStill` and `movingFrom` are gone). The placeholder is a
  finished picture, so no still entry has anything to cover.
- **The first timeline is the lightest there is,** him walking and nothing else, and the next ones climb with each one drawn to its end
  ([living-widget.md](living-widget.md), "What the phone said": the weights, the limits of one entry, what is left out for now).
- **A limit is what a phone has been seen to move,** not what the arithmetic allows. The 60 MB an entry was allowed from 26 to 29 December came
  from no phone.

## The stopwatch: how long the widgets take, on the phone (27 November 2026)

The Internal widget extension records its first moments; the app shows them. No cable and no Console. (Until 25 December 2026 the
Beta did too. It is a tester's tool, so the Beta writes nothing now and removes the file an earlier build left.)

- **What is recorded** (SceneRendering's `DrawnFigureStopwatch`, written by
  `Widget/DrawnFigure/DrawnFigureStopwatchLog.swift`):
  - the first time the extension's code ran in this launch (the widget bundle made), written with the process's first
    drawn-widget event;
  - each placeholder, snapshot (gallery or live) and timeline a drawn widget was asked for, when the provider answered and how
    long it took; a timeline's entry count and whether it starts still;
  - each entry drawn (the entry view's `body`, which runs in the extension when WidgetKit archives an entry), once per entry:
    its first frame, a still or moving, and how many ms after (or before) its date. An entry drawn more than a minute ahead of
    its date is left out;
  - since 28 November 2026, for an entry that showed a drawn pack picked in Settings' "Widget clip (beta)", that pack (the
    optional field `clip`, `middle.walk`; the page reads "Picked in Settings: Grown-up · Walk", "设置里选的：大人 · 走路"), so a
    start of each picked pack can be read apart. Never the day's own choice: its name would say the day's age and state. The
    record's version is unchanged; a record written before reads with no pack.
- **What is not:** health data, state words, the diagnostic line, anything the person entered (but the beta pick above). Only
  event kinds, the widget's kind and size, the build and times. The times are the process's own (`Date()`), stored in the
  record: no file date and no defaults are read, so no required-reason API is added (the privacy manifests are unchanged).
- **Where:** `Library/Caches/drawn-figure-stopwatch.json` in the App Group container, the latest 60 events. Delete All Data
  removes it (`DrawnFigure.clearWidgetStopwatch`). Release has none of it: the file's name, the writer and the page are
  Release-only needles of `tools/check-release-harness.sh`.
- **How to read it on the phone:** in the Internal app, Settings, "Scene & focus", **Widget start times (beta)** ("组件
  启动计时（测试版）"). The page shows each drawn widget's latest start (`DrawnFigureStopwatch.latestStart`): its build, then one
  line a step, the time in ms since the first step, what it was, its size and its numbers. A start is a sequence that begins
  with the extension's launch or a placeholder, or holds a timeline that starts still; a request more than 10 s after the
  widget's previous event (the gallery browsed a while, a renewal) begins a new sequence, a late-drawn entry never does.
- **Reading a start.** "Extension started" is the zero when the record has it; the time before it (the system launching the
  process, and wherever the 313 fonts' registration falls; 453 with the packs since 28 November 2026) is not seen, nor the moment of the tap. From it to the first
  request is the extension's own start; "Timeline · took N ms" is the provider. "Drawn: first frame" should come at once;
  "Drawn: moving · N ms after its time" is when the extension made the moving entry, against its date a second after the
  timeline. Not recorded: when the Home Screen showed an entry. If the moving entry is made on time and the phone still shows
  it late, the delay is the system's drawing of it, not the extension's. An entry made before its date (a negative "before its
  time") means WidgetKit archived it ahead, as it may with a timeline's later entries.

## Two lane schemes

**Since 20 November 2026 there is one** (the outside review's W-1, `docs/reviews/2026-11-20-fixes-widget.md`): the loops play on
the relay lanes too, each its drawn second twice over 2 s at 10 fps (20 lanes, 60 Texts, the pulse `LRDrawnPulse2-Regular`
every loop shares); `DrawnFigureLanes`, the exclusive lanes and the blink are gone, and the table is version 2 (loops and
sequences one `DrawnFigureLoops.Clip`). Lanes count from the start of the entry's UTC day less 60 s (the hour's before). The
moving figure has a kill switch in Settings ("Moving widget"; "Moving widget figure (beta)" until 25 December 2026; App Group key
`LongroadDrawnFigureStill`),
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
the still, saying why. A line (`DrawnFigureDiagnostic`) says which ("▶ sequence: walk, stop, stretch · full colour", "■ still:
Reduce Motion is on", fonts missing, no table, a placeholder instead of the app's scene), and every drawn entry leaves a
breadcrumb in the App Group (`widget.drawnFigure.prototype` and `.motionTest`: the line, the picture, the family, the dates),
which nothing reads yet. **Since 2 December 2026 the line is drawn only over a still** (at the top of the prototype's painted
scene, at the bottom of the motion test's still; Roger: "下面还有那一行字遮住", at the bottom of the moving picture it covered the
figure's feet and the ground), **and since 25 December 2026 in the Internal build alone**, along the bottom of a still, under which the
widget is what the Beta shows (`DrawnFigurePicture`: every still is a frame of the clip in the light picture). Over a moving picture its words are the picture's accessibility label
(`DrawnFigureLightScene.words`, the motion test's label), so VoiceOver reads them and the simulator check
(UITests/WidgetSimCheckTests.swift) still finds each widget by its ▶ or ■; where the system hides private content the label keeps
only the scene's words.

## Sharpness and size

The bake lays 3 tile pixels on a point of the 170 pt reference figure (`SCALE` in `drawn_bake.py`; 2 before 18 November, which
was blurry on Roger's 3x screen). A tile is drawn at most at its natural size, `edgePx / scale` points on a side, so one tile pixel
is one device pixel on a 3x phone; only smaller where there is less room (`DrawnFigureTile.edge`), and the motion test puts its
corner on the pixel grid (`snapped`).

## Files

| Where | What |
| --- | --- |
| `Sources/WidgetCore/DrawnFigureLoops.swift` | The table's model (`DrawnFigureLoops`, `Clip`), the drawings' loop and sequence names, `DrawnFigureMotion` (what plays), `DrawnFigureSequenceLanes` (the relay lanes' dates and reference), `DrawnFigureTile`. Pure, no SwiftUI |
| `Sources/WidgetCore/DrawnFigureTimeline.swift`, `SceneWidgetTimeline+DrawnFigure.swift` | The drawn widgets' timelines (23 November 2026): renewal, placeholder retry, UTC-day anchors, the cold start's still (`warmUp`, 1 s since 27 November 2026; `firstFrameDate`) |
| `Sources/WidgetCore/DrawnFigureCycle.swift` | A cycle (2 December 2026, "Hold lanes" above): the table's `cycles` entry (`DrawnFigureCycle`, `isUsable`, `startFrame(at:)`), its lanes in time (`DrawnFigureCycleLanes`), the tile shared with the clips (`DrawnFigureTiledPicture`). Pure, no SwiftUI |
| `tools/widget-bake/drawn-cycles/cycles.json` | The cycles' recipes: `child.idleTiredSeat`, the test cycle (the tired seated child) |
| `Sources/WidgetCore/DrawnFigureStartFrame.swift` | A cold start's still as the clip's first frame (27 November 2026): the frame due at the moving entry's date and its lane's font (`Clip.startFrame(at:)`), the clip a drawing plays from the table alone (`startClip(for:)`) |
| `Sources/WidgetCore/DrawnFigurePrototype+Scene.swift` | The two choices read from a scene (`DrawnFigureDrawing(parameters:)`, `decide(parameters:)`), apart so the rest of the drawn figure's WidgetCore files build on Linux (27 November 2026) |
| `Sources/SceneRendering/DrawnFigureStopwatch.swift` | The stopwatch's record (27 November 2026): its events, encoding, trimming, and a widget's latest start with each step's ms. In SceneRendering because the app links it and not WidgetCore |
| `Sources/WidgetCore/DrawnFigurePrototype.swift` | The six drawings and their choice from the scene |
| `Sources/WidgetCore/WidgetFacts.swift`, `WidgetFacts+Copy.swift` | What the widget says (25 December 2026): the line at rest, the three words after a touch, both languages |
| `Sources/WidgetCore/WidgetTap.swift`, `WidgetLine.swift`, `SceneWidgetTimeline+Words.swift` | The touch and its ten seconds; the words of one entry; the timeline with words, and he walking by day (`SceneWidgetEntry.pictured`) |
| `Sources/SceneRendering/SceneLineBand.swift`, `SceneLinePlaces.swift`, `SceneLineInk.swift` | Where the words stand and what a finger meets, and their ink by the picture's light. Pure |
| `Widget/DrawnFigure/DrawnFigureWords.swift`, `Widget/Intents/PictureWordsIntent.swift` | The words over the picture, the two controls, and what a touch writes |
| `Widget/DrawnFigure/DrawnFigurePicture.swift` | What an entry shows of him: his clip, or a frame of it held still (25 December 2026) |
| `Widget/DrawnFigure/DrawnFigureStopwatchLog.swift` | The stopwatch's writer, Internal only |
| `Widget/DrawnFigure/DrawnFigureDiagnostic.swift` | The diagnostic line's text (in WidgetCore until 20 November 2026). The widgets' gallery names stood here until 18 December 2026 (`DrawnFigureCopy`): the drawn widget shows `WidgetCopy`'s since, the motion test's are `MotionTestCopy` in its own file |
| `Widget/DrawnFigure/DrawnFigureLoopView.swift` | The SwiftUI lanes (`DrawnFigureClipView`), timer Texts masked by their shutters; a clip's first frame without timers (`DrawnFigureFirstFrame`, the same glyph view) |
| `Widget/DrawnFigure/DrawnFigureWidget.swift` | The drawn widget (the Hillside Walker's Home Screen sizes in Internal and Beta), its light picture (`DrawnFigureLightScene`), the kill switch's reader, the drawings' loader, the font-registration check and the request log (`DrawnFigureRequestLog`) |
| `App/Home/DrawnFigure.swift` | The Settings rows: the kill switch ("Moving widget", Beta and Internal) and, in Internal alone since 25 December 2026, the figure preview, the stopwatch's page (`DrawnFigureStopwatchPage`, "Widget start times (beta)") and its file's removal on Delete All Data, the clip preview ("Widget clip (beta)", 28 November 2026; its words also name a picked pack on the stopwatch's page) |
| `Widget/DrawnFigure/MotionTestWidget.swift` | The motion test widget |
| `Widget/DrawnFigure/WordsTestWidget.swift` | The words test widget: the drawn widget over a made-up morning (25 December 2026) |
| `Widget/Views/WidgetSample.swift` | `unredactedSample(_:)`: the placeholder, the gallery's sample, drawn as it is, not masked into grey blocks (26 November 2026; "Pitfall" above) |
| `Widget/DrawnFigure/drawn-loops.json`, `LRDrawn*.ttf` | The baked table and its fonts: 283 fonts, 14.87 MB on 20 November 2026 (six loops of 20, A's 100, B's 60, three pulses; A's `overheadFrames` for the timed check); 313 fonts, 14,447,312 bytes before the packs; **453 fonts, 22,721,760 bytes since 28 November 2026** (the seven drawn packs under `ages` add 140); **415 fonts, 20,131,664 bytes since 16 December 2026** (Three Ages v4: four packs, and the grown-up's and the older man's stand and seat as cycles; [v4-integration.md](v4-integration.md)). Written by the bake, never by hand |
| `Widget/DrawnFigure/Info-Prototype.plist`, `App/Info-Prototype.plist` | Widget and app Info.plists of Internal and Beta, with every font in `UIAppFonts` (the app bundles them too since 18 November, so whichever process draws the timer finds them). Written by the bake |
| `Widget/DrawnFigure/drawn-figure.json`, `drawn-*.png`, `PROVENANCE.md` | The six stills and where each came from (four AI-made, the walking one the illustrator's own painting) |
| `SceneRendering`'s `SceneDrawnFigure`, `SceneDrawnMotionView`, `SceneDrawnLightView` | Where the still or the moving tile sits in the picture; the one-ink figure; the light picture |
| `Widget/Coast/`, `Widget/DrawnFigure/DrawnFigureCoast.swift`, `SceneRendering`'s `SceneDrawnLightCoast`, `SceneCoastLayout+Widget` | The coast behind him (25 December 2026): its small pictures (`tools/coast/bake.py`), who reads them, how they are drawn, where they and the lighthouse stand |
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

It bakes the frames into fonts and the table, runs the checks (loop seams: the last step against 1.6 times the median, under 0.05
levels whatever the median, or, since 2 December 2026, for a loop whose median step is at most 0.1 (one that barely moves, such as
a stand with its scarf held still) no larger than its own largest other step; tile bounds in small and medium, transparency
against light and dark skies with two copies laid, the fonts re-opened, the lanes simulated on the baked fonts at 1 ms steps,
bytes and decoded memory against the budget), bakes everything a second time and compares every font byte for byte, runs the
bake's tests, and with `--install` writes the fonts, the table and both Info-Prototype.plists. A first bake with a new plan must
be installed before `bake.sh` runs the tests, which read the installed table (`drawn_bake.py install <run>`). `--drawn standin`
bakes a stand-in from the walking still to try the pipeline; it is labelled as one, and the release harness refuses it in Internal
and Beta.

**To change what the figure does:** new frames into `drawn-frames/` or `drawn-sequences/` (and their JSON), rebake, install,
commit the fonts with the frames. A new sequence also needs its name in `DrawnFigureSequenceName`, the drawings that play it
(`DrawnFigureDrawing.sequence`), and the release harness and `BuildVariantGuardTests` counts.

## Checks

- **Linux, every change:** the bake's own run above (77 tests, 6 of them skipped, on 28 November 2026 with the packs and the
  start rule; 47 before 27 November 2026; since 27 November also `InstalledFirstFrames`, which since 28 November checks the
  packs' first frames too); `tools/linux-check/run.sh --filter
  "WidgetCoreTests|SceneRenderingTests|VitalsCoreTests"` (since 27 November 2026 WidgetCore's drawn-figure files build on Linux,
  `pureWidgetCore` in tools/linux-check/Package.swift.linux, with `DrawnFigureLoopsTests` and `DrawnFigureStartFrameTests`, and
  since 28 November the packs' `DrawnFigureAges.swift`, `DrawnFigurePlays.swift` and `DrawnFigureAgesTests`, and
  `DrawnFigurePrototypeTests`; the stopwatch's tests are SceneRenderingTests'; the rest of WidgetCore, the scene-based
  `DrawnFigureAgesSceneTests` and `DrawnFigurePrototypeSceneTests` included, stays Mac-only);
  `tools/linux-check/app-typecheck/run-all.sh` for the widget and app code in all four configurations;
  `python3 -I tools/strings.py check`.
- **Mac round** (CLAUDE.md, "Build and validation"): the widget's build with 0 warnings and the release harness, which checks
  Release carries nothing of the prototype and Internal and Beta carry every font the table names, registered.
- **Simulator check, on the Mac, unattended:** `tools/widget-sim-check.sh` erases and boots its own simulator ("Longroad Widget
  Check"), builds Internal, runs `WidgetSimCheckTests` (the `Longroad Widget Check` scheme) to put both widgets on SpringBoard,
  takes 48 screenshots 0.25 s apart and counts, per widget, the distinct pictures and the changes of action
  (`tools/widget-sim-check/analyze.py`: CHANGES ACTION at two or more). `tools/widget-sim-check/timed_check.py` then checks that
  the screenshots follow the sequence's phase in order. Since 26 November 2026 it also films the first 10 s after each Add
  Widget and judges them (`first_frames.py`, step 4b: no grey box, the picture settles and stays; "Pitfall" above) and keeps the
  widget's request log. Since 25 December 2026 it touches the words too (step 3c, after the film: the words test placed, then him,
  him again, the line, the far side; `touches.log`, the pictures in `touches/`), and says after how many milliseconds the words
  were there. Give the script the T7's `LONGROAD_DERIVED_DATA` (CLAUDE.md). Latest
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
bake. In the Internal build a Settings row, "Widget clip (beta)", plays any pack on the phone (in the Beta too until 25 December
2026).

- The hand-over and its checks: [drawn-ages.md](drawn-ages.md).
- The bake, the manifest and how to add a pack: `tools/widget-bake/drawn-ages/NOTES.md`.
- **The counts changed (28 November 2026):** 453 drawn fonts, 22,721,760 bytes (313 fonts, 14,447,312 bytes before). The
  bake's total cap, `TOTAL_FONT_BYTES_CAP`, was raised on purpose from 16,000,000 to 25,000,000 bytes on 27 November 2026
  for Roger's request to see the whole set in a test build. Each font still ships twice in Internal and Beta.
- **A pack starts as a drawing's clip does (28 November 2026, the merge of the start rule above):** a cold timeline's first
  second is the pack's own first frame (`DrawnFigureLoops.startClip(for:)` for a pack, `DrawnFigureArt.firstFrameMotion` for a
  pack, placed by the same `placed(_:content:)`), the diagnostic line says `■ first frame: moves in a moment`, and the
  stopwatch records it as a first frame. Where that frame cannot be drawn: the child's pack falls back to his drawn still, an
  older body's to the painted scene with the rig's figure. The frame arithmetic holds for a 3 s pack (`DrawnFigureAgesTests`,
  `DrawnFigureStartFrameTests`, and the bake's `DrawnAges` on a synthetic 3 s clip); `InstalledFirstFrames` checks every
  installed pack's fonts. `DrawnFigureAgesTests.entryStartClip` holds the entry's choice to it: for every state, age and beta
  pick, the clip the entry starts on is the clip its moving copy plays (the pack's where one plays, else the drawing's).
- **The stopwatch names a picked pack (28 November 2026):** an entry that played a pack picked in "Widget clip (beta)" records
  it (`Event.clip`; "The stopwatch" above); the day's own pack is recorded like a drawing's clip, with no name.

## Hold lanes: a period that rests and acts (2 December 2026)

**Why.** Roger, 2 December 2026: "主要是现在把微静的很僵硬的动态问题改掉". Sitting or standing, the figure played a loop of one or
two seconds for hours, and that looks stiff. The first plan: the figure rests most of the time and about once a minute does
something. That evening he asked for more: the figure should change every few seconds, composed from reusable packs of moves,
not forced ("我希望你不是硬把它弄成灵活，而是把那些动作的组件包去把它组合起来，因为我要可持续发展、可利用复用"). So a cycle is now
composed from the moves table the app plays ("Composed from the moves table" below), and its period is 20, 30 or 60 seconds: a
shorter period plays the same lanes more often.

**The problem.** A sequence of L seconds at F frames a second needs F·L relay lanes. A minute at 10 fps is 600 lanes and 1,800
timer Texts, six times the most a phone has drawn (100 lanes, W-7); half a minute is 300 lanes. Changing clips by timeline
entries is unsafe ([drawn-ages.md](drawn-ages.md), "Mixing packs: modelled, not played"). So the period is baked as one cycle,
and its still part must cost almost nothing. Even so, 100 lanes allow about 9 s of motion a period: 45 % of a 20 s cycle, 15 % of
a minute. The lanes, not the bytes, bound how much the figure moves.

**The design** (tools/widget-bake/lanes.py, "Cycles" and "A cycle's period"; WidgetCore's `DrawnFigureCycle`,
`DrawnFigureCycleLanes`). P is the period and k = P/2 the window shutter's square.
- **Hold lane.** One picture, drawn as a plain text in a picture font (no timer), open over a window [o, c) of whole frames of
  every period. Two shutter timers make the window. Their font shows a square for the seconds values s with s mod P below k:
  `LRDrawnWindow30` (0 to 29) for a minute, `LRDrawnWindow15Of30` for half a minute, `LRDrawnWindow10Of20` for 20 s.
  - The opening shutter counts from R + o/F, so its square appears at o/F.
  - The closing shutter counts from R + c/F − k s, so its square ends at c/F.
  - Their squares overlap exactly on [o/F, c/F), and, because 2k ≤ P, nowhere else in the period.
  - A window is between 1 s and k − 1 s long. So every other edge of either shutter lies at least a second (ten frames) from
    the window, and only the window's own two edges depend on a timer being on time, as a relay lane's do.
- **Holds.** A run of one picture of 1.1 s or more is a hold [a, b).
  - The relay lanes a (into the hold: the frame before, then the picture, turning at a/F) and b (out of it) stay.
  - The relay lanes between them go: both of their frames are the same picture.
  - Two layers of hold lanes take their place: layer A over [a, b − 1), layer B over [a + 1, b). A layer longer than k − 1 s
    is cut into pieces, and layer B's cuts lie half a piece from layer A's. So a change of lane in one layer always happens
    while the other layer spans it.
  - Every moment of the hold therefore has exactly two lanes drawing the picture: lane a and layer A at its first frame, both
    layers inside it, layer B and lane b at its last.
- **Relay lanes of the period.** Every other frame is an ordinary relay lane. Its shutters are the pulse of the period,
  `LRDrawnPulse<P>` (a square for the seconds values 0 mod P: the window of one second, once a period).
- **Chain fonts.** The relay lanes' pictures are packed in chain fonts, `LRDrawnCycle<Age><Action><n>`.
  - A relay lane at value v reads v − 1 (the frame before its own) and v (its own). Its picture timer counts from
    R + i/F − v s, so it turns from v − 1 to v at i/F, exactly as a relay lane's turns from L − 1 to 0.
  - The font draws v + 1 as the lane's own frame too. So a lane's timer shows only its two frames from a second before its
    window to a second after it: a picture that was not redrawn while hidden is still the right one.
  - The next lane of a chain reads v + 1 and v + 2: its frame before is the previous lane's own, also across a hold (lane b's
    frame before is lane a's own). So lane c of a chain reads 2c and 2c + 1, and each picture is stored once a font, not twice
    as one font a lane stores it. At most (P − 1)/2 lanes a font: 29 for a minute, 14 for half a minute, 9 for 20 s.
  - **Lanes with the same two pictures share one place** (3 December 2026): a move played twice in a cycle is stored once. A
    lane whose frame before is not the previous place's own starts after a gap of one value.
  - The font's P values repeat over the 60: a lane opens every period, its timer then P values on.
- **The period is the clock's.** R is a whole minute (`DrawnFigureSequenceLanes.reference(for:)`) and P divides 60, so frame 0 is
  second 0 of every minute and of every period. The app's scene Home plays the same moves from each glance on
  ([drawn-home.md](drawn-home.md), "The idle moves"); the widget cannot know a glance, so its cycle repeats.

**The relay invariant, proved where the relay lanes' was.**
- **On the baked fonts, at 1 ms** (`lanes.simulate_cycle`, run by the bake for every cycle and by its tests on the installed one):
  - On time, over two minutes (every period's wrap): two lanes draw the picture due at every millisecond, at every frame
    change and at every hold lane's edges.
  - Every change of every timer up to one frame (100 ms) late, each on its own (11 runs of 62 s: random lags and the patterns
    aimed at each way to fail): no millisecond without a lane, none with a picture other than the one due or the one before it,
    at most three lanes.
  - Every change up to 5 ms early: the same.
  - At 150 ms late the relay lanes fail, so the bound is one frame, as for the clips.
- **In Swift, over a whole minute** (`DrawnFigureCycleTests`, on the test minute, the test half minute and the bundled cycle): on
  time, every 10 ms, exactly two lanes on the picture due; with every timer late by up to a frame (mixed, opening shutters,
  closing shutters), every 7 ms, no blank and only the picture due or the one before it; at one and a half frames a fault.
- **Refused when wrong.** `DrawnFigureCycle.isUsable` checks the period (20, 30 or 60 s) and a window shutter of at most half of
  it, that the lanes draw the score (every relay lane's two values the same pictures in every period of the minute, so a font
  that does not repeat every period is refused), that every frame of the period is covered by exactly two lanes, and that a lane
  open on both sides spans every frame's start (two lanes changing at one instant could leave none when a timer is late). A
  cycle the lanes cannot play leaves the state's pack or drawing.
- **Faults the tests inject:** a hold lane missing (one lane on time, a blank when the other is late); both layers cut at one
  frame (a blank when an opening shutter is late); the relay lane into the hold missing; the hold lanes shuttered by the pulse; a
  relay lane on the wrong values; a hold window longer than its shutter allows; a font that does not repeat every half minute;
  the minute's shutters on half a minute's lanes; a window shutter of more than half the period. Each is caught.

**The table** (version 2, additive): an optional `cycles` key, `cycles[<age>][<action>]`, read leniently like `ages`; a table
without it plays as before. An entry gives the period (`seconds`, `frames` = 10 × `seconds`), the tile as a clip's (`widthPx`,
`heightPx`, `pxPerUnit`, `originPx`, `scale`), `fonts` and `files` (the chain fonts), `values` (for each chain font, the picture
each seconds value draws, or null), `pictures`, `score` (the period's frames as `[count, picture]` runs), `relays` (`frame`,
`font`, `value`), `holds` (`opens`, `closes`, `font`, `value`; `closes` past `frames` for a window across the period's end),
`pulseFont`/`pulseFile`, `windowFont`/`windowFile`, `windowSeconds`, the digests, the recipe's `steps`, and for a composed cycle
its `moves` (the composition) and `plays` (each move, its start and length in seconds). A cycle's action name is in the packs'
namespace and never a pack's (`idleTiredSeat`), so one raw value names it in the plays table, the beta row and the stopwatch.

**Which states play a cycle** (`DrawnFigurePlays.table`): the idle states list their cycles first.
- Seated: `idleSeat`, then `seat`.
- Seated and tired: `idleTiredSeat`, `tiredSeat`, `idleSeat`, `seat`.
- Standing: `idleStand`, then `stand`.
- Standing and tired: `idleTiredStand`, `tell`, `idleStand`, `stand`.

A tired figure shows its tiredness (a tired cycle, then a tired pack) before the fine cycle's actions. A fine state never lists
a tired action: a yawn says tired, and a fine day shows no tiredness (Roger's rule, [working-with-roger.md](../working-with-roger.md):
no action out of nowhere). Today only the tired seated child plays a cycle (he played sequence B, a standing yawn, before). The
fine seated child plays his seated loop as before. Everything else plays as before.

**Composed from the moves table** (the night of 2 to 3 December 2026; tools/widget-bake/drawn_bake.py's `compose_cycle` and
`read_cycles`).
- An entry of tools/widget-bake/drawn-cycles/cycles.json may name a composition of the moves table: `{"moves":
  "<age>.<state>"}`. The table is tools/drawn-moves/moves.json, the one the app plays ([drawn-home.md](drawn-home.md), "The idle
  moves"), read by the reader the app's packer uses (tools/drawn-moves/moves.py).
- The bake draws the moves as the app's `SceneIdleTimeline` does from a glance at second 0: the same seed (the FNV-1a hash of
  the key) and the same draws (mulberry32; `SceneMovesTests` and the bake's tests pin the same numbers). The first move comes
  `first` after second 0; each is drawn by weight among the moves ready, never the one just played while another is ready; the
  next comes `every` after one ends, each move after its own cooldown. Frames are counted at 10 fps instead of the app's rate.
- It keeps the longest run of them, from the first, that the period holds round its end:
  - each move ends inside the period, so frame 0 shows the rest (the UI tests freeze the figure at time 0);
  - the rest across the end is at least the shortest `every`, and each move's cooldown holds into the next period;
  - the last move is not the first while another is drawn;
  - the lanes are at most 100.
  A hold too short for hold lanes (under 1.1 s with its frame) is not played: each of its frames would cost a lane.
- **The period** is the one of 20, 30 or 60 s that plays the moves most often a minute (the longest of those, for variety); the
  entry's `"seconds"` sets it instead.
- A move's frames come from the drawn frames its app clip is made of: the child's loops and sequences (moves.py's
  `CHILD_LOOPS` and `CHILD_SEQUENCES`) or a drawn pack (`pack:<age>.<action>`). **A pack drawn later joins every cycle that
  composes it at the next bake;** nothing in Swift changes.
- The bake's `test_the_installed_cycles` composes each installed cycle again from today's moves table and fails when they
  differ (a moves table changed and not baked again), as `SceneMovesTests.repositoryMoves` does for the app.
- Which compositions have a cycle is cycles.json's choice: a state keeps what it plays until its composition moves more than
  that. Today only the tired seated child's. The standing child keeps sequences A and B, which move all the time: his
  compositions have one drawn move each, and two stretches every 30 s would be stiller.

**The tired seated child's cycle**, `child.idleTiredSeat`, composed from `child.seatedTired`. Until that night it was a
placeholder minute (his seat held, his seated yawn twice from second 50). Its name is the tired seat's because a yawn says
tired: the fine seated child must not yawn (the review of 2 December 2026).
- Its composition has one drawn move, his seated yawn (`child.seatYawn`: the seated yawn loop twice, 2 s; cooldown 10–20 s),
  so it yawns at its cooldown's pace. The period that plays it most often is **30 s**: yawns from 3.3 s and 19.2 s of every half
  minute (seconds 3, 19, 33 and 49 of the clock's minute), four a minute where the placeholder had one.
- Nothing is drawn between his seat and the yawn, so the hand jumps to the mouth and back (45 % of the ink changes at the
  join). The yawn is a stand-in pack, as moves.json says. A seated yawn drawn from the seat replaces it in the table, and the app
  and the widget both play it.
- **Lanes:** 42 relay lanes (the 20 frames of each yawn and the one back to the seat) and 4 hold lanes (windows [5.3, 19.1),
  [5.4, 19.2), [21.2, 33.2) and [21.3, 33.3) s; the last two run across the period's end). That is 134 timer Texts and 4 plain
  Texts.
- **Bytes:** the second yawn takes the first's places, so its 42 relay lanes use 12 places of one chain font: 7 pictures,
  209,276 bytes. With the shutters `LRDrawnPulse30` (1,184 bytes) and `LRDrawnWindow15Of30` (1,304 bytes): **211,764 bytes in 3
  fonts.** The drawn fonts: **487 fonts, 24,580,376 bytes**, 419,624 under `TOTAL_FONT_BYTES_CAP` (25,000,000).

**Bake** (adds `--cycles`):

```sh
tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences \
  --sequences assembled --ages tools/widget-bake/drawn-ages --cycles tools/widget-bake/drawn-cycles --install
```

**To add a cycle:** one entry in cycles.json, a composition (`{"moves": "<age>.<state>"}`) or steps written out from second 0
(a source is one of the child's loops or sequences, or a drawn pack); a bake; and its action name in the state's list in
`DrawnFigurePlays.table` if it is not there yet (the four idle names are). `DrawnFigureCycleTests.bundledCycles` and the bake's
`test_the_installed_cycles` hold the table to the recipe and to the moves table. **To add a move:** tools/drawn-moves/README.md.

**The cold start** (until 30 December 2026; the first entry moves since) keeps the rule "a warm-up is a frame of what follows". A cycle's first second is the frame due at the moving
entry's date, drawn as the lane that draws it as its own: a relay lane's value, or the hold lane's. The still is the text "0:"
and that value (`DrawnFigureStartFrame.text`; "0:00" for a clip), in that lane's chain font, laid twice, at the cycle's place.
The bake's tests shape that text for every frame of the period and find the picture due.

**Pitfalls met on the way.**
- **A hold window must stay inside its shutter's square by a margin.** A single window of 57.9 s (the test minute's hold less a
  frame) fits no whole number of seconds k: the margins need k ≥ w + a frame and 2k ≤ P + w − a frame. So holds are cut into
  windows of at most k − 1 s under one shutter of k = P/2 s, rather than a shutter per length.
- **The UI tests freeze the figure at time 0** (`-DVFigureAt 0`). A move at second 0 would put the yawn in every frozen
  screenshot of a seated child, so a composition's first move comes after its `first` wait.
- **A move played twice was stored twice.** The first composed bake gave each relay lane its own place: 3 chain fonts, 628 KB,
  and the drawn fonts 1,116 bytes under the 25 MB cap. Lanes with the same two pictures now share one place: one font, 209 KB.
- **A run of moves that breaks a rule at the period's end can be followed by one that keeps it.** Stopping at the first move
  that broke one kept two moves where four fit (a stretch, a yawn and a stretch would open the next period with the move it
  closed with; a fourth move ends that). The bake draws on to the period's end and keeps the longest run that holds.
- **`isUsable` once let a window shutter of up to 59 s pass** (`windowSeconds < 60`): two squares longer than half the period
  meet again outside the window. The check is now 2k ≤ P; every bake had k = 30, so nothing played wrong.

**What the Mac round and the phone must show** (nothing of it can run on Linux):
- The Mac: `swift test --filter "DrawnFigure|SceneMoves|SceneFrameReels"`, then the round (CLAUDE.md). The widget and app build
  with 0 warnings in all four configurations. The release harness finds the 487 fonts registered in Internal and Beta and none
  in Release. `tools/widget-sim-check.sh` still passes: its clips are unchanged.
- The phone (TestFlight Internal or Beta):
  - Settings, "Scene & focus", **Widget clip (beta)**: tap until it reads "Child · Tired idle seat (a cycle)"
    ("小孩 · 累了坐着歇（一轮动作）"), then go to the Home Screen. The row plays it on any day, fine or tired.
  - No line is drawn over the moving picture (since 2 December 2026); its words, "▶ cycle: child tired idle seat · 46 lanes
    (4 held) · full colour" ("▶ 一轮动作：小孩累了坐着歇 · 46 条车道（4 条长停） · 全彩", then "设置里选的"), are the picture's
    accessibility label: VoiceOver reads them, and the simulator check finds the widget by them.
  - The seated child holds still, and twice every half minute (from about seconds 3, 19, 33 and 49 of the status bar's
    minute) he jumps to the yawn, yawns twice and jumps back.
  - Watch a minute or two. The still figure must never blink, fade or show another pose, above all at the hold lanes' edges:
    just after and just before each yawn (about seconds 5.3, 19.2, 21.2 and 3.3 of each half minute). A blink there would mean
    the system does not redraw a plain text masked by timers as it redraws a timer. No phone has drawn such a lane yet, nor a
    cycle of half a minute (its lanes open twice a minute): this is what the phone must prove.
  - Remove and add the widget again ("Widget start times (beta)" times it): the first second is the seated still, and it plays
    on with no jump.
  - Then tap the row back to "Follow the day".

## The landing: the figure bent to the slope (2, 4 and 25 December 2026)

**Why.** The road comes in four slopes (D-UI-24: Go −6°, Steady flat, Care 11°, Recover 18°), and Roger asked for sitting and
walking to meet the ground naturally. The clips are drawn on level ground. In the app each decoded frame is bent for the slope,
its low body only ([drawn-home.md](drawn-home.md), "The ground"). A timer font is one picture: it cannot be bent in parts, and a
mask or a group over the timers flickers on the phone (20 November 2026).

**2 to 4 December 2026: a level landing.** The light picture's ground line lay level under the figure from `behind` to `ahead`
figure units of its ground point (`SceneDrawnLanding`, removed since) and eased into the line over as much again on
each side. The spans are where each age's clips for a posture touch level ground over all their frames (measured on the drawn
Home's frames, the same drawings), the widest, with a tenth more on each side: the seated child's hand behind him (420 units),
the older man's stick ahead (700 units seated, 140 standing), a walk's stride. On the small widget the slope is about 97 pt
long, and the seated child's landing with its joins about 120 pt, so the slope did not show (Roger, 4 December 2026: "坡度完全没
有看到"). Pitfall: measure a ground rule on the smallest canvas. The spans are in figure units, and the small widget's slope is
barely two figures long.

**Since 4 December 2026: the figure bent to the slope.** Until 28 December the whole clip took a vertical shear about its ground
point at the road's gradient (`PlaceholderLayout.figureShear`: minus the tangent of the slope's angle, y down), a `transformEffect`
between the clip's frame and its offset; since then a projection in its place ("His face straight" below). x stayed and y moved by the
gradient times the distance from the ground point, so what is drawn on level ground lay on the slope through the ground point, and
uprights stayed upright. The line keeps its slope. Nothing is drawn over the bent clip (until 7 December 2026 a veil covered its bent box: "The pool of shadow,
and no veil" below). Steady has no transform at all.

**Since 25 December 2026: no landing (D-UI-26).** Until then the ground was level beside the road, and the same spans carried
the slope on under the figure's far side where the road turned under it, at u = 0 and 1. The ground line is now one straight
line from the picture's left edge to its right edge (`PlaceholderLayout.groundY(at:)`), so it has the road's gradient under
every part of the figure at every place, and the landing went with its spans and its tests. **Nothing is baked anew:** a clip
is drawn on level ground and knows neither the slope nor the landing. Its place comes from `FigurePlacement.scene` and its bend
from `figureShear`, and neither moved on the small or the medium widget; the landing shaped only the still picture behind it
(the line, the hill under it, the edge the pool of shadow is cut to).

**His face straight (28 December 2026, D-UI-33; SceneRendering 3.47.0).** The shear took the whole picture, so the head tilted with the
slope, by all of its 18 degrees on Recover. This page called that a limit (about 3 pt across a head) and it passed while he walked in
profile; it was plainly wrong once he turned his face to the reader and waved. Pitfall: look at a face large, on the steepest road,
before a new action is shown. One picture can take one transform only, so the shear gave way to the one projection that lays level
ground on the road and leaves a line higher up level (`SceneFigureBend`; `projectionEffect` in `SceneDrawnBend`). From his ground
point, y down, with the road's gradient `s` and `k = s / H`: `x' = x / (1 - k x)`, `y' = (y + s x) / (1 - k x)`. What is upright stays
upright, what touches level ground touches the road, and at the height `H` nothing is askew. `H` is 0.8 of his standing height
(`DrawnFigureClips.tall`, from his standing rest in the table), under the eyes of one who stands and over those of one who sits:

| on Recover, 18 degrees | before | now |
| --- | --- | --- |
| a standing face | 18° | 1.4° to 3.3° the other way |
| a seated face | 18° | 4.4° to 6.3° |

The price: he grows a little narrower up the road and wider down it, by less than a twentieth across his head, a tenth or so where his
longest stride ends and a quarter at the one thing that reaches further, the seated child's hand behind him (40 pt, now 49 on Recover). At
the picture's left edge that hand was cut off, so on a road that climbs he begins his day up to 7 pt further along it
(`SceneLayoutMetrics.livingBehind`); the road, the sky and the coast stay where they are. Without his height (`Motion.tall` nil) the bend is
the plain shear of before.

**Limits.** The transform resamples the clip's glyphs, a little softer than pixel for pixel. No transform over the timers has been
seen on a phone, neither the shear nor the projection: if the moving widget turns black, flickers or loses him on a hill, "Moving
widget" in Settings shows a still, and the bend is the first suspect. In the Internal build "Widget clip (beta)" has "Slanted on a
hill, as before", which is the shear: if he is there with it and not without it, the projection is at fault. The drawings' own floats
remain: some walk frames lift both feet off the ground (the app drops each frame; the fonts are baked as drawn), a bake change left for its
own round.

## The light picture's sky and ground (4 December 2026)

**Why.** Roger, 4 December 2026: "widget 的背景它过于草率了，就是完全没有显示天气的效果". Since the black box of 18 November 2026
the moving widget had drawn a plain gradient and the line, and no weather at all.

**What.** `SceneDrawnLightView`'s backdrop draws the painted scene's art, each piece one plain picture, back to front: the sky's
wash for the weather (`watercolor-sky-<weather>`; the old gradient where the art cannot be read; the paper where there is no
forecast), the hill's wash masked to the ground with a rainy day's shade, the line in pencil with the projection's dashes, and
the sky's piece where `WatercolorSky` puts it, in the half of the sky the figure is not in (the sun by day, sinking and fading
at dusk; the moon at night; the cloud; the rain). The night's art from the middle of dusk (`SceneDaylight.night` at least a
half). In one ink: no wash, the line in ink and the pieces as ink silhouettes, as the painted scene draws them.

**Not drawn**, because each needs a blend or a group: the night falling from the top of the sky, the twilight's glow, the sun's
warm tint, the dissolve when the piece changes sides, and the sky's slow life (`SkyLife`, the app screen's only). So at dusk the
moving picture turns from the day's art to the night's at once, where the painted scene fades.

**Risk.** The black box of 18 November came with the painted scene and the lanes together. Its suspects were the passes over
the lanes: the figure's colour multiply, the night's masks, the glow's multiply, the weather's groups. None of them is back:
the backdrop holds plain images and one still mask (the hill's wash, under the figure), and nothing is drawn over the figure
(the veil went on 7 December 2026, below). The art adds
about 3.8 MB of decoded images on a rainy day (the sky 760 x 580 px, the hill 760 x 420, the cloud and the rain). Checks owed:
the Mac round's simulator check (its memory step) and the phone, by day and at night.

## The pool of shadow, and no veil (7 December 2026)

**Why.** Roger, 7 December 2026, of the moving widget: "小人坐着的时候，他没有影子，反而是有一个透明的方框，就是淡颜色的".
Two faults. The light picture drew no shadow under the figure. And it drew the figure's fade as a veil: since 20 November 2026
a faded figure (a wide body-age range, `figureOpacity` under 1; a sketch, 0.55) was drawn bare, and the backdrop was drawn again
over the figure's box at 1 − α, so that only the figure faded and no group effect touched the timers. In theory the veil
cannot be seen off the figure (the backdrop over itself). On the phone it showed as a pale box the size of the clip's picture.
The likely cause: WidgetKit draws a still view laid over live timer text as a layer of its own, and that copy of the backdrop
does not match the backdrop under it pixel for pixel. Not proven: the widget's renderer runs only on the phone.

**What.**

- **No veil.** The moving figure is drawn at full strength, with nothing over it. The fade stays with the app and the still
  widgets.
- **The pool.** `SceneDrawnLightView.shadow` gives the painted scene's pool (`FigureGroundShadow`) as the app lays one under
  its drawn frames: the rig's still pose of the body at the clip's age (the widget sets `sceneFigureBody` from
  `WidgetStoreAccess.figureBody(level:)`), lit by the picture's light (`WatercolorSceneView.ground`), at the figure's ground
  point. The backdrop draws it on the hill and under the pencil line, cut to the ground under that line.
- **No blend.** The painted scene multiplies the sprite over the hill (a `.multiply` view blend). The light picture keeps to
  plain pictures, so it multiplies the sprite's pigment by the hill's own colour first (`GraphicsContext.addFilter` with
  `.colorMultiply`, `WatercolorArt.Shadow.hillTint`: the hill wash's mean colour by day and by night, under a rainy day's
  shade) and lays it with a plain opacity. Where the wash is off its mean, the pool is off the painted one by about half the
  wash's own spread, about 2 per cent.
- **None where the painted scene lays none:** one ink, a dashed ground, a sketched figure.

**Checks.** `SceneDrawnFigureTests` (Mac): the figure layer draws the loop's mark alone, faded or sketched, in one ink and in
full colour; the pool is the painted scene's on each slope and in each posture, and the older man's is his own; the backdrop
with the pool differs from the one without only in the pool's frame under the line, darker; the tint is the wash's mean within
1.5 levels. On Linux the stub type-check (the stub SDK gained `addFilter` and `Filter.colorMultiply`, and for the tint's test
`CGImage.colorSpace` and `CGColorSpace.model`). Owed: the phone.

**Pitfall.** Do not fade a moving widget figure by drawing the picture behind it again over it: in WidgetKit it shows as a box.
Never fade it with an opacity, a mask or any group over the timers either (the flicker of 20 November 2026). A fade, if one is
wanted again, has to be baked into the glyphs.

## The coast behind him (25 December 2026)

Since 25 December 2026 (D-UI-27) the light picture stands on the scene Home's coast: the bay with its own sky, the sky's piece in it, the
dunes, the path with the scene's soft pool of shadow (`WatercolorPathShadow`) and the grass, in place of the sky's wash and the hill of the
two sections above, which are still drawn in one ink, in a full sketch and where the art cannot be read. The rules of this widget hold: each
piece is a plain picture under one transform, all of it behind the clip and at rest, and nothing is masked any more. On the medium widget's
two climbing roads the sky's piece and its word stand nearer to the middle than in the painted scene, clear of the grass along the path. How
it is drawn, decided and checked: [coast-widget.md](coast-widget.md).

## Known limits and open items (19 November 2026)

- **The coast (25 December 2026) not yet seen on a phone.** If the moving widget turns black or shows a box after it, switch the motion off
  in Settings and say which weather, road and hour it showed; [coast-widget.md](coast-widget.md) says how to take the coast out.
- **The pool and the unveiled figure (7 December 2026) not yet seen on a phone** ("The pool of shadow, and no veil" above).
  The pool is one small `Canvas` under the figure. If the moving widget turns black after it, switch the motion off in the beta
  Settings and say which weather and slope it showed.
- **The bend and the light picture's art (4 December 2026) not yet seen on a phone** ("The landing" and "The light picture's
  sky and ground" above). If the moving widget turns black or flickers after them, switch the motion off in Settings
  and report which weather and slope it showed.

- **The cold start's first second (27 November 2026) not yet seen on a phone** (and gone since 30 December: the placeholder and the snapshot
  alone draw him so). That a static text in a lane's font draws the
  same pixels as its timer is proven on the fonts (the bake's `InstalledFirstFrames`) and by the shared layout code, not on a
  screen: the simulator check and Roger's phone confirm it. The stopwatch's numbers come from the phone only.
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
