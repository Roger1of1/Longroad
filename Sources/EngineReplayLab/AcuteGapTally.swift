import Foundation
import ModelEngine

/// The Apple acute-gap diagnosis's counts (2 November 2026; lab only, no engine change; `AcuteGapDiagnostics`). One panel's
/// counts on one user's paired runs, summable across users. Every dictionary is keyed by a `CaseIterable` enum, so the report
/// reads it in a fixed order.
public struct AcuteGapTally: Sendable, Equatable {

    /// How an infection cluster fares under Longroad's production rule and the reference rule (detected = a red night in the
    /// cluster's window, first night to last + 2, `EffectEvaluator.window`).
    public enum ClusterGroup: String, Sendable, CaseIterable, Comparable {
        case both
        case referenceOnly
        case longroadOnly
        case neither

        public static func < (lhs: ClusterGroup, rhs: ClusterGroup) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// The furthest step Longroad's confirmation layer reached inside the window of a cluster it missed. Each step needs the one
    /// before it: a residual, the statistic over h (× the R0 multiplier), a second consecutive over-threshold night (confirmation),
    /// and the secondary gate.
    public enum MissStage: String, Sendable, CaseIterable, Comparable {
        /// Confirmed on a window night, but the secondary gate stayed shut every time (`DayTrace.cusumGateWithheld`).
        case gateWithheld
        /// Over the threshold on a window night, never on two consecutive observed nights.
        case notConfirmed
        /// Residuals fed, but the statistic never crossed the threshold.
        case neverOverThreshold
        /// No window night fed the confirmation layer a residual.
        case noResidual
        /// The confirmation layer was not active on any window night.
        case inactive

        public static func < (lhs: MissStage, rhs: MissStage) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// What followed an over-threshold window night that did not confirm (one cluster can show several).
    public enum ConfirmationBreak: String, Sendable, CaseIterable, Comparable {
        /// The next night had a baseline z but fed no residual: an R1 night (EXOGENOUS) or an R3 relabel (TRANSIENT_IMMUNE).
        case droppedByLabel
        /// The next night had a sleeping RHR but no baseline z (fewer than 10 valid nights in the lagged window).
        case noBaselineZ
        /// The next night had no sleeping RHR (not worn, not scored, or a calibration night).
        case missingNight
        /// The next night's statistic was over h but under h × the R0 multiplier (1.5, or 1.25 for CLOCK_SHIFT).
        case contextMultiplier
        /// The next night's statistic fell to h or below.
        case fellBelow
        /// The over-threshold night was the window's last.
        case windowEnd

        public static func < (lhs: ConfirmationBreak, rhs: ConfirmationBreak) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// The best respiratory-rate z the gate saw on a withheld cluster (the withheld nights and the two before each); never ≥ 2,
    /// or the gate would have opened.
    public enum RespiratoryBin: String, Sendable, CaseIterable, Comparable {
        case none
        case below1
        case from1To1_5
        case from1_5To2

        init(best: Double?) {
            guard let best else {
                self = .none
                return
            }
            self = best < 1 ? .below1 : best < 1.5 ? .from1To1_5 : .from1_5To2
        }

        public static func < (lhs: RespiratoryBin, rhs: RespiratoryBin) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// The skin temperature the gate saw on a withheld cluster (same nights as `RespiratoryBin`); never ≥ 2 on a night that counts.
    public enum SkinStatus: String, Sendable, CaseIterable, Comparable {
        /// No skin-temperature z on any of those nights (no sensor, the first worn nights, or no baseline).
        case none
        /// z ≥ 2, but only on nights the acute layer called R4 hot nights, whose skin temperature the gate does not count.
        case vetoedHotNight
        case from1_5To2
        case below1_5

