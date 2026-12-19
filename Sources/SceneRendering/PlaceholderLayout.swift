import Foundation
import SceneEngine

/// 占位画面的几何（纯函数，测试直接断言）：坡线按 `SlopeTier.degrees` 的**真实屏幕角度**画，放不下时缩短坡长而不改角度；
/// 小人脚踩在坡线上路径参数 u 处；投影终点在 û 处。圆形族没有坡，小人放在固定中心。
///
/// 坐标系是 SwiftUI 的（原点左上、y 向下），坡从左下往右上升（规格 10.8「坡本身是画面的主对角线（左下到右上）」）。
///
/// **A downhill** (a negative angle: Go since SceneEngine 3.14.0, 2 December 2026, D-UI-24) descends from the left to the right,
/// the way the figure walks. Whatever the sign, the line's **low end** stands on the family's baseline (`baselineY`; the
/// full-screen composition's ground line), so everything laid out under the ground (the Notebook's handle, a widget's bottom
/// edge) keeps its room on every slope: on an uphill the low end is the left end (u = 0), on a downhill the right one (u = 1),
/// and the high end rises over it by the span times the angle's tangent, shortened at its angle where the head would not fit
/// under the top margin. u = 0 is always the left end and u = 1 the right one.
///
/// `insets` (`SceneLayoutInsets`, zero by default) lays the slope, the figure and the weather out in a rect inside the canvas,
/// while `size` stays the whole canvas: the sky and the hill fill it and the ground line runs to both of its edges
/// (`groundPolyline`). Home's picture painted on the page uses it (D-UI-14 P1); with zero insets nothing moves.
///
/// Picture 2 (10 November 2026), two rules for every family with a slope, so the figure never meets the top of the picture or
/// the sky's piece:
/// - **The head's room.** The top of the slope leaves room for the drawn figure (`figureHeight` with
///   `SceneLayoutMetrics.figureHeadroom`), not only for its box: a slope that is too steep for it is shortened further, at its angle.
/// - **The sky's piece keeps to the half the figure is not in** (`weatherPlace(figureAt:)`): the sun, the moon, the cloud and the
///   rain are painted at the weather place while the figure stands in the left half of the scene, and at its mirror image once
///   the figure has passed the middle. The subject and the light balance each other, and the sun crosses the sky as the day's
///   road is walked.
///
/// Foundation only (the composition's numbers are `SceneLayoutMetrics`), so it is checked off the Mac too.
struct PlaceholderLayout: Sendable, Equatable {
    let size: CGSize
    let canvas: SceneCanvas
    /// How the app screen is composed (`SceneComposition`); `.framed` for every other family.
    let composition: SceneComposition
    /// 坡角（弧度，屏幕视角）。
    let slopeRadians: Double
    /// u = 0 与 u = 1 两点。
    let groundStart: CGPoint
    let groundEnd: CGPoint
    /// 小人外框边长。
    let figureSize: CGFloat
    /// The drawn (watercolor) figure's height: `SceneLayoutMetrics.figureHeight` of the box.
    let figureHeight: CGFloat
    /// The weather place: the centre of the sky's piece while the figure stands in the left half (`weatherPlace(figureAt:)`).
    let weatherCenter: CGPoint
    let weatherSize: CGFloat
    private let figureCenter: CGPoint
    /// The part of the ground line's slope the figure walks, as shares of it: all of it (0 to 1) except in the full-screen composition,
    /// where the line keeps the prototype's span and the figure's range is its inner part that keeps every body's furthest frame
    /// inside the screen's margins (`SceneLayoutMetrics.FullScreen.reachAhead`, `reachBehind`). `groundPoint(at:)` maps u onto it.
    private let figureFrom: CGFloat
    private let figureTo: CGFloat
    /// The middle of the rect the scene is laid out in (the canvas's, with zero insets): the weather place is mirrored about it.
    private let sceneMidX: CGFloat
    /// The x the figure's ground point passes for the sky's piece to change sides (`weatherPlace(figureAt:)`): the scene's middle,
    /// except in the full-screen composition, which moves it to where both places clear the figure's longest reach
    /// (`SceneLayoutMetrics.FullScreen.sideChangeX`).
    private let sideChangeX: CGFloat

