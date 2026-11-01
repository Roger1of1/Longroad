import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// TS-2 (research report `docs/research/2026-11-01-backend-and-prediction-research.md`, "Testing and determinism"): metamorphic
/// relations for ModelEngine, which test without an oracle (Kanewala & Bieman) by comparing the engine with itself on transformed
/// inputs. Each relation is one the code or the spec says must hold; where it holds only on part of the input space, the
/// test says which part and why.
///
/// 1. Robust baseline (spec 7.1): z = (x − median) / scale is invariant to adding a constant to a channel (every path, floors
///    included, since a floor is compared with a shift-invariant scale) and to an affine change x → a·x + b with a > 0 on the
///    paths without absolute floors (15-night MAD, clean-window Qn). The production scale's floors are absolute in physical
///    units, so scaling by a ≥ 1 keeps z only on channels where no floor bound to begin with.
/// 2. Acute layer: the confirmation CUSUM S_t = max(0, S_{t−1} + z_t − k) never moves off 0, never crosses, never confirms red and
///    never freezes the level while every z ≤ k (from any start it never grows); the z-threshold rules R1, R2 and R4 return no
///    verdict while every channel z is inside its trigger and the RHR is below median + 4 bpm.
/// 3. DLM gaps: a missing night never leaves less uncertainty than an observed one for the same next night, in units of the
///    noise-scale estimate (C_missing/S ⪰ C_observed/S′, every production layout, robust path included), and over consecutive
///    missing nights the level variance does not shrink, nor does the predictive variance outside the menstrual-cycle layouts
///    (whose rotating Fourier state moves the cycle-phase uncertainty around by design; see the test).
@Suite("ModelEngine metamorphic relations (TS-2)")
struct ModelEngineMetamorphicTests {

    // MARK: - 1. Robust baseline: shift and scale invariance

    private static let epoch: TimeInterval = 1_700_000_000

    /// 140 seeded nights with all four acute channels and the three auxiliary ones, about 10% missing per channel, a few
    /// unscored, calibrating and excluded-label nights, a hardware change at night 50 and (for `luteal`) a LUTEAL phase on 12 of
    /// every 28 nights.
    private static func baselineRows(seed: UInt64, luteal: Bool = false) -> [FeatureRow] {
        var random = SeededGenerator(seed: seed)
        func value(_ center: Double, _ sd: Double) -> Double? {
            let draw = center + sd * random.nextGaussian()
            return random.nextUnitOpen() < 0.1 ? nil : draw
        }
        return (0..<140).map { day in
            var labels: Set<ContextLabel> = []
            switch random.nextUnitOpen() {
            case ..<0.04: labels.insert(.exogenous)
            case ..<0.06: labels.insert(.travel)
            case ..<0.12: labels.insert(.training)
            default: break
            }
            if luteal, day % 28 >= 16 { labels.insert(.luteal) }
            let calibrating = random.nextUnitOpen() < 0.03
            let scored = random.nextUnitOpen() >= 0.03
            return FeatureRow(
                cycleID: CycleID("m\(day)"),
                cycleStart: Date(timeIntervalSince1970: epoch + Double(day) * 86_400),
                timezoneOffset: 0,
                labels: labels,
                lnRMSSD: value(4.0, 0.2),
                sleepRHR: value(55, 3),
                spo2: value(96, 1),
                skinTemp: value(33.4 + 0.002 * Double(day), 0.25),
                isCalibrating: calibrating,
                isScored: scored,
                totalSleepTime: value(25_000, 2_000),
                remTime: value(5_400, 900),
                slowWaveTime: nil,
                respiratoryRate: value(14.5, 0.6),
                sleepOnset: nil,
                sleepEnd: nil,
                strain: nil,
                steps: nil,
                walkingSpeed: nil,
                vo2Max: nil,
                standHours: nil,
                hardwareChanged: day == 50,
                precedingDaytimeZeroStepHR: value(70, 4)
            )
        }
    }

    /// A per-channel affine map x → a·x + b.
    private struct Affine {
        var acute: [AcuteChannel: (a: Double, b: Double)]
        var auxiliary: [AuxiliaryChannel: (a: Double, b: Double)]

