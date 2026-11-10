"""The picture's composition for Python tools (a module, not a script): where SceneRendering lays a scene out, copied from
the Swift so the review renders are the app's picture.

It mirrors, value for value:
- `SceneLayoutMetrics` (`METRICS`, `FIGURE_HEIGHT`, `FIGURE_HEADROOM`, the projection's lift, the focus track's lengths);
- `PlaceholderLayout` (`Layout`): the slope at its tier's angle inside the scene's rect, shortened at that angle where the drawn
  figure would not fit under the top margin; the ground point at u; the weather place, mirrored once the figure has passed
  the middle (`weather_place`);
- `WatercolorSky` (`sky_pieces`): which pieces a weather's sky is painted with and where each sheet is drawn;
- `FigureGroundShadow` (`shadow_cover`, `shadow_pool`, `shadow_lit`): the pool of ground pigment under the figure, from the
  pose's contact with the ground and the light.

Change both sides together. `tools/figure-rig/app-probe/run.sh check` compares this module with the Swift over every family,
slope tier and place (`check_scene_picture.py`), so a value changed on one side only fails there.

`PICTURE_1` keeps the app screen's composition as it was until 10 November 2026 (SceneRendering 3.11.0), for before-and-after
renders only. Standard library only.
"""
from __future__ import annotations

import math

# SceneLayoutMetrics.metrics(for:), by `SceneCanvas` raw value: x by the scene's width, y by its height, sizes by its shorter side.
METRICS = {
    "systemSmall": dict(slopeStartX=0.12, slopeEndX=0.80, baselineY=0.84, topMarginY=0.08, figureSize=0.30,
                        weatherCenterX=0.84, weatherCenterY=0.17, weatherSize=0.20, figureCenterX=0.5, figureCenterY=0.5),
    "systemMedium": dict(slopeStartX=0.08, slopeEndX=0.80, baselineY=0.84, topMarginY=0.06, figureSize=0.30,
                         weatherCenterX=0.91, weatherCenterY=0.2, weatherSize=0.22, figureCenterX=0.5, figureCenterY=0.5),
    "accessoryRectangular": dict(slopeStartX=0.07, slopeEndX=0.74, baselineY=0.9, topMarginY=0.04, figureSize=0.5,
                                 weatherCenterX=0.88, weatherCenterY=0.3, weatherSize=0.38, figureCenterX=0.5, figureCenterY=0.5),
    "accessoryCircular": dict(slopeStartX=0.5, slopeEndX=0.5, baselineY=0.5, topMarginY=0, figureSize=0.52,
                              weatherCenterX=0.74, weatherCenterY=0.24, weatherSize=0.26, figureCenterX=0.42, figureCenterY=0.6),
    "appScreen": dict(slopeStartX=0.215, slopeEndX=0.785, baselineY=0.82, topMarginY=0.12, figureSize=0.383,
                      weatherCenterX=0.82, weatherCenterY=0.12, weatherSize=0.2, figureCenterX=0.5, figureCenterY=0.5),
}
FIGURE_HEIGHT = 1.2            # SceneLayoutMetrics.figureHeight: the drawn figure's height over its box
FIGURE_HEADROOM = 1.08         # SceneLayoutMetrics.figureHeadroom: the hair's reach over the drawn height
PROJECTION_LIFT = 4.0          # SceneLayoutMetrics.projectionLift (pt)
TRACK_MIN_LENGTH = 0.9         # SceneLayoutMetrics.trackMinLengthFraction (x the figure box)
TRACK_OFFSET = 0.16            # SceneLayoutMetrics.trackOffsetFraction (x the figure box)

# The app screen until 10 November 2026: a figure 26 % of Home's frame tall on a ground line at 0.70, the top's room measured
# from the figure box, the weather place fixed. Only for before-and-after renders.
PICTURE_1 = dict(slopeStartX=0.1, slopeEndX=0.84, baselineY=0.7, topMarginY=0.12, figureSize=0.26,
                 weatherCenterX=0.82, weatherCenterY=0.12, weatherSize=0.2, figureCenterX=0.5, figureCenterY=0.5)

# SceneConstants.Scene.Slope (SceneEngine): the four tiers' screen angles, by `SlopeTier` raw value.
SLOPE_DEGREES = dict(flat=0.0, gentle=5.0, uphill=11.0, steep=18.0)