    /// - Parameter screenBottomInset: the screen's bottom safe-area inset, read by the full-screen composition only (the foot's
    ///   top, `SceneLayoutMetrics.FullScreen.footTop`); every other composition and family ignores it.
    init(
        size: CGSize, canvas: SceneCanvas, slope: SlopeTier, insets: SceneLayoutInsets = .zero,
        composition: SceneComposition = .framed, screenBottomInset: CGFloat = 0
    ) {
        if canvas == .appScreen, composition == .fullScreen {
            self = PlaceholderLayout(fullScreen: size, slope: slope, bottomInset: screenBottomInset)
            return
        }
        let whole = CGSize(width: max(size.width, 0), height: max(size.height, 0))
        let frame: CGRect = insets.frame(in: whole)
        let originX: CGFloat = frame.minX
        let originY: CGFloat = frame.minY
        let width = frame.width
        let height = frame.height
        let metrics = SceneLayoutMetrics.metrics(for: canvas)
        let shortSide = min(width, height)
        let radians = slope.degrees * .pi / 180
        let figure = shortSide * metrics.figureSize
        let drawn = figure * SceneLayoutMetrics.figureHeight

        // 两端各留半个小人宽，u = 0 与 u = 1 处的小人都不出画布（任何容器宽高比都成立）。
        let startX = max(width * metrics.slopeStartX, figure / 2)
        let endX = min(width * metrics.slopeEndX, width - figure / 2)
        let baseline = height * metrics.baselineY
        let nominalSpan = max(endX - startX, 0)
        // 坡顶上方要放得下一个小人和边距；放不下就缩短坡长，角度保持参数给的值。The room is the drawn figure's, to the top of its
        // hair at the top of a step (`figureHeadroom`), so the head stays under the top margin on every slope. The top is the
        // high end: the right one on an uphill, the left one on a downhill.
        let availableRise = max(baseline - height * metrics.topMarginY - drawn * SceneLayoutMetrics.figureHeadroom, 0)
        let slopeTangent = tan(radians)
        let span = Self.span(nominal: nominalSpan, availableRise: availableRise, tangent: slopeTangent)
        let rises: (start: CGFloat, end: CGFloat) = Self.rises(span: span, tangent: slopeTangent)

        self.size = whole
        self.canvas = canvas
        self.composition = .framed
        self.slopeRadians = radians
        self.groundStart = CGPoint(x: originX + startX, y: originY + baseline - rises.start)
        self.groundEnd = CGPoint(x: originX + startX + span, y: originY + baseline - rises.end)
        self.figureSize = figure
        self.figureHeight = drawn
        self.sceneMidX = originX + width / 2
        self.sideChangeX = originX + width / 2
        self.weatherCenter = CGPoint(x: originX + width * metrics.weatherCenterX, y: originY + height * metrics.weatherCenterY)
        self.weatherSize = shortSide * metrics.weatherSize
        self.figureCenter = CGPoint(x: originX + width * metrics.figureCenterX, y: originY + height * metrics.figureCenterY)
        self.figureFrom = 0
        self.figureTo = 1
    }

