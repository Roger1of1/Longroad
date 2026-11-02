import Foundation
import ModelEngine

/// AC-1's run (preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`): each user's null and acute
/// runs on the production engine, once per panel (WHOOP-format data, and the same people wearing only an Apple Watch), and every arm
/// of `ComparatorArm.catalog` computed offline on those traces. The engine is not changed and no scenario, data variant or random
/// stream is added: the traces are bitwise those of the lab's existing `.null`, `.acute`, `.appleNull` and `.appleAcute` runs.
///
/// Deterministic: a user's counts depend only on (seed, index, configuration); the parallel run sums them in (seed, user) order, so
/// it equals the sequential one.
public enum ComparatorGrid {

    /// The two panels.
    public enum Panel: String, Sendable, CaseIterable, Comparable {
        case whoop
        case appleWatch

        public static func < (lhs: Panel, rhs: Panel) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        public var nullScenario: ReplayScenario { self == .whoop ? .null : .appleNull }
        public var acuteScenario: ReplayScenario { self == .whoop ? .acute : .appleAcute }

        public var title: String {
            switch self {
            case .whoop: "WHOOP-format data"
            case .appleWatch: "Apple Watch only"
            }
        }
    }

    /// The scenarios the comparison runs: both panels' null and acute runs.
    public static let scenarios: [ReplayScenario] = [.null, .acute, .appleNull, .appleAcute]

    /// One seed set's counts.
    public struct SeedSet: Sendable, Equatable {
        public let configuration: ReplayConfiguration
        public let panels: [Panel: ComparatorCounts]
        /// Person-years of null nights, all rows (the run information line).
        public let personYears: Double
    }

    /// Tuning seeds select, holdout seeds confirm (preregistration section 6).
    public struct Result: Sendable, Equatable {
        public let tuning: SeedSet
        public let holdout: SeedSet?
    }

    /// The panels a configuration runs: those whose null and acute scenarios it holds.
    public static func panels(in configuration: ReplayConfiguration) -> [Panel] {
        Panel.allCases.filter { configuration.scenarios.contains($0.nullScenario) && configuration.scenarios.contains($0.acuteScenario) }
    }

