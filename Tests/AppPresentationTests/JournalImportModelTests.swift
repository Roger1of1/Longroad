import AppCore
import AppPresentation
import Foundation
import Storage
import Testing

/// 设置 › Data 的「Import WHOOP Journal」（阶段 6 Task 8）：成功的五个计数；缺列带列名、空文件；本机维护被拒的两种原因；
/// 其他错误不吞（映射成 other）；进行中重复点不再调用。
@Suite("WHOOP journal 导入模型")
@MainActor
struct JournalImportModelTests {

    static let csvURL = URL(fileURLWithPath: "/tmp/journal_entries.csv")

    @Test("journal：成功计数（新增、更新、未变、跳过五问以外、坏行），文件原样交给端口一次")
    func successReportsAllCounts() async {
        let port = FakeDataRightsPort()
        port.journalResult = .success((
            JournalImportParse(tags: [], skippedUnmapped: 7, skippedMalformed: 2),
            ImportSummary(inserted: 30, updated: 4, unchanged: 11, skipped: 0)
        ))
        let model = JournalImportModel(port: port)
        #expect(model.outcome == nil && port.calls.isEmpty, "构造不导入")
        await model.importJournal(from: Self.csvURL)
        #expect(port.calls == ["importJournal"])
        #expect(port.journalURLs == [Self.csvURL])
        guard case .imported(let report) = model.outcome else {
            Issue.record("应当成功：\(String(describing: model.outcome))")
            return
        }
        #expect(report.inserted == 30)
        #expect(report.updated == 4)
        #expect(report.unchanged == 11)
        #expect(report.skippedUnmapped == 7)
        #expect(report.skippedMalformed == 2)
        #expect(report.hasSkippedRows)
        #expect(!model.isWorking)
    }

    @Test("journal：没有跳过的行时不说跳过")
    func noSkippedRows() {
        let report = JournalImportModel.Report(
            parse: JournalImportParse(tags: [], skippedUnmapped: 0, skippedMalformed: 0),
            summary: ImportSummary(inserted: 1, updated: 0, unchanged: 0, skipped: 0)
        )
        #expect(!report.hasSkippedRows)
        let unmappedOnly = JournalImportModel.Report(
            parse: JournalImportParse(tags: [], skippedUnmapped: 1, skippedMalformed: 0),
            summary: ImportSummary(inserted: 0, updated: 0, unchanged: 0, skipped: 0)
        )
        #expect(unmappedOnly.hasSkippedRows)
    }

    @Test("journal：missingColumns 带列名；empty；维护被拒两种原因；其他错误 → other（表驱动）")
    func failuresMapEachToAReason() async {
        let rows: [(error: any Error, expected: JournalImportModel.Failure)] = [
            (JournalCSVError.missingColumns(["Cycle start time", "Answered yes"]), .missingColumns(["Cycle start time", "Answered yes"])),
            (JournalCSVError.empty, .empty),
            (PipelineMaintenanceRefusal.erasurePending, .erasurePending),
            (PipelineMaintenanceRefusal.pipelinesBusy, .pipelinesBusy),
            (CocoaError(.fileReadCorruptFile), .other),
            (FakePortError.scripted, .other),
        ]
        for row in rows {
            let port = FakeDataRightsPort()
            port.journalResult = .failure(row.error)
            let model = JournalImportModel(port: port)
            await model.importJournal(from: Self.csvURL)
            #expect(model.outcome == .failed(row.expected), "\(row.error)")
            #expect(port.calls == ["importJournal"])
            #expect(!model.isWorking)
        }
    }

    @Test("journal：新的一次清掉上一次的结果；失败之后再试成功")
    func retryReplacesOutcome() async {
        let port = FakeDataRightsPort()
        port.journalResult = .failure(PipelineMaintenanceRefusal.pipelinesBusy)
        let model = JournalImportModel(port: port)
        await model.importJournal(from: Self.csvURL)
        #expect(model.outcome == .failed(.pipelinesBusy))

        let parse = JournalImportParse(tags: [], skippedUnmapped: 0, skippedMalformed: 0)
        let summary = ImportSummary(inserted: 0, updated: 0, unchanged: 5, skipped: 0)
        port.journalResult = .success((parse, summary))
        await model.importJournal(from: Self.csvURL)
        #expect(model.outcome == .imported(JournalImportModel.Report(parse: parse, summary: summary)))
        #expect(port.calls == ["importJournal", "importJournal"])
    }
}
