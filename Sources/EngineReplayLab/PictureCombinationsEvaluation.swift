import Foundation
import Insights
import ModelEngine
import VitalsCore

/// The picture-combinations preregistration's run (`docs/plans/2026-11-10-picture-combinations-preregistration.md`, a DRAFT;
/// lab only; `--picture-combinations`, section 44). **Not to be run over the replay populations before Roger approves the draft.**
///
/// Per user and panel (the daily age's panels, `DailyAgeEvaluation.Panel`): the production engine's null run and, on the two
/// production panels, its acute run; then, offline over the day traces, every downhill candidate (part A), every age rule of
/// parts B and C, and the per-morning pictures the common yardstick reads once the parts are selected. No engine run differs from
/// the production one: the candidates read the traces only, so section 37's budgets cannot move.
///
/// Deterministic: a user's outcome depends only on (seed, index, configuration); the parallel run sorts users by (seed, user).
public enum PictureCombinationsEvaluation {

    /// The steady period starts in the ninth week, as for the daily age (section 43).
    public static let steadyFromNight = DailyAgeEvaluation.steadyFromNight

    /// One seed set's outcomes.
    public struct SeedSet: Sendable, Equatable {
        public let configuration: ReplayConfiguration
        public let panels: [DailyAgeEvaluation.Panel]
        public let users: [UserOutcome]

        public init(configuration: ReplayConfiguration, panels: [DailyAgeEvaluation.Panel], users: [UserOutcome]) {
            self.configuration = configuration
            self.panels = panels
            self.users = users
        }
    }

    /// One user's outcome on every panel.
    public struct UserOutcome: Sendable, Equatable {
        public let seedIndex: Int
        public let userIndex: Int
        public let sex: Sex
        public let ageYears: Int
        public let device: AppleDeviceClass
        public let panels: [DailyAgeEvaluation.Panel: PanelOutcome]

        public init(
            seedIndex: Int, userIndex: Int, sex: Sex, ageYears: Int, device: AppleDeviceClass,
            panels: [DailyAgeEvaluation.Panel: PanelOutcome]
        ) {
            self.seedIndex = seedIndex
            self.userIndex = userIndex
            self.sex = sex
            self.ageYears = ageYears
            self.device = device
            self.panels = panels
        }
    }

    /// One user's counts on one panel.
    public struct PanelOutcome: Sendable, Equatable {
        /// Part A: per candidate (id), the null run's downhill statistics.
        public var downhill: [String: DownhillStats] = [:]
        /// Part B: per reference rule (id), the age beside the production slope on the mornings that are not strain mornings (so
        /// Go, Steady and Care) and the events of section 43.
        public var ageSlope: [String: AgeSlopeTable] = [:]
        public var events: [String: [DailyAgeEvent: DailyAgeLevelCounts]] = [:]
        /// Part C: per strain rule (id), the split on the null and acute runs together.
        public var strain: [String: StrainSplit] = [:]
        /// The yardstick: the null run's steady-period nights, the slope of each downhill candidate (id) and the age of each
        /// (B, C) rule (`PictureAgeVariants.combined` id) on those nights.
        public var nights: [Int] = []
        public var slopes: [String: [PictureSlope?]] = [:]
        public var levels: [String: [DailyAgeLevel?]] = [:]
        public var lastNight = 0

        public init() {}

        /// The pictures of one (downhill candidate, age rule) choice, by night (nil parts left out).
        public func pictures(downhill: String, age: String) -> [Int: PictureCell] {
            guard let slopes = slopes[downhill], let levels = levels[age] else { return [:] }
            var result: [Int: PictureCell] = [:]
            for (index, night) in nights.enumerated() {
                if let slope = slopes[index], let level = levels[index] { result[night] = PictureCell(level, slope) }
            }
            return result
        }
    }

    /// The (B, C) rules whose ages the yardstick can combine.
    public static var combinedRules: [DailyAgeRule] {
        PictureAgeVariants.reference.flatMap { reference in
            PictureAgeVariants.strain.map { PictureAgeVariants.combined(reference: reference, strain: $0) }
        }
    }

