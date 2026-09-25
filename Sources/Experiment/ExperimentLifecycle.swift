import Foundation

/// 实验生命周期（规格 9.2–9.4「何时下结论」；阶段 4 计划 Task 10）：每周一次，把当周的分析折进状态。纯函数，不读时钟。
///
/// 前 12 个月 p 固定、不做结局自适应（规格 9.2）；结论只用来**停止随机化并固定赢家**——置信序列任意时刻有效（规格 9.3），
/// 在它上面「看到越界就停」是允许的可选停止，不膨胀 α。
///
/// 每个仍在随机化的因子（只看主结局 = 自评）：
/// 1. **一票**：四态为「看起来有帮助」→ +1，「可能反效果」或「大概没差别」→ −1（阶段 7 Task 9，裁定 R-P7-11：两者都固定少动的水平，
///    规格 9.3 原意），且该因子的 n ≥ 60；方向性的两态还要近 4 周不在衰减（未判算不衰减），「大概没差别」不看衰减（裁定 R-P7-B7）；
///    其它（还在观察、n 不足、衰减、自评结局缺席）→ 0。四态本身已要求 n ≥ 60、回归里有单元的日 ≥ 56（裁定 R4-9-1）、有效性门不挡，
///    这里只是再核 n 与衰减（防旧版本或手工构造的分析）。
/// 2. **计数**：同号累加，0 票或反号即清零 / 从 ∓1 重数。**没有新合格单元的那一周不投票**（裁定 R4-10-1）：该因子在主结局里
///    处理列非 0 的行中最晚的单元起点不晚于上次计票时（`newDataThrough`）——一周没读书，那周的分析只是把上周的数据再看一遍，
///    算作第二票等于同一份证据看两遍就定案。这一周计数原样保留（不加、不清零），一年期限照常按时间走。
/// 3. **定案**：|计数| ≥ `requiredStreak`（2）→ 正号 `fixedHigh`（多动有帮助：走 10 / 读 25），负号 `fixedLow`；记 `concludedAt`。
/// 4. **一年期限**：没定案、且首个随机化单元起满 `horizonDays`（365）天 → `tableDefault`（看不出差别，回到节奏表），不再随机。
///    同一周恰好凑满两周同号时按数据定案，不回表。`startedAt` 为 nil（从没随机化过）时没有期限。
///
/// 已定案或回表的因子不再复评（它不再有新的随机化数据；第二版的自适应见规格 9.4，不在本版）。同一周或更早的周再推进是空操作，
/// 所以周任务在同一周重跑不会多计一票。
///
/// **口径变化**（阶段 7 Task 8）：本周分析的 `analysisTag` 与状态里记的不同（含阶段 7 之前存的、没有记口径的状态）时，先把所有因子的
/// 连号与计票截止清零，再照常计本周这一票——不同口径的票不累加；已定案、已回表的因子与一年期限的起点都不动（不在用户那里来回改节奏）。
public enum ExperimentLifecycle {
    public static let requiredStreak = ExperimentConstants.Lifecycle.requiredStreak
    public static let horizonDays = ExperimentConstants.Lifecycle.horizonDays

    public static func advance(
        _ state: ExperimentLifecycleState, analysis: ExperimentAnalysis, weekIndex: Int, now: Date
    ) -> ExperimentLifecycleState {
        if let last = state.lastAnalyzedWeek, weekIndex <= last { return state }
        var next = state
        if next.analysisTag != analysis.analysisTag {
            next.streak = [:]
            next.votedThrough = [:]
            next.analysisTag = analysis.analysisTag
        }
        let horizonReached = state.startedAt.map { now.timeIntervalSince($0) >= ExperimentConstants.Lifecycle.horizon } ?? false
        for factor in ExperimentFactor.allCases {
            guard next.mode(for: factor) == .randomized else {
                next.streak[factor] = nil
                next.votedThrough[factor] = nil
                continue
            }
            // 没有新合格单元的周不投票，计数原样（裁定 R4-10-1）；有新单元才计这一票并记下数据截止。
            let previous = next.streak[factor] ?? 0
            let count: Int
            if let through = newDataThrough(analysis.rating, factor: factor, since: next.votedThrough[factor]) {
                count = streak(after: previous, vote: vote(analysis.rating, factor: factor))
                next.votedThrough[factor] = through
            } else {
                count = previous
            }
            if abs(count) >= requiredStreak {
                next.modes[factor] = count > 0 ? .fixedHigh : .fixedLow
                next.concludedAt[factor] = now
                next.streak[factor] = nil
                next.votedThrough[factor] = nil
            } else if horizonReached {
                next.modes[factor] = .tableDefault
                next.concludedAt[factor] = now
                next.streak[factor] = nil
                next.votedThrough[factor] = nil
            } else {
                next.streak[factor] = count == 0 ? nil : count
            }
        }
        next.lastAnalyzedWeek = weekIndex
        return next
    }

    /// 本周该因子在主结局上的一票（见类型注释第 1 条）。
    public static func vote(_ rating: OutcomeAnalysis?, factor: ExperimentFactor) -> Int {
        guard let rating, let state = rating.states[factor], let estimate = rating.main[factor],
              estimate.n >= ExperimentConstants.Lifecycle.minimumUnits else { return 0 }
        let decaying = rating.decaying[factor] == true
        switch state {
        case .helps: return decaying ? 0 : 1
        case .noDifferenceOrHarm: return decaying ? 0 : -1
        case .probablyNoDifference: return -1
        case .observing: return 0
        }
    }

    /// 本周分析在该因子上有没有新合格单元（裁定 R4-10-1）：主结局里该处理列非 0 的行中最晚的单元起点
    ///（`OutcomeAnalysis.latestUnitStart`）严格晚于上次计票时的截止 `since`（nil = 从没计过票）才算，返回新的截止；否则 nil。
    /// 自评结局缺席或该因子没有这样的行也是 nil。按单元起点（绝对时刻）比，不按日序号：换时区不会让旧单元看起来像新的；
    /// 最后那天的单元被次夜改标剔除时截止往回退，同样不算新数据。
    public static func newDataThrough(_ rating: OutcomeAnalysis?, factor: ExperimentFactor, since: Date?) -> Date? {
        guard let latest = rating?.latestUnitStart[factor] else { return nil }
        if let since, latest <= since { return nil }
        return latest
    }

    /// 带号计数的一步：0 票清零；与现计数同号累加；反号从 ±1 重数。
    static func streak(after count: Int, vote: Int) -> Int {
        guard vote != 0 else { return 0 }
        return count.signum() == vote ? count + vote : vote
    }

    // MARK: - 起点

    /// 首个随机化单元（任一因子 p = 0.5）的 `plannedStart`；没有为 nil。跳过、已固定、回表的单元不算。
    public static func firstRandomizedStart(_ units: [ExperimentUnit]) -> Date? {
        units
            .filter { $0.pWalk == ExperimentConstants.probability || $0.pInterval == ExperimentConstants.probability }
            .map(\.plannedStart)
            .min()
    }

    /// 把单元表里最早的随机化起点记进状态：已有起点取两者更早的（导入了更早的备份时往前挪），没有随机化单元时不动。
    public static func noteStart(_ state: ExperimentLifecycleState, units: [ExperimentUnit]) -> ExperimentLifecycleState {
        guard let first = firstRandomizedStart(units) else { return state }
        var next = state
        next.startedAt = min(state.startedAt ?? first, first)
        return next
    }
}
