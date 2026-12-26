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
                (30, 40, 0xDCDDD6), (30, 440, 0xD4D6CD), (60, 555.5, 0xCCD4C8), (120, 645.5, 0xEDCA90), (300, 715.5, 0x567B58),
                (200, 854, 0x355A52), (394, 866, 0x30554D), (84.4, 318, 0xFDEEC8), (73, 302, 0xF9CB84),
            ]
        ),
        Case(
            name: "Home, the steepest road by day", composition: .fullScreen, slope: .recover, weather: .clear, minute: 630,
            colours: [
                (30, 40, 0xDCDDD6), (30, 440, 0xD4D6CD), (60, 563.9, 0xCED5C8), (120, 634.4, 0xEDCB91), (300, 645.9, 0x577B58),
                (200, 854, 0x2F554C), (394, 866, 0x32574F),
            ]
        ),
        Case(
            name: "Home in the rain while the night falls", composition: .fullScreen, slope: .steady, weather: .rain, minute: 1125,
            colours: [
                (30, 40, 0x4E5672), (30, 440, 0xA5ABB4), (60, 555.5, 0xA0A7B4), (120, 645.5, 0x8A7D69), (300, 715.5, 0x39493D),
                (200, 854, 0x253433), (394, 866, 0x223230), (48, 321, 0x555F78), (76, 345, 0x9A9DAC),
            ]
        ),
        Case(
            name: "Home under a fair cloud while the night falls", composition: .fullScreen, slope: .steady, weather: .cloudy, minute: 1125,
            colours: [(52, 314, 0xDBCFCA), (74, 344, 0x8A8D9A)]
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

    /// The moving Home Screen widget's picture, and the colours of tools/watercolor-art/render_widget_words.py in it.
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

    /// The bay's sky high and low and its water, the dunes, the path, and the grass at the picture's foot; on the medium widget's hill the
    /// sun too, which stands clear of the path's grass, and in the small one's rain the cloud. The sun is told from the bare sky by the deeper
    /// edge round its pale middle, 57 of 255 apart from it, and the cloud by the night's light on it, 37 apart.
    nonisolated private static let widgets: [WidgetCase] = [
        WidgetCase(
            canvas: .systemMedium, slope: .care, position: 0.62, weather: .clear, minute: 720,
            colours: [
                (40, 24, 0xF7E5C8), (60, 62, 0xFDE6C6), (60, 95, 0xDADACE), (40, 125, 0x92A47E), (60, 133, 0xDFC48A), (300, 150, 0x31564E),
                (20, 164, 0x345B52), (262, 56, 0xFDEEC8), (270, 47, 0xF9CD88),
            ]
        ),
        WidgetCase(
            canvas: .systemSmall, slope: .recover, position: 0.3, weather: .rain, minute: 1_380,
            colours: [
                (20, 20, 0x495572), (110, 60, 0x3F475D), (12, 96, 0x2B3853), (80, 109.4, 0x2C3241), (20, 141, 0x635236), (150, 150, 0x16241F),
                (142, 74, 0x5B667F),
            ]
        ),
        WidgetCase(
            canvas: .systemMedium, slope: .steady, position: 0.62, weather: .clear, minute: 720, sketch: .dashedGround,
            colours: [(40, 24, 0xF6E5CA), (120, 100, 0xDEDBD0), (220, 127.2, 0xE1E2D5), (300, 137, 0xE9E3CC), (200, 164, 0xBCC7BF)]
        ),
    ]

    @Test("the moving widget's picture stands on its own small coast, each layer where the tool that measures its words has it", arguments: widgets)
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
        let context = SceneRenderContext.widget(one.canvas, layers: .backdrop, daylight: SceneDaylight(minuteOfDay: one.minute))
        let view = SceneDrawnLightView(parameters: parameters, context: context, motion: motion)
            .frame(width: size.width, height: size.height)
            .environment(\.sceneCoast, coast)
        try Pixels(view, size: size).hold(one.colours)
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
            width = Int(size.width) * 2
            height = Int(size.height) * 2
            var held = [UInt8](repeating: 0, count: width * height * 4)
            let space: CGColorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
            let drawn: Bool = held.withUnsafeMutableBytes { buffer in
                guard let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return false }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                return true
            }
            #expect(drawn)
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