# SceneCanvas.referenceSize (pt).
REFERENCE_SIZE = dict(systemSmall=(170, 170), systemMedium=(364, 170), accessoryRectangular=(172, 76), accessoryCircular=(76, 76),
                      appScreen=(402, 874))

# Home's frame and the onboarding example's (`WashMasks.home`, `WashMasks.tourExample`), and where the scene is laid out in
# them (`WashMasks.sceneInsets`): points from the top, leading, bottom and trailing edges.
HOME_FRAME = (386, 428)
TOUR_FRAME = (386, 204)
SCENE_INSETS = (22, 16, 16, 16)


# WatercolorSky: the pieces' widths and places, as multiples of the layout's weather size, and each art's sheet (px).
SUN_WIDTH = 1.9
CLOUDY_CLOUD_WIDTH = 1.5
CLOUDY_CLOUD_OFFSET = (0.42, 0.18)
RAIN_CLOUD_WIDTH = 1.8
RAIN_WIDTH = 1.3
RAIN_OFFSET = (-0.05, 0.62)
LIGHT_REACH = 0.47             # how far the sun's or the moon's paint reaches from its sheet's middle, x the sheet's width
SHEET = dict(sun=(360, 360), moon=(360, 360), cloud=(420, 260), rain=(360, 220))
# SkyPiece.Art.paint: the part of each sheet that holds all its paint (x, y, width, height, as shares of the sheet).
PAINT = dict(sun=(0, 0, 1, 1), moon=(0, 0, 1, 1), cloud=(0.10, 0.10, 0.83, 0.84), rain=(0.10, 0.10, 0.74, 0.63))


class Layout:
    """`PlaceholderLayout(size:canvas:slope:insets:)`. `insets`: points (top, leading, bottom, trailing) inside `size`, as
    `SceneLayoutInsets` holds them in fractions. `picture` 1 draws the app screen as it was (see `PICTURE_1`)."""

    def __init__(self, size, canvas: str = "appScreen", slope_degrees: float = 5.0, insets=(0, 0, 0, 0), picture: int = 2):
        top, leading, bottom, trailing = insets
        whole = (max(size[0], 0), max(size[1], 0))
        x0, y0 = leading, top
        width, height = max(whole[0] - leading - trailing, 0), max(whole[1] - top - bottom, 0)
        m = PICTURE_1 if picture == 1 and canvas == "appScreen" else METRICS[canvas]
        short = min(width, height)
        radians = math.radians(slope_degrees)
        figure = short * m["figureSize"]
        drawn = figure * FIGURE_HEIGHT
        start_x = max(width * m["slopeStartX"], figure / 2)
        end_x = min(width * m["slopeEndX"], width - figure / 2)
        baseline = height * m["baselineY"]
        nominal = max(end_x - start_x, 0)
        room = figure if picture == 1 else drawn * FIGURE_HEADROOM
        rise = max(baseline - height * m["topMarginY"] - room, 0)
        tangent = math.tan(radians)
        span = min(nominal, rise / tangent) if tangent > 1e-9 else nominal

        self.size = whole
        self.canvas = canvas
        self.picture = picture
        self.rect = (x0, y0, width, height)
        self.slope_degrees = slope_degrees
        self.slope_radians = radians
        self.ground_start = (x0 + start_x, y0 + baseline)
        self.ground_end = (x0 + start_x + span, y0 + baseline - span * tangent)
        self.figure_size = figure
        self.figure_height = drawn
        self.scene_mid_x = x0 + width / 2
        self.weather_center = (x0 + width * m["weatherCenterX"], y0 + height * m["weatherCenterY"])
        self.weather_size = short * m["weatherSize"]
        self.figure_center = (x0 + width * m["figureCenterX"], y0 + height * m["figureCenterY"])

    @property
    def shows_ground(self) -> bool:
        return self.canvas != "accessoryCircular"

    def ground_point(self, u: float):
        """`groundPoint(at:)`: the point of the ground line at u, clamped to [0, 1]."""
        t = min(max(u, 0.0), 1.0) if math.isfinite(u) else 0.0
        (ax, ay), (bx, by) = self.ground_start, self.ground_end
        return (ax + (bx - ax) * t, ay + (by - ay) * t)

    def weather_place(self, u: float):
        """`weatherPlace(figureAt:)`: the centre of the sky's piece and its side (1 at the weather place, -1 mirrored)."""
        if self.picture == 1 or not self.shows_ground or not self.ground_point(u)[0] - self.scene_mid_x > 1e-6:
            return self.weather_center, 1
        return (2 * self.scene_mid_x - self.weather_center[0], self.weather_center[1]), -1

    @property
    def ground_polyline(self):
        """`groundPolyline`: the level run-in, the slope, the level top, edge to edge of the canvas."""
        return [(0, self.ground_start[1]), self.ground_start, self.ground_end, (self.size[0], self.ground_end[1])]

    @property
    def up_normal(self):
        """`upNormal`: the unit vector square to the slope, toward the sky."""
        return (-math.sin(self.slope_radians), -math.cos(self.slope_radians))

    @property
    def slope_direction(self):
        """`slopeDirection`: the unit vector up the slope."""
        return (math.cos(self.slope_radians), -math.sin(self.slope_radians))

    def projection_segment(self, u: float, projected: float):
        """`projectionSegment(from:to:)`: the dashes from u to the projection, lifted off the line."""
        nx, ny = self.up_normal
        a, b = self.ground_point(u), self.ground_point(projected)
        return ((a[0] + nx * PROJECTION_LIFT, a[1] + ny * PROJECTION_LIFT), (b[0] + nx * PROJECTION_LIFT, b[1] + ny * PROJECTION_LIFT))


