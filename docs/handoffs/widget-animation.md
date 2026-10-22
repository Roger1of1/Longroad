# Longroad animation implementation — handoff to Claude

Updated 14 October 2026. **Scope: animation rendering and playback.** Roger has
confirmed that the receiving agent already owns the scene meanings and health
logic. This document teaches the animation implementation and the changes it
must accept. It does not prescribe a new health model, thresholds, or meanings.

## Start here

The [companion example](../../examples/widget-animation-mvp/) is a standalone iPhone app plus WidgetKit extension, without
health integration. It currently plays one layered 2D runner on level ground.
Paths below are relative to the example root.

1. Read `Shared/RunnerAnimation.swift`, `RunnerLane.swift`, `RunnerGlyph.swift`,
   `RunnerBlink.swift`, and `RunnerTiming.swift` to understand playback.
2. Inspect `Tools/source-renderer.html` for the actual eight-part cartoon rig and
   frame-generation source. Its current API is `window.renderFrame(index)` for
   indices 0–29. It is a reproducible **fixed runner**, not a completed scene API.
3. Inspect `Tools/bake_runner_fonts.py` and `Tools/font_builder.py` for image-font
   generation. `Resources/Frames` and `Resources/Fonts` are the current output.
4. Follow [example README](../../examples/widget-animation-mvp/README.md) for building, installing, and adding the widget.
5. Use the extension plan below to add scene selection. The proposed inputs in
   this document are not implemented fields in the current Swift example.

## Responsibilities at the integration boundary

| Animation work | Receiving Claude / existing app work | Work to decide together |
| --- | --- | --- |
| Rig, gait, support feet, layering, frames, font/mask playback, posters, asset catalog and visual transitions | Existing health interpretation, model outputs, data availability, trigger pipeline and selected scene state | Translate existing scene outputs into supported visual parameters; agree on discrete variants versus continuous inputs; validate timing, fallbacks and combinations |

Roger's list specifies the **degrees of visual variation the animation layer must
support**. Preserve existing scene semantics while connecting them. Do not ask
Roger to re-explain the meanings or choose algorithm thresholds because of this
animation handoff. Clarify a genuine conflict between the renderer and the existing
scene model with concrete code evidence and a proposed resolution.

## Required visual changes

| Change | Animation-side implementation work |
| --- | --- |
| Uphill, level, downhill | Accept signed slope. Place each supporting foot on the road, solve knee placement, adapt shoe pitch, body lean, stride and ground contact. Rotating the entire figure is insufficient. |
| Background / sky | Select a background variant or composed backdrop independently of the figure. Keep it stable over each loop. Current opaque fonts contain the whole picture; changing the backdrop currently requires another prebuilt picture set. |
| Body / age appearance | Select the appropriate approved art/rig variant or body-shape parameters. Keep common canvas, anchors and ground reference. Clothing, cane and silhouette can require additional parts and occlusion rules. The renderer receives this selection; it does not calculate an age from health data. |
| Posture and movement | Support distinct walk, run, stand/rest and any additional postures required by the existing scene model. Each needs appropriate geometry, loop length or a still poster. Rest does not need an artificial running loop. |
| Combined changes | A body variant must work with any supported slope, posture and background. Changing one input must not overwrite the others. Examples such as an older-looking figure walking downhill are visual contract tests. |

The current native catalog contains **one body, one level-road background and one
run loop**. The existing browser studies show other visual controls but do not
prove those combinations work in WidgetKit. Additional art and motion work is
required for the full catalog.

### Proposed input contract, to align with the existing scene model

```json
{
  "sceneRevision": "example-001",
  "assetVersion": "rig-v1",
  "bodyVariantId": "body-02",
  "slopeDegrees": -8,
  "backgroundVariantId": "sky-01",
  "postureId": "walk",
  "motionStyleId": "motion-02"
}
```

