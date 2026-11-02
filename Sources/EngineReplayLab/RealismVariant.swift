import Foundation

/// The TS-6 realism mechanisms G1–G6 (preregistration `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`,
/// sections 3.2–3.7, approved by Roger on 2 November 2026). Each is built from the production person by `RealismModel`.
public enum RealismMechanism: String, Sendable, CaseIterable, Comparable, Hashable {
    /// G1: wear as a persistent, heterogeneous process (both paths).
    case wear = "G1"
    /// G2: Student-t tails for ln RMSSD, respiratory rate and skin temperature (both paths).
    case tails = "G2"
    /// G3: more nightly noise in ln RMSSD.
    case hrvNoise = "G3"
    /// G4: skin temperature less persistent and noisier.
    case skinTemperature = "G4"
    /// G5: sleep more irregular and less weekly.
    case sleep = "G5"
    /// G6: weaker weekend drinking.
    case weekendDrinking = "G6"

    public static func < (lhs: RealismMechanism, rhs: RealismMechanism) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// One of a setting's three declared levels (section 3.1 item 4).
public enum RealismLevel: String, Sendable, CaseIterable, Hashable {
    case primary
    case stronger
    case weaker

    func pick<T>(_ primary: T, _ stronger: T, _ weaker: T) -> T {
        switch self {
        case .primary: primary
        case .stronger: stronger
        case .weaker: weaker
        }
    }
}

/// The two declared settings of an Apple device noise in V7a (sections 3.4 and 3.5): production's value, or the declared
/// alternative used only if the Apple column misses its band.
public enum RealismAppleNoiseLevel: String, Sendable, CaseIterable, Hashable {
    case primary
    case alternative
}

/// The level of every declared setting (section 3; the gate fixes them in the order of section 4.5). `primary` is every
/// setting at its primary level. The numbers are the preregistration's tables, typed in before any variant was dumped.
public struct RealismLevels: Sendable, Equatable, Hashable, CustomStringConvertible {
    // G1 (section 3.2)
    public var intermittentShare: RealismLevel = .primary
    public var shortMissScale: RealismLevel = .primary
    public var whoopPersistence: RealismLevel = .primary
    public var applePersistence: RealismLevel = .primary
    // G2 (section 3.3)
    public var hrvTail: RealismLevel = .primary
    public var respiratoryTail: RealismLevel = .primary
    public var skinTail: RealismLevel = .primary
    // G3 (section 3.4)
    public var hrvSD: RealismLevel = .primary
    // G4 (section 3.5)
    public var skinSD: RealismLevel = .primary
    public var skinPhi: RealismLevel = .primary
    // G5 (section 3.6), in the order the gate fixes them: (e), (d), (b), (g), (c), (f), (a)
    public var habitualOnset: RealismLevel = .primary
    public var shortNights: RealismLevel = .primary
    public var onsetNoise: RealismLevel = .primary
    public var workdayShare: RealismLevel = .primary
    public var durationNoise: RealismLevel = .primary
    public var weekendLieIn: RealismLevel = .primary
    public var weekendDelay: RealismLevel = .primary
    // G6 (section 3.7)
    public var drinkingMultiplier: RealismLevel = .primary
    // Apple device noise in V7a (sections 3.4 and 3.5)
    public var appleLnRMSSDNoise: RealismAppleNoiseLevel = .primary
    public var appleWristNoise: RealismAppleNoiseLevel = .primary

    public init() {}

    public static let primary = RealismLevels()

    /// The `--levels` keys of the three-level settings, in the gate's order (section 4.5 item 3).
    public static var settingKeys: [(key: String, path: WritableKeyPath<RealismLevels, RealismLevel>)] { [
        ("g1.s", \.intermittentShare), ("g1.c", \.shortMissScale), ("g1.qs", \.whoopPersistence), ("g1.qa", \.applePersistence),
        ("g2.hrv", \.hrvTail), ("g2.resp", \.respiratoryTail), ("g2.skin", \.skinTail),
        ("g3.sd", \.hrvSD),
        ("g4.sd", \.skinSD), ("g4.phi", \.skinPhi),
        ("g5.e", \.habitualOnset), ("g5.d", \.shortNights), ("g5.b", \.onsetNoise), ("g5.g", \.workdayShare),
        ("g5.c", \.durationNoise), ("g5.f", \.weekendLieIn), ("g5.a", \.weekendDelay),
        ("g6.m", \.drinkingMultiplier),
    ] }
    /// The `--levels` keys of the two Apple device-noise settings.
    public static var appleNoiseKeys: [(key: String, path: WritableKeyPath<RealismLevels, RealismAppleNoiseLevel>)] { [
        ("apple.lnrmssd", \.appleLnRMSSDNoise), ("apple.wrist", \.appleWristNoise),
    ] }

