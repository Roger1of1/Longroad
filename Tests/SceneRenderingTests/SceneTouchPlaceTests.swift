import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Where a finger finds him on the living widget and where the three pencil strokes answer it (`SceneTouchPlace`), in every film of every age,
/// on every size and slope, at the place on the road where he always is (`SceneLivingStand`).
@Suite("A touch on the living widget")
struct SceneTouchPlaceTests {

    /// His drawing in the film `name` as the widget hands it over (`DrawnFilmPicture.outline`).
    private static func body(_ name: String, _ film: HomeScreenWidgets.Film) -> [SceneTouchPlace.Column] {
        guard let tops = film.channels[name]?.tops else { return [] }
        return tops.heights.enumerated().map { index, height in
            let left: Double = Double(tops.from + index * tops.column)
            let right: Double = left + Double(tops.column)
            return SceneTouchPlace.Column(left: left / film.pxPerUnit, right: right / film.pxPerUnit, top: Double(height) / film.pxPerUnit)
        }
    }

    @Test("The strokes stand 5 pt over his hair, whole in the picture, whatever he does; the column holds all of him, is as wide as a finger needs and ends a little under his feet")
    func overHim() throws {
        let film = try #require(HomeScreenWidgets.film)
        let names: [String] = film.channels.filter { $0.value.tops != nil }.keys.sorted()
        #expect(names.count >= 24, "\(names)")
        for (canvas, size) in HomeScreenWidgets.sizes {
            let scale: CGFloat = size.height / 170
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
                let u: Double = SceneLivingStand.position(canvas: canvas, slope: slope, size: size)
                let parameters: SceneParameters = HomeScreenWidgets.picture(slope: slope, position: u)
                for name in names {
                    let place = try #require(SceneTouchPlace(
                        parameters: parameters, canvas: canvas, size: size, body: Self.body(name, film), tall: film.units(name)
                    ))
                    let ink: [CGRect] = HomeScreenWidgets.ink(name, of: film, on: layout, at: u)
                    let seen = "\(name) on \(canvas) \(size.width) \(slope)"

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

    /// tools/widget-sim-check.sh touches the Internal build's touch test at these two places (UITests/WidgetSimCheckTests.swift, `him` and
    /// `beside`, shares of the small picture), where its made-up morning has an old man out walking on a low hill
    /// (Widget/DrawnFigure/TouchTestWidget.swift), at the one place of the picture where he always is. Neither can be imported here, so their
    /// text is read.
    @Test("The simulator check's touches are on him and clear of him, however he holds himself that morning")
    func theSimulatorsTouches() throws {
        let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let check = try String(contentsOf: root.appendingPathComponent("UITests/WidgetSimCheckTests.swift"), encoding: .utf8)
        let widget = try String(contentsOf: root.appendingPathComponent("Widget/DrawnFigure/TouchTestWidget.swift"), encoding: .utf8)
        let him = CGPoint(x: 0.36, y: 0.6)
        let beside = CGPoint(x: 0.8, y: 0.6)
        #expect(check.contains("static let him = CGPoint(x: \(him.x), y: \(him.y))"))
        #expect(check.contains("static let beside = CGPoint(x: \(beside.x), y: \(beside.y))"))
        #expect(widget.contains("slopeTier: .care,") && widget.contains("figureAge: .old,"))

        let film = try #require(HomeScreenWidgets.film)
        let small: [CGSize] = HomeScreenWidgets.sizes.filter { $0.0 == .systemSmall }.map { $0.1 }
        #expect(!small.isEmpty)
        for size in small {
            let position: Double = SceneLivingStand.position(canvas: .systemSmall, slope: .care, size: size)
            let parameters: SceneParameters = HomeScreenWidgets.picture(slope: .care, position: position)
            for name in ["old.walk", "old.walkAnswers", "old.seat", "old.seatAnswers"] {
                let place = try #require(
                    SceneTouchPlace(
                        parameters: parameters, canvas: .systemSmall, size: size, body: Self.body(name, film), tall: film.units(name)
                    ), "\(name)"
                )
                let column: CGRect = place.column
                #expect(column.insetBy(dx: 8, dy: 8).contains(CGPoint(x: him.x * size.width, y: him.y * size.height)), "\(name) \(size): \(column)")
                #expect(beside.x * size.width > column.maxX + 8, "\(name) \(size): \(column)")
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
            let none: [SceneTouchPlace.Column] = [.init(left: -10, right: 10, top: 0)]
            #expect(SceneTouchPlace(parameters: parameters, canvas: .systemMedium, size: size, body: none, tall: 1000) == nil)
            let unit: CGFloat = layout.figureHeight / 1168
            // Slanted from his soles to his hair, and as he is drawn: at 1000 over the ground the slope of one who stands 1250 has just gone.
            for (tall, share) in [(Double?.none, CGFloat(1)), (1250, 0)] {
                let place = try #require(SceneTouchPlace(
                    parameters: parameters, canvas: .systemMedium, size: size, body: ahead, tall: tall
                ))
                let depth: CGFloat = tall == nil ? 1 : 1 - layout.figureShear * 200 / 1000
                let hair: CGFloat = foot.y - 1000 * unit + share * 200 * unit * layout.figureShear
                #expect(abs(place.strokes[1].start.x - (foot.x + 200 * unit / depth)) < 1e-6, "\(slope)")
                #expect(abs(place.strokes[1].start.y - (hair - 5)) < 1e-6, "\(slope)")
            }
        }
    }
}
