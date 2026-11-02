import Foundation
import Insights
import ModelEngine
import VitalsCore

/// The replay of the TS-6 realism variants (`--realism`; preregistration
/// `docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, section 7). Each arm is one data variant (production or a
/// realism variant that passed the gate) with its scenarios; every arm reads its own person (`SyntheticUser.realized`) everywhere
/// the lab reads one (records, behaviour truth, check-ins, daytime heart rate, the SRI's sleep truth, the attribution tables).
/// Nothing is selected: every row is a report beside production's row from the same run.
public enum RealismReplay {

    /// One row of section 7.1's table: a data variant and its scenarios.
    public struct Arm: Hashable, Sendable {
        public let id: String
        public let data: ReplayScenario.DataVariant
        public let effects: [ReplayScenario.Effects]

        public init(id: String, data: ReplayScenario.DataVariant, effects: [ReplayScenario.Effects]) {
            self.id = id
            self.data = data
            self.effects = effects
        }

        public var isApple: Bool { data.isAppleWatch }
        public var isRealism: Bool { RealismVariant(data) != nil }
        public var scenarios: [ReplayScenario] { effects.map { ReplayScenario(effects: $0, data: data) } }
        public var null: ReplayScenario { ReplayScenario(effects: .none, data: data) }
        public var acute: ReplayScenario { ReplayScenario(effects: .acute, data: data) }
        /// The paired WHOOP arm of an Apple arm in the 37a.AG-style table (the same latent person on WHOOP), if it runs.
        public var whoopPair: String? {
            switch data {
            case .appleWatch: "P"
            case .appleWatchRealismAll, .appleWatchRealismAllRealWear: "V7"
            default: nil
            }
        }
    }

    /// The four presets of `--realism` (section 7.1): the population, users, nights and calibration budget of `full`, `holdout`,
    /// `apple` and `apple-holdout`; only the scenario list is the flag's own.
    public enum Preset: String, Sendable, CaseIterable {
        case full
        case holdout
        case apple
        case appleHoldout = "apple-holdout"

        public var isApple: Bool { self == .apple || self == .appleHoldout }
        public var isHoldout: Bool { self == .holdout || self == .appleHoldout }

        public var base: ReplayConfiguration {
            switch self {
            case .full: .full
            case .holdout: .holdout
            case .apple: .apple
            case .appleHoldout: .appleHoldout
            }
        }

        /// Section 7.1's arms: 27 scenarios on each WHOOP-shaped preset, 12 on each Apple preset.
        public var arms: [Arm] { isApple ? RealismReplay.appleArms : RealismReplay.whoopArms }
    }

    /// The WHOOP-shaped presets (`full`, `holdout`).
    public static let whoopArms: [Arm] = [
        Arm(id: "P", data: .production, effects: [.none, .acute, .slow(.moderate), .slow(.large), .hrvDecline]),
        Arm(id: "V1", data: .realismWear, effects: [.none, .acute]),
        Arm(id: "V2", data: .realismTails, effects: [.none, .acute]),
        Arm(id: "V3", data: .realismHRVNoise, effects: [.none, .acute, .hrvDecline]),
        Arm(id: "V4", data: .realismSkinTemperature, effects: [.none, .acute]),
        Arm(id: "V5", data: .realismSleep, effects: [.none, .acute, .slow(.moderate), .slow(.large)]),
        Arm(id: "V6", data: .realismSleepWeekend, effects: [.none, .acute]),
        Arm(id: "V7", data: .realismAll, effects: [.none, .acute, .slow(.moderate), .slow(.large), .hrvDecline]),
        Arm(id: "V7r", data: .realismAllRealWear, effects: [.none, .acute]),
    ]

