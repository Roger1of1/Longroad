import Foundation
import ModelEngine
import VitalsCore

/// The figure's daily age over the synthetic people (lab only, a Linux preview first; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md`, section 43 of the replay documents). It selects and adopts nothing.
///
/// Per user and panel, the production engine's null run (bitwise the lab's `.appleNull` / `.null`) and its acute run (infection and
/// vaccine clusters, paired with the null run on the same nights), then every rule of `DailyAgeRule.all` over the run's mornings.
/// Two TS-6 realism variants that passed the realism gate add a null run each when asked: V1a (Apple Watch wear as a persistent,
/// heterogeneous process) and V7 (every passing WHOOP-path mechanism).
///
/// Deterministic: a user's counts depend only on (seed, index, configuration); the parallel run sorts users by (seed, user).
public enum DailyAgeEvaluation {

    /// The data a panel's runs are made from.
    public enum Panel: String, Sendable, CaseIterable, Comparable {
        /// Apple Watch only (the public build).
        case appleWatch
        /// WHOOP-format nights (the Internal build), the same people.
        case whoop
        /// TS-6 V1a: Apple Watch wear as a persistent, heterogeneous process (null run only).
        case appleWatchRealismWear
        /// TS-6 V7: every WHOOP-path mechanism that passed the realism gate (null run only).
        case whoopRealismAll

        public static func < (lhs: Panel, rhs: Panel) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        public var data: ReplayScenario.DataVariant {
            switch self {
            case .appleWatch: .appleWatch
            case .whoop: .production
            case .appleWatchRealismWear: .appleWatchRealismWear
            case .whoopRealismAll: .realismAll
            }
        }

        public var isRealism: Bool { self == .appleWatchRealismWear || self == .whoopRealismAll }
        public var isApple: Bool { data.isAppleWatch }

        public var title: String {
            switch self {
            case .appleWatch: "Apple Watch only"
            case .whoop: "WHOOP-format nights"
            case .appleWatchRealismWear: "Apple Watch only, TS-6 V1a (realistic wear)"
            case .whoopRealismAll: "WHOOP-format nights, TS-6 V7 (every passing mechanism)"
            }
        }
    }

    /// Calendar nights of a person's replay that belong to the cold start (the first four weeks) and where the steady period
    /// begins (from the ninth week, when 56 days of history can exist).
    public static let coldStartNights = 28
    public static let steadyFromNight = 56
    /// Length of the windows in which "every level at least once" is counted, and the levelled days a window needs.
    public static let windowNights = 28
    public static let windowMinimumDays = 14

    /// One seed set's outcomes.
    public struct SeedSet: Sendable, Equatable {
        public let configuration: ReplayConfiguration
        public let panels: [Panel]
        public let users: [UserOutcome]
        public var personYears: Double { Double(users.reduce(0) { $0 + $1.nights }) / 365.25 }
    }

    /// One user's outcome on every panel.
    public struct UserOutcome: Sendable, Equatable {
        public let seedIndex: Int
        public let userIndex: Int
        public let sex: Sex
        public let ageYears: Int
        public let recordStatus: CycleRecordStatus
        public let device: AppleDeviceClass
        public let nights: Int
        public let panels: [Panel: PanelOutcome]
    }

    /// One user's counts on one panel.
    public struct PanelOutcome: Sendable, Equatable {
        /// Per rule, the null run's statistics.
        public var rules: [DailyAgeRule: DailyAgeStats] = [:]
        /// Per rule, the level on the null run's events (steady period) and on the acute run's clusters.
        public var events: [DailyAgeRule: [DailyAgeEvent: DailyAgeLevelCounts]] = [:]
        /// The proposed rule's level against the production slope tier on the same morning (null run, steady period); the key is
        /// `StatusTier.rawValue`, −1 for no tier.
        public var tiers: [Int: DailyAgeLevelCounts] = [:]
        /// The proposed rule's scores on the null run: steady period and cold start.
        public var steadyScores = DailyAgeScoreMoments()
        public var coldStartScores = DailyAgeScoreMoments()
        /// Lag-1 correlation of the proposed score on consecutive mornings (steady period); nil with too few pairs.
        public var lagOneCorrelation: Double?
    }

