import Foundation
import SceneEngine
import Testing
@testable import WidgetCore

/// The drawn-figure widget prototype's moving loops (18 November 2026, D-UI-21; the Internal and Beta builds only): which drawing
/// plays which loop, when the still is drawn instead, the exclusive lanes' timing (one lane open at every moment, frame by frame
/// at 30 a second), and the loops' table in `Widget/DrawnFigure/` (read from the repository, as `DrawnFigurePrototypeTests` reads
/// the drawings' table).
@Suite("Drawn figure prototype: the loops, when they play, their lanes and their table")
struct DrawnFigureLoopsTests {

    @Test("every drawing has its own loop: walking the walk, standing the stand, the yawns, the seat and the knees theirs; each with its font family")
    func loopByDrawing() {
        let expected: [DrawnFigureDrawing: DrawnFigureLoopName] = [
            .walking: .walk, .standing: .stand, .standingYawn: .standYawn, .knees: .knees, .seated: .seated, .seatedYawn: .seatedYawn,
        ]
        for drawing in DrawnFigureDrawing.allCases {
            #expect(drawing.loop == expected[drawing], "\(drawing)")
        }
        #expect(Set(DrawnFigureDrawing.allCases.map(\.loop)) == Set(DrawnFigureLoopName.allCases), "a loop no drawing plays")
        let families: [DrawnFigureLoopName: String] = [
            .walk: "LRDrawnWalk", .stand: "LRDrawnStand", .standYawn: "LRDrawnStandYawn", .seated: "LRDrawnSeated",
            .seatedYawn: "LRDrawnSeatedYawn", .knees: "LRDrawnKnees",
        ]
        for name in DrawnFigureLoopName.allCases {
            #expect(Self.fontFamily(name) == families[name], "\(name)")
        }
    }

    /// The font family tools/widget-bake/drawn_bake.py gives a loop's frames: `LRDrawn` and the loop's name with its first letter
    /// in capitals (`LRDrawnWalk`, `LRDrawnStandYawn`); frame `n` is `<family><n>-Regular`. Here, not in WidgetCore: the prefix is
    /// a Release harness needle, and WidgetCore is built into Release.
    static func fontFamily(_ name: DrawnFigureLoopName) -> String {
        "LRDrawn" + name.rawValue.prefix(1).uppercased() + name.rawValue.dropFirst()
    }

    @Test("the loop plays in every Home Screen style (full colour, tinted and clear), small or medium, in StandBy, under Low Power and over a sketch; only Reduce Motion, Always-On and another family keep the still, asked before the drawing")
    func stillOnlyWhereItMustBe() {
        typealias Environment = DrawnFigureMotion.Environment
        let playing: [Environment] = [
            .homeScreen, Environment(family: .systemMedium), Environment(rendering: .accented), Environment(rendering: .vibrant),
            Environment(family: .systemMedium, rendering: .accented), Environment(showsContainerBackground: false),
            Environment(lowPower: true),
        ]
        for environment in playing {
            for drawing in DrawnFigureDrawing.allCases {
                #expect(DrawnFigureMotion.decide(drawing: drawing, environment: environment) == .play(drawing.loop), "\(drawing) in \(environment)")
            }
        }
        let cases: [(Environment, DrawnFigureMotion.Still)] = [
            (Environment(reduceMotion: true), .reduceMotion),
            (Environment(luminanceReduced: true), .luminanceReduced),
            (Environment(family: .other), .family),
            (Environment(family: .other, rendering: .accented, reduceMotion: true), .reduceMotion),
            (Environment(family: .other, luminanceReduced: true), .luminanceReduced),
        ]
        for (environment, reason) in cases {
            for drawing in DrawnFigureDrawing.allCases {
                #expect(DrawnFigureMotion.decide(drawing: drawing, environment: environment) == .still(reason), "\(drawing) in \(environment)")
            }
        }
    }

