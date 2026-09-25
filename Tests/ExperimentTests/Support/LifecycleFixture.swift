import Foundation
@testable import Experiment

/// 生命周期测试的手工周分析：只填自评结局上每个因子的三态、n 与衰减——`ExperimentLifecycle.advance` 只读这些。
///
/// 估计值与区间按三态给出一致的符号（helps：β̂ = 0.8、区间全在 0 之上；noDifferenceOrHarm：β̂ = −0.8、全在 0 之下；
/// observing：β̂ = 0.1、区间跨 0），n 取给定值。没列出的因子在分析里完全缺席（等价于还没有该因子的数据）。
///
/// 数据截止（`OutcomeAnalysis.latestUnitStart`，裁定 R4-10-1）：缺省每周都有新单元——第 w 周的分析看到的最晚单元是
/// 第 w 周周一前一小时（上周日 23:00）；`dataWeek` 给了更早的周时，最晚单元停在那一周，模拟「这一周没读书」。
enum LifecycleFixture {
    struct Verdict: Sendable {
        var state: FactorState
        var n: Int
        /// 近 4 周判定；nil = 未判（键缺席）。
        var decaying: Bool?
        /// 这份分析的数据截至哪一周（最晚单元 = 该周周一前一小时）；nil = 分析自己的那一周（有新单元）。
        var dataWeek: Int? = nil
    }

    /// 第 `week` 周的分析看到的最晚单元起点：该周周一前一小时。
    static func latestUnit(week: Int) -> Date {
        weekStart(week).addingTimeInterval(-3_600)
    }

    /// 同一判定，但数据停在第 `week` 周（这一周之后没有新单元）。
    static func stale(_ verdict: Verdict, dataWeek week: Int) -> Verdict {
        var copy = verdict
        copy.dataWeek = week
        return copy
    }

    /// 一个周一 00:00（+08:00）：第 0 周 = 2026-03-02。第 w 周 = 它加 w · 7 天（秒级算术，不经日历）。
    static let week0Start = Date(timeIntervalSince1970: 1_772_380_800)
    /// 夹具的周序号从这里起（接近真实的 `WeekIndex`，只作标签，生命周期只比较大小）。
    static let firstWeek = 320

    static func weekStart(_ week: Int) -> Date {
        week0Start.addingTimeInterval(Double(week - firstWeek) * 7 * 86_400)
    }

    static func helps(n: Int = 80, decaying: Bool? = false) -> Verdict {
        Verdict(state: .helps, n: n, decaying: decaying)
    }

    static func harm(n: Int = 80, decaying: Bool? = false) -> Verdict {
        Verdict(state: .noDifferenceOrHarm, n: n, decaying: decaying)
    }

    static func observing(n: Int = 80) -> Verdict {
        Verdict(state: .observing(n: n, needed: ExperimentConstants.Analysis.displayThreshold), n: n, decaying: false)
    }

    /// 大概没差别（阶段 7 Task 9）：β̂ = 0、SE 0.05，置信序列约 ±0.15，整个落在 ±0.5 内。
    static func equivalent(n: Int = 80, decaying: Bool? = false) -> Verdict {
        Verdict(state: .probablyNoDifference, n: n, decaying: decaying)
    }

    static func estimate(_ factor: ExperimentFactor, verdict: Verdict) -> FactorEstimate {
        let beta: Double
        var se = 0.2
        switch verdict.state {
        case .helps: beta = 0.8
        case .noDifferenceOrHarm: beta = -0.8
        case .probablyNoDifference:
            beta = 0
            se = 0.05
        case .observing: beta = 0.1
        }
        let halfWidth = ConfidenceSequence.multiplier(n: verdict.n) * se
        return FactorEstimate(
            factor: factor, n: verdict.n, estimate: beta, standardError: se,
            csLower: beta - halfWidth, csUpper: beta + halfWidth,
            fixedNLower: beta - 1.96 * se, fixedNUpper: beta + 1.96 * se
        )
    }

    static func analysis(_ verdicts: [ExperimentFactor: Verdict], week: Int) -> ExperimentAnalysis {
        var main: [ExperimentFactor: FactorEstimate] = [:]
        var states: [ExperimentFactor: FactorState] = [:]
        var decaying: [ExperimentFactor: Bool] = [:]
        var latest: [ExperimentFactor: Date] = [:]
        for (factor, verdict) in verdicts {
            main[factor] = estimate(factor, verdict: verdict)
            states[factor] = verdict.state
            decaying[factor] = verdict.decaying
            latest[factor] = latestUnit(week: verdict.dataWeek ?? week)
        }
        let n = verdicts.values.map(\.n).max() ?? 0
        let rating = OutcomeAnalysis(
            outcome: .rating, n: n, main: main, interaction: nil, states: states, directions: [:],
            recent: [:], decaying: decaying, droppedColumns: [], status: .fitted, latestUnitStart: latest
        )
        return ExperimentAnalysis(
            asOf: weekStart(week), totalUnits: n, eligibleUnits: n,
            rating: verdicts.isEmpty ? nil : rating, heartRate: nil, distal: nil, moderators: []
        )
    }

    /// 从 `state` 起按周连续推进：第 i 个分析用第 `firstWeek + i` 周、时刻取该周周一。
    static func advance(
        _ state: ExperimentLifecycleState, weeks: [[ExperimentFactor: Verdict]], from week: Int = firstWeek
    ) -> ExperimentLifecycleState {
        var current = state
        for (offset, verdicts) in weeks.enumerated() {
            let w = week + offset
            current = ExperimentLifecycle.advance(current, analysis: analysis(verdicts, week: w), weekIndex: w, now: weekStart(w))
        }
        return current
    }
}
