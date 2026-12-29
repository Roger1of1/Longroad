"""The picture's composition for Python tools (a module, not a script): where SceneRendering lays a scene out, copied from
the Swift so the review renders are the app's picture.

It mirrors, value for value:
- `SceneLayoutMetrics` (`METRICS`, `LIVING`, `FULL_SCREEN`, `CLOSE_UP`, `FIGURE_HEIGHT`, `FIGURE_HEADROOM`, the projection's lift, the
  focus track's lengths);
- `PlaceholderLayout` (`Layout`): the road at its tier's angle inside the scene's rect (flatter in the flat Lock Screen family),
  shortened at that angle where the drawn figure would not fit under the top margin; the ground line, one straight line through
  the road from the canvas's left edge to its right edge (`ground_y`, 25 December 2026, D-UI-26); the ground point at u; the
  weather place, clear of the line and mirrored once the figure has passed the middle (`weather_place`); and, for the scene Home
  (product v3, 13 November 2026), the picture over the whole screen (`composition="fullScreen"`, `SceneLayoutMetrics.FullScreen`),
  the close-ups at the top of the pages behind it (`composition="closeRoad"` and its neighbours, `SceneLayoutMetrics.closeUp`), and
  the Home Screen widget in which he lives (`composition="living"`, 26 December 2026);
- `WatercolorSky` (`sky_pieces`): which pieces a weather's sky is painted with and where each sheet is drawn;
- `FigureGroundShadow` (`shadow_cover`, `shadow_pool`, `shadow_lit`): the pool of ground pigment under the figure, from the
  pose's contact with the ground and the light.

Change both sides together. `tools/figure-rig/app-probe/run.sh check` compares this module with the Swift over every family,
slope tier and place (`check_scene_picture.py`), so a value changed on one side only fails there.

`PICTURE_1` keeps the app screen's composition as it was until 10 November 2026 (SceneRendering 3.11.0), its ground line level beside
the road, for before-and-after renders only. Standard library only.
"""
from __future__ import annotations

import math

# SceneLayoutMetrics.metrics(for:), by `SceneCanvas` raw value: x by the scene's width, y by its height, sizes by its shorter side.
METRICS = {
    "systemSmall": dict(slopeStartX=0.12, slopeEndX=0.72, baselineY=0.84, topMarginY=0.08, figureSize=0.30,
                        weatherCenterX=0.82, weatherCenterY=0.375, weatherSize=0.135, figureCenterX=0.5, figureCenterY=0.5),
    "systemMedium": dict(slopeStartX=0.08, slopeEndX=0.80, baselineY=0.84, topMarginY=0.19, figureSize=0.30,
                         weatherCenterX=0.80, weatherCenterY=0.33, weatherSize=0.165, figureCenterX=0.5, figureCenterY=0.5),
    "accessoryRectangular": dict(slopeStartX=0.07, slopeEndX=0.74, baselineY=0.9, topMarginY=0.04, figureSize=0.5,
                                 weatherCenterX=0.88, weatherCenterY=0.3, weatherSize=0.38, figureCenterX=0.5, figureCenterY=0.5,
                                 slopeScale=0.55),        # the angle drawn, x the tier's own (1 in every other family)
    "accessoryCircular": dict(slopeStartX=0.5, slopeEndX=0.5, baselineY=0.5, topMarginY=0, figureSize=0.52,
                              weatherCenterX=0.74, weatherCenterY=0.24, weatherSize=0.26, figureCenterX=0.42, figureCenterY=0.6),
    "appScreen": dict(slopeStartX=0.267, slopeEndX=0.733, baselineY=0.82, topMarginY=0.12, figureSize=0.345,
                      weatherCenterX=0.84, weatherCenterY=0.12, weatherSize=0.185, figureCenterX=0.5, figureCenterY=0.5),
}
# SceneLayoutMetrics.living(_:): the small and the medium widget in which he lives (`composition="living"`, 26 December 2026).
LIVING = {
    "systemSmall": dict(slopeStartX=0.247, slopeEndX=0.405, baselineY=0.86, topMarginY=0.10, figureSize=0.401,
                        weatherCenterX=0.765, weatherCenterY=0.23, weatherSize=0.165, figureCenterX=0.5, figureCenterY=0.5),
    "systemMedium": dict(slopeStartX=0.115, slopeEndX=0.78, baselineY=0.86, topMarginY=0.10, figureSize=0.401,
                         weatherCenterX=0.82, weatherCenterY=0.26, weatherSize=0.19, figureCenterX=0.5, figureCenterY=0.5),
}
# `LivingSky`: the room each piece of the sky keeps from the grass along the path (the light, the fair cloud, the rain cloud, the rain): how
# far its paint reaches toward the picture's middle, toward its edge and under the piece's place, how round its lower corners are (all in
# weather sizes), and its air over the grass (pt); and how high the grass stands over the line (x the child's height).
LIVING_ROOMS = ((0.893, 0.893, 0.893, 0.893, 3), (0.86, 1.28, 0.73, 0.33, 3), (0.91, 1.33, 0.33, 0, 3), (0.70, 0.77, 0.82, 0, 0))
LIVING_GRASS = 0.176
LIVING_ARM = 1.56              # `livingArm`: how far over his ground point a raised arm reaches (x the child's height)
LIVING_BEHIND = 0.49           # `livingBehind`: how far behind it the seated child's hand does
# SceneFigureBend.share: how far up him the slope has gone out of him, of his standing height; SceneFigureRoom: how high the smallest and the
# tallest of the three stand (x the child's height).
UPRIGHT, SMALLEST, TALLEST = 0.8, 1.07, 1.25
# SceneLayoutMetrics.FullScreen: the scene Home's picture over the whole screen (fractions of the screen's width and height). Since
# SceneRendering 3.27.0 (21 November 2026) the road's low end keeps `groundRoom` pt over the foot's top, which follows from the screen's
# bottom safe-area inset and fixed metrics (`foot_top`). On 26 December 2026 (D-UI-30) the child grew from 196 to 220 pt on an 874-pt
# screen, the road's low end went from 0.75 to 0.765 and the sky's piece from 0.364 to 0.32.
FULL_SCREEN = dict(groundY=0.765, roadStartX=86.0 / 402, roadEndX=316.0 / 402, childHeight=220.0 / 874, childHeightOfWidth=220.0 / 402,
                   weatherX=0.79, weatherY=0.32, sunWidthOfWidth=92.0 / 402, topClearY=0.29, skyTopY=0.25, sideMargin=16.0,
                   bottomFree=150.0, groundRoom=99.0, footReach=78.0, footInsetOverlap=6.0,
                   reachAhead=0.62, reachBehind=0.47, headroom=1.49, sideChangeX=0.48)

