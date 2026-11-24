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
- Next: step 5 (docs, in the working tree), the full Linux run, this note's final form.
- Open: nothing new.
