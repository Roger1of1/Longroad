import Foundation

/// 周报的「一件事」候选（规格 8.2 的周动作）。ActionEngine（规格第 8 节，本计划范围外）以后给；现在恒 nil，只留入口。
public struct WeeklyActionCandidate: Sendable, Equatable, Codable {
    public let actionID: String
    public let text: String

    public init(actionID: String, text: String) {
        self.actionID = actionID
        self.text = text
    }
}
