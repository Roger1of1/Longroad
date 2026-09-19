import Foundation

/// 行为层的一条发现。规格 7.3：不推送，只供动作引擎与长期页，进周报。
public struct BehaviorFinding: Sendable, Equatable, Codable {
    /// 通道。`.steps` = 步数周均值；`.sleepOnsetShift` = 睡眠中点周内 SD（`FeatureKey` 没有单独的中点 SD case，R-13-1）。
    public let key: FeatureKey
    /// 每周（每个保留下来的周序）的斜率，单位同 `WeeklyMean.value`。
    public let slopePerWeek: Double
    /// P(斜率朝坏方向)。对 `BehaviorTrendTest.isDeclineAdverse(for:) == true` 的键（如步数）是 P(slope < 0)；
    /// 对 `false` 的键（如睡眠中点 SD，上升为坏）是 P(slope > 0)。字段名沿用契约，语义按此（R-13-2）。
    public let probabilityDeclining: Double
    /// `slopePerWeek × (weeks − 1)`，带符号。
    public let cumulativeChange: Double
    /// 参与回归的周数（≥ `EngineParameters.Behavior.minimumWeeks`，≤ `windowWeeks`）。
    public let weeks: Int

    public init(key: FeatureKey, slopePerWeek: Double, probabilityDeclining: Double, cumulativeChange: Double, weeks: Int) {
        self.key = key
        self.slopePerWeek = slopePerWeek
        self.probabilityDeclining = probabilityDeclining
        self.cumulativeChange = cumulativeChange
        self.weeks = weeks
    }
}
