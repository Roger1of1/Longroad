import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The ground that goes back under him on the Home Screen widget (`SceneGroundStrip`, D-UI-35) and the one place at which he stands then
/// (`SceneLivingStand`), on every size of widget and every road. Foundation only, so it runs on Linux too.
@Suite("The ground that goes back under him, and where he stands")
struct SceneGroundStripTests {

    /// A strip of the measures the plan gives it (docs/plans/2027-01-01-widget-film.md, section 5), on a widget 170 pt high with three pixels a point.
    private static let strip: SceneGroundStrip? = SceneGroundStrip(
        pixelSize: CGSize(width: 1160, height: 144), pixelsPerUnit: 0.21, originPixel: CGPoint(x: 0, y: 40),
        below: [SceneGroundStrip.Below(row: 150, colour: 0xB8A06F), SceneGroundStrip.Below(row: 136, colour: 0xC9B183)]
    )

    /// Every widget, every road, and where he stands on it.
    private static let pictures: [(name: String, layout: PlaceholderLayout, position: Double)] = HomeScreenWidgets.sizes.flatMap { canvas, size in
        SlopeTier.allCases.map { slope in
            let layout = PlaceholderLayout(size: size, canvas: canvas, slope: slope, composition: .living)
            return ("\(Int(size.width)) x \(Int(size.height)) \(slope)", layout, SceneLivingStand.position(canvas: canvas, slope: slope, size: size))
        }
    }

    @Test("He stands at the same place of the picture on every road: 0.36 of the small widget's width, 0.32 of the medium one's; on the medium one's steepest at the road's end, a little before it")
    func stand() {
        for (name, layout, position) in Self.pictures {
            let share: CGFloat = layout.groundPoint(at: position).x / layout.size.width
            if layout.canvas == .systemMedium && name.hasSuffix(" recover") {
                #expect(position == 1 && share > 0.26 && share < 0.28, "\(name): \(share)")
            } else {
                #expect(position > 0 && position < 1, "\(name): \(position)")
                #expect(abs(share - CGFloat(SceneLivingStand.share(layout.canvas))) < 1e-9, "\(name): \(share)")
            }
        }
        #expect(SceneLivingStand.share(.systemSmall) == 0.36 && SceneLivingStand.share(.systemMedium) == 0.32)
        #expect(SceneLivingStand.position(canvas: .systemSmall, slope: .steady, size: .zero) == 0, "no picture, no place")
    }

    @Test("The strip's line lies on the line he walks on from edge to edge, within half a screen's pixel; on level ground on a whole one under him")
    func line() throws {
        let strip: SceneGroundStrip = try #require(Self.strip)
        for (name, layout, position) in Self.pictures {
            for displayScale in [2.0, 3.0] {
                let place = SceneGroundPlace(strip, in: layout, at: position, displayScale: displayScale)
                for x in stride(from: CGFloat(0), through: layout.size.width, by: 10) {
                    let on: CGPoint = place.place(CGPoint(x: (x - place.left) / 1, y: 40 * place.pixel), growth: 1)
                    #expect(abs(on.x - x) < 1e-9 && abs(on.y - layout.groundY(at: x)) <= 0.5 / CGFloat(displayScale) + 1e-9, "\(name) at \(x)")
                }
                // The strip's upper edge under him, in the screen's pixels.
                let foot: CGPoint = layout.groundPoint(at: position)
                let over: CGFloat = place.place(CGPoint(x: foot.x - place.left, y: 0), growth: 1).y * CGFloat(displayScale)
                #expect(abs(over - over.rounded()) < 1e-6, "\(name): \(over)")
            }
        }
        // Three pixels a point on the widget he is drawn for, and in proportion on the others.
        for (name, layout, position) in Self.pictures {
            let place = SceneGroundPlace(strip, in: layout, at: position, displayScale: 3)
            #expect(abs(place.pixel - layout.size.height / 510) < 1e-3 * place.pixel, "\(name): \(place.pixel)")
        }
    }

