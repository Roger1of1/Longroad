import Foundation
import ModelEngine
import VitalsCore

/// DQ-1 in shadow (research report of 1 November 2026, section "Apple Watch signals are sparse and shifting, so quality gates
/// matter more than models"; lane b; design note `docs/plans/2026-11-02-dq1-apple-night-quality-shadow.md`): what each Apple
/// night would feed ModelEngine under three quality rules, beside what it feeds now. **Shadow only.** Production never calls this:
/// `AppleNightAssembler` builds the records the engine reads, unchanged, so no engine output, version or fingerprint moves. lr-inspect
/// section 14 counts it over the stored nights and replays the engine with its values (`rows(_:nights:rules:)`,
/// `TierComparison`). Pure and deterministic; independent of input order.
///
/// Rules, fixed here (`version`). Each threshold names its source; where the research gives no number, the constant is a design
/// choice and says so. All of them are judgments to settle by a preregistered replay before any promotion (DQ-2, Roger's decision).
///
/// 1. **Heart-rate coverage gate** (the sleeping RHR). A night whose Watch heart rate covers less than `minimumCoverage` of the
///    main sleep, or nothing in one of its halves (`AppleNightQuality.HeartRateCoverage`, HK-4), feeds no sleeping RHR. One
///    covered under `fullCoverage` feeds it with `partialCoverageVarianceMultiplier` times the observation variance. The night
///    stays scored and keeps its HRV: only the RHR feature is gated.
/// 2. **SDNN sample count** (ln SDNN, the slope of an SDNN-only Watch). A night with fewer than `minimumSDNNSamples` samples
///    feeds no SDNN (production's floor is `EngineParameters.SWC.sdnnMinimumSamples`, 1). The others feed it with the variance
///    scaled by `sampleCountVarianceMultiplier(_:)`, V·(1 + c/n). The research offers the two as alternatives; the shadow records
///    both. The count only weights a value and never becomes a signal itself, so AFib History on or off causes no step.
/// 3. **RMSSD over asleep stages** (ln RMSSD). The night's RMSSD is the median of the samples whose midpoints fall inside asleep
///    stages (`AppleNightQuality.AsleepRMSSD`, computed at the read). A night with none feeds no RMSSD; one with fewer than
///    `wellSampledNight` such samples is weighted as rule 2 weights an SDNN night.
///
/// A rule judges only nights for which production feeds its channel and which carry its inputs: rule 1 needs HK-4's coverage
/// (stored from 1 November 2026), rule 3 the asleep-stage RMSSD (from 2 November 2026); rule 2 reads the SDNN sample count, which
/// every night has. Other nights count as not judged and keep production's value.
public enum AppleNightQualityShadow {

    /// The rules and thresholds of the type comment. Any change to them is a new version.
    public static let version = "dq1-apple-night-shadow 1.0.0"

    // MARK: - Thresholds

    /// Rule 1: research DQ-1, "requires at least 50% of the main sleep covered, with buckets in both halves". A judgment to
    /// preregister.
    public static let minimumCoverage = 0.5
    /// Rule 1: research DQ-1, "doubles the noise between 50% and 80%". A judgment to preregister.
    public static let fullCoverage = 0.8
    /// Rule 1: research DQ-1's "doubles the noise", read as the observation variance, the convention of the engine's noise
    /// multipliers (`EngineParameters.calibratingNoiseVarianceMultiplier`). Reading it as the variance is a design choice.
    public static let partialCoverageVarianceMultiplier = 2.0
    /// Rule 2: research DQ-1, "requires at least two SDNN samples per night".
    public static let minimumSDNNSamples = 2
    /// Rules 2 and 3: c in V·(1 + c/n). **Design choice**: the research leaves c to a replay ("c fixed by replay"). With 1, a
    /// one-sample night counts half as much as a well-sampled one (weight n / (n + c)).
    public static let sampleCountVarianceConstant = 1.0
    /// Rule 3: research DQ-1, "weights nights with fewer than 12 samples like SDNN nights". Ending rule 2's weighting at the same
    /// 12 samples is a **design choice** (the research gives SDNN no such end): one rule for both channels, and from 12 samples the
    /// multiplier would be at most 1 + c/12 anyway.
    public static let wellSampledNight = 12

