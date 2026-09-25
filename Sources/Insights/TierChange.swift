import Foundation
import VitalsCore

/// 与前一个可评估日不同时的档位变化：从哪一档到哪一档、新档已持续了几个可评估日（计划第 4.2 节）。
public struct TierChange: Sendable, Equatable, Codable {
    public let from: StatusTier
    public let to: StatusTier
    /// 新档至今持续的可评估日数（变化当天为 1）。
    public let evaluableDaysHeld: Int

    public init(from: StatusTier, to: StatusTier, evaluableDaysHeld: Int) {
        self.from = from
        self.to = to
        self.evaluableDaysHeld = evaluableDaysHeld
    }
}
