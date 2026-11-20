import Foundation
import SceneEngine
import SceneRendering

/// The drawn-figure widget prototype (D-UI-21, 16 November 2026: AI-made frames are allowed for the figure; the Internal and Beta
/// builds' "drawn figure (prototype)" widget, `Widget/DrawnFigure/`): the Hillside Walker's picture with the figure as one of
/// six drawn stills in the illustrator's watercolour manner instead of the rig's figure, the still chosen by the figure's state;
/// since 18 November 2026 each drawing also plays a baked clip on the Home Screen (`DrawnFigureLoops`, `DrawnFigureMotion`). Only the child is drawn so far: the widget shows the child whatever the day's body is. Five of
/// the stills are AI-made; `walking` is her own hand-painted original, its colour brought to the others' (Roger, 17 November
/// 2026; `Widget/DrawnFigure/PROVENANCE.md`).
public enum DrawnFigureDrawing: String, Sendable, CaseIterable, Hashable {
    /// Standing, looking along the road.
    case standing
    /// Standing, yawning: the near hand loosely in front of the open mouth, the elbow forward, the head tipped back and up (the
    /// tired stand and walk; tired keeps the head up, never dropped).
    case standingYawn
    /// Mid-stride, side view, facing right: the illustrator's own painting of the child (her original parts at their painted
    /// places, in her layer order), not generated. Also the run in the fine column: no run is drawn yet.
    case walking
    /// Bent forward, both hands on the knees, catching breath: only after a workout (`recovering`), never for a tired body.
    case knees
    /// Sitting on the ground, leaning back on the far hand, knees up with a gap before the chest, the near hand on the knee (no
    /// book: reading draws it too).
    case seated
    /// The seated drawing yawning: the near hand loosely in front of the open mouth, the elbow out: the tired seat.
    case seatedYawn

    /// The drawing for a posture, the energy band the figure is drawn at and whether the body is recovering from a workout
    /// (`SceneParameters.recovering`). The band's column: tired (low, drained) or fine (steady, high). After the idle-action
    /// research of 17 November 2026 (hands on knees reads as having just exercised, so it stays with recovery; tired yawns):
    /// - resting and reading: `seatedYawn` in the tired column, `seated` otherwise, recovering or not;
    /// - recovering, in any other posture: `knees`;
    /// - standing, walking or running in the tired column: `standingYawn`;
    /// - walking and running in the fine column: `walking`;
    /// - standing in the fine column: `standing`.
    public static func drawing(posture: Posture, band: SpiritBand, recovering: Bool) -> DrawnFigureDrawing {
        let tired: Bool = band == .low || band == .drained
        switch posture {
        case .resting, .reading:
            return tired ? .seatedYawn : .seated
        case .standing:
            if recovering { return .knees }
            return tired ? .standingYawn : .standing
        case .walking, .running:
            if recovering { return .knees }
            return tired ? .standingYawn : .walking
        }
    }

    /// The drawing for a scene: its posture, the band the rig's figure is drawn at (`SceneParameters.figureEnergyBand`) and
    /// `recovering`.
    public init(parameters: SceneParameters) {
        self = Self.drawing(posture: parameters.posture, band: parameters.figureEnergyBand, recovering: parameters.recovering)
    }
}

/// The drawings' table, `drawn-figure.json` beside them in the widget's bundle (`Widget/DrawnFigure/`): for each drawing (keyed by
/// `DrawnFigureDrawing`'s raw value) its PNG, its pixels per figure unit (FigureRig's unit: one pixel of the illustrator's PSD) and
/// the pixel at figure space's origin (the ground point under the standing hip; x, y from the image's top left). How each drawing
/// was made is in `Widget/DrawnFigure/PROVENANCE.md` beside them, which is not bundled.
public struct DrawnFigureManifest: Sendable, Equatable, Decodable {

    public struct Entry: Sendable, Equatable, Decodable {
        /// The PNG's file name in the bundle (`drawn-standing.png`).
        public let file: String
        public let pxPerUnit: Double
        /// `[x, y]`.
        public let originPx: [Double]

        public init(file: String, pxPerUnit: Double, originPx: [Double]) {
            self.file = file
            self.pxPerUnit = pxPerUnit
            self.originPx = originPx
        }

        /// The origin pixel, when the table gives two finite numbers.
        public var origin: (x: Double, y: Double)? {
            guard originPx.count == 2, originPx[0].isFinite, originPx[1].isFinite else { return nil }
            return (originPx[0], originPx[1])
        }

        /// The file's resource name and extension, for `Bundle.url(forResource:withExtension:)`: `drawn-standing` and `png`.
        public var resource: (name: String, extension: String) {
            guard let dot = file.lastIndex(of: "."), dot != file.startIndex else { return (file, "") }
            return (String(file[..<dot]), String(file[file.index(after: dot)...]))
        }

        /// Whether the entry can be placed: a PNG file name, a positive finite scale and an origin.
        public var isUsable: Bool {
            let named: Bool = !resource.name.isEmpty && resource.extension.lowercased() == "png"
            return named && pxPerUnit.isFinite && pxPerUnit > 0 && origin != nil
        }
    }

    public let drawings: [String: Entry]

    public init(drawings: [String: Entry]) {
        self.drawings = drawings
    }

    /// The table in `data` (the JSON file's bytes).
    public static func decode(_ data: Data) throws -> DrawnFigureManifest {
        try JSONDecoder().decode(DrawnFigureManifest.self, from: data)
    }

    /// The entry of `drawing`, when the table has a usable one; nil otherwise (the widget then draws the rig's figure).
    public func entry(_ drawing: DrawnFigureDrawing) -> Entry? {
        guard let entry = drawings[drawing.rawValue], entry.isUsable else { return nil }
        return entry
    }
}
