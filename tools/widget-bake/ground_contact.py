"""The drawn figure on sloped ground (2 December 2026). Roger: "人在坐着和走路的时候跟地面的接触要自然一点" (when the figure sits
and walks, its contact with the ground must look natural), on the four slopes of D-UI-24: Go a downhill at -6 degrees, Steady
flat, Care an uphill at 11, Recover a very steep slope at 18 (SceneEngine's `SlopeTier.degrees`). The frames are drawn on level
ground, and each was placed with its origin pixel (the ground point under the standing hip) on the slope line, so on a slope
one foot sank and the other floated, and a seat's bottom and feet did not follow the hill.

One set of rules, measured on each clip's own frames, gives every clip what it needs (docs/handoffs/drawn-home.md and
docs/handoffs/widget-animation.md, "The ground under the figure"):

- The app (`app_ground`; tools/drawn-home/pack.py writes it as each clip's "ground" in App/DrawnHome/drawn-home.json): the
  arguments of the Metal function `standOnSlope` (App/Home/Scene/StandOnSlope.metal), which SceneRendering applies to the drawn
  figure as a SwiftUI distortion. The low body is sheared to the slope by a weight w, 0 at the knee and 1 at the soles; the head
  and the torso stay as drawn. A seat's legs are sheared whole by a box from its seat to its knees. The child's and the
  grown-up's walks and runs lean into the climb.
- The widget (`landing`; tools/widget-bake/drawn_bake.py writes it as each clip's and cycle's "landing" in
  Widget/DrawnFigure/drawn-loops.json): the figure is left as drawn, and the light picture's ground line levels out under it: a
  flat landing as wide as the clip's contacts with the ground plus a margin, eased back into the slope ("cut and fill").

The rules come from the study of 2 December 2026, which tried rotations, per-frame placement, whole-figure shears and these on
all twelve drawn clips of the day at -6, 0, 11 and 18 degrees and measured every contact of every frame. With them every contact
that touches the ground in the drawing stays on it: median error 0.0, worst 0.0 / 0.1 / 0.2 tile px at -6 / 11 / 18 degrees,
where placing the origin alone left the typical clip 1.6 / 3.9 / 6.8 px off and the worst 6.1 / 19.2 / 32.1 px.

| body | w = 0 at | w = 1 at | shape | anchor (w's zero line) | lean |
|---|---|---|---|---|---|
| standing, walking or running, no prop | the knee, 0.30 x its height | 31.25 units | smoothstep | the origin | walks and runs of the child and the grown-up: 0.3 degrees a degree of slope |
| the older man with his cane (standing, walking) | the cane hand, 0.45 x his height, linear (a straight stick stays straight) | 31.25 units | linear | the origin | none (his stoop carries the effort) |
| seated | 0.25 x the seated height, and the legs box | 31.25 units | smoothstep | the seat's contact, 55 units behind the origin | none |
| crouching (hands on knees) | 0.45 x its height | 31.25 units | smoothstep | the origin | none |

- The height is measured: the median over the clip's frames of how high the top of its ink stands over the ground line through
  its origin (alpha 128 and up). So a stretch or a yawn's raised arm in a few frames does not move it.
- w = 1 from 31.25 units (15 px of the frames, 5 tile px) down, so a far foot drawn 3 to 4 tile px higher for depth is sheared
  whole with the near one.
- A seat's legs box: from the seat's contact (w 0) to the knee (w 1) along x, from the knee tops (w 1 there and below) up to
  0.22 x the seated height above them (about the chin; w 0), a smoothstep each way, the larger of it and the ground's ramp. The
  knee is measured: the highest top of ink ahead of the seat among the columns whose ink stays below 0.6 x the seated height
  (so a raised arm, as in the child's seated yawn, is not taken for it), the median over the frames.
- Every drawn seat is placed so its seat meets the ground 55 units behind its origin (tools/widget-bake/drawn-ages/NOTES.md, "The
  seats": the seats were lined up on the child's, and the grown-up's sits within a few units of it), so the anchor is there.
- The padding (how far ink moves out of the frame's box) and the largest sample offset are measured by mapping every painted pixel
  of every frame at each slope of `SLOPES`, so nothing is cut at the box's edge.
- The landing: the columns whose lowest ink comes within 31.25 units of the ground in any frame, plus 12.5 units each side; the
  slope eases back in over 208.33 units (100 px of the frames, 10.9 pt in the small widget) each side.

Shapes of the clips' names: `<age>.<action>` (the app's and the packs'), the age one of child, middle, old; the action's words
(camel case) name the body: seat or seated a seat, knees a crouch, run a run, walk a walk, stand, yawn, tell or stretch a stand
(in that order of precedence). A name whose words name no body is refused, so a new kind of clip gets a rule before it plays.

The Metal function's twin (`stand_on_slope`) and the map it inverts (`forward`) are here too, line for line, for the checks
(tools/drawn-home/tests/test_ground_contact.py). numpy and Pillow only.
"""
from __future__ import annotations

