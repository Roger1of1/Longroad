import Foundation

/// The walk's inputs. In JSON they use the parts lab's own names, so the lab's files decode directly; missing keys keep the
/// defaults and unknown keys are ignored.
///
/// - The gait: `WalkGait`, one of the lab's walk parameter sets (`examples/character-parts-lab/walk-variants.json`), its
///   keys flat beside the others; `walk` ("A", "B", "C") picks a preset that explicit gait keys then refine.
/// - The body and the spirit: the lab's row indices `body` (0–4: young 2, young 1, level, old 1, old 2) and `spirit` (0–3:
///   Go, Steady, Care, Recover), or the values by the app's names (`BodyShape`, `Spirit`): `spineCurvature` (κ),
///   `strideScale` (σ), `headPitchDegrees`, `footLift`, `cadenceScale`. (The lab's own field for the spirit's foot lift is
///   `lift`, which in a walk set means the swing's lift.)
/// - The lab's state: `flex`, `arms`, `secondary`, `loopT`; the slope as `slopeDegrees` or the lab's index `slope` (0, 5,
///   11, 18°).
///
/// The defaults are the normal walk of `walk-variants.json`: young body, Steady, 5°, with the gait `defaultGait` (set C,
/// Roger's choice). The run (9 November 2026) is a gait too, `WalkGait.run`: the scene's running posture plays it (SceneRendering's
/// `RigPoseSource`). The old body's cane, reading and resting are other postures.
public struct WalkParameters: Sendable, Equatable, Codable {
    /// The gait the defaults use: C, Roger's choice for the normal walk (28 October 2026). Changing it is this one line.
    public static let defaultGait = WalkGait.c

    /// κ: the lean of the spine's three joints as a share of 40° (spec 10.2 axis one).
    public var spineCurvature: Double
    /// σ: multiplies the step length.
    public var strideScale: Double
    /// Head pitch, degrees; positive raises the head (spec 10.2 axis two).
    public var headPitchDegrees: Double
    /// The spirit's foot lift: multiplies the gait's swing lift.
    public var footLift: Double
    /// Cadence: divides the gait's cycle.
    public var cadenceScale: Double
    /// The gait.
    public var gait: WalkGait
    /// Curve bending (lab round 5): 0 bends limbs only near the joints, 1 along one smooth curve through hip, knee and ankle
    /// (shoulder, elbow and wrist).
    public var flex: Double
    /// The arm swing.
    public var arms: ArmSwing
    /// Secondary motion: springs on the head and arms, forearm and wrist follow-through, arm drag and the scarf's springs
    /// (`ScarfModel`). Off, the arms follow their targets at once and the scarf hangs as at rest.
    public var secondary: Bool
    /// The ground's slope, degrees; uphill positive.
    public var slopeDegrees: Double
    /// Loop mode, for widget loops: one cycle lasts exactly this many seconds, breathing and the scarf's drift are off, so the
    /// whole pose repeats. nil: the normal walk (cycle from the gait and cadence, breathing on).
    public var loopSeconds: Double?

    public init(
        spineCurvature: Double = 0, strideScale: Double = 1.15,
        headPitchDegrees: Double = 3, footLift: Double = 0.85, cadenceScale: Double = 1.0,
        gait: WalkGait = WalkParameters.defaultGait,
        flex: Double = 0.8, arms: ArmSwing = .round2, secondary: Bool = true,
        slopeDegrees: Double = 5, loopSeconds: Double? = nil
    ) {
        self.spineCurvature = spineCurvature
        self.strideScale = strideScale
        self.headPitchDegrees = headPitchDegrees
        self.footLift = footLift
        self.cadenceScale = cadenceScale
        self.gait = gait
        self.flex = flex
        self.arms = arms
        self.secondary = secondary
        self.slopeDegrees = slopeDegrees
        self.loopSeconds = loopSeconds
    }

    /// The lab's rows: `body` 0–4 (young 2, young 1, level, old 1, old 2), `spirit` 0–3 (Go, Steady, Care, Recover).
    public init(labBody body: Int, labSpirit spirit: Int, gait: WalkGait = WalkParameters.defaultGait, slopeDegrees: Double = 5) {
        self.init(gait: gait, slopeDegrees: slopeDegrees)
        applyLabBody(body)
        applyLabSpirit(spirit)
    }

