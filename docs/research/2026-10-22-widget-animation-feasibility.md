# Widget animation feasibility: timer-font loops for the Longroad scene

22 October 2026. Spike on branch `worktree-wf_dd3bd2e3-122-1` (base `77d408c`, the Field Notebook branch head). Inputs: the standalone MVP and handoff from `codex/widget-animation-handoff` ([handoff](../handoffs/widget-animation.md), [example](../../examples/widget-animation-mvp/)), the art and animation decisions ([ui-design-decisions.md](../specs/ui-design-decisions.md) D-UI-2…7 and D-UI-11, [ui-animation-plan.md](../plans/2026-10-08-ui-animation-plan.md)), and the production widget code on this branch (`Widget/`, `Sources/WidgetCore`, `Sources/SceneEngine`).

This is research, not an adopted change. Nothing in `App/`, `Widget/` or `Sources/` changed. Every number below is labelled **measured** (on this Linux machine, from files), **derived** (arithmetic from measured values) or **unverified** (a figure from elsewhere that nobody here has checked on a device).

## 1. Summary

- **The technique works in principle and is public API**: the system redraws `Text(date, style: .timer)`; picture fonts turn the seconds digits into frames; staggered lanes and a blink-font mask produce about 30 poses per second. The MVP measured 29.95 pose changes per second **in-app on the iOS 26.2 simulator**. Home Screen frame rate, power and memory on a real iPhone are **not measured** by anyone.
- **The rig can do what the handoff asks for slopes**: the prototype added here plants the support foot on a signed slope (−8° to +18°, covering Longroad's 0°, 5°, 11°, 18° tiers), solves the knees, pitches the shoe and leans the body for walk and run loops. A numeric check finds no sliding, no gap, no penetration and positive swing clearance in all 22 gait × slope cases, and catches 6 of 6 injected faults.
- **The catalog does not scale with Longroad's scene axes.** Frames must be opaque (transparent lanes ghost), so the backdrop is baked into every frame and every independent axis multiplies the number of loops. One loop costs about 0.55–0.71 MB of fonts (measured) per bundle copy. The full production combination space (two moving postures × 4 slopes × 4 skies × 5 bodies, before spirit and position) is 160 loops, about 98 MB per copy (derived).
- **Memory is the hard unknown.** One 30-frame loop decodes to 21.2 MB at 420 px and 31.2 MB at the 510 px a 3× systemSmall widget needs (derived), against the spec's widget budget of < 15 MB target and 30 MB hard limit (spec 11.6, from a 2022 forum crash log, unverified as current). Which process pays for decoding (extension or Home Screen host) is undocumented.
- **It conflicts with several existing decisions**: the widget was planned as a still frame (D-UI-3, animation plan step 5); tinted and Lock Screen modes need separate figure and backdrop layers that baked frames cannot provide; position along the hill (u, û) and spirit (cadence, foot lift, head pitch) are either dropped or multiply the catalog; Longroad has no downhill meaning.
- **Recommendation**: keep the still widget for the first release (option A); run a one-evening device measurement of the MVP before spending art time; if the numbers are acceptable, add a small walk/run loop catalog as a later enhancement on full-colour Home Screen widgets only, with the adapter falling back to the existing still (option B). Section 9 lists the decisions Roger has to make.

## 2. How the timer-font technique works (from the example code)

Source files: `examples/widget-animation-mvp/Shared/Runner*.swift`, `Tools/font_builder.py`, `Tools/bake_runner_fonts.py`.

1. **The system owns the clock.** `RunnerGlyph` draws `Text(date, style: .timer)` with a custom font at a fixed size, right-aligned in a frame nine glyphs wide, offset so that only the last two digits (the seconds) are visible in a square slot, with `en_US_POSIX` locale and left-to-right layout so the digit string is predictable. WidgetKit re-renders timer text without a new timeline entry; the widget's provider returns a single entry with policy `.never`.
2. **Picture fonts.** Each frame is a JPEG (quality 88) embedded as an OpenType `SVG ` glyph. A `liga` feature folds every seconds pair `00`…`59` into that one picture glyph, so whatever second the timer shows, the font draws the same frame. One font per frame: 30 fonts for a 30-frame loop.
3. **The shutter.** `LongroadBlink` maps even seconds to a full square and odd seconds to an empty glyph. Used as a mask, it shows its content for one second out of two.
4. **Lanes.** Sixty lanes cover two seconds. Lane *i* uses frame font `i % 30` and a timer and mask shifted by *i*/30 s. Because the masks of neighbouring lanes open 1/30 s apart and frames are opaque, the top-most open lane changes 30 times per second. Lanes 30–59 sit under an extra one-second gate so the tail of one cycle cannot cover the start of the next; frame 0 sits underneath as a base.
5. **Alignment.** All timers share one reference date (`RunnerTiming.referenceDate`: the current minute minus 60 s); recreating dates per lane would desynchronise the stack.
6. **Accessibility.** `RunnerAnimation` reads `accessibilityReduceMotion` and shows a poster image instead.

Consequences that drive everything below:

- **Opaque frames are mandatory** in this lane scheme; with transparency every open lane would show at once (the handoff calls these ghost poses). So the figure cannot be laid over a separately drawn backdrop: sky, road and figure are one picture.
- **The loop is exactly one second.** Longer loops need a different glyph-per-second bank plan (the original WidgetAnimation project used 15 glyphs per font). In a one-second loop the gait cycle is one stride per second (120 steps per minute) for walk and run alike; cadence cannot vary continuously.
- **Every frame is a separate font file** that must be bundled into, and listed in `UIAppFonts` of, every target that draws it.

## 3. Prototype delivered in this spike

All under `examples/widget-animation-mvp/`; see the example README for commands.

| Piece | What it does | Verified how |
| --- | --- | --- |
| `Tools/slope-rig.js` | Pure rig shared by browser and Node. Walk (duty 0.60, double support) and run (duty 0.36, flight phase) loops on a signed slope. Stance in three contact phases: heel strike pivoting on the heel, flat foot, push-off pivoting on the toe tip (the shoe crop is rigid). Swing follows a Hermite path relative to the road that leaves and lands at road speed. Two-bone knee IK, hip lowered so no ankle exceeds 98.5 % of the leg. Stride shortens on both inclines; lean grows uphill (0.45 °/°) and eases downhill (0.30 °/°). Supported range −8°…+18°. | `check_contact.mjs` (below) |
| `Tools/source-renderer.html` | New `configureScene`, `renderSceneFrame`, `sampleScene`, `contactSheet` draw the eight atlas parts on that rig, with clear / cloudy / rain skies and road marks that scroll at stance-foot speed (half a stride apart, so the pattern wraps). The original `renderFrame` is untouched. | Exporter asserts the page's poses equal the Node rig's (max difference 5.4 × 10⁻¹⁴ units). Re-export of the original runner with the modified page is pixel-identical to the unmodified page on this machine. |
| `Tools/check_contact.mjs` | Numeric foot-contact check, 1,200 samples per loop over two loops: slip of planted sole corners in world space, contact gap, penetration of either foot, swing clearance, reach, knee direction, joint jumps (seams, pops), double support for walk and flight for run. `--negative-control` injects a level gait on ±8° roads and a road scrolling 5 % slow. | 22/22 cases pass (`Evidence/slope-contact-report.json`); 6/6 injected faults caught. |
| `Tools/banks.json`, `export_frames.mjs --banks`, `bake_runner_fonts.py --banks`, `configure_resources.py --catalog` | Manifest-driven multi-bank pipeline: one directory of frames per bank, fonts with unique per-bank family names (`<prefix><frame>-Regular`, checked for PostScript validity and collisions), a scene catalog, one poster image set per bank, a `UIAppFonts` list, decoded-memory figures, and an optional check that `project.yml` declares every font. Without the new flags the scripts behave as before. | 9 banks exported headlessly with the preinstalled Chromium; 240 new fonts baked; 271 fonts re-opened with fontTools and checked (name, `SVG `, `GSUB`, digits). `--check-project` correctly reports that the MVP's `project.yml` lists none of the new fonts. |
| `Evidence/slope-banks/*.png` | Contact sheets of all 30 frames for 8 new banks (walk at 0°, +5°, +11° cloudy, +18° rain, −8°; run at 0°, +11°, −8° cloudy). | Visual review (section 8 lists the visible weaknesses). |
| `Adapter/` | Swift adapter sketch from `SceneParameters` to banks (section 7). | `Adapter/linux-probe.sh`: 11/11 tests on Linux, Swift 6.2, against the real SceneEngine sources, zero warnings. |

Environment notes: Pillow and fontTools were installed into a scratch virtual environment through the proxy (they are build-time tools of the example, not app dependencies). Playwright came from the global install (`PLAYWRIGHT_MODULE_PATH=$(npm root -g)/playwright`). On this Linux Chromium the original runner's re-export differs from the checked-in frames (up to about 11,800 pixels per frame, max channel delta 134) both with and without this spike's changes, so frame bytes depend on the browser build; the handoff's "pixel-for-pixel" claim holds only on the machine that produced them.

## 4. Resource numbers

### 4.1 Font bytes (measured)

| Bank | Picture font bytes (30 fonts) |
| --- | --- |
| Installed fixed runner (`Longroad2DRun0…29`) | 545,648 (+ 1,132 shared blink font = the README's 546,780) |
| walk 0° clear | 582,288 |
| walk +5° clear | 594,480 |
| walk +11° cloudy | 636,472 |
| walk +18° rain | 710,884 |
| walk −8° clear | 598,824 |
| run 0° clear | 574,408 |
| run +11° clear | 599,104 |
| run −8° cloudy | 621,004 |
| **9 banks + blink** | **5,464,244** |

Source: `Evidence/slope-banks/scene-catalog.json`. New banks average 614,683 bytes. Detail costs bytes: rain streaks and a steep road add about 20 %. Hand-drawn final art with texture (D-UI-5, D-UI-6) will compress worse than this flat cartoon atlas; assume at least the +18° rain figure per bank until real art is baked.

### 4.2 Catalog size (derived)

The MVP bundles every font in both the app and the extension (`project.yml`). A shared framework or the extension alone could hold one copy; the app only needs them for an in-app preview.

| Catalog | Loops | Fonts (per copy, at 0.61–0.71 MB per loop) |
| --- | --- | --- |
| Minimal: walk + run × 4 slope tiers, clear sky, level body | 8 | 4.9–5.7 MB |
| Handoff example: 3 bodies × 3 slopes × 3 postures × 3 skies | 81 | 50–58 MB |
| Production axes: walk + run × 4 slopes × 4 skies (incl. empty) × 5 body tiers (cane on the oldest) | 160 | 98–114 MB |
| … × 4 spirit tiers (cadence, foot lift, head pitch) | 640 | 393–455 MB |
| … × position u quantised to 5 places | 3,200 | about 2 GB |

The still postures (standing, reading, resting) need no loop: the existing still renderer draws them.

### 4.3 Decoded frame memory (derived) against the widget budget

A decoded RGBA frame is width × height × 4 bytes.

| Frame edge | Per frame | Per 30-frame loop |
| --- | --- | --- |
| 256 px | 262,144 B | 7.5 MiB |
| 420 px (MVP export) | 705,600 B | 20.2 MiB (21.2 MB) |
| 510 px (about 170 pt × 3, a systemSmall on a 3× iPhone; size unverified per model) | 1,040,400 B | 29.8 MiB (31.2 MB) |

Budgets: Longroad's spec section 11.6 sets the widget extension target below 15 MB with a 30 MB hard limit ("超限被 Jetsam 杀死并卡在占位视图"). The 30 MB figure comes from an `EXC_RESOURCE RESOURCE_TYPE_MEMORY (limit=30 MB)` crash log quoted in an Apple Developer Forums thread from September 2022 ([thread 713561](https://developer.apple.com/forums/thread/713561)); the accepted answer is from a forum user, not an Apple engineer, and Apple's WidgetKit documentation does not state a number. **Treat 30 MB as unverified for iOS 26.**

What is not known:

- **Which process decodes the frames.** WidgetKit archives the view hierarchy; live timer text is redrawn by the system after the extension has exited. If the host decodes the picture glyphs, the cost lands outside the extension's budget but still on the device (and is invisible to Longroad's MetricKit). If the extension rasterises them while building a snapshot, one 510 px loop alone exceeds the 30 MB limit. Not documented; needs Instruments on a device.
- **Lane layers.** Sixty masked text lanes could each get their own backing store (60 × 1.04 MB at 510 px = 62 MB, derived upper bound) or be flattened by the renderer. Unknown.
- **Caching.** Whether glyph images are cached across seconds or re-decoded on each change. Unknown.

### 4.4 Energy, Low Power Mode, Reduce Motion

- **Energy (unmeasured).** With 30 lane changes per second the host must redraw and composite the widget about 30 times per second whenever it is on screen, which keeps the display pipeline busy on an otherwise static Home Screen. No measurement exists. Longroad's own MetricKit cannot see Home Screen (host) energy, so the measurement must use a device-level method (battery drain over a fixed screen-on period with and without the widget, Instruments Power Profiler, thermal state). The procedure in [release/xcode27-upgrade-and-energy.md](../release/xcode27-upgrade-and-energy.md) can host it.
- **Low Power Mode (unverified).** No Apple documentation found on whether timer text in widgets is throttled in Low Power Mode. `ProcessInfo.isLowPowerModeEnabled` is readable when the extension builds a timeline, but the extension does not run when the mode toggles, so a widget built before the switch keeps animating until its next reload. The adapter sketch falls back to the still when the flag is set at build time; that is all an app can do.
- **Reduce Motion.** `accessibilityReduceMotion` is available in widget views; the MVP shows a poster. The adapter does the same.
- **Always-On and StandBy (unverified).** With reduced luminance the system updates widgets rarely; a timer stack would freeze on an arbitrary lane. The adapter shows the still when `isLuminanceReduced` is true.
- **Tinted, clear and Lock Screen modes.** The production widget splits backdrop and figure into two layers and marks the figure `.widgetAccentable()` (`Widget/Views/LayeredSceneView.swift`); in non-full-colour modes it draws monochrome shapes. Opaque baked frames cannot be split, so these modes must use the still (the adapter does). The accessory families (`.accessoryRectangular`, `.accessoryCircular`, `.accessoryInline`) are never animated.
- **systemMedium.** The production widget offers systemSmall and systemMedium (the MVP offers small and large). Medium is about 2:1; square frames would need their own 2:1 banks or a square inset.

## 5. App Review and guideline risk

Quoted from the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (fetched 22 October 2026; the page shows no revision date):

- **2.5.1**: "Apps may only use public APIs and must run on the currently shipping OS. […] Apps should use APIs and frameworks for their intended purposes and indicate that integration in their app description." The technique uses only public API, but a timer text style used as a frame clock and fonts used as image containers is arguably not the intended purpose. This is the main risk; it is a judgement call by a reviewer, not a rule violation on its face.
- **2.4.2**: "Design your app to use power efficiently […]. Apps should not rapidly drain battery, generate excessive heat, or put unnecessary strain on device resources." Applies if the measurement in 4.4 shows a material drain.
- **2.5.16**: "Widgets, extensions, and notifications should be related to the content and functionality of your app." Satisfied: the scene is the app's content.

Unverified: whether App Store apps currently ship this technique (the MVP's references describe it and Custom-Widgets ships a "Live Widget" built on it; no App Review outcome is documented in either). An unannounced iOS change to timer-text rendering or font handling could also break it silently, as Custom-Widgets reports for the unrelated private rotation API in iOS 26.3. Mitigation in any integration: a compile-time switch, and the still widget as the always-available fallback. Longroad has an Apple Developer membership question open for App Review consultation (progress.md section "owner 待定"); this would be a good question for it.

## 6. Fit with the existing art and animation decisions

| Decision | Fit | Notes |
| --- | --- | --- |
| D-UI-2: final art is hand-drawn, not code-drawn | Compatible | Fonts carry any bitmap. Frames would be rendered offline from the final hand-drawn parts on the code rig; the MVP's atlas is a placeholder. |
| D-UI-3: one artist, layered backdrop and figure parts; "组件不另画：app 用同一套画渲染静帧" | Partly | No extra drawing is needed, but the widget would show baked loops rather than stills, and the backdrop/figure layering is flattened into each frame. Catalog size, not drawing, becomes the cost. |
| D-UI-4: smooth motion at the display rate, everything rigged in code | Conflicts in degree | In-app motion stays Metal at 60/120 fps. The widget would run at a target of 30 fps (unmeasured on the Home Screen) with a fixed one-second loop: cadence cannot follow `Spirit.cadenceScale`, and springs, secondary motion and transitions between states do not exist inside a baked loop. |
| D-UI-5, D-UI-6: detailed parts with mesh deformation | Compatible, costly | Mesh-deformed detailed art bakes fine but compresses worse (section 4.1). |
| D-UI-7: spirit only through head pitch, foot lift and cadence | Conflicts | Each spirit tier is a separate loop (×4 catalog), or the widget drops spirit. Dropping it in the widget is consistent with the plan's widget stills, which already freeze the cadence. |
| D-UI-11: app icon, back view | No conflict | The icon camera applies only to the icon; scene loops stay side view as D-UI-11 requires. |
| Animation plan §5 and step 5: one `RigCore`, Metal in-app, CPU still in the widget; widget memory about 30 MB; "组件只走 CPU 后端，按组件尺寸直接画一张合成图" | Conflicts | A loop is 30 composited pictures instead of one, and the decoded loop alone exceeds the 15 MB target at 420 px and above. The pure `RigCore` plan helps: the same pose math could render loop frames offline (the JavaScript rig here would be replaced by `RigCore` + the CPU renderer). |
| Spec 10.1 / 10.2: position u along the hill and the dashed projection û | Conflicts | Baked frames fix the camera and the figure's place. The animated widget either drops u and û (the figure walks in place), quantises them (×5 or more), or overlays an opaque tile on the still scene with visible seams. |
| SceneEngine slope tiers 0°, 5°, 11°, 18° (`SlopeTier`, `SceneConstants.Scene.Slope`) | Conflicts with the handoff | Roger's handoff list asks for uphill, level and downhill. The scene model has no downhill: slope encodes today's state, steeper is harder. The rig supports −8° and the adapter would never request it unless the scene model defines a meaning (the LP4 design separates slope and spirit inputs but adds no downhill). |
| Sketch states (`SketchFlags`: dashed ground, empty sky, line-art figure) | Needs fallback | A full-colour loop must not paint over "today is not known". The adapter keeps sketch states on the still renderer; an empty sky would need its own banks. |

## 7. Adapter design (scene outputs → scene keys)

Sketch: [`examples/widget-animation-mvp/Adapter/WidgetAnimationAdapter.swift`](../../examples/widget-animation-mvp/Adapter/WidgetAnimationAdapter.swift), tests next to it, `linux-probe.sh` to build it against the real `SceneEngine`. It reads only what SceneEngine already decided; it creates no meanings, thresholds or health mappings.

**Inputs.** `SceneParameters` (from `SceneSnapshot.base` or a `SceneWidgetEntry`, both already in the widget) and a `WidgetAnimationEnvironment` filled by the widget view from `accessibilityReduceMotion`, `isLuminanceReduced`, `widgetRenderingMode` and `ProcessInfo.isLowPowerModeEnabled`, plus whether the catalog's fonts are registered.

**Key.** `WidgetAnimationKey(gait, slopeDegrees, sky, bodyTier, cane)`, every field independent:

| Field | From | Mapping |
| --- | --- | --- |
| gait | `posture` | `.walking` → walk, `.running` → run; `.standing`, `.reading`, `.resting` → no key (still scene) |
| slopeDegrees | `slopeDegrees` (`SlopeTier.degrees`) | rounded to whole degrees: 0, 5, 11, 18 |
| sky | `weather`, `sketch.emptySky` | clear / cloudy / rain; nil weather or `emptySky` → `empty` |
| bodyTier | `body.spineCurvature` | nearest entry of `SceneConstants.Scene.Body.spineCurvature` (0…4, ties toward level); `lockedBody` → 2 (level) |
| cane | `body.usesCane` | as is |

Not in the key, on purpose: spirit (cadence is fixed by the one-second loop; tiers would multiply the catalog), position u and projection û (fixed camera), `figureOpacity`, subtitle and age line (drawn by the existing caption views around the picture, not in it), `keyframePhase` (the loop supplies its own phase).

**Resolution order and fallbacks.** The answer is either `.loop(bank, substitutions)` or `.still(reason)`, where *still* means "draw the existing production scene (`LayeredSceneView`) with the same parameters". Nothing is silent:

1. Environment: Reduce Motion, reduced luminance, non-full-colour rendering, Low Power Mode, missing fonts → still.
2. Sketch states `figureSketch` or `dashedGround` → still.
3. Posture without a loop → still.
4. Exact catalog match (and a complete 30-font bank) → loop.
5. Same gait, sky, body tier and cane, slope within ±2° and not across level → loop, with `.slope(requested:shown:)` reported.
6. Anything else → still with `.noBank(key)`. Body, cane, gait and sky are never substituted: a missing older-body bank is a still of the older body, never a loop of a younger one.

**Catalog.** `WidgetAnimationCatalog` decodes the `scene-catalog.json` the bake script writes; `bodyTier` and `cane` decode with defaults (level, no cane) so the format can grow additively, like Longroad's storage contracts.

**Where it would plug in (not done).** The widget's `SceneEntryView` would ask the adapter for a selection and either build the timer-font stack for the bank's `fontPrefix` or fall through to `LayeredSceneView`. The provider keeps its existing timeline (the scene changes at settlement, weather transitions, posture intervals and 20:00); each entry carries its own `SceneParameters`, so the selection changes with the timeline and no per-frame work or extra reloads are needed. `RunnerAnimation` and `RunnerLane` would take the font prefix as a parameter instead of the hard-coded `Longroad2DRun`.

## 8. Limits of this spike

- The art is the MVP's placeholder atlas. On slopes the knee shows the crop overlap of thigh and shin parts, arms are partly hidden behind the torso, and the torso is a rigid crop rotated by the lean; final art needs the RigCore + mesh pipeline of the animation plan.
- The JavaScript rig is a stand-in for the planned Swift `RigCore`; its numbers (stride, duty, lean coefficients) are visual first guesses, not tuned against the motion lab's walk-cycle gate.
- The contact check verifies geometry, not appearance: that the planted sole corners do not move in world space, touch the road and never cut into it. A reviewer still has to look at the loops (contact sheets in `Evidence/slope-banks/`).
- No new loop was installed on a device or simulator; no frame rate, memory or energy figure is measured here.

## 9. Integration options and recommendation

**A. Still widget (current plan).** The widget keeps drawing one composited still per timeline entry with the existing renderer; motion lives in the app (Metal). Cost: none. Risk: none new. Meets D-UI-3, the animation plan and spec 11.6 as written.

**B. Small loop catalog on top of the still widget.** Full-colour systemSmall Home Screen widgets show a baked loop when the adapter finds an exact bank; everything else stays on the still renderer. Start with walk and run at the four slope tiers, clear sky, level body (8 loops, about 5–6 MB per bundle copy; fonts only in the extension). Add skies or body tiers one at a time, each priced at about 0.6–0.7 MB per loop. Accepts walking in place (no u / û) and no spirit in the loop. Gate: device measurement first (memory of the extension and of the Home Screen with and without the widget, 30-minute screen-on battery delta, thermal state, 60-second and 1-hour playback, Low Power Mode, lock/unlock), a compile-time switch, and App Review consultation.

**C. Runtime-composited frames.** The app renders the current scene's loop frames at the widget's exact size into the App Group whenever the snapshot changes, and the widget reveals them with a bundled shutter font over `Image` lanes. Covers every combination including position and body without a catalog. Not implemented or verified anywhere in this repository; the MVP handoff cites Motionary's description only. Open questions: the app must run to render (background time), images decoded in the extension likely exceed the memory budget at full size (section 4.3), and the archive size of 60 image lanes is unknown. A separate spike.

**Recommendation.** A for the first release. Before any art time is spent on loops, run the MVP on Roger's iPhone with the measurement list in option B (one evening; the MVP already installs). If memory and energy are acceptable, plan B as a post-launch enhancement with the adapter in this spike as its starting point; keep C as research.

**Decisions for Roger**

1. Should the Home Screen widget animate at all, given D-UI-3 and the animation plan's still widget? (If no, the rest is moot.)
2. If yes, which scene axes may the animated widget drop: position u and the dashed projection, spirit, body tiers, sky variants? Each kept axis multiplies the font payload (section 4.2).
3. Is there any scene meaning for downhill? The handoff asks for it; SceneEngine has none. Until there is, the adapter never requests a negative slope.
4. Is the App Review risk under guidelines 2.5.1 and 2.4.2 acceptable, and should it be raised in an App Review consultation first?
5. Is an app-size increase of about 0.6–0.7 MB per loop acceptable, and what ceiling?
6. Should option C get its own research spike?