import math
import re

import numpy as np

# The slopes the padding must cover (degrees, + rising to the right): SceneEngine's `SlopeTier.degrees` other than 0 (Go -6,
# Care 11, Recover 18). SceneRendering's `SceneSlopeContactTests` holds every tier inside the range the table records.
SLOPES = (-6.0, 11.0, 18.0)
# w = 1 at this height (units above the drawn ground) and below.
SOLE_BAND = 31.25
KNEE = 0.30
CANE_HAND = 0.45
SEAT_GROUND = 0.25
CROUCH = 0.45
# Where every drawn seat meets the ground (units from the origin, + ahead).
SEAT_CONTACT = -55.0
# A seat's knees: ink below this share of the seated height; the legs box reaches this share above the knee tops.
LEGS_CAP = 0.6
LEGS_DEPTH = 0.22
# Degrees of lean into the climb per degree of slope (FigureRig's walk, `WalkParameters.leanSlope`).
LEAN = 0.3
LEANING_AGES = ("child", "middle")
# The widget's landing (units).
LANDING_MARGIN = 12.5
LANDING_BLEND = 100.0 / 0.48
# Ink for the contacts and the heights; any paint for the padding.
INK_ALPHA = 128
# Newton's steps in the Metal function (a fixed-point loop left 16-20 px on the child's seat at 18 degrees).
NEWTON_STEPS = 5
# A slope's end that is not there (the drawing's x, either way).
NO_END = 1.0e6

KIND_WORDS = (
    ("seat", ("seat", "seated")),
    ("crouch", ("knees",)),
    ("run", ("run",)),
    ("walk", ("walk",)),
    ("stand", ("stand", "yawn", "tell", "stretch")),
)


def words(action: str) -> list[str]:
    """An action's words: `walkStopStretch` -> walk, stop, stretch."""
    return [w.lower() for w in re.findall(r"[a-z]+|[A-Z][a-z]*", action)]


def kind_of(action: str) -> str:
    """The body an action draws: seat, crouch, run, walk or stand; ValueError for a name whose words name none."""
    found = set(words(action))
    for kind, names in KIND_WORDS:
        if found.intersection(names):
            return kind
    raise ValueError(f"no ground rule for the action {action!r}: its words name no body "
                     f"(tools/widget-bake/ground_contact.py, KIND_WORDS)")


def rule_for(age: str, action: str) -> dict:
    """The rule of the table above for an age's action: its body ("rule"), where w is 0 (a share of the height), the ramp's
    shape and the lean a degree of slope."""
    kind = kind_of(action)
    if kind == "seat":
        return {"rule": "seat", "top": SEAT_GROUND, "linear": False, "lean": 0.0}
    if kind == "crouch":
        return {"rule": "crouch", "top": CROUCH, "linear": False, "lean": 0.0}
    if age == "old":
        return {"rule": "cane", "top": CANE_HAND, "linear": True, "lean": 0.0}
    lean = LEAN if kind in ("walk", "run") and age in LEANING_AGES else 0.0
    return {"rule": kind, "top": KNEE, "linear": False, "lean": lean}


# MARK: - Measuring the frames