# SceneLayoutMetrics.CloseUp (D-UI-28, 25 December 2026): the top of a page, 196 pt high across a sheet 402 pt wide (x scales with the
# width, the heights stay): the child's height, where he stands and how low the ground is there, by composition; the road's by slope, in
# degrees. The sky's piece, its middle's height and its size, stands in the sky's own close-up only.
CLOSE_UP_HEIGHT, CLOSE_UP_WIDTH = 196.0, 402.0
CLOSE_UP = dict(closeRoad={-6.0: (104, 112, 138), 0.0: (104, 112, 152), 11.0: (104, 112, 168), 18.0: (104, 92, 176)},
                closeChild=(196, 196, 226), closeMiddle=(196, 196, 262), closeOld=(196, 196, 252), closeSeated=(170, 186, 186),
                closeSky=(112, 201, 268))
CLOSE_UP_PIECE = dict(closeSky=(84.0, 38.0))


def foot_top(height: float, bottom_inset: float) -> float:
    """`SceneLayoutMetrics.FullScreen.footTop(height:bottomInset:)`: the actions strip's nominal top (pt from the screen's top)."""
    f = FULL_SCREEN
    return height - max(bottom_inset - f["footInsetOverlap"], 0) - f["footReach"]
FIGURE_HEIGHT = 1.2            # SceneLayoutMetrics.figureHeight: the drawn figure's height over its box
FIGURE_HEADROOM = 1.29         # SceneLayoutMetrics.figureHeadroom: the hair's reach over the drawn height
PROJECTION_LIFT = 4.0          # SceneLayoutMetrics.projectionLift (pt)
TRACK_MIN_LENGTH = 0.9         # SceneLayoutMetrics.trackMinLengthFraction (x the figure box)
TRACK_OFFSET = 0.16            # SceneLayoutMetrics.trackOffsetFraction (x the figure box)
WEATHER_GROUND_CLEARANCE = 0.95  # SceneLayoutMetrics.weatherGroundClearance (x the weather size): the sky's piece over the ground line
WEATHER_GROUND_GAP = 4.0       # SceneLayoutMetrics.weatherGroundGap (pt)
HILL_TOP_ROOM = 24.0           # PlaceholderLayout.hillTop: the full-screen hill's wash begins this far over the line's high end (pt)

# The app screen until 10 November 2026: a figure 26 % of Home's frame tall on a ground line at 0.70, the top's room measured
# from the figure box, the weather place fixed. Only for before-and-after renders.
PICTURE_1 = dict(slopeStartX=0.1, slopeEndX=0.84, baselineY=0.7, topMarginY=0.12, figureSize=0.26,
                 weatherCenterX=0.82, weatherCenterY=0.12, weatherSize=0.2, figureCenterX=0.5, figureCenterY=0.5)

