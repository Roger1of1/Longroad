# Review fixes, lane: the drawn Home Screen widget and its bake (20 November 2026)

The outside team's review of 19 November 2026 (179 items, written against commit `0fd5c496`), items W-1 to W-29, B-7, B-8, B-10
to B-14, B-16, B-18 to B-23, B-31 to B-34, B-37, B-39 and A-38. Each claim was read against the code first; what follows says
what changed, what did not and why, the checks run here, and what tonight's Mac round must look at. Owner decision during the
work (Roger, 20 November 2026, on W-3): "w3不要停，别管低电量": keep the figure moving; no new still for StandBy, Low Power Mode
or anything else.

Sequences A (walk, stop, stretch: 10 s at 10 fps, 100 lanes, 300 timers) and B (tired yawn: 6 s, 60 lanes) are unchanged: the
re-bake produced the same 162 font files byte for byte as the ones TestFlight 1980.2 carries (checked file by file against the
committed ones before the install), and their table entries differ only by a new `inputDigest`.

## What changed, item by item

| ID | Outcome |
| --- | --- |
| W-1 | Fixed. The six loops (walk, stand, standing yawn, seated, seated yawn, knees) left the exclusive lanes (60 lanes, 30 fonts, 180 timers, every frame change two shutters meeting) for the relay lanes the sequences use: each loop is its drawn second twice over 2 s at 10 fps (frames 0, 3, ..., 27 of the 30, twice), 20 lanes, 60 timers, the pulse shutter of period two (`LRDrawnPulse2-Regular`) shared by all six (`drawn_bake.bake_loop`). Every loop passed every check, the late-timer simulation among them (`lanes.simulate_sequence`: on time, 11 late runs up to 100 ms, 6 early runs, 0 ms without a lane, 0 ms with a frame other than the one due or the one before it). Removed with nothing left using them: the exclusive lanes in WidgetCore (`DrawnFigureLanes`) and the widget (`DrawnFigureLoopView`'s 60 lanes), the blink font `LRDrawnBlink-Regular` and its bake (`pack_blink`), the square-tile geometry and the loops' own budget check. `lanes.simulate` (the exclusive simulation) stays: the rig's banks (`widget_bake.py`) still use it. The table is version 2 (no `fps`, `lanes`, `blinkFont`, `blinkFile` at the top; loops and sequences one `Clip` type). 283 fonts, 14.87 MB (was 343, 13.4 MB). |
| W-2 | Fixed. The two widgets' names and descriptions and the whole diagnostic line moved out of WidgetCore into `Widget/DrawnFigure/DrawnFigureDiagnostic.swift` (`DrawnFigureCopy`, `DrawnFigureDiagnostic`) under `#if LONGROAD_FREE`; its tests (`DrawnFigureDiagnosticTests`) went with it, since widget code has no unit tests. Release-only needles added: `DrawnFigureCopy`, `DrawnFigureDiagnostic`, `'(prototype)'`, `'(MVP)'`, `LongroadDrawnFigureStill`. `BuildVariantGuardTests` now scans `Sources/` too and requires none of the prototype's tokens there. What stays in the package, on purpose: the arithmetic and decisions (`DrawnFigureLoops`, `DrawnFigureMotion`, `DrawnFigureSequenceLanes`, `DrawnFigureTile`, `DrawnFigureDrawing`), because WidgetCoreTests test them and a package cannot see the build flag; their type names and the clips' raw names are in Release, unreachable (written in the harness's comment). |
| A-38 | Partly. The scene Home's code names were already needles. The beta rows' words in `Shared/Localizable.xcstrings` (`settings.homeStyle.*`, `settings.agePreview.*`, and now `settings.widgetMotion.*`) are in the Release bundle, unreachable: the catalog is one table shared by every build, so they cannot be needles. Accepted and written down (the harness comment). **Needs Roger:** take them out before App Store submission? It needs a second, beta-only strings table excluded from Release, `tools/strings.py` support for it and `tableName:` in the beta rows (about half a day). Wrapping `App/Home/Scene/` in the flag is the pages lane's; not done here. |
| W-3 | Owner: keep continuous motion (Roger, 20 November 2026). No StandBy, Low Power or other new still; Reduce Motion and Always-On unchanged. Short bursts not added. **Question for Roger, later:** bursts (about 30 s after a change) before Release? Power in StandBy is still unmeasured (Instruments, phone). |
| W-4 | Fixed. A kill switch: the App Group boolean `LongroadDrawnFigureStill`, read first by both drawn widgets (`DrawnFigureMotionSwitch`; `DrawnFigureMotion.Still.switchedOff`, its line "■ still: turned off in Settings"), written by a new beta Settings row "Moving widget figure (beta)" / "组件小人会动（测试版）" in Scene and focus (`DrawnFigureMotionSetting`, `DrawnFigureMotionRow` in `App/Home/DrawnFigure.swift`, under the flag), which reloads the widgets. Strings through `tools/strings.py`. |
| W-5 | Fixed. The widget asks CoreText about four fonts a clip (first, middle and last lane, the shutter: `Clip.sampledFontNames`), 32 in all, not 343; the release harness checks every font is bundled and registered. |
| W-6 | Needs the phone. Whether the widget still moves without the app's copy of the fonts (Beta would lose 14.9 MB) needs a TestFlight build without them. Not changed. The loops are no longer unused extras: seated and knees play theirs, the other four are the sequences' fallbacks. |
| W-7 | Reported; A unchanged as asked. Safe fallbacks added that do not touch A: the most lanes a clip may have is now 100 (A's, the most a phone has drawn) instead of 120, in the bake and in WidgetCore (`maxLanes`), so nothing larger is baked or played; every widget line now says its lane count ("100 lanes"); the kill switch (W-4) stops it on a tester's phone. There is still no way for the widget to know that WidgetKit failed to draw 300 timers. |
| W-8 | Fixed. The light picture's moving figure is colourless and faded in a sketch, at the figure's opacity, as the still is (`SceneDrawnLightView` draws it through `SceneDrawnMotionView`); in full colour and unsketched exactly as before. |
| W-9 | Fixed. The painted scene's moving path (`WatercolorFigureLayer.drawnMotion`), never reached, is gone: the painted scene draws the still; `SceneDrawnMotionView` is now the light picture's. Render tests rewritten accordingly (`SceneDrawnFigureTests`). SceneRendering's version not bumped: only the prototype draws either picture (the precedent of 3.24.0). |
| W-10 | Fixed without a still (W-3's ruling): over a placeholder the moving figure keeps playing and the scene widget's caption ("Open Longroad to update" and the others) is laid at the top of the light picture. |
| W-11 | Fixed where the overlap was. Over the painted scene (caption and focus button at the bottom) the line is at the top; over the light picture and the motion test it stays at the bottom, because the simulator check (`tools/widget-sim-check/analyze.py`, `DIAGNOSTIC_SHARE`, the checks lane's) leaves the bottom band out of the figure's ink and the motion test lays its clip above it. It takes no touches everywhere. |
| W-12 | Fixed. The motion test (still in Beta) respects Reduce Motion and the kill switch, in both Internal and Beta (`DrawnFigureMotion.motionTest(environment:sequence:loop:)`); its probes are hidden then too. It still plays through StandBy, Always-On and every rendering mode, saying so on its line. |
| W-13 | Fixed. No breadcrumbs are written; every build (Release included) removes the `widget.drawnFigure.*` keys from the App Group at launch (`DrawnFigure.clearWidgetBreadcrumbs`, in `LongroadApp.init`, skipped under UI tests as MetricKit is). |
| W-14 | Fixed: the line is `.privacySensitive()`. |
| W-15 | Partly: its type size stops at Large. Not hidden from VoiceOver: the simulator check finds the prototype by reading the line through accessibility (`UITests/WidgetSimCheckTests.swift`, its ▶ or ■). |
| W-16 | Needs Mac: a simulator screenshot of the gallery's placeholder (redacted timers may draw grey bars). Not changed. |
| W-17 | Fixed (cheap): every timer glyph is drawn at the regular legibility weight. Mac/phone: look once with Bold Text on. |
| W-18 | Fixed. An entry of the table that cannot be read is left out and named (`DrawnFigureLoops.unreadable`, logged as a fault); the others play. Tested. |
| W-19 | Fixed. Loops and sequences are one `Clip`, each validated on its own; nothing requires 30 frames, 60 lanes or a blink any more; the motion test no longer needs a blink font to play. |
| W-20 | Fixed. The reference is the start of the entry's UTC day less 60 s (was the hour's): an entry's timers change dates once a day, not once an hour. The late-timer simulation is reference-free (it passes as before) and the timer-tail check passes, now sampled sparsely to 1,000 hours as well (every value to 3 h, every 7 s to 50 h, every 997 s to 1,000 h) for a placeholder's timeline that is never reloaded. |
| W-21 | Deferred (P3). Setting the clock back before the day's reference makes the timers count down until the next reload; a reload on a significant time change needs the app running. Not changed. |
| W-22 | Partly. Added: the frame due across an hour's start with the day reference (Swift), early timers (Python, below), at most three lanes drawing when late (Swift and Python), a bad entry (Swift). Not possible here: the view's date-to-text wiring is widget code, which has no unit tests. |
| W-23 | Deferred: needs the simulator (a screenshot at a known instant against the frame due). Mac work. |
| W-24 | Fixed: the harness requires `tiredYawn` and table version 2, and every font to carry its file's PostScript name (an ASCII copy of it is in every font's name table, checked here on all 283). Still read with `grep` rather than `plutil`: whether macOS's `plutil -extract` reads JSON was not confirmed here, and a harness that breaks on the Mac would stop the round. |
| W-25 | Deferred (medium). The two `Info-Prototype.plist` stay generated by `drawn_bake.py plists` and pinned by `BuildVariantGuardTests` (base plus exactly the table's fonts); generating them at build time needs an Xcode build phase. |
| W-26 | Fixed with W-1: one `Clip` type, one availability path, one view (`DrawnFigureClipView`). |
| W-27 | Fixed. The still's PNG is read only where the still is drawn; a moving figure neither decodes it nor needs it. |
| W-28 | Fixed where touched: D-UI-21 (an amendment line), the widget animation plan's status, `DrawnFigurePrototype.swift` ("a widget cannot animate"), the widget and SceneRendering comments, the harness's needle notes, PROVENANCE.md's current state. |
| W-29 | Checked. `DrawnFigureGlyph` and `DrawnFigureLane` port the October MVP's `RunnerGlyph` and `RunnerLane`; the MVP's README credits the technique to WidgetAnimation (MIT) and carries its licence. Whether the MVP's lines are WidgetAnimation's own cannot be told here (its source is not in the repository), so the MIT notice was added, in full, to `Widget/DrawnFigure/PROVENANCE.md` (the app has no acknowledgements page). **Needs Roger:** show it in the app (an acknowledgements row) before these views ship beyond TestFlight? |
| B-7 | Fixed by W-1: no drawn clip plays the exclusive lanes now, and every one is simulated with the late model. |
| B-8 | Fixed by the checks lane (`tools/linux-check/python-tests.sh`, run by `run.sh`, the Mac close-out and CI), which this lane's work merged forward; the bake's suite runs there whenever python3 has numpy, Pillow and fontTools. Not done here: making fontTools a lazy import so the suite's font-free tests run without it (time; this Linux image and the CI job have it). |
| B-10 | Fixed (report and a bound). The late runs now report how much of the time one lane draws (lighter edges and washes) and three or more (darker), and fail if more than three ever draw; that brightness under lag is not guaranteed is written in `lanes.py`. The pattern runs reach 100 % for one lane (every opening shutter a frame late) and for three (every closing one late), by design. |
| B-11 | Fixed. Early changes are simulated (every change up to 5 ms early, alone and mixed with lateness up to the bound less those 5 ms): no blank, no wrong frame, the next frame at most a few ms early (counted, not a failure). What is not modelled is listed in every result (`notModelled`: iOS's own rounding, display refresh, a timer stopped for longer than a frame, the change from one entry to the next). |
| B-12 | Fixed, and needed by W-1: a tile wider than high is made as high as wide (the shutter's square is one em, the tile's height). The seated and seated-yawn loops are such tiles (164 x 164, 162 x 162); A and B are tall and unchanged. Tested. |
| B-13 | Evaluated, not switched (as asked). Measured on the installed fonts: 14.87 MB of fonts carry 10.78 MB of PNG; base64 and the SVG markup are 3.73 MB (25 %), twice over in Beta. `sbix` (raw PNG strikes) would save about that, but how WidgetKit draws a colour-bitmap glyph through two masks at a non-native size has to be seen on the phone first; a trial is one loop baked both ways on one TestFlight build. |
| B-14 | Not done (time). Found while doing W-1: a loop's lanes i and i + 10 hold the same two pictures with the same seconds rule, so they could share one font file: 10 fonts a loop instead of 20, about 3.4 MB less a copy. Needs the table to allow a font named twice (and the guard test's "a font named twice" rule relaxed). |
| B-16 | Fixed. All fonts together are capped at 16 MB (`TOTAL_FONT_BYTES_CAP`; 14.87 MB now), printed and checked by every bake. |
| B-18 | Fixed. `bake.sh` checks the pinned versions in its scratch environment and rebuilds it when they differ; `WIDGET_BAKE_PYTHON` with other versions is refused unless `WIDGET_BAKE_UNPINNED=1`; `report.json` records Python's and each tool's version and whether they are the pinned ones, and every table entry the digest of the frames it was baked from (`inputDigest`). |
| B-19 | Fixed: `drawn_bake.py` sets the fixed `SOURCE_DATE_EPOCH` itself when it is not set. |
| B-20 | Fixed. `drawn_bake.py installed RUN` says whether the installed fonts and table are the run's byte for byte; `bake.sh --install` runs it after the install and fails otherwise, and without `--install` says whether they are; the tests now run after the install. The bake run here confirmed it: the committed frames bake to the committed fonts. |
| B-21 | Fixed: `SwiftAgrees` reads the frame rate, loop period, most lanes, scale, format, version and the loop and sequence names from WidgetCore's Swift. |
| B-22 | Partly: added break-it tests for a frame without alpha, frames on two canvases, paint on the tile's border, a run folder in the repository or a stranger's, an install with a breach, a loop of the wrong length, all the fonts over the cap; the edge, seam, halo, ground, line gap, wide glyph and plan tests were there. |
| B-23 | Fixed. `bake --out` refuses a folder in the repository and one that holds anything an earlier run does not leave (nothing is removed then); `install` stages every file first and swaps them in only when all copied. |
| B-31 | Fixed: one ligature reader (`lanes.ligatures`, `lanes.seconds_ligatures`) and one digit table, used by the font reader, the pulse reader, the timer-tail check and the shutter check. |
| B-32 | Partly: the bake's printing is one function (`print_clip`); the docstring stays (it is the tool's usage). |
| B-33 | Partly: a missing or malformed input file, a bad `--as`, and frames too faint to leave paint at the tile's size give one line and exit 2 instead of a traceback. |
| B-34 | Fixed: an option missing its value prints the usage; `--only`, `--catalog`, `--no-repro` with `--drawn`, and `--sequences` without it, are refused. |
| B-37 | Fixed: PROVENANCE.md has a table of what is installed now (each clip's plan, tile, bytes, memory; the total), the history marked as such. |
| (checks lane) | Done on request: the bake writes sequence A's arms-overhead frames into the table, `"overheadFrames": [51, 66]` (5.1 s to 6.7 s at 10 fps), found as `tools/widget-sim-check/timed_check.py` finds them (each played frame's ink top, the frames above the middle between the highest and the lowest; `drawn_bake.overhead_frames`), so the timed check reads them instead of re-deriving. The Swift table ignores the key (unknown keys are; the bundled-table tests decode it). Tested. |
| B-39 | Reported only (A must not change). Sequence A's frames were drawn at 12 fps and are sampled at 10 by the nearest frame, so one in six is dropped: a small regular hitch in the walk, twice a second. The fix is resampling (optical flow, as the loops were made) or drawing at 10 or 20 fps: a new A, Roger's call after he judges 1980.2. |

## Checks run here (Linux)

- `tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences --install`
  (pinned pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0, Python 3.13): every clip passes every check, the second bake is
  byte-identical (283 fonts and the table, 0 differ), the installed fonts are the bake's byte for byte; sequences A and B's 162
  fonts byte-identical to the committed ones. Baked three times in all (a standalone `drawn_bake.py bake` and two `bake.sh`
  runs, each baking twice): every font byte-identical every time; the last run added only `overheadFrames` to the table.
- `tools/widget-bake/tests/test_widget_bake.py`: 60 tests, OK (6 skipped: the rig's negative controls need the probe's poses),
  under the pinned tools and under this image's python3 (numpy 2.5.3, Pillow 12.3.0, fontTools 4.68.0).
- After merging the checks lane forward (`0deb1ebc`): `tools/widget-sim-check/tests` (49 tests) OK. Three of the checks lane's
  tests read what this lane moved or added, and were brought along: `test_names.py` reads the widgets' names from
  `Widget/DrawnFigure/DrawnFigureDiagnostic.swift` (`DrawnFigureCopy`); `test_timed_check.py` takes the frames' way on a table
  copy without `overheadFrames` and checks that the bake's `overheadFrames` agree with it. The CI workflow's paths follow.
- `tools/linux-check/run.sh --filter "BuildVariantGuardTests|ReleaseHarness|ProjectScheme"`: 13 tests, one failed and was fixed
  (the loop fonts' prefix had to be the needle list's last word; now any word of it); re-run after the merge and the fix:
  15 tests in 2 suites passed, with the Python suites (49 and 60 tests) OK.
- `tools/linux-check/app-typecheck/run-all.sh`: SceneRendering (full bodies, both configurations) and SceneRenderingTests,
  WidgetCore and WidgetCoreTests, every other package and test target, the App and the Widget in Debug, Release, Internal and
  Beta: 0 errors, 0 warnings (the App and Widget checked on the final sources). `silcheck.sh widget both`: 0 errors, 0
  warnings. The UITests step reports 6 errors, all in files this lane did not touch (`NSPredicate(format:)`,
  `executionTimeAllowance`, `NSNumber` as `CVarArg`: what swift-corelibs-foundation lacks), not from these changes. The run
  hit the session's background time limit after that step, before its slow-type-check report.
- `python3 tools/strings.py check`: the catalog matches the sources.

## What the Mac round must look at

- WidgetCoreTests (`DrawnFigureLoopsTests`, rewritten for the relay loops, the day reference, the kill switch, the lossy table)
  and SceneRenderingTests (`SceneDrawnFigureTests`: the painted scene draws the still with or without a moving picture; the light
  picture in a sketch is colourless) run only there.
- The app and widget zero-warning builds in Debug, Release, Internal and Beta; the release harness on all three shipping
  builds: the new Release-only needles (`DrawnFigureCopy`, `DrawnFigureDiagnostic`, `(prototype)`, `(MVP)`,
  `LongroadDrawnFigureStill`) must be absent from Release, and Internal and Beta must pass the new font-name and table checks.
- The simulator check (`tools/widget-sim-check.sh`): the prototype and the motion test move; the medium motion test's probe
  blinks with the 2 s pulse; the timed check reads sequence A's `overheadFrames` from the table.
- On the phone (next TestFlight): the six loops at 10 fps (was 30) look right and do not flicker (seated and knees are the
  states shown longest); Settings → "Moving widget figure (beta)" off makes both drawn widgets still within a reload, on again
  moves them; Reduce Motion stops the motion test; Bold Text changes nothing; a placeholder shows its caption over the moving
  figure.

## Questions for Roger

1. A-38: take the beta rows' words out of the Release bundle (a second strings table) before App Store submission?
2. W-29: show the WidgetAnimation MIT notice in the app before the drawn widgets ship beyond TestFlight?
3. W-3: short bursts instead of continuous motion before any public release (and a StandBy power measurement first)?
4. W-6: try one TestFlight build without the app's copy of the fonts (14.9 MB less)?
5. B-39: a new sequence A without the 12-to-10 fps hitch, after 1980.2 is judged?
