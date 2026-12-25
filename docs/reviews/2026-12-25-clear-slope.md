# Clear first minute, lane H: one straight hill

Date: 25 December 2026 (UTC; 24 December in Seattle). Branch `claude/clear-slope`, cut from `claude/clear-first-minute` at `42d8f9a7`.
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), section 3.11 (D-UI-26).

## What this lane builds

1. The ground of every picture is one straight line from the canvas's left edge to its right edge, at the slope's own angle, through the
   road he walks. No level run-in, no level top, no corner.
2. The sky's piece keeps clear of that line by a rule.
3. The flat Lock Screen widget (`accessoryRectangular`) draws the four slopes at 0.55 of their angle.
4. The landing under the drawn widget's figure goes, with its tests: it straightened the line where the road turned, and the road no
   longer turns.
5. The same picture in the copies that draw it off the phone: `scene_picture.py` and its check, the renderers, the app probe.

He does not move: the road, his size, his feet, his lean and the clips of the drawn widget are what they were.

## State

- Done: today's values are written down (`Tests/SceneRenderingTests/SceneStraightHillTests.swift`: the road's two ends, his ground point,
  frame and lean for twelve pictures and the four slopes), to be committed once they have passed on the code before the change.
- Next: the line, the sky's rule, the flat Lock Screen widget; then the landing; the copies; the tests; the pictures.
- Open: nothing yet.

## Decisions

- **The flat Lock Screen widget keeps its road; only the angle is flatter.** "He does not move by a pixel" cannot hold in the one family
  whose angle the plan changes. The nearest to it: his place across the picture, the road's two ends across, his size and the road's low
  end stay as they are at every point of the day; his height on the flatter line changes (3.1 pt lower at the most, at the top of Recover's
  road). The road is therefore still shortened at the tier's true angle. Let it grow with the flatter one, and Recover's road would run
  into the sky's piece, which the rule moves toward the middle there.

## Checks

(Command, result.)

## For the Mac round and the phone

(What must be looked at there.)