    /// Runs one seed set in parallel. `progress`: (users done, users in the set).
    public static func evaluate(
        _ configuration: ReplayConfiguration, panels: [Panel], progress: (@Sendable (Int, Int) -> Void)? = nil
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

    /// One seed set, sequentially (tests).
    public static func evaluateSequentially(_ configuration: ReplayConfiguration, panels: [Panel]) -> SeedSet {
        let users = ReplayLab.jobs(for: configuration).map { job in
            evaluateUser(seedIndex: job.seedIndex, seed: job.seed, userIndex: job.userIndex, configuration: configuration, panels: panels)
        }
        return SeedSet(configuration: configuration, panels: panels, users: users)
    }

    /// One user: per panel the null run (and, on the two production panels, the acute run), then the rules.
    static func evaluateUser(
        seedIndex: Int, seed: UInt64, userIndex: Int, configuration: ReplayConfiguration, panels: [Panel]
    ) -> UserOutcome {
        let production = SyntheticUser.generate(
            populationSeed: seed, userIndex: userIndex, dayRange: configuration.dayRange, population: configuration.population
        )
        var memo = CalibrationMemo()
        var outcomes: [Panel: PanelOutcome] = [:]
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
            outcomes[panel] = outcome(user: user, nullTrace: nullTrace, acuteTrace: acuteTrace, rules: panel.isRealism ? [.proposed] : DailyAgeRule.all)
        }
        return UserOutcome(
            seedIndex: seedIndex, userIndex: userIndex, sex: production.traits.sex, ageYears: production.traits.ageYears,
            recordStatus: production.traits.recordStatus, device: AppleDeviceProfile.sample(user: production).deviceClass,
            nights: production.nights.count, panels: outcomes
        )
    }

    // MARK: - From a run to mornings

    /// The run's mornings in night order: one per row with a real night (placeholders and repeated nights skipped), with the
    /// previous calendar night's row for yesterday's steps and the seven-night red window.
    public static func mornings(_ trace: UserRunTrace) -> [(night: Int, inputs: DailyAgeInputs)] {
        var byNight: [Int: DayTrace] = [:]
        for day in trace.days where byNight[day.night] == nil {
            byNight[day.night] = day
        }
        let nights = byNight.keys.sorted()
        var redNights: [Int] = []
        var result: [(night: Int, inputs: DailyAgeInputs)] = []
        for night in nights {
            guard let day = byNight[night] else { continue }
            if day.cusumIsRed { redNights.append(night) }
            let recentRed = redNights.contains { $0 >= night - 6 && $0 <= night }
            let inputs = DailyAgeInputs(
                hrvZ: day.lnRMSSDZ, rhrZ: day.rhrZ, respiratoryZ: day.respiratoryZ, sleepDurationZ: day.totalSleepInnovation,
                sleepOnsetZ: day.sleepOnsetInnovation, stepsZ: byNight[night - 1]?.stepsInnovation, labels: day.labels,
                acuteIsYellow: day.isYellow, recentRed: recentRed
            )
            result.append((night, inputs))
        }
        return result
    }

    // MARK: - One user's counts