    /// The Apple presets (`apple`, `apple-holdout`): WHOOP production and V7, Apple production, V1a, V7a and V7ar.
    public static let appleArms: [Arm] = [
        Arm(id: "P", data: .production, effects: [.none, .acute]),
        Arm(id: "V7", data: .realismAll, effects: [.none, .acute]),
        Arm(id: "P-Apple", data: .appleWatch, effects: [.none, .acute]),
        Arm(id: "V1a", data: .appleWatchRealismWear, effects: [.none, .acute]),
        Arm(id: "V7a", data: .appleWatchRealismAll, effects: [.none, .acute]),
        Arm(id: "V7ar", data: .appleWatchRealismAllRealWear, effects: [.none, .acute]),
    ]

    /// The arms that run (production, and the realism variants that passed the gate) and those that do not ("not run (gate)").
    public static func split(_ arms: [Arm], record: RealismGateRecord.Record) -> (run: [Arm], notRun: [Arm]) {
        let run = arms.filter { !$0.isRealism || record.passed.contains($0.data) }
        return (run, arms.filter { !run.contains($0) })
    }

    /// The configuration of a preset: the base preset with the arms' scenarios and no freeze-cap or tuning grid.
    public static func configuration(_ preset: Preset, arms: [Arm]) -> ReplayConfiguration {
        let base = preset.base
        return ReplayConfiguration(
            populationSeeds: base.populationSeeds, usersPerSeed: base.usersPerSeed, dayRange: base.dayRange,
            calibrationSimulations: base.calibrationSimulations, scenarios: arms.flatMap(\.scenarios), population: base.population
        )
    }

    /// Runs the arms in parallel over users; the result is the same as `runSequentially` (sorted by seed and user).
    public static func run(
        _ configuration: ReplayConfiguration, arms: [Arm], notRun: [Arm] = [],
        progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> RealismResults {
        let jobs = ReplayLab.jobs(for: configuration)
        let outcomes = await withTaskGroup(of: RealismUserOutcome.self, returning: [RealismUserOutcome].self) { group in
            for job in jobs {
                group.addTask {
                    evaluateUser(seedIndex: job.seedIndex, seed: job.seed, userIndex: job.userIndex, configuration: configuration, arms: arms)
                }
            }
            var collected: [RealismUserOutcome] = []
            for await outcome in group {
                collected.append(outcome)
                progress?(collected.count, jobs.count)
            }
            return collected
        }
        return RealismResults(configuration: configuration, arms: arms, notRun: notRun, outcomes: outcomes)
    }

    public static func runSequentially(_ configuration: ReplayConfiguration, arms: [Arm], notRun: [Arm] = []) -> RealismResults {
        let outcomes = ReplayLab.jobs(for: configuration).map { job in
            evaluateUser(seedIndex: job.seedIndex, seed: job.seed, userIndex: job.userIndex, configuration: configuration, arms: arms)
        }
        return RealismResults(configuration: configuration, arms: arms, notRun: notRun, outcomes: outcomes)
    }

    /// One user: every arm's scenarios through `UserReplay.run` (which reads the arm's person), then the arm's tallies.
    public static func evaluateUser(
        seedIndex: Int, seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, arms: [Arm]
    ) -> RealismUserOutcome {
        let production = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var outcomes: [String: RealismArmOutcome] = [:]
        for arm in arms {
            let user = production.realized(for: arm.data)
            var traces: [ReplayScenario: UserRunTrace] = [:]
            for scenario in arm.scenarios {
                traces[scenario] = UserReplay.run(
                    user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user),
                    calibrationSimulations: configuration.calibrationSimulations, memo: &memo
                )
            }
            outcomes[arm.id] = RealismArmOutcome(arm: arm, user: user, traces: traces, configuration: configuration)
        }
        return RealismUserOutcome(
            seedIndex: seedIndex, userIndex: userIndex, cohort: production.traits.cohort,
            drinkingNightsPerWeek: production.traits.lifestyle.drinkingNightsPerWeek, days: production.nights.count, arms: outcomes
        )
    }
}

/// One user's realism replay: every arm's tallies.
public struct RealismUserOutcome: Sendable, Equatable {
    public let seedIndex: Int
    public let userIndex: Int
    public let cohort: UserTraits.Cohort
    public let drinkingNightsPerWeek: Double
    public let days: Int
    public let arms: [String: RealismArmOutcome]
}

