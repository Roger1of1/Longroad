import Foundation
import Insights
import ModelEngine
import VitalsCore

// The candidates of the picture-combinations preregistration (`docs/plans/2026-11-10-picture-combinations-preregistration.md`, a
// DRAFT awaiting Roger's approval; lab only). Part A, the downhill: a lab-only split of the production Go mornings, read offline
// from the engine's day traces, so no engine output changes. Part B, the daily age's reference window, and part C, the strain
// day: `DailyFigureAge.Parameters` variants of the shipped rule (`heartReferenceWeight`, `strainDayScored`), whose production
// values leave the shipped outputs as they are. Nothing here has been run over the replay populations before the approval.

// MARK: - Part A: the downhill

/// One calendar morning of the slope, as the downhill reads it: the production tier (`DayTrace.productionTier`), the acute flags,
/// the SWC numbers the sustained band was advanced with (nil when the day was not evaluable: SWC layer off, band unavailable or no
/// 7-day mean), whether the SWC state was reset that day, and whether the engine had a behaviour finding open that morning.
public struct SlopeMorning: Sendable, Equatable {
    public var night: Int
    public var tier: StatusTier?
    public var isYellow: Bool
    public var isRed: Bool
    public var rolling7Mean: Double?
    public var center: Double?
    public var halfWidth: Double?
    public var stateReset: Bool
    public var hasBehaviorFinding: Bool

    public init(
        night: Int, tier: StatusTier?, isYellow: Bool = false, isRed: Bool = false, rolling7Mean: Double? = nil,
        center: Double? = nil, halfWidth: Double? = nil, stateReset: Bool = false, hasBehaviorFinding: Bool = false
    ) {
        self.night = night
        self.tier = tier
        self.isYellow = isYellow
        self.isRed = isRed
        self.rolling7Mean = rolling7Mean
        self.center = center
        self.halfWidth = halfWidth
        self.stateReset = stateReset
        self.hasBehaviorFinding = hasBehaviorFinding
    }

    /// The morning of one day trace: evaluable exactly when `TierPolicyVariant.sustainedBands` advances the band.
    public init(day: DayTrace) {
        let evaluable = day.layers.swcBand && day.band != .unavailable
        self.init(
            night: day.night, tier: day.productionTier, isYellow: day.isYellow, isRed: day.cusumIsRed,
            rolling7Mean: evaluable ? day.swcRolling7Mean : nil, center: evaluable ? day.swcCenter : nil,
            halfWidth: evaluable ? day.swcHalfWidth : nil, stateReset: day.swcStateReset,
            hasBehaviorFinding: !day.behaviorFindings.isEmpty
        )
    }

    /// One morning per calendar night (the first row of a night counts, as for the daily age), in night order.
    public static func mornings(_ trace: UserRunTrace) -> [SlopeMorning] {
        var seen: Set<Int> = []
        var result: [SlopeMorning] = []
        for day in trace.days where !seen.contains(day.night) {
            seen.insert(day.night)
            result.append(SlopeMorning(day: day))
        }
        return result.sorted { $0.night < $1.night }
    }

    /// Whether each morning (night order) is a strain morning as the daily age's override reads it: an acute yellow night, or a
    /// red night on any of the last seven nights, today included. Every Recover morning is one.
    public static func strainFlags(_ mornings: [SlopeMorning]) -> [Bool] {
        var lastRed: Int?
        return mornings.map { morning in
            if morning.isRed { lastRed = morning.night }
            let recentRed = lastRed.map { morning.night - $0 < DownhillCandidate.redWindowNights } ?? false
            return morning.isYellow || recentRed
        }
    }
}

/// The slope as the picture would draw it with a downhill: a fifth step beyond the flat (plan item 2's recommendation).
public enum PictureSlope: Int, Sendable, CaseIterable, Comparable, Hashable {
    case downhill
    case flat
    case gentle
    case uphill
    case steep

