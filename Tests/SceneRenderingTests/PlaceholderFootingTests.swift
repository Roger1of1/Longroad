import CoreGraphics
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// 占位小人的脚踩在坡线上（各尺寸族、五种姿态、线稿与否）：渲染出小人层，找小人外框横向范围内最低的可见像素，
/// 与坡线在 u 处的高度比。线稿态原先下半身渐隐到全透明，最低可见像素停在半身处，小人看起来悬在坡线上方（占位的缺陷，
/// 阶段 3 收尾修正）。
///
/// 「可见」= 不透明度 > 0.15（线稿态小人整体 0.55，下半身再淡也要过这一线）。容差 5% 小人高：SF Symbol 的图像边界在字形
/// 之外还留一点边，宿主 macOS 与 iOS 的字形也略有出入；悬空的旧画法差 30%–40%。
@MainActor
@Suite("占位小人的脚踩在坡线上")
struct PlaceholderFootingTests {

    private static let scale: CGFloat = 2
    private static let visibleAlpha: UInt8 = 38
    private static let toleranceFraction: CGFloat = 0.05

    private func parameters(posture: Posture, sketch: Bool) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0,
            sketch: sketch ? [.figureSketch] : [], figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version
        )
    }

    @Test(
        "有坡的四个尺寸族 × 五种姿态 × 线稿与否：最低可见像素落在坡线上（± 5% 小人高）",
        arguments: [SceneCanvas.systemSmall, .systemMedium, .accessoryRectangular, .appScreen]
    )
    func feetRestOnGround(canvas: SceneCanvas) throws {
        let size = canvas.referenceSize
        let layout = PlaceholderLayout(size: size, canvas: canvas, slope: .gentle)
        let frame = layout.figureFrame(at: 0.4)
        let groundY = layout.groundPoint(at: 0.4).y
        for posture in Posture.allCases {
            for sketch in [false, true] {
                let view = SceneView(parameters: parameters(posture: posture, sketch: sketch), context: .widget(canvas, layers: .figure))
                    .frame(width: size.width, height: size.height)
                let renderer = ImageRenderer(content: view)
                renderer.scale = Self.scale
                let image = try #require(renderer.cgImage)
                let lowest = try #require(Self.lowestVisibleRow(in: image, xRange: frame.minX...frame.maxX), "\(canvas) \(posture) 画不出小人")
                let gap = groundY - lowest
                #expect(
                    abs(gap) <= frame.height * Self.toleranceFraction,
                    "\(canvas) \(posture) 线稿 \(sketch)：脚底比坡线高 \(gap) pt（小人高 \(frame.height) pt）"
                )
            }
        }
    }

    /// 横向 `xRange`（pt）内最低一行不透明度过线的像素（pt，自顶向下）。
    private static func lowestVisibleRow(in image: CGImage, xRange: ClosedRange<CGFloat>) -> CGFloat? {
        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        let first = max(Int(xRange.lowerBound * scale), 0)
        let last = min(Int(xRange.upperBound * scale), width - 1)
        guard first <= last else { return nil }
        for row in stride(from: height - 1, through: 0, by: -1) {
            for x in first...last where pixels[(row * width + x) * 4 + 3] > visibleAlpha {
                return CGFloat(row) / scale
            }
        }
        return nil
    }
}
