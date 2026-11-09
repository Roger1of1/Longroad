import Foundation
import ModelEngine

/// The combination step's outcome (section 4.2, "Combination"): per slot, its feasible cells that gain at least 2.0 points and the
/// slot's selected cell; the combined cells (none unless two or more slots qualify).
public struct CombinationStep: Sendable, Equatable {
    public struct Slot: Sendable, Equatable {
        public let slot: AppleAcuteGapCell.Slot
        /// The slot's feasible cells gaining at least the minimum.
        public let qualifying: [AppleAcuteGapCell]
        /// The slot's selected cell (the selection rule among its feasible cells); nil when it has none.
        public let selected: AppleAcuteGapCell?
        public var qualifies: Bool { !qualifying.isEmpty }
    }

    public let slots: [Slot]
    public let cells: [AppleAcuteGapCell]
}

/// The decision rule of the Apple acute-gap preregistration, fixed before any run (section 9): feasibility against C0 on the same
/// seeds, the selection with its tie rules, the minimum gain, the combination step, the binding confirmation on the holdout and the
/// fresh seeds, and the binding real-wear row R-a′. Every comparison uses unrounded point estimates.
public enum AppleAcuteGapSelection {

    /// Detection within 0.5 points is a tie; rates within 0.05 are a tie on rate.
    public static let detectionTie = 0.005
    public static let rateTie = 0.05
    /// The minimum gain on the tuning seeds (2.0 points).
    public static let minimumGain = 0.02

    /// The two tolerances: selection on the tuning seeds, confirmation on the holdout and the fresh seeds.
    public enum Stage: Sendable {
        case selection
        case confirmation

        /// (c)'s red-event budget per sex (R-P7-I20): 3.00, the holdout tolerance 3.15.
        var redBudget: Double { self == .selection ? 3.00 : 3.15 }
        /// (d): precision ≥ C0's − this.
        var precisionTolerance: Double { self == .selection ? 0.005 : 0.01 }
        /// (e): drinking ≤ C0's + this.
        var drinkingTolerance: Double { self == .selection ? 0.05 : 0.10 }
    }

    public static let pushBudget = 6.0
    public static let longTermBudget = 2.0
    /// (b): pushes ≤ C0's + 0.05 (selection and confirmation).
    public static let pushTolerance = 0.05

    /// The by-sex groups of (c): men and women (both female cohorts).
    public enum Sex: String, Sendable, CaseIterable {
        case men, women

        func includes(_ cohort: UserTraits.Cohort) -> Bool {
            self == .men ? cohort == .male : cohort != .male
        }

        public var title: String { self == .men ? "Men" : "Women" }
    }

    /// (c) for one sex: the cell's red events, pushes and long-term rate against the hard budgets, each budget replaced by the
    /// same-sex WHOOP value when WHOOP (C0, the same people) already exceeds it (R-P7-I20).
    public struct SexBudget: Sendable, Equatable {
        public let sex: Sex
        public let red: Double?
        public let pushes: Double?
        public let longTerm: Double?
        public let redLimit: Double
        public let pushLimit: Double
        public let longTermLimit: Double

        public var met: Bool {
            (red.map { $0 <= redLimit } ?? false) && (pushes.map { $0 <= pushLimit } ?? false)
                && (longTerm.map { $0 <= longTermLimit } ?? true)
        }
    }

    /// A cell's checks against C0 on the same seeds.
    public struct Feasibility: Sendable, Equatable {
        public let cell: AppleAcuteGapCell
        public let detection: Double?
        /// The gain in detection over C0 (fraction, not points).
        public let gain: Double?
        public let redRate: Double?
        /// (a) red events ≤ C0's (selection) or ≤ C0's + 0.10 (confirmation).
        public let budget: Bool
        public let pushes: Bool
        public let bySex: [SexBudget]
        public let precision: Bool
        public let drinking: Bool
        /// Confirmation only: detection ≥ C0's + 1.0 point (true at selection).
        public let detectionHeld: Bool

