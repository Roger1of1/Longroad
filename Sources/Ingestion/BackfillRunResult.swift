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
    /// 回填早已完成（或不需要），本次按现行白天窗口径（2026-09-24 的 18 h 上限）重拉了这么多条旧口径的日聚合并全量重放
    ///（`BackfillService` 类型注释「白天窗口径修订」）。只在确有变化、且重放做完时返回。
    case revisedDailyWindows(Int)

    /// 本次完成且改变了历史（或修订改了旧日聚合）：触发中枢要按 `.backfill` 重结算当天一次（`TriggerHub.continueBackfill`），
    /// 让今天的年龄、状态项用上回填后的历史，而不是等明天。
    public var requiresResettlement: Bool {
        switch self {
        case .completed(let event): event.historyChanged
        case .revisedDailyWindows(let count): count > 0
        case .notNeeded, .alreadyCompleted, .inProgress, .failed: false
        }
    }
}
