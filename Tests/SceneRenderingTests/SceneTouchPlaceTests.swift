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

    /// How high he stands, in the units of the drawn people.
    private static func tall(_ name: String, _ clips: HomeScreenWidgets.Clips) -> Double? { clips.tall(name).map { $0 / clips.pxPerUnit } }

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
                            parameters: parameters, canvas: canvas, size: size, body: Self.body(clip, clips), tall: Self.tall(name, clips)
                        ))
                        let ink: [CGRect] = HomeScreenWidgets.ink(name, of: clips, on: layout, at: u)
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

    /// Where a finger's touch covers him with a piece of the backdrop, on which he looks at us (`DrawnFigureLooks` in WidgetCore, whose box
    /// this is worked out from in the widget).
    @Test("The piece that covers him holds every pixel of his tiles, on whole pixels of the screen, bent with him to the slope, and is never wider than high; no more of the picture than it needs")
    func covered() throws {
        let clips = try #require(HomeScreenWidgets.clips)
        let unit: Double = clips.pxPerUnit
        for (canvas, size) in HomeScreenWidgets.sizes {
            // A phone of three pixels a point, and one of two (none of today's; the widget's previews).
            for screen in [3.0, 2.0] {
                for slope in SlopeTier.allCases {
                    let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
                    for step in 0...10 {
                        let u = Double(step) / 10
                        let parameters: SceneParameters = HomeScreenWidgets.picture(slope: slope, position: u)
                        for age in ["child", "middle", "old"] {
                            for posture in ["Walk", "Stand", "Seat"] {
                                let tiles = try [posture.lowercased(), "face" + posture].map { try #require(clips.clips["\(age).\($0)"], "\(age) \($0)") }
                                func most(_ value: (HomeScreenWidgets.Clips.Clip) -> Int) -> Double { Double(tiles.map(value).max() ?? 0) / unit }
                                let room = SceneTouchPlace.Room(
                                    left: -most { $0.originPx[0] }, right: most { $0.widthPx - $0.originPx[0] }, over: most { $0.originPx[1] },
                                    under: most { $0.heightPx - $0.originPx[1] }
                                )
                                // His face straight on a hill, and slanted as before for a tester who asks for it.
                                let tall: Double = try #require(clips.tall(age + ".stand")) / unit
                                for height in [tall, nil] {
                                    let frame: CGRect = SceneTouchPlace.frame(
                                        of: room, tall: height, parameters: parameters, canvas: canvas, size: size, displayScale: screen
                                    )
                                    let what = "\(age) \(posture) on \(canvas) \(size.width) at \(screen), \(slope), u = \(u), \(height ?? 0) tall: \(frame)"
                                    for edge in [frame.minX, frame.minY, frame.maxX, frame.maxY] {
                                        #expect(abs(edge * screen - (edge * screen).rounded()) < 1e-6, "\(what)")
                                    }
                                    #expect(frame.width <= frame.height + 1e-9, "\(what)")

                                    // Each tile as the picture lays it: its box's corner on the nearest whole pixel, then bent about his feet.
                                    let foot: CGPoint = layout.groundPoint(at: u)
                                    let pixel: CGFloat = layout.figureHeight / 1168 / CGFloat(unit)
                                    let bend = SceneFigureBend(gradient: layout.figureShear, tall: height.map { CGFloat($0 * unit) * pixel })
                                    var all = CGRect.null
                                    for tile in tiles {
                                        let drawn = CGRect(
                                            x: CGFloat(-tile.originPx[0]) * pixel, y: CGFloat(-tile.originPx[1]) * pixel,
                                            width: CGFloat(tile.widthPx) * pixel, height: CGFloat(tile.heightPx) * pixel
                                        )
                                        for shift in [-0.5 / CGFloat(screen), 0.5 / CGFloat(screen)] {
                                            all = all.union(bend.bounds(of: drawn.offsetBy(dx: shift, dy: shift)).offsetBy(dx: foot.x, dy: foot.y))
                                        }
                                    }
                                    #expect(frame.minX <= all.minX && frame.minY <= all.minY, "\(what) for \(all)")
                                    #expect(frame.maxX >= all.maxX && frame.maxY >= all.maxY, "\(what) for \(all)")
                                    let spare: CGFloat = 2.01 / CGFloat(screen)
                                    #expect(frame.width <= all.width + 2 * spare && frame.height <= max(all.height + 2 * spare, frame.width) + 1e-9, "\(what)")
                                }
                            }
                        }
                    }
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

        let clips = try #require(HomeScreenWidgets.clips)
        let small: [CGSize] = HomeScreenWidgets.sizes.filter { $0.0 == .systemSmall }.map { $0.1 }
        #expect(!small.isEmpty)
        for size in small {
            let position: Double = SceneLivingStand.position(canvas: .systemSmall, slope: .care, size: size)
            let parameters: SceneParameters = HomeScreenWidgets.picture(slope: .care, position: position)
            for name in ["old.walk", "old.stand", "old.seat"] {
                let clip = try #require(clips.clips[name], "\(name)")
                let place = try #require(SceneTouchPlace(
                    parameters: parameters, canvas: .systemSmall, size: size, body: Self.body(clip, clips), tall: Self.tall(name, clips)
                ))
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
