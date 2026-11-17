import Foundation
import SceneEngine
import SceneRendering

/// The drawn-figure widget prototype (D-UI-21, 16 November 2026: AI-made frames are allowed for the figure; the Internal and Beta
/// builds' "drawn figure (prototype)" widget, `Widget/DrawnFigure/`): the Hillside Walker's picture with the figure as one of
/// four drawn stills in the illustrator's watercolour manner instead of the rig's figure. A widget cannot animate, so the still is
/// chosen by the figure's state. Only the child is drawn so far: the widget shows the child whatever the day's body is.
public enum DrawnFigureDrawing: String, Sendable, CaseIterable, Hashable {
    /// Standing, looking along the road. Also the walk and the run: neither is drawn yet.
    case standing
    /// Bent forward, both hands on the knees, catching breath.
    case knees
    /// Sitting on the ground, knees drawn up (no book: reading draws it too).
    case seated
    /// Sitting on the ground, the near hand over the mouth, yawning: the tired seat.
    case seatedYawn

    /// The drawing for a posture, the energy band the figure is drawn at and whether the body is recovering from a workout
    /// (`SceneParameters.recovering`):
    /// - resting and reading: `seatedYawn` with a tired band (low, drained), `seated` otherwise, recovering or not;
    /// - recovering, in any other posture: `knees`;
    /// - standing or walking with a tired band: `knees`;
    /// - otherwise (a fine band, or a run): `standing`.
    public static func drawing(posture: Posture, band: SpiritBand, recovering: Bool) -> DrawnFigureDrawing {
        let tired: Bool = band == .low || band == .drained
        switch posture {
        case .resting, .reading:
            return tired ? .seatedYawn : .seated
        case .standing, .walking:
            return recovering || tired ? .knees : .standing
        case .running:
            return recovering ? .knees : .standing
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
/// the pixel at figure space's origin (the ground point under the standing hip; x, y from the image's top left); and how the
/// drawings were made (`provenance`: the models, the references and the matte).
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
    public let provenance: String

    public init(drawings: [String: Entry], provenance: String) {
        self.drawings = drawings
        self.provenance = provenance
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