# The first picture 2 (10 November 2026, picture 3 here): the child 38 % of the frame, the road the middle 57 %, headroom 1.08, each body
# fitted to the child's reach by its own scale. Only for before-and-after renders of the common scale (11 November 2026).
PICTURE_2A = dict(slopeStartX=0.215, slopeEndX=0.785, baselineY=0.82, topMarginY=0.12, figureSize=0.383,
                  weatherCenterX=0.82, weatherCenterY=0.12, weatherSize=0.2, figureCenterX=0.5, figureCenterY=0.5)

# SceneConstants.Scene.Slope (SceneEngine): the four tiers' screen angles, by `SlopeTier` raw value (what the stored snapshots and the
# probe's exports carry). Since SceneEngine 3.14.0 (2 December 2026, D-UI-24) the raw values are those of September 2026 and no longer
# say what is drawn: "flat" is Go's downhill, "gentle" Steady's flat ground, "uphill" Care's uphill, "steep" Recover's very steep slope.
SLOPE_DEGREES = dict(flat=-6.0, gentle=0.0, uphill=11.0, steep=18.0)
# The same angles by the tier's name (`SlopeTier`'s cases since 3.14.0).
TIER_SLOPE = dict(go="flat", steady="gentle", care="uphill", recover="steep")

# SceneCanvas.referenceSize (pt).
REFERENCE_SIZE = dict(systemSmall=(170, 170), systemMedium=(364, 170), accessoryRectangular=(172, 76), accessoryCircular=(76, 76),
                      appScreen=(402, 874))

# Home's frame and the onboarding example's (`WashMasks.home`, `WashMasks.tourExample`), and where the scene is laid out in
# them (`WashMasks.sceneInsets`): points from the top, leading, bottom and trailing edges.
HOME_FRAME = (386, 428)
TOUR_FRAME = (386, 204)
SCENE_INSETS = (22, 16, 16, 16)


# WatercolorSky: the pieces' widths and places, as multiples of the layout's weather size (an offset's first number is on the
# piece's own side of the picture), and each art's sheet (px).
SUN_WIDTH = 1.9                # the sun as the picture counts it: its disc and the light one sees round it
LIGHT_REACH = 0.47             # how far that light, or the moon's, reaches from its middle, x SUN_WIDTH
LIGHT_SHEET = 2.8              # the sheet of both, on which the light runs out
CLOUDY_CLOUD_WIDTH, CLOUDY_CLOUD_OFFSET = 2.66, (0.21, 0.22)
RAIN_CLOUD_WIDTH, RAIN_CLOUD_OFFSET = 2.76, (0.162, -0.202)
RAIN_WIDTH, RAIN_OFFSET = 2.1, (0, 0.57)
SHEET = dict(sun=(404, 404), moon=(404, 404), cloud=(383, 181), raincloud=(397, 196), rain=(302, 147))
# SkyPiece.Art.paint: the part of each sheet that holds the paint one sees (x, y, width, height, as shares of the sheet).
_LIT = SUN_WIDTH / LIGHT_SHEET
PAINT = dict(sun=((1 - _LIT) / 2, (1 - _LIT) / 2, _LIT, _LIT), moon=((1 - _LIT) / 2, (1 - _LIT) / 2, _LIT, _LIT),
             cloud=(0.10, 0.16, 0.80, 0.745), raincloud=(0.118, 0.105, 0.802, 0.785), rain=(0.17, 0.10, 0.695, 0.64))


def road_span(nominal: float, available_rise: float, tangent: float) -> float:
    """`PlaceholderLayout.span(nominal:availableRise:tangent:)`: the road shortened where its high end (the left one on a
    downhill) would rise more than `available_rise` over its low end."""
    steepness = abs(tangent)
    return min(nominal, available_rise / steepness) if steepness > 1e-9 else nominal


def end_rises(span: float, tangent: float):
    """`PlaceholderLayout.rises(span:tangent:)`: how far the left and right ends rise over the baseline. The low end (the left on an
    uphill, the right on a downhill) stands on it."""
    return (span * -tangent, 0.0) if tangent < 0 else (0.0, span * tangent)


