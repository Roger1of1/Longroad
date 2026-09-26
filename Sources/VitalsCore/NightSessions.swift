import Foundation

/// 一个夜锚点日的主睡眠与归到它所在周期的小睡（`SleepSessionBuilder.nights`）。
public struct NightSessions: Sendable, Equatable, Codable {
    /// 主睡眠的夜锚点日（`yyyy-MM-dd`）。
    public let anchorDay: String
    public let main: SleepSession
    /// 主睡眠开始之后、下一个主睡眠开始之前的小睡（≥ 1 h），按开始时刻升序。
    public let naps: [SleepSession]

    public init(anchorDay: String, main: SleepSession, naps: [SleepSession]) {
        self.anchorDay = anchorDay
        self.main = main
        self.naps = naps
    }
}
