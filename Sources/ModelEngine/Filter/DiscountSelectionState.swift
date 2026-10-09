import Foundation

/// δ_level 第 12 周重选的状态（阶段 4 Task 5，ModelEngine 2.6.0；规格 5.1「12 周后在 0.95–0.98 网格按一步预测对数似然重选
/// δ_level」、规格 14「第 12 周折扣因子重选」）。存在 `EngineSnapshot.discountSelection` 里，检查点与续跑天然正确。
///
/// - 收集期（`.collecting`）：每个重选键（`EngineParameters.FeatureModel.reselectedFeatureKeys`，八个首块为 `.level` 的键）
///   对网格里除 0.97 以外的三个 δ 各跑一个影子滤波器；主滤波器（0.97）的 ℓ 与贡献步数按同一口径另记。
/// - 选定日（首个打分日 + 84 天，第 6 步之后，`DiscountReselector`）：逐键判定，选中非 0.97 的就把那个影子的状态整体换入主滤波器；
///   随后丢弃影子与累计量，进入 `.selected`，此后主滤波器按 `chosen` 建模型（`EngineRunContext`）。
/// - 冷启动重置（连续缺失 > 60 天，`EngineSnapshot.resetColdStart`）：回到 `initial(filters:)`（已选 δ 清空、影子从当时的主滤波器
///   重新复制），新的首个打分日 + 84 天再选。
///
/// 趋势块（睡眠 RHR、VO2 max、步速）不重选：它们的折扣是阶段 2 裁定的 `trendDiscount`，不是规格的 δ_level；长期层 8 周检验的
/// 误报率（阶段 4 Task 1）是在固定 0.97 下校的，按人改趋势折扣会让那次回放失效。
public struct DiscountSelectionState: Sendable, Equatable, Codable {

    public enum Phase: String, Sendable, Codable {
        case collecting
        case selected
    }

    public var phase: Phase
    /// 每个重选键的影子，按 `levelDiscount` 升序；`.selected` 后为空。
    public var shadows: [FeatureKey: [ShadowFilter]]
    /// 主滤波器（0.97）燃烧期后的 Σ ln p，与影子同一口径；`.selected` 后为空。
    public var mainLogLikelihood: [FeatureKey: Double]
    /// 主滤波器 `logPredictiveDensity != nil` 的步数（含燃烧期）；`.selected` 后为空。
    public var mainContributingSteps: [FeatureKey: Int]
    /// 已选定的 δ_level；缺键 = 0.97（`EngineParameters.FeatureModel.levelDiscount`）。选定日写入全部重选键（含保持 0.97 的）。
    public var chosen: [FeatureKey: Double]
    /// 选定发生的行下标；收集期为 nil。
    public var selectedAtDay: Int?

    public init(
        phase: Phase,
        shadows: [FeatureKey: [ShadowFilter]],
        mainLogLikelihood: [FeatureKey: Double],
        mainContributingSteps: [FeatureKey: Int],
        chosen: [FeatureKey: Double],
        selectedAtDay: Int?
    ) {
        self.phase = phase
        self.shadows = shadows
        self.mainLogLikelihood = mainLogLikelihood
        self.mainContributingSteps = mainContributingSteps
        self.chosen = chosen
        self.selectedAtDay = selectedAtDay
    }

    /// 收集期初值：每个重选键三个影子（网格除 0.97，升序），状态整份复制自 `filters`（含计数与硬件更换倒计时），累计量为 0。
    /// `filters` 里缺的键（布局不符）不建影子。2.5.0 的快照 JSON 没有这个字段时按它解码（版本变化本来就会全量重放，只为「解得开」）。
    public static func initial(filters: [FeatureKey: FeatureFilterState]) -> DiscountSelectionState {
        typealias P = EngineParameters.FeatureModel
        var shadows: [FeatureKey: [ShadowFilter]] = [:]
        var logLikelihood: [FeatureKey: Double] = [:]
        var steps: [FeatureKey: Int] = [:]
        let shadowDiscounts = P.levelDiscountGridValues.filter { $0 != P.levelDiscount }
        for key in P.reselectedFeatureKeys {
            guard let state = filters[key] else { continue }
            shadows[key] = shadowDiscounts.map { ShadowFilter(levelDiscount: $0, state: state) }
            logLikelihood[key] = 0
            steps[key] = 0
        }
        return DiscountSelectionState(
            phase: .collecting, shadows: shadows, mainLogLikelihood: logLikelihood, mainContributingSteps: steps,
            chosen: [:], selectedAtDay: nil
        )
    }

    /// 该键主滤波器当前的 δ_level：已选定的取选定值，否则 0.97。只对首块为 `.level` 的键有意义（`FeatureModelSpecs.spec(for:profile:levelDiscount:)`
    /// 对趋势键不看它）。
    public func levelDiscount(for key: FeatureKey) -> Double {
        chosen[key] ?? EngineParameters.FeatureModel.levelDiscount
    }

    /// 收集期里计入主滤波器当天被采纳的一步（非重选键、或已选定时什么也不做）。
    mutating func recordMain(_ logPredictiveDensity: Double?, for key: FeatureKey) {
        guard phase == .collecting,
              var logLikelihood = mainLogLikelihood[key],
              var steps = mainContributingSteps[key] else { return }
        ShadowFilter.accumulate(logPredictiveDensity, logLikelihood: &logLikelihood, contributingSteps: &steps)
        mainLogLikelihood[key] = logLikelihood
        mainContributingSteps[key] = steps
    }

    /// 硬件更换（`EngineSnapshot.applyHardwareChange`）：影子与主滤波器一起置过程噪声倒计时。
    mutating func startHardwareChange(for keys: [FeatureKey], days: Int) {
        for key in keys {
            guard var list = shadows[key] else { continue }
            for index in list.indices {
                list[index].state.hardwareChangeDaysRemaining = days
            }
            shadows[key] = list
        }
    }
}
