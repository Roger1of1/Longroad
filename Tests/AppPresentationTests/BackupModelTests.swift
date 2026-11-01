import AppCore
import AppPresentation
import Foundation
import Storage
import Testing

/// 设置 › Data 的加密导出与导入（阶段 6 Task 8）：口令两次一致才可提交、不一致不调端口；成功给出文件 URL / 导入报告；
/// 每一种错误映射成本人看得懂的失败（表驱动），不吞错误；进行中重复提交不再调用。
@Suite("加密备份模型")
@MainActor
struct BackupModelTests {

    static let fileURL = URL(fileURLWithPath: "/tmp/Longroad-20261007.lrbackup")
    static let pickedURL = URL(fileURLWithPath: "/tmp/picked.lrbackup")
    static let summary = ImportSummary(inserted: 12, updated: 3, unchanged: 40, skipped: 2)

    static func restore(restoring count: Int) -> AppStateRestore {
        let outcomes = (0..<6).map { $0 < count ? AppStateRestore.Outcome.restored : .unchanged }
        return AppStateRestore(
            engineSeed: outcomes[0], profileSettings: outcomes[1], preferences: outcomes[2],
            experimentLifecycle: outcomes[3], forecastCalibration: outcomes[4], notificationReadiness: outcomes[5]
        )
    }

    // MARK: - 导出

    @Test("导出：口令为空、短于 8 个字符或两次不一致不可提交，也不调端口；一致才可提交。导入任何非空口令都可提交")
    func mismatchedPassphraseCannotBeSubmitted() async {
        let rows: [(passphrase: String, confirmation: String?, submittable: Bool)] = [
            ("", "", false),
            ("", nil, false),
            ("river stone", "river ston", false),
            ("river stone", "", false),
            ("river stone", "River stone", false),
            ("river stone", "river stone", true),
            ("river stone", nil, true),
            ("1234567", "1234567", false),
            ("12345678", "12345678", true),
            ("河边的石头小路很长", "河边的石头小路很长", true),
            ("p", nil, true),
        ]
        for row in rows {
            #expect(BackupModel.canSubmit(passphrase: row.passphrase, confirmation: row.confirmation) == row.submittable, "\(row)")
        }
        // "Too short" only once something is typed; eight characters (graphemes) are enough.
        #expect(!BackupModel.isTooShort(passphrase: ""))
        #expect(BackupModel.isTooShort(passphrase: "1234567"))
        #expect(!BackupModel.isTooShort(passphrase: "12345678"))
        // 不一致的提示只在确认框已经输了之后出现。
        #expect(!BackupModel.isMismatched(passphrase: "river stone", confirmation: ""))
        #expect(BackupModel.isMismatched(passphrase: "river stone", confirmation: "river"))
        #expect(!BackupModel.isMismatched(passphrase: "river stone", confirmation: "river stone"))

        let port = FakeDataRightsPort()
        port.exportResult = .success(Self.fileURL)
        let model = BackupModel(port: port)
        #expect(await model.export(passphrase: "river stone", confirmation: "river ston") == false)
        #expect(await model.export(passphrase: "", confirmation: "") == false)
        #expect(port.calls.isEmpty, "口令不可提交时不调端口")
        #expect(model.exportedFile == nil && model.failure == nil && !model.isWorking)
    }

    @Test("导出：成功给出文件 URL，口令原样交给端口一次")
    func exportSucceedsWithFileURL() async {
        let port = FakeDataRightsPort()
        port.exportResult = .success(Self.fileURL)
        let model = BackupModel(port: port)
        #expect(port.calls.isEmpty, "构造不导出")
        #expect(await model.export(passphrase: "river stone", confirmation: "river stone"))
        #expect(port.calls == ["exportEncryptedBackup"])
        #expect(port.exportPassphrases == ["river stone"])
        #expect(model.exportedFile == Self.fileURL)
        #expect(model.failure == nil && !model.isWorking)
    }

    @Test("导出：ExportError 各自映射；任何失败都不留文件 URL")
    func exportErrorsMapEachToAFailure() async {
        let rows: [(error: any Error, expected: BackupFailure)] = [
            (ExportError.wrongPassphrase, .wrongPassphrase),
            (ExportError.corrupted, .corrupted),
            (ExportError.unsupportedVersion(9), .unsupportedVersion),
            (ExportError.emptyPassphrase, .other),
            (ExportError.randomGenerationFailed, .other),
            (ExportError.invalidIterations, .other),
            (ExportError.keyDerivationFailed, .other),
            (FakePortError.scripted, .other),
            // Research BG-2: the export stopped at a safe point before its file was written.
            (DataJobInterrupted(job: .backupExport), .other),
        ]
        for row in rows {
            let port = FakeDataRightsPort()
            port.exportResult = .success(Self.fileURL)
            let model = BackupModel(port: port)
            #expect(await model.export(passphrase: "river stone", confirmation: "river stone"))
            port.exportResult = .failure(row.error)
            #expect(await model.export(passphrase: "river stone", confirmation: "river stone") == false)
            #expect(model.failure == row.expected, "\(row.error)")
            #expect(model.exportedFile == nil, "\(row.error)：失败之后不留上一次的文件")
            #expect(!model.isWorking)
        }
    }

