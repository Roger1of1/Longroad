import Foundation
import ModelEngine

/// One cell's counts on one user's paired Apple Watch runs (null and acute), summable across users (preregistration
/// `docs/plans/2026-11-02-apple-acute-gap-preregistration.md`, section 7; the definitions of AC-1 section 5 and table 37.G).
public struct AppleAcuteGapTally: Sendable, Equatable {
    /// The cell's red on the Apple panel (`ComparatorTally` of the engine's red): detection, red events and days, users with a red
    /// event, per-user rates, alert precision, time to first red, vaccine clusters, the look-alikes of the null run's red nights.
    public var arm = ComparatorTally()
    /// The null run's counts (`NullTally`): no-meaning pushes and the long-term layer.
    public var null = NullTally()
    /// (e): the null run's red events whose first red night has drinking on 2 or more of that night and the 3 before
    /// (`RedAttribution.multiNightDrinking`).
    public var drinkingRedEvents = 0
    /// Infection clusters this cell detects and C0 misses on the same runs, and the reverse (the paired count).
    public var gained = 0
    public var lost = 0

    public init() {}

    /// One user's tally from the cell's null and acute traces; `c0Hits` is C0's per-cluster detection on the same user and data
    /// (nil for C0 itself).
    init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace, c0Hits: [Bool]?) {
        arm = ComparatorCounts(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace, arms: [.longroad])[.longroad]
        null = NullTally(trace: nullTrace, user: user)
        let nullReds = nullTrace.days.filter(\.cusumIsRed).map(\.row)
        drinkingRedEvents = NullTally.mergedStarts(rows: nullReds, windowRows: NullTally.redMergeRows).filter { row in
            RedAttribution(day: nullTrace.days[row], user: user).multiNightDrinking
        }.count
        if let c0Hits {
            let hits = Self.hits(acuteTrace)
            for (mine, theirs) in zip(hits, c0Hits) {
                if mine && !theirs { gained += 1 }
                if theirs && !mine { lost += 1 }
            }
        }
    }

    /// Per infection cluster, in the order of the run's effects: a red night in its window.
    static func hits(_ acuteTrace: UserRunTrace) -> [Bool] {
        let reds = acuteTrace.days.filter(\.cusumIsRed).map(\.night)
        return acuteTrace.effects.compactMap { effect -> Bool? in
            guard EffectEvaluator.kind(of: effect) == .infection else { return nil }
            return EffectEvaluator.delay(eventNights: reds, window: EffectEvaluator.window(of: effect)) != nil
        }
    }

    public static func + (lhs: AppleAcuteGapTally, rhs: AppleAcuteGapTally) -> AppleAcuteGapTally {
        var sum = lhs
        sum.arm = lhs.arm + rhs.arm
        sum.null = lhs.null + rhs.null
        sum.drinkingRedEvents += rhs.drinkingRedEvents
        sum.gained += rhs.gained
        sum.lost += rhs.lost
        return sum
    }

    public var detection: Double? { arm.detection }
    /// (a): red events per active person-year (null, merged over 7 rows).
    public var redRate: Double? { arm.redEventRate }
    /// (b): no-meaning pushes per person-year: red events per confirmation-layer year + weeks with a finding per behaviour-layer year
    /// (table AJ's and T33d's definition).
    public var pushes: Double? {
        guard let red = NullTally.rate(null.redEvents, perDays: null.cusumDays),
              let weeks = NullTally.rate(null.findingWeeks, perDays: null.behaviorDays) else { return nil }
        return red + weeks
    }
    /// The long-term layer's findings per active person-year.
    public var longTerm: Double? { NullTally.rate(null.longTermTotal, perDays: null.longTermDays) }
    /// (d): alert precision.
    public var precision: Double? { arm.precision }
    /// (e): drinking-window red events per active person-year.
    public var drinkingRate: Double? { NullTally.rate(drinkingRedEvents, perDays: arm.exposureDays) }

    /// The exact two-sided McNemar p of the paired gains and losses: 2 × P(X ≤ min(b, c)), X ~ Binomial(b + c, ½), at most 1.
    public var mcnemarP: Double? {
        let n = gained + lost
        guard n > 0 else { return nil }
        let k = min(gained, lost)
        var logChoose = 0.0
        var sum = 0.0
        for i in 0...k {
            if i > 0 { logChoose += log(Double(n - i + 1)) - log(Double(i)) }
            sum += exp(logChoose - Double(n) * log(2.0))
        }
        return min(1, 2 * sum)
    }
}

