import Foundation
import SceneEngine
import SceneRendering
import Testing
@testable import WidgetCore

/// The drawn-figure widget prototype (D-UI-21; the Internal and Beta builds only): which drawing a scene shows, and the drawings'
/// table in `Widget/DrawnFigure/` (read from the repository, as `WidgetCopyTests` reads the string catalog), with its
/// `PROVENANCE.md` beside it.
@Suite("Drawn figure prototype: the drawing for a scene, and the drawings' table")
struct DrawnFigurePrototypeTests {

    @Test("seated for resting and reading, yawning when tired; knees only when recovering; a standing yawn when tired on foot; walking for a walk or a run in the fine column; standing otherwise")
    func drawingByState() {
        for band in SpiritBand.allCases {
            let tired: Bool = band == .low || band == .drained
            for recovering in [false, true] {
                let seen = "\(band) recovering \(recovering)"
                let seat: DrawnFigureDrawing = tired ? .seatedYawn : .seated
                #expect(DrawnFigureDrawing.drawing(posture: .resting, band: band, recovering: recovering) == seat, "\(seen)")
                #expect(DrawnFigureDrawing.drawing(posture: .reading, band: band, recovering: recovering) == seat, "\(seen)")
                let standing: DrawnFigureDrawing = recovering ? .knees : (tired ? .standingYawn : .standing)
                #expect(DrawnFigureDrawing.drawing(posture: .standing, band: band, recovering: recovering) == standing, "\(seen)")
                let onFoot: DrawnFigureDrawing = recovering ? .knees : (tired ? .standingYawn : .walking)
                #expect(DrawnFigureDrawing.drawing(posture: .walking, band: band, recovering: recovering) == onFoot, "\(seen)")
                #expect(DrawnFigureDrawing.drawing(posture: .running, band: band, recovering: recovering) == onFoot, "\(seen)")
            }
        }
        // Spelled out: hands on knees only after a workout; a tired body yawns, head up; the fine column walks.
        #expect(DrawnFigureDrawing.drawing(posture: .walking, band: .steady, recovering: false) == .walking)
        #expect(DrawnFigureDrawing.drawing(posture: .running, band: .high, recovering: false) == .walking)
        #expect(DrawnFigureDrawing.drawing(posture: .walking, band: .low, recovering: false) == .standingYawn)
        #expect(DrawnFigureDrawing.drawing(posture: .standing, band: .drained, recovering: false) == .standingYawn)
        #expect(DrawnFigureDrawing.drawing(posture: .standing, band: .drained, recovering: true) == .knees)
        #expect(DrawnFigureDrawing.drawing(posture: .walking, band: .high, recovering: true) == .knees)
        #expect(DrawnFigureDrawing.drawing(posture: .standing, band: .high, recovering: false) == .standing)
        #expect(DrawnFigureDrawing.drawing(posture: .resting, band: .low, recovering: false) == .seatedYawn)
        #expect(DrawnFigureDrawing.drawing(posture: .reading, band: .drained, recovering: true) == .seatedYawn)
        #expect(DrawnFigureDrawing.drawing(posture: .resting, band: .steady, recovering: true) == .seated)
        #expect(DrawnFigureDrawing.drawing(posture: .reading, band: .high, recovering: false) == .seated)
    }