    /// The lab's arm swings.
    public enum ArmSwing: String, Sendable, Equatable, Codable {
        /// Round 2, the default (round 4 restored it): the gait's swing.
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

    /// One cycle (s): `loopSeconds`, or the gait's cycle over the cadence (both held in range, as `walkable` holds them; a run
    /// takes `cadenceGain` of the cadence's change).
    public var cycleDuration: Double { cycle(of: gait.walkable) }

    /// One cycle (s) of `gait` at this cadence (the lab's `gaitCfg` T): `loopSeconds`, or the gait's cycle over the cadence, of
    /// which a gait with a `cadenceGain` other than 1 takes that share of the change.
    func cycle(of gait: WalkGait) -> Double {
        if let loop = loopSeconds, loop > 0 { return loop }
        let cadence = cadenceScale.isFinite ? max(cadenceScale, 0.05) : 1
        if gait.cadenceGain == 1 { return gait.cycle / cadence }
        return gait.cycle / max(1 + gait.cadenceGain * (cadence - 1), 0.05)
    }

    /// The parameters as the walk reads them: the gait's divisors in range (`WalkGait.walkable`) and a cadence that is a
    /// number (the cycle divides by it).
    var walkable: WalkParameters {
        var p = self
        p.gait = gait.walkable
        if !cadenceScale.isFinite { p.cadenceScale = 1 }
        return p
    }

    /// How far the hip travels in one cycle, PSD px along the horizontal (two steps; a run's shortened on a slope by `strideSlope`).
    public var distancePerCycle: Double {
        let level = 2 * gait.stepLen * gait.stride * strideScale * cos(slopeDegrees * RigMath.degree)
        guard gait.strideSlope != 0 else { return level * RigSkeleton.unit }
        return level * (1 - gait.strideSlope * abs(tan(slopeDegrees * RigMath.degree))) * RigSkeleton.unit
    }

    // MARK: - Codable, with the lab's names