    /// The app screen's full-screen composition (`SceneLayoutMetrics.FullScreen`): the scene is laid out over the whole screen,
    /// from fractions of its width and height with bounds, so every size from 375 x 667 to 440 x 956 pt keeps its clearances.
    private init(fullScreen size: CGSize, slope: SlopeTier, bottomInset: CGFloat) {
        typealias Metrics = SceneLayoutMetrics.FullScreen
        let width: CGFloat = max(size.width, 0)
        let height: CGFloat = max(size.height, 0)
        let radians: Double = slope.degrees * .pi / 180
        // The child's drawn height: a fraction of the height, or of the width on a screen that is wide for its height.
        let child: CGFloat = min(CGFloat(Metrics.childHeight) * height, CGFloat(Metrics.childHeightOfWidth) * width)
        let box: CGFloat = child / CGFloat(SceneLayoutMetrics.figureHeight)
        let margin = CGFloat(Metrics.sideMargin)
        // The ground's low end: its share of the height, the bottom kept free, and the room over the foot for the Notebook's handle
        // (`Metrics.groundRoom`; the foot's top from the inset and fixed metrics, so it is known before the first frame).
        let inset: Double = bottomInset.isFinite ? max(Double(bottomInset), 0) : 0
        let footTop: CGFloat = CGFloat(Metrics.footTop(height: Double(height), bottomInset: inset))
        let overFoot: CGFloat = max(footTop - CGFloat(Metrics.groundRoom), 0)
        let baseline: CGFloat = min(height * CGFloat(Metrics.groundY), max(height - CGFloat(Metrics.bottomFree), 0), overFoot)
        // The road, narrowed where a body's furthest frame would come within the margin of an edge.
        // The line's slope keeps the prototype's span; the figure walks its inner part (see `figureFrom`).
        let startX: CGFloat = max(width * CGFloat(Metrics.roadStartX), margin)
        let endX: CGFloat = min(width * CGFloat(Metrics.roadEndX), width - margin)
        let nominalSpan: CGFloat = max(endX - startX, 0)
        // The grown-up's hair at the top of a step is the highest the figure reaches (`figureHeadroom`): the slope's top (the high
        // end, the left one on a downhill) leaves room for it under `topClearY`, and a steeper slope is shortened, at its angle.
        let top: CGFloat = height * CGFloat(Metrics.topClearY)
        let availableRise: CGFloat = max(baseline - top - child * CGFloat(Metrics.headroom), 0)
        let tangent: Double = tan(radians)
        let span: CGFloat = Self.span(nominal: nominalSpan, availableRise: availableRise, tangent: tangent)
        let rises: (start: CGFloat, end: CGFloat) = Self.rises(span: span, tangent: tangent)
        // The sky's piece: its sun is `sunWidth` pt wide on a 402-pt screen, less where its top would rise into the sentence's block.
        let reachUp: CGFloat = CGFloat(Metrics.weatherY - Metrics.topClearY) * height
        let sun: CGFloat = min(CGFloat(Metrics.sunWidthOfWidth) * width, 2 * reachUp)
        let weather: CGFloat = sun / WatercolorSky.sunWidth

        self.size = CGSize(width: width, height: height)
        self.canvas = .appScreen
        self.composition = .fullScreen
        self.slopeRadians = radians
        self.groundStart = CGPoint(x: startX, y: baseline - rises.start)
        self.groundEnd = CGPoint(x: startX + span, y: baseline - rises.end)
        self.figureSize = box
        self.figureHeight = child
        self.sceneMidX = width / 2
        self.sideChangeX = width * CGFloat(Metrics.sideChangeX)
        self.weatherCenter = CGPoint(x: width * CGFloat(Metrics.weatherX), y: height * CGFloat(Metrics.weatherY))
        self.weatherSize = weather
        self.figureCenter = CGPoint(x: width / 2, y: height / 2)
        // The figure's range: from where its furthest frame behind it keeps the margin to where the one ahead does, on the line.
        let lineEnd: CGFloat = startX + span
        let walkFrom: CGFloat = max(startX, margin + CGFloat(Metrics.reachBehind) * child)
        let walkTo: CGFloat = min(lineEnd, width - margin - CGFloat(Metrics.reachAhead) * child)
        let share: (CGFloat) -> CGFloat = { x in span > 0 ? min(max((x - startX) / span, 0), 1) : 0 }
        let from: CGFloat = share(walkFrom)
        self.figureFrom = from
        self.figureTo = max(share(walkTo), from)
    }

    /// The y the hill wash begins at: 0 (the whole canvas) in every composition but the full-screen one, where it is the highest
    /// point of the ground line less a little room, so the wash keeps its proportions (the hill is a band, not the whole screen).
    var hillTop: CGFloat {
        guard composition == .fullScreen else { return 0 }
        return max(min(groundStart.y, groundEnd.y) - 24, 0)
    }

    /// 圆形族只画小人与天气，不画坡（规格 10.6「accessoryCircular：小人头像 + 天气符号」）。
    var showsGround: Bool { canvas != .accessoryCircular }

    /// 坡线上路径参数 u（钳到 [0, 1]）处的点。
    func groundPoint(at u: Double) -> CGPoint {
        let t = figureFrom + (figureTo - figureFrom) * CGFloat(Self.unit(u))
        return CGPoint(
            x: groundStart.x + (groundEnd.x - groundStart.x) * t,
            y: groundStart.y + (groundEnd.y - groundStart.y) * t
        )
    }

    /// 小人外框：脚底中点踩在 u 处；圆形族忽略 u。
    func figureFrame(at u: Double) -> CGRect {
        guard showsGround else {
            return CGRect(
                x: figureCenter.x - figureSize / 2, y: figureCenter.y - figureSize / 2,
                width: figureSize, height: figureSize
            )
        }
        let foot = groundPoint(at: u)
        return CGRect(x: foot.x - figureSize / 2, y: foot.y - figureSize, width: figureSize, height: figureSize)
    }