        static func shift(rhr: Double, respiratory: Double, skin: Double, hrv: Double, spo2: Double, rem: Double, daytime: Double)
            -> Affine
        {
            Affine(
                acute: [.sleepRHR: (1, rhr), .respiratoryRate: (1, respiratory), .skinTemp: (1, skin), .lnRMSSD: (1, hrv)],
                auxiliary: [.bloodOxygen: (1, spo2), .remMinutes: (1, rem), .daytimeRestingHeartRate: (1, daytime)]
            )
        }

        func map(_ row: FeatureRow) -> FeatureRow {
            func apply(_ value: Double?, _ map: (a: Double, b: Double)?) -> Double? {
                guard let value, let map else { return value }
                return map.a * value + map.b
            }
            return FeatureRow(
                cycleID: row.cycleID, cycleStart: row.cycleStart, timezoneOffset: row.timezoneOffset, labels: row.labels,
                lnRMSSD: apply(row.lnRMSSD, acute[.lnRMSSD]), sleepRHR: apply(row.sleepRHR, acute[.sleepRHR]),
                spo2: apply(row.spo2, auxiliary[.bloodOxygen]), skinTemp: apply(row.skinTemp, acute[.skinTemp]),
                isCalibrating: row.isCalibrating, isScored: row.isScored, totalSleepTime: row.totalSleepTime,
                remTime: apply(row.remTime, auxiliary[.remMinutes]), slowWaveTime: row.slowWaveTime,
                respiratoryRate: apply(row.respiratoryRate, acute[.respiratoryRate]), sleepOnset: row.sleepOnset,
                sleepEnd: row.sleepEnd, strain: row.strain, steps: row.steps, walkingSpeed: row.walkingSpeed, vo2Max: row.vo2Max,
                standHours: row.standHours, isWorkday: row.isWorkday, hardwareChanged: row.hardwareChanged, lnSDNN: row.lnSDNN,
                precedingDaytimeZeroStepHR: apply(row.precedingDaytimeZeroStepHR, auxiliary[.daytimeRestingHeartRate]),
                walkingHeartRate: row.walkingHeartRate, heartRateRecovery: row.heartRateRecovery
            )
        }
    }

    /// Relative-or-absolute closeness for values that went through a few rounded operations.
    private static func close(_ x: Double, _ y: Double, tolerance: Double = 1e-9) -> Bool {
        abs(x - y) <= tolerance * max(1, abs(x), abs(y))
    }