    private enum CodingKeys: String, CodingKey {
        case spineCurvature, strideScale, headPitchDegrees, footLift, cadenceScale
        case flex, arms, secondary, slopeDegrees, loopT
        case body, spirit, slope, walk
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        if let body = try container.decodeIfPresent(Int.self, forKey: .body) { applyLabBody(body) }
        if let spirit = try container.decodeIfPresent(Int.self, forKey: .spirit) { applyLabSpirit(spirit) }
        if let slope = try container.decodeIfPresent(Int.self, forKey: .slope) {
            slopeDegrees = Self.labSlopes[min(max(slope, 0), Self.labSlopes.count - 1)]
        }
        let preset = try container.decodeIfPresent(String.self, forKey: .walk).flatMap(WalkGait.preset(named:)) ?? gait
        gait = try WalkGait(from: decoder, defaults: preset)
        spineCurvature = try container.decodeIfPresent(Double.self, forKey: .spineCurvature) ?? spineCurvature
        strideScale = try container.decodeIfPresent(Double.self, forKey: .strideScale) ?? strideScale
        headPitchDegrees = try container.decodeIfPresent(Double.self, forKey: .headPitchDegrees) ?? headPitchDegrees
        footLift = try container.decodeIfPresent(Double.self, forKey: .footLift) ?? footLift
        cadenceScale = try container.decodeIfPresent(Double.self, forKey: .cadenceScale) ?? cadenceScale
        flex = try container.decodeIfPresent(Double.self, forKey: .flex) ?? flex
        arms = try container.decodeIfPresent(ArmSwing.self, forKey: .arms) ?? arms
        secondary = try container.decodeIfPresent(Bool.self, forKey: .secondary) ?? secondary
        slopeDegrees = try container.decodeIfPresent(Double.self, forKey: .slopeDegrees) ?? slopeDegrees
        loopSeconds = try container.decodeIfPresent(Double.self, forKey: .loopT) ?? loopSeconds
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(spineCurvature, forKey: .spineCurvature)
        try container.encode(strideScale, forKey: .strideScale)
        try container.encode(headPitchDegrees, forKey: .headPitchDegrees)
        try container.encode(footLift, forKey: .footLift)
        try container.encode(cadenceScale, forKey: .cadenceScale)
        try container.encode(flex, forKey: .flex)
        try container.encode(arms, forKey: .arms)
        try container.encode(secondary, forKey: .secondary)
        try container.encode(slopeDegrees, forKey: .slopeDegrees)
        try container.encodeIfPresent(loopSeconds, forKey: .loopT)
        try gait.encode(to: encoder)
    }
}

/// A walk parameter set (`walk-variants.json` on `claude/walk-lab`; its README, "Walk variants"), by the lab's own keys.
/// Lengths in lab units (240 PSD px, about the thigh; `LEG` = thigh + shin = 1.93), angles in degrees, times in seconds,
/// shares of a cycle or of stance as fractions.
public struct WalkGait: Sendable, Equatable, Codable {
    /// One cycle (two steps) at Steady, s: the cycle is `cycle / cadence`.
    public var cycle: Double
    /// The base step: a step is `stepLen × stride × σ`; the hip travels two steps per cycle (× cos slope).
    public var stepLen: Double
    public var stride: Double
    /// The share of the cycle a foot stands.
    public var beta: Double
    /// Where the heel lands: `0.5 × D × beta + bias` ahead of the hip, plus `biasSlope` per unit tangent of the slope.
    public var bias: Double
    public var biasSlope: Double
    /// Swing lift: `lift × spirit lift + liftBase`, a smooth bump at mid-swing.
    public var lift: Double
    public var liftBase: Double
    /// Shares of stance: heel strike to flat foot, and where the heel starts to rise.
    public var rollIn: Double
    public var heelRise: Double
    /// The foot's toe-up angle at heel strike, and its pitch at toe-off (negative: heel up), degrees against the ground.
    public var strike: Double
    public var push: Double
    /// The wanted hip bob (twice a cycle) and where in the cycle it is lowest.
    public var bobAmp: Double
    public var bobPhase: Double
    /// Hip height: the wanted height (`hipReach × LEG` over the ankle height, plus the bob), held within `footReach × LEG`
    /// of both ankle targets, as a smooth minimum of softness `hipSoft`.
    public var hipReach: Double
    public var footReach: Double
    public var hipSoft: Double
    /// The hip's smoothing spring follows its target's velocity, so it does not trail a falling hip.
    public var hipTrack: Bool
    /// The share of the leg's full length past which the knee IK eases.
    public var ikSoft: Double
    /// Forward lean while walking, and its wobble twice a cycle, degrees.
    public var lean: Double
    public var leanSway: Double
    /// Upper-arm swing either side of hanging, degrees (× (0.75 + 0.25 σ) × (0.8 + 0.2 spirit lift)).
    public var armAmp: Double
    /// Elbow bend at the back of the swing, and its growth (× 2) towards the front, degrees.
    public var elbow: Double
    public var elbowSwing: Double
    /// The run's keys (9 November 2026; the lab's README, "The run"). Each default is the walk's, and a walk set leaves the walk's
    /// arithmetic exactly as it was: where the swing's lift peaks (0.5, the walk's bump); the share of the spirit's cadence change
    /// the gait takes (1); forward lean per degree of slope (0.3); how much the step shortens per unit tangent of the slope, uphill
    /// and down (0); degrees the arm swing's centre moves forward (0); and how far (lab units) a foot in the air stops holding the
    /// hip down for most of its swing, so the hip rises through a flight (0); the share of the arm's swing speed the forearm's
    /// and wrist's follow-through and the arm's bow read (1: a run's arm swings twice as fast and would hold them at their limits);
    /// and the share of the arm's and the elbow's springs' lag their swings lead by, with their amplitudes raised by the same share
    /// of what the springs lose (0; the run's arms, 9 November 2026: `WalkSolver.springLag`).
    public var liftPeak: Double = 0.5
    public var cadenceGain: Double = 1
    public var leanSlope: Double = 0.3
    public var strideSlope: Double = 0
    public var armOffset: Double = 0
    public var airReach: Double = 0
    public var followThrough: Double = 1
    public var armLead: Double = 0

