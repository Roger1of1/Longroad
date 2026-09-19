import Foundation

/// 规格 5.3 的当日协变量，加上规格 5.1 行为特征用的工作日二值项与女性用户的月经周期相位。
/// 由 `CovariateBuilder.regressors(rows:at:profile:)` 产出，`FeatureFilter`（Task 6）消费。
/// 不是引擎状态，不需要 `Codable`。
public struct Regressors: Sendable, Equatable {
    /// `[z(strain_{t−1}), z(TST_t), bedtimeShift_t]`（R-5-1）。
    /// 三项任一缺失时整个数组为 nil（不会出现长度不足 3 的数组，也不会用 0 填缺失项）；
    /// 有回归块的特征（lnRMSSD、sleepRHR）由 Task 6 按 `UpdateMask.none` 处理（R-6-1）。
    public let values: [Double]?
    /// 工作日 1 / 非工作日 0，总能算出。周一至周五 = 1；这是回归的二值项，不是规格 5.2 的 WEEKEND 标签。
    public let indicator: Double
    /// 月经周期相位（弧度，[0, 2π)）。`profile.sex == .female` 时非 nil（R-5-3）：有 `MenstrualAnchor` 时来自锚点
    ///（锚点没覆盖到的夜为 nil），否则 `menstrualCycleLengthDays` 为有限正数时按 dayIndex 占位。
    public let phase: Double?

    public init(values: [Double]?, indicator: Double, phase: Double?) {
        self.values = values
        self.indicator = indicator
        self.phase = phase
    }
}
