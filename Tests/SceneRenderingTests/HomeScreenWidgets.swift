import Foundation
import SceneEngine
@testable import SceneRendering

/// What the tests of the Home Screen widgets' picture share: every size of widget, a day's parameters, his ink, and the widget's own table
/// of clips. Foundation only, so it is read off the Mac too (`tools/linux-check/Package.swift.linux`).
enum HomeScreenWidgets {

    /// The Home Screen widgets' sizes on every iPhone Longroad runs on (Apple's Human Interface Guidelines, "Widgets").
    static let sizes: [(canvas: SceneCanvas, size: CGSize)] = {
        let small: [CGFloat] = [170, 169, 159, 158, 155, 148, 141]
        let medium: [(CGFloat, CGFloat)] = [(364, 170), (360, 169), (348, 157), (338, 158), (329, 155), (321, 148), (292, 141)]
        return small.map { (.systemSmall, CGSize(width: $0, height: $0)) }
            + medium.map { (.systemMedium, CGSize(width: $0.0, height: $0.1)) }
    }()

    static func picture(
        slope: SlopeTier, position: Double, weather: Weather? = .clear, posture: Posture = .walking, sketch: SketchFlags = []
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    /// His ink on the picture, whichever frame is shown: the measured outline (`SceneFigureRoom.Outline`), each column from its top down
    /// to the ground under it, which bends him to the slope.
    static func ink(_ outline: SceneFigureRoom.Outline, on layout: PlaceholderLayout, at u: Double) -> [CGRect] {
        let foot: CGPoint = layout.groundPoint(at: u)
        let height: CGFloat = layout.figureHeight
        let width: CGFloat = SceneFigureRoom.Outline.column * height
        return outline.tops.enumerated().map { index, top in
            let x: CGFloat = foot.x + (outline.start + CGFloat(index) * SceneFigureRoom.Outline.column) * height
            let ground: CGFloat = min(layout.groundY(at: x), layout.groundY(at: x + width))
            return CGRect(x: x, y: ground - top * height, width: width, height: top * height)
        }
    }

    // MARK: - The widget's own clips

    /// What a picture needs of `Widget/DrawnFigure/drawn-clips.json`: how high every clip reaches over the ground, column by column, over
    /// all its pictures, in pixels (3 a point on a widget 170 pt high) from the point he stands on.
    struct Clips: Decodable {
        struct Clip: Decodable {
            struct Tops: Decodable {
                let from: Int
                let column: Int
                let heights: [Int]
            }
            let from: String
            let tops: Tops
            let widthPx: Int
            let heightPx: Int
            /// The point he stands on, from the tile's corner.
            let originPx: [Int]
        }
        let pxPerUnit: Double
        let scale: Double
        let clips: [String: Clip]
    }

    static let clips: Clips? = {
        let file: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Widget/DrawnFigure/drawn-clips.json")
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Clips.self, from: data)
    }()

    /// A clip's ink on the picture of `layout` where he stands at `u`, over all its pictures: each column from its top down to the ground
    /// under it.
    static func ink(_ clip: Clips.Clip, scale: Double, on layout: PlaceholderLayout, at u: Double) -> [CGRect] {
        let foot: CGPoint = layout.groundPoint(at: u)
        let pixel: CGFloat = layout.size.height / 170 / CGFloat(scale)
        let width: CGFloat = CGFloat(clip.tops.column) * pixel
        return clip.tops.heights.enumerated().compactMap { index, height in
            guard height > 0 else { return nil }
            let x: CGFloat = foot.x + CGFloat(clip.tops.from + index * clip.tops.column) * pixel
            let ground: CGFloat = min(layout.groundY(at: x), layout.groundY(at: x + width))
            return CGRect(x: x, y: ground - CGFloat(height) * pixel, width: width, height: CGFloat(height) * pixel)
        }
    }
}