    /// Whether this is the run's gait, the run on a body's legs included (a body scales the gait's lengths, so it is not equal to
    /// `WalkGait.run`): a flight through the swing (`airReach`) and the arms leading their springs' lag (`armLead`), which no walk set has.
    public var isRun: Bool { airReach > 0 && armLead > 0 }

    /// A: the lab as it was (version 5, reviewed by Roger on 24 October 2026).
    public static let a = WalkGait(
        cycle: 1.18, stepLen: 0.62, stride: 1.9, beta: 0.6, bias: 0.06, biasSlope: 0, lift: 0.16, liftBase: 0.03,
        rollIn: 0.14, heelRise: 0.6, strike: 14, push: -32, bobAmp: 0.035, bobPhase: 0.1, hipReach: 0.99, footReach: 0.955,
        hipSoft: 0.045, hipTrack: false, ikSoft: 0.965, lean: 2, leanSway: 0.8, armAmp: 20, elbow: 14, elbowSwing: 8)
    /// B: somewhat larger (recommended): stride +15 %, standing tall on the stance leg, the same beat.
    public static let b = WalkGait(
        cycle: 1.18, stepLen: 0.62, stride: 2.185, beta: 0.6, bias: -0.294, biasSlope: 1.95, lift: 0.22, liftBase: 0.03,
        rollIn: 0.14, heelRise: 0.45, strike: 18, push: -60, bobAmp: 0.05, bobPhase: 0.085, hipReach: 1.033, footReach: 0.996,
        hipSoft: 0.038, hipTrack: true, ikSoft: 0.997, lean: 2, leanSway: 0.8, armAmp: 23, elbow: 14, elbowSwing: 8)
    /// C: larger: stride +30 %, a 1.08 s beat.
    public static let c = WalkGait(
        cycle: 1.08, stepLen: 0.62, stride: 2.47, beta: 0.6, bias: -0.321, biasSlope: 1.95, lift: 0.26, liftBase: 0.03,
        rollIn: 0.14, heelRise: 0.545, strike: 20, push: -60, bobAmp: 0.048, bobPhase: 0.132, hipReach: 0.99, footReach: 0.996,
        hipSoft: 0.038, hipTrack: true, ikSoft: 0.997, lean: 2, leanSway: 0.8, armAmp: 26, elbow: 14, elbowSwing: 8)
    /// The run (9 November 2026; `walk-variants.json` `runs.run`, the lab's README "The run"): a jog of 171 steps a minute at Steady,
    /// a third of the cycle on each foot (a flight every step), the heel kicked up early in the swing, a forward lean that grows
    /// uphill, a step that shortens on slopes, bent elbows and a wider arm swing. The scene's running posture plays it.
    public static let run = WalkGait(
        cycle: 0.70, stepLen: 1.10, stride: 1.9, beta: 0.33, bias: -0.38, biasSlope: 0.6, lift: 0.55, liftBase: 0.05,
        rollIn: 0.12, heelRise: 0.42, strike: 8, push: -40, bobAmp: 0.07, bobPhase: 0.175, hipReach: 0.92, footReach: 0.98,
        hipSoft: 0.04, hipTrack: true, ikSoft: 0.98, lean: 8, leanSway: 1.2, armAmp: 30, elbow: 80, elbowSwing: 6,
        liftPeak: 0.4, cadenceGain: 0.6, leanSlope: 0.5, strideSlope: 0.6, armOffset: -19.3, airReach: 0.08, followThrough: 0.2,
        armLead: 1)

    // Walks by age (walk-variants.json `middle`, `older`, `child`; the lab README, "Walks by age"; 30 October 2026). Written in the
    // reference figure's units, as A to C are: a body with other legs scales their lengths by its own (`FigureBody`). Roger has
    // reviewed none of them; C stays the normal walk.

