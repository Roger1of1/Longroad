# The widget with somebody alive in it

Lane `claude/living-widget`, 26 December 2026 (Seattle). Plan: [2026-12-26-picture-alone-and-living-widget.md](../plans/2026-12-26-picture-alone-and-living-widget.md), section 4 (D-UI-31). What the technique can and cannot hold on a
phone: [widget-animation.md](widget-animation.md).

## What this lane builds

The Home Screen widget of the Internal and Beta builds becomes a picture without a word in which a person lives, in six steps, each able to go without the next:

1. No word in any state, the person at 0.6 of the widget's height, and three pencil strokes over his head as the answer to a finger.
2. The engine: a clip of any length up to a minute plays on 20 lanes (60 texts); a clip goes from a posture to a posture; holds; chain fonts; budgets held by code.
3. The scenes and the day: a minute that repeats with up to two short scenes in it, a new minute about every quarter of an hour, the evening on the seat, the night asleep.
4. The touch: stored with its count, answered at the next join of the walk, touches in a row growing.
5. Films of it, drawn from the baked fonts by the lanes' own arithmetic.
6. Later, when the lead says so: the ground's strip (`claude/coast-ground`) and the new actions (`claude/living-actions`).

The public build's painted widget and the Lock Screen keep what they have.

## State

- Done: the layout of the moving widget's picture (`SceneComposition.living`: `PlaceholderLayout(size:canvas:slope:composition: .living)`), with its tests; the table of his life with its
  reader and tests. Nothing draws them yet: the widget still shows the picture of 25 December.
- Next: the bake of the clips into fonts (and the bytes a drawing takes), the minute's layers (`DrawnFigureMinute`) and their tests; then step 1.
- Open: everything a phone has to show (below).

## The table of his life

`tools/widget-bake/drawn-minutes/life.json` is the one place that says what he does: every clip with the postures it goes from and to, its length, the road under it and its drawn frames; the
scenes (age, day, hours, weight, cooldown, steps); the answers to the first to fourth touch; the hours of his day. The bake, the widget, the films and the sample page are made from it. Its
`note` explains each field, and `python3 tools/widget-bake/life.py` prints what is drawn, what is missing and what does not fit.

**A new action** is a folder `tools/widget-bake/drawn-actions/<age>-<name>/` (pictures of ten a second at 0.48 px a unit, `build.json` with `from`, `to`, `frames`,
`footTravelPxPerFrame`) and one row in `clips` that `needs` it. The scenes and answers that name it are in the table already; until the folder is there they are left out, and the build is
whole without them. A pack that walks on (W to W) lasts a whole number of the walk's cycles and has the walk's own road.

`drawn-actions/middle-stop`, `middle-start` and `child-stretch` are copies of the packs of `claude/living-actions`: cuts of drawings the app has played since December. **The new drawings
(the waves and what follows) are not on this branch**: Roger sees their videos first.

## Decisions

(What the plan does not say and this lane chose; filled as it is built.)

- **The road ends where an arm raised a quarter of his height over his hair still fits** (`SceneLayoutMetrics.livingArm`), so on the steepest road it is 34 per cent of the small picture's
  width instead of 39. The other three slopes keep the length their numbers give them.
- **The sky's piece keeps clear of the grass with the real room of the new sky's pieces** (the light's disc, the fair cloud with its round ends, the rain cloud, the rain;
  `SceneLayoutMetrics.LivingSky.rooms`, the numbers of the sky lane). Only the steepest road of the wide widget moves it, to the middle of the picture (0.53 of its width).

- **The child's lids are painted, not generated** (`tools/widget-bake/child_lids.py`, `drawn-minutes/child-*-lids`): the child had no shut eye on either rest picture, so they could neither
  blink nor sleep. Only the eye changes. It is a small new drawing: Roger should see it with the others.

## Checks

| check | result |
| --- | --- |
| `run.sh --filter SceneRenderingTests` (Linux) with the layout | 227 tests in 29 suites passed |
| `tools/widget-bake/tests/test_life.py` | 20 tests passed |

## For the Mac round and the phone

## For the papers

