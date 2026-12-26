import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The coast behind him in the moving Home Screen widget (25 December 2026, D-UI-27; docs/handoffs/coast-widget.md): the repository's
/// small table (`Widget/Coast/coast-widget.json`) on every size of widget, slope, sky and place on the road. What the pictures look
/// like, how much of the lighthouse is seen over the dunes and the words' contrast on them are held against the art itself
/// (`tools/watercolor-art/render_widget_words.py check`), his soles against the grass by the drawn frames
/// (`tools/widget-bake/tests/test_drawn_clear_of_sky.py`). Foundation only, so it runs on Linux
/// (tools/linux-check/Package.swift.linux).
@Suite("The coast behind him in the moving widget")
struct SceneCoastWidgetTests {

    private static let folder: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Widget/Coast")

    private static let table: SceneCoastTable? = {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("coast-widget.json")) else { return nil }
        return try? SceneCoastTable.read(data)
    }()

    private static func unit(_ layout: PlaceholderLayout) -> CGFloat { layout.figureHeight / 196 * 0.874 }

    /// From how far under its top edge each strip covers all that lies behind it (units), as its picture has it
    /// (tools/coast/tests/test_bake.py, `test_from_where_a_strip_hides_what_is_behind_it`).
    private static let hides: (dunes: CGFloat, path: CGFloat, bank: CGFloat) = (54, 37, 14)

    private static func rows(_ coast: SceneCoastLayout) -> [(name: String, row: SceneCoastLayout.Row)] {
        [("bay", coast.bay), ("dunes", coast.dunes), ("path", coast.path), ("bank", coast.bank)]
    }

    @Test("the repository's small table names every picture in the folder and no other, and has no road of the Recovery page's")
    func files() throws {
        let table: SceneCoastTable = try #require(Self.table)
        let there: [String] = try FileManager.default.contentsOfDirectory(atPath: Self.folder.path).filter { $0 != "coast-widget.json" }
        #expect(table.files == there.sorted() && there.count == 26)
        #expect(table.scale == nil)
    }

    @Test("on every widget the path and the grass lie along the line he walks on, the grass under it wherever he is; the dunes take their share of the slope about him; the bay hangs level from the top edge")
    func lies() throws {
        let table: SceneCoastTable = try #require(Self.table)
        #expect(table.bank.edge > 0, "the grass stands behind him: it may begin nowhere over the line")
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                let unit: CGFloat = Self.unit(layout)
                for step in 0...40 {
                    let position = Double(step) / 40
                    let stand: CGPoint = layout.groundPoint(at: position)
                    let coast = SceneCoastLayout(table: table, layout: layout, position: position)
                    #expect(coast.bay.top == 0 && coast.bay.fall == 0)
                    for x in [0, stand.x, size.width] {
                        let ground: CGFloat = layout.groundY(at: x)
                        #expect(abs(coast.path.topEdge(at: x) - ground - CGFloat(table.path.edge) * unit) < 0.01, "\(size) \(slope) \(x)")
                        #expect(abs(coast.bank.topEdge(at: x) - ground - CGFloat(table.bank.edge) * unit) < 0.01, "\(size) \(slope) \(x)")
                        let dunes: CGFloat = stand.y + CGFloat(table.dunes.lean) * (ground - stand.y) + CGFloat(table.dunes.edge) * unit
                        #expect(abs(coast.dunes.topEdge(at: x) - dunes) < 0.01, "\(size) \(slope) \(x)")
                    }
                }
            }
        }
    }

    @Test("the copies in sight fill the picture from edge to edge and none lies outside it; the bay's are mirrored in turn, wherever its lighthouse stands")
    func fills() throws {
        let table: SceneCoastTable = try #require(Self.table)
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                let towers: [Double] = SceneCoastLighthouse.places(canvas, slope).map(\.share) + [SceneCoastLighthouse.outOfSight]
                for tower in towers {
                    let coast = SceneCoastLayout(table: table, layout: layout, position: 0.5, tower: tower)
                    for (name, row) in Self.rows(coast) {
                        let copies: [SceneCoastLayout.Row.Copy] = row.copiesInSight(across: size.width)
                        let first: CGFloat = try #require(copies.first?.x)
                        let last: CGFloat = try #require(copies.last?.x)
                        let end: CGFloat = last + row.length + SceneCoastLayout.Row.overlap
                        #expect(first <= 0 && end >= size.width, "\(name) on \(size) \(slope): from \(first) to \(end)")
                        #expect(copies.allSatisfy { $0.x < size.width && $0.x + row.length + SceneCoastLayout.Row.overlap > 0 }, "\(name)")
                        #expect(copies.count <= 3 && Set(copies.map(\.id)).count == copies.count, "\(name): \(copies.count) copies")
                        for (one, next) in zip(copies, copies.dropFirst()) {
                            #expect(abs(next.x - one.x - row.length) < 1e-9 && next.isMirrored == (row.mirrors ? !one.isMirrored : false))
                        }
                        // The same copy as in a picture that moves: the first one begins where the row begins.
                        for copy in copies where !copy.isMirrored {
                            let away: CGFloat = (copy.x - row.start) / row.period
                            #expect(abs(away - away.rounded()) < 1e-6, "\(name)")
                        }
                    }
                }
            }
        }
    }

    @Test("under every layer the picture runs on: the grass to its foot, the path under the grass, the dunes and the bay behind what stands before them")
    func runsOn() throws {
        let table: SceneCoastTable = try #require(Self.table)
        for (canvas, size) in SceneLineBandTests.sizes {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                let unit: CGFloat = Self.unit(layout)
                for step in 0...20 {
                    let coast = SceneCoastLayout(table: table, layout: layout, position: Double(step) / 20)
                    for part in 0...20 {
                        let x: CGFloat = size.width * CGFloat(part) / 20
                        let dunes: CGFloat = coast.dunes.topEdge(at: x) + Self.hides.dunes * unit
                        let path: CGFloat = coast.path.topEdge(at: x) + Self.hides.path * unit
                        let grass: CGFloat = coast.bank.topEdge(at: x) + Self.hides.bank * unit
                        #expect(coast.bank.topEdge(at: x) + coast.bank.depth + coast.bank.deep >= size.height, "\(size) \(slope) \(x)")
                        #expect(coast.path.topEdge(at: x) + coast.path.depth >= grass, "\(size) \(slope) \(x)")
                        #expect(coast.dunes.topEdge(at: x) + coast.dunes.depth + coast.dunes.deep >= path, "\(size) \(slope) \(x)")
                        #expect(coast.bay.depth >= min(dunes, path, size.height), "\(size) \(slope) \(x): the bay ends at \(coast.bay.depth)")
                    }
                }
            }
        }
    }

    // MARK: - The lighthouse

    /// One picture with a lighthouse: where it stands, and what is there beside it.
    private struct Seen: CustomStringConvertible {
        let canvas: SceneCanvas
        let size: CGSize
        let slope: SlopeTier
        let u: Double
        let weather: Weather?
        let isRunning: Bool
        let layout: PlaceholderLayout
        let coast: SceneCoastLayout
        let places: SceneLinePlaces
        let tower: Double

        var description: String {
            "\(canvas) \(size) \(slope) u = \(u) \(weather.map { "\($0)" } ?? "no sky")\(isRunning ? ", running" : ""), the lighthouse at \(tower)"
        }
    }

    /// Every size, slope and sky, he on his feet or in a run, each a walk along the road in forty steps.
    private static func walks(_ canvas: SceneCanvas) throws -> [[Seen]] {
        let table: SceneCoastTable = try #require(Self.table)
        var all: [[Seen]] = []
        for (family, size) in SceneLineBandTests.sizes where family == canvas {
            for slope in SlopeTier.allCases {
                let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope)
                for weather in [Weather.clear, .cloudy, .rain, nil] {
                    for isRunning in [false, true] {
                        var walk: [Seen] = []
                        for step in 0...40 {
                            let u = Double(step) / 40
                            let parameters = SceneLinePlacesTests.picture(
                                slope: slope, position: u, weather: weather, posture: isRunning ? .running : .walking
                            )
                            walk.append(Seen(
                                canvas: canvas, size: size, slope: slope, u: u, weather: weather, isRunning: isRunning, layout: layout,
                                coast: SceneCoastLayout(table: table, behind: parameters, in: layout),
                                places: try #require(SceneLinePlaces(parameters: parameters, canvas: canvas, size: size)),
                                tower: SceneCoastLighthouse.place(in: layout, of: parameters, table: table)
                            ))
                        }
                        all.append(walk)
                    }
                }
            }
        }
        return all
    }

    @Test("the lighthouse touches neither him, nor the sky's piece wherever the sun sinks to, nor a word at rest or after a touch, and stands whole in the picture or not at all", arguments: [SceneCanvas.systemSmall, .systemMedium])
    func lighthouse(canvas: SceneCanvas) throws {
        let table: SceneCoastTable = try #require(Self.table)
        for seen in try Self.walks(canvas).joined() {
            let unit: CGFloat = Self.unit(seen.layout)
            // Where the picture draws it: in every copy of the bay in sight, a mirrored copy's from its other end.
            let columns: [(x: CGFloat, isMirrored: Bool)] = seen.coast.bay.copiesInSight(across: seen.size.width).map { copy in
                let along: CGFloat = CGFloat(table.bayPlace.tower) * unit
                return (copy.isMirrored ? copy.x + seen.coast.bay.length - along : copy.x + along, copy.isMirrored)
            }
            let own: CGFloat = seen.size.width * CGFloat(seen.tower)
            guard seen.tower != SceneCoastLighthouse.outOfSight else {
                #expect(columns.allSatisfy { $0.x > seen.size.width + 17 * unit || $0.x < -17 * unit || $0.isMirrored }, "\(seen): \(columns)")
                continue
            }
            #expect(columns.contains { !$0.isMirrored && abs($0.x - own) < 1e-6 }, "\(seen): \(columns)")
            // 97 units of the art over the sea's horizon to its cap, 35 to its foot, 18 to a side.
            let sea: CGFloat = CGFloat(table.bayPlace.horizon) * unit
            let paint = CGRect(x: own - 17.7 * unit, y: sea - 97 * unit, width: 34.2 * unit, height: 62 * unit)
            let box: CGRect = SceneCoastLighthouse.box(at: seen.tower, on: seen.coast, in: seen.layout, table: table)
            let isAcross: Bool = box.minX <= paint.minX && paint.maxX <= box.maxX + 0.01
            #expect(isAcross && box.minY <= paint.minY && paint.maxY <= box.maxY, "\(seen): \(paint) in \(box)")
            #expect(paint.minX >= 0 && paint.maxX <= seen.size.width, "\(seen): \(paint)")
            for column in SceneLinePlacesTests.ink(seen.isRunning ? .runner : .walker, on: seen.layout, at: seen.u) {
                #expect(!column.insetBy(dx: -1.9, dy: -1.9).intersects(paint), "\(seen): \(paint) and his ink at \(column)")
            }
            let place: WeatherPlace = seen.layout.weatherPlaceOverGrass(figureAt: seen.u)
            for piece in seen.weather.map({ WatercolorSky.pieces($0, in: seen.layout, at: place) }) ?? [] {
                let sunk: CGFloat = piece.art == .sun ? SceneGeometry.sunDrop * seen.layout.weatherSize : 0
                for drop in [0, sunk / 2, sunk] {
                    #expect(!piece.paint.offsetBy(dx: 0, dy: drop).insetBy(dx: -1.9, dy: -1.9).intersects(paint), "\(seen): \(paint) and \(piece.art)")
                }
            }
            var words: [CGRect] = [seen.places.words, seen.places.answer, seen.places.recovery.room]
            if let energy = seen.places.energy { words.append(energy.room) }
            if seen.places.hint == .under, let band = SceneLineBand(canvas: canvas, size: seen.size) { words.append(SceneLinePlaces.under(band)) }
            for word in words {
                #expect(!word.insetBy(dx: -1.9, dy: -1.9).intersects(paint), "\(seen): \(paint) and a word in \(word)")
            }
        }
    }

    @Test("it stays where it is while the day's steps move him: along a whole road it stands in at most three places, and it is there on most of it", arguments: [SceneCanvas.systemSmall, .systemMedium])
    func lighthouseStays(canvas: SceneCanvas) throws {
        for walk in try Self.walks(canvas) {
            let places: [Double] = walk.map(\.tower)
            let changes: Int = zip(places, places.dropFirst()).count { $0 != $1 }
            let known: [Double] = SceneCoastLighthouse.places(canvas, walk[0].slope).map(\.share) + [SceneCoastLighthouse.outOfSight]
            #expect(places.allSatisfy(known.contains), "\(walk[0]): \(places)")
            // Two places, and the step or two between them where he hides both.
            #expect(changes <= 4, "\(walk[0]): \(places)")
            let seen: Int = places.count { $0 != SceneCoastLighthouse.outOfSight }
            #expect(seen >= 30, "\(walk[0]): seen at \(seen) of 41 places")
        }
    }
}
