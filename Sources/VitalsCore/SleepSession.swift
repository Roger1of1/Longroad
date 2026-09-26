import Foundation

/// 一段连续的睡眠（`SleepSessionBuilder.sessions` 按间隙把 asleep* 样本并成的段）。所有时长单位为秒。
public struct SleepSession: Sendable, Equatable, Codable {
    /// 段里第一条 asleep* 样本的开始（入睡）。
    public let start: Date
    /// 段里 asleep* 样本的最晚结束（起床）。
    public let end: Date
    /// 第一条 asleep* 样本的时区偏移（秒）：夜锚点日与周期时区都按它（与 WHOOP「按入睡时的 `timezone_offset`」同一约定）。
    public let timezoneOffset: TimeInterval
    /// 睡着的总时长：四种 asleep* 区间的并集长度（重叠只算一次），不含段内清醒。
    public let asleepTime: TimeInterval
    /// REM 区间并集的长度；段里没有任何分期样本（只有 `asleepUnspecified`）时为 nil，不是 0。
    public let remTime: TimeInterval?
    /// 深睡（Deep）区间并集的长度；同上。
    public let deepTime: TimeInterval?
    /// 段内（[`start`, `end`]）awake 区间并集的长度。
    public let awakeTime: TimeInterval
    /// 夜锚点日：`start − 12 h` 在 `timezoneOffset` 下的当地日，`yyyy-MM-dd`（与 `FeatureRow.nightAnchorDate` 同一约定）。
    public let anchorDay: String

    public init(
        start: Date, end: Date, timezoneOffset: TimeInterval, asleepTime: TimeInterval,
        remTime: TimeInterval?, deepTime: TimeInterval?, awakeTime: TimeInterval, anchorDay: String
    ) {
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.asleepTime = asleepTime
        self.remTime = remTime
        self.deepTime = deepTime
        self.awakeTime = awakeTime
        self.anchorDay = anchorDay
    }

    /// 段是否带分期（REM / 深睡有值）。
    public var isStaged: Bool { remTime != nil }
}
