# The Field Notebook's motion

The lead's ruling for the UI's motion, made after Roger's request of 10 November 2026 to raise the app's aesthetics and animation
("top-tier design, nothing machine-made"). Every number lives in one place, `NotebookMotion` (`Sources/AppPresentation/Motion/`,
Foundation only, tested on Linux); the SwiftUI side is `App/Notebook/Motion/`; a browser demo of the same numbers is
[`ui-mocks/motion-v1/index.html`](ui-mocks/motion-v1/index.html). This file is the written language: what moves, why, where.

## The language: three materials, one behaviour each

The page is a yellow pad with a watercolour on it and ink on top. Each material moves in exactly one way; everything else stays
still.

| Material | Behaviour | In one line |
|---|---|---|
| Paint | breathes | Only the picture moves continuously. Its figure keeps its own clock, capped at 30 frames a second (`SceneRenderingConstants.Animation.minimumFrameInterval`, Roger's hard limit). The UI's motion never drives or speeds that clock. |
| Ink | writes | What the pen drew appears as written, **once**, then stays. |
| Paper | settles | Cards and sheets arrive a short way, on a critically damped spring. Nothing overshoots. |

Two smaller rules complete it: **stamps press** (a pen-outlined button gives under the finger) and **measured numbers settle** (a
card's hero readout comes to rest like an instrument). One orchestrated moment exists: **the opening** on a cold launch.

Not in the language, on purpose: bounce, glow, shimmer, count-up from zero, parallax of the page (cards or text that slide against
each other), anything that loops, any transition between screens of our own (the system's push and sheet stay). The picture is
paint and is no page: since 25 December 2026 its coast moves back under the person's steps, each layer at its own speed (D-UI-27). No single animation runs longer than 1 s (`NotebookMotion.longestAnimation`);
a sequence of them may.

## Tokens, each with its reason

### Ink writes (`NotebookMotion.Ink`)

| Token | Value | Reason |
|---|---|---|
| `stroke` | ease-out, 0.7 s | A hand rules a line across a card in 0.6-0.9 s, slowing into its end. |
| `projection` | ease-out, 0.35 s, after the stroke | The dotted projection is a guess added to the line, so it is shorter. |
| `marks` | ease-out, 0.2 s, after the stroke | End dots and their pen values are set down, not drawn. |
| `noteGap` | 0.25 s | The hand's way from the end of the line to the margin. |
| `noteWords` | ease-out, 0.35 s | Handwriting, revealed left to right with a soft 10 pt edge (wet ink, not a mask's cut). |
| `noteArrowGap`, `noteArrow` | 0.2 s, ease-out 0.3 s | The arrow starts while the last word is wet: words and arrow take about 0.5 s. |
| `mark` | ease-out, 0.3 s | One pen mark of a wrist's length: an underline, a check, a brace. |
| `ring` | ease-out, 0.45 s | Swept once round from where the pen sets down; longer than a straight mark. |
| `wash` | ease-out, 0.3 s | Hatching and washes are laid, not drawn: they fade in. |
| `headlineGap` | 0.45 s (= `Number.settle`) | A headline's pen marks (ring, underline) wait for the number they mark to have settled. (The confidence tally and its `tallyMark` / `tallyLongest` beat were removed with the tally on 20 November 2026, D-UI-10 item 5 amended.) |
| `inViewShare`, `inViewPoints` | 40 % or 64 pt | A card's ink starts once this much of it is in view. |

The order on a chart is the order a hand works: wash, line, then its dots and the dotted projection, then the margin note
(`noteGap` after the line), then the note's arrow. A chart's beats are `Ink.Beat`.

**Once.** `MotionLedger` remembers, for the life of the process, which place (`"detail.slope.chart"`) holds which data (a
fingerprint). The same data is never written twice in a run: not on scrolling back, not on opening the page again, not when
SwiftUI rebuilds the view. New data (a new night, a new day) writes anew. A chart is fingerprinted by what identifies it (its last
night or week, the day), never by a value that moves every minute.

### Measured numbers settle (`NotebookMotion.Number`)

| Token | Value | Reason |
|---|---|---|
| `startShare` | 92 % | Enough travel to read as a needle coming to rest; not a count-up from zero. |
| `settle` | strong ease-out, 0.45 s | Most of the way at once, then a slow last step. |
| `change`, `changeTravel` | 0.2 s, 4 pt | A value that changes in place cross-fades, sliding 4 pt the way it moved. |

Only a card's hero readout settles (steps, milliseconds, a countdown's minutes), once per run, the first time it is read. Small
numbers never animate. A duration settles within its hour (4 h 55 m from 4 h 31 m): the hours stand still and the digits never widen
(`SettlingAmount`). The settling number is drawn over the number at rest, which keeps its place in the layout and in VoiceOver.

### Paper settles (`NotebookMotion.Paper`)

| Token | Value | Reason |
|---|---|---|
| `settle` | spring, response 0.38 s, damping 1 | Paper coming to rest: slows into place, cannot bounce. |
| `travel` | 6 pt | Enough to see it laid down, too little to read as a slide. |
| `rowGap`, `staggeredRows` | 35 ms apart, the 8th row and later together | A long list still unfolds within a second. |
| `fold` | ease-out, 0.2 s | Folding is quicker than unfolding and has no order: the paper is taken away. |
| `sheetRise`, `sheetLead` | 8 pt, 0.3 s | A sheet's content rises as the sheet arrives; ink and numbers on it wait for it. |
| `rowReadable` | 0.12 s | A row's number starts to settle once the row can be read. |
| `changeTravel` | 4 pt | The verdict's new words slide this little while the old ones fade (`fold`). |
| `landingTravel` | 14 pt | A landing card comes down from above (the mock's 14). |
| `flickDistance`, `flickThrow`, `flickSlope` | 96 pt, 0.6 of the width, 1.5 | A landing card is flicked away by a mostly sideways drag; the page still scrolls. |

### The Notebook pulled up by hand (`NotebookMotion.Pull`, 26 November 2026)

(The screens call this sheet Details since 25 December 2026, D-UI-25; the code and this page keep the name Notebook.)

On the scene Home a drag up from the handle, the picture, its words or the strip (not the text's scroll view, which scrolls: at
a large text size the date and the verdict scroll above the figure; the notes' list until the notes left the scene Home on
1 December 2026, D-UI-23) lifts the Notebook's own paper from the bottom edge, exactly as far as the finger has gone
(`App/Home/Scene/NotebookPull.swift`). Roger's swipe on the handle had pulled nothing: the swipe was switched off with the notes as
a list, and on the picture nothing moved before the finger lifted 70 pt higher.

| Token | Value | Reason |
|---|---|---|
| `startDistance` | 8 pt | Less is a tap (the handle's tap opens the Notebook); more is a drag. |
| `openDistance` | 96 pt, by the finger or by its throw | About the strip's height: the Notebook opens once its paper has come up over the strip. Let go short of it, the paper settles back (`Paper.settle`). |
| `handOff` | spring, response 0.42 s, damping 1 | Let go to open, the paper goes on to the sheet's place while the system's sheet rises under it. |
| `paperStays` | 0.75 s | After the hand-off has come to rest the sheet covers the paper, and it is taken away unseen. |

With Reduce Motion the paper still follows the finger (the person moves it), but it fades where it stands instead of settling
back, and it does not run on to the sheet's place: the sheet rises over it. In the still mode it goes at once.

### The scene Home answers a touch (`NotebookMotion.Answer`, 25 December 2026)

A touch on a part of the picture, on its cell in the key row or on the day's sentence is answered at the top (D-UI-25,
[the plan](../plans/2026-12-24-clear-first-minute.md), sections 3.3 and 3.4). **The words come first**: they change in the same update as the light tick, and the
picture's own response follows.

| Token | Value | Reason |
|---|---|---|
| `words` | ease-out, 0.12 s, a plain cross-fade | Under a finger the paper's fold (0.2 s and a slide) reads as slow. The day's sentence still changes as paper when it changes by itself. |
| `hold` | 8 s | Then the day's sentence comes back. No limit under VoiceOver, under Switch Control and at the accessibility text sizes (`SceneTouch.hold`): whoever listens or reads very large needs a time of their own. The time does not run under a sheet, and leaving the app ends it. |

The picture's response is SceneRendering's (`SceneHighlight`, 0.18 s ease-out, no overshoot) and stands as long as the answer: the sky's piece grows to 1.06, up
and away from the figure; the road's line is drawn 1.7 times as wide at full strength, behind his feet; the figure keeps to his own life, and only his cell
answers. With Reduce Motion the picture's response is there at once and the words keep their short fade. In the still mode everything changes at once and an answer
has no time limit.

### Stamps press (`NotebookMotion.Stamp`)

A pen-outlined button (the primary button, the pill) scales to **0.97** and its ink goes a shade deeper (5 % towards black on the
day's paper, towards white on the night's, so a press never reads as less contrast); tappable rows and card rows scale to **0.985**
(a full-width row moves as far at its edges as a button does at 0.97). Touch down 80 ms ease-out; release a critically damped
spring of 0.25 s. Haptics use SwiftUI's own `sensoryFeedback` and nothing custom: a light tap on a screen's primary action, a
selection tick when a figure or a box is chosen, a success when a check-in is saved.

### The opening (`NotebookMotion.Opening`)

Home opens on the bare pad. The picture blooms (opacity 0 to 1 over 0.7 s, ease-out, from scale 0.985, a wash soaking into paper);
the verdict card follows 0.25 s after the bloom starts; the summary line and the two actions follow 35 ms apart; all are at rest in
under 1.3 s (`Opening.budget`, checked in `NotebookMotionTests`). It waits at most 0.35 s for Home's first data. It plays on a cold launch only:
each part remembers that it has arrived, so a return from the background, a rebuilt Home and the example's Home (which is handed no
opening) show everything at once. A part that only comes to be later (the verdict card once the entitlement is known) arrives when
it does, with no wait.

The scene Home plays the picture, the verdict, then its actions strip with the Notebook's handle 35 ms after the classic Home's last
part (0.39 s), all at rest in about 0.95 s (`Opening.sceneLength`). Before the first picture a sample day stands there, which plays no
opening (D-UI-25).
Its four notes arrived 35 ms apart before the strip until 1 December 2026, when they left the scene Home (D-UI-23).

The first paint in session blooms as the opening's picture does (UI plan lane 3 part 2, 23 November 2026; the scene Home only):
when the picture goes from a sketch on paper to a painting while Home is on screen (the first day's settlement), the painting
blooms in over the paper and the sketch fades under it; the words change as paper, the rest arrives as it always does. Only that
direction, after the cold launch's opening, not on a return from the background (`Opening.paintBlooms`); a plain fade with Reduce
Motion, nothing in the still mode. The classic Home's framed picture changes without it.

## Where each primitive is used, screen by screen

| Screen | Ink | Numbers | Paper | Feedback |
|---|---|---|---|---|
| Slope detail | Headline: the pencil ring on today's tier, the double underline (both after the number). 28-night chart: usual-range wash, night dots, then the 7-night line, its end dot and value, then the margin note and its arrow. | Hero (ms) settles. | Sheet rises (`sheetPaper`). | - |
| Weather detail | Headline underline. Strip: colour blocks and their words laid, the Now stroke drawn, then the next-change pen stroke and its time. | Hero countdown (hours stand, minutes settle once, then run down by themselves: its value is not a change in place). | Sheet. | - |
| Today's road | Headline underline. Steps chart: wash, the day's line, its end dot, the dashed projection, its end ring and values, the margin note and arrow. | Hero (steps) settles. | Sheet. | - |
| Body age | Headline underline. 12-week chart: the weekly line with its end dot and value, and a dashed line for the real age (the hatched band of its range went on 25 December 2026, D-UI-25). | The age stays still (see below). | Sheet. | - |
| Energy | None: the page has no chart, number or pen mark. | - | Sheet. | - |
| Today's age | The ring around today in the week strip is swept once. | - | Sheet. | - |
| Check-in sheet | - | - | Sheet rises. | Tick on choosing a feeling or an energy box; success when saved. |
| Session end sheet | - | - | Sheet rises. | Tick on choosing a figure (this also keeps the note). |
| Delete all, passphrase, diagnostics, region, paywall | - | - | Sheet rises (all are `DetailSheetFrame`s). | - |
| Settings pages, Methods | - | - | The page's content is laid down the first time it is opened in a run (`IndexPage`). | - |
| Onboarding pages | - | - | Each page's content is laid down the first time it is shown (`OnboardingPage`). | - |
| Onboarding's last page (the first day, UI plan lane 3) | - | - | When the first day's outlook changes the form (checking to a history, reading to read), the title block and the road change as paper (`changesAsPaper`, as Home's verdict); the reading rule's fill follows the backfill unanimated. | - |
| Landing cards | - | - | Come down 14 pt once per notification; flicked away sideways until answered. | - |
| Home | - | - | The opening (cold launch only); the Notes rows unfold 35 ms apart and fold in 0.2 s; the verdict's words change as paper; on the scene Home an answer takes their place in a 0.12 s fade. | On the scene Home a selection tick when a part answers a touch. |
| Every pen-outlined button, tappable row | - | - | - | Stamp press (all button styles). |

**Left still, and why.** The age on body age's page (and today's age) is an identity, not a measurement coming to rest: a figure that
climbs from 35 to 38 reads as a claim. The Energy page has nothing the pen draws. The "usual range" number line and the nights-compared
drawing on the slope page are small figures inside a card whose chart already writes; a second writing on the same screen would
compete. The segment rating strip on Home's session entry has no haptic: it is replaced by its "Noted" row in the same update as the
tap, so the view that would carry the feedback is gone. The paywall and settings rows get paper only: nothing there is a drawing or a
measurement.

## Reduce Motion and the still mode

`NotebookMotionMode` has three values, read from the environment (`EnvironmentValues.notebookMotion`):

- **full**: the language as written.
- **reduced** (Reduce Motion): every movement is replaced by a plain 0.15 s fade or by nothing. Ink is there complete, numbers show
  their value, an unfold is a fade, a press is the plain highlight the styles always had (nothing scaled or shaded), the landing card is not
  flicked (the Close button remains), the opening is not played.
- **still** (the UI tests' mode, `-DVMotion off`, read inside `#if DEBUG` by `DebugLaunchScreen.pinsMotion`, passed on every
  launch by `LaunchScenario.motionPin`, listed in `tools/check-release-harness.sh`'s needles so a Release build cannot carry it):
  nothing the motion language adds animates, and every view is in its end state **from its first frame**, drawn by the same views
  as before there was motion. Every primitive tests the mode before it installs anything: `inkWritesOnce`, `settles`, `arrivesOnce`,
  `changesAsPaper`, `paperRow`, `sheetPaper` and `flickedAway` return their content untouched unless the mode is full; `inkStroke`,
  `inkSetDown`, `inkRevealed` and `SettlingNumber` read an environment whose default is "at rest" and draw the plain stroke, the
  plain view or the plain text.

## What the Mac round must check

1. **All UI-test screenshots must not move.** Given the still mode, every screenshot the tour takes must be pixel-identical to the
   previous round's (the detail pages, the sheets, Settings, Methods, onboarding, the paywall, Home with Notes open and closed, the
   landing card). Any diff is a bug in a primitive's still path, not an expected change.
2. Zero-warning App and Widget builds; the full macOS test suite; the Linux-checked `AppPresentationTests` for `NotebookMotion`,
   `MotionLedger`, `SettlingAmount`, `HomeNotesUnfold` (the opening's length stays under its 1.3 s budget).
3. By hand, in full motion, on a device (the first round on which any of this runs; the Linux stubs only type-check it):
   - a detail page opened for the first time in a run: the ring and underline appear after the number has settled; the chart's
     line is drawn left to right in about 0.7 s, then dots, projection and the margin note; open it again: nothing moves;
   - scroll a detail page so its chart is below the fold: it waits, and writes when it comes into view;
   - the settling number never widens, and VoiceOver reads the number at rest;
   - the check-in and session-end sheets rise 8 pt; ticks and the success haptic are felt; Save's success is felt once;
   - Settings pages and onboarding pages lay down once; the landing card comes down and flicks away, and a mostly vertical drag still
     scrolls Home;
   - Home on a cold launch: picture, then verdict card, summary, actions, at rest in under 1.3 s; background and return: nothing moves;
     Notes unfolds row by row and folds quicker; the verdict's words change at 20:00 as paper;
   - Reduce Motion on: none of the above moves; the 30 fps cap holds (`-DVFrameLog` shows no frame closer than 33 ms) while the
     opening plays.
4. The picture's frame log with the opening running: the UI's motion must not change the figure's cadence.

## Adding motion later

Use a primitive, give the place a name and the data a fingerprint, and keep the still path the plain view. Do not add a number
outside `NotebookMotion`; add the reason beside it and mirror it in the demo.