    /// Where the sky's piece is painted while the figure stands at u: the weather place while the figure's ground point lies in
    /// the left half of the scene (or on its middle), its mirror image about the scene's middle once the figure has passed it (the
    /// full-screen composition changes sides at `sideChangeX` instead of the middle).
    /// The family without a ground (the circular one) keeps the weather place: its figure does not move.
    func weatherPlace(figureAt u: Double) -> WeatherPlace {
        // A figure on the middle itself (Home's u = 0.5, within rounding) counts as not past it.
        guard showsGround, groundPoint(at: u).x - sideChangeX > 1e-6 else { return weatherPlace(side: 1) }
        return weatherPlace(side: -1)
    }

    /// The weather place on `side`: 1 the weather place itself, −1 its mirror image about the scene's middle. What the sky's
    /// piece does between the two (`WeatherPlaceDissolve`) is a dissolve of the pieces drawn at each, never a slide.
    func weatherPlace(side: CGFloat) -> WeatherPlace {
        guard side < 0 else { return WeatherPlace(center: weatherCenter, side: 1) }
        return WeatherPlace(center: CGPoint(x: 2 * sceneMidX - weatherCenter.x, y: weatherCenter.y), side: -1)
    }

    /// 整条地面折线：左侧平地 → 坡 → 右侧平台，两端铺满画布宽。
    var groundPolyline: [CGPoint] {
        [
            CGPoint(x: 0, y: groundStart.y),
            groundStart,
            groundEnd,
            CGPoint(x: size.width, y: groundEnd.y),
        ]
    }

    /// The ground line with a landing under a figure standing at `point` (the drawn widget's, `SceneDrawnLanding`, 2 December
    /// 2026): from x `from` to `to` the straight line through `point` at `slope` (dy/dx, y down; 0, level, the only kind until
    /// 4 December 2026), easing into the line over `join` on each side (a smoothstep of the blend, so the line meets the landing
    /// without a corner), and the line as `groundPolyline` draws it beyond. The joins are sampled every `step` points; nothing
    /// moves where the line already runs through `point` at `slope` (on level ground with a level landing, or on the slope's
    /// straight part with the slope's own gradient, `figureShear`).
    func groundPolyline(
        landingAt point: CGPoint, from: CGFloat, to: CGFloat, join: CGFloat, slope: CGFloat = 0, step: CGFloat = 2
    ) -> [CGPoint] {
        let line: [CGPoint] = groundPolyline
        let width: CGFloat = size.width
        guard from <= to, join >= 0, step > 0, width > 0 else { return line }
        let start: CGFloat = max(from - join, 0)
        let end: CGFloat = min(to + join, width)
        guard start < end else { return line }
        var xs: [CGFloat] = line.map(\.x).filter { $0 < start || $0 > end }
        var x: CGFloat = start
        while x < end {
            xs.append(x)
            x += step
        }
        xs += [end, min(max(from, start), end), min(max(to, start), end)]
        let ordered: [CGFloat] = Array(Set(xs)).sorted()
        return ordered.map { (x: CGFloat) -> CGPoint in
            let original: CGFloat = Self.height(of: line, at: x)
            let target: CGFloat = point.y + slope * (x - point.x)
            let share: CGFloat = Self.landingShare(x, from: from, to: to, join: join)
            return CGPoint(x: x, y: original + (target - original) * share)
        }
    }