class Layout:
    """`PlaceholderLayout(size:canvas:slope:insets:)`. `insets`: points (top, leading, bottom, trailing) inside `size`, as
    `SceneLayoutInsets` holds them in fractions. `picture` 1 draws the app screen as it was (see `PICTURE_1`). `bottom_inset`: the
    screen's bottom safe-area inset (`SceneRenderContext.screenBottomInset`), read by the full-screen composition only."""

    def __init__(self, size, canvas: str = "appScreen", slope_degrees: float = 5.0, insets=(0, 0, 0, 0), picture: int = 2,
                 composition: str = "framed", bottom_inset: float = 0.0):
        if canvas == "appScreen" and composition == "fullScreen":
            self._full_screen(size, slope_degrees, bottom_inset)
            return
        if canvas == "appScreen" and composition in CLOSE_UP:
            self._close_up(composition, size, slope_degrees, insets)
            return
        top, leading, bottom, trailing = insets
        whole = (max(size[0], 0), max(size[1], 0))
        x0, y0 = leading, top
        width, height = max(whole[0] - leading - trailing, 0), max(whole[1] - top - bottom, 0)
        lives = composition == "living" and canvas in LIVING
        m = (LIVING[canvas] if lives else PICTURE_1 if picture == 1 and canvas == "appScreen"
             else PICTURE_2A if picture == 3 and canvas == "appScreen" else METRICS[canvas])
        short = min(width, height)
        drawn_degrees = slope_degrees * m.get("slopeScale", 1.0)
        radians = math.radians(drawn_degrees)
        figure = short * m["figureSize"]
        drawn = figure * FIGURE_HEIGHT
        start_x = max(width * m["slopeStartX"], figure / 2)
        end_x = min(width * m["slopeEndX"], width - figure / 2)
        baseline = height * m["baselineY"]
        nominal = max(end_x - start_x, 0)
        room = figure if picture == 1 else drawn * (1.08 if picture == 3 else FIGURE_HEADROOM)
        # In the living widget an arm raised over his head stays in the picture too, at the end of the steepest road as well.
        rise = max(baseline - max(height * m["topMarginY"] + room, drawn * LIVING_ARM if lives else 0), 0)
        # The road is as long as the tier's own angle allows, also where the family draws it flatter.
        span = road_span(nominal, rise, math.tan(math.radians(slope_degrees)))
        start_rise, end_rise = end_rises(span, math.tan(radians))
        # Where the seated child is whole behind his foot, on a hill too, where he is drawn wider there.
        behind = -bent(-drawn * LIVING_BEHIND, 0, -math.tan(radians), drawn * SMALLEST)[0] if lives else 0

        self.size = whole
        self.canvas = canvas
        self.composition = "living" if lives else "framed"
        self.picture = picture
        self.rect = (x0, y0, width, height)
        self.slope_degrees = drawn_degrees
        self.slope_radians = radians
        self.ground_start = (x0 + start_x, y0 + baseline - start_rise)
        self.ground_end = (x0 + start_x + span, y0 + baseline - end_rise)
        self.figure_size = figure
        self.figure_height = drawn
        self.scene_mid_x = x0 + width / 2
        self.side_change_x = x0 + width / 2
        self.weather_center = (x0 + width * m["weatherCenterX"], y0 + height * m["weatherCenterY"])
        self.weather_size = short * m["weatherSize"]
        self.figure_center = (x0 + width * m["figureCenterX"], y0 + height * m["figureCenterY"])
        self.figure_from, self.figure_to = min(max((behind - start_x) / span, 0.0), 1.0) if span > 0 else 0.0, 1.0

    def _full_screen(self, size, slope_degrees: float, bottom_inset: float = 0.0) -> None:
        """`PlaceholderLayout(fullScreen:slope:bottomInset:)`: the picture over the whole screen, from fractions with bounds."""
        f = FULL_SCREEN
        width, height = max(size[0], 0), max(size[1], 0)
        radians = math.radians(slope_degrees)
        child = min(f["childHeight"] * height, f["childHeightOfWidth"] * width)
        box = child / FIGURE_HEIGHT
        margin = f["sideMargin"]
        inset = max(bottom_inset, 0.0) if math.isfinite(bottom_inset) else 0.0
        over_foot = max(foot_top(height, inset) - f["groundRoom"], 0)
        baseline = min(height * f["groundY"], max(height - f["bottomFree"], 0), over_foot)
        start_x = max(width * f["roadStartX"], margin)
        end_x = min(width * f["roadEndX"], width - margin)
        nominal = max(end_x - start_x, 0)
        top = height * f["topClearY"]
        rise = max(baseline - top - child * f["headroom"], 0)
        tangent = math.tan(radians)
        span = road_span(nominal, rise, tangent)
        start_rise, end_rise = end_rises(span, tangent)
        reach_up = (f["weatherY"] - f["skyTopY"]) * height
        sun = min(f["sunWidthOfWidth"] * width, 2 * reach_up)

        self.size = (width, height)
        self.canvas = "appScreen"
        self.composition = "fullScreen"
        self.picture = 2
        self.rect = (0, 0, width, height)
        self.slope_degrees = slope_degrees
        self.slope_radians = radians
        self.ground_start = (start_x, baseline - start_rise)
        self.ground_end = (start_x + span, baseline - end_rise)
        self.figure_size = box
        self.figure_height = child
        self.scene_mid_x = width / 2
        self.side_change_x = width * f["sideChangeX"]
        self.weather_center = (width * f["weatherX"], height * f["weatherY"])
        self.weather_size = sun / SUN_WIDTH
        self.figure_center = (width / 2, height / 2)
        walk_from = max(start_x, margin + f["reachBehind"] * child)
        walk_to = min(start_x + span, width - margin - f["reachAhead"] * child)
        share = lambda x: min(max((x - start_x) / span, 0.0), 1.0) if span > 0 else 0.0
        self.figure_from = share(walk_from)
        self.figure_to = max(share(walk_to), self.figure_from)

    def _close_up(self, composition: str, size, slope_degrees: float, insets) -> None:
        """`PlaceholderLayout(closeUp:composition:size:slope:insets:)`: a page's header. `insets` in points, as everywhere here."""
        numbers = CLOSE_UP[composition]
        child, x, ground = numbers[slope_degrees] if isinstance(numbers, dict) else numbers
        piece = CLOSE_UP_PIECE.get(composition)
        width, height = max(size[0], 0), max(size[1], 0)
        drawn = 0.0 if piece else slope_degrees
        radians = math.radians(drawn)
        foot = (x * width / CLOSE_UP_WIDTH, float(ground))
        rise = width / 2 * math.tan(radians)
        middle = insets[1] + max(width - insets[1] - insets[3], 0) / 2

        self.size = (width, height)
        self.canvas = "appScreen"
        self.composition = composition
        self.picture = 2
        self.rect = (0, 0, width, height)
        self.slope_degrees = drawn
        self.slope_radians = radians
        self.ground_start = (foot[0] - width / 2, foot[1] + rise)
        self.ground_end = (foot[0] + width / 2, foot[1] - rise)
        self.figure_size = child / FIGURE_HEIGHT
        self.figure_height = float(child)
        self.scene_mid_x = middle
        self.side_change_x = float("inf")
        self.weather_center = (middle, piece[0] if piece else 0.0)
        self.weather_size = piece[1] if piece else 0.0
        self.figure_center = (width / 2, height / 2)
        self.figure_from = self.figure_to = 0.5

    @property
    def shows_sky_piece(self) -> bool:
        """`showsSkyPiece`: the close-ups of the road and of him have none."""
        return self.weather_size > 0

    @property
    def shows_ground(self) -> bool:
        return self.canvas != "accessoryCircular"

    def ground_point(self, u: float):
        """`groundPoint(at:)`: the point of the ground line at u, clamped to [0, 1]."""
        t = min(max(u, 0.0), 1.0) if math.isfinite(u) else 0.0
        t = self.figure_from + (self.figure_to - self.figure_from) * t
        (ax, ay), (bx, by) = self.ground_start, self.ground_end
        return (ax + (bx - ax) * t, ay + (by - ay) * t)

    def weather_place(self, u: float):
        """`weatherPlace(figureAt:)`: the centre of the sky's piece and its side (1 at the weather place, -1 mirrored)."""
        if self.picture == 1 or not self.shows_ground or not self.ground_point(u)[0] - self.side_change_x > 1e-6:
            return self.weather_place_on(1)
        return self.weather_place_on(-1)

    def weather_place_on(self, side: int):
        """`weatherPlace(side:)`: the weather place on `side`, moved along the sky where the ground line would come too near."""
        own = 2 * self.scene_mid_x - self.weather_center[0] if side < 0 else self.weather_center[0]
        return (self._clear_of_the_ground(own, side), self.weather_center[1]), side

    def _clear_of_the_ground(self, x: float, side: int) -> float:
        """`clearOfTheGround(_:side:)`: x, or where the line comes nearer to a piece centred there than its clearance (at right angles
        to the line), the x toward the line's low side where it is just that far away."""
        gradient = self.figure_shear
        if gradient == 0 or self.picture != 2:
            return x
        if self.composition == "living":
            return self._clear_of_the_grass(x, side, gradient)
        under = (WEATHER_GROUND_CLEARANCE * self.weather_size + WEATHER_GROUND_GAP) / math.cos(self.slope_radians)
        limit = self.ground_start[0] + (self.weather_center[1] + under - self.ground_start[1]) / gradient
        return min(x, limit) if gradient < 0 else max(x, limit)

    def _clear_of_the_grass(self, x: float, side: int, gradient: float) -> float:
        """`clearOfTheGrass(_:side:gradient:)`: the same in the living widget, where grass stands along the path and the clouds are wide:
        the x at which the last of the sky's rooms on this side just clears the grass."""
        climbs, place = gradient < 0, x
        for inward, outward, foot, corner, air in LIVING_ROOMS:
            along = ((outward if climbs == (side > 0) else inward) - corner) * self.weather_size
            down = self.weather_center[1] + (foot - corner) * self.weather_size
            under = (corner * self.weather_size + air) / math.cos(self.slope_radians)
            limit = self.ground_start[0] + (down + under + LIVING_GRASS * self.figure_height - self.ground_start[1]) / gradient
            place = min(place, limit - along) if climbs else max(place, limit + along)
        return place

    @property
    def figure_shear(self) -> float:
        """`figureShear`: the ground line's gradient (dy/dx, y down), which the drawn widget's figure is bent to; 0 on level ground or
        without a ground."""
        return -math.tan(self.slope_radians) if self.shows_ground else 0.0

    def ground_y(self, x: float) -> float:
        """`groundY(at:)`: the ground line's height at x, one straight line through the road's two ends."""
        return self.ground_start[1] + self.figure_shear * (x - self.ground_start[0])

    @property
    def ground_polyline(self):
        """`groundPolyline`: from the canvas's left edge to its right edge, straight. The pictures before picture 2 keep the line of
        their day: level beside the road."""
        if self.picture != 2:
            return [(0, self.ground_start[1]), self.ground_start, self.ground_end, (self.size[0], self.ground_end[1])]
        return [(0, self.ground_y(0)), (self.size[0], self.ground_y(self.size[0]))]

    @property
    def up_normal(self):
        """`upNormal`: the unit vector square to the slope, toward the sky."""
        return (-math.sin(self.slope_radians), -math.cos(self.slope_radians))

    @property
    def ground_low_y(self) -> float:
        """`groundLowY`: the ground line's lowest point, at the canvas's edge (the left one on an uphill, the right one on a
        downhill)."""
        return max(y for _, y in self.ground_polyline)

    @property
    def hill_top(self) -> float:
        """`hillTop`: where the hill's wash begins: 0, or in the full-screen composition and the close-ups a little over the line's highest
        point, never under the picture's foot."""
        if self.composition in ("framed", "living"):
            return 0.0
        return min(max(min(y for _, y in self.ground_polyline) - HILL_TOP_ROOM, 0.0), self.size[1])

    @property
    def slope_direction(self):
        """`slopeDirection`: the unit vector along the road towards u = 1 (up an uphill, down a downhill)."""
        return (math.cos(self.slope_radians), -math.sin(self.slope_radians))

    def projection_segment(self, u: float, projected: float):
        """`projectionSegment(from:to:)`: the dashes from u to the projection, lifted off the line."""
        nx, ny = self.up_normal
        a, b = self.ground_point(u), self.ground_point(projected)
        return ((a[0] + nx * PROJECTION_LIFT, a[1] + ny * PROJECTION_LIFT), (b[0] + nx * PROJECTION_LIFT, b[1] + ny * PROJECTION_LIFT))