    /// Middle-aged: a little steadier than C, a 1.12 s beat, somewhat shorter steps and less push-off, a little more knee and lean.
    public static let middle = WalkGait(
        cycle: 1.12, stepLen: 0.62, stride: 2.4, beta: 0.61, bias: -0.312, biasSlope: 1.95, lift: 0.24, liftBase: 0.03,
        rollIn: 0.14, heelRise: 0.56, strike: 18, push: -54, bobAmp: 0.045, bobPhase: 0.132, hipReach: 0.985, footReach: 0.993,
        hipSoft: 0.038, hipTrack: true, ikSoft: 0.994, lean: 3, leanSway: 0.7, armAmp: 23, elbow: 16, elbowSwing: 7)
    /// Older: shorter steps, a slower beat, more knee bend, a forward lean and less arm swing.
    public static let older = WalkGait(
        cycle: 1.16, stepLen: 0.62, stride: 2.17, beta: 0.63, bias: -0.282, biasSlope: 1.95, lift: 0.18, liftBase: 0.03,
        rollIn: 0.12, heelRise: 0.62, strike: 12, push: -42, bobAmp: 0.034, bobPhase: 0.132, hipReach: 0.965, footReach: 0.984,
        hipSoft: 0.04, hipTrack: true, ikSoft: 0.984, lean: 6, leanSway: 0.5, armAmp: 15, elbow: 22, elbowSwing: 5)
    /// A child: C's stride with a quicker beat (0.84 s), a higher swing and a livelier arm.
    public static let child = WalkGait(
        cycle: 0.84, stepLen: 0.62, stride: 2.47, beta: 0.59, bias: -0.321, biasSlope: 1.95, lift: 0.28, liftBase: 0.03,
        rollIn: 0.14, heelRise: 0.545, strike: 18, push: -55, bobAmp: 0.05, bobPhase: 0.132, hipReach: 0.99, footReach: 0.996,
        hipSoft: 0.038, hipTrack: true, ikSoft: 0.997, lean: 1, leanSway: 1, armAmp: 28, elbow: 12, elbowSwing: 8)
    /// The reference figure on a child day (walk-variants.json `childDay`; the action pruning, 14 November 2026,
    /// docs/research/2026-11-14-action-pruning.md section 5): C with about half the way to `child` in each key, a 1.00 s beat, a
    /// higher swing, a livelier arm and bob, a little less lean. `child`'s 0.84 s beat scurries on the reference's adult legs; the
    /// reference without a level walks C (`preset(forAge:)` keeps `byAge`), and the scene picks this one by the day's age.
    public static let childDay = WalkGait(
        cycle: 1.0, stepLen: 0.62, stride: 2.47, beta: 0.595, bias: -0.321, biasSlope: 1.95, lift: 0.28, liftBase: 0.03,
        rollIn: 0.14, heelRise: 0.545, strike: 19, push: -57.5, bobAmp: 0.052, bobPhase: 0.132, hipReach: 0.99, footReach: 0.996,
        hipSoft: 0.038, hipTrack: true, ikSoft: 0.997, lean: 1.5, leanSway: 0.9, armAmp: 28, elbow: 13, elbowSwing: 8)

    /// The preset a walk-variants.json key names, as the lab's `walk` state and character.json's `walk` name it: a set's letter
    /// ("A", "B", "C", either case), an age's walk ("middle", "older", "child", "childDay"), or the run ("run").
    public static func preset(named name: String) -> WalkGait? {
        switch name {
        case "middle": return .middle
        case "older": return .older
        case "child": return .child
        case "childDay": return .childDay
        default: break
        }
        switch name.uppercased() {
        case "A": return .a
        case "B": return .b
        case "C": return .c
        case "RUN": return .run
        default: return nil
        }
    }

    /// The walk an age walks by default (walk-variants.json `byAge`; character.json's `walk` overrides it): `child`, `young` (C),
    /// `middle`, `old`; nil for another name.
    public static func preset(forAge age: String) -> WalkGait? {
        switch age {
        case "child": .child
        case "young": .c
        case "middle": .middle
        case "old": .older
        default: nil
        }
    }

