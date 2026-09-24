import Foundation

/// 派生触发（规格 8.1 触发 2、3）的两个阈值。可校准：规格 8.1「派生触发的健康期触发率目标 ≤ 1 次 / 30 天，用用户自身前 60 天
/// 数据回放校准」，由 Task 15 的校准器在网格上改它们；其余触发源的阈值不校准（在 `ActionConstants.Triggers`）。
public struct TriggerThresholds: Sendable, Equatable, Codable {
    /// θ₂：昨日行为项表岁当量阈（规格 1.5；表口径，裁定 R-A1）。
    public var behaviorAgeYears: Double
    /// m₃：微生命 7 日均值低于 60 日中位的幅度（规格 1.0 微生命）。
    public var microlifeMargin: Double

    public init(behaviorAgeYears: Double, microlifeMargin: Double) {
        self.behaviorAgeYears = behaviorAgeYears
        self.microlifeMargin = microlifeMargin
    }

    /// 规格值（校准前）。
    public static let spec = TriggerThresholds(
        behaviorAgeYears: ActionConstants.Triggers.behaviorAgeYears,
        microlifeMargin: ActionConstants.Triggers.microlifeMargin
    )
}