    /// The three rules, in the order of the type comment.
    public enum Rule: String, Sendable, CaseIterable {
        case heartRateCoverage
        case sdnnSampleCount
        case asleepRMSSD
    }

    /// One engine input of one night under one rule.
    public struct Channel: Sendable, Equatable {
        /// What production feeds the engine: the assembled recovery's value (bpm for the sleeping RHR, ms for SDNN and RMSSD);
        /// nil when it feeds nothing (the night is not scored, or has no such value).
        public let production: Double?
        /// What the rule would feed instead; `production` when the rule keeps the value or cannot judge the night.
        public let shadow: Double?
        /// The observation-variance multiplier the rule would add to `shadow` (1: none), in the convention of the engine's noise
        /// multipliers.
        public let varianceMultiplier: Double
        /// Whether the rule could judge the night: production feeds a value and the night carries the rule's inputs.
        public let isJudged: Bool

        public init(production: Double?, shadow: Double?, varianceMultiplier: Double, isJudged: Bool) {
            self.production = production
            self.shadow = shadow
            self.varianceMultiplier = varianceMultiplier
            self.isJudged = isJudged
        }

        /// Production's value, kept: the rule has nothing to judge the night by.
        static func unjudged(_ production: Double?) -> Channel {
            Channel(production: production, shadow: production, varianceMultiplier: 1, isJudged: false)
        }

        /// The rule removes production's value.
        public var isDropped: Bool { production != nil && shadow == nil }
        /// The rule feeds another value.
        public var isReplaced: Bool {
            guard let production, let shadow else { return false }
            return production != shadow
        }
        /// The rule raises the value's noise.
        public var isWeighted: Bool { varianceMultiplier != 1 }
        public var isChanged: Bool { isDropped || isReplaced || isWeighted }
    }

    /// One night under the three rules.
    public struct Night: Sendable, Equatable {
        public let cycleID: CycleID
        /// Rule 1.
        public let sleepRHR: Channel
        /// Rule 2.
        public let sdnn: Channel
        /// Rule 3.
        public let rmssd: Channel

        public init(cycleID: CycleID, sleepRHR: Channel, sdnn: Channel, rmssd: Channel) {
            self.cycleID = cycleID
            self.sleepRHR = sleepRHR
            self.sdnn = sdnn
            self.rmssd = rmssd
        }

        public func channel(_ rule: Rule) -> Channel {
            switch rule {
            case .heartRateCoverage: sleepRHR
            case .sdnnSampleCount: sdnn
            case .asleepRMSSD: rmssd
            }
        }
    }

    // MARK: - Evaluation

    /// Every night under the three rules, in the assembler's order (main-sleep start, then cycle ID) and with its de-duplication.
    /// Production's values are the assembler's own (`AppleNightAssembler.assemble`), never recomputed here.
    public static func evaluate(_ nights: [AppleNightRecord]) -> [Night] {
        let recoveries = AppleNightAssembler.assemble(nights).recoveries
        return AppleNightAssembler.deduplicated(nights)
            .sorted { ($0.main.start, $0.cycleID.rawValue) < ($1.main.start, $1.cycleID.rawValue) }
            .map { night in
                let production = recoveries[night.cycleID]
                return Night(
                    cycleID: night.cycleID,
                    sleepRHR: sleepRHR(night, production: production?.restingHeartRate),
                    sdnn: sdnn(night, production: production?.hrvSDNN),
                    rmssd: rmssd(night, production: production?.hrvRMSSD)
                )
            }
    }

    /// Rule 1 for one night, given production's sleeping RHR.
    public static func sleepRHR(_ night: AppleNightRecord, production: Double?) -> Channel {
        guard production != nil, let coverage = night.quality?.heartRateCoverage else { return .unjudged(production) }
        if failsCoverageGate(coverage) {
            return Channel(production: production, shadow: nil, varianceMultiplier: 1, isJudged: true)
        }
        let multiplier = coverage.whole < fullCoverage ? partialCoverageVarianceMultiplier : 1
        return Channel(production: production, shadow: production, varianceMultiplier: multiplier, isJudged: true)
    }