    /// The two gaits mixed key by key, `w` of the way from `a` to `b` (the lab's `gaitMix`: `x + (y - x) w`; the flag is `b`'s from
    /// halfway): a change of gait under way.
    static func mixed(_ a: WalkGait, _ b: WalkGait, _ w: Double) -> WalkGait {
        func m(_ x: Double, _ y: Double) -> Double { x + (y - x) * w }
        return WalkGait(
            cycle: m(a.cycle, b.cycle), stepLen: m(a.stepLen, b.stepLen), stride: m(a.stride, b.stride), beta: m(a.beta, b.beta),
            bias: m(a.bias, b.bias), biasSlope: m(a.biasSlope, b.biasSlope), lift: m(a.lift, b.lift), liftBase: m(a.liftBase, b.liftBase),
            rollIn: m(a.rollIn, b.rollIn), heelRise: m(a.heelRise, b.heelRise), strike: m(a.strike, b.strike), push: m(a.push, b.push),
            bobAmp: m(a.bobAmp, b.bobAmp), bobPhase: m(a.bobPhase, b.bobPhase), hipReach: m(a.hipReach, b.hipReach),
            footReach: m(a.footReach, b.footReach), hipSoft: m(a.hipSoft, b.hipSoft), hipTrack: w < 0.5 ? a.hipTrack : b.hipTrack,
            ikSoft: m(a.ikSoft, b.ikSoft), lean: m(a.lean, b.lean), leanSway: m(a.leanSway, b.leanSway), armAmp: m(a.armAmp, b.armAmp),
            elbow: m(a.elbow, b.elbow), elbowSwing: m(a.elbowSwing, b.elbowSwing), liftPeak: m(a.liftPeak, b.liftPeak),
            cadenceGain: m(a.cadenceGain, b.cadenceGain), leanSlope: m(a.leanSlope, b.leanSlope), strideSlope: m(a.strideSlope, b.strideSlope),
            armOffset: m(a.armOffset, b.armOffset), airReach: m(a.airReach, b.airReach), followThrough: m(a.followThrough, b.followThrough),
            armLead: m(a.armLead, b.armLead))
    }

    public init(
        cycle: Double, stepLen: Double, stride: Double, beta: Double, bias: Double, biasSlope: Double, lift: Double,
        liftBase: Double, rollIn: Double, heelRise: Double, strike: Double, push: Double, bobAmp: Double, bobPhase: Double,
        hipReach: Double, footReach: Double, hipSoft: Double, hipTrack: Bool, ikSoft: Double, lean: Double, leanSway: Double,
        armAmp: Double, elbow: Double, elbowSwing: Double, liftPeak: Double = 0.5, cadenceGain: Double = 1, leanSlope: Double = 0.3,
        strideSlope: Double = 0, armOffset: Double = 0, airReach: Double = 0, followThrough: Double = 1, armLead: Double = 0
    ) {
        self.cycle = cycle
        self.stepLen = stepLen
        self.stride = stride
        self.beta = beta
        self.bias = bias
        self.biasSlope = biasSlope
        self.lift = lift
        self.liftBase = liftBase
        self.rollIn = rollIn
        self.heelRise = heelRise
        self.strike = strike
        self.push = push
        self.bobAmp = bobAmp
        self.bobPhase = bobPhase
        self.hipReach = hipReach
        self.footReach = footReach
        self.hipSoft = hipSoft
        self.hipTrack = hipTrack
        self.ikSoft = ikSoft
        self.lean = lean
        self.leanSway = leanSway
        self.armAmp = armAmp
        self.elbow = elbow
        self.elbowSwing = elbowSwing
        self.liftPeak = liftPeak
        self.cadenceGain = cadenceGain
        self.leanSlope = leanSlope
        self.strideSlope = strideSlope
        self.armOffset = armOffset
        self.airReach = airReach
        self.followThrough = followThrough
        self.armLead = armLead
    }

    private enum CodingKeys: String, CodingKey {
        case cycle, stepLen, stride, beta, bias, biasSlope, lift, liftBase, rollIn, heelRise, strike, push
        case bobAmp, bobPhase, hipReach, footReach, hipSoft, hipTrack, ikSoft, lean, leanSway, armAmp, elbow, elbowSwing
        case liftPeak, cadenceGain, leanSlope, strideSlope, armOffset, airReach, followThrough, armLead
    }

    public init(from decoder: Decoder) throws {
        try self.init(from: decoder, defaults: WalkParameters.defaultGait)
    }

    /// Whether every value the walk divides by is in its range: `cycle`, `hipSoft` and `rollIn` above 0, `beta` (the stance's
    /// share) and `liftPeak` above 0 and below 1, `ikSoft` below 1. A set outside it would put a zero under a division (a NaN
    /// pose, which draws nothing) or turn the walk inside out.
    public var isWalkable: Bool {
        Self.inRange(.cycle, cycle) && Self.inRange(.hipSoft, hipSoft) && Self.inRange(.rollIn, rollIn) && Self.inRange(.beta, beta)
            && Self.inRange(.ikSoft, ikSoft) && Self.inRange(.liftPeak, liftPeak)
    }

