import Foundation
import ModelEngine

/// 急性推送决定看的一夜：`engineRun` 事件（`DailyEngineOutput`）里与推送有关的几项（阶段 4 Task 12；协调器只解这几个键）。
public struct AcuteNight: Sendable, Equatable, Codable {
    public let cycleID: String
    /// 绝对行下标（`DailyEngineOutput.dayIndex`）：事件分段按它数天。
    public let dayIndex: Int
    /// 确认层红（`cusumIsRed`，已过次要通道门）。
    public let isRed: Bool
    /// 确认层统计量（红色当夜是清零前的值）。
    public let statistic: Double
    /// 当夜生效阈值 h × R0 倍数（`cusumThreshold`）；确认层未激活或阶段 4 之前的事件为 nil。
    public let threshold: Double?
    /// 当夜有效标签（`ContextLabel.rawValue`，升序）。
    public let labels: [String]
    /// The night's lagged-baseline z of the overnight respiratory rate and of skin temperature (`DailyEngineOutput.baselineZ`);
    /// nil when the channel had no z that night. Read only to name the secondary channel the gate saw (decision 12, F4).
    public let respiratoryZ: Double?
    public let skinTempZ: Double?
    /// The acute layer's verdict that night (`DailyEngineOutput.acute`): a hot night's skin temperature is no gate evidence
    /// (spec 7.1 R4). nil when the night was built without it.
    public let verdict: AcuteVerdict?

    public init(
        cycleID: String, dayIndex: Int, isRed: Bool, statistic: Double, threshold: Double?, labels: [String],
        respiratoryZ: Double? = nil, skinTempZ: Double? = nil, verdict: AcuteVerdict? = nil
    ) {
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.isRed = isRed
        self.statistic = statistic
        self.threshold = threshold
        self.labels = labels
        self.respiratoryZ = respiratoryZ
        self.skinTempZ = skinTempZ
        self.verdict = verdict
    }
}
