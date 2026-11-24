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

## State

- Done: step 0 (this note).
- Next: step 1, the prototype.
- Open: nothing yet.
