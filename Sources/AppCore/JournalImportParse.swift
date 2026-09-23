import Foundation
import Storage

/// `journal_entries.csv` 的解析结果：要导入的标签，与两类被跳过的行数（设置页给一句「导入 N 条，跳过 M 条」）。
public struct JournalImportParse: Sendable, Equatable {
    /// 五问之一的行（`JournalQuestion`），问题原文原样保留。
    public let tags: [ExportEnvelope.JournalTag]
    /// 问题不在五问之内而跳过的行（规格 11.7「只映射少数问题」）。
    public let skippedUnmapped: Int
    /// 时间或是否作答解不开而跳过的行。
    public let skippedMalformed: Int

    public init(tags: [ExportEnvelope.JournalTag], skippedUnmapped: Int, skippedMalformed: Int) {
        self.tags = tags
        self.skippedUnmapped = skippedUnmapped
        self.skippedMalformed = skippedMalformed
    }
}
