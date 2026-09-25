import Foundation

// 第 6 步的「模型状态损坏」兜底（规格 12；阶段 4 收口，ModelEngine 2.9.0）。机制见 `FeatureStateGuard`，常量见 `EngineParameters.StateGuard`。
extension EngineRunner {

    private typealias Guard = EngineParameters.StateGuard

    /// 协方差（行优先扁平、`dimension`²）是否正定：元素全部有限，且 Cholesky 分解每个主元都 > 0。
    /// 规格 12 的「协方差非正定」按字面判：半正定奇异（主元恰为 0）也算不正定——滤波器的协方差每步都经折扣放大（R = D G C Gᵀ D），
    /// 正常轨迹上远离奇异，2.8.0 回放的全部人群没有一天一步被拒（`docs/replay-results.md` 第 12 节 O 表）。
    /// 只读下三角：DLM 每步对称化，上下三角逐位相同。
    static func isPositiveDefinite(_ covariance: [Double], dimension: Int) -> Bool {
        guard dimension > 0, covariance.count == dimension * dimension, covariance.allSatisfy(\.isFinite) else { return false }
        var lower = [Double](repeating: 0, count: dimension * dimension)
        for column in 0..<dimension {
            var pivot = covariance[column * dimension + column]
            for k in 0..<column {
                pivot -= lower[column * dimension + k] * lower[column * dimension + k]
            }
            guard pivot > 0, pivot.isFinite else { return false }
            let root = pivot.squareRoot()
            lower[column * dimension + column] = root
            for row in (column + 1)..<dimension {
                var value = covariance[row * dimension + column]
                for k in 0..<column {
                    value -= lower[row * dimension + k] * lower[column * dimension + k]
                }
                lower[row * dimension + column] = value / root
            }
        }
        return true
    }

    /// 一步被采纳的条件：R-2-2 的有限性（`finiteOutput` 非 nil）之外，更新后的协方差还要正定（规格 12）。
    /// 主滤波器与收集期的影子同一条规则，δ = 0.97 的影子因此仍与主滤波器逐位相同。
    static func isAdmissible(_ state: FeatureFilterState) -> Bool {
        isPositiveDefinite(state.dlm.covariance, dimension: state.dlm.mean.count)
    }

    /// 第 t 行该特征的一步被采纳（主循环已写回状态）：连续被拒归零，逢记录日记下这份状态。
    static func recordAcceptedStep(_ snapshot: inout EngineSnapshot, key: FeatureKey, at t: Int) {
        guard let dlm = snapshot.filters[key]?.dlm else { return }
        snapshot.stateGuards[key, default: FeatureStateGuard()].recordAccepted(dlm, at: t)
    }

    /// 第 t 行该特征的一步被拒（状态已按 R-2-2 留在步前）：连续被拒加一；到 `corruptionStreakDays` 天即兜底，返回当天要记的降级。
    /// - 有至少一周前的健康状态：换回它的 DLM 状态，按缺失推进到第 t 行（`t − day` 步，后验 = 折扣先验，规格 5.1），
    ///   丢掉比它新的记录；推进后仍不健康（不会发生，防御）则按没有处理。
    /// - 没有：DLM 重新初始化为先验（`FeatureModelSpecs.prior`，warmup 空，与冷启动同一份），清空记录，记下 `reinitializedAtDay`。
    /// 两种都只换 DLM 状态，打分夜数、连续缺失、硬件更换倒计时照当前的留着（冷启动门控与重置线不因兜底倒退）。
    static func recoverIfCorrupted(
        _ snapshot: inout EngineSnapshot, key: FeatureKey, at t: Int, model: DLMModel
    ) -> Degradation? {
        var state = snapshot.stateGuards[key] ?? FeatureStateGuard()
        defer { snapshot.stateGuards[key] = state }
        guard var filter = snapshot.filters[key] else {
            state.rejectedStreak += 1
            return nil
        }
        let profile = snapshot.profile
        let recovery = recover(&filter, guard: &state, key: key, at: t, model: model) {
            FeatureModelSpecs.prior(for: key, profile: profile, warmup: [])
        }
        snapshot.filters[key] = filter
        return recovery
    }