    @Test("a scene's drawing reads its posture, the band its figure is drawn at and recovering")
    func drawingForParameters() {
        for posture in Posture.allCases {
            for band in SpiritBand.allCases {
                for recovering in [false, true] {
                    let parameters = Self.parameters(posture: posture, spirit: band.spirit, recovering: recovering)
                    let expected = DrawnFigureDrawing.drawing(posture: posture, band: band, recovering: recovering)
                    #expect(DrawnFigureDrawing(parameters: parameters) == expected, "\(posture) \(band) recovering \(recovering)")
                }
            }
        }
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

    @Test("the bundled table: a usable entry for every drawing at 0.48 px a unit, its PNG beside it, the origin pixel inside the picture; the provenance beside it, not in it")
    func bundledTable() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let data: Data = try Data(contentsOf: folder.appendingPathComponent("drawn-figure.json"))
        let manifest = try DrawnFigureManifest.decode(data)
        #expect(Set(manifest.drawings.keys) == Set(DrawnFigureDrawing.allCases.map(\.rawValue)))
        // The shipped table holds the drawings only; how they were made is in PROVENANCE.md, which is not bundled.
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let keys: [String] = (object?.keys).map { $0.sorted() } ?? []
        #expect(keys == ["drawings"], "\(keys)")
        let provenance: String = try String(contentsOf: folder.appendingPathComponent("PROVENANCE.md"), encoding: .utf8)
        let files: [DrawnFigureDrawing: String] = [
            .standing: "drawn-standing", .standingYawn: "drawn-standing-yawn", .walking: "drawn-walking", .knees: "drawn-knees",
            .seated: "drawn-seated", .seatedYawn: "drawn-seated-yawn",
        ]
        for drawing in DrawnFigureDrawing.allCases {
            let entry = try #require(manifest.entry(drawing), "\(drawing)")
            let name: String = try #require(files[drawing], "\(drawing)")
            #expect(entry.file == name + ".png", "\(drawing)")
            #expect(entry.resource.name == name && entry.resource.extension == "png", "\(drawing)")
            #expect(entry.pxPerUnit == 0.48, "\(drawing): every drawing at the reference's scale")
            #expect(provenance.contains(entry.file), "PROVENANCE.md does not say where \(entry.file) comes from")
            let png: Data = try Data(contentsOf: folder.appendingPathComponent(entry.file))
            let size = try #require(Self.pngSize(png), "\(entry.file) is not a PNG")
            let origin = try #require(entry.origin, "\(drawing)")
            #expect(origin.x >= 0 && origin.x <= Double(size.width), "\(drawing): origin x \(origin.x) of \(size.width)")
            #expect(origin.y >= 0 && origin.y <= Double(size.height), "\(drawing): origin y \(origin.y) of \(size.height)")
            // Small enough for a widget's memory: decoded at 4 bytes a pixel, under 1 MB each.
            #expect(size.width * size.height * 4 < 1_000_000, "\(drawing): \(size.width) x \(size.height)")
        }
        // The walking still is her own painting (not generated), placed by her landmarks (PSD pixels, the parts lab's
        // `landmarks.json`): x her hip, y her ground line, the near sole's bottom (`heelN`, the composite's lowest opaque row's
        // bottom edge), each at 0.48 px a unit less the crop's top-left corner on that grid, (258, 130) (PROVENANCE.md).
        let walking = try #require(manifest.entry(.walking)?.origin)
        let art: URL = Self.root.appendingPathComponent("examples/character-parts-lab/art")
        let landmarks: Data = try Data(contentsOf: art.appendingPathComponent("landmarks.json"))
        let joints = try JSONDecoder().decode([String: [Double]].self, from: landmarks)
        let hip: [Double] = try #require(joints["hip"])
        let heel: [Double] = try #require(joints["heelN"])
        #expect(abs(walking.x - (hip[0] * 0.48 - 258)) < 0.01, "\(walking.x)")
        #expect(abs(walking.y - (heel[1] * 0.48 - 130)) < 0.01, "\(walking.y)")
        #expect(provenance.contains("hand-painted original, not generated"))
    }

    @Test("an entry that cannot be placed is refused: no PNG name, no positive finite scale, an origin that is not two finite numbers")
    func unusableEntries() {
        let good = DrawnFigureManifest.Entry(file: "drawn-standing.png", pxPerUnit: 0.48, originPx: [120, 600])
        let bad: [DrawnFigureManifest.Entry] = [
            DrawnFigureManifest.Entry(file: "", pxPerUnit: 0.48, originPx: [120, 600]),
            DrawnFigureManifest.Entry(file: "drawn-standing.jpg", pxPerUnit: 0.48, originPx: [120, 600]),
            DrawnFigureManifest.Entry(file: ".png", pxPerUnit: 0.48, originPx: [120, 600]),
            DrawnFigureManifest.Entry(file: "drawn-standing.png", pxPerUnit: 0, originPx: [120, 600]),
            DrawnFigureManifest.Entry(file: "drawn-standing.png", pxPerUnit: .nan, originPx: [120, 600]),
            DrawnFigureManifest.Entry(file: "drawn-standing.png", pxPerUnit: 0.48, originPx: [120]),
            DrawnFigureManifest.Entry(file: "drawn-standing.png", pxPerUnit: 0.48, originPx: [120, .infinity]),
        ]
        #expect(good.isUsable)
        for entry in bad {
            #expect(!entry.isUsable, "\(entry)")
            let manifest = DrawnFigureManifest(drawings: ["standing": entry, "knees": good])
            #expect(manifest.entry(.standing) == nil, "\(entry)")
            #expect(manifest.entry(.knees) == good)
            #expect(manifest.entry(.seated) == nil)
        }
    }

    // MARK: - Helpers

    private static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private static func parameters(posture: Posture, spirit: Spirit, recovering: Bool) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: spirit,
            posture: posture, keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, recovering: recovering
        )
    }

    private static func parameters(posture: Posture, sketch: SketchFlags) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.4, projectedPosition: nil, weather: .clear, body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1, subtitle: "", ageLine: "",
            sceneVersion: SceneEngine.version, recovering: false
        )
    }

    /// A PNG's width and height from its header (the IHDR chunk, right after the signature); nil for anything else.
    private static func pngSize(_ data: Data) -> (width: Int, height: Int)? {
        let bytes: [UInt8] = Array(data.prefix(24))
        let signature: [UInt8] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
        guard bytes.count == 24, Array(bytes[0..<8]) == signature, Array(bytes[12..<16]) == Array("IHDR".utf8) else { return nil }
        var width = 0, height = 0
        for index in 16..<20 {
            width = width << 8 | Int(bytes[index])
        }
        for index in 20..<24 {
            height = height << 8 | Int(bytes[index])
        }
        return (width, height)
    }
}
