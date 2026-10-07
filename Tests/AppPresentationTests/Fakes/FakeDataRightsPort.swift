import AppCore
import AppPresentation
import Foundation
import Observation
import Storage

/// 假数据权利端口：导出、导入、journal、删除的结果可编排；诊断报告原样返回。
/// 阶段 6 Task 8 追加：收到的口令与文件记下；导出、删除与诊断可挂起（「进行中再点不重复调用」），缺省不挂起、行为同前。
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
        exportPassphrases.append(passphrase)
        if holdsExport {
            await withCheckedContinuation { heldExports.append($0) }
        }
        return try exportResult.get()
    }

    func importEncryptedBackup(from url: URL, passphrase: String) async throws -> (summary: ImportSummary, appState: AppStateRestore?) {
        calls.append("importEncryptedBackup")
        importRequests.append((url, passphrase))
        return try importResult.get()
    }

    func importJournal(from url: URL) async throws -> (parse: JournalImportParse, summary: ImportSummary) {
        calls.append("importJournal")
        journalURLs.append(url)
        return try journalResult.get()
    }

    func deleteAllData() async throws {
        calls.append("deleteAllData")
        if holdsDelete {
            await withCheckedContinuation { heldDeletes.append($0) }
        }
        try deleteResult.get()
    }

    func diagnosticsReport() async -> String {
        calls.append("diagnosticsReport")
        if holdsDiagnostics {
            await withCheckedContinuation { heldDiagnostics.append($0) }
        }
        return report
    }

    // MARK: - 阶段 6 Task 8：收到的参数与挂起

    /// 导出收到的口令（按调用顺序）。
    private(set) var exportPassphrases: [String] = []
    /// 导入收到的文件与口令（按调用顺序）。
    private(set) var importRequests: [(url: URL, passphrase: String)] = []
    /// journal 导入收到的文件（按调用顺序）。
    private(set) var journalURLs: [URL] = []

    /// 为真时 `exportEncryptedBackup` 记下调用后挂起，直到 `releaseExport()`；缺省假（不挂起）。
    var holdsExport = false
    /// 为真时 `deleteAllData` 记下调用后挂起，直到 `releaseDelete()`；缺省假（不挂起）。
    var holdsDelete = false
    /// 为真时 `diagnosticsReport` 记下调用后挂起，直到 `releaseDiagnostics()`；缺省假（不挂起）。
    var holdsDiagnostics = false
    @ObservationIgnored private var heldExports: [CheckedContinuation<Void, Never>] = []
    @ObservationIgnored private var heldDeletes: [CheckedContinuation<Void, Never>] = []
    @ObservationIgnored private var heldDiagnostics: [CheckedContinuation<Void, Never>] = []

    /// 放行挂起的导出。
    func releaseExport() {
        let held = heldExports
        heldExports = []
        for continuation in held {
            continuation.resume()
        }
    }

    /// 放行挂起的删除。
    func releaseDelete() {
        let held = heldDeletes
        heldDeletes = []
        for continuation in held {
            continuation.resume()
        }
    }

    /// 放行挂起的诊断生成。
    func releaseDiagnostics() {
        let held = heldDiagnostics
        heldDiagnostics = []
        for continuation in held {
            continuation.resume()
        }
    }
}