    public enum SpecError: Error, Equatable, CustomStringConvertible {
        case unknownToken(String)
        public var description: String {
            switch self {
            case .unknownToken(let token): "unknown --levels token \(token)"
            }
        }
    }

    /// Parses `primary` or a comma-separated list of `key=level` overrides on top of the primary levels (for example
    /// `g1.s=weaker,g5.b=stronger,apple.wrist=alternative`); a token `primary` is allowed and changes nothing.
    public init(spec: String) throws {
        self.init()
        for raw in spec.split(separator: ",") {
            let token = raw.trimmingCharacters(in: .whitespaces)
            if token.isEmpty || token == "primary" { continue }
            let parts = token.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { throw SpecError.unknownToken(token) }
            if let setting = Self.settingKeys.first(where: { $0.key == parts[0] }), let level = RealismLevel(rawValue: parts[1]) {
                self[keyPath: setting.path] = level
            } else if let setting = Self.appleNoiseKeys.first(where: { $0.key == parts[0] }),
                      let level = RealismAppleNoiseLevel(rawValue: parts[1]) {
                self[keyPath: setting.path] = level
            } else {
                throw SpecError.unknownToken(token)
            }
        }
    }

    /// The settings away from their primary level, as `--levels` takes them; `primary` when there are none.
    public var description: String {
        let overrides = Self.settingKeys.compactMap { self[keyPath: $0.path] == .primary ? nil : "\($0.key)=\(self[keyPath: $0.path].rawValue)" }
            + Self.appleNoiseKeys.compactMap {
                self[keyPath: $0.path] == .primary ? nil : "\($0.key)=\(self[keyPath: $0.path].rawValue)"
            }
        return overrides.isEmpty ? "primary" : overrides.joined(separator: ",")
    }

    // MARK: - The declared values (section 3's tables)

    /// G1 s: share of intermittent wearers.
    var intermittentShareValue: Double { intermittentShare.pick(0.15, 0.22, 0.10) }
    /// G1 c: scale of the WHOOP short-miss share.
    var shortMissScaleValue: Double { shortMissScale.pick(1.0, 1.3, 0.75) }
    /// G1 q_s: WHOOP short-miss persistence.
    var whoopPersistenceValue: Double { whoopPersistence.pick(0.35, 0.45, 0.25) }
    /// G1 q_a: Apple short-miss persistence.
    var applePersistenceValue: Double { applePersistence.pick(0.40, 0.50, 0.30) }
    /// G2 ν per channel.
    var hrvTailDegrees: Int { hrvTail.pick(4, 3, 6) }
    var respiratoryTailDegrees: Int { respiratoryTail.pick(4, 3, 6) }
    var skinTailDegrees: Int { skinTail.pick(6, 4, 8) }
    /// G3: `lnRMSSDSD` U(0.10, 0.20) → this interval.
    var hrvSDRange: ClosedRange<Double> { hrvSD.pick(0.13...0.27, 0.15...0.31, 0.12...0.24) }
    /// G4: `skinTempSD` U(0.15, 0.30) and `skinTempPhi` U(0.3, 0.6) → these intervals.
    var skinSDRange: ClosedRange<Double> { skinSD.pick(0.38...0.56, 0.44...0.64, 0.32...0.48) }
    var skinPhiRange: ClosedRange<Double> { skinPhi.pick(0.10...0.30, 0.05...0.20, 0.15...0.40) }
    /// G5 (e): habitual onset, minutes after 23:00, U(−60, 75) → this interval.
    var habitualOnsetRange: ClosedRange<Double> { habitualOnset.pick(-45...210, -40...245, -50...175) }
    /// G5 (d): the per-person short-night probability is U(0, this).
    var shortNightUpper: Double { shortNights.pick(0.05, 0.07, 0.03) }
    /// G5 (b): onset noise SD U(20, 40) → this interval.
    var onsetSDRange: ClosedRange<Double> { onsetNoise.pick(45...80, 55...95, 40...70) }
    /// G5 (g): the share of a workday-eve onset deviation taken from or added to sleep (late and early minutes).
    var workdayShareValue: Double { workdayShare.pick(0.8, 1.0, 0.6) }
    /// G5 (c): sleep-duration noise SD U(30, 50) → this interval.
    var durationSDRange: ClosedRange<Double> { durationNoise.pick(35...55, 45...70, 30...50) }
    /// G5 (f): weekend lie-in U(0, 45) → this interval.
    var lieInRange: ClosedRange<Double> { weekendLieIn.pick(0...30, 0...15, 0...45) }
    /// G5 (a): weekend onset delay U(20, 80) → this interval.
    var weekendDelayRange: ClosedRange<Double> { weekendDelay.pick(0...40, 0...20, 0...60) }
    /// G6: weekend drinking multiplier U(2, 4) → this interval.
    var drinkingMultiplierRange: ClosedRange<Double> { drinkingMultiplier.pick(1.2...2.5, 1.0...1.8, 1.5...3.0) }
    /// Apple's ln RMSSD device noise SD in V7a: production's 0.12, or the declared alternative 0.08.
    var appleLnRMSSDNoiseSD: Double {
        appleLnRMSSDNoise == .primary ? AppleMeasurementParameters.lnRMSSDNoiseSD : 0.08
    }
    /// Apple's wrist-temperature device noise SD in V7a: production's 0.25 °C, or the declared alternative 0.15 °C.
    var appleWristNoiseSD: Double {
        appleWristNoise == .primary ? AppleMeasurementParameters.wristTemperatureNoiseSD : 0.15
    }
}

/// A realism data variant (section 3.8): its mechanisms, its path, and whether wear is forced around injected clusters.
public struct RealismVariant: Sendable, Equatable, Hashable {
    /// The preregistration's id (V1, V1a, …, V7ar).
    public let id: String
    public let mechanisms: Set<RealismMechanism>
    public let isApple: Bool
    /// Wear forced for three nights either side of each injected cluster, as in production; false for V7r and V7ar.
    public let forcedWear: Bool

