import AppCore
import Foundation
import Ingestion
import os
import Storage

/// 设置页「数据」一节的三个入口（规格 10.6「设置页」、11.1「加密 JSON 导出为唯一备份路径」、11.7 journal 导入）。
extension AppEnvironment {

    /// 加密导出：全库 + App Group 里要随备份走的那一段（`AppStateBackup.capture`：种子、档案项、实验生命周期、精神预报参数、
    /// 通知层开关、偏好）导成 `ExportEnvelope`，AES-GCM + PBKDF2（`VitalsExport.encrypt`）写进 `exportDirectory`，返回文件 URL 交给分享面板。
    /// PBKDF2 60 万次迭代要几百毫秒，放到主线程之外。只由设置页「加密导出备份」调用：没有任何自动导出（隐私政策承诺）。
    ///
    /// Research BG-2 (1 November 2026): the export keeps running when the person leaves the app, with the system's progress
    /// display (`dataJobs`, `DataJobRun`). The run starts here, at the tap, before any work, and ends on every path. Safe points
    /// between the stages: a job whose background time is gone stops there with `DataJobInterrupted`, before the file is
    /// written (the write is atomic), so Settings shows the failure it already shows, "no file was saved".
    func exportEncryptedBackup(passphrase: String) async throws -> URL {
        let job = dataJobs.begin(.backupExport)
        var succeeded = false
        defer { job.finish(success: succeeded) }
        job.enter(.collect)
        let envelope = try await store.exportEnvelope(appState: AppStateBackup.capture(from: defaults))
        try job.checkpoint()
        job.enter(.encrypt)
        let data = try await Self.encrypt(envelope, passphrase: passphrase)
        try job.checkpoint()
        job.enter(.save)
        let file = try writeExportFile(data)
        succeeded = true
        return file
    }

    /// 导出文件写进 `exportDirectory`（生产是临时目录），返回位置交给分享面板。文件名 = 前缀 + `nameInfix` + 当地日期 + 后缀：加密备份与健康导出同一套前后缀，
    /// 删除全部数据时一并删掉（`DataErasureService` 按前后缀认）。Written with Data Protection class A
    /// (`AppCoreConstants.DataRights.exportWritingOptions`, research PR-1).
    func writeExportFile(_ data: Data, nameInfix: String = "") throws -> URL {
        let stamp = now().formatted(.iso8601.year().month().day().dateSeparator(.omitted))
        let name = AppCoreConstants.DataRights.exportFilePrefix + nameInfix + stamp + "." + AppCoreConstants.DataRights.exportFileExtension
        let url = exportDirectory.appendingPathComponent(name)
        try data.write(to: url, options: AppCoreConstants.DataRights.exportWritingOptions)
        return url
    }