def bent(x: float, y: float, fall: float, tall: float) -> tuple[float, float]:
    """`SceneFigureBend.place`: where a point of his level drawing comes to lie on a road of the gradient `fall`, both from the point he stands
    on, y down; `tall`: how high he stands."""
    depth = 1 - fall / (UPRIGHT * tall) * x
    return x / depth, (y + fall * x) / depth


def slope_degrees(slope: str | float) -> float:
    """A tier's angle by its raw value ("gentle") or its name ("steady"), or an angle in degrees as given."""
    if isinstance(slope, str):
        return SLOPE_DEGREES[TIER_SLOPE.get(slope, slope)]
    return slope


def home_layout(slope: str | float = "gentle", picture: int = 2) -> Layout:
    """Home's picture: the app screen's composition inside Home's frame."""
    degrees = slope_degrees(slope)
    return Layout(HOME_FRAME, "appScreen", degrees, SCENE_INSETS, picture)


def sky_piece(art: str, width: float, center, mirrored: bool = False):
    """`SkyPiece(_:width:center:isMirrored:)`: the art's name, the rect (x, y, width, height) its sheet is drawn in, and whether the
    sheet is turned over there, left for right."""
    height = width * SHEET[art][1] / SHEET[art][0]
    return art, (center[0] - width / 2, center[1] - height / 2, width, height), mirrored