    public init(id: String, mechanisms: Set<RealismMechanism>, isApple: Bool, forcedWear: Bool) {
        self.id = id
        self.mechanisms = mechanisms
        self.isApple = isApple
        self.forcedWear = forcedWear
    }

    /// The variant behind a data variant; nil for production and every existing data variant. `combined` is the mechanism set
    /// of V7, V7r, V7a and V7ar: every mechanism whose single variant passed the gate (section 4.5 item 5), from the gate
    /// record once it is committed.
    public init?(_ data: ReplayScenario.DataVariant, combined: Set<RealismMechanism> = RealismGateRecord.combinedMechanisms) {
        switch data {
        case .realismWear: self.init(id: "V1", mechanisms: [.wear], isApple: false, forcedWear: true)
        case .appleWatchRealismWear: self.init(id: "V1a", mechanisms: [.wear], isApple: true, forcedWear: true)
        case .realismTails: self.init(id: "V2", mechanisms: [.tails], isApple: false, forcedWear: true)
        case .realismHRVNoise: self.init(id: "V3", mechanisms: [.hrvNoise], isApple: false, forcedWear: true)
        case .realismSkinTemperature: self.init(id: "V4", mechanisms: [.skinTemperature], isApple: false, forcedWear: true)
        case .realismSleep: self.init(id: "V5", mechanisms: [.sleep], isApple: false, forcedWear: true)
        case .realismSleepWeekend: self.init(id: "V6", mechanisms: [.sleep, .weekendDrinking], isApple: false, forcedWear: true)
        case .realismAll: self.init(id: "V7", mechanisms: combined, isApple: false, forcedWear: true)
        case .realismAllRealWear: self.init(id: "V7r", mechanisms: combined, isApple: false, forcedWear: false)
        case .appleWatchRealismAll: self.init(id: "V7a", mechanisms: combined, isApple: true, forcedWear: true)
        case .appleWatchRealismAllRealWear: self.init(id: "V7ar", mechanisms: combined, isApple: true, forcedWear: false)
        case .production, .unroundedRHR, .legacyAppleWindows, .noiseOnly, .hrvWander, .hrvWanderSinusoid, .appleWatch,
             .appleWatchFullWear, .appleWatchQuietRHR, .appleWatchQuietRespiration, .appleWatchWristTemperatureEverywhere,
             .appleWatchAllIdeal, .appleWatchLoadNone, .appleWatchLoadStrain, .appleWatchLoadColumn:
            return nil
        }
    }

    /// The eleven realism data variants in the order of section 3.8.
    public static let dataVariants: [ReplayScenario.DataVariant] = [
        .realismWear, .appleWatchRealismWear, .realismTails, .realismHRVNoise, .realismSkinTemperature, .realismSleep,
        .realismSleepWeekend, .realismAll, .realismAllRealWear, .appleWatchRealismAll, .appleWatchRealismAllRealWear,
    ]
}

/// The realism gate's record (section 4.5 item 6): the levels it fixed and the variants that passed. nil until the record is
/// committed; `--realism` refuses to run before then (check S7: the record precedes the first replay of a realism variant).
public enum RealismGateRecord {