    /// Nil without a tier (the dashed sketch); a downhill only on a Go morning.
    public init?(tier: StatusTier?, downhill: Bool) {
        guard let tier else { return nil }
        switch tier {
        case .go: self = downhill ? .downhill : .flat
        case .steady: self = .gentle
        case .care: self = .uphill
        case .recover: self = .steep
        }
    }

    public static func < (lhs: PictureSlope, rhs: PictureSlope) -> Bool { lhs.rawValue < rhs.rawValue }

    public var title: String {
        switch self {
        case .downhill: "Downhill"
        case .flat: "Flat (Go)"
        case .gentle: "Gentle (Steady)"
        case .uphill: "Uphill (Care)"
        case .steep: "Steep (Recover)"
        }
    }
}

/// One downhill candidate of part A (preregistration section A.3). Every candidate is a subset of the production Go mornings and
/// carries the hard gate: never on an acute yellow night or within seven nights of a red night (today included).
public struct DownhillCandidate: Sendable, Hashable, Comparable, CustomStringConvertible {
    public enum Family: Sendable, Hashable {
        /// No downhill: the control, and the answer when no candidate meets every objective.
        case none
        /// The Go tier held on this many calendar mornings in a row, today included.
        case goHeld(mornings: Int)
        /// The 7-day mean above the band's upper edge by this many half-widths, with the tier's hysteresis margin on each side.
        case margin(halfWidths: Double)
    }

    public let family: Family
    /// Also requires that the engine has no behaviour finding open that morning.
    public let behaviorGate: Bool

    public init(_ family: Family, behaviorGate: Bool = false) {
        self.family = family
        self.behaviorGate = behaviorGate
    }

    /// The hysteresis margin of the margin family: the slope tier's own (`EngineParameters.SustainedBand.marginHalfWidths`, 0.1).
    public static let hysteresisMargin = EngineParameters.SustainedBand.marginHalfWidths
    /// The red window of the hard gate: a red night on any of the last seven nights, today included.
    public static let redWindowNights = 7

    public static let none = DownhillCandidate(.none)
    /// The preregistered grid (section A.3): the control, then G3, G5, G7, M1, M1.5, M2, then the same six with the behaviour gate.
    public static let grid: [DownhillCandidate] = {
        let plain: [Family] = [.goHeld(mornings: 3), .goHeld(mornings: 5), .goHeld(mornings: 7),
                               .margin(halfWidths: 1), .margin(halfWidths: 1.5), .margin(halfWidths: 2)]
        return [.none] + plain.map { DownhillCandidate($0) } + plain.map { DownhillCandidate($0, behaviorGate: true) }
    }()

    public var id: String {
        let base: String
        switch family {
        case .none: return "A0"
        case .goHeld(let n): base = "G\(n)"
        case .margin(let k): base = "M" + Self.number(k)
        }
        return behaviorGate ? base + "b" : base
    }

    public var description: String {
        let base: String
        switch family {
        case .none: return "No downhill"
        case .goHeld(let n): base = "Go held \(n) mornings"
        case .margin(let k): base = "7-day mean > upper edge + \(Self.number(k)) half-widths (hysteresis ±0.1)"
        }
        return behaviorGate ? base + ", no behaviour finding" : base
    }

    static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// The order of the tie rule's simplicity (section A.6): the control, then fewer parts (no behaviour gate before the gate), then
    /// the family that reads only the tier already shown (Go held) before the one that adds a threshold (margin), then the
    /// parameter.
    var simplicity: (Int, Int, Int, Double) {
        switch family {
        case .none: (0, 0, 0, 0)
        case .goHeld(let n): (1, behaviorGate ? 1 : 0, 0, Double(n))
        case .margin(let k): (1, behaviorGate ? 1 : 0, 1, k)
        }
    }

    public static func < (lhs: DownhillCandidate, rhs: DownhillCandidate) -> Bool {
        lhs.simplicity < rhs.simplicity
    }

