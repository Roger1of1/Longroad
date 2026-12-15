# Plan: a moving figure in the Home Screen widget

2 November 2026. Status: **proposed, not adopted.** Nothing here changes the app or the widget until Roger approves each gate.
**4 November 2026:** Roger approved the plan with the rest ("全面开干"); step 2, the bake from the production rig, was built as
tools and research ([widget bake](../research/2026-11-04-widget-bake.md)); gate 0, the phone test, and the widget itself are not
done, so nothing in the app or the widget has changed.
**18 November 2026: the drawn-figure prototype skipped gate 0 at Roger's request.** After TestFlight 1826.2 he found its widget
did not move ("手机桌面上的widget完全不在动"; "不是放了一个解法在git里面钻了一下篓子吗": the repository already holds a way), so the
Internal and Beta builds' "drawn figure (prototype)" widget (D-UI-21, `Widget/DrawnFigure/`) plays plan A's figure tile with the
exclusive lanes now, with no phone test first: the drawn walk (`tools/widget-bake/bake.sh --drawn`), continuously while it is on
a full-colour Home Screen (Roger glances for about five seconds, so a burst would rarely be seen), the still in every fallback
of step 3 below except Low Power Mode, which needs the timeline (unchanged). It is a prototype for judging the look: TestFlight
internal builds are not App Reviewed, the Release build carries none of it (project.yml, the release harness,
`BuildVariantGuardTests`), and the measures of gate 0 (frame delivery, memory, power) are still owed before anything reaches the
Hillside Walker or Release. Details: `docs/history/progress-2026-11-06-to-2026-11-20.md`, "The drawn figure on the Home Screen".
**20 November 2026 (the outside review of 19 November, `docs/reviews/2026-11-20-fixes-widget.md`):** the prototype's loops
left the exclusive lanes for the relay lanes its sequences play on (every frame change one timer's change, any timer up to a
frame late: the exclusive lanes' two shutters meeting in one instant are what flickered on Roger's phone), so nothing of the
prototype plays the exclusive scheme any more. It plays continuously everywhere but Reduce Motion, Always-On and the switch
(Roger, 20 November: "w3不要停，别管低电量": no bursts, and no still for StandBy or Low Power Mode, for now; bursts stay a question
before Release). The switch of gate 3 exists for the beta builds: an App Group boolean the widget reads first, turned by a
Settings row ("Moving widget figure (beta)"), so a tester's figure can be stopped without a new build; for Release it is still
this plan's compile-time switch, not built.
Branch `claude/player-smooth`. Basis: [How far a Home Screen widget can animate the watercolor figure](../research/2026-11-02-widget-animation-limits.md)
(2 November), the [22 October feasibility spike](../research/2026-10-22-widget-animation-feasibility.md), the standalone MVP in
[`examples/widget-animation-mvp/`](../../examples/widget-animation-mvp/), and the smooth-player round (`docs/history/progress-before-2026-11-06.md`, "Smooth player: research, measurement and the first fixes").

Roger (2 November): WidgetKit widgets cannot animate normally; the only way near 30 fps is the open-source timer-font technique.
This plan is the best way to try it for Longroad: measure first, keep the still as the fallback everywhere, and move only the
figure, briefly, where the system allows it.

## The approach in one paragraph

