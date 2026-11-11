import Foundation

/// The picture's composition, by size family: where the slope runs, how tall the figure stands, where the sky's piece is
/// painted (`PlaceholderLayout` lays a scene out from these). Ruled values, the spec gives none; chosen from renders of every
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
/// is the medium widget's picture set in a frame.
enum SceneLayoutMetrics {

    /// One family's composition: x by the scene's width, y by its height, sizes by its shorter side.
    struct CanvasMetrics: Sendable, Equatable {
        /// 坡起点（u = 0）的 x。
        let slopeStartX: Double
        /// 坡终点（u = 1）的 x 上限：坡太陡放不下时缩短坡长，**不改角度**。
        let slopeEndX: Double
        /// 坡脚（起点）的 y。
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
    }

    static func metrics(for canvas: SceneCanvas) -> CanvasMetrics {
        switch canvas {
        case .systemSmall:
            CanvasMetrics(
                slopeStartX: 0.12, slopeEndX: 0.65, baselineY: 0.84, topMarginY: 0.08, figureSize: 0.30,
                weatherCenterX: 0.84, weatherCenterY: 0.17, weatherSize: 0.20, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .systemMedium:
            CanvasMetrics(
                slopeStartX: 0.08, slopeEndX: 0.80, baselineY: 0.84, topMarginY: 0.06, figureSize: 0.30,
                weatherCenterX: 0.91, weatherCenterY: 0.2, weatherSize: 0.22, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .accessoryRectangular:
            CanvasMetrics(
                slopeStartX: 0.07, slopeEndX: 0.74, baselineY: 0.9, topMarginY: 0.04, figureSize: 0.5,
                weatherCenterX: 0.88, weatherCenterY: 0.3, weatherSize: 0.38, figureCenterX: 0.5, figureCenterY: 0.5
            )
        case .accessoryCircular:
            CanvasMetrics(
                slopeStartX: 0.5, slopeEndX: 0.5, baselineY: 0.5, topMarginY: 0, figureSize: 0.52,
                weatherCenterX: 0.74, weatherCenterY: 0.24, weatherSize: 0.26, figureCenterX: 0.42, figureCenterY: 0.6
            )
        case .appScreen:
            // Picture 2: `figureSize` 0.345 of Home's 354-pt scene is a 122.1-pt box, the drawn figure 146.6 pt (34 % of the
            // 428-pt frame) for the child; the grown-up in her long coat (1.19 of the child's height, 1.24 ahead in the stretch)
            // is drawn at the same scale, 174 pt. The road runs the middle 36 % of the scene (127 pt), the same distance from both
            // sides, so u = 0.5 is the picture's middle and, at either end, the furthest any body reaches (the older man's cane lying
            // on the ground beside him when he sits: 0.74 of the child's height ahead, 0.67 behind; the grown-up's stretch 0.54 ahead)
            // still ends 21 pt inside the frame, clear of the wash's ragged edge. The sky's piece is a little smaller
            // (`weatherSize` 0.185) and further right so her stretch clears it (14.4 pt at its closest).
            CanvasMetrics(
                slopeStartX: 0.320, slopeEndX: 0.680, baselineY: 0.82, topMarginY: 0.12, figureSize: 0.345,
                weatherCenterX: 0.84, weatherCenterY: 0.12, weatherSize: 0.185, figureCenterX: 0.5, figureCenterY: 0.5
            )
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

    /// 投影虚线抬离坡线的距离（pt），免得压在 2.5 pt 的坡线上。
    static let projectionLift: CGFloat = 4
    /// 计时细线最短长度（× 小人外框）：一段 5 分钟走动的 Δu 只有几 pt，短于此看不出在动。
    static let trackMinLengthFraction: CGFloat = 0.9
    /// 计时细线在坡线下方的距离（× 小人外框），与坡线上方的投影虚线分开。
    static let trackOffsetFraction: CGFloat = 0.16
}
