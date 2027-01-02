import CoreGraphics
import Foundation
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// The coast as the Mac decodes and draws it (25 December 2026; where its layers stand is `SceneCoastLayoutTests`): every baked picture at
/// its size, the Recovery page's road, and SwiftUI's picture against the probe's. The probe (tools/coast/probe.py) lays the same art by the
/// app's own numbers on Linux, where the coast was looked at; this is where a layer that SwiftUI put elsewhere, or a light it mixed another
/// way, would show. The moving widget's coast is held so too, against the tool that draws and measures it.
@MainActor
@Suite("The coast, drawn")
struct SceneCoastTests {

    private static let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()
    private static let coast: SceneCoast? = SceneCoast.load(table: root.appendingPathComponent("App/Coast/coast.json"))

    /// A picture, and the probe's colours in it: each the mean of 6 x 6 pt round a place.
    struct Case: Sendable, CustomTestStringConvertible {
        let name: String
        let composition: SceneComposition
        let slope: SlopeTier
        let weather: Weather
        let minute: Double
        let colours: [(x: Double, y: Double, colour: UInt32)]

        var testDescription: String { name }
        var size: CGSize { composition == .fullScreen ? CGSize(width: 402, height: 874) : CGSize(width: 402, height: 196) }
    }

    /// The bay's sky high and low, the sea, the path, the grass's edge, the grass low down, and the right foot; then the sky's piece (since
    /// 26 December 2026): the sun's pale middle and its deeper edge, the rain's cloud and its veil, the fair cloud's white head and gray foot.
    /// The two clouds are held while the night falls, when each takes as much of the night's paint as the sky at its own height.
    nonisolated private static let cases: [Case] = [
        Case(
            name: "Home, the level road by day", composition: .fullScreen, slope: .steady, weather: .clear, minute: 630,
            colours: [
                (30, 40, 0xD5DBD2), (22, 430, 0xFCE6C7), (58, 563.5, 0xCCD4C9), (110, 659.5, 0xEDCD92), (304, 735.5, 0x577A58),
                (200, 854, 0x32584F), (394, 866, 0x2B5149), (92.4, 282, 0xFDEEC7), (71, 266, 0xFACD86),
            ]
        ),
        Case(
            name: "Home, the steepest road by day", composition: .fullScreen, slope: .recover, weather: .clear, minute: 630,
            colours: [
                (30, 40, 0xD5DBD2), (22, 430, 0xFCE6C7), (60, 565.9, 0xCCD5C9), (112, 650.4, 0xEDCC91), (304, 663.9, 0x577A58),
                (200, 854, 0x2F554D), (394, 866, 0x33584F),
            ]
        ),
        Case(
            name: "Home in the rain while the night falls", composition: .fullScreen, slope: .steady, weather: .rain, minute: 1125,
            colours: [
                (30, 40, 0x4C5571), (34, 394, 0xACACB4), (64, 567.5, 0xA2A9B2), (110, 659.5, 0x8C7E6A), (304, 735.5, 0x39483C),
                (200, 854, 0x233331), (394, 866, 0x1F302D), (48, 277, 0x565F77), (72, 303, 0x868C9F),
            ]
        ),
        Case(
            name: "Home under a fair cloud while the night falls", composition: .fullScreen, slope: .steady, weather: .cloudy, minute: 1125,
            colours: [(58, 278, 0xBCB4B5), (96, 305, 0x7B7D8A)]
        ),
        Case(
            name: "the top of a page while the night falls", composition: .closeRoad, slope: .care, weather: .clear, minute: 1125,
            colours: [(30, 12, 0x5E524F), (30, 95, 0x7C7773), (60, 175.1, 0xAA8A5D), (380, 190, 0x21382F), (8, 190, 0xA88A60)]
        ),
    ]

    @Test("SwiftUI draws every layer where the probe has it and in the light it has it in", arguments: cases)
    func drawn(_ one: Case) throws {
        let coast: SceneCoast = try #require(Self.coast)
        let context = SceneRenderContext(
            canvas: .appScreen, animatesLimbs: false, layers: .backdrop, daylight: SceneDaylight(minuteOfDay: one.minute),
            composition: one.composition, screenBottomInset: one.composition == .fullScreen ? 34 : 0
        )
        let parameters: SceneParameters = SceneSamples.parameters(slope: one.slope, position: 0.62, weather: one.weather)
        let view = SceneView(parameters: parameters, context: context)
            .frame(width: one.size.width, height: one.size.height)
            .environment(\.sceneCoast, coast)
            .environment(\.sceneCoastTower, one.composition == .fullScreen ? nil : 0.64)
        try Pixels(view, size: one.size).hold(one.colours)
    }