Move **only the figure**, as a transparent tile over the normal widget picture (the "exclusive" lane scheme: each lane open for
exactly 1/30 s), so sky, weather, slope and position stay live and memory stays near 3–5 MiB per loop. Play it in **short
bursts** (a few seconds after the day's picture changes, or after a tap on the figure), then hold today's still. Only on
**full-colour Home Screen systemSmall** (and systemMedium if the tile works); tinted and clear Home Screens, StandBy, the Lock
Screen, Always-On, Reduce Motion, Low Power Mode and reduced luminance keep the still. If the phone test shows the tile scheme
misbehaving (two figures, or a blank frame), fall back to the whole-picture stack at 255–340 px with a small catalog. Frames are
baked from our own rig and her painted parts, so every improvement to the player reaches the widget at the next bake.

## Why this and not the alternatives

| Option | Verdict | Reason |
| --- | --- | --- |
| Still only (today) | Fallback everywhere | Safe; no motion |
| Timeline entry transitions (`.contentTransition`, up to about 2 s) | Use alongside | Documented API; good for the change from one still to the next, not for a walk |
| Whole-picture timer-font stack (the MVP) | Plan B | Public API used off-label; 29.8 MiB decoded per 510 px loop, at the reported 30 MB limit by itself; the scene freezes |
| **Figure-only tile, exclusive lanes** | **Plan A** | Same technique, 2.7–4.8 MiB per loop, scene stays live, systemMedium possible; needs the system to keep 180 timers in step (unverified) |
| Always moving | No | Battery and App Review: an Apple DTS engineer called the technique an unsupported hack that can drain the battery (forum, 2024, reported) |
| Private `_clockHandRotationEffect` | No | Private API; reported broken for Xcode 26.1+ builds |

## Gates and steps

Each gate needs Roger's word before the next step starts. The still widget ships unchanged until gate 3.

### Gate 0: the phone test (Roger, about 90 minutes; no code to write)

Install the standalone MVP with both test widgets (`use_bank.sh watercolor-walk-510-q88`, `xcodegen`, install from Xcode), on a
60 Hz iPhone and, if available, a ProMotion one. Steps and commands: research doc, section 6.

| Measure | Pass |
| --- | --- |
| Pose changes per second (40 s screen recording, `analyze_recording.py`) | ≥ 27, 95 % of holds ≤ 50 ms, no unmatched frames |
| Figure-only tile | never two figures and never a blank frame in the recording |
| Widget extension memory (Instruments), 510 px and 255 px; no JetsamEvent | < 15 MB (spec 11.6 target) |
| Power against an empty Home Screen page (Power Profiler) | ≤ 5 % more |
| Low Power Mode, Reduce Motion, tinted and clear Home Screens, StandBy | falls back to a still, or stays acceptable |

Outcome: plan A (tile passes), plan B (only the stack passes), or stop (neither passes: keep the still; record why).

### Gate 1: spec and decisions (Claude drafts, Roger approves)

Draft the changes the test supports: spec 10.2, 10.6, 10.8 (limb animation in the widget: bursts on full-colour Home Screen only),
11.6 (the measured memory), a new UI decision beside D-UI-3 and D-UI-13, and a note for R-P6-6 and animation plan step 5. Add an
App Review consultation question (guideline 2.5.1 "intended purpose", 2.4.2 power) to the open owner items.

### Step 2: the bake pipeline (Linux; about 3–4 days)

- Bake from the production rig, not the lab copy: `tools/figure-rig/app-probe` exports the poses, `render_figure_walk.py` draws
  them with her parts, the MVP's font tools pack them. One command rebuilds every bank; a check fails on any seam, foot slip or
  size over budget.
- Catalog for plan A: the walk per slope tier (4) × body figure (6 keys, cane included) at one second per loop, plus one wave
  burst (`wave_calm`, about 3 s) per body key: about 30 tiles. Fonts and decoded memory reported per bank; only the bank on screen
  is drawn.
- Spirit and position: position comes free with the tile; spirit changes cadence, so it needs its own loops only once LP4
  separates it from the slope tier.
- Tests: bank manifests, the adapter from `SceneParameters` to a bank (the 22 October `Adapter/` sketch, 23 tests), and the
  fallback rules, all on Linux.

### Step 3: the production widget behind a switch (Mac; about 3–4 days and a Mac round)

- `Widget/`: the tile view over `LayeredSceneView`, the burst timeline (play from the entry date with `pauseTime`, then the
  still), a wave burst on the figure's existing tap (today `Button(intent: ShowAgeLineIntent())` shows the age line, spec 10.2;
  the wave would play with it, not replace it: Roger's call), and the fallbacks (`widgetRenderingMode`
  not full colour, `isLuminanceReduced`, `accessibilityReduceMotion`, `ProcessInfo.isLowPowerModeEnabled` at build time, any
  family other than the tested ones).
- A compile-time switch, off by default; the fonts in the extension only (not the app), `UIAppFonts` for the banks shipped.
- Mac round: UI tests, zero warnings, screenshots of every fallback.

### Gate 3: Roger looks at it on his phone; then Release

A build with the switch on, on Roger's phone for a few days (battery, feel). His approval turns the switch on for Release; the
still remains the fallback, and the switch can be turned off in an update if iOS breaks the technique.

## How it fits with the rest of the animation work

- The widget shows what the player draws: the smooth-player fixes (cyclic seams, pivot, calm variants), the key poses from her
  sketches and later the GPU mesh all reach the widget at the next bake. The mesh does not run in the widget; it improves the
  frames baked for it.
- The walk in the widget is 8 % quicker than in the app (a one-second loop for a 1.08 s cycle); an exact pace would need
  twelve-second loops. Accepted unless Roger objects.
- The 30 fps cap stays: the widget never asks for more.

## Risks

- iOS changes timer-text or font rendering: the switch and the still fallback cover it; the bake check catches nothing on the
  device, so the Mac round and Roger's phone are the guard.
- App Review rejects the technique: ship with the switch off; nothing else depends on it.
  App Store precedent, checked 18 November 2026 (Roger asked whether a public release can use the technique): several apps
  whose whole product is a moving Home Screen widget are on the App Store and keep passing review with new versions, though
  none says how it animates. **Video Widget** (id6745773941; 4.3 stars from 548 ratings) plays 1-, 2-, 3- or 4-second video and
  GIF loops continuously in small, medium and large widgets. Its FAQ says playback pauses when the screen is off or the Home
  Screen is hidden. It shipped versions on 16 July, 19 August, 30 September and 1 November 2026, the last one requiring iOS 27.
  The App Store also lists **Lively Widget** (id1642056665; "frame-by-frame animated widgets", including health widgets),
  **OC - Widget Video Player** (id6480260219; tap to play; iOS 26 support in 2.1.0) and **Animated Widgets - GIF Widgets**
  (id6450894627); its "You Might Also Like" row shows more, such as Gifling.
  Video Widget's loop lengths and its pausing match the timer technique's limits. That is an inference: none of these apps
  documents its method. Against this, an animation vendor's blog post claims the trick means "a guaranteed rejection" (Medium,
  unverified). Apple has published nothing either way, and WWDC26 added no widget animation API: its WidgetKit session covers
  the new systemExtraLargePortrait family. So review risk remains, but it is not a blanket ban. Keep the moving figure an
  option the person adds, with the still widget the default.
- Memory measured above 15 MB: smaller tiles (255–340 px), fewer frames per loop (15 fps), or plan B's smaller catalog.

## Open questions for Roger

From the research doc, section 8, with the recommendations this plan follows: run the phone test first; plan A if it passes;
bursts, not constant motion; the 8 % quicker walk is fine; full-colour Home Screen only; draft the spec changes after a good test.
One more: may the figure wave when it is tapped, together with the age line that tap already shows?
