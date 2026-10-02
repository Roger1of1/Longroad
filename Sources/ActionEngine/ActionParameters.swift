import Foundation

/// 一条决定的动作参数（规格 8.2 参数列）。只有被选中的那条动作的参数非 nil；D、E、W 没有参数。
public struct ActionParameters: Sendable, Equatable, Codable {
    /// A 的 N：走多少分钟，5 的倍数，[15, 45]。
    public let walkMinutes: Int?
    /// B 的 X：当地钟点的分钟数（0 = 00:00），30 的倍数，[0, 1440)。TRAVEL 期间即目的地钟点。
    public let bedtimeMinuteOfDay: Int?
    /// C 的 M：提前多少分钟上床（`actions-v1`：多睡多少分钟），10 的倍数，[30, 90]。
    public let extraSleepMinutes: Int?
    /// C 的钟点（`actions-v2`，阶段 7 Task 27）：60 日环形中位入睡 − M 的当地钟点分钟，[0, 1440)；窗内主睡眠不足 14 夜为 nil
    ///（C 照出，采纳判不出）。`actions-v1` 的决定没有这个键。
    public let extraSleepBedtimeMinuteOfDay: Int?

    public init(
        walkMinutes: Int? = nil, bedtimeMinuteOfDay: Int? = nil, extraSleepMinutes: Int? = nil, extraSleepBedtimeMinuteOfDay: Int? = nil
    ) {
        self.walkMinutes = walkMinutes
        self.bedtimeMinuteOfDay = bedtimeMinuteOfDay
        self.extraSleepMinutes = extraSleepMinutes
        self.extraSleepBedtimeMinuteOfDay = extraSleepBedtimeMinuteOfDay
    }

    /// 没有参数（D、E、W）。
    public static let none = ActionParameters()
}
