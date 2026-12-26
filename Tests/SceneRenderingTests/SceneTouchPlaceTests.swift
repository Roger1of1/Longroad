import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Where a finger finds him on the living widget and where the three pencil strokes answer it (`SceneTouchPlace`), over every posture he is
/// held in, of every age, on every size, slope and place on the road.
@Suite("A touch on the living widget")
struct SceneTouchPlaceTests {

    /// One posture's drawing as the widget hands it over (`DrawnFigurePicture.outline`).
    private static func body(_ clip: HomeScreenWidgets.Clips.Clip, _ clips: HomeScreenWidgets.Clips) -> [SceneTouchPlace.Column] {
        clip.tops.heights.enumerated().map { index, height in
            let left: Double = Double(clip.tops.from + index * clip.tops.column)
            let right: Double = left + Double(clip.tops.column)
            return SceneTouchPlace.Column(
                left: left / clips.pxPerUnit, right: right / clips.pxPerUnit, top: Double(height) / clips.pxPerUnit
            )
        }
    }

    @Test("The strokes stand 5 pt over his hair, whole in the picture, wherever and however he is; the column holds all of him, is as wide as a finger needs and ends a little under his feet")
    func overHim() throws {
        let clips = try #require(HomeScreenWidgets.clips)
        let held: [String] = clips.clips.keys.filter { name in
            ["stand", "seat", "sleep"].contains(name.split(separator: ".").last.map(String.init) ?? "")
        }
        #expect(held.count >= 8, "\(held)")
        for (canvas, size) in HomeScreenWidgets.sizes {
            let scale: CGFloat = size.height / 170
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
                for step in 0...10 {
                    let u = Double(step) / 10
                    let parameters: SceneParameters = HomeScreenWidgets.picture(slope: slope, position: u)
                    for name in held {
                        let clip = try #require(clips.clips[name])
                        let place = try #require(SceneTouchPlace(
                            parameters: parameters, canvas: canvas, size: size, body: Self.body(clip, clips)
                        ))
                        let ink: [CGRect] = HomeScreenWidgets.ink(clip, scale: clips.scale, on: layout, at: u)
                        let seen = "\(name) on \(canvas) \(size.width) \(slope) u = \(u)"

                        #expect(place.strokes.count == 3 && place.strokeWidth > 0, "\(seen)")
                        let whole = CGRect(origin: .zero, size: size).insetBy(dx: place.strokeWidth / 2, dy: place.strokeWidth / 2)
                        for stroke in place.strokes {
                            #expect(whole.contains(stroke.start) && whole.contains(stroke.end), "\(seen): \(stroke)")
                            let line = CGRect(
                                x: min(stroke.start.x, stroke.end.x), y: stroke.end.y, width: abs(stroke.end.x - stroke.start.x),
                                height: stroke.start.y - stroke.end.y
                            ).insetBy(dx: -1.5 * scale, dy: -1.5 * scale)
                            #expect(!ink.contains { $0.intersects(line) }, "\(seen): \(stroke) in his hair")
                        }
                        let hair: CGFloat = ink.map(\.minY).min() ?? 0
                        let over: CGFloat = hair - place.strokes[1].start.y
                        #expect(over >= 3.9 * scale && over <= 5.5 * scale, "\(seen): \(over) pt over his hair")

                        let him: CGRect = ink.dropFirst().reduce(ink[0]) { $0.union($1) }
                        #expect(place.column.minX <= max(him.minX, 0) + 1e-6 && place.column.maxX >= min(him.maxX, size.width) - 1e-6, "\(seen)")
                        #expect(place.column.width >= 44 && place.column.minY == 0, "\(seen): \(place.column)")
                        let foot: CGFloat = layout.groundPoint(at: u).y
                        #expect(place.column.maxY > foot && place.column.maxY <= size.height, "\(seen): \(place.column)")
                    }
                }
            }
        }
    }

    @Test("On a slope the strokes move with his hair, which the picture bends about his feet; a drawing without ink has none")
    func onASlope() throws {
        // A head ahead of his feet, and a low back behind them.
        let ahead: [SceneTouchPlace.Column] = [.init(left: -300, right: 150, top: 500), .init(left: 150, right: 250, top: 1000)]
        let size = CGSize(width: 364, height: 170)
        for slope in SlopeTier.allCases {
            let layout = PlaceholderLayout(size: size, canvas: .systemMedium, slope: slope, composition: .living)
            let foot: CGPoint = layout.groundPoint(at: 0.5)
            let parameters: SceneParameters = HomeScreenWidgets.picture(slope: slope, position: 0.5)
            let place = try #require(SceneTouchPlace(parameters: parameters, canvas: .systemMedium, size: size, body: ahead))
            let none: [SceneTouchPlace.Column] = [.init(left: -10, right: 10, top: 0)]
            #expect(SceneTouchPlace(parameters: parameters, canvas: .systemMedium, size: size, body: none) == nil)
            let unit: CGFloat = layout.figureHeight / 1168
            let hair: CGFloat = foot.y - 1000 * unit + 200 * unit * layout.figureShear
            #expect(abs(place.strokes[1].start.x - (foot.x + 200 * unit)) < 1e-6, "\(slope)")
            #expect(abs(place.strokes[1].start.y - (hair - 5)) < 1e-6, "\(slope)")
        }
    }
}
