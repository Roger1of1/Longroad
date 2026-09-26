import Foundation
import ModelEngine
import VitalsCore
@testable import Insights

/// 周报 v2 的样本输入（Task 24）：第 91–97 天是这一周（`week`），之前全是平稳的夜与白天（HRV 60 ms、睡眠 RHR 52、睡 7 小时、8,000 步），
/// 每周日（97、90、83…）一个周 SRI。改哪一段由调用方配置。
enum DigestFixtures {

    typealias F = SeriesFixtures

    static let weekIndex = 300
    static let lastDay = 97
    static var week: ClosedRange<LocalDay> { F.range(lastDay - 6, lastDay) }

    /// 平稳的 98 夜（第 i 夜按 `configure`）、98 个白天（步数按 `steps`）、周 SRI（`sri(周日下标) → 值`，nil 不给）。
    static func series(
        nights configure: (Int, inout F.NightSpec) -> Void = { _, _ in },
        steps: (Int) -> Double? = { _ in 8_000 },
        sri: (Int) -> Double? = { _ in 80 },
        whoopChanges: [LocalDay] = []
    ) -> SeriesInputs {
        let sundays = stride(from: lastDay, through: 0, by: -7).reversed()
        return F.inputs(
            nights: F.nights(lastDay + 1, configure),
            appleDays: (0...lastDay).map { F.appleDay($0, steps: steps($0)) },
            sri: sundays.compactMap { day in sri(day).map { SeriesInputs.Weekly(day: F.day(day), value: $0) } },
            whoopChanges: whoopChanges
        )
    }

    static func inputs(
        series: SeriesInputs = series(), pushed: DigestFinding? = nil, others: [DigestFinding] = [], weeklyAction: SuggestionFact? = nil,
        experiments: [ExperimentStatusFact] = [], associations: [BehaviorAssociation] = []
    ) -> WeeklyDigestInputs {
        WeeklyDigestInputs(
            weekIndex: weekIndex, days: week, series: series, pushed: pushed, otherFindings: others, weeklyAction: weeklyAction,
            experiments: experiments, associations: associations
        )
    }

    /// 一条长期层发现（ln rMSSD 8 周 −0.1 → 约低 9.5%）。
    static let hrvDown = DigestFinding.longTerm(LongTermFinding(
        key: .lnRMSSD, cumulativeChange: -0.1, credibleInterval: -0.15 ... -0.05, isImprovement: false, exceedsMDC: true, exceedsMCID: true,
        evaluatedAtDay: 90
    ))!
    static let rhrUp = DigestFinding.longTerm(LongTermFinding(
        key: .sleepRHR, cumulativeChange: 3.2, credibleInterval: 2...4.4, isImprovement: false, exceedsMDC: true, exceedsMCID: true,
        evaluatedAtDay: 90
    ))!
    static let stepsDown = DigestFinding.behavior(BehaviorFinding(
        key: .steps, slopePerWeek: -200, probabilityDeclining: 0.99, cumulativeChange: -1_400, weeks: 8
    ))!

    static func experiment(_ factor: String, _ verdict: ExperimentVerdict, units: Int = 80, needed: Int? = nil) -> ExperimentStatusFact {
        ExperimentStatusFact(factorKey: factor, verdict: verdict, units: units, estimatedUnitsNeeded: needed)
    }

    static func association(_ behavior: BehaviorKey, effect: Double, strength: AssociationStrength) -> BehaviorAssociation {
        BehaviorAssociation(
            behavior: behavior, outcome: .nextNightHRV, daysWith: 20, daysWithout: 80, effect: effect,
            interval95: (effect - 0.04)...(effect + 0.04), unit: .milliseconds, qValue: strength == .clear ? 0.01 : 0.08, strength: strength,
            coOccursWith: [], proposal: nil
        )
    }
}