    /// 长期层专用趋势滤波器（裁定 R-F2）的同一兜底：规则与主滤波器相同（连续 3 天被拒 → 回退到至少一周前的健康状态，或重新初始化为
    /// `FeatureModelSpecs.longTermTrendPrior`），记录在它自己的 `LongTermTrendFilter.stateGuard`，降级键多一段 `longTermTrend`。
    static func recoverLongTermTrendIfCorrupted(
        _ trend: inout LongTermTrendFilter, key: FeatureKey, at t: Int, model: DLMModel, profile: UserProfile
    ) -> Degradation? {
        recover(&trend.filter, guard: &trend.stateGuard, key: key, at: t, model: model) {
            FeatureModelSpecs.longTermTrendPrior(for: key, profile: profile)
        }.map { Degradation.longTermTrend($0, key: key) }
    }

    /// 兜底的本体（主滤波器与长期层专用滤波器共用）：连续被拒加一；到 `corruptionStreakDays` 天即回退或重新初始化，返回当天要记的降级。
    /// 只换 `filter.dlm`，计数照当前的留着。
    private static func recover(
        _ filter: inout FeatureFilterState, guard state: inout FeatureStateGuard, key: FeatureKey, at t: Int, model: DLMModel,
        prior: () -> DLMState
    ) -> Degradation? {
        state.rejectedStreak += 1
        guard state.rejectedStreak >= Guard.corruptionStreakDays else { return nil }
        state.rejectedStreak = 0
        if let checkpoint = state.restorableCheckpoint(at: t),
           let restored = evolvedAsMissing(checkpoint.dlm, days: t - checkpoint.day, model: model) {
            filter.dlm = restored
            state.checkpoints.removeAll { $0.day > checkpoint.day }
            return .restoredFromCheckpoint(key, checkpointDay: checkpoint.day, skippedDays: t - checkpoint.day)
        }
        filter.dlm = prior()
        state.checkpoints = []
        state.reinitializedAtDay = t
        return .reinitialized(key)
    }

    /// 第 t 行仍在「校准中」的特征（`FeatureKey.allCases` 顺序；没有时 nil），顺手清掉已过期的 `reinitializedAtDay`。
    static func recalibratingFeatures(_ snapshot: inout EngineSnapshot, at t: Int) -> [FeatureKey]? {
        var active: [FeatureKey] = []
        for key in FeatureKey.allCases {
            guard var state = snapshot.stateGuards[key], state.reinitializedAtDay != nil else { continue }
            if state.isRecalibrating(at: t) {
                active.append(key)
            } else {
                state.reinitializedAtDay = nil
                snapshot.stateGuards[key] = state
            }
        }
        return active.isEmpty ? nil : active
    }

    /// `dlm` 按缺失推进 `days` 天（`DiscountDLM` 的缺失分支：a = G m、R = D G C Gᵀ D，n、S 不变；水平过程噪声倍数 1）。
    /// 维数与模型不符，或推进后含非有限值、协方差不正定时 nil。
    private static func evolvedAsMissing(_ dlm: DLMState, days: Int, model: DLMModel) -> DLMState? {
        guard dlm.mean.count == model.dimension, dlm.covariance.count == model.dimension * model.dimension, days >= 0 else {
            return nil
        }
        var state = dlm
        let missing = DLMObservation(value: nil, regressors: Array(repeating: 0, count: model.regressionIndices.count))
        for _ in 0..<days {
            _ = DiscountDLM.step(&state, model: model, observation: missing, mask: .none, processNoiseMultiplier: 1)
        }
        guard state.mean.allSatisfy(\.isFinite), state.degreesOfFreedom.isFinite, state.degreesOfFreedom > 0,
              state.scale.isFinite, state.scale > 0,
              isPositiveDefinite(state.covariance, dimension: model.dimension) else { return nil }
        return state
    }
}