    /// The picture of the Home Screen widget in which he lives, and the colours of tools/watercolor-art/render_living_widget.py in it.
    struct WidgetCase: Sendable, CustomTestStringConvertible {
        let canvas: SceneCanvas
        let slope: SlopeTier
        let position: Double
        let weather: Weather
        let minute: Double
        var sketch: SketchFlags = []
        let colours: [(x: Double, y: Double, colour: UInt32)]

        var testDescription: String { "\(canvas), \(slope), \(weather), at \(Int(minute) / 60)" }
    }

    /// The bay's sky, the sea at the horizon and near, the dunes, the path and the grass, none nearer to him than his pool of shadow. Then the
    /// sky's piece: the sun's pale middle and its deeper edge (49 and 59 of 255 apart from the picture without it), the rain's cloud and its
    /// veil at night (33 and 40), and the sun on the left, across from him.
    nonisolated private static let widgets: [WidgetCase] = [
        WidgetCase(
            canvas: .systemMedium, slope: .care, position: 0.62, weather: .clear, minute: 720,
            colours: [
                (36, 18, 0xFDE3C1), (246, 24, 0xFDE5C6), (96, 57, 0xD8D8CE), (30, 100, 0xC8D2C7), (47, 127, 0x8FA37D), (163, 125, 0xF4D5A3),
                (249, 108, 0xF2D3A2), (145, 159, 0x476D55), (330, 145, 0x31574F), (304, 46, 0xFDEEC7), (288, 36, 0xFAD190),
            ]
        ),
        WidgetCase(
            canvas: .systemSmall, slope: .recover, position: 0.3, weather: .rain, minute: 1_380,
            colours: [
                (24, 18, 0x3D4559), (60, 33, 0x3B435A), (24, 57, 0x2B3855), (24, 87, 0x2B3240), (5, 131, 0x52503E), (143, 113, 0x69583F),
                (145, 150, 0x202D23), (140, 23, 0x5A637D), (122, 51, 0x5A6680),
            ]
        ),
        WidgetCase(
            canvas: .systemMedium, slope: .steady, position: 0.62, weather: .clear, minute: 720, sketch: .dashedGround,
            colours: [
                (246, 24, 0xFDE5C6), (126, 105, 0xCCD4C8), (356, 128, 0xE5E5D6), (36, 156, 0xF3E5D0), (246, 164, 0xCED5C4),
                (64, 47, 0xFDF0CB), (76, 36, 0xF9CD87),
            ]
        ),
    ]

