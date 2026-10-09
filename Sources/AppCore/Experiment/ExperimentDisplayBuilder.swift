import Experiment
import Foundation

/// 方法页的实验显示（规格 9.3，阶段 6 裁定 R-P6-13）：最新一份周分析 + 生命周期状态 + 开关 → `ExperimentDisplay`。纯函数。
///
/// - 关闭（`enabled == false`）→ `off`；开着、没有周分析 → `notStarted`；有 → `running`，`analyzedAt` = 分析截止。
/// - 模式优先于分析态：`fixedHigh` / `fixedLow` → `settled`，`tableDefault` → `backToTable`（带 `concludedAt`）；只有还在随机化的因子
///   取自评结局上的因子态（`rating.states[factor]`）。自评结局缺（nil）或缺该因子的键 → `observing(0, 60)`（分析里还没有它的合格单元）。
/// - `running` 时两个因子都列（`ExperimentFactor.allCases` 顺序）；`off` / `notStarted` / 读不出来时只列已有结论的因子——关掉实验或
///   还没分析时，「还在观察」没有意义，但已定下的默认节奏照旧生效，页上照样说。
/// - 衰减：`rating.decaying[factor] == true` → `recentlyWeakening`（「近 4 周减弱」）。
public enum ExperimentDisplayBuilder {

    public static func build(analysis: ExperimentAnalysis?, lifecycle: ExperimentLifecycleState, enabled: Bool) -> ExperimentDisplay {
        guard enabled else {
            return ExperimentDisplay(availability: .off, factors: concludedFactors(lifecycle: lifecycle))
        }
        guard let analysis else {
            return ExperimentDisplay(availability: .notStarted, factors: concludedFactors(lifecycle: lifecycle))
        }
        let factors = ExperimentFactor.allCases.map { factor in
            ExperimentFactorDisplay(
                factor: factor,
                status: concluded(factor, lifecycle: lifecycle) ?? analyzed(factor, rating: analysis.rating),
                recentlyWeakening: analysis.rating?.decaying[factor] == true
            )
        }
        return ExperimentDisplay(availability: .running, factors: factors, analyzedAt: analysis.asOf)
    }

    /// 最新一份周分析读不出来时（`ExperimentStatusReader`）：如实说读不出来，已有结论的因子照样列（结论在 App Group 的生命周期里，与分析无关）。
    static func unavailable(lifecycle: ExperimentLifecycleState) -> ExperimentDisplay {
        ExperimentDisplay(availability: .unavailable, factors: concludedFactors(lifecycle: lifecycle))
    }

    // MARK: - 私有

    /// 已有结论的因子（定案或回表），按 `ExperimentFactor.allCases` 顺序。
    private static func concludedFactors(lifecycle: ExperimentLifecycleState) -> [ExperimentFactorDisplay] {
        ExperimentFactor.allCases.compactMap { factor in
            concluded(factor, lifecycle: lifecycle).map { ExperimentFactorDisplay(factor: factor, status: $0, recentlyWeakening: false) }
        }
    }

    /// 生命周期给的结论；还在随机化为 nil。
    private static func concluded(_ factor: ExperimentFactor, lifecycle: ExperimentLifecycleState) -> ExperimentFactorDisplay.Status? {
        let mode = lifecycle.mode(for: factor)
        let since = lifecycle.concludedAt[factor]
        switch mode {
        case .randomized: return nil
        case .fixedHigh, .fixedLow: return .settled(mode, since: since)
        case .tableDefault: return .backToTable(since: since)
        }
    }

    /// 还在随机化的因子：自评结局上的四态原样搬过来；缺键按「还在观察 (0/60)」。
    private static func analyzed(_ factor: ExperimentFactor, rating: OutcomeAnalysis?) -> ExperimentFactorDisplay.Status {
        guard let state = rating?.states[factor] else {
            return .observing(n: 0, needed: ExperimentConstants.Analysis.displayThreshold)
        }
        switch state {
        case .observing(let n, let needed, let reason): return .observing(n: n, needed: needed, reason: reason)
        case .helps: return .helps
        case .noDifferenceOrHarm: return .noDifferenceOrHarm
        case .probablyNoDifference: return .probablyNoDifference
        }
    }
}