    /// The gait as the walk reads it: each value the walk divides by that is out of its range (`isWalkable`) replaced by the
    /// default set's. Decoding refuses such a set; one built or changed in code walks as this.
    var walkable: WalkGait {
        guard !isWalkable else { return self }
        let fallback = WalkParameters.defaultGait
        var gait = self
        if !Self.inRange(.cycle, cycle) { gait.cycle = fallback.cycle }
        if !Self.inRange(.hipSoft, hipSoft) { gait.hipSoft = fallback.hipSoft }
        if !Self.inRange(.rollIn, rollIn) { gait.rollIn = fallback.rollIn }
        if !Self.inRange(.beta, beta) { gait.beta = fallback.beta }
        if !Self.inRange(.ikSoft, ikSoft) { gait.ikSoft = fallback.ikSoft }
        if !Self.inRange(.liftPeak, liftPeak) { gait.liftPeak = fallback.liftPeak }
        return gait
    }

    /// The values the walk divides by, by key.
    private var divisors: [(key: CodingKeys, value: Double)] {
        [(.cycle, cycle), (.hipSoft, hipSoft), (.rollIn, rollIn), (.beta, beta), (.ikSoft, ikSoft), (.liftPeak, liftPeak)]
    }

    private static func inRange(_ key: CodingKeys, _ value: Double) -> Bool {
        switch key {
        case .beta, .liftPeak: value > 0 && value < 1
        case .ikSoft: value < 1 && value.isFinite
        default: value > 0 && value.isFinite
        }
    }

    /// Decodes the keys present over `defaults` (a set's `label` and `caption` are ignored). A value the walk divides by out of
    /// its range (`isWalkable`) is a data error.
    init(from decoder: Decoder, defaults: WalkGait) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func number(_ key: CodingKeys, _ fallback: Double) throws -> Double { try c.decodeIfPresent(Double.self, forKey: key) ?? fallback }
        let d = defaults
        self.init(
            cycle: try number(.cycle, d.cycle), stepLen: try number(.stepLen, d.stepLen), stride: try number(.stride, d.stride),
            beta: try number(.beta, d.beta), bias: try number(.bias, d.bias), biasSlope: try number(.biasSlope, d.biasSlope),
            lift: try number(.lift, d.lift), liftBase: try number(.liftBase, d.liftBase), rollIn: try number(.rollIn, d.rollIn),
            heelRise: try number(.heelRise, d.heelRise), strike: try number(.strike, d.strike), push: try number(.push, d.push),
            bobAmp: try number(.bobAmp, d.bobAmp), bobPhase: try number(.bobPhase, d.bobPhase),
            hipReach: try number(.hipReach, d.hipReach), footReach: try number(.footReach, d.footReach),
            hipSoft: try number(.hipSoft, d.hipSoft), hipTrack: try c.decodeIfPresent(Bool.self, forKey: .hipTrack) ?? d.hipTrack,
            ikSoft: try number(.ikSoft, d.ikSoft), lean: try number(.lean, d.lean), leanSway: try number(.leanSway, d.leanSway),
            armAmp: try number(.armAmp, d.armAmp), elbow: try number(.elbow, d.elbow), elbowSwing: try number(.elbowSwing, d.elbowSwing),
            liftPeak: try number(.liftPeak, d.liftPeak), cadenceGain: try number(.cadenceGain, d.cadenceGain),
            leanSlope: try number(.leanSlope, d.leanSlope), strideSlope: try number(.strideSlope, d.strideSlope),
            armOffset: try number(.armOffset, d.armOffset), airReach: try number(.airReach, d.airReach),
            followThrough: try number(.followThrough, d.followThrough), armLead: try number(.armLead, d.armLead)
        )
        for (key, value) in divisors where !Self.inRange(key, value) {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: c, debugDescription: "\(key.stringValue) \(value) is out of the walk's range (WalkGait.isWalkable)"
            )
        }
    }
}
