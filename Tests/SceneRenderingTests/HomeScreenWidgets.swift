import Foundation
import SceneEngine
@testable import SceneRendering

/// What the tests of the Home Screen widgets' picture share: every size of widget, a day's parameters, his ink, and the widget's own film
/// as its table has it. Foundation only, so it is read off the Mac too (`tools/linux-check/Package.swift.linux`).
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

    /// His ink on the picture, whichever frame and whichever of the three is shown: the measured outline (`SceneFigureRoom.Outline`), each
    /// column from its top down to the ground under it, bent to the slope (`SceneFigureBend`) as the smallest and as the tallest is.
    static func ink(_ outline: SceneFigureRoom.Outline, on layout: PlaceholderLayout, at u: Double) -> [CGRect] {
        let foot: CGPoint = layout.groundPoint(at: u)
        let height: CGFloat = layout.figureHeight
        let width: CGFloat = SceneFigureRoom.Outline.column * height
        return [SceneFigureRoom.smallest, SceneFigureRoom.tallest].flatMap { tall -> [CGRect] in
            let bend = SceneFigureBend(gradient: layout.figureShear, tall: tall * height)
            return outline.tops.enumerated().map { index, top in
                let x: CGFloat = (outline.start + CGFloat(index) * SceneFigureRoom.Outline.column) * height
                return bend.bounds(of: CGRect(x: x, y: -top * height, width: width, height: top * height)).offsetBy(dx: foot.x, dy: foot.y)
            }
        }
    }

    // MARK: - The widget's own film

    /// What a picture needs of `Widget/DrawnFigure/drawn-film.json`: how large the pictures of each film of each age are, and how high he comes
    /// over the ground in the posture he mostly has there, column by column, in pixels (3 a point on a widget 170 pt high) from the point he
    /// stands on.
    struct Film: Decodable {
        struct Channel: Decodable {
            struct Tops: Decodable {
                let from: Int
                let column: Int
                let heights: [Int]
            }
            let tops: Tops?
            let widthPx: Int
            let heightPx: Int
            /// The point he stands on, from the tile's corner.
            let originPx: [Int]
        }
        struct Age: Decodable {
            /// How high he stands, in units of the drawn people.
            let tall: Double
            let channels: [String: Channel]
        }
        let pxPerUnit: Double
        let scale: Double
        let ages: [String: Age]

        /// Every film of every age, by its name ("old.walk").
        var channels: [String: Channel] {
            ages.reduce(into: [:]) { all, age in
                for (name, channel) in age.value.channels { all[age.key + "." + name] = channel }
            }
        }

        /// How high he stands whose film `name` is ("old.walk", or only "old"), in pixels.
        func tall(_ name: String) -> Double? { ages[String(name.prefix { $0 != "." })].map { $0.tall * pxPerUnit } }

        /// The same in units of the drawn people.
        func units(_ name: String) -> Double? { tall(name).map { $0 / pxPerUnit } }
    }

    /// The widget's own film; for a trial, the one in the file the environment variable LONGROAD_DRAWN_FILM names (as in
    /// `DrawnFilmBakedTests`).
    static let film: Film? = {
        let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let named: URL? = ProcessInfo.processInfo.environment["LONGROAD_DRAWN_FILM"].map { URL(fileURLWithPath: $0) }
        let file: URL = named ?? root.appendingPathComponent("Widget/DrawnFigure/drawn-film.json")
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(Film.self, from: data)
    }()

    /// His ink in the film `name` on the picture of `layout` where he stands at `u`, in the posture he mostly has there: each column from its
    /// top down to the ground under it, bent to the slope as the widget bends him (`SceneFigureBend`).
    static func ink(_ name: String, of film: Film, on layout: PlaceholderLayout, at u: Double) -> [CGRect] {
        guard let tops = film.channels[name]?.tops else { return [] }
        let foot: CGPoint = layout.groundPoint(at: u)
        let (pixel, bend) = drawn(name, of: film, on: layout)
        let width: CGFloat = CGFloat(tops.column) * pixel
        return tops.heights.enumerated().compactMap { index, height in
            guard height > 0 else { return nil }
            let x: CGFloat = CGFloat(tops.from + index * tops.column) * pixel
            let top: CGFloat = CGFloat(height) * pixel
            return bend.bounds(of: CGRect(x: x, y: -top, width: width, height: top)).offsetBy(dx: foot.x, dy: foot.y)
        }
    }

    /// Where the pictures of the film `name` lie there, bent: none of them has ink outside it, whatever he does.
    static func tile(_ name: String, of film: Film, on layout: PlaceholderLayout, at u: Double) -> CGRect? {
        guard let channel = film.channels[name], channel.originPx.count == 2 else { return nil }
        let foot: CGPoint = layout.groundPoint(at: u)
        let (pixel, bend) = drawn(name, of: film, on: layout)
        let corner = CGPoint(x: -CGFloat(channel.originPx[0]) * pixel, y: -CGFloat(channel.originPx[1]) * pixel)
        let size = CGSize(width: CGFloat(channel.widthPx) * pixel, height: CGFloat(channel.heightPx) * pixel)
        return bend.bounds(of: CGRect(origin: corner, size: size)).offsetBy(dx: foot.x, dy: foot.y)
    }

    /// A pixel of the film's pictures in points there, and the bend he stands on the road with.
    private static func drawn(_ name: String, of film: Film, on layout: PlaceholderLayout) -> (pixel: CGFloat, bend: SceneFigureBend) {
        let pixel: CGFloat = layout.size.height / 170 / CGFloat(film.scale)
        return (pixel, SceneFigureBend(gradient: layout.figureShear, tall: film.tall(name).map { CGFloat($0) * pixel }))
    }
}
