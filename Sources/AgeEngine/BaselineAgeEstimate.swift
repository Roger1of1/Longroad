import Foundation

/// 一次周更的基准年龄估计（规格 6.4）：中心 Δ、区间、带滞后的显示整数、各项贡献。
/// Task 11 把它写进结算并落 `"ageWeekly"` 事件；`AgeLineFormatter` 用它出年龄行。
public struct BaselineAgeEstimate: Sendable, Equatable, Codable {
    /// 中心值 Δ_base（b 0.09、r mid、已收缩与 ±10 截断）。
    public let delta: Double
    public let interval: AgeInterval
    /// 滞后后的显示整数；nil = 校准中。
    public let displayedDelta: Int?
    public let isCalibrating: Bool
    /// 固定 `AgeMetric.allCases` 顺序；灰项（缺失 / stale）`isGreyed`。
    public let contributions: [MetricContribution]
    /// 本次周更的 ISO 周序号（由调用方传入）。
    public let weekIndex: Int

    public init(
        delta: Double,
        interval: AgeInterval,
        displayedDelta: Int?,
        isCalibrating: Bool,
        contributions: [MetricContribution],
        weekIndex: Int
    ) {
        precondition(delta.isFinite, "delta 必须是有限数")
        self.delta = delta
        self.interval = interval
        self.displayedDelta = displayedDelta
        self.isCalibrating = isCalibrating
        self.contributions = contributions
        self.weekIndex = weekIndex
    }
}
