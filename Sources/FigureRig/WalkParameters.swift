import Foundation

/// The walk's inputs. In JSON they use the parts lab's own names (`template.html`: the `BODY` and `SPIRIT` rows and `state`),
/// so a lab parameter file decodes directly; missing keys keep the defaults and unknown keys are ignored.
///
/// The defaults are the lab's version-5 normal walk, its default state: the level body (`body: 2`), Steady spirit
/// (`spirit: 1`), curve bending at flex 0.8, the round-2 arm swing, stride 1.9, secondary motion on, on the 5° slope.
///
/// | JSON key | Property | Lab |
/// | --- | --- | --- |
/// | `k`, `s` | `spineCurvature`, `strideScale` | `BODY[i].k`, `BODY[i].s` (app: `BodyShape`) |
/// | `pitch`, `lift`, `cad` | `headPitchDegrees`, `footLift`, `cadenceScale` | `SPIRIT[i]` (app: `Spirit`) |
/// | `stride`, `flex`, `arms`, `secondary`, `loopT` | same meaning | `state` |
/// | `slopeDegrees` | `slopeDegrees` | `setSlope(degrees)`, `banks.json` |
/// | `body`, `spirit`, `slope` (decode only) | a lab row index: fills the row's values unless explicit keys are given | `state` |
///
/// Walking only. The old body's cane (`BODY[4].cane`), running, reading and resting are other postures for later; the
/// solver keeps a place for them (`WalkSolver`).
public struct WalkParameters: Sendable, Equatable, Codable {
    /// κ: the lean of the spine's three joints as a share of 40° (spec 10.2 axis one).
    public var spineCurvature: Double
    /// σ: multiplies the step length.
    public var strideScale: Double
    /// Head pitch, degrees; positive raises the head (spec 10.2 axis two).
    public var headPitchDegrees: Double
    /// Foot lift, × the skeleton's.
    public var footLift: Double
    /// Cadence, × the base rate (one cycle in 1.18 s).
    public var cadenceScale: Double
    /// Step length, × the motion lab's (lab round 3: people step about 1.9×, and the art draws that stride).
    public var stride: Double
    /// Curve bending (lab round 5): 0 bends limbs only near the joints, 1 along one smooth curve through hip, knee and ankle
    /// (shoulder, elbow and wrist).
    public var flex: Double
    /// The arm swing.
    public var arms: ArmSwing
    /// Secondary motion: springs on the head and arms, forearm and wrist follow-through, arm drag and the scarf's sway and
    /// flutter. Off, the arms follow their targets at once and the scarf hangs still.
    public var secondary: Bool
    /// The ground's slope, degrees; uphill positive.
    public var slopeDegrees: Double
    /// Loop mode, for widget loops: one cycle lasts exactly this many seconds, breathing is off and the scarf flutters once per
    /// loop, so the whole pose repeats. nil: the normal walk (cycle from the cadence, breathing on).
    public var loopSeconds: Double?

    public init(
        spineCurvature: Double = 0.15, strideScale: Double = 1.0,
        headPitchDegrees: Double = 3, footLift: Double = 0.85, cadenceScale: Double = 1.0,
        stride: Double = 1.9, flex: Double = 0.8, arms: ArmSwing = .round2, secondary: Bool = true,
        slopeDegrees: Double = 5, loopSeconds: Double? = nil
    ) {
        self.spineCurvature = spineCurvature
        self.strideScale = strideScale
        self.headPitchDegrees = headPitchDegrees
        self.footLift = footLift
        self.cadenceScale = cadenceScale
        self.stride = stride
        self.flex = flex
        self.arms = arms
        self.secondary = secondary
        self.slopeDegrees = slopeDegrees
        self.loopSeconds = loopSeconds
    }

    /// The lab's rows: `body` 0–4 (young 2, young 1, level, old 1, old 2), `spirit` 0–3 (Go, Steady, Care, Recover).
    public init(labBody body: Int, labSpirit spirit: Int, slopeDegrees: Double = 5) {
        self.init(slopeDegrees: slopeDegrees)
        applyLabBody(body)
        applyLabSpirit(spirit)
    }

