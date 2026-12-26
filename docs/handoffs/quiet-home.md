# The picture alone: Home without words, the quick note, and Details with what moved there

Branch `claude/quiet-home`, begun at 00:31 on 26 December 2026 (Seattle). The specification is section 2 of
[the plan of 26 December](../plans/2026-12-26-picture-alone-and-living-widget.md) and D-UI-30 in
[UI decisions](../specs/ui-design-decisions.md); what the coast's Home was before is in [coast-home.md](coast-home.md).

## What this lane builds

- **Home is a picture:** the date at the upper left, one icon at the upper right (Details), the coast with the person, the grabber in the middle
  of the foot and one notebook icon at its right (the quick note). No sentence, no focus button, no card and no Settings icon on an ordinary day.
- **The quick note:** a small sheet with five faces. One touch keeps the note and closes it.
- **Details:** the day's sentence is its first line, Settings' icon stands in its header, and Today ends with the row "Focus timer".
- **The picture's room:** the person a little larger and the ground a little lower, if every clearance test holds.
- **The pages behind the picture** (the plan's section 6): one margin on both sides, one row that names a page and closes it, and Home's own shore
  behind the small road.

Only the scene Home (Debug, Internal and Beta builds) changes. The public build's classic Home keeps its buttons and its words.

What stands on Home now, in every state (the table of [coast-home.md](coast-home.md), brought to this day):

| state | at the top | on the ground | card at the foot | a touch on the picture |
| --- | --- | --- | --- | --- |
| first screen of a fresh install | stamp; "One picture of how your body is doing" and its line | the line "Tap the road, the sky or the person" alone, 16.5 pt | "Use my data", "Look around first" | opens that page of the sample |
| Home before Health was asked for | stamp, Details' mark; the sample day's own sentence | the line alone until the first touch, then the grabber | "Use my data" alone | the sample's pages |
| Home while the own day is on its way | stamp, Details' mark; the status sentence with its rule or link | the grabber, the line over it, the quick note's mark | none | the sample's pages |
| the own Home, an ordinary day | date, Details' mark; no words | the grabber, the quick note's mark; the line until the first touch, one day at most | none | opens that page |
| the same, where something is asked | the setup sentence, a notice, or the small line of the trial's last day | the same | none | opens that page |
| a focus session | the session's words, "Then walk 10 min", "Remind me then" | nothing | the session's row over "End focus" | opens that page |
| "How it works", from Settings | stamp; "One picture …", then what the taken day means | nothing | Rested, Usual, Worn out over "Close" | on the person: the next day; no page |

## State

- Done, all of it: Home (the header with one mark, no words on an ordinary day, the marks on the ground, the session's card); the picture's room;
  Details (the date, Settings and the close mark in its header, the day's sentence as its title, the five tiles, "Focus timer"); the quick note's
  slip; the pages' margins, their one top row, Recovery's line and the scale's shore; the UI tests, the audits, the fit test and the screenshot
  tour that touch what moved. The lead's branch is merged in as of `c0120640`.
- Left for later: composed pictures of the remaining states (the night, a steep road, the largest text sizes, the sample while the own day is on its
  way) on one sheet. The tour takes each of them on the Mac. And the whole of `tools/figure-rig/app-probe/run.sh check`: only its
  `check-picture` has run on this tree.
- Open: on a road the app does not know the grabber has 2.65:1 at dusk on the smallest screen, under the 3:1 a mark should have (3.5:1 on the grass).
  Details opens from the mark at the top too. The UI tests have only been type-checked; they run on the Mac.

![Seven screens on the usual and the small phone, beside Home as it was until 25 December](../reviews/media/2026-12-26-quiet-home/screens.jpg)

Composed from the app's own numbers, fonts, marks and pictures, not taken from a simulator: the coast as `tools/coast/probe.py` draws it, the rest set by
hand. The first column is Home as it was. The Energy page shows one sky where the app draws one for each part of the day.

## Decisions

Chosen here, where the plan does not say:

1. **The composition** (`SceneLayoutMetrics.FullScreen`, SceneRendering 3.44.0). The lead's choice of the three holds: the child 220 of 874 pt
   high (1.12 of what it was) and the road's low end at 0.765 of the height, everybody else and the coast to the same scale. Two things moved with it, because he
   stands taller: the sky's piece hangs at 0.32 of the height (0.364), and the lighthouse begins 0.28 of the width ahead of him (0.25). Both keep further from him
   than before on every phone. The sky's piece cannot go higher: on a 375 x 667 pt screen the sun's top is 3 pt under two lines of headline with a line under them.
   What it costs: his walk is a little shorter (x 119 to 250 on the 402 x 874 pt screen, 108 to 264 before).
2. **The picture is the same with a card and without one**, so nothing in it moves when a session begins or ends. The marks and the card cross over in a
   fade of 0.12 s, and at once in the still mode.
3. **Over a card there is room for one thing** between the road and the card: the line first, the grabber once the line has done its work. On an ordinary day the
   grabber and the quick note's mark stand on one line 28 pt over the home indicator (over 14 pt of air where there is none), the line over the grabber.
4. **While a session runs** its card is its row over "End focus" alone, at the card's whole width: no "How do you feel?" and no grabber. The header's mark
   and the pull remain.
5. **While the own day is on its way** no card stands at the foot. The words say where the day is, and the quick note's mark is there: a note is really theirs.
6. **The marks' ink** is the ground's, with no veil. The quick note's mark and the header's are whole; the grabber has 0.8 of it (it had 0.34 to 0.6, and stood at 2:1
   on the grass by day). `tools/coast/ink.py` holds both to 3:1 at every hour, and the grabber on a pale road to 2.5:1.
7. **A finger on the open grass** opens Recovery down to the screen's lower edge, where no card stands: it is the road's ground.
8. **Details' title** is the pages' own headline, 27 pt (`PageHeadline`), so that the sentence looks like the ones behind the tiles. The header has the
   date, Settings and the close mark; VoiceOver hears "Details" before the date. At the accessibility text sizes the sentence and the tabs scroll with the
   page, and the date is short there ("Sun, Jan 17"), on Home too; VoiceOver always hears the whole day.
9. **Settings is a sheet over Details.** Its head says "Details" where it says "Home" elsewhere, and closing it leads back there; what was changed is read
   again. Over a sample's Details, Settings are the person's own and wear no stamp.
10. **"Focus timer"** is the last thing of Today, after the widget's offer. It shows no minutes (VoiceOver says them), and is absent while a session runs and
    where none can start. From the sample's Details, while the own day is on its way, it starts the person's own session.
11. **The five tiles** are one family in every build (`NotebookHubTile`): his head is cut from the drawing he has on Home at his age, the road is the coast's, the
    moon and the stars stand on a night sky (on the day's pale one they were lost, 1.4:1). A missing reading is a plain tile with its icon in the third ink.
    The classic Home's Details keeps its name, its margin rule and its grid.
12. **The quick note** draws no close button and no grabber: a touch above it, a pull, VoiceOver's "Close" and its two-finger Z close it. The faces are a fifth larger
    than on the full sheet and the ring goes round the face alone (round the word too, it ran through "Not great"). A touch shows its ring for 0.3 s, then the slip
    goes. "Not feeling well today" keeps it open, with its "Feeling better" and "Added by mistake, delete". The picture stays in sight above it and he walks on.
    What the check-in learns from (LP6) is taken when the slip opens, as with the full sheet.
13. **What else opens the check-in:** a landing card's "How do you feel?" opens the slip on the scene Home; the Energy page's link opens the full sheet with the energy
    question and Save, as before; the classic Home opens the full sheet everywhere. No Shortcut opens either (there is none in `Shared/Intents`).
14. **One margin on every sheet the scene Home opens** (`NotebookMargins.even`, one value in the environment set where the sheet is presented): Details, the
    pages, a session's end, "What do I need?", the sample's pages and the check-in over the Energy page. Cards from 20 pt, words from 22, half the grid, no red
    rule and no icon in a column of its own. Settings and the paywall keep the notebook's column, over the scene Home too; so do the classic Home, the methods,
    the first run and the public build, none of whose sheets changed.
15. **One row names a page and closes it** (`SheetTopRow`), on the picture and on paper: the name in 17 pt, what is said after it in the same face at 14 pt, the close
    mark in 44 pt at the place Details has it. What is said after a name is the time the page is about, where that is not today: Body age's "Week of …", a session's
    beginning and end; a page about today does not say the date again that Details has just said (D-UI-22). A sample day's stamp stands at the line's end instead.
    The sheets on paper keep the pencil grabber.
16. **Recovery's line** is "Last 7 nights". Only where a fast heart at night made the road very steep, and the week's average does not show it, does the line say
    that instead. Its card in Details still says how the week was ("Less rested than usual"): there no headline says it.
17. **The small road** (the scale on Recovery, the tile in Details) stands before Home's own bay, laid under the path and the grass at 0.8 of its strength by the baker
    (`scale` in `tools/coast/bake.py`). Its window ends well before the lighthouse, which has its one place on Home.
18. **The widget's offer** on Today stands on the tiles' lines: its mark under theirs, its words under the cards'.

## Checks

On Linux, on the tree with the lead's branch merged in:

| check | result |
| --- | --- |
| `tools/linux-check/run.sh --filter 'SceneRenderingTests|AppPresentationTests|WidgetCoreTests|CatalogCountNoun|NotebookColorTests|Guard'` | 844 tests in 134 suites passed |
| type-check of the app and of the widget in Debug, Release, Internal and Beta | 0 errors, 0 warnings |
| type-check of the UI tests | only what the stub SDK always lacks (`NSPredicate(format:)`, `NSNumber`, `executionTimeAllowance`), 10 |
| `tools/figure-rig/app-probe/run.sh check-picture` | passed: on the full screen he keeps 21.5 pt inside the edges, 34.6 pt from the sky's piece, his stretch 10.8 pt |
| `tools/coast/probe.py check` | 163 pictures, 0 faults |
| `tools/coast/ink.py` | every word holds 4.5:1; the grabber 3.5:1, the quick note's mark 4.5:1 on the grass, 2.65:1 and 3.3:1 on a pale road |
| `tools/watercolor-art/check_scene_ink.py` | passed. It had failed once with the line over the grabber (4.09:1 at nightfall on the painted hill, which stands on Home only where the coast's pictures are missing); its ground's veil is stronger now |
| `tools/coast/bake.py check`, the tests in `tools/coast/tests` | clean; 41 passed |
| `tools/drawn-home/tests/test_pack.py`, `tools/notebook-icons/build.py --check`, `tools/strings.py check` | 32 passed; passed; passed |

## For the Mac round and the phone

- The marks against the grass on the phone in the sun, and a finger that pulls up from the grabber beside the home indicator.
- The quick note's slip is as high as what it holds, measured when it opens: at every text size nothing of it is cut off, and a face shows its ring before the
  slip goes.
- Settings over Details, and back: a sheet over a sheet.
- New in the tour: `home-scene-quickNote`, `home-scene-details`, `home-scene-recovery`, `home-scene-energy`, `home-scene-you`, `home-scene-bodyAge` with their small
  and large forms. New among the UI tests: `NotebookFitTests.testTheSceneHomesSheetsFit`, `CheckInTests.testTheQuickNoteIsOneTouch`,
  `AccessibilityAuditTests.testQuickNote` and `testDetailsFromTheSceneHome`.

## For the papers

- `docs/handoffs/drawn-home.md` and `docs/architecture.md` still name `bandTop`; the composition's numbers are in `SceneLayoutMetrics.FullScreen` alone.
- `docs/handoffs/coast-scene.md` says that the scale lies on plain air: it lies on the bay now, and `air` in `coast.json`'s `scale` is the colour of the
  picture's top row.
- `SceneRendering.version` is 3.44.0 on this branch.
- Changed in other lanes' folders, numbers and checks only, no picture: `tools/watercolor-art/scene_picture.py`, `check_scene_picture.py` (the composition's
  numbers, the sky's piece at 0.32) and `check_scene_ink.py` (where the line stands, the painted ground's veil), `tools/coast/*` (the same numbers) and
  `tools/drawn-home/tests/test_pack.py` (his head's place on the packed drawings).
