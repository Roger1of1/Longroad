import Foundation

/// 一条被挡下的候选：动作、使它成立的第一个源（`TriggerSource.allCases` 序）、挡住它的原因。
public struct BlockedCandidate: Sendable, Equatable, Codable {
    public let action: ActionID
    public let source: TriggerSource
    public let reason: BlockReason

    public init(action: ActionID, source: TriggerSource, reason: BlockReason) {
        self.action = action
        self.source = source
        self.reason = reason
    }
}
