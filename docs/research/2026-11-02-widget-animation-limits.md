# How far a Home Screen widget can animate the watercolor figure

2 November 2026. Branch `claude/widget-anim-research` (base `claude/player-smooth` at `1716ac3`). Builds on the
[22 October feasibility spike](2026-10-22-widget-animation-feasibility.md) (how the timer-font technique works, the slope rig,
the adapter, the first resource numbers) and re-checks what was time-sensitive there. Roger's question: within the system's
rules, how far can a Home Screen widget animate **our** figure (her watercolor parts on our rig), not the cartoon runner?

Research and a prototype only. Nothing in `App/`, `Widget/` or `Sources/` changed. New files are under
`examples/widget-animation-mvp/` (tools, two banks, a test widget, evidence) and `docs/specs/ui-mocks/widget/` (media). Labels:
**measured** (on this Linux machine, from files), **derived** (arithmetic from measured or documented values), **documented**
(Apple's documentation, quoted), **reported** (forums, GitHub; not checked here), **unverified** (nobody has checked it on a
device).

## 给 Roger 的中文摘要

- 能动，但只在主屏全彩的小号组件里：每秒最多约 30 帧，走路循环正好 1 秒（比现在 app 里快 8%）。
- 用她画的小人烘出来的 30 帧，每个循环约 1.4 MB 字体，解码后约 30 MB 内存，正好顶到组件的内存上限，这是最大风险。
- 我找到一个新办法：只让「小人」这一小块动（透明），天空、山坡照常画。内存降到约 5 MB，天气、位置都还能变，中号组件也能用。
- 但这个办法要求系统同时刷新 180 个计时器，手机上没试过；如果不同步，会看到两个小人或者小人闪一下。
- 着色/透明主屏、待机（StandBy）、锁屏都只能显示静图。
- 苹果工程师在论坛上说过这是「不被支持的技巧，可能耗电」，审核有风险。
- 我已经把两个测试组件加进了现有的测试 app（整画版、透明小人版）。请你按第 6 节用一个半小时在手机上测：帧数、内存、耗电。
- 测完再决定要不要改规格（现在规格写明组件不做肢体动画）。

## 1. Summary

- **Ceiling (derived, Home Screen unmeasured):** 30 poses per second, one-second loops for the walk (longer loops cost
  proportionally more), full-colour **systemSmall** on the Home Screen; tinted and clear Home Screens, StandBy, the Lock Screen
  and Always-On show a still. With the backdrop baked into every frame (the MVP's scheme), one watercolor loop costs
  **1.43 MB of fonts and 29.8 MiB decoded at 510 px** (measured; 170 pt at 3x), at the 30 MB widget limit by itself, and a
  catalog of scene variants does not fit an app bundle (192 loops would be 275 MB, derived).
- **New: a figure-only lane scheme.** If each of the 60 lanes is open for exactly 1/30 s (two shutters on opposite parities),
  only one lane is ever visible and the pictures may be transparent: the figure alone over the widget's ordinary backdrop. The
  arithmetic holds at every millisecond (measured by simulation); our figure sweeps only 113 x 205 px of the 510 px picture
  (8.9 %), so a loop decodes to **2.7–4.8 MiB** (measured) and sky, weather, position u and û stay live, which also makes
  systemMedium possible. Whether iOS updates all 180 timers in one pass is **unverified**: if not, a frame shows two figures or
  none. A test widget for exactly that is now in the MVP.
- **Prototype (measured):** the app's own walk (FigureRig set C in its existing loop mode, `WalkParameters.loopSeconds` = 1),
  drawn with her parts on the systemSmall picture and baked with the MVP's font tools. The seam is exact (frame 30 equals frame 0:
  0 pixels differ; the step across the seam is a normal step), the planted shoe stays within ±1.4 px (3x) of the line's centre
  in all 30 frames, inside the 4.8 px pencil line.
- **Risk:** public API used for something it was not made for. An Apple DTS engineer (July 2024) called it "a hack … not
  supported by the system and cannot be recommended … can cause battery drain" (reported). No App Review outcome is published.
  The private clock-hand rotation broke for apps built with Xcode 26.1+ and needed a second workaround for iOS 27 (reported);
  avoid it.
- **Conflicts:** spec 10.2 and 10.6 forbid limb animation in the widget; D-UI-3, D-UI-13's as-built note, R-P6-6 and the
  animation plan assume a still; spec 11.6's memory target is 15 MB. Any yes after the device test is a spec amendment.
- **Next:** the one-sitting device test (section 6). Decide after it.

## 2. What iOS allows today (iOS 26, iOS 27)