/// The Apple acute-gap grid (section 4.2): every cell's engine runs on the Apple Watch null and acute scenarios, the WHOOP-format
/// null and acute once per cell for check S2, the combination step, the robustness rows, and the decision rule of section 9.
/// Deterministic: a user's record depends only on (seed, index, configuration, cells); the parallel run sums in (seed, user) order.
public enum AppleAcuteGapGrid {

    /// The robustness rows (section 9): R-a′, V1a (Apple wear, which passed the realism gate) with wear not forced around injected
    /// clusters (binding, approved answer 2); R-b, no respiratory-rate noise (`AppleAblation.quietRespiration`, reported).
    public enum Robustness: String, Sendable, CaseIterable, Comparable {
        case realWear
        case quietRespiration

        public static func < (lhs: Robustness, rhs: Robustness) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        public var title: String {
            switch self {
            case .realWear: "R-a′: V1a (Apple wear), wear not forced around injected clusters (binding)"
            case .quietRespiration: "R-b: no respiratory-rate noise (reported)"
            }
        }

        /// The data variant the runs use. R-a′ runs V1a's data variant on a person built as V1a with `forcedWear` false (as V7ar is
        /// V7a with it false): no new data variant and no new random stream.
        var data: ReplayScenario.DataVariant {
            switch self {
            case .realWear: .appleWatchRealismWear
            case .quietRespiration: AppleAblation.quietRespiration.dataVariant
            }
        }

        /// The person the runs read.
        func person(_ user: SyntheticUser) -> SyntheticUser {
            switch self {
            case .realWear:
                RealismModel.apply(user, variant: Self.v1aRealWear, levels: RealismGateRecord.levels)
            case .quietRespiration:
                user
            }
        }

        /// V1a with wear not forced around injected clusters.
        static let v1aRealWear = RealismVariant(id: "V1a′", mechanisms: [.wear], isApple: true, forcedWear: false)
    }

    /// One user's counts for every cell run.
    public struct UserRecord: Sendable, Equatable {
        public let seedIndex: Int
        public let userIndex: Int
        public let cohort: UserTraits.Cohort
        public let device: AppleDeviceClass
        /// Apple Watch data, per cell id.
        public var cells: [String: AppleAcuteGapTally]
        /// C0's WHOOP-format null run (the same-sex WHOOP values of R-P7-I20).
        public var whoopNull: NullTally
        /// The look-alike base: every null exposure night with a value (Apple Watch data).
        public var exposureNights: AttributionCounts
        /// S2: WHOOP-format runs (null and acute) of a cell whose traces differ from C0's, and runs compared.
        public var whoopMismatches: Int
        public var whoopComparisons: Int
        /// The robustness rows, per row and cell id.
        public var robustness: [Robustness: [String: AppleAcuteGapTally]]
    }

    /// One seed set's records.
    public struct SeedSet: Sendable, Equatable {
        public let configuration: ReplayConfiguration
        /// The cells run, in table order (C0 first).
        public var cells: [AppleAcuteGapCell]
        public var users: [UserRecord]
        /// Person-years of null nights, all rows.
        public let personYears: Double
        /// The cells of the robustness rows (C0 and the selected cell), empty when none ran.
        public var robustnessCells: [AppleAcuteGapCell] = []
        /// The combination step's outcome (tuning seeds), nil elsewhere.
        public var combination: CombinationStep?
        /// C0's tallies of a later pass (the combination's or the robustness's reruns of C0) that differ from the first pass's: must
        /// be 0 (determinism).
        public var c0RerunMismatches = 0