    /// The lab's arm swings.
    public enum ArmSwing: String, Sendable, Equatable, Codable {
        /// Round 2, the default (round 4 restored it): an even swing.
        case round2 = "v2"
        /// Round 3, kept as a lab option: a wider swing that goes further back than forward.
        case round3 = "v3"
    }

    /// The lab's `BODY` rows: κ and σ (spec 10.2; the same values as `SceneConstants.Scene.Body`).
    static let labBodies: [(k: Double, s: Double)] = [(0.00, 1.15), (0.05, 1.05), (0.15, 1.00), (0.35, 0.85), (0.50, 0.70)]
    /// The lab's `SPIRIT` rows: head pitch (degrees), foot lift, cadence.
    static let labSpirits: [(pitch: Double, lift: Double, cad: Double)] = [
        (8, 1.0, 1.10), (3, 0.85, 1.00), (-3, 0.6, 0.90), (-8, 0.4, 0.80),
    ]
    /// The lab's `SLOPE` choices, degrees.
    static let labSlopes: [Double] = [0, 5, 11, 18]

    mutating func applyLabBody(_ index: Int) {
        let row = Self.labBodies[min(max(index, 0), Self.labBodies.count - 1)]
        spineCurvature = row.k
        strideScale = row.s
    }

    mutating func applyLabSpirit(_ index: Int) {
        let row = Self.labSpirits[min(max(index, 0), Self.labSpirits.count - 1)]
        headPitchDegrees = row.pitch
        footLift = row.lift
        cadenceScale = row.cad
    }

    /// One cycle (s): `loopSeconds`, or 1.18 s over the cadence.
    public var cycleDuration: Double {
        if let loop = loopSeconds, loop > 0 { return loop }
        return 1.18 / max(cadenceScale, 0.05)
    }

    // MARK: - Codable, with the lab's names

    private enum CodingKeys: String, CodingKey {
        case k, s, pitch, lift, cad, stride, flex, arms, secondary, slopeDegrees, loopT
        case body, spirit, slope
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        if let body = try container.decodeIfPresent(Int.self, forKey: .body) { applyLabBody(body) }
        if let spirit = try container.decodeIfPresent(Int.self, forKey: .spirit) { applyLabSpirit(spirit) }
        if let slope = try container.decodeIfPresent(Int.self, forKey: .slope) {
            slopeDegrees = Self.labSlopes[min(max(slope, 0), Self.labSlopes.count - 1)]
        }
        spineCurvature = try container.decodeIfPresent(Double.self, forKey: .k) ?? spineCurvature
        strideScale = try container.decodeIfPresent(Double.self, forKey: .s) ?? strideScale
        headPitchDegrees = try container.decodeIfPresent(Double.self, forKey: .pitch) ?? headPitchDegrees
        footLift = try container.decodeIfPresent(Double.self, forKey: .lift) ?? footLift
        cadenceScale = try container.decodeIfPresent(Double.self, forKey: .cad) ?? cadenceScale
        stride = try container.decodeIfPresent(Double.self, forKey: .stride) ?? stride
        flex = try container.decodeIfPresent(Double.self, forKey: .flex) ?? flex
        arms = try container.decodeIfPresent(ArmSwing.self, forKey: .arms) ?? arms
        secondary = try container.decodeIfPresent(Bool.self, forKey: .secondary) ?? secondary
        slopeDegrees = try container.decodeIfPresent(Double.self, forKey: .slopeDegrees) ?? slopeDegrees
        loopSeconds = try container.decodeIfPresent(Double.self, forKey: .loopT) ?? loopSeconds
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(spineCurvature, forKey: .k)
        try container.encode(strideScale, forKey: .s)
        try container.encode(headPitchDegrees, forKey: .pitch)
        try container.encode(footLift, forKey: .lift)
        try container.encode(cadenceScale, forKey: .cad)
        try container.encode(stride, forKey: .stride)
        try container.encode(flex, forKey: .flex)
        try container.encode(arms, forKey: .arms)
        try container.encode(secondary, forKey: .secondary)
        try container.encode(slopeDegrees, forKey: .slopeDegrees)
        try container.encodeIfPresent(loopSeconds, forKey: .loopT)
    }
}
