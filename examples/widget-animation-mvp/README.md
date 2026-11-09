# Longroad Run — iPhone widget experiment

For the animation mechanism, source modification points and required variation
in slope, background, body/age appearance and posture, read
[ANIMATION_HANDOFF.md](ANIMATION_HANDOFF.md). The receiving agent owns the existing
scene meanings and health logic. Coordinate the rendering adapter at that boundary.
This installed MVP remains a fixed animation-only demonstration.

A standalone iPhone app and WidgetKit extension showing the selected layered 2D
runner, with a hand-drawn face and linework. No HealthKit, accounts, backend,
network requests, or health scoring.

The target is **30 distinct animation poses per second**, in a one-second loop.
Thirty source frames do not prove thirty delivered frames on a Home Screen.
iOS controls live timer rendering; the device test below is part of the experiment.

## Current verification

The final layered 2D build (0.1.0, build 2) was signed, installed, and launched
on Roger's connected iPhone 17 Pro running iOS 27.2 beta. Roger reported motion
on the preceding artwork build, then selected the layered 2D artwork now installed.
That report did not separately identify in-app playback versus Home Screen playback.

A 6.71-second native simulator recording of the final 2D engine was inspected.
Over a 5.475-second settled window, template matching found all 30 source poses
and 164 pose transitions: **29.95 transitions/second**. The median interval was
33.3 ms; the longest observed hold was 53.3 ms. There was no one-second wrap
freeze in this short recording. This is an **in-app iOS 26.2 simulator** result;
physical iPhone Home Screen FPS and long-duration reliability are **not measured**.

See `Evidence/native-app-measurement.json`, `Evidence/validation.json`, and
`Evidence/simulator-app.png`. Videos are omitted from this repository example;
the screenshot and measurement describe simulator in-app playback.

## Run on an iPhone

This local build has been installed on Roger's connected iPhone as **Longroad Run**.

1. Unlock the phone and open Longroad Run once.
2. Return to the Home Screen. Touch and hold an empty area.
3. Choose **Edit → Add Widget**, search **Longroad Run**, and add **Running Person**.
4. Try the small or large square widget in the default full-color appearance.
5. Watch for at least 60 seconds, then leave the Home Screen and come back.

The app cannot add its own widget to the Home Screen. That is a user action.
The in-app preview uses the same timer/font engine, but it is not evidence that
the Home Screen renderer behaves the same way.

## How this build works

`Text(date, style: .timer)` is updated by iOS without running a widget-owned
animation timer. Custom OpenType SVG fonts turn the timer's final two seconds
digits into a picture. A second font turns even seconds into a white square
and odd seconds into an empty glyph.

Sixty image lanes are stacked and revealed with phase offsets of **1/30 second**.
The second half of the stack has another one-second gate, so the end of one
cycle cannot cover the beginning of the next. All image and mask timers share
the exact same reference date.

Because this specific runner repeats every second, each of the 30 image fonts
needs only one picture glyph. The two-second lane stack reuses those fonts.
The generated 31-font payload is **546,780 bytes**; it does not contain 900
duplicated pictures. The frames are opaque because overlapping masks otherwise
allow other poses to show through. Fonts are bundled in both targets and listed
explicitly in `UIAppFonts`.

This is an experimental use of a public text API, not a documented Apple video
playback feature for widgets. Compatibility, power use, actual frame delivery,
and App Store acceptance remain separate questions. Reduce Motion intentionally
shows a still frame.

## What each reference contributed

