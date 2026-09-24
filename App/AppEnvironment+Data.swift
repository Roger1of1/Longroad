import AppCore
import Foundation
import Ingestion
import Storage

/// 设置页「数据」一节的三个入口（规格 10.6「设置页」、11.1「加密 JSON 导出为唯一备份路径」、11.7 journal 导入）。
extension AppEnvironment {

    /// 加密导出：全库 + App Group 里要随备份走的那一段（`AppStateBackup.capture`：种子、档案项、实验生命周期、精神预报参数、
    /// 通知层开关、偏好）导成 `ExportEnvelope`，AES-GCM + PBKDF2（`VitalsExport.encrypt`）写到临时目录，返回文件 URL 交给分享面板。
    /// PBKDF2 60 万次迭代要几百毫秒，放到主线程之外。只由设置页「加密导出备份」调用：没有任何自动导出（隐私政策承诺）。
    func exportEncryptedBackup(passphrase: String) async throws -> URL {
        let envelope = try await store.exportEnvelope(appState: AppStateBackup.capture(from: defaults))
        let data = try await Self.encrypt(envelope, passphrase: passphrase)
        let stamp = now().formatted(.iso8601.year().month().day().dateSeparator(.omitted))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("DualVitals-\(stamp).dvbackup")
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// 加密导入：解密 → `importEnvelope`（按键合并，不覆盖更新的行）→ App Group 那一段写回（`AppStateBackup.restore`；
    /// 先表后 App Group，表导入抛错时 App Group 一项都没动；旧备份没有这一段，返回的 `appState` 为 nil）→ 设置的内存副本跟上、
    /// 种子或档案项变了就重建引擎一侧 → 整段重放（`ImportReplay`，导入的调用约定）→ 触发一次结算与场景刷新。
    ///
    /// 已知的余量：实验单元服务（会话的随机化）只建一次、持有启动时读到的种子，写回种子之后到下次启动之前的会话仍按旧种子随机化。
    /// 不影响实验的有效性——臂在开会话时抽定、写进单元，分析只读单元里的臂，任何固定种子下的抽签都与结局独立。
    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> (summary: ImportSummary, appState: AppStateRestore?) {
        let data = try Self.readSecurityScoped(url)
        let envelope = try await Self.decrypt(data, passphrase: passphrase)
        let summary = try await store.importEnvelope(envelope)
        let restore = envelope.appState.map { AppStateBackup.restore($0, into: defaults) }
        if let restore {
            let outcomes = restore.outcomes.map(\.rawValue).joined(separator: ",")
            logger.notice("备份的 App Group 段写回 \(restore.restoredCount, privacy: .public) 项（\(outcomes, privacy: .public)）")
            adoptRestoredAppState(restore)
        }
        do {
            _ = try await ImportReplay.run(store: store, engine: engine)
        } catch {
            // 只有删快照行也失败才到这里；表与 App Group 都已导入，不让整次导入报失败。
            logger.error("备份导入后既没能重放、也没能删掉快照：\(String(describing: error), privacy: .public)")
        }
        Task { await self.appBecameActive() }
        return (summary, restore)
    }

    /// WHOOP 数据导出的 `journal_entries.csv`（规格 11.7）：只取五问，存成 `JournalTag`（经导入信封，按 (cycleStart, question) 合并）。
    func importJournal(from url: URL) async throws -> (parse: JournalImportParse, summary: ImportSummary) {
        let data = try Self.readSecurityScoped(url)
        let parse = try JournalEntriesCSV.parse(String(decoding: data, as: UTF8.self))
        let envelope = ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: now(),
            observations: [], settlements: [], events: [], journalTags: parse.tags
        )
        let summary = try await store.importEnvelope(envelope)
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