    /// Rule 1's gate: under `minimumCoverage` of the main sleep, or a half without heart rate. lr-inspect section 13 also counts
    /// the stored nights it fails, scored or not.
    public static func failsCoverageGate(_ coverage: AppleNightQuality.HeartRateCoverage) -> Bool {
        coverage.whole < minimumCoverage || coverage.firstHalf <= 0 || coverage.secondHalf <= 0
    }

    /// Rule 2 for one night, given production's SDNN (nil unless the night is scored on an SDNN-only Watch).
    public static func sdnn(_ night: AppleNightRecord, production: Double?) -> Channel {
        guard production != nil else { return .unjudged(nil) }
        let count = night.sdnnSampleCount
        guard count >= minimumSDNNSamples else {
            return Channel(production: production, shadow: nil, varianceMultiplier: 1, isJudged: true)
        }
        return Channel(production: production, shadow: production, varianceMultiplier: sampleCountVarianceMultiplier(count), isJudged: true)
    }

    /// Rule 3 for one night, given production's RMSSD.
    public static func rmssd(_ night: AppleNightRecord, production: Double?) -> Channel {
        guard production != nil, let asleep = night.quality?.asleepRMSSD else { return .unjudged(production) }
        guard let median = asleep.median else {
            return Channel(production: production, shadow: nil, varianceMultiplier: 1, isJudged: true)
        }
        return Channel(
            production: production, shadow: median, varianceMultiplier: sampleCountVarianceMultiplier(asleep.sampleCount),
            isJudged: true
        )
    }

    /// Rules 2 and 3: V·(1 + c/n) under `wellSampledNight` samples, none from there on. A count under 1 is taken as 1.
    public static func sampleCountVarianceMultiplier(_ count: Int) -> Double {
        guard count < wellSampledNight else { return 1 }
        return 1 + sampleCountVarianceConstant / Double(max(count, 1))
    }

    /// A channel's value as the engine's feature: the sleeping RHR itself (bpm), ln of an HRV value (`FeatureRow.lnSDNN`,
    /// `lnRMSSD`; nil when not positive, as there).
    public static func feature(_ value: Double, rule: Rule) -> Double? {
        switch rule {
        case .heartRateCoverage: value
        case .sdnnSampleCount, .asleepRMSSD: value > 0 ? log(value) : nil
        }
    }

    // MARK: - Summary

    /// The median and range of some values.
    public struct Spread: Sendable, Equatable {
        public let count: Int
        public let median: Double
        public let minimum: Double
        public let maximum: Double

        public init(count: Int, median: Double, minimum: Double, maximum: Double) {
            self.count = count
            self.median = median
            self.minimum = minimum
            self.maximum = maximum
        }

        /// nil for no values.
        public init?(_ values: [Double]) {
            guard let median = DeterministicStats.median(values), let minimum = values.min(), let maximum = values.max() else {
                return nil
            }
            self.init(count: values.count, median: median, minimum: minimum, maximum: maximum)
        }
    }

    /// One rule over a set of nights (lr-inspect section 14). Differences are in the engine's feature units: bpm for the
    /// sleeping RHR, ln ms for SDNN and RMSSD (`feature(_:rule:)`).
    public struct RuleSummary: Sendable, Equatable {
        public let rule: Rule
        /// Nights for which production feeds the rule's channel.
        public let withValue: Int
        /// Of those, the nights the rule could judge.
        public let judged: Int
        public let dropped: Int
        public let replaced: Int
        public let weighted: Int
        /// Nights the rule changes in any way; a night both replaced and weighted counts once.
        public let changed: Int
        /// Dropped nights: production's feature minus the median production feature of the judged nights the rule keeps, so how
        /// far the dropped nights sat from the kept ones. nil when none was dropped or none kept.
        public let droppedOffset: Spread?
        /// Replaced nights: the shadow's feature minus production's.
        public let replacement: Spread?
        /// Weighted nights: the variance multiplier.
        public let multiplier: Spread?

