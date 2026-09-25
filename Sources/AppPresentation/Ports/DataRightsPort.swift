import AppCore
import Foundation
import Storage

/// 数据权利（阶段 5 B / C 线）：加密导出与导入、WHOOP journal 导入、删除全部数据、脱敏诊断。锁定时照常可用（裁定 R-P6-9）。
@MainActor
public protocol DataRightsPort: AnyObject {
    func exportEncryptedBackup(passphrase: String) async throws -> URL
    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> (summary: ImportSummary, appState: AppStateRestore?)
    func importJournal(from url: URL) async throws -> (parse: JournalImportParse, summary: ImportSummary)
    func deleteAllData() async throws
    /// 只在本人点「分享诊断」时生成（不自动上传、不在后台生成）。
    func diagnosticsReport() async -> String
}