    @Test("what the bundle holds decides last: a missing table, a loop not in it or fonts not registered keep the still and say why; a still stays a still")
    func resolvedByTheBundle() {
        typealias Motion = DrawnFigureMotion
        for name in DrawnFigureLoopName.allCases {
            #expect(Motion.resolve(.play(name), availability: .ready) == .play(name))
            #expect(Motion.resolve(.play(name), availability: .noTable) == .still(.noTable))
            #expect(Motion.resolve(.play(name), availability: .notInTable) == .still(.noLoop(name)))
            #expect(Motion.resolve(.play(name), availability: .fontsMissing(3)) == .still(.fontsMissing(name, count: 3)))
        }
        for availability in [Motion.Availability.ready, .noTable, .notInTable, .fontsMissing(1)] {
            #expect(Motion.resolve(.still(.reduceMotion), availability: availability) == .still(.reduceMotion))
            // The motion test plays the walk whatever the environment, unless the bundle cannot.
            #expect(Motion.motionTest(availability: availability) == Motion.resolve(.play(.walk), availability: availability))
        }
        let walk = Self.loop()
        let table = DrawnFigureLoops(blinkFont: "B-Regular", blinkFile: "B-Regular.ttf", loops: ["walk": walk])
        #expect(table.availability(.walk) { _ in true } == .ready)
        #expect(table.availability(.walk) { $0 != "B-Regular" && $0 != "LRDrawnWalk7-Regular" } == .fontsMissing(2))
        #expect(table.availability(.seated) { _ in true } == .notInTable)
        let unreadable = DrawnFigureLoops(fps: 15, blinkFont: "B-Regular", blinkFile: "B-Regular.ttf", loops: ["walk": walk])
        #expect(unreadable.availability(.walk) { _ in true } == .noTable)
    }

    @Test("a scene's decision reads its drawing")
    func decisionForParameters() {
        for posture in Posture.allCases {
            for sketch in [SketchFlags(), [.figureSketch], [.dashedGround]] {
                let parameters = Self.parameters(posture: posture, sketch: sketch)
                let expected = DrawnFigureMotion.decide(drawing: DrawnFigureDrawing(parameters: parameters), environment: .homeScreen)
                #expect(DrawnFigureMotion.decide(parameters: parameters, environment: .homeScreen) == expected, "\(posture) \(sketch)")
                #expect(expected == .play(DrawnFigureDrawing(parameters: parameters).loop), "\(posture) \(sketch)")
            }
        }
    }

    @Test("exactly one lane is open at every moment, lane n of 60 in the n-th thirtieth of two seconds, showing frame n mod 30; every date is past")
    func lanes() {
        let entry = Date(timeIntervalSince1970: 1_795_000_000.4)
        let reference = DrawnFigureLanes.reference(for: entry)
        #expect(reference.timeIntervalSince1970.truncatingRemainder(dividingBy: 60) == 0)
        #expect(entry.timeIntervalSince(reference) >= 60 && entry.timeIntervalSince(reference) < 120)
        for lane in 0..<DrawnFigureLanes.count {
            let dates = DrawnFigureLanes.dates(lane: lane, reference: reference)
            for date in [dates.picture, dates.opens, dates.closes] {
                #expect(date < entry, "lane \(lane): a timer counting down")
            }
        }
        let frames = DrawnFigureLanes.framesPerSecond
        // Mid-frame instants over four seconds from a minute after the reference (the entry's display time onward).
        for step in 0..<(4 * frames) {
            let now = reference.addingTimeInterval(60 + (Double(step) + 0.5) / Double(frames))
            let open: [Int] = (0..<DrawnFigureLanes.count).filter { DrawnFigureLanes.isOpen(lane: $0, at: now, reference: reference) }
            #expect(open == [step % DrawnFigureLanes.count], "at step \(step): lanes \(open)")
            #expect(open.map { $0 % frames } == [step % frames])
        }
        let loop = Self.loop()
        #expect(loop.fontName(forLane: 0) == "LRDrawnWalk0-Regular")
        #expect(loop.fontName(forLane: 31) == "LRDrawnWalk1-Regular")
        #expect(loop.fontName(forLane: 59) == "LRDrawnWalk29-Regular")
    }

