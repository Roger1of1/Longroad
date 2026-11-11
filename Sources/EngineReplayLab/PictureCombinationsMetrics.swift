import Foundation
import Insights
import ModelEngine
import VitalsCore

// The measuring instruments of the picture-combinations preregistration (`docs/plans/2026-11-10-picture-combinations-
// preregistration.md`, a DRAFT; lab only): the downhill's statistics (part A), the age-against-slope table and its mutual
// information (part B and the common yardstick's independence), the strain-day split (part C), the four-week coverage and the
// sense table (the common yardstick), and the registered objectives and tie rules as pure functions of those statistics.

// MARK: - Part A: the downhill's statistics

/// One downhill candidate's statistics for one person (or summed over people), steady period only.
public struct DownhillStats: Sendable, Equatable {
    public var people = 0
    /// Steady-period mornings with a production tier, the Go mornings among them, and the downhill mornings.
    public var mornings = 0
    public var go = 0
    public var downhill = 0
    /// Lengths of the runs of consecutive calendar downhill mornings.
    public var runs: [Int] = []
    /// Downhill mornings that are not a production Go morning, or on an acute yellow night, or within seven nights of a red night
    /// (today included). Must be 0: a downhill only subdivides Go mornings (structural check S1).
    public var violations = 0
    /// The slope on the morning before a run's first morning and after its last morning (`PictureSlope.rawValue`, −1 for no
    /// tier or no morning).
    public var before: [Int: Int] = [:]
    public var after: [Int: Int] = [:]
    /// The daily age (the reference rule, R0 + C0) on the downhill mornings.
    public var levels = DailyAgeLevelCounts()
    /// Per person: the downhill share of their mornings (one entry per person with any morning).
    public var shares: [Double] = []

    public init() {}

    /// `flags` aligned with `mornings` (night order); `levels` by night; mornings before `steadyFrom` are not counted.
    public init(mornings: [SlopeMorning], flags: [Bool], levels: [Int: DailyAgeLevel], steadyFrom: Int) {
        people = 1
        let byNight = Dictionary(zip(mornings.map(\.night), zip(mornings, flags)).map { ($0, $1) }, uniquingKeysWith: { a, _ in a })
        var redNights: [Int] = []
        var run = 0
        var lastDownhill: Int?
        func slope(_ night: Int) -> Int {
            guard let (morning, flag) = byNight[night] else { return -1 }
            return PictureSlope(tier: morning.tier, downhill: flag)?.rawValue ?? -1
        }
        for (morning, flag) in zip(mornings, flags) {
            if morning.isRed { redNights.append(morning.night) }
            guard morning.night >= steadyFrom else { continue }
            if morning.tier != nil { self.mornings += 1 }
            if morning.tier == .go { go += 1 }
            guard flag else { continue }
            downhill += 1
            let recentRed = redNights.contains {
                $0 > morning.night - DownhillCandidate.redWindowNights && $0 <= morning.night
            }
            if morning.tier != .go || morning.isYellow || recentRed { violations += 1 }
            if let level = levels[morning.night] { self.levels.add(level) }
            if lastDownhill == morning.night - 1 {
                run += 1
            } else {
                if run > 0 { runs.append(run) }
                run = 1
                before[slope(morning.night - 1), default: 0] += 1
            }
            if !(byNight[morning.night + 1]?.1 ?? false) {
                after[slope(morning.night + 1), default: 0] += 1
            }
            lastDownhill = morning.night
        }
        if run > 0 { runs.append(run) }
        if self.mornings > 0 { shares = [Double(downhill) / Double(self.mornings)] }
    }

    public var share: Double? { mornings > 0 ? Double(downhill) / Double(mornings) : nil }
    public var medianRun: Double? { PictureCombinationsMath.median(runs.map(Double.init)) }

    public static func + (lhs: DownhillStats, rhs: DownhillStats) -> DownhillStats {
        var result = lhs
        result.people += rhs.people
        result.mornings += rhs.mornings
        result.go += rhs.go
        result.downhill += rhs.downhill
        result.runs += rhs.runs
        result.violations += rhs.violations
        for (key, value) in rhs.before { result.before[key, default: 0] += value }
        for (key, value) in rhs.after { result.after[key, default: 0] += value }
        result.levels += rhs.levels
        result.shares += rhs.shares
        return result
    }
}