def alpha_of(frame) -> np.ndarray:
    """A frame's alpha as a 2-D uint8 array (a PIL image in RGBA or LA, or an array of alpha already)."""
    if isinstance(frame, np.ndarray):
        return frame if frame.ndim == 2 else frame[..., -1]
    return np.asarray(frame.getchannel("A"))


def head_height(alphas: list[np.ndarray], origin_y: float) -> float:
    """The body's height (px over the ground line through the origin): the median over the frames of the top of the ink."""
    tops = []
    for a in alphas:
        rows = np.nonzero((a >= INK_ALPHA).any(axis=1))[0]
        if rows.size:
            tops.append(origin_y - rows[0])
    if not tops:
        raise ValueError("no ink in any frame")
    return float(np.median(tops))


def knee_top(alphas: list[np.ndarray], origin: tuple[float, float], height: float, anchor_x: float) -> tuple[float, float]:
    """A seat's knee top (px: x from the origin, height over the ground): in each frame, among the columns ahead of the anchor
    (`anchor_x`, px from the origin) whose topmost ink stands below `LEGS_CAP` of the height, the highest; the median over the
    frames."""
    ox, oy = origin
    xs, hs = [], []
    for a in alphas:
        ink = a >= INK_ALPHA
        cols = np.nonzero(ink.any(axis=0))[0]
        tops = oy - np.argmax(ink[:, cols], axis=0)
        ahead = (cols + 0.5 - ox > anchor_x) & (tops < LEGS_CAP * height)
        if not ahead.any():
            continue
        i = int(np.argmax(np.where(ahead, tops, -np.inf)))
        xs.append(cols[i] + 0.5 - ox)
        hs.append(float(tops[i]))
    if not xs:
        raise ValueError("no knee: no ink ahead of the seat below the cap")
    return float(np.median(xs)), float(np.median(hs))


def contact_extent(alphas: list[np.ndarray], origin: tuple[float, float], band_px: float) -> tuple[float, float]:
    """How far behind and ahead of the origin (px) the ink touches the ground in any frame: the columns whose lowest ink's lower
    edge comes within `band_px` of the ground line."""
    ox, oy = origin
    lo, hi = math.inf, -math.inf
    for a in alphas:
        ink = a >= INK_ALPHA
        cols = np.nonzero(ink.any(axis=0))[0]
        if cols.size == 0:
            continue
        bottom = ink.shape[0] - np.argmax(ink[::-1, cols], axis=0)      # the lower edge of each column's lowest ink
        touching = cols[oy - bottom <= band_px]
        if touching.size:
            lo = min(lo, float(touching.min()))
            hi = max(hi, float(touching.max()) + 1.0)
    if lo == math.inf:
        raise ValueError(f"no frame's ink comes within {band_px:g} px of the ground line")
    return ox - lo, hi - ox


def landing(frames, origin: tuple[float, float], px_per_unit: float) -> dict:
    """The widget's landing for a clip (units): flat `behind` and `ahead` of the origin, eased back into the slope over
    `blend` each side."""
    alphas = [alpha_of(f) for f in frames]
    behind, ahead = contact_extent(alphas, origin, SOLE_BAND * px_per_unit)
    return {"behind": round(behind / px_per_unit + LANDING_MARGIN, 1), "ahead": round(ahead / px_per_unit + LANDING_MARGIN, 1),
            "blend": round(LANDING_BLEND, 2)}


def merged_landing(landings: list[dict]) -> dict:
    """The landing that covers several (a cycle's sources, laid on one origin)."""
    return {"behind": max(l["behind"] for l in landings), "ahead": max(l["ahead"] for l in landings),
            "blend": max(l["blend"] for l in landings)}


# MARK: - The app's parameters