    /// 1 on the landing, easing (smoothstep) to 0 over `join` on each side of it.
    private static func landingShare(_ x: CGFloat, from: CGFloat, to: CGFloat, join: CGFloat) -> CGFloat {
        if x >= from && x <= to { return 1 }
        guard join > 0 else { return 0 }
        let distance: CGFloat = x < from ? from - x : x - to
        let t: CGFloat = min(max(1 - distance / join, 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// The polyline's height at `x` (its first point's to the left of it, its last one's to the right).
    private static func height(of line: [CGPoint], at x: CGFloat) -> CGFloat {
        guard let first = line.first, let last = line.last else { return 0 }
        if x <= first.x { return first.y }
        for (a, b) in zip(line, line.dropFirst()) where x <= b.x {
            let run: CGFloat = b.x - a.x
            return run > 0 ? a.y + (b.y - a.y) * (x - a.x) / run : b.y
        }
        return last.y
    }

    /// The unit vector along the road towards u = 1: up an uphill, down a downhill (沿坡向上的单位向量 on a rising road).
    var slopeDirection: SceneDirection {
        SceneDirection(dx: CGFloat(cos(slopeRadians)), dy: CGFloat(-sin(slopeRadians)))
    }

    /// 垂直于坡线、指向坡面以上（天空一侧）的单位向量。
    var upNormal: SceneDirection {
        SceneDirection(dx: CGFloat(-sin(slopeRadians)), dy: CGFloat(-cos(slopeRadians)))
    }

    /// 投影虚线：从 u 到 û，抬离坡线一点，免得压在坡线上。
    func projectionSegment(from u: Double, to projected: Double) -> (start: CGPoint, end: CGPoint) {
        let lift = SceneLayoutMetrics.projectionLift
        return (
            Self.offset(groundPoint(at: u), by: upNormal, distance: lift),
            Self.offset(groundPoint(at: projected), by: upNormal, distance: lift)
        )
    }

    /// 专注计时细线：从 u₀ 沿坡向前，长度 = max(u₀→u₁ 的坡长, 最短长度)，放在坡线下方；
    /// 向前超出坡顶时整段往回挪，终点不越过坡顶。 (The road's end at u = 1: its top on an uphill, its foot on a downhill.)
    func trackSegment(from u0: Double, to u1: Double) -> (start: CGPoint, end: CGPoint) {
        let direction = slopeDirection
        let a = groundPoint(at: u0)
        let b = groundPoint(at: max(u0, u1))
        let natural = hypot(b.x - a.x, b.y - a.y)
        let length = max(natural, figureSize * SceneLayoutMetrics.trackMinLengthFraction)
        let slopeLength = hypot(groundEnd.x - groundStart.x, groundEnd.y - groundStart.y)
        let startAlong = min(hypot(a.x - groundStart.x, a.y - groundStart.y), max(slopeLength - length, 0))
        let start = Self.offset(groundStart, by: direction, distance: startAlong)
        let end = Self.offset(start, by: direction, distance: length)
        let down = SceneDirection(dx: -upNormal.dx, dy: -upNormal.dy)
        let gap = figureSize * SceneLayoutMetrics.trackOffsetFraction
        return (Self.offset(start, by: down, distance: gap), Self.offset(end, by: down, distance: gap))
    }

    /// The road's span: `nominal`, shortened where its high end would rise more than `availableRise` over its low end at an angle
    /// whose tangent is `tangent` (either sign: a downhill's high end is its left end). Level ground keeps the nominal span.
    static func span(nominal: CGFloat, availableRise: CGFloat, tangent: Double) -> CGFloat {
        let steepness: Double = abs(tangent)
        return steepness > 1e-9 ? min(nominal, availableRise / CGFloat(steepness)) : nominal
    }

    /// How far each end of a road `span` long at an angle whose tangent is `tangent` rises over the baseline: the low end not at
    /// all, the high end by the span times the tangent's size. An uphill (or level ground) rises at its right end (u = 1), a
    /// downhill at its left end (u = 0), so the low end stands on the baseline whatever the slope.
    static func rises(span: CGFloat, tangent: Double) -> (start: CGFloat, end: CGFloat) {
        tangent < 0 ? (span * CGFloat(-tangent), 0) : (0, span * CGFloat(tangent))
    }

    /// The ground line's lowest point (the greater y of its two ends): the left end on an uphill, the right end on a downhill.
    var groundLowY: CGFloat { max(groundStart.y, groundEnd.y) }

    // MARK: - 私有

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    private static func offset(_ point: CGPoint, by vector: SceneDirection, distance: CGFloat) -> CGPoint {
        CGPoint(x: point.x + vector.dx * distance, y: point.y + vector.dy * distance)
    }
}

/// A direction in the scene, as a unit vector (`CGVector` without CoreGraphics: Foundation has none off the Mac).
struct SceneDirection: Sendable, Equatable {
    let dx: CGFloat
    let dy: CGFloat
}

/// Where the sky's piece (the sun or the moon, the cloud, the rain) is painted (`PlaceholderLayout.weatherPlace(figureAt:)`).
struct WeatherPlace: Sendable, Equatable {
    /// The centre of the piece.
    let center: CGPoint
    /// 1 at the weather place (the right of the picture), −1 at its mirror image: what lies beside the centre (the cloud that
    /// covers half the sun, the shadow's direction) is mirrored with it.
    let side: CGFloat
}