// MARK: - Part B and the yardstick: age against slope

/// Levels by slope on the same morning: the conditional splits and the mutual information between the two.
public struct AgeSlopeTable: Sendable, Equatable {
    public var counts: [PictureSlope: DailyAgeLevelCounts] = [:]

    public init() {}

    public mutating func add(level: DailyAgeLevel, slope: PictureSlope) {
        counts[slope, default: DailyAgeLevelCounts()].add(level)
    }

    public var total: Int { counts.values.reduce(0) { $0 + $1.total } }

    /// P(level | slope); nil without a morning on that slope.
    public func share(_ level: DailyAgeLevel, given slope: PictureSlope) -> Double? {
        counts[slope]?.share(level)
    }

    /// P(level) over every morning in the table.
    public func share(_ level: DailyAgeLevel) -> Double? {
        let all = counts.values.reduce(DailyAgeLevelCounts(), +)
        return all.share(level)
    }

    /// I(age; slope) in bits, from the pooled counts (the plug-in estimate). 0 when the two are independent in the table; nil
    /// for an empty table.
    public var mutualInformation: Double? {
        let n = Double(total)
        guard n > 0 else { return nil }
        let levelTotals = counts.values.reduce(DailyAgeLevelCounts(), +)
        var information = 0.0
        for slope in PictureSlope.allCases {
            guard let row = counts[slope], row.total > 0 else { continue }
            let pSlope = Double(row.total) / n
            for level in DailyAgeLevel.allCases where row[level] > 0 {
                let pJoint = Double(row[level]) / n
                let pLevel = Double(levelTotals[level]) / n
                information += pJoint * log2(pJoint / (pSlope * pLevel))
            }
        }
        return max(0, information)
    }

    public static func + (lhs: AgeSlopeTable, rhs: AgeSlopeTable) -> AgeSlopeTable {
        var result = lhs
        for (slope, row) in rhs.counts { result.counts[slope, default: DailyAgeLevelCounts()] += row }
        return result
    }
}

// MARK: - Part C: the strain day's split

/// The daily age on strain mornings and around them, for one rule.
public struct StrainSplit: Sendable, Equatable {
    /// Acute yellow nights; red nights; the six nights after a red night that are neither yellow nor red; every other morning.
    public var yellow = DailyAgeLevelCounts()
    public var red = DailyAgeLevelCounts()
    public var afterRed = DailyAgeLevelCounts()
    public var other = DailyAgeLevelCounts()

    public init() {}

    /// `mornings` in night order; `levels` by night (mornings without a level are skipped); from `steadyFrom` on.
    public init(mornings: [SlopeMorning], levels: [Int: DailyAgeLevel], steadyFrom: Int) {
        var redNights: [Int] = []
        for morning in mornings {
            if morning.isRed { redNights.append(morning.night) }
            guard morning.night >= steadyFrom, let level = levels[morning.night] else { continue }
            if morning.isRed {
                red.add(level)
            } else if morning.isYellow {
                yellow.add(level)
            } else if redNights.contains(where: { $0 >= morning.night - 6 && $0 < morning.night }) {
                afterRed.add(level)
            } else {
                other.add(level)
            }
        }
    }

    /// Every strain morning of the rule (yellow, red, and the six nights after a red).
    public var strain: DailyAgeLevelCounts { yellow + red + afterRed }

    public static func + (lhs: StrainSplit, rhs: StrainSplit) -> StrainSplit {
        var result = lhs
        result.yellow += rhs.yellow
        result.red += rhs.red
        result.afterRed += rhs.afterRed
        result.other += rhs.other
        return result
    }
}

// MARK: - The common yardstick: coverage and sense

/// One cell of the picture: the figure's age and the slope.
public struct PictureCell: Sendable, Hashable, Comparable {
    public let level: DailyAgeLevel
    public let slope: PictureSlope

    public init(_ level: DailyAgeLevel, _ slope: PictureSlope) {
        self.level = level
        self.slope = slope
    }

    public static let all: [PictureCell] = PictureSlope.allCases.flatMap { slope in
        DailyAgeLevel.allCases.map { PictureCell($0, slope) }
    }

    public static func < (lhs: PictureCell, rhs: PictureCell) -> Bool {
        (lhs.slope, lhs.level.rank) < (rhs.slope, rhs.level.rank)
    }
}

