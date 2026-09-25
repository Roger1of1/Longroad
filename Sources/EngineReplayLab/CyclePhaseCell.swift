import Foundation

/// V 表的一格：记录状态 × 真实相位（阶段 7 Task 1）。
public struct CyclePhaseCell: Sendable, Hashable, Comparable {
    public let status: CycleRecordStatus
    public let phase: CyclePhase

    public init(status: CycleRecordStatus, phase: CyclePhase) {
        self.status = status
        self.phase = phase
    }

    public static func < (lhs: CyclePhaseCell, rhs: CyclePhaseCell) -> Bool {
        (lhs.status, lhs.phase) < (rhs.status, rhs.phase)
    }

    public var title: String {
        status == .male ? status.title : "\(status.title)·\(phase.title)"
    }
}
