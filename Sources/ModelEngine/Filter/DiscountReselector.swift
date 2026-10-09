import Foundation

/// δ_level 第 12 周重选的判定（阶段 4 Task 5，ModelEngine 2.6.0；规格 5.1 / 14）。纯函数。
///
/// 判据：ℓ(g) = 燃烧期后贡献步的 Σ ln p(y_t | D_{t−1})（每个 g 一个滤波器，同一输入、同一组步）。这是 δ 的对数边际似然
///（一步预测密度的连乘，West & Harrison 10.2 的模型比较），差值即对数贝叶斯因子。
/// - 燃烧期后贡献步 < 42：保持 0.97（`.insufficient`）。
/// - 否则 g* = argmax ℓ（并列取离 0.97 格数最少的，再取较大者）；只有 ℓ(g*) − ℓ(0.97) ≥ 1.0 nat 才换（`.selected`），
///   否则保持 0.97（`.notDecisive`）。1.0 nat = 2 ln BF 的 2，Kass & Raftery (1995) 「positive」档的下界。
public enum DiscountReselector {

    private typealias P = EngineParameters.FeatureModel

    /// 一个键的判定。`grid` 升序且含 0.97（`levelDiscount`），与 `logLikelihoods` 等长；违反是编程错误（R-3-7 同一处理）。
    public static func choose(grid: [Double], logLikelihoods: [Double], observations: Int) -> DiscountChoice {
        precondition(!grid.isEmpty && grid.count == logLikelihoods.count, "网格与对数似然必须等长且非空")
        precondition(zip(grid, grid.dropFirst()).allSatisfy { $0 < $1 }, "网格必须严格升序")
        guard let reference = grid.firstIndex(of: P.levelDiscount) else {
            preconditionFailure("网格必须含 δ_level 的初值 \(P.levelDiscount)")
        }
        func choice(_ index: Int, _ reason: DiscountChoiceReason) -> DiscountChoice {
            DiscountChoice(
                grid: grid, logLikelihoods: logLikelihoods, observations: observations, chosen: grid[index], reason: reason
            )
        }
        guard observations >= P.reselectionMinimumSteps else {
            return choice(reference, .insufficient)
        }
        // 全序：ℓ 大者优先；ℓ 相等时离 0.97 的格数少者优先（网格步长 0.01，按下标比，不受浮点差影响）；再相等取 δ 较大者。
        func precedes(_ i: Int, _ j: Int) -> Bool {
            if logLikelihoods[i] != logLikelihoods[j] { return logLikelihoods[i] > logLikelihoods[j] }
            let distanceI = abs(i - reference)
            let distanceJ = abs(j - reference)
            if distanceI != distanceJ { return distanceI < distanceJ }
            return i > j
        }
        var best = reference
        for index in grid.indices where precedes(index, best) {
            best = index
        }
        guard best != reference,
              logLikelihoods[best] - logLikelihoods[reference] >= P.reselectionLogBayesFactorThreshold else {
            return choice(reference, .notDecisive)
        }
        return choice(best, .selected)
    }

    /// 选定日：收集期里、有首个打分日、且 t − firstScoredDay ≥ 12 × 7。第一天满足即选，之后 `.selected` 不再满足。
    static func isDue(_ selection: DiscountSelectionState, firstScoredDay: Int?, at t: Int) -> Bool {
        guard selection.phase == .collecting, let firstScoredDay else { return false }
        return t - firstScoredDay >= P.reselectionDaysAfterFirstScored
    }

    /// 在选定日判定全部重选键：选中非 0.97 的键把那个影子的状态整体换入 `filters`；随后丢弃影子与累计量、进入 `.selected`。
    /// 各滤波器的贡献步数不一致（只会因 R-2-2 的非有限步回退而发生）时 ℓ 的求和项不同、不可比，按 `.insufficient` 保持 0.97。
    static func reselect(
        _ selection: inout DiscountSelectionState, filters: inout [FeatureKey: FeatureFilterState], at t: Int
    ) -> DiscountReselection {
        var choices: [FeatureKey: DiscountChoice] = [:]
        for key in P.reselectedFeatureKeys {
            guard let mainLogLikelihood = selection.mainLogLikelihood[key],
                  let mainSteps = selection.mainContributingSteps[key] else { continue }
            let shadows = selection.shadows[key] ?? []
            var entries: [(discount: Double, logLikelihood: Double, steps: Int)] = shadows.map {
                ($0.levelDiscount, $0.logLikelihood, $0.contributingSteps)
            }
            entries.append((selection.levelDiscount(for: key), mainLogLikelihood, mainSteps))
            entries.sort { $0.discount < $1.discount }
            let comparable = entries.allSatisfy { $0.steps == mainSteps }
            let decision = choose(
                grid: entries.map(\.discount),
                logLikelihoods: entries.map(\.logLikelihood),
                observations: comparable ? max(0, mainSteps - P.reselectionBurnInSteps) : 0
            )
            choices[key] = decision
            selection.chosen[key] = decision.chosen
            if decision.chosen != P.levelDiscount,
               let shadow = shadows.first(where: { $0.levelDiscount == decision.chosen }) {
                filters[key] = shadow.state
            }
        }
        selection.phase = .selected
        selection.shadows = [:]
        selection.mainLogLikelihood = [:]
        selection.mainContributingSteps = [:]
        selection.selectedAtDay = t
        return DiscountReselection(dayIndex: t, choices: choices)
    }
}