    /// 加密导入：解密（PBKDF2，在闸外）→ 其余全部写入经本机维护通行证（`BackupImport`，裁定 R-P5-B15：与流水线串行、删除的排空等它、
    /// 墓碑在时拒绝，权益锁定不拦）：`importEnvelope`（按键合并，不覆盖更新的行）→ App Group 那一段写回（`AppStateBackup.restore`；
    /// 先表后 App Group，表导入抛错时 App Group 一项都没动；旧备份没有这一段，返回的 `appState` 为 nil）→ 设置的内存副本跟上、
    /// 种子或档案项变了就重建引擎一侧 → 整段重放（`ImportReplay`，导入的调用约定）。维护交还之后触发一次结算与场景刷新（锁定时被准入挡住）。
    /// 删除进行中或在飞的流水线挂住时抛 `PipelineMaintenanceRefusal`，什么都没写。
    ///
    /// 已知的余量：实验单元服务（会话的随机化）只建一次、持有启动时读到的种子，写回种子之后到下次启动之前的会话仍按旧种子随机化。
    /// 不影响实验的有效性——臂在开会话时抽定、写进单元，分析只读单元里的臂，任何固定种子下的抽签都与结局独立。
    ///
    /// Research BG-2 (1 November 2026): the import keeps running when the person leaves the app, with the system's progress
    /// display (`dataJobs`, `DataJobRun`). The run starts here, at the tap, before the file is read, and ends on every path. Its
    /// safe points: after the decryption (nothing written yet: `DataJobInterrupted`, which Settings shows as "nothing was
    /// changed"), and the two in `BackupImport.run`. The follow-up trigger runs only while the app is in the foreground:
    /// `appBecameActive` marks the app as in the foreground, which an import that ended in the background must not do (the
    /// notification coordinator picks the banner over the push by it); the return to the app runs the same trigger.
    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> (summary: ImportSummary, appState: AppStateRestore?) {
        let job = dataJobs.begin(.backupImport)
        var succeeded = false
        defer { job.finish(success: succeeded) }
        job.enter(.decrypt)
        let data = try Self.readSecurityScoped(url)
        let envelope = try await Self.decrypt(data, passphrase: passphrase)
        try job.checkpoint()
        let result = try await BackupImport.run(
            envelope, store: store, defaults: defaults, gate: pipelineGate,
            adoptRestoredState: { @MainActor restore in self.adoptRestoredAppState(restore) },
            engine: { @MainActor in self.engine },
            job: job
        )
        succeeded = true
        // "Look around first" ends with a history of one's own: Home shows it from now on, and Health is asked for as at any launch.
        updatePreferences { $0.healthChoice = HealthConsent.choice(withoutSampleDay: $0.healthChoice) }
        if foreground.isActive {
            Task { await self.appBecameActive() }
        } else {
            logger.notice("Backup import ended in the background: the settlement and scene refresh wait for the return to the app")
        }
        return result
    }

    /// WHOOP 数据导出的 `journal_entries.csv`（规格 11.7）：只取五问，存成 `JournalTag`（经导入信封，按 (cycleStart, question) 合并）。
    /// 写库经本机维护通行证（`BackupImport.journal`，R-P5-B15）。
    func importJournal(from url: URL) async throws -> (parse: JournalImportParse, summary: ImportSummary) {
        let data = try Self.readSecurityScoped(url)
        let parse = try JournalEntriesCSV.parse(String(decoding: data, as: UTF8.self))
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: now(),
            observations: [], settlements: [], events: [], journalTags: parse.tags
        )
        let summary = try await BackupImport.journal(envelope, store: store, gate: pipelineGate)
        return (parse, summary)
    }

    // MARK: - 私有

    /// 写回之后：设置页的两份内存副本（偏好、档案项）重读 App Group；种子或档案项变了按新状态重建引擎一侧（`EngineService` 的种子、
    /// 档案、假日表、换设备日期与年龄服务的设置都在重建时读）。档案项与内存副本不同就走 `updateProfileSettings`（存、换副本、
    /// 它自己重建）；否则只有种子变了时直接重建。HealthKit 还没读过（`healthFacts == nil`）时引擎本来就没建，之后第一次建就读到写回后的值。
    private func adoptRestoredAppState(_ restore: AppStateRestore) {
        let restoredPreferences = AppPreferences.load(from: defaults)
        updatePreferences { $0 = restoredPreferences }
        let restoredSettings = ProfileSettings.load(from: defaults.defaults)
        if restoredSettings != profileSettings {
            updateProfileSettings(restoredSettings)
        } else if restore.requiresEngineRebuild, let healthFacts {
            rebuildEngine(facts: healthFacts, force: true)
        }
    }

    @concurrent
    private static func encrypt(_ envelope: ExportEnvelope, passphrase: String) async throws -> Data {
        try VitalsExport.encrypt(envelope, passphrase: passphrase)
    }

    @concurrent
    private static func decrypt(_ data: Data, passphrase: String) async throws -> ExportEnvelope {
        try VitalsExport.decrypt(data, passphrase: passphrase)
    }

    /// 文件选择器给的 URL 在沙盒外：读之前要开安全作用域，读完关。
    private static func readSecurityScoped(_ url: URL) throws -> Data {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        return try Data(contentsOf: url)
    }
}