/// The tallies of one arm for one user (section 7.2's metrics (a)–(m); (n) and (o) are read off them in the report).
public struct RealismArmOutcome: Sendable, Equatable {
    /// (a), (c), (d): the null run's counts (`NullTally`, the section 37 definitions).
    public let null: NullTally
    /// (b): resets and activation in the null run.
    public let resets: RealismResetTally
    /// (e): the red nights' attributions and their base rate among the confirmation layer's residual nights (table F).
    public let redAttributions: AttributionCounts
    public let nightAttributions: AttributionCounts
    /// (f): context labels in the null run.
    public let labels: RealismLabelTally
    /// (g): T21's production setting on the arm's null and acute runs.
    public let offSignal: OffSignalCounts
    /// (h): slope tier and band in the null run.
    public let slopeTiers: SlopeTierTally
    /// (i): the SRI channel (WHOOP arms; empty on Apple arms).
    public let sri: SRITally
    /// (j): the behaviour associations in the null run.
    public let associations: AssociationTally
    /// (k): every injected effect's outcome (scenario = the arm's).
    public let effects: [EffectOutcome]
    /// (l): per infection cluster of the acute run, its position against the arm's unforced wear.
    public let clusterWear: [RealismClusterWear]
    /// (m): the Apple arm's watch class and coverage (nil / empty on WHOOP arms).
    public let appleDevice: AppleDeviceClass?
    public let appleCoverage: AppleCoverageTally

    public init(arm: RealismReplay.Arm, user: SyntheticUser, traces: [ReplayScenario: UserRunTrace], configuration: ReplayConfiguration) {
        guard let nullTrace = traces[arm.null] else {
            preconditionFailure("every realism arm runs its null scenario")
        }
        null = NullTally(trace: nullTrace, user: user)
        resets = RealismResetTally(trace: nullTrace)
        redAttributions = AttributionCounts(nullTrace.days.filter(\.cusumIsRed).map { RedAttribution(day: $0, user: user) })
        nightAttributions = AttributionCounts(
            nullTrace.days.filter { $0.layers.acuteCUSUM && $0.cusumResidual != nil }.map { RedAttribution(day: $0, user: user) }
        )
        labels = RealismLabelTally(trace: nullTrace)
        offSignal = OffSignalTally(traces: traces, data: arm.data, settings: [.production]).points[.production] ?? OffSignalCounts()
        slopeTiers = SlopeTierTally(trace: nullTrace)
        let phase7 = user.traits.population == .phase7
        if phase7, !arm.isApple {
            let slow = ReplayScenario.SlowMagnitude.allCases.filter { arm.effects.contains(.slow($0)) }.map { ReplayScenario.slow($0) }
            let sriConfiguration = ReplayConfiguration(
                populationSeeds: configuration.populationSeeds, usersPerSeed: configuration.usersPerSeed,
                dayRange: configuration.dayRange, calibrationSimulations: configuration.calibrationSimulations,
                scenarios: [.null] + slow, population: configuration.population
            )
            sri = ReplayLab.sriTally(user: user, configuration: sriConfiguration)
        } else {
            sri = SRITally()
        }
        associations = phase7 ? AssociationTally(user: user, nullTrace: nullTrace) : AssociationTally()
        effects = arm.scenarios.filter { !$0.isNull }.flatMap { scenario -> [EffectOutcome] in
            traces[scenario].map { EffectEvaluator.outcomes(trace: $0, nullTrace: nullTrace, cohort: user.traits.cohort) } ?? []
        }
        // The arm's unforced wear (the null run's nights, before any forcing around injected clusters).
        let observations = PhysiologyModel.observe(user: user, effects: [], data: arm.data)
        let recorded: [Bool]
        if arm.isApple {
            let output = AppleRecordAssembler.assemble(user: user, observations: observations, effects: [])
            recorded = output.readings.map { $0 != nil }
            appleDevice = output.profile.deviceClass
            appleCoverage = AppleCoverageTally(output: output)
        } else {
            recorded = observations.map(\.isRecorded)
            appleDevice = nil
            appleCoverage = AppleCoverageTally()
        }
        let acute = effects.filter { $0.kind == .infection && $0.scenario == arm.acute }
        clusterWear = acute.map { RealismClusterWear(outcome: $0, recorded: recorded) }
    }
}