    @Test("the bundled table: a usable loop of 30 fonts for every drawing (the walk first of all), each file beside it, named after its loop, the origin inside the square tile; every font name the loop plays with, the shutter last")
    func bundledTable() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        #expect(table.isReadable)
        _ = try #require(table.loop(.walk), "no usable walk loop")
        #expect(Set(table.loops.keys).isSubset(of: Set(DrawnFigureLoopName.allCases.map(\.rawValue))), "\(table.loops.keys.sorted())")
        // Since the night of 18 November 2026 every drawing has its frames (tools/widget-bake/drawn-frames/).
        for name in DrawnFigureLoopName.allCases {
            let loop = try #require(table.loop(name), "no usable \(name) loop")
            #expect(loop.fonts == (0..<30).map { "\(Self.fontFamily(name))\($0)-Regular" }, "\(name)")
            #expect(loop.files == loop.fonts.map { $0 + ".ttf" }, "\(name)")
            #expect(loop.standIn == nil, "\(name) is a stand-in")
            let origin = try #require(loop.origin)
            #expect(origin.x > 0 && origin.x < Double(loop.edgePx) && origin.y > 0 && origin.y < Double(loop.edgePx), "\(name): \(origin)")
            // Baked at 3x (Roger, 18 November 2026: the 2x loops were blurry on his 3x phone): the still's scale in the widget, 170 x
            // 0.30 x 1.2 pt over 1168 figure units, three times.
            #expect(loop.scale == DrawnFigureTile.bakedScale, "\(name): \(loop.scale)x")
            #expect(abs(loop.pxPerUnit - 3 * 170 * 0.30 * 1.2 / 1168) < 1e-5, "\(name): \(loop.pxPerUnit)")
            // The prototype draws the tile at the still's scale (`SceneDrawnFigure.Motion`: edgePx / pxPerUnit figure units at the
            // layout's points per unit): on the 170 pt reference its natural side, pixel for pixel on a 3x screen; on a smaller
            // widget (every other iPhone's) less, scaled down, never stretched.
            let placed: Double = Double(loop.edgePx) / loop.pxPerUnit * Self.referencePointsPerUnit
            #expect(abs(placed - loop.naturalEdge) < 1e-3, "\(name): \(placed) pt against \(loop.naturalEdge)")
            #expect(abs(DrawnFigureTile.devicePixelsPerTilePixel(edge: placed, edgePx: loop.edgePx, displayScale: 3) - 1) < 1e-4, "\(name)")
            #expect(loop.edge(fitting: placed) == min(placed, loop.naturalEdge), "\(name)")
            // One loop plays at a time (one drawing is shown): each one's decoded tiles stay well inside the widget's memory.
            #expect(loop.edgePx * loop.edgePx * 4 * loop.frames < 6_000_000, "\(name): decoded \(loop.edgePx) px tiles")
            for file in loop.files {
                #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
            }
            #expect(table.fontNames(name) == loop.fonts + [table.blinkFont])
            #expect(table.availability(name) { _ in true } == .ready)
        }
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(table.blinkFile).path), "\(table.blinkFile)")
    }

    @Test("a tile is drawn at most at its natural side, edgePx / scale points (one tile pixel on one device pixel of a 3x screen), never stretched, its corner on the pixel grid")
    func tileOnScreen() {
        typealias Tile = DrawnFigureTile
        #expect(Tile.bakedScale == 3)
        // The 3x walk (198 px): 66 pt, pixel for pixel on a 3x screen, scaled down on a 2x one.
        #expect(Tile.naturalEdge(edgePx: 198, scale: 3) == 66)
        #expect(Tile.devicePixelsPerTilePixel(edge: 66, edgePx: 198, displayScale: 3) == 1)
        #expect(Tile.devicePixelsPerTilePixel(edge: 66, edgePx: 198, displayScale: 2) < 1)
        // What Roger saw (TestFlight 1962.2): the motion test stretched the 2x walk (134 px) to 0.7 of a 170 pt widget, 2.7 device
        // pixels a tile pixel; the prototype drew it at the still's scale (67 pt), 1.5.
        let stretched: Double = Tile.devicePixelsPerTilePixel(edge: 0.7 * 170, edgePx: 134, displayScale: 3)
        #expect(stretched > 2.6 && stretched < 2.7, "\(stretched)")
        #expect(abs(Tile.devicePixelsPerTilePixel(edge: Tile.naturalEdge(edgePx: 134, scale: 2), edgePx: 134, displayScale: 3) - 1.5) < 1e-9)
        // Never stretched: more room keeps the natural side, less room takes less, none takes nothing.
        for room in [66.0, 119, 170, 1000, .infinity] {
            #expect(Tile.edge(edgePx: 198, scale: 3, fitting: room) == 66, "\(room)")
        }
        #expect(Tile.edge(edgePx: 198, scale: 3, fitting: 50) == 50)
        for room in [0.0, -5, .nan] {
            #expect(Tile.edge(edgePx: 198, scale: 3, fitting: room) == 0, "\(room)")
        }
        #expect(Tile.naturalEdge(edgePx: 0, scale: 3) == 0)
        #expect(Tile.naturalEdge(edgePx: 198, scale: 0) == 0)
        #expect(Tile.devicePixelsPerTilePixel(edge: 66, edgePx: 0, displayScale: 3) == 0)
        // On the pixel grid: the nearest whole device pixel.
        #expect(abs(Tile.snapped(51.5, displayScale: 3) * 3 - 155) < 1e-9)
        #expect(Tile.snapped(52, displayScale: 3) == 52)
        #expect(Tile.snapped(10.2, displayScale: 2) == 10)
        #expect(Tile.snapped(10.3, displayScale: 2) == 10.5)
        #expect(Tile.snapped(10.3, displayScale: 0) == 10.3)
        let loop = Self.loop()
        #expect(loop.scale == 3)
        #expect(loop.naturalEdge == Double(loop.edgePx) / 3)
        #expect(loop.edge(fitting: 500) == loop.naturalEdge)
        #expect(loop.edge(fitting: 40) == 40)
    }

    @Test("a loop or a table that cannot be played is refused: too few fonts, no scale, no origin, no tile, no bake scale; another format, a later version, another frame rate")
    func unusable() {
        let good = Self.loop()
        #expect(good.isUsable)
        let fonts29 = Array(good.fonts.prefix(29))
        let bad: [DrawnFigureLoops.Loop] = [
            .init(pxPerUnit: good.pxPerUnit, originPx: good.originPx, edgePx: 131, frames: 29, fonts: fonts29, files: Array(good.files.dropLast())),
            .init(pxPerUnit: good.pxPerUnit, originPx: good.originPx, edgePx: 131, frames: 30, fonts: fonts29, files: good.files),
            .init(pxPerUnit: 0, originPx: good.originPx, edgePx: 131, frames: 30, fonts: good.fonts, files: good.files),
            .init(pxPerUnit: .nan, originPx: good.originPx, edgePx: 131, frames: 30, fonts: good.fonts, files: good.files),
            .init(pxPerUnit: good.pxPerUnit, originPx: [59], edgePx: 131, frames: 30, fonts: good.fonts, files: good.files),
            .init(pxPerUnit: good.pxPerUnit, originPx: [59, .infinity], edgePx: 131, frames: 30, fonts: good.fonts, files: good.files),
            .init(pxPerUnit: good.pxPerUnit, originPx: good.originPx, edgePx: 0, frames: 30, fonts: good.fonts, files: good.files),
            .init(pxPerUnit: good.pxPerUnit, originPx: good.originPx, edgePx: 131, scale: 0, frames: 30, fonts: good.fonts, files: good.files),
        ]
        for loop in bad {
            #expect(!loop.isUsable, "\(loop)")
            let table = DrawnFigureLoops(blinkFont: "B-Regular", blinkFile: "B-Regular.ttf", loops: ["walk": loop, "stand": good])
            #expect(table.loop(.walk) == nil)
            #expect(table.loop(.stand) == good)
            #expect(table.fontNames(.walk).isEmpty)
        }
        let tables: [DrawnFigureLoops] = [
            DrawnFigureLoops(format: "other", blinkFont: "B-Regular", blinkFile: "B-Regular.ttf", loops: ["walk": good]),
            DrawnFigureLoops(version: DrawnFigureLoops.version + 1, blinkFont: "B-Regular", blinkFile: "B-Regular.ttf", loops: ["walk": good]),
            DrawnFigureLoops(fps: 15, blinkFont: "B-Regular", blinkFile: "B-Regular.ttf", loops: ["walk": good]),
            DrawnFigureLoops(blinkFont: "", blinkFile: "B-Regular.ttf", loops: ["walk": good]),
        ]
        for table in tables {
            #expect(!table.isReadable)
            #expect(table.loop(.walk) == nil)
        }
    }

    // MARK: - Helpers

    private static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Points per figure unit on the 170 pt reference, where the drawn still stands: the layout's figure 170 x 0.30 x 1.2 pt tall
    /// over FigurePartArt's 1168 units (SceneRendering's `FigurePlacement.scene`).
    private static let referencePointsPerUnit: Double = 170 * 0.30 * 1.2 / 1168

    private static func loop() -> DrawnFigureLoops.Loop {
        let fonts: [String] = (0..<30).map { "LRDrawnWalk\($0)-Regular" }
        return DrawnFigureLoops.Loop(
            pxPerUnit: 0.157192, originPx: [94.1, 191.6], edgePx: 198, frames: 30, fonts: fonts, files: fonts.map { $0 + ".ttf" }
        )
    }

    private static func parameters(posture: Posture, sketch: SketchFlags) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, recovering: false
        )
    }
}
