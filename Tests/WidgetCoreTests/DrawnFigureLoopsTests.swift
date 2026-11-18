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

    @Test("walking plays the walk, standing the stand; every other drawing stays a still")
    func loopByDrawing() {
        let expected: [DrawnFigureDrawing: DrawnFigureLoopName?] = [
            .walking: .walk, .standing: .stand, .standingYawn: nil, .knees: nil, .seated: nil, .seatedYawn: nil,
        ]
        for drawing in DrawnFigureDrawing.allCases {
            #expect(drawing.loop == expected[drawing] ?? nil, "\(drawing)")
        }
    }

    @Test("a loop plays only on a full-colour small or medium widget with nothing reduced and the background shown; the environment is asked before the drawing")
    func stillWherever() {
        typealias Environment = DrawnFigureMotion.Environment
        let home = Environment.homeScreen
        #expect(DrawnFigureMotion.decide(drawing: .walking, figureSketch: false, environment: home) == .play(.walk))
        #expect(DrawnFigureMotion.decide(drawing: .standing, figureSketch: false, environment: home) == .play(.stand))
        var medium = home
        medium.family = .systemMedium
        #expect(DrawnFigureMotion.decide(drawing: .walking, figureSketch: false, environment: medium) == .play(.walk))

        let cases: [(Environment, DrawnFigureMotion.Still)] = [
            (Environment(reduceMotion: true), .reduceMotion),
            (Environment(luminanceReduced: true), .luminanceReduced),
            (Environment(fullColor: false), .notFullColor),
            (Environment(showsContainerBackground: false), .noContainerBackground),
            (Environment(family: .other), .family),
            (Environment(family: .other, fullColor: false, reduceMotion: true), .reduceMotion),
        ]
        for (environment, reason) in cases {
            for drawing in DrawnFigureDrawing.allCases {
                for sketch in [false, true] {
                    let decision = DrawnFigureMotion.decide(drawing: drawing, figureSketch: sketch, environment: environment)
                    #expect(decision == .still(reason), "\(drawing) sketch \(sketch) in \(environment)")
                }
            }
        }
        #expect(DrawnFigureMotion.decide(drawing: .walking, figureSketch: true, environment: home) == .still(.sketch))
        for drawing in [DrawnFigureDrawing.standingYawn, .knees, .seated, .seatedYawn] {
            #expect(DrawnFigureMotion.decide(drawing: drawing, figureSketch: false, environment: home) == .still(.noLoop(drawing)))
        }
    }

    @Test("a scene's decision reads its drawing and whether its figure is sketched")
    func decisionForParameters() {
        for posture in Posture.allCases {
            for sketch in [SketchFlags(), [.figureSketch], [.dashedGround]] {
                let parameters = Self.parameters(posture: posture, sketch: sketch)
                let expected = DrawnFigureMotion.decide(
                    drawing: DrawnFigureDrawing(parameters: parameters), figureSketch: sketch.contains(.figureSketch),
                    environment: .homeScreen
                )
                #expect(DrawnFigureMotion.decide(parameters: parameters, environment: .homeScreen) == expected, "\(posture) \(sketch)")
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

    @Test("the bundled table: a usable walk of 30 fonts, each file beside it, the origin inside the square tile; every font name the loop plays with, the shutter last")
    func bundledTable() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        #expect(table.isReadable)
        let walk = try #require(table.loop(.walk), "no usable walk loop")
        #expect(walk.files == walk.fonts.map { $0 + ".ttf" })
        let origin = try #require(walk.origin)
        #expect(origin.x > 0 && origin.x < Double(walk.edgePx) && origin.y > 0 && origin.y < Double(walk.edgePx), "\(origin)")
        // The still's scale in the widget at 2x of the 170 pt reference: 170 x 0.30 x 1.2 pt over 1168 figure units, twice.
        #expect(abs(walk.pxPerUnit - 2 * 170 * 0.30 * 1.2 / 1168) < 1e-5, "\(walk.pxPerUnit)")
        #expect(walk.edgePx * walk.edgePx * 4 * walk.frames < 6_000_000, "decoded \(walk.edgePx) px tiles")
        for file in walk.files + [table.blinkFile] {
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
        }
        #expect(table.fontNames(.walk) == walk.fonts + [table.blinkFont])
        if table.loop(.stand) == nil {
            #expect(table.fontNames(.stand).isEmpty)
        }
    }

    @Test("a loop or a table that cannot be played is refused: too few fonts, no scale, no origin, no tile; another format, a later version, another frame rate")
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

    private static func loop() -> DrawnFigureLoops.Loop {
        let fonts: [String] = (0..<30).map { "LRDrawnWalk\($0)-Regular" }
        return DrawnFigureLoops.Loop(
            pxPerUnit: 0.104795, originPx: [59.1, 127.4], edgePx: 131, frames: 30, fonts: fonts, files: fonts.map { $0 + ".ttf" }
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