These are illustrative rendering inputs, not health mappings, calibrated values,
or a shipped JSON schema. Use the project's existing types where suitable. The
animation adapter should resolve them to a supported scene key, font prefix,
poster and timing configuration. Reject or fall back on unknown assets; do not
silently turn missing inputs into a different body or posture. Confirm supported
angle ranges and combinations against actual art and foot-contact tests.

## How the current playback works

```text
Layered 2D rig → 30 opaque PNG frames → 30 picture fonts + one blink font
    → 60 phase-shifted timer-text lanes → two gated groups → WidgetKit display
```

The system updates `Text(date, style: .timer)`. A custom OpenType SVG font turns
its final seconds-pair ligature into a picture. Each of our 30 picture fonts
contains one picture glyph, selected for every seconds pair. A second font draws
a solid square on even seconds and an empty glyph on odd seconds: the shutter.

Sixty image lanes span two seconds. Neighboring lanes and their shutters differ
by 1/30 second. Lanes 0–29 and 30–59 form two groups; the second group's extra
one-second gate clears its tail at the wrap. Font index `lane % 30` reuses the
one-second picture loop. The first frame is always available underneath.

The critical timer glyph layout in `RunnerGlyph` is:

```swift
Text(date, style: .timer)
    .font(.custom(fontName, fixedSize: edge))
    .multilineTextAlignment(.trailing)
    .frame(width: edge * 9, height: edge, alignment: .trailing)
    .offset(x: -edge * 4)
    .frame(width: edge, height: edge)
    .clipped()
```

Keep the explicit frame alignment; without it the picture was clipped outside
the visible area in the simulator. Keep every image and mask on the same
reference date. `RunnerTiming` aligns that date to a minute with a 60-second lead.
Do not recreate separate current dates independently for each mask.

The current two-second layout assumes **30 FPS and a one-second repeated loop**.
Do not lengthen it by changing only a constant: longer arbitrary clips need a
different glyph-selection/frame-bank plan. The source method supports such
banks, but this optimized example intentionally stores only one picture per font.

## Reproduce and modify the artwork

`Tools/source-renderer.html` is self-contained, including the atlas used by the
fixed runner. Open it in a browser to inspect the source pose. To export with
Node.js, install Playwright in `Tools`, install its Chromium, then run:

```sh
cd Tools
npm install --no-save playwright
npx playwright install chromium
node export_frames.mjs
cd ..
python3 -m pip install Pillow fonttools
python3 Tools/bake_runner_fonts.py
python3 Tools/configure_resources.py
xcodegen generate
```

The exporter writes the existing `Resources/Frames/runner-00.png` through
`runner-29.png`; back up edits before replacing them. The rig's `legPoints`,
`rig`, `segment`, and `background` functions are the rendering modification
points. Body variants need compatible art/anchors or a variant-specific rig.
Preserve deterministic sampling and loop boundaries when adding motion.

After font changes, rebuild and reinstall. Fonts must be present in the extension
bundle and listed in its `UIAppFonts`; declaring names without copying resources
produces missing pictures. Both targets currently include the fonts.

## Add selectable animations: concrete changes required

The example does **not** yet expose `setSlope`, `setBody`, `setPosture`, or
`setBackground` on the native renderer. These are the implementation steps:

1. Add a deterministic scene/asset catalog and an adapter from existing scene
   outputs. Preserve all independent visual inputs in the key.
2. Add the needed rig states, poses and art; generate and inspect each approved
   loop. Use a poster for still states and unavailable resources.
3. Generalize the font prefix and scene selection in `RunnerAnimation` and
   `RunnerLane`; they currently hard-code `Longroad2DRun…`. Keep a shared shutter
   when its timing remains compatible.
4. Generalize `bake_runner_fonts.py`, `configure_resources.py`, and `project.yml`.
   The current scripts assume one 30-frame bank and exactly 31 fonts. Register
   each bank with unique family/PostScript names and include every resource.
