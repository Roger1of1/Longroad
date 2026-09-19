import Foundation

/// 一天的微生命结算结果（规格 6.6）。持久化进 `DailySettlement`（Task 10/11），故 Codable。
///
/// - `value`：中心值 = −k × Δ(r mid, b 0.09)，已截断 ±5。
/// - `lower` / `upper`：不确定性区间 = r 低/高集合 × b ∈ {0.085, 0.10} 四角各算一次 × (−k) 后取 [min, max]，再截断 ±5；总包含 `value`。
/// - `sleepComponent` / `stepsComponent`：各自 = −k × r·w·years（中心集合，未截断），缺失项为 0。
/// - `isEvaluable`：TRAVEL 日为 false——数值照算，但不计入 28 天滚动均值（不记负、不补零）。
/// - `isPartial`：步数或睡眠缺失（PENDING_SCORE / UNSCORABLE 时行为项照常结算并标「部分」）。
public struct DailyMicrolives: Sendable, Equatable, Codable {
    public let value: Double
    public let lower: Double
    public let upper: Double
    public let sleepComponent: Double
    public let stepsComponent: Double
    public let isEvaluable: Bool
    public let isPartial: Bool

    public init(
        value: Double, lower: Double, upper: Double,
        sleepComponent: Double, stepsComponent: Double,
        isEvaluable: Bool, isPartial: Bool
    ) {
        precondition(lower <= upper, "区间必须 lower ≤ upper")
        self.value = value
        self.lower = lower
        self.upper = upper
        self.sleepComponent = sleepComponent
        self.stepsComponent = stepsComponent
        self.isEvaluable = isEvaluable
        self.isPartial = isPartial
    }
}