extension DailyAgeLevel {
    /// Child 0, middle 1, old 2 (table order).
    var rank: Int { DailyAgeLevel.allCases.firstIndex(of: self) ?? 0 }
}

/// Distinct pictures (age × slope) per person in four-week windows, and the share of mornings in each cell.
public struct CoverageStats: Sendable, Equatable {
    /// The window length (nights) and the mornings with both an age and a slope a window needs to count.
    public static let windowNights = 28
    public static let windowMinimumMornings = 14

    /// Distinct cells in each counted window.
    public var distinct: [Int] = []
    /// Mornings per cell (steady period).
    public var cells: [PictureCell: Int] = [:]

    public init() {}

    /// `pictures` by night (a morning without an age or a slope is absent); windows start at `steadyFrom` and step by 28 nights up
    /// to `lastNight`.
    public init(pictures: [Int: PictureCell], steadyFrom: Int, lastNight: Int) {
        for (night, cell) in pictures where night >= steadyFrom { cells[cell, default: 0] += 1 }
        var start = steadyFrom
        while start + Self.windowNights - 1 <= lastNight {
            var seen: Set<PictureCell> = []
            var count = 0
            for night in start..<(start + Self.windowNights) {
                if let cell = pictures[night] {
                    seen.insert(cell)
                    count += 1
                }
            }
            if count >= Self.windowMinimumMornings { distinct.append(seen.count) }
            start += Self.windowNights
        }
    }

    public var mornings: Int { cells.values.reduce(0, +) }

    public func share(_ cell: PictureCell) -> Double? {
        mornings > 0 ? Double(cells[cell] ?? 0) / Double(mornings) : nil
    }

    /// Mornings in cells the sense table says must never appear (a defect in the rules when not 0).
    public var neverMornings: Int {
        PictureSense.never.reduce(0) { $0 + (cells[$1] ?? 0) }
    }

    public static func + (lhs: CoverageStats, rhs: CoverageStats) -> CoverageStats {
        var result = lhs
        result.distinct += rhs.distinct
        for (cell, count) in rhs.cells { result.cells[cell, default: 0] += count }
        return result
    }
}

/// The sense table (plan section 1, preregistration section D.3): one line of honest story for every cell that can appear, and
/// the cells that must never appear.
public enum PictureSense {
    /// Cells with no honest story. A child's day on the steep slope: steep is an acute yellow or red night, which neither C0 nor C1
    /// lets be a child's day.
    public static let never: Set<PictureCell> = [PictureCell(.child, .steep)]

    /// The story of a cell; for a never cell, why it must not appear.
    public static func story(_ cell: PictureCell) -> String {
        switch (cell.slope, cell.level) {
        case (.downhill, .child): "A clearly strong week and a good night: the easiest day."
        case (.downhill, .middle): "A clearly strong week; last night was ordinary."
        case (.downhill, .old): "A clearly strong week, but a short or hard night: tired legs on a kind road."
        case (.flat, .child): "A good week and a better night than usual."
        case (.flat, .middle): "A good week, an ordinary night."
        case (.flat, .old): "A good week, but a short or hard night."
        case (.gentle, .child): "An ordinary week and a better night than usual."
        case (.gentle, .middle): "An ordinary week, an ordinary night (the most common picture)."
        case (.gentle, .old): "An ordinary week and a short or hard night."
        case (.uphill, .child): "A week below the person's usual, but last night went well."
        case (.uphill, .middle): "A week below usual, an ordinary night."
        case (.uphill, .old): "A week below usual and a hard night."
        case (.steep, .child): "Never: strain tonight (acute yellow or red); no child's day has an honest story."
        case (.steep, .middle): "Strain tonight, yet an ordinary score (C1 only): the body is working on something."
        case (.steep, .old): "Strain tonight: the hardest picture."
        }
    }
}

// MARK: - Small math

enum PictureCombinationsMath {
    static func median(_ values: [Double]) -> Double? {
        quantile(values, 0.5)
    }

    /// Linear interpolation between order statistics (type 7); nil when empty.
    static func quantile(_ values: [Double], _ p: Double) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let position = p * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        let fraction = position - Double(lower)
        return sorted[lower] + fraction * (sorted[upper] - sorted[lower])
    }
}

