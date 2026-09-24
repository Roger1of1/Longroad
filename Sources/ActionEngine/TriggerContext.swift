import Foundation

/// 当天判定所需的逐日输入之外的上下文（Task 16 从 `EngineService`、档案与校准状态组装）。
public struct TriggerContext: Sendable, Equatable {
    /// 用户年龄（岁，整年量化，与 `AgeService` 同一值）：步数当量 ≥ 60 岁平移、N 的目标步数。
    public let ageYears: Double
    /// 首个打分日起的天数（`dayIndex − EngineService.firstScoredDayIndex`），与 `ActiveLayers` 同一钟。
    public let daysSinceFirstScored: Int
    /// 累计打分夜数：N 的「第 90 夜」门（R-A7）。
    public let scoredNights: Int
    /// 有 ln rMSSD 观测的夜数：D 的冷启动门（规格 8.4「约 19 有效夜」）。
    public let hrvNights: Int
    /// 派生触发阈值（规格值或 Task 15 的校准值）。
    public let thresholds: TriggerThresholds
    /// 被 R3 事后改标 TRANSIENT_IMMUNE 的 `dayIndex`（`EngineService.currentRelabels()`）：这些夜的红不算急性激活（R-A16）。
    public let revisedTransientDays: Set<Int>

    public init(
        ageYears: Double,
        daysSinceFirstScored: Int,
        scoredNights: Int,
        hrvNights: Int,
        thresholds: TriggerThresholds,
        revisedTransientDays: Set<Int>
    ) {
        self.ageYears = ageYears
        self.daysSinceFirstScored = daysSinceFirstScored
        self.scoredNights = scoredNights
        self.hrvNights = hrvNights
        self.thresholds = thresholds
        self.revisedTransientDays = revisedTransientDays
    }
}
