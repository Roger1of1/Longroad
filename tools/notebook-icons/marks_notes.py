"""Hand-drawn note marks for the notebook layer (D-UI-14 item 3; plan 2026-10-26, step 5).

The detail pages ("how it's figured") mark their values the way a person marks a field notebook: an underline or a double
underline under a value, a brace over a range, square brackets around a run of nights, and a curved arrow from a margin
note to the point it talks about. The shapes follow the approved mock-ups (`docs/specs/ui-mocks/home-clarity/src/marks.py`,
frames E and F), redrawn as normalized marks on small grids so the app can size them, and drawn with the same pen model
as every other mark (`pen.stroke`: pressure-profiled, with a small deterministic wobble).

How the app uses them (`NotebookMark`, `MarkImage`):

- `underline`, `underline-double` and `brace` are stretched along their length (`MarkImage(_, stretches: true)`) to the
  width of what they mark; their height stays at the grid's, so the pen width does not change.
- `bracket` is the left square bracket; the right one is the same mark mirrored.
- `arrow-curved` starts at its top left, runs right and bends down to a head pointing down; it is drawn at its grid's
  aspect ratio (mirrored when the note sits on the other side).

The pen ring around a word is the existing `ring` (`PencilCircle`); the tick in the "Within range" line is `check`.
Seeds 701-719 are this file's and do not repeat elsewhere.
"""
import math

from pen import APP, Mark, catmull, line, stroke


def underline():
    """One pencil underline: a slight bow, heavier after pen-down, lifting at the end."""
    return [stroke(line((2.0, 4.4), (82.0, 3.6), 0.4, 20), w=1.7, wmin=0.4, seed=701, press=0.3, step=1.0, wobble=0.05)]


def underline_double():
    """Two pencil underlines, the second shorter and set in from the left (mock E's mark under the slope's value)."""
    return [
        stroke(line((2.0, 3.4), (80.0, 2.6), 0.4, 20), w=1.7, wmin=0.4, seed=702, press=0.3, step=1.0, wobble=0.05),
        stroke(line((6.0, 8.6), (70.0, 8.2), 0.3, 16), w=1.4, wmin=0.35, seed=703, press=0.3, step=1.0, wobble=0.05),
    ]


def brace():
    """A curly brace over a range, its tip pointing up to a label above (mock E's "Your usual" over the number line).
    The ends sit on the grid's bottom, the tip at its top centre."""
    x0, x1, y, h = 2.0, 118.0, 12.4, 11.0
    xm = (x0 + x1) / 2
    r = 7.0
    pts = [(x0, y + h * 0.05), (x0 + 1.2, y - h * 0.45), (x0 + r, y - h * 0.55), (xm - r, y - h * 0.55),
           (xm - 1.4, y - h * 0.72), (xm, y - h * 1.05), (xm + 1.4, y - h * 0.72), (xm + r, y - h * 0.55),
           (x1 - r, y - h * 0.55), (x1 - 1.2, y - h * 0.45), (x1, y + h * 0.05)]
    return [stroke(catmull(pts, 6), w=1.5, wmin=0.5, seed=704, press=0.5, step=0.6, wobble=0.04)]


def bracket():
    """A left square bracket: two short feet and a slightly bowed upright (mock E's brackets around the weeks)."""
    x, y0, y1, foot = 1.6, 1.4, 24.6, 4.2
    pts = (line((x + foot, y0), (x, y0 + 0.6), 0.0, 4) + line((x, y0 + 0.6), (x, y1 - 0.6), 0.15, 10)[1:]
           + line((x, y1 - 0.6), (x + foot, y1), 0.0, 4)[1:])
    return [stroke(pts, w=1.5, wmin=0.55, seed=705, press=0.35, step=0.5, smooth=1)]


def arrow_curved():
    """A curved arrow from a margin note down to a point (mock E's arrow from "Within your usual" to today's dot):
    the shaft through four points, then two head strokes ending at the tip."""
    shaft = catmull([(2.4, 3.0), (24.4, 3.0), (40.4, 19.0), (44.4, 53.0)], 10)
    w = 1.4
    paths = [stroke(shaft, w=w, wmin=0.45, seed=706, press=0.3, step=0.8)]
    (ax, ay), (bx, by) = shaft[-4], shaft[-1]
    a = math.atan2(by - ay, bx - ax)
    for k, da in enumerate((2.6, -2.6)):
        hx, hy = bx + 5.5 * math.cos(a + da), by + 5.5 * math.sin(a + da)
        paths.append(stroke(line((hx, hy), (bx, by), 0.0, 6), w=w * 0.95, wmin=0.45, seed=707 + k, step=0.3, smooth=0))
    return paths


MARK = 1.0, 'mark'
MARKS = [
    Mark('underline', underline, (84, 8), *MARK, APP, 'notes'),
    Mark('underline-double', underline_double, (84, 12), *MARK, APP, 'notes'),
    Mark('brace', brace, (120, 14), *MARK, APP, 'notes'),
    Mark('bracket', bracket, (8, 26), *MARK, APP, 'notes'),
    Mark('arrow-curved', arrow_curved, (48, 55), *MARK, APP, 'notes'),
]