        /// The sum over users of one cell's Apple tallies, optionally restricted.
        public func tally(_ cell: AppleAcuteGapCell, where include: (UserRecord) -> Bool = { _ in true }) -> AppleAcuteGapTally {
            users.filter(include).compactMap { $0.cells[cell.id] }.reduce(AppleAcuteGapTally(), +)
        }

        public func robustnessTally(_ row: Robustness, _ cell: AppleAcuteGapCell) -> AppleAcuteGapTally {
            users.compactMap { $0.robustness[row]?[cell.id] }.reduce(AppleAcuteGapTally(), +)
        }

        public var whoopMismatches: Int { users.reduce(0) { $0 + $1.whoopMismatches } }
        public var whoopComparisons: Int { users.reduce(0) { $0 + $1.whoopComparisons } }
    }

    /// The scenarios each cell runs: Apple Watch null and acute (the panel), WHOOP-format null and acute (S2).
    public static let scenarios: [ReplayScenario] = [.null, .acute, .appleNull, .appleAcute]

    /// The fresh seeds of section 7 (checked on 2 November 2026: no preset, test or document used them).
    public static let freshSeeds: [UInt64] = [20_261_102, 20_261_103, 20_261_104]

    /// The configuration of a preset: `full` (tuning seeds), `holdout`, `apple-gap-fresh`, or `smoke` (a small check).
    public static func configuration(preset: String) -> ReplayConfiguration? {
        var configuration: ReplayConfiguration
        switch preset {
        case "full": configuration = .full
        case "holdout": configuration = .holdout
        case "apple-gap-fresh":
            configuration = .full
            configuration.populationSeeds = freshSeeds
        case "smoke": configuration = .smoke
        default: return nil
        }
        configuration.scenarios = scenarios
        configuration.levelFreezeCaps = []
        return configuration
    }

    // MARK: - Running

    private struct Job: Sendable {
        let seedIndex: Int
        let seed: UInt64
        let userIndex: Int
    }

    private static func jobs(_ configuration: ReplayConfiguration) -> [Job] {
        configuration.populationSeeds.enumerated().flatMap { seedIndex, seed in
            (0..<configuration.usersPerSeed).map { Job(seedIndex: seedIndex, seed: seed, userIndex: $0) }
        }
    }

