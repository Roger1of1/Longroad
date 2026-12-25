# Clear first minute, lane H: one straight hill

Date: 25 December 2026 (UTC; 24 December in Seattle). Branch `claude/clear-slope`, cut from `claude/clear-first-minute` at `42d8f9a7`.
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), section 3.11 (D-UI-26).

![Before and now, and every family on the four slopes](media/2026-12-25-clear-slope/one-straight-hill.jpg)

The pictures are drawn by `tools/watercolor-art/scene_picture.py` with the app's own art, the rig's figure and the checked copy of the
layout; the words and Home's card are stand-ins. Drawn off the phone, so they show the picture, not the app.

## What this lane builds

1. The ground of every picture is one straight line from the canvas's left edge to its right edge, at the slope's own angle, through the
   road he walks. No level run-in, no level top, no corner.
2. The sky's piece keeps clear of that line by a rule.
3. The flat Lock Screen widget (`accessoryRectangular`) draws the four slopes at 0.55 of their angle.
4. The landing under the drawn widget's figure goes, with its tests: it straightened the line where the road turned, and the road no
   longer turns.
5. The same picture in the copies that draw it off the phone: `scene_picture.py` and its check, the renderers, the app probe.
   `tools/widget-bake/widget_bake.py` has the road's two ends only, for the figure's sweep, and draws no line; the prototype in
   `examples/widget-animation-mvp` stays as it was made.
6. The small widget's sky piece, further from him and smaller, and the tests that hold it there.

He does not move: the road, his size, his feet, his lean and the clips of the drawn widget are what they were.

## State

- Done: today's values written down and committed before the change (`c62b8c23`; they passed on the code before it); the line, the sky's
  rule, the flat Lock Screen widget, the landing removed; the tests changed to the new ground; the copies (Python, the renderers, the
  app probe); the pictures, looked at; the version; the merge of `claude/clear-first-minute` at `65fe5833` (lane A in it).
- Reviewed by the lead and joined with `claude/clear-first-minute` at `1d821ce3` (25 December, 04:20 in Seattle).
- Done after the review (25 December, 05:00 in Seattle): the small widget's sky piece, which the probe's full check had found nearer
  than 3 pt to him (Decisions, below).
- Next: nothing here. The full Linux tests and `run-all.sh` are the lead's, on the joined tree.
- Open, and not this lane's: the running grown-up's hair reaches into the words' band at the end of a steep road ("What the pictures
  show", last line).
- **For the merge: SceneRendering is 3.41.0 here.** The branch held 3.38.0, the plan keeps 3.39.0 for lane C's highlight, and lane E's
  paragraph asks for the number after it. Whoever merges the three keeps the highest number and gives lane E's paragraph its own.

## Decisions

- **The flat Lock Screen widget keeps its road; only the angle is flatter.** "He does not move by a pixel" cannot hold in the one family
  whose angle the plan changes. The nearest to it: his place across the picture, the road's two ends across, his size and the road's low
  end stay as they are at every point of the day; his height on the flatter line changes (3.1 pt lower at the most, at the top of Recover's
  road). The road is therefore still shortened at the tier's true angle. Let it grow with the flatter one, and Recover's road would run
  into the sky's piece, which the rule moves toward the middle there.
- **Nothing is baked anew for the drawn widget.** A clip is drawn on level ground and knows neither the slope nor the landing. Its place
  comes from `FigurePlacement.scene` (`SceneDrawnLightView.box`) and its bend from `figureShear`; neither moved on the small and the medium
  widget. The landing shaped only the still picture behind it: the line, the hill under it, the edge the pool of shadow is cut to. No
  frame had ever been moved to follow it.
- **The sky's light stays where it was.** The night falls to, and the twilight glows at, a height between the road's two ends
  (`WatercolorBackdrop.horizon`). That is still the road's, not the line's middle: on the medium widget's steep hill the line climbs on far
  past his short road, and the dusk's last light would have stood 34 pt higher, as high as his head.
- **The sky's piece moves only where the rule needs it:** Recover's hill on the medium widget and the tour's example (91 and 94 pt toward
  the middle), and on the flat Lock Screen widget Recover's (54 pt) and by a hair Care's (0.4 pt). Never on Home or the small widget.
