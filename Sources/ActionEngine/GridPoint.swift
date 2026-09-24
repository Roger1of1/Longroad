import Foundation

/// 校准网格上的一个点：某派生触发在某阈值下、首 60 天里的上升沿数与可评估计数日数（审计用，随 `TriggerCalibrationRun` 落事件）。
public struct GridPoint: Sendable, Equatable, Codable {
    /// `behaviorAge`（θ₂）或 `microlifeDip`（m₃）。
    public let source: TriggerSource
    /// 阈值（θ₂ 为岁，m₃ 为微生命）。
    public let value: Double
    /// 计数日序列上的上升沿数（`TriggerCalibrator.episodes`）。
    public let episodes: Int
    /// 该触发可评估的计数日数：有 `ActionDay`、不带暂停标签、非急性激活、该触发的输入齐且判得出（与阈值无关）。
    public let countedDays: Int

    public init(source: TriggerSource, value: Double, episodes: Int, countedDays: Int) {
        self.source = source
        self.value = value
        self.episodes = episodes
        self.countedDays = countedDays
    }

    /// 率 = 上升沿 × 30 / 计数日 ≤ 1（规格 8.1「≤ 1 次 / 30 天」），按整数比较：上升沿 × 30 ≤ 1 × 计数日。
    /// 计数日够不够另判（`ActionConstants.Calibration.minimumCountedDays`）。
    var meetsTarget: Bool {
        typealias C = ActionConstants.Calibration
        return episodes * C.targetPeriodDays <= C.targetEpisodesPerPeriod * countedDays
    }
}
