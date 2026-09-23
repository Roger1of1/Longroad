import CoreGraphics
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// 渲染协议的选择与上下文解析；外加一条快照式冒烟：每个尺寸族 × 深浅两色都能按容器尺寸画出来，且同一参数两次渲染像素相同。
@Suite("渲染协议选择")
@MainActor
struct SceneRendererSelectionTests {

    @Test("每个尺寸族现在都选占位渲染器（替换点只有 SceneRendererRegistry 一处）")
    func everyCanvasSelectsPlaceholder() {
        for canvas in SceneCanvas.allCases {
            #expect(SceneRendererRegistry.kind(for: canvas) == .placeholder)
        }
        #expect(PlaceholderRenderer().kind == .placeholder)
        #expect(SceneRendererKind.allCases == [.placeholder])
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

    @Test("锁屏两族永远单色；主屏族只在调用方要求时单色")
    func monochromeByCanvas() {
        for canvas in SceneCanvas.allCases {
            #expect(SceneRenderContext.widget(canvas).drawsMonochrome == canvas.isAccessory)
            #expect(SceneRenderContext.widget(canvas, monochrome: true).drawsMonochrome)
        }
    }

    @Test("冒烟：每个尺寸族 × 深浅两色按参考尺寸渲出图，同一参数两次渲染像素相同")
    func rendersEveryCanvasDeterministically() throws {
        let parameters = SceneSamples.parameters(slope: .uphill, weather: .rain, bodyTier: 4, posture: .walking)
        for canvas in SceneCanvas.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let first = try #require(Self.render(parameters, canvas: canvas, scheme: scheme))
                let second = try #require(Self.render(parameters, canvas: canvas, scheme: scheme))
                #expect(first.width == Int(canvas.referenceSize.width * 2))
                #expect(first.height == Int(canvas.referenceSize.height * 2))
                #expect(Self.pixels(first) == Self.pixels(second), "\(canvas) \(scheme) 两次渲染不同")
            }
        }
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

    private static func pixels(_ image: CGImage) -> Data? {
        image.dataProvider?.data as Data?
    }
}