        public var sexBudgets: Bool { bySex.allSatisfy(\.met) }
        public var feasible: Bool { budget && pushes && sexBudgets && precision && drinking }
        public var confirmed: Bool { feasible && detectionHeld }
    }

    /// The same-sex WHOOP rates (C0's WHOOP-format null run) of R-P7-I20.
    static func whoop(_ set: AppleAcuteGapGrid.SeedSet, _ sex: Sex) -> (red: Double?, pushes: Double?, longTerm: Double?) {
        let tally = set.users.filter { sex.includes($0.cohort) }.map(\.whoopNull).reduce(NullTally(), +)
        let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays)
        let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays)
        return (red, red.flatMap { r in weeks.map { r + $0 } }, NullTally.rate(tally.longTermTotal, perDays: tally.longTermDays))
    }

    /// The budget, or the same-sex WHOOP value when WHOOP already exceeds it (R-P7-I20).
    static func limit(_ budget: Double, whoop: Double?) -> Double {
        guard let whoop, whoop > budget else { return budget }
        return whoop
    }

    public static func sexBudgets(_ set: AppleAcuteGapGrid.SeedSet, _ cell: AppleAcuteGapCell, stage: Stage) -> [SexBudget] {
        Sex.allCases.compactMap { sex in
            guard set.users.contains(where: { sex.includes($0.cohort) }) else { return nil }
            let tally = set.tally(cell) { sex.includes($0.cohort) }
            let reference = whoop(set, sex)
            return SexBudget(
                sex: sex, red: tally.redRate, pushes: tally.pushes, longTerm: tally.longTerm,
                redLimit: limit(stage.redBudget, whoop: reference.red), pushLimit: limit(pushBudget, whoop: reference.pushes),
                longTermLimit: limit(longTermBudget, whoop: reference.longTerm)
            )
        }
    }

    /// The checks of section 9 for `cell` against C0 on `set`.
    public static func feasibility(_ set: AppleAcuteGapGrid.SeedSet, _ cell: AppleAcuteGapCell, stage: Stage) -> Feasibility {
        let mine = set.tally(cell)
        let c0 = set.tally(.c0)
        func atMost(_ value: Double?, _ limit: Double?) -> Bool {
            guard let value, let limit else { return false }
            return value <= limit
        }
        let redAllowance = stage == .selection ? 0 : 0.10
        let gain = mine.detection.flatMap { d in c0.detection.map { d - $0 } }
        let precisionHeld: Bool = {
            guard let base = c0.precision else { return true }
            guard let precision = mine.precision else { return false }
            return precision >= base - stage.precisionTolerance
        }()
        return Feasibility(
            cell: cell, detection: mine.detection, gain: gain, redRate: mine.redRate,
            budget: atMost(mine.redRate, c0.redRate.map { $0 + redAllowance }),
            pushes: atMost(mine.pushes, c0.pushes.map { $0 + pushTolerance }),
            bySex: sexBudgets(set, cell, stage: stage),
            precision: precisionHeld,
            drinking: atMost(mine.drinkingRate, c0.drinkingRate.map { $0 + stage.drinkingTolerance }),
            detectionHeld: stage == .selection ? true : (gain.map { $0 >= 0.01 } ?? false)
        )
    }

    /// The selection rule among `cells`' feasible ones on `set`: the highest detection; detection within 0.5 points → fewer changed
    /// parts, then the lower red-event rate (within 0.05 a tie), then the family order C4 < C6 < C5 < C3 < C2 < C1, then the stricter
    /// cell (larger δ, then larger m). nil when none is feasible.
    public static func select(_ cells: [AppleAcuteGapCell], in set: AppleAcuteGapGrid.SeedSet) -> AppleAcuteGapCell? {
        let feasible = cells.filter { $0 != .c0 }.map { feasibility(set, $0, stage: .selection) }.filter(\.feasible)
        guard let best = feasible.compactMap(\.detection).max() else { return nil }
        var tied = feasible.filter { ($0.detection ?? -1) > best - detectionTie }
        let fewest = tied.map(\.cell.changedParts).min() ?? 0
        tied = tied.filter { $0.cell.changedParts == fewest }
        let lowest = tied.compactMap(\.redRate).min() ?? 0
        tied = tied.filter { ($0.redRate ?? .infinity) < lowest + rateTie }
        let rank = tied.map(\.cell.family.tieRank).min() ?? 0
        tied = tied.filter { $0.cell.family.tieRank == rank }
        let largestDelta = tied.map { $0.cell.delta ?? -.infinity }.max() ?? -.infinity
        tied = tied.filter { ($0.cell.delta ?? -.infinity) == largestDelta }
        return tied.max { $0.cell.m < $1.cell.m }?.cell
    }

    /// The registered combination step on the tuning seeds' single cells.
    public static func combinationStep(_ set: AppleAcuteGapGrid.SeedSet) -> CombinationStep {
        let singles = set.cells.filter { $0.family != .c0 && $0.family != .combination && $0.family != .c1 }
        let slots = AppleAcuteGapCell.Slot.allCases.map { slot -> CombinationStep.Slot in
            let members = singles.filter { slot.families.contains($0.family) }
            let feasible = members.map { feasibility(set, $0, stage: .selection) }.filter(\.feasible)
            let qualifying = feasible.filter { ($0.gain ?? -1) >= minimumGain }.map(\.cell)
            return CombinationStep.Slot(slot: slot, qualifying: qualifying, selected: select(members, in: set))
        }
        let components = slots.filter(\.qualifies).compactMap(\.selected)
        guard components.count >= 2 else { return CombinationStep(slots: slots, cells: []) }
        let cells = AppleAcuteGapCell.combinationScales(of: components).map { AppleAcuteGapCell.combination(of: components, m: $0) }
        return CombinationStep(slots: slots, cells: cells)
    }

    /// The tuning seeds' decision: the selected cell among every candidate run (the 20 and any combination), and whether it gains
    /// the minimum. `adopted` is the cell that goes to confirmation (nil = no change).
    public struct Decision: Sendable, Equatable {
        public let selected: AppleAcuteGapCell?
        public let gain: Double?
        public var adopted: AppleAcuteGapCell? {
            guard let gain, gain >= AppleAcuteGapSelection.minimumGain else { return nil }
            return selected
        }
    }

    public static func decision(_ set: AppleAcuteGapGrid.SeedSet) -> Decision {
        let selected = select(set.cells, in: set)
        let gain = selected.flatMap { feasibility(set, $0, stage: .selection).gain }
        return Decision(selected: selected, gain: gain)
    }

    /// R-a′ (binding): the selected cell's detection ≥ C0's on V1a with wear not forced, tuning seeds. nil when it did not run.
    public static func realWearHolds(_ set: AppleAcuteGapGrid.SeedSet, _ cell: AppleAcuteGapCell) -> Bool? {
        guard set.robustnessCells.contains(cell) else { return nil }
        let mine = set.robustnessTally(.realWear, cell).detection
        let c0 = set.robustnessTally(.realWear, .c0).detection
        guard let mine, let c0 else { return nil }
        return mine >= c0
    }

    /// The interpolated detection of a family at C0's red-event rate (AC-1's secondary row): between the family's cells nearest
    /// below and above the rate; nil when the family's cells do not bracket it.
    public static func interpolatedDetection(_ family: AppleAcuteGapCell.Family, in set: AppleAcuteGapGrid.SeedSet) -> Double? {
        guard let budget = set.tally(.c0).redRate else { return nil }
        let points = set.cells.filter { $0.family == family }.compactMap { cell -> (rate: Double, detection: Double)? in
            let tally = set.tally(cell)
            guard let rate = tally.redRate, let detection = tally.detection else { return nil }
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
