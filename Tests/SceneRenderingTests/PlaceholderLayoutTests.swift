import CoreGraphics
import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// 占位几何：坡度按真实屏幕角度、位置沿坡线、投影终点在 û、一切都在画布里。
@Suite("占位几何")
struct PlaceholderLayoutTests {

    private static let slopedCanvases = SceneCanvas.allCases.filter { $0 != .accessoryCircular }

    private static func layout(_ canvas: SceneCanvas, _ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(size: canvas.referenceSize, canvas: canvas, slope: slope)
    }

    @Test("坡线角度逐档等于 SlopeTier.degrees（放不下时缩坡长不改角度），四档可分辨")
    func slopeAngleIsHonest() {
        for canvas in Self.slopedCanvases {
            var angles: [Double] = []
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, slope)
                let dx = layout.groundEnd.x - layout.groundStart.x
                let rise = layout.groundStart.y - layout.groundEnd.y
                let degrees = atan2(rise, dx) * 180 / .pi
                #expect(isApproximatelyEqual(degrees, slope.degrees, tolerance: 1e-9), "\(canvas) \(slope)")
                #expect(dx > 0)
                angles.append(degrees)
            }
            #expect(angles == angles.sorted())
            #expect(Set(angles).count == SlopeTier.allCases.count)
        }
    }

    @Test("位置沿坡线单调，u = 0 / 1 落在坡两端，越界钳住；小人脚踩在坡上")
    func positionFollowsSlope() {
        for canvas in Self.slopedCanvases {
            let layout = Self.layout(canvas, .uphill)
            #expect(isApproximatelyEqual(layout.groundPoint(at: 0), layout.groundStart, tolerance: 1e-9))
            #expect(isApproximatelyEqual(layout.groundPoint(at: 1), layout.groundEnd, tolerance: 1e-9))
            #expect(layout.groundPoint(at: -0.5) == layout.groundPoint(at: 0))
            #expect(layout.groundPoint(at: 1.5) == layout.groundPoint(at: 1))
            let xs = stride(from: 0.0, through: 1.0, by: 0.1).map { layout.groundPoint(at: $0).x }
            #expect(xs == xs.sorted())
            let frame = layout.figureFrame(at: 0.37)
            let foot = layout.groundPoint(at: 0.37)
            #expect(isApproximatelyEqual(CGPoint(x: frame.midX, y: frame.maxY), foot, tolerance: 1e-9))
        }
    }

    @Test("任何尺寸族、任何坡度，小人与天气在 u 两端都不出画布")
    func everythingFitsTheCanvas() {
        for canvas in SceneCanvas.allCases {
            for slope in SlopeTier.allCases {
                let layout = Self.layout(canvas, slope)
                let bounds = CGRect(origin: .zero, size: canvas.referenceSize).insetBy(dx: -0.5, dy: -0.5)
                for u in [0.0, 1.0] {
                    #expect(bounds.contains(layout.figureFrame(at: u)), "\(canvas) \(slope) u=\(u)")
                }
                let half = layout.weatherSize / 2
                let weather = CGRect(x: layout.weatherCenter.x - half, y: layout.weatherCenter.y - half, width: half * 2, height: half * 2)
                #expect(bounds.contains(weather), "\(canvas) 天气")
            }
        }
    }

    @Test("投影虚线从 u 到 û，平行抬离坡线")
    func projectionEndsAtProjectedPosition() {
        let layout = Self.layout(.systemMedium, .steep)
        let segment = layout.projectionSegment(from: 0.3, to: 0.72)
        let lift = CGVector(dx: segment.start.x - layout.groundPoint(at: 0.3).x, dy: segment.start.y - layout.groundPoint(at: 0.3).y)
        let end = CGPoint(x: segment.end.x - lift.dx, y: segment.end.y - lift.dy)
        #expect(isApproximatelyEqual(end, layout.groundPoint(at: 0.72), tolerance: 1e-9))
        #expect(lift.dy < 0)
    }

    @Test("计时细线：走得短也有最短长度，走得长就是整段路，终点不越过坡顶")
    func timerTrack() {
        let layout = Self.layout(.systemSmall, .gentle)
        let minimum = layout.figureSize * SceneTheme.Placeholder.trackMinLengthFraction
        let short = layout.trackSegment(from: 0.4, to: 0.41)
        #expect(isApproximatelyEqual(hypot(short.end.x - short.start.x, short.end.y - short.start.y), minimum, tolerance: 1e-9))

        let long = layout.trackSegment(from: 0.1, to: 0.9)
        let a = layout.groundPoint(at: 0.1)
        let b = layout.groundPoint(at: 0.9)
        #expect(isApproximatelyEqual(hypot(long.end.x - long.start.x, long.end.y - long.start.y), hypot(b.x - a.x, b.y - a.y), tolerance: 1e-9))

        let atTop = layout.trackSegment(from: 1, to: 1)
        #expect(atTop.end.x <= layout.groundEnd.x + layout.figureSize)
        #expect(atTop.start.x < layout.groundEnd.x)
    }

    @Test("Layout insets (D-UI-14 P1): the scene laid out in the inset rect, the canvas and the ground line whole; zero changes nothing")
    func layoutInsets() {
        let size = CGSize(width: 386, height: 428)
        let plain = PlaceholderLayout(size: size, canvas: .appScreen, slope: .gentle)
        #expect(PlaceholderLayout(size: size, canvas: .appScreen, slope: .gentle, insets: .zero) == plain)

        let insets = SceneLayoutInsets(top: 22.0 / 428, leading: 16.0 / 386, bottom: 16.0 / 428, trailing: 16.0 / 386)
        let layout = PlaceholderLayout(size: size, canvas: .appScreen, slope: .gentle, insets: insets)
        let rect = CGRect(x: 16, y: 22, width: 354, height: 390)
        // The same scene as on a 354 x 390 canvas, moved to (16, 22).
        let inner = PlaceholderLayout(size: rect.size, canvas: .appScreen, slope: .gentle)
        func moved(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x + rect.minX, y: point.y + rect.minY) }
        #expect(layout.size == size)
        #expect(isApproximatelyEqual(layout.groundStart, moved(inner.groundStart), tolerance: 1e-6))
        #expect(isApproximatelyEqual(layout.groundEnd, moved(inner.groundEnd), tolerance: 1e-6))
        #expect(isApproximatelyEqual(layout.weatherCenter, moved(inner.weatherCenter), tolerance: 1e-6))
        #expect(isApproximatelyEqual(Double(layout.figureSize), Double(inner.figureSize), tolerance: 1e-6))
        #expect(isApproximatelyEqual(Double(layout.weatherSize), Double(inner.weatherSize), tolerance: 1e-6))
        for u in [0.0, 0.5, 1.0] {
            #expect(rect.insetBy(dx: -1e-6, dy: -1e-6).contains(layout.figureFrame(at: u)), "the figure stays in the inset rect at u = \(u)")
        }
        // The ground line still runs to both edges of the whole canvas (the wash edge cuts its ends).
        #expect(layout.groundPolyline.first?.x == 0 && layout.groundPolyline.last?.x == size.width)
    }

    @Test("零尺寸容器不产生 NaN")
    func degenerateSize() {
        let layout = PlaceholderLayout(size: .zero, canvas: .systemSmall, slope: .steep)
        let point = layout.groundPoint(at: 0.5)
        #expect(point.x.isFinite && point.y.isFinite)
        #expect(layout.figureFrame(at: 0.5).width == 0)
    }
}