    /// `cells` (C0 first) on every user, in parallel. `progress`: (users done, users in the set).
    public static func evaluate(
        _ configuration: ReplayConfiguration, cells: [AppleAcuteGapCell], progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async -> SeedSet {
        precondition(cells.first == .c0, "C0 runs first: every other cell is compared with it")
        let jobs = jobs(configuration)
        let collected = await withTaskGroup(of: (UserRecord, Int).self, returning: [(UserRecord, Int)].self) { group in
            for job in jobs {
                group.addTask { evaluateUser(job.seed, seedIndex: job.seedIndex, userIndex: job.userIndex, configuration, cells: cells) }
            }
            var results: [(UserRecord, Int)] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        return seedSet(collected, configuration: configuration, cells: cells)
    }

    /// The same, sequentially (tests: S4).
    public static func evaluateSequentially(_ configuration: ReplayConfiguration, cells: [AppleAcuteGapCell]) -> SeedSet {
        precondition(cells.first == .c0, "C0 runs first: every other cell is compared with it")
        let collected = jobs(configuration).map {
            evaluateUser($0.seed, seedIndex: $0.seedIndex, userIndex: $0.userIndex, configuration, cells: cells)
        }
        return seedSet(collected, configuration: configuration, cells: cells)
    }

    private static func seedSet(_ collected: [(UserRecord, Int)], configuration: ReplayConfiguration, cells: [AppleAcuteGapCell]) -> SeedSet {
        let sorted = collected.sorted { ($0.0.seedIndex, $0.0.userIndex) < ($1.0.seedIndex, $1.0.userIndex) }
        let nights = sorted.reduce(0) { $0 + $1.1 }
        return SeedSet(configuration: configuration, cells: cells, users: sorted.map(\.0), personYears: Double(nights) / 365.25)
    }

    /// One user: per cell the engine's Apple null and acute runs and its WHOOP-format null and acute runs (one calibration memo across
    /// them all, as `ReplayLab`), reduced to tallies. Returns the record and the user's nights.
    static func evaluateUser(
        _ seed: UInt64, seedIndex: Int, userIndex: Int, _ configuration: ReplayConfiguration, cells: [AppleAcuteGapCell]
    ) -> (UserRecord, Int) {
        let user = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        func run(_ scenario: ReplayScenario, _ cell: AppleAcuteGapCell, person: SyntheticUser = user) -> UserRunTrace {
            UserReplay.run(
                user: person, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: person),
                calibrationSimulations: configuration.calibrationSimulations, memo: &memo, tuning: cell.tuning
            )
        }
        var record = UserRecord(
            seedIndex: seedIndex, userIndex: userIndex, cohort: user.traits.cohort,
            device: AppleDeviceProfile.sample(user: user).deviceClass, cells: [:], whoopNull: NullTally(),
            exposureNights: AttributionCounts(), whoopMismatches: 0, whoopComparisons: 0, robustness: [:]
        )
        var c0Hits: [Bool]?
        var c0Whoop: (null: UserRunTrace, acute: UserRunTrace)?
        for cell in cells {
            let appleNull = run(.appleNull, cell)
            let appleAcute = run(.appleAcute, cell)
            let tally = AppleAcuteGapTally(user: user, nullTrace: appleNull, acuteTrace: appleAcute, c0Hits: c0Hits)
            record.cells[cell.id] = tally
            let whoopNull = run(.null, cell)
            let whoopAcute = run(.acute, cell)
            if let c0Whoop {
                record.whoopComparisons += 2
                if !sameOutputs(whoopNull, c0Whoop.null) { record.whoopMismatches += 1 }
                if !sameOutputs(whoopAcute, c0Whoop.acute) { record.whoopMismatches += 1 }
            } else {
                c0Hits = AppleAcuteGapTally.hits(appleAcute)
                c0Whoop = (whoopNull, whoopAcute)
                record.whoopNull = NullTally(trace: whoopNull, user: user)
                record.exposureNights = AttributionCounts(
                    appleNull.days.filter { $0.layers.acuteCUSUM && $0.rhr != nil }.map { RedAttribution(day: $0, user: user) }
                )
            }
        }
        return (record, user.nights.count)
    }

    /// Two runs' outputs are bitwise the same: every day's trace (doubles compared by bit pattern) and the final relabels.
    static func sameOutputs(_ lhs: UserRunTrace, _ rhs: UserRunTrace) -> Bool {
        lhs.days.count == rhs.days.count && lhs.finalRelabels == rhs.finalRelabels
            && zip(lhs.days, rhs.days).allSatisfy { $0 == $1 && $0.cusumStatistic.bitPattern == $1.cusumStatistic.bitPattern }
    }

    /// The robustness rows for `cells` (C0 first) on every user: each row's Apple null and acute runs. Merged into `set`.
    public static func addRobustness(
        _ set: inout SeedSet, cells: [AppleAcuteGapCell], progress: (@Sendable (Int, Int) -> Void)? = nil
    ) async {
        precondition(cells.first == .c0, "C0 runs first: the robustness rows compare with it")
        let configuration = set.configuration
        let jobs = jobs(configuration)
        let collected = await withTaskGroup(
            of: (Int, Int, [Robustness: [String: AppleAcuteGapTally]]).self,
            returning: [(Int, Int, [Robustness: [String: AppleAcuteGapTally]])].self
        ) { group in
            for job in jobs {
                group.addTask {
                    (job.seedIndex, job.userIndex, robustnessUser(job.seed, userIndex: job.userIndex, configuration, cells: cells))
                }
            }
            var results: [(Int, Int, [Robustness: [String: AppleAcuteGapTally]])] = []
            for await result in group {
                results.append(result)
                progress?(results.count, jobs.count)
            }
            return results
        }
        let byUser = Dictionary(uniqueKeysWithValues: collected.map { (($0.0 * 1_000_000) + $0.1, $0.2) })
        for index in set.users.indices {
            let key = set.users[index].seedIndex * 1_000_000 + set.users[index].userIndex
            set.users[index].robustness = byUser[key] ?? [:]
        }
        set.robustnessCells = cells
    }

    static func robustnessUser(
        _ seed: UInt64, userIndex: Int, _ configuration: ReplayConfiguration, cells: [AppleAcuteGapCell]
    ) -> [Robustness: [String: AppleAcuteGapTally]] {
        let production = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var result: [Robustness: [String: AppleAcuteGapTally]] = [:]
        for row in Robustness.allCases {
            let person = row.person(production)
            let nullScenario = ReplayScenario(effects: .none, data: row.data)
            let acuteScenario = ReplayScenario(effects: .acute, data: row.data)
            var c0Hits: [Bool]?
            var tallies: [String: AppleAcuteGapTally] = [:]
            for cell in cells {
                func run(_ scenario: ReplayScenario) -> UserRunTrace {
                    UserReplay.run(
                        user: person, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: person),
                        calibrationSimulations: configuration.calibrationSimulations, memo: &memo, tuning: cell.tuning
                    )
                }
                let null = run(nullScenario)
                let acute = run(acuteScenario)
                tallies[cell.id] = AppleAcuteGapTally(user: person, nullTrace: null, acuteTrace: acute, c0Hits: c0Hits)
                if c0Hits == nil { c0Hits = AppleAcuteGapTally.hits(acute) }
            }
            result[row] = tallies
        }
        return result
    }

