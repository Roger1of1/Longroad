import Foundation

/// 某一时刻会话所处的相（`FocusSessionMachine.phase(of:at:)` 的结果）：落在哪个预排段，或已结束。
public enum FocusPhase: Sendable, Equatable, Hashable {
    /// 读段：`segment` 是所在预排段，`index` 是它在 `plannedSegments` 里的下标。
    case reading(segment: Segment, index: Int)
    /// 走动段。
    case walking(segment: Segment, index: Int)
    /// 运动会话进行中，`since` = 会话开始。
    case exercising(since: Date)
    /// 已结束；`now ≥ 兜底时刻` 而尚未落库时也给 `.ended(.timeout)`，调用方据此落库。
    case ended(reason: EndReason)

    public var isEnded: Bool {
        if case .ended = self { return true }
        return false
    }
}
