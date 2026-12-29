import Foundation
import SceneEngine

/// The picture's composition, by size family: where the road runs on the ground line, how tall the figure stands, where the sky's
/// piece is painted (`PlaceholderLayout` lays a scene out from these). Ruled values, the spec gives none; chosen from renders of every
/// slope tier across the road (`tools/watercolor-art/scene_picture.py` copies them: change both together).
///
/// Both renderers lay out with them, so they read every parameter the same way. Foundation only: the layout is checked off the
/// Mac (`tools/linux-check/run.sh`, `tools/figure-rig/app-probe/run.sh check`).
///
/// The app screen (picture 2, 10 November 2026; Roger asked for the aesthetics to be raised, and the picture read as an empty
/// sky over a slab with a small figure): the figure is the subject. On Home's 386 x 428 pt frame the child stands 34 % of the frame's
/// height tall (it was 26 %; 38 % was the first picture 2, until the grown-up's long coat and taller stretch asked for room: the
/// composition is tuned for the largest body, and all bundled bodies share one scale, `FigureBodyFit`), its feet on a ground line a fifth of the way up from the
/// bottom (`baselineY` 0.82 of the scene's rect; it was 0.70), so the sky's wash has the room and the hill is a band, not a slab.
/// The Home Screen widgets already drew the figure 36 % of their height tall and keep their proportions; the onboarding example
/// is the medium widget's picture set in a frame. The widget in which he lives has a composition of its own (`living`).
///
/// The still Home Screen widgets' sky (25 December 2026, D-UI-25): the sky's piece stands low and small enough for a line of words along
/// the picture's top (which only the moving widget of that day had), and far enough from both edges to be whole on its own side and on the
/// other, where it is painted once the figure has passed the middle (the small one's sun was at (0.84, 0.17), 0.20 large, its rays over the
/// corner). On the medium one the top margin is 0.19 (0.06 before, his hair 10 pt under the picture's top at the end of the steepest
/// road), so its two steep roads are shorter, at their angles. The small widget's piece is the smaller one, since he comes nearer to it
/// there: it is 3 pt or more from every body in every picture the widget draws (`SceneSkyClearanceTests`, which names the slow check to run
/// after a change).
enum SceneLayoutMetrics {

    /// One family's composition: x by the scene's width, y by its height, sizes by its shorter side.
    struct CanvasMetrics: Sendable, Equatable {
        /// The x of the road's start (u = 0). The ground line runs on past both ends of the road, to the picture's edges.
        let slopeStartX: Double
        /// The furthest x of the road's end (u = 1): a road too steep for the room is shortened, **its angle never changed**.
        let slopeEndX: Double
        /// The y of the road's low end.
        let baselineY: Double
        /// 坡顶上方留给小人与边距的最小空白 y。
        let topMarginY: Double
        /// 小人外框边长（× 短边）。The drawn figure is `figureHeight` of it tall.
        let figureSize: Double
        /// 天气符号中心与边长。The centre is the piece's own place, on the right; `PlaceholderLayout.weatherPlace(figureAt:)`
        /// mirrors it when the figure stands under it.
        let weatherCenterX: Double
        let weatherCenterY: Double
        let weatherSize: Double
        /// 圆形族没有坡，小人放在固定中心（x, y 比例）。
        let figureCenterX: Double
        let figureCenterY: Double
        /// The angle drawn, as a share of the tier's own (`SlopeTier.degrees`). 1 but for the flat Lock Screen picture: with one
        /// straight line across its 160 pt (D-UI-26) a true 18 degrees climbs 52 of its 72 pt and leaves no sky, so it draws the
        /// four tiers at 0.55 of their angle (-3.3, 0, 6.05 and 9.9 degrees), which still tells them apart.
        var slopeScale: Double = 1
    }

