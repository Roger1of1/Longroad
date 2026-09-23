import Foundation

/// `journal_entries.csv` 整份解析失败的原因（逐行的问题不抛，计入 `JournalImportParse.skippedMalformed`）。
public enum JournalCSVError: Error, Sendable, Equatable {
    /// 文件是空的，或只有空行。
    case empty
    /// 表头缺了必需的列（列名按 `JournalEntriesCSV.Column`）；值为缺的那几列。
    case missingColumns([String])
}