    @Test("It fills every widget's width, and a widget draws no more of it than it shows; laid out smaller and grown again it lies where it lay")
    func width() throws {
        let strip: SceneGroundStrip = try #require(Self.strip)
        for (name, layout, position) in Self.pictures {
            let place = SceneGroundPlace(strip, in: layout, at: position, displayScale: 3)
            let whole: SceneGroundPlace.Laid = place.laid(growth: 1)
            #expect(place.left == 0 && whole.tile.width >= layout.size.width, "\(name): \(whole.tile.width)")
            #expect(abs(whole.seen - layout.size.width) < 1e-9, "\(name): \(whole.seen)")
            let small: SceneGroundPlace.Laid = place.laid(growth: 1.5)
            #expect(abs(small.tile.width * 1.5 - whole.tile.width) < 1e-9 && abs(small.tile.height * 1.5 - whole.tile.height) < 1e-9, "\(name)")
            #expect(abs(small.seen * 1.5 - whole.seen) < 1e-9, "\(name)")
            for (x, y) in [(CGFloat(0), CGFloat(0)), (1, 0), (0, 1), (0.3, 0.7), (1, 1)] {
                let one: CGPoint = place.place(CGPoint(x: x * whole.tile.width, y: y * whole.tile.height), growth: 1)
                let other: CGPoint = place.place(CGPoint(x: x * small.tile.width, y: y * small.tile.height), growth: 1.5)
                #expect(abs(one.x - other.x) < 1e-9 && abs(one.y - other.y) < 1e-9, "\(name)")
            }
        }
        // One that begins left of the picture, and one that is too short: neither shows more than there is.
        let layout = PlaceholderLayout(size: CGSize(width: 364, height: 170), canvas: .systemMedium, slope: .steady, composition: .living)
        let early: SceneGroundStrip = try #require(
            SceneGroundStrip(pixelSize: CGSize(width: 1400, height: 144), pixelsPerUnit: 0.21, originPixel: CGPoint(x: 30, y: 40), below: [])
        )
        let placed = SceneGroundPlace(early, in: layout, at: 0.3, displayScale: 3)
        #expect(abs(placed.left + 30 * placed.pixel) < 1e-9 && abs(placed.laid(growth: 1).seen - 364 - 30 * placed.pixel) < 1e-9)
        #expect(placed.under == nil, "no colours, nothing under it")
        let short: SceneGroundStrip = try #require(
            SceneGroundStrip(pixelSize: CGSize(width: 300, height: 144), pixelsPerUnit: 0.21, originPixel: CGPoint(x: 0, y: 40), below: [])
        )
        let shown: SceneGroundPlace.Laid = SceneGroundPlace(short, in: layout, at: 0.3, displayScale: 3).laid(growth: 1)
        #expect(shown.seen == shown.tile.width)
    }

    @Test("The colours run on under the strip from the line he walks on to the picture's foot, on the steepest road too, each where its row is")
    func under() throws {
        let strip: SceneGroundStrip = try #require(Self.strip)
        for (name, layout, position) in Self.pictures {
            let place = SceneGroundPlace(strip, in: layout, at: position, displayScale: 3)
            let under: SceneGroundPlace.Under = try #require(place.under)
            for x in stride(from: CGFloat(0), through: layout.size.width, by: 10) {
                let top: CGFloat = under.top + place.fall * x
                #expect(abs(top - layout.groundY(at: x)) <= 0.5 / 3 + 1e-9, "\(name) at \(x)")
                #expect(top + under.height >= layout.size.height - 1e-9, "\(name) at \(x): ends at \(top + under.height)")
            }
            #expect(under.colours.map(\.colour) == [0xC9B183, 0xB8A06F], "\(name): from the highest down")
            for (stop, row) in zip(under.colours, [CGFloat(136), 150]) {
                #expect(stop.at > 0 && stop.at <= 1, "\(name): \(stop.at)")
                #expect(abs(CGFloat(stop.at) * under.height - (row - 40) * place.pixel) < 1e-9, "\(name): \(stop.at)")
            }
        }
    }

    @Test("Each light has the strip that goes with the coast behind him: the weather's by day, the night's, the pale ones of a road not known")
    func lights() throws {
        func light(_ weather: Weather?, _ sketch: SketchFlags = [], minute: Double = 720) -> String {
            let parameters: SceneParameters = HomeScreenWidgets.picture(slope: .steady, position: 0.3, weather: weather, sketch: sketch)
            return SceneGroundStrip.light(of: parameters, daylight: SceneDaylight(minuteOfDay: minute))
        }
        #expect(light(.clear) == "clear" && light(.cloudy) == "cloudy" && light(.rain) == "rain" && light(nil) == "clear")
        #expect(light(.rain, minute: 0) == "night" && light(nil, minute: 0) == "night")
        #expect(light(.clear, .dashedGround) == "pale" && light(.rain, .dashedGround, minute: 0) == "pale-night")
        #expect(light(.rain, .emptySky) == "clear", "a sky not known: the strip of a clear day, as the path behind him has it")
        // It turns once in the evening and once in the morning, in the same minute as the coast behind him.
        let minutes: [Double] = (0..<1440).map(Double.init)
        let names: [String] = minutes.map { light(.cloudy, minute: $0) }
        #expect(zip(names, names.dropFirst()).count { $0 != $1 } == 2)
        for (minute, name) in zip(minutes, names) {
            #expect((name == "night") == SceneDaylight(minuteOfDay: minute).paintsNight, "\(minute)")
        }
    }

    @Test("A strip without a size, a scale or a line is refused")
    func refused() {
        func made(width: CGFloat = 1160, height: CGFloat = 144, scale: Double = 0.21, line: CGFloat = 40) -> SceneGroundStrip? {
            SceneGroundStrip(
                pixelSize: CGSize(width: width, height: height), pixelsPerUnit: scale, originPixel: CGPoint(x: 0, y: line), below: []
            )
        }
        #expect(made() != nil)
        #expect(made(width: 0) == nil && made(height: -1) == nil && made(scale: 0) == nil && made(scale: .infinity) == nil && made(line: .nan) == nil)
    }

    @Test("The lighthouse keeps its place whether he walks or runs")
    func lighthouse() throws {
        let folder: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Widget/Coast")
        let table: SceneCoastTable = try SceneCoastTable.read(Data(contentsOf: folder.appendingPathComponent("coast-widget.json")))
        for (name, layout, position) in Self.pictures {
            for weather in [Weather.clear, .cloudy, .rain, nil] as [Weather?] {
                let slope: SlopeTier = try #require(SlopeTier.allCases.first { name.hasSuffix(" \($0)") })
                let places: [Double] = [Posture.walking, .running].map { posture in
                    SceneCoastLighthouse.place(
                        in: layout, of: HomeScreenWidgets.picture(slope: slope, position: position, weather: weather, posture: posture), table: table
                    )
                }
                #expect(places[0] == places[1], "\(name) \(String(describing: weather)): \(places)")
                let isSeen: Bool = places[0] != SceneCoastLighthouse.outOfSight
                #expect(isSeen == (layout.canvas == .systemMedium), "\(name) \(String(describing: weather)): \(places)")
            }
        }
    }
}