def sky_pieces(weather: str, layout: Layout, u: float):
    """`WatercolorSky.pieces(_:in:figureAt:)`: the pieces of `weather`'s sky (clear, cloudy, rain) while the figure stands at
    u, back to front; a clear or cloudy sky lists the sun and the moon at the same place."""
    return pieces_at(weather, layout.weather_size, *layout.weather_place(u))


def pieces_at(weather: str, size: float, center, side: float):
    """`WatercolorSky.pieces(_:size:at:)`: the pieces about a weather place of `size`; the clouds and the rain stand out toward
    the picture's own edge and are turned over in its left half (`side` -1)."""
    def piece(art, width, offset):
        return sky_piece(art, size * width, (center[0] + side * offset[0] * size, center[1] + offset[1] * size), side < 0)

    light = [sky_piece(art, size * LIGHT_SHEET, center) for art in ("sun", "moon")]
    if weather == "clear":
        return light
    if weather == "cloudy":
        return light + [piece("cloud", CLOUDY_CLOUD_WIDTH, CLOUDY_CLOUD_OFFSET)]
    return [piece("rain", RAIN_WIDTH, RAIN_OFFSET), piece("raincloud", RAIN_CLOUD_WIDTH, RAIN_CLOUD_OFFSET)]


def sky_paint(art: str, rect, mirrored: bool = False):
    """`SkyPiece.paint` and `.paintCorner`: the box of a piece's paint (left, top, right, bottom) and how round its corners are (a
    radius): the light's is a disc, the fair cloud's a bank with round ends, the rain and its cloud may fill theirs."""
    x, y, width, height = rect
    if art in ("sun", "moon"):
        reach = width * PAINT[art][2] * LIGHT_REACH
        middle = (x + width / 2, y + height / 2)
        return (middle[0] - reach, middle[1] - reach, middle[0] + reach, middle[1] + reach), reach
    left, top, across, down = PAINT[art]
    left = 1 - left - across if mirrored else left
    box = (x + left * width, y + top * height, x + (left + across) * width, y + (top + down) * height)
    return box, (box[3] - box[1]) * 0.35 if art == "cloud" else 0.0