        public static func < (lhs: SkinStatus, rhs: SkinStatus) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// What became of a night the reference rule counted as elevated (sleeping RHR ≥ δ above its streaming median) in Longroad's
    /// confirmation layer.
    public enum NightFate: String, Sendable, CaseIterable, Comparable {
        /// Fed as a residual, no R0 label.
        case fed
        /// Fed, with an R0 label (the night's threshold × 1.5, or × 1.25 for CLOCK_SHIFT alone).
        case fedWithContext
        /// No residual: an R1 night (EXOGENOUS, temporary or confirmed).
        case exogenous
        /// No residual: relabelled TRANSIENT_IMMUNE by R3.
        case transientImmune
        /// No residual: a sleeping RHR without a baseline z.
        case noBaselineZ
        /// No residual for another reason (a calibration night).
        case other

        public static func < (lhs: NightFate, rhs: NightFate) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }
    }

    /// The reference's elevated nights inside windows of one cluster group: their fates and their scale.
    public struct ElevatedNights: Sendable, Equatable {
        public var fates: [NightFate: Int] = [:]
        /// Fed nights: the residual z, and the threshold h it had to beat (before any R0 multiplier).
        public var z: [Double] = []
        public var threshold: [Double] = []
        /// Nights with a lagged baseline: 1.4826 × MAD of the lagged window (bpm), and the night's RHR minus the lagged median.
        public var sigma: [Double] = []
        public var laggedDeviation: [Double] = []
        /// Every elevated night: its RHR minus the streaming median of all earlier nights (the reference's own deviation).
        public var streamingDeviation: [Double] = []

        public init() {}

        public var nights: Int { fates.values.reduce(0, +) }

        public static func + (lhs: ElevatedNights, rhs: ElevatedNights) -> ElevatedNights {
            var sum = lhs
            sum.fates.merge(rhs.fates, uniquingKeysWith: +)
            sum.z += rhs.z
            sum.threshold += rhs.threshold
            sum.sigma += rhs.sigma
            sum.laggedDeviation += rhs.laggedDeviation
            sum.streamingDeviation += rhs.streamingDeviation
            return sum
        }
    }

    /// The acute layer's verdicts on window nights of one cluster group.
    public struct WindowVerdicts: Sendable, Equatable {
        public var nights = 0
        /// R1 (single-night exogenous: the night feeds no residual).
        public var exogenous = 0
        /// R4 hot night (its skin temperature does not count for the gate, and R2's streak breaks).
        public var hotNight = 0
        /// R2 candidate (yellow).
        public var candidate = 0
        /// An R0 context label (threshold × 1.5, or × 1.25 for CLOCK_SHIFT alone).
        public var context = 0

        public init() {}

        public static func + (lhs: WindowVerdicts, rhs: WindowVerdicts) -> WindowVerdicts {
            var sum = lhs
            sum.nights += rhs.nights
            sum.exogenous += rhs.exogenous
            sum.hotNight += rhs.hotNight
            sum.candidate += rhs.candidate
            sum.context += rhs.context
            return sum
        }
    }

    /// How often the gate's evidence shows: in infection windows (any night of the window), and on null exposure nights (the
    /// night and the two before, as the gate reads it).
    public struct GateVisibility: Sendable, Equatable {
        public var infectionWindows = 0
        public var windowsWithRespiratory = 0
        public var windowsWithSkin = 0
        /// Skin temperature z ≥ 2 in the window only on R4 hot nights.
        public var windowsWithVetoedSkinOnly = 0
        public var windowsWithEvidence = 0
        public var nullNights = 0
        public var nullNightsWithRespiratory = 0
        public var nullNightsWithSkin = 0
        public var nullNightsWithEvidence = 0

        public init() {}

        public static func + (lhs: GateVisibility, rhs: GateVisibility) -> GateVisibility {
            var sum = lhs
            sum.infectionWindows += rhs.infectionWindows
            sum.windowsWithRespiratory += rhs.windowsWithRespiratory
            sum.windowsWithSkin += rhs.windowsWithSkin
            sum.windowsWithVetoedSkinOnly += rhs.windowsWithVetoedSkinOnly
            sum.windowsWithEvidence += rhs.windowsWithEvidence
            sum.nullNights += rhs.nullNights
            sum.nullNightsWithRespiratory += rhs.nullNightsWithRespiratory
            sum.nullNightsWithSkin += rhs.nullNightsWithSkin
            sum.nullNightsWithEvidence += rhs.nullNightsWithEvidence
            return sum
        }
    }

