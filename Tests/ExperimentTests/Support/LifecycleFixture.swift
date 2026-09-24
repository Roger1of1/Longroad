import Foundation
@testable import Experiment

/// 生命周期测试的手工周分析：只填自评结局上每个因子的三态、n 与衰减——`ExperimentLifecycle.advance` 只读这些。
///
/// 估计值与区间按三态给出一致的符号（helps：β̂ = 0.8、区间全在 0 之上；noDifferenceOrHarm：β̂ = −0.8、全在 0 之下；
/// observing：β̂ = 0.1、区间跨 0），n 取给定值。没列出的因子在分析里完全缺席（等价于还没有该因子的数据）。
enum LifecycleFixture {
    struct Verdict: Sendable {
        var state: FactorState
        var n: Int
        /// 近 4 周判定；nil = 未判（键缺席）。
        var decaying: Bool?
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

    static func estimate(_ factor: ExperimentFactor, verdict: Verdict) -> FactorEstimate {
        let beta: Double
        switch verdict.state {
        case .helps: beta = 0.8
        case .noDifferenceOrHarm: beta = -0.8
        case .observing: beta = 0.1
        }
        let se = 0.2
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
        for (factor, verdict) in verdicts {
            main[factor] = estimate(factor, verdict: verdict)
            states[factor] = verdict.state
            decaying[factor] = verdict.decaying
        }
        let n = verdicts.values.map(\.n).max() ?? 0
        let rating = OutcomeAnalysis(
            outcome: .rating, n: n, main: main, interaction: nil, states: states, directions: [:],
            recent: [:], decaying: decaying, droppedColumns: [], status: .fitted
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
