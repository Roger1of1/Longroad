import Foundation

/// 代际闸（`PipelineGate.admit`）对一次进入的答复。
enum PipelineAdmission: Sendable {
    /// 放行：拿着通行证跑，跑完交还。
    case pass(PipelinePass)
    /// 本代已被更新的一代取代（R-A27）：不跑。
    case superseded
    /// 准入拒绝（阶段 5：权益锁定，或数据删除进行中）：不跑，等准入恢复后的下一个触发。
    case paused
    /// 本机维护（备份 / journal 导入，裁定 R-P5-B15）登记着：不跑。维护独占，结束之后组合根自己走一次触发 2。
    case maintenance
}