    /// Merges a later pass's records (the combination cells, with C0 rerun first) into `set`; C0's rerun must equal the first pass's.
    public static func merge(_ later: SeedSet, into set: inout SeedSet) {
        let byKey = Dictionary(uniqueKeysWithValues: later.users.map { ($0.seedIndex * 1_000_000 + $0.userIndex, $0) })
        for index in set.users.indices {
            let key = set.users[index].seedIndex * 1_000_000 + set.users[index].userIndex
            guard let other = byKey[key] else { continue }
            if other.cells[AppleAcuteGapCell.c0.id] != set.users[index].cells[AppleAcuteGapCell.c0.id]
                || other.whoopNull != set.users[index].whoopNull {
                set.c0RerunMismatches += 1
            }
            for (id, tally) in other.cells where id != AppleAcuteGapCell.c0.id {
                set.users[index].cells[id] = tally
            }
            set.users[index].whoopMismatches += other.whoopMismatches
            set.users[index].whoopComparisons += other.whoopComparisons
        }
        for cell in later.cells where !set.cells.contains(cell) {
            set.cells.append(cell)
        }
    }

    // MARK: - The tuning run (section 12 item 2: the 20 cells, the combination step, the robustness rows)

    /// The tuning seeds' whole run: the grid; the combination step and, if it adds cells, their runs; the selection; the robustness
    /// rows for C0 and the selected cell (none when no cell is selected). `progress`: (stage, users done, users).
    public static func runTuning(
        _ configuration: ReplayConfiguration, progress: (@Sendable (String, Int, Int) -> Void)? = nil
    ) async -> SeedSet {
        var set = await evaluate(configuration, cells: AppleAcuteGapCell.grid) { progress?("grid", $0, $1) }
        let step = AppleAcuteGapSelection.combinationStep(set)
        set.combination = step
        if !step.cells.isEmpty {
            let later = await evaluate(configuration, cells: [.c0] + step.cells) { progress?("combination", $0, $1) }
            merge(later, into: &set)
        }
        if let selected = AppleAcuteGapSelection.decision(set).adopted {
            await addRobustness(&set, cells: [.c0, selected]) { progress?("robustness", $0, $1) }
        }
        return set
    }
}
