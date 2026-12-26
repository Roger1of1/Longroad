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

- Done: Home (the header with one mark, no words on an ordinary day, the marks on the ground, the session's card), and the picture's room.
- Next: Details' header with the date and Settings, the day's sentence as its title and the row "Focus timer"; the quick note's sheet (until
  then the mark opens the full check-in); the UI tests; the pictures; the pages' last polish.
- Open: between this commit and the next one the scene Home has no way to Settings: it moves to Details' header.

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

## Checks

| check | result |
| --- | --- |
| `tools/linux-check/run.sh --filter 'SceneRenderingTests|AppPresentationTests|Guard'` | 678 tests in 113 suites passed (Linux) |
| type-check of the app in Debug, Release, Internal and Beta | 0 errors, 0 warnings |
| `tools/figure-rig/app-probe/run.sh check-picture` | passed: on the full screen he keeps 18.7 pt inside the edges, 30.4 pt from the sky's piece, his stretch 7.9 pt |
| `tools/coast/ink.py` | every word holds 4.5:1; the grabber 3.5:1, the quick note's mark 4.5:1 on the grass, 2.65:1 and 3.3:1 on a pale road |
| `tools/coast/tests/test_ink.py` | passed |
| `tools/watercolor-art/check_scene_ink.py` | failed once with the line over the grabber (4.09:1 at nightfall on the painted hill, which stands on Home only where the coast's pictures are missing); its ground's veil is stronger now, 4.67:1 |

## For the Mac round and the phone

- The marks against the grass on the phone in the sun, and a finger that pulls up from the grabber beside the home indicator.

## For the papers

Nothing yet.
