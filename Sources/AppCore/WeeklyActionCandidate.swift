import Foundation

/// 周报的「一件事」候选（规格 8.2 的周动作）：`ActionService.weeklyCandidate` 给（阶段 4b Task 16），`actionID` = "W"。
public struct WeeklyActionCandidate: Sendable, Equatable, Codable {
    public let actionID: String
    public let text: String

    public init(actionID: String, text: String) {
        self.actionID = actionID
        self.text = text
    }
}
