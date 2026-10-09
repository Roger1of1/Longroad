import Foundation

/// 一次 `BackfillService.run(engine:)` 的结果。
public enum BackfillRunResult: Sendable, Equatable {
    /// 库里已有覆盖回填窗的历史（换机导入过），不回填。
    case notNeeded
    /// 早已完成，本次什么也没做。
    case alreadyCompleted
    /// 本次完成；摘要与落进事件表的是同一份。
    case completed(BackfillEvent)
    /// 还没完成，下次触发接着做；此刻的进度（`issue` 说明停在哪、为什么）。
    case inProgress(BackfillProgress)
    /// 读写进度行失败（库故障），下次触发重试。
    case failed(String)
    /// 回填早已完成（或不需要），本次修订了库里的旧日聚合并全量重放（`BackfillService` 类型注释「日聚合修订」）：
    /// `windows` = 按现行白天窗口径（2026-09-24 的 18 h 上限）重拉且有变化的条数，`restingHeartRates` = 窗内缺日间静息心率、
    /// 补拉后有变化的条数（阶段 4 收口），`appleSources` = 按现行来源分类（实地核对 1）重读后有变化的条数。都只数这一次修订完成的
    /// 那几项（早已做过的记 0）。补充字段重读（第 4 项）不计数，单独改了它不返回本结果。只在确有变化、且重放做完时返回。
    case revisedDailies(windows: Int, restingHeartRates: Int, appleSources: Int = 0)

    /// 本次完成且改变了历史（或修订改了旧日聚合）：触发中枢要按 `.backfill` 重结算当天一次（`TriggerHub.continueBackfill`），
    /// 让今天的年龄、状态项用上回填后的历史，而不是等明天。
    public var requiresResettlement: Bool {
        switch self {
        case .completed(let event): event.historyChanged
        case .revisedDailies(let windows, let restingHeartRates, let appleSources): windows + restingHeartRates + appleSources > 0
        case .notNeeded, .alreadyCompleted, .inProgress, .failed: false
        }
    }
}