    /// One rung of the offline removals (`AcuteGapDiagnostics.Rung`): its null alert rate and its detection on the same traces.
    public struct LadderTally: Sendable, Equatable {
        public var exposureDays = 0
        public var redEvents = 0
        public var infections = DetectionTally()
        /// Reference-only clusters (under production) this rung detects.
        public var recoveredReferenceOnly = 0
        public var acuteRedEvents = 0
        public var acuteRedEventsInInfection = 0

        public init() {}

        public var redEventRate: Double? { NullTally.rate(redEvents, perDays: exposureDays) }
        public var precision: Double? { acuteRedEvents > 0 ? Double(acuteRedEventsInInfection) / Double(acuteRedEvents) : nil }

        public static func + (lhs: LadderTally, rhs: LadderTally) -> LadderTally {
            var sum = lhs
            sum.exposureDays += rhs.exposureDays
            sum.redEvents += rhs.redEvents
            sum.infections = lhs.infections + rhs.infections
            sum.recoveredReferenceOnly += rhs.recoveredReferenceOnly
            sum.acuteRedEvents += rhs.acuteRedEvents
            sum.acuteRedEventsInInfection += rhs.acuteRedEventsInInfection
            return sum
        }
    }

    /// The null run's red nights, Longroad's and the reference's.
    public struct FalseReds: Sendable, Equatable {
        public var longroadNights = 0
        /// The gate evidence that let each Longroad red through (the night and the two before).
        public var longroadRespiratoryOnly = 0
        public var longroadSkinOnly = 0
        public var longroadBoth = 0
        public var longroadContext = 0
        public var longroadMultiNightDrinking = 0
        public var referenceNights = 0
        /// The gate evidence Longroad's gate would have seen on each of the reference's red nights (the night and the two before).
        public var referenceRespiratoryOnly = 0
        public var referenceSkinOnly = 0
        public var referenceBoth = 0
        /// The reference's red nights on which Longroad's statistic was over its threshold (× the R0 multiplier).
        public var referenceLongroadOver = 0
        /// The reference's red nights that the acute layer called R1 (they feed Longroad no residual).
        public var referenceExogenous = 0
        public var referenceContext = 0
        public var referenceMultiNightDrinking = 0

        public init() {}

        public static func + (lhs: FalseReds, rhs: FalseReds) -> FalseReds {
            var sum = lhs
            sum.longroadNights += rhs.longroadNights
            sum.longroadRespiratoryOnly += rhs.longroadRespiratoryOnly
            sum.longroadSkinOnly += rhs.longroadSkinOnly
            sum.longroadBoth += rhs.longroadBoth
            sum.longroadContext += rhs.longroadContext
            sum.longroadMultiNightDrinking += rhs.longroadMultiNightDrinking
            sum.referenceNights += rhs.referenceNights
            sum.referenceRespiratoryOnly += rhs.referenceRespiratoryOnly
            sum.referenceSkinOnly += rhs.referenceSkinOnly
            sum.referenceBoth += rhs.referenceBoth
            sum.referenceLongroadOver += rhs.referenceLongroadOver
            sum.referenceExogenous += rhs.referenceExogenous
            sum.referenceContext += rhs.referenceContext
            sum.referenceMultiNightDrinking += rhs.referenceMultiNightDrinking
            return sum
        }
    }