    @Test("导出：进行中重复提交不再调用端口")
    func repeatedExportWhileWorkingIsIgnored() async {
        let port = FakeDataRightsPort()
        port.exportResult = .success(Self.fileURL)
        port.holdsExport = true
        let model = BackupModel(port: port)
        let first = Task { await model.export(passphrase: "river stone", confirmation: "river stone") }
        while port.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.isWorking)
        #expect(await model.export(passphrase: "river stone", confirmation: "river stone") == false)
        #expect(await model.importBackup(from: Self.pickedURL, passphrase: "p") == false)
        #expect(port.calls == ["exportEncryptedBackup"])

        port.releaseExport()
        #expect(await first.value)
        #expect(model.exportedFile == Self.fileURL && !model.isWorking)
        #expect(port.calls == ["exportEncryptedBackup"])
    }

    // MARK: - 导入

    @Test("导入：wrongPassphrase / corrupted / unsupportedVersion / 导出文件不是备份 / erasurePending / pipelinesBusy / 其他，各自映射")
    func importErrorsMapEachToAFailure() async {
        let rows: [(error: any Error, expected: BackupFailure)] = [
            (ExportError.wrongPassphrase, .wrongPassphrase),
            (ExportError.corrupted, .corrupted),
            (ExportError.unsupportedVersion(2), .unsupportedVersion),
            (WellnessExportFile.NotABackup(), .notABackup),
            (PipelineMaintenanceRefusal.erasurePending, .erasurePending),
            (PipelineMaintenanceRefusal.pipelinesBusy, .pipelinesBusy),
            (ExportError.keyDerivationFailed, .other),
            (CocoaError(.fileReadNoPermission), .other),
            (FakePortError.scripted, .other),
            // Research BG-2: the background time ran out or the person stopped it before anything was written.
            (DataJobInterrupted(job: .backupImport), .other),
        ]
        for row in rows {
            let port = FakeDataRightsPort()
            port.importResult = .failure(row.error)
            let model = BackupModel(port: port)
            #expect(await model.importBackup(from: Self.pickedURL, passphrase: "river stone") == false)
            #expect(model.failure == row.expected, "\(row.error)")
            #expect(model.importReport == nil)
            #expect(!model.isWorking)
            #expect(port.calls == ["importEncryptedBackup"])
        }
        // 映射本身与经模型的一致（导出与导入共用一张表）。
        for row in rows {
            #expect(BackupFailure(row.error) == row.expected, "\(row.error)")
        }
    }

    @Test("导入：文件与口令原样交给端口一次；空口令不调端口")
    func importPassesFileAndPassphrase() async {
        let port = FakeDataRightsPort()
        port.importResult = .success((Self.summary, nil))
        let model = BackupModel(port: port)
        #expect(await model.importBackup(from: Self.pickedURL, passphrase: "") == false)
        #expect(port.calls.isEmpty)
        #expect(await model.importBackup(from: Self.pickedURL, passphrase: "river stone"))
        #expect(port.calls == ["importEncryptedBackup"])
        #expect(port.importRequests.map { $0.url } == [Self.pickedURL])
        #expect(port.importRequests.map { $0.passphrase } == ["river stone"])
    }

    @Test("导入报告：appState nil → restoredSettings nil（旧备份）；有 → 恢复项数；表的四个计数原样")
    func importReportCountsRestoredSettings() async {
        let rows: [(appState: AppStateRestore?, restored: Int?)] = [
            (nil, nil),
            (Self.restore(restoring: 0), 0),
            (Self.restore(restoring: 2), 2),
            (Self.restore(restoring: 6), 6),
        ]
        for row in rows {
            let port = FakeDataRightsPort()
            port.importResult = .success((Self.summary, row.appState))
            let model = BackupModel(port: port)
            #expect(await model.importBackup(from: Self.pickedURL, passphrase: "p"))
            #expect(model.importReport == ImportReport(summary: Self.summary, appState: row.appState))
            #expect(model.importReport?.restoredSettings == row.restored)
            #expect(model.importReport?.summary == Self.summary)
            #expect(model.failure == nil)
        }
    }

    @Test("失败之后：再试成功清掉失败；clearFailure 清掉上一次的原因")
    func failureClearsOnRetryAndOnRequest() async {
        let port = FakeDataRightsPort()
        port.importResult = .failure(ExportError.wrongPassphrase)
        let model = BackupModel(port: port)
        await model.importBackup(from: Self.pickedURL, passphrase: "wrong")
        #expect(model.failure == .wrongPassphrase)

        port.importResult = .success((Self.summary, nil))
        await model.importBackup(from: Self.pickedURL, passphrase: "right")
        #expect(model.failure == nil)
        #expect(model.importReport?.restoredSettings == nil)

        port.exportResult = .failure(FakePortError.scripted)
        await model.export(passphrase: "river stone", confirmation: "river stone")
        #expect(model.failure == .other)
        #expect(model.importReport != nil, "导出失败不动上一次的导入结果")
        model.clearFailure()
        #expect(model.failure == nil)
    }
}
