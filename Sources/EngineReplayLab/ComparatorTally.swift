import Foundation
import ModelEngine

/// One arm's counts on one user's paired runs (null and acute), summable across users (AC-1, preregistration
/// `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`, section 5).
///
/// The null run gives the alert rates over the exposure (rows on which Longroad's confirmation layer is active, the denominator of
/// the lab's red-event rate), the always-healthy rows and the look-alike shares; the acute run gives infection and vaccine detection,
/// time to first red, alert precision and red-cluster lengths. Red events merge reds within 7 rows, as `NullTally.redEvents`.
public struct ComparatorTally: Sendable, Equatable {
    public var users = 0
    /// Null rows with the confirmation layer active.
    public var exposureDays = 0
    public var redNights = 0
    public var redEvents = 0
    /// Users with at least one red event in the null run (0 or 1 per user).
    public var usersWithRedEvent = 0
    /// Each user's red events per active person-year (users with exposure).
    public var perUserRedEventRates: [Double] = []
    /// Runs of red nights on calendar-consecutive nights in the null run, and their nights.
    public var nullRedClusters = 0
    public var nullRedClusterNights = 0
    /// Infection clusters (window: first night to last + 2) and vaccine clusters (6 nights), as `EffectEvaluator`; background = the
    /// paired null run red in the same window.
    public var infections = DetectionTally()
    public var vaccines = DetectionTally()
    /// The acute run's red events, and those whose first night is in an infection window (table AL's precision).
    public var acuteRedEvents = 0
    public var acuteRedEventsInInfection = 0
    /// Red clusters of the acute run that start in an infection window, and their nights.
    public var infectionRedClusters = 0
    public var infectionRedClusterNights = 0
    /// Look-alike causes of the null run's red nights (`RedAttribution`).
    public var lookAlikes = AttributionCounts()

    public init() {}