    @Test("the living widget's picture stands on its own small coast, each layer where the tool that measures it has it", arguments: widgets)
    func widget(_ one: WidgetCase) throws {
        let coast: SceneCoast = try #require(
            SceneCoast.load(table: Self.root.appendingPathComponent("Widget/Coast/coast-widget.json"), keepsOneLight: true)
        )
        let size = CGSize(width: one.canvas == .systemMedium ? 364 : 170, height: 170)
        let made: SceneDrawnFigure.Motion? = SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: 10, height: 10), pixelsPerUnit: 1, originPixel: .zero, content: { _ in AnyView(EmptyView()) }
        )
        let motion: SceneDrawnFigure.Motion = try #require(made)
        let parameters: SceneParameters = SceneSamples.parameters(
            slope: one.slope, position: one.position, weather: one.weather, sketch: one.sketch
        )
        let context = SceneRenderContext(
            canvas: one.canvas, animatesLimbs: false, layers: .backdrop, daylight: SceneDaylight(minuteOfDay: one.minute), composition: .living
        )
        let view = SceneDrawnLightView(parameters: parameters, context: context, motion: motion)
            .frame(width: size.width, height: size.height)
            .environment(\.sceneCoast, coast)
        try Pixels(view, size: size).hold(one.colours)
    }

    @Test(
        "the ground that goes back under him lies where the path and the grass lay and leans with the road: its layers from the strip's upper edge down, cut where the host cuts them, over the colours that run on under them",
        arguments: SlopeTier.allCases
    )
    func movingGround(slope: SlopeTier) throws {
        let coast: SceneCoast = try #require(
            SceneCoast.load(table: Self.root.appendingPathComponent("Widget/Coast/coast-widget.json"), keepsOneLight: true)
        )
        let size = CGSize(width: 364, height: 170)
        let made: SceneGroundStrip? = SceneGroundStrip(
            pixelSize: CGSize(width: 1160, height: 144), pixelsPerUnit: 0.21, originPixel: CGPoint(x: 0, y: 40),
            below: [SceneGroundStrip.Below(row: 136, colour: 0x0000FF)]
        )
        // A red strip in the picture's left half, laid out at two thirds of its size.
        let red = SceneDrawnGround.Layer(growth: 1.5) { tile, seen in
            AnyView(Color(red: 1, green: 0, blue: 0).frame(width: seen / 2, height: tile.height))
        }
        let ground = SceneDrawnGround(strip: try #require(made), layers: [red])
        let position: Double = SceneLivingStand.position(canvas: .systemMedium, slope: slope, size: size)
        let parameters: SceneParameters = SceneSamples.parameters(slope: slope, position: position, weather: .clear)
        let context = SceneRenderContext(
            canvas: .systemMedium, animatesLimbs: false, layers: .backdrop, daylight: .day, composition: .living
        )
        let view = SceneDrawnLightView(parameters: parameters, context: context, people: [], ground: ground)
            .frame(width: size.width, height: size.height)
            .environment(\.sceneCoast, coast)
        let pixels = try Pixels(view, size: size)
        let layout = PlaceholderLayout(size: size, canvas: .systemMedium, slope: slope, composition: .living)
        func isRed(_ colour: [Double]) -> Bool { colour[0] > 200 && colour[1] < 60 && colour[2] < 60 }
        func isBlue(_ colour: [Double]) -> Bool { colour[2] > 200 && colour[0] < 60 && colour[1] < 60 }
        // Its upper edge lies 13.3 pt over the line he walks on. Away from his pool of shadow.
        for x in [24.0, 170.0] {
            let line = Double(layout.groundY(at: CGFloat(x)))
            #expect(!isRed(pixels.mean(x: x, y: line - 18)) && isRed(pixels.mean(x: x, y: line - 8)), "\(slope) at \(x)")
            guard line + 20 < 170 else { continue }
            #expect(isRed(pixels.mean(x: x, y: line + 16)), "\(slope) at \(x)")
        }
        for x in [200.0, 340.0] {
            let line = Double(layout.groundY(at: CGFloat(x)))
            let over: [Double] = pixels.mean(x: x, y: line - 6)
            #expect(!isRed(over) && !isBlue(over), "\(slope) at \(x): the dunes, where no strip lies: \(over)")
            guard line + 20 < 170 else { continue }
            #expect(isBlue(pixels.mean(x: x, y: line + 8)) && isBlue(pixels.mean(x: x, y: line + 16)), "\(slope) at \(x)")
        }
    }

    @Test(
        "somebody on the road with a pool of shadow of their own looks as the widget's own person does over the scene's, laid out smaller or not, and is seen only as far as the host's cover lets them be; where nobody is no pool lies",
        arguments: SlopeTier.allCases
    )
    func ownPool(slope: SlopeTier) throws {
        let coast: SceneCoast = try #require(
            SceneCoast.load(table: Self.root.appendingPathComponent("Widget/Coast/coast-widget.json"), keepsOneLight: true)
        )
        let size = CGSize(width: 364, height: 170)
        // A red post over the point she stands on, narrower than her pool is long.
        let made: SceneDrawnFigure.Motion? = SceneDrawnFigure.Motion(
            pixelSize: CGSize(width: 24, height: 90), pixelsPerUnit: 0.21, originPixel: CGPoint(x: 12, y: 87), tall: 1_200,
            content: { _ in AnyView(Color(red: 1, green: 0, blue: 0)) }
        )
        let post: SceneDrawnFigure.Motion = try #require(made)
        let position: Double = SceneLivingStand.position(canvas: .systemMedium, slope: slope, size: size)
        let parameters: SceneParameters = SceneSamples.parameters(slope: slope, position: position, weather: .clear)
        let context: SceneRenderContext = .widget(.systemMedium, composition: .living)
        func drawn(_ people: [SceneDrawnPerson]) throws -> Pixels {
            let view = SceneDrawnLightView(parameters: parameters, context: context, people: people, ground: nil)
                .frame(width: size.width, height: size.height)
                .environment(\.sceneCoast, coast)
            return try Pixels(view, size: size)
        }
        let own: Pixels = try drawn([SceneDrawnPerson(post)])
        let nobody: Pixels = try drawn([])
        let covered: SceneDrawnPerson.Cover = { person, size in
            AnyView(person.mask(alignment: .topLeading) { Color.white.frame(width: size.width, height: size.height) })
        }
        let layout = PlaceholderLayout(size: size, canvas: .systemMedium, slope: slope, composition: .living)
        let foot: CGPoint = layout.groundPoint(at: position)
        let places: [(x: Double, y: Double)] = [-22.0, -14, 0, 14, 22].map { away in
            (Double(foot.x) + away, Double(layout.groundY(at: foot.x + CGFloat(away))))
        }
        func apart(_ one: [Double], _ other: [Double]) -> Double { zip(one, other).map { abs($0 - $1) }.max() ?? 0 }
        let cases: [(name: String, people: [SceneDrawnPerson])] = [
            ("her own pool", [SceneDrawnPerson(post, shadow: .own(nil))]),
            ("laid out at two thirds, under a cover", [SceneDrawnPerson(post, shadow: .own(nil), growth: 1.5, cover: covered)]),
            ("the pool and the picture apart", [SceneDrawnPerson(shadowOf: nil, cover: covered), SceneDrawnPerson(post, shadow: .none)]),
        ]
        for (name, people) in cases {
            let pixels: Pixels = try drawn(people)
            for place in places {
                let difference: Double = apart(pixels.mean(x: place.x, y: place.y), own.mean(x: place.x, y: place.y))
                #expect(difference <= 4, "\(slope), \(name), at \(place): \(difference) levels from the scene's own")
            }
        }
        let hidden: SceneDrawnPerson.Cover = { person, _ in AnyView(person.mask { EmptyView() }) }
        let gone: Pixels = try drawn([SceneDrawnPerson(post, shadow: .own(nil), cover: hidden)])
        for place in places {
            #expect(apart(gone.mean(x: place.x, y: place.y), nobody.mean(x: place.x, y: place.y)) <= 1, "\(slope): seen under a shut cover")
        }
        let beside: (x: Double, y: Double) = places[1]
        #expect(apart(own.mean(x: beside.x, y: beside.y), nobody.mean(x: beside.x, y: beside.y)) >= 8, "\(slope): no pool under her")
        // Somebody further along the road has the pool with them.
        let ahead: Pixels = try drawn([SceneDrawnPerson(post, along: 180, shadow: .own(nil))])
        let there: (x: Double, y: Double) = (beside.x + 60, Double(layout.groundY(at: CGFloat(beside.x + 60))))
        #expect(apart(ahead.mean(x: there.x, y: there.y), nobody.mean(x: there.x, y: there.y)) >= 8, "\(slope): she left her pool behind")
        #expect(apart(ahead.mean(x: beside.x, y: beside.y), nobody.mean(x: beside.x, y: beside.y)) <= 1, "\(slope): a pool where she was")
    }

    @Test("every picture of the coast is decoded at the size its table says, in every light")
    func decodes() throws {
        let coast: SceneCoast = try #require(Self.coast)
        let layout = PlaceholderLayout(
            size: CGSize(width: 402, height: 874), canvas: .appScreen, slope: .steady, composition: .fullScreen, screenBottomInset: 34
        )
        let place = SceneCoastLayout(table: coast.table, layout: layout, position: 0.62)
        let layers: [SceneCoastTable.Strip] = [coast.table.bay, coast.table.dunes, coast.table.path, coast.table.bank]
        let sizes: [String: SceneCoastTable.Picture] = Dictionary(
            layers.flatMap { $0.lights.values }.map { ($0.file, $0) }, uniquingKeysWith: { first, _ in first }
        )
        var seen: Set<String> = []
        for weather in [Weather.clear, .cloudy, .rain, nil] {
            for knowsRoad in [true, false] {
                let light = SceneCoastLight(weather: weather, knowsRoad: knowsRoad, night: 0.5)
                let shown: SceneCoast.Pictures = try #require(coast.pictures(in: light, of: place))
                for layer in [shown.bay, shown.dunes, shown.path, shown.bank] {
                    for picture in [layer.day, layer.night].compactMap({ $0 }) {
                        let given: SceneCoastTable.Picture = try #require(sizes[picture.file])
                        #expect(picture.image.width == given.width && picture.image.height == given.height, "\(picture.file)")
                        #expect(picture.deep == given.deep, "\(picture.file)")
                        seen.insert(picture.file)
                    }
                }
            }
        }
        #expect(seen == Set(sizes.keys))
        let day = try #require(coast.pictures(in: SceneCoastLight(weather: .clear, knowsRoad: true, night: 0), of: place))
        #expect(day.bay.night == nil && day.path.night == nil && day.bay.day != nil && day.bank.day != nil)
    }

    @Test("the Recovery page's road fills the frame it is given, light on a light page and dark on a dark one; none without a coast")
    func road() throws {
        #expect(SceneCoastRoad(nil, isDark: false) == nil && SceneCoastRoad(nil, isDark: true) == nil)
        let coast: SceneCoast = try #require(Self.coast)
        let size = CGSize(width: 330, height: 115)
        let scale: SceneCoastTable.Scale = try #require(coast.table.scale)
        var paths: [[Double]] = []
        for (isDark, light) in [(false, scale.day), (true, scale.night)] {
            let road: SceneCoastRoad = try #require(SceneCoastRoad(coast, isDark: isDark))
            let pixels = try Pixels(road.frame(width: size.width, height: size.height), size: size)
            #expect(pixels.isWhole)
            // The air at its top is what the host is told; the path in the middle is sand.
            for (a, b) in zip(pixels.mean(x: 60, y: 4), [16, 8, 0].map { Double((light.air >> $0) & 0xFF) }) {
                #expect(abs(a - b) <= 6, "\(isDark)")
            }
            paths.append(pixels.mean(x: 111.75 * 330 / 298, y: 78 * 115 / 104))
        }
        #expect(paths.allSatisfy { $0[0] - $0[2] > 20 }, "sand: \(paths)")
        #expect(paths[0][0] > paths[1][0] + 60, "the dark page's is darker: \(paths)")
    }

    /// A view's pixels, two to a point.
    private struct Pixels {
        private let width: Int
        private let height: Int
        private let bytes: [UInt8]

        @MainActor
        init(_ view: some View, size: CGSize) throws {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let image: CGImage = try #require(renderer.cgImage)
            // Locals: a closure may not read the struct before every field is set.
            let columns = Int(size.width) * 2
            let rows = Int(size.height) * 2
            var held = [UInt8](repeating: 0, count: columns * rows * 4)
            let space: CGColorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let drawn: Bool = held.withUnsafeMutableBytes { buffer in
                guard let context = CGContext(
                    data: buffer.baseAddress, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: columns * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: columns, height: rows))
                return true
            }
            #expect(drawn)
            width = columns
            height = rows
            bytes = held
        }

        /// The mean colour of 6 x 6 pt round a place (points from the top left corner).
        func mean(x: Double, y: Double) -> [Double] {
            var sum: [Double] = [0, 0, 0]
            let columns: Range<Int> = max(Int((x - 3) * 2), 0)..<min(Int((x + 3) * 2), width)
            let rows: Range<Int> = max(Int((y - 3) * 2), 0)..<min(Int((y + 3) * 2), height)
            for row in rows {
                for column in columns {
                    for channel in 0..<3 { sum[channel] += Double(bytes[(row * width + column) * 4 + channel]) }
                }
            }
            return sum.map { $0 / Double(rows.count * columns.count) }
        }

        /// Holds the colours at a few places, and that nothing is bare.
        func hold(_ colours: [(x: Double, y: Double, colour: UInt32)]) {
            for (x, y, colour) in colours {
                let found: [Double] = mean(x: x, y: y)
                let asked: [Double] = [16, 8, 0].map { Double((colour >> $0) & 0xFF) }
                for (a, b) in zip(found, asked) {
                    #expect(abs(a - b) <= 12, "at \(x), \(y): \(found.map { Int($0) }), the tool has \(asked.map { Int($0) })")
                }
            }
            #expect(isWhole, "a bare corner")
        }

        /// No pixel shows what lies behind the view.
        var isWhole: Bool { stride(from: 3, to: bytes.count, by: 4).allSatisfy { bytes[$0] == 255 } }
    }
}
