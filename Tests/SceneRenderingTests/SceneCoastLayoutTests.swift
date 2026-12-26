import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// Where the coast stands (25 December 2026; the plan's section 3.1): the repository's table (`App/Coast/coast.json`), its four layers
/// on every phone and every road, the light they are shown in. What the pictures look like is the probe's
/// (docs/handoffs/coast-scene.md); that nothing of the ground shows through them, its pixels' too. Foundation only, so it runs on
/// Linux (tools/linux-check/Package.swift.linux).
@Suite("The coast: where its layers stand and what light they show")
struct SceneCoastLayoutTests {

    private static let folder: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("App/Coast")

    private static let table: SceneCoastTable? = {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("coast.json")) else { return nil }
        return try? SceneCoastTable.read(data)
    }()

    private static func layout(_ size: CGSize, _ slope: SlopeTier) -> PlaceholderLayout {
        PlaceholderLayout(
            size: size, canvas: .appScreen, slope: slope, composition: .fullScreen,
            screenBottomInset: FullScreenLayoutTests.bottomInset(size)
        )
    }

    private static func strips(_ table: SceneCoastTable) -> [SceneCoastTable.Strip] {
        [table.bay, table.dunes, table.path, table.bank]
    }

    private static func rows(_ coast: SceneCoastLayout) -> [(name: String, row: SceneCoastLayout.Row)] {
        [("bay", coast.bay), ("dunes", coast.dunes), ("path", coast.path), ("bank", coast.bank)]
    }

    @Test("the repository's table names every picture in the folder and no other")
    func files() throws {
        let table: SceneCoastTable = try #require(Self.table)
        let there: [String] = try FileManager.default.contentsOfDirectory(atPath: Self.folder.path).filter { $0 != "coast.json" }
        #expect(table.files == there.sorted() && there.count == 28)
        let scale: SceneCoastTable.Scale = try #require(table.scale)
        #expect(scale.width == 298 && scale.height == 104 && scale.day != scale.night)
        #expect(table.bank.lights["clear"]?.deep.count == 12)
    }

    /// A unit was 0.874 pt, as the sample draws it, until he grew from 196 to 220 pt (26 December 2026, D-UI-30): the coast is drawn to him.
    @Test("on the 402 x 874 pt Home: a unit is 0.981 pt; the path, the dunes and the grass by the walking line, the bay from the screen's top with its lighthouse at 0.84 of the width")
    func home() throws {
        let table: SceneCoastTable = try #require(Self.table)
        let layout: PlaceholderLayout = Self.layout(CGSize(width: 402, height: 874), .steady)
        let coast = SceneCoastLayout(table: table, layout: layout, position: 0.5)
        let unit: CGFloat = 220.0 / 196 * 0.874
        let ground: CGFloat = layout.groundPoint(at: 0.5).y
        #expect(abs(coast.path.topEdge(at: 0) - (ground - 61 * unit)) < 0.01 && abs(coast.path.length - 1380 * unit) < 0.01)
        #expect(abs(coast.dunes.topEdge(at: 0) - (ground - 168 * unit)) < 0.01)
        #expect(abs(coast.bank.topEdge(at: 0) - (ground - 18 * unit)) < 0.01)
        #expect(coast.bay.top == 0 && coast.bay.mirrors && abs(coast.bay.depth - 857 * unit) < 0.01)
        let tower: CGFloat = coast.bay.corner(gone: 0).x + CGFloat(table.bayPlace.tower) * unit
        #expect(abs(tower - 0.84 * 402) < 0.01)
        // The sea's horizon is a little under six tenths of the way down, behind his shoulders: he stands 220 pt tall on the ground line.
        let horizon: Double = coast.twilight.horizon
        #expect(abs(horizon - 0.6178) < 0.001 && horizon * 874 > ground - 220 && horizon * 874 < ground - 100)
        // There the night falls to it, as over the painted sky, and the evening's water has the rest of the screen to go over in.
        #expect(coast.twilight.nightTo == horizon && coast.twilight.nightBand == SceneRenderingConstants.Daylight.nightBand)
        #expect(abs(coast.twilight.rose - (horizon + 0.35 * (1 - horizon))) < 1e-9 && coast.twilight.violet == 1)
        let elsewhere = SceneCoastLayout(table: table, layout: layout, position: 0.5, tower: 0.64)
        #expect(abs(elsewhere.bay.corner(gone: 0).x + CGFloat(table.bayPlace.tower) * unit - 0.64 * 402) < 0.01)
    }

    @Test("the lighthouse begins ahead of him and clear of every drawing of him, wherever he stands along the road, on every phone and road; when the day's steps move him on the bay stays; a header puts it where it says")
    func lighthouse() throws {
        let table: SceneCoastTable = try #require(Self.table)
        let drawn: URL = Self.folder.deletingLastPathComponent().appendingPathComponent("DrawnHome/drawn-home.json")
        let frames: SceneFrameTable = try SceneFrameTable.read(Data(contentsOf: drawn))
        // How far his drawings reach ahead of the point he stands on (the skeleton's units, 1168 to the child's height), and half of the
        // lighthouse's foot (the art's).
        let reaches: [Double] = frames.clips.values.map { (Double($0.width) - $0.originX) / frames.pixelsPerUnit }
        let reach: Double = try #require(reaches.max())
        let half: CGFloat = 18
        for size in FullScreenLayoutTests.screens {
            for slope in SlopeTier.allCases {
                let layout: PlaceholderLayout = Self.layout(size, slope)
                let unit: CGFloat = layout.figureHeight / 196 * 0.874
                for step in 0...20 {
                    let position: Double = Double(step) / 20
                    let coast = SceneCoastLayout(table: table, layout: layout, position: position)
                    let tower: CGFloat = coast.bay.corner(gone: 0).x + CGFloat(table.bayPlace.tower) * unit
                    let ahead: CGFloat = layout.groundPoint(at: position).x + CGFloat(reach) * layout.figureHeight / 1168
                    #expect(tower - half * unit > ahead, "\(size) \(slope) at \(position): the lighthouse at \(tower), he reaches to \(ahead)")
                    #expect(tower >= 0.84 * size.width - 0.01 && tower < size.width, "\(size) \(slope) at \(position)")
                }
                var play = SceneFigurePlay()
                let bays: [SceneCoastLayout.Row] = [0.8, 0.83, 0.97, 0.1].map { position in
                    SceneCoastLayout(table: table, layout: layout, position: position, began: play.began(at: position)).bay
                }
                #expect(bays.allSatisfy { $0 == bays[0] } && bays[0] == SceneCoastLayout(table: table, layout: layout, position: 0.8).bay)
                let header = SceneCoastLayout(table: table, layout: layout, position: 1, tower: 0.64)
                #expect(abs(header.bay.corner(gone: 0).x + CGFloat(table.bayPlace.tower) * unit - 0.64 * size.width) < 0.01)
            }
        }
    }

    @Test("at the top of a page the whole lighthouse stands in the picture with 8 pt of sky over it, the night dims the whole low picture, and the evening's gold lies on a strip of the sea only: on every close-up, road and width")
    func heads() throws {
        let table: SceneCoastTable = try #require(Self.table)
        let closeUps: [SceneComposition] = SceneComposition.allCases.filter { SceneLayoutMetrics.closeUp($0, slope: .steady) != nil }
        #expect(closeUps.count == 6)
        // From six to half past seven, minute by minute.
        let evening: [SceneDaylight] = (1080...1170).map { SceneDaylight(minuteOfDay: Double($0)) }
        for composition in closeUps {
            for slope in SlopeTier.allCases {
                for width in [320, 375, 402, 440] as [CGFloat] {
                    let size = CGSize(width: width, height: CGFloat(SceneLayoutMetrics.CloseUp.height))
                    let layout = PlaceholderLayout(size: size, canvas: .appScreen, slope: slope, composition: composition)
                    let coast = SceneCoastLayout(table: table, layout: layout, position: 0.5, tower: 0.87)
                    let unit: CGFloat = layout.figureHeight / 196 * 0.874
                    let place: String = "\(composition) \(slope) \(width)"
                    #expect(coast.bay.top + CGFloat(table.bayPlace.lantern) * unit >= 7.99 && coast.bay.top <= 0, "\(place)")
                    let foot: CGFloat = coast.bay.top + coast.bay.depth
                    #expect(foot >= min(size.height, coast.dunes.top + coast.dunes.depth), "\(place): the bay ends at \(foot)")
                    let sea: CGFloat = coast.bay.top + CGFloat(table.bayPlace.horizon) * unit
                    #expect(abs(CGFloat(coast.twilight.horizon) * size.height - sea) < 0.01 && sea < size.height, "\(place)")

                    let light: SceneCoastLayout.Twilight = coast.twilight
                    #expect(light.rose > light.horizon && light.violet >= light.rose && light.violet <= 1, "\(place)")
                    #expect(CGFloat(light.violet - light.horizon) * size.height < 30, "\(place): gold and rose down the sea")
                    for now in evening {
                        let stops = now.nightStops(band: light.nightBand)
                        let top: Double = try #require(stops.first).opacity
                        let low: Double = try #require(stops.last).opacity
                        #expect(light.nightTo == 1 && top >= low && top - low < 0.7, "\(place): from \(top) to \(low)")
                    }
                }
            }
        }
    }

    @Test("a layer that lies under the picture's foot is out of sight: a page's header may show the sky alone")
    func sight() throws {
        let whole: Data = try Data(contentsOf: Self.folder.appendingPathComponent("coast.json"))
        let text: String = try #require(String(data: whole, encoding: .utf8))
        let layout: PlaceholderLayout = Self.layout(CGSize(width: 402, height: 874), .steady)
        let home = SceneCoastLayout(table: try #require(Self.table), layout: layout, position: 0.5)
        #expect(Self.rows(home).allSatisfy { $0.row.isInSight })
        let sunk: SceneCoastTable = try SceneCoastTable.read(Data(text.replacingOccurrences(of: "\"edge\": -168", with: "\"edge\": 900").utf8))
        let under = SceneCoastLayout(table: sunk, layout: layout, position: 0.5)
        #expect(!under.dunes.isInSight && under.path.isInSight && under.bank.isInSight && under.bay.isInSight)
    }

    @Test("the path and the grass lie along the ground line on every road; the dunes take 0.4 of its slope about the point he stands on; the bay stays level")
    func lean() throws {
        let table: SceneCoastTable = try #require(Self.table)
        for size in FullScreenLayoutTests.screens {
            for slope in SlopeTier.allCases {
                let layout: PlaceholderLayout = Self.layout(size, slope)
                let unit: CGFloat = layout.figureHeight / 196 * 0.874
                let stand: CGPoint = layout.groundPoint(at: 0.5)
                let coast = SceneCoastLayout(table: table, layout: layout, position: 0.5)
                for x in [0, stand.x, size.width] {
                    let ground: CGFloat = layout.groundY(at: x)
                    #expect(abs(coast.path.topEdge(at: x) - (ground - 61 * unit)) < 0.01, "\(size) \(slope) \(x)")
                    #expect(abs(coast.bank.topEdge(at: x) - (ground - 18 * unit)) < 0.01, "\(size) \(slope) \(x)")
                    let dunes: CGFloat = stand.y + 0.4 * (ground - stand.y) - 168 * unit
                    #expect(abs(coast.dunes.topEdge(at: x) - dunes) < 0.01, "\(size) \(slope) \(x)")
                    #expect(coast.bay.topEdge(at: x) == 0)
                }
            }
        }
    }

    @Test("every layer fills the picture from edge to edge however far the road has gone, and a layer that begins again stands where it stood")
    func fills() throws {
        let table: SceneCoastTable = try #require(Self.table)
        for size in FullScreenLayoutTests.screens {
            let coast = SceneCoastLayout(table: table, layout: Self.layout(size, .recover), position: 0.5)
            for (name, row) in Self.rows(coast) {
                for step in 0..<4000 {
                    let gone: CGFloat = CGFloat(step) * 13.7
                    let corner: CGPoint = row.corner(gone: gone)
                    let end: CGFloat = corner.x + CGFloat(row.copies) * row.length
                    guard corner.x <= 0, corner.x > -row.period, end >= size.width else {
                        Issue.record("\(name) on \(size) at \(gone): from \(corner.x) to \(end)")
                        break
                    }
                    #expect(abs(corner.y - row.topEdge(at: corner.x)) < 1e-6)
                }
                // One period on it is the same picture in the same place, and until then it goes back evenly.
                let period: CGFloat = row.period / row.speed
                #expect(abs(row.corner(gone: 400 + period).x - row.corner(gone: 400).x) < 1e-6, "\(name)")
                let step: CGFloat = row.corner(gone: 401).x - row.corner(gone: 400).x
                #expect(abs(step + row.speed) < 1e-6 || abs(step + row.speed - row.period) < 1e-6, "\(name)")
            }
        }
    }

    @Test("under the grass and the dunes the ground runs on: the grass to the picture's bottom, the dunes past the path's top, the bay past the dunes' top, on every phone and road")
    func runsOn() throws {
        let table: SceneCoastTable = try #require(Self.table)
        for size in FullScreenLayoutTests.screens {
            for slope in SlopeTier.allCases {
                let coast = SceneCoastLayout(table: table, layout: Self.layout(size, slope), position: 0.5)
                for x in [0, size.width] {
                    #expect(coast.bank.topEdge(at: x) + coast.bank.depth + coast.bank.deep >= size.height, "\(size) \(slope) \(x)")
                    #expect(coast.path.topEdge(at: x) + coast.path.depth >= coast.bank.topEdge(at: x) + coast.path.depth / 2)
                    #expect(coast.dunes.topEdge(at: x) + coast.dunes.depth + coast.dunes.deep >= coast.path.topEdge(at: x) + coast.path.depth)
                    #expect(coast.bay.topEdge(at: x) + coast.bay.depth >= coast.dunes.topEdge(at: x) + coast.dunes.depth, "\(size) \(slope)")
                }
            }
        }
    }

    @Test("what is known is painted in its light, what is not is pale: the bay without a reading of the energy, the path, the dunes and the grass without one of the recovery")
    func light() {
        let rain = SceneCoastLight(weather: .rain, knowsRoad: true, night: 0)
        #expect(rain.bay == .init(day: "rain", night: "rain-night") && rain.strips == .init(day: "rain", night: "night"))
        #expect(rain.showsDay && !rain.showsNight)
        let noRoad = SceneCoastLight(weather: .cloudy, knowsRoad: false, night: 0.4)
        #expect(noRoad.bay.day == "cloudy" && noRoad.strips == .init(day: "pale", night: "pale-night"))
        #expect(noRoad.showsDay && noRoad.showsNight)
        // Its dashes are ink, then chalk, never a gray between them, and firmest where they turn; a road that is known has none.
        #expect(rain.dashes == nil)
        let evening: [SceneCoastLight.Line] = (0...100).compactMap {
            SceneCoastLight(weather: .clear, knowsRoad: false, night: Double($0) / 100).dashes
        }
        #expect(evening.map(\.ink) == (0...100).map { $0 < 62 ? SceneCoastLight.Line.ink : SceneCoastLight.Line.chalk })
        #expect(evening.allSatisfy { $0.strength >= 0.6 - 1e-9 && $0.strength <= 1 } && evening[62].strength == 1)
        #expect(abs(evening[0].strength - 0.6) < 1e-9 && abs(evening[100].strength - 0.6) < 1e-9)
        // A focus session's line is ink by day on every road (until 26 December 2026 chalk on one that is known: 2:1 on the sunlit sand), and
        // turns to chalk where the ground is as dark as the middle between the two, the pale ground later.
        for (knowsRoad, turn) in [(true, 30), (false, 55)] {
            let track: [UInt32] = (0...100).map { night in
                SceneCoastLight(weather: .clear, knowsRoad: knowsRoad, night: Double(night) / 100).track
            }
            #expect(track == (0...100).map { $0 < turn ? SceneCoastLight.Line.ink : SceneCoastLight.Line.chalk }, "\(knowsRoad)")
        }
        let noSky = SceneCoastLight(weather: nil, knowsRoad: true, night: 1)
        #expect(noSky.bay == .init(day: "pale", night: "pale-night") && noSky.strips.day == "clear")
        #expect(!noSky.showsDay && noSky.showsNight)
        for weather in Weather.allCases {
            let light = SceneCoastLight(weather: weather, knowsRoad: true, night: 0.5)
            #expect(SceneCoastTable.bayLights.contains(light.bay.day) && SceneCoastTable.bayLights.contains(light.bay.night))
            #expect(SceneCoastTable.stripLights.contains(light.strips.day) && SceneCoastTable.stripLights.contains(light.strips.night))
        }
    }

    /// With 40 MB in both lights (until 26 December 2026) the Energy page in the evening had Home's picture and its own three skies decoded
    /// again on the main thread every minute, 60 MB of them.
    @Test("there is room for all that is on screen at once: Home's picture and over it the Energy page's sky in the three weathers, in one light and in both")
    func room() throws {
        let table: SceneCoastTable = try #require(Self.table)
        let pictures: [SceneCoastTable.Picture] = Self.strips(table).flatMap { Array($0.lights.values) }
        let bytes: [String: Int] = Dictionary(pictures.map { ($0.file, $0.width * $0.height * 4) }, uniquingKeysWith: { one, _ in one })
        var most: [Double: Int] = [:]
        for night in [0, 0.5, 1] {
            for weather in Weather.allCases {
                for knowsRoad in [true, false] {
                    let home = SceneCoastLight(weather: weather, knowsRoad: knowsRoad, night: night)
                    var files: Set<String> = table.files(in: home)
                    #expect(files.count == (night == 0.5 ? 8 : 4))
                    for sky in Weather.allCases {
                        let light = SceneCoastLight(weather: sky, knowsRoad: true, night: night)
                        files.formUnion(table.files(in: light).filter { $0.contains("-bay-") || $0.contains("-dunes-") })
                    }
                    let sum: Int = files.reduce(0) { $0 + (bytes[$1] ?? .max / 100) }
                    #expect(sum <= home.room, "\(night) \(weather) \(knowsRoad)")
                    most[night] = max(most[night] ?? 0, sum)
                }
            }
        }
        #expect((most[0.5] ?? 0) > SceneCoastLight.oneLight, "in one light's room both do not fit")
        // Before the light changes the other's pictures are already on their way.
        let soon = SceneCoastLight(weather: .clear, knowsRoad: true, night: 0, changesSoon: true)
        #expect(soon.room == SceneCoastLight.bothLights && table.files(in: soon).count == 4 && table.files(in: soon, both: true).count == 8)
        #expect(SceneCoastLight(weather: .clear, knowsRoad: true, night: 0).room == SceneCoastLight.oneLight)
    }

    @Test("a table of another format, without a layer or a light, or with a file outside its folder is refused")
    func refusals() throws {
        let whole: Data = try Data(contentsOf: Self.folder.appendingPathComponent("coast.json"))
        let text: String = try #require(String(data: whole, encoding: .utf8))
        #expect(throws: Never.self) { try SceneCoastTable.read(whole) }
        for (old, new) in [
            ("\"longroad-coast\"", "\"longroad-drawn-home\""), ("\"version\": 1", "\"version\": 2"), ("\"dunes\": {", "\"hills\": {"),
            ("\"pale-night\": {", "\"dim\": {"), ("\"coast-path-rain.webp\"", "\"../coast-path-rain.webp\""),
            ("\"unit\": 0.874", "\"unit\": 0"), ("\"length\": 1547", "\"length\": -1"),
            ("\"#31564e\"", "\"dark green\""), ("\"lantern\"", "\"lamp\""),
        ] {
            #expect(text.contains(old), "\(old)")
            #expect(throws: SceneCoastTable.ReadError.self, "\(new)") {
                try SceneCoastTable.read(Data(text.replacingOccurrences(of: old, with: new).utf8))
            }
        }
    }
}
