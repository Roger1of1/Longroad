# Clear first minute, lane E: the widget

Date: 25 December 2026 (UTC; 24 December in Seattle). Branch `claude/clear-widget`, cut from `claude/clear-first-minute` at `5f2d97c1`.
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), sections 3.8.1 to 3.8.4, the widget rows of 3.9, and 6.5.

## What this lane builds

1. SceneEngine 3.15.0: one pure rule for who walks by day (`SceneParameters.walkingByDay(focusActive:)`, shared with Home), the reason
   behind the figure's age travelling with the picture (`figureAgeCause`), and a figure that is never faded.
2. The widget's one line in the sky, and the sky's piece whole under it.
3. A tap on him that answers with a reason (`WidgetFacts`, `NextFactIntent`).
4. Clean stills, the figure walking by day, the child's plain walk loop.
5. The add-widget gallery's picture and words, and the tester's line and rows only in Internal.

Not in this lane: the second step (plan 3.8.5).

## State

- Done: nothing yet.
- Next: part 1, SceneEngine 3.15.0.
- Open: nothing yet.

## Decisions

(Anything chosen here that the plan does not say.)

## Checks

(Command and result.)

## For the Mac round and the phone

(What must be looked at there.)

### What each change does to the widget's view tree

(Every widget build states it, with the memory number.)