/// Metric (b): resets in the null run (spec 5.7: more than 14 missing days reset the detectors, more than 60 re-enter the cold
/// start) and the nights until the acute rules and the confirmation layer first run.
public struct RealismResetTally: Sendable, Equatable {
    public var users = 0
    public var nights = 0
    /// Reset episodes (one per gap of more than 14 missing days) that stayed detector resets, and those that re-entered the
    /// cold start (more than 60).
    public var detectorResets = 0
    public var coldStarts = 0
    /// Users with at least one reset of either kind.
    public var usersWithReset = 0
    /// Per user (concatenated): the night on which the acute rules first ran, and the confirmation layer (nil: never).
    public var firstAcuteRulesNight: [Int] = []
    public var firstConfirmationNight: [Int] = []
    public var neverConfirmation = 0

    public init() {}

    public init(trace: UserRunTrace) {
        users = 1
        nights = trace.days.last.map { $0.night + 1 } ?? 0
        // The engine's step 0 resets on every day whose main channel has been missing for more than 14 days, so a long gap
        // resets on each of its later placeholder rows and on the first row after it: one gap is one reset episode (a maximal
        // run of rows with a reset), a cold-start re-entry when any row of it re-entered the cold start.
        var inEpisode = false
        var episodeColdStart = false
        func close() {
            guard inEpisode else { return }
            if episodeColdStart { coldStarts += 1 } else { detectorResets += 1 }
            inEpisode = false
            episodeColdStart = false
        }
        for day in trace.days {
            if day.resetKind == .none {
                close()
            } else {
                inEpisode = true
                if day.resetKind == .coldStart { episodeColdStart = true }
            }
        }
        close()
        usersWithReset = detectorResets + coldStarts > 0 ? 1 : 0
        if let night = trace.days.first(where: \.layers.acuteRules)?.night { firstAcuteRulesNight = [night] }
        if let night = trace.days.first(where: \.layers.acuteCUSUM)?.night {
            firstConfirmationNight = [night]
        } else {
            neverConfirmation = 1
        }
    }

    public static func + (lhs: RealismResetTally, rhs: RealismResetTally) -> RealismResetTally {
        var sum = lhs
        sum.users += rhs.users
        sum.nights += rhs.nights
        sum.detectorResets += rhs.detectorResets
        sum.coldStarts += rhs.coldStarts
        sum.usersWithReset += rhs.usersWithReset
        sum.firstAcuteRulesNight += rhs.firstAcuteRulesNight
        sum.firstConfirmationNight += rhs.firstConfirmationNight
        sum.neverConfirmation += rhs.neverConfirmation
        return sum
    }
}

/// Metric (f): context labels on the null run's scored nights, and red and yellow nights carrying an R0 label.
public struct RealismLabelTally: Sendable, Equatable {
    public var scoredNights = 0
    public var late = 0
    public var weekend = 0
    public var training = 0
    public var travel = 0
    /// Scored nights with any R0 label (`DayTrace.hasContextLabel`, the production menstrual handling's R0 set).
    public var anyR0 = 0
    public var redNights = 0
    public var redWithR0 = 0
    public var yellowNights = 0
    public var yellowWithR0 = 0

    public init() {}

