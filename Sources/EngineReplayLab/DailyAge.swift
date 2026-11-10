import Foundation
import Insights
import ModelEngine
import VitalsCore

// The figure's daily age in the replay lab (section 43). Since 10 November 2026 the rule is the shipped one,
// `Insights.DailyFigureAge` (rule A of the design note `docs/plans/2026-11-10-figure-daily-age-design.md`, adopted by Roger that
// day): the lab keeps only its names for the shipped types, the variants it compares rule A with (B–G, built from
// `DailyFigureAge.Parameters`) and the reading of its day traces (`DailyAgeEvaluation.mornings`). One implementation: the preview's
// numbers are the shipped function's.

/// The level (`VitalsCore.FigureAgeLevel`, child / middle / old).
public typealias DailyAgeLevel = FigureAgeLevel
/// One morning's inputs (`DailyFigureAge.Inputs`).
public typealias DailyAgeInputs = DailyFigureAge.Inputs
/// Why a day has its level (`DailyFigureAge.Reason`).
public typealias DailyAgeReason = DailyFigureAge.Reason
/// How a day's level was decided (`DailyFigureAge.Basis`).
public typealias DailyAgeBasis = DailyFigureAge.Basis
/// One morning's score (`DailyFigureAge.Score`).
public typealias DailyAgeScore = DailyFigureAge.Score
/// One morning's outcome (`DailyFigureAge.Outcome`).
public typealias DailyAgeDay = DailyFigureAge.Outcome

extension FigureAgeLevel {
    /// The level's name in the preview's tables.
    public var title: String {
        switch self {
        case .child: "Child"
        case .middle: "Middle"
        case .old: "Old"
        }
    }
}

extension DailyFigureAge.Outcome {
    /// The lab's calendar night (the outcome's day).
    public var night: Int { day }
}

/// One rule the preview runs: the shipped function with one set of `DailyFigureAge.Parameters`. `proposed` is rule A, the shipped
/// `.production`; the others are the variants it is compared with (section 43, D4).
public struct DailyAgeRule: Sendable, Hashable, Comparable {
    public let id: String
    public let title: String
    public let parameters: DailyFigureAge.Parameters
    public let order: Int

    public var nightWeight: Double { parameters.nightWeight }
    public var sleepWeight: Double { parameters.sleepWeight }
    public var movementWeight: Double { parameters.movementWeight }
    public var lowerShare: Double { parameters.oldBelowShare }
    public var upperShare: Double { parameters.childFromShare }
    public var usesHistory: Bool { parameters.usesHistory }
    public var hysteresis: Double { parameters.hysteresis }
    public var cycleAdjusted: Bool { parameters.cycleAdjusted }
    public var strainOverride: Bool { parameters.strainOverride }

    /// The shipped rule's constants (`InsightsConstants.FigureAge`), as the preview prints them.
    public static let historyDays = InsightsConstants.FigureAge.historyDays
    public static let minimumHistory = InsightsConstants.FigureAge.minimumHistory
    public static let fallbackChildCut = InsightsConstants.FigureAge.fallbackChildFrom
    public static let fallbackOldCut = InsightsConstants.FigureAge.fallbackOldAtMost
    public static let trainingNightFactor = InsightsConstants.FigureAge.trainingNightFactor
    public static let cycleMinimumDays = InsightsConstants.FigureAge.cycleMinimumDays
    public static let zClip = InsightsConstants.FigureAge.zClip

    /// A variant: rule A's parameters with `change` applied.
    static func variant(
        _ id: String, _ title: String, order: Int, _ change: (inout DailyFigureAge.Parameters) -> Void
    ) -> DailyAgeRule {
        var parameters = DailyFigureAge.Parameters.production
        change(&parameters)
        return DailyAgeRule(id: id, title: title, parameters: parameters, order: order)
    }

    /// Rule A: the shipped production parameters.
    public static let proposed = DailyAgeRule(
        id: "A", title: "Proposed: night 0.45, sleep 0.35, movement 0.20; own 56 days, 25 / 50 / 25; cycle-adjusted",
        parameters: .production, order: 0
    )
    public static let hysteresisVariant = variant("B", "A with hysteresis 0.10 on the percentile", order: 1) { $0.hysteresis = 0.10 }
    public static let wideMiddle = variant("C", "A with 20 / 60 / 20", order: 2) {
        $0.oldBelowShare = 0.20
        $0.childFromShare = 0.80
    }
    public static let fixedThreshold = variant(
        "D", "A's score, the fixed cut every day (no own history, no cycle adjustment)", order: 3
    ) {
        $0.usesHistory = false
        $0.cycleAdjusted = false
    }
    public static let nightOnly = variant("E", "Night heart only; own 56 days, 25 / 50 / 25; cycle-adjusted", order: 4) {
        $0.nightWeight = 1
        $0.sleepWeight = 0
        $0.movementWeight = 0
    }
    public static let withoutCycleAdjustment = variant("F", "A without the cycle adjustment", order: 5) { $0.cycleAdjusted = false }
    public static let withoutStrainOverride = variant(
        "G", "A without the strain override (acute yellow and red scored like any day)", order: 6
    ) { $0.strainOverride = false }
    public static let all: [DailyAgeRule] = [
        .proposed, .hysteresisVariant, .wideMiddle, .fixedThreshold, .nightOnly, .withoutCycleAdjustment, .withoutStrainOverride,
    ]

    public static func < (lhs: DailyAgeRule, rhs: DailyAgeRule) -> Bool { lhs.order < rhs.order }

    /// The shipped score with this rule's parameters.
    public func score(_ inputs: DailyAgeInputs) -> DailyAgeScore {
        DailyFigureAge.score(inputs, parameters: parameters)
    }

    /// Runs the shipped rule forward over one person's mornings (`night` = calendar day index, ascending).
    public func run(_ mornings: [(night: Int, inputs: DailyAgeInputs)]) -> [DailyAgeDay] {
        DailyFigureAge.outcomes(mornings.map { DailyFigureAge.Morning(day: $0.night, inputs: $0.inputs) }, parameters: parameters)
    }
}