    static func metrics(for canvas: SceneCanvas, composition: SceneComposition = .framed) -> CanvasMetrics {
        if composition == .living, let living = living(canvas) { return living }
        return switch canvas {
        case .systemSmall:
            CanvasMetrics(
                slopeStartX: 0.12, slopeEndX: 0.72, baselineY: 0.84, topMarginY: 0.08, figureSize: 0.30,
                weatherCenterX: 0.82, weatherCenterY: 0.375, weatherSize: 0.135, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .systemMedium:
            CanvasMetrics(
                slopeStartX: 0.08, slopeEndX: 0.80, baselineY: 0.84, topMarginY: 0.19, figureSize: 0.30,
                weatherCenterX: 0.80, weatherCenterY: 0.33, weatherSize: 0.165, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .accessoryRectangular:
            CanvasMetrics(
                slopeStartX: 0.07, slopeEndX: 0.74, baselineY: 0.9, topMarginY: 0.04, figureSize: 0.5,
                weatherCenterX: 0.88, weatherCenterY: 0.3, weatherSize: 0.38, figureCenterX: 0.5, figureCenterY: 0.5,
                slopeScale: 0.55
            )
        case .accessoryCircular:
            CanvasMetrics(
                slopeStartX: 0.5, slopeEndX: 0.5, baselineY: 0.5, topMarginY: 0, figureSize: 0.52,
                weatherCenterX: 0.74, weatherCenterY: 0.24, weatherSize: 0.26, figureCenterX: 0.42, figureCenterY: 0.6
            )
        case .appScreen:
            // Picture 2: `figureSize` 0.345 of Home's 354-pt scene is a 122.1-pt box, the drawn figure 146.6 pt (34 % of the
            // 428-pt frame) for the child; the grown-up in her long coat (1.19 of the child's height, 1.24 ahead in the stretch)
            // is drawn at the same scale, 174 pt. The road runs the middle 47 % of the scene (165 pt), the same distance from both
            // sides, so u = 0.5 is the picture's middle and, at either end, the furthest any body reaches (on the steepest slope the
            // older man's everyday frames, then the grown-up's stretch 0.54 of the child's height ahead) still ends 21 pt inside the frame, clear of the wash's ragged edge. The sky's piece is a little smaller
            // (`weatherSize` 0.185) and further right so her stretch clears it (10.8 pt at its closest).
            CanvasMetrics(
                slopeStartX: 0.267, slopeEndX: 0.733, baselineY: 0.82, topMarginY: 0.12, figureSize: 0.345,
                weatherCenterX: 0.84, weatherCenterY: 0.12, weatherSize: 0.185, figureCenterX: 0.5, figureCenterY: 0.5
            )
        }
    }

    /// The Home Screen widget in which he lives (`SceneComposition.living`, 26 December 2026); nil for the families that have none.
    ///
    /// **He is 0.6 of the picture's height tall**, the grown-up 102 pt of 170 (76 before): `figureSize` 0.401 draws one unit of the drawn
    /// people at 0.07 pt, 0.21 pixels of their pictures, so that a step of the grown-up's walk is a whole number of pixels, 21, and the
    /// ground that moves under him never lies between two. No word stands over him, so his hair may come within a tenth of the height of
    /// the top; the road is lower and shorter for it, and the sky's piece stands high on the right. On the small picture that piece is the
    /// smaller one: at 0.19 the picture's edge cut the clouds.
    ///
    /// **Whatever he does is whole and clear of the sky** (`SceneLivingLayoutTests`, on every clip in the widget's table): the road begins
    /// where the child, seated, does not lose his back to the picture's edge (40 pt behind his foot; `livingBehind`: on a road that climbs he
    /// is drawn wider there, and begins his day up to 7 pt further along the same road), and on the small picture it ends where the
    /// grown-up's run and the child's stretch still have 2 pt of air before the sun and the cloud. That leaves him 27 of the 170 pt to move
    /// along in a day, 20 on the steepest road; he would else pass under the sky's piece, which then changed sides over him.
    private static func living(_ canvas: SceneCanvas) -> CanvasMetrics? {
        switch canvas {
        case .systemSmall:
            CanvasMetrics(
                slopeStartX: 0.247, slopeEndX: 0.405, baselineY: 0.86, topMarginY: 0.10, figureSize: 0.401,
                weatherCenterX: 0.765, weatherCenterY: 0.23, weatherSize: 0.165, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .systemMedium:
            CanvasMetrics(
                slopeStartX: 0.115, slopeEndX: 0.78, baselineY: 0.86, topMarginY: 0.10, figureSize: 0.401,
                weatherCenterX: 0.82, weatherCenterY: 0.26, weatherSize: 0.19, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .appScreen, .accessoryRectangular, .accessoryCircular:
            nil
        }
    }

    /// What the living widget's sky keeps clear of on a road that climbs or falls (`PlaceholderLayout.weatherPlace(side:)`): the grass
    /// along the path.
    enum LivingSky {
        /// The room one piece's paint takes round the piece's place, in weather sizes: how far it reaches toward the picture's middle
        /// (`inward`) and toward its edge (`outward`; the clouds and the rain are turned over in the left half), how far under the place it
        /// ends (`foot`), and the radius its lower corners are round with. `air` is what it keeps over the grass (points).
        struct Room: Sendable, Equatable {
            let inward: CGFloat
            let outward: CGFloat
            let foot: CGFloat
            let corner: CGFloat
            let air: CGFloat
        }

        /// The sun and the moon in their light, a disc (the sun sinks 0.35 lower as it fades at dusk, behind the grass where it must).
        static let light = Room(inward: 0.893, outward: 0.893, foot: 0.893, corner: 0.893, air: 3)
        static let fairCloud = Room(inward: 0.86, outward: 1.28, foot: 0.73, corner: 0.33, air: 3)
        static let rainCloud = Room(inward: 0.91, outward: 1.33, foot: 0.33, corner: 0, air: 3)
        /// The rain may fall into the grass.
        static let rain = Room(inward: 0.70, outward: 0.77, foot: 0.82, corner: 0, air: 0)
        /// Every piece keeps the same place, whatever the weather is, so it is clear of the grass for all four.
        static let rooms: [Room] = [light, fairCloud, rainCloud, rain]
        /// How high the grass stands over the line he walks on, a share of the child's height (14.4 pt on a widget 170 pt high).
        static let grass: CGFloat = 0.176
    }

    /// The full-screen composition of the app screen (the scene Home, product v3, 13 November 2026; `SceneComposition.fullScreen`),
    /// on the 402 x 874 pt screen of the prototype (`docs/specs/ui-mocks/product-v3`) and as fractions of the screen for every
    /// other size, 375 x 667 up to 440 x 956 pt. The numbers are the prototype's, held in a rule so that no size breaks a clearance:
    /// - the road's low end at `groundY` of the height (never nearer the bottom than `bottomFree` pt: the actions strip and the
    ///   home indicator), and never nearer the foot than `groundRoom` pt (21 November 2026: the Notebook's handle stands there, and
    ///   the ground notes did until 1 December 2026; the foot's top is `footTop(height:bottomInset:)`, from the screen's bottom
    ///   safe-area inset and fixed metrics, never from a measure taken at run time); the road over `roadStartX` to `roadEndX` of
    ///   the width, narrowed where a
    ///   body's furthest frame would come within `sideMargin` of an edge (`reachAhead`, `reachBehind`);
    ///   (the picture's own road is shorter than the prototype's 0.214 to 0.786: its running older man reaches 0.61 of the child's
    ///   height ahead of his feet, and 86 pt from the edge leaves 0.36);
    /// - the child stands `childHeight` of the height tall (or `childHeightOfWidth` of the width where that is less), every body at
    ///   the one common scale (`FigureBodyFit`);
    /// - the sky's piece is centred at `weatherX` of the width (mirrored once the figure has passed the middle) and `weatherY` of
    ///   the height, its sun `sunWidth` pt wide on the 402-pt screen (`WatercolorSky.sunWidth` weather sizes);
    /// - nothing of the figure rises above `topClearY` of the height, and nothing of the sky's piece above `skyTopY`: the words are there,
    ///   in the states that have any.
    /// `tools/watercolor-art/scene_picture.py` copies them: change both together.
    enum FullScreen {
        /// The road's low end, as a share of the height: 0.765 since 26 December 2026 (D-UI-30), when the card with the two buttons left the
        /// foot of Home and the person took the room (`childHeight`); 0.75 from 21 November (`docs/reviews/2026-11-21-ui-plan-scene-home.md`),
        /// 0.707 before.
        static let groundY: Double = 0.765
        static let roadStartX: Double = 86.0 / 402
        static let roadEndX: Double = 316.0 / 402
        /// The child's drawn height, 1.12 of the 196 pt it was until 26 December 2026; the coast is drawn to its scale (`SceneCoastLayout`).
        /// `tools/watercolor-art/scene_picture.py` copies these numbers: change both together.
        static let childHeight: Double = 220.0 / 874
        static let childHeightOfWidth: Double = 220.0 / 402
        static let weatherX: Double = 0.79
        /// 0.32 since 26 December 2026 (0.364 before): he stands taller, and clears the piece on every phone by more than he did. Not higher:
        /// on a 375 x 667 pt screen the sun's top is 3 pt under two lines of headline with a line under them.
        static let weatherY: Double = 0.32
        static let sunWidth: Double = 92
        static let sunWidthOfWidth: Double = 92.0 / 402
        static let topClearY: Double = 0.29
        static let skyTopY: Double = 0.25
        static let sideMargin: Double = 16
        static let bottomFree: Double = 150
        /// The room the road's low end keeps over the foot's top (pt; the ground line's own low end, at the picture's edge, up to 28 pt less
        /// on the steepest hill): the road itself (46 pt, `SceneNotebookHandle.roadDepth`) and, on the grass under it, one line of words with
        /// its air, over the card a sample day or the first screen has there (`footReach`); a focus session's row takes that grass while it
        /// runs. On an ordinary day no card stands there since 26 December 2026 (D-UI-30), and the picture is the same: nothing in it moves
        /// when a card comes. It binds on a 375 x 667 pt screen (0.735 of the height) and on a 390 x 844 pt one (0.757), not on the
        /// 402 x 874 pt reference. 112 until that day, for the card's two buttons and what stood over them.
        static let groundRoom: Double = 99
        /// The actions strip's nominal reach over the bottom safe-area inset at the default text size (pt): its 66 pt card and the
        /// 12 pt under it (the Mac screenshots of 63f4ba13: the card's top 106 pt over the bottom edge of a 402 x 874 pt screen,
        /// 78 pt on a 375 x 667 pt one). A fixed metric of the foot, so the picture never waits for the strip's measure, and is the same with
        /// a card and without; a row over the buttons is not in it, because it stands in `groundRoom`. `SceneFootGuardTests` hold it to the
        /// app's own metrics.
        static let footReach: Double = 78
        /// How far the foot sits into the bottom safe-area inset (pt): `HomeScenePage` pads the strip by the inset less 6.
        static let footInsetOverlap: Double = 6

        /// The foot's nominal top (pt from the screen's top) on a screen `height` tall whose bottom safe-area inset is `bottomInset`.
        static func footTop(height: Double, bottomInset: Double) -> Double {
            height - max(bottomInset - footInsetOverlap, 0) - footReach
        }
        /// How far a body's furthest frame reaches ahead of and behind its ground point, as a multiple of the child's drawn height
        /// (measured over every posture Release plays, all three bodies: `tools/figure-rig/app-probe` `check`).
        static let reachAhead: Double = 0.62
        static let reachBehind: Double = 0.47
        /// How far above its ground point the highest frame of any body reaches at the top of a step, in the child's drawn heights
        /// (1.313 measured: the grown-up on the steep slope).
        static let headroom: Double = 1.49
        /// Where, as a fraction of the width, the figure passes for the sky's piece to change sides: not the middle (0.5), because the
        /// grown-up's stretch after a focus session reaches 0.61 of the child's height ahead and would touch the piece on the far side
        /// from there (the app probe's check holds both places clear of it).
        static let sideChangeX: Double = 0.48
    }

    /// The close-ups at the top of the pages behind Home's picture (D-UI-28, 25 December 2026): a picture `height` pt high across the
    /// sheet, on every phone. Points of a sheet 402 pt wide; on another width the x scales with it and the heights stay. The numbers are
    /// the sample's (`docs/specs/ui-mocks/coast/pages.js`, `VIEWS`), which Roger saw.
    /// `tools/watercolor-art/scene_picture.py` copies them: change both together.
    struct CloseUp: Sendable, Equatable {
        static let height: Double = 196
        static let width: Double = 402

        /// The child's drawn height; every body is at the one common scale (`FigureBodyFit`).
        let child: Double
        /// Where he stands, and how low the ground is there: under the picture's foot where he is seen from the knees up.
        let x: Double
        let ground: Double
        /// The middle of the sky's piece and its size (`WatercolorSky.sunWidth` sizes make the sun); nil: no piece in this picture.
        var piece: (y: Double, size: Double)? { hasPiece ? (84, 38) : nil }
        var hasPiece: Bool = false
    }

    /// The close-up `composition` is, on a road of `slope`; nil for the two pictures of Home.
    static func closeUp(_ composition: SceneComposition, slope: SlopeTier) -> CloseUp? {
        switch composition {
        case .framed, .fullScreen, .living: nil
        case .closeRoad:
            // The steeper the road, the lower and the further left he stands on it: the climb ahead of him is what the page is about.
            switch slope {
            case .go: CloseUp(child: 104, x: 112, ground: 138)
            case .steady: CloseUp(child: 104, x: 112, ground: 152)
            case .care: CloseUp(child: 104, x: 112, ground: 168)
            case .recover: CloseUp(child: 104, x: 92, ground: 176)
            }
        case .closeChild: CloseUp(child: 196, x: 196, ground: 226)
        case .closeMiddle: CloseUp(child: 196, x: 196, ground: 262)
        case .closeOld: CloseUp(child: 196, x: 196, ground: 252)
        case .closeSeated: CloseUp(child: 170, x: 186, ground: 186)
        case .closeSky: CloseUp(child: 112, x: 201, ground: 268, hasPiece: true)
        }
    }

    /// The drawn figure's height (the PSD's, `FigurePartArt.figureHeight`) as a multiple of the figure box
    /// (`PlaceholderLayout.figureSize`): the painting is all detail, and at the box's own height its face and hands were lost on
    /// Home (the 24 October mock-ups at both sizes).
    static let figureHeight: Double = 1.2
    /// How far above its ground point a walking or standing figure reaches, as a multiple of the reference's drawn height: the
    /// child's hair rises to 1.07 of it at the top of a step or a breath, the grown-up's 1.28 (1.19 taller, `FigureBodyFit`), measured
    /// over the four slope tiers (`tools/figure-rig/app-probe`). The
    /// top of a slope leaves this much room under the top margin, so the head never leaves the picture; until picture 2 the room
    /// was the figure box's, a sixth less than the drawn figure, and on a steep slope the head left a widget at the end of the
    /// road.
    static let figureHeadroom: Double = 1.29

    /// How far above its ground point a raised arm reaches in the living widget, as a multiple of the child's drawn height: a quarter of
    /// the grown-up's height over the grown-up's hair (1456 of the child's 1168 units, 1.25 times).
    static let livingArm: Double = 1.56

    /// How far behind the point he stands on the seated child reaches in the living widget, to the tip of his hand, in the same measure: the
    /// furthest of all that is drawn (40 pt on a picture 170 pt high).
    static let livingBehind: Double = 0.49

    /// How near the ground line may come to the centre of the sky's piece, measured at right angles to the line: this many weather
    /// sizes, which is half the sun's sheet (`WatercolorSky.sunWidth`), and this many points more. Where a steep hill would come
    /// nearer, the piece stands nearer the middle of the picture (`PlaceholderLayout.weatherPlace(side:)`, D-UI-26).
    static let weatherGroundClearance: CGFloat = 0.95
    static let weatherGroundGap: CGFloat = 4

    /// 投影虚线抬离坡线的距离（pt），免得压在 2.5 pt 的坡线上。
    static let projectionLift: CGFloat = 4
    /// 计时细线最短长度（× 小人外框）：一段 5 分钟走动的 Δu 只有几 pt，短于此看不出在动。
    static let trackMinLengthFraction: CGFloat = 0.9
    /// 计时细线在坡线下方的距离（× 小人外框），与坡线上方的投影虚线分开。
    static let trackOffsetFraction: CGFloat = 0.16
}
