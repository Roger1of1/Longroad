import Foundation

/// 一次**实际送出**的 W（带 W 的周报已送达；Task 16 从 `notificationSent` 取）：周冷却与措辞轮换只数这些（R-A12）。
public struct IssuedWeeklyAction: Sendable, Equatable, Codable {
    public let weekIndex: Int
    public let variant: Int

    public init(weekIndex: Int, variant: Int) {
        self.weekIndex = weekIndex
        self.variant = variant
    }
}