def app_ground(age: str, action: str, frames, origin: tuple[float, float], px_per_unit: float) -> dict:
    """The clip's "ground" (units, figure space: x ahead, heights over the drawn ground): the rule, the measured height, the
    anchor, w's ramp, a seat's legs box, the lean, and the padding and largest sample offset the slopes of `SLOPES` need."""
    rule = rule_for(age, action)
    alphas = [alpha_of(f) for f in frames]
    u = px_per_unit
    height_px = head_height(alphas, origin[1])
    anchor = SEAT_CONTACT if rule["rule"] == "seat" else 0.0
    ground = {
        "rule": rule["rule"],
        "height": round(height_px / u, 1),
        "anchorX": anchor,
        "ramp": [round(rule["top"] * height_px / u, 1), SOLE_BAND],
        "rampLinear": rule["linear"],
        "legs": None,
        "leanPerDegree": rule["lean"],
    }
    if rule["rule"] == "seat":
        kx, kh = knee_top(alphas, origin, height_px, anchor * u)
        ground["legs"] = [0.0, round(kx / u - anchor, 1), round((kh + LEGS_DEPTH * height_px) / u, 1), round(kh / u, 1)]
    ground.update(reach(ground, alphas, origin, u))
    return ground


def shader_arguments(ground: dict, degrees: float, units: float, origin: tuple[float, float],
                     ends: tuple[float, float] | None = None) -> dict:
    """The Metal function's arguments for a clip standing at `degrees`, in a view of `units` view units (px, points) a figure
    unit whose origin pixel is at `origin` (view units, y down), as SceneRendering's `SceneSlopeContact.arguments` computes
    them: the anchor; slope (tan of the shear, the lean in radians, and where the slope ends behind and ahead of the anchor in
    the drawing's x); ramp (w's zero and one heights, linear); legs (x from the anchor, heights); and how far the view moves
    down (a seat's contact onto the line). `ends`: the slope's ends (view x), when it has them (the ground line's corners)."""
    theta = math.radians(degrees)
    lean = math.radians(ground["leanPerDegree"] * degrees)
    tan_slope = math.tan(math.radians((1 + ground["leanPerDegree"]) * degrees))
    anchor_x = origin[0] + ground["anchorX"] * units
    reach_x = 1.0 / (math.cos(lean) + tan_slope * math.sin(lean))
    behind, ahead = -NO_END, NO_END
    move_x = ground["anchorX"] * units
    if ends is not None:
        behind, ahead = (ends[0] - anchor_x) * reach_x, (ends[1] - anchor_x) * reach_x
        move_x = min(max(move_x, ends[0] - origin[0]), ends[1] - origin[0])
    legs = ground.get("legs")
    return {
        "anchor": (anchor_x, origin[1]),
        "slope": (tan_slope, lean, behind, ahead),
        "ramp": (ground["ramp"][0] * units, ground["ramp"][1] * units, 1.0 if ground["rampLinear"] else 0.0, 0.0),
        "legs": tuple(v * units for v in legs) if legs else (0.0, 0.0, 0.0, 0.0),
        "move": -math.tan(theta) * move_x,
    }


def reach(ground: dict, alphas: list[np.ndarray], origin: tuple[float, float], px_per_unit: float) -> dict:
    """How far the map at each slope of `SLOPES` moves the paint out of the frames' box (the union of every frame's paint:
    the box a packed clip is cropped to) and the largest move of a painted pixel, in units, rounded up with a unit to spare:
    the view's padding and the distortion's largest sample offset."""
    paint = np.zeros_like(alphas[0], dtype=bool)
    for a in alphas:
        paint |= a > 0
    ys, xs = np.nonzero(paint)
    if xs.size == 0:
        raise ValueError("no paint in any frame")
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    px, py = xs + 0.5, ys + 0.5
    out = {"top": 0.0, "bottom": 0.0, "behind": 0.0, "ahead": 0.0}
    offset = 0.0
    for degrees in SLOPES:
        args = shader_arguments(ground, degrees, px_per_unit, origin)
        fx, fy = forward(px, py, args)
        out["top"] = max(out["top"], y0 - float(fy.min()))
        out["bottom"] = max(out["bottom"], float(fy.max()) - y1)
        out["behind"] = max(out["behind"], x0 - float(fx.min()))
        out["ahead"] = max(out["ahead"], float(fx.max()) - x1)
        offset = max(offset, float(np.hypot(fx - px, fy - py).max()))
    def units(px_value: float) -> float:
        return float(math.ceil(max(px_value, 0.0) / px_per_unit) + 1)
    return {"padding": {key: units(value) for key, value in out.items()}, "maxSampleOffset": units(offset),
            "slopes": [min(SLOPES), max(SLOPES)]}


