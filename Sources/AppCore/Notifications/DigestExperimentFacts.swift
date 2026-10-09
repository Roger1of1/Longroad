import Experiment
import Foundation
import Insights

/// 周报第四句「实验」的中立事实（阶段 7 Task 24；`Insights` 不依赖 Experiment，映射在这里）。纯函数。
///
/// - 实验关闭（`AppPreferences.experimentEnabled == false`）或还没有任何一次周分析 → 空（周报省略这一句）。
/// - 报哪些因子（按 `ExperimentFactor` 顺序）：还在随机化的；以及**这一周刚定案**的（`concludedAt` = 本周分析的截止，即下一周的周一
///   00:00——定案的那一周报一次「有了结论」，之后结论在方法页与默认节奏里，不再每周重复）。一年期满回表的（`tableDefault`）不报。
/// - 四态：取这份分析的自评结局上的因子态（`noDifferenceOrHarm` 读作 `possiblyWorse`，沿用旧编码的「可能反效果」）；已定案固定高的
///   是「看起来有帮助」，固定低的取分析态（`probablyNoDifference` 或 `possiblyWorse`，别的按 `probablyNoDifference`）。
/// - 读段数：该因子处理列非 0 的单元数（主效应估计的 n；估不出时取「还在观察」里的 n）。
/// - 所需读段（只对「还在观察」）：`ExperimentForecast.unitsNeeded`，等价目标、功效 0.8（R-P7-B8「开始前要多少」的同一口径），
///   本人自评残差 SD 由这份估计反推（估不出用缺省 1）；不多于已有的读段时不给（再报「还要多少」没有意义）。
public enum DigestExperimentFacts {

    public static func facts(
        analysis: ExperimentAnalysis?, lifecycle: ExperimentLifecycleState, enabled: Bool, cutoff: Date
    ) -> [ExperimentStatusFact] {
        guard enabled, let analysis, let rating = analysis.rating else { return [] }
        return ExperimentFactor.allCases.compactMap { factor -> ExperimentStatusFact? in
            let mode = lifecycle.mode(for: factor)
            let state = rating.states[factor]
            let estimate = rating.main[factor]
            let units = estimate?.n ?? observingUnits(state) ?? 0
            switch mode {
            case .randomized:
                guard let state else { return nil }
                let verdict = verdict(state)
                return ExperimentStatusFact(
                    factorKey: factor.rawValue, verdict: verdict, units: units,
                    estimatedUnitsNeeded: verdict == .observing ? unitsNeeded(estimate: estimate, units: units) : nil
                )
            case .fixedHigh, .fixedLow:
                guard lifecycle.concludedAt[factor] == cutoff else { return nil }
                let concluded: ExperimentVerdict
                if mode == .fixedHigh {
                    concluded = .helps
                } else {
                    let analyzed = state.map(verdict)
                    concluded = analyzed == .possiblyWorse ? .possiblyWorse : .probablyNoDifference
                }
                return ExperimentStatusFact(factorKey: factor.rawValue, verdict: concluded, units: units, estimatedUnitsNeeded: nil)
            case .tableDefault:
                return nil
            }
        }
    }

    static func verdict(_ state: FactorState) -> ExperimentVerdict {
        switch state {
        case .observing: .observing
        case .helps: .helps
        case .noDifferenceOrHarm: .possiblyWorse
        case .probablyNoDifference: .probablyNoDifference
        }
    }

    static func observingUnits(_ state: FactorState?) -> Int? {
        guard case .observing(let n, _, _) = state else { return nil }
        return n
    }

    static func unitsNeeded(estimate: FactorEstimate?, units: Int) -> Int? {
        let sd = estimate.flatMap(ExperimentForecast.impliedResidualSD) ?? ExperimentConstants.Equivalence.defaultResidualSD
        guard let needed = ExperimentForecast.unitsNeeded(
            sd: sd, goal: .equivalence, power: ExperimentConstants.Equivalence.defaultPower
        ), needed > units else { return nil }
        return needed
    }
}
