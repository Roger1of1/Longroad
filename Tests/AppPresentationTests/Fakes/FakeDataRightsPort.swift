import AppCore
import AppPresentation
import Foundation
import Observation
import Storage

/// 假数据权利端口：导出、导入、journal、删除的结果可编排；诊断报告原样返回。
@Observable @MainActor
final class FakeDataRightsPort: DataRightsPort {
    var exportResult: Result<URL, any Error> = .failure(FakePortError.unscripted)
    var importResult: Result<(summary: ImportSummary, appState: AppStateRestore?), any Error> = .failure(FakePortError.unscripted)
    var journalResult: Result<(parse: JournalImportParse, summary: ImportSummary), any Error> = .failure(FakePortError.unscripted)
    var deleteResult: Result<Void, any Error> = .success(())
    var report = ""
    private(set) var calls: [String] = []

    func exportEncryptedBackup(passphrase: String) async throws -> URL {
        calls.append("exportEncryptedBackup")
        return try exportResult.get()
    }

    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> (summary: ImportSummary, appState: AppStateRestore?) {
        calls.append("importEncryptedBackup")
        return try importResult.get()
    }

    func importJournal(from url: URL) async throws -> (parse: JournalImportParse, summary: ImportSummary) {
        calls.append("importJournal")
        return try journalResult.get()
    }

    func deleteAllData() async throws {
        calls.append("deleteAllData")
        try deleteResult.get()
    }

    func diagnosticsReport() async -> String {
        calls.append("diagnosticsReport")
        return report
    }
}