# MARK: - The map and the Metal function's twin

def ease(u, linear: bool):
    """The ramp's shape on u (0 above the ramp, 1 at its foot) and its derivative; linear when `linear`."""
    u = np.asarray(u, dtype=float)
    inside = (u > 0) & (u < 1)
    uc = np.clip(u, 0.0, 1.0)
    if linear:
        return uc, np.where(inside, 1.0, 0.0)
    return uc * uc * (3 - 2 * uc), np.where(inside, 6 * uc * (1 - uc), 0.0)


def weight(x, h, ramp, legs):
    """w and dw/dh at x (from the anchor) and h (height over the drawn ground, up): the ramp (h0, h1, linear, 0), w 0 at h0 and
    1 at h1 and below; a seat's legs (x0, x1, h0, h1), w 1 ahead of x1 and below h1 (x1 <= x0: none); the larger of the two."""
    h0, h1, linear, _ = ramp
    w, du = ease((h0 - np.asarray(h, dtype=float)) / (h0 - h1), linear > 0.5)
    dwdh = -du / (h0 - h1)
    lx0, lx1, lh0, lh1 = legs
    if lx1 > lx0:
        wx, _ = ease((np.asarray(x, dtype=float) - lx0) / (lx1 - lx0), False)
        wy, duy = ease((lh0 - np.asarray(h, dtype=float)) / (lh0 - lh1), False)
        take = wx * wy > w
        w = np.where(take, wx * wy, w)
        dwdh = np.where(take, -wx * duy / (lh0 - lh1), dwdh)
    return w, dwdh


def lift(x, slope):
    """How far the shear lifts a point of full weight at x (from the anchor, the drawing's x): tan of the shear on the slope,
    and beyond its ends the lean's tangent, which keeps the soles on the level ground past them while the body leans."""
    tan_slope, lean, behind, ahead = slope
    x = np.asarray(x, dtype=float)
    xc = np.clip(x, behind, ahead)
    return tan_slope * xc + math.tan(lean) * (x - xc)


def forward(x, y, args: dict):
    """The map the Metal function inverts: a point of the drawing (view units, y down) to where it is drawn: the low body
    sheared up by `lift` times w, then the whole turned by the lean into the climb about the anchor (the view's move is not in
    it)."""
    ax, ay = args["anchor"]
    lean = args["slope"][1]
    x = np.asarray(x, dtype=float)
    y = np.asarray(y, dtype=float)
    dx = x - ax
    w, _ = weight(dx, ay - y, args["ramp"], args["legs"])
    y = y - lift(dx, args["slope"]) * w
    dy = y - ay
    c, s = math.cos(lean), math.sin(lean)
    return ax + dx * c - dy * s, ay + dx * s + dy * c


def stand_on_slope(px, py, args: dict):
    """The Metal function `standOnSlope`, line for line: a pixel of the view (view units, y down) to the point of the drawing to
    show. Undo the lean (a turn about the anchor), then the low body's shear, by Newton's method on y."""
    ax, ay = args["anchor"]
    tan_slope, lean, behind, ahead = args["slope"]
    c, s = math.cos(lean), math.sin(lean)
    dx, dy = np.asarray(px, dtype=float) - ax, np.asarray(py, dtype=float) - ay
    qx = ax + dx * c + dy * s
    qy = ay - dx * s + dy * c
    x = qx - ax
    xc = np.clip(x, behind, ahead)
    k = tan_slope * xc + (s / c) * (x - xc)
    w, _ = weight(x, ay - qy, args["ramp"], args["legs"])
    y = qy + k * w
    for _ in range(NEWTON_STEPS):
        w, dwdh = weight(x, ay - y, args["ramp"], args["legs"])
        f = y - k * w - qy
        df = 1.0 + k * dwdh
        df = np.where(np.abs(df) < 0.2, np.where(df < 0, -0.2, 0.2), df)
        y = y - f / df
    return qx, y
