import Foundation
import Insights
import Storage
import VitalsCore

/// 给医生 / 教练的导出文件（阶段 7 Task 24）：导出结构 + CSV，**只经现有的加密导出路径**（`VitalsExport.encrypt`：AES-GCM + PBKDF2，
/// 与加密备份同一个函数、同一种文件格式）写出——明文的健康数据不落盘。只在用户主动导出时生成（`InsightsService.encryptedExport`；
/// 没有任何自动导出，隐私政策承诺）。
///
/// 信封：`ExportEnvelope` 里只有一条事件（种类 `eventKind`，detail = `CanonicalJSON` 编码的本类型），`engineVersion` 写 `envelopeMarker`；
/// 观测、结算、journal 一概为空。用同一个口令用 `VitalsExport.decrypt` 解开、`decode(_:)` 取出。它不是备份：`BackupImport.run` 见到这个
/// 标记直接拒绝（`NotABackup`），不写库、不清记号、不重放。
public struct WellnessExportFile: Sendable, Equatable, Codable {
    public let formatVersion: Int
    public let export: WellnessExport
    /// `ExportCSV.text` 的全文（每日一行、每指标一列、缺失为空）。
    public let csv: String

    public init(export: WellnessExport, csv: String) {
        formatVersion = Self.currentFormatVersion
        self.export = export
        self.csv = csv
    }

    public static let currentFormatVersion = 1
    public static let envelopeMarker = "wellness-export-v1"
    public static let eventKind = "wellnessExport"

    /// 把本文件包进导出信封（再交给 `VitalsExport.encrypt`）。
    public func envelope() throws -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: Self.envelopeMarker, exportedAt: export.generatedAt,
            observations: [], settlements: [],
            events: [ExportEnvelope.Event(recordedAt: export.generatedAt, cycleID: "", kind: Self.eventKind, detail: try CanonicalJSON.encode(self))],
            journalTags: []
        )
    }

    /// 解开的信封里取出导出文件；不是导出文件（没有标记或事件）为 nil。
    public static func decode(_ envelope: ExportEnvelope) -> WellnessExportFile? {
        guard isWellnessExport(envelope), let event = envelope.events.first(where: { $0.kind == eventKind }) else { return nil }
        return try? CanonicalJSON.decode(WellnessExportFile.self, from: event.detail)
    }

    /// 这个信封是不是导出文件（不是备份）。
    public static func isWellnessExport(_ envelope: ExportEnvelope) -> Bool {
        envelope.engineVersion == envelopeMarker
    }

    /// 拿导出文件当备份导入。
    public struct NotABackup: Error, Equatable {
        public init() {}
    }
}