- **The small widget's sky piece is at (0.82, 0.375), 0.135 large** ((0.79, 0.37) and 0.165 before; the sun with its rays 41 pt wide
  instead of 50). Those numbers came with the words' band and never ran through the app probe, whose rule is 3 pt from every body in
  every picture. It failed eight times: four stills, each with the sun alone and with the cloud, all of a run just before he passes the
  middle. On Care the grown-up came to 2.2 pt. On Recover the older man came to 1.3 pt at u = 0.55, and at 0.6 both of them touched the
  sun. The drawn frames were no better: the child's stretch reached into it, the grown-up's run came to 1.7 pt.
  - A hundredth to the right and one up is not enough: for 3 pt on every size it takes two to the right, four up and a smaller piece
    ((0.81, 0.33) and 0.16).
  - Up is also the wrong way. The plan's second line (section 3.13: the energy word, 28 to 43 of 170 pt, right over the piece) would
    then stand in the sun's rays. So the piece goes down by a hair and is made smaller: the largest that keeps him and the words clear
    on every size and still leaves 6 pt to the picture's edge.
  - Now, on 170 pt: the nearest still 4.35 pt, the nearest drawn frame 9.1 pt; on the smallest widget (141 pt) 3.6 and 7.5.
  - Three tests hold it. `SceneSkyClearanceTests` is the quick one and runs with the fast suite: the widest outline of every body stays
    off the piece, and the strip for the second line is free. `test_drawn_clear_of_sky.py` measures the ink of every frame the drawn
    widget plays. The probe's still check now also stands him on both sides of the place where the piece changes sides, which no
    twentieth of the road falls on.
  - The medium widget (10.8 pt), the tour's example (10.3 pt) and the flat Lock Screen widget (10.4 pt) were clear and stay as they are.
- **"The ground's low end" is two things now.** The road's low end (`max(groundStart.y, groundEnd.y)`) is what the grabber, the foot's room
  and the figure hang on, and it did not move. The line's lowest point (`groundLowY`) is at the picture's edge, on Home up to 28 pt
  lower on a 402 x 874 pt screen and 31 pt on a 440 x 956 pt one. Comments and test names now say which.

## What the pictures show

Every family at the four slopes, by day, dusk and night, with sun, cloud and rain; the drawn figure of the Internal and Beta builds (child,
grown-up, older man, walking and seated) at the start, the middle and the end of the road, Home's frames stood by the app's own
`SceneFrameGround`, the widgets' sheared as the widget shears them.

- One line from edge to edge, no seam where the corners were; the hill's paint and the line both reach the edges.
- Feet, stick, hand and seat lie on the line. The lowest ink is within half a point of it on every slope, for all three. The one
  exception is the child's stride, both feet up to 1.5 pt over a widget's line and 4.6 pt over Home's: the drawing's own spring, the same
  on level ground.
- His head stays under the words: 3 pt at the least (the grown-up at the top of Recover's road on the medium widget).
- Home's line clears the foot card by 33 pt at the least and never meets the grabber. The sky's piece never touches line or words.
- The flat Lock Screen widget gains the most: the four slopes can now be told apart at a glance.
- As before this change, and not from it: the seated child's scarf leaves the small widget's left edge by 4 pt at the very start of the
  road (it is drawn that wide), and the flat Lock Screen widget cuts the cloud at its right edge.
- On the medium widget at 18 degrees, the sun that sinks and fades at dusk comes to about 1 pt from the line when half faded.
- Found while measuring, and not from this change: the grown-up's drawn run is taller than the headroom the words' band is checked with
  (`SceneLayoutMetrics.figureHeadroom` is 1.29 of the figure's height, the run rises to 1.354). At the end of a steep road the hair
  reaches into the band: by 2.4 pt on the small widget (Recover, from u = 0.93), by 4.5 pt on the medium one on Recover (from 0.86) and
  3.2 pt on Care (from 0.90). Only during a run. The words' lane has the numbers.

## Checks

| What | Result |
|---|---|
| Today's values, on the code before the change (Linux, `SceneRenderingTests`) | 143 tests in 19 suites passed |
| The same table after it, and the new ground's tests (Linux, the pure files compiled and run directly) | 142 tests in 18 suites passed (the landing's suite is gone) |
| SceneRendering with full bodies, its Mac-only tests and WidgetCore against the stub SDK | no error, no warning |
| The widget target against the stub SDK, four configurations | no error, no warning |
| The app probe's full check on the joined code, before the small widget's sky moved | 8 failures, all the running stills under 3 pt from it (Decisions) |
| With the new numbers: the pure files' tests (Linux, compiled and run directly) | 144 tests in 19 suites passed; with the old numbers both new ones fail |
| The drawn frames' ink against the sky's piece (`test_drawn_clear_of_sky.py`) | 3 tests passed: 3 pt or more on every slope and all 14 sizes |
| SceneRendering with full bodies, its tests, WidgetCore and the widget target in four configurations, again | no error, no warning |
| The words' inks over every sky (`check_scene_ink.py`) | all hold 4.5:1 (least 4.56) |
| The app probe's full check, again, with both sides of the crossing in it | all passed: the nearest still of any widget 4.4 pt from the sky, Home as before (21.5 pt inside its frame, 34.6 pt from the sky); the Python copy matches the Swift (44,052 values); 51 seam checks within the allowed |

## For the Mac round and the phone

- The drawn widget, small and medium, on a Recover and a Go day, at the start and the end of his road: the hand, the seat, the stick and both
  feet on the line; nothing where the landing was.
- The Lock Screen's rectangular widget on the four slopes.
- `SceneDrawnFigureTests` and the renderers' other Mac-only tests are type-checked here, not run.