    public init(trace: UserRunTrace) {
        for day in trace.days {
            if day.isScored {
                scoredNights += 1
                if day.labels.contains(.late) { late += 1 }
                if day.labels.contains(.weekend) { weekend += 1 }
                if day.labels.contains(.training) { training += 1 }
                if day.labels.contains(.travel) { travel += 1 }
                if day.hasContextLabel { anyR0 += 1 }
            }
            if day.cusumIsRed {
                redNights += 1
                if day.hasContextLabel { redWithR0 += 1 }
            }
            if day.isYellow {
                yellowNights += 1
                if day.hasContextLabel { yellowWithR0 += 1 }
            }
        }
    }

    public static func + (lhs: RealismLabelTally, rhs: RealismLabelTally) -> RealismLabelTally {
        var sum = lhs
        sum.scoredNights += rhs.scoredNights
        sum.late += rhs.late
        sum.weekend += rhs.weekend
        sum.training += rhs.training
        sum.travel += rhs.travel
        sum.anyR0 += rhs.anyR0
        sum.redNights += rhs.redNights
        sum.redWithR0 += rhs.redWithR0
        sum.yellowNights += rhs.yellowNights
        sum.yellowWithR0 += rhs.yellowWithR0
        return sum
    }
}

/// Metric (l): one infection cluster against the arm's unforced wear (the null run's recorded nights): detected, whether its
/// first night falls within 28 nights after a gap of 8 or more unrecorded nights, and whether none of its first three nights is
/// recorded. Both subsets are defined on the unforced wear, so the forced-wear and real-wear rows count the same clusters.
public struct RealismClusterWear: Sendable, Equatable {
    public let detected: Bool
    public let afterGap: Bool
    public let firstThreeUnrecorded: Bool

    /// A gap: at least this many consecutive unrecorded nights; the cluster's first night within this many nights after it.
    public static let gapNights = 8
    public static let afterGapNights = 28

    public init(detected: Bool, afterGap: Bool, firstThreeUnrecorded: Bool) {
        self.detected = detected
        self.afterGap = afterGap
        self.firstThreeUnrecorded = firstThreeUnrecorded
    }

    public init(outcome: EffectOutcome, recorded: [Bool]) {
        let start = outcome.startNight
        func isRecorded(_ night: Int) -> Bool { recorded.indices.contains(night) ? recorded[night] : true }
        var afterGap = false
        var run = 0
        // Walk the nights before the cluster: a run of ≥ 8 unrecorded nights whose last night g has 1 ≤ start − g ≤ 28.
        for night in 0..<max(0, start) {
            if isRecorded(night) {
                if run >= Self.gapNights, start - (night - 1) <= Self.afterGapNights { afterGap = true }
                run = 0
            } else {
                run += 1
            }
        }
        // A gap still open on the night before the cluster ends right before it (start − g = 1).
        if run >= Self.gapNights { afterGap = true }
        self.init(
            detected: outcome.detected, afterGap: afterGap,
            firstThreeUnrecorded: (start..<(start + 3)).allSatisfy { !isRecorded($0) }
        )
    }
}

/// The realism replay of one preset: the arms that ran, those that did not (gate), and every user's outcome.
public struct RealismResults: Sendable, Equatable {
    public let configuration: ReplayConfiguration
    public let arms: [RealismReplay.Arm]
    public let notRun: [RealismReplay.Arm]
    public let outcomes: [RealismUserOutcome]

    public init(configuration: ReplayConfiguration, arms: [RealismReplay.Arm], notRun: [RealismReplay.Arm], outcomes: [RealismUserOutcome]) {
        self.configuration = configuration
        self.arms = arms
        self.notRun = notRun
        self.outcomes = outcomes.sorted { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }
    }

    /// One arm's per-user outcomes, optionally for a subset of users.
    public func arm(_ id: String, where include: (RealismUserOutcome) -> Bool = { _ in true }) -> [RealismArmOutcome] {
        outcomes.filter(include).compactMap { $0.arms[id] }
    }

    public func null(_ id: String, where include: (RealismUserOutcome) -> Bool = { _ in true }) -> NullTally {
        arm(id, where: include).map(\.null).reduce(NullTally(), +)
    }
}