5. Have the existing app persist the selected scene in its shared snapshot and
   request a widget timeline reload when the selection changes. The extension
   reads that selection and builds the appropriate playback tree.
6. Replace the demo provider's fixed `.never` assumption with the app's existing
   state/expiry/timeline policy. Scene changes and frame playback have separate
   timing: no per-frame health query or model execution is needed.
7. Verify actual Home Screen playback after changing scene, not just the app
   preview. Document asset fallback and transitions; do not claim seamless
   cross-state blending until it has been tested.

Reuse the receiving agent's existing state/trigger pipeline. Existing integration
points observed at Longroad commit `6e8b368fa853a0823f0fea3c063c356f809edb60` include
`TriggerHub`, `SceneService`, `SceneComposer`, and `SceneWidgetLoader`. Confirm the
current branch before integrating. This document does not replace those systems.

## Technical limits and extension choices

- **Opacity:** current pictures are opaque. Overlapping shutters can expose lower
  layers; transparent character frames can show ghost poses. A new compositing
  strategy needs a render test, not simply an alpha export.
- **Catalog size:** 3 bodies × 3 slopes × 3 postures × 3 backgrounds means 81 scene
  loops. At 30 pictures each this is 2,430 pictures. Avoid claiming the current
  one-font-per-picture optimization scales freely to continuous parameters.
- **Runtime images are a candidate:** the host app could composite whole-scene
  image frames into an App Group, and the widget could reveal `Image(uiImage:)`
  frames using a fixed bundled shutter font. Motionary describes this in its
  research. It is **not implemented or verified in this example**, and none of
  its restricted source is included. Validate this path independently before
  using it to avoid prebuilding every combination.
- **Resource cost:** the current font files total 546,780 bytes. Thirty decoded
  420×420 RGBA pictures alone are about 20.2 MiB, excluding framework and texture
  overhead. Measure selected-scene memory, caching and power on device.
- **System scheduling:** iOS controls timer rendering and widget reloads. The
  widget can select a new available scene; exact delivery latency is a separate
  integration test. Reduce Motion currently displays a poster.

## Evidence and acceptance

Implemented: app and extension built; signed iPhone install/launch succeeded;
all 30 source poses shaped/rendered through CoreText. In an iOS 26.2 simulator
**in-app** recording, a 5.475-second window contained 164 pose changes, approximately
29.95/s, with a longest observed hold of 53.3 ms. This does not establish physical
Home Screen FPS, complete combinations, long-duration reliability, or power.

Review `Evidence/validation.json` and `Evidence/native-app-measurement.json`.
The local full package retains the source preview and native recording. A small
GitHub example may omit videos while retaining measurements and the screenshot.

Acceptance for the receiving agent: independent input variation; level/up/down
support-foot contact; body/age variant silhouette and occlusion; each required
posture; stable backdrop; clear posters; safe unknown-asset handling; correct
clock alignment and wrap; actual Home Screen scene switching; a 60-second run
and longer observation; lock/unlock and app return; default/tinted appearance,
Low Power Mode and Reduce Motion. Mark any untested case explicitly.

## References and reuse

- [WidgetAnimation](https://github.com/brycebostwick/WidgetAnimation): MIT source
  of the timer/font and blink-mask technique.
- [Custom-Widgets font generator](https://github.com/SachinSAgrawal/Custom-Widgets/blob/main/Tools/make_animation_fonts.py):
  MIT helpers used in `Tools/font_builder.py`.
- [Motionary](https://github.com/cifyr/motionary/blob/main/docs/HOW-IT-WORKS.md):
  research reference; no source, assets or binary reused.
- [ClockHandRotationKit](https://github.com/octree/ClockHandRotationKit): reviewed
  alternative; not linked or included.

Both MIT notices are retained in the example's `Licenses/` directory. The example
is isolated from the production app and does not alter health or scene semantics.