    static func outcome(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace?, rules: [DailyAgeRule]) -> PanelOutcome {
        var outcome = PanelOutcome()
        let mornings = mornings(nullTrace)
        let acuteMornings = acuteTrace.map(Self.mornings)
        for rule in rules {
            let ruleDays = rule.run(mornings)
            outcome.rules[rule] = DailyAgeStats(days: ruleDays, steadyFrom: steadyFromNight)
            let ruleByNight = Dictionary(ruleDays.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
            var ruleEvents = events(user: user, trace: nullTrace, days: ruleByNight)
            if let acuteTrace, let acuteMornings {
                let acuteDays = rule.run(acuteMornings)
                let acuteByNight = Dictionary(acuteDays.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
                for (event, counts) in clusterEvents(acuteTrace: acuteTrace, acuteDays: acuteByNight, nullDays: ruleByNight) {
                    ruleEvents[event, default: DailyAgeLevelCounts()] += counts
                }
            }
            outcome.events[rule] = ruleEvents
        }
        let days = DailyAgeRule.proposed.run(mornings)
        let byNight = Dictionary(days.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
        // Scores and their lag-1 correlation.
        var pairs: [(Double, Double)] = []
        for day in days {
            guard let value = day.score.value else { continue }
            if day.night < coldStartNights { outcome.coldStartScores.add(value) }
            if day.night >= steadyFromNight {
                outcome.steadyScores.add(value)
                if let next = byNight[day.night + 1]?.score.value { pairs.append((value, next)) }
            }
        }
        outcome.lagOneCorrelation = correlation(pairs)
        // Slope tier beside the level.
        let traceByNight = Dictionary(nullTrace.days.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
        for day in days where day.night >= steadyFromNight {
            let tier = traceByNight[day.night]?.productionTier?.rawValue ?? -1
            outcome.tiers[tier, default: DailyAgeLevelCounts()].add(day.level)
        }
        return outcome
    }

    static func correlation(_ pairs: [(Double, Double)]) -> Double? {
        guard pairs.count >= 30 else { return nil }
        let n = Double(pairs.count)
        let meanX = pairs.reduce(0) { $0 + $1.0 } / n
        let meanY = pairs.reduce(0) { $0 + $1.1 } / n
        var sxy = 0.0
        var sxx = 0.0
        var syy = 0.0
        for (x, y) in pairs {
            sxy += (x - meanX) * (y - meanY)
            sxx += (x - meanX) * (x - meanX)
            syy += (y - meanY) * (y - meanY)
        }
        let r = sxy / (sxx * syy).squareRoot()
        return r.isFinite ? r : nil
    }

    /// The null run's events, read from the life plan and the rows (steady period only).
    static func events(user: SyntheticUser, trace: UserRunTrace, days: [Int: DailyAgeDay]) -> [DailyAgeEvent: DailyAgeLevelCounts] {
        var result: [DailyAgeEvent: DailyAgeLevelCounts] = [:]
        // The night's total sleep (minutes) and bedtime (hours from noon) by night, from the rows the engine read.
        var sleepByNight: [Int: (minutes: Double, onset: Double?)] = [:]
        var labelsByNight: [Int: Set<ContextLabel>] = [:]
        for day in trace.days where labelsByNight[day.night] == nil {
            labelsByNight[day.night] = day.labels
        }
        for day in trace.days where sleepByNight[day.night] == nil {
            let row = trace.rows[day.row]
            guard let seconds = row.totalSleepTime else { continue }
            var onset: Double?
            if let start = row.sleepOnset {
                let local = (start.timeIntervalSince1970 + row.timezoneOffset).truncatingRemainder(dividingBy: 86_400)
                let positive = local < 0 ? local + 86_400 : local
                onset = (positive / 3_600 - 12 + 24).truncatingRemainder(dividingBy: 24)
            }
            sleepByNight[day.night] = (seconds / 60, onset)
        }
        var streak = 0
        for night in days.keys.sorted() {
            guard let day = days[night], night >= steadyFromNight else { continue }
            let plan = user.nights.indices.contains(night) ? user.nights[night] : nil
            func add(_ event: DailyAgeEvent) { result[event, default: DailyAgeLevelCounts()].add(day.level) }
            add(.all)
            if day.basis != .override { add(.noOverride) }
            if let plan {
                if plan.drinks >= 1 && plan.drinks <= 2 { add(.drinksOneOrTwo) }
                if plan.drinks >= 3 { add(.drinksThreeOrMore) }
                if plan.randomLateMinutes >= 60 { add(.lateNight) }
                if plan.isOnTrip { add(.trip) }
            }
            if day.score.override == nil, labelsByNight[night]?.contains(.training) == true {
                add(.trainingNight)
            }
            // Short night and good-sleep streaks against the person's own previous 28 nights.
            let previous = (night - 28..<night).compactMap { sleepByNight[$0] }
            if let tonight = sleepByNight[night], previous.count >= 14 {
                let minutes = previous.map(\.minutes).sorted()
                let medianMinutes = minutes[minutes.count / 2]
                let onsets = previous.compactMap(\.onset).sorted()
                let medianOnset = onsets.isEmpty ? nil : onsets[onsets.count / 2]
                if tonight.minutes <= medianMinutes - 90 { add(.shortNight) }
                let onTime = tonight.onset.flatMap { onset in medianOnset.map { onset <= $0 + 0.5 } } ?? false
                let good = tonight.minutes >= medianMinutes && onTime && (plan?.drinks ?? 0) == 0
                streak = good ? streak + 1 : 0
                if streak >= 3 { add(.goodSleepStreak) }
            } else {
                streak = 0
            }
            if let weight = plan?.lutealWeight {
                switch user.traits.recordStatus {
                case .femaleUntracked:
                    if weight >= 0.5 { add(.lutealUntracked) } else if weight < 0.1 { add(.follicularUntracked) }
                case .femaleTracked:
                    if weight >= 0.5 { add(.lutealTracked) } else if weight < 0.1 { add(.follicularTracked) }
                case .male, .femaleHormonal:
                    break
                }
            }
        }
        return result
    }

    /// The acute run's clusters: the level on the cluster's nights in the acute run, on the same nights of the null run, on the
    /// first night, and on the two nights after the last.
    static func clusterEvents(
        acuteTrace: UserRunTrace, acuteDays: [Int: DailyAgeDay], nullDays: [Int: DailyAgeDay]
    ) -> [DailyAgeEvent: DailyAgeLevelCounts] {
        var result: [DailyAgeEvent: DailyAgeLevelCounts] = [:]
        for effect in acuteTrace.effects {
            guard case .acute(let cluster) = effect else { continue }
            let infection = cluster.kind == .infection
            for night in cluster.startNight...cluster.lastNight {
                if let day = acuteDays[night] {
                    result[infection ? .infectionNights : .vaccineNights, default: DailyAgeLevelCounts()].add(day.level)
                }
                if let day = nullDays[night] {
                    result[infection ? .infectionNightsNull : .vaccineNightsNull, default: DailyAgeLevelCounts()].add(day.level)
                }
            }
            if infection, let day = acuteDays[cluster.startNight] {
                result[.infectionFirstNight, default: DailyAgeLevelCounts()].add(day.level)
            }
            if infection {
                for night in (cluster.lastNight + 1)...(cluster.lastNight + 2) {
                    if let day = acuteDays[night] { result[.afterInfection, default: DailyAgeLevelCounts()].add(day.level) }
                }
            }
        }
        return result
    }
}

/// The events whose mornings the preview reads.
public enum DailyAgeEvent: String, Sendable, CaseIterable, Comparable {
    case all
    case noOverride
    case drinksOneOrTwo
    case drinksThreeOrMore
    case lateNight
    case shortNight
    case goodSleepStreak
    case trainingNight
    case trip
    case lutealUntracked
    case follicularUntracked
    case lutealTracked
    case follicularTracked
    case infectionNights
    case infectionNightsNull
    case infectionFirstNight
    case afterInfection
    case vaccineNights
    case vaccineNightsNull

    public static func < (lhs: DailyAgeEvent, rhs: DailyAgeEvent) -> Bool {
        (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
    }
}

/// Counts of levelled days.
public struct DailyAgeLevelCounts: Sendable, Equatable {
    public var child = 0
    public var middle = 0
    public var old = 0

    public init(child: Int = 0, middle: Int = 0, old: Int = 0) {
        self.child = child
        self.middle = middle
        self.old = old
    }

    public var total: Int { child + middle + old }

    public subscript(level: DailyAgeLevel) -> Int {
        switch level {
        case .child: child
        case .middle: middle
        case .old: old
        }
    }

    public mutating func add(_ level: DailyAgeLevel) {
        switch level {
        case .child: child += 1
        case .middle: middle += 1
        case .old: old += 1
        }
    }

    public func share(_ level: DailyAgeLevel) -> Double? {
        total > 0 ? Double(self[level]) / Double(total) : nil
    }

    public static func + (lhs: DailyAgeLevelCounts, rhs: DailyAgeLevelCounts) -> DailyAgeLevelCounts {
        DailyAgeLevelCounts(child: lhs.child + rhs.child, middle: lhs.middle + rhs.middle, old: lhs.old + rhs.old)
    }

    public static func += (lhs: inout DailyAgeLevelCounts, rhs: DailyAgeLevelCounts) { lhs = lhs + rhs }
}

/// Count, mean, SD and a histogram (bins of 0.05 on [−3, 3]) of scores, for quantiles.
public struct DailyAgeScoreMoments: Sendable, Equatable {
    public static let binWidth = 0.05
    public static let range = -3.0...3.0
    public var count = 0
    public var sum = 0.0
    public var sumOfSquares = 0.0
    public var bins = [Int](repeating: 0, count: 120)

    public mutating func add(_ value: Double) {
        count += 1
        sum += value
        sumOfSquares += value * value
        let clamped = min(max(value, Self.range.lowerBound), Self.range.upperBound - 1e-9)
        bins[Int(((clamped - Self.range.lowerBound) / Self.binWidth).rounded(.down))] += 1
    }

    public var mean: Double? { count > 0 ? sum / Double(count) : nil }
    public var standardDeviation: Double? {
        guard count > 1, let mean else { return nil }
        return max(0, (sumOfSquares - Double(count) * mean * mean) / Double(count - 1)).squareRoot()
    }

    /// The share of scores at or above `value`, read from the bins (bin edges at multiples of 0.05).
    public func shareAtOrAbove(_ value: Double) -> Double? {
        guard count > 0 else { return nil }
        let first = Int(((value - Self.range.lowerBound) / Self.binWidth).rounded())
        return Double(bins[max(0, min(bins.count, first))...].reduce(0, +)) / Double(count)
    }

    /// The share of scores at or below `value` (bins whose upper edge is at most `value`).
    public func shareAtOrBelow(_ value: Double) -> Double? {
        guard count > 0 else { return nil }
        let end = Int(((value - Self.range.lowerBound) / Self.binWidth).rounded())
        return Double(bins[..<max(0, min(bins.count, end))].reduce(0, +)) / Double(count)
    }

    /// The `p` quantile, interpolated within its bin.
    public func quantile(_ p: Double) -> Double? {
        guard count > 0 else { return nil }
        let target = p * Double(count)
        var cumulative = 0.0
        for (index, n) in bins.enumerated() {
            let next = cumulative + Double(n)
            if next >= target, n > 0 {
                let fraction = (target - cumulative) / Double(n)
                return Self.range.lowerBound + (Double(index) + fraction) * Self.binWidth
            }
            cumulative = next
        }
        return Self.range.upperBound
    }

    public static func + (lhs: DailyAgeScoreMoments, rhs: DailyAgeScoreMoments) -> DailyAgeScoreMoments {
        var result = lhs
        result.count += rhs.count
        result.sum += rhs.sum
        result.sumOfSquares += rhs.sumOfSquares
        for index in result.bins.indices { result.bins[index] += rhs.bins[index] }
        return result
    }
}

/// One rule's statistics for one person (or summed over people).
public struct DailyAgeStats: Sendable, Equatable {
    public var people = 0
    /// Levelled days from the steady period's first night, and in the cold start.
    public var steady = DailyAgeLevelCounts()
    public var coldStart = DailyAgeLevelCounts()
    /// How the steady period's levels were decided.
    public var basis: [DailyAgeBasis: Int] = [:]
    /// Consecutive calendar mornings both levelled (steady period), those whose levels differ, and those that jump child ↔ old.
    public var pairs = 0
    public var changes = 0
    public var jumps = 0
    /// Lengths of the runs of one level over consecutive levelled mornings (steady period; a gap ends a run).
    public var runs: [Int] = []
    /// 28-night windows of the steady period with at least 14 levelled days, and those holding every level / a child's day / an
    /// old person's day at least once.
    public var windows = 0
    public var windowsAllLevels = 0
    public var windowsWithChild = 0
    public var windowsWithOld = 0
    /// The night of the first child's and the first old person's day, per person (nil entries dropped).
    public var firstChild: [Int] = []
    public var firstOld: [Int] = []
    /// The steady period's reasons per level.
    public var reasons: [DailyAgeLevel: [DailyAgeReason: Int]] = [:]
    /// Calendar nights of the steady period and those without a level (no data).
    public var steadyNights = 0
    public var unlevelledNights = 0

    public init() {}

    public init(days: [DailyAgeDay], steadyFrom: Int) {
        people = 1
        let byNight = Dictionary(days.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
        for day in days {
            if day.night < DailyAgeEvaluation.coldStartNights { coldStart.add(day.level) }
            guard day.night >= steadyFrom else { continue }
            steady.add(day.level)
            basis[day.basis, default: 0] += 1
            reasons[day.level, default: [:]][day.reason, default: 0] += 1
            if let next = byNight[day.night + 1] {
                pairs += 1
                if next.level != day.level { changes += 1 }
                if (next.level == .child && day.level == .old) || (next.level == .old && day.level == .child) { jumps += 1 }
            }
        }
        firstChild = days.first(where: { $0.level == .child && $0.basis != .override }).map { [$0.night] } ?? []
        firstOld = days.first(where: { $0.level == .old && $0.basis != .override }).map { [$0.night] } ?? []
        // Runs.
        var run = 0
        var last: DailyAgeDay?
        for day in days where day.night >= steadyFrom {
            if let last, last.night == day.night - 1, last.level == day.level {
                run += 1
            } else {
                if run > 0 { runs.append(run) }
                run = 1
            }
            last = day
        }
        if run > 0 { runs.append(run) }
        // Windows and unlevelled nights.
        if let lastNight = days.last?.night, lastNight >= steadyFrom {
            steadyNights = lastNight - steadyFrom + 1
            unlevelledNights = steadyNights - steady.total
            var start = steadyFrom
            while start + DailyAgeEvaluation.windowNights - 1 <= lastNight {
                var counts = DailyAgeLevelCounts()
                for night in start..<(start + DailyAgeEvaluation.windowNights) {
                    if let day = byNight[night] { counts.add(day.level) }
                }
                if counts.total >= DailyAgeEvaluation.windowMinimumDays {
                    windows += 1
                    if counts.child > 0 { windowsWithChild += 1 }
                    if counts.old > 0 { windowsWithOld += 1 }
                    if counts.child > 0 && counts.old > 0 && counts.middle > 0 { windowsAllLevels += 1 }
                }
                start += DailyAgeEvaluation.windowNights
            }
        }
    }

    public static func + (lhs: DailyAgeStats, rhs: DailyAgeStats) -> DailyAgeStats {
        var result = lhs
        result.people += rhs.people
        result.steady += rhs.steady
        result.coldStart += rhs.coldStart
        for (key, value) in rhs.basis { result.basis[key, default: 0] += value }
        result.pairs += rhs.pairs
        result.changes += rhs.changes
        result.jumps += rhs.jumps
        result.runs += rhs.runs
        result.windows += rhs.windows
        result.windowsAllLevels += rhs.windowsAllLevels
        result.windowsWithChild += rhs.windowsWithChild
        result.windowsWithOld += rhs.windowsWithOld
        result.firstChild += rhs.firstChild
        result.firstOld += rhs.firstOld
        for (level, reasons) in rhs.reasons {
            for (reason, count) in reasons { result.reasons[level, default: [:]][reason, default: 0] += count }
        }
        result.steadyNights += rhs.steadyNights
        result.unlevelledNights += rhs.unlevelledNights
        return result
    }

    public var changeRate: Double? { pairs > 0 ? Double(changes) / Double(pairs) : nil }
}
