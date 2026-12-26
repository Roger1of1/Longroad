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

- Done: the layout of the moving widget's picture (`SceneComposition.living`: `PlaceholderLayout(size:canvas:slope:composition: .living)`), with its tests. Nothing draws it
  yet: the widget still shows the picture of 25 December.
- Next: the table of what he does (`tools/widget-bake/drawn-minutes/life.json`), the minute's layers (`DrawnFigureMinute`) and their tests; then step 1.
- Open: everything a phone has to show (below).

## Decisions

(What the plan does not say and this lane chose; filled as it is built.)

- **The road ends where an arm raised a quarter of his height over his hair still fits** (`SceneLayoutMetrics.livingArm`), so on the steepest road it is 34 per cent of the small picture's
  width instead of 39. The other three slopes keep the length their numbers give them.
- **The sky's piece keeps clear of the grass with the real room of the new sky's pieces** (the light's disc, the fair cloud with its round ends, the rain cloud, the rain;
  `SceneLayoutMetrics.LivingSky.rooms`, the numbers of the sky lane). Only the steepest road of the wide widget moves it, to the middle of the picture (0.53 of its width).

## Checks

| check | result |
| --- | --- |
| `run.sh --filter SceneRenderingTests` (Linux) with the layout | 227 tests in 29 suites passed |

## For the Mac round and the phone

## For the papers