| Reference | Role in this MVP |
| --- | --- |
| [WidgetAnimation](https://github.com/brycebostwick/WidgetAnimation) | MIT-licensed timer text, staggered font lanes, and blinking-mask technique. The original example is 8 FPS and describes extending it to 30 FPS. |
| [Custom-Widgets](https://github.com/SachinSAgrawal/Custom-Widgets) | MIT-licensed Python font-building helpers, used to generate our own runner fonts. Its Live Widget is another application of the same technique. |
| [Motionary](https://github.com/cifyr/motionary) | Research reference for bundled color fonts and rendering constraints. It has a restrictive source-available license. No Motionary source code, assets, or binaries are included in this deliverable. “Motion Array” was interpreted as Motionary because Custom-Widgets links to it; confirm the original link if a different project was intended. |
| [ClockHandRotationKit](https://github.com/octree/ClockHandRotationKit) | Reviewed as an alternative. Its old rotation bridge is not a dependency here. Custom-Widgets reports that the private rotation API broke in iOS 26.3. |

Reference revisions inspected:

```text
WidgetAnimation      a3b1a424d22387bfcbe54f7ff3acb7335d4e418c
Custom-Widgets       56fe9be4c764dc40fdbadafc932245c55abca712
Motionary            07d17ed303266eade5523003ba854a2544a41cea
ClockHandRotationKit af35d8b2c4d68d3751fcd5ba71678f4861f6d184
```

## Build and change the artwork

The checked-in fonts are ready to build. XcodeGen regenerates the project:

```sh
xcodegen generate
xcodebuild -project LongroadRunnerMVP.xcodeproj -scheme LongroadRunner \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

For device installation, set `DEVELOPMENT_TEAM` and both bundle identifiers in
`project.yml` to your signing configuration, regenerate the project, and build
for your iPhone in Xcode. This example has no development team set. A directly
installed development build is not a publicly downloadable or TestFlight build.

To change the loop, replace `Resources/Frames/runner-00.png` through
`runner-29.png` with opaque square pictures. Install Pillow and fontTools in
your Python environment, then run:

```sh
python3 Tools/bake_runner_fonts.py
python3 Tools/configure_resources.py
xcodegen generate
```

Rebuild and reinstall after font changes. `project.yml` contains the authoritative
font declarations. The source runner was rendered from the earlier eight-part
layered 2D comparison prototype, with bent arms and restrained foot lift.
It is a style/technical prototype based on the team's character reference.

## Sloped walk and run loops (feasibility spike, 22 October 2026)

The installed app still plays the fixed runner above. The spike added a parameterised rig and a
multi-bank pipeline next to it; findings, numbers and options are in
[docs/research/2026-10-22-widget-animation-feasibility.md](../../docs/research/2026-10-22-widget-animation-feasibility.md).

- `Tools/slope-rig.js`: walk and run loops on a signed slope (−8° to +18°) with planted support feet,
  knee IK, shoe pitch, stride and lean. `source-renderer.html` draws it through
  `configureScene({gait, slopeDegrees, sky, frames})`, `renderSceneFrame(i)`, `sampleScene(i)` and
  `contactSheet()`; the original `renderFrame(i)` is unchanged.
- `node Tools/check_contact.mjs [--json report.json]`: numeric foot-contact check (no Playwright
  needed); `--negative-control` proves it catches sliding and penetration.
- `Tools/banks.json` lists frame banks with unique font prefixes. Generate a catalog:

```sh
export PLAYWRIGHT_MODULE_PATH="$(npm root -g)/playwright"   # or install playwright in Tools
node Tools/export_frames.mjs --banks Tools/banks.json --out build/banks --sheets build/sheets
python3 Tools/bake_runner_fonts.py --banks Tools/banks.json --frames build/banks \
  --out build/fonts --catalog build/scene-catalog.json
python3 Tools/configure_resources.py --catalog build/scene-catalog.json --fonts build/fonts \
  --frames build/banks --out build/resources    # add --check-project after listing the fonts
python3 Tools/compare_frames.py Resources/Frames <fresh legacy export>   # optional pixel diff
```

- `Adapter/`: a pure Swift sketch mapping Longroad's `SceneParameters` to a bank or to the
  existing still scene, with tests; `Adapter/linux-probe.sh` builds it against the real SceneEngine.
- `Evidence/slope-banks/`: contact sheets of 8 new banks, their catalog (font bytes) and decoded
  memory per loop; `Evidence/slope-contact-report.json`: the contact check output.

None of the new banks is wired into `project.yml` or installed on a device.

## The watercolor figure and the Figure Overlay test (2 November 2026)

Findings, numbers and the device test plan are in
[docs/research/2026-11-02-widget-animation-limits.md](../../docs/research/2026-11-02-widget-animation-limits.md).

- `Banks/watercolor-walk-510-q88/` and `Banks/watercolor-walk-255-q88/`: the app's own walk (FigureRig set C in its loop mode,
  one cycle per second) drawn with the illustrator's parts on the systemSmall picture, baked with the MVP's font names. Make
  **Running Person** play one with `Tools/watercolor/use_bank.sh watercolor-walk-510-q88` (`legacy` restores the cartoon
  runner), then `xcodegen generate` and build. No Swift or `project.yml` change.
- **Figure Overlay (test)**, a second small widget (`Widget/FigureOverlayWidget.swift`, `Shared/FigureOverlayAnimation.swift`):
  the same walk as transparent pictures (`Resources/Fonts/LRFigure0..29`, PNG in OT-SVG) over a backdrop drawn as an ordinary
  image (`OverlayBackdrop`), with the exclusive lane scheme: every lane is open for exactly 1/30 s, so one figure shows at a
  time. A double figure or a blink on the device means iOS does not update all timers together. Its background is removable,
  so it can be tried in StandBy.
- Rebuild the banks and the overlay (Linux or Mac; Swift toolchain, and Pillow, numpy and fontTools in a scratch virtual
  environment):

```sh
Tools/watercolor/run_loop_probe.sh loop /tmp/walk-loop-1s.json 1        # FigureRig's loop mode, 30 fps
Tools/watercolor/run_loop_probe.sh home /tmp/walk-home.json             # Home's walk, for the contact comparison
python Tools/watercolor/bake_watercolor_walk.py --poses /tmp/walk-loop-1s.json --home /tmp/walk-home.json \
    --out build/watercolor --banks Banks --overlay build/overlay        # then copy build/overlay/Fonts into Resources/Fonts
python Tools/watercolor/simulate_lanes.py                               # the lane schemes' timer arithmetic
python Tools/watercolor/analyze_recording.py REC.mp4 --bank Banks/watercolor-walk-510-q88   # or --overlay; --self-test
```

- `Evidence/watercolor-walk/`: the bake's measurements (font bytes, decoded bytes, JPEG error, seam, foot contact, overlay
  tile) and the lane simulation's output.

## Banks from the widget bake (4 November 2026)

Step 2 of [the widget plan](../../docs/plans/2026-11-02-widget-animation-plan.md): the production figure baked into banks by one
command, [`tools/widget-bake/bake.sh`](../../tools/widget-bake/); findings in
[docs/research/2026-11-04-widget-bake.md](../../docs/research/2026-11-04-widget-bake.md).

- Five representative banks are installed here with the MVP's font names, so the device test (research doc of 2 November,
  section 6) plays them with `use_bank.sh`, no Swift edit by hand:

| Bank | Widget it drives | What it is |
| --- | --- | --- |
| `tile-walk-s05-b0-3x` | Figure Overlay (test) | plan A tile: 5° (Steady), young body, 3x |
| `tile-walk-s18-b4c-3x` | Figure Overlay (test) | plan A tile: 18° (Recover), oldest body with the cane key, 3x |
| `tile-walk-s05-b0-2x` | Figure Overlay (test) | plan A tile at 2x (for a 2x iPhone, or to compare softness) |
| `stack-walk-s05-b0-340` | Running Person | plan B stack: 5°, young body, clear sky, 340 px |
| `stack-walk-s18-b4c-255` | Running Person | plan B stack: 18°, oldest body, clear sky, 255 px |

  A tile bank also replaces Figure Overlay's backdrop (the picture at the bank's slope) and the tile's place
  (`Shared/FigureOverlayTile+Bank.swift`, `Tools/watercolor/overlay-tile.json` for `analyze_recording.py --overlay`);
  `use_bank.sh legacy` restores both widgets.
- `Banks/widget-bake-manifest.json` describes the whole catalog (102 banks: scene keys, fonts, bytes, decoded memory, tile
  placement, the positions where the tile stays inside the widget); `Evidence/widget-bake/` holds the checks' report, the lane
  simulation, the reproducibility comparison, the bake's tests and timings.
- Rebuild everything (Linux or a Mac; a Swift toolchain, and Python 3 for a scratch virtual environment the script makes):

```sh
tools/widget-bake/bake.sh             # about 4 minutes on 4 cores after the probe's first build (about 1.5 minutes)
tools/widget-bake/bake.sh --install   # the same, then the banks above, the manifest and the evidence into this folder
```

  Outputs go to `$TMPDIR/longroad-widget-bake` (outside the repository); only `--install` writes here and to
  `docs/specs/ui-mocks/widget/bake/`. Re-run it whenever the rig, the clips or the painted parts change: the manifest's
  `inputs` digests say what a bank was made from.

## Device checks to record

| Check | What to look for |
| --- | --- |
| Initial display | A complete runner, no timer digits, blank square, or stacked ghost poses. |
| Continuous loop | No one-second freeze or jump at the wrap. Watch for at least 60 seconds. |
| Return to Home Screen | Animation resumes after opening another app and after unlock. |
| Small vs. large | Character remains legible and centered in both widget sizes. |
| 30 FPS claim | Use a 60 FPS recording of the Home Screen and count distinct poses/held frames. A 30 FPS export of source images is not this measurement. |
| System conditions | Separately try Low Power Mode, Reduce Motion, tinted icons, and a restart. Record differences rather than assuming them. |

Build/installation evidence and actual render measurements are tracked in
`Evidence/validation.json`. No production health logic is included in this example.

The GitHub example omits video files; measurements and a screenshot are retained.