    public struct Record: Sendable, Equatable {
        /// The levels the gate fixed (settings of variants that failed stay at primary; they are not replayed).
        public let levels: RealismLevels
        /// The data variants that passed the gate on the tuning and the holdout seeds (V7r and V7ar follow V7 and V7a).
        public let passed: Set<ReplayScenario.DataVariant>
        /// The mechanisms of V7 / V7a: those whose single variant passed (G6 only with V6).
        public let combinedMechanisms: Set<RealismMechanism>
        /// Where the record is (the TS-6 report's section 9) and when it was made.
        public let reference: String
        /// Per variant id (V1 … V7ar): the gate's result and its main statistics, one line (metric (o) prints it beside the rows).
        public let statistics: [String: String]
    }

    /// The committed record, or nil before the gate has run. Recorded on 2 November 2026 on Linux (the TS-6 report's section 9):
    /// V1 failed on the holdout seeds (T1.6), V2 on its fallback level (T2.1) and V7a on its wrist-temperature alternative
    /// (T4.2); V1a, V3, V4, V5, V6 and V7 (G3–G6) passed on the tuning and the holdout seeds. V7 holds G3–G6 (V1 and V2
    /// failed), and V7a, which would hold the same, failed, so V7ar is not run either.
    public static let current: Record? = Record(
        levels: gateLevels,
        passed: [
            .appleWatchRealismWear, .realismHRVNoise, .realismSkinTemperature, .realismSleep, .realismSleepWeekend, .realismAll,
            .realismAllRealWear,
        ],
        combinedMechanisms: [.hrvNoise, .skinTemperature, .sleep, .weekendDrinking],
        reference: "docs/research/2026-11-01-replay-realism.md section 9 (2 November 2026)",
        statistics: [
            "V1": "failed: holdout T1.6 1.045 > 1.0 (tuning seeds at g1.s=stronger all inside: T1.1 89.7 %, T1.3 0.543, "
                + "T1.5 2.01, T1.6 0.617; at primary T1.5 1.34 was below)",
            "V1a": "passed at g1.s=stronger: T1a.1 77.6 % / 76.9 %, T1a.2 0.513 / 0.563, T1a.3 2.06 / 3.07, T1a.4 0.586 / 0.995 "
                + "(tuning / holdout)",
            "V2": "failed: T2.1 1.314 % at ln RMSSD ν 4 and 1.593 % at the stronger ν 3 (band [1.60, 3.60] %)",
            "V3": "passed at primary: T3.1 0.226 / 0.214",
            "V4": "passed at primary: T4.1 0.482 / 0.504 °C, T4.2 0.219 / 0.217",
            "V5": "passed at primary: T5.1 65.8 / 65.5, T5.2 78.9 / 79.1, T5.3 1.69 % / 1.75 %, T5.5 72.8 / 71.8, "
                + "T5.7 36.9 / 37.1, T5.8 66.0 / 72.3, T5.9 10.6 / 7.7",
            "V6": "passed at primary: T6.1 1.29 / 1.52 bpm, T6.2 −0.038 / −0.043; T5.7 33.7 / 33.6, T5.9 14.7 / 13.3",
            "V7": "passed (G3–G6): T3.1 0.224 / 0.213, T4.1 0.481 / 0.504, T4.2 0.220 / 0.220, T6.1 1.29 / 1.52; the G5 rows "
                + "as V6",
            "V7r": "follows V7 (its null run equals V7's, check S5)",
            "V7a": "failed: T4.1a 0.541 above and T4.2a 0.158 below at production's wrist noise; with the alternative "
                + "0.15 °C T4.2a 0.187, still below [0.20, 0.26]",
            "V7ar": "follows V7a: not run",
        ]
    )

    /// The levels the gate fixed: G1's s at its stronger level (V1's T1.5 was below its band at primary), every other
    /// setting at primary (V2's ν for ln RMSSD moved to stronger and failed, so G2 is not used).
    static var gateLevels: RealismLevels {
        var levels = RealismLevels()
        levels.intermittentShare = .stronger
        return levels
    }

    /// The levels the variants use in the replay: the gate's, or primary before the gate.
    public static var levels: RealismLevels { current?.levels ?? .primary }

    /// V7's mechanisms: the gate's, or all six before the gate (the dump tool's `--mechanisms` chooses them while the gate runs).
    public static var combinedMechanisms: Set<RealismMechanism> {
        current?.combinedMechanisms ?? Set(RealismMechanism.allCases)
    }
}
