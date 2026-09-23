import AppCore
import Foundation
import Storage

/// 设置页「数据」一节的三个入口（规格 10.6「设置页」、11.1「加密 JSON 导出为唯一备份路径」、11.7 journal 导入）。
extension AppEnvironment {

    /// 加密导出：全库导成 `ExportEnvelope`，AES-GCM + PBKDF2（`VitalsExport.encrypt`）写到临时目录，返回文件 URL 交给分享面板。
    /// PBKDF2 60 万次迭代要几百毫秒，放到主线程之外。
    func exportEncryptedBackup(passphrase: String) async throws -> URL {
        let envelope = try await store.exportEnvelope()
        let data = try await Self.encrypt(envelope, passphrase: passphrase)
        let stamp = now().formatted(.iso8601.year().month().day().dateSeparator(.omitted))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("DualVitals-\(stamp).dvbackup")
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// 加密导入：解密 → `importEnvelope`（按键合并，不覆盖更新的行）→ 触发一次结算与场景刷新。
    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> ImportSummary {
        let data = try Self.readSecurityScoped(url)
        let envelope = try await Self.decrypt(data, passphrase: passphrase)
        let summary = try await store.importEnvelope(envelope)
        Task { await self.appBecameActive() }
        return summary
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
