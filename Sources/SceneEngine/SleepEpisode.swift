import Foundation

/// 一段睡眠（主睡眠或小睡；规格 10.3「按 WHOOP sleep 记录的每一段清醒 / 睡眠（含小睡，小睡按睡眠段衰减）」）。
/// 只带时间区间：Process S 的递推对主睡眠与小睡一视同仁，都按睡眠段衰减。
public struct SleepEpisode: Sendable, Equatable, Codable {
    public let start: Date
    public let end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }
}