    /// The downhill flag of each morning (aligned with `mornings`, which must be in night order). Pure and deterministic.
    public func downhill(_ mornings: [SlopeMorning]) -> [Bool] {
        var result: [Bool] = []
        result.reserveCapacity(mornings.count)
        var redNights: [Int] = []
        var goRun = 0
        var previous: (night: Int, downhill: Bool)?
        var lastGoNight: Int?
        for morning in mornings {
            if morning.isRed { redNights.append(morning.night) }
            let isGo = morning.tier == .go
            // Consecutive calendar Go mornings, today included (a missing night or another tier ends the run).
            if isGo {
                goRun = lastGoNight == morning.night - 1 ? goRun + 1 : 1
                lastGoNight = morning.night
            } else {
                goRun = 0
                lastGoNight = nil
            }
            let recentRed = redNights.contains { $0 > morning.night - Self.redWindowNights && $0 <= morning.night }
            let gate = isGo && !morning.isYellow && !recentRed && !(behaviorGate && morning.hasBehaviorFinding)
            let yesterday = previous.flatMap { $0.night == morning.night - 1 ? $0.downhill : nil } ?? false
            let flag: Bool
            switch family {
            case .none:
                flag = false
            case .goHeld(let n):
                flag = gate && goRun >= n
            case .margin(let k):
                if gate, let x = morning.rolling7Mean, let c = morning.center, let w = morning.halfWidth {
                    let wasDownhill = yesterday && !morning.stateReset
                    let enter = c + w * (1 + k + Self.hysteresisMargin)
                    let stay = c + w * (1 + k - Self.hysteresisMargin)
                    flag = wasDownhill ? x > stay : x > enter
                } else {
                    flag = false
                }
            }
            result.append(flag)
            previous = (morning.night, flag)
        }
        return result
    }
}

// MARK: - Parts B and C: variants of the shipped daily age

/// The daily age's variants of parts B and C (preregistration sections B.3 and C.3), each the shipped `DailyFigureAge` with one
/// set of `Parameters`. R0 and C0 are both the production rule (rule A).
public enum PictureAgeVariants {
    /// B: the heart part's reference. R0 today's rule (the engine's lagged baseline, nights t−21…t−7); R7 the person's own last
    /// seven nights; RH the half-way blend.
    public static let referenceToday = rule("R0", "Today: night heart against nights t−21…t−7 (production)", order: 100) { _ in }
    public static let referenceLastSeven = rule("R7", "Night heart against the person's own last 7 nights", order: 101) {
        $0.heartReferenceWeight = 1
    }
    public static let referenceHalfWay = rule("RH", "Half-way: the reference centre between the two", order: 102) {
        $0.heartReferenceWeight = 0.5
    }
    public static let reference: [DailyAgeRule] = [referenceToday, referenceLastSeven, referenceHalfWay]

    /// C: the strain day. C0 the override as shipped (forced old); C1 the score decides, never a child.
    public static let strainForcedOld = rule("C0", "Strain day forced old (production)", order: 200) { _ in }
    public static let strainScored = rule("C1", "Strain day: the score decides, never a child", order: 201) {
        $0.strainDayScored = true
    }
    public static let strain: [DailyAgeRule] = [strainForcedOld, strainScored]

    /// Every distinct rule the evaluation runs (R0 and C0 are the same parameters; they are run once, as R0).
    public static let distinct: [DailyAgeRule] = [referenceToday, referenceLastSeven, referenceHalfWay, strainScored]

    /// The rule a (B, C) choice runs: B's reference with C's strain handling.
    public static func combined(reference: DailyAgeRule, strain: DailyAgeRule) -> DailyAgeRule {
        var parameters = reference.parameters
        parameters.strainDayScored = strain.parameters.strainDayScored
        return DailyAgeRule(
            id: reference.id + "+" + strain.id, title: reference.title + "; " + strain.title, parameters: parameters,
            order: 300 + reference.order * 10 + strain.order
        )
    }

    static func rule(
        _ id: String, _ title: String, order: Int, _ change: (inout DailyFigureAge.Parameters) -> Void
    ) -> DailyAgeRule {
        var parameters = DailyFigureAge.Parameters.production
        change(&parameters)
        return DailyAgeRule(id: id, title: title, parameters: parameters, order: order)
    }
}
