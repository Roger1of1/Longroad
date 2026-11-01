import CoreGraphics
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// 渲染协议的选择与上下文解析；外加一条快照式冒烟：每个尺寸族 × 深浅两色都能按容器尺寸画出来，且同一参数两次渲染像素相同。
@Suite("渲染协议选择")
@MainActor
struct SceneRendererSelectionTests {

    @Test("Every family draws with the watercolor renderer (D-UI-13); the placeholder is its fallback; the art is in the package")
    func everyCanvasSelectsWatercolor() {
        for canvas in SceneCanvas.allCases {
            #expect(SceneRendererRegistry.kind(for: canvas) == .watercolor)
        }
        #expect(WatercolorRenderer().kind == .watercolor)
        #expect(PlaceholderRenderer().kind == .placeholder)
        #expect(SceneRendererKind.allCases == [.placeholder, .watercolor])
        #expect(WatercolorArt.isAvailable, "the watercolor art is missing from the package's resources")
    }

    @Test("组件不做肢体动画、app 满屏做；Reduce Motion 一律关掉，其余字段原样")
    func contextResolution() {
        let timer = SceneFocusTimer(kind: .reading, interval: referenceDate...minutes(40), travel: nil)
        let widget = SceneRenderContext.widget(.systemSmall, focusTimer: timer)
        #expect(widget.animatesLimbs == false)
        #expect(widget.resolved(reduceMotion: false) == widget)

        let app = SceneRenderContext.appScreen(focusTimer: timer)
        #expect(app.canvas == .appScreen)
        #expect(app.animatesLimbs)
        #expect(app.resolved(reduceMotion: false).animatesLimbs)

        let calm = app.resolved(reduceMotion: true)
        #expect(calm.animatesLimbs == false)
        #expect(calm.canvas == app.canvas)
        #expect(calm.focusTimer == timer)
        #expect(calm.layers == app.layers)
        #expect(calm.monochrome == app.monochrome)
    }

