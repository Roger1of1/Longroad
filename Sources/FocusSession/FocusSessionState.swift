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
    /// 会话开始时的第一对节奏（读书专注；运动专注也记，不用）：记录列 `readingMinutes` / `walkingMinutes` 存它。
    /// 做实验时每对可以不同，完整的每对节奏看 `pairRhythms`（由段表反推，3.2.0）。
    public let rhythm: Rhythm
    /// 开始时的今晨状态档；nil = 状态档缺失（节奏按 Steady）。
    public let statusTier: StatusTier?
    /// 开始时一次算到兜底时刻的段表。
    public let plannedSegments: [Segment]

    public var end: Date?
    public var endReason: EndReason?
    public var selfRating: SelfRating?
    /// 规格 9.2 实验的协议标签（`Experiment.protocolTag`，有因子随机化的会话在开始时写入）；不做实验为 nil。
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

    /// 每对（读段 + 紧随的走动段）的节奏，由预排段表 `plannedSegments` 反推（3.2.0；规格 9.2 每对节奏）。
    ///
    /// - 只看预排段表、不看 `end`：本人提前结束截短的段按预排值，结束前后、重启恢复（记录列只存段表）后都不变。
    /// - 一对 = 一个读段加紧随其后的走动段，两段都在段表里才成对；段长是整分钟（段表的边界都在「起点 + 整分钟」上）。
    ///   兜底截断的末对按段表里截断后的长度记（走动段被 3 小时截短时记截短后的分钟数，与那一刻真正要走的一致）；
    ///   读段直抵兜底、后面没有走动段的末段不成对、不出——它原本分到多长从段表反推不出（实验单元的
    ///  `assignedReadingMinutes` 记着）。运动会话为空。
    public var pairRhythms: [Rhythm] {
        var rhythms: [Rhythm] = []
        var index = plannedSegments.startIndex
        while index + 1 < plannedSegments.endIndex {
            let reading = plannedSegments[index]
            let walking = plannedSegments[index + 1]
            guard reading.kind == .reading, walking.kind == .walking else {
                index += 1
                continue
            }
            rhythms.append(Rhythm(readingMinutes: Self.wholeMinutes(reading), walkingMinutes: Self.wholeMinutes(walking)))
            index += 2
        }
        return rhythms
    }

    /// 段长取整分钟，至少 1（`Rhythm` 的约束；预排段长恒为正整数分钟，取整只防手工构造的段表）。
    private static func wholeMinutes(_ segment: Segment) -> Int {
        max(1, Int(segment.minutes.rounded()))
    }
}