# FigureGroundShadow.Rule: the pool under the figure, lengths as shares of the body's height.
SHADOW = dict(contactFull=-0.010, contactNone=0.100, coverStep=1 / 256, coverMostSteps=2048, centerLowness=5, lengthBase=0.44,
              lengthMargin=0.16, lengthLifted=0.7, depth=0.066, depthLifted=0.75, strengthLifted=0.45, opacity=0.9, dayShift=0.10,
              glowStretch=0.8, glowSoftening=0.3, nightStrength=0.25, cloudyStrength=0.8, cloudyDirection=0.5, rainStrength=0.65,
              blankStrength=0.9, seatedContact=0.5, spanContact=0.25, spanMargin=0.08)
# WatercolorArt.Shadow: the sprite's sheet (px) and the row of the ground line in it (tools/watercolor-art/build_scene_art.py).
SHADOW_SHEET = (384, 96)
SHADOW_LINE = 8


def shadow_contact(height: float, body_height: float) -> float:
    """`FigureGroundShadow.contact(height:bodyHeight:)`: 1 to 0 as a point of the pose rises through the contact band."""
    if not body_height > 0 or not math.isfinite(height):
        return 0.0
    x = (height / body_height - SHADOW["contactFull"]) / (SHADOW["contactNone"] - SHADOW["contactFull"])
    t = min(max(x, 0.0), 1.0)
    return 1 - t * t * (3 - 2 * t)


def shadow_cover(pose, slope_degrees: float, body_height: float):
    """`FigureGroundShadow.cover(of:slopeDegrees:bodyHeight:)`: what a pose puts on the ground, as (weight, center, contact).
    `pose`: parts back to front as tools/figure-rig/app-probe exports them ({"part", "strips": [[sx, sy, sw, sh, a, b, c, d, tx,
    ty]]}, a hidden part with "attachment": "none"). The arithmetic is in the Swift's order, so the two agree to the last bits."""
    if not (body_height > 0 and math.isfinite(body_height)):
        return 0.0, 0.0, 0.0, 0.0, 0.0
    tangent = math.tan(slope_degrees * math.pi / 180) if math.isfinite(slope_degrees) else 0.0
    step = body_height * SHADOW["coverStep"]
    top = body_height * SHADOW["contactNone"]
    reach = step * SHADOW["coverMostSteps"]
    outlines = []
    lowest, first_step, last_step = math.inf, None, None
    mass = mass_moment = 0.0
    hips_lowest = math.inf
    for part in pose:
        if part.get("attachment") == "none":
            continue
        image = part.get("image") or ""
        if any(image == name or image.startswith(name + ".") for name in ("skirt", "cane")):
            continue            # FigureGroundShadow.bearsOnGround: a coat's hem and a cane are not what touches the ground
        is_hips = any(image == name or image.startswith(name + ".") for name in ("pelvis", "torso"))
        for sx, sy, sw, sh, a, b, c, d, tx, ty in part["strips"]:
            corners = [(a * x + c * y + tx, b * x + d * y + ty) for x, y in ((sx, sy), (sx + sw, sy), (sx + sw, sy + sh), (sx, sy + sh))]
            if not all(math.isfinite(v) for corner in corners for v in corner):
                continue
            xs = [px for px, _ in corners]
            hs = [-px * tangent - py for px, py in corners]
            if is_hips:
                hips_lowest = min(hips_lowest, min(hs))
            if not (min(xs) > -reach and max(xs) < reach):
                continue
            # The strip's painted area, the heavier the lower its middle is.
            low = max(1 - max((hs[0] + hs[1] + hs[2] + hs[3]) / 4, 0.0) / body_height, 0.0)
            heavy = abs((a * d - b * c) * (sw * sh))
            for _ in range(SHADOW["centerLowness"]):
                heavy *= low
            mass += heavy
            mass_moment += heavy * ((xs[0] + xs[1] + xs[2] + xs[3]) / 4)
            if not min(hs) < top:
                continue
            lowest = min(lowest, min(hs))
            first, last = math.ceil(min(xs) / step - 0.5), math.floor(max(xs) / step - 0.5)
            if first > last:
                continue
            first_step = first if first_step is None else min(first_step, first)
            last_step = last if last_step is None else max(last_step, last)
            outlines.append((xs, hs, first, last))
    center = mass_moment / mass if mass > 0 else 0.0
    strongest = shadow_contact(lowest, body_height)
    if first_step is None:
        return 0.0, center, strongest, 0.0, 0.0
    heights = [math.inf] * (last_step - first_step + 1)
    for xs, hs, first, last in outlines:
        for index in range(first, last + 1):
            position = (index + 0.5) * step
            height = math.inf
            for i in range(4):
                x0, h0, x1, h1 = xs[i], hs[i], xs[(i + 1) % 4], hs[(i + 1) % 4]
                if x0 == x1:
                    if position == x0:
                        height = min(height, h0, h1)
                    continue
                t = (position - x0) / (x1 - x0)
                if 0 <= t <= 1:
                    height = min(height, h0 + (h1 - h0) * t)
            if height < heights[index - first_step]:
                heights[index - first_step] = height
    weight = 0.0
    low, high = math.inf, -math.inf
    seated = shadow_contact(hips_lowest, body_height) >= SHADOW["seatedContact"]
    for index, height in enumerate(heights):
        touching = shadow_contact(height, body_height)
        weight += touching * step
        if seated and touching >= SHADOW["spanContact"]:
            low = min(low, (first_step + index) * step)
            high = max(high, (first_step + index + 1) * step)
    return weight, center, strongest, (low if math.isfinite(low) else 0.0), (high if math.isfinite(high) else 0.0)