    @Test("渲染器：appScreen + animatesLimbs 时由自身驱动（context 标志）；Reduce Motion 下 resolved 后不驱动；组件不驱动")
    func placeholderDrivesItsOwnClock() {
        let walking = SceneFocusTimer(
            kind: .walking, interval: referenceDate...minutes(5),
            travel: SceneFocusTimer.Travel(interval: referenceDate...minutes(5), from: 0.2, to: 0.3)
        )
        let app = SceneRenderContext.appScreen(focusTimer: walking)
        #expect(WatercolorRenderer.drivesLimbClock(in: app.resolved(reduceMotion: false)))
        #expect(WatercolorRenderer.drivesLimbClock(in: app.resolved(reduceMotion: true)) == false)
        #expect(PlaceholderRenderer.drivesLimbClock(in: app.resolved(reduceMotion: false)))
        #expect(PlaceholderRenderer.drivesLimbClock(in: app.resolved(reduceMotion: true)) == false)
        for canvas in SceneCanvas.allCases {
            let widget = SceneRenderContext.widget(canvas, focusTimer: walking)
            #expect(PlaceholderRenderer.drivesLimbClock(in: widget.resolved(reduceMotion: false)) == false, "\(canvas)")
        }

        // 屏幕给的相位恒 0（R-P6-6）：起伏来自渲染器自己的时钟，不来自参数。
        let parameters = SceneSamples.parameters(posture: .walking, keyframePhase: 0)
        let at = Date(timeIntervalSinceReferenceDate: 1_000.25)
        let phase = LimbClock.phase(at: at, posture: parameters.posture, spirit: parameters.spirit)
        let driven = PlaceholderFigureStyle(parameters: parameters, animatesLimbs: true, limbPhase: phase)
        #expect(driven.bobOffset < 0, "走路 0.25 相位处在起伏的最高点")
        #expect(PlaceholderFigureStyle(parameters: parameters, animatesLimbs: true).bobOffset == 0, "参数相位 0 本身不动")
        // Reduce Motion / 组件：即便给了相位也一帧不动。
        #expect(PlaceholderFigureStyle(parameters: parameters, animatesLimbs: false, limbPhase: phase)
            == PlaceholderFigureStyle(parameters: parameters, animatesLimbs: false))
    }

    @Test("锁屏两族永远单色；主屏族只在调用方要求时单色")
    func monochromeByCanvas() {
        for canvas in SceneCanvas.allCases {
            #expect(SceneRenderContext.widget(canvas).drawsMonochrome == canvas.isAccessory)
            #expect(SceneRenderContext.widget(canvas, monochrome: true).drawsMonochrome)
        }
    }

    /// 两次渲染逐字节比对时允许的最大通道差。ImageRenderer 的抗锯齿边缘在两次渲染之间会差 1 个最低位（2026-09-23 实测：
    /// 并行跑渲染测试时约 1/7 的概率，差异只在坡线与小人的描边边缘、几十个字节、最大差 1；偶发失败的来源），
    /// 这不是「另一张画」。参数不同画出的差异是几十到上百（姿态、位置、天气都改大片像素），2 的容差分得开两者。
    private static let renderJitterTolerance = 2

    @Test("冒烟：每个尺寸族 × 深浅两色按参考尺寸渲出图，同一参数两次渲染像素相同（容抗锯齿 1 LSB 抖动）")
    func rendersEveryCanvasDeterministically() throws {
        let parameters = SceneSamples.parameters(slope: .uphill, weather: .rain, bodyTier: 4, posture: .walking)
        for canvas in SceneCanvas.allCases {
            for scheme in [ColorScheme.light, .dark] {
                // One render first, thrown away: the SDK of Xcode 27.1 loads an SF Symbol the first time a process draws it, and
                // ImageRenderer does not wait, so the first circular accessory came out without its figure while every later render
                // matched to the byte (Xcode Cloud build 3, 1 November 2026). What this checks is that our drawing is the same twice.
                _ = Self.render(parameters, canvas: canvas, scheme: scheme)
                let first = try #require(Self.render(parameters, canvas: canvas, scheme: scheme))
                let second = try #require(Self.render(parameters, canvas: canvas, scheme: scheme))
                #expect(first.width == Int(canvas.referenceSize.width * 2))
                #expect(first.height == Int(canvas.referenceSize.height * 2))
                let delta = try #require(Self.maxChannelDelta(first, second), "\(canvas) \(scheme) 取不到像素")
                // On a failure, say where the renders differ and whether a third render matches the second.
                var detail = ""
                if delta > Self.renderJitterTolerance, let third = Self.render(parameters, canvas: canvas, scheme: scheme) {
                    let againDelta: String = Self.maxChannelDelta(second, third).map(String.init) ?? "?"
                    detail = "; first vs second: \(Self.differenceSummary(first, second)); a third render differs from the second by \(againDelta)"
                }
                #expect(delta <= Self.renderJitterTolerance, "\(canvas) \(scheme) 两次渲染不同（最大通道差 \(delta)）\(detail)")
            }
        }
    }

    @Test("冒烟的容差分得开「另一张画」：姿态不同的两次渲染差得远超容差")
    func toleranceStillSeparatesDifferentPictures() throws {
        let walking = SceneSamples.parameters(slope: .uphill, weather: .rain, bodyTier: 4, posture: .walking)
        let reading = SceneSamples.parameters(slope: .uphill, weather: .rain, bodyTier: 4, posture: .reading)
        let a = try #require(Self.render(walking, canvas: .systemSmall, scheme: .light))
        let b = try #require(Self.render(reading, canvas: .systemSmall, scheme: .light))
        let delta = try #require(Self.maxChannelDelta(a, b))
        #expect(delta > Self.renderJitterTolerance * 10)
    }

    // MARK: - 辅助

    private static func render(_ parameters: SceneParameters, canvas: SceneCanvas, scheme: ColorScheme) -> CGImage? {
        let view = SceneView(parameters: parameters, context: .widget(canvas))
            .frame(width: canvas.referenceSize.width, height: canvas.referenceSize.height)
            .environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.cgImage
    }

    /// Where two renders of one size differ, for a failure message: how many pixels differ and their bounding box in pixels.
    private static func differenceSummary(_ a: CGImage, _ b: CGImage) -> String {
        guard a.width == b.width, a.height == b.height, a.bytesPerRow == b.bytesPerRow,
              let lhs = a.dataProvider?.data as Data?, let rhs = b.dataProvider?.data as Data?, lhs.count == rhs.count else {
            return "no comparable pixel data"
        }
        let left: [UInt8] = Array(lhs)
        let right: [UInt8] = Array(rhs)
        let bytesPerPixel: Int = max(1, a.bitsPerPixel / 8)
        var count = 0
        var minX = Int.max, minY = Int.max, maxX = -1, maxY = -1
        for y in 0..<a.height {
            for x in 0..<a.width {
                let offset: Int = y * a.bytesPerRow + x * bytesPerPixel
                guard offset + bytesPerPixel <= left.count else { continue }
                if left[offset..<(offset + bytesPerPixel)] != right[offset..<(offset + bytesPerPixel)] {
                    count += 1
                    minX = min(minX, x)
                    minY = min(minY, y)
                    maxX = max(maxX, x)
                    maxY = max(maxY, y)
                }
            }
        }
        guard count > 0 else { return "no differing pixels" }
        return "\(count) differing pixels in x \(minX)...\(maxX), y \(minY)...\(maxY) of \(a.width) × \(a.height)"
    }

    /// 两张同尺寸图逐字节的最大差；尺寸或行宽不同、取不到数据为 nil。
    private static func maxChannelDelta(_ a: CGImage, _ b: CGImage) -> Int? {
        guard a.width == b.width, a.height == b.height, a.bytesPerRow == b.bytesPerRow,
              let lhs = a.dataProvider?.data as Data?, let rhs = b.dataProvider?.data as Data?, lhs.count == rhs.count else {
            return nil
        }
        if lhs == rhs { return 0 }
        return zip(lhs, rhs).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) }
    }
}