    public var users = 0
    /// Infection clusters by the person's Apple Watch class (the WHOOP panel is the same people) and group.
    public var clusters: [AppleDeviceClass: [ClusterGroup: Int]] = [:]
    /// Longroad's furthest step on the clusters it missed, for the reference-only and the neither group, by device class.
    public var stages: [ClusterGroup: [AppleDeviceClass: [MissStage: Int]]] = [:]
    /// Reference-only clusters withheld by the gate: the respiratory bin × the skin status.
    public var withheld: [RespiratoryBin: [SkinStatus: Int]] = [:]
    /// Reference-only clusters that never confirmed: each break kind seen (not exclusive), and those with one over-threshold night.
    public var notConfirmed = 0
    public var breaks: [ConfirmationBreak: Int] = [:]
    public var singleOverThresholdNight = 0
    /// Missed clusters (reference-only, neither) with a Longroad red in the five nights after the window.
    public var lateReds: [ClusterGroup: Int] = [:]
    /// The reference's elevated window nights, for the reference-only and the both group.
    public var elevated: [ClusterGroup: ElevatedNights] = [:]
    /// The acute layer's verdicts on window nights, by group and device class.
    public var verdicts: [ClusterGroup: [AppleDeviceClass: WindowVerdicts]] = [:]
    /// The gate's evidence by device class.
    public var visibility: [AppleDeviceClass: GateVisibility] = [:]
    public var ladder: [AcuteGapDiagnostics.Rung: LadderTally] = [:]
    public var falseReds = FalseReds()
    /// Runs (null or acute) on which the offline production rung did not reproduce the engine's red nights; must be 0.
    public var parityMismatches = 0
    /// Longroad and the NightSignal-style cells on the same traces (AC-1's tallies), to recheck the matched cell and S0.
    public var comparator = ComparatorCounts()

    public init() {}

    public static func + (lhs: AcuteGapTally, rhs: AcuteGapTally) -> AcuteGapTally {
        var sum = lhs
        sum.users += rhs.users
        sum.clusters = merged(lhs.clusters, rhs.clusters) { $0.merging($1, uniquingKeysWith: +) }
        sum.stages = merged(lhs.stages, rhs.stages) { a, b in merged(a, b) { $0.merging($1, uniquingKeysWith: +) } }
        sum.withheld = merged(lhs.withheld, rhs.withheld) { $0.merging($1, uniquingKeysWith: +) }
        sum.notConfirmed += rhs.notConfirmed
        sum.breaks.merge(rhs.breaks, uniquingKeysWith: +)
        sum.singleOverThresholdNight += rhs.singleOverThresholdNight
        sum.lateReds.merge(rhs.lateReds, uniquingKeysWith: +)
        sum.elevated = merged(lhs.elevated, rhs.elevated, +)
        sum.verdicts = merged(lhs.verdicts, rhs.verdicts) { a, b in merged(a, b, +) }
        sum.visibility = merged(lhs.visibility, rhs.visibility, +)
        sum.ladder = merged(lhs.ladder, rhs.ladder, +)
        sum.falseReds = lhs.falseReds + rhs.falseReds
        sum.parityMismatches += rhs.parityMismatches
        sum.comparator = lhs.comparator + rhs.comparator
        return sum
    }

    /// Key-wise sum of two dictionaries.
    static func merged<Key: Hashable, Value>(
        _ lhs: [Key: Value], _ rhs: [Key: Value], _ combine: (Value, Value) -> Value
    ) -> [Key: Value] {
        lhs.merging(rhs, uniquingKeysWith: combine)
    }

    // MARK: - Reading

    /// Clusters of a group over all device classes (or one).
    public func clusterCount(_ group: ClusterGroup, device: AppleDeviceClass? = nil) -> Int {
        let classes = device.map { [$0] } ?? AppleDeviceClass.allCases
        return classes.reduce(0) { $0 + (clusters[$1]?[group] ?? 0) }
    }

    public func stageCount(_ group: ClusterGroup, _ stage: MissStage, device: AppleDeviceClass? = nil) -> Int {
        let classes = device.map { [$0] } ?? AppleDeviceClass.allCases
        return classes.reduce(0) { $0 + (stages[group]?[$1]?[stage] ?? 0) }
    }

    public func verdictTotals(_ group: ClusterGroup, device: AppleDeviceClass? = nil) -> WindowVerdicts {
        let classes = device.map { [$0] } ?? AppleDeviceClass.allCases
        return classes.reduce(WindowVerdicts()) { $0 + (verdicts[group]?[$1] ?? WindowVerdicts()) }
    }

    public func visibilityTotals(device: AppleDeviceClass? = nil) -> GateVisibility {
        let classes = device.map { [$0] } ?? AppleDeviceClass.allCases
        return classes.reduce(GateVisibility()) { $0 + (visibility[$1] ?? GateVisibility()) }
    }
}
