# UI plan, scene Home lane (U-4, U-5; 21 November 2026)

The lane for change 4 of the [UI plan](../plans/2026-11-21-ui-plan.md): the scene Home's composition and the Notebook's
handle, on `claude/ui-plan-scene-home`, cut from `claude/ui-plan` at `521e1e52`. A first attempt was finished in substance and
lost on 21 November 2026 when its cloud machine was reclaimed before anything was pushed; this is the rebuild. Parts of the
lost code were recovered from the lead's review printouts and are reused here, compiled and tested again. Every commit of
this lane is pushed as it is made. Every check here ran on Linux; how anything looks or behaves on a phone waits for the next
Mac round, and nothing here claims it.

## What was decided (21 November 2026; not reopened here)

Roger looked at the scene Home (the watercolour over the whole screen with notes on it; Internal and Beta builds only) and
found empty bands and a small figure; he rejected enlarging the figure ("人太大了不精致"). The lead compared three compositions
on rendered pictures and decided:

1. **The ground moves down, the sky's piece stays.** The ground's low end goes from 0.707 to **0.75** of the height, the
   figure with it. The sky's piece stays at 0.364 (`weatherY`), with its size, the top's clear line (0.29), the side change and
   the road's width as they are. Rejected for good: the sky's piece following the text block (glued under the words the sun
   reads as an icon in a list and repeats the sentence above it, and the picture would depend on measured text).
