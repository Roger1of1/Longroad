import Foundation
import SceneEngine
import SceneRendering
import Testing
@testable import WidgetCore

/// The drawn-figure widget prototype (D-UI-21; the Internal and Beta builds only): which drawing a scene shows, and the drawings'
/// table in `Widget/DrawnFigure/` (read from the repository, as `WidgetCopyTests` reads the string catalog).
@Suite("Drawn figure prototype: the drawing for a scene, and the drawings' table")
struct DrawnFigurePrototypeTests {

    @Test("seated for resting and reading, yawning when tired; knees when recovering, or standing or walking tired; standing otherwise (walking and running too)")
    func drawingByState() {
        for band in SpiritBand.allCases {
            let tired: Bool = band == .low || band == .drained
            for recovering in [false, true] {
                let seen = "\(band) recovering \(recovering)"
                let seat: DrawnFigureDrawing = tired ? .seatedYawn : .seated
                #expect(DrawnFigureDrawing.drawing(posture: .resting, band: band, recovering: recovering) == seat, "\(seen)")
                #expect(DrawnFigureDrawing.drawing(posture: .reading, band: band, recovering: recovering) == seat, "\(seen)")
                let upright: DrawnFigureDrawing = recovering || tired ? .knees : .standing
                #expect(DrawnFigureDrawing.drawing(posture: .standing, band: band, recovering: recovering) == upright, "\(seen)")
                #expect(DrawnFigureDrawing.drawing(posture: .walking, band: band, recovering: recovering) == upright, "\(seen)")
                let running: DrawnFigureDrawing = recovering ? .knees : .standing
                #expect(DrawnFigureDrawing.drawing(posture: .running, band: band, recovering: recovering) == running, "\(seen)")
            }
        }
        // The tired seat, spelled out: a low or drained band yawns, resting or reading, recovering or not; steady and high do not.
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

    @Test("the bundled table: a usable entry for every drawing, its PNG beside it, the origin pixel inside the picture, a provenance")
    func bundledTable() throws {
        let folder: URL = Self.root.appendingPathComponent("Widget/DrawnFigure")
        let manifest = try DrawnFigureManifest.decode(Data(contentsOf: folder.appendingPathComponent("drawn-figure.json")))
        #expect(!manifest.provenance.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        #expect(Set(manifest.drawings.keys) == Set(DrawnFigureDrawing.allCases.map(\.rawValue)))
        let files: [DrawnFigureDrawing: String] = [
            .standing: "drawn-standing", .knees: "drawn-knees", .seated: "drawn-seated", .seatedYawn: "drawn-seated-yawn",
        ]
        for drawing in DrawnFigureDrawing.allCases {
            let entry = try #require(manifest.entry(drawing), "\(drawing)")
            let name: String = try #require(files[drawing], "\(drawing)")
            #expect(entry.file == name + ".png", "\(drawing)")
            #expect(entry.resource.name == name && entry.resource.extension == "png", "\(drawing)")
            let png: Data = try Data(contentsOf: folder.appendingPathComponent(entry.file))
            let size = try #require(Self.pngSize(png), "\(entry.file) is not a PNG")
            let origin = try #require(entry.origin, "\(drawing)")
            #expect(origin.x >= 0 && origin.x <= Double(size.width), "\(drawing): origin x \(origin.x) of \(size.width)")
            #expect(origin.y >= 0 && origin.y <= Double(size.height), "\(drawing): origin y \(origin.y) of \(size.height)")
            // Small enough for a widget's memory: decoded at 4 bytes a pixel, under 1 MB each.
            #expect(size.width * size.height * 4 < 1_000_000, "\(drawing): \(size.width) x \(size.height)")
        }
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
            let manifest = DrawnFigureManifest(drawings: ["standing": entry, "knees": good], provenance: "test")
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
