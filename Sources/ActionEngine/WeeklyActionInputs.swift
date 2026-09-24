import Foundation
import ModelEngine

/// 一周的周动作输入（Task 16 在每次周报重算时组装；规格 8.2 W、8.4、8.1 禁忌）。
public struct WeeklyActionInputs: Sendable, Equatable {
    /// 周序号（与周报 id 同一个 `weekIndex`）。
    public let weekIndex: Int
    /// 周报送达时刻（周日 20:00 当地）。
    public let deliverAt: Date
    /// 按 `deliverAt` 算的首个打分日起天数（与 `ActiveLayers` 同一钟）：VO2 过期来源第 84 天开放。
    public let daysSinceFirstScored: Int
    /// 长期层是否启用（第 27 周）：长期层来源的开放点。
    public let longTermActive: Bool
    /// (deliverAt − 28 d, deliverAt] 内长期层的有氧恶化发现（VO2 max / 步速且未好转，按 `FeatureKey.allCases` 序；
    /// `ActionConstants.Weekly.aerobicDeclineLookbackDays`）。
    public let aerobicDeclines: [FeatureKey]
    /// 最近一个合格 VO2 max 样本的时刻（合格口径同 `AgeInputsBuilder.qualifiedVO2Samples`）；从没有为 nil。
    public let lastQualifiedVO2At: Date?
    /// 送达时急性是否激活（R-A16，与日选择同一判定）。
    public let acuteActive: Bool

    public init(
        weekIndex: Int,
        deliverAt: Date,
        daysSinceFirstScored: Int,
        longTermActive: Bool,
        aerobicDeclines: [FeatureKey],
        lastQualifiedVO2At: Date?,
        acuteActive: Bool
    ) {
        self.weekIndex = weekIndex
        self.deliverAt = deliverAt
        self.daysSinceFirstScored = daysSinceFirstScored
        self.longTermActive = longTermActive
        self.aerobicDeclines = aerobicDeclines
        self.lastQualifiedVO2At = lastQualifiedVO2At
        self.acuteActive = acuteActive
    }
}