    /// `nullReds` and `acuteReds`: the arm's red rows, indices into the runs' `days` (`ComparatorRedRows`).
    public init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace, nullReds: [Int], acuteReds: [Int]) {
        users = 1
        exposureDays = nullTrace.days.filter(\.layers.acuteCUSUM).count
        redNights = nullReds.count
        redEvents = NullTally.mergedCount(rows: nullReds.map { nullTrace.days[$0].row }, windowRows: NullTally.redMergeRows)
        usersWithRedEvent = redEvents > 0 ? 1 : 0
        if let rate = NullTally.rate(redEvents, perDays: exposureDays) {
            perUserRedEventRates = [rate]
        }
        let nullNights = nullReds.map { nullTrace.days[$0].night }
        for cluster in Self.clusters(nights: nullNights) {
            nullRedClusters += 1
            nullRedClusterNights += cluster.count
        }
        lookAlikes = AttributionCounts(nullReds.map { RedAttribution(day: nullTrace.days[$0], user: user) })

        let acuteNights = acuteReds.map { acuteTrace.days[$0].night }
        var infectionWindows: [ClosedRange<Int>] = []
        for effect in acuteTrace.effects {
            guard let kind = EffectEvaluator.kind(of: effect), kind == .infection || kind == .vaccine else { continue }
            let window = EffectEvaluator.window(of: effect)
            let delay = EffectEvaluator.delay(eventNights: acuteNights, window: window)
            let background = EffectEvaluator.delay(eventNights: nullNights, window: window) != nil
            if kind == .infection {
                infectionWindows.append(window)
                infections.record(delay: delay, backgroundHit: background)
            } else {
                vaccines.record(delay: delay, backgroundHit: background)
            }
        }
        let starts = NullTally.mergedStarts(rows: acuteReds.map { acuteTrace.days[$0].row }, windowRows: NullTally.redMergeRows)
        acuteRedEvents = starts.count
        acuteRedEventsInInfection = starts.filter { row in
            let night = acuteTrace.days[row].night
            return infectionWindows.contains { $0.contains(night) }
        }.count
        for cluster in Self.clusters(nights: acuteNights) {
            guard let first = cluster.first, infectionWindows.contains(where: { $0.contains(first) }) else { continue }
            infectionRedClusters += 1
            infectionRedClusterNights += cluster.count
        }
    }

    /// Ascending red nights split into runs of calendar-consecutive nights.
    static func clusters(nights: [Int]) -> [[Int]] {
        var result: [[Int]] = []
        for night in nights {
            if let last = result.last?.last, night == last + 1 {
                result[result.count - 1].append(night)
            } else {
                result.append([night])
            }
        }
        return result
    }

    public static func + (lhs: ComparatorTally, rhs: ComparatorTally) -> ComparatorTally {
        var sum = lhs
        sum.users += rhs.users
        sum.exposureDays += rhs.exposureDays
        sum.redNights += rhs.redNights
        sum.redEvents += rhs.redEvents
        sum.usersWithRedEvent += rhs.usersWithRedEvent
        sum.perUserRedEventRates += rhs.perUserRedEventRates
        sum.nullRedClusters += rhs.nullRedClusters
        sum.nullRedClusterNights += rhs.nullRedClusterNights
        sum.infections = lhs.infections + rhs.infections
        sum.vaccines = lhs.vaccines + rhs.vaccines
        sum.acuteRedEvents += rhs.acuteRedEvents
        sum.acuteRedEventsInInfection += rhs.acuteRedEventsInInfection
        sum.infectionRedClusters += rhs.infectionRedClusters
        sum.infectionRedClusterNights += rhs.infectionRedClusterNights
        sum.lookAlikes = lhs.lookAlikes + rhs.lookAlikes
        return sum
    }

    /// Red events per active person-year (the matching budget's unit).
    public var redEventRate: Double? { NullTally.rate(redEvents, perDays: exposureDays) }

    /// Red days per 30 person-days of exposure (Alavi et al.'s unit: their 12.3% red days is about 3.7).
    public var redDaysPer30: Double? { exposureDays > 0 ? 30 * Double(redNights) / Double(exposureDays) : nil }

    public var detection: Double? { infections.rate }

    public var precision: Double? { acuteRedEvents > 0 ? Double(acuteRedEventsInInfection) / Double(acuteRedEvents) : nil }

    public var meanNullClusterNights: Double? {
        nullRedClusters > 0 ? Double(nullRedClusterNights) / Double(nullRedClusters) : nil
    }

    public var meanInfectionClusterNights: Double? {
        infectionRedClusters > 0 ? Double(infectionRedClusterNights) / Double(infectionRedClusters) : nil
    }
}

/// One panel's counts (WHOOP-format or Apple Watch data): every arm's tally and the look-alike base, the same causes on every null
/// exposure night with a value.
public struct ComparatorCounts: Sendable, Equatable {
    public var tallies: [ComparatorArm: ComparatorTally] = [:]
    public var exposureNights = AttributionCounts()

    public init() {}

    public init(user: SyntheticUser, nullTrace: UserRunTrace, acuteTrace: UserRunTrace, arms: [ComparatorArm] = ComparatorArm.catalog) {
        let nullReds = ComparatorRedRows.redRows(days: nullTrace.days, arms: arms)
        let acuteReds = ComparatorRedRows.redRows(days: acuteTrace.days, arms: arms)
        for arm in arms {
            tallies[arm] = ComparatorTally(
                user: user, nullTrace: nullTrace, acuteTrace: acuteTrace, nullReds: nullReds[arm] ?? [], acuteReds: acuteReds[arm] ?? []
            )
        }
        exposureNights = AttributionCounts(
            nullTrace.days.filter { $0.layers.acuteCUSUM && $0.rhr != nil }.map { RedAttribution(day: $0, user: user) }
        )
    }

    public subscript(arm: ComparatorArm) -> ComparatorTally {
        tallies[arm] ?? ComparatorTally()
    }

    public static func + (lhs: ComparatorCounts, rhs: ComparatorCounts) -> ComparatorCounts {
        var sum = lhs
        for (arm, tally) in rhs.tallies {
            sum.tallies[arm] = (lhs.tallies[arm] ?? ComparatorTally()) + tally
        }
        sum.exposureNights = lhs.exposureNights + rhs.exposureNights
        return sum
    }
}