// MARK: - The registered objectives and tie rules (preregistration sections A.5–A.6, B.5–B.6, C.5)

/// Part A's objectives for one candidate, on one seed set's binding panel (Apple Watch only).
public struct DownhillAssessment: Sendable, Equatable {
    public let candidate: DownhillCandidate
    public let share: Double?
    public let medianPerson: Double?
    public let p10Person: Double?
    public let p90Person: Double?
    /// The largest |group share − everyone's share| over the binding groups (each with at least `minimumGroupPeople` people).
    public let groupDeviation: Double?
    public let medianRun: Double?
    public let violations: Int

    /// Tuning objectives (A.5) and the holdout's confirmation tolerances (A.7).
    public struct Bounds: Sendable, Equatable {
        public var share: ClosedRange<Double>
        public var medianPerson: ClosedRange<Double>
        public var p10AtLeast: Double
        public var p90AtMost: Double
        public var groupDeviationAtMost: Double
        public var medianRunAtLeast: Double

        public static let tuning = Bounds(
            share: 0.05...0.10, medianPerson: 0.05...0.10, p10AtLeast: 0.02, p90AtMost: 0.15, groupDeviationAtMost: 0.025,
            medianRunAtLeast: 2
        )
        public static let confirmation = Bounds(
            share: 0.04...0.11, medianPerson: 0.04...0.11, p10AtLeast: 0.015, p90AtMost: 0.17, groupDeviationAtMost: 0.035,
            medianRunAtLeast: 2
        )
    }

    public static let minimumGroupPeople = 10

    public init(candidate: DownhillCandidate, everyone: DownhillStats, groups: [DownhillStats]) {
        self.candidate = candidate
        share = everyone.share
        medianPerson = PictureCombinationsMath.median(everyone.shares)
        p10Person = PictureCombinationsMath.quantile(everyone.shares, 0.10)
        p90Person = PictureCombinationsMath.quantile(everyone.shares, 0.90)
        let deviations = groups.filter { $0.people >= Self.minimumGroupPeople }.compactMap { group -> Double? in
            guard let groupShare = group.share, let share = everyone.share else { return nil }
            return abs(groupShare - share)
        }
        groupDeviation = deviations.max()
        medianRun = everyone.medianRun
        violations = everyone.violations
    }

    /// Which objectives hold: (O1 share, O2 per person, O3 groups, O4 never on strain, O5 runs).
    public func checks(_ bounds: Bounds) -> [Bool] {
        let o1 = share.map { bounds.share.contains($0) } ?? false
        let o2 = (medianPerson.map { bounds.medianPerson.contains($0) } ?? false)
            && (p10Person.map { $0 >= bounds.p10AtLeast } ?? false) && (p90Person.map { $0 <= bounds.p90AtMost } ?? false)
        let o3 = groupDeviation.map { $0 <= bounds.groupDeviationAtMost } ?? false
        let o4 = violations == 0
        let o5 = medianRun.map { $0 >= bounds.medianRunAtLeast } ?? false
        return [o1, o2, o3, o4, o5]
    }

    public func meets(_ bounds: Bounds) -> Bool { checks(bounds).allSatisfy { $0 } }

    /// The tie rule (A.6): among candidates other than the control that meet every objective, the simplest (no behaviour gate
    /// before the gate, Go held before margin); within one such class the pooled share closest to 7.5%, then the smaller
    /// parameter. Nil (no downhill) when none meets them.
    public static func select(_ assessments: [DownhillAssessment], bounds: Bounds = .tuning) -> DownhillCandidate? {
        let feasible = assessments.filter { $0.candidate != .none && $0.meets(bounds) }
        return feasible.min { a, b in
            let (ca, cb) = (a.candidate.simplicity, b.candidate.simplicity)
            if (ca.0, ca.1, ca.2) != (cb.0, cb.1, cb.2) { return (ca.0, ca.1, ca.2) < (cb.0, cb.1, cb.2) }
            let da = abs((a.share ?? 1) - 0.075)
            let db = abs((b.share ?? 1) - 0.075)
            if da != db { return da < db }
            return ca.3 < cb.3
        }?.candidate
    }
}

