import AppCore
import Foundation
import Observation
import os
import Storage

/// 设置 › Data 的「Import WHOOP Journal」（阶段 6 Task 8；规格 11.7）：WHOOP 数据导出里的 `journal_entries.csv`，只取五问。
/// 只戴 Apple Watch 的人用不上，但无害（附录 C）：选了别的文件就如实说缺哪几列。
///
/// 结果：成功 → 计数（新增、更新、未变；五问以外与读不出来的行各跳过几行）；失败映射成 `Failure`，每种都如实——什么都没有导入
///（解析在写入之前；写库经本机维护通行证，被拒时一步没做；表的导入一次存、失败回滚）。进行中重复点按不再调用端口。锁定时照常可用（R-P6-9）。
@Observable @MainActor
public final class JournalImportModel {

    public enum Failure: Sendable, Equatable {
        /// 文件是空的（或只有空行）。
        case empty
        /// 表头缺了必需的列（值为缺的列名，原样给本人看）。
        case missingColumns([String])
        /// 有数据删除没做完，本机维护拒绝。
        case erasurePending
        /// 在飞的流水线没在上限内交还，这次不做；稍后再试。
        case pipelinesBusy
        /// 其他（读不了文件、存储错误）。
        case other
    }

    /// 导入成功的计数（journal 标签没有「本地更新而跳过」的情形，`ImportSummary.skipped` 恒为 0，不显示）。
    public struct Report: Sendable, Equatable {
        public let inserted: Int
        public let updated: Int
        public let unchanged: Int
        /// 问题不在五问之内而跳过的行。
        public let skippedUnmapped: Int
        /// 时间或作答读不出来而跳过的行。
        public let skippedMalformed: Int

        public init(parse: JournalImportParse, summary: ImportSummary) {
            inserted = summary.inserted
            updated = summary.updated
            unchanged = summary.unchanged
            skippedUnmapped = parse.skippedUnmapped
            skippedMalformed = parse.skippedMalformed
        }

        /// 有没有跳过的行（没有就不显示跳过那一句）。
        public var hasSkippedRows: Bool {
            skippedUnmapped > 0 || skippedMalformed > 0
        }
    }

    public enum Outcome: Sendable, Equatable {
        case imported(Report)
        case failed(Failure)
    }

    public private(set) var outcome: Outcome?
    public private(set) var isWorking = false
    @ObservationIgnored private let port: any DataRightsPort
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "backup")

    public init(port: any DataRightsPort) {
        self.port = port
    }

    public func importJournal(from url: URL) async {
        guard !isWorking else { return }
        isWorking = true
        outcome = nil
        defer { isWorking = false }
        do {
            let result = try await port.importJournal(from: url)
            outcome = .imported(Report(parse: result.parse, summary: result.summary))
        } catch {
            let failure = Self.failure(for: error)
            logger.error("导入 journal 失败（\(String(describing: failure), privacy: .public)）：\(String(describing: error), privacy: .private)")
            outcome = .failed(failure)
        }
    }

    // MARK: - 私有

    private static func failure(for error: any Error) -> Failure {
        switch error {
        case let csv as JournalCSVError:
            switch csv {
            case .empty:
                return .empty
            case .missingColumns(let columns):
                return .missingColumns(columns)
            }
        case let refusal as PipelineMaintenanceRefusal:
            switch refusal {
            case .erasurePending:
                return .erasurePending
            case .pipelinesBusy:
                return .pipelinesBusy
            }
        default:
            return .other
        }
    }
}