    /// Compares two assessments under `map`: the same channels, the same valid-night count and scale sources, z equal, medians
    /// mapped (median′ = a·median + b), MADs scaled by a. `zChannels` limits the z comparison (nil = every channel). Returns the
    /// number of z values compared.
    private static func expectInvariant(
        _ original: BaselineAssessment?, _ mapped: BaselineAssessment?, map: Affine, zChannels: Set<AcuteChannel>? = nil,
        compareAuxiliaryWithFloor: Bool = true, context: String, sourceLocation: SourceLocation = #_sourceLocation
    ) -> Int {
        guard let original, let mapped else {
            #expect((original == nil) == (mapped == nil), "\(context): one side has no assessment", sourceLocation: sourceLocation)
            return 0
        }
        #expect(original.validNights == mapped.validNights, "\(context): valid nights", sourceLocation: sourceLocation)
        #expect(Set(original.z.keys) == Set(mapped.z.keys), "\(context): z channels", sourceLocation: sourceLocation)
        #expect(Set(original.median.keys) == Set(mapped.median.keys), "\(context): median channels", sourceLocation: sourceLocation)
        #expect(original.qnChannels == mapped.qnChannels, "\(context): Qn channels", sourceLocation: sourceLocation)
        var compared = 0
        for (channel, z) in original.z where zChannels?.contains(channel) ?? true {
            let mappedZ = mapped.z[channel] ?? .nan
            #expect(close(z, mappedZ), "\(context): \(channel) z \(z) vs \(mappedZ)", sourceLocation: sourceLocation)
            compared += 1
        }
        for (channel, median) in original.median {
            let affine = map.acute[channel] ?? (1, 0)
            #expect(
                close(affine.a * median + affine.b, mapped.median[channel] ?? .nan), "\(context): \(channel) median",
                sourceLocation: sourceLocation
            )
            #expect(
                close(affine.a * (original.mad[channel] ?? .nan), mapped.mad[channel] ?? .nan), "\(context): \(channel) MAD",
                sourceLocation: sourceLocation
            )
        }
        #expect(Set(original.auxiliaryZ.keys) == Set(mapped.auxiliaryZ.keys), "\(context): auxiliary channels", sourceLocation: sourceLocation)
        for (channel, z) in original.auxiliaryZ where compareAuxiliaryWithFloor || channel.scaleFloor == nil {
            let mappedZ = mapped.auxiliaryZ[channel] ?? .nan
            #expect(close(z, mappedZ), "\(context): auxiliary \(channel) z \(z) vs \(mappedZ)", sourceLocation: sourceLocation)
            compared += 1
        }
        return compared
    }

    private static let male = UserProfile(sex: .male, ageYears: 38, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private static let female = UserProfile(sex: .female, ageYears: 31, isRegularlyTrained: false, menstrualCycleLengthDays: 28)

    /// A scale path: its options and scale, and whether it has absolute floors (which break invariance under scaling).
    private struct ScalePath {
        let name: String
        let options: BaselineOptions
        let scale: BaselineScale
        let hasAbsoluteFloors: Bool
    }

    private static func scalePaths(acuteActiveDays: Set<Int>) -> [ScalePath] {
        [
            ScalePath(name: "15-night MAD", options: .standard, scale: .mad15, hasAbsoluteFloors: false),
            ScalePath(
                name: "production (MAD, floors, auxiliary)", options: .forProfile(male),
                scale: AcuteTuning.production.baselineScale(profile: male, acuteActiveDays: []), hasAbsoluteFloors: true
            ),
            ScalePath(
                name: "clean-window Qn", options: .standard,
                scale: BaselineScale(source: AcuteTuning.qnCleanScale, acuteActiveDays: acuteActiveDays, auxiliary: [.bloodOxygen, .remMinutes]),
                hasAbsoluteFloors: false
            ),
        ]
    }

    @Test("Robust z is unchanged by adding a constant to every night, on every scale path (MAD, production floors, Qn, luteal strata)")
    func baselineShiftInvariance() {
        let shift = Affine.shift(rhr: 7.25, respiratory: -2.5, skin: 1.75, hrv: 0.375, spo2: -3, rem: 600, daytime: 12)
        let acuteActive: Set<Int> = [70, 71, 72, 90, 91]
        var compared = 0
        for seed in [UInt64(1), 2, 3] {
            let rows = Self.baselineRows(seed: seed)
            let shifted = rows.map(shift.map)
            for path in Self.scalePaths(acuteActiveDays: acuteActive) {
                for t in 21..<rows.count {
                    compared += Self.expectInvariant(
                        RobustBaseline.assess(rows: rows, at: t, options: path.options, scale: path.scale),
                        RobustBaseline.assess(rows: shifted, at: t, options: path.options, scale: path.scale),
                        map: shift, context: "seed \(seed), \(path.name), night \(t)"
                    )
                }
            }
            // Female profile with a cycle: luteal-stratified windows and the 0.3 °C skin-temperature floor.
            let lutealRows = Self.baselineRows(seed: seed, luteal: true)
            let lutealShifted = lutealRows.map(shift.map)
            let options = BaselineOptions.forProfile(Self.female)
            let scale = AcuteTuning.production.baselineScale(profile: Self.female, acuteActiveDays: [])
            for t in 21..<lutealRows.count {
                compared += Self.expectInvariant(
                    RobustBaseline.assess(rows: lutealRows, at: t, options: options, scale: scale),
                    RobustBaseline.assess(rows: lutealShifted, at: t, options: options, scale: scale),
                    map: shift, context: "seed \(seed), luteal strata, night \(t)"
                )
            }
        }
        #expect(compared > 5_000, "only \(compared) z values compared")
    }

    @Test("Robust z is unchanged by x → a·x + b (a > 0) on the paths without absolute floors (15-night MAD, clean-window Qn)")
    func baselineAffineInvarianceWithoutFloors() {
        let maps = [
            Affine(
                acute: [.sleepRHR: (2.5, -40), .respiratoryRate: (0.4, 3), .skinTemp: (3, -60), .lnRMSSD: (1.7, 0.5)],
                auxiliary: [.bloodOxygen: (0.5, 20), .remMinutes: (1 / 60.0, 0), .daytimeRestingHeartRate: (1.25, -5)]
            ),
            Affine(
                acute: [.sleepRHR: (0.125, 1), .respiratoryRate: (8, 0), .skinTemp: (0.3, 2), .lnRMSSD: (10, -30)],
                auxiliary: [.bloodOxygen: (4, 0), .remMinutes: (2, 30), .daytimeRestingHeartRate: (0.6, 1)]
            ),
        ]
        var compared = 0
        for seed in [UInt64(4), 5] {
            let rows = Self.baselineRows(seed: seed)
            for (index, map) in maps.enumerated() {
                let mapped = rows.map(map.map)
                for path in Self.scalePaths(acuteActiveDays: [80, 81, 82]) where !path.hasAbsoluteFloors {
                    for t in 21..<rows.count {
                        compared += Self.expectInvariant(
                            RobustBaseline.assess(rows: rows, at: t, options: path.options, scale: path.scale),
                            RobustBaseline.assess(rows: mapped, at: t, options: path.options, scale: path.scale),
                            map: map, context: "seed \(seed), map \(index), \(path.name), night \(t)"
                        )
                    }
                }
            }
        }
        #expect(compared > 2_000, "only \(compared) z values compared")
    }

    @Test("Production floors: scaling by a ≥ 1 keeps z wherever no floor bound before (floors are absolute, so a < 1 may bind)")
    func baselineScaleUpKeepsUnboundChannels() {
        let profile = Self.male
        let scale = AcuteTuning.production.baselineScale(profile: profile, acuteActiveDays: [])
        var compared = 0
        for seed in [UInt64(6), 7] {
            let rows = Self.baselineRows(seed: seed)
            for factor in [1.0, 1.5, 3.0] {
                let map = Affine(
                    acute: Dictionary(uniqueKeysWithValues: AcuteChannel.allCases.map { ($0, (factor, 0.0)) }),
                    auxiliary: Dictionary(uniqueKeysWithValues: AuxiliaryChannel.allCases.map { ($0, (factor, 0.0)) })
                )
                let mapped = rows.map(map.map)
                for t in 21..<rows.count {
                    let original = RobustBaseline.assess(rows: rows, at: t, options: .forProfile(profile), scale: scale)
                    let unbound = Set(AcuteChannel.allCases).subtracting(original?.floorBoundChannels ?? [])
                    compared += Self.expectInvariant(
                        original, RobustBaseline.assess(rows: mapped, at: t, options: .forProfile(profile), scale: scale),
                        map: map, zChannels: unbound, compareAuxiliaryWithFloor: false,
                        context: "seed \(seed), ×\(factor), night \(t)"
                    )
                }
            }
        }
        #expect(compared > 2_000, "only \(compared) z values compared")
    }

    // MARK: - 2. Acute layer: nothing fires below the thresholds

    @Test("CUSUM: while every z ≤ k the statistic stays 0 from a fresh start (no crossing, no red, no freeze), and never grows from any start")
    func cusumNeverAlarmsBelowReferenceValue() {
        let k = EngineParameters.CUSUM.k
        var random = SeededGenerator(seed: 0x0C05)
        for series in 0..<200 {
            let threshold = [0.05, 1, EngineParameters.CUSUM.iidInitialThreshold, 4.6][series % 4]
            var fresh = CUSUMState.initial(threshold: threshold)
            var started = CUSUMState(statistic: 6 * random.nextUnitOpen(), threshold: threshold, consecutiveMissing: 0, alarmDay: nil)
            for day in 0..<120 {
                let roll = random.nextUnitOpen()
                // z ≤ k: exactly k, just below, ordinary negative values, strongly negative, missing and non-finite (both count as missing).
                let z: Double? = switch roll {
                case ..<0.1: k
                case ..<0.2: k.nextDown
                case ..<0.75: k - 3 * random.nextUnitOpen()
                case ..<0.85: -10 * random.nextUnitOpen()
                case ..<0.95: nil
                default: random.nextUnitOpen() < 0.5 ? .nan : -.infinity
                }
                let multiplier = [1.0, 1.25, 1.5][day % 3]
                let step = UnivariateCUSUM.step(&fresh, residual: z, thresholdMultiplier: multiplier, dayIndex: day)
                #expect(step.statistic == 0 && !step.isOverThreshold && !step.isConfirmedRed && !step.freezesLevel,
                        "series \(series), day \(day): \(step)")
                #expect(fresh.alarmDay == nil && fresh.positiveStreakDays == nil)
                if random.nextUnitOpen() < 0.05 {
                    // The late feed of an unconfirmed R1 night (R-P7-15) with z ≤ k keeps it at 0 too.
                    UnivariateCUSUM.feedLate(&fresh, residual: k - random.nextUnitOpen(), thresholdMultiplier: multiplier, dayIndex: day)
                    #expect(fresh.statistic == 0 && fresh.alarmDay == nil)
                }
                // From a positive start, S + z − k with z = k exactly is (S + k) − k, which can round 1 ulp up; a few ulps are
                // rounding, not growth (it is exact from S = 0 above).
                let before = started.statistic
                let startedStep = UnivariateCUSUM.step(&started, residual: z, thresholdMultiplier: multiplier, dayIndex: day)
                #expect(
                    startedStep.statistic <= before + 4 * before.ulp, "series \(series), day \(day): \(before) → \(startedStep.statistic)"
                )
            }
        }
    }

    @Test("R1, R2 and R4 give no verdict while every channel z is inside its trigger and the RHR is below median + 4 bpm")
    func acuteRulesSilentInsideTriggers() {
        typealias Rules = EngineParameters.AcuteRules
        var random = SeededGenerator(seed: 0xAC07)
        let labelChoices: [Set<ContextLabel>] = [[], [.training], [.late], [.weekend], [.luteal], [.training, .late]]
        func row(_ day: Int, rhr: Double?, labels: Set<ContextLabel>) -> FeatureRow {
            FeatureRow(
                cycleID: CycleID("a\(day)"), cycleStart: Date(timeIntervalSince1970: Self.epoch + Double(day) * 86_400),
                timezoneOffset: 0, labels: labels, lnRMSSD: 4, sleepRHR: rhr, spo2: 90 + 8 * random.nextUnitOpen(), skinTemp: 33.5,
                isCalibrating: false, isScored: true, totalSleepTime: 18_000 + 14_000 * random.nextUnitOpen(),
                remTime: 3_000 + 4_000 * random.nextUnitOpen(), slowWaveTime: nil, respiratoryRate: 15, sleepOnset: nil, sleepEnd: nil,
                strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil
            )
        }
        /// A z strictly inside (lower, upper), sometimes absent.
        func z(below upper: Double, above lower: Double = -8) -> Double? {
            random.nextUnitOpen() < 0.1 ? nil : lower + (upper - lower) * random.nextUnitOpen() * 0.999_999
        }
        for criteria in [AcuteTuning.SleepWorsenedCriteria.fixedDeltas, AcuteTuning.zBasedSleepWorsened] {
            var state = AcuteRuleState()
            var previous: FeatureRow?
            for day in 0..<2_000 {
                let median = 50 + 10 * random.nextUnitOpen()
                let rhr: Double? = random.nextUnitOpen() < 0.1 ? nil : median + Rules.candidateRHRMarginBPM - 0.01 - 12 * random.nextUnitOpen()
                let zValues: [AcuteChannel: Double?] = [
                    .sleepRHR: z(below: Rules.rhrZTrigger),
                    .respiratoryRate: z(below: 8),
                    .skinTemp: z(below: Rules.hotNightSkinTempZ),
                    .lnRMSSD: z(below: 8, above: Rules.lnRMSSDZTrigger),
                ]
                let baseline = BaselineAssessment(
                    z: zValues.compactMapValues { $0 },
                    median: [.sleepRHR: median, .respiratoryRate: 15, .skinTemp: 33.5, .lnRMSSD: 4],
                    mad: [.sleepRHR: 2, .respiratoryRate: 0.4, .skinTemp: 0.2, .lnRMSSD: 0.15],
                    validNights: 15,
                    auxiliaryZ: [.bloodOxygen: -4 + 6 * random.nextUnitOpen(), .remMinutes: -4 + 6 * random.nextUnitOpen()]
                )
                let current = row(day, rhr: rhr, labels: labelChoices[Int(random.nextUnitOpen() * Double(labelChoices.count))])
                let output = AcuteRuleEngine.step(
                    &state, dayIndex: day, baseline: random.nextUnitOpen() < 0.05 ? nil : baseline, row: current,
                    previousRow: previous, sleepWorsened: criteria
                )
                #expect(output.verdict == .none && !output.isYellow && output.relabelDays.isEmpty, "day \(day): \(output)")
                #expect(state.candidateStreak == 0 && state.pendingExogenous == nil && state.clusterStartDay == nil)
                previous = current
            }
        }
    }

    // MARK: - 3. DLM: gaps never reduce uncertainty

    /// Every production layout: each feature key for a WHOOP man, a WHOOP woman with a 28-day cycle (Fourier block) and an
    /// Apple Watch man (two regression columns).
    private static let layoutProfiles: [(name: String, profile: UserProfile)] = [
        ("whoop male", UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)),
        ("whoop female, cycle", UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: true, menstrualCycleLengthDays: 28)),
        (
            "apple male",
            UserProfile(sex: .male, ageYears: 52, isRegularlyTrained: false, menstrualCycleLengthDays: nil, nightSource: .appleWatch)
        ),
    ]

    /// The night's design (regressors and weekday indicator) and value, seeded; the value follows the prior centre with the
    /// prior noise and a slow drift, so states are realistic for the layout.
    private static func observation(
        spec: DLMSpec, prior: DLMState, night: Int, random: inout SeededGenerator, missing: Bool
    ) -> DLMObservation {
        let regressorCount = spec.blocks.reduce(0) { count, block in
            if case .regression(let n, _) = block { return count + n }
            return count
        }
        let regressors = (0..<regressorCount).map { _ in random.nextGaussian() }
        let indicator: Double = random.nextUnitOpen() < 5.0 / 7 ? 1 : 0
        let noise = prior.scale.squareRoot()
        let drift = 0.02 * noise * Double(night)
        let value = prior.mean[0] + drift + noise * random.nextGaussian()
        return DLMObservation(value: missing ? nil : value, regressors: regressors, indicator: indicator)
    }

    @Test("Same next night: after a missing night the state covariance, in units of the noise-scale estimate, dominates that after any observed night")
    func missingNightDominatesObservedNight() {
        var random = SeededGenerator(seed: 0xD1A6)
        var comparisons = 0
        for (name, profile) in Self.layoutProfiles {
            for key in FeatureKey.allCases {
                let spec = FeatureModelSpecs.spec(for: key, profile: profile)
                var state = FeatureModelSpecs.prior(for: key, profile: profile, warmup: [])
                let dimension = state.mean.count
                for night in 0..<60 {
                    let observation = Self.observation(spec: spec, prior: state, night: night, random: &random, missing: false)
                    var observed = state
                    var missing = state
                    // Ordinary nights and outliers (the robust weight and the clip at ±3 included).
                    let outlier = night % 7 == 3 ? 12 * observation.value! : observation.value!
                    _ = DiscountDLM.step(
                        &observed, spec: spec,
                        observation: DLMObservation(value: outlier, regressors: observation.regressors, indicator: observation.indicator),
                        mask: .all, processNoiseMultiplier: 1
                    )
                    _ = DiscountDLM.step(
                        &missing, spec: spec,
                        observation: DLMObservation(value: nil, regressors: observation.regressors, indicator: observation.indicator),
                        mask: .all, processNoiseMultiplier: 1
                    )
                    // D = C_missing/S − C_observed/S′ must be PSD: check vᵀDv ≥ 0 on the unit vectors, the next night's F-like
                    // designs and random directions, with a tolerance relative to the size of the terms.
                    var directions: [[Double]] = (0..<dimension).map { i in (0..<dimension).map { $0 == i ? 1 : 0 } }
                    for _ in 0..<8 { directions.append((0..<dimension).map { _ in random.nextGaussian() }) }
                    for v in directions {
                        let gap = Self.quadratic(missing.covariance, v, dimension) / missing.scale
                        let seen = Self.quadratic(observed.covariance, v, dimension) / observed.scale
                        #expect(gap - seen >= -1e-12 * max(1, abs(gap)), "\(name) \(key) night \(night): \(gap) < \(seen)")
                        comparisons += 1
                    }
                    // Carry on along the observed path (with ~10% missing nights).
                    let next = Self.observation(spec: spec, prior: state, night: night, random: &random, missing: random.nextUnitOpen() < 0.1)
                    _ = DiscountDLM.step(&state, spec: spec, observation: next, mask: .all, processNoiseMultiplier: 1)
                }
            }
        }
        #expect(comparisons > 10_000)
    }

    /// Over a gap of 14 missing nights (after 20–210 nights with about 10% missing), every production layout: the level variance
    /// never shrinks, nor does the trace of the menstrual Fourier block (the rotation keeps it, the discount 1/δ raises it). The
    /// predictive variance for a fixed design never shrinks in the layouts without that block. With it, the forecast variance can
    /// fall on some gap nights, by design rather than as a defect: the rotation G carries the cycle-phase uncertainty along and F
    /// reads the cosine parts, so a night at a better-known phase is forecast more tightly even after a gap (first seen here for
    /// the female lnRMSSD and sleep RHR layouts, e.g. Q 0.00640 → 0.00615). Growth is exact by construction for the single level
    /// block (R ← R/δ); for the trend block and the other multi-block layouts component discounting does not guarantee it in
    /// general, and these seeded series check it on realistic states.
    @Test("Across 14 consecutive missing nights the level variance never shrinks, nor the predictive variance outside the cycle layouts")
    func predictiveVarianceGrowsAcrossGap() {
        var random = SeededGenerator(seed: 0x6A95)
        var violations: [String] = []
        var cycleForecastDips = 0
        var gapNights = 0
        for (name, profile) in Self.layoutProfiles {
            for key in FeatureKey.allCases {
                let spec = FeatureModelSpecs.spec(for: key, profile: profile)
                var fourierIndices: [Int] = []
                var offset = 0
                for block in spec.blocks {
                    if case .fourier = block { fourierIndices += Array(offset..<(offset + block.dimension)) }
                    offset += block.dimension
                }
                let dimension = offset
                func fourierTrace(_ state: DLMState) -> Double {
                    fourierIndices.reduce(0) { $0 + state.covariance[$1 * dimension + $1] }
                }
                for series in 0..<20 {
                    var state = FeatureModelSpecs.prior(for: key, profile: profile, warmup: [])
                    let warmup = 20 + 10 * series
                    for night in 0..<warmup {
                        let observation = Self.observation(
                            spec: spec, prior: state, night: night, random: &random, missing: random.nextUnitOpen() < 0.1
                        )
                        _ = DiscountDLM.step(&state, spec: spec, observation: observation, mask: .all, processNoiseMultiplier: 1)
                    }
                    // A fixed design over the gap: the forecast for "a night like this one".
                    let design = Self.observation(spec: spec, prior: state, night: warmup, random: &random, missing: true)
                    var previousForecast = DiscountDLM.forecast(state, spec: spec, observation: design).scale
                    var previousLevel = state.covariance[0]
                    var previousTrace = fourierTrace(state)
                    for gapNight in 1...14 {
                        let step = DiscountDLM.step(&state, spec: spec, observation: design, mask: .all, processNoiseMultiplier: 1)
                        let forecast = DiscountDLM.forecast(state, spec: spec, observation: design).scale
                        let trace = fourierTrace(state)
                        let label = "\(name) \(key) series \(series) gap night \(gapNight)"
                        if step.levelVariance < previousLevel {
                            violations.append("\(label): level variance \(previousLevel) → \(step.levelVariance)")
                        }
                        if trace < previousTrace {
                            violations.append("\(label): Fourier trace \(previousTrace) → \(trace)")
                        }
                        if forecast < previousForecast {
                            if fourierIndices.isEmpty {
                                violations.append("\(label): Q \(previousForecast) → \(forecast)")
                            } else {
                                cycleForecastDips += 1
                            }
                        }
                        gapNights += 1
                        previousForecast = forecast
                        previousLevel = step.levelVariance
                        previousTrace = trace
                    }
                }
            }
        }
        #expect(violations.isEmpty, "\(violations.count) violations; first: \(violations.prefix(5))")
        print("TS-2 DLM gap: \(gapNights) gap nights, \(cycleForecastDips) forecast-variance dips, all in the cycle (Fourier) layouts")
    }

    /// vᵀ M v for a row-major flat M.
    private static func quadratic(_ flat: [Double], _ v: [Double], _ dimension: Int) -> Double {
        var total = 0.0
        for i in 0..<dimension {
            for j in 0..<dimension {
                total += v[i] * flat[i * dimension + j] * v[j]
            }
        }
        return total
    }
}