    /// Runs one seed set in parallel. `progress`: (users done, users in the set).
    public static func evaluate(
        _ configuration: ReplayConfiguration, panels: [DailyAgeEvaluation.Panel], progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> SeedSet {
        let jobs = ReplayLab.jobs(for: configuration)
        let collected = await withTaskGroup(of: UserOutcome.self, returning: [UserOutcome].self) { group in
            for job in jobs {
                group.addTask {
                    evaluateUser(seedIndex: job.seedIndex, seed: job.seed, userIndex: job.userIndex, configuration: configuration, panels: panels)
                }
            }
            var results: [UserOutcome] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        let sorted = collected.sorted { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }
        return SeedSet(configuration: configuration, panels: panels, users: sorted)
    }

    /// One user: per panel the null run (and the acute run on the production panels), then `outcome`.
    static func evaluateUser(
        seedIndex: Int, seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, panels: [DailyAgeEvaluation.Panel]
    ) -> UserOutcome {
        let production = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var outcomes: [DailyAgeEvaluation.Panel: PanelOutcome] = [:]
        for panel in panels {
            let user = production.realized(for: panel.data)
            let nullScenario = ReplayScenario(effects: .none, data: panel.data)
            let nullTrace = UserReplay.run(
                user: user, scenario: nullScenario, effects: EffectSchedule.effects(for: nullScenario, user: user),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
            var acuteTrace: UserRunTrace?
            if !panel.isRealism {
                let acuteScenario = ReplayScenario(effects: .acute, data: panel.data)
                acuteTrace = UserReplay.run(
                    user: user, scenario: acuteScenario, effects: EffectSchedule.effects(for: acuteScenario, user: user),
                    calibrationSimulations: configuration.calibrationSimulations, memo: &memo
                )
            }
            outcomes[panel] = outcome(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace)
        }
        return UserOutcome(
            seedIndex: seedIndex, userIndex: userIndex, sex: production.traits.sex, ageYears: production.traits.ageYears,
            device: AppleDeviceProfile.sample(user: production).deviceClass, panels: outcomes
        )
    }

    /// The levels of one rule's outcomes, by night.
    static func levelsByNight(_ days: [DailyAgeDay]) -> [Int: DailyAgeLevel] {
        Dictionary(days.map { ($0.night, $0.level) }, uniquingKeysWith: { first, _ in first })
    }

    /// Everything one user's traces give (pure; the unit tests call it on hand-built traces).
    static func outcome(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?) -> PanelOutcome {
        var outcome = PanelOutcome()
        let slopeMornings = SlopeMorning.mornings(nullTrace)
        let ageMornings = DailyAgeEvaluation.mornings(nullTrace)
        let acuteSlopeMornings = acuteTrace.map(SlopeMorning.mornings)
        let acuteAgeMornings = acuteTrace.map(DailyAgeEvaluation.mornings)

        // The ages: every distinct parameter set once, on the null and the acute run.
        var nullDays: [DailyFigureAge.Parameters: [DailyAgeDay]] = [:]
        var acuteDays: [DailyFigureAge.Parameters: [DailyAgeDay]] = [:]
        let rules = PictureAgeVariants.reference + PictureAgeVariants.strain + combinedRules
        for rule in rules where nullDays[rule.parameters] == nil {
            nullDays[rule.parameters] = rule.run(ageMornings)
            if let acuteAgeMornings { acuteDays[rule.parameters] = rule.run(acuteAgeMornings) }
        }
        let reference = levelsByNight(nullDays[DailyFigureAge.Parameters.production] ?? [])

        // Part A.
        var flagsByCandidate: [String: [Bool]] = [:]
        for candidate in DownhillCandidate.grid {
            let flags = candidate.downhill(slopeMornings)
            flagsByCandidate[candidate.id] = flags
            outcome.downhill[candidate.id] = DownhillStats(
                mornings: slopeMornings, flags: flags, levels: reference, steadyFrom: steadyFromNight
            )
        }

        // Part B: the age beside the production tier on the mornings that are not strain mornings (Go, Steady, Care: the
        // override fixes a strain morning old under every B rule, so it would only dilute the difference), and the events.
        let strainFlags = SlopeMorning.strainFlags(slopeMornings)
        for rule in PictureAgeVariants.reference {
            let days = nullDays[rule.parameters] ?? []
            let levels = levelsByNight(days)
            var table = AgeSlopeTable()
            for (morning, strain) in zip(slopeMornings, strainFlags) where morning.night >= steadyFromNight && !strain {
                guard let level = levels[morning.night], let slope = PictureSlope(tier: morning.tier, downhill: false) else { continue }
                table.add(level: level, slope: slope)
            }
            outcome.ageSlope[rule.id] = table
            let byNight = Dictionary(days.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
            var events = DailyAgeEvaluation.events(user: user, trace: nullTrace, days: byNight)
            if let acuteTrace, let acute = acuteDays[rule.parameters] {
                let acuteByNight = Dictionary(acute.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
                for (event, counts) in DailyAgeEvaluation.clusterEvents(acuteTrace: acuteTrace, acuteDays: acuteByNight, nullDays: byNight) {
                    events[event, default: DailyAgeLevelCounts()] += counts
                }
            }
            outcome.events[rule.id] = events
        }

        // Part C: the split on the null and acute runs together.
        for rule in PictureAgeVariants.strain {
            var split = StrainSplit(
                mornings: slopeMornings, levels: levelsByNight(nullDays[rule.parameters] ?? []), steadyFrom: steadyFromNight
            )
            if let acuteSlopeMornings, let acute = acuteDays[rule.parameters] {
                split = split + StrainSplit(mornings: acuteSlopeMornings, levels: levelsByNight(acute), steadyFrom: steadyFromNight)
            }
            outcome.strain[rule.id] = split
        }

        // The yardstick's per-morning parts.
        let steady = slopeMornings.enumerated().filter { $0.element.night >= steadyFromNight }
        outcome.nights = steady.map(\.element.night)
        outcome.lastNight = slopeMornings.last?.night ?? 0
        for candidate in DownhillCandidate.grid {
            let flags = flagsByCandidate[candidate.id] ?? []
            outcome.slopes[candidate.id] = steady.map { index, morning in
                PictureSlope(tier: morning.tier, downhill: flags.indices.contains(index) && flags[index])
            }
        }
        for rule in combinedRules {
            let levels = levelsByNight(nullDays[rule.parameters] ?? [])
            outcome.levels[rule.id] = outcome.nights.map { levels[$0] }
        }
        return outcome
    }
}
