import Foundation

/// 一条决定的动作参数（规格 8.2 参数列）。只有被选中的那条动作的参数非 nil；D、E、W 没有参数。
public struct ActionParameters: Sendable, Equatable, Codable {
    /// A 的 N：走多少分钟，5 的倍数，[15, 45]。
    public let walkMinutes: Int?
    /// B 的 X：当地钟点的分钟数（0 = 00:00），30 的倍数，[0, 1440)。TRAVEL 期间即目的地钟点。
    public let bedtimeMinuteOfDay: Int?
    /// C 的 M：多睡多少分钟，10 的倍数，[30, 90]。
    public let extraSleepMinutes: Int?

    public init(walkMinutes: Int? = nil, bedtimeMinuteOfDay: Int? = nil, extraSleepMinutes: Int? = nil) {
        self.walkMinutes = walkMinutes
        self.bedtimeMinuteOfDay = bedtimeMinuteOfDay
        self.extraSleepMinutes = extraSleepMinutes
    }

    /// 没有参数（D、E、W）。
    public static let none = ActionParameters()
}
