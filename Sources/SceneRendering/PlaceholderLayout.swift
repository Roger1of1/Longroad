import CoreGraphics
import Foundation
import SceneEngine

/// 占位画面的几何（纯函数，测试直接断言）：坡线按 `SlopeTier.degrees` 的**真实屏幕角度**画，放不下时缩短坡长而不改角度；
/// 小人脚踩在坡线上路径参数 u 处；投影终点在 û 处。圆形族没有坡，小人放在固定中心。
///
/// 坐标系是 SwiftUI 的（原点左上、y 向下），坡从左下往右上升（规格 10.8「坡本身是画面的主对角线（左下到右上）」）。
///
/// `insets` (`SceneLayoutInsets`, zero by default) lays the slope, the figure and the weather out in a rect inside the canvas,
/// while `size` stays the whole canvas: the sky and the hill fill it and the ground line runs to both of its edges
/// (`groundPolyline`). Home's picture painted on the page uses it (D-UI-14 P1); with zero insets nothing moves.
struct PlaceholderLayout: Sendable, Equatable {
    let size: CGSize
    let canvas: SceneCanvas
    /// 坡角（弧度，屏幕视角）。
    let slopeRadians: Double
    /// u = 0 与 u = 1 两点。
    let groundStart: CGPoint
    let groundEnd: CGPoint
    /// 小人外框边长。
    let figureSize: CGFloat
    let weatherCenter: CGPoint
    let weatherSize: CGFloat
    private let figureCenter: CGPoint

    init(size: CGSize, canvas: SceneCanvas, slope: SlopeTier, insets: SceneLayoutInsets = .zero) {
        let whole = CGSize(width: max(size.width, 0), height: max(size.height, 0))
        let frame: CGRect = insets.frame(in: whole)
        let originX: CGFloat = frame.minX
        let originY: CGFloat = frame.minY
        let width = frame.width
        let height = frame.height
        let metrics = SceneTheme.Placeholder.metrics(for: canvas)
        let shortSide = min(width, height)
        let radians = slope.degrees * .pi / 180
        let figure = shortSide * metrics.figureSize

        // 两端各留半个小人宽，u = 0 与 u = 1 处的小人都不出画布（任何容器宽高比都成立）。
        let startX = max(width * metrics.slopeStartX, figure / 2)
        let endX = min(width * metrics.slopeEndX, width - figure / 2)
        let baseline = height * metrics.baselineY
        let nominalSpan = max(endX - startX, 0)
        // 坡顶上方要放得下一个小人和边距；放不下就缩短坡长，角度保持参数给的值。
        let availableRise = max(baseline - height * metrics.topMarginY - figure, 0)
        let slopeTangent = tan(radians)
        let span = slopeTangent > 1e-9 ? min(nominalSpan, availableRise / slopeTangent) : nominalSpan

        self.size = whole
        self.canvas = canvas
        self.slopeRadians = radians
        self.groundStart = CGPoint(x: originX + startX, y: originY + baseline)
        self.groundEnd = CGPoint(x: originX + startX + span, y: originY + baseline - span * slopeTangent)
        self.figureSize = figure
        self.weatherCenter = CGPoint(x: originX + width * metrics.weatherCenterX, y: originY + height * metrics.weatherCenterY)
        self.weatherSize = shortSide * metrics.weatherSize
        self.figureCenter = CGPoint(x: originX + width * metrics.figureCenterX, y: originY + height * metrics.figureCenterY)
    }

    /// 圆形族只画小人与天气，不画坡（规格 10.6「accessoryCircular：小人头像 + 天气符号」）。
    var showsGround: Bool { canvas != .accessoryCircular }

    /// 坡线上路径参数 u（钳到 [0, 1]）处的点。
    func groundPoint(at u: Double) -> CGPoint {
        let t = Self.unit(u)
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

    /// 整条地面折线：左侧平地 → 坡 → 右侧平台，两端铺满画布宽。
    var groundPolyline: [CGPoint] {
        [
            CGPoint(x: 0, y: groundStart.y),
            groundStart,
            groundEnd,
            CGPoint(x: size.width, y: groundEnd.y),
        ]
    }

    /// 沿坡向上的单位向量。
    var slopeDirection: CGVector {
        CGVector(dx: cos(slopeRadians), dy: -sin(slopeRadians))
    }

    /// 垂直于坡线、指向坡面以上（天空一侧）的单位向量。
    var upNormal: CGVector {
        CGVector(dx: -sin(slopeRadians), dy: -cos(slopeRadians))
    }

    /// 投影虚线：从 u 到 û，抬离坡线一点，免得压在坡线上。
    func projectionSegment(from u: Double, to projected: Double) -> (start: CGPoint, end: CGPoint) {
        let lift = SceneTheme.Placeholder.projectionLift
        return (
            Self.offset(groundPoint(at: u), by: upNormal, distance: lift),
            Self.offset(groundPoint(at: projected), by: upNormal, distance: lift)
        )
    }

    /// 专注计时细线：从 u₀ 沿坡向前，长度 = max(u₀→u₁ 的坡长, 最短长度)，放在坡线下方；
    /// 向前超出坡顶时整段往回挪，终点不越过坡顶。
    func trackSegment(from u0: Double, to u1: Double) -> (start: CGPoint, end: CGPoint) {
        let direction = slopeDirection
        let a = groundPoint(at: u0)
        let b = groundPoint(at: max(u0, u1))
        let natural = hypot(b.x - a.x, b.y - a.y)
        let length = max(natural, figureSize * SceneTheme.Placeholder.trackMinLengthFraction)
        let slopeLength = hypot(groundEnd.x - groundStart.x, groundEnd.y - groundStart.y)
        let startAlong = min(hypot(a.x - groundStart.x, a.y - groundStart.y), max(slopeLength - length, 0))
        let start = Self.offset(groundStart, by: direction, distance: startAlong)
        let end = Self.offset(start, by: direction, distance: length)
        let down = CGVector(dx: -upNormal.dx, dy: -upNormal.dy)
        let gap = figureSize * SceneTheme.Placeholder.trackOffsetFraction
        return (Self.offset(start, by: down, distance: gap), Self.offset(end, by: down, distance: gap))
    }

    // MARK: - 私有

    private static func unit(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    private static func offset(_ point: CGPoint, by vector: CGVector, distance: CGFloat) -> CGPoint {
        CGPoint(x: point.x + vector.dx * distance, y: point.y + vector.dy * distance)
    }
}
