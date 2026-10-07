import Foundation

/// 场景屏叠层第 5 档「首跑」（阶段 6 裁定 R-P6-24）：两句定性的话，不给进度与数字（无数字原则；回填只要几分钟）。
/// 不点名设备（附录 C 裁定 R-P6-36：夜间来源可以是 WHOOP，也可以只是 Apple Watch）。
public enum FirstRunStatus: Sendable, Equatable {
    /// 首次回填进行中（拉夜间数据、聚合健康数据、等全量重放）。
    case fetchingHistory
    /// 还没有快照，回填已完成（或不需要）、夜间来源已就绪：第一幅山坡要等明早的数据。
    case waitingForFirstScore
}