    /// Both seed sets (the CLI's `--comparators`). `progress`: (seed-set label, users done, users in the set).
    public static func run(
        tuning: ReplayConfiguration, holdout: ReplayConfiguration?, progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async -> Result {
        let tuningSet = await evaluate(tuning) { done, total in progress?("tuning", done, total) }
        var holdoutSet: SeedSet?
        if let holdout {
            holdoutSet = await evaluate(holdout) { done, total in progress?("holdout", done, total) }
        }
        return Result(tuning: tuningSet, holdout: holdoutSet)
    }

    private struct UserResult: Sendable {
        let seedIndex: Int
        let userIndex: Int
        let panels: [Panel: ComparatorCounts]
        let nights: Int
    }

    /// One seed set, in parallel.
    public static func evaluate(_ configuration: ReplayConfiguration, progress: (@Sendable (Int, Int) -> Void)? = nil) async -> SeedSet {
        let jobs = ReplayLab.jobs(for: configuration)
        let collected = await withTaskGroup(of: UserResult.self, returning: [UserResult].self) { group in
            for job in jobs {
                group.addTask {
                    let (panels, nights) = evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration)
                    return UserResult(seedIndex: job.seedIndex, userIndex: job.userIndex, panels: panels, nights: nights)
                }
            }
            var results: [UserResult] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        return sum(collected, configuration: configuration)
    }

    /// One seed set, sequentially (tests).
    public static func evaluateSequentially(_ configuration: ReplayConfiguration) -> SeedSet {
        let collected = ReplayLab.jobs(for: configuration).map { job in
            let (panels, nights) = evaluateUser(seed: job.seed, userIndex: job.userIndex, configuration: configuration)
            return UserResult(seedIndex: job.seedIndex, userIndex: job.userIndex, panels: panels, nights: nights)
        }
        return sum(collected, configuration: configuration)
    }

    private static func sum(_ results: [UserResult], configuration: ReplayConfiguration) -> SeedSet {
        var panels: [Panel: ComparatorCounts] = [:]
        var nights = 0
        for result in results.sorted(by: { ($0.seedIndex, $0.userIndex) < ($1.seedIndex, $1.userIndex) }) {
            nights += result.nights
            for (panel, counts) in result.panels {
                panels[panel] = (panels[panel] ?? ComparatorCounts()) + counts
            }
        }
        return SeedSet(configuration: configuration, panels: panels, personYears: Double(nights) / 365.25)
    }

    /// One user: the production engine's null and acute runs per panel (one calibration memo across them, as `ReplayLab`), then
    /// every arm. Returns the panels' counts and the user's nights.
    static func evaluateUser(seed: UInt64, userIndex: Int, configuration: ReplayConfiguration) -> ([Panel: ComparatorCounts], Int) {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var counts: [Panel: ComparatorCounts] = [:]
        for panel in panels(in: configuration) {
            let nullTrace = UserReplay.run(
                user: user, scenario: panel.nullScenario, effects: EffectSchedule.effects(for: panel.nullScenario, user: user),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
            let acuteTrace = UserReplay.run(
                user: user, scenario: panel.acuteScenario, effects: EffectSchedule.effects(for: panel.acuteScenario, user: user),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo
            )
            counts[panel] = ComparatorCounts(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace)
        }
        return (counts, user.nights.count)
    }
}

/// The matching rule (preregistration section 6, fixed before any run).
public enum ComparatorSelection {

    /// Detection within this many percentage points is a tie (phase 7 plan 6.2 item 5).
    public static let detectionTie = 0.005
    /// Red-event rates within this many per person-year are a tie.
    public static let rateTie = 0.05

    /// A matched cell, or the lowest-rate cell when none is within the budget.
    public struct Match: Sendable, Equatable {
        public let arm: ComparatorArm
        public let withinBudget: Bool
    }

    /// The matched cell of a family: the highest detection among cells with a red-event rate ≤ `budget`. Ties: detection within
    /// 0.5 points → the lower rate; rates within 0.05 → the cell nearer the published one. None within the budget → the family's
    /// lowest-rate cell, marked.
    public static func matched(_ family: ComparatorArm.Family, counts: ComparatorCounts, budget: Double) -> Match? {
        best(among: family.cells, counts: counts, budget: budget)
    }

    /// The matched cell of an arm: the better of its families' matched cells, by the same rule.
    public static func matched(_ families: [ComparatorArm.Family], counts: ComparatorCounts, budget: Double) -> Match? {
        let matches = families.compactMap { matched($0, counts: counts, budget: budget) }
        let within = matches.filter(\.withinBudget)
        if !within.isEmpty {
            return best(among: within.map(\.arm), counts: counts, budget: budget)
        }
        return best(among: matches.map(\.arm), counts: counts, budget: budget)
    }

    static func best(among arms: [ComparatorArm], counts: ComparatorCounts, budget: Double) -> Match? {
        let rated = arms.compactMap { arm -> (arm: ComparatorArm, rate: Double, detection: Double)? in
            guard let rate = counts[arm].redEventRate else { return nil }
            return (arm, rate, counts[arm].detection ?? 0)
        }
        let within = rated.filter { $0.rate <= budget }
        guard !within.isEmpty else {
            let lowest = rated.min { $0.rate != $1.rate ? $0.rate < $1.rate : $0.arm.nearness < $1.arm.nearness }
            return lowest.map { Match(arm: $0.arm, withinBudget: false) }
        }
        guard let top = within.map(\.detection).max() else { return nil }
        let tiedOnDetection = within.filter { $0.detection > top - detectionTie }
        guard let lowestRate = tiedOnDetection.map(\.rate).min() else { return nil }
        let tiedOnRate = tiedOnDetection.filter { $0.rate < lowestRate + rateTie }
        return tiedOnRate.min { $0.arm.nearness < $1.arm.nearness }.map { Match(arm: $0.arm, withinBudget: true) }
    }

    /// The family's detection linearly interpolated at `budget` between the cells whose red-event rates are nearest below and above it;
    /// nil when the budget is not bracketed.
    public static func interpolatedDetection(_ family: ComparatorArm.Family, counts: ComparatorCounts, budget: Double) -> Double? {
        let points = family.cells.compactMap { arm -> (rate: Double, detection: Double)? in
            guard let rate = counts[arm].redEventRate, let detection = counts[arm].detection else { return nil }
            return (rate, detection)
        }
        let below = points.filter { $0.rate <= budget }.max { $0.rate < $1.rate }
        let above = points.filter { $0.rate >= budget }.min { $0.rate < $1.rate }
        guard let below, let above else { return nil }
        guard above.rate > below.rate else { return (below.detection + above.detection) / 2 }
        let weight = (budget - below.rate) / (above.rate - below.rate)
        return below.detection + weight * (above.detection - below.detection)
    }
}
