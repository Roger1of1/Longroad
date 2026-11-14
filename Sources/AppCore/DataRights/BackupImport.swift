import Foundation
import Ingestion
import os
import Storage

/// 加密备份的导入（设置页「导入备份」；规格 11.1）——解密之后的全部写入，**整段持有一张本机维护通行证**
///（`PipelineGate.performLocalMaintenance`，阶段 5 收尾，裁定 R-P5-B15）：
///
/// 表（`importEnvelope`，按键合并）→ App Group 那一段写回（`AppStateBackup.restore`；表导入抛错时一项都没动；「查过历史报告的版本」记号
/// 随之清掉，`AppCoreConstants.Reports.historyCheckedDefaultsKey`）→ 组合根按写回后的
/// 状态重建引擎一侧（`adoptRestoredState`：偏好与档案项的内存副本、种子或档案项变了就重建，会签发新的一代）→ 整段重放（`ImportReplay`，
/// 用**重建之后**的引擎，`engine` 此刻才取）。
///
/// 为什么要维护通行证：这几步原先在闸外。后台刷新的结算、引擎的续跑与它交错时，两边交替写引擎快照、检查点与 `engineRun` 事件（同一代
/// 的通行证互不排斥，挡不住）；删除进行中时导入照写，删除的排空不等它，删完再写回。维护独占：等在飞的流水线交还才开始、进行中不放行
/// 任何流水线、删除的排空等它做完、墓碑在时一步不做（`PipelineMaintenanceRefusal`）。**权益锁定不拦**：导入是本人的本机操作、从不调
/// WHOOP；锁定时照写照重放，只是之后的结算与场景刷新照旧被准入挡住（没有呈现），解锁时引擎状态已与未锁定时导入的逐字节相同。
///
/// 维护结束之后的那次触发 2（结算、场景刷新、回填）由调用方另起（它要进闸，不能在维护里跑）。
public enum BackupImport {
    private static let logger = Logger(subsystem: "com.longroad.app", category: "backup")

    /// 见类型注释。拒绝时（删除进行中、在飞的流水线挂住）什么都没写，抛 `PipelineMaintenanceRefusal`；表导入的错误原样抛出。
    /// 给医生 / 教练的导出文件（`WellnessExportFile`）不是备份：抛 `WellnessExportFile.NotABackup`，什么都没写。
    /// 重放失败不让整次导入失败（`ImportReplay` 自己退回删快照；连删快照也失败只记日志）。
    ///
    /// `job` (research BG-2, 1 November 2026): the run that keeps the import going after the person leaves the app (`DataJobRun`;
    /// nil = none, as in tests). It shows the stages and has two safe points here. Before the first write, once the maintenance
    /// pass is held: a job whose time is gone stops there and throws `DataJobInterrupted`, with nothing written. After the
    /// records and the settings are in (the table import is one save and the settings follow it at once, so nothing stops in
    /// between): the replay is left to the next engine run, exactly as when no engine is available (`ImportReplay` with no
    /// engine drops the snapshot, so that run replays in full), and the import returns its summary as a success.
    public static func run(
        _ envelope: ExportEnvelope,
        store: VitalsStore,
        defaults: SharedDefaults,
        gate: PipelineGate,
        adoptRestoredState: @Sendable (AppStateRestore) async -> Void,
        engine: @Sendable () async -> (any EngineRunning)?,
        job: DataJobRun? = nil
    ) async throws -> (summary: ImportSummary, appState: AppStateRestore?) {
        // 给医生 / 教练的导出文件与备份同一种加密格式，但不是备份（阶段 7 Task 24）：什么都不写，直接拒绝。
        // Every format version's marker, and any envelope with a wellness export event, not only version 1's marker (TS-5).
        guard !WellnessExportFile.isAnyWellnessExport(envelope) else { throw WellnessExportFile.NotABackup() }
        return try await gate.performLocalMaintenance {
            try job?.checkpoint()
            job?.enter(.importRecords)
            let summary = try await store.importEnvelope(envelope)
            let restore = envelope.appState.map { AppStateBackup.restore($0, into: defaults) }
            // 备份可能带进旧版本算的每日报告：忘掉「查过历史的版本」记号，下次补齐再查一次（阶段 7 Task 19 风险名单审查第 7 条）。
            defaults.set(nil, forKey: AppCoreConstants.Reports.historyCheckedDefaultsKey)
            // A backup may bring superseded event rows recorded long ago (an older, unpruned backup): forget how far the prune got
            // and when it last ran, so the next settlement's weekly jobs prune every cycle (`SupersededEventPruneJob`). The import
            // itself never removes a row: the backup lands as it is.
            defaults.defaults.removeObject(forKey: AppCoreConstants.WeeklyJobs.eventPruneExaminedBeforeKey)
            defaults.defaults.removeObject(forKey: WeeklyJobRunner.key(SupersededEventPruneJob.jobID))
            if let restore {
                let outcomes = restore.outcomes.map(\.rawValue).joined(separator: ",")
                logger.notice("备份的 App Group 段写回 \(restore.restoredCount, privacy: .public) 项（\(outcomes, privacy: .public)）")
                await adoptRestoredState(restore)
            }
            do {
                if job?.isExpired == true {
                    logger.notice("Backup import: the background time is gone, so the replay is left to the next engine run")
                    _ = try await ImportReplay.run(store: store, engine: nil)
                } else {
                    job?.enter(.replay)
                    _ = try await ImportReplay.run(store: store, engine: await engine())
                }
            } catch {
                // 只有删快照行也失败才到这里；表与 App Group 都已导入，不让整次导入报失败。
                logger.error("备份导入后既没能重放、也没能删掉快照：\(String(describing: error), privacy: .public)")
            }
            return (summary, restore)
        }
    }

    /// WHOOP 数据导出的 journal 标签（规格 11.7，已解析成信封）同样经本机维护写库：删除 WHOOP 数据会删 journal 标签（R-P5-B10），
    /// 删除进行中导入会把它们写回。与流水线串行的代价只是几毫秒（一次 `save`）：结算之后的周任务（实验分析）读 journal 标签。
    /// 拒绝时抛 `PipelineMaintenanceRefusal`。
    public static func journal(_ envelope: ExportEnvelope, store: VitalsStore, gate: PipelineGate) async throws -> ImportSummary {
        try await gate.performLocalMaintenance {
            try await store.importEnvelope(envelope)
        }
    }
}
