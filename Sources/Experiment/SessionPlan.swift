import Foundation
import FocusSession

/// 一场会话的实验计划（`ExperimentPlanner.plan`）：每对节奏喂给 `FocusSessionMachine.plannedSegments(kind:start:rhythms:)`，
/// 单元在会话开始时写库（Task 8），`experimentTag` 写进 `FocusSessionState.experimentArm`。
public struct SessionPlan: Sendable, Equatable {
    /// 每对（读段 + 走动段）一个节奏，恒为 `ExperimentConstants.pairsPerSession` 个；段表用得上几对算几对。
    public let rhythms: [Rhythm]
    /// 每个预排读段一个单元（含兜底截断的末段）；运动会话为空。
    public let units: [ExperimentUnit]
    /// 有任一因子随机化时 = `Experiment.protocolTag`；否则 nil。
    public let experimentTag: String?

    public init(rhythms: [Rhythm], units: [ExperimentUnit], experimentTag: String?) {
        self.rhythms = rhythms
        self.units = units
        self.experimentTag = experimentTag
    }
}
