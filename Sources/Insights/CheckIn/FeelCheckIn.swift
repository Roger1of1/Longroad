import Foundation

/// 一次「现在感觉怎样」（B4；R-P7-40）：1–5，可选同一张卡的精力 1–5。
public struct FeelCheckIn: Sendable, Equatable, Codable {
    /// `feel.<秒>`。
    public let id: String
    public let recordedAt: Date
    public let timezoneOffset: TimeInterval
    public let slot: CheckInSlot
    /// 1…5。
    public let feel: Int
    /// 1…5，可选。
    public let energy: Int?
    public let entry: CheckInEntry

    public init(id: String, recordedAt: Date, timezoneOffset: TimeInterval, slot: CheckInSlot, feel: Int, energy: Int?, entry: CheckInEntry) {
        self.id = id
        self.recordedAt = recordedAt
        self.timezoneOffset = timezoneOffset
        self.slot = slot
        self.feel = feel
        self.energy = energy
        self.entry = entry
    }
}