Checked 2 November 2026. Roger's phone runs iOS 27.2 beta (MVP evidence, 14 October); the repository's Xcode Cloud notes
mention Xcode 27.1.

| Topic | What holds | Label and source |
| --- | --- | --- |
| Reload budget | "For a widget the user frequently views, a daily budget typically includes from 40 to 70 refreshes … every 15 to 60 minutes." Entries "at least about 5 minutes apart". Not counted against the budget: app in the foreground, audio/navigation, Now Playing, "The widget performs an app intent", "The widget performs an animation", locale, Dynamic Type or accessibility changes; StandBy refreshes "at a system-defined rate". | Documented: *Keeping a widget up to date* |
| Entry animations (iOS 17+) | Changes between timeline entries animate by default; `.transition`, `.contentTransition`, `.animation(_:value:)` and all built-in transitions work; "Animations in widgets and Live Activities have a maximum duration of two seconds." `Transaction` is not available. No animation in Always-On. | Documented: *Animating data updates in widgets and Live Activities*; HIG Widgets; WWDC23 10028 |
| Interactive widgets | Only `Button` and `Toggle` with an `AppIntent`. "As soon as your perform returns, the system will immediately initiate a reload … reloads initiated from an interaction are always guaranteed to occur." So a tap can switch which loop plays, or start a one-shot (below), and the switch itself can animate for up to 2 s. Latency from tap to new frame: unmeasured. | Documented: WWDC23 10028; *Keeping a widget up to date* |
| Live timers | `Text(date, style: .timer)` counts up or down without the extension running; `Text(timerInterval:pauseTime:countsDown:showsHours:)` stops at `pauseTime`; `ProgressView(timerInterval:countsDown:)` fills continuously. In a widget the timer text "becomes horizontally flexible" and needs a fixed frame. Custom `ProgressViewStyle`s do not advance (this repository's iOS 26.2 simulator check, `PlaceholderTimerTrack`). `.timer` rounding was reported inconsistent on iOS 17. | Documented: *Displaying dynamic dates*, `Text.init(timerInterval:…)`; measured in repo (simulator); reported: WidgetAnimation issue 2 |
| Rendering modes | Full colour: Home Screen, StandBy (background removed), CarPlay. Accented (tinted and clear "Liquid Glass" Home Screens): "Tints opaque images with a single white color", transparent content keeps its opacity and is tinted white, the background is replaced by glass. Vibrant: Lock Screen and StandBy at night (red). `widgetAccentedRenderingMode(.fullColor)` applies to images, not text. | Documented: *Optimizing your widget for accented rendering mode and Liquid Glass*; HIG Widgets (updated 13 Oct 2026) |
| StandBy | Two systemSmall widgets "scaled up so they fill the Lock Screen", background removed; red monochrome in low light; a non-removable background makes the widget ineligible. The scale is about 2.3–2.6x on a 402 x 874 pt iPhone (derived from "half the screen"). | Documented: HIG, *Adding StandBy and CarPlay support*, `containerBackgroundRemovable`; scale derived |
| Always-On, `isLuminanceReduced` | "the system doesn't perform animations to preserve battery life in Always On". | Documented |
| Reduce Motion | `accessibilityReduceMotion` is readable in the widget view; an accessibility change reloads the widget outside the budget. | Documented (budget page); the MVP shows a poster |
| Low Power Mode | Nothing documented. One report: the private clock-hand rotation "ticks" in Low Power Mode and is smooth otherwise. The flag is readable only when the extension builds a timeline. | Reported: ClockHandRotationKit issue 11 (Nov 2025); unverified for timer text |
| Extension memory | Still no Apple number. `EXC_RESOURCE … (limit=30 MB)` for widget extensions in a forum post of August 2026 (iOS 17/18), as in 2022. Which process decodes the picture glyphs (extension or Home Screen) is undocumented. | Reported: Apple Developer Forums 842805, 713561; unverified for iOS 26/27 |
| iOS 27 | WWDC26 "WidgetKit foundations": "New in macOS, iOS, and iPadOS 27, the system extra large portrait family is now available" (the HIG's size table still lists it for visionOS only); test full colour, tinted and clear; nothing on animation, timers or memory. ActivityKit docs now mention landscape and limited-width Dynamic Island presentations. | Documented: WWDC26 session 277, HIG, ActivityKit docs |
| Live Activities | Up to 8 hours active, up to 12 on the Lock Screen; 4 KB of state; images no larger than the presentation; the same 2 s animation limit; timer text supported. | Documented: *Displaying live data with Live Activities* |

## 3. The techniques, ranked

Ranked by public-API safety first, then breakage risk, then smoothness and cost.

| # | Technique | API status | What it can move | Smoothness | Cost | Breakage and review evidence |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Entry transitions (`.transition`, `.contentTransition`, `.animation`) on reload or tap | Documented, intended | Between two states only: a slide of the figure from u to u′, a cross-fade of pose snapshots, a pushed caption | Display rate, ≤ 2 s | Nil | None. Safe today. |
| 2 | `ProgressView(timerInterval:)`, system linear style | Documented, intended | A growing bar; possibly a mask for a wipe (sun-up, path reveal; mask use unverified) | Display rate, continuous | Nil | None; already used for the focus track. |
| 3 | Timer-font picture lanes, opaque stack (the MVP) | Public API, off-label | Any 30-frame loop, backdrop baked in | 30 poses/s (29.95 measured in-app on the iOS 26.2 simulator; Home Screen unmeasured) | 1.43 MB fonts and 29.8 MiB decoded per watercolor loop at 510 px (measured) | DTS: "a hack … not supported … can cause battery drain" (Jul 2024). WidgetAnimation issue 3 (Dec 2025): "stopped working in iOS 26.2" when built with Xcode 26.1.1, fine with 26.0.1; which technique is unclear and nobody confirmed it. Against that: Custom-Widgets keeps its "Live Widget" on this technique and requires iOS 27.0 (README, September 2026), and Roger saw the MVP move on iOS 27.2 beta (app or Home Screen not recorded). Review: 2.5.1 "intended purposes", 2.4.2 power; no published outcome. |
| 4 | Timer-font lanes, **exclusive** windows (new; section 4.5) | Same as 3 | The figure alone, transparent, over the live backdrop | 30 poses/s if iOS updates all timers together (unverified) | 0.13–0.76 MB fonts, 2.7–4.8 MiB decoded per loop (measured) | Same as 3, plus 180 timer views instead of about 120. Untested on a device. |
| 5 | One-shot variant of 3 or 4: every timer a `Text(timerInterval:pauseTime:)` stopping at the same moment | Same as 3 | A gesture once (a wave after a tap, a few steps after a new day's picture), then the frame at the stop time holds as a still | As 3 | As 3 for the clip's frames; energy only while it plays | Same as 3, but bounded energy is a better story for 2.4.2. Arithmetic checked (simulation: one frame after the stop). |
| 6 | 3–5 inside the focus **Live Activity** (Lock Screen, Dynamic Island) | Same as 3 | The figure walking during a focus session | As 3 | As 3; Lock Screen presentation is small | Live Activities are bounded (8 h) and tied to an activity, which fits the focus session; spec 10.6 allows only a pose snapshot there today. Pixel Pals animates pets in the Dynamic Island (reported, technique not public). Unverified. |
| 7 | SF Symbol effects | Documented for apps | Symbols, not our painted figure | Transitions only in widgets (unverified for indefinite effects) | Nil | Not useful for the figure. |
| 8 | Private `_clockHandRotationEffect` (ClockHandRotationKit, ClockHandKit) | **Private** | Rotating layers (limbs as clock hands) | Display rate | Small | Breaks guideline 2.5.1 outright. Stopped rotating for apps built with Xcode 26.1+ on iOS 26.1+ (Nov 2025; the workaround was building with Xcode 26.0.1); ClockHandKit rebuilds the private effect at runtime and needed `honorIdealizedDate` for iOS 27 (Oct 2026); Custom-Widgets moved its second hand to a font for this reason. Do not use. |

Also checked: `Text(date, style: .relative)` ticks every second like `.timer` but its string changes length, so it is a worse clock
for lanes; App Store listings such as Lively Widget advertise "frame-by-frame animated widgets" without saying how
(apps.apple.com was not reachable from this session).

## 4. How far it can go for our figure

### 4.1 Frame rate

- **30 poses per second** is the practical ceiling: 60 lanes over two seconds, a new top lane every 1/30 s. The timer arithmetic
  gives 29.99 changes per second over two minutes with no wrong frame (measured by simulation, `simulate_lanes.py`); the MVP
  measured 29.95 in-app on the simulator (14 October). The Home Screen rate on a phone is unmeasured.
- 60 fps would need 120 lanes and twice the frames per second; nothing suggests the Home Screen would deliver it, and the app's
  own cap is 30 fps (progress, smooth player). Not recommended.
- Fewer frames are possible and cheaper: 15 fps needs 30 lanes over two seconds (slow motion such as breathing).

### 4.2 Loop length and our walk's period

- The walk's cycle is **1.08 s** at Steady (`WalkGait.c.cycle`), divided by the spirit's cadence: Go 0.98 s, Steady 1.08 s,
  Care 1.20 s, Recover 1.35 s (`WalkParameters.labSpirits`).
- A loop must last a whole number of seconds that divides 60 (the seconds pair wraps each minute). The rig already has a loop
  mode for widget loops (`WalkParameters.loopSeconds`): one cycle lasts exactly that long, breathing (3.6 s) is off and the scarf
  flutters once per loop, so the whole pose repeats. With `loopSeconds = 1` the walk is retimed by 8 % (111 → 120 steps per
  minute); the stride, foot placement and contact are phase-based and unchanged. This is what the prototype bakes.
- Longer loops (derived; arithmetic checked by simulation for 2, 4 and 6 s): keep 60 lanes; lane i uses its own font (60
  fonts) holding L/2 glyphs, chosen by the seconds value s as ((s + 1) mod L) / 2. Even L only (2, 4, 6, 10, 12, 20, 30, 60 s);
  an odd L stores every frame twice. Cost grows with L: 30 L frames, about 1.43 MB of fonts and up to 29.8 MiB decoded per
  second of loop at 510 px.

| Spirit | Cycle | Fits a loop of | Frames | Error |
| --- | --- | --- | --- | --- |
| Go | 0.98 s | 1 s, 1 cycle | 30 | 1.8 % slower |
| Steady | 1.08 s | 1 s, 1 cycle (or 12 s with 11 cycles) | 30 (360) | 8 % faster (1 % slower) |
| Care | 1.20 s | 6 s, 5 cycles | 180 | exact |
| Recover | 1.35 s | 4 s, 3 cycles | 120 | 1.2 % faster |

So in a one-second loop every spirit walks at the same cadence; head pitch and foot lift still differ per bank (derived).

### 4.3 Resolution against decoded memory

A decoded frame is width x height x 4 bytes; a loop is 30 frames. "Decoded" assumes every frame of the loop stays decoded,
which is unverified (section 6 measures it).

| Picture | Edge (px) | Per frame | Per 1 s loop | Label |
| --- | --- | --- | --- | --- |
| systemSmall at 3x (170 pt) | 510 | 1.04 MB | 29.8 MiB | measured file size, derived memory |
| systemSmall at 2x (148–169 pt) or 3x downscaled | 340 | 0.46 MB | 13.2 MiB | derived |
| systemSmall at 1.5 px per pt | 255 | 0.26 MB | 7.4 MiB | derived |
| systemMedium at 3x (364 x 170 pt) | 1092 x 510 | 2.23 MB | 63.7 MiB | derived: out of reach with full frames |
| StandBy (systemSmall scaled about 2.5x) | about 1,275 | 6.5 MB | 186 MiB | derived: out of reach; upscaled 510 px frames would look soft |
| **Figure tile only** (exclusive scheme), square | 205 | 0.17 MB | **4.8 MiB** | measured |
| Figure tile, the exact swept box | 113 x 205 | 0.09 MB | **2.7 MiB** | measured |

Budget: spec 11.6 (target below 15 MB, hard limit 30 MB) and the reported 30 MB jetsam limit. Full frames at 510 px use the
whole limit by themselves if the extension decodes them; 255 px fits the target but looks soft on a 3x screen; the figure tile
fits easily at full sharpness.

### 4.4 How many loops and variants a bundle can afford

Font bytes per loop (measured, `Evidence/watercolor-walk/measurements.json`): 510 px 1.43 MB (q88) / 0.84 MB (q75) / 0.59 MB
(q60); 340 px 0.76 / 0.46 / 0.33 MB; 255 px 0.49 / 0.31 / 0.23 MB. That is 2.6 times the cartoon runner's 0.55 MB (at 420 px;
1.8 times per pixel): the watercolor washes compress worse. The fonts are 37–63 % larger than the JPEGs they carry (base64, the
SVG wrapper, the font tables); gzip-compressed SVG documents, which the OT-SVG format allows, cut the 510 px q88 loop to
1.09 MB (measured; whether CoreText reads them is unverified).

| Catalog | Loops | Full frames, 510 px q88 / q75 | 255 px q88 | Figure tile (PNG8 / RGBA PNG) |
| --- | --- | --- | --- | --- |
| Walk, 4 slope tiers, clear sky, today's one figure | 4 | 5.7 / 3.4 MB | 1.9 MB | 0.5 / 3.0 MB (sky, weather and position drawn live) |
| Walk and a later run, 4 slopes, clear | 8 | 11.4 / 6.7 MB | 3.9 MB | 1.1 / 6.1 MB |
| Production axes (2 gaits x 4 slopes x 4 skies x 6 body keys, 22 October section 4.2) | 192 | 275 / 161 MB | 93 MB | not needed: sky is live; 2 x 4 x 6 = 48 figure loops, 6.4 / 36 MB |
| … x 4 spirits after LP4 | 768 / 192 | out of reach | out of reach | 26 / 146 MB |

### 4.5 Opaque frames, our scene's axes, and the exclusive scheme

The MVP's stack needs opaque frames: about 30 of the 60 lanes are open at once and the top one must cover the others, so the
sky, the slope, the line, the projection and the sun are baked into every frame, and every scene axis multiplies the catalog
(sky x slope x body x spirit; position u and û cannot move at all). That is why the catalog above explodes.

The exclusive scheme (`Shared/FigureOverlayAnimation.swift`): lane i keeps the MVP's shutter (blink font at R + i/30) and gets
a second one, the same blink font at R + (i + 1)/30 − 1, which is open on the other parity. Together they open the lane for
exactly [i/30, (i + 1)/30) in every two seconds. 60 picture texts and 120 shutter texts, no gate, no base. What it changes:

- **Transparent pictures:** the figure alone. The widget draws the backdrop as it does today (`LayeredSceneView`'s backdrop
  layer) and lays the figure's tile at the ground point of u, so **sky, weather, slope line, projection û and position u stay
  live**; only gait, slope tier (the feet are solved on it), body figure and spirit pick the loop. Backdrop plus tile equals
  the baked frame within 1 level per channel (measured).
- **Memory and size:** our figure sweeps 113 x 205 px of the 510 px picture over a step (8.9 %): 2.7–4.8 MiB decoded per loop,
  0.13–0.76 MB of fonts (measured). systemMedium becomes possible, since only the tile moves.
- **Failure mode:** in the stack, a timer drawn one display frame late shows a neighbouring pose (17 ms per 2 s in the
  simulation); here it shows two figures or none for that time (17 ms each). So the scheme stands or falls on iOS updating all
  timers in the same render pass. Unverified: the device test's Figure Overlay widget shows it directly.
- Unchanged: still no tinted, StandBy-at-night or Lock Screen colour (a transparent figure might show as a moving white
  silhouette in the tinted mode; unverified).

### 4.6 Which actions suit a loop

| Action | Source | As a widget loop |
| --- | --- | --- |
| Walk | FigureRig set C, 1.08 s cycle | **Yes**: 1 s loop, cadence +8 %, seam exact (prototype). One loop per slope tier, body figure and spirit. |
| Idle breath (standing) | `idle_breathe`, cyclic, 6.4 s | Possible as a 6 s loop (6 % faster), 180 frames at 30 fps or 90 at 15 fps; with full 510 px frames 179 MiB decoded (out of reach), with a figure tile roughly 10–29 MiB at 30 fps, half at 15 fps (derived from the walk's tile; a standing figure's box is narrower). Better as a still, or a short one-shot. |
| Wave | `wave`, 2.67 s, one gesture with a way in and out, not cyclic | **One-shot**, not a loop: after a tap on the figure (the widget already has `Button(intent: ShowAgeLineIntent())` there), play about 3 s with `pauseTime`, then hold the still. The hand moves up to 13 pt between 30 fps frames (progress, smooth player), so it strobes; `wave_calm` (89 PSD px per frame at most) suits better. |
| Reading, resting, sitting | not looped | Stills (the existing renderer). |

### 4.7 Surfaces

| Surface | Animation | Why |
| --- | --- | --- |
| Home Screen, full colour, systemSmall | Yes (both schemes) | the only place every condition holds |
| Home Screen, full colour, systemMedium | Only with the figure tile | full frames would decode to 64 MiB per loop |
| Home Screen, tinted or clear | No (stack); unknown (tile) | opaque pictures are tinted to a white square |
| StandBy, day | Not recommended | scaled about 2.5x, so frames look soft; detectable with `showsWidgetContainerBackground == false` (documented value, use as a StandBy signal unverified) |
| StandBy at night, Lock Screen, Always-On | No | vibrant monochrome; no animation in Always-On |
| Focus Live Activity | Possible, unverified | same technique, bounded by the session; spec allows a snapshot only |

**The ceiling in one paragraph (derived from measured files; nothing measured on a Home Screen):** 30 poses per second in a
one-second walk loop (8 % faster than the app's walk), on full-colour systemSmall Home Screen widgets. With the backdrop baked
in, one 510 px loop is 1.43 MB and decodes to 29.8 MiB, so only a handful of variants fit and memory sits at the limit; with the
figure-only exclusive scheme, a loop is 0.13–0.76 MB and 2.7–4.8 MiB, scene variants come free, systemMedium opens up, and a few
dozen figure loops fit, if iOS keeps the 180 timers in step. Tinted and clear Home Screens, StandBy, the Lock Screen and
Always-On stay still. Bursts (play a few seconds, then hold a still) are possible with the same fonts.

## 5. The prototype bake

Tools under `examples/widget-animation-mvp/Tools/watercolor/`:

- `run_loop_probe.sh` + `loop_probe.swift`: builds the repository's `FigureRig` in a scratch package (as `app-probe/run.sh`
  does) and exports the walk in loop mode (`loop OUT 1 [slope] [tolerance] [fps]`) or as Home plays it (`home OUT`). 8 loops of
  warm-up so the springs reach their periodic state; strip tolerance 1 px (offline, so finer than the app's 3 px).
- `bake_watercolor_walk.py`: draws each pose on the systemSmall picture as the production widget draws its still
  (`SceneTheme.Placeholder.metrics(for: .systemSmall)`, zero insets, the sky and hill washes, pencil line, projection, sun, the
  figure strip by strip through `tools/watercolor-art/figure_parts.draw_pose`, height 1.2 x the figure box, ground point at
  u = 0.62), 5° (Home's normal state, clear sky), then bakes fonts with the MVP's `font_builder.py`. Writes the banks, the
  overlay test's fonts, the contact sheet, the GIF and MP4 decoded back from the fonts (exactly what the widget would show),
  and `measurements.json`.
- `simulate_lanes.py`: the three lane schemes' timer arithmetic at 1 ms steps; exits 1 if a claim fails.
- `analyze_recording.py`: frame delivery from a screen recording (finds the widget by itself; pose changes per second, holds,
  skips, frames that match no pose). `--self-test` builds a synthetic recording with 3 drops, a double frame and a blank frame
  and checks that all are found (passes); a synthetic recording of each test widget gives 30 poses and 29.86 changes per second.
- `use_bank.sh`: makes the MVP's Running Person play a bank (no Swift change).

Results (measured; `Evidence/watercolor-walk/measurements.json`):

| Check | Result |
| --- | --- |
| Loop | 30 frames, one second, slope 5°, young body, Steady head pitch and foot lift, cadence 1/1.08 s → 1/1.00 s |
| Font bytes per loop | 510 px: 1,428,832 (q88), 841,000 (q75), 592,492 (q60); 340 px: 763,076 / 461,256 / 334,360; 255 px: 486,044 / 307,892 / 231,012 |
| JPEG error (mean absolute per channel, of 255) | 510 px: 1.23 / 1.73 / 2.05; 255 px: 1.78 / 2.33 / 2.75 |
| Decoded per loop | 510: 29.8 MiB; 340: 13.2 MiB; 255: 7.4 MiB; figure tile: 4.8 MiB (square 205 px), 2.7 MiB (113 x 205 px) |
| Loop seam | frame 30 against frame 0: largest strip-corner move 2 x 10⁻⁵ px, 0 pixels differ at 510, 340 and 255 px; the next loop repeats this one exactly. Step across the seam 5.9 px (3x) against a median of 7.3 (3.7–9.5): not visible as a jump |
| Foot contact (30 frames) | the lower shoe's lowest painted pixel within −1.38 … +1.05 px (3x) of the pencil line's centre: inside the 4.8 px line |
| Foot contact (240 Hz) | 5 of 240 samples, around the far foot's push-off (phase 0.08–0.12), show the far shoe's paint 4.4–5.6 px below the centre, alternating sample to sample: a strip artefact of the bending shoe (26 strips) in the Python drawing; none of the 30 baked frames shows it, Home's own 30 fps walk shows it in one frame (−6.65 px). Worth a look by the rig lane; not checked in the app |
| Overlay | swept box 113 x 205 px at (228, 216) of 510; square tile 205 px at (182, 216); 760,276 font bytes per loop (RGBA PNG), 134,328 as PNG8; backdrop plus tile against the baked frame: at most 1 level per channel |
| Lane arithmetic | stack L = 1, 2, 4, 6: 0 wrong milliseconds in 2 minutes; exclusive: never zero or two lanes; one-shot: one frame after the stop (`Evidence/watercolor-walk/lane-simulation.txt`) |
| Swift | the MVP's widget target, with the new widget and lanes, type-checks against the repository's stub SDK with 0 errors (after filling 4 stub gaps for existing MVP code in a scratch file); the app target's only errors are 2 stub gaps in the unchanged `RunnerHomeView`. Not compiled with the real SDK |

Media (her painted parts only): [contact sheet](../specs/ui-mocks/widget/watercolor-walk-1s-sheet.jpg),
[preview GIF, 255 px](../specs/ui-mocks/widget/watercolor-walk-1s-preview.gif),
[MP4 at 510 px, 30 fps, 4 s](../specs/ui-mocks/widget/watercolor-walk-1s-510.mp4) (all decoded from the 510 px q88 fonts), and
[the overlay idea](../specs/ui-mocks/widget/overlay-idea.jpg) (a baked frame; the transparent tile; the same tile over a
cloudy sky at u = 0.40).

Not in the prototype: other slopes, skies, bodies or spirits; dark mode; the caption and focus button (live views over the
picture in the real widget); the adapter wiring (22 October section 7).

## 6. Device test plan (one sitting, about 90 minutes)

Installs the MVP (not Longroad) with two small widgets: **Running Person** playing the watercolor bank, and **Figure Overlay
(test)**. Nothing here touches the Longroad app.

**On the Mac (15 min)**

```sh
cd ~/Longroad && git fetch origin && git checkout claude/widget-anim-research && git pull --rebase
cd examples/widget-animation-mvp
Tools/watercolor/use_bank.sh watercolor-walk-510-q88
# set DEVELOPMENT_TEAM and the two bundle identifiers in project.yml, as on 14 October, then:
xcodegen generate && open LongroadRunnerMVP.xcodeproj    # run the LongroadRunner scheme on the iPhone
```

Phone: charged above 80 %, auto-brightness off at a fixed level, Auto-Lock never, other apps closed. Home Screen page 1:
Running Person (small) and Figure Overlay (small); page 2: no widgets (the control).

| # | Test | How | Pass | Fail |
| --- | --- | --- | --- | --- |
| 1 | Looks right (5 min) | Watch each widget 60 s; lock and unlock; open and close another app | both walk, no digits or blank squares; the overlay never shows two figures or loses the figure | digits, blank, ghosts, a stuck frame |
| 2 | Frame rate (10 min) | Control Center screen recording, 40 s, one widget at a time (move the other off the page); AirDrop to the Mac; `python Tools/watercolor/analyze_recording.py REC.MP4 --bank Banks/watercolor-walk-510-q88` (or `--overlay`), or send me the files | ≥ 27 pose changes per second, 95 % of holds ≤ 50 ms, 0 unmatched frames | < 20 changes per second, or for the overlay more than one unmatched frame per 10 s |
| 3 | Memory (20 min) | Instruments, Activity Monitor template, all processes, 2 min each: page 2; page 1 with Running Person 510; with Figure Overlay; then `use_bank.sh watercolor-walk-255-q88`, rebuild, Running Person 255. Note Real Memory of SpringBoard and of LongroadRunnerWidget. Afterwards: Settings → Privacy & Security → Analytics & Improvements → Analytics Data, any `JetsamEvent` naming LongroadRunnerWidget | extension below 15 MB (spec target) and never killed; SpringBoard's increase over page 2 ≤ 30 MB; the 255 px bank's increase about a quarter of the 510's (tells us frames are decoded per pixel) | a jetsam of the extension; SpringBoard up by more than 60 MB |
| 4 | Energy (30 min) | Instruments Power Profiler (or battery % if it will not attach): 5 min on page 1, 5 min on page 2, same brightness; note thermal state | ≤ 5 % more system power than page 2 (proposed threshold) | ≥ 15 % more, or a thermal state above nominal |
| 5 | Conditions (15 min) | Low Power Mode on (20 s recording for test 2); Reduce Motion on; Home Screen Customize → Tinted, then Clear; StandBy (charging, landscape; only Figure Overlay is offered, its background is removable); one hour on page 1 if time allows | Reduce Motion shows stills; tinted/clear and StandBy at night show something sensible; after an hour still walking and in step | record what happens; no pass/fail for Low Power Mode |

What the results decide: test 1 and 2 on Figure Overlay decide whether the figure-only scheme works at all (the biggest
unknown); test 3 decides full frames against tiles and the edge; test 4 decides always-on loops against short bursts.

## 7. Conflicts with existing decisions

Roger asked to explore animation anyway; these are the decisions a yes would change.

| Decision | Text | Conflict |
| --- | --- | --- |
| Spec 10.2 | "组件里不做肢体动画：只画一帧姿态快照（关键帧相位固定为 0）。肢体动画只在 app 满屏那一屏" | Direct. Any loop needs an amendment. |
| Spec 10.2 | "同一 `SceneParameters` 在任何家族与任何进程画出同一张画（第 13 节确定性测试）" | A loop shows 30 pictures; determinism must be restated per frame and per adapter choice. |
| Spec 10.6 | "组件里人物不做肢体动画…组件里唯一能秒级连续动的是系统计时进度"; family table: Live Activity "仅会话中：姿态快照 + 会话进度" | Direct, for the widget and for an animated Live Activity. |
| Spec 10.8 | "肢体动画与风、云的环境动画只在 app 满屏那一屏" | Direct. |
| Spec 11.6 | widget memory target < 15 MB, hard limit 30 MB | Full 510 px frames (29.8 MiB per loop) break the target; the figure tile (2.7–4.8 MiB) fits. |
| D-UI-3 | "组件不另画：app 用同一套画渲染静帧" | No extra drawing is needed (the bake uses her parts), but the widget would show baked loops, not stills. |
| D-UI-4 | smooth motion at display rate, springs in code | The widget would run at 30 poses/s with fixed loops; cadence fixed (+8 % at Steady). |
| D-UI-7, spec 10.2 axis two | spirit through head pitch, foot lift and cadence | In a one-second loop every spirit has the same cadence. |
| D-UI-13 as built, R-P6-6, animation plan step 5 | "Widgets and Reduce Motion draw the settled still pose"; the screen keeps `keyframePhase` 0; a CPU still in the widget | The widget gets a second path (loop) next to the still; the still stays the fallback. |
| Spec 10.1/10.2 (u, û, continuous body) | position along the hill, smoothed body | Opaque stack: u and û frozen, body per bank. Figure tile: u and û live, body per painted figure. |
| Spec 10.6 (tinted, Lock Screen: shape not colour) | monochrome families | No animation there in either scheme; the still path stays. |

## 8. Questions for Roger

1. **Do we want a moving figure on the Home Screen at all,** knowing it relies on a trick Apple's own engineer called "not
   supported" and possibly battery-draining, and that App Review may object? My recommendation: run the phone test first
   (section 6, about 90 minutes); decide after.
2. **If the phone test passes, which version?** (a) the whole picture baked (simple, heavy, the scene cannot change much), or
   (b) only the figure moves over the normal picture (light, keeps weather and position, but new and riskier). Recommendation:
   (b) if test 1 shows no double figures; otherwise (a) at 255–340 px for a small catalog.
3. **Always moving, or short bursts?** For example: walk for a few seconds when the day's picture changes or when you tap the
   figure (it could wave), then rest as today's still. Recommendation: bursts; less battery, a better story for App Review.
4. **The walk 8 % quicker in the widget** (one step cycle per second instead of 1.08 s) is acceptable? Recommendation: yes; the
   exact pace would need 12-second loops.
5. **Full-colour Home Screen only;** tinted, clear, StandBy and Lock Screen keep the still. Acceptable? Recommendation: yes.
6. **After a good test,** shall I draft the spec changes (10.2, 10.6, 10.8, 11.6) and a new UI decision for you to approve?
   Recommendation: yes, together with an App Review consultation question.

Anything unanswered follows the recommendation.

## 9. Sources

Apple: [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date);
[Animating data updates in widgets and Live Activities](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities);
[Displaying dynamic dates in widgets](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates);
[`Text.init(timerInterval:pauseTime:countsDown:showsHours:)`](https://developer.apple.com/documentation/swiftui/text/init(timerinterval:pausetime:countsdown:showshours:));
[Optimizing your widget for accented rendering mode and Liquid Glass](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass);
[Adding StandBy and CarPlay support](https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget);
[`containerBackgroundRemovable(_:)`](https://developer.apple.com/documentation/swiftui/widgetconfiguration/containerbackgroundremovable(_:));
[Displaying live data with Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities);
[HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets) (change log to 13 October 2026);
[WWDC23 10028 Bring widgets to life](https://developer.apple.com/videos/play/wwdc2023/10028/);
[WWDC26 277 WidgetKit foundations](https://developer.apple.com/videos/play/wwdc2026/277/);
[App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (2.4.2, 2.5.1, 2.5.16; fetched today, no
revision date shown).
Forums: [757696](https://developer.apple.com/forums/thread/757696) (DTS on the timer-font hack, July 2024);
[842805](https://developer.apple.com/forums/thread/842805) (30 MB limit, August 2026);
[713561](https://developer.apple.com/forums/thread/713561) (30 MB, 2022).
GitHub: [Custom-Widgets README](https://github.com/SachinSAgrawal/Custom-Widgets) (Live Widget, iOS 27.0 requirement, second
hand moved to a font after iOS 26.3);
[WidgetAnimation issues 2 and 3](https://github.com/brycebostwick/WidgetAnimation/issues);
[ClockHandRotationKit issue 11](https://github.com/octree/ClockHandRotationKit/issues/11);
[ClockHandKit](https://github.com/giljihun/ClockHandKit) and its [iOS 27 issue](https://github.com/giljihun/ClockHandKit/issues/2).
Other: [Fueled on Pixel Pals](https://fueled.com/blog/pixel-pals/).