def home_layout(slope: str | float = "gentle", picture: int = 2) -> Layout:
    """Home's picture: the app screen's composition inside Home's frame."""
    degrees = SLOPE_DEGREES[slope] if isinstance(slope, str) else slope
    return Layout(HOME_FRAME, "appScreen", degrees, SCENE_INSETS, picture)


def sky_piece(art: str, width: float, center):
    """`SkyPiece(_:width:center:)`: the art's name and the rect (x, y, width, height) its sheet is drawn in."""
    height = width * SHEET[art][1] / SHEET[art][0]
    return art, (center[0] - width / 2, center[1] - height / 2, width, height)


def sky_pieces(weather: str, layout: Layout, u: float):
    """`WatercolorSky.pieces(_:in:figureAt:)`: the pieces of `weather`'s sky (clear, cloudy, rain) while the figure stands at
    u, back to front; a clear or cloudy sky lists the sun and the moon at the same place."""
    size = layout.weather_size
    center, side = layout.weather_place(u)
    light = [sky_piece("sun", size * SUN_WIDTH, center), sky_piece("moon", size * SUN_WIDTH, center)]
    if weather == "clear":
        return light
    if weather == "cloudy":
        beside = (center[0] + side * CLOUDY_CLOUD_OFFSET[0] * size, center[1] + CLOUDY_CLOUD_OFFSET[1] * size)
        return light + [sky_piece("cloud", size * CLOUDY_CLOUD_WIDTH, beside)]
    under = (center[0] + RAIN_OFFSET[0] * size, center[1] + RAIN_OFFSET[1] * size)
    return [sky_piece("rain", size * RAIN_WIDTH, under), sky_piece("cloud", size * RAIN_CLOUD_WIDTH, center)]


# FigureGroundShadow.Rule: the pool under the figure, lengths as shares of the body's height.
SHADOW = dict(contactFull=-0.010, contactNone=0.100, lengthBase=0.26, lengthPerCover=0.85, depth=0.066, depthLifted=0.75,
              strengthLifted=0.45, centerCover=0.05, opacity=0.9, dayShift=0.10, glowStretch=0.8, glowSoftening=0.3,
              nightStrength=0.25, cloudyStrength=0.8, cloudyDirection=0.5, rainStrength=0.65, blankStrength=0.9)
# WatercolorArt.Shadow: the sprite's sheet (px) and the row of the ground line in it (tools/watercolor-art/build_scene_art.py).
SHADOW_SHEET = (384, 96)
SHADOW_LINE = 8


def shadow_contact(height: float, body_height: float) -> float:
    """`FigureGroundShadow.contact(height:bodyHeight:)`: 1 to 0 as a strip's lowest corner rises through the contact band."""
    if not body_height > 0 or not math.isfinite(height):
        return 0.0
    x = (height / body_height - SHADOW["contactFull"]) / (SHADOW["contactNone"] - SHADOW["contactFull"])
    t = min(max(x, 0.0), 1.0)
    return 1 - t * t * (3 - 2 * t)