2. **The ground keeps its room over the foot.** The ground's low end is never nearer the foot strip's top than **112 pt**
   (`groundRoom`: about 50 pt of ground notes and the handle's 62 pt). The foot's top comes from the screen's bottom safe-area
   inset and fixed metrics (`footReach` 78 pt, `footInsetOverlap` 6 pt): foot top = height - max(bottom inset - 6, 0) - 78,
   known before the first frame, never from a measure taken at run time. It binds on 375 x 667 pt (0.715 of the height) and
   390 x 844 pt (0.742), not on the 402 x 874 pt reference.
3. **The Notebook's handle.** A 36 x 5 pt capsule in the ground zone's own ink at low opacity and, until the Notebook has been
   opened three times by any route, one quiet line under it: "Swipe up for the Notebook" / "上滑打开笔记本". Centred in the band
   between the lowest ground note and the foot strip, with equal air above and below. A tap opens the Notebook; the swipe is
   unchanged. Three modes by the room there is: full (grabber and caption), grip (grabber only), none. Hidden from VoiceOver
   (the header's Notebook button is the control it meets). No nudge, nothing that loops. The caption shows only off the
   accessibility text sizes and only where it fits one line; otherwise the grabber alone. The caption's life is decided as
   Home comes into sight, never while the person looks at it.
4. **SceneRendering 3.27.0.** Only the full-screen composition changes: the framed picture, every widget family and the
   figure's poses do not move by a pixel (`release-poses` unchanged).

## Steps

0. This note.
1. The prototype (`docs/specs/ui-mocks/product-v3/index.html`): `?comp=b` (the decided composition, default) and `?comp=now`
   (today's), the ground-room rule with the Swift's foot arithmetic, the handle's three modes and the caption's life; renders
   looked at; four JPEGs in `shots/`; the README; the measurements below.
2. SceneRendering: the metrics, `SceneRenderContext.screenBottomInset`, `PlaceholderLayout`'s baseline, `SceneNotebookHandle`
   and its tests, `FullScreenLayoutTests`, the version 3.27.0; the mirrors (`tools/watercolor-art/scene_picture.py` and its
   checks, `tools/figure-rig/app-probe/picture.swift`); the app probe's clearance check; `Package.swift.linux`.
3. The app (`App/Home/Scene/`): the bottom inset into the picture's context, the handle placed by the overlay, the opens
   counter, the identifier, the string, the font; the build-variant guards.
4. UI tests (`UITests/HomeTests.swift`): a tap on the handle and a swipe up from it open the Notebook; the screenshot tour.
5. Docs: `docs/architecture.md`, `CHANGELOG.md`, this note's final form.

## The prototype (step 1)

`?comp=b` (default) and `?comp=now` in `docs/specs/ui-mocks/product-v3/index.html`, with `?screen=`, `?inset=`, `?handle=`,
`?opens=` and `?long=1` (README). The prototype now takes the screen's size from `?screen=` and follows the app's numbers for
it: the ground's share and the ground-room rule, the road over 86/402 to 316/402 of the width within 16 pt margins, a steep
road shortened where the highest head would pass the 0.29 line, the child 196/874 of the height (or 196/402 of the width), the
sky's piece at 0.21 or 0.79 of the width and 0.364 of the height, its size 92/402 of the width or less where it would pass the
0.29 line. Two changes outside the composition, both in both comps: the strip has the app's foot metrics (a 64 pt card with
14 pt under it, over the bottom inset less 6, so its top is the Swift's foot top), and the two ground notes no longer meet with
long words (the day's note steps under the slope's where their words would touch; before, the check compared the buttons' tops
only and let them overlap).

Renders (`node shot.js`, scale 2, light; kept outside the repository): default, rain on the steep slope, the grown-up walking
on the steep slope, dusk, night (the child reading on the flat), long words; English and Chinese; 402 x 874 and 375 x 667;
`comp=now` beside `comp=b` for each. Looked at one by one: in `comp=b` nothing of the handle meets a note or the strip in any
of them, the handle reads as a mark on the sand (a short dark stroke at a third of the ink, the caption in the notes' face),
and the full mode shows in every state (no state of these leaves less than 62 pt of band). Seen and not changed, the same in
both comps (the sky's piece stays by decision): on 375 x 667 with the long three-line verdict the energy note's words come
within a few points of the why line; that is the prototype's simple note placement, not the app's `SceneAnnotationLayout`.

### Measurements (the prototype's layout, read in the browser)

Gaps on the 402 x 874 pt reference, the calm default (clear, gentle slope, the old-timer standing at 0.62), in pt; the sky's
piece taken as its sun's box (92 pt square), the head as the sprite's top:

| | `comp=now` | `comp=b` |
|---|---|---|
| Ground's low end | 617.9 (0.707) | 655.5 (0.75) |
| Words (why line's bottom) to the sky's piece | 76.1 (zh 98.1) | 76.1 (zh 98.1) |
| Sky's piece to the head | 47.4 | 85.0 |
| Ground line to the lowest ground note's words | 46.8 | 46.8 |
| Lowest ground note to the grabber | - | 18.4 |
| Handle's last ink (the caption) to the strip | - | 18.4 |
| Band (lowest note to the foot's top, 768) | - | 65.7, full mode |

On a flat road both ground notes are at their lowest (50 pt of words under the line) and the band is 62.5 pt (16.8 above and
below the handle). On 390 x 844 the ground is at 626 (0.742, the room binds), band 65.1, full. On 375 x 667 the ground is at 477
(0.715, the room binds; 471.6 before), the foot's top at 589, band 65.0 (62.0 on the flat), full; with `?opens=3` the grabber
alone, 30 pt above and below.

Nearest approach between the sky's piece (its sun's box) and the figure's sprite box, rain on the steep slope, every body and
standing, walking and running at u = 0.2, 0.35, 0.45, 0.5, 0.55, 0.65, 0.85 (63 states each): `comp=now` 1.7 pt, `comp=b` 19.8
pt, both the grown-up walking at u = 0.5. The gain is less than the ground's 37.6 pt because the steep road is no longer
shortened (it was at 0.707: the head's room under the 0.29 line), so its far end rises higher. The app's own numbers, from its
probe, are in step 2.

## SceneRendering and its mirrors (step 2)

- `SceneLayoutMetrics.FullScreen`: `groundY` 0.75, `groundRoom` 112, `footReach` 78, `footInsetOverlap` 6,
  `footTop(height:bottomInset:)`; `SceneRenderContext.screenBottomInset` (default 0) and `appFullScreen(... screenBottomInset:)`;
  `PlaceholderLayout`'s baseline is the least of 0.75 of the height, the height less 150 and the foot's top less 112, at its four
  call sites (`PlaceholderSceneView`, `SceneDrawnLightView`, `SceneGeometry`, `WatercolorRenderer`); `SceneComposition`'s comment;
  the 3.27.0 paragraph. All as recovered, re-applied with `git apply` without a change but one reflowed comment.
- `SceneNotebookHandle.swift` as recovered. `SceneNotebookHandleTests` (new, 10 tests): the full and grip thresholds (59 and 29
  pt), no caption, the caption's width rule, centring with equal air, the target, degenerate input, the caption's life, the
  band's top from notes and from the bare ground, and the handle on the real composition (five screens with their insets, four
  tiers, every twentieth of the road, the English notes placed by `SceneAnnotationLayout` with the foot's top as their limit):
  full everywhere, at least 15 pt of air.
- `FullScreenLayoutTests` (12 tests): 0.75 on the reference phone, the steep road no longer shortened there, `footTop`, the room
  on every screen and tier with the low ends 477 (375 x 667, 0.715), 626 (390 x 844), 655.5 (402 x 874), 717 (440 x 956), the
  inset's edge cases, the framed picture and the widgets unchanged with any inset, the context.
- Mirrors: `tools/watercolor-art/scene_picture.py` (the metrics, `foot_top`, `Layout(bottom_inset=)`), `check_scene_picture.py`
  (passes the export's inset, holds the room), `render_scene_screen.py` (`--inset`), `check_scene_ink.py` (the ground at 0.75,
  the ground pair 38 pt lower, the handle's caption region in the first ink only), `tools/figure-rig/app-probe/picture.swift`
  (each full screen with its inset, 34 pt or 0 on 375 x 667; exported; the room checked and reported).

Mac-only fingerprints to regenerate: **none found.** No stored fingerprint or golden test renders the full-screen composition
(searched `Tests/` for `fullScreen`, `appFullScreen` and the fingerprint tests' contexts: only `FullScreenLayoutTests`,
`SceneGeometryTests` and `SceneAnnotationLayoutTests` use it, all pure and run on Linux). The framed picture's and the widgets'
fingerprints must stay as they are; the scene Home's screenshots change.

### The app probe (`tools/figure-rig/app-probe/run.sh check`, every posture Release plays, all three bodies)

Run on this lane's tree and, for comparison, on the base commit `521e1e52` in a throwaway worktree:

| On the full screen (five screens, every tier, every twentieth of the road) | `521e1e52` | this lane |
|---|---|---|
| Figure (everyday frames) to the sky's pieces, nearest | 23.6 pt (grown-up, clear, 390 x 844, steep, u = 0.55) | 29.1 pt (the same place) |
| The stretch after a focus session to the sky's pieces | 0.0 pt (grown-up, clear, 402 x 874, steep, u = 0.5) | 9.4 pt (grown-up, clear, 375 x 667, steep, u = 0.5) |
| Figure under the 0.29 line | 1.8 pt (grown-up, 375 x 667, steep, u = 1) | 2.1 pt (the same) |
| Figure inside the side edges | 18.4 pt | 17.9 pt (old-timer, 375 x 667, steep, u = 1) |
| The ground's low end over the bottom edge | 195.4 pt | 190.0 pt |
| The ground's low end over the foot's top | (not checked) | 112.0 pt at the least (375 x 667, 0.715) |

`release poses: 48 cases as before` on both. Home's framed picture: identical lines on both (21.5 pt inside the frame, 34.6 pt
from the sky's pieces, the stretch 10.8 pt, a widget's still 15.8 pt). The check ends "10 failed" on **both** trees, the same
ten lines ("head pitch on steep" and "foot lift on steep", five each: the walk's spirit against SceneEngine's on the steep tier,
which 3.26.0's drained floor would explain); none of the files it reads is touched here. Not this lane's; it needs an owner.
Because `run.sh check` stops there, the Python mirror ran by hand on the same build: `export-layout`, then
`check_scene_picture.py`: "scene_picture.py matches the Swift (48 layouts, 44,100 values)"; "7 sky sheets hold their paint ...
the figure lies on the wash in 168 places ... on the full screen 420 places keep the figure 17.9 pt inside the edges at the least
and 2.1 pt under the verdict's top line".

`check_scene_ink.py`: "all regions hold 4.5:1 at the 5th percentile (0 failing combinations)"; the handle's caption at 4.80:1
at the least (rain, 5:30). With its second ink as well it fails, 4.24:1 at the least (clear, night share 0.65 to 0.82, after
the ground's flip to chalk at 0.45), which is why the view sets the caption in the first ink.

## The app (step 3)

- `SceneHomePicture` takes `bottomInset` and builds `.appFullScreen(..., screenBottomInset:)`; `SceneHomeOverlay` gives its
  `SceneGeometry` the same context, so the notes stand where the picture is.
- `HomeScenePage` as in the recovered review diff: the caption's life decided on appear and when the app goes to the background
  (so it holds when it comes back), never while Home is looked at; the measured caption size passed down.
- `SceneHomeOverlay`: measures the caption (hidden, with the notes); on the picture, the band from
  `SceneNotebookHandle.bandTop(notes:geometry:)` to the foot's measured top, the caption only while its life lasts and off the
  accessibility sizes; with the notes as a list, the list's scroll view now ends `gripBand` (29 pt) over the strip and the
  grabber alone stands there. Nothing until the foot is measured. The handle arrives with the strip (`openingPart(.sceneStrip)`).
- `SceneNotebookHandleView` as recovered, with two changes: the caption takes 0.04 em of kerning in Chinese (scaled with the
  text), and the ink comment says what the ink check measured.
- `SceneHome.notebookOpens` / `notebookOpened()` in `HomeStyle.swift`: the beta builds store `LongroadNotebookOpens` in the
  app's user defaults under `#if LONGROAD_FREE` (capped at 99), DEBUG counts for the run, Release keeps nothing.
  `SceneScreenContent` counts every opening (`onChange(of: showsNotebook)`), whatever opened it. The harness gains the Release-only
  needles `NotebookOpensCount` and `LongroadNotebookOpens`; `BuildVariantGuardTests.notebookOpensAreBetaOnly` holds both.
- `AccessibilityID.Scene.notebookHandle`; `scene.notebook.handle` (en, zh-Hans); `NotebookFont.sceneHandleCaption` (Alegreya
  Sans Regular 14, relative to footnote).

## UI tests (step 4)

`HomeTests.testNotebookHandleOpensTheNotebook`: on the calm day's scene Home, a tap at the handle's point opens the hub; after it
is closed, a press-and-drag of 200 pt up that starts at the same point opens it again. The point is the middle of the band from
the lower ground note's words (`annotation("slope")`, `annotation("road")`, their frames less 12 pt) to the strip's top
(`scene.bottomLinks`), at the screen's centre. Whether the swipe from the handle reaches the page's `simultaneousGesture` (and
whether the handle's button also fires a tap at the press) is for the Mac round to confirm; either way the hub opens.

## Brief against the code

- The recovered `groundRoom` comment counts the handle's air at 16 pt (62 pt in all); `SceneNotebookHandle.air` is 15 (its
  comment says why). Both kept as recovered: the rule uses `air`, the room is a number.
- The ink check: the recovered comment blamed "the dusk's flip"; measured here the second ink fails after the ground's flip, as
  the night deepens under a clear sky (above). The first ink holds; only the comment changed.
- The notes as a list: the recovered code says the list "ends this far over the foot" but its overlay was not recovered; this
  lane shortens the list's scroll view by `gripBand` (29 pt) for it.
- The opens count: "where the app keeps its preferences (additive)". `AppPreferences` (App Group, backups, every build) would put
  a scene-Home-only number into Release and backups; the beta home style already lives in this app's user defaults under the
  flag, so the count does too, held by the harness and the guard test as the home style is. Say so if `AppPreferences` was meant.
- `SceneAnnotationLayoutTests` still build their geometry with no bottom inset; on 390 x 844 that puts the ground at 633 instead
  of the phone's 626. Not changed (the handle's test uses the real insets).
- The prototype: two changes outside the composition (the strip's metrics, the ground notes no longer meeting), in both comps.

## Checks (Linux, 21 November 2026 lane; real results)

- `run.sh --filter "SceneRenderingTests|Guard|Catalog"` (with the SceneRendering change): 178 tests in 37 suites passed; the
  slow type-check guard: "38 modules ... no expression over 2000 ms and no function body over 6000 ms". By name after the app
  edits: `SceneNotebookHandleTests` 10 passed, `FullScreenLayoutTests` 12 passed, `notebookOpensAreBetaOnly` 1 passed.
- The full `run.sh` on `ff75391c` (the code as pushed; only documents followed): the Python tools' tests (the simulator check, 49 tests, 2 skipped; the widget bake's skipped: no numpy or fontTools here), the slow type-check guard ("38 modules ... no expression over 2000 ms and no function body over 6000 ms"), then "3226 tests in 468 suites passed". No bitwise fingerprint test failed.
- `tools/linux-check/app-typecheck/run-all.sh` (on the app edits): every package, body and Mac-only test target, App and Widget
  in Debug, Release, Internal and Beta, and the SIL checks with 0 errors and 0 warnings; LongroadUITests with its six known
  Linux-only errors only (four `NSPredicate(format:)`, `NSNumber` as `CVarArg`, `executionTimeAllowance`); "58 logs, no
  expression over 2000 ms and no function body over 6000 ms".
- `python3 tools/strings.py check`: "目录与源码一致".
- The app probe and the Python mirrors: above.

## What the next Mac round must look at

1. Screenshots that change: every scene Home stop of the tour (`home-scene`, `-steepRain`, `-oldTimer`, `-sky2200`, `-sky1800`,
   `-small`, `-largestText`): the ground and the figure about 38 pt lower on the 402 x 874 phone (less on smaller ones), the sky's
   piece where it was; the handle centred between the ground notes and the strip, its grabber a short dark stroke and "Swipe up
   for the Notebook" / "上滑打开笔记本" under it; at the largest text (notes as a list) the grabber alone under the list, the list
   29 pt shorter. Look that the handle reads as part of the ground, not as a system control, and that nothing meets.
2. The smallest phone (`home-scene-small`, 375 x 667 layout) and the largest text: the handle's mode and that nothing overlaps.
3. UI tests: `HomeTests.testNotebookHandleOpensTheNotebook` (new: the tap and the swipe starting on the handle),
   `testSceneNotesNeverOverlapTheText`, `testSceneAnnotationsOpenTheirPages`, the accessibility audits on the scene Home (the
   handle is hidden from VoiceOver; the audit should not flag it, check).
4. Fingerprints: none to regenerate (above); the framed picture's and the widgets' must not move.
5. Release harness: `NotebookOpensCount` and `LongroadNotebookOpens` absent from Release, present in Internal and Beta.

## Still open

- The probe's ten "head pitch / foot lift on steep" failures, on the base commit too (above).
- The caption's life is per install in the beta builds; nothing resets it (a reinstall does).
- How the handle looks and behaves on a phone: nothing here claims it.

## State

- Done: step 0 (this note); step 1 (the prototype, its README, four JPEGs in `shots/home-comp-b-*.jpg`, measurements above);
  step 2's package part: SceneRendering 3.27.0 (the recovered diff applied as it was, `SceneNotebookHandle.swift` as recovered),
  `SceneNotebookHandleTests` (new, 10 tests), `FullScreenLayoutTests` (12 tests), the version pin, `Package.swift.linux`.
  `run.sh --filter "SceneRenderingTests|Guard|Catalog"`: 178 tests in 37 suites passed, the slow type-check guard clean.
- Done since: step 2's mirrors (results in "Checks" below, once written; the probe's 10 failures are the base commit's too).
  Step 3, the app: the bottom inset into the picture's context and the overlay's geometry, the handle placed by the overlay, the
  opens counter (`SceneHome.notebookOpens`, `LongroadNotebookOpens` under `LONGROAD_FREE`, a Release-only needle and a guard
  test), the identifier, the string, the font. App type-check on stub SDKs: clean apart from the UI tests' six known Linux-only
  errors; no slow type-check.
  Step 4: `HomeTests.testNotebookHandleOpensTheNotebook` (a tap on the handle, then a swipe up that starts on it), type-checked
  on stub SDKs only; it runs on the Mac. The screenshot tour's scene Home stops show the handle already (each is a fresh launch,
  so DEBUG's count is 0 and the caption shows); no stop was added.
  Step 5: `docs/architecture.md` (the context's new field, the handle's rule, SceneRendering 3.27.0, the Linux list),
  `CHANGELOG.md` (an entry with its changed outputs), D-UI product v3 items 1 and 4 (a dated line each, no new number), and this
  note's final sections.
- Done: every step of the brief. The full Linux run is in "Checks".
- Next: the lead's review, then the Mac round (see "What the next Mac round must look at").
- Open: see "Still open".
