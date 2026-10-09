import Foundation

/// 本机维护（`PipelineGate.performLocalMaintenance`，裁定 R-P5-B15）没有做的原因。维护一步也没动（维护体没有开始）。
public enum PipelineMaintenanceRefusal: Error, Sendable, Equatable {
    /// 有数据删除没做完（墓碑在）：导入会被删除抹掉、或与删除交错写回，拒绝；删完之后再导入。
    case erasurePending
    /// 在飞的流水线在上限（闸的 `handoverTimeout`）内没有交还通行证（WHOOP 或 HealthKit 挂住）：维护不与它们重叠，拒绝；稍后再试。
    case pipelinesBusy
}