        public init(rule: Rule, nights: [Night]) {
            self.rule = rule
            let channels = nights.map { $0.channel(rule) }.filter { $0.production != nil }
            let judged = channels.filter(\.isJudged)
            withValue = channels.count
            self.judged = judged.count
            dropped = judged.filter(\.isDropped).count
            replaced = judged.filter(\.isReplaced).count
            weighted = judged.filter(\.isWeighted).count
            changed = judged.filter(\.isChanged).count
            func feature(_ value: Double?) -> Double? { value.flatMap { AppleNightQualityShadow.feature($0, rule: rule) } }
            let kept = DeterministicStats.median(judged.filter { !$0.isDropped }.compactMap { feature($0.production) })
            droppedOffset = kept.flatMap { kept in
                Spread(judged.filter(\.isDropped).compactMap { feature($0.production).map { $0 - kept } })
            }
            replacement = Spread(judged.filter(\.isReplaced).compactMap { channel in
                guard let shadow = feature(channel.shadow), let production = feature(channel.production) else { return nil }
                return shadow - production
            })
            multiplier = Spread(judged.filter(\.isWeighted).map(\.varianceMultiplier))
        }
    }

    // MARK: - Rows for a counterfactual replay

    /// The engine's rows with `rules`' values on the Apple nights in `nights`: a dropped value becomes nil, a replaced RMSSD its
    /// shadow (as ln). Only scored rows that have the value change; every other field is kept. The variance multipliers are not
    /// applied: `FeatureRow` has no per-night noise input, so a replay of these rows shows what the value changes alone would do.
    public static func rows(_ rows: [FeatureRow], nights: [Night], rules: Set<Rule>) -> [FeatureRow] {
        guard !rules.isEmpty else { return rows }
        let byCycle = Dictionary(nights.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        return rows.map { row in
            guard row.isScored, let night = byCycle[row.cycleID] else { return row }
            var sleepRHR = row.sleepRHR
            var lnRMSSD = row.lnRMSSD
            var lnSDNN = row.lnSDNN
            if rules.contains(.heartRateCoverage), night.sleepRHR.isDropped { sleepRHR = nil }
            if rules.contains(.sdnnSampleCount), night.sdnn.isDropped { lnSDNN = nil }
            if rules.contains(.asleepRMSSD), lnRMSSD != nil, night.rmssd.isDropped || night.rmssd.isReplaced {
                lnRMSSD = night.rmssd.shadow.flatMap { feature($0, rule: .asleepRMSSD) }
            }
            guard sleepRHR != row.sleepRHR || lnRMSSD != row.lnRMSSD || lnSDNN != row.lnSDNN else { return row }
            return replacingNightValues(row, sleepRHR: sleepRHR, lnRMSSD: lnRMSSD, lnSDNN: lnSDNN)
        }
    }

    /// `row` with three night values replaced, every other field as it was.
    static func replacingNightValues(_ row: FeatureRow, sleepRHR: Double?, lnRMSSD: Double?, lnSDNN: Double?) -> FeatureRow {
        FeatureRow(
            cycleID: row.cycleID, cycleStart: row.cycleStart, timezoneOffset: row.timezoneOffset, labels: row.labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: row.spo2, skinTemp: row.skinTemp,
            isCalibrating: row.isCalibrating, isScored: row.isScored,
            totalSleepTime: row.totalSleepTime, remTime: row.remTime, slowWaveTime: row.slowWaveTime,
            respiratoryRate: row.respiratoryRate, sleepOnset: row.sleepOnset, sleepEnd: row.sleepEnd,
            strain: row.strain, steps: row.steps, walkingSpeed: row.walkingSpeed, vo2Max: row.vo2Max, standHours: row.standHours,
            isWorkday: row.isWorkday, hardwareChanged: row.hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: row.precedingDaytimeZeroStepHR, walkingHeartRate: row.walkingHeartRate,
            heartRateRecovery: row.heartRateRecovery
        )
    }
}