/// Part B's objectives for one reference rule against R0 on the same seeds (binding panel: Apple Watch only).
public struct ReferenceAssessment: Sendable, Equatable {
    public let rule: DailyAgeRule
    /// The age beside the four production tiers.
    public let ageSlope: AgeSlopeTable
    public let mutualInformation: Double?
    /// (event, level whose share is bounded, the rule's share, R0's share, passes).
    public let checks: [FaceValidityCheck]

    /// One face-validity check (B.5): the share of `level` on `event` mornings, bounded relative to R0's.
    public struct FaceValidityCheck: Sendable, Equatable {
        public let event: DailyAgeEvent
        public let level: DailyAgeLevel
        /// Positive: the share may fall at most this much below R0's; negative: it may rise at most |tolerance| above.
        public let tolerance: Double
        public let share: Double?
        public let reference: Double?

        public var passes: Bool {
            guard let share, let reference else { return false }
            return tolerance >= 0 ? share >= reference - tolerance : share <= reference - tolerance
        }
    }

    /// The registered checks: (event, level, tolerance). Old after 3+ drinks, a short night, a late night and on infection
    /// nights may fall at most 10 points; a child's day in a good-sleep streak at most 10 points; old on a TRAINING night may
    /// rise at most 5 points; a child's day on the two nights after an infection may rise at most 5 points.
    public static let registered: [(DailyAgeEvent, DailyAgeLevel, Double)] = [
        (.drinksThreeOrMore, .old, 0.10), (.shortNight, .old, 0.10), (.lateNight, .old, 0.10),
        (.goodSleepStreak, .child, 0.10), (.trainingNight, .old, -0.05), (.infectionNights, .old, 0.10),
        (.afterInfection, .child, -0.05),
    ]

    /// The dependence objective: the rule's I(age; tier) at most this fraction of R0's (tuning), and the holdout's tolerance.
    public static let tuningInformationRatio = 0.75
    public static let confirmationInformationRatio = 0.85
    /// Two rules whose mutual information is within this relative distance tie (B.6).
    public static let tieRelative = 0.10

    public init(
        rule: DailyAgeRule, table: AgeSlopeTable, events: [DailyAgeEvent: DailyAgeLevelCounts],
        referenceEvents: [DailyAgeEvent: DailyAgeLevelCounts]
    ) {
        self.rule = rule
        ageSlope = table
        mutualInformation = table.mutualInformation
        checks = Self.registered.map { event, level, tolerance in
            FaceValidityCheck(
                event: event, level: level, tolerance: tolerance, share: events[event]?.share(level),
                reference: referenceEvents[event]?.share(level)
            )
        }
    }

    public var faceValid: Bool { checks.allSatisfy(\.passes) }

    public func lowersDependence(against reference: ReferenceAssessment, ratio: Double = tuningInformationRatio) -> Bool {
        guard let own = mutualInformation, let base = reference.mutualInformation else { return false }
        return own <= ratio * base
    }

    /// The tie rule (B.6): among R7 and RH, those face-valid that lower the dependence enough; the lowest mutual information; R7
    /// when the two are within 10% of each other. Nil (keep R0) when none qualifies.
    public static func select(_ assessments: [ReferenceAssessment], reference: ReferenceAssessment) -> DailyAgeRule? {
        let feasible = assessments.filter {
            $0.rule.parameters != reference.rule.parameters && $0.faceValid && $0.lowersDependence(against: reference)
        }
        guard let best = feasible.min(by: { ($0.mutualInformation ?? .infinity) < ($1.mutualInformation ?? .infinity) }) else {
            return nil
        }
        let lastSeven = feasible.first { $0.rule.parameters.heartReferenceWeight == 1 }
        if let lastSeven, let a = lastSeven.mutualInformation, let b = best.mutualInformation, a <= b * (1 + tieRelative) {
            return lastSeven.rule
        }
        return best.rule
    }
}

/// Part C's recommendation rule (C.5; the decision is Roger's): recommend C1 when, on its strain mornings, old stays at least half
/// and middle reaches at least a fifth; otherwise C0 (the change would be too small to be worth a rule).
public enum StrainRecommendation {
    public static let oldAtLeast = 0.50
    public static let middleAtLeast = 0.20

    public static func recommendsScored(_ split: StrainSplit) -> Bool {
        let strain = split.strain
        guard let old = strain.share(.old), let middle = strain.share(.middle) else { return false }
        return old >= oldAtLeast && middle >= middleAtLeast && strain.child == 0
    }
}
