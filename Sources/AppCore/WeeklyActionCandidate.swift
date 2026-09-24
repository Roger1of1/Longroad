import Foundation

/// 周报的「一件事」候选（规格 8.2 的周动作）：`ActionService.weeklyCandidate` 给（阶段 4b Task 16），`actionID` = "W"。
/// 语言中立（阶段 5 copy-en，裁定 R-P5-A5）：只带措辞序号，文字在通知渲染时按语言给出（`NotificationCopy`）。
public struct WeeklyActionCandidate: Sendable, Equatable, Codable {
    public let actionID: String
    public let variant: Int

    public init(actionID: String, variant: Int) {
        self.actionID = actionID
        self.variant = variant
    }
}