def shadow_pool(cover, body_height: float) -> dict:
    """`FigureGroundShadow.pool(over:bodyHeight:)`: center, length, depth (figure units) and strength."""
    weight, center, contact = cover[:3]
    low, high = cover[3:5] if len(cover) >= 5 else (0.0, 0.0)
    height = max(body_height, 0.0)
    contact = min(max(contact, 0.0), 1.0)
    share = max(weight, 0.0) / height if height > 0 else 0.0
    length = (height * max(SHADOW["lengthBase"], share + SHADOW["lengthMargin"])
              * (SHADOW["lengthLifted"] + (1 - SHADOW["lengthLifted"]) * contact))
    # Seated, the pool reaches out to what touches the ground (the feet), as far as the span needs.
    if high > low:
        start, end = center - length / 2, center + length / 2
        if low < start or high > end:
            margin = height * SHADOW["spanMargin"]
            frm, to = min(start, low - margin), max(end, high + margin)
            center, length = (frm + to) / 2, to - frm
    return dict(center=center,
                length=length,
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


# SkyLife.swift: the living sky (11 November 2026), every value a function of the seconds since the sky began; 0 is the sky as painted.
LIGHT_PERIOD, LIGHT_DEPTH = 16.0, 0.32
CLOUD_SWAY, CLOUDY_SWAY_PERIOD, RAIN_SWAY_PERIOD = 6.0, 40.0, 52.0
RAIN_PERIOD, RAIN_STEP = 1.2, 0.2
STARS = [(0.243, 0.372, 0.035, 3.1), (0.393, 0.258, 0.029, 4.3), (0.735, 0.350, 0.025, 5.2)]   # x, y, radius, period
STAR_DIMMEST = 0.55


def _clean(elapsed: float) -> float:
    return max(elapsed, 0.0) if math.isfinite(elapsed) else 0.0


def life_light(elapsed: float) -> float:
    """`SkyLife.light`: how strong the second coat of the sun's light is, under the sun."""
    return LIGHT_DEPTH * (1 - math.cos(2 * math.pi * _clean(elapsed) / LIGHT_PERIOD)) / 2


def life_cloud(elapsed: float, period: float) -> float:
    """`SkyLife.cloud`: how far a cloud has swayed from its place, in points."""
    return CLOUD_SWAY * math.sin(2 * math.pi * _clean(elapsed) / period) if period > 0 else 0.0


def life_rain_phase(elapsed: float) -> float:
    return (_clean(elapsed) / RAIN_PERIOD) % 1.0


def life_star(index: int, elapsed: float) -> float:
    s = math.sin(math.pi * _clean(elapsed) / STARS[index][3])
    return 1 - (1 - STAR_DIMMEST) * s * s