def shadow_cover(pose, slope_degrees: float, body_height: float):
    """`FigureGroundShadow.cover(of:slopeDegrees:bodyHeight:)`: the ground a pose covers, as (weight, center, width). `pose`:
    parts back to front as tools/figure-rig/app-probe exports them ({"part", "strips": [[sx, sy, sw, sh, a, b, c, d, tx, ty]]},
    a hidden part with "attachment": "none")."""
    tangent = math.tan(math.radians(slope_degrees)) if math.isfinite(slope_degrees) else 0.0
    spans = []
    for part in pose:
        if part.get("attachment") == "none":
            continue
        for sx, sy, sw, sh, a, b, c, d, tx, ty in part["strips"]:
            xs, lowest = [], math.inf
            for x, y in ((sx, sy), (sx + sw, sy), (sx, sy + sh), (sx + sw, sy + sh)):
                px, py = a * x + c * y + tx, b * x + d * y + ty
                if not (math.isfinite(px) and math.isfinite(py)):
                    continue
                xs.append(px)
                lowest = min(lowest, -px * tangent - py)
            if not xs:
                continue
            touch = shadow_contact(lowest, body_height)
            if touch > 0 and max(xs) > min(xs):
                spans.append((min(xs), max(xs), touch))
    spans.sort(key=lambda span: (-span[2], span[0], span[1]))
    covered = []
    weight = moment = width = 0.0
    for start, end, touch in spans:
        free = [(start, end)]
        for t0, t1 in covered:
            rest = []
            for f0, f1 in free:
                if t1 <= f0 or t0 >= f1:
                    rest.append((f0, f1))
                else:
                    if t0 > f0:
                        rest.append((f0, t0))
                    if t1 < f1:
                        rest.append((t1, f1))
            free = rest
        for f0, f1 in free:
            weight += touch * (f1 - f0)
            moment += touch * (f1 - f0) * (f0 + f1) / 2
            width += f1 - f0
        covered.append((start, end))
    return weight, (moment / weight if weight > 0 else 0.0), width


def shadow_pool(cover, body_height: float) -> dict:
    """`FigureGroundShadow.pool(over:bodyHeight:)`: center, length, depth (figure units) and strength."""
    weight, center, width = cover
    height = max(body_height, 0.0)
    contact = min(max(weight / width, 0.0), 1.0) if width > 0 else 0.0
    share = weight / height if height > 0 else 0.0
    return dict(center=center * min(share / SHADOW["centerCover"], 1.0),
                length=height * (SHADOW["lengthBase"] + SHADOW["lengthPerCover"] * share),
                depth=height * SHADOW["depth"] * (SHADOW["depthLifted"] + (1 - SHADOW["depthLifted"]) * contact),
                strength=SHADOW["strengthLifted"] + (1 - SHADOW["strengthLifted"]) * contact)


def shadow_lit(pool: dict, side: float, glow: float, night: float, weather: str | None) -> dict:
    """`FigureGroundShadow.lit(by:)`: the pool as the light shows it. `weather`: clear, cloudy, rain or None (a blank sky)."""
    direction, weather_strength = {"clear": (1.0, 1.0), "cloudy": (SHADOW["cloudyDirection"], SHADOW["cloudyStrength"]),
                                   "rain": (0.0, SHADOW["rainStrength"]), None: (0.0, SHADOW["blankStrength"])}[weather]
    glow, night = min(max(glow, 0.0), 1.0), min(max(night, 0.0), 1.0)
    away = -side * direction * (1 - night)
    stretched = pool["length"] * (1 + SHADOW["glowStretch"] * glow * direction * (1 - night))
    return dict(center=pool["center"] + away * (SHADOW["dayShift"] * pool["length"] + (stretched - pool["length"]) / 2),
                length=stretched, depth=pool["depth"],
                strength=pool["strength"] * weather_strength * (1 - SHADOW["glowSoftening"] * glow)
                * (1 - (1 - SHADOW["nightStrength"]) * night))


def shadow_opacity(pool: dict) -> float:
    """`FigureGroundShadow.opacity`: the opacity the sprite is multiplied with."""
    return min(max(pool["strength"] * SHADOW["opacity"], 0.0), 1.0)
