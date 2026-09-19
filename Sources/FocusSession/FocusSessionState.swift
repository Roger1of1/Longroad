import Foundation
import VitalsCore

/// 一段专注会话的状态（规格 10.5「记录」）：纯值，由 `FocusSessionMachine` 创建与推进，Task 10 落库、Task 12 持有。
///
/// `plannedSegments` 在开始时一次算到兜底时刻（读段 / 走动段交替，或单个运动段），之后不变；实际发生的段由
/// `FocusSessionMachine.completedSegments(_:until:)` 按 `end` 截断得到。`end` / `endReason` 只由 `FocusSessionMachine.end`
/// 一起写；`cost` 在结束后由成本计算填入（`FocusEvent.costComputed`）；`selfRating` 缺席不影响任何量。
public struct FocusSessionState: Sendable, Equatable, Codable, Hashable {
    public let id: UUID
    public let kind: FocusKind
    public let start: Date
    /// 会话采用的节奏（读书专注；运动专注也记，不用）。
    public let rhythm: Rhythm
    /// 开始时的今晨状态档；nil = 状态档缺失（节奏按 Steady）。
    public let statusTier: StatusTier?
    /// 开始时一次算到兜底时刻的段表。
    public let plannedSegments: [Segment]

    public var end: Date?
    public var endReason: EndReason?
    public var selfRating: SelfRating?
    /// 规格 9.2 实验臂（阶段 4 填）；阶段 3 为 nil。
    public var experimentArm: String?
    /// 结束后算出的成本四量；结束前 nil。
    public var cost: FocusCost?

    public init(
        id: UUID,
        kind: FocusKind,
        start: Date,
        rhythm: Rhythm,
        statusTier: StatusTier?,
        plannedSegments: [Segment],
        end: Date? = nil,
        endReason: EndReason? = nil,
        selfRating: SelfRating? = nil,
        experimentArm: String? = nil,
        cost: FocusCost? = nil
    ) {
        self.id = id
        self.kind = kind
        self.start = start
        self.rhythm = rhythm
        self.statusTier = statusTier
        self.plannedSegments = plannedSegments
        self.end = end
        self.endReason = endReason
        self.selfRating = selfRating
        self.experimentArm = experimentArm
        self.cost = cost
    }

    /// 兜底时刻：start + 3 h（读书）/ 4 h（运动）。
    public var timeoutDate: Date {
        start.addingTimeInterval(kind.timeout)
    }

    /// 已结束（`end` 已写）。
    public var isEnded: Bool { end != nil }
}
