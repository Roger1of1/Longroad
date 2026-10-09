import Foundation

/// 急性推送决定看的一夜：`engineRun` 事件（`DailyEngineOutput`）里与推送有关的几项（阶段 4 Task 12；协调器只解这几个键）。
public struct AcuteNight: Sendable, Equatable, Codable {
    public let cycleID: String
    /// 绝对行下标（`DailyEngineOutput.dayIndex`）：事件分段与升级窗按它数天。
    public let dayIndex: Int
    /// 确认层红（`cusumIsRed`，已过次要通道门）。
    public let isRed: Bool
    /// 确认层统计量（红色当夜是清零前的值）。
    public let statistic: Double
    /// 当夜生效阈值 h × R0 倍数（`cusumThreshold`）；确认层未激活或阶段 4 之前的事件为 nil。
    public let threshold: Double?
    /// 当夜有效标签（`ContextLabel.rawValue`，升序）。
    public let labels: [String]

    public init(cycleID: String, dayIndex: Int, isRed: Bool, statistic: Double, threshold: Double?, labels: [String]) {
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.isRed = isRed
        self.statistic = statistic
        self.threshold = threshold
        self.labels = labels
    }
}
